// [Alien pure view (go) | 20 fns, 0 structs | 0 effectful]
package acr_tls_pqc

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

// module acr_tls_pqc

// export: tls-record-seal, tls-record-open, tls-next-traffic, tls-mldsa-level, tls-mldsa-scheme-kind, tls-mldsa-sign, tls-mldsa-verify, tls-pqc-self-check, tls-slot-alg, tls-slot-klen-tag, tls-slot-from-key, tls-slot-seal, tls-slot-open, tls-slot-next-traffic, tls-slot-wipe-all!

// import acr_tls_crypto

// import result as r

// import crypto_mldsa as mldsa

// AEAD inputs inside the RFC 8446 / SP 800-38D limits for a record key: 12-byte nonce, plaintext under 2^32-2 blocks.
// local
func recordInputsOk(key string, nonce string, n int64) bool {
	kl := alLen(key)
	return (((kl == 16) || (kl == 32) || ((kl == 33) && (alAt(key, 32) == 2))) &&
		(alLen(nonce) == 12) &&
		(n >= 0) &&
		(n <= 68719476704))
}

// Seal plaintext as ciphertext || 16-byte tag under the record key's suite: AES-128-GCM (16 bytes),
// ChaCha20-Poly1305 (32 bytes) or AES-256-GCM (32 key bytes plus the 0x02 suite byte); errors on invalid inputs.
func tlsRecordSeal(key string, nonce string, aad string, plaintext string) string {
	if (!(alTruthy(recordInputsOk(key, nonce, alLen(plaintext))))) {
		panic("TLS record AEAD: invalid key or nonce")
	} else if (alLen(key) == 16) {
		return bytesAes128GcmSeal(key, nonce, aad, plaintext)
	} else if (alLen(key) == 33) {
		return bytesAes256GcmSeal(alSub(key, 0, 32), nonce, aad, plaintext)
	} else {
		return bytesChacha20Poly1305Seal(key, nonce, aad, plaintext)
	}
}

// Open ciphertext || tag under the record key's suite; nil on malformed input or authentication failure.
func tlsRecordOpen(key string, nonce string, aad string, ct string) *string {
	if ((alLen(ct) < 16) || (!(alTruthy(recordInputsOk(key, nonce, alWrap((alLen(ct) - 16))))))) {
		return nil
	} else if (alLen(key) == 16) {
		return bytesAes128GcmOpen(key, nonce, aad, ct)
	} else if (alLen(key) == 33) {
		return bytesAes256GcmOpen(alSub(key, 0, 32), nonce, aad, ct)
	} else {
		return bytesChacha20Poly1305Open(key, nonce, aad, ct)
	}
}

// RFC 8446 7.2 KeyUpdate for the suite of record key key: the "traffic upd" successor of secret (Hash.length
// bytes) with its record key and IV, as #(secret key iv).
func tlsNextTraffic(secret string, key string) []any {
	cipher := tlsKeyCipher(key)
	hl := tlsCipherHashLen(cipher)
	next := hkdfExpandLabelH(hl, secret, "traffic upd", "", hl)
	return []any{next, tlsTrafficKey(cipher, next), tlsTrafficIv(cipher, next)}
}

// SecretSlot AEAD alg ID for a TLS 1.3 cipher suite: 4865->1 (AES-128-GCM), 4866->2 (AES-256-GCM), 4867->3 (ChaCha20).
func tlsSlotAlg(cipher int64) int64 {
	if (cipher == 4865) {
		return 1
	} else if (cipher == 4866) {
		return 2
	} else {
		return 3
	}
}

// Tagged key length matching tls-record-limit: 16 (AES-128-GCM), 33 (AES-256-GCM), 32 (ChaCha20-Poly1305).
func tlsSlotKlenTag(cipher int64) int64 {
	if (cipher == 4865) {
		return 16
	} else if (cipher == 4866) {
		return 33
	} else {
		return 32
	}
}

// Build an RFC 8446 Section 7.1 HkdfLabel info string for secret-slot-hkdf-expand / -iv12.
// local
func tlsHkdfLabelInfo(outLen int64, label string) string {
	full := alCat("tls13 ", label)
	return alCat(bytesByte((alShr(outLen, 8) & 255)), bytesByte((outLen & 255)), bytesByte(alLen(full)), full, bytesByte(0))
}

