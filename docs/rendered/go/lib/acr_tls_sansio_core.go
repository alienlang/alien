// [Alien pure view (go) | 146 fns, 10 structs | 0 effectful]
package acr_tls_sansio_core

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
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
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
		return n
	default:
		return 0
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }

// Alien `int` is an exact integer; this Go view spells it as 64-bit AlInt: int arithmetic is checked and
// panics past the int64 range, and an integer literal beyond it is a compile error.
type AlInt = int64

// module acr_tls_sansio_core

// export: sansio-cs-aes128-gcm, sansio-cs-aes256-gcm, sansio-cs-chacha20, sansio-suite-gcm, sansio-suite-chacha, sansio-limit-gcm, sansio-limit-chacha, sansio-stage-ch-sent, sansio-stage-sh-done, sansio-stage-ee-done, sansio-stage-cert-done, sansio-stage-cv-done, sansio-stage-ready, sansio-stage-hrr-sent, sansio-stage-cr-done, sansio-hrr-stage-ok-p, sansio-record-len-ok-p, sansio-strip-inner-ct, sansioclientcred, make-sansioclientcred, sansioclientcred-cert-der, sansioclientcred-ed25519-seed, sansiocfg, make-sansiocfg, sansiocfg-p, sansiocfg-tls-mode, sansiocfg-kex-policy, sansiocfg-sni, sansiocfg-alpn, sansiocfg-ca-ders, sansiocfg-pins, sansiocfg-tx-record-limit, sansiopeerinfo, make-sansiopeerinfo, sansiopeerinfo-p, sansiopeerinfo-leaf-pubkey, sansiopeerinfo-cert-verify-pubkey, sansiopeerinfo-san-dns, sansiopeerinfo-san-ip, sansiopeerinfo-san-ok, sansiopeerinfo-chain-ok, sansiopeerinfo-pin-ok, sansiopeerinfo-kex-hybrid, sansiopeerinfo-alpn, sansiopeerinfo-not-before-ms, sansiopeerinfo-not-after-ms, sansiopeerinfo-cert-count, sansiopeerinfo-cert-chain-bytes, sansiopeerinfo-cert-bounds, sansiopeerinfo-aead-limit, sansiocorectx, make-sansiocorectx, sansiocorectx-p, sansiocorectx-ctx-id, sansiocorectx-epoch, sansiocorectx-tx-seq, sansiocorectx-rx-seq, sansiocorectx-aead-limit, sansiocorectx-suite-id, sansiocorectx-wiped, sansiocorectx-slot-handle, sansiocorectx-hs-state, sansiocorectx-hs-frag-pieces, sansiocorectx-hs-frag-len, sansioappev, sansevnone, sansevplaintext, sansevclosenotify, sansevkeyupdate, sansevfatalalert, sansiostep, sansstepok, sansstepdone, sansstepretry, sansstepfatal, sansio-wipe-ctx-slots!, sansio-ctx-slots-live-p, sansio-init-ch, sansio-on-hs-record, sansio-on-hs-record-mtls, sansio-open-app, sansio-seal-app, sansio-seal-key-update, sansio-seal-close-notify, sansio-scrub-ctx!, sansio-x509-pubkey-pin, sansio-build-server-flight, sansio-self-test-fixture, sansio-build-record, sansio-tls-nonce, sansio-hkdf-label

// import result as r

// import acr_tls_crypto as tc

// import acr_tls_pqc as pqc

// import crypto as c

// import crypto_mlkem as kem

// import x509 as x509

// import x509_ext as xext

// import x509_verify as xver

// import x509_crypto as xc

// import x509_pqc as xpqc

// IANA TLS 1.3 cipher suite identifiers.
func sansioCsAes128Gcm() int64 {
	return 4865
}

// IANA TLS_AES_256_GCM_SHA384 (0x1302).
func sansioCsAes256Gcm() int64 {
	return 4866
}

// IANA TLS_CHACHA20_POLY1305_SHA256 (0x1303).
func sansioCsChacha20() int64 {
	return 4867
}

// OsNet cipher-suite-id constants (1 = AES-GCM, 2 = ChaCha20-Poly1305).
func sansioSuiteGcm() int64 {
	return 1
}

// OsNet cipher-suite-id for ChaCha20-Poly1305.
func sansioSuiteChacha() int64 {
	return 2
}

// Per-key AEAD sequence ceilings matching os_net_tls_access (2^23 GCM, 2^48 - 1 ChaCha20).
func sansioLimitGcm() int64 {
	return 8388608
}

// Per-key AEAD sequence ceiling for ChaCha20-Poly1305 (2^48 - 1).
func sansioLimitChacha() int64 {
	return 281474976710655
}

// Handshake progression stages encoded in hs-state.
func sansioStageChSent() int64 {
	return 1
}

// ServerHello verified; handshake secrets installed in SecretSlots.
func sansioStageShDone() int64 {
	return 2
}

// EncryptedExtensions verified.
func sansioStageEeDone() int64 {
	return 3
}

// Server Certificate message parsed.
func sansioStageCertDone() int64 {
	return 4
}

// Server CertificateVerify signature verified against leaf key.
func sansioStageCvDone() int64 {
	return 5
}

// Handshake complete; application SecretSlots installed.
func sansioStageReady() int64 {
	return 6
}

// HelloRetryRequest processed and ClientHello2 emitted (forbids any second HRR per RFC 8446 Section 4.1.4).
func sansioStageHrrSent() int64 {
	return 7
}

// Server CertificateRequest (mTLS, type 13) received after EncryptedExtensions.
func sansioStageCrDone() int64 {
	return 8
}

// Pure guard (Lean-extracted): HelloRetryRequest is permitted ONLY in stage CH_SENT (single-HRR invariant).
func sansioHrrStageOkP(stage int64) bool {
	return (stage == sansioStageChSent())
}

// Pure guard (Lean-extracted): TLS 1.3 outer record length rlen and u16 header length wlen lie within RFC 8446 bounds.
func sansioRecordLenOkP(rlen int64, wlen int64) bool {
	return ((rlen >= 22) && (rlen <= 16645) && (alWrap((5 + wlen)) == rlen) && (wlen <= maxCiphertext()))
}

// Opt-in mTLS client identity (leaf X.509 DER certificate and 32-byte Ed25519 private seed).
type SansIoClientCred struct {
	CertDer string
	Ed25519Seed string
}

func makeSansioclientcred(certDer string, ed25519Seed string) SansIoClientCred {
	return SansIoClientCred{CertDer: certDer, Ed25519Seed: ed25519Seed}
}

// Hard resource caps aligned with RFC 8446 and os_net_tls_native.
// local
func maxPlaintext() int64 {
	return 16384
}

// local
func maxCiphertext() int64 {
	return 16640
}

// local
func maxTranscript() int64 {
	return 24576
}

// local
func maxHsFrag() int64 {
	return 16384
}

// local
func maxCertChainBytes() int64 {
	return 12288
}

// local
func maxClassicalCerts() int64 {
	return 4
}

// local
func maxPqcCerts() int64 {
	return 2
}

// TLS NamedGroup identifiers (RFC 8446 & draft-ietf-tls-ecdhe-mlkem).
// local
func grpX25519() int64 {
	return 29
}

// local
func grpX25519Mlkem768() int64 {
	return 4588
}

// Client configuration projected from TlsSansIoConfig.
type SansIoCfg struct {
	TlsMode int64
	KexPolicy int64
	Sni string
	Alpn string
	CaDers []string
	Pins []string
	TxRecordLimit int64
}

func makeSansiocfg(tlsMode int64, kexPolicy int64, sni string, alpn string, caDers []string, pins []string, txRecordLimit int64) SansIoCfg {
	return SansIoCfg{TlsMode: tlsMode, KexPolicy: kexPolicy, Sni: sni, Alpn: alpn, CaDers: caDers, Pins: pins, TxRecordLimit: txRecordLimit}
}

// Authenticated server certificate and session facts produced on HANDSHAKE_DONE.
type SansIoPeerInfo struct {
	LeafPubkey string
	CertVerifyPubkey string
	SanDns []string
	SanIp []string
	SanOk bool
	ChainOk bool
	PinOk bool
	KexHybrid bool
	Alpn string
	NotBeforeMs int64
	NotAfterMs int64
	CertCount int64
	CertChainBytes int64
	CertBounds []struct{ Head int64; Tail int64 }
	AeadLimit int64
}

func makeSansiopeerinfo(leafPubkey string, certVerifyPubkey string, sanDns []string, sanIp []string, sanOk bool, chainOk bool, pinOk bool, kexHybrid bool, alpn string, notBeforeMs int64, notAfterMs int64, certCount int64, certChainBytes int64, certBounds []struct{ Head int64; Tail int64 }, aeadLimit int64) SansIoPeerInfo {
	return SansIoPeerInfo{LeafPubkey: leafPubkey, CertVerifyPubkey: certVerifyPubkey, SanDns: sanDns, SanIp: sanIp, SanOk: sanOk, ChainOk: chainOk, PinOk: pinOk, KexHybrid: kexHybrid, Alpn: alpn, NotBeforeMs: notBeforeMs, NotAfterMs: notAfterMs, CertCount: certCount, CertChainBytes: certChainBytes, CertBounds: certBounds, AeadLimit: aeadLimit}
}

// Core affine session context mirroring TlsCryptoCtx + opaque non-secret hs-state + structured HS fragments.
type SansIoCoreCtx struct {
	CtxId int64
	Epoch int64
	TxSeq int64
	RxSeq int64
	AeadLimit int64
	SuiteId int64
	Wiped bool
	SlotHandle int64
	HsState string
	HsFragPieces []string
	HsFragLen int64
}

func makeSansiocorectx(ctxId int64, epoch int64, txSeq int64, rxSeq int64, aeadLimit int64, suiteId int64, wiped bool, slotHandle int64, hsState string, hsFragPieces []string, hsFragLen int64) SansIoCoreCtx {
	return SansIoCoreCtx{CtxId: ctxId, Epoch: epoch, TxSeq: txSeq, RxSeq: rxSeq, AeadLimit: aeadLimit, SuiteId: suiteId, Wiped: wiped, SlotHandle: slotHandle, HsState: hsState, HsFragPieces: hsFragPieces, HsFragLen: hsFragLen}
}

// Decrypted post-handshake application/control event emitted ONLY post-AEAD.
type SansIoAppEv interface {
	isSansIoAppEv()
}

type SansEvNone struct{}

func (SansEvNone) isSansIoAppEv() {}

type SansEvPlaintext struct {
	Data string
}

func (SansEvPlaintext) isSansIoAppEv() {}

type SansEvCloseNotify struct{}

func (SansEvCloseNotify) isSansIoAppEv() {}

type SansEvKeyUpdate struct {
	UpdateReq bool
}

func (SansEvKeyUpdate) isSansIoAppEv() {}

type SansEvFatalAlert struct {
	Desc int64
}

func (SansEvFatalAlert) isSansIoAppEv() {}

// Disjoint affine outcome for every core operation.
type SansIoStep interface {
	isSansIoStep()
}

type SansStepOk struct {
	Ctx SansIoCoreCtx
	OutBytes string
	Ev SansIoAppEv
}

func (SansStepOk) isSansIoStep() {}

type SansStepDone struct {
	Ctx SansIoCoreCtx
	OutBytes string
	Peer SansIoPeerInfo
}

func (SansStepDone) isSansIoStep() {}

type SansStepRetry struct {
	Ctx SansIoCoreCtx
	Code string
}

func (SansStepRetry) isSansIoStep() {}

type SansStepFatal struct {
	CtxId int64
	Code string
}

func (SansStepFatal) isSansIoStep() {}

// Internal unpacked handshake progress blob (zero plaintext secret keys; cr-ctx is "" or "1"||req-ctx).
// Pending encrypted HS fragments are stored as a reversed piece stack (newest first) + exact byte length.
type HsState struct {
	Stage int64
	KexHybrid bool
	HsRxSeq int64
	WrappedSec string
	Transcript string
	FragPieces []string
	FragLen int64
	Alpn string
	CertDers []string
	CvPubkey string
	CrCtx string
}

func makeHsstate(stage int64, kexHybrid bool, hsRxSeq int64, wrappedSec string, transcript string, fragPieces []string, fragLen int64, alpn string, certDers []string, cvPubkey string, crCtx string) HsState {
	return HsState{Stage: stage, KexHybrid: kexHybrid, HsRxSeq: hsRxSeq, WrappedSec: wrappedSec, Transcript: transcript, FragPieces: fragPieces, FragLen: fragLen, Alpn: alpn, CertDers: certDers, CvPubkey: cvPubkey, CrCtx: crCtx}
}

// Unpacked 4-slot SecretSlot handle bag + 2-bit cipher tag (zero secret bytes).
type SlotBag struct {
	Ctag int64
	S0 int64
	S1 int64
	S2 int64
	S3 int64
}

func makeSlotbag(ctag int64, s0 int64, s1 int64, s2 int64, s3 int64) SlotBag {
	return SlotBag{Ctag: ctag, S0: s0, S1: s1, S2: s2, S3: s3}
}

// Append a 16-bit big-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
func pushU16Be(sb Strbuf, v int64) Strbuf {
	var s1 Strbuf = strbufPushByteBang(sb, (alShr(v, 8) & 255)) // !unique
	return strbufPushByteBang(s1, (v & 255))
}

// Append a 24-bit big-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
func pushU24Be(sb Strbuf, v int64) Strbuf {
	var s1 Strbuf = strbufPushByteBang(sb, (alShr(v, 16) & 255)) // !unique
	var s2 Strbuf = strbufPushByteBang(s1, (alShr(v, 8) & 255)) // !unique
	return strbufPushByteBang(s2, (v & 255))
}

// Append a 32-bit big-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
func pushU32Be(sb Strbuf, v int64) Strbuf {
	var s1 Strbuf = strbufPushByteBang(sb, (alShr(v, 24) & 255)) // !unique
	var s2 Strbuf = strbufPushByteBang(s1, (alShr(v, 16) & 255)) // !unique
	var s3 Strbuf = strbufPushByteBang(s2, (alShr(v, 8) & 255)) // !unique
	return strbufPushByteBang(s3, (v & 255))
}

// Append a 16-bit little-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
func pushU16Le(sb Strbuf, v int64) Strbuf {
	var s1 Strbuf = strbufPushByteBang(sb, (v & 255)) // !unique
	return strbufPushByteBang(s1, (alShr(v, 8) & 255))
}

// Append a 64-bit little-endian unsigned integer to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
func pushU64Le(sb Strbuf, v int64) Strbuf {
	var s1 Strbuf = strbufPushByteBang(sb, (v & 255)) // !unique
	var s2 Strbuf = strbufPushByteBang(s1, (alShr(v, 8) & 255)) // !unique
	var s3 Strbuf = strbufPushByteBang(s2, (alShr(v, 16) & 255)) // !unique
	var s4 Strbuf = strbufPushByteBang(s3, (alShr(v, 24) & 255)) // !unique
	var s5 Strbuf = strbufPushByteBang(s4, (alShr(v, 32) & 255)) // !unique
	var s6 Strbuf = strbufPushByteBang(s5, (alShr(v, 40) & 255)) // !unique
	var s7 Strbuf = strbufPushByteBang(s6, (alShr(v, 48) & 255)) // !unique
	return strbufPushByteBang(s7, (alShr(v, 56) & 255))
}

// Decode an unsigned 32-bit big-endian integer from s at offset i.
// local
func u32BeAt(s string, i int64) int64 {
	return (alWrap(alShl(alAt(s, i), 24)) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 16)) | (alWrap(alShl(alAt(s, alWrap((i + 2))), 8)) | alAt(s, alWrap((i + 3))))))
}

// Append a 32-bit length-prefixed byte string to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
func pushLv32(sb Strbuf, s string) Strbuf {
	var s1 Strbuf = pushU32Be(sb, alLen(s)) // !unique
	return strbufPushStrBang(s1, s)
}

// Read one 32-bit length-prefixed byte string from blob at off, returning (value . next-off).
// local
func readLv32(blob string, off int64) *struct{ Head string; Tail int64 } {
	n := alLen(blob)
	if (alWrap((off + 4)) > n) {
		return nil
	} else {
		l := u32BeAt(blob, off)
		st := alWrap((off + 4))
		en := alWrap((st + l))
		if ((l < 0) || (en > n)) {
			return nil
		} else {
			return alCons(alSub(blob, st, en), en)
		}
	}
}

// Append a 64-bit big-endian integer (56-bit SecretSlot handle) to an affine strbuf.
// local
// !unique: sb: !strbuf, -> !strbuf
func pushU64Be(sb Strbuf, v int64) Strbuf {
	return pushU32Be(pushU32Be(sb, alShr(v, 32)), v)
}

// Decode an unsigned 64-bit big-endian integer (56-bit SecretSlot handle) from s at offset i.
// local
func u64BeAt(s string, i int64) int64 {
	hi := u32BeAt(s, i)
	lo := u32BeAt(s, alWrap((i + 4)))
	return (alWrap(alShl(hi, 32)) | lo)
}

// Encode a 34-byte SlotBag header ('R' = READY or 'H' = handshake || ctag || 4 x u64_be handles).
// local
func encodeSlotBag(tagByte int64, b SlotBag) string {
	var sb Strbuf = strbufNew(34) // !unique
	var sb_2 Strbuf = strbufPushByteBang(sb, tagByte) // !unique
	var sb_3 Strbuf = strbufPushByteBang(sb_2, (slotbagCtag(b) & 3)) // !unique
	var sb_4 Strbuf = pushU64Be(sb_3, slotbagS0(b)) // !unique
	var sb_5 Strbuf = pushU64Be(sb_4, slotbagS1(b)) // !unique
	var sb_6 Strbuf = pushU64Be(sb_5, slotbagS2(b)) // !unique
	var sb_7 Strbuf = pushU64Be(sb_6, slotbagS3(b)) // !unique
	return strbufToStr(sb_7)
}

// Decode the 34-byte SlotBag prefix from hs-state when matching expected tag-byte (0 = accept 'R' or 'H').
// local
func decodeSlotBag(s string, wantTag int64) *SlotBag {
	if (alLen(s) < 34) {
		return nil
	} else {
		tb := alAt(s, 0)
		ct := alAt(s, 1)
		if ((ct > 3) ||
			((wantTag == 0) && (!((tb == 82) || (tb == 72)))) ||
			((wantTag > 0) && (!(tb == wantTag)))) {
			return nil
		} else {
			return makeSlotbag(ct, u64BeAt(s, 2), u64BeAt(s, 10), u64BeAt(s, 18), u64BeAt(s, 26))
		}
	}
}

