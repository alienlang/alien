// [Alien pure view (go) | 28 fns, 3 structs | 0 effectful]
package acr_tls_psk

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// module acr_tls_psk

// export: tlsclientticket, make-tlsclientticket, tlsclientticket-cipher, tlsclientticket-psk, tlsclientticket-peer-cert, tlsclientticket-alpn, tlsserverticket, make-tlsserverticket, tlsserverticket-psk, tlsserverticket-peer-cert, tlschpsk, tls-psk-max-lifetime, tls-psk-len, tls-psk-derive-hs-secrets, tls-psk-resumption-master, tls-psk-from-nonce, tls-psk-binder-key, tls-psk-compute-binder, tls-psk-kex-modes-ext, tls-psk-seal-server-ticket, tls-psk-open-server-ticket, tls-psk-build-nst, tls-psk-parse-nst, tls-psk-encode-client-ticket, tls-psk-decode-client-ticket, tls-psk-client-fresh-p, tls-psk-append-ch-ext, tls-psk-parse-ch-ext, tls-psk-check-last-ext, tls-psk-select-identity, tls-psk-ticket-key-32

// import acr_tls_crypto

// RFC 8446 §4.6.1 maximum ticket_lifetime: 7 days (604800 seconds).
func tlsPskMaxLifetime() int64 {
	return 604800
}

// Client-side stored resumption ticket parsed from NewSessionTicket + handshake state.
type TLSClientTicket struct {
	Cipher int64
	ReceivedAt int64
	Lifetime int64
	AgeAdd int64
	Psk string
	Alpn string
	Ticket string
	PeerCert string
}

func makeTlsclientticket(cipher int64, receivedAt int64, lifetime int64, ageAdd int64, psk string, alpn string, ticket string, peerCert string) TLSClientTicket {
	return TLSClientTicket{Cipher: cipher, ReceivedAt: receivedAt, Lifetime: lifetime, AgeAdd: ageAdd, Psk: psk, Alpn: alpn, Ticket: ticket, PeerCert: peerCert}
}

// Decrypted and authenticated server-side ticket payload.
type TLSServerTicket struct {
	Cipher int64
	IssuedAt int64
	Lifetime int64
	AgeAdd int64
	Psk string
	Alpn string
	PeerCert string
}

func makeTlsserverticket(cipher int64, issuedAt int64, lifetime int64, ageAdd int64, psk string, alpn string, peerCert string) TLSServerTicket {
	return TLSServerTicket{Cipher: cipher, IssuedAt: issuedAt, Lifetime: lifetime, AgeAdd: ageAdd, Psk: psk, Alpn: alpn, PeerCert: peerCert}
}

// Parsed ClientHello pre_shared_key extension: identities (list of (identity . obfuscated-age)),
// binders (list of binder strings), and truncated ClientHello byte length for binder HMAC.
type TLSChPsk struct {
	Identities []struct{ Head string; Tail int64 }
	Binders []string
	TruncLen int64
}

func makeTlschpsk(identities []struct{ Head string; Tail int64 }, binders []string, truncLen int64) TLSChPsk {
	return TLSChPsk{Identities: identities, Binders: binders, TruncLen: truncLen}
}

// Encode an unsigned 64-bit non-negative integer as 8 big-endian bytes.
// local
func u64Be(v int64) string {
	return alCat(bytesU32Be(alShr(v, 32)), bytesU32Be((v & 4294967295)))
}

// Decode 8 big-endian bytes at offset off as a fixnum (valid for epoch timestamps).
// local
func u64BeAt(s string, off int64) int64 {
	return (alWrap(alShl(bytesU32beAt(s, off), 32)) | bytesU32beAt(s, alWrap((off + 4))))
}

// Derive a 32-byte server ticket encryption key from a raw 32-byte key or arbitrary passphrase.
func tlsPskTicketKey32(raw string) string {
	if (alLen(raw) == 32) {
		return raw
	} else {
		return sha256(alCat("alien-tls13-ticket-key:", raw))
	}
}

// Resumption PSK length (the suite's Hash.length): 48 for TLS_AES_256_GCM_SHA384, else 32.
func tlsPskLen(cipher int64) int64 {
	return tlsCipherHashLen(cipher)
}