// Move a TLS traffic key (16 B, 32 B, or 33 B tagged AES-256) into a non-moving SecretSlot (0 if empty).
func tlsSlotFromKey(k string) int64 {
	n := alLen(k)
	if (n == 0) {
		return 0
	} else if (n == 33) {
		return secretSlotFromBytes(alSub(k, 0, 32))
	} else {
		return secretSlotFromBytes(k)
	}
}

// Seal a TLS record reading the key directly from non-moving SecretSlot (zero GC-heap key copy).
func tlsSlotSeal(cipher int64, slot int64, nonce string, aad string, plaintext string) string {
	if ((slot <= 0) || (!(alLen(nonce) == 12)) || (alLen(plaintext) > 68719476704)) {
		panic("TLS slot AEAD: invalid slot or nonce")
	} else {
		return secretSlotAeadSeal(tlsSlotAlg(cipher), slot, nonce, aad, plaintext)
	}
}

// Open a TLS record reading the key directly from non-moving SecretSlot; nil on auth failure.
func tlsSlotOpen(cipher int64, slot int64, nonce string, aad string, ct string) *string {
	if ((slot <= 0) || (alLen(ct) < 16) || (!(alLen(nonce) == 12))) {
		return nil
	} else {
		return secretSlotAeadOpen(tlsSlotAlg(cipher), slot, nonce, aad, ct)
	}
}

// RFC 8446 Section 7.2 KeyUpdate directly SecretSlot -> SecretSlot: derives next traffic secret, key, and 12-B IV
// without materializing any secret or key on the GC heap, then deterministically wipes old sec-slot and key-slot.
func tlsSlotNextTraffic(cipher int64, secSlot int64, keySlot int64) []any {
	halg := func() any { if (cipher == 4866) { return 2 }; return 1 }()
	hl := func() any { if (cipher == 4866) { return 48 }; return 32 }()
	kl := func() any { if (cipher == 4865) { return 16 }; return 32 }()
	nsec := secretSlotHkdfExpand(halg, secSlot, tlsHkdfLabelInfo(hl, "traffic upd"), hl)
	nkey := secretSlotHkdfExpand(halg, nsec, tlsHkdfLabelInfo(kl, "key"), kl)
	niv := secretSlotHkdfIv12(halg, nsec, tlsHkdfLabelInfo(12, "iv"))
	_w1 := func() any { if (keySlot > 0) { return secretSlotWipeBang(keySlot) }; return nil }()
	_w2 := func() any { if (secSlot > 0) { return secretSlotWipeBang(secSlot) }; return nil }()
	return []any{nsec, nkey, niv}
}

// Deterministically wipe up to four SecretSlots (0 entries are no-ops).
func tlsSlotWipeAllBang(s1 int64, s2 int64, s3 int64, s4 int64) bool {
	_1 := func() any { if (s1 > 0) { return secretSlotWipeBang(s1) }; return nil }()
	_2 := func() any { if (s2 > 0) { return secretSlotWipeBang(s2) }; return nil }()
	_3 := func() any { if (s3 > 0) { return secretSlotWipeBang(s3) }; return nil }()
	_4 := func() any { if (s4 > 0) { return secretSlotWipeBang(s4) }; return nil }()
	return true
}

// FIPS 204 parameter set of an ML-DSA key kind ('mldsa44, 'mldsa65, 'mldsa87), else 0.
func tlsMldsaLevel(kind AlSym) int64 {
	if alEq(kind, alSym("mldsa44")) {
		return 44
	} else if alEq(kind, alSym("mldsa65")) {
		return 65
	} else if alEq(kind, alSym("mldsa87")) {
		return 87
	} else {
		return 0
	}
}

// Key kind of an ML-DSA SignatureScheme (0x0904, 0x0905, 0x0906), else 'none.
func tlsMldsaSchemeKind(scheme int64) AlSym {
	if (scheme == 2308) {
		return alSym("mldsa44")
	} else if (scheme == 2309) {
		return alSym("mldsa65")
	} else if (scheme == 2310) {
		return alSym("mldsa87")
	} else {
		return alSym("none")
	}
}

// Hedged pure ML-DSA signature (empty context) over the RFC 8446 4.4.3 CertificateVerify content msg with the
// 32-byte seed xi and a fresh 32-byte rnd; nil for a non-ML-DSA kind or malformed key.
func tlsMldsaSign(kind AlSym, xi string, msg string, rnd string) *string {
	lvl := tlsMldsaLevel(kind)
	if ((lvl == 0) || (!(alLen(xi) == 32)) || (!(alLen(rnd) == 32))) {
		return nil
	} else {
		_ = mldsa.mldsaSign(lvl, xi, msg, "", rnd)
		if false {
			return sig
		}
		if false {
			return nil
		}
		panic("non-exhaustive")
	}
}