// Map 2-bit cipher tag (1..3) to IANA TLS 1.3 cipher suite ID (4865..4867), else 0.
// local
func ctagToCipher(ctag int64) int64 {
	if (ctag == 1) {
		return sansioCsAes128Gcm()
	} else if (ctag == 2) {
		return sansioCsAes256Gcm()
	} else if (ctag == 3) {
		return sansioCsChacha20()
	} else {
		return 0
	}
}

// Map IANA TLS 1.3 cipher suite ID (4865..4867) to 2-bit cipher tag (1..3), else 0.
// local
func cipherToCtag(cipher int64) int64 {
	if (cipher == sansioCsAes128Gcm()) {
		return 1
	} else if (cipher == sansioCsAes256Gcm()) {
		return 2
	} else if (cipher == sansioCsChacha20()) {
		return 3
	} else {
		return 0
	}
}

// Map IANA cipher suite ID to SecretSlot HKDF hash algorithm ID (1=SHA-256, 2=SHA-384).
// local
func cipherToHalg(cipher int64) int64 {
	if (cipher == sansioCsAes256Gcm()) {
		return 2
	} else {
		return 1
	}
}

// Map IANA cipher suite ID to OsNet suite-id (1=GCM, 2=ChaCha20).
// local
func cipherToSuiteId(cipher int64) int64 {
	if (cipher == sansioCsChacha20()) {
		return sansioSuiteChacha()
	} else {
		return sansioSuiteGcm()
	}
}

// Map IANA cipher suite ID to its per-key AEAD sequence ceiling.
// local
func cipherToAeadLimit(cipher int64) int64 {
	if (cipher == sansioCsChacha20()) {
		return sansioLimitChacha()
	} else {
		return sansioLimitGcm()
	}
}

// Deterministically wipe all four SecretSlot handles in a SlotBag (idempotent on 0/already-wiped).
// local
func wipeSlotBagBang(b SlotBag) bool {
	return pqc.tlsSlotWipeAllBang(slotbagS0(b), slotbagS1(b), slotbagS2(b), slotbagS3(b))
}

// Deterministically wipe every SecretSlot referenced by ctx (bag handles plus primary slot-handle).
func sansioWipeCtxSlotsBang(ctx SansIoCoreCtx) bool {
	sh := sansiocorectxSlotHandle(ctx)
	bag := decodeSlotBag(sansiocorectxHsState(ctx), 0)
	_w1 := func() any { if (!(bag == nil)) { return wipeSlotBagBang(bag) }; return true }()
	_w2 := func() any { if (sh > 0) { return secretSlotWipeBang(sh) }; return nil }()
	return true
}

// Resolve IANA TLS 1.3 cipher suite ID from (suite-id, pair-slot-len) in READY mode (0 if invalid).
// local
func readySlotCipher(suiteId int64, pairLen int64) int64 {
	if ((suiteId == sansioSuiteGcm()) && (pairLen == 64)) {
		return sansioCsAes128Gcm()
	} else if ((suiteId == sansioSuiteGcm()) && (pairLen == 96)) {
		return sansioCsAes256Gcm()
	} else if ((suiteId == sansioSuiteChacha()) && (pairLen == 64)) {
		return sansioCsChacha20()
	} else {
		return 0
	}
}

// Resolve cipher tag (1=AES-128-GCM, 2=AES-256-GCM, 3=ChaCha20) for a live post-Ready ctx, else 0.
// local
func readySlotStag(ctx SansIoCoreCtx) int64 {
	sh := sansiocorectxSlotHandle(ctx)
	if (alTruthy(sansiocorectxWiped(ctx)) ||
		(sansiocorectxEpoch(ctx) < 1) ||
		(!(alEqual(sansiocorectxHsState(ctx), ""))) ||
		(!(sansiocorectxHsFragPieces(ctx) == nil)) ||
		(!(sansiocorectxHsFragLen(ctx) == 0)) ||
		(sh <= 0) ||
		(!alTruthy(secretSlotLiveP(sh)))) {
		return 0
	} else {
		return cipherToCtag(readySlotCipher(sansiocorectxSuiteId(ctx), secretSlotLen(sh)))
	}
}

// True iff ctx is live, post-Ready (epoch >= 1), hs-state == "", and its paired SecretSlot is live.
func sansioCtxSlotsLiveP(ctx SansIoCoreCtx) bool {
	return (readySlotStag(ctx) > 0)
}

// Build a 5-byte RFC 8446 record header + payload (legacy_record_version = 0x0303 or 0x0301 for CH).
func sansioBuildRecord(recType int64, verLo int64, payload string) string {
	plen := alLen(payload)
	var sb Strbuf = strbufNew(alWrap((5 + plen))) // !unique
	var sb_2 Strbuf = strbufPushByteBang(sb, (recType & 255)) // !unique
	var sb_3 Strbuf = strbufPushByteBang(sb_2, 3) // !unique
	var sb_4 Strbuf = strbufPushByteBang(sb_3, (verLo & 255)) // !unique
	var sb_5 Strbuf = pushU16Be(sb_4, plen) // !unique
	var sb_6 Strbuf = strbufPushStrBang(sb_5, payload) // !unique
	return strbufToStr(sb_6)
}

// Build an RFC 8446 Section 7.1 HkdfLabel wire info string for secret-slot-hkdf-expand / -iv12.
func sansioHkdfLabel(outLen int64, label string, context string) string {
	full := alCat("tls13 ", label)
	var sb Strbuf = strbufNew(alWrap((4 + alWrap((alLen(full) + alLen(context)))))) // !unique
	var sb_2 Strbuf = pushU16Be(sb, outLen) // !unique
	var sb_3 Strbuf = strbufPushByteBang(sb_2, alLen(full)) // !unique
	var sb_4 Strbuf = strbufPushStrBang(sb_3, full) // !unique
	var sb_5 Strbuf = strbufPushByteBang(sb_4, alLen(context)) // !unique
	var sb_6 Strbuf = strbufPushStrBang(sb_5, context) // !unique
	return strbufToStr(sb_6)
}

// Compute the 12-byte RFC 8446 Section 5.3 per-record AEAD nonce = iv XOR (0^4 || u64_be(seq)).
func sansioTlsNonce(iv string, seq int64) string {
	var sb Strbuf = strbufNew(12) // !unique
	var sb_2 Strbuf = strbufPushByteBang(sb, alAt(iv, 0)) // !unique
	var sb_3 Strbuf = strbufPushByteBang(sb_2, alAt(iv, 1)) // !unique
	var sb_4 Strbuf = strbufPushByteBang(sb_3, alAt(iv, 2)) // !unique
	var sb_5 Strbuf = strbufPushByteBang(sb_4, alAt(iv, 3)) // !unique
	var sb_6 Strbuf = strbufPushByteBang(sb_5, (alAt(iv, 4) ^ (alShr(seq, 56) & 255))) // !unique
	var sb_7 Strbuf = strbufPushByteBang(sb_6, (alAt(iv, 5) ^ (alShr(seq, 48) & 255))) // !unique
	var sb_8 Strbuf = strbufPushByteBang(sb_7, (alAt(iv, 6) ^ (alShr(seq, 40) & 255))) // !unique
	var sb_9 Strbuf = strbufPushByteBang(sb_8, (alAt(iv, 7) ^ (alShr(seq, 32) & 255))) // !unique
	var sb_10 Strbuf = strbufPushByteBang(sb_9, (alAt(iv, 8) ^ (alShr(seq, 24) & 255))) // !unique
	var sb_11 Strbuf = strbufPushByteBang(sb_10, (alAt(iv, 9) ^ (alShr(seq, 16) & 255))) // !unique
	var sb_12 Strbuf = strbufPushByteBang(sb_11, (alAt(iv, 10) ^ (alShr(seq, 8) & 255))) // !unique
	var sb_13 Strbuf = strbufPushByteBang(sb_12, (alAt(iv, 11) ^ (seq & 255))) // !unique
	return strbufToStr(sb_13)
}

// Strip RFC 8446 Section 5.4 trailing zero padding from decrypted TLSInnerPlaintext; returns (ct . body).
// Branchless constant-time scan over inner[0..i] tracking the rightmost non-zero byte (ict) and its index (pos).
// local
func stripInnerCtLoop(inner string, i int64, found int64, ict int64, pos int64) struct{ Head int64; Tail int64 } {
	if (i < 0) {
		return struct{ Head int64; Tail int64 }{Head: ict, Tail: pos}
	} else {
		b := alAt(inner, i)
		nzM := alShr((b | alWrap((0 - b))), 60)
		take := ((found ^ -1) & nzM)
		nfound := (found | take)
		nict := ((take & b) | ((take ^ -1) & ict))
		npos := ((take & i) | ((take ^ -1) & pos))
		return stripInnerCtLoop(inner, alWrap((i - 1)), nfound, nict, npos)
	}
}

// Strictly constant-time RFC 8446 Section 5.4 trailing-zero strip returning (ict . body-len),
// or (0 . 0) for empty/all-zero inner plaintext (zero secret-dependent branches; CT-taint audited).
func sansioStripInnerCt(inner string) struct{ Head int64; Tail int64 } {
	n := alLen(inner)
	if (n <= 0) {
		return struct{ Head int64; Tail int64 }{Head: 0, Tail: 0}
	} else {
		return stripInnerCtLoop(inner, alWrap((n - 1)), 0, 0, 0)
	}
}

// Parse decrypted TLSInnerPlaintext into (content-type . body) or nil if empty/all-zero.
// local
func stripInner(inner string) *struct{ Head int64; Tail string } {
	p := sansioStripInnerCt(inner)
	if (alHead(p) == 0) {
		return nil
	} else {
		return alCons(alHead(p), alSub(inner, 0, alTail(p)))
	}
}

// Derive a deterministic positive 52-bit session ctx-id from seed32 (zero secret exposure).
// local
func seedToCtxId(seed32 string) int64 {
	d := sha256(alCat("AOS-TLS13-CTXID-V1", seed32))
	lo := u32BeAt(d, 0)
	hi := (u32BeAt(d, 4) & 1048575)
	v := (alWrap(alShl(hi, 32)) | lo)
	if (v <= 0) {
		return 1
	} else {
		return v
	}
}

// Serialize list of certificate DER blobs as u16_be(count) || lv32(der_0) || ...
// local
// !unique: sb: !strbuf
func encodeDerListLoop(ders []string, sb Strbuf) string {
	if (ders == nil) {
		return strbufToStr(sb)
	} else {
		return encodeDerListLoop(alTail(ders), pushLv32(sb, alHead(ders)))
	}
}

// Serialize list of certificate DER blobs into one length-prefixed binary blob.
// local
func encodeDerList(ders []string) string {
	return encodeDerListLoop(ders, pushU16Be(strbufNew(64), alLen(ders)))
}

// Decode count length-prefixed DER blobs from blob starting at off.
// local
func decodeDerListLoop(blob string, off int64, rem int64, acc []string) r.Result[[]string, string] {
	if (rem <= 0) {
		if (off == alLen(blob)) {
			return r.ok(reverse(acc))
		} else {
			return r.err("ERR_STATE")
		}
	} else {
		pr := readLv32(blob, off)
		if (pr == nil) {
			return r.err("ERR_STATE")
		} else {
			return decodeDerListLoop(blob, alTail(pr), alWrap((rem - 1)), alCons(alHead(pr), acc))
		}
	}
}

// Decode an encoded DER certificate list blob.
// local
func decodeDerList(blob string) r.Result[[]string, string] {
	if (alLen(blob) < 2) {
		return r.err("ERR_STATE")
	} else {
		return decodeDerListLoop(blob, 2, tc.u16BeAt(blob, 0), nil)
	}
}

// Encode non-secret HsState into an opaque binary string stored on TlsCryptoCtx during handshake;
// live pending fragments stay structured on SansIoCoreCtx.hs-frag-pieces (embedded frag-buf stays empty).
// local
func encodeHsState(hs HsState) string {
	cdBlob := encodeDerList(hsstateCertDers(hs))
	var sb Strbuf = strbufNew(256) // !unique
	var sb_2 Strbuf = strbufPushByteBang(sb, hsstateStage(hs)) // !unique
	var sb_3 Strbuf = strbufPushByteBang(
		sb_2,
		func() any { if alTruthy(hsstateKexHybrid(hs)) { return 1 }; return 0 }(),
	) // !unique
	var sb_4 Strbuf = pushU32Be(sb_3, hsstateHsRxSeq(hs)) // !unique
	var sb_5 Strbuf = pushLv32(sb_4, hsstateWrappedSec(hs)) // !unique
	var sb_6 Strbuf = pushLv32(sb_5, hsstateTranscript(hs)) // !unique
	var sb_7 Strbuf = pushU32Be(sb_6, 0) // !unique
	var sb_8 Strbuf = pushLv32(sb_7, hsstateAlpn(hs)) // !unique
	var sb_9 Strbuf = pushLv32(sb_8, cdBlob) // !unique
	var sb_10 Strbuf = pushLv32(sb_9, hsstateCvPubkey(hs)) // !unique
	var sb_11 Strbuf = pushLv32(sb_10, hsstateCrCtx(hs)) // !unique
	return strbufToStr(sb_11)
}

// Encode 34-byte 'H' SlotBag + non-secret HsState into opaque hs-state string.
// local
func encodeHsBlob(bag SlotBag, hs HsState) string {
	return alCat(encodeSlotBag(72, bag), encodeHsState(hs))
}

// Decode opaque binary HsState string; returns nil on any truncation or framing error.
// local
func decodeHsState(s string) *HsState {
	if (alLen(s) < 6) {
		return nil
	} else {
		stage := alAt(s, 0)
		hyb := (alAt(s, 1) == 1)
		rxSeq := u32BeAt(s, 2)
		p1 := readLv32(s, 6)
		p2 := func() any { if (p1 == nil) { return nil }; return readLv32(s, alTail(p1)) }()
		p3 := func() any { if (p2 == nil) { return nil }; return readLv32(s, alTail(p2)) }()
		p4 := func() any { if (p3 == nil) { return nil }; return readLv32(s, alTail(p3)) }()
		p5 := func() any { if (p4 == nil) { return nil }; return readLv32(s, alTail(p4)) }()
		p6 := func() any { if (p5 == nil) { return nil }; return readLv32(s, alTail(p5)) }()
		p7 := func() any { if (p6 == nil) { return nil }; return readLv32(s, alTail(p6)) }()
		if ((p1 == nil) ||
			(p2 == nil) ||
			(p3 == nil) ||
			(p4 == nil) ||
			(p5 == nil) ||
			(p6 == nil) ||
			(p7 == nil) ||
			(!(alTail(p7) == alLen(s)))) {
			return nil
		} else {
			_ = decodeDerList(alHead(p5))
			if false {
				return nil
			}
			if false {
				fl := alLen(alHead(p3))
				return makeHsstate(
					stage,
					hyb,
					rxSeq,
					alHead(p1),
					alHead(p2),
					func() any { if (fl == 0) { return nil }; return []any{alHead(p3)} }(),
					fl,
					alHead(p4),
					ders,
					alHead(p6),
					alHead(p7),
				)
			}
			panic("non-exhaustive")
		}
	}
}

// Decode 34-byte 'H' SlotBag + HsState from ctx.hs-state; returns nil on any error.
// local
func decodeHsBlob(s string) *struct{ Head SlotBag; Tail HsState } {
	bag := decodeSlotBag(s, 72)
	if (bag == nil) {
		return nil
	} else {
		hs := decodeHsState(alSub(s, 34, alLen(s)))
		if (hs == nil) {
			return nil
		} else {
			return alCons(bag, hs)
		}
	}
}

// Wrap a 4-byte RFC 8446 Handshake header (msg_type || u24_be(len)) around body.
// local
func hsMsg(typ int64, body string) string {
	var sb Strbuf = strbufNew(alWrap((4 + alLen(body)))) // !unique
	var sb_2 Strbuf = strbufPushByteBang(sb, (typ & 255)) // !unique
	var sb_3 Strbuf = pushU24Be(sb_2, alLen(body)) // !unique
	var sb_4 Strbuf = strbufPushStrBang(sb_3, body) // !unique
	return strbufToStr(sb_4)
}

// Encode one TLS extension (u16_be(ext_type) || u16_be(len(body)) || body).
// local
func tlsExt(typ int64, body string) string {
	var sb Strbuf = strbufNew(alWrap((4 + alLen(body)))) // !unique
	var sb_2 Strbuf = pushU16Be(sb, typ) // !unique
	var sb_3 Strbuf = pushU16Be(sb_2, alLen(body)) // !unique
	var sb_4 Strbuf = strbufPushStrBang(sb_3, body) // !unique
	return strbufToStr(sb_4)
}

// True iff sni is non-empty and is a DNS hostname (not an IPv4/IPv6 literal, RFC 6066 §3).
// local
func sniIsDnsP(sni string) bool {
	if (alLen(sni) == 0) {
		return nil
	} else {
		_ = xext.x509ParseIpBytes(sni)
		if false {
			return nil
		}
		if false {
			return true
		}
		panic("non-exhaustive")
	}
}

// Build server_name (0x0000) extension for DNS hostname sni, or "" for empty/IP literal.
// local
func buildSniExt(sni string) string {
	if (!alTruthy(sniIsDnsP(sni))) {
		return ""
	} else {
		hl := alLen(sni)
		var sb Strbuf = strbufNew(alWrap((5 + hl))) // !unique
		var sb_2 Strbuf = pushU16Be(sb, alWrap((3 + hl))) // !unique
		var sb_3 Strbuf = strbufPushByteBang(sb_2, 0) // !unique
		var sb_4 Strbuf = pushU16Be(sb_3, hl) // !unique
		var sb_5 Strbuf = strbufPushStrBang(sb_4, sni) // !unique
		return tlsExt(0, strbufToStr(sb_5))
	}
}

// Build ALPN (0x0010) extension offering one protocol name, or "" when alpn is empty.
// local
func buildAlpnExt(alpn string) string {
	al := alLen(alpn)
	if ((al <= 0) || (al > 255)) {
		return ""
	} else {
		var sb Strbuf = strbufNew(alWrap((3 + al))) // !unique
		var sb_2 Strbuf = pushU16Be(sb, alWrap((1 + al))) // !unique
		var sb_3 Strbuf = strbufPushByteBang(sb_2, al) // !unique
		var sb_4 Strbuf = strbufPushStrBang(sb_3, alpn) // !unique
		return tlsExt(16, strbufToStr(sb_4))
	}
}