// Hash length of a secret: 48 for a SHA-384 secret, 32 for any other.
// local
func secretHl(secret string) int64 {
	if (alLen(secret) == 48) {
		return 48
	} else {
		return 32
	}
}

// Derive cipher's TLS 1.3 handshake secrets and record keys from a Hash.length PSK ("" for a full handshake,
// which uses the all-zero PSK) and the (EC)DHE shared secret (psk_dhe_ke forward secrecy).
func tlsPskDeriveHsSecrets(psk string, shared string, chShHash string, cipher int64) map[AlSym]string {
	hl := tlsCipherHashLen(cipher)
	early := hkdfExtractH(
		hl,
		zeroBytes(hl),
		func() any { if alEqual(psk, "") { return zeroBytes(hl) }; return psk }(),
	)
	derived := deriveSecretH(hl, early, "derived", "")
	hs := hkdfExtractH(hl, derived, shared)
	cHs := hkdfExpandLabelH(hl, hs, "c hs traffic", chShHash, hl)
	sHs := hkdfExpandLabelH(hl, hs, "s hs traffic", chShHash, hl)
	return map[AlSym]string{
		alSym("hs-secret"): hs,
		alSym("c-hs"): cHs,
		alSym("s-hs"): sHs,
		alSym("c-key"): tlsTrafficKey(cipher, cHs),
		alSym("c-iv"): tlsTrafficIv(cipher, cHs),
		alSym("s-key"): tlsTrafficKey(cipher, sHs),
		alSym("s-iv"): tlsTrafficIv(cipher, sHs),
	}
}

// Derive resumption_master_secret from handshake_secret and transcript hash through client Finished.
func tlsPskResumptionMaster(hsSecret string, fullTh string) string {
	hl := secretHl(hsSecret)
	derived := deriveSecretH(hl, hsSecret, "derived", "")
	master := hkdfExtractH(hl, derived, zeroBytes(hl))
	return hkdfExpandLabelH(hl, master, "res master", fullTh, hl)
}

// Derive per-ticket resumption PSK: HKDF-Expand-Label(resumption_master_secret, "resumption", nonce, Hash.length).
func tlsPskFromNonce(resMaster string, nonce string) string {
	hl := secretHl(resMaster)
	return hkdfExpandLabelH(hl, resMaster, "resumption", nonce, hl)
}

// Derive the resumption PSK binder finished_key from a 32- or 48-byte PSK (RFC 8446 §4.2.11.2).
func tlsPskBinderKey(psk string) string {
	hl := secretHl(psk)
	early := hkdfExtractH(hl, zeroBytes(hl), psk)
	bkey := deriveSecretH(hl, early, "res binder", "")
	return hkdfExpandLabelH(hl, bkey, "finished", "", hl)
}

// Compute the Hash.length PSK binder HMAC over the truncated ClientHello transcript hash.
func tlsPskComputeBinder(psk string, truncTh string) string {
	return tlsHmac(secretHl(psk), tlsPskBinderKey(psk), truncTh)
}

// Seal a server ticket blob with ChaCha20-Poly1305 under ticket-key and a 12-byte random nonce.
func tlsPskSealServerTicket(ticketKey string, nonce12 string, tkt TLSServerTicket) string {
	alpn := tlsserverticketAlpn(tkt)
	peer := tlsserverticketPeerCert(tkt)
	pt := alCat("ATK1", bytesU16Be(tlsserverticketCipher(tkt)), u64Be(tlsserverticketIssuedAt(tkt)), bytesU32Be(tlsserverticketLifetime(tkt)), bytesU32Be(tlsserverticketAgeAdd(tkt)), tlsserverticketPsk(tkt), bytesU16Be(alLen(alpn)), alpn, bytesU32Be(alLen(peer)), peer)
	return alCat(nonce12, bytesChacha20Poly1305Seal(ticketKey, nonce12, "alien-tls13-ticket-v1", pt))
}

