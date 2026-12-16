// [Alien pure view (go) | 119 fns, 3 structs | 0 effectful]
package acr_quic_crypto

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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

// export: cipher-aes-128-gcm, cipher-aes-256-gcm, cipher-chacha20-poly1305, group-x25519, group-x25519-mlkem768, kex-pq-flag, kex-pq-only-flag, kex-classic-flag, aes128-ecb-block, aes256-ecb-block, aes128-hp-mask, aes256-hp-mask, quic-hp-mask, quic-hp-mask-for, quic-aead-encrypt, quic-aead-decrypt, quic-aead-seal, quic-aead-open, quic-key-len, quic-packet-keys, quic-ku-secret, quic-next-app-secret, quic-aead-conf-limit, quic-aead-integ-limit, quic-hkdf-label, quic-suite-for-key, quic-secret-len-ok, quic-transcript-hash, unprotect-raw-any-for, qslotkeys, make-qslotkeys, qslotkeys-cipher, qslotkeys-sec-slot, qslotkeys-key-slot, qslotkeys-iv, qslotkeys-hp-slot, quic-slot-keys-from-secret, quic-slot-ku-next!, quic-slot-aead-seal, quic-slot-aead-open, quic-slot-aes128-hp, quic-slot-aes256-hp, quic-slot-aes128-hp-into, quic-slot-aes256-hp-into, quic-slot-aes128-hp-mask5, quic-slot-keys-wipe!, unmaskedshort, make-unmaskedshort, unmaskedshort-pn, unmaskedshort-hdr, unmaskedshort-ct-off, unmaskedshort-b0, unmask-short-cipher, open-short-unmasked, unmask-short-slot-cipher, open-short-slot-unmasked, protect-short-slot-cipher, protect-short-raw, protect-long-raw, unprotect-raw, unprotect-raw-any, protect-short-cipher, protect-long-cipher, unprotect-cipher, quic-hybrid-client-share, quic-srv-kex, quic-cli-kex, quic-build-ch, quic-ed25519-cert, quic-mldsa-cert, quic-mldsa-id-blob, quic-id-mldsa-level, quic-server-cert, quic-server-scheme, quic-server-cv, tlschparsed, make-tlschparsed, tlschparsed-session-id, tlschparsed-cipher, tlschparsed-peer-pub, tlschparsed-alpn, tlschparsed-tp, tlschparsed-err, tls-build-ch, tls-parse-ch, tls-build-sh, tls-parse-sh, tls-build-ee, tls-parse-ee, tls-build-cert, tls-parse-cert, tls-build-cv, tls-parse-cv, sig-ed25519, sig-mldsa-for-key, tls-parse-cert-key, tls-build-cv-scheme, tls-ch-sig-offered, quic-cv-verify

// import acr_tls as tls

// import acr_tls_crypto as tc

// import acr_tls_asn1 as asn1

// import acr_tls_pqc as tpq

// import acr_quic_wire as w

// import result as res

// import crypto_mlkem as kem

// import crypto_aes_ct as aesct

// import x509_pqc as pqc

// RFC 8446 TLS_AES_128_GCM_SHA256 (0x1301).
func cipherAes128Gcm() int64 {
	return 4865
}

// RFC 8446 TLS_AES_256_GCM_SHA384 (0x1302): AES-256-GCM packets under the SHA-384 key schedule (48-byte secrets).
func cipherAes256Gcm() int64 {
	return 4866
}

// RFC 8446 TLS_CHACHA20_POLY1305_SHA256 (0x1303).
func cipherChacha20Poly1305() int64 {
	return 4867
}

// TLS 1.3 NamedGroup x25519 (0x001d).
func groupX25519() int64 {
	return 29
}

// TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC): ML-KEM-768 share first, then X25519.
func groupX25519Mlkem768() int64 {
	return 4588
}

// Preference bit OR-ed into cipher-pref: the client offers X25519MLKEM768 and X25519 key shares.
func kexPqFlag() int64 {
	return 65536
}

// Preference bit: the client offers only X25519MLKEM768 and the server accepts only X25519MLKEM768.
func kexPqOnlyFlag() int64 {
	return 262144
}

// Preference bit: X25519 only (the client offers X25519 alone, the server ignores hybrid shares).
func kexClassicFlag() int64 {
	return 131072
}

// Cipher suite part of a combined cipher/key-exchange preference (0 = any).
// local
func prefCipher(pref int64) int64 {
	return (pref & 65535)
}

// True when the preference is restricted to X25519.
// local
func prefClassic(pref int64) bool {
	return ((pref & 131072) == 131072)
}

// True when the preference is restricted to X25519MLKEM768 (and not overridden by the classic bit).
// local
func prefPqOnly(pref int64) bool {
	return ((!alTruthy(prefClassic(pref))) && ((pref & 262144) == 262144))
}