// Verify a pure ML-DSA signature (empty context) of kind over msg with public key pk (strict FIPS 204 lengths).
func tlsMldsaVerify(kind AlSym, pk string, msg string, sig string) bool {
	lvl := tlsMldsaLevel(kind)
	return ((lvl > 0) && alTruthy(mldsa.mldsaVerify(lvl, pk, msg, "", sig)))
}

// Value of one ASCII hex digit.
// local
func hexVal(c int64) int64 {
	if (c <= 57) {
		return alWrap((c - 48))
	} else {
		return alWrap((c - 87))
	}
}

// Decode a lowercase hex fixture.
// local
func unhex(s string, i int64, acc []string) string {
	if (i >= alLen(s)) {
		return bytesConcat(reverse(acc))
	} else {
		return unhex(
			s,
			alWrap((i + 2)),
			alCons(bytesByte((alWrap(alShl(hexVal(alAt(s, i)), 4)) | hexVal(alAt(s, alWrap((i + 1)))))), acc),
		)
	}
}

// n copies of byte b.
// local
func bytesRepeatByte(b int64, n int64) string {
	if (n <= 0) {
		return ""
	} else {
		return alCat(bytesByte(b), bytesRepeatByte(b, alWrap((n - 1))))
	}
}

// FIPS 180-4 SHA-384 "abc", RFC 4231 HMAC-SHA384 test cases 1 and 6, NIST GCM test cases 13 and 14 (AES-256),
// tagged-key tamper and untagged 33-byte key rejection, and the SHA-384 KeyUpdate successor lengths.
func tlsPqcSelfCheck() bool {
	k := alCat(zeroBytes(32), bytesByte(2))
	iv := zeroBytes(12)
	tc13 := tlsRecordSeal(k, iv, "", "")
	tc14 := tlsRecordSeal(k, iv, "", zeroBytes(16))
	bad := alCat(alSub(tc14, 0, 31), bytesByte((alAt(tc14, 31) ^ 1)))
	sec := zeroBytes(48)
	nx := tlsNextTraffic(sec, k)
	return (alEqual(sha384Impl("abc"), unhex(
			alCat("cb00753f45a35e8bb5a03d699ac65007272c32ab0eded1631a8b605a43ff5bed", "8086072ba1e7cc2358baeca134c825a7"),
			0,
			nil,
		)) &&
		alEqual(hmacSha384Impl(unhex("0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b0b", 0, nil), "Hi There"), unhex(
			alCat("afd03944d84895626b0825f4ab46907f15f9dadbe4101ec682aa034c7cebc59c", "faea9ea9076ede7f4af152e8b2fa9cb6"),
			0,
			nil,
		)) &&
		alEqual(hmacSha384Impl(
			bytesRepeatByte(170, 131),
			"Test Using Larger Than Block-Size Key - Hash Key First",
		), unhex(
			alCat("4ece084485813e9088d2c63a041bc5b44f9ef1012a2b588f3cd11f05033ac4c6", "0c2ef6ab4030fe8296248df163f44952"),
			0,
			nil,
		)) &&
		alEqual(tc13, unhex("530f8afbc74536b9a963b4f1c4cb738b", 0, nil)) &&
		alEqual(tc14, unhex("cea7403d4d606b6e074ec5d3baf39d18d0d1c8a799996bf0265b98b5d48ab919", 0, nil)) &&
		alEqual(tlsRecordOpen(k, iv, "", tc14), zeroBytes(16)) &&
		(tlsRecordOpen(k, iv, "", bad) == nil) &&
		(tlsRecordOpen(k, iv, "x", tc14) == nil) &&
		(tlsRecordOpen(alCat(zeroBytes(32), bytesByte(1)), iv, "", tc14) == nil) &&
		(tlsKeyCipher(k) == 4866) &&
		(alLen(alAt(nx, 0)) == 48) &&
		(alLen(alAt(nx, 1)) == 33) &&
		(alLen(alAt(nx, 2)) == 12) &&
		alEqual(alAt(nx, 0), hkdfExpandLabelH(48, sec, "traffic upd", "", 48)) &&
		(tlsMldsaLevel(tlsMldsaSchemeKind(2309)) == 65) &&
		alEq(tlsMldsaSchemeKind(2055), alSym("none")))
}