// Unseal and validate a server ticket blob; returns nil on tamper, wrong key, bad format, or expiry.
func tlsPskOpenServerTicket(ticketKey string, blob string, nowSec int64) *TLSServerTicket {
	if (alLen(blob) < 88) {
		return nil
	} else {
		nonce := alSub(blob, 0, 12)
		ct := alSub(blob, 12, alLen(blob))
		pt := bytesChacha20Poly1305Open(ticketKey, nonce, "alien-tls13-ticket-v1", ct)
		pl := func() any { if ((pt == nil) || (alLen(pt) < 6)) { return 32 }; return tlsPskLen(u16BeAt(pt, 4)) }()
		if ((pt == nil) || (alLen(pt) < alWrap((28 + pl))) || (!(alEqual(alSub(pt, 0, 4), "ATK1")))) {
			return nil
		} else {
			cipher := u16BeAt(pt, 4)
			issued := u64BeAt(pt, 6)
			life := bytesU32beAt(pt, 14)
			ageAdd := bytesU32beAt(pt, 18)
			psk := alSub(pt, 22, alWrap((22 + pl)))
			alen := u16BeAt(pt, alWrap((22 + pl)))
			pOff := alWrap((alWrap((24 + pl)) + alen))
			if ((life > tlsPskMaxLifetime()) ||
				(life <= 0) ||
				(issued < 0) ||
				(nowSec < issued) ||
				(alWrap((nowSec - issued)) >= life) ||
				(alWrap((pOff + 4)) > alLen(pt))) {
				return nil
			} else {
				alpn := alSub(pt, alWrap((24 + pl)), pOff)
				plen := bytesU32beAt(pt, pOff)
				pEnd := alWrap((alWrap((pOff + 4)) + plen))
				if (!(pEnd == alLen(pt))) {
					return nil
				} else {
					return makeTlsserverticket(
						cipher,
						issued,
						life,
						ageAdd,
						psk,
						alpn,
						alSub(pt, alWrap((pOff + 4)), pEnd),
					)
				}
			}
		}
	}
}

// Build a RFC 8446 §4.6.1 NewSessionTicket handshake message (type 4).
func tlsPskBuildNst(lifetime int64, ageAdd int64, nonce string, ticket string) string {
	life := func() any { if (lifetime > tlsPskMaxLifetime()) { return tlsPskMaxLifetime() }; return lifetime }()
	body := alCat(bytesU32Be(life), bytesU32Be(ageAdd), bytesByte(alLen(nonce)), nonce, bytesU16Be(alLen(ticket)), ticket, bytesU16Be(0))
	return alCat(bytesByte(4), bytesU24Be(alLen(body)), body)
}

// Parse a validated NewSessionTicket handshake message (type 4) into a TLSClientTicket.
// Rejects lifetime == 0 or lifetime > 604800 (7 days, RFC 8446 §4.6.1).
func tlsPskParseNst(msg string, resMaster string, cipher int64, alpn string, peerCert string, nowSec int64) *TLSClientTicket {
	n := alLen(msg)
	if ((n < 17) || (!(alAt(msg, 0) == 4)) || (!(alLen(resMaster) == tlsPskLen(cipher)))) {
		return nil
	} else {
		life := bytesU32beAt(msg, 4)
		ageAdd := bytesU32beAt(msg, 8)
		nlen := alAt(msg, 12)
		tOff := alWrap((13 + nlen))
		if ((life <= 0) || (life > tlsPskMaxLifetime()) || (alWrap((tOff + 2)) > n)) {
			return nil
		} else {
			nonce := alSub(msg, 13, tOff)
			tlen := u16BeAt(msg, tOff)
			eOff := alWrap((alWrap((tOff + 2)) + tlen))
			if ((tlen == 0) || (alWrap((eOff + 2)) > n)) {
				return nil
			} else {
				psk := tlsPskFromNonce(resMaster, nonce)
				tkt := alSub(msg, alWrap((tOff + 2)), eOff)
				return makeTlsclientticket(cipher, nowSec, life, ageAdd, psk, alpn, tkt, peerCert)
			}
		}
	}
}

// Serialize a TLSClientTicket to an opaque binary string for caller storage.
func tlsPskEncodeClientTicket(tkt TLSClientTicket) string {
	alpn := tlsclientticketAlpn(tkt)
	blob := tlsclientticketTicket(tkt)
	peer := tlsclientticketPeerCert(tkt)
	return alCat("ACT1", bytesU16Be(tlsclientticketCipher(tkt)), u64Be(tlsclientticketReceivedAt(tkt)), bytesU32Be(tlsclientticketLifetime(tkt)), bytesU32Be(tlsclientticketAgeAdd(tkt)), tlsclientticketPsk(tkt), bytesU16Be(alLen(alpn)), alpn, bytesU16Be(alLen(blob)), blob, bytesU32Be(alLen(peer)), peer)
}