// True when a client with this preference offers an X25519MLKEM768 key share.
// local
func prefOfferPq(pref int64) bool {
	return ((!alTruthy(prefClassic(pref))) && (alTruthy(prefPqOnly(pref)) || ((pref & 65536) == 65536)))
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

// AES-128 single block on the bytes-aes128-ecb-block builtin (AES-NI / AArch64 AESE, constant-time portable
// fallback under ALIEN_NO_HW_AEAD=1); other key or block lengths are fatal.
func aes128EcbBlock(key string, block string) string {
	if ((!(alLen(key) == 16)) || (!(alLen(block) == 16))) {
		panic("acr_quic_crypto: AES-128-ECB requires 16-byte key and block")
	} else {
		return bytesAes128EcbBlock(key, block)
	}
}

// AES-256 single block on the constant-time bitsliced crypto_aes_ct (no table lookups, no secret
// branches); other key or block lengths are fatal.
func aes256EcbBlock(key string, block string) string {
	if ((!(alLen(key) == 32)) || (!(alLen(block) == 16))) {
		panic("acr_quic_crypto: AES-256-ECB requires 32-byte key and 16-byte block")
	} else {
		return aesct.aes256CtBlock(key, block)
	}
}

// RFC 9001 Section 5.4.3 AES-128-ECB header protection mask (5 bytes).
func aes128HpMask(hp string, sample string) string {
	return alSub(aes128EcbBlock(hp, sample), 0, 5)
}

// RFC 9001 Section 5.4.3 AES-256-ECB header protection mask (5 bytes).
func aes256HpMask(hp string, sample string) string {
	return alSub(aes256EcbBlock(hp, sample), 0, 5)
}

// Legacy key-length cipher inference used by callers without an explicit suite: 16 B is AES-128-GCM,
// anything else ChaCha20-Poly1305 (whose helpers reject non-32-byte keys).
// local
func cipherForKey(key string) int64 {
	if (alLen(key) == 16) {
		return cipherAes128Gcm()
	} else {
		return cipherChacha20Poly1305()
	}
}

// Packet protection key length of a suite: 16 bytes for AES-128-GCM, 32 for AES-256-GCM and ChaCha20.
func quicKeyLen(cipher int64) int64 {
	if (cipher == cipherAes128Gcm()) {
		return 16
	} else {
		return 32
	}
}

// Header protection mask for an explicit suite: AES-128-ECB, AES-256-ECB or the RFC 9001 Section 5.4.4
// ChaCha20 block; an unknown suite is fatal.
func quicHpMaskFor(cipher int64, hp string, sample string) string {
	if (cipher == cipherAes128Gcm()) {
		return aes128HpMask(hp, sample)
	} else if (cipher == cipherAes256Gcm()) {
		return aes256HpMask(hp, sample)
	} else if (cipher == cipherChacha20Poly1305()) {
		return w.hpMask(hp, sample)
	} else {
		panic("acr_quic_crypto: unsupported header protection suite")
	}
}

// AEAD seal for an explicit suite on the hardware builtins, returning ciphertext || 16-byte tag; bad key or
// nonce lengths and unknown suites are fatal.
func quicAeadSeal(cipher int64, key string, nonce string, aad string, pt string) string {
	if (cipher == cipherAes128Gcm()) {
		return tls.aes128GcmEncrypt(key, nonce, aad, pt)
	} else if (cipher == cipherChacha20Poly1305()) {
		return tls.aeadEncrypt(key, nonce, aad, pt)
	} else if ((cipher == cipherAes256Gcm()) && (alLen(key) == 32) && (alLen(nonce) == 12)) {
		return bytesAes256GcmSeal(key, nonce, aad, pt)
	} else {
		panic("acr_quic_crypto: unsupported AEAD suite or bad key/nonce length")
	}
}

// AEAD open for an explicit suite: the plaintext, or nil on authentication failure, malformed input or an
// unknown suite (the full tag is checked before any plaintext is released).
func quicAeadOpen(cipher int64, key string, nonce string, aad string, ct string) *string {
	if (cipher == cipherAes128Gcm()) {
		return tls.aes128GcmDecrypt(key, nonce, aad, ct)
	} else if (cipher == cipherChacha20Poly1305()) {
		return tls.aeadDecrypt(key, nonce, aad, ct)
	} else if ((cipher == cipherAes256Gcm()) &&
		(alLen(key) == 32) &&
		(alLen(nonce) == 12) &&
		(alLen(ct) >= 16)) {
		return bytesAes256GcmOpen(key, nonce, aad, ct)
	} else {
		return nil
	}
}

// Dispatch header protection mask by key length: 16 B -> AES-128-ECB, 32 B -> ChaCha20.
func quicHpMask(hp string, sample string) string {
	return quicHpMaskFor(cipherForKey(hp), hp, sample)
}

// Dispatch AEAD encryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
func quicAeadEncrypt(key string, nonce string, aad string, pt string) string {
	return quicAeadSeal(cipherForKey(key), key, nonce, aad, pt)
}

// Dispatch AEAD decryption by key length: 16 B -> AES-128-GCM, 32 B -> ChaCha20-Poly1305.
func quicAeadDecrypt(key string, nonce string, aad string, ct string) *string {
	return quicAeadOpen(cipherForKey(key), key, nonce, aad, ct)
}

// HKDF-Expand-Label(secret, label, "", n) under the hash the secret came from: HKDF-SHA384 for a 48-byte
// TLS_AES_256_GCM_SHA384 traffic secret, HKDF-SHA256 for any other (RFC 9001 Section 5.1).
func quicHkdfLabel(secret string, label string, n int64) string {
	return tc.hkdfExpandLabelH(
		func() any { if (alLen(secret) == 48) { return 48 }; return 32 }(),
		secret,
		label,
		"",
		n,
	)
}

// True when secret has a 1-RTT traffic secret length this stack derives: 32 (SHA-256 suites) or 48 (SHA-384).
func quicSecretLenOk(secret string) bool {
	return ((alLen(secret) == 32) || (alLen(secret) == 48))
}

// TLS 1.3 Transcript-Hash of msgs under the suite's hash (SHA-384 for TLS_AES_256_GCM_SHA384, else SHA-256).
func quicTranscriptHash(cipher int64, msgs string) string {
	return tc.tlsTh(cipher, msgs)
}

// Zero-GC-residue 1-RTT packet protection key set backed by non-moving SecretSlots (zero !ffi needed).
type QSlotKeys struct {
	Cipher int64
	SecSlot int64
	KeySlot int64
	Iv string
	HpSlot int64
}

func makeQslotkeys(cipher int64, secSlot int64, keySlot int64, iv string, hpSlot int64) QSlotKeys {
	return QSlotKeys{Cipher: cipher, SecSlot: secSlot, KeySlot: keySlot, Iv: iv, HpSlot: hpSlot}
}

// RFC 8446 / 9001 HkdfLabel wire encoding for secret-slot-hkdf-expand / -iv12.
// local
func quicSlotHkdfInfo(outLen int64, label string) string {
	full := alCat("tls13 ", label)
	return alCat(bytesByte((alShr(outLen, 8) & 255)), bytesByte((outLen & 255)), bytesByte(alLen(full)), full, bytesByte(0))
}

// SecretSlot AEAD alg ID matching a QUIC TLS 1.3 cipher suite.
// local
func quicSlotAlg(cipher int64) int64 {
	if (cipher == cipherAes128Gcm()) {
		return 1
	} else if (cipher == cipherAes256Gcm()) {
		return 2
	} else {
		return 3
	}
}

// Derive 1-RTT QSlotKeys (sec-slot, key-slot, 12-B iv, hp-slot) directly into non-moving SecretSlots.
func quicSlotKeysFromSecret(cipher int64, secret string) QSlotKeys {
	halg := func() any { if (alLen(secret) == 48) { return 2 }; return 1 }()
	kl := quicKeyLen(cipher)
	ss := secretSlotFromBytes(secret)
	ks := secretSlotHkdfExpand(halg, ss, quicSlotHkdfInfo(kl, "quic key"), kl)
	iv := secretSlotHkdfIv12(halg, ss, quicSlotHkdfInfo(12, "quic iv"))
	hs := secretSlotHkdfExpand(halg, ss, quicSlotHkdfInfo(kl, "quic hp"), kl)
	return makeQslotkeys(cipher, ss, ks, iv, hs)
}

// RFC 9001 Section 6.1 Key Update directly SecretSlot -> SecretSlot; wipes previous sec-slot and key-slot.
func quicSlotKuNextBang(sk QSlotKeys) QSlotKeys {
	cipher := qslotkeysCipher(sk)
	oldSs := qslotkeysSecSlot(sk)
	oldKs := qslotkeysKeySlot(sk)
	hl := func() any { if (cipher == cipherAes256Gcm()) { return 48 }; return 32 }()
	halg := func() any { if (hl == 48) { return 2 }; return 1 }()
	kl := quicKeyLen(cipher)
	nss := secretSlotHkdfExpand(halg, oldSs, quicSlotHkdfInfo(hl, "quic ku"), hl)
	nks := secretSlotHkdfExpand(halg, nss, quicSlotHkdfInfo(kl, "quic key"), kl)
	niv := secretSlotHkdfIv12(halg, nss, quicSlotHkdfInfo(12, "quic iv"))
	_w1 := func() any { if (oldKs > 0) { return secretSlotWipeBang(oldKs) }; return nil }()
	_w2 := func() any { if (oldSs > 0) { return secretSlotWipeBang(oldSs) }; return nil }()
	return makeQslotkeys(cipher, nss, nks, niv, qslotkeysHpSlot(sk))
}

// Seal a QUIC packet payload reading the AEAD key directly from QSlotKeys (zero GC key copy).
func quicSlotAeadSeal(sk QSlotKeys, nonce string, aad string, pt string) string {
	return secretSlotAeadSeal(quicSlotAlg(qslotkeysCipher(sk)), qslotkeysKeySlot(sk), nonce, aad, pt)
}

// Open a QUIC packet payload reading the AEAD key directly from QSlotKeys; nil on auth failure.
func quicSlotAeadOpen(sk QSlotKeys, nonce string, aad string, ct string) *string {
	return secretSlotAeadOpen(quicSlotAlg(qslotkeysCipher(sk)), qslotkeysKeySlot(sk), nonce, aad, ct)
}

// Compute 5-byte AES-128-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
func quicSlotAes128Hp(sk QSlotKeys, sample string) string {
	return alSub(secretSlotAes128Ecb(qslotkeysHpSlot(sk), sample), 0, 5)
}

// Compute 5-byte AES-256-ECB QUIC header protection mask directly from QSlotKeys hp-slot.
func quicSlotAes256Hp(sk QSlotKeys, sample string) string {
	return alSub(secretSlotAes256Ecb(qslotkeysHpSlot(sk), sample), 0, 5)
}

// Zero-allocation 40-bit QUIC header protection mask fixnum from `pkt[off..off+16)` via AES-128-ECB hp-slot.
func quicSlotAes128HpMask5(sk QSlotKeys, pkt string, off int64) int64 {
	return secretSlotAes128HpMask5(qslotkeysHpSlot(sk), pkt, off)
}

// Zero-allocation FBIP 5-byte AES-128-ECB QUIC header protection mask into `dst[0..5)`.
// !unique: dst: !u8-vec, -> !u8-vec
func quicSlotAes128HpInto(sk QSlotKeys, dst []uint8, sample []uint8) []uint8 {
	return secretSlotAes128EcbInto(dst, qslotkeysHpSlot(sk), sample, 5)
}

// Zero-allocation FBIP 5-byte AES-256-ECB QUIC header protection mask into `dst[0..5)`.
// !unique: dst: !u8-vec, -> !u8-vec
func quicSlotAes256HpInto(sk QSlotKeys, dst []uint8, sample []uint8) []uint8 {
	return secretSlotAes256EcbInto(dst, qslotkeysHpSlot(sk), sample, 5)
}

// Deterministically zeroize (store-rel + fence) all SecretSlots in QSlotKeys.
func quicSlotKeysWipeBang(sk QSlotKeys) bool {
	_1 := func() any { if (qslotkeysKeySlot(sk) > 0) { return secretSlotWipeBang(qslotkeysKeySlot(sk)) }; return nil }()
	_2 := func() any { if (qslotkeysSecSlot(sk) > 0) { return secretSlotWipeBang(qslotkeysSecSlot(sk)) }; return nil }()
	_3 := func() any { if (qslotkeysHpSlot(sk) > 0) { return secretSlotWipeBang(qslotkeysHpSlot(sk)) }; return nil }()
	return true
}

// Packet protection suite for keys of key's length negotiated as cipher: a 16-byte key is AES-128-GCM (Initial
// keys are always AES-128-GCM), a 32-byte key AES-256-GCM when that suite was negotiated, else ChaCha20-Poly1305.
func quicSuiteForKey(cipher int64, key string) int64 {
	if (alLen(key) == 16) {
		return cipherAes128Gcm()
	} else if (cipher == cipherAes256Gcm()) {
		return cipherAes256Gcm()
	} else {
		return cipherChacha20Poly1305()
	}
}

// RFC 9001 Section 5.1 packet protection material (key iv hp) from a traffic secret; a 48-byte SHA-384 secret
// (TLS_AES_256_GCM_SHA384) uses HKDF-SHA384, any other the SHA-256 HKDF-Expand-Label schedule.
func quicPacketKeys(cipher int64, secret string) []string {
	n := quicKeyLen(cipher)
	return []any{
		quicHkdfLabel(secret, "quic key", n),
		quicHkdfLabel(secret, "quic iv", 12),
		quicHkdfLabel(secret, "quic hp", n),
	}
}

// RFC 9001 Section 6.1 next-generation traffic secret of the same length and hash as secret (32-byte SHA-256 or
// 48-byte SHA-384); the header protection key is never updated.
func quicKuSecret(secret string) string {
	return quicHkdfLabel(
		secret,
		"quic ku",
		func() any { if (alLen(secret) == 48) { return 48 }; return 32 }(),
	)
}

// Alias of quic-ku-secret: RFC 9001 Section 6.1 next-generation 1-RTT application traffic secret.
func quicNextAppSecret(secret string) string {
	return quicKuSecret(secret)
}

// RFC 9001 Section 6.6 AEAD confidentiality packet-count limit per key phase (2^23 for AES-GCM, 2^53 cap for ChaCha20).
func quicAeadConfLimit(cipher int64) int64 {
	if (cipher == cipherChacha20Poly1305()) {
		return 9007199254740991
	} else {
		return 8388608
	}
}

// RFC 9001 Section 6.6 AEAD integrity failed-packet limit per connection (2^52 for AES-GCM, 2^36 for ChaCha20).
func quicAeadIntegLimit(cipher int64) int64 {
	if (cipher == cipherChacha20Poly1305()) {
		return 68719476736
	} else {
		return 4503599627370496
	}
}

// Unmasked 1-RTT short header ready for AEAD verification under current, previous, or next-generation keys.
type UnmaskedShort struct {
	Pn int64
	Hdr string
	CtOff int64
	B0 int64
}

func makeUnmaskedshort(pn int64, hdr string, ctOff int64, b0 int64) UnmaskedShort {
	return UnmaskedShort{Pn: pn, Hdr: hdr, CtOff: ctOff, B0: b0}
}

// Remove RFC 9001 header protection from a 1-RTT short header once (hp key never rotates across key updates).
func unmaskShortCipher(cipher int64, pkt string, pnoff int64, end int64, hp string, largest int64) *UnmaskedShort {
	klen := quicKeyLen(cipher)
	if ((!((cipher == cipherAes128Gcm()) ||
			(cipher == cipherAes256Gcm()) ||
			(cipher == cipherChacha20Poly1305()))) ||
		(!(alLen(hp) == klen)) ||
		(pnoff < 1) ||
		(end > alLen(pkt)) ||
		(end < 20) ||
		(pnoff > alWrap((end - 20))) ||
		(!((alAt(pkt, 0) & 128) == 0))) {
		return nil
	} else {
		mask := quicHpMaskFor(cipher, hp, alSub(pkt, alWrap((pnoff + 4)), alWrap((pnoff + 20))))
		b0 := (alAt(pkt, 0) ^ (alAt(mask, 0) & 31))
		pnlen := alWrap(((b0 & 3) + 1))
		pnraw := w.xorBytes(alSub(pkt, pnoff, alWrap((pnoff + pnlen))), alSub(mask, 1, alWrap((1 + pnlen))))
		pn := w.pnDecode(largest, w.beInt(pnraw, 0, alLen(pnraw), 0), alWrap((8 * pnlen)))
		hdr := alCat(w.b1(b0), alSub(pkt, 1, pnoff), pnraw)
		return makeUnmaskedshort(pn, hdr, alWrap((pnoff + pnlen)), b0)
	}
}

// Authenticate and decrypt a previously unmasked 1-RTT short header packet with candidate (key, iv).
func openShortUnmasked(cipher int64, pkt string, u UnmaskedShort, end int64, key string, iv string) *string {
	klen := quicKeyLen(cipher)
	if ((!(alLen(key) == klen)) || (!(alLen(iv) == 12))) {
		return nil
	} else {
		return quicAeadOpen(
			cipher,
			key,
			w.pnNonce(iv, unmaskedshortPn(u)),
			unmaskedshortHdr(u),
			alSub(pkt, unmaskedshortCtOff(u), end),
		)
	}
}

// Compute 5-byte QUIC HP mask using hp-slot (AES-128-ECB inside SecretSlot) when hp-slot > 0, else hp bytes.
// local
func hpMaskSlotOrBytes(cipher int64, hpSlot int64, hp string, sample string) *string {
	if ((cipher == cipherAes128Gcm()) && (hpSlot > 0) && alTruthy(secretSlotLiveP(hpSlot))) {
		return alSub(secretSlotAes128Ecb(hpSlot, sample), 0, 5)
	} else if ((cipher == cipherAes256Gcm()) && (hpSlot > 0) && alTruthy(secretSlotLiveP(hpSlot))) {
		return alSub(secretSlotAes256Ecb(hpSlot, sample), 0, 5)
	} else if (alLen(hp) == quicKeyLen(cipher)) {
		return quicHpMaskFor(cipher, hp, sample)
	} else {
		return nil
	}
}

// Remove RFC 9001 header protection from a 1-RTT short header using SecretSlot hp-slot (AES-128/256) or hp bytes.
func unmaskShortSlotCipher(cipher int64, pkt string, pnoff int64, end int64, hpSlot int64, hp string, largest int64) *UnmaskedShort {
	if ((!((cipher == cipherAes128Gcm()) ||
			(cipher == cipherAes256Gcm()) ||
			(cipher == cipherChacha20Poly1305()))) ||
		(pnoff < 1) ||
		(end > alLen(pkt)) ||
		(end < 20) ||
		(pnoff > alWrap((end - 20))) ||
		(!((alAt(pkt, 0) & 128) == 0))) {
		return nil
	} else if ((cipher == cipherAes128Gcm()) && (hpSlot > 0) && alTruthy(secretSlotLiveP(hpSlot))) {
		m5 := secretSlotAes128HpMask5(hpSlot, pkt, alWrap((pnoff + 4)))
		b0 := (alAt(pkt, 0) ^ (m5 & 31))
		pnlen := alWrap(((b0 & 3) + 1))
		p0 := (alAt(pkt, pnoff) ^ (alShr(m5, 8) & 255))
		p1 := func() any { if (pnlen >= 2) { return (alAt(pkt, alWrap((pnoff + 1))) ^ (alShr(m5, 16) & 255)) }; return 0 }()
		p2 := func() any { if (pnlen >= 3) { return (alAt(pkt, alWrap((pnoff + 2))) ^ (alShr(m5, 24) & 255)) }; return 0 }()
		p3 := func() any { if (pnlen >= 4) { return (alAt(pkt, alWrap((pnoff + 3))) ^ (alShr(m5, 32) & 255)) }; return 0 }()
		pnraw := func() any {
			if (pnlen == 1) {
				return w.b1(p0)
			} else if (pnlen == 2) {
				return alCat(w.b1(p0), w.b1(p1))
			} else if (pnlen == 3) {
				return alCat(w.b1(p0), w.b1(p1), w.b1(p2))
			} else {
				return alCat(w.b1(p0), w.b1(p1), w.b1(p2), w.b1(p3))
			}
		}()
		pnBe := func() any {
			if (pnlen == 1) {
				return p0
			} else if (pnlen == 2) {
				return (alWrap(alShl(p0, 8)) | p1)
			} else if (pnlen == 3) {
				return (alWrap(alShl(p0, 16)) | (alWrap(alShl(p1, 8)) | p2))
			} else {
				return (alWrap(alShl(p0, 24)) | (alWrap(alShl(p1, 16)) | (alWrap(alShl(p2, 8)) | p3)))
			}
		}()
		pn := w.pnDecode(largest, pnBe, alWrap((8 * pnlen)))
		hdr := alCat(w.b1(b0), alSub(pkt, 1, pnoff), pnraw)
		return makeUnmaskedshort(pn, hdr, alWrap((pnoff + pnlen)), b0)
	} else {
		mask := hpMaskSlotOrBytes(cipher, hpSlot, hp, alSub(pkt, alWrap((pnoff + 4)), alWrap((pnoff + 20))))
		if (mask == nil) {
			return nil
		} else {
			b0 := (alAt(pkt, 0) ^ (alAt(mask, 0) & 31))
			pnlen := alWrap(((b0 & 3) + 1))
			pnraw := w.xorBytes(alSub(pkt, pnoff, alWrap((pnoff + pnlen))), alSub(mask, 1, alWrap((1 + pnlen))))
			pn := w.pnDecode(largest, w.beInt(pnraw, 0, alLen(pnraw), 0), alWrap((8 * pnlen)))
			hdr := alCat(w.b1(b0), alSub(pkt, 1, pnoff), pnraw)
			return makeUnmaskedshort(pn, hdr, alWrap((pnoff + pnlen)), b0)
		}
	}
}

// Authenticate and decrypt a previously unmasked 1-RTT packet reading the AEAD key directly from key-slot.
func openShortSlotUnmasked(cipher int64, pkt string, u UnmaskedShort, end int64, keySlot int64, iv string) *string {
	if ((keySlot <= 0) || (!alTruthy(secretSlotLiveP(keySlot))) || (!(alLen(iv) == 12))) {
		return nil
	} else {
		return secretSlotAeadOpen(
			quicSlotAlg(cipher),
			keySlot,
			w.pnNonce(iv, unmaskedshortPn(u)),
			unmaskedshortHdr(u),
			alSub(pkt, unmaskedshortCtOff(u), end),
		)
	}
}

// Build a protected 1-RTT short header packet reading the AEAD key directly from key-slot (and AES-128 HP
// from hp-slot when > 0), with zero GC-heap AEAD key copy.
func protectShortSlotCipher(cipher int64, phase int64, dcid string, pn int64, largestAcked int64, payload string, keySlot int64, iv string, hpSlot int64, hp string) string {
	pnlen := w.pnEncodeLen(pn, largestAcked)
	hdr := alCat(w.b1((64 | (alWrap(alShl((phase & 1), 2)) | alWrap((pnlen - 1))))), dcid, w.pnBytes(pn, pnlen))
	pnoff := alWrap((1 + alLen(dcid)))
	pl := w.padMin(payload, alWrap((4 - pnlen)))
	ct := secretSlotAeadSeal(quicSlotAlg(cipher), keySlot, w.pnNonce(iv, pn), hdr, pl)
	soff := alWrap((4 - pnlen))
	mask := hpMaskSlotOrBytes(cipher, hpSlot, hp, alSub(ct, soff, alWrap((soff + 16))))
	if (mask == nil) {
		return ""
	} else {
		b0 := (alAt(hdr, 0) ^ (alAt(mask, 0) & 31))
		pnm := w.xorBytes(alSub(hdr, pnoff, alWrap((pnoff + pnlen))), alSub(mask, 1, alWrap((1 + pnlen))))
		return alCat(w.b1(b0), alSub(hdr, 1, pnoff), pnm, ct)
	}
}

// Encrypt payload under hdr and apply RFC 9001 header protection with an explicit suite.
// local
func protectRaw(cipher int64, hdr string, pnoff int64, pnlen int64, pn int64, payload string, key string, iv string, hp string, long bool) string {
	ct := quicAeadSeal(cipher, key, w.pnNonce(iv, pn), hdr, payload)
	soff := alWrap((4 - pnlen))
	mask := quicHpMaskFor(cipher, hp, alSub(ct, soff, alWrap((soff + 16))))
	b0 := (alAt(hdr, 0) ^ (alAt(mask, 0) & func() any { if alTruthy(long) { return 15 }; return 31 }()))
	pnm := w.xorBytes(alSub(hdr, pnoff, alWrap((pnoff + pnlen))), alSub(mask, 1, alWrap((1 + pnlen))))
	return alCat(w.b1(b0), alSub(hdr, 1, pnoff), pnm, ct)
}

// Build a protected 1-RTT short header packet for an explicit suite; phase is the RFC 9001 Section 6
// Key Phase bit (0 or 1).
func protectShortCipher(cipher int64, phase int64, dcid string, pn int64, largestAcked int64, payload string, key string, iv string, hp string) string {
	pnlen := w.pnEncodeLen(pn, largestAcked)
	hdr := alCat(w.b1((64 | (alWrap(alShl((phase & 1), 2)) | alWrap((pnlen - 1))))), dcid, w.pnBytes(pn, pnlen))
	return protectRaw(
		cipher,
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

// Build a protected 1-RTT short header packet (Key Phase 0, suite inferred from the key length).
func protectShortRaw(dcid string, pn int64, largestAcked int64, payload string, key string, iv string, hp string) string {
	return protectShortCipher(cipherForKey(key), 0, dcid, pn, largestAcked, payload, key, iv, hp)
}

// Build a protected long header packet (ptype 0 Initial, 2 Handshake) for an explicit suite.
func protectLongCipher(cipher int64, ptype int64, dcid string, scid string, token string, pn int64, largestAcked int64, payload string, key string, iv string, hp string) string {
	pnlen := w.pnEncodeLen(pn, largestAcked)
	pl := w.padMin(payload, alWrap((4 - pnlen)))
	h0 := alCat(w.b1((192 | (alWrap(alShl(ptype, 4)) | alWrap((pnlen - 1))))), w.be32(1), w.b1(alLen(dcid)), dcid, w.b1(alLen(scid)), scid, func() any { if (ptype == 0) { return alCat(w.vlq(alLen(token)), token) }; return "" }())
	lenv := w.vlq(alWrap((pnlen + alWrap((alLen(pl) + 16)))))
	hdr := alCat(h0, lenv, w.pnBytes(pn, pnlen))
	return protectRaw(cipher, hdr, alWrap((alLen(h0) + alLen(lenv))), pnlen, pn, pl, key, iv, hp, true)
}

// Build a protected long header packet (suite inferred from the key length).
func protectLongRaw(ptype int64, dcid string, scid string, token string, pn int64, largestAcked int64, payload string, key string, iv string, hp string) string {
	return protectLongCipher(
		cipherForKey(key),
		ptype,
		dcid,
		scid,
		token,
		pn,
		largestAcked,
		payload,
		key,
		iv,
		hp,
	)
}

// True when cipher is a supported QUIC suite, key/hp/iv lengths match it, the header form bit of pkt
// matches long, and pnoff/end bound a sample-sized protected region inside pkt (fail closed otherwise).
// local
func unprotectArgsOk(cipher int64, pkt string, pnoff int64, end int64, long bool, key string, iv string, hp string) bool {
	klen := quicKeyLen(cipher)
	return (((cipher == cipherAes128Gcm()) ||
			(cipher == cipherAes256Gcm()) ||
			(cipher == cipherChacha20Poly1305())) &&
		(alLen(key) == klen) &&
		(alLen(hp) == klen) &&
		(alLen(iv) == 12) &&
		(pnoff >= 1) &&
		(end <= alLen(pkt)) &&
		(end >= 20) &&
		(pnoff <= alWrap((end - 20))) &&
		alEq(long, (!((alAt(pkt, 0) & 128) == 0))))
}

// Remove header protection and authenticate pkt for an explicit suite as (pn . (plaintext . first-byte)), or
// nil; a short header Key Phase of 1 is accepted only when kp-ok, reserved bits are left to the caller.
// local
func unprotectCore(cipher int64, pkt string, pnoff int64, end int64, long bool, key string, iv string, hp string, largest int64, kpOk bool) *struct{ Head int64; Tail struct{ Head string; Tail int64 } } {
	if (!(alTruthy(unprotectArgsOk(cipher, pkt, pnoff, end, long, key, iv, hp)))) {
		return nil
	} else {
		mask := quicHpMaskFor(cipher, hp, alSub(pkt, alWrap((pnoff + 4)), alWrap((pnoff + 20))))
		b0 := (alAt(pkt, 0) ^ (alAt(mask, 0) & func() any { if alTruthy(long) { return 15 }; return 31 }()))
		pnlen := alWrap(((b0 & 3) + 1))
		pnraw := w.xorBytes(alSub(pkt, pnoff, alWrap((pnoff + pnlen))), alSub(mask, 1, alWrap((1 + pnlen))))
		pn := w.pnDecode(largest, w.beInt(pnraw, 0, alLen(pnraw), 0), alWrap((8 * pnlen)))
		if ((!alTruthy(long)) && (!alTruthy(kpOk)) && ((b0 & 4) == 4)) {
			return nil
		} else {
			hdr := alCat(w.b1(b0), alSub(pkt, 1, pnoff), pnraw)
			pt := quicAeadOpen(cipher, key, w.pnNonce(iv, pn), hdr, alSub(pkt, alWrap((pnoff + pnlen)), end))
			if (pt == nil) {
				return nil
			} else {
				return alCons(pn, alCons(pt, b0))
			}
		}
	}
}

// True when the unmasked first byte has zero RFC 9001 Section 5.4.1 reserved bits (long 0x0c, short 0x18);
// strict additionally rejects a short header Key Phase of 1.
// local
func reservedOk(b0 int64, long bool, strict bool) bool {
	if alTruthy(long) {
		return ((b0 & 12) == 0)
	} else {
		return ((b0 & func() any { if alTruthy(strict) { return 28 }; return 24 }()) == 0)
	}
}

// Remove header protection and authenticate pkt without rejecting reserved header bits (for
// RFC 9000 Section 17.2 callers that raise PROTOCOL_VIOLATION only after AEAD authentication).
func unprotectRawAny(pkt string, pnoff int64, end int64, long bool, key string, iv string, hp string, largest int64) *struct{ Head int64; Tail struct{ Head string; Tail int64 } } {
	if ((!(alLen(key) == 16)) && (!(alLen(key) == 32))) {
		return nil
	} else {
		return unprotectCore(cipherForKey(key), pkt, pnoff, end, long, key, iv, hp, largest, nil)
	}
}

// unprotect-raw-any with the suite chosen by quic-suite-for-key from the negotiated cipher (Initial and Handshake
// spaces under AES-128-GCM, AES-256-GCM or ChaCha20-Poly1305 keys).
func unprotectRawAnyFor(cipher int64, pkt string, pnoff int64, end int64, long bool, key string, iv string, hp string, largest int64) *struct{ Head int64; Tail struct{ Head string; Tail int64 } } {
	if ((!(alLen(key) == 16)) && (!(alLen(key) == 32))) {
		return nil
	} else {
		return unprotectCore(quicSuiteForKey(cipher, key), pkt, pnoff, end, long, key, iv, hp, largest, nil)
	}
}

// Remove header protection, reject non-zero RFC 9001 Section 5.4.1 reserved bits, and authenticate pkt.
func unprotectRaw(pkt string, pnoff int64, end int64, long bool, key string, iv string, hp string, largest int64) *struct{ Head int64; Tail struct{ Head string; Tail int64 } } {
	r := unprotectRawAny(pkt, pnoff, end, long, key, iv, hp, largest)
	if ((r == nil) || (!(alTruthy(reservedOk(alTail(alTail(r)), long, true))))) {
		return nil
	} else {
		return r
	}
}

// Explicit-suite unprotect that accepts either Key Phase (bit 0x04 of the returned first byte, RFC 9001
// Section 6) and rejects non-zero reserved bits; nil on any failure.
func unprotectCipher(cipher int64, pkt string, pnoff int64, end int64, long bool, key string, iv string, hp string, largest int64) *struct{ Head int64; Tail struct{ Head string; Tail int64 } } {
	r := unprotectCore(cipher, pkt, pnoff, end, long, key, iv, hp, largest, true)
	if ((r == nil) || (!(alTruthy(reservedOk(alTail(alTail(r)), long, nil))))) {
		return nil
	} else {
		return r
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

// Self-signed X.509 v3 ML-DSA-level (44, 65, 87) certificate for the FIPS 204 seed xi (CN=localhost, pure
// ML-DSA signature with x509_pqc) as (cert-der . public-key), or nil for a bad level or seed.
func quicMldsaCert(level int64, xi string) *struct{ Head string; Tail string } {
	_ = pqc.mldsaKeyFromSeed(level, xi)
	if false {
		return nil
	}
	if false {
		_ = pqc.mldsaSpkiEncode(level, pqc.mldsaprivkeyPk(k))
		if false {
			return nil
		}
		if false {
			alg := pqc.mldsaAlgIdDer(level)
			name := derSeq(derWrap(49, derSeq(alCat(derWrap(6, w.hexc("550403")), derWrap(12, "localhost")))))
			val := derSeq(alCat(derWrap(23, "240101000000Z"), derWrap(23, "340101000000Z")))
			tbs := derSeq(alCat(derWrap(160, derWrap(2, bytesByte(2))), derWrap(2, bytesByte(level)), alg, name, val, name, spki))
			_ = pqc.mldsaSignTbs(k, tbs, "")
			if false {
				return alCons(derSeq(alCat(tbs, alg, derBits(sig))), pqc.mldsaprivkeyPk(k))
			}
			if false {
				return nil
			}
			panic("non-exhaustive")
		}
		panic("non-exhaustive")
	}
	panic("non-exhaustive")
}

// QuicConfig seed of an ML-DSA server identity: "mldsa:", the level byte, the 32-byte seed xi, then the DER
// certificate (a plain 32-byte seed stays an Ed25519 identity).
func quicMldsaIdBlob(level int64, xi string, cert string) string {
	return alCat("mldsa:", bytesByte(level), xi, cert)
}

// ML-DSA level (44, 65 or 87) of a server identity seed made by quic-mldsa-id-blob, else 0 (Ed25519).
func quicIdMldsaLevel(seed string) int64 {
	if ((alLen(seed) < 40) || (!(alEqual(alSub(seed, 0, 6), "mldsa:")))) {
		return 0
	} else {
		l := alAt(seed, 6)
		if ((l == 44) || (l == 65) || (l == 87)) {
			return l
		} else {
			return 0
		}
	}
}

// Leaf certificate DER a server identity presents: the ML-DSA blob's certificate or the Ed25519 self-signed one.
func quicServerCert(seed string, pub string) string {
	if (quicIdMldsaLevel(seed) > 0) {
		return alSub(seed, 39, alLen(seed))
	} else {
		return quicEd25519Cert(seed, pub)
	}
}

// SignatureScheme a server identity signs CertificateVerify with: ML-DSA for an ML-DSA blob, else Ed25519.
func quicServerScheme(seed string, pub string) int64 {
	if (quicIdMldsaLevel(seed) > 0) {
		return sigMldsaForKey(pub)
	} else {
		return sigEd25519()
	}
}

// Server CertificateVerify message over transcript hash th: Ed25519, or hedged pure ML-DSA (empty context) with
// the 32-byte rnd; "" when signing fails.
func quicServerCv(seed string, pub string, th string, rnd string) string {
	msg := w.cvContent(th)
	scheme := quicServerScheme(seed, pub)
	if (scheme == sigEd25519()) {
		return tlsBuildCv(tls.ed25519Sign(seed, msg))
	} else {
		sig := tpq.tlsMldsaSign(tpq.tlsMldsaSchemeKind(scheme), alSub(seed, 7, 39), msg, rnd)
		if (sig == nil) {
			return ""
		} else {
			return tlsBuildCvScheme(scheme, sig)
		}
	}
}

// Parsed ClientHello fields; err = 0 on success, else TLS alert transport error code (0x100 + alert).
// peer-pub is the selected key share: a 32-byte X25519 key or a 1216-byte X25519MLKEM768 share.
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

// Assemble a TLS 1.3 ClientHello from key_share entries ks and the supported_groups list groups.
// local
func buildCh(random string, ks string, groups string, alpn string, tp string, cipherPref int64) string {
	cp := prefCipher(cipherPref)
	suites := func() any {
		if (cp == cipherAes128Gcm()) {
			return u16be(cipherAes128Gcm())
		} else if (cp == cipherAes256Gcm()) {
			return u16be(cipherAes256Gcm())
		} else if (cp == cipherChacha20Poly1305()) {
			return u16be(cipherChacha20Poly1305())
		} else {
			return alCat(u16be(cipherAes128Gcm()), u16be(cipherAes256Gcm()), u16be(cipherChacha20Poly1305()))
		}
	}()
	eVer := tlsExt(43, alCat(bytesByte(2), u16be(772)))
	eGrp := tlsExt(10, vec16(groups))
	eSig := tlsExt(13, vec16(alCat(u16be(2055), u16be(2308), u16be(2309), u16be(2310))))
	eKs := tlsExt(51, vec16(ks))
	eAlpn := tlsExt(16, vec16(w.alpnBytes(alpn)))
	eTp := tlsExt(57, tp)
	body := alCat(u16be(771), random, bytesByte(0), vec16(suites), bytesByte(1), bytesByte(0), vec16(alCat(eVer, eGrp, eSig, eKs, eAlpn, eTp)))
	return w.hsWrap(1, body)
}

// Build a standard RFC 8446 TLS 1.3 ClientHello with one X25519 key share, ALPN and quic_transport_parameters,
// offering Ed25519 and ML-DSA-44/65/87 signatures. cipher-pref 0 offers AES-128-GCM, AES-256-GCM (SHA-384) and
// ChaCha20-Poly1305; 0x1301, 0x1302 or 0x1303 offers only that suite.
func tlsBuildCh(random string, pub string, alpn string, tp string, cipherPref int64) string {
	return buildCh(random, alCat(u16be(29), vec16(pub)), u16be(29), alpn, tp, cipherPref)
}

// Pick the preferred mutually supported TLS 1.3 cipher suite from the client's 2-byte list: the pinned suite of
// a non-zero pref, else AES-128-GCM, then AES-256-GCM (SHA-384), then ChaCha20-Poly1305.
// local
func pickCipher(s string, p int64, end int64, pref int64, hasAes bool, hasCc bool, has256 bool) int64 {
	if (p >= end) {
		if (pref == cipherAes128Gcm()) {
			if alTruthy(hasAes) {
				return cipherAes128Gcm()
			} else {
				return 0
			}
		} else if (pref == cipherAes256Gcm()) {
			if alTruthy(has256) {
				return cipherAes256Gcm()
			} else {
				return 0
			}
		} else if (pref == cipherChacha20Poly1305()) {
			if alTruthy(hasCc) {
				return cipherChacha20Poly1305()
			} else {
				return 0
			}
		} else if alTruthy(hasAes) {
			return cipherAes128Gcm()
		} else if alTruthy(has256) {
			return cipherAes256Gcm()
		} else if alTruthy(hasCc) {
			return cipherChacha20Poly1305()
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
			alOr(has256, func() any { return (cs == cipherAes256Gcm()) }),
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

// Scan client key_share entries for the X25519 (32 B) and X25519MLKEM768 (1216 B) shares as (x25519 hybrid ok);
// ok is "0" for truncation, a wrongly sized share of either group or a repeated group (RFC 8446 Section 4.2.8).
// local
func findShares(s string, p int64, end int64, x string, h string) []string {
	if (p == end) {
		return []any{x, h, "1"}
	} else if (alWrap((p + 4)) > end) {
		return []any{"", "", "0"}
	} else {
		grp := rd16(s, p)
		kl := rd16(s, alWrap((p + 2)))
		nxt := alWrap((alWrap((p + 4)) + kl))
		if (nxt > end) {
			return []any{"", "", "0"}
		} else if (grp == 29) {
			if ((!(kl == 32)) || (alLen(x) > 0)) {
				return []any{"", "", "0"}
			} else {
				return findShares(s, nxt, end, alSub(s, alWrap((p + 4)), nxt), h)
			}
		} else if (grp == 4588) {
			if ((!(kl == 1216)) || (alLen(h) > 0)) {
				return []any{"", "", "0"}
			} else {
				return findShares(s, nxt, end, x, alSub(s, alWrap((p + 4)), nxt))
			}
		} else {
			return findShares(s, nxt, end, x, h)
		}
	}
}

// True when a signature_algorithms list in s[p..end) offers Ed25519 or any ML-DSA scheme this stack signs with.
// local
func sigAny(s string, p int64, end int64) bool {
	return (alTruthy(hasU16(s, p, end, sigEd25519())) ||
		alTruthy(hasU16(s, p, end, 2308)) ||
		alTruthy(hasU16(s, p, end, 2309)) ||
		alTruthy(hasU16(s, p, end, 2310)))
}

// Scan result for a ClientHello rejected with marker m (E decode, I duplicate, S sig_alg, P key share).
// local
func chErr(m string) []string {
	return []any{m, "", "", "", "0", "", "0"}
}

// Walk ClientHello extensions extracting supported_versions, key shares, supported_groups, ALPN, sig_algs and
// QUIC TP as (v13 x25519 alpn tp got-tp hybrid hybrid-listed). Rejects duplicate extension types (RFC 8446
// Section 4.2), > 64 extensions (DoS cap), malformed key_share or supported_groups and a sig_alg list with
// neither Ed25519 nor ML-DSA (the server checks its own scheme with tls-ch-sig-offered).
// local
func scanChExts(s string, p int64, end int64, wantAlpn string, seen map[int64]bool, cnt int64, v13 bool, pub string, alpn string, tp string, gotTp bool, hyb string, ghyb bool) []string {
	if (p >= end) {
		return []any{
			func() any { if alTruthy(v13) { return "1" }; return "0" }(),
			pub,
			alpn,
			tp,
			func() any { if alTruthy(gotTp) { return "1" }; return "0" }(),
			hyb,
			func() any { if alTruthy(ghyb) { return "1" }; return "0" }(),
		}
	} else if ((alWrap((p + 4)) > end) || (cnt >= 64)) {
		return chErr("E")
	} else {
		et := rd16(s, p)
		el := rd16(s, alWrap((p + 2)))
		b0 := alWrap((p + 4))
		nxt := alWrap((b0 + el))
		sn := alPut(seen, et, true)
		c1 := alWrap((cnt + 1))
		if (nxt > end) {
			return chErr("E")
		} else if alHas(seen, et) {
			return chErr("I")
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
				sn,
				c1,
				alOr(v13, func() any { return ok }),
				pub,
				alpn,
				tp,
				gotTp,
				hyb,
				ghyb,
			)
		} else if (et == 13) {
			if ((el < 4) || (!((el & 1) == 0)) || (!(alWrap((2 + rd16(s, b0))) == el))) {
				return chErr("E")
			} else if (!(alTruthy(sigAny(s, alWrap((b0 + 2)), nxt)))) {
				return chErr("S")
			} else {
				return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, tp, gotTp, hyb, ghyb)
			}
		} else if (et == 10) {
			if ((el < 4) || (!((el & 1) == 0)) || (!(alWrap((2 + rd16(s, b0))) == el))) {
				return chErr("E")
			} else {
				return scanChExts(
					s,
					nxt,
					end,
					wantAlpn,
					sn,
					c1,
					v13,
					pub,
					alpn,
					tp,
					gotTp,
					hyb,
					hasU16(s, alWrap((b0 + 2)), nxt, 4588),
				)
			}
		} else if (et == 51) {
			k := func() any { if ((el >= 2) && (alWrap((2 + rd16(s, b0))) == el)) { return findShares(s, alWrap((b0 + 2)), nxt, "", "") }; return []any{"", "", "0"} }()
			if (!(alEqual(nth(2, k), "1"))) {
				return chErr("P")
			} else {
				return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, nth(0, k), alpn, tp, gotTp, nth(1, k), ghyb)
			}
		} else if (et == 16) {
			a := func() any { if ((el >= 2) && (alWrap((2 + rd16(s, b0))) == el)) { return findAlpn(s, alWrap((b0 + 2)), nxt, wantAlpn) }; return "" }()
			return scanChExts(
				s,
				nxt,
				end,
				wantAlpn,
				sn,
				c1,
				v13,
				pub,
				func() any { if (alLen(a) > 0) { return a }; return alpn }(),
				tp,
				gotTp,
				hyb,
				ghyb,
			)
		} else if (et == 57) {
			return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, alSub(s, b0, nxt), true, hyb, ghyb)
		} else {
			return scanChExts(s, nxt, end, wantAlpn, sn, c1, v13, pub, alpn, tp, gotTp, hyb, ghyb)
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

// Choose the key share from a scanned ClientHello under the server preference: X25519MLKEM768 when offered
// (and listed in supported_groups) unless the preference is classic-only, else X25519; "" when none fits.
// local
func selectShare(xpub string, hyb string, pref int64) string {
	if ((alLen(hyb) == 1216) && (!alTruthy(prefClassic(pref)))) {
		return hyb
	} else if alTruthy(prefPqOnly(pref)) {
		return ""
	} else {
		return xpub
	}
}

// Map a ClientHello extension scan to the parsed result, checking versions, cipher, key share, ALPN and TP.
// local
func chFromScan(ex []string, sid string, cipher int64, wantAlpn string, pref int64) TlsChParsed {
	v13 := nth(0, ex)
	hyb := nth(5, ex)
	share := selectShare(nth(1, ex), hyb, pref)
	alpn := nth(2, ex)
	if alEqual(v13, "E") {
		return makeTlschparsed("", 0, "", "", "", 306)
	} else if alEqual(v13, "I") {
		return makeTlschparsed("", 0, "", "", "", 303)
	} else if alEqual(v13, "P") {
		return makeTlschparsed("", 0, "", "", "", 303)
	} else if alEqual(v13, "S") {
		return makeTlschparsed("", 0, "", "", "", 296)
	} else if (!(alEqual(v13, "1"))) {
		return makeTlschparsed("", 0, "", "", "", 326)
	} else if ((alLen(hyb) > 0) && (!(alEqual(nth(6, ex), "1")))) {
		return makeTlschparsed("", 0, "", "", "", 303)
	} else if (cipher == 0) {
		return makeTlschparsed("", 0, "", "", "", 296)
	} else if (alLen(share) == 0) {
		return makeTlschparsed("", 0, "", "", "", 296)
	} else if (!(alEqual(alpn, wantAlpn))) {
		return makeTlschparsed("", 0, "", "", "", 376)
	} else if (!(alEqual(nth(4, ex), "1"))) {
		return makeTlschparsed("", 0, "", "", "", 365)
	} else {
		return makeTlschparsed(sid, cipher, share, alpn, nth(3, ex), 0)
	}
}

// Parse a standard RFC 8446 TLS 1.3 ClientHello body; err != 0 carries the RFC 9001 CRYPTO_ERROR code.
// cipher-pref may carry the kex-* preference bits selecting which offered key share the server accepts.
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
				cipher := pickCipher(body, alWrap((p1 + 2)), p2, prefCipher(cipherPref), nil, nil, nil)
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
						return chFromScan(
							scanChExts(body, e0, n, wantAlpn, map[any]any{}, 0, nil, "", "", "", nil, "", nil),
							sid,
							cipher,
							wantAlpn,
							cipherPref,
						)
					}
				}
			}
		}
	}
}

// Build a standard RFC 8446 TLS 1.3 ServerHello with supported_versions and the selected key share: a
// 32-byte X25519 key or a 1120-byte X25519MLKEM768 share (ML-KEM-768 ciphertext || X25519 key).
func tlsBuildSh(random string, sessionId string, cipher int64, pub string) string {
	eVer := tlsExt(43, u16be(772))
	eKs := tlsExt(
		51,
		alCat(u16be(func() any { if (alLen(pub) == 1120) { return 4588 }; return 29 }()), vec16(pub)),
	)
	body := alCat(u16be(771), random, bytesByte(alLen(sessionId)), sessionId, u16be(cipher), bytesByte(0), vec16(alCat(eVer, eKs)))
	return w.hsWrap(2, body)
}

// True when a ServerHello key_share body of el bytes at b0 is a group the client offered with its exact size.
// local
func shShareOk(s string, b0 int64, el int64, pref int64) bool {
	grp := rd16(s, b0)
	kl := rd16(s, alWrap((b0 + 2)))
	if ((el == 36) && (grp == 29) && (kl == 32)) {
		return (!alTruthy(prefPqOnly(pref)))
	} else if ((el == 1124) && (grp == 4588) && (kl == 1120)) {
		return prefOfferPq(pref)
	} else {
		return nil
	}
}

// Walk ServerHello extensions extracting supported_versions (0x0304) and the key share; rejects duplicates,
// > 64 extensions and a group the client did not offer.
// local
func scanShExts(s string, p int64, end int64, seen map[int64]bool, cnt int64, v13 bool, pub string, pref int64) *string {
	if (p >= end) {
		if (alTruthy(v13) && (alLen(pub) > 0)) {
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
				return scanShExts(s, nxt, end, alPut(seen, et, true), alWrap((cnt + 1)), true, pub, pref)
			} else {
				panic("non-exhaustive")
			}
		} else if (et == 51) {
			if ((el >= 4) && alTruthy(shShareOk(s, b0, el, pref))) {
				return scanShExts(
					s,
					nxt,
					end,
					alPut(seen, et, true),
					alWrap((cnt + 1)),
					v13,
					alSub(s, alWrap((b0 + 4)), nxt),
					pref,
				)
			} else {
				panic("non-exhaustive")
			}
		} else {
			return scanShExts(s, nxt, end, alPut(seen, et, true), alWrap((cnt + 1)), v13, pub, pref)
		}
	}
}