// Build signature_algorithms (0x000d) extension covering Ed25519, ECDSA, RSA-PSS, and ML-DSA.
// local
func buildSigalgsExt() string {
	var sb Strbuf = strbufNew(22) // !unique
	var sb_2 Strbuf = pushU16Be(sb, 20) // !unique
	var sb_3 Strbuf = pushU16Be(sb_2, 2055) // !unique
	var sb_4 Strbuf = pushU16Be(sb_3, 1027) // !unique
	var sb_5 Strbuf = pushU16Be(sb_4, 1283) // !unique
	var sb_6 Strbuf = pushU16Be(sb_5, 1539) // !unique
	var sb_7 Strbuf = pushU16Be(sb_6, 2052) // !unique
	var sb_8 Strbuf = pushU16Be(sb_7, 2053) // !unique
	var sb_9 Strbuf = pushU16Be(sb_8, 2054) // !unique
	var sb_10 Strbuf = pushU16Be(sb_9, 2308) // !unique
	var sb_11 Strbuf = pushU16Be(sb_10, 2309) // !unique
	var sb_12 Strbuf = pushU16Be(sb_11, 2310) // !unique
	return tlsExt(13, strbufToStr(sb_12))
}

// Encode one KeyShareEntry (u16_be(group) || u16_be(len) || key_exchange).
// local
func encodeKeyShareEntry(grp int64, share string) string {
	var sb Strbuf = strbufNew(alWrap((4 + alLen(share)))) // !unique
	var sb_2 Strbuf = pushU16Be(sb, grp) // !unique
	var sb_3 Strbuf = pushU16Be(sb_2, alLen(share)) // !unique
	var sb_4 Strbuf = strbufPushStrBang(sb_3, share) // !unique
	return strbufToStr(sb_4)
}

// Build RFC 8446 ClientHello (CH1 when sel-grp == 0; HRR CH2 with sel-grp key share & optional cookie).
// kex-policy: 0 = hybrid-preferred (X25519MLKEM768 + X25519), 1 = hybrid-only, 2 = classic X25519-only.
// local
func buildClientHelloOpts(chRand string, hybShare string, xShare string, kexPolicy int64, sni string, alpn string, selGrp int64, cookie string) string {
	groupsBody := func() any {
		if (kexPolicy == 1) {
			return alCat(tc.bytesU16Be(2), tc.bytesU16Be(grpX25519Mlkem768()))
		} else if (kexPolicy == 2) {
			return alCat(tc.bytesU16Be(2), tc.bytesU16Be(grpX25519()))
		} else {
			return alCat(tc.bytesU16Be(4), alCat(tc.bytesU16Be(grpX25519Mlkem768()), tc.bytesU16Be(grpX25519())))
		}
	}()
	ksEntries := func() any {
		if ((selGrp == grpX25519()) || (kexPolicy == 2)) {
			return encodeKeyShareEntry(grpX25519(), xShare)
		} else if ((selGrp == grpX25519Mlkem768()) || (kexPolicy == 1)) {
			return encodeKeyShareEntry(grpX25519Mlkem768(), hybShare)
		} else {
			return alCat(encodeKeyShareEntry(grpX25519Mlkem768(), hybShare), encodeKeyShareEntry(grpX25519(), xShare))
		}
	}()
	ksBody := alCat(tc.bytesU16Be(alLen(ksEntries)), ksEntries)
	ckExt := func() any { if (alLen(cookie) == 0) { return "" }; return tlsExt(44, alCat(tc.bytesU16Be(alLen(cookie)), cookie)) }()
	svBody := alCat(bytesByte(2), alCat(bytesByte(3), bytesByte(4)))
	exts := alCat(buildSniExt(sni), alCat(tlsExt(43, svBody), alCat(tlsExt(10, groupsBody), alCat(tlsExt(51, ksBody), alCat(ckExt, alCat(buildSigalgsExt(), buildAlpnExt(alpn)))))))
	var sb Strbuf = strbufNew(alWrap((64 + alLen(exts)))) // !unique
	var sb_2 Strbuf = strbufPushByteBang(sb, 3) // !unique
	var sb_3 Strbuf = strbufPushByteBang(sb_2, 3) // !unique
	var sb_4 Strbuf = strbufPushStrBang(sb_3, chRand) // !unique
	var sb_5 Strbuf = strbufPushByteBang(sb_4, 0) // !unique
	var sb_6 Strbuf = pushU16Be(sb_5, 6) // !unique
	var sb_7 Strbuf = pushU16Be(sb_6, sansioCsAes128Gcm()) // !unique
	var sb_8 Strbuf = pushU16Be(sb_7, sansioCsAes256Gcm()) // !unique
	var sb_9 Strbuf = pushU16Be(sb_8, sansioCsChacha20()) // !unique
	var sb_10 Strbuf = strbufPushByteBang(sb_9, 1) // !unique
	var sb_11 Strbuf = strbufPushByteBang(sb_10, 0) // !unique
	var sb_12 Strbuf = pushU16Be(sb_11, alLen(exts)) // !unique
	var sb_13 Strbuf = strbufPushStrBang(sb_12, exts) // !unique
	return hsMsg(1, strbufToStr(sb_13))
}

// Build an RFC 8446 ClientHello handshake message offering TLS 1.3 only, X25519MLKEM768 (+ X25519 if classic allowed).
// local
func buildClientHello(chRand string, hybShare string, xShare string, kexPolicy int64, sni string, alpn string) string {
	return buildClientHelloOpts(chRand, hybShare, xShare, kexPolicy, sni, alpn, 0, "")
}

// Parse a length-prefixed TLS extension block starting at off into a map (rejects duplicates/truncation).
// local
func parseExtsLoop(s string, pos int64, end int64, acc map[int64]string) *map[int64]string {
	if (pos == end) {
		return acc
	} else if (alWrap((pos + 4)) > end) {
		return nil
	} else {
		et := tc.u16BeAt(s, pos)
		el := tc.u16BeAt(s, alWrap((pos + 2)))
		vs := alWrap((pos + 4))
		ve := alWrap((vs + el))
		if ((ve > end) || alHas(acc, et)) {
			return nil
		} else {
			return parseExtsLoop(s, ve, end, alPut(acc, et, alSub(s, vs, ve)))
		}
	}
}

// Parse u16_be(ext_len) || extensions filling exact remainder of s from off to len(s).
// local
func parseExtsExact(s string, off int64) *map[int64]string {
	n := alLen(s)
	if (alWrap((off + 2)) > n) {
		return nil
	} else {
		el := tc.u16BeAt(s, off)
		st := alWrap((off + 2))
		en := alWrap((st + el))
		if (!(en == n)) {
			return nil
		} else {
			return parseExtsLoop(s, st, en, map[any]any{})
		}
	}
}

// RFC 8446 Section 4.1.3 HelloRetryRequest special server_random sentinel = SHA-256("HelloRetryRequest").
// local
func hrrMagicRandom() string {
	return tc.tlsHash(32, "HelloRetryRequest")
}

// True iff server_random carries RFC 8446 Section 4.1.3 HRR magic or TLS 1.1/1.2 downgrade sentinel.
// local
func serverRandomBadP(rnd string) bool {
	return ((!(alLen(rnd) == 32)) ||
		alEqual(rnd, hrrMagicRandom()) ||
		(alEqual(alSub(rnd, 24, 31), "DOWNGRD") && ((alAt(rnd, 31) == 0) || (alAt(rnd, 31) == 1))))
}

// Parsed HelloRetryRequest fields (cipher, optional selected-group or 0, optional cookie or "").
type ParsedHrr struct {
	Cipher int64
	Group int64
	Cookie string
}

func makeParsedhrr(cipher int64, group int64, cookie string) ParsedHrr {
	return ParsedHrr{Cipher: cipher, Group: group, Cookie: cookie}
}

// Parse and validate an RFC 8446 Section 4.1.4 HelloRetryRequest against kex-policy, or nil.
// local
func parseHrr(msg string, kexPolicy int64) *ParsedHrr {
	n := alLen(msg)
	if ((n < 42) ||
		(!(alAt(msg, 0) == 2)) ||
		(!(alWrap((4 + tc.u24BeAt(msg, 1))) == n)) ||
		(!(alAt(msg, 4) == 3)) ||
		(!(alAt(msg, 5) == 3))) {
		return nil
	} else {
		rnd := alSub(msg, 6, 38)
		sidLen := alAt(msg, 38)
		csOff := alWrap((39 + sidLen))
		if ((!(alEqual(rnd, hrrMagicRandom()))) || (!(sidLen == 0)) || (alWrap((csOff + 3)) > n)) {
			return nil
		} else {
			cipher := tc.u16BeAt(msg, csOff)
			comp := alAt(msg, alWrap((csOff + 2)))
			exts := parseExtsExact(msg, alWrap((csOff + 3)))
			if ((!(comp == 0)) || (cipherToCtag(cipher) == 0) || (exts == nil) || (!(alHas(exts, 43)))) {
				return nil
			} else {
				sv := alGet(exts, 43)
				hasKs := alHas(exts, 51)
				hasCk := alHas(exts, 44)
				expN := alWrap((1 + alWrap((func() any { if alTruthy(hasKs) { return 1 }; return 0 }() + func() any { if alTruthy(hasCk) { return 1 }; return 0 }()))))
				svOk := ((alLen(sv) == 2) && (alAt(sv, 0) == 3) && (alAt(sv, 1) == 4))
				grp := func() any {
					if alTruthy(hasKs) {
						ks := alGet(exts, 51)
						if (alLen(ks) == 2) {
							return tc.u16BeAt(ks, 0)
						} else {
							return -1
						}
					} else {
						return 0
					}
				}()
				grpOk := ((grp == 0) ||
					((!(kexPolicy == 2)) && (grp == grpX25519Mlkem768())) ||
					((!(kexPolicy == 1)) && (grp == grpX25519())))
				ck := func() any {
					if alTruthy(hasCk) {
						cb := alGet(exts, 44)
						if ((alLen(cb) >= 3) && (alWrap((2 + tc.u16BeAt(cb, 0))) == alLen(cb))) {
							return alSub(cb, 2, alLen(cb))
						} else {
							return nil
						}
					} else {
						return ""
					}
				}()
				if ((!alTruthy(svOk)) ||
					(!alTruthy(grpOk)) ||
					(ck == nil) ||
					(!(alLen(exts) == expN)) ||
					((!alTruthy(hasKs)) && (!alTruthy(hasCk)))) {
					return nil
				} else {
					return makeParsedhrr(cipher, grp, ck)
				}
			}
		}
	}
}

// Parse RFC 8446 Section 4.3.2 CertificateRequest (msg_type = 13), returning (ctx . offers-ed25519) or nil.
// local
func parseCertReq(msg string) *struct{ Head string; Tail bool } {
	n := alLen(msg)
	if ((n < 7) || (!(alAt(msg, 0) == 13)) || (!(alWrap((4 + tc.u24BeAt(msg, 1))) == n))) {
		return nil
	} else {
		clen := alAt(msg, 4)
		eoff := alWrap((5 + clen))
		if (alWrap((eoff + 2)) > n) {
			return nil
		} else {
			exts := parseExtsExact(msg, eoff)
			if ((exts == nil) || (!(alHas(exts, 13)))) {
				return nil
			} else {
				sa := alGet(exts, 13)
				sal := alLen(sa)
				if ((sal < 4) || (!(alWrap((2 + tc.u16BeAt(sa, 0))) == sal)) || (!((sal & 1) == 0))) {
					return nil
				} else {
					return alCons(alSub(msg, 5, eoff), u16ListHasP(sa, 2, sal, 2055))
				}
			}
		}
	}
}

// True iff big-endian u16 array s[i..end) contains target.
// local
func u16ListHasP(s string, i int64, end int64, target int64) bool {
	if (i >= end) {
		return nil
	} else if (tc.u16BeAt(s, i) == target) {
		return true
	} else {
		return u16ListHasP(s, alWrap((i + 2)), end, target)
	}
}

// Parsed ServerHello fields (cipher, named-group, peer key_exchange bytes).
type ParsedSH struct {
	Cipher int64
	Group int64
	Share string
}

func makeParsedsh(cipher int64, group int64, share string) ParsedSH {
	return ParsedSH{Cipher: cipher, Group: group, Share: share}
}