// Keep cached tickets usable only inside their original wall-clock lifetime.
func tlsPskClientFreshP(tkt TLSClientTicket, nowSec int64) bool {
	received := tlsclientticketReceivedAt(tkt)
	return ((received >= 0) &&
		(nowSec >= received) &&
		(alWrap((nowSec - received)) < tlsclientticketLifetime(tkt)))
}

// Deserialize a TLSClientTicket from a binary string; returns nil if malformed or expired.
func tlsPskDecodeClientTicket(s string, nowSec int64) *TLSClientTicket {
	if ((alLen(s) < 62) ||
		(!(alEqual(alSub(s, 0, 4), "ACT1"))) ||
		(alLen(s) < alWrap((30 + tlsPskLen(u16BeAt(s, 4)))))) {
		return nil
	} else {
		cipher := u16BeAt(s, 4)
		pl := tlsPskLen(cipher)
		recvAt := u64BeAt(s, 6)
		life := bytesU32beAt(s, 14)
		ageAdd := bytesU32beAt(s, 18)
		psk := alSub(s, 22, alWrap((22 + pl)))
		alen := u16BeAt(s, alWrap((22 + pl)))
		bOff := alWrap((alWrap((24 + pl)) + alen))
		if ((life <= 0) ||
			(life > tlsPskMaxLifetime()) ||
			(recvAt < 0) ||
			(nowSec < recvAt) ||
			(alWrap((nowSec - recvAt)) >= life) ||
			(alWrap((bOff + 2)) > alLen(s))) {
			return nil
		} else {
			alpn := alSub(s, alWrap((24 + pl)), bOff)
			blen := u16BeAt(s, bOff)
			pOff := alWrap((alWrap((bOff + 2)) + blen))
			if ((blen == 0) || (alWrap((pOff + 4)) > alLen(s))) {
				return nil
			} else {
				blob := alSub(s, alWrap((bOff + 2)), pOff)
				plen := bytesU32beAt(s, pOff)
				pEnd := alWrap((alWrap((pOff + 4)) + plen))
				if (!(pEnd == alLen(s))) {
					return nil
				} else {
					return makeTlsclientticket(
						cipher,
						recvAt,
						life,
						ageAdd,
						psk,
						alpn,
						blob,
						alSub(s, alWrap((pOff + 4)), pEnd),
					)
				}
			}
		}
	}
}

// Build psk_key_exchange_modes extension (45) offering only psk_dhe_ke (1).
func tlsPskKexModesExt() string {
	return alCat(bytesU16Be(45), bytesU16Be(2), bytesByte(1), bytesByte(1))
}

// Append psk_key_exchange_modes (45) + pre_shared_key (41, LAST extension!) to an existing ClientHello
// message and fill the exact binder HMAC over the truncated transcript (prefix || truncated ClientHello),
// hashed with the ticket suite's hash (binder length bl = Hash.length).
func tlsPskAppendChExt(chBase string, tkt TLSClientTicket, nowSec int64, transcriptPfx string) string {
	bl := tlsPskLen(tlsclientticketCipher(tkt))
	ageS := alWrap((nowSec - tlsclientticketReceivedAt(tkt)))
	ageMs := func() any { if (ageS < 0) { return 0 }; return alWrap((ageS * 1000)) }()
	obfAge := (alWrap((ageMs + tlsclientticketAgeAdd(tkt))) & 4294967295)
	ident := tlsclientticketTicket(tkt)
	idEntry := alCat(bytesU16Be(alLen(ident)), ident, bytesU32Be(obfAge))
	pskExtLen := alWrap((alWrap((2 + alLen(idEntry))) + alWrap((3 + bl))))
	pskPrefix := alCat(tlsPskKexModesExt(), bytesU16Be(41), bytesU16Be(pskExtLen), bytesU16Be(alLen(idEntry)), idEntry)
	addTotal := alWrap((alLen(pskPrefix) + alWrap((3 + bl))))
	sidLen := alAt(chBase, 38)
	csOff := alWrap((39 + sidLen))
	csLen := u16BeAt(chBase, csOff)
	compOff := alWrap((alWrap((csOff + 2)) + csLen))
	compLen := alAt(chBase, compOff)
	extLenOff := alWrap((alWrap((compOff + 1)) + compLen))
	oldExtLen := u16BeAt(chBase, extLenOff)
	newExtLen := alWrap((oldExtLen + addTotal))
	oldBodyLen := u24BeAt(chBase, 1)
	newBodyLen := alWrap((oldBodyLen + addTotal))
	if (newExtLen > 65535) {
		return chBase
	} else {
		truncCh := alCat(bytesByte(1), bytesU24Be(newBodyLen), alSub(chBase, 4, extLenOff), bytesU16Be(newExtLen), alSub(chBase, alWrap((extLenOff + 2)), alLen(chBase)), pskPrefix)
		binder := tlsPskComputeBinder(tlsclientticketPsk(tkt), tlsHash(bl, alCat(transcriptPfx, truncCh)))
		return alCat(truncCh, bytesU16Be(alWrap((1 + bl))), bytesByte(bl), binder)
	}
}

