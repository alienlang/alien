// [Alien pure view (go) | 50 fns, 1 structs | 0 effectful]
package acr_quic_crypto

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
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
func alTail(x any) any { return x.(AlPair).Tail }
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

// module acr_quic_crypto

// export: cipher-aes-128-gcm, cipher-chacha20-poly1305, aes128-ecb-block, aes128-hp-mask, quic-hp-mask, quic-aead-encrypt, quic-aead-decrypt, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, quic-ed25519-cert, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv

// import acr_tls as tls

// import acr_quic_wire as w

// RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301).
func cipherAes128Gcm() int64 {
	return 4865
}

// RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303).
func cipherChacha20Poly1305() int64 {
	return 4867
}

// Encode low 16 bits of v big-endian.
// local
func u16be(v int64) string {
	return alCat(w.b1(alShr(v, 8)), w.b1(v))
}

// Encode low 24 bits of v big-endian.
// local
func u24be(v int64) string {
	return alCat(w.b1(alShr(v, 16)), w.b1(alShr(v, 8)), w.b1(v))
}

// Read big-endian 16-bit integer at offset i.
// local
func rd16(s string, i int64) int64 {
	return (alWrap(alShl(alAt(s, i), 8)) | alAt(s, alWrap((i + 1))))
}

// Length-prefixed 16-bit TLS vector.
// local
func vec16(s string) string {
	return alCat(u16be(alLen(s)), s)
}

// Length-prefixed 24-bit TLS vector.
// local
func vec24(s string) string {
	return alCat(u24be(alLen(s)), s)
}

// Length-prefixed TLS extension (2-byte type, 2-byte length, body).
// local
func tlsExt(etype int64, body string) string {
	return alCat(u16be(etype), vec16(body))
}

// Build a 16-byte string from 16 byte values using two 64-bit little-endian words (2 chunks, not 16).
// local
func b16(a0 int64, a1 int64, a2 int64, a3 int64, a4 int64, a5 int64, a6 int64, a7 int64, a8 int64, a9 int64, a10 int64, a11 int64, a12 int64, a13 int64, a14 int64, a15 int64) string {
	lo := (a0 | (alWrap(alShl(a1, 8)) | (alWrap(alShl(a2, 16)) | (alWrap(alShl(a3, 24)) | (alWrap(alShl(a4, 32)) | (alWrap(alShl(a5, 40)) | alWrap(alShl(a6, 48))))))))
	hi := (a8 | (alWrap(alShl(a9, 8)) | (alWrap(alShl(a10, 16)) | (alWrap(alShl(a11, 24)) | (alWrap(alShl(a12, 32)) | (alWrap(alShl(a13, 40)) | alWrap(alShl(a14, 48))))))))
	return alCat(alSub(bytesU64(lo), 0, 7), bytesByte(a7), alSub(bytesU64(hi), 0, 7), bytesByte(a15))
}

// FIPS 197 AES forward S-box as a 256-byte string.
// local
func aesSbox() string {
	return bytesConcat(
		[]any{
			b16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
			b16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
			b16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
			b16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
			b16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
			b16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
			b16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
			b16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
			b16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
			b16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
			b16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
			b16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
			b16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
			b16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
			b16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
			b16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22),
		},
	)
}

// AES round constant for rounds 1..10.
// local
func aesRcon(r int64) int64 {
	if (r == 1) {
		return 1
	} else if (r == 2) {
		return 2
	} else if (r == 3) {
		return 4
	} else if (r == 4) {
		return 8
	} else if (r == 5) {
		return 16
	} else if (r == 6) {
		return 32
	} else if (r == 7) {
		return 64
	} else if (r == 8) {
		return 128
	} else if (r == 9) {
		return 27
	} else {
		return 54
	}
}

// Multiply byte b by 2 in GF(2^8) modulo x^8 + x^4 + x^3 + x + 1 (0x11b), branch-free.
// local
func xtime(b int64) int64 {
	return ((alWrap(alShl(b, 1)) & 255) ^ (27 & alWrap((0 - alShr(b, 7)))))
}

// Apply SubWord(RotWord(w)) XOR (rcon << 24) for one AES-128 key schedule step.
// local
func aesKeyCore(sb string, w int64, r int64) int64 {
	b0 := alAt(sb, (alShr(w, 16) & 255))
	b1 := alAt(sb, (alShr(w, 8) & 255))
	b2 := alAt(sb, (w & 255))
	b3 := alAt(sb, (alShr(w, 24) & 255))
	return (alWrap(alShl((b0 ^ aesRcon(r)), 24)) | (alWrap(alShl(b1, 16)) | (alWrap(alShl(b2, 8)) | b3)))
}