// RFC 8446 Section 4.1.3 HelloRetryRequest sentinel random (SHA-256("HelloRetryRequest")).
// local
func hrrRandom() string {
	return w.hexc("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c")
}

// Parse a standard RFC 8446 TLS 1.3 ServerHello body as (cipher . peer-share), or nil; the share is a 32-byte
// X25519 key or (only when cipher-pref offered it) a 1120-byte X25519MLKEM768 share.
// Rejects HelloRetryRequest sentinel random and non-empty legacy_session_id_echo.
func tlsParseSh(body string, cipherPref int64) *struct{ Head int64; Tail string } {
	n := alLen(body)
	cp := prefCipher(cipherPref)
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
			csOk := (((cs == cipherAes128Gcm()) || (cs == cipherAes256Gcm()) || (cs == cipherChacha20Poly1305())) &&
				((cp == 0) || (cs == cp)))
			if ((!alTruthy(csOk)) || (!(comp == 0)) || (!(alWrap((e0 + extl)) == n))) {
				return nil
			} else {
				pub := scanShExts(body, e0, n, map[any]any{}, 0, nil, "", cipherPref)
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
	leaf := certLeaf(body)
	if (leaf == nil) {
		return nil
	} else {
		return tls.acrTlsCertPubkey(leaf)
	}
}

// Leaf certificate DER of a strictly framed RFC 8446 Certificate body, or nil.
// local
func certLeaf(body string) *string {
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
						return alSub(body, c0, c1)
					}
				}
			}
		}
	}
}