// Walk ClientHello extensions to verify extension 41 (if present) is strictly the LAST extension.
// local
func tlsPskLastExtLoop(ch string, off int64, end int64, seenPsk bool) bool {
	if (off == end) {
		return true
	} else if alTruthy(seenPsk) {
		return nil
	} else if (alWrap((off + 4)) > end) {
		return nil
	} else {
		etype := u16BeAt(ch, off)
		elen := u16BeAt(ch, alWrap((off + 2)))
		nxt := alWrap((alWrap((off + 4)) + elen))
		if (nxt > end) {
			return nil
		} else {
			return tlsPskLastExtLoop(ch, nxt, end, (etype == 41))
		}
	}
}

// Return true iff ClientHello extensions are well-formed and pre_shared_key (41), if present, is last.
func tlsPskCheckLastExt(ch string) bool {
	if (alLen(ch) < 44) {
		return nil
	} else {
		sidLen := alAt(ch, 38)
		csOff := alWrap((39 + sidLen))
		if (alWrap((csOff + 2)) > alLen(ch)) {
			return nil
		} else {
			csLen := u16BeAt(ch, csOff)
			compOff := alWrap((alWrap((csOff + 2)) + csLen))
			if (alWrap((compOff + 1)) > alLen(ch)) {
				return nil
			} else {
				extOff := alWrap((alWrap((compOff + 1)) + alAt(ch, compOff)))
				if (alWrap((extOff + 2)) > alLen(ch)) {
					return nil
				} else {
					extEnd := alWrap((alWrap((extOff + 2)) + u16BeAt(ch, extOff)))
					if (!(extEnd == alLen(ch))) {
						return nil
					} else {
						return tlsPskLastExtLoop(ch, alWrap((extOff + 2)), extEnd, nil)
					}
				}
			}
		}
	}
}

// Parse PskIdentity list inside pre_shared_key extension body.
// local
func tlsPskParseIds(body string, off int64, end int64, acc []struct{ Head string; Tail int64 }) *[]struct{ Head string; Tail int64 } {
	if (off == end) {
		return reverse(acc)
	} else if (alWrap((off + 6)) > end) {
		return nil
	} else {
		ilen := u16BeAt(body, off)
		aOff := alWrap((alWrap((off + 2)) + ilen))
		nxt := alWrap((aOff + 4))
		if ((ilen == 0) || (nxt > end)) {
			return nil
		} else {
			return tlsPskParseIds(
				body,
				nxt,
				end,
				alCons(alCons(alSub(body, alWrap((off + 2)), aOff), bytesU32beAt(body, aOff)), acc),
			)
		}
	}
}

// Parse PskBinderEntry list inside pre_shared_key extension body.
// local
func tlsPskParseBinders(body string, off int64, end int64, acc []string) *[]string {
	if (off == end) {
		return reverse(acc)
	} else if (off >= end) {
		return nil
	} else {
		blen := alAt(body, off)
		nxt := alWrap((alWrap((off + 1)) + blen))
		if ((blen < 32) || (nxt > end)) {
			return nil
		} else {
			return tlsPskParseBinders(body, nxt, end, alCons(alSub(body, alWrap((off + 1)), nxt), acc))
		}
	}
}