// SubBytes + ShiftRows + MixColumns for one 32-bit state column (rounds 1..9).
// local
func aesMixCol(sb string, x0 int64, x1 int64, x2 int64, x3 int64) int64 {
	a0 := alAt(sb, (alShr(x0, 24) & 255))
	a1 := alAt(sb, (alShr(x1, 16) & 255))
	a2 := alAt(sb, (alShr(x2, 8) & 255))
	a3 := alAt(sb, (x3 & 255))
	t0 := ((a0 ^ a1) ^ (a2 ^ a3))
	b0 := (a0 ^ (t0 ^ xtime((a0 ^ a1))))
	b1 := (a1 ^ (t0 ^ xtime((a1 ^ a2))))
	b2 := (a2 ^ (t0 ^ xtime((a2 ^ a3))))
	b3 := (a3 ^ (t0 ^ xtime((a3 ^ a0))))
	return (alWrap(alShl(b0, 24)) | (alWrap(alShl(b1, 16)) | (alWrap(alShl(b2, 8)) | b3)))
}

// SubBytes + ShiftRows without MixColumns for one 32-bit column (final round 10).
// local
func aesFinCol(sb string, x0 int64, x1 int64, x2 int64, x3 int64) int64 {
	a0 := alAt(sb, (alShr(x0, 24) & 255))
	a1 := alAt(sb, (alShr(x1, 16) & 255))
	a2 := alAt(sb, (alShr(x2, 8) & 255))
	a3 := alAt(sb, (x3 & 255))
	return (alWrap(alShl(a0, 24)) | (alWrap(alShl(a1, 16)) | (alWrap(alShl(a2, 8)) | a3)))
}

// Tail-recursive 10-round AES-128 block encryption in register-sized 32-bit column words.
// local
func aesRounds(sb string, r int64, c0 int64, c1 int64, c2 int64, c3 int64, k0 int64, k1 int64, k2 int64, k3 int64) string {
	nk0 := (k0 ^ aesKeyCore(sb, k3, r))
	nk1 := (k1 ^ nk0)
	nk2 := (k2 ^ nk1)
	nk3 := (k3 ^ nk2)
	if (r == 10) {
		return alCat(w.be32((aesFinCol(sb, c0, c1, c2, c3) ^ nk0)), w.be32((aesFinCol(sb, c1, c2, c3, c0) ^ nk1)), w.be32((aesFinCol(sb, c2, c3, c0, c1) ^ nk2)), w.be32((aesFinCol(sb, c3, c0, c1, c2) ^ nk3)))
	} else {
		return aesRounds(
			sb,
			alWrap((r + 1)),
			(aesMixCol(sb, c0, c1, c2, c3) ^ nk0),
			(aesMixCol(sb, c1, c2, c3, c0) ^ nk1),
			(aesMixCol(sb, c2, c3, c0, c1) ^ nk2),
			(aesMixCol(sb, c3, c0, c1, c2) ^ nk3),
			nk0,
			nk1,
			nk2,
			nk3,
		)
	}
}

// Encrypt one 16-byte block under a 16-byte key using FIPS 197 AES-128-ECB.
func aes128EcbBlock(key string, block string) string {
	if ((!(alLen(key) == 16)) || (!(alLen(block) == 16))) {
		panic("acr_quic_crypto: AES-128-ECB requires 16-byte key and block")
	} else {
		sb := aesSbox()
		k0 := w.rd32(key, 0)
		k1 := w.rd32(key, 4)
		k2 := w.rd32(key, 8)
		k3 := w.rd32(key, 12)
		return aesRounds(
			sb,
			1,
			(w.rd32(block, 0) ^ k0),
			(w.rd32(block, 4) ^ k1),
			(w.rd32(block, 8) ^ k2),
			(w.rd32(block, 12) ^ k3),
			k0,
			k1,
			k2,
			k3,
		)
	}
}

// RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes).
func aes128HpMask(hp string, sample string) string {
	return alSub(aes128EcbBlock(hp, sample), 0, 5)
}

// Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20.
func quicHpMask(hp string, sample string) string {
	if (alLen(hp) == 16) {
		return aes128HpMask(hp, sample)
	} else {
		return w.hpMask(hp, sample)
	}
}

// Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
func quicAeadEncrypt(key string, nonce string, aad string, pt string) string {
	if (alLen(key) == 16) {
		return tls.aes128GcmEncrypt(key, nonce, aad, pt)
	} else {
		return tls.aeadEncrypt(key, nonce, aad, pt)
	}
}

// Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
func quicAeadDecrypt(key string, nonce string, aad string, ct string) *string {
	if (alLen(key) == 16) {
		return tls.aes128GcmDecrypt(key, nonce, aad, ct)
	} else {
		return tls.aeadDecrypt(key, nonce, aad, ct)
	}
}

// Encrypt payload under hdr and apply RFC 9001 header protection.
// local
func protectRaw(hdr string, pnoff int64, pnlen int64, pn int64, payload string, key string, iv string, hp string, long bool) string {
	ct := quicAeadEncrypt(key, w.pnNonce(iv, pn), hdr, payload)
	soff := alWrap((4 - pnlen))
	mask := quicHpMask(hp, alSub(ct, soff, alWrap((soff + 16))))
	b0 := (alAt(hdr, 0) ^ (alAt(mask, 0) & func() any { if alTruthy(long) { return 15 }; return 31 }()))
	pnm := w.xorBytes(alSub(hdr, pnoff, alWrap((pnoff + pnlen))), alSub(mask, 1, alWrap((1 + pnlen))))
	return alCat(w.b1(b0), alSub(hdr, 1, pnoff), pnm, ct)
}

// Build a protected 1-RTT short header packet.
func protectShortRaw(dcid string, pn int64, largestAcked int64, payload string, key string, iv string, hp string) string {
	pnlen := w.pnEncodeLen(pn, largestAcked)
	hdr := alCat(w.b1((64 | alWrap((pnlen - 1)))), dcid, w.pnBytes(pn, pnlen))
	return protectRaw(
		hdr,
		alWrap((1 + alLen(dcid))),
		pnlen,
		pn,
		w.padMin(payload, alWrap((4 - pnlen))),
		key,
		iv,
		hp,
		nil,
	)
}

// Build a protected long header packet (ptype 0 Initial, 2 Handshake).
func protectLongRaw(ptype int64, dcid string, scid string, token string, pn int64, largestAcked int64, payload string, key string, iv string, hp string) string {
	pnlen := w.pnEncodeLen(pn, largestAcked)
	pl := w.padMin(payload, alWrap((4 - pnlen)))
	h0 := alCat(w.b1((192 | (alWrap(alShl(ptype, 4)) | alWrap((pnlen - 1))))), w.be32(1), w.b1(alLen(dcid)), dcid, w.b1(alLen(scid)), scid, func() any { if (ptype == 0) { return alCat(w.vlq(alLen(token)), token) }; return "" }())
	lenv := w.vlq(alWrap((pnlen + alWrap((alLen(pl) + 16)))))
	hdr := alCat(h0, lenv, w.pnBytes(pn, pnlen))
	return protectRaw(hdr, alWrap((alLen(h0) + alLen(lenv))), pnlen, pn, pl, key, iv, hp, true)
}

// Remove header protection and authenticate pkt without rejecting reserved header bits (for
// RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
func unprotectRawAny(pkt string, pnoff int64, end int64, long bool, key string, iv string, hp string, largest int64) *struct{ Head int64; Tail struct{ Head string; Tail int64 } } {
	if (((!(alLen(key) == 16)) && (!(alLen(key) == 32))) ||
		(alWrap((pnoff + 20)) > end) ||
		(end > alLen(pkt))) {
		return nil
	} else {
		mask := quicHpMask(hp, alSub(pkt, alWrap((pnoff + 4)), alWrap((pnoff + 20))))
		b0 := (alAt(pkt, 0) ^ (alAt(mask, 0) & func() any { if alTruthy(long) { return 15 }; return 31 }()))
		pnlen := alWrap(((b0 & 3) + 1))
		pnraw := w.xorBytes(alSub(pkt, pnoff, alWrap((pnoff + pnlen))), alSub(mask, 1, alWrap((1 + pnlen))))
		pn := w.pnDecode(largest, w.beInt(pnraw, 0, alLen(pnraw), 0), alWrap((8 * pnlen)))
		if ((!alTruthy(long)) && ((b0 & 4) == 4)) {
			return nil
		} else {
			hdr := alCat(w.b1(b0), alSub(pkt, 1, pnoff), pnraw)
			pt := quicAeadDecrypt(key, w.pnNonce(iv, pn), hdr, alSub(pkt, alWrap((pnoff + pnlen)), end))
			if (pt == nil) {
				return nil
			} else {
				return alCons(pn, alCons(pt, b0))
			}
		}
	}
}

// Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt.
func unprotectRaw(pkt string, pnoff int64, end int64, long bool, key string, iv string, hp string, largest int64) *struct{ Head int64; Tail struct{ Head string; Tail int64 } } {
	r := unprotectRawAny(pkt, pnoff, end, long, key, iv, hp, largest)
	if (r == nil) {
		return nil
	} else {
		b0 := alTail(alTail(r))
		if (!((b0 & 128) == 0)) {
			if (!((b0 & 12) == 0)) {
				return nil
			} else {
				return r
			}
		} else if (!((b0 & 28) == 0)) {
			return nil
		} else {
			return r
		}
	}
}

// Encode a DER length field (short form < 128, 1-byte or 2-byte long form).
// local
func derLen(n int64) string {
	if (n < 128) {
		return bytesByte(n)
	} else if (n < 256) {
		return alCat(bytesByte(129), bytesByte(n))
	} else {
		return alCat(bytesByte(130), u16be(n))
	}
}

// Wrap DER content bytes with tag and DER length.
// local
func derWrap(tag int64, body string) string {
	return alCat(bytesByte(tag), derLen(alLen(body)), body)
}

// Wrap DER SEQUENCE (tag 0x30).
// local
func derSeq(body string) string {
	return derWrap(48, body)
}

// Wrap DER BIT STRING (tag 0x03) with 0 unused trailing bits.
// local
func derBits(body string) string {
	return derWrap(3, alCat(bytesByte(0), body))
}

// Build a valid self-signed X.509 v3 Ed25519 DER certificate from (seed, pub) for TLS 1.3 Certificate.
func quicEd25519Cert(seed string, pub string) string {
	edOid := w.hexc("06032b6570")
	sigAlg := derSeq(edOid)
	ver := derWrap(160, derWrap(2, bytesByte(2)))
	ser := derWrap(2, bytesByte(1))
	cnOid := w.hexc("550403")
	name := derSeq(derWrap(49, derSeq(alCat(derWrap(6, cnOid), derWrap(12, "localhost")))))
	val := derSeq(alCat(derWrap(23, "240101000000Z"), derWrap(23, "340101000000Z")))
	spki := derSeq(alCat(sigAlg, derBits(pub)))
	tbs := derSeq(alCat(ver, ser, sigAlg, name, val, name, spki))
	sig := tls.ed25519Sign(seed, tbs)
	return derSeq(alCat(tbs, sigAlg, derBits(sig)))
}

// Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
type TlsChParsed struct {
	SessionId string
	Cipher int64
	PeerPub string
	Alpn string
	Tp string
	Err int64
}

func makeTlschparsed(sessionId string, cipher int64, peerPub string, alpn string, tp string, err int64) TlsChParsed {
	return TlsChParsed{SessionId: sessionId, Cipher: cipher, PeerPub: peerPub, Alpn: alpn, Tp: tp, Err: err}
}

// Build a standard RFC 8446 TLS 1.3 ClientHello carrying ALPN and quic_transport_parameters (0x0039).
// cipher-pref 0 offers AES-128-GCM then ChaCha20-Poly1305; 0x1301 or 0x1303 offers only that suite.
func tlsBuildCh(random string, pub string, alpn string, tp string, cipherPref int64) string {
	suites := func() any {
		if (cipherPref == cipherAes128Gcm()) {
			return u16be(cipherAes128Gcm())
		} else if (cipherPref == cipherChacha20Poly1305()) {
			return u16be(cipherChacha20Poly1305())
		} else {
			return alCat(u16be(cipherAes128Gcm()), u16be(cipherChacha20Poly1305()))
		}
	}()
	eVer := tlsExt(43, alCat(bytesByte(2), u16be(772)))
	eGrp := tlsExt(10, vec16(u16be(29)))
	eSig := tlsExt(13, vec16(u16be(2055)))
	eKs := tlsExt(51, vec16(alCat(u16be(29), vec16(pub))))
	eAlpn := tlsExt(16, vec16(w.alpnBytes(alpn)))
	eTp := tlsExt(57, tp)
	body := alCat(u16be(771), random, bytesByte(0), vec16(suites), bytesByte(1), bytesByte(0), vec16(alCat(eVer, eGrp, eSig, eKs, eAlpn, eTp)))
	return w.hsWrap(1, body)
}

// Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list.
// local
func pickCipher(s string, p int64, end int64, pref int64, hasAes bool, hasCc bool) int64 {
	if (p >= end) {
		if (pref == cipherAes128Gcm()) {
			if alTruthy(hasAes) {
				return cipherAes128Gcm()
			} else {
				return 0
			}
		} else if (pref == cipherChacha20Poly1305()) {
			if alTruthy(hasCc) {
				return cipherChacha20Poly1305()
			} else {
				return 0
			}
		} else if alTruthy(hasCc) {
			return cipherChacha20Poly1305()
		} else if alTruthy(hasAes) {
			return cipherAes128Gcm()
		} else {
			return 0
		}
	} else {
		cs := rd16(s, p)
		return pickCipher(
			s,
			alWrap((p + 2)),
			end,
			pref,
			alOr(hasAes, func() any { return (cs == cipherAes128Gcm()) }),
			alOr(hasCc, func() any { return (cs == cipherChacha20Poly1305()) }),
		)
	}
}

// Check whether a 2-byte big-endian list in s[p..end) contains want.
// local
func hasU16(s string, p int64, end int64, want int64) bool {
	if (alWrap((p + 2)) > end) {
		return nil
	} else if (rd16(s, p) == want) {
		return true
	} else {
		return hasU16(s, alWrap((p + 2)), end, want)
	}
}

// Scan client key_share entries for X25519 (group 0x001d, 32-byte key), returning the key or "".
// local
func findX25519Share(s string, p int64, end int64) string {
	if (alWrap((p + 4)) > end) {
		return ""
	} else {
		grp := rd16(s, p)
		kl := rd16(s, alWrap((p + 2)))
		nxt := alWrap((alWrap((p + 4)) + kl))
		if (nxt > end) {
			return ""
		} else if ((grp == 29) && (kl == 32)) {
			return alSub(s, alWrap((p + 4)), nxt)
		} else {
			return findX25519Share(s, nxt, end)
		}
	}
}

// Scan ALPN protocol_name_list for want-alpn, returning want-alpn on match or "".
// local
func findAlpn(s string, p int64, end int64, want string) string {
	if (p >= end) {
		return ""
	} else {
		n := alAt(s, p)
		nxt := alWrap((alWrap((p + 1)) + n))
		if ((n == 0) || (nxt > end)) {
			return ""
		} else if alEqual(alSub(s, alWrap((p + 1)), nxt), want) {
			return want
		} else {
			return findAlpn(s, nxt, end, want)
		}
	}
}

// Walk ClientHello extensions extracting supported_versions, X25519 key_share, ALPN, sig_algs and QUIC TP.
// Rejects duplicate extension types (RFC 8446 Section 4.2), > 64 extensions (DoS cap), and missing Ed25519 sig_alg.
// local
func scanChExts(s string, p int64, end int64, wantAlpn string, seen map[int64]bool, cnt int64, v13 bool, pub string, alpn string, tp string, gotTp bool) []string {
	if (p >= end) {
		return []any{
			func() any { if alTruthy(v13) { return "1" }; return "0" }(),
			pub,
			alpn,
			tp,
			func() any { if alTruthy(gotTp) { return "1" }; return "0" }(),
		}
	} else if ((alWrap((p + 4)) > end) || (cnt >= 64)) {
		return []any{"E", "", "", "", "0"}
	} else {
		et := rd16(s, p)
		el := rd16(s, alWrap((p + 2)))
		b0 := alWrap((p + 4))
		nxt := alWrap((b0 + el))
		if (nxt > end) {
			return []any{"E", "", "", "", "0"}
		} else if alHas(seen, et) {
			return []any{"I", "", "", "", "0"}
		} else if (et == 43) {
			ok := alAnd(
				(el >= 3),
				func() any {
					return alAnd(
						(alWrap((1 + alAt(s, b0))) == el),
						func() any {
							return hasU16(s, alWrap((b0 + 1)), nxt, 772)
						},
					)
				},
			)
			return scanChExts(
				s,
				nxt,
				end,
				wantAlpn,
				alPut(seen, et, true),
				alWrap((cnt + 1)),
				alOr(v13, func() any { return ok }),
				pub,
				alpn,
				tp,
				gotTp,
			)
		} else if (et == 13) {
			if ((el < 4) || (!((el & 1) == 0)) || (!(alWrap((2 + rd16(s, b0))) == el))) {
				return []any{"E", "", "", "", "0"}
			} else if (!(alTruthy(hasU16(s, alWrap((b0 + 2)), nxt, 2055)))) {
				return []any{"S", "", "", "", "0"}
			} else {
				return scanChExts(
					s,
					nxt,
					end,
					wantAlpn,
					alPut(seen, et, true),
					alWrap((cnt + 1)),
					v13,
					pub,
					alpn,
					tp,
					gotTp,
				)
			}
		} else if (et == 51) {
			k := func() any { if ((el >= 2) && (alWrap((2 + rd16(s, b0))) == el)) { return findX25519Share(s, alWrap((b0 + 2)), nxt) }; return "" }()
			return scanChExts(
				s,
				nxt,
				end,
				wantAlpn,
				alPut(seen, et, true),
				alWrap((cnt + 1)),
				v13,
				func() any { if (alLen(k) == 32) { return k }; return pub }(),
				alpn,
				tp,
				gotTp,
			)
		} else if (et == 16) {
			a := func() any { if ((el >= 2) && (alWrap((2 + rd16(s, b0))) == el)) { return findAlpn(s, alWrap((b0 + 2)), nxt, wantAlpn) }; return "" }()
			return scanChExts(
				s,
				nxt,
				end,
				wantAlpn,
				alPut(seen, et, true),
				alWrap((cnt + 1)),
				v13,
				pub,
				func() any { if (alLen(a) > 0) { return a }; return alpn }(),
				tp,
				gotTp,
			)
		} else if (et == 57) {
			return scanChExts(
				s,
				nxt,
				end,
				wantAlpn,
				alPut(seen, et, true),
				alWrap((cnt + 1)),
				v13,
				pub,
				alpn,
				alSub(s, b0, nxt),
				true,
			)
		} else {
			return scanChExts(
				s,
				nxt,
				end,
				wantAlpn,
				alPut(seen, et, true),
				alWrap((cnt + 1)),
				v13,
				pub,
				alpn,
				tp,
				gotTp,
			)
		}
	}
}

// Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
func tlsParseCh(body string, wantAlpn string, cipherPref int64) TlsChParsed {
	n := alLen(body)
	if ((n < 39) || (!(rd16(body, 0) == 771))) {
		return makeTlschparsed("", 0, "", "", "", 306)
	} else {
		sidl := alAt(body, 34)
		p1 := alWrap((35 + sidl))
		if ((sidl > 32) || (alWrap((p1 + 2)) > n)) {
			return makeTlschparsed("", 0, "", "", "", 306)
		} else {
			sid := alSub(body, 35, p1)
			csl := rd16(body, p1)
			p2 := alWrap((alWrap((p1 + 2)) + csl))
			if ((csl < 2) || (!((csl & 1) == 0)) || (alWrap((p2 + 1)) > n)) {
				return makeTlschparsed("", 0, "", "", "", 306)
			} else {
				cipher := pickCipher(body, alWrap((p1 + 2)), p2, cipherPref, nil, nil)
				cml := alAt(body, p2)
				p3 := alWrap((alWrap((p2 + 1)) + cml))
				if ((!(cml == 1)) || (alWrap((p3 + 2)) > n) || (!(alAt(body, alWrap((p2 + 1))) == 0))) {
					return makeTlschparsed("", 0, "", "", "", 306)
				} else {
					extl := rd16(body, p3)
					e0 := alWrap((p3 + 2))
					if (!(alWrap((e0 + extl)) == n)) {
						return makeTlschparsed("", 0, "", "", "", 306)
					} else {
						ex := scanChExts(body, e0, n, wantAlpn, map[any]any{}, 0, nil, "", "", "", nil)
						v13 := nth(0, ex)
						pub := nth(1, ex)
						alpn := nth(2, ex)
						tp := nth(3, ex)
						gotTp := alEqual(nth(4, ex), "1")
						if alEqual(v13, "E") {
							return makeTlschparsed("", 0, "", "", "", 306)
						} else if alEqual(v13, "I") {
							return makeTlschparsed("", 0, "", "", "", 303)
						} else if alEqual(v13, "S") {
							return makeTlschparsed("", 0, "", "", "", 296)
						} else if (!(alEqual(v13, "1"))) {
							return makeTlschparsed("", 0, "", "", "", 326)
						} else if (cipher == 0) {
							return makeTlschparsed("", 0, "", "", "", 296)
						} else if (!(alLen(pub) == 32)) {
							return makeTlschparsed("", 0, "", "", "", 296)
						} else if (!(alEqual(alpn, wantAlpn))) {
							return makeTlschparsed("", 0, "", "", "", 376)
						} else if (!alTruthy(gotTp)) {
							return makeTlschparsed("", 0, "", "", "", 365)
						} else {
							return makeTlschparsed(sid, cipher, pub, alpn, tp, 0)
						}
					}
				}
			}
		}
	}
}

// Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and X25519 key_share.
func tlsBuildSh(random string, sessionId string, cipher int64, pub string) string {
	eVer := tlsExt(43, u16be(772))
	eKs := tlsExt(51, alCat(u16be(29), vec16(pub)))
	body := alCat(u16be(771), random, bytesByte(alLen(sessionId)), sessionId, u16be(cipher), bytesByte(0), vec16(alCat(eVer, eKs)))
	return w.hsWrap(2, body)
}

// Walk ServerHello extensions extracting supported_versions (0x0304) and X25519 key_share; rejects duplicates and > 64 extensions.
// local
func scanShExts(s string, p int64, end int64, seen map[int64]bool, cnt int64, v13 bool, pub string) *string {
	if (p >= end) {
		if (alTruthy(v13) && (alLen(pub) == 32)) {
			return pub
		} else {
			panic("non-exhaustive")
		}
	} else if ((alWrap((p + 4)) > end) || (cnt >= 64)) {
		return nil
	} else {
		et := rd16(s, p)
		el := rd16(s, alWrap((p + 2)))
		b0 := alWrap((p + 4))
		nxt := alWrap((b0 + el))
		if ((nxt > end) || alHas(seen, et)) {
			return nil
		} else if (et == 43) {
			if ((el == 2) && (rd16(s, b0) == 772)) {
				return scanShExts(s, nxt, end, alPut(seen, et, true), alWrap((cnt + 1)), true, pub)
			} else {
				panic("non-exhaustive")
			}
		} else if (et == 51) {
			if ((el == 36) && (rd16(s, b0) == 29) && (rd16(s, alWrap((b0 + 2))) == 32)) {
				return scanShExts(
					s,
					nxt,
					end,
					alPut(seen, et, true),
					alWrap((cnt + 1)),
					v13,
					alSub(s, alWrap((b0 + 4)), nxt),
				)
			} else {
				panic("non-exhaustive")
			}
		} else {
			return scanShExts(s, nxt, end, alPut(seen, et, true), alWrap((cnt + 1)), v13, pub)
		}
	}
}

// RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")).
// local
func hrrRandom() string {
	return w.hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c")
}

// Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-x25519-pub), or nil.
// Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
func tlsParseSh(body string, cipherPref int64) *struct{ Head int64; Tail string } {
	n := alLen(body)
	if ((n < 40) || (!(rd16(body, 0) == 771)) || alEqual(alSub(body, 2, 34), hrrRandom())) {
		return nil
	} else {
		sidl := alAt(body, 34)
		p1 := alWrap((35 + sidl))
		if ((!(sidl == 0)) || (alWrap((p1 + 5)) > n)) {
			return nil
		} else {
			cs := rd16(body, p1)
			comp := alAt(body, alWrap((p1 + 2)))
			extl := rd16(body, alWrap((p1 + 3)))
			e0 := alWrap((p1 + 5))
			csOk := (((cs == cipherAes128Gcm()) || (cs == cipherChacha20Poly1305())) &&
				((cipherPref == 0) || (cs == cipherPref)))
			if ((!alTruthy(csOk)) || (!(comp == 0)) || (!(alWrap((e0 + extl)) == n))) {
				return nil
			} else {
				pub := scanShExts(body, e0, n, map[any]any{}, 0, nil, "")
				if (pub == nil) {
					return nil
				} else {
					return alCons(cs, pub)
				}
			}
		}
	}
}

// Build a standard RFC 8446 EncryptedExtensions carrying ALPN and quic_transport_parameters (0x0039).
func tlsBuildEe(alpn string, tp string) string {
	exts := alCat(tlsExt(16, vec16(w.alpnBytes(alpn))), tlsExt(57, tp))
	return w.hsWrap(8, vec16(exts))
}