// Leaf public key of a Certificate body as (kind . key): ('ed25519 . 32-byte key) for an Ed25519 leaf, or
// ('mldsa44 / 'mldsa65 / 'mldsa87 . FIPS 204 key) for an ML-DSA leaf parsed by lib/acr_tls_asn1.aln; nil otherwise.
func tlsParseCertKey(body string) *struct{ Head AlSym; Tail string } {
	leaf := certLeaf(body)
	if (leaf == nil) {
		return nil
	} else {
		ed := tls.acrTlsCertPubkey(leaf)
		if ((!(ed == nil)) && (alLen(ed) == 32)) {
			return alCons(alSym("ed25519"), ed)
		} else {
			cs := asn1.x509ParseList([]any{leaf}, nil)
			if ((cs == nil) || (alHead(cs) == nil)) {
				return nil
			} else {
				pk := asn1.x509certificatePublicKey(alHead(cs))
				kind := asn1.x509publickeyKind(pk)
				if (tpq.tlsMldsaLevel(kind) > 0) {
					return alCons(kind, asn1.x509publickeyKey(pk))
				} else {
					panic("non-exhaustive")
				}
			}
		}
	}
}

// Build a standard RFC 8446 CertificateVerify for Ed25519 (signature scheme 0x0807).
func tlsBuildCv(sig string) string {
	return tlsBuildCvScheme(sigEd25519(), sig)
}