// Parse ClientHello pre_shared_key extension body (verified to be the last extension in ch).
func tlsPskParseChExt(ch string, body string) *TLSChPsk {
	n := alLen(body)
	if (n < 6) {
		return nil
	} else {
		idsLen := u16BeAt(body, 0)
		bOff := alWrap((2 + idsLen))
		if (alWrap((bOff + 2)) > n) {
			return nil
		} else {
			bLen := u16BeAt(body, bOff)
			bEnd := alWrap((alWrap((bOff + 2)) + bLen))
			if (!(bEnd == n)) {
				return nil
			} else {
				ids := tlsPskParseIds(body, 2, bOff, nil)
				binders := tlsPskParseBinders(body, alWrap((bOff + 2)), bEnd, nil)
				if ((ids == nil) || (binders == nil) || (!(alLen(ids) == alLen(binders)))) {
					return nil
				} else {
					return makeTlschpsk(ids, binders, alWrap((alLen(ch) - alWrap((2 + bLen)))))
				}
			}
		}
	}
}

// Unmask the uint32 wire age and compare with elapsed server time. Allow 10 seconds
// for ticket delivery, client/server clock granularity, and handshake transit.
// local
func tlsPskAgeOk(tkt TLSServerTicket, wireAge int64, nowSec int64) bool {
	ageMs := (alWrap((wireAge - tlsserverticketAgeAdd(tkt))) & 4294967295)
	elapsedMs := alWrap((alWrap((nowSec - tlsserverticketIssuedAt(tkt))) * 1000))
	delta := alWrap((ageMs - elapsedMs))
	return ((delta >= -10000) && (delta <= 10000))
}

// Walk offered PSK identities/binders to select the first valid, unexpired, suite/ALPN-matching ticket and
// verify its binder in constant time. Returns (cons index TLSServerTicket), (cons -1 ticket) when the selected
// ticket's binder fails (RFC 8446 4.2.11: the server MUST abort), or nil when no ticket is usable.
// local
func tlsPskSelectLoop(ids []struct{ Head string; Tail int64 }, binders []string, idx int64, ticketKey string, truncTh string, cipher int64, alpn string, requireClient bool, nowSec int64) *struct{ Head int64; Tail TLSServerTicket } {
	if ((ids == nil) || (binders == nil)) {
		return nil
	} else {
		blob := alHead(alHead(ids))
		binder := alHead(binders)
		tkt := tlsPskOpenServerTicket(ticketKey, blob, nowSec)
		if ((!(tkt == nil)) &&
			alTruthy(tlsPskAgeOk(tkt, alTail(alHead(ids)), nowSec)) &&
			(tlsserverticketCipher(tkt) == cipher) &&
			alEqual(tlsserverticketAlpn(tkt), alpn) &&
			((!alTruthy(requireClient)) || (!(alEqual(tlsserverticketPeerCert(tkt), ""))))) {
			if alTruthy(bytesCtEq(binder, tlsPskComputeBinder(tlsserverticketPsk(tkt), truncTh))) {
				return alCons(idx, tkt)
			} else {
				return alCons(-1, tkt)
			}
		} else {
			return tlsPskSelectLoop(
				alTail(ids),
				alTail(binders),
				alWrap((idx + 1)),
				ticketKey,
				truncTh,
				cipher,
				alpn,
				requireClient,
				nowSec,
			)
		}
	}
}

// Select a matching PSK identity from ClientHello pre_shared_key extension; nil falls back to full handshake
// and a negative index means the selected ticket's binder failed (abort the handshake).
func tlsPskSelectIdentity(chPsk TLSChPsk, ch string, transcriptPfx string, ticketKey string, cipher int64, alpn string, requireClient bool, nowSec int64) *struct{ Head int64; Tail TLSServerTicket } {
	truncTh := tlsTh(cipher, alCat(transcriptPfx, alSub(ch, 0, tlschpskTruncLen(chPsk))))
	return tlsPskSelectLoop(
		tlschpskIdentities(chPsk),
		tlschpskBinders(chPsk),
		0,
		ticketKey,
		truncTh,
		cipher,
		alpn,
		requireClient,
		nowSec,
	)
}