// Walk EncryptedExtensions extracting ALPN and quic_transport_parameters; rejects duplicates and > 64 extensions.
// local
func scanEeExts(s string, p int64, end int64, seen map[int64]bool, cnt int64, alpn string, tp string, gotTp bool) *struct{ Head string; Tail string } {
	if (p >= end) {
		if alTruthy(gotTp) {
			return alCons(alpn, tp)
		} else {
			panic("non-exhaustive")
		}
	} else if ((alWrap((p + 4)) > end) || (cnt >= 64)) {
		return nil
	} else {
		et := rd16(s, p)
		el := rd16(s, alWrap((p + 2)))
		b0 := alWrap((p + 4))
		nxt := alWrap((b0 + el))
		if ((nxt > end) || alHas(seen, et)) {
			return nil
		} else if (et == 16) {
			if ((el < 4) || (!(alWrap((2 + rd16(s, b0))) == el))) {
				return nil
			} else {
				al := alAt(s, alWrap((b0 + 2)))
				if (!(alWrap((alWrap((b0 + 3)) + al)) == nxt)) {
					return nil
				} else {
					return scanEeExts(
						s,
						nxt,
						end,
						alPut(seen, et, true),
						alWrap((cnt + 1)),
						alSub(s, alWrap((b0 + 3)), nxt),
						tp,
						gotTp,
					)
				}
			}
		} else if (et == 57) {
			return scanEeExts(s, nxt, end, alPut(seen, et, true), alWrap((cnt + 1)), alpn, alSub(s, b0, nxt), true)
		} else {
			return scanEeExts(s, nxt, end, alPut(seen, et, true), alWrap((cnt + 1)), alpn, tp, gotTp)
		}
	}
}

// Parse a standard RFC 8446 EncryptedExtensions body as (alpn . tp), or nil.
func tlsParseEe(body string) *struct{ Head string; Tail string } {
	n := alLen(body)
	if (n < 2) {
		return nil
	} else {
		extl := rd16(body, 0)
		if (!(alWrap((2 + extl)) == n)) {
			return nil
		} else {
			return scanEeExts(body, 2, n, map[any]any{}, 0, "", "", nil)
		}
	}
}

// Build a standard RFC 8446 Certificate message containing one X.509 DER certificate.
func tlsBuildCert(certDer string) string {
	entry := alCat(vec24(certDer), u16be(0))
	return w.hsWrap(11, alCat(bytesByte(0), vec24(entry)))
}

// Walk remaining RFC 8446 CertificateEntry items in body[p..end), verifying exact framing with no truncation.
// local
func walkCertEntries(body string, p int64, end int64) bool {
	if (p == end) {
		return true
	} else if (alWrap((p + 5)) > end) {
		return nil
	} else {
		clen := w.rd24(body, p)
		c1 := alWrap((alWrap((p + 3)) + clen))
		if ((clen == 0) || (alWrap((c1 + 2)) > end)) {
			return nil
		} else {
			extl := rd16(body, c1)
			nxt := alWrap((alWrap((c1 + 2)) + extl))
			if (nxt > end) {
				return nil
			} else {
				return walkCertEntries(body, nxt, end)
			}
		}
	}
}

// Parse a standard RFC 8446 Certificate body and return the leaf certificate's Ed25519 public key, or nil.
func tlsParseCert(body string) *string {
	n := alLen(body)
	if (n < 7) {
		return nil
	} else {
		ctxl := alAt(body, 0)
		p1 := alWrap((1 + ctxl))
		if ((!(ctxl == 0)) || (alWrap((p1 + 6)) > n)) {
			return nil
		} else {
			listl := w.rd24(body, p1)
			p2 := alWrap((p1 + 3))
			if ((listl < 5) || (!(alWrap((p2 + listl)) == n))) {
				return nil
			} else {
				clen := w.rd24(body, p2)
				c0 := alWrap((p2 + 3))
				c1 := alWrap((c0 + clen))
				if ((clen == 0) || (alWrap((c1 + 2)) > n)) {
					return nil
				} else {
					extl := rd16(body, c1)
					nxt := alWrap((alWrap((c1 + 2)) + extl))
					if ((nxt > n) || (!(alTruthy(walkCertEntries(body, nxt, n))))) {
						return nil
					} else {
						return tls.acrTlsCertPubkey(alSub(body, c0, c1))
					}
				}
			}
		}
	}
}

// Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807).
func tlsBuildCv(sig string) string {
	return w.hsWrap(15, alCat(u16be(2055), vec16(sig)))
}

// Parse a standard RFC 8446 CertificateVerify body as (sig-scheme . sig-bytes), or nil.
func tlsParseCv(body string) *struct{ Head int64; Tail string } {
	n := alLen(body)
	if (n < 4) {
		return nil
	} else {
		alg := rd16(body, 0)
		sl := rd16(body, 2)
		if (!(alWrap((4 + sl)) == n)) {
			return nil
		} else {
			return alCons(alg, alSub(body, 4, n))
		}
	}
}