// Build a standard RFC 8446 CertificateVerify carrying sig under SignatureScheme scheme.
func tlsBuildCvScheme(scheme int64, sig string) string {
	return w.hsWrap(15, alCat(u16be(scheme), vec16(sig)))
}

// RFC 8032 Ed25519 SignatureScheme (0x0807).
func sigEd25519() int64 {
	return 2055
}

// ML-DSA SignatureScheme (0x0904 / 0x0905 / 0x0906) for a FIPS 204 public key of 1312 / 1952 / 2592 bytes, else 0.
func sigMldsaForKey(pk string) int64 {
	if (alLen(pk) == 1312) {
		return 2308
	} else if (alLen(pk) == 1952) {
		return 2309
	} else if (alLen(pk) == 2592) {
		return 2310
	} else {
		return 0
	}
}

// Verify a server CertificateVerify (scheme . sig) over the content for transcript hash th against the
// certificate key pk: Ed25519 (32-byte key, 0x0807) or the pure ML-DSA level matching pk's length (empty context).
func quicCvVerify(pk string, scheme int64, sig string, th string) bool {
	msg := w.cvContent(th)
	if ((scheme == sigEd25519()) && (alLen(pk) == 32) && (alLen(sig) == 64)) {
		return tls.ed25519Verify(pk, msg, sig)
	} else if ((scheme > 0) && (scheme == sigMldsaForKey(pk))) {
		return tpq.tlsMldsaVerify(tpq.tlsMldsaSchemeKind(scheme), pk, msg, sig)
	} else {
		return nil
	}
}