// Parse and strictly validate an RFC 8446 ServerHello handshake message against kex-policy.
// local
func parseServerHello(msg string, kexPolicy int64) *ParsedSH {
	n := alLen(msg)
	if ((n < 42) ||
		(!(alAt(msg, 0) == 2)) ||
		(!(alWrap((4 + tc.u24BeAt(msg, 1))) == n)) ||
		(!(alAt(msg, 4) == 3)) ||
		(!(alAt(msg, 5) == 3))) {
		return nil
	} else {
		rnd := alSub(msg, 6, 38)
		sidLen := alAt(msg, 38)
		csOff := alWrap((39 + sidLen))
		if (alTruthy(serverRandomBadP(rnd)) || (!(sidLen == 0)) || (alWrap((csOff + 3)) > n)) {
			return nil
		} else {
			cipher := tc.u16BeAt(msg, csOff)
			comp := alAt(msg, alWrap((csOff + 2)))
			exts := parseExtsExact(msg, alWrap((csOff + 3)))
			if ((!(comp == 0)) ||
				(cipherToCtag(cipher) == 0) ||
				(exts == nil) ||
				(!(alLen(exts) == 2)) ||
				(!(alHas(exts, 43))) ||
				(!(alHas(exts, 51)))) {
				return nil
			} else {
				sv := alGet(exts, 43)
				ks := alGet(exts, 51)
				if ((!(alLen(sv) == 2)) || (!(alAt(sv, 0) == 3)) || (!(alAt(sv, 1) == 4)) || (alLen(ks) < 4)) {
					return nil
				} else {
					grp := tc.u16BeAt(ks, 0)
					klen := tc.u16BeAt(ks, 2)
					share := func() any { if (alWrap((4 + klen)) == alLen(ks)) { return alSub(ks, 4, alLen(ks)) }; return "" }()
					if ((!(kexPolicy == 2)) &&
						(grp == grpX25519Mlkem768()) &&
						(klen == 1120) &&
						(alLen(share) == 1120)) {
						return makeParsedsh(cipher, grp, share)
					} else if ((!(kexPolicy == 1)) && (grp == grpX25519()) && (klen == 32) && (alLen(share) == 32)) {
						return makeParsedsh(cipher, grp, share)
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Parse EncryptedExtensions (msg_type = 8), returning selected ALPN ("" when absent) or nil on violation.
// local
func parseEncryptedExts(msg string, offeredAlpn string) *string {
	n := alLen(msg)
	if ((n < 6) || (!(alAt(msg, 0) == 8)) || (!(alWrap((4 + tc.u24BeAt(msg, 1))) == n))) {
		return nil
	} else {
		exts := parseExtsExact(msg, 4)
		if (exts == nil) {
			return nil
		} else {
			hasSni := alHas(exts, 0)
			hasGrp := alHas(exts, 10)
			hasAlpn := alHas(exts, 16)
			expectedN := alWrap((func() any { if alTruthy(hasSni) { return 1 }; return 0 }() + alWrap((func() any { if alTruthy(hasGrp) { return 1 }; return 0 }() + func() any { if alTruthy(hasAlpn) { return 1 }; return 0 }()))))
			sniOk := ((!alTruthy(hasSni)) || alEqual(alGet(exts, 0), ""))
			grpOk := alOr(
				(!alTruthy(hasGrp)),
				func() any {
					return func() any {
						g := alGet(exts, 10)
						gl := alLen(g)
						return ((gl >= 4) && ((gl & 1) == 0) && (tc.u16BeAt(g, 0) == alWrap((gl - 2))))
					}()
				},
			)
			if ((!(alLen(exts) == expectedN)) || (!alTruthy(sniOk)) || (!alTruthy(grpOk))) {
				return nil
			} else if (!alTruthy(hasAlpn)) {
				return ""
			} else {
				ab := alGet(exts, 16)
				an := alLen(ab)
				if ((an < 4) || (!(tc.u16BeAt(ab, 0) == alWrap((an - 2))))) {
					return nil
				} else {
					nl := alAt(ab, 2)
					if ((nl <= 0) || (!(alWrap((3 + nl)) == an))) {
						return nil
					} else {
						sel := alSub(ab, 3, an)
						if ((alLen(offeredAlpn) > 0) && alEqual(sel, offeredAlpn)) {
							return sel
						} else {
							panic("non-exhaustive")
						}
					}
				}
			}
		}
	}
}

// Parse RFC 8446 Section 4.4.2 certificate_list entries, enforcing count, byte cap, and empty cert exts.
// local
func parseCertEntries(s string, pos int64, end int64, cnt int64, tot int64, acc []string) *[]string {
	if (pos == end) {
		if (acc == nil) {
			return nil
		} else {
			return reverse(acc)
		}
	} else if ((cnt >= maxClassicalCerts()) || (alWrap((pos + 3)) > end)) {
		return nil
	} else {
		clen := tc.u24BeAt(s, pos)
		cs := alWrap((pos + 3))
		ce := alWrap((cs + clen))
		if ((clen <= 0) || (alWrap((ce + 2)) > end) || (alWrap((tot + clen)) > maxCertChainBytes())) {
			return nil
		} else {
			extLen := tc.u16BeAt(s, ce)
			if (!(extLen == 0)) {
				return nil
			} else {
				return parseCertEntries(
					s,
					alWrap((ce + 2)),
					end,
					alWrap((cnt + 1)),
					alWrap((tot + clen)),
					alCons(alSub(s, cs, ce), acc),
				)
			}
		}
	}
}

// Parse an RFC 8446 Certificate message (msg_type = 11), returning non-empty DER list or nil.
// local
func parseCertMsg(msg string) *[]string {
	n := alLen(msg)
	if ((n < 8) ||
		(!(alAt(msg, 0) == 11)) ||
		(!(alWrap((4 + tc.u24BeAt(msg, 1))) == n)) ||
		(!(alAt(msg, 4) == 0))) {
		return nil
	} else {
		listLen := tc.u24BeAt(msg, 5)
		if ((listLen <= 0) || (!(alWrap((8 + listLen)) == n))) {
			return nil
		} else {
			return parseCertEntries(msg, 8, n, 0, 0, nil)
		}
	}
}

// Parse an RFC 8446 CertificateVerify message (msg_type = 15), returning (scheme . sig) or nil.
// local
func parseCertVerifyMsg(msg string) *struct{ Head int64; Tail string } {
	n := alLen(msg)
	if ((n < 8) || (!(alAt(msg, 0) == 15)) || (!(alWrap((4 + tc.u24BeAt(msg, 1))) == n))) {
		return nil
	} else {
		scheme := tc.u16BeAt(msg, 4)
		slen := tc.u16BeAt(msg, 6)
		if ((slen <= 0) || (!(alWrap((8 + slen)) == n))) {
			return nil
		} else {
			return alCons(scheme, alSub(msg, 8, n))
		}
	}
}

// Convert a positive BigInt RSA modulus to canonical big-endian bytes of exact width ceil(bits/8).
// local
func rsaModulusBytes(n AlInt, bits int64) *string {
	w := alShr(alWrap((bits + 7)), 3)
	if (w <= 0) {
		return nil
	} else {
		_ = xc.uintToBytesBe(n, w)
		if false {
			return b
		}
		if false {
			return nil
		}
		panic("non-exhaustive")
	}
}

// Extract canonical AOSN1-PK-V1 (kind-str, raw-key-bytes, exponent) from an X509PublicKey.
// local
func spkiPinTuple(pub xext.X509publickey) *[]any {
	_ = pub
	if false {
		if (alLen(k) == 32) {
			return []any{"ed25519", k, 0}
		} else {
			panic("non-exhaustive")
		}
	}
	if false {
		if (alEq(curve, alSym("p256")) && (alLen(pt) == 65)) {
			return []any{"p256", pt, 0}
		} else {
			panic("non-exhaustive")
		}
	}
	if false {
		if ((e < 3) || (e > 4294967295)) {
			return nil
		} else {
			ei := alInt(f64(e))
			nb := rsaModulusBytes(n, bits)
			if ((nb == nil) || ((ei & 1) == 0)) {
				return nil
			} else {
				return []any{"rsa", nb, ei}
			}
		}
	}
	if false {
		if ((e < 3) || (e > 4294967295)) {
			return nil
		} else {
			ei := alInt(f64(e))
			nb := rsaModulusBytes(n, bits)
			if ((nb == nil) || ((ei & 1) == 0)) {
				return nil
			} else {
				return []any{"rsa", nb, ei}
			}
		}
	}
	if false {
		ks := func() any {
			if (lvl == 44) {
				return "mldsa44"
			} else if (lvl == 65) {
				return "mldsa65"
			} else if (lvl == 87) {
				return "mldsa87"
			} else {
				return ""
			}
		}()
		if ((alLen(ks) > 0) && (alLen(k) == xpqc.mldsaPkLen(lvl))) {
			return []any{ks, k, 0}
		} else {
			panic("non-exhaustive")
		}
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
}

// Compute exact AOSN1-PK-V1 32-byte key pin matching os_net_tls_host:
// SHA-256("AOSN1-PK-V1" || u16_le(len(kind)) || kind || u16_le(len(key)) || key || u64_le(exp)).
func sansioX509PubkeyPin(pub xext.X509publickey) r.Result[string, string] {
	tup := spkiPinTuple(pub)
	if (tup == nil) {
		return r.err("ERR_ARG")
	} else {
		ks := alAt(tup, 0)
		kb := alAt(tup, 1)
		exp := alAt(tup, 2)
		var sb Strbuf = strbufNew(alWrap((23 + alWrap((alLen(ks) + alLen(kb)))))) // !unique
		var sb_2 Strbuf = strbufPushStrBang(sb, "AOSN1-PK-V1") // !unique
		var sb_3 Strbuf = pushU16Le(sb_2, alLen(ks)) // !unique
		var sb_4 Strbuf = strbufPushStrBang(sb_3, ks) // !unique
		var sb_5 Strbuf = pushU16Le(sb_4, alLen(kb)) // !unique
		var sb_6 Strbuf = strbufPushStrBang(sb_5, kb) // !unique
		var sb_7 Strbuf = pushU64Le(sb_6, exp) // !unique
		return r.ok(sha256(strbufToStr(sb_7)))
	}
}

// Return non-empty canonical leaf public key bytes for K15 consistency checks.
// local
func spkiCanonicalBytes(pub xext.X509publickey) string {
	_ = pub
	if false {
		return k
	}
	if false {
		return pt
	}
	if false {
		nb := rsaModulusBytes(n, bits)
		if (nb == nil) {
			return ""
		} else {
			return nb
		}
	}
	if false {
		nb := rsaModulusBytes(n, bits)
		if (nb == nil) {
			return ""
		} else {
			return nb
		}
	}
	if false {
		return k
	}
	if false {
		return ""
	}
	panic("non-exhaustive")
}

// Check whether 32-byte pin matches any 32-byte entry in pins using constant-time equality.
// local
func pinMatchesAnyP(pin string, pins []string) bool {
	if (pins == nil) {
		return nil
	} else if ((alLen(pin) == 32) && (alLen(alHead(pins)) == 32) && alTruthy(tc.bytesCtEq(pin, alHead(pins)))) {
		return true
	} else {
		return pinMatchesAnyP(pin, alTail(pins))
	}
}

// Verify RFC 8446 Section 4.4.3 server CertificateVerify signature with strict key-type & curve binding.
// local
func verifyServerCv(scheme int64, sig string, pub xext.X509publickey, thCert string) bool {
	cvMsg := alCat("                                                                ", alCat("TLS 1.3, server CertificateVerify", alCat(bytesByte(0), thCert)))
	salg := func() any {
		if (scheme == 2055) {
			return xext.makeSigalg("", alSym("ed25519"), nil)
		} else if (scheme == 1027) {
			return xext.makeSigalg("", alSym("ecdsa-sha256"), nil)
		} else if (scheme == 1283) {
			return xext.makeSigalg("", alSym("ecdsa-sha384"), nil)
		} else if (scheme == 1539) {
			return xext.makeSigalg("", alSym("ecdsa-sha512"), nil)
		} else if (scheme == 2052) {
			return xext.makeSigalg("", alSym("rsa-pss"), xext.makePssparams(alSym("sha256"), alSym("sha256"), 32))
		} else if (scheme == 2053) {
			return xext.makeSigalg("", alSym("rsa-pss"), xext.makePssparams(alSym("sha384"), alSym("sha384"), 48))
		} else if (scheme == 2054) {
			return xext.makeSigalg("", alSym("rsa-pss"), xext.makePssparams(alSym("sha512"), alSym("sha512"), 64))
		} else if (scheme == 2308) {
			return xext.makeSigalg("", alSym("mldsa44"), nil)
		} else if (scheme == 2309) {
			return xext.makeSigalg("", alSym("mldsa65"), nil)
		} else if (scheme == 2310) {
			return xext.makeSigalg("", alSym("mldsa87"), nil)
		} else {
			return nil
		}
	}()
	curveOk := func() any {
		_ = pub
		if false {
			if (scheme == 1027) {
				return alEq(curve, alSym("p256"))
			} else if (scheme == 1283) {
				return alEq(curve, alSym("p384"))
			} else if (scheme == 1539) {
				return alEq(curve, alSym("p521"))
			} else {
				return nil
			}
		}
		return true
	}()
	if ((salg == nil) || (!alTruthy(curveOk))) {
		return nil
	} else {
		_ = xver.x509VerifySignature(cvMsg, salg, sig, pub, 2048, nil)
		if false {
			return ok
		}
		if false {
			return nil
		}
		panic("non-exhaustive")
	}
}

// Parse a list of raw DER certificates strictly via lib/x509.aln, capping Unix timestamps at RFC 5280 year 9999.
// local
func parseDerCertsLoop(ders []string, acc []xext.X509cert) P {
	result := func() P {
		if (ders == nil) {
			return reverse(acc)
		} else {
			_ = x509.x509ParseDer(alHead(ders))
			if false {
				return nil
			}
			if false {
				nb := xext.x509certNotBeforeUnix(cert)
				na := xext.x509certNotAfterUnix(cert)
				if ((nb < 0) || (na < 0) || (nb > na) || (nb > 253402300799) || (na > 253402300799)) {
					return nil
				} else {
					return parseDerCertsLoop(alTail(ders), alCons(cert, acc))
				}
			}
			panic("non-exhaustive")
		}
	}()
	alAssert(alTruthy([]any{xext.x509cert}), "ensures")
	return result
}

// True iff any certificate in cs uses an ML-DSA public key (triggers 2-cert PQC chain cap).
// local
func anyMldsaCertP(cs []xext.X509cert) bool {
	if (cs == nil) {
		return nil
	} else {
		isPq := func() any {
			_ = xext.x509certSpki(alHead(cs))
			if false {
				return true
			}
			return nil
		}()
		if alTruthy(isPq) {
			return true
		} else {
			return anyMldsaCertP(alTail(cs))
		}
	}
}

// Sum raw DER byte lengths across a list of DER strings.
// local
func sumDerBytes(ders []string, acc int64) int64 {
	if (ders == nil) {
		return acc
	} else {
		return sumDerBytes(alTail(ders), alWrap((acc + alLen(alHead(ders)))))
	}
}

// Project (not-before-ms . not-after-ms) bounds for every certificate in a list.
// local
func certsToBoundsMs(cs []xext.X509cert, acc []struct{ Head int64; Tail int64 }) []struct{ Head int64; Tail int64 } {
	if (cs == nil) {
		return reverse(acc)
	} else {
		c0 := alHead(cs)
		nb := alWrap((xext.x509certNotBeforeUnix(c0) * 1000))
		na := alWrap((xext.x509certNotAfterUnix(c0) * 1000))
		return certsToBoundsMs(alTail(cs), alCons(alCons(nb, na), acc))
	}
}

// Verify that whole interval [lo-ms, hi-ms] lies inside [nb-ms, na-ms] for every pair in bounds.
// local
func boundsCoverIntervalP(bounds []struct{ Head int64; Tail int64 }, loMs int64, hiMs int64) bool {
	if (bounds == nil) {
		return true
	} else if ((loMs < alHead(alHead(bounds))) || (hiMs > alTail(alHead(bounds)))) {
		return nil
	} else {
		return boundsCoverIntervalP(alTail(bounds), loMs, hiMs)
	}
}

// Evaluate full peer certificate, SAN, PIN, and whole-interval [lo-ms, hi-ms] CA chain verification.
// local
func evaluatePeerInfo(cfg SansIoCfg, hs HsState, cipher int64, tq int64, loMs int64, hiMs int64) r.Result[SansIoPeerInfo, string] {
	ders := hsstateCertDers(hs)
	certs := parseDerCertsLoop(ders, nil)
	if ((certs == nil) || (alTruthy(anyMldsaCertP(certs)) && (alLen(certs) > maxPqcCerts()))) {
		return r.err("ERR_NET_PROTO")
	} else {
		leaf := alHead(certs)
		inters := alTail(certs)
		pub := xext.x509certSpki(leaf)
		leafPk := spkiCanonicalBytes(pub)
		cvPk := hsstateCvPubkey(hs)
		san := xext.x509extensionsSan(xext.x509certExtensions(leaf))
		sni := sansiocfgSni(cfg)
		sanOk := func() any {
			if (alLen(sni) > 0) {
				_ = xext.x509VerifyHost(leaf, sni, true)
				if false {
					return b
				}
				if false {
					return nil
				}
				return nil
			} else {
				return nil
			}
		}()
		pinOk := func() any {
			_ = sansioX509PubkeyPin(pub)
			if false {
				return pinMatchesAnyP(lpin, sansiocfgPins(cfg))
			}
			if false {
				return nil
			}
			return nil
		}()
		mode := sansiocfgTlsMode(cfg)
		totBytes := sumDerBytes(ders, 0)
		aeadLim := cipherToAeadLimit(cipher)
		if ((alLen(leafPk) == 0) || (!(alEqual(leafPk, cvPk)))) {
			return r.err("ERR_NET_PROTO")
		} else if (mode == 3) {
			if (!alTruthy(pinOk)) {
				return r.err("ERR_NET_PROTO")
			} else {
				cbounds := certsToBoundsMs(certs, nil)
				return r.ok(
					makeSansiopeerinfo(
						leafPk,
						cvPk,
						xext.subjectaltnameDnsNames(san),
						xext.subjectaltnameIpStrings(san),
						sanOk,
						nil,
						true,
						hsstateKexHybrid(hs),
						hsstateAlpn(hs),
						alWrap((xext.x509certNotBeforeUnix(leaf) * 1000)),
						alWrap((xext.x509certNotAfterUnix(leaf) * 1000)),
						alLen(certs),
						totBytes,
						cbounds,
						aeadLim,
					),
				)
			}
		} else if ((mode == 1) || (mode == 2)) {
			if ((!(tq == 3)) || (loMs < 0) || (loMs > hiMs)) {
				return r.err("ERR_STATE")
			} else {
				roots := parseDerCertsLoop(sansiocfgCaDers(cfg), nil)
				if (roots == nil) {
					return r.err("ERR_ARG")
				} else {
					loS := alWrap(alDiv(loMs, 1000))
					hOpt := func() any { if (alLen(sni) > 0) { return sni }; return nil }()
					optsLo := xver.verifyoptsWithMinRsaBits(
						xver.verifyoptsWithStrictSan(
							xver.verifyoptsWithEku(
								xver.verifyoptsWithHostname(xver.x509VerifyOpts(loS), hOpt),
								xext.oidEkuServerAuth(),
							),
							true,
						),
						2048,
					)
					rLo := xver.x509VerifyChain(leaf, inters, roots, optsLo)
					_ = rLo
					if false {
						return r.err("ERR_NET_PROTO")
					}
					if false {
						vchain := xver.verifyresultChain(vrLo)
						vbounds := certsToBoundsMs(vchain, nil)
						if (!(alTruthy(boundsCoverIntervalP(vbounds, loMs, hiMs)))) {
							return r.err("ERR_STATE")
						} else if ((mode == 2) && (!alTruthy(pinOk))) {
							return r.err("ERR_NET_PROTO")
						} else if (!alTruthy(sanOk)) {
							return r.err("ERR_NET_PROTO")
						} else {
							return r.ok(
								makeSansiopeerinfo(
									leafPk,
									cvPk,
									xext.subjectaltnameDnsNames(san),
									xext.subjectaltnameIpStrings(san),
									true,
									true,
									pinOk,
									hsstateKexHybrid(hs),
									hsstateAlpn(hs),
									alWrap((xext.x509certNotBeforeUnix(leaf) * 1000)),
									alWrap((xext.x509certNotAfterUnix(leaf) * 1000)),
									alLen(vchain),
									totBytes,
									vbounds,
									aeadLim,
								),
							)
						}
					}
					panic("non-exhaustive")
				}
			}
		} else {
			return r.err("ERR_ARG")
		}
	}
}

// Constant domain-separated 12-byte nonce for single-use ephemeral seed wrapping in SecretSlot.
// local
func ephWrapNonce() string {
	return "AOS-EPH-N12!"
}

// Constant domain-separated AAD for single-use ephemeral seed wrapping in SecretSlot.
// local
func ephWrapAad() string {
	return "AOS-TLS13-EPH-SEED-V1"
}

// Constant domain-separated 12-byte nonce for single-use c_hs_traffic wrapping in SecretSlot.
// local
func cfWrapNonce() string {
	return "AOS-CFW-N12!"
}

// Constant domain-separated AAD for single-use c_hs_traffic wrapping in SecretSlot.
// local
func cfWrapAad() string {
	return "AOS-TLS13-CF-WRAP-V1"
}

// Derive ephemeral X25519 scalar (32 B), ML-KEM-768 seed (64 B), and CH random (32 B) from seed32.
// local
func deriveEphMaterials(seed32 string) []any {
	return []any{
		tc.hkdfExpandLabelH(32, seed32, "alien x25519 sk", "", 32),
		tc.hkdfExpandLabelH(32, seed32, "alien mlkem seed", "", 64),
		tc.hkdfExpandLabelH(32, seed32, "alien ch random", "", 32),
	}
}

// Initialize a new sans-I/O client context from cfg and 32 B seed32, returning (ctx . ch-wire-record).
// Wraps seed32 under a fresh locked SecretSlot key so zero plaintext secrets reside in hs-state.
func sansioInitCh(cfg SansIoCfg, seed32 string, outCap int64) r.Result[struct{ Head SansIoCoreCtx; Tail string }, string] {
	if (!(alLen(seed32) == 32)) {
		return r.err("ERR_ENTROPY")
	} else {
		mats := func() any {
			// with-arena
			return deriveEphMaterials(seed32)
		}()
		xSk := alAt(mats, 0)
		mlSeed := alAt(mats, 1)
		chRand := alAt(mats, 2)
		kexPol := sansiocfgKexPolicy(cfg)
		sharesR := func() any {
			if (kexPol == 2) {
				_ = func() any {
					// with-arena
					return c.x25519Base(xSk)
				}()
				if false {
					return r.err("ERR_STATE")
				}
				if false {
					return r.ok(alCons("", xp))
				}
				return nil
			} else {
				_ = func() any {
					// with-arena
					return kem.x25519Mlkem768ClientShare(mlSeed, xSk)
				}()
				if false {
					return r.err("ERR_STATE")
				}
				if false {
					return r.ok(alCons(hs, alSub(hs, 1184, 1216)))
				}
				return nil
			}
		}()
		_ = sharesR
		if false {
			return r.err("ERR_STATE")
		}
		if false {
			chMsg := buildClientHello(chRand, alHead(sp), alTail(sp), kexPol, sansiocfgSni(cfg), sansiocfgAlpn(cfg))
			chRec := sansioBuildRecord(22, 1, chMsg)
			if (outCap < alLen(chRec)) {
				return r.err("ERR_SIZE")
			} else {
				wrapKey := sha256(alCat("AOS-TLS13-SANSIO-EPH-WRAP-V1", seed32))
				ephSlot := secretSlotFromBytes(wrapKey)
				wrapped := func() any { if (ephSlot > 0) { return secretSlotAeadSeal(3, ephSlot, ephWrapNonce(), ephWrapAad(), seed32) }; return "" }()
				if ((ephSlot <= 0) || (!(alLen(wrapped) == 48))) {
					if (ephSlot > 0) {
						secretSlotWipeBang(ephSlot)
					}
					return r.err("ERR_STATE")
				} else {
					cid := seedToCtxId(seed32)
					bag0 := makeSlotbag(0, ephSlot, 0, 0, 0)
					hs0 := makeHsstate(sansioStageChSent(), nil, 0, wrapped, chMsg, nil, 0, "", nil, "", "")
					ctx0 := makeSansiocorectx(
						cid,
						0,
						0,
						0,
						sansioLimitGcm(),
						sansioSuiteGcm(),
						nil,
						ephSlot,
						encodeHsBlob(bag0, hs0),
						nil,
						0,
					)
					return r.ok(alCons(ctx0, chRec))
				}
			}
		}
		panic("non-exhaustive")
	}
}

// Compute KEX shared secret (X25519MLKEM768 or X25519) from unwrapped seed32 and ServerHello share.
// local
func computeKexShared(seed32 string, grp int64, peerShare string) r.Result[string, string] {
	// with-arena
	mats := deriveEphMaterials(seed32)
	xSk := alAt(mats, 0)
	mlSeed := alAt(mats, 1)
	if (grp == grpX25519Mlkem768()) {
		return kem.x25519Mlkem768ClientDecaps(mlSeed, xSk, peerShare)
	} else {
		return c.x25519(xSk, peerShare)
	}
}

// Process an RFC 8446 Section 4.1.4 HelloRetryRequest in stage CH_SENT (rejects second HRR fail-closed),
// emitting ClientHello2 with message_hash transcript replacement while keeping eph-slot live for SH2.
// local
func stepHrr(ctx SansIoCoreCtx, cfg SansIoCfg, bag0 SlotBag, hs HsState, shMsg string, outCap int64) SansIoStep {
	cid := sansiocorectxCtxId(ctx)
	ephSlot := slotbagS0(bag0)
	ph := func() any { if alTruthy(sansioHrrStageOkP(hsstateStage(hs))) { return parseHrr(shMsg, sansiocfgKexPolicy(cfg)) }; return nil }()
	if (ph == nil) {
		wipeSlotBagBang(bag0)
		return SansStepFatal{CtxId: cid, Code: "ERR_NET_PROTO"}
	} else {
		seedOpt := secretSlotAeadOpen(3, ephSlot, ephWrapNonce(), ephWrapAad(), hsstateWrappedSec(hs))
		if ((seedOpt == nil) || (!(alLen(seedOpt) == 32))) {
			wipeSlotBagBang(bag0)
			return SansStepFatal{CtxId: cid, Code: "ERR_STATE"}
		} else {
			mats := func() any {
				// with-arena
				return deriveEphMaterials(seedOpt)
			}()
			xSk := alAt(mats, 0)
			mlSeed := alAt(mats, 1)
			chRand := alAt(mats, 2)
			cipher := parsedhrrCipher(ph)
			grp := parsedhrrGroup(ph)
			sharesR := func() any {
				if ((grp == grpX25519()) || (sansiocfgKexPolicy(cfg) == 2)) {
					_ = func() any {
						// with-arena
						return c.x25519Base(xSk)
					}()
					if false {
						return r.err("ERR_STATE")
					}
					if false {
						return r.ok(alCons("", xp))
					}
					return nil
				} else {
					_ = func() any {
						// with-arena
						return kem.x25519Mlkem768ClientShare(mlSeed, xSk)
					}()
					if false {
						return r.err("ERR_STATE")
					}
					if false {
						return r.ok(alCons(hs, alSub(hs, 1184, 1216)))
					}
					return nil
				}
			}()
			_ = sharesR
			if false {
				wipeSlotBagBang(bag0)
				return SansStepFatal{CtxId: cid, Code: "ERR_STATE"}
			}
			if false {
				hl := tc.tlsCipherHashLen(cipher)
				ch2Msg := buildClientHelloOpts(
					chRand,
					alHead(sp),
					alTail(sp),
					sansiocfgKexPolicy(cfg),
					sansiocfgSni(cfg),
					sansiocfgAlpn(cfg),
					grp,
					parsedhrrCookie(ph),
				)
				ch2Rec := sansioBuildRecord(22, 3, ch2Msg)
				if (outCap < alLen(ch2Rec)) {
					return SansStepRetry{Ctx: ctx, Code: "ERR_SIZE"}
				} else {
					mhMsg := hsMsg(254, tc.tlsHash(hl, hsstateTranscript(hs)))
					trHrr := alCat(mhMsg, alCat(shMsg, ch2Msg))
					hrrPin := (alWrap(alShl(cipher, 16)) | grp)
					hs1 := makeHsstate(
						sansioStageHrrSent(),
						nil,
						hrrPin,
						hsstateWrappedSec(hs),
						trHrr,
						nil,
						0,
						"",
						nil,
						"",
						"",
					)
					ctx1 := makeSansiocorectx(
						cid,
						0,
						0,
						0,
						cipherToAeadLimit(cipher),
						cipherToSuiteId(cipher),
						nil,
						ephSlot,
						encodeHsBlob(bag0, hs1),
						nil,
						0,
					)
					return SansStepOk{Ctx: ctx1, OutBytes: ch2Rec, Ev: SansEvNone{}}
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Process a plaintext ServerHello (or HelloRetryRequest) record (type 22) in stage CH_SENT or HRR_SENT.
// local
func stepServerHello(ctx SansIoCoreCtx, cfg SansIoCfg, bag0 SlotBag, hs HsState, rec string, outCap int64) SansIoStep {
	cid := sansiocorectxCtxId(ctx)
	ephSlot := slotbagS0(bag0)
	failBang := func(code string) SansIoStep {
		wipeSlotBagBang(bag0)
		return SansStepFatal{CtxId: cid, Code: code}
	}
	if ((alLen(rec) < 5) ||
		(!(alAt(rec, 0) == 22)) ||
		(!(alAt(rec, 1) == 3)) ||
		(!(alAt(rec, 2) == 3)) ||
		(!(alWrap((5 + tc.u16BeAt(rec, 3))) == alLen(rec))) ||
		(ephSlot <= 0) ||
		(!alTruthy(secretSlotLiveP(ephSlot))) ||
		(!(alLen(hsstateWrappedSec(hs)) == 48))) {
		return failBang("ERR_NET_PROTO")
	} else {
		shMsg := alSub(rec, 5, alLen(rec))
		if ((alLen(shMsg) >= 38) && alEqual(alSub(shMsg, 6, 38), hrrMagicRandom())) {
			return stepHrr(ctx, cfg, bag0, hs, shMsg, outCap)
		} else {
			psh := parseServerHello(shMsg, sansiocfgKexPolicy(cfg))
			if ((psh == nil) ||
				((hsstateStage(hs) == sansioStageHrrSent()) &&
					alTruthy(func() any {
						hc := alShr(hsstateHsRxSeq(hs), 16)
						hg := (hsstateHsRxSeq(hs) & 65535)
						return ((!(parsedshCipher(psh) == hc)) || ((hg > 0) && (!(parsedshGroup(psh) == hg))))
					}()))) {
				return failBang("ERR_NET_PROTO")
			} else {
				seedOpt := secretSlotAeadOpen(3, ephSlot, ephWrapNonce(), ephWrapAad(), hsstateWrappedSec(hs))
				secretSlotWipeBang(ephSlot)
				if ((seedOpt == nil) || (!(alLen(seedOpt) == 32))) {
					return SansStepFatal{CtxId: cid, Code: "ERR_STATE"}
				} else {
					_ = computeKexShared(seedOpt, parsedshGroup(psh), parsedshShare(psh))
					if false {
						return SansStepFatal{CtxId: cid, Code: "ERR_NET_PROTO"}
					}
					if false {
						cipher := parsedshCipher(psh)
						ctag := cipherToCtag(cipher)
						hl := tc.tlsCipherHashLen(cipher)
						halg := cipherToHalg(cipher)
						kl := func() any { if (cipher == sansioCsAes128Gcm()) { return 16 }; return 32 }()
						tr1 := alCat(hsstateTranscript(hs), shMsg)
						slotsAndWrap := func() any {
							// with-arena
							thSh := tc.tlsHash(hl, tr1)
							emptyH := tc.tlsHash(hl, "")
							z := tc.zeroBytes(hl)
							early := tc.hkdfExtractH(hl, z, z)
							dEarly := tc.hkdfExpandLabelH(hl, early, "derived", emptyH, hl)
							hsSec := tc.hkdfExtractH(hl, dEarly, shared)
							cHs := tc.hkdfExpandLabelH(hl, hsSec, "c hs traffic", thSh, hl)
							sHs := tc.hkdfExpandLabelH(hl, hsSec, "s hs traffic", thSh, hl)
							dHs := tc.hkdfExpandLabelH(hl, hsSec, "derived", emptyH, hl)
							master := tc.hkdfExtractH(hl, dHs, z)
							cfWrapK := tc.hkdfExpandLabelH(hl, cHs, "alien cf wrap", "", 32)
							sMaster := secretSlotFromBytes(master)
							sCfw := secretSlotFromBytes(cfWrapK)
							sShs := secretSlotFromBytes(sHs)
							sShk := func() any { if (sShs > 0) { return secretSlotHkdfExpand(halg, sShs, sansioHkdfLabel(kl, "key", ""), kl) }; return 0 }()
							wchs := func() any { if (sCfw > 0) { return secretSlotAeadSeal(3, sCfw, cfWrapNonce(), cfWrapAad(), cHs) }; return "" }()
							return alCons(makeSlotbag(ctag, sMaster, sCfw, sShs, sShk), wchs)
						}()
						bag1 := alHead(slotsAndWrap)
						wrappedChs := alTail(slotsAndWrap)
						if ((slotbagS0(bag1) <= 0) ||
							(slotbagS1(bag1) <= 0) ||
							(slotbagS2(bag1) <= 0) ||
							(slotbagS3(bag1) <= 0) ||
							(!(alLen(wrappedChs) == alWrap((hl + 16))))) {
							wipeSlotBagBang(bag1)
							return SansStepFatal{CtxId: cid, Code: "ERR_STATE"}
						} else {
							hs1 := makeHsstate(
								sansioStageShDone(),
								(parsedshGroup(psh) == grpX25519Mlkem768()),
								0,
								wrappedChs,
								tr1,
								nil,
								0,
								"",
								nil,
								"",
								"",
							)
							ctx1 := makeSansiocorectx(
								cid,
								0,
								0,
								0,
								cipherToAeadLimit(cipher),
								cipherToSuiteId(cipher),
								nil,
								slotbagS3(bag1),
								encodeHsBlob(bag1, hs1),
								nil,
								0,
							)
							return SansStepOk{Ctx: ctx1, OutBytes: "", Ev: SansEvNone{}}
						}
					}
					panic("non-exhaustive")
				}
			}
		}
	}
}

// Verify server Finished verify_data in constant time directly inside SecretSlots.
// local
func verifyServerFinishedSlot(cipher int64, sShs int64, thCv string, verifyData string) bool {
	hl := tc.tlsCipherHashLen(cipher)
	halg := cipherToHalg(cipher)
	if ((!(alLen(verifyData) == hl)) || (sShs <= 0) || (!alTruthy(secretSlotLiveP(sShs)))) {
		return nil
	} else {
		fkSl := secretSlotHkdfExpand(halg, sShs, sansioHkdfLabel(hl, "finished", ""), hl)
		macSl := func() any { if (fkSl > 0) { return secretSlotHmacInto(halg, fkSl, thCv) }; return 0 }()
		gotSl := func() any { if (macSl > 0) { return secretSlotFromBytes(verifyData) }; return 0 }()
		ok := func() any { if (gotSl > 0) { return secretSlotCtEq(macSl, gotSl) }; return nil }()
		_w := pqc.tlsSlotWipeAllBang(fkSl, macSl, gotSl, 0)
		return ok
	}
}

// Build encrypted Client flight record (optional mTLS Certificate + CertificateVerify, plus Client Finished).
// local
func buildClientFlightRec(cipher int64, cHs string, trSf string, crCtx string, cred *SansIoClientCred) *string {
	if ((!(cred == nil)) &&
		((alLen(sansioclientcredCertDer(cred)) <= 0) ||
			(!(alLen(sansioclientcredEd25519Seed(cred)) == 32)))) {
		return nil
	} else {
		hl := tc.tlsCipherHashLen(cipher)
		mtlsP := (alLen(crCtx) > 0)
		rawCtx := func() any { if alTruthy(mtlsP) { return alSub(crCtx, 1, alLen(crCtx)) }; return "" }()
		ccMsg := func() any {
			if (!alTruthy(mtlsP)) {
				return ""
			} else {
				entries := func() any {
					if (cred == nil) {
						return ""
					} else {
						d := sansioclientcredCertDer(cred)
						var sb Strbuf = strbufNew(alWrap((5 + alLen(d)))) // !unique
						var sb_2 Strbuf = pushU24Be(sb, alLen(d)) // !unique
						var sb_3 Strbuf = strbufPushStrBang(sb_2, d) // !unique
						var sb_4 Strbuf = pushU16Be(sb_3, 0) // !unique
						return strbufToStr(sb_4)
					}
				}()
				var sb Strbuf = strbufNew(alWrap((4 + alWrap((alLen(rawCtx) + alLen(entries)))))) // !unique
				var sb_2 Strbuf = strbufPushByteBang(sb, alLen(rawCtx)) // !unique
				var sb_3 Strbuf = strbufPushStrBang(sb_2, rawCtx) // !unique
				var sb_4 Strbuf = pushU24Be(sb_3, alLen(entries)) // !unique
				var sb_5 Strbuf = strbufPushStrBang(sb_4, entries) // !unique
				return hsMsg(11, strbufToStr(sb_5))
			}
		}()
		trCc := alCat(trSf, ccMsg)
		ccvMsg := func() any {
			if ((!alTruthy(mtlsP)) || (cred == nil)) {
				return ""
			} else {
				cvIn := alCat("                                                                ", "TLS 1.3, client CertificateVerify", bytesByte(0), tc.tlsHash(hl, trCc))
				_ = c.ed25519Sign(sansioclientcredEd25519Seed(cred), cvIn)
				if false {
					return "ERR"
				}
				if false {
					var sb Strbuf = strbufNew(alWrap((4 + alLen(sig)))) // !unique
					var sb_2 Strbuf = pushU16Be(sb, 2055) // !unique
					var sb_3 Strbuf = pushU16Be(sb_2, alLen(sig)) // !unique
					var sb_4 Strbuf = strbufPushStrBang(sb_3, sig) // !unique
					return hsMsg(15, strbufToStr(sb_4))
				}
				return nil
			}
		}()
		if alEqual(ccvMsg, "ERR") {
			return nil
		} else {
			trFin := alCat(trCc, ccvMsg)
			fk := tc.hkdfExpandLabelH(hl, cHs, "finished", "", hl)
			vd := tc.tlsHmac(hl, fk, tc.tlsHash(hl, trFin))
			flight := alCat(ccMsg, alCat(ccvMsg, hsMsg(20, vd)))
			inner := alCat(flight, bytesByte(22))
			ckeySl := pqc.tlsSlotFromKey(tc.tlsTrafficKey(cipher, cHs))
			civ := tc.tlsTrafficIv(cipher, cHs)
			hdr := sansioBuildRecord(23, 3, tc.zeroBytes(0))
			aad := alCat(alSub(hdr, 0, 3), tc.bytesU16Be(alWrap((alLen(inner) + 16))))
			if ((ckeySl <= 0) || (!(alLen(civ) == 12)) || (alLen(flight) > maxPlaintext())) {
				if (ckeySl > 0) {
					secretSlotWipeBang(ckeySl)
				}
				return nil
			} else {
				ct := pqc.tlsSlotSeal(cipher, ckeySl, sansioTlsNonce(civ, 0), aad, inner)
				_w := secretSlotWipeBang(ckeySl)
				if (!(alLen(ct) == alWrap((alLen(inner) + 16)))) {
					return nil
				} else {
					return alCat(aad, ct)
				}
			}
		}
	}
}

// Complete handshake at Server Finished: verify MAC & identity, derive app SecretSlots, build Client flight.
// local
func finishHandshake(ctx SansIoCoreCtx, cfg SansIoCfg, cred *SansIoClientCred, bag0 SlotBag, hs HsState, finMsg string, tq int64, loMs int64, hiMs int64, outCap int64) SansIoStep {
	cid := sansiocorectxCtxId(ctx)
	sMaster := slotbagS0(bag0)
	sCfw := slotbagS1(bag0)
	sShs := slotbagS2(bag0)
	ctag := slotbagCtag(bag0)
	cipher := ctagToCipher(ctag)
	hl := tc.tlsCipherHashLen(cipher)
	halg := cipherToHalg(cipher)
	failBang := func(code string) SansIoStep {
		wipeSlotBagBang(bag0)
		return SansStepFatal{CtxId: cid, Code: code}
	}
	if ((!(alLen(finMsg) == alWrap((4 + hl)))) ||
		(!(alAt(finMsg, 0) == 20)) ||
		(!(tc.u24BeAt(finMsg, 1) == hl))) {
		return failBang("ERR_NET_PROTO")
	} else {
		thCv := tc.tlsHash(hl, hsstateTranscript(hs))
		vd := alSub(finMsg, 4, alWrap((4 + hl)))
		if (!(alTruthy(verifyServerFinishedSlot(cipher, sShs, thCv, vd)))) {
			return failBang("ERR_TLS_BAD_RECORD_MAC")
		} else {
			_ = evaluatePeerInfo(cfg, hs, cipher, tq, loMs, hiMs)
			if false {
				return failBang(e)
			}
			if false {
				crCtx := hsstateCrCtx(hs)
				extra := func() any { if (alLen(crCtx) == 0) { return 0 }; return alWrap((16 + alWrap((alLen(crCtx) + func() any { if (cred == nil) { return 0 }; return alWrap((76 + alLen(sansioclientcredCertDer(cred)))) }())))) }()
				needOut := alWrap((alWrap((26 + hl)) + extra))
				if (outCap < needOut) {
					return SansStepRetry{Ctx: ctx, Code: "ERR_SIZE"}
				} else {
					trSf := alCat(hsstateTranscript(hs), finMsg)
					thSf := tc.tlsHash(hl, trSf)
					chsOpt := secretSlotAeadOpen(3, sCfw, cfWrapNonce(), cfWrapAad(), hsstateWrappedSec(hs))
					cfinRec := func() any {
						if ((!(chsOpt == nil)) && (alLen(chsOpt) == hl)) {
							// with-arena
							return buildClientFlightRec(cipher, chsOpt, trSf, crCtx, cred)
						} else {
							return nil
						}
					}()
					if (cfinRec == nil) {
						return failBang("ERR_STATE")
					} else {
						cApSec := secretSlotHkdfExpand(halg, sMaster, sansioHkdfLabel(hl, "c ap traffic", thSf), hl)
						sApSec := func() any { if (cApSec > 0) { return secretSlotHkdfExpand(halg, sMaster, sansioHkdfLabel(hl, "s ap traffic", thSf), hl) }; return 0 }()
						pairSl := func() any { if ((cApSec > 0) && (sApSec > 0)) { return secretSlotConcat(cApSec, sApSec) }; return 0 }()
						_wt := pqc.tlsSlotWipeAllBang(cApSec, sApSec, 0, 0)
						wipeSlotBagBang(bag0)
						if (pairSl <= 0) {
							return SansStepFatal{CtxId: cid, Code: "ERR_STATE"}
						} else {
							ctxRdy := makeSansiocorectx(
								cid,
								1,
								0,
								0,
								cipherToAeadLimit(cipher),
								cipherToSuiteId(cipher),
								nil,
								pairSl,
								"",
								nil,
								0,
							)
							return SansStepDone{Ctx: ctxRdy, OutBytes: cfinRec, Peer: pinfo}
						}
					}
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Push fragment s onto reversed piece stack (newest first), keeping O(log N) pieces and O(N log N) copies.
// local
func fragPiecePush(pieces []string, s string) []string {
	if ((!(pieces == nil)) && (alLen(alHead(pieces)) < alWrap((2 * alLen(s))))) {
		return fragPiecePush(alTail(pieces), alCat(alHead(pieces), s))
	} else {
		return alCons(s, pieces)
	}
}

// Sum byte lengths across piece stack (O(log N) <= 14 pieces) to validate hs-frag-len integrity.
// local
func fragPiecesSum(ps []string, acc int64) int64 {
	if (ps == nil) {
		return acc
	} else {
		return fragPiecesSum(alTail(ps), alWrap((acc + alLen(alHead(ps)))))
	}
}

// Collect the first need (<= 4) bytes from oldest-first piece list into sb without flattening large fragments.
// local
// !unique: sb: !strbuf
func fragHead4(ps []string, need int64, sb Strbuf) string {
	if ((need <= 0) || (ps == nil)) {
		return strbufToStr(sb)
	} else {
		p := alHead(ps)
		pl := alLen(p)
		k := func() any { if (pl < need) { return pl }; return need }()
		return fragHead4(
			alTail(ps),
			alWrap((need - k)),
			strbufPushStrBang(sb, func() any { if (k == pl) { return p }; return alSub(p, 0, k) }()),
		)
	}
}

// Read 4 + u24_be(frag[1..4]) from reversed piece stack (requires frag-len >= 4) without joining the full buffer.
// local
func fragPeekMlen(pieces []string) int64 {
	rev := reverse(pieces)
	h := func() any { if (alLen(alHead(rev)) >= 4) { return alHead(rev) }; return fragHead4(rev, 4, strbufNew(4)) }()
	return alWrap((4 + tc.u24BeAt(h, 1)))
}

// Flatten reversed piece stack into one contiguous string (O(1) for 0/1 pieces, single bytes-concat otherwise).
// local
func fragJoin(pieces []string) string {
	if (pieces == nil) {
		return ""
	} else if (alTail(pieces) == nil) {
		return alHead(pieces)
	} else {
		return bytesConcat(reverse(pieces))
	}
}

// True iff stage is one of the post-ServerHello encrypted handshake stages.
// local
func encHsStageP(st int64) bool {
	return ((st == sansioStageShDone()) ||
		(st == sansioStageEeDone()) ||
		(st == sansioStageCertDone()) ||
		(st == sansioStageCvDone()) ||
		(st == sansioStageCrDone()))
}

// Advance past one u32-be length-prefixed field in s[off..lim), returning next offset or -1 on error.
// local
func skipLv32(s string, off int64, lim int64) int64 {
	if ((off < 0) || (alWrap((off + 4)) > lim)) {
		return -1
	} else {
		l := u32BeAt(s, off)
		nxt := alWrap((alWrap((off + 4)) + l))
		if ((l < 0) || (nxt > lim)) {
			return -1
		} else {
			return nxt
		}
	}
}

// Zero-alloc structural validation of an encoded DER certificate list inside s[off..lim).
// local
func derListValidLoop(s string, off int64, lim int64, rem int64) bool {
	if (rem <= 0) {
		return (off == lim)
	} else {
		nxt := skipLv32(s, off, lim)
		if (nxt < 0) {
			return nil
		} else {
			return derListValidLoop(s, nxt, lim, alWrap((rem - 1)))
		}
	}
}

// True iff ctx's structured hs-frag-pieces/hs-frag-len invariants hold (checked before CCS and HS fast paths).
// local
func ctxFragsValidP(ctx SansIoCoreCtx) bool {
	ps := sansiocorectxHsFragPieces(ctx)
	fl := sansiocorectxHsFragLen(ctx)
	return ((fl >= 0) && (fl <= maxHsFrag()) && (fragPiecesSum(ps, 0) == fl))
}

// O(1) zero-alloc probe: validate full HsState framing (p1..p7 + DER list + exact end) in an encrypted HS stage
// with empty embedded frag-buf; return blob rx-seq, or -1 if malformed/non-fast.
// local
func encHsFastSeq(s string) int64 {
	n := alLen(s)
	if ((n < 44) || (!(alTruthy(encHsStageP(alAt(s, 34)))))) {
		return -1
	} else {
		o1 := skipLv32(s, 40, n)
		o2 := func() any { if (o1 < 0) { return -1 }; return skipLv32(s, o1, n) }()
		o3 := func() any { if ((o2 >= 0) && (alWrap((o2 + 4)) <= n) && (u32BeAt(s, o2) == 0)) { return alWrap((o2 + 4)) }; return -1 }()
		o4 := func() any { if (o3 < 0) { return -1 }; return skipLv32(s, o3, n) }()
		o5 := func() any { if (o4 < 0) { return -1 }; return skipLv32(s, o4, n) }()
		o6 := func() any { if (o5 < 0) { return -1 }; return skipLv32(s, o5, n) }()
		o7 := func() any { if (o6 < 0) { return -1 }; return skipLv32(s, o6, n) }()
		d5s := alWrap((o4 + 4))
		if ((o7 == n) &&
			(alWrap((o5 - d5s)) >= 2) &&
			alTruthy(derListValidLoop(s, alWrap((d5s + 2)), o5, tc.u16BeAt(s, d5s)))) {
			return u32BeAt(s, 36)
		} else {
			return -1
		}
	}
}

// Decode (bag . hs) from ctx, merging live structured hs-frag-pieces/rx-seq or honoring an embedded frag-buf.
// local
func decodeCtxHs(ctx SansIoCoreCtx) *struct{ Head SlotBag; Tail HsState } {
	cur := decodeHsBlob(sansiocorectxHsState(ctx))
	if (cur == nil) {
		return nil
	} else {
		bag := alHead(cur)
		hs := alTail(cur)
		st := hsstateStage(hs)
		cseq := sansiocorectxRxSeq(ctx)
		bseq := hsstateHsRxSeq(hs)
		cps := sansiocorectxHsFragPieces(ctx)
		cfl := sansiocorectxHsFragLen(ctx)
		hasLive := ((!(cps == nil)) || (!(cfl == 0)))
		if ((cseq < 0) || (cfl < 0) || (cfl > maxHsFrag())) {
			return nil
		} else if (!alTruthy(encHsStageP(st))) {
			if alTruthy(hasLive) {
				return nil
			} else {
				return cur
			}
		} else if ((alTruthy(hasLive) || (cseq > 0)) && (cseq < bseq)) {
			return nil
		} else if (alTruthy(hasLive) && ((hsstateFragLen(hs) > 0) || (!(fragPiecesSum(cps, 0) == cfl)))) {
			return nil
		} else {
			return alCons(bag, makeHsstate(
				st,
				hsstateKexHybrid(hs),
				func() any { if (cseq > bseq) { return cseq }; return bseq }(),
				hsstateWrappedSec(hs),
				hsstateTranscript(hs),
				func() any { if alTruthy(hasLive) { return cps }; return hsstateFragPieces(hs) }(),
				func() any { if alTruthy(hasLive) { return cfl }; return hsstateFragLen(hs) }(),
				hsstateAlpn(hs),
				hsstateCertDers(hs),
				hsstateCvPubkey(hs),
				hsstateCrCtx(hs),
			))
		}
	}
}

// Return ctx updated with serialized (bag, hs) metadata (empty embedded frag-buf) + structured hs-frag-pieces.
// local
func ctxWithHs(ctx SansIoCoreCtx, bag SlotBag, hs HsState) SansIoCoreCtx {
	return makeSansiocorectx(
		sansiocorectxCtxId(ctx),
		0,
		0,
		hsstateHsRxSeq(hs),
		sansiocorectxAeadLimit(ctx),
		sansiocorectxSuiteId(ctx),
		nil,
		sansiocorectxSlotHandle(ctx),
		encodeHsBlob(bag, hs),
		hsstateFragPieces(hs),
		hsstateFragLen(hs),
	)
}

// Advance only rx-seq + structured hs-frag-pieces/hs-frag-len on partial HS records, reusing hs-state by pointer.
// local
func ctxWithFrags(ctx SansIoCoreCtx, rxSeq int64, ps []string, fl int64) SansIoCoreCtx {
	return makeSansiocorectx(
		sansiocorectxCtxId(ctx),
		0,
		0,
		rxSeq,
		sansiocorectxAeadLimit(ctx),
		sansiocorectxSuiteId(ctx),
		nil,
		sansiocorectxSlotHandle(ctx),
		sansiocorectxHsState(ctx),
		ps,
		fl,
	)
}

// Wipe all live SecretSlots on ctx and return a terminal SansStepFatal with zero hot-path closure allocation.
// local
func failStep(ctx SansIoCoreCtx, code string) SansIoStep {
	sansioWipeCtxSlotsBang(ctx)
	return SansStepFatal{CtxId: sansiocorectxCtxId(ctx), Code: code}
}

// Consume one complete 4-byte-framed encrypted handshake message in strict RFC 8446 order (incl. optional CR).
// local
func applyEncHsMsg(ctx SansIoCoreCtx, cfg SansIoCfg, cred *SansIoClientCred, bag0 SlotBag, hs HsState, msg string, restPs []string, restLen int64, tq int64, loMs int64, hiMs int64, outCap int64) r.Result[struct{ Head HsState; Tail r.Option[SansIoStep] }, string] {
	stage := hsstateStage(hs)
	typ := alAt(msg, 0)
	tr0 := hsstateTranscript(hs)
	tr1 := alCat(tr0, msg)
	if (alLen(tr1) > maxTranscript()) {
		return r.err("ERR_SIZE")
	} else if ((stage == sansioStageShDone()) && (typ == 8)) {
		alpn := parseEncryptedExts(msg, sansiocfgAlpn(cfg))
		if (alpn == nil) {
			return r.err("ERR_NET_PROTO")
		} else {
			return r.ok(
				alCons(makeHsstate(
					sansioStageEeDone(),
					hsstateKexHybrid(hs),
					hsstateHsRxSeq(hs),
					hsstateWrappedSec(hs),
					tr1,
					restPs,
					restLen,
					alpn,
					nil,
					"",
					"",
				), r.none()),
			)
		}
	} else if ((stage == sansioStageEeDone()) && (typ == 13)) {
		cr := parseCertReq(msg)
		if ((cr == nil) || ((!(cred == nil)) && (!alTruthy(alTail(cr))))) {
			return r.err("ERR_NET_PROTO")
		} else {
			return r.ok(
				alCons(makeHsstate(
					sansioStageCrDone(),
					hsstateKexHybrid(hs),
					hsstateHsRxSeq(hs),
					hsstateWrappedSec(hs),
					tr1,
					restPs,
					restLen,
					hsstateAlpn(hs),
					nil,
					"",
					alCat("1", alHead(cr)),
				), r.none()),
			)
		}
	} else if (((stage == sansioStageEeDone()) || (stage == sansioStageCrDone())) && (typ == 11)) {
		ders := parseCertMsg(msg)
		if (ders == nil) {
			return r.err("ERR_NET_PROTO")
		} else {
			return r.ok(
				alCons(makeHsstate(
					sansioStageCertDone(),
					hsstateKexHybrid(hs),
					hsstateHsRxSeq(hs),
					hsstateWrappedSec(hs),
					tr1,
					restPs,
					restLen,
					hsstateAlpn(hs),
					ders,
					"",
					hsstateCrCtx(hs),
				), r.none()),
			)
		}
	} else if ((stage == sansioStageCertDone()) && (typ == 15)) {
		cv := parseCertVerifyMsg(msg)
		ders := hsstateCertDers(hs)
		hl := tc.tlsCipherHashLen(ctagToCipher(slotbagCtag(bag0)))
		if ((cv == nil) || (ders == nil)) {
			return r.err("ERR_NET_PROTO")
		} else {
			_ = x509.x509ParseDer(alHead(ders))
			if false {
				return r.err("ERR_NET_PROTO")
			}
			if false {
				pub := xext.x509certSpki(leaf)
				thCert := tc.tlsHash(hl, tr0)
				if (!(alTruthy(verifyServerCv(alHead(cv), alTail(cv), pub, thCert)))) {
					return r.err("ERR_NET_PROTO")
				} else {
					return r.ok(
						alCons(makeHsstate(
							sansioStageCvDone(),
							hsstateKexHybrid(hs),
							hsstateHsRxSeq(hs),
							hsstateWrappedSec(hs),
							tr1,
							restPs,
							restLen,
							hsstateAlpn(hs),
							ders,
							spkiCanonicalBytes(pub),
							hsstateCrCtx(hs),
						), r.none()),
					)
				}
			}
			panic("non-exhaustive")
		}
	} else if ((stage == sansioStageCvDone()) && (typ == 20)) {
		if (restLen > 0) {
			return r.err("ERR_NET_PROTO")
		} else {
			return r.ok(alCons(hs, r.some(finishHandshake(ctx, cfg, cred, bag0, hs, msg, tq, loMs, hiMs, outCap))))
		}
	} else {
		return r.err("ERR_NET_PROTO")
	}
}

// Drain all complete 4-byte-framed handshake messages buffered in hs.frag-pieces, joining only once ready.
// local
func drainEncHsMsgs(ctx SansIoCoreCtx, cfg SansIoCfg, cred *SansIoClientCred, bag0 SlotBag, hs HsState, tq int64, loMs int64, hiMs int64, outCap int64) r.Result[struct{ Head HsState; Tail r.Option[SansIoStep] }, string] {
	fl := hsstateFragLen(hs)
	if (fl < 4) {
		return r.ok(alCons(hs, r.none()))
	} else {
		mlen := fragPeekMlen(hsstateFragPieces(hs))
		if (mlen > maxHsFrag()) {
			return r.err("ERR_SIZE")
		} else if (fl < mlen) {
			return r.ok(alCons(hs, r.none()))
		} else {
			fb := fragJoin(hsstateFragPieces(hs))
			msg := alSub(fb, 0, mlen)
			rem := alWrap((fl - mlen))
			restPs := func() any { if (rem == 0) { return nil }; return []any{alSub(fb, mlen, fl)} }()
			_ = applyEncHsMsg(ctx, cfg, cred, bag0, hs, msg, restPs, rem, tq, loMs, hiMs, outCap)
			if false {
				return r.err(e)
			}
			if false {
				_ = alTail(pr)
				if false {
					return r.ok(pr)
				}
				if false {
					return drainEncHsMsgs(ctx, cfg, cred, bag0, alHead(pr), tq, loMs, hiMs, outCap)
				}
				panic("non-exhaustive")
			}
			panic("non-exhaustive")
		}
	}
}

// Decrypt and validate one encrypted server handshake record (type 23), returning its non-empty HS fragment.
// local
func decryptHsFrag(bag0 SlotBag, seq int64, fl int64, rec string) r.Result[string, string] {
	cipher := ctagToCipher(slotbagCtag(bag0))
	halg := cipherToHalg(cipher)
	sShs := slotbagS2(bag0)
	sShk := slotbagS3(bag0)
	if ((alLen(rec) < 22) ||
		(!(alAt(rec, 0) == 23)) ||
		(!(alAt(rec, 1) == 3)) ||
		(!(alAt(rec, 2) == 3)) ||
		(!(alWrap((5 + tc.u16BeAt(rec, 3))) == alLen(rec))) ||
		(tc.u16BeAt(rec, 3) > maxCiphertext()) ||
		(cipher <= 0) ||
		(sShs <= 0) ||
		(sShk <= 0) ||
		(!alTruthy(secretSlotLiveP(sShs))) ||
		(!alTruthy(secretSlotLiveP(sShk)))) {
		return r.err("ERR_NET_PROTO")
	} else if (seq >= 64) {
		return r.err("ERR_LIMIT")
	} else {
		hdr := alSub(rec, 0, 5)
		ct := alSub(rec, 5, alLen(rec))
		iv := secretSlotHkdfIv12(halg, sShs, sansioHkdfLabel(12, "iv", ""))
		inner := func() any { if (alLen(iv) == 12) { return pqc.tlsSlotOpen(cipher, sShk, sansioTlsNonce(iv, seq), hdr, ct) }; return nil }()
		if (inner == nil) {
			return r.err("ERR_TLS_BAD_RECORD_MAC")
		} else {
			sp := stripInner(inner)
			if ((sp == nil) || (!(alHead(sp) == 22))) {
				return r.err("ERR_NET_PROTO")
			} else if ((alLen(alTail(sp)) == 0) || (alLen(alTail(sp)) > maxPlaintext())) {
				return r.err("ERR_NET_PROTO")
			} else if (alWrap((fl + alLen(alTail(sp)))) > maxHsFrag()) {
				return r.err("ERR_SIZE")
			} else {
				return r.ok(alTail(sp))
			}
		}
	}
}

// Decrypt one encrypted server handshake record (type 23) and push its inner HS fragment onto the piece stack.
// local
func stepEncHsRecord(ctx SansIoCoreCtx, cfg SansIoCfg, cred *SansIoClientCred, bag0 SlotBag, hs HsState, rec string, tq int64, loMs int64, hiMs int64, outCap int64) r.Result[struct{ Head HsState; Tail r.Option[SansIoStep] }, string] {
	seq := hsstateHsRxSeq(hs)
	fl := hsstateFragLen(hs)
	_ = decryptHsFrag(bag0, seq, fl, rec)
	if false {
		return r.err(e)
	}
	if false {
		return drainEncHsMsgs(
			ctx,
			cfg,
			cred,
			bag0,
			makeHsstate(
				hsstateStage(hs),
				hsstateKexHybrid(hs),
				alWrap((seq + 1)),
				hsstateWrappedSec(hs),
				hsstateTranscript(hs),
				fragPiecePush(hsstateFragPieces(hs), frag),
				alWrap((fl + alLen(frag))),
				hsstateAlpn(hs),
				hsstateCertDers(hs),
				hsstateCvPubkey(hs),
				hsstateCrCtx(hs),
			),
			tq,
			loMs,
			hiMs,
			outCap,
		)
	}
	panic("non-exhaustive")
}

// Zero-reencode fast path for encrypted HS records when dec is nil and hs-state has empty embedded frag-buf:
// partial fragments update only ctx.(rx-seq, hs-frag-pieces, hs-frag-len) in O(log N); decodes hs-state only once ready.
// local
func stepEncHsFast(ctx SansIoCoreCtx, cfg SansIoCfg, cred *SansIoClientCred, bag0 SlotBag, cseq int64, ps0 []string, fl0 int64, rec string, tq int64, loMs int64, hiMs int64, outCap int64) r.Result[struct{ Head SansIoCoreCtx; Tail r.Option[struct{ Head HsState; Tail r.Option[SansIoStep] }] }, string] {
	if (!alTruthy(ctxFragsValidP(ctx))) {
		return r.err("ERR_STATE")
	} else {
		_ = decryptHsFrag(bag0, cseq, fl0, rec)
		if false {
			return r.err(e)
		}
		if false {
			ps1 := fragPiecePush(ps0, frag)
			fl1 := alWrap((fl0 + alLen(frag)))
			nseq := alWrap((cseq + 1))
			if (fl1 < 4) {
				return r.ok(alCons(ctxWithFrags(ctx, nseq, ps1, fl1), r.none()))
			} else {
				mlen := fragPeekMlen(ps1)
				if (mlen > maxHsFrag()) {
					return r.err("ERR_SIZE")
				} else if (fl1 < mlen) {
					return r.ok(alCons(ctxWithFrags(ctx, nseq, ps1, fl1), r.none()))
				} else {
					blob := sansiocorectxHsState(ctx)
					hs0 := decodeHsState(alSub(blob, 34, alLen(blob)))
					if (hs0 == nil) {
						return r.err("ERR_STATE")
					} else {
						_ = drainEncHsMsgs(
							ctx,
							cfg,
							cred,
							bag0,
							makeHsstate(
								hsstateStage(hs0),
								hsstateKexHybrid(hs0),
								nseq,
								hsstateWrappedSec(hs0),
								hsstateTranscript(hs0),
								ps1,
								fl1,
								hsstateAlpn(hs0),
								hsstateCertDers(hs0),
								hsstateCvPubkey(hs0),
								hsstateCrCtx(hs0),
							),
							tq,
							loMs,
							hiMs,
							outCap,
						)
						if false {
							return r.err(e)
						}
						if false {
							return r.ok(alCons(ctx, r.some(pr)))
						}
						panic("non-exhaustive")
					}
				}
			}
		}
		panic("non-exhaustive")
	}
}

// True iff rec is the 6-byte RFC 8446 Section D.4 middlebox ChangeCipherSpec dummy record.
// local
func ccsRecordP(rec string) bool {
	return ((alLen(rec) == 6) &&
		(alAt(rec, 0) == 20) &&
		(alAt(rec, 1) == 3) &&
		(alAt(rec, 2) == 3) &&
		(alAt(rec, 3) == 0) &&
		(alAt(rec, 4) == 1) &&
		(alAt(rec, 5) == 1))
}

// Finalize a terminal SansIoStep returned by drain-enc-hs-msgs, rejecting trailing bytes on Done/Ok fail-closed.
// local
func finishEncStep(step SansIoStep, ctx SansIoCoreCtx, dec *struct{ Head SlotBag; Tail HsState }, bag0 SlotBag, hs0 *HsState, cid int64, end int64, n int64, outAcc string) SansIoStep {
	__xar_m := step
	if __xar_v, ok := __xar_m.(SansStepDone); ok {
		ctxRdy := __xar_v.Ctx
		_ = ctxRdy
		cfin := __xar_v.OutBytes
		_ = cfin
		pinfo := __xar_v.Peer
		_ = pinfo
		if ((end == n) && (alLen(outAcc) == 0)) {
			return SansStepDone{Ctx: ctxRdy, OutBytes: cfin, Peer: pinfo}
		} else {
			return failStep(ctxRdy, "ERR_NET_PROTO")
		}
	}
	if __xar_v, ok := __xar_m.(SansStepRetry); ok {
		code := __xar_v.Code
		_ = code
		return SansStepRetry{Ctx: func() any { if ((dec == nil) || (hs0 == nil)) { return ctx }; return ctxWithHs(ctx, bag0, hs0) }(), Code: code}
	}
	if __xar_v, ok := __xar_m.(SansStepFatal); ok {
		code := __xar_v.Code
		_ = code
		return failStep(ctx, code)
	}
	if __xar_v, ok := __xar_m.(SansStepOk); ok {
		ctx1 := __xar_v.Ctx
		_ = ctx1
		out1 := __xar_v.OutBytes
		_ = out1
		if (end == n) {
			return SansStepOk{Ctx: ctx1, OutBytes: out1, Ev: SansEvNone{}}
		} else {
			return failStep(ctx1, "ERR_NET_PROTO")
		}
	}
	panic("non-exhaustive")
}

// Loop over one or more concatenated 5-byte-framed handshake records, retaining structured fragments across
// both batched records and single-record provider calls with zero per-record closure or hs-state re-encoding.
// local
func onHsRecordsLoop(ctx SansIoCoreCtx, cfg SansIoCfg, cred *SansIoClientCred, buf string, off int64, outAcc string, dec *struct{ Head SlotBag; Tail HsState }, tq int64, loMs int64, hiMs int64, outCap int64) SansIoStep {
	n := alLen(buf)
	cid := sansiocorectxCtxId(ctx)
	if (off == n) {
		return SansStepOk{Ctx: func() any { if (dec == nil) { return ctx }; return ctxWithHs(ctx, alHead(dec), alTail(dec)) }(), OutBytes: outAcc, Ev: SansEvNone{}}
	} else if (alWrap((off + 5)) > n) {
		return failStep(ctx, "ERR_NET_PROTO")
	} else {
		plen := tc.u16BeAt(buf, alWrap((off + 3)))
		end := alWrap((alWrap((off + 5)) + plen))
		if ((plen > maxCiphertext()) || (end > n)) {
			return failStep(ctx, "ERR_NET_PROTO")
		} else if (alTruthy(sansiocorectxWiped(ctx)) ||
			(sansiocorectxEpoch(ctx) > 0) ||
			(sansiocorectxSlotHandle(ctx) <= 0)) {
			return failStep(ctx, "ERR_STATE")
		} else {
			rec := alSub(buf, off, end)
			if ((alLen(outAcc) > 0) && (!alTruthy(ccsRecordP(rec)))) {
				return failStep(ctx, "ERR_NET_PROTO")
			} else if alTruthy(ccsRecordP(rec)) {
				if ((dec == nil) && (!alTruthy(ctxFragsValidP(ctx)))) {
					return failStep(ctx, "ERR_STATE")
				} else {
					return onHsRecordsLoop(ctx, cfg, cred, buf, end, outAcc, dec, tq, loMs, hiMs, outCap)
				}
			} else {
				hsBlob := sansiocorectxHsState(ctx)
				bagF := func() any { if (dec == nil) { return decodeSlotBag(hsBlob, 72) }; return nil }()
				bseq := func() any { if (bagF == nil) { return -1 }; return encHsFastSeq(hsBlob) }()
				cseq := sansiocorectxRxSeq(ctx)
				if ((dec == nil) && (!(bagF == nil)) && (bseq >= 0) && (cseq >= bseq)) {
					_ = stepEncHsFast(
						ctx,
						cfg,
						cred,
						bagF,
						cseq,
						sansiocorectxHsFragPieces(ctx),
						sansiocorectxHsFragLen(ctx),
						rec,
						tq,
						loMs,
						hiMs,
						outCap,
					)
					if false {
						wipeSlotBagBang(bagF)
						return failStep(ctx, e)
					}
					if false {
						_ = alTail(fr)
						if false {
							return onHsRecordsLoop(alHead(fr), cfg, cred, buf, end, outAcc, nil, tq, loMs, hiMs, outCap)
						}
						if false {
							_ = alTail(pr)
							if false {
								return onHsRecordsLoop(
									ctx,
									cfg,
									cred,
									buf,
									end,
									outAcc,
									alCons(bagF, alHead(pr)),
									tq,
									loMs,
									hiMs,
									outCap,
								)
							}
							if false {
								return finishEncStep(step, ctx, nil, bagF, nil, cid, end, n, outAcc)
							}
							panic("non-exhaustive")
						}
						panic("non-exhaustive")
					}
					panic("non-exhaustive")
				} else {
					cur := func() any { if (dec == nil) { return decodeCtxHs(ctx) }; return dec }()
					if (cur == nil) {
						return failStep(ctx, "ERR_STATE")
					} else {
						bag0 := alHead(cur)
						hs := alTail(cur)
						if ((hsstateStage(hs) == sansioStageChSent()) || (hsstateStage(hs) == sansioStageHrrSent())) {
							__xar_m := stepServerHello(ctx, cfg, bag0, hs, rec, outCap)
							if __xar_v, ok := __xar_m.(SansStepOk); ok {
								ctx1 := __xar_v.Ctx
								_ = ctx1
								out1 := __xar_v.OutBytes
								_ = out1
								return onHsRecordsLoop(
									ctx1,
									cfg,
									cred,
									buf,
									end,
									func() any { if (alLen(out1) == 0) { return outAcc }; return alCat(outAcc, out1) }(),
									nil,
									tq,
									loMs,
									hiMs,
									outCap,
								)
							}
							if __xar_v, ok := __xar_m.(SansStepDone); ok {
								ctxRdy := __xar_v.Ctx
								_ = ctxRdy
								return failStep(ctxRdy, "ERR_NET_PROTO")
							}
							if __xar_v, ok := __xar_m.(SansStepRetry); ok {
								ctxR := __xar_v.Ctx
								_ = ctxR
								code := __xar_v.Code
								_ = code
								return SansStepRetry{Ctx: ctxR, Code: code}
							}
							if __xar_v, ok := __xar_m.(SansStepFatal); ok {
								fid := __xar_v.CtxId
								_ = fid
								code := __xar_v.Code
								_ = code
								return SansStepFatal{CtxId: fid, Code: code}
							}
							panic("non-exhaustive")
						} else {
							_ = stepEncHsRecord(ctx, cfg, cred, bag0, hs, rec, tq, loMs, hiMs, outCap)
							if false {
								wipeSlotBagBang(bag0)
								return failStep(ctx, e)
							}
							if false {
								_ = alTail(pr)
								if false {
									return onHsRecordsLoop(
										ctx,
										cfg,
										cred,
										buf,
										end,
										outAcc,
										alCons(bag0, alHead(pr)),
										tq,
										loMs,
										hiMs,
										outCap,
									)
								}
								if false {
									return finishEncStep(step, ctx, dec, bag0, hs, cid, end, n, outAcc)
								}
								panic("non-exhaustive")
							}
							panic("non-exhaustive")
						}
					}
				}
			}
		}
	}
}

// Advance the sans-I/O TLS 1.3 handshake with optional mTLS client credential (handles HRR and CertificateRequest).
func sansioOnHsRecordMtls(ctx SansIoCoreCtx, cfg SansIoCfg, cred *SansIoClientCred, recBytes string, tq int64, loMs int64, hiMs int64, outCap int64) SansIoStep {
	if (alLen(recBytes) <= 0) {
		sansioWipeCtxSlotsBang(ctx)
		return SansStepFatal{CtxId: sansiocorectxCtxId(ctx), Code: "ERR_NET_PROTO"}
	} else {
		multi := ((alLen(recBytes) >= 5) && (alWrap((5 + tc.u16BeAt(recBytes, 3))) < alLen(recBytes)))
		minCap := func() any { if (cred == nil) { return 352 }; return alWrap((432 + alLen(sansioclientcredCertDer(cred)))) }()
		if (alTruthy(multi) && (outCap < minCap)) {
			return SansStepRetry{Ctx: ctx, Code: "ERR_SIZE"}
		} else {
			return onHsRecordsLoop(ctx, cfg, cred, recBytes, 0, "", nil, tq, loMs, hiMs, outCap)
		}
	}
}

// Advance the sans-I/O TLS 1.3 handshake by one record (or a concatenated multi-record flight).
func sansioOnHsRecord(ctx SansIoCoreCtx, cfg SansIoCfg, recBytes string, tq int64, loMs int64, hiMs int64, outCap int64) SansIoStep {
	return sansioOnHsRecordMtls(ctx, cfg, nil, recBytes, tq, loMs, hiMs, outCap)
}

// Validate one or more coalesced RFC 8446 Section 4.6.1 NewSessionTicket messages in body.
// local
func validNstLoop(body string, off int64, n int64, cnt int64) bool {
	if (off == n) {
		return (cnt > 0)
	} else if ((cnt >= 8) || (alWrap((off + 17)) > n) || (!(alAt(body, off) == 4))) {
		return nil
	} else {
		mlen := alWrap((4 + tc.u24BeAt(body, alWrap((off + 1)))))
		end := alWrap((off + mlen))
		if ((mlen < 17) || (end > n)) {
			return nil
		} else {
			msg := alSub(body, off, end)
			tOff := alWrap((13 + alAt(msg, 12)))
			if (alWrap((tOff + 2)) > mlen) {
				return nil
			} else {
				tlen := tc.u16BeAt(msg, tOff)
				if ((tlen <= 0) || (parseExtsExact(msg, alWrap((alWrap((tOff + 2)) + tlen))) == nil)) {
					return nil
				} else {
					return validNstLoop(body, end, n, alWrap((cnt + 1)))
				}
			}
		}
	}
}

// True iff body consists of 1..8 valid RFC 8446 NewSessionTicket handshake messages (discarded cleanly).
// local
func validNstP(body string) bool {
	return validNstLoop(body, 0, alLen(body), 0)
}

// Decrypt and authenticate one post-handshake ApplicationData record (type 23) via SecretSlot.
// Uses cached epoch RX key/IV/AES-GCM schedule with zero-copy in-place RFC 8446 §5.4 padding strip inside
// secret-slot-tls13-open; advances rx-seq (or rotates RX half on KeyUpdate); wipes on fatal error/alert.
func sansioOpenApp(ctx SansIoCoreCtx, recBytes string, outCap int64) SansIoStep {
	cid := sansiocorectxCtxId(ctx)
	pairSl := sansiocorectxSlotHandle(ctx)
	stag := readySlotStag(ctx)
	if (stag <= 0) {
		return failStep(ctx, "ERR_STATE")
	} else if ((sansiocorectxRxSeq(ctx) < 0) || (sansiocorectxRxSeq(ctx) >= sansiocorectxAeadLimit(ctx))) {
		return failStep(ctx, "ERR_LIMIT")
	} else if ((alLen(recBytes) < 22) ||
		(!(alAt(recBytes, 0) == 23)) ||
		(!(alAt(recBytes, 1) == 3)) ||
		(!(alAt(recBytes, 2) == 3)) ||
		(!(alWrap((5 + tc.u16BeAt(recBytes, 3))) == alLen(recBytes))) ||
		(tc.u16BeAt(recBytes, 3) > maxCiphertext())) {
		return failStep(ctx, "ERR_NET_PROTO")
	} else {
		sp := secretSlotTls13Open(stag, pairSl, sansiocorectxRxSeq(ctx), recBytes)
		if (sp == nil) {
			return failStep(ctx, "ERR_TLS_BAD_RECORD_MAC")
		} else {
			ict := alHead(sp)
			body := alTail(sp)
			if (ict == 0) {
				return failStep(ctx, "ERR_NET_PROTO")
			} else {
				ctxNext := makeSansiocorectx(
					cid,
					sansiocorectxEpoch(ctx),
					sansiocorectxTxSeq(ctx),
					alWrap((sansiocorectxRxSeq(ctx) + 1)),
					sansiocorectxAeadLimit(ctx),
					sansiocorectxSuiteId(ctx),
					nil,
					pairSl,
					"",
					nil,
					0,
				)
				if (ict == 23) {
					if (alLen(body) > maxPlaintext()) {
						return failStep(ctx, "ERR_NET_PROTO")
					} else if (alLen(body) > outCap) {
						return SansStepRetry{Ctx: ctx, Code: "ERR_SIZE"}
					} else {
						return SansStepOk{Ctx: ctxNext, OutBytes: body, Ev: SansEvPlaintext{Data: body}}
					}
				} else if (ict == 21) {
					if (!(alLen(body) == 2)) {
						return failStep(ctx, "ERR_NET_PROTO")
					} else {
						lvl := alAt(body, 0)
						desc := alAt(body, 1)
						if (!((lvl == 1) || (lvl == 2))) {
							return failStep(ctx, "ERR_NET_PROTO")
						} else if (desc == 0) {
							return SansStepOk{Ctx: ctxNext, OutBytes: "", Ev: SansEvCloseNotify{}}
						} else if ((lvl == 1) && (desc == 90)) {
							return SansStepOk{Ctx: ctxNext, OutBytes: "", Ev: SansEvNone{}}
						} else {
							ctxW := sansioScrubCtxBang(ctxNext)
							return SansStepOk{Ctx: ctxW, OutBytes: "", Ev: SansEvFatalAlert{Desc: desc}}
						}
					}
				} else if (ict == 22) {
					if ((alLen(body) == 5) &&
						(alAt(body, 0) == 24) &&
						(tc.u24BeAt(body, 1) == 1) &&
						(alAt(body, 4) <= 1)) {
						req := (alAt(body, 4) == 1)
						cipher := ctagToCipher(stag)
						hl := tc.tlsCipherHashLen(cipher)
						halg := cipherToHalg(cipher)
						txSec := secretSlotSlice(pairSl, 0, hl)
						rxSec := secretSlotSlice(pairSl, hl, hl)
						nrxSec := func() any { if (rxSec > 0) { return secretSlotHkdfExpand(halg, rxSec, sansioHkdfLabel(hl, "traffic upd", ""), hl) }; return 0 }()
						newPair := func() any { if ((txSec > 0) && (nrxSec > 0)) { return secretSlotConcat(txSec, nrxSec) }; return 0 }()
						_w := pqc.tlsSlotWipeAllBang(txSec, rxSec, nrxSec, 0)
						if (newPair <= 0) {
							return failStep(ctx, "ERR_STATE")
						} else {
							secretSlotWipeBang(pairSl)
							ctxKu := makeSansiocorectx(
								cid,
								alWrap((sansiocorectxEpoch(ctx) + 1)),
								sansiocorectxTxSeq(ctx),
								0,
								sansiocorectxAeadLimit(ctx),
								sansiocorectxSuiteId(ctx),
								nil,
								newPair,
								"",
								nil,
								0,
							)
							return SansStepOk{Ctx: ctxKu, OutBytes: "", Ev: SansEvKeyUpdate{UpdateReq: req}}
						}
					} else if alTruthy(validNstP(body)) {
						return SansStepOk{Ctx: ctxNext, OutBytes: "", Ev: SansEvNone{}}
					} else {
						return failStep(ctx, "ERR_NET_PROTO")
					}
				} else {
					return failStep(ctx, "ERR_NET_PROTO")
				}
			}
		}
	}
}

// Seal an inner plaintext with content type ict using cached TX key/IV/AES-GCM schedule for pair-slot at tx-seq.
// local
func sealInnerRecord(ctx SansIoCoreCtx, ict int64, body string, outCap int64) SansIoStep {
	cid := sansiocorectxCtxId(ctx)
	pairSl := sansiocorectxSlotHandle(ctx)
	need := alWrap((22 + alLen(body)))
	if (alTruthy(sansiocorectxWiped(ctx)) || (pairSl <= 0)) {
		return failStep(ctx, "ERR_STATE")
	} else if (sansiocorectxEpoch(ctx) < 1) {
		return SansStepRetry{Ctx: ctx, Code: "ERR_STATE"}
	} else {
		stag := readySlotStag(ctx)
		if (stag <= 0) {
			return failStep(ctx, "ERR_STATE")
		} else if ((sansiocorectxTxSeq(ctx) < 0) || (sansiocorectxTxSeq(ctx) >= sansiocorectxAeadLimit(ctx))) {
			return failStep(ctx, "ERR_LIMIT")
		} else if (alLen(body) > maxPlaintext()) {
			return failStep(ctx, "ERR_SIZE")
		} else if (outCap < need) {
			return SansStepRetry{Ctx: ctx, Code: "ERR_SIZE"}
		} else {
			wire := secretSlotTls13Seal(stag, pairSl, sansiocorectxTxSeq(ctx), ict, body)
			if (!(alLen(wire) == need)) {
				return failStep(ctx, "ERR_STATE")
			} else {
				return SansStepOk{Ctx: makeSansiocorectx(
					cid,
					sansiocorectxEpoch(ctx),
					alWrap((sansiocorectxTxSeq(ctx) + 1)),
					sansiocorectxRxSeq(ctx),
					sansiocorectxAeadLimit(ctx),
					sansiocorectxSuiteId(ctx),
					nil,
					pairSl,
					"",
					nil,
					0,
				), OutBytes: wire, Ev: SansEvNone{}}
			}
		}
	}
}

// Seal one application plaintext record (type 23) enforcing pre-Ready refusal, AEAD limits, and out-cap.
func sansioSealApp(ctx SansIoCoreCtx, pt string, outCap int64) SansIoStep {
	return sealInnerRecord(ctx, 23, pt, outCap)
}

// Seal a TLS 1.3 KeyUpdate record under the current TX key, then advance TX half of pair-slot strictly after sealing.
func sansioSealKeyUpdate(ctx SansIoCoreCtx, updateReq bool, outCap int64) SansIoStep {
	cid := sansiocorectxCtxId(ctx)
	pairSl := sansiocorectxSlotHandle(ctx)
	kuBody := hsMsg(24, bytesByte(func() any { if alTruthy(updateReq) { return 1 }; return 0 }()))
	if (!alTruthy(sansioCtxSlotsLiveP(ctx))) {
		return failStep(ctx, "ERR_STATE")
	} else if (outCap < 27) {
		return SansStepRetry{Ctx: ctx, Code: "ERR_SIZE"}
	} else {
		__xar_m := sealInnerRecord(ctx, 22, kuBody, outCap)
		if __xar_v, ok := __xar_m.(SansStepOk); ok {
			wire := __xar_v.OutBytes
			_ = wire
			cipher := readySlotCipher(sansiocorectxSuiteId(ctx), secretSlotLen(pairSl))
			hl := tc.tlsCipherHashLen(cipher)
			halg := cipherToHalg(cipher)
			txSec := secretSlotSlice(pairSl, 0, hl)
			rxSec := secretSlotSlice(pairSl, hl, hl)
			ntxSec := func() any { if (txSec > 0) { return secretSlotHkdfExpand(halg, txSec, sansioHkdfLabel(hl, "traffic upd", ""), hl) }; return 0 }()
			newPair := func() any { if ((ntxSec > 0) && (rxSec > 0)) { return secretSlotConcat(ntxSec, rxSec) }; return 0 }()
			_w := pqc.tlsSlotWipeAllBang(txSec, rxSec, ntxSec, 0)
			if (newPair <= 0) {
				return failStep(ctx, "ERR_STATE")
			} else {
				secretSlotWipeBang(pairSl)
				return SansStepOk{Ctx: makeSansiocorectx(
					cid,
					alWrap((sansiocorectxEpoch(ctx) + 1)),
					0,
					sansiocorectxRxSeq(ctx),
					sansiocorectxAeadLimit(ctx),
					sansiocorectxSuiteId(ctx),
					nil,
					newPair,
					"",
					nil,
					0,
				), OutBytes: wire, Ev: SansEvNone{}}
			}
		}
		if __xar_v, ok := __xar_m.(SansStepRetry); ok {
			ctxR := __xar_v.Ctx
			_ = ctxR
			code := __xar_v.Code
			_ = code
			return SansStepRetry{Ctx: ctxR, Code: code}
		}
		if __xar_v, ok := __xar_m.(SansStepFatal); ok {
			fid := __xar_v.CtxId
			_ = fid
			code := __xar_v.Code
			_ = code
			return SansStepFatal{CtxId: fid, Code: code}
		}
		if _, ok := __xar_m.(SansStepDone); ok {
			return failStep(ctx, "ERR_STATE")
		}
		panic("non-exhaustive")
	}
}

// Seal a TLS 1.3 authenticated close_notify alert (level=1 warning, desc=0) under the current TX key.
func sansioSealCloseNotify(ctx SansIoCoreCtx, outCap int64) SansIoStep {
	if (!alTruthy(sansioCtxSlotsLiveP(ctx))) {
		return failStep(ctx, "ERR_STATE")
	} else {
		return sealInnerRecord(ctx, 21, alCat(bytesByte(1), bytesByte(0)), outCap)
	}
}

// Unconditionally wipe every SecretSlot referenced by ctx and return an idempotently scrubbed ctx.
func sansioScrubCtxBang(ctx SansIoCoreCtx) SansIoCoreCtx {
	_w := sansioWipeCtxSlotsBang(ctx)
	return makeSansiocorectx(
		sansiocorectxCtxId(ctx),
		sansiocorectxEpoch(ctx),
		sansiocorectxTxSeq(ctx),
		sansiocorectxRxSeq(ctx),
		sansiocorectxAeadLimit(ctx),
		sansiocorectxSuiteId(ctx),
		true,
		0,
		"",
		nil,
		0,
	)
}

// Build an RFC 8446 ServerHello handshake message for (sh-rand, cipher, group, server-share).
// local
func buildServerHelloMsg(shRand string, cipher int64, grp int64, share string) string {
	exts := alCat(tlsExt(43, alCat(bytesByte(3), bytesByte(4))), tlsExt(51, encodeKeyShareEntry(grp, share)))
	var sb Strbuf = strbufNew(alWrap((48 + alLen(exts)))) // !unique
	var sb_2 Strbuf = strbufPushByteBang(strbufPushByteBang(sb, 3), 3) // !unique
	var sb_3 Strbuf = strbufPushByteBang(strbufPushStrBang(sb_2, shRand), 0) // !unique
	var sb_4 Strbuf = strbufPushByteBang(pushU16Be(sb_3, cipher), 0) // !unique
	var sb_5 Strbuf = strbufPushStrBang(pushU16Be(sb_4, alLen(exts)), exts) // !unique
	return hsMsg(2, strbufToStr(sb_5))
}

// Build an RFC 8446 Certificate handshake message from DER cert list.
// local
// !unique: sb: !strbuf
func buildCertEntriesLoop(ders []string, sb Strbuf) string {
	if (ders == nil) {
		return strbufToStr(sb)
	} else {
		d := alHead(ders)
		var s1 Strbuf = pushU16Be(strbufPushStrBang(pushU24Be(sb, alLen(d)), d), 0) // !unique
		return buildCertEntriesLoop(alTail(ders), s1)
	}
}

// Encode an RFC 8446 Certificate handshake message with empty context.
// local
func buildCertMsg(ders []string) string {
	entries := buildCertEntriesLoop(ders, strbufNew(256))
	var sb Strbuf = strbufPushStrBang(
		pushU24Be(strbufPushByteBang(strbufNew(alWrap((4 + alLen(entries)))), 0), alLen(entries)),
		entries,
	) // !unique
	return hsMsg(11, strbufToStr(sb))
}

// Parse ClientHello record header & first key_share entry with full bounds checks.
// local
func extractChFirstKex(chRec string) r.Result[[]any, string] {
	if ((alLen(chRec) < 50) ||
		(!(alAt(chRec, 0) == 22)) ||
		(!(alWrap((5 + tc.u16BeAt(chRec, 3))) == alLen(chRec)))) {
		return r.err("ERR_NET_PROTO")
	} else {
		chMsg := alSub(chRec, 5, alLen(chRec))
		clen := alLen(chMsg)
		if ((clen < 42) || (!(alAt(chMsg, 0) == 1)) || (!(alWrap((4 + tc.u24BeAt(chMsg, 1))) == clen))) {
			return r.err("ERR_NET_PROTO")
		} else {
			csOff := alWrap((39 + alAt(chMsg, 38)))
			if (alWrap((csOff + 2)) > clen) {
				return r.err("ERR_NET_PROTO")
			} else {
				compOff := alWrap((alWrap((csOff + 2)) + tc.u16BeAt(chMsg, csOff)))
				if (alWrap((compOff + 1)) > clen) {
					return r.err("ERR_NET_PROTO")
				} else {
					extOff := alWrap((alWrap((compOff + 1)) + alAt(chMsg, compOff)))
					if (extOff > clen) {
						return r.err("ERR_NET_PROTO")
					} else {
						exts := parseExtsExact(chMsg, extOff)
						if ((exts == nil) || (!(alHas(exts, 51)))) {
							return r.err("ERR_NET_PROTO")
						} else {
							ks := alGet(exts, 51)
							if (alLen(ks) < 6) {
								return r.err("ERR_NET_PROTO")
							} else {
								grp := tc.u16BeAt(ks, 2)
								klen := tc.u16BeAt(ks, 4)
								if ((klen <= 0) || (alWrap((6 + klen)) > alLen(ks))) {
									return r.err("ERR_NET_PROTO")
								} else {
									return r.ok([]any{chMsg, grp, alSub(ks, 6, alWrap((6 + klen)))})
								}
							}
						}
					}
				}
			}
		}
	}
}

// Build a complete RFC 8446 + X25519MLKEM768 server flight (ServerHello rec || Encrypted EE+Cert+CV+Fin rec)
// answering a ClientHello record, returning (flight-wire . (s-ap-sec . c-ap-sec)) for self-tests and peer tests.
func sansioBuildServerFlight(chRec string, cipher int64, alpn string, certDers []string, ed25519Seed32 string, srvSeed32 string) r.Result[struct{ Head string; Tail struct{ Head string; Tail string } }, string] {
	if ((!(alLen(ed25519Seed32) == 32)) || (!(alLen(srvSeed32) == 32)) || (certDers == nil)) {
		return r.err("ERR_ARG")
	} else {
		_ = extractChFirstKex(chRec)
		if false {
			return r.err(e)
		}
		if false {
			chMsg := alAt(parsed, 0)
			grp := alAt(parsed, 1)
			cShare := alAt(parsed, 2)
			shRand := tc.hkdfExpandLabelH(32, srvSeed32, "srv sh rand", "", 32)
			sxSk := tc.hkdfExpandLabelH(32, srvSeed32, "srv x25519 sk", "", 32)
			mlM := tc.hkdfExpandLabelH(32, srvSeed32, "srv mlkem m", "", 32)
			kexR := func() any {
				if (grp == grpX25519Mlkem768()) {
					_ = kem.x25519Mlkem768ServerEncaps(cShare, mlM, sxSk)
					if false {
						return r.err(e)
					}
					if false {
						return r.ok(alCons(kem.kemencCt(enc), kem.kemencSs(enc)))
					}
					return nil
				} else {
					_ = c.x25519Base(sxSk)
					if false {
						return r.err(e)
					}
					if false {
						_ = c.x25519(sxSk, cShare)
						if false {
							return r.err(e)
						}
						if false {
							return r.ok(alCons(spub, sh))
						}
						return nil
					}
					return nil
				}
			}()
			_ = kexR
			if false {
				return r.err("ERR_STATE")
			}
			if false {
				sShare := alHead(kpr)
				shared := alTail(kpr)
				shMsg := buildServerHelloMsg(shRand, cipher, grp, sShare)
				hl := tc.tlsCipherHashLen(cipher)
				z := tc.zeroBytes(hl)
				emptyH := tc.tlsHash(hl, "")
				early := tc.hkdfExtractH(hl, z, z)
				dEarly := tc.hkdfExpandLabelH(hl, early, "derived", emptyH, hl)
				hsSec := tc.hkdfExtractH(hl, dEarly, shared)
				trSh := alCat(chMsg, shMsg)
				thSh := tc.tlsHash(hl, trSh)
				sHs := tc.hkdfExpandLabelH(hl, hsSec, "s hs traffic", thSh, hl)
				master := tc.hkdfExtractH(hl, tc.hkdfExpandLabelH(hl, hsSec, "derived", emptyH, hl), z)
				eeExts := buildAlpnExt(alpn)
				eeMsg := hsMsg(8, alCat(tc.bytesU16Be(alLen(eeExts)), eeExts))
				certMsg := buildCertMsg(certDers)
				trCert := alCat(trSh, alCat(eeMsg, certMsg))
				thCert := tc.tlsHash(hl, trCert)
				cvInput := alCat("                                                                ", alCat("TLS 1.3, server CertificateVerify", alCat(bytesByte(0), thCert)))
				_ = c.ed25519Sign(ed25519Seed32, cvInput)
				if false {
					return r.err("ERR_STATE")
				}
				if false {
					cvMsg := hsMsg(15, alCat(tc.bytesU16Be(2055), alCat(tc.bytesU16Be(alLen(cvSig)), cvSig)))
					trCv := alCat(trCert, cvMsg)
					thCv := tc.tlsHash(hl, trCv)
					sfk := tc.hkdfExpandLabelH(hl, sHs, "finished", "", hl)
					sfinMsg := hsMsg(20, tc.tlsHmac(hl, sfk, thCv))
					thSf := tc.tlsHash(hl, alCat(trCv, sfinMsg))
					sAp := tc.hkdfExpandLabelH(hl, master, "s ap traffic", thSf, hl)
					cAp := tc.hkdfExpandLabelH(hl, master, "c ap traffic", thSf, hl)
					inner := alCat(eeMsg, alCat(certMsg, alCat(cvMsg, alCat(sfinMsg, bytesByte(22)))))
					skeySl := pqc.tlsSlotFromKey(tc.tlsTrafficKey(cipher, sHs))
					siv := tc.tlsTrafficIv(cipher, sHs)
					aad := alCat(bytesByte(23), alCat(bytesByte(3), alCat(bytesByte(3), tc.bytesU16Be(alWrap((alLen(inner) + 16))))))
					if ((skeySl <= 0) || (!(alLen(siv) == 12))) {
						if (skeySl > 0) {
							secretSlotWipeBang(skeySl)
						}
						return r.err("ERR_STATE")
					} else {
						ct := pqc.tlsSlotSeal(cipher, skeySl, sansioTlsNonce(siv, 0), aad, inner)
						_w := secretSlotWipeBang(skeySl)
						if (!(alLen(ct) == alWrap((alLen(inner) + 16)))) {
							return r.err("ERR_STATE")
						} else {
							return r.ok(alCons(alCat(sansioBuildRecord(22, 3, shMsg), alCat(aad, ct)), alCons(sAp, cAp)))
						}
					}
				}
				panic("non-exhaustive")
			}
			panic("non-exhaustive")
		}
		panic("non-exhaustive")
	}
}

// Build the deterministic RFC 8446 + X25519MLKEM768 boot self-test fixture matching
// os_net_tls_native/tls-sans-io-port-self-test-p (sni="selftest.lan", alpn="http/1.1", seed32).
// Returns (self-test-pin32 . self-test-flight-wire).
func sansioSelfTestFixture() struct{ Head string; Tail string } {
	srvEdSeed := alCat("SelftestEd25519K", "eySeed0123456789")
	srvKexSeed := alCat("SelftestKexSeed!", "9876543210fedcba")
	cliSeed32 := alCat("0123456789abcdef", "fedcba9876543210")
	edPub := func() any {
		_ = c.ed25519PublicKey(srvEdSeed)
		if false {
			return p
		}
		if false {
			return ""
		}
		return nil
	}()
	spec := x509.makeCertbuildspec(
		1,
		[]any{alCons("CN", "selftest.lan")},
		[]any{alCons("CN", "selftest.lan")},
		1700000000,
		1700000500,
		nil,
		nil,
		0,
		xext.kuDigitalSignature(),
		[]any{xext.oidEkuServerAuth()},
		[]any{"selftest.lan"},
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
	)
	certDer := func() any {
		_ = x509.x509BuildSelfSigned(spec, x509.prived25519(srvEdSeed, edPub))
		if false {
			return d
		}
		if false {
			return ""
		}
		return nil
	}()
	pin32 := func() any {
		_ = sansioX509PubkeyPin(xext.pked25519(edPub))
		if false {
			return p
		}
		if false {
			return ""
		}
		return nil
	}()
	cfg := makeSansiocfg(3, 1, "selftest.lan", "http/1.1", nil, []any{pin32}, 100)
	_ = sansioInitCh(cfg, cliSeed32, 4096)
	if false {
		return struct{ Head string; Tail string }{Head: "", Tail: ""}
	}
	if false {
		_w := sansioScrubCtxBang(alHead(initPr))
		_ = sansioBuildServerFlight(
			alTail(initPr),
			sansioCsAes128Gcm(),
			"http/1.1",
			[]any{certDer},
			srvEdSeed,
			srvKexSeed,
		)
		if false {
			return struct{ Head string; Tail string }{Head: "", Tail: ""}
		}
		if false {
			return struct{ Head string; Tail string }{Head: pin32, Tail: alHead(tup)}
		}
		panic("non-exhaustive")
	}
	panic("non-exhaustive")
}