// True when a ClientHello body that tls-parse-ch accepted lists scheme in signature_algorithms.
func tlsChSigOffered(body string, scheme int64) bool {
	p1 := alWrap((35 + alAt(body, 34)))
	p2 := alWrap((alWrap((p1 + 2)) + rd16(body, p1)))
	p3 := alWrap((alWrap((p2 + 1)) + alAt(body, p2)))
	return chSigScan(body, alWrap((p3 + 2)), alLen(body), scheme)
}

// Walk ClientHello extensions in s[p..end) for signature_algorithms (13) and check it lists scheme.
// local
func chSigScan(s string, p int64, end int64, scheme int64) bool {
	if (alWrap((p + 4)) > end) {
		return nil
	} else {
		nxt := alWrap((alWrap((p + 4)) + rd16(s, alWrap((p + 2)))))
		if (nxt > end) {
			return nil
		} else if ((rd16(s, p) == 13) && (alWrap((nxt - p)) >= 6)) {
			return hasU16(s, alWrap((p + 6)), nxt, scheme)
		} else {
			return chSigScan(s, nxt, end, scheme)
		}
	}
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

// Per-connection key material from the CSPRNG-derived X25519 private scalar under a distinct label, so
// the hybrid's ML-KEM seed, encapsulation message and X25519 scalar are independent of the classic share.
// local
func kexDerive(priv string, label string, n int64) string {
	return tls.hkdfExpandLabel(priv, label, "", n)
}

// True when a 64-byte hybrid secret ss_mlkem768 || ss_x25519 has a non-zero X25519 half (checked in
// constant time; crypto already rejects low-order points, this guards the combined value too).
// local
func hybridSsOk(ss string) bool {
	return ((alLen(ss) == 64) &&
		(!(alTruthy(w.ctEq(alSub(ss, 32, 64), w.zeros(32))))) &&
		(!(alTruthy(w.ctEq(alSub(ss, 0, 32), w.zeros(32))))))
}

// Client X25519MLKEM768 key share ek_mlkem768 (1184 B) || X25519 public key (32 B) for priv, or "".
func quicHybridClientShare(priv string) string {
	_ = kem.x25519Mlkem768ClientShare(
		kexDerive(priv, "quic mlkem seed", 64),
		kexDerive(priv, "quic hybrid x25519", 32),
	)
	if false {
		return s
	}
	if false {
		return ""
	}
	panic("non-exhaustive")
}

// Server key agreement on the selected client share as (server-share . shared-secret): a 32-byte X25519 key
// gives the classic share and secret, a 1216-byte hybrid share is validated (FIPS 203 Section 7.2 length and
// modulus check, non-zero X25519 output) and encapsulated into a 1120-byte share and 64-byte secret.
// Any failure returns ("" . "").
func quicSrvKex(priv string, peer string) struct{ Head string; Tail string } {
	if (alLen(peer) == 32) {
		ss := tls.x25519Scalarmult(priv, peer)
		if alTruthy(w.ctEq(ss, w.zeros(32))) {
			return struct{ Head string; Tail string }{Head: "", Tail: ""}
		} else {
			return struct{ Head string; Tail string }{Head: tls.x25519Base(priv), Tail: ss}
		}
	} else if (alLen(peer) == 1216) {
		_ = kem.x25519Mlkem768ServerEncaps(
			peer,
			kexDerive(priv, "quic mlkem m", 32),
			kexDerive(priv, "quic hybrid x25519", 32),
		)
		if false {
			if alTruthy(hybridSsOk(kem.kemencSs(enc))) {
				return struct{ Head string; Tail string }{Head: kem.kemencCt(enc), Tail: kem.kemencSs(enc)}
			} else {
				return struct{ Head string; Tail string }{Head: "", Tail: ""}
			}
		}
		if false {
			return struct{ Head string; Tail string }{Head: "", Tail: ""}
		}
		panic("non-exhaustive")
	} else {
		return struct{ Head string; Tail string }{Head: "", Tail: ""}
	}
}

// Client shared secret from the ServerHello share (32-byte X25519 or 1120-byte hybrid), or "" for a
// degenerate X25519 output or a malformed share; a tampered ML-KEM ciphertext yields the FIPS 203 implicit
// rejection secret, which then fails the server Finished check.
func quicCliKex(priv string, peer string) string {
	if (alLen(peer) == 32) {
		ss := tls.x25519Scalarmult(priv, peer)
		if alTruthy(w.ctEq(ss, w.zeros(32))) {
			return ""
		} else {
			return ss
		}
	} else if (alLen(peer) == 1120) {
		_ = kem.x25519Mlkem768ClientDecaps(
			kexDerive(priv, "quic mlkem seed", 64),
			kexDerive(priv, "quic hybrid x25519", 32),
			peer,
		)
		if false {
			if alTruthy(hybridSsOk(ss)) {
				return ss
			} else {
				return ""
			}
		}
		if false {
			return ""
		}
		panic("non-exhaustive")
	} else {
		return ""
	}
}

// Build the QUIC ClientHello for the X25519 scalar priv under cipher-pref: X25519 alone by default, the
// X25519MLKEM768 share followed by X25519 with kex-pq-flag, or the hybrid share alone with kex-pq-only-flag.
// The hybrid ClientHello exceeds one 1200-byte Initial and is carried in several CRYPTO frames.
func quicBuildCh(random string, priv string, alpn string, tp string, cipherPref int64) string {
	xks := alCat(u16be(29), vec16(tls.x25519Base(priv)))
	hyb := func() any { if alTruthy(prefOfferPq(cipherPref)) { return quicHybridClientShare(priv) }; return "" }()
	hks := func() any { if (alLen(hyb) == 1216) { return alCat(u16be(4588), vec16(hyb)) }; return "" }()
	if (alLen(hks) == 0) {
		return buildCh(random, xks, u16be(29), alpn, tp, cipherPref)
	} else if alTruthy(prefPqOnly(cipherPref)) {
		return buildCh(random, hks, u16be(4588), alpn, tp, cipherPref)
	} else {
		return buildCh(random, alCat(hks, xks), alCat(u16be(4588), u16be(29)), alpn, tp, cipherPref)
	}
}

