// [Alien pure view (go) | 178 fns, 3 structs | 74 effectful]
// effects: spawn=3
package acr_tls

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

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
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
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
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alRecvTimeout(ms int64) any { _ = ms; return nil }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}
func alSliceHeadOpt[T any](xs []T) *T {
	if len(xs) == 0 { return nil }
	v := xs[0]
	return &v
}

// module acr_tls

// export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-ecb-block, aes128-gcm-encrypt, aes128-gcm-decrypt, aes128-gcm-slot-seal, aes128-gcm-slot-open, aes256-gcm-slot-seal, aes256-gcm-slot-open, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-connect-insecure, acr-tls-handoff, acr-tls-handoff-duplex, acr-tls-read-duplex, acr-tls-read-ahead, acr-tls-record-limit, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-write-deadline, acr-tls-write-and-close-notify, acr-tls-close, acr-tls-close-notify, acr-tls-scrub, acr-tls-close-scrub, acr-tls-session-secrets, acr-tls-dir-slots, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-tls-resumed, acr-tls-take-ticket, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

// import acr_net

// import acr_tls_crypto

// import crypto_field25519

// import crypto_scalar25519

// import acr_tls_asn1

// import acr_tls_msg

// import acr_tls_psk

// import acr_tls_pqc

// Match a host against SAN identities, falling back to CN only when SAN is absent.
func acrTlsHostnameMatch(host string, sanNames []string, commonName string, sanPresent bool) bool {
	return x509HostnameMatch(host, sanNames, commonName, sanPresent)
}

// Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
func acrTlsParsePem(pem string) []string {
	return pemParseCerts(pem)
}

// Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
// !caps: (!fs-ro !try)
func acrTlsLoadSystemCa() string {
	return pemLoadSystemCa()
}

// 32 fresh bytes straight from the OS CSPRNG (getrandom / arc4random_buf / BCryptGenRandom via the runtime PAL),
// with no userspace pool to duplicate across fork; sys-random-bytes raises instead of returning short output.
// local
// !caps: !fs-ro
func random32() string {
	r := sysRandomBytes(32)
	if (alLen(r) == 32) {
		return r
	} else {
		panic("acr_tls: OS CSPRNG returned short output")
	}
}

// Independent handshake secrets expanded with HKDF from one seed (a fresh OS CSPRNG random32 unless eseed is a
// 32-byte single-use acr_tls_vault seed): key share, hello random, and 64-byte ML-KEM seed only when hybrid is used.
// local
// !caps: !fs-ro
func tlsRandSet(eseed string, needKem bool) []any {
	seed := func() any { if (alLen(eseed) == 32) { return eseed }; return random32() }()
	return []any{
		hkdfExpandLabelImpl(seed, "alien key share", "", 32),
		hkdfExpandLabelImpl(seed, "alien hello random", "", 32),
		func() any { if alTruthy(needKem) { return hkdfExpandLabelImpl(seed, "alien mlkem seed", "", 64) }; return "" }(),
	}
}

// Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
func x25519Scalarmult(k string, u string) string {
	if ((!(alLen(k) == 32)) || (!(alLen(u) == 32))) {
		panic("X25519 requires 32-byte inputs")
	} else {
		return x25519Raw(k, u)
	}
}

// X25519 base-point multiplication (u = 9) through the birationally equivalent Ed25519 base point: the flat-limb
// fixed-base comb gives [k]B and u = (1 + y) / (1 - y) = (Z + Y) / (Z - Y), byte-identical to the ladder on u = 9.
func x25519Base(k string) string {
	if (!(alLen(k) == 32)) {
		panic("X25519 requires 32-byte inputs")
	} else {
		return x25519BaseRaw(k)
	}
}

// Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
// local
func chacha20InputsOk(key string, ctr int64, nonce string, n int64) bool {
	return ((alLen(key) == 32) &&
		(alLen(nonce) == 12) &&
		(ctr >= 0) &&
		(ctr <= 4294967295) &&
		(n <= ((4294967296 - ctr) * 64)))
}

// Produce one 64-byte ChaCha20 block (`bytes-chacha20-block` SIMD fast path); reject invalid inputs before dispatch.
func chacha20Block(key string, counter int64, nonce string) string {
	if alTruthy(chacha20InputsOk(key, counter, nonce, 64)) {
		return bytesChacha20Block(key, counter, nonce)
	} else {
		panic("Invalid ChaCha20 key, nonce or counter")
	}
}

// Encrypt/decrypt a stream without ever reusing block counter zero on overflow (`bytes-chacha20-xor` SIMD fast path).
func chacha20Encrypt(key string, counter int64, nonce string, plaintext string) string {
	if alTruthy(chacha20InputsOk(key, counter, nonce, alLen(plaintext))) {
		return bytesChacha20Xor(key, counter, nonce, plaintext)
	} else {
		panic("Invalid ChaCha20 key, nonce or counter range")
	}
}

// Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
// local
func poly1305Finish(key string, h0 int64, h1 int64, h2 int64, h3 int64, h4 int64) string {
	mask := 67108863
	h2_2 := alWrap((h2 + alShr(h1, 26)))
	h1_2 := (h1 & mask)
	h3_2 := alWrap((h3 + alShr(h2_2, 26)))
	h2_3 := (h2_2 & mask)
	h4_2 := alWrap((h4 + alShr(h3_2, 26)))
	h3_3 := (h3_2 & mask)
	h0_2 := alWrap((h0 + alWrap((alShr(h4_2, 26) * 5))))
	h4_3 := (h4_2 & mask)
	h1_3 := alWrap((h1_2 + alShr(h0_2, 26)))
	h0_3 := (h0_2 & mask)
	g0 := alWrap((h0_3 + 5))
	g1 := alWrap((h1_3 + alShr(g0, 26)))
	g2 := alWrap((h2_3 + alShr(g1, 26)))
	g3 := alWrap((h3_3 + alShr(g2, 26)))
	g4 := alWrap((alWrap((h4_3 + alShr(g3, 26))) - 67108864))
	keep := alShr(g4, 26)
	reduce := (keep ^ -1)
	h0_4 := ((h0_3 & keep) | ((g0 & mask) & reduce))
	h1_4 := ((h1_3 & keep) | ((g1 & mask) & reduce))
	h2_4 := ((h2_3 & keep) | ((g2 & mask) & reduce))
	h3_4 := ((h3_3 & keep) | ((g3 & mask) & reduce))
	h4_4 := ((h4_3 & keep) | (g4 & reduce))
	f0 := alWrap((u32((h0_4 | alWrap(alShl(h1_4, 26)))) + bytesU32At(key, 16)))
	f1 := alWrap((alWrap((u32((alShr(h1_4, 6) | alWrap(alShl(h2_4, 20)))) + bytesU32At(key, 20))) + alShr(f0, 32)))
	f2 := alWrap((alWrap((u32((alShr(h2_4, 12) | alWrap(alShl(h3_4, 14)))) + bytesU32At(key, 24))) + alShr(f1, 32)))
	f3 := alWrap((alWrap((u32((alShr(h3_4, 18) | alWrap(alShl(h4_4, 8)))) + bytesU32At(key, 28))) + alShr(f2, 32)))
	return alCat(bytesU32(f0), bytesU32(f1), bytesU32(f2), bytesU32(f3))
}

// Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
// then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
// terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
// local
func poly1305Loop(key string, msg string, i int64, n int64, segs []struct{ Head string; Tail int64 }, padded bool, r0 int64, r1 int64, r2 int64, r3 int64, r4 int64, h0 int64, h1 int64, h2 int64, h3 int64, h4 int64) string {
	remaining := alWrap((n - i))
	if (remaining > 0) {
		mask := 67108863
		full := alOr(padded, func() any { return (remaining >= 16) })
		block := func() any {
			if (remaining >= 16) {
				return msg
			} else if alTruthy(padded) {
				return alCat(alSub(msg, i, n), zeroBytes(16))
			} else {
				return alCat(alSub(msg, i, n), bytesU64(1), bytesU64(0))
			}
		}()
		off := func() any { if (remaining >= 16) { return i }; return 0 }()
		hibit := func() any { if alTruthy(full) { return 16777216 }; return 0 }()
		h0_2 := alWrap((h0 + (bytesU32At(block, off) & mask)))
		h1_2 := alWrap((h1 + (alShr(bytesU32At(block, alWrap((off + 3))), 2) & mask)))
		h2_2 := alWrap((h2 + (alShr(bytesU32At(block, alWrap((off + 6))), 4) & mask)))
		h3_2 := alWrap((h3 + (alShr(bytesU32At(block, alWrap((off + 9))), 6) & mask)))
		h4_2 := alWrap((h4 + alWrap((alShr(bytesU32At(block, alWrap((off + 12))), 8) + hibit))))
		s1 := alWrap((r1 * 5))
		s2 := alWrap((r2 * 5))
		s3 := alWrap((r3 * 5))
		s4 := alWrap((r4 * 5))
		d0 := alWrap((alWrap((alWrap((h0_2 * r0)) + alWrap((h1_2 * s4)))) + alWrap((alWrap((h2_2 * s3)) + alWrap((alWrap((h3_2 * s2)) + alWrap((h4_2 * s1))))))))
		d1 := alWrap((alWrap((alWrap((h0_2 * r1)) + alWrap((h1_2 * r0)))) + alWrap((alWrap((h2_2 * s4)) + alWrap((alWrap((h3_2 * s3)) + alWrap((h4_2 * s2))))))))
		d2 := alWrap((alWrap((alWrap((h0_2 * r2)) + alWrap((h1_2 * r1)))) + alWrap((alWrap((h2_2 * r0)) + alWrap((alWrap((h3_2 * s4)) + alWrap((h4_2 * s3))))))))
		d3 := alWrap((alWrap((alWrap((h0_2 * r3)) + alWrap((h1_2 * r2)))) + alWrap((alWrap((h2_2 * r1)) + alWrap((alWrap((h3_2 * r0)) + alWrap((h4_2 * s4))))))))
		d4 := alWrap((alWrap((alWrap((h0_2 * r4)) + alWrap((h1_2 * r3)))) + alWrap((alWrap((h2_2 * r2)) + alWrap((alWrap((h3_2 * r1)) + alWrap((h4_2 * r0))))))))
		d1_2 := alWrap((d1 + alShr(d0, 26)))
		d2_2 := alWrap((d2 + alShr(d1_2, 26)))
		d3_2 := alWrap((d3 + alShr(d2_2, 26)))
		d4_2 := alWrap((d4 + alShr(d3_2, 26)))
		a0 := alWrap(((d0 & mask) + alWrap((alShr(d4_2, 26) * 5))))
		return poly1305Loop(
			key,
			msg,
			alWrap((i + 16)),
			n,
			segs,
			padded,
			r0,
			r1,
			r2,
			r3,
			r4,
			(a0 & mask),
			alWrap(((d1_2 & mask) + alShr(a0, 26))),
			(d2_2 & mask),
			(d3_2 & mask),
			(d4_2 & mask),
		)
	} else if (segs == nil) {
		return poly1305Finish(key, h0, h1, h2, h3, h4)
	} else {
		seg := alHead(segs)
		return poly1305Loop(
			key,
			alHead(seg),
			0,
			alTail(seg),
			alTail(segs),
			padded,
			r0,
			r1,
			r2,
			r3,
			r4,
			h0,
			h1,
			h2,
			h3,
			h4,
		)
	}
}

// Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs.
// local
func poly1305Run(key string, msg string, n int64, segs []struct{ Head string; Tail int64 }, padded bool) string {
	return poly1305Loop(
		key,
		msg,
		0,
		n,
		segs,
		padded,
		(bytesU32At(key, 0) & 67108863),
		(alShr(bytesU32At(key, 3), 2) & 67108611),
		(alShr(bytesU32At(key, 6), 4) & 67092735),
		(alShr(bytesU32At(key, 9), 6) & 66076671),
		(alShr(bytesU32At(key, 12), 8) & 1048575),
		0,
		0,
		0,
		0,
		0,
	)
}

// Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
func poly1305Mac(key string, msg string) string {
	if (!(alLen(key) == 32)) {
		panic("Poly1305 requires a 32-byte key")
	} else {
		return poly1305Run(key, msg, alLen(msg), nil, nil)
	}
}

// AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag (HW AVX2 + native Poly1305).
func aeadEncrypt(key string, nonce string, aad string, plaintext string) string {
	if (!(alTruthy(chacha20InputsOk(key, 1, nonce, alLen(plaintext))))) {
		panic("ChaCha20-Poly1305 requires a 32-byte key and a 12-byte nonce")
	} else {
		return bytesChacha20Poly1305Seal(key, nonce, aad, plaintext)
	}
}

// AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on malformed input or tag mismatch.
func aeadDecrypt(key string, nonce string, aad string, ciphertextTag string) *string {
	total := alLen(ciphertextTag)
	if ((total < 16) || (!(alTruthy(chacha20InputsOk(key, 1, nonce, alWrap((total - 16))))))) {
		return nil
	} else {
		return bytesChacha20Poly1305Open(key, nonce, aad, ciphertextTag)
	}
}

// Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
// local
func aesGcmInputsOk(key string, nonce string, n int64) bool {
	return ((alLen(key) == 16) && (alLen(nonce) == 12) && (n >= 0) && (n <= 68719476704))
}

// FIPS 197 AES-128 single-block encrypt (16-byte key, 16-byte block -> 16-byte output; QUIC header protection).
func aes128EcbBlock(key string, block string) string {
	if ((!(alLen(key) == 16)) || (!(alLen(block) == 16))) {
		panic("AES-128-ECB requires 16-byte key and block")
	} else {
		return bytesAes128EcbBlock(key, block)
	}
}

// AES-128-GCM encrypt: returns ciphertext || 16-byte tag (HW AES-NI + PCLMULQDQ when available).
func aes128GcmEncrypt(key string, nonce string, aad string, plaintext string) string {
	if (!(alTruthy(aesGcmInputsOk(key, nonce, alLen(plaintext))))) {
		panic("AES-128-GCM requires a 16-byte key and a 12-byte nonce")
	} else {
		return bytesAes128GcmSeal(key, nonce, aad, plaintext)
	}
}

// AES-128-GCM decrypt: returns plaintext, or nil on malformed input or tag mismatch.
func aes128GcmDecrypt(key string, nonce string, aad string, ciphertextTag string) *string {
	total := alLen(ciphertextTag)
	if ((total < 16) || (!(alTruthy(aesGcmInputsOk(key, nonce, alWrap((total - 16))))))) {
		return nil
	} else {
		return bytesAes128GcmOpen(key, nonce, aad, ciphertextTag)
	}
}

// Pre-expanded SecretSlot AES-128-GCM seal returning `ct || tag(16)` with zero GC key copy.
func aes128GcmSlotSeal(keySlot int64, nonce string, aad string, plaintext string) string {
	return secretSlotAeadSeal(1, keySlot, nonce, aad, plaintext)
}

// Pre-expanded SecretSlot AES-128-GCM open returning plaintext or nil on auth failure.
func aes128GcmSlotOpen(keySlot int64, nonce string, aad string, ctTag string) *string {
	return secretSlotAeadOpen(1, keySlot, nonce, aad, ctTag)
}

// Pre-expanded SecretSlot AES-256-GCM seal returning `ct || tag(16)` with zero GC key copy.
func aes256GcmSlotSeal(keySlot int64, nonce string, aad string, plaintext string) string {
	return secretSlotAeadSeal(2, keySlot, nonce, aad, plaintext)
}

// Pre-expanded SecretSlot AES-256-GCM open returning plaintext or nil on auth failure.
func aes256GcmSlotOpen(keySlot int64, nonce string, aad string, ctTag string) *string {
	return secretSlotAeadOpen(2, keySlot, nonce, aad, ctTag)
}

// Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305 and
// 33-byte (suite-tagged) keys AES-256-GCM.
// local
func tlsAeadEncrypt(key string, nonce string, aad string, plaintext string) string {
	return tlsRecordSeal(key, nonce, aad, plaintext)
}

// Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
// local
func tlsAeadDecrypt(key string, nonce string, aad string, ct string) *string {
	return tlsRecordOpen(key, nonce, aad, ct)
}

// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
func hkdfExtract(salt string, ikm string) string {
	return hkdfExtractImpl(salt, ikm)
}

// Expand up to 255 SHA-256 blocks as required by RFC 5869.
func hkdfExpand(prk string, info string, length int64) string {
	return hkdfExpandImpl(prk, info, length)
}

// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
func hkdfExpandLabel(secret string, label string, context string, length int64) string {
	return hkdfExpandLabelImpl(secret, label, context, length)
}

// Derive-Secret for TLS 1.3 key schedule.
func deriveSecret(secret string, label string, messages string) string {
	return deriveSecretImpl(secret, label, messages)
}

// Compute the raw, 64-byte SHA-512 digest.
func sha512(msg string) string {
	return sha512Impl(msg)
}

// The fixed-base comb and flat-limb Straus verifier must agree, including [L]B = identity and non-zero k.
// local
func edWindowSelfCheck() bool {
	k := alCat(bytesU64(-1), bytesU64(81985529216486895), zeroBytes(15), bytesByte(15))
	lb := decimalToLe32("7237005577332262213973186563042994240857116359379907606001950938285454250989")
	idEnc := alCat(bytesByte(1), zeroBytes(31))
	one := alCat(bytesByte(1), zeroBytes(31))
	bEnc := edBaseEncode5(one)
	kbEnc := edBaseEncode5(k)
	bPt := edDecodeValid5(bEnc)
	kbPt := edDecodeValid5(kbEnc)
	return ((!(bPt == nil)) &&
		(!(kbPt == nil)) &&
		alEqual(edBaseEncode5(lb), idEnc) &&
		alTruthy(edVerifyFlat5(kbPt, bPt, k, zeroBytes(32))) &&
		alTruthy(edVerifyFlat5(bPt, kbPt, alCat(bytesByte(1), zeroBytes(31)), zeroBytes(32))))
}

// ed-point-status5 accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
// y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
// or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
// local
func edDecodeSelfCheck() bool {
	return ((!(alEq(edPointStatus5(alCat(bytesByte(3), zeroBytes(31))), alSym("invalid")))) &&
		alEq(edPointStatus5(decimalToLe32("57896044618658097711785492504343953926634992332820282019728792003956564819952")), alSym("invalid")))
}

// Compute Ed25519 public key from seed with the constant-time flat-limb base-point multiplication.
// local
func ed25519Pubkey(seed string) string {
	expanded := edExpandSecret(seed)
	a := alHead(expanded)
	return edBaseEncode5(a)
}

// Sign a message with Ed25519 (returns 64-byte signature) from a 32-byte seed.
func ed25519Sign(seed string, msg string) string {
	if (!(alLen(seed) == 32)) {
		panic("Ed25519 requires a 32-byte seed")
	} else {
		return edSignCore(seed, nil, msg)
	}
}

// Ed25519 signature with the public key derived from seed here (pub nil) or once per server configuration
// (pub given), which saves one of the two secret scalar multiplications per signature. Both use the flat-limb
// masked radix-16 comb, so no table read depends on a key bit; S = r + k*a mod L uses the
// constant-time fixed-limb crypto_scalar25519 arithmetic (no BigInt, no secret branches).
// local
func edSignCore(seed string, pub *string, msg string) string {
	expanded := edExpandSecret(seed)
	a := alHead(expanded)
	prefix := alTail(expanded)
	pub_2 := func() any { if (pub == nil) { return edBaseEncode5(a) }; return pub }()
	rHash := sha512(alCat(prefix, msg))
	rSc := edHashToScalar(rHash)
	rEnc := edBaseEncode5(rSc)
	kHash := sha512(alCat(rEnc, pub_2, msg))
	k := edHashToScalar(kHash)
	sv := edScalarMuladdCt(rSc, k, a)
	return alCat(rEnc, sv)
}

// Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
func ed25519Verify(pub string, msg string, sig string) bool {
	if ((!(alLen(pub) == 32)) || (!(alLen(sig) == 64))) {
		return nil
	} else {
		sv := alSub(sig, 32, 64)
		if (!alTruthy(edScalarLtLCt(sv))) {
			return nil
		} else {
			rBytes := alSub(sig, 0, 32)
			r := edDecodeValid5(rBytes)
			a := edDecodeValid5(pub)
			if ((r == nil) || (a == nil)) {
				return nil
			} else {
				k := edHashToScalar(sha512(alCat(rBytes, pub, msg)))
				return edVerifyFlat5(r, a, sv, k)
			}
		}
	}
}

// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
func ecdsaP256Verify(publicKey string, msg string, signature string) bool {
	return ecdsaP256VerifyImpl(publicKey, msg, signature)
}

// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
func ecdsaP256PublicKey(privateKey string) *string {
	return ecdsaP256PublicKeyImpl(privateKey)
}

// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
// outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
func ecdsaP256Sign(privateKey string, msg string) *string {
	return ecdsaP256SignImpl(privateKey, msg)
}

// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
// (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
func acrTlsParseEcKey(pem string) *struct{ Head AlSym; Tail string } {
	return pemParseEcKey(pem)
}

// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
func rsaPssSha256Verify(modulus string, exponent int64, msg string, signature string) bool {
	return rsaPssSha256VerifyImpl(modulus, exponent, msg, signature)
}

// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
func rsaPkcs1Sha256Verify(modulus string, exponent int64, msg string, signature string) bool {
	return rsaPkcs1Sha256VerifyImpl(modulus, exponent, msg, signature)
}

// Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
// !caps: !fs-ro
func acrTlsSelfSignedCert() struct{ Head string; Tail string } {
	seed := random32()
	pub := ed25519Pubkey(seed)
	version := derWrap(160, derWrap(2, bytesByte(2)))
	serial := derWrap(2, bytesByte(1))
	sigAlg := derSeq(ed25519Oid())
	cnOid := alCat(bytesByte(85), bytesByte(4), bytesByte(3))
	issuer := derSeq(derWrap(49, derSeq(alCat(derWrap(6, cnOid), derWrap(12, "alien")))))
	validity := derSeq(alCat(derWrap(23, "240101000000Z"), derWrap(23, "340101000000Z")))
	spki := derSeq(alCat(derSeq(ed25519Oid()), derBitstring(pub)))
	tbs := derSeq(alCat(version, serial, sigAlg, issuer, validity, issuer, spki))
	sig := ed25519Sign(seed, tbs)
	cert := derSeq(alCat(tbs, sigAlg, derBitstring(sig)))
	return struct{ Head string; Tail string }{Head: cert, Tail: seed}
}

// Per-connection metadata: KeyUpdate owed, negotiated suite, ALPN, peer leaf DER, read-ahead buffer/offset,
// single-owner epoch/lane, and PSK resumption state (resumed flag, resumption_master_secret, latest ticket,
// scope, and anchored wall-clock second + monotonic nanosecond base).
type TLSConnMeta struct {
	UpdateOwed bool
	Cipher int64
	Alpn string
	PeerCert string
	Rbuf string
	Roff int64
	Epoch int64
	Lane int64
	Resumed bool
	ResSecret string
	Ticket string
	TicketScope string
	TicketEpoch int64
	TicketBaseNs int64
	CKeySlot int64
	SKeySlot int64
	CSecSlot int64
	SSecSlot int64
}

func makeTlsconnmeta(updateOwed bool, cipher int64, alpn string, peerCert string, rbuf string, roff int64, epoch int64, lane int64, resumed bool, resSecret string, ticket string, ticketScope string, ticketEpoch int64, ticketBaseNs int64, cKeySlot int64, sKeySlot int64, cSecSlot int64, sSecSlot int64) TLSConnMeta {
	return TLSConnMeta{UpdateOwed: updateOwed, Cipher: cipher, Alpn: alpn, PeerCert: peerCert, Rbuf: rbuf, Roff: roff, Epoch: epoch, Lane: lane, Resumed: resumed, ResSecret: resSecret, Ticket: ticket, TicketScope: ticketScope, TicketEpoch: ticketEpoch, TicketBaseNs: ticketBaseNs, CKeySlot: cKeySlot, SKeySlot: sKeySlot, CSecSlot: cSecSlot, SSecSlot: sSecSlot}
}

// Single-owner application traffic state: acquiring the socket epoch spends the previous state. It keeps
// both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
// interface: lib/acr_http.aln, lib/acr_grpc*.aln and tests match all 11 positions to read fd.
// The handshake reads through the same 4 KiB read-ahead buffer as acr-tls-read and carries any unread ciphertext
// into the connection metadata (rbuf, roff). lib/acr_grpc_tls.aln splits a connection only through the one-shot
// acr-tls-handoff and carries acr-tls-read-ahead into its reader.
type TLSConnection struct {
	Fd int64
	Client bool
	CKey string
	CIv string
	SKey string
	SIv string
	CSeq Word64
	SSeq Word64
	CSecret string
	SSecret string
	Meta TLSConnMeta
}

func makeTlsconnection(fd int64, client bool, cKey string, cIv string, sKey string, sIv string, cSeq Word64, sSeq Word64, cSecret string, sSecret string, meta TLSConnMeta) TLSConnection {
	return TLSConnection{Fd: fd, Client: client, CKey: cKey, CIv: cIv, SKey: sKey, SIv: sIv, CSeq: cSeq, SSeq: sSeq, CSecret: cSecret, SSecret: sSecret, Meta: meta}
}

// Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
// server preference order, client trust anchors (non-empty requests a client certificate), whether a
// client certificate is mandatory, optional single permitted suite, enabled key exchange groups
// (X25519MLKEM768 then X25519 by default), and optional session ticket key/lifetime.
// The private constructor pre-encodes the Certificate (the only stored chain representation)
// and ALPN messages. Callers cannot install or mutate individual cache entries.
type TLSServerCfg struct {
	CertMsg string
	Key string
	KeyKind AlSym
	Alpn []string
	ClientRoots []X509certificate
	RequireClient bool
	CipherPref int64
	Groups []int64
	TicketKey string
	TicketLifetime int64
	CertRequestMsg string
	EeCache []struct{ Head string; Tail string }
}

func makeTlsservercfg(certMsg string, key string, keyKind AlSym, alpn []string, clientRoots []X509certificate, requireClient bool, cipherPref int64, groups []int64, ticketKey string, ticketLifetime int64, certRequestMsg string, eeCache []struct{ Head string; Tail string }) TLSServerCfg {
	return TLSServerCfg{CertMsg: certMsg, Key: key, KeyKind: keyKind, Alpn: alpn, ClientRoots: clientRoots, RequireClient: requireClient, CipherPref: cipherPref, Groups: groups, TicketKey: ticketKey, TicketLifetime: ticketLifetime, CertRequestMsg: certRequestMsg, EeCache: eeCache}
}

// Seal one bounded TLSInnerPlaintext using a non-moving SecretSlot (zero GC-heap key copy).
// local
func tlsSealSlot(cipher int64, slot int64, iv string, seq Word64, ct int64, body string) *string {
	if ((!alTruthy(tlsSeqOk(seq))) || (alLen(body) > 16384)) {
		return nil
	} else {
		inner := alCat(body, bytesByte(ct))
		aad := tlsHeader(23, alWrap((alLen(inner) + 16)))
		return alCat(aad, tlsSlotSeal(cipher, slot, tlsNonce(iv, seq), aad, inner))
	}
}

// Authenticate and decode one encrypted record using a non-moving SecretSlot (zero GC-heap key copy).
// local
func tlsDecryptRecordSlot(rec Tlsrecord, cipher int64, slot int64, iv string, seq Word64) *struct{ Head int64; Tail string } {
	if ((!(alAt(rec, 0) == 23)) || (!alTruthy(tlsSeqOk(seq)))) {
		return nil
	} else {
		inner := tlsSlotOpen(cipher, slot, tlsNonce(iv, seq), alAt(rec, 1), alAt(rec, 2))
		if ((inner == nil) || (alLen(inner) > 16624)) {
			return nil
		} else {
			return tlsStripInner(inner, alWrap((alLen(inner) - 1)))
		}
	}
}

// Seal one bounded TLSInnerPlaintext under (key, iv XOR seq), authenticating the exact outer header; nil once seq
// is exhausted or body exceeds 16 KiB. Sealing is pure: the owner of seq writes the record at most once.
// local
func tlsSeal(key string, iv string, seq Word64, ct int64, body string) *string {
	if ((!alTruthy(tlsSeqOk(seq))) || (alLen(body) > 16384)) {
		return nil
	} else {
		inner := alCat(body, bytesByte(ct))
		aad := tlsHeader(23, alWrap((alLen(inner) + 16)))
		return alCat(aad, tlsAeadEncrypt(key, tlsNonce(iv, seq), aad, inner))
	}
}

// Seal and write one handshake-epoch record.
// local
// !caps: !io
func tlsWriteEnc(fd int64, key string, iv string, seq Word64, ct int64, body string) *int64 {
	rec := tlsSeal(key, iv, seq, ct, body)
	if (rec == nil) {
		return nil
	} else {
		return acrTcpWrite(fd, rec, 10000)
	}
}

// Authenticate and decode one encrypted record, including its exact wire header.
// Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
// tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
// local
func tlsDecryptRecord(rec Tlsrecord, key string, iv string, seq Word64) *struct{ Head int64; Tail string } {
	if ((!(alAt(rec, 0) == 23)) || (!alTruthy(tlsSeqOk(seq)))) {
		return nil
	} else {
		inner := tlsAeadDecrypt(key, tlsNonce(iv, seq), alAt(rec, 1), alAt(rec, 2))
		if ((inner == nil) || (alLen(inner) > 16624)) {
			return nil
		} else {
			return tlsStripInner(inner, alWrap((alLen(inner) - 1)))
		}
	}
}

// Reassembled handshake message with trailing handshake fragment, next sequence, and buffered socket read-ahead.
type TLSBufHs = []any

// Read one handshake fragment through the 4 KiB read-ahead buffer under the current traffic keys (empty key means
// plaintext). When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
// local
// !caps: !io
func tlsReadHsFragment(fd int64, deadline int64, key string, iv string, seq Word64, allowCcs bool, rbuf string, roff int64) P {
	result := func() P {
		rr := tlsBufRecord(fd, rbuf, roff, deadline)
		if (rr == nil) {
			return nil
		} else {
			rec := alAt(rr, 0)
			nb := alAt(rr, 1)
			no := alAt(rr, 2)
			if (alTruthy(allowCcs) && alTruthy(tlsDummyCcs(rec))) {
				return tlsReadHsFragment(fd, deadline, key, iv, seq, nil, nb, no)
			} else if alEqual(key, "") {
				if (alAt(rec, 0) == 22) {
					return []any{seq, alAt(rec, 2), nb, no}
				} else {
					panic("non-exhaustive")
				}
			} else {
				dec := tlsDecryptRecord(rec, key, iv, seq)
				if ((!(dec == nil)) && (alHead(dec) == 22)) {
					return []any{tlsSeqNext(seq), alTail(dec), nb, no}
				} else {
					panic("non-exhaustive")
				}
			}
		}
	}()
	alAssert(alTruthy(tuple(word64, str, str, i64)), "ensures")
	return result
}

// Gather a known-length handshake body, copying all fragments only once at completion (no interleaved CCS).
// local
// !caps: !io
func tlsGatherHs(fd int64, deadline int64, key string, iv string, seq Word64, want int64, acc []string, rbuf string, roff int64) *TLSBufHs {
	part := tlsReadHsFragment(fd, deadline, key, iv, seq, nil, rbuf, roff)
	if (part == nil) {
		return nil
	} else {
		seq_2 := alAt(part, 0)
		body := alAt(part, 1)
		nb := alAt(part, 2)
		no := alAt(part, 3)
		n := alLen(body)
		if (n < want) {
			return tlsGatherHs(fd, deadline, key, iv, seq_2, alWrap((want - n)), alCons(body, acc), nb, no)
		} else {
			return []any{
				bytesConcat(reverse(alCons(alSub(body, 0, want), acc))),
				alSub(body, want, n),
				seq_2,
				nb,
				no,
			}
		}
	}
}

// Reassemble one expected message across record boundaries before deadline (256 KiB cap; optional leading CCS).
// local
// !caps: !io
func tlsReadHs(fd int64, deadline int64, key string, iv string, seq Word64, buf string, expectedType int64, allowCcs bool, rbuf string, roff int64) *TLSBufHs {
	n := alLen(buf)
	if ((n > 0) && (!(alTruthy(tlsHsTypeOk(alAt(buf, 0), expectedType))))) {
		return nil
	} else if (n < 4) {
		part := tlsReadHsFragment(
			fd,
			deadline,
			key,
			iv,
			seq,
			alAnd(allowCcs, func() any { return (n == 0) }),
			rbuf,
			roff,
		)
		if (part == nil) {
			return nil
		} else {
			return tlsReadHs(
				fd,
				deadline,
				key,
				iv,
				alAt(part, 0),
				alCat(buf, alAt(part, 1)),
				expectedType,
				nil,
				alAt(part, 2),
				alAt(part, 3),
			)
		}
	} else {
		end := alWrap((4 + u24BeAt(buf, 1)))
		if (end > 262144) {
			return nil
		} else if (n >= end) {
			return []any{alSub(buf, 0, end), alSub(buf, end, n), seq, rbuf, roff}
		} else {
			return tlsGatherHs(fd, deadline, key, iv, seq, alWrap((end - n)), []any{buf}, rbuf, roff)
		}
	}
}

// Send a handshake message in one or more encrypted TLS records, returning the next sequence.
// local
// !caps: !io
func tlsWriteHs(fd int64, key string, iv string, seq Word64, msg string, off int64) *Word64 {
	if (off == alLen(msg)) {
		return seq
	} else {
		end := tlsChunkEnd(msg, off)
		if (tlsWriteEnc(fd, key, iv, seq, 22, alSub(msg, off, end)) == nil) {
			return nil
		} else {
			return tlsWriteHs(fd, key, iv, tlsSeqNext(seq), msg, end)
		}
	}
}

// Seal a handshake suffix into 16 KiB records, newest first, advancing the sequence once per record.
// Start before transcript end so nil means sealing failed, never an empty flight.
// local
func tlsSealHsChunks(key string, iv string, seq Word64, tr string, off int64, acc []string) []string {
	end := tlsChunkEnd(tr, off)
	rec := tlsSeal(key, iv, seq, 22, alSub(tr, off, end))
	if (rec == nil) {
		return nil
	} else if (end == alLen(tr)) {
		return alCons(rec, acc)
	} else {
		return tlsSealHsChunks(key, iv, tlsSeqNext(seq), tr, end, alCons(rec, acc))
	}
}

// RFC 8446 §5.1 allows consecutive handshake messages under the same key to share a record.
// Seal only the suffix after ServerHello, ending at Finished (the key change remains on a record boundary).
// Nil means an empty flight or failed sealing; callers must abort rather than writing a partial flight.
// local
func tlsSealServerFlight(hk map[AlSym]string, tr string, start int64) *string {
	if (start >= alLen(tr)) {
		return nil
	} else {
		rev := tlsSealHsChunks(hk[alSym("s-key")], hk[alSym("s-iv")], tlsSeqZero(), tr, start, nil)
		if (rev == nil) {
			return nil
		} else if (alTail(rev) == nil) {
			return alHead(rev)
		} else {
			return bytesConcat(reverse(rev))
		}
	}
}

// Send preframed handshake bytes within the remaining deadline (10 s if none is set).
// A short write must abort; resending an already transmitted prefix corrupts the stream.
// local
// !caps: !io
func tlsWriteServerFlight(fd int64, deadline int64, wire string) bool {
	left := tlsMsLeft(deadline)
	return ((!(left == 0)) &&
		alEqual(acrTcpWriteOpt(fd, wire, func() any { if (left < 0) { return 10000 }; return left }()), alLen(wire)))
}

// Build a checked ServerHello or HelloRetryRequest record with the optional compatibility CCS.
// local
func tlsFrameServerPlain(hello string, sendCcs bool) *string {
	sh := tlsPlainRecord(22, hello)
	if (sh == nil) {
		return nil
	} else if alTruthy(sendCcs) {
		return alCat(sh, tlsHeader(20, 1), bytesByte(1))
	} else {
		return sh
	}
}

// Send a checked ServerHello or HelloRetryRequest with the optional compatibility CCS in one write.
// local
// !caps: !io
func tlsWriteServerPlain(fd int64, deadline int64, hello string, sendCcs bool) bool {
	wire := tlsFrameServerPlain(hello, sendCcs)
	return ((!(wire == nil)) && alTruthy(tlsWriteServerFlight(fd, deadline, wire)))
}

// Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
// local
func tlsSharedSecret(priv string, peer string) *string {
	shared := x25519Scalarmult(priv, peer)
	if alTruthy(bytesCtEq(shared, zeroKey())) {
		return nil
	} else {
		return shared
	}
}

// Check coalescing across a record boundary: exclude the prefix and use consecutive nonces.
// local
func tlsServerFlightSelfCheck() bool {
	key := zeroKey()
	iv := zeroBytes(12)
	hk := map[any]any{alSym("s-key"): key, alSym("s-iv"): iv}
	first := zeroBytes(16384)
	tr := alCat("prefix", first, "end")
	wire := tlsSealServerFlight(hk, tr, 6)
	split := 16406
	seq := tlsSeqZero()
	return ((tlsPlainRecord(22, "") == nil) &&
		(tlsPlainRecord(22, alCat(first, "x")) == nil) &&
		alEqual(tlsPlainRecord(22, first), alCat(tlsHeader(22, 16384), first)) &&
		(tlsSealServerFlight(hk, tr, alLen(tr)) == nil) &&
		(!(wire == nil)) &&
		(alLen(wire) == alWrap((split + 25))) &&
		alEqual(tlsDecryptRecord([]any{23, alSub(wire, 0, 5), alSub(wire, 5, split)}, key, iv, seq), alCons(22, first)) &&
		alEqual(tlsDecryptRecord(
			[]any{
				23,
				alSub(wire, split, alWrap((split + 5))),
				alSub(wire, alWrap((split + 5)), alLen(wire)),
			},
			key,
			iv,
			tlsSeqNext(seq),
		), alCons(22, "end")))
}

// Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
// Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
// post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
// X.509 extension DER, identity matching and the certificate validity window.
func acrTlsSelfCheck() bool {
	last := makeWord64(4294967295, 4294967294)
	spent := tlsSeqNext(last)
	carry := tlsSeqNext(makeWord64(0, 4294967295))
	pad := alCat(bytesByte(0), "abc", bytesByte(23), zeroBytes(5))
	inner := tlsStripInner(pad, alWrap((alLen(pad) - 1)))
	full := tlsStripInner(alCat(zeroBytes(16384), bytesByte(23), zeroBytes(239)), 16623)
	priv := alCat("abcd", zeroBytes(28))
	return (alTruthy(tlsRecordHeaderOk(tlsHeader(22, 16384))) &&
		(!(alTruthy(tlsRecordHeaderOk(tlsHeader(22, 16385))))) &&
		alTruthy(tlsRecordHeaderOk(tlsHeader(23, 16640))) &&
		(!(alTruthy(tlsRecordHeaderOk(tlsHeader(23, 16641))))) &&
		(!(alTruthy(tlsRecordHeaderOk(tlsHeader(23, 16))))) &&
		alTruthy(tlsSeqOk(last)) &&
		(!alTruthy(tlsSeqOk(spent))) &&
		alEqual(word64Be(carry), alCat(bytesU32Be(1), bytesU32Be(0))) &&
		(!(inner == nil)) &&
		(alHead(inner) == 23) &&
		alEqual(alTail(inner), alCat(bytesByte(0), "abc")) &&
		(tlsStripInner(zeroBytes(16), 15) == nil) &&
		(tlsStripInner(bytesByte(20), 0) == nil) &&
		(!(full == nil)) &&
		(alHead(full) == 23) &&
		(alLen(alTail(full)) == 16384) &&
		(tlsStripInner(alCat(zeroBytes(16385), bytesByte(23)), 16385) == nil) &&
		(tlsSharedSecret(priv, zeroKey()) == nil) &&
		(tlsSharedSecret(priv, alCat(bytesByte(1), zeroBytes(31))) == nil) &&
		alEqual(tlsHrrRandom(), sha256("HelloRetryRequest")) &&
		alTruthy(edWindowSelfCheck()) &&
		alTruthy(edDecodeSelfCheck()) &&
		alTruthy(tlsPostHsSelfCheck()) &&
		alTruthy(httpsSelfCheck()) &&
		alTruthy(tlsCertMsgSelfCheck()) &&
		alTruthy(tlsAesAlpnSelfCheck()) &&
		alTruthy(x509SelfCheck()) &&
		alTruthy(tlsKexSelfCheck()) &&
		alEqual(sha256Empty(), sha256("")) &&
		alEqual(tlsGroupsSha256([]any{29}), sha256("(29)")) &&
		alEqual(tlsGroupsSha256([]any{4588, 29}), sha256("(4588 29)")) &&
		alTruthy(tlsLimitSelfCheck()) &&
		alTruthy(tlsServerFlightSelfCheck()) &&
		alTruthy(tlsPqcSelfCheck()))
}

// NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
// local
func tlsAesAlpnSelfCheck() bool {
	k := zeroBytes(16)
	iv := zeroBytes(12)
	tc1 := aes128GcmEncrypt(k, iv, "", "")
	tc2 := aes128GcmEncrypt(k, iv, "", zeroBytes(16))
	bad := alCat(alSub(tc2, 0, 31), bytesByte((alAt(tc2, 31) ^ 1)))
	wire := tlsAlpnWire([]any{"h2", "http/1.1"}, nil)
	return (alEqual(tc1, beWords(1491270862, 4202573921, 914300247, 2766619994)) &&
		alEqual(tc2, alCat(beWords(59300558, 1622582162, 4079534777, 1907555960), beWords(2876131284, 753669053, 4114245554, 307740127))) &&
		alEqual(aes128GcmDecrypt(k, iv, "", tc2), zeroBytes(16)) &&
		(aes128GcmDecrypt(k, iv, "", bad) == nil) &&
		(aes128GcmDecrypt(k, iv, "x", tc2) == nil) &&
		alTruthy(tlsAlpnCsvOk("", 0)) &&
		alTruthy(tlsAlpnCsvOk("h2,http/1.1", 0)) &&
		(!(alTruthy(tlsAlpnCsvOk(",h2", 0)))) &&
		(!(alTruthy(tlsAlpnCsvOk("h2,", 0)))) &&
		(!(alTruthy(tlsAlpnCsvOk("a,,b", 0)))) &&
		alEqual(tlsAlpnCsv("h2,http/1.1", 0, nil), []any{"h2", "http/1.1"}) &&
		alEqual(tlsAlpnParse(alCat(bytesU16Be(alLen(wire)), wire)), []any{"h2", "http/1.1"}) &&
		(tlsAlpnParse(alCat(bytesU16Be(3), bytesByte(0), "h2")) == nil) &&
		(tlsAlpnParse(alCat(bytesU16Be(3), bytesByte(3), "h2")) == nil) &&
		(tlsAlpnParse(bytesU16Be(0)) == nil) &&
		alEqual(tlsAlpnSelect([]any{"h2", "http/1.1"}, []any{"http/1.1", "h2"}), "h2") &&
		alEqual(tlsAlpnSelect([]any{"h2"}, []any{"http/1.1"}), "") &&
		alTruthy(tlsNegotiationSelfCheck()))
}

// Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519, ECDSA-P256-SHA256
// or hedged ML-DSA (32-byte seed, fresh rnd, empty context); nil when the signing key is unusable.
// local
func tlsBuildCv(key string, kind AlSym, th string, client bool, rnd string) *string {
	ctx := tlsCvContext(th, client)
	sig := func() any {
		if alEq(kind, alSym("p256")) {
			return ecdsaP256Sign(key, ctx)
		} else if (tlsMldsaLevel(kind) > 0) {
			return tlsMldsaSign(kind, key, ctx, rnd)
		} else if (alLen(key) == 32) {
			return ed25519Sign(key, ctx)
		} else if (alLen(key) == 64) {
			return edSignCore(alSub(key, 0, 32), alSub(key, 32, 64), ctx)
		} else {
			return nil
		}
	}()
	if (sig == nil) {
		return nil
	} else {
		body := alCat(bytesU16Be(tlsKeyScheme(kind)), bytesU16Be(alLen(sig)), sig)
		return alCat(bytesByte(15), bytesU24Be(alLen(body)), body)
	}
}

// Precomputed SHA-256 of "" (avoiding redundant empty-field hashes in tls-client-ticket-scope).
// local
func sha256Empty() string {
	return alCat(beWords(3820012610, 2566659092, 2600203464, 2574235940), beWords(665731556, 1687917388, 2761267483, 2018687061))
}

// Hash s with SHA-256, returning the precomputed digest directly when s is empty.
// local
func sha256Opt(s string) string {
	if (alLen(s) == 0) {
		return sha256Empty()
	} else {
		return sha256(s)
	}
}

// Precomputed SHA-256 for common group lists, empty Certificate, and http/1.1 ALPN wire bytes.
// local
func tlsGroupsSha256(gs []int64) string {
	if ((!(gs == nil)) && (alHead(gs) == 29) && (alTail(gs) == nil)) {
		return alCat(beWords(2820446952, 3338239987, 3334830544, 3058523977), beWords(3266737940, 30045977, 3633815009, 607328057))
	} else if ((!(gs == nil)) &&
		(alHead(gs) == 4588) &&
		(!(alTail(gs) == nil)) &&
		(alHead(alTail(gs)) == 29) &&
		(alTail(alTail(gs)) == nil)) {
		return alCat(beWords(446172575, 3322722340, 3649674263, 1771018011), beWords(3706215358, 4264442888, 3269774010, 330700410))
	} else {
		return sha256(formatSexp(gs))
	}
}

// Bind cached tickets to the endpoint, reference identity, groups, and credentials.
// local
func tlsClientTicketScope(host string, port int64, cfg Tlsclientcfg) string {
	sni := tlsclientcfgSni(cfg)
	hHost := sha256Opt(host)
	alpn := tlsclientcfgAlpn(cfg)
	hAlpn := func() any {
		if (alpn == nil) {
			return sha256Empty()
		} else if (alEqual(alHead(alpn), "http/1.1") && (alTail(alpn) == nil)) {
			return alCat(beWords(495643369, 3992681254, 3858476197, 406955127), beWords(2039264337, 2467217574, 1943359659, 21589699))
		} else {
			return sha256(tlsAlpnWire(alpn, nil))
		}
	}()
	hCert := func() any { if (tlsclientcfgCertChain(cfg) == nil) { return alCat(beWords(3760840687, 254815751, 1291246213, 710397459), beWords(2317027767, 4183239369, 393377298, 816458675)) }; return sha256(tlsBuildCert(tlsclientcfgCertChain(cfg))) }()
	hInsec := func() any { if alTruthy(tlsclientcfgInsecure(cfg)) { return alCat(beWords(1803989619, 4281662689, 2641068110, 4284104535), beWords(1202562282, 2720996681, 3223212765, 3079101259)) }; return alCat(beWords(1609362278, 4291325752, 3646060652, 1835625593), beWords(3269182009, 3712913844, 1730795322, 670783465)) }()
	return sha256(alCat("alien-tls13-client-scope-v1", hHost, sha256(alStr(port)), func() any { if alEqual(sni, host) { return hHost }; return sha256Opt(sni) }(), sha256Opt(tlsclientcfgPin(cfg)), sha256Opt(tlsclientcfgCaPem(cfg)), sha256Opt(tlsclientcfgKey(cfg)), hAlpn, hCert, hInsec, tlsGroupsSha256(tlsclientcfgGroups(cfg))))
}

// Advance an anchored wall-clock second base by whole elapsed monotonic seconds without phase-rollover skew:
// floor(W0) + floor(t1 - t0) <= floor(W0 + (t1 - t0)) = floor(W1) always holds for monotonic wall clocks.
// local
func tlsAnchoredNowSec(baseSec int64, baseNs int64, nowNs int64) int64 {
	if (baseSec <= 0) {
		return 0
	} else {
		dt := alWrap((nowNs - baseNs))
		return alWrap((baseSec + func() any { if (dt < 0) { return 0 }; return alWrap(alDiv(dt, 1000000000)) }()))
	}
}

// Install the wall-clock anchor once, leaving application reads in the !io capability.
// local
func tlsClientInstallTicketContext(c TLSConnection, scope string, baseSec int64, baseNs int64) TLSConnection {
	m1 := tlsconnmetaWithTicketScope(tlsconnectionMeta(c), scope)
	m2 := tlsconnmetaWithTicketEpoch(m1, baseSec)
	return tlsconnectionWithMeta(c, tlsconnmetaWithTicketBaseNs(m2, baseNs))
}

// One key share per configured group, reusing X25519 scalar priv inside X25519MLKEM768; nil if a share fails.
// local
func tlsClientShares(groups []int64, priv string, kseed string, acc []struct{ Head int64; Tail string }) *[]struct{ Head int64; Tail string } {
	if (groups == nil) {
		return reverse(acc)
	} else {
		share := func() any { if (alHead(groups) == tlsGroupHybrid()) { return tlsKemClientShare(kseed, priv) }; return x25519Base(priv) }()
		if (share == nil) {
			return nil
		} else {
			return tlsClientShares(alTail(groups), priv, kseed, alCons(alCons(alHead(groups), share), acc))
		}
	}
}

// Client handshake shared secret for the group ServerHello selected, or nil (all-zero X25519 / bad ct).
// local
func tlsClientShared(group int64, priv string, kseed string, share string) *string {
	if (group == tlsGroupHybrid()) {
		return tlsKemClientDecaps(kseed, priv, share)
	} else {
		return tlsSharedSecret(priv, share)
	}
}

// Connect with optional RFC 8446 session ticket and configured key-exchange groups (X25519MLKEM768 / X25519).
// Fails closed before connecting unless tls-client-trust-ok holds.
// local
// !caps: (!io !fs-ro)
func tlsConnectPskImpl(host string, port int64, cfg Tlsclientcfg, timeoutMs int64, tkt *Tlsclientticket, scope string, baseSec int64, baseNs int64, eseed string) *TLSConnection {
	if (!alTruthy(tlsClientTrustOk(cfg))) {
		return nil
	} else {
		deadline := tlsDeadline(timeoutMs)
		fd := acrTcpConnect(host, port, timeoutMs)
		if (fd == nil) {
			return nil
		} else {
			groups := tlsclientcfgGroups(cfg)
			rnd := tlsRandSet(eseed, i64Member(tlsGroupHybrid(), groups))
			priv := alAt(rnd, 0)
			kseed := alAt(rnd, 2)
			shares := tlsClientShares(groups, priv, kseed, nil)
			ch0 := func() any {
				if (shares == nil) {
					return ""
				} else {
					return tlsBuildClientHello(
						alAt(rnd, 1),
						shares,
						tlsclientcfgSni(cfg),
						tlsclientcfgCiphers(cfg),
						tlsclientcfgAlpn(cfg),
					)
				}
			}()
			now := tlsAnchoredNowSec(baseSec, baseNs, sysTimeNs())
			ch := func() any {
				if ((!(shares == nil)) &&
					(!(tkt == nil)) &&
					(now > 0) &&
					alTruthy(tlsPskClientFreshP(tkt, now)) &&
					alTruthy(i64Member(tlsclientticketCipher(tkt), tlsclientcfgCiphers(cfg)))) {
					return tlsPskAppendChExt(ch0, tkt, now, "")
				} else {
					return ch0
				}
			}()
			useTkt := (alLen(ch) > alLen(ch0))
			wr := func() any { if (shares == nil) { return nil }; return tlsWriteRecord(fd, 22, ch) }()
			rec := func() any { if (wr == nil) { return nil }; return tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 2, nil, "", 0) }()
			if ((rec == nil) || (!(alEqual(alAt(rec, 1), "")))) {
				return tlsAbort(fd)
			} else {
				sh := alAt(rec, 0)
				parsed := tlsParseServerHelloPsk(sh, tlsclientcfgCiphers(cfg), groups, useTkt)
				shared := func() any { if (parsed == nil) { return nil }; return tlsClientShared(alAt(parsed, 1), priv, kseed, alAt(parsed, 2)) }()
				if ((parsed == nil) || (shared == nil)) {
					return tlsAbort(fd)
				} else {
					cipher := alAt(parsed, 0)
					resumed := alAnd(alAt(parsed, 3), func() any { return (!(tkt == nil)) })
					tktCipher := func() any { if (tkt == nil) { return 0 }; return tlsclientticketCipher(tkt) }()
					tktPsk := func() any { if (tkt == nil) { return "" }; return tlsclientticketPsk(tkt) }()
					tktPeer := func() any { if (tkt == nil) { return "" }; return tlsclientticketPeerCert(tkt) }()
					tktAlpn := func() any { if (tkt == nil) { return "" }; return tlsclientticketAlpn(tkt) }()
					if (alTruthy(resumed) && (!(cipher == tktCipher))) {
						return tlsAbort(fd)
					} else {
						tr := alCat(ch, sh)
						psk := func() any { if alTruthy(resumed) { return tktPsk }; return "" }()
						hk := tlsPskDeriveHsSecrets(psk, shared, tlsTh(cipher, tr), cipher)
						peer0 := func() any { if alTruthy(resumed) { return tktPeer }; return "" }()
						conn := tlsClientProcessHs(
							fd,
							hk,
							tr,
							cfg,
							deadline,
							cipher,
							resumed,
							peer0,
							tktAlpn,
							alAt(rec, 3),
							alAt(rec, 4),
						)
						if (conn == nil) {
							return nil
						} else {
							return tlsClientInstallTicketContext(conn, scope, baseSec, baseNs)
						}
					}
				}
			}
		}
	}
}

// Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
// local
// !caps: (!io !fs-ro)
func tlsConnectImpl(host string, port int64, cfg Tlsclientcfg, timeoutMs int64) *TLSConnection {
	return tlsConnectPskImpl(host, port, cfg, timeoutMs, nil, "", 0, 0, "")
}

// Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
// Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
// !caps: (!io !fs-ro)
func acrTlsConnectPinned(host string, port int64, expectedPub string, timeoutMs int64) *TLSConnection {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return tlsConnectImpl(host, port, tlsClientCfg(host, expectedPub, "", nil), timeoutMs)
	}
}

// Establish TLS 1.3 authenticated by the system CA bundle (acr-tls-load-system-ca paths) with RFC 6125 host
// identity checks against host (a DNS name or IP literal); fails closed when no system trust store is usable.
// !caps: (!io !fs-ro)
func acrTlsConnect(host string, port int64, timeoutMs int64) *TLSConnection {
	if (!alTruthy(httpsWireAtomP(host))) {
		return nil
	} else {
		return tlsConnectImpl(host, port, tlsClientCfg(host, "", tlsSystemCaPem(), true), timeoutMs)
	}
}

// Explicitly UNAUTHENTICATED TLS 1.3: verifies CertificateVerify + Finished against whatever key the server
// presents but trusts no CA or pin, so an active attacker can impersonate the server. For tests and lab use only.
// !caps: (!io !fs-ro)
func acrTlsConnectInsecure(host string, port int64, timeoutMs int64) *TLSConnection {
	return tlsConnectImpl(
		host,
		port,
		tlsclientcfgWithInsecure(tlsClientCfg(host, "", "", nil), true),
		timeoutMs,
	)
}

// Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
// Always fails closed when the CA bundle is empty or contains no usable trust anchors.
// !caps: (!io !fs-ro)
func acrTlsConnectCa(host string, port int64, sni string, caPemOrPath string) *TLSConnection {
	if (!alTruthy(httpsWireAtomP(sni))) {
		return nil
	} else {
		pem := x509LoadCaArgument(caPemOrPath)
		return tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), 15000)
	}
}

// Connect with an options map (all values strings): 'ca-pem (PEM or path; the server chain must then reach it
// and match the RFC 6125 identity sni, or host when sni is ""), 'pin (32-byte Ed25519 key), 'alpn
// ("h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20"), 'groups ("x25519mlkem768,x25519"
// default, sending both shares; "x25519" or "x25519mlkem768" alone), 'timeout-ms, the client identity options of tls-client-identity, and
// 'insecure-skip-verify ("true" explicitly accepts an unauthenticated server when no 'ca-pem or 'pin is set), and
// 'ephemeral-seed (32 bytes, single use: the key-share / hello-random / ML-KEM seed, see acr-tls-connect-vault).
// Without 'ca-pem, 'pin or that opt-in, and for any invalid option, it returns nil before connecting.
// !caps: (!io !fs-ro)
func acrTlsConnectOpts(host string, port int64, sni string, opts map[AlSym]string) *TLSConnection {
	caArg := alMapGetOr(opts, alSym("ca-pem"), "")
	pin := alMapGetOr(opts, alSym("pin"), "")
	alpnS := alMapGetOr(opts, alSym("alpn"), "")
	suites := tlsClientSuites(alMapGetOr(opts, alSym("cipher-pref"), ""))
	groups := tlsGroupsOpt(alMapGetOr(opts, alSym("groups"), ""), tlsClientGroupsDefault())
	timeout := tlsOptMs(opts, alSym("timeout-ms"), 15000)
	verifyOpt := alMapGetOr(opts, alSym("insecure-skip-verify"), "false")
	insecure := alEqual(verifyOpt, "true")
	ident := tlsClientIdentity(opts)
	idName := func() any {
		if (!(alEqual(sni, ""))) {
			return sni
		} else if alTruthy(httpsWireAtomP(host)) {
			return host
		} else {
			return ""
		}
	}()
	if ((suites == nil) ||
		(groups == nil) ||
		(ident == nil) ||
		(timeout < 0) ||
		(!(alTruthy(tlsAlpnCsvOk(alpnS, 0)))) ||
		(!(alEqual(pin, "") || (alLen(pin) == 32))) ||
		(!(alTruthy(member(alLen(alMapGetOr(opts, alSym("ephemeral-seed"), "")), []any{0, 32})))) ||
		(!(alTruthy(insecure) || alEqual(verifyOpt, "false"))) ||
		(alEqual(caArg, "") && alEqual(pin, "") && (!alTruthy(insecure))) ||
		((!(alEqual(caArg, ""))) && (!alTruthy(httpsWireAtomP(idName))))) {
		return nil
	} else {
		pem := func() any { if alEqual(caArg, "") { return "" }; return x509LoadCaArgument(caArg) }()
		hasId := (!(alEq(alHead(alHead(ident)), alSym("none"))))
		tktRaw := alMapGetOr(opts, alSym("session-ticket"), "")
		cfg := makeTlsclientcfg(
			idName,
			pin,
			pem,
			(!(alEqual(caArg, ""))),
			suites,
			tlsAlpnCsv(alpnS, 0, nil),
			func() any { if alTruthy(hasId) { return alTail(ident) }; return nil }(),
			func() any { if alTruthy(hasId) { return alTail(alHead(ident)) }; return "" }(),
			func() any { if alTruthy(hasId) { return alHead(alHead(ident)) }; return alSym("none") }(),
			groups,
			insecure,
		)
		scope := tlsClientTicketScope(host, port, cfg)
		now := x509NowSeconds()
		baseNs := sysTimeNs()
		baseSec := func() any { if (now > 0) { return now }; return 0 }()
		tkt := func() any { if ((baseSec > 0) && (alLen(tktRaw) > 32) && alTruthy(bytesCtEq(alSub(tktRaw, 0, 32), scope))) { return tlsPskDecodeClientTicket(alSub(tktRaw, 32, alLen(tktRaw)), baseSec) }; return nil }()
		return tlsConnectPskImpl(
			host,
			port,
			cfg,
			timeout,
			tkt,
			scope,
			baseSec,
			baseNs,
			alMapGetOr(opts, alSym("ephemeral-seed"), ""),
		)
	}
}

// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
func acrTlsCertPubkey(certDer string) *string {
	return x509CertPubkey(certDer)
}

// Verify one certificate signature with the issuer public key.
// local
func x509VerifySignature(cert X509certificate, issuer X509certificate) bool {
	key := x509certificatePublicKey(issuer)
	kind := x509certificateSigAlg(cert)
	msg := x509certificateTbs(cert)
	sig := x509certificateSignature(cert)
	if (alEq(kind, alSym("ed25519")) && alEq(x509publickeyKind(key), alSym("ed25519"))) {
		return ed25519Verify(x509publickeyKey(key), msg, sig)
	} else if (alEq(kind, alSym("ecdsa-sha256")) && alEq(x509publickeyKind(key), alSym("p256"))) {
		return ecdsaP256Verify(x509publickeyKey(key), msg, sig)
	} else if (alEq(kind, alSym("rsa-sha256")) && alEq(x509publickeyKind(key), alSym("rsa"))) {
		return rsaPkcs1Sha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig)
	} else if (alEq(kind, alSym("rsa-pss-sha256")) && alEq(x509publickeyKind(key), alSym("rsa"))) {
		return rsaPssSha256Verify(x509publickeyKey(key), x509publickeyExponent(key), msg, sig)
	} else if ((tlsMldsaLevel(kind) > 0) && alEq(x509publickeyKind(key), kind)) {
		return tlsMldsaVerify(kind, x509publickeyKey(key), msg, sig)
	} else {
		return nil
	}
}

// Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
// enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
// local
func x509TryRoots(cert X509certificate, roots []X509certificate, now int64, caBelow int64, clientAuth bool, budget int64) X509pathres {
	if (roots == nil) {
		return makeX509pathres(nil, budget)
	} else if (budget <= 0) {
		return makeX509pathres(nil, 0)
	} else if ((!(alTruthy(x509EkuPermits(alHead(roots), clientAuth)))) ||
		(!(alTruthy(x509IssuerEligible(cert, alHead(roots), now, caBelow))))) {
		return x509TryRoots(cert, alTail(roots), now, caBelow, clientAuth, budget)
	} else if alTruthy(x509VerifySignature(cert, alHead(roots))) {
		return makeX509pathres(true, alWrap((budget - 1)))
	} else {
		return x509TryRoots(cert, alTail(roots), now, caBelow, clientAuth, alWrap((budget - 1)))
	}
}

// Try every matching intermediate candidate in cands and continue path building toward roots; each
// intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
// from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
// is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
// rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
// or renewed intermediate sharing a subject and key with a rejected one is still tried.
// local
func x509TryIntermediates(cert X509certificate, cands []X509certificate, allInter []X509certificate, roots []X509certificate, now int64, caBelow int64, depth int64, clientAuth bool, budget int64) X509pathres {
	if (cands == nil) {
		return makeX509pathres(nil, budget)
	} else if (budget <= 0) {
		return makeX509pathres(nil, 0)
	} else {
		cand := alHead(cands)
		if ((!(alTruthy(x509EkuPermits(cand, clientAuth)))) ||
			(!(alTruthy(x509IssuerEligible(cert, cand, now, caBelow))))) {
			return x509TryIntermediates(
				cert,
				alTail(cands),
				allInter,
				roots,
				now,
				caBelow,
				depth,
				clientAuth,
				budget,
			)
		} else if (!(alTruthy(x509VerifySignature(cert, cand)))) {
			return x509TryIntermediates(
				cert,
				alTail(cands),
				allInter,
				roots,
				now,
				caBelow,
				depth,
				clientAuth,
				alWrap((budget - 1)),
			)
		} else {
			deeper := x509ValidatePathLoop(
				cand,
				x509Without(allInter, cand, nil),
				roots,
				now,
				alWrap((caBelow + 1)),
				alWrap((depth + 1)),
				clientAuth,
				alWrap((budget - 1)),
			)
			if alTruthy(x509pathresOk(deeper)) {
				return deeper
			} else {
				return x509TryIntermediates(
					cert,
					alTail(cands),
					allInter,
					roots,
					now,
					caBelow,
					depth,
					clientAuth,
					x509pathresBudget(deeper),
				)
			}
		}
	}
}

// Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
// constraints, bounded by the depth limit and the shared signature-verification budget.
// local
func x509ValidatePathLoop(cert X509certificate, intermediates []X509certificate, roots []X509certificate, now int64, caBelow int64, depth int64, clientAuth bool, budget int64) X509pathres {
	if ((depth > 16) || (budget <= 0)) {
		return makeX509pathres(nil, func() any { if (budget <= 0) { return 0 }; return budget }())
	} else {
		r := x509TryRoots(cert, roots, now, caBelow, clientAuth, budget)
		if alTruthy(x509pathresOk(r)) {
			return r
		} else {
			return x509TryIntermediates(
				cert,
				intermediates,
				intermediates,
				roots,
				now,
				caBelow,
				depth,
				clientAuth,
				x509pathresBudget(r),
			)
		}
	}
}

// Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
// spending at most x509-max-sig-checks signature verifications on the whole search.
// local
func x509ValidateChain(chain []X509certificate, roots []X509certificate, hostname string, now int64) bool {
	return ((!(chain == nil)) &&
		(!(roots == nil)) &&
		(now >= 0) &&
		(alLen(chain) <= tlsMaxPeerChain()) &&
		alTruthy(func() any {
			leaf := alHead(chain)
			return alAnd(
				x509TimeValid(leaf, now),
				func() any {
					return alAnd(
						x509LeafUsageOk(leaf, nil),
						func() any {
							return alAnd(
								x509certificateSanPresent(leaf),
								func() any {
									return alAnd(
										x509EndpointMatch(
											hostname,
											x509certificateSanDnsNames(leaf),
											x509certificateSanIpNames(leaf),
											"",
											true,
										),
										func() any {
											return x509pathresOk(x509ValidatePathLoop(leaf, alTail(chain), roots, now, 0, 0, nil, x509MaxSigChecks()))
										},
									)
								},
							)
						},
					)
				},
			)
		}()))
}

// Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
// and a path to one client trust anchor whose intermediates also permit clientAuth.
// local
func x509ValidateClientChain(chain []X509certificate, roots []X509certificate, now int64) bool {
	return ((!(chain == nil)) &&
		(!(roots == nil)) &&
		(now >= 0) &&
		(alLen(chain) <= tlsMaxPeerChain()) &&
		alTruthy(func() any {
			leaf := alHead(chain)
			return alAnd(
				x509TimeValid(leaf, now),
				func() any {
					return alAnd(
						x509LeafUsageOk(leaf, true),
						func() any {
							return x509pathresOk(x509ValidatePathLoop(leaf, alTail(chain), roots, now, 0, 0, true, x509MaxSigChecks()))
						},
					)
				},
			)
		}()))
}

// Parse and verify a supported TLS 1.3 CertificateVerify signature over the cipher's transcript hash, using
// the client context when client is true (mTLS) and the server context otherwise. An ML-DSA scheme must match
// the certificate's parameter set exactly.
// local
func tlsVerifyCv(msg string, certPub X509publickey, transcript string, client bool, cipher int64) bool {
	if (alLen(msg) < 8) {
		return nil
	} else {
		scheme := u16BeAt(msg, 4)
		sigLen := u16BeAt(msg, 6)
		if (!(alLen(msg) == alWrap((8 + sigLen)))) {
			return nil
		} else {
			sig := alSub(msg, 8, alWrap((8 + sigLen)))
			ctx := tlsCvContext(tlsTh(cipher, transcript), client)
			mk := tlsMldsaSchemeKind(scheme)
			if (!(alEq(mk, alSym("none")))) {
				return (alEq(x509publickeyKind(certPub), mk) &&
					alTruthy(tlsMldsaVerify(mk, x509publickeyKey(certPub), ctx, sig)))
			} else if ((scheme == 2055) && alEq(x509publickeyKind(certPub), alSym("ed25519")) && (sigLen == 64)) {
				return ed25519Verify(x509publickeyKey(certPub), ctx, sig)
			} else if ((scheme == 1027) && alEq(x509publickeyKind(certPub), alSym("p256"))) {
				return ecdsaP256Verify(x509publickeyKey(certPub), ctx, sig)
			} else if ((scheme == 2052) && alEq(x509publickeyKind(certPub), alSym("rsa"))) {
				return rsaPssSha256Verify(x509publickeyKey(certPub), x509publickeyExponent(certPub), ctx, sig)
			} else {
				return nil
			}
		}
	}
}

// Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
// in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
// Each complete message is hashed once, regardless of where records split or coalesce it.
// Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
// alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
// and peer the server leaf DER.
// local
// !caps: (!io !fs-ro)
func tlsClientFlight(fd int64, hk map[AlSym]string, tr string, cfg Tlsclientcfg, deadline int64, expected int64, seq Word64, buf string, pub X509publickey, cipher int64, alpn string, creq string, peer string, resumed bool, rbuf string, roff int64) *TLSConnection {
	allowCcs := ((expected == 8) && (word64Hi(seq) == 0) && (word64Lo(seq) == 0) && alEqual(buf, ""))
	part := tlsReadHs(
		fd,
		deadline,
		hk[alSym("s-key")],
		hk[alSym("s-iv")],
		seq,
		buf,
		expected,
		allowCcs,
		rbuf,
		roff,
	)
	if (part == nil) {
		return tlsAbort(fd)
	} else {
		msg := alAt(part, 0)
		rest := alAt(part, 1)
		next := alAt(part, 2)
		nb := alAt(part, 3)
		no := alAt(part, 4)
		if (expected == 8) {
			ext := tlsExtAt(msg, 4)
			sel := func() any { if (ext == nil) { return nil }; return tlsEeAlpn(ext, tlsclientcfgAlpn(cfg)) }()
			if ((sel == nil) || (alTruthy(resumed) && (!(alEqual(sel, alpn))))) {
				return tlsAbort(fd)
			} else {
				return tlsClientFlight(
					fd,
					hk,
					alCat(tr, msg),
					cfg,
					deadline,
					func() any { if alTruthy(resumed) { return 20 }; return 1311 }(),
					next,
					rest,
					pub,
					cipher,
					sel,
					creq,
					peer,
					resumed,
					nb,
					no,
				)
			}
		} else if (alAt(msg, 0) == 13) {
			algs := tlsParseCertRequest(msg)
			if (algs == nil) {
				return tlsAbort(fd)
			} else {
				return tlsClientFlight(
					fd,
					hk,
					alCat(tr, msg),
					cfg,
					deadline,
					11,
					next,
					rest,
					pub,
					cipher,
					alpn,
					algs,
					peer,
					resumed,
					nb,
					no,
				)
			}
		} else if (alAt(msg, 0) == 11) {
			requireCa := tlsclientcfgRequireCa(cfg)
			pin := tlsclientcfgPin(cfg)
			ders0 := tlsExtractCertChain(msg)
			ders := func() any { if ((ders0 == nil) || (alLen(ders0) > tlsMaxPeerChain())) { return nil }; return ders0 }()
			edKey := func() any { if (ders == nil) { return nil }; return tlsExtractCertEd25519Pub(alHead(ders)) }()
			fastKey := func() any { if (edKey == nil) { return nil }; return makeX509publickey(alSym("ed25519"), edKey, 0) }()
			chain := func() any { if (alTruthy(requireCa) || (fastKey == nil)) { return func() any { if (ders == nil) { return nil }; return x509ParseList(ders, nil) }() }; return nil }()
			leaf := func() any { if (chain == nil) { return nil }; return alHead(chain) }()
			key := func() any { if (fastKey == nil) { return func() any { if (leaf == nil) { return nil }; return x509certificatePublicKey(leaf) }() }; return fastKey }()
			roots := func() any { if (!alTruthy(requireCa)) { return nil }; return x509ParseRoots(acrTlsParsePem(tlsclientcfgCaPem(cfg)), nil) }()
			trusted := func() any {
				if (!alTruthy(requireCa)) {
					return true
				} else {
					return alAnd(
						(!(roots == nil)),
						func() any {
							return x509ValidateChain(chain, roots, tlsclientcfgSni(cfg), x509NowSeconds())
						},
					)
				}
			}()
			pinned := alOr(
				alEqual(pin, ""),
				func() any {
					return alAnd(
						(!(key == nil)),
						func() any {
							return alAnd(
								alEq(x509publickeyKind(key), alSym("ed25519")),
								func() any {
									return bytesCtEq(x509publickeyKey(key), pin)
								},
							)
						},
					)
				},
			)
			if ((key == nil) || (!alTruthy(trusted)) || (!alTruthy(pinned))) {
				return tlsAbort(fd)
			} else {
				return tlsClientFlight(
					fd,
					hk,
					alCat(tr, msg),
					cfg,
					deadline,
					15,
					next,
					rest,
					key,
					cipher,
					alpn,
					creq,
					alHead(ders),
					resumed,
					nb,
					no,
				)
			}
		} else if (expected == 15) {
			if alTruthy(tlsVerifyCv(msg, pub, tr, nil, cipher)) {
				return tlsClientFlight(
					fd,
					hk,
					alCat(tr, msg),
					cfg,
					deadline,
					20,
					next,
					rest,
					pub,
					cipher,
					alpn,
					creq,
					peer,
					resumed,
					nb,
					no,
				)
			} else {
				return tlsAbort(fd)
			}
		} else if (expected == 20) {
			if (alEqual(rest, "") && alTruthy(tlsFinishedOk(msg, hk[alSym("s-hs")], tlsTh(cipher, tr)))) {
				return tlsClientSendFinished(fd, hk, cfg, alCat(tr, msg), cipher, alpn, creq, peer, resumed, nb, no)
			} else {
				return tlsAbort(fd)
			}
		} else {
			return tlsAbort(fd)
		}
	}
}

// Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
// local
// !caps: (!io !fs-ro)
func tlsClientProcessHs(fd int64, hk map[AlSym]string, tr string, cfg Tlsclientcfg, deadline int64, cipher int64, resumed bool, peer string, ticketAlpn string, rbuf string, roff int64) *TLSConnection {
	return tlsClientFlight(
		fd,
		hk,
		tr,
		cfg,
		deadline,
		8,
		tlsSeqZero(),
		"",
		makeX509publickey(alSym("none"), "", 0),
		cipher,
		ticketAlpn,
		"",
		peer,
		resumed,
		rbuf,
		roff,
	)
}

// Install application traffic keys and secrets in non-moving SecretSlots only after expected Finished is verified.
// Live traffic keys (c-key, s-key) are cleared to "" on TLSConnection so zero GC copies of active AEAD keys persist.
// local
func tlsAppConnection(fd int64, ak map[AlSym]string, client bool, cipher int64, alpn string, peer string, resumed bool, resSecret string, rbuf string, roff int64) TLSConnection {
	cks := tlsSlotFromKey(ak[alSym("c-key")])
	sks := tlsSlotFromKey(ak[alSym("s-key")])
	css := secretSlotFromBytes(ak[alSym("c-ap")])
	sss := secretSlotFromBytes(ak[alSym("s-ap")])
	return makeTlsconnection(
		fd,
		client,
		"",
		ak[alSym("c-iv")],
		"",
		ak[alSym("s-iv")],
		tlsSeqZero(),
		tlsSeqZero(),
		ak[alSym("c-ap")],
		ak[alSym("s-ap")],
		makeTlsconnmeta(
			nil,
			cipher,
			alpn,
			peer,
			rbuf,
			roff,
			0,
			0,
			resumed,
			resSecret,
			"",
			"",
			0,
			0,
			cks,
			sks,
			css,
			sss,
		),
	)
}

// Send the client's second flight, then install application keys derived from the transcript through
// server Finished (tr) and resumption_master_secret through client Finished.
// local
// !caps: (!io !fs-ro)
func tlsClientSendFinished(fd int64, hk map[AlSym]string, cfg Tlsclientcfg, tr string, cipher int64, alpn string, creq string, peer string, resumed bool, rbuf string, roff int64) *TLSConnection {
	kind := tlsclientcfgKeyKind(cfg)
	asked := (!(alEqual(creq, "")))
	useCert := alAnd(
		asked,
		func() any {
			return alAnd(
				(!(tlsclientcfgCertChain(cfg) == nil)),
				func() any {
					return tlsIdOffered(creq, 2, tlsKeyScheme(kind))
				},
			)
		},
	)
	certMsg := func() any {
		if (!alTruthy(asked)) {
			return ""
		} else if alTruthy(useCert) {
			return tlsBuildCert(tlsclientcfgCertChain(cfg))
		} else {
			return tlsBuildCert(nil)
		}
	}()
	tr2 := func() any { if alTruthy(asked) { return alCat(tr, certMsg) }; return tr }()
	trHash := tlsTh(cipher, tr)
	cv := func() any { if alTruthy(useCert) { return tlsBuildCv(tlsclientcfgKey(cfg), kind, tlsTh(cipher, tr2), true, sysRandomBytes(32)) }; return "" }()
	if (cv == nil) {
		return tlsAbort(fd)
	} else {
		ck := hk[alSym("c-key")]
		civ := hk[alSym("c-iv")]
		finTr := func() any { if alTruthy(useCert) { return alCat(tr2, cv) }; return tr2 }()
		finHash := func() any { if alTruthy(asked) { return tlsTh(cipher, finTr) }; return trHash }()
		fin := tlsBuildFinished(hk[alSym("c-hs")], finHash)
		s1 := tlsWriteHs(fd, ck, civ, tlsSeqZero(), certMsg, 0)
		s2 := func() any { if (s1 == nil) { return nil }; return tlsWriteHs(fd, ck, civ, s1, cv, 0) }()
		s3 := func() any { if (s2 == nil) { return nil }; return tlsWriteHs(fd, ck, civ, s2, fin, 0) }()
		if (s3 == nil) {
			return tlsAbort(fd)
		} else {
			hs := hk[alSym("hs-secret")]
			ak := tls13DeriveAppSecrets(hs, trHash, cipher)
			rms := tlsPskResumptionMaster(hs, tlsTh(cipher, alCat(finTr, fin)))
			return tlsAppConnection(fd, ak, true, cipher, alpn, peer, resumed, rms, rbuf, roff)
		}
	}
}

// Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
// local
func tlsServerCfg(certDer string, seed string) TLSServerCfg {
	return makeTlsservercfg(
		tlsBuildCert([]any{certDer}),
		seed,
		alSym("ed25519"),
		nil,
		nil,
		nil,
		0,
		tlsServerGroupsDefault(),
		"",
		0,
		"",
		tlsEeCache(nil),
	)
}

// Server key exchange preference: X25519MLKEM768 whenever the client offers it, else X25519.
// local
func tlsServerGroupsDefault() []int64 {
	return []any{tlsGroupHybrid(), tlsGroupX25519()}
}

// Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
// timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
// !caps: (!io !fs-ro)
func acrTlsAccept(lfd int64, certDer string, privSeed string, timeoutMs int64) *TLSConnection {
	fd := acrTcpAccept(lfd, timeoutMs)
	if (fd == nil) {
		return nil
	} else {
		return tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs))
	}
}

// Accept with an options map (all values strings): 'key-kind ("ed25519" default, "p256" with a 32-byte
// scalar, or "mldsa44"/"mldsa65"/"mldsa87" with a 32-byte ML-DSA seed, as acr-tls-parse-ec-key returns them),
// 'alpn (server preference, "h2,http/1.1"), 'cipher-pref ("aes128gcm", "aes256gcm" or "chacha20" to permit
// only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
// CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
// clients without a certificate; needs 'client-ca-pem) and 'groups (enabled key exchange groups in preference
// order, default "x25519mlkem768,x25519"). Invalid options return nil without accepting.
// !caps: (!io !fs-ro)
func acrTlsAcceptOpts(lfd int64, certDer string, key string, opts map[AlSym]string) *TLSConnection {
	cfg := acrTlsServerCfgOpts(certDer, key, opts)
	timeout := tlsOptMs(opts, alSym("timeout-ms"), 10000)
	if ((cfg == nil) || (timeout < 0)) {
		return nil
	} else {
		fd := acrTcpAccept(lfd, timeout)
		if (fd == nil) {
			return nil
		} else {
			return tlsServerHs(fd, cfg, tlsDeadline(timeout))
		}
	}
}

// Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
// client CA roots, required client certificate, optional session ticket key/lifetime, and 'timeout-ms)
// for reuse across many acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
// !caps: (!io !fs-ro)
func acrTlsServerCfgOpts(certDer string, key string, opts map[AlSym]string) *TLSServerCfg {
	kind := tlsKeyKindOpt(alMapGetOr(opts, alSym("key-kind"), "ed25519"))
	alpnS := alMapGetOr(opts, alSym("alpn"), "")
	caArg := alMapGetOr(opts, alSym("client-ca-pem"), "")
	roots := func() any { if alEqual(caArg, "") { return nil }; return x509ParseRoots(acrTlsParsePem(x509LoadCaArgument(caArg)), nil) }()
	required := tlsOptFlag(opts, alSym("require-client-cert"))
	pref := tlsServerSuite(alMapGetOr(opts, alSym("cipher-pref"), ""))
	groups := tlsGroupsOpt(alMapGetOr(opts, alSym("groups"), ""), tlsServerGroupsDefault())
	timeout := tlsOptMs(opts, alSym("timeout-ms"), 10000)
	tkRaw := alMapGetOr(opts, alSym("ticket-key"), "")
	tkOn := alOr((!(alEqual(tkRaw, ""))), func() any { return tlsOptFlag(opts, alSym("session-tickets")) })
	tlife := tlsOptMs(opts, alSym("ticket-lifetime"), 3600)
	if (alEq(kind, alSym("none")) ||
		(!(alLen(key) == 32)) ||
		(alEq(kind, alSym("p256")) && (!alTruthy(p256ScalarOk(key)))) ||
		alEqual(certDer, "") ||
		(!(alTruthy(tlsAlpnCsvOk(alpnS, 0)))) ||
		(pref < 0) ||
		(timeout < 0) ||
		(groups == nil) ||
		((!(alEqual(caArg, ""))) && (roots == nil)) ||
		(alTruthy(required) && (roots == nil)) ||
		(alTruthy(tkOn) && ((tlife <= 0) || (tlife > 604800)))) {
		return nil
	} else {
		tkey := func() any {
			if ((!alTruthy(tkOn)) || (!(roots == nil))) {
				return ""
			} else if (!(alEqual(tkRaw, ""))) {
				return hmacSha256(
					tlsPskTicketKey32(tkRaw),
					alCat("alien-tls13-server-scope-v2", bytesU32Be(tlife), certDer),
				)
			} else {
				return sysRandomBytes(32)
			}
		}()
		alpnList := tlsAlpnCsv(alpnS, 0, nil)
		return makeTlsservercfg(
			tlsBuildCert([]any{certDer}),
			func() any { if alEq(kind, alSym("ed25519")) { return alCat(key, ed25519Pubkey(key)) }; return key }(),
			kind,
			alpnList,
			roots,
			required,
			pref,
			groups,
			tkey,
			tlife,
			func() any { if (roots == nil) { return "" }; return tlsBuildCertRequest() }(),
			tlsEeCache(alpnList),
		)
	}
}

// A server key is a 32-byte Ed25519 seed or P-256 scalar, or an Ed25519 seed followed by its public key as
// acr-tls-server-cfg-opts stores it, so each handshake signs with one scalar multiplication.
// local
func tlsServerKeyOk(cfg TLSServerCfg) bool {
	n := alLen(tlsservercfgKey(cfg))
	return ((n == 32) || ((n == 64) && alEq(tlsservercfgKeyKind(cfg), alSym("ed25519"))))
}

// Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
// accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
// A nonnegative timeout-ms is shared by handshake reads and the ServerHello and encrypted flight writes.
// With no handshake deadline (negative timeout-ms), each of those writes uses a 10 s timeout.
// On failure the socket is closed and nil returned.
// !caps: (!io !fs-ro)
func acrTlsAcceptFdOpts(fd int64, cfg TLSServerCfg, timeoutMs int64) *TLSConnection {
	return tlsServerHs(fd, cfg, tlsDeadline(timeoutMs))
}

// Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
// configured one if offered), provided it offers this key's signature scheme and, when both sides list
// ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
// local
func tlsServerPick(hello Tlshello, cfg TLSServerCfg) int64 {
	suites := alAt(hello, 2)
	pref := tlsservercfgCipherPref(cfg)
	cipher := func() any {
		if (pref == 0) {
			return alHead(suites)
		} else if alTruthy(i64Member(pref, suites)) {
			return pref
		} else {
			return 0
		}
	}()
	salpn := tlsservercfgAlpn(cfg)
	calpn := alAt(hello, 3)
	if ((cipher == 0) ||
		(!(alTruthy(tlsIdOffered(alAt(hello, 4), 2, tlsKeyScheme(tlsservercfgKeyKind(cfg))))))) {
		return 0
	} else if ((!(salpn == nil)) && (!(calpn == nil)) && alEqual(tlsAlpnSelect(salpn, calpn), "")) {
		return 0
	} else {
		return cipher
	}
}

// Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
// so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
// the socket is closed and nil returned.
// !caps: (!io !fs-ro)
func acrTlsAcceptFd(fd int64, certDer string, privSeed string, timeoutMs int64) *TLSConnection {
	return tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(timeoutMs))
}

// Reassemble and validate ClientHello before deriving keys or writing the server flight. Picks the first
// enabled group with a client share (or sends one HelloRetryRequest) and enforces RFC 8446 §4.2.11 PSK rules.
// local
// !caps: (!io !fs-ro)
func tlsServerHs(fd int64, cfg TLSServerCfg, deadline int64) *TLSConnection {
	rec := tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1, nil, "", 0)
	if ((rec == nil) ||
		(!(alEqual(alAt(rec, 1), ""))) ||
		(alLen(tlsservercfgCertMsg(cfg)) > 262144) ||
		(!alTruthy(tlsServerKeyOk(cfg)))) {
		return tlsAbort(fd)
	} else {
		ch := alAt(rec, 0)
		nb := alAt(rec, 3)
		no := alAt(rec, 4)
		hello := tlsParseClientHello(ch)
		if (hello == nil) {
			return tlsAbort(fd)
		} else {
			cipher := tlsServerPick(hello, cfg)
			kx := tlsGroupWithShare(hello, tlsservercfgGroups(cfg))
			retry := func() any { if (kx == nil) { return tlsGroupSupported(hello, tlsservercfgGroups(cfg)) }; return nil }()
			rgroup := func() any { if (retry == nil) { return 0 }; return alHead(retry) }()
			if ((cipher == 0) || ((kx == nil) && (rgroup == 0))) {
				return tlsAbort(fd)
			} else if (kx == nil) {
				return tlsServerRetry(fd, cfg, deadline, ch, hello, cipher, rgroup, nb, no)
			} else {
				return tlsServerHello(fd, cfg, deadline, "", ch, hello, cipher, nil, kx, nb, no)
			}
		}
	}
}

// Send HelloRetryRequest for group (plus compatibility CCS), then require second ClientHello to carry its share.
// local
// !caps: (!io !fs-ro)
func tlsServerRetry(fd int64, cfg TLSServerCfg, deadline int64, ch1 string, hello1 Tlshello, cipher int64, group int64, rbuf string, roff int64) *TLSConnection {
	sid := alAt(hello1, 1)
	hrr := tlsBuildHrr(sid, cipher, group)
	sent := tlsWriteServerPlain(fd, deadline, hrr, (!(alEqual(sid, ""))))
	rec := func() any { if alTruthy(sent) { return tlsReadHs(fd, deadline, "", "", tlsSeqZero(), "", 1, true, rbuf, roff) }; return nil }()
	if ((rec == nil) || (!(alEqual(alAt(rec, 1), "")))) {
		return tlsAbort(fd)
	} else {
		ch2 := alAt(rec, 0)
		hello := tlsParseClientHello(ch2)
		if (hello == nil) {
			return tlsAbort(fd)
		} else if (alEqual(tlsHelloShare(hello, group), "") ||
			(!(alEqual(alAt(hello, 1), sid))) ||
			(tlsServerPick(hello, cfg) == 0) ||
			(!(alTruthy(i64Member(cipher, alAt(hello, 2)))))) {
			return tlsAbort(fd)
		} else {
			return tlsServerHello(
				fd,
				cfg,
				deadline,
				alCat(bytesByte(254), bytesU24Be(tlsCipherHashLen(cipher)), tlsTh(cipher, ch1), hrr),
				ch2,
				hello,
				cipher,
				true,
				alCons(group, tlsHelloShare(hello, group)),
				alAt(rec, 3),
				alAt(rec, 4),
			)
		}
	}
}

// Server (share . shared-secret) for (group . client-share): X25519 or X25519MLKEM768; nil on invalid share.
// local
func tlsServerKex(kx struct{ Head int64; Tail string }, priv string, kemRnd string) *struct{ Head string; Tail string } {
	if (kx.Head == tlsGroupHybrid()) {
		return tlsKemServerEncaps(kx.Tail, alSub(kemRnd, 0, 32), priv)
	} else {
		shared := tlsSharedSecret(priv, kx.Tail)
		if (shared == nil) {
			return nil
		} else {
			return alCons(x25519Base(priv), shared)
		}
	}
}

// Validate and select a PSK identity from ClientHello; nil for full handshake, (cons idx ticket) on match, idx<0 on bad binder.
// local
// !caps: !io
func tlsServerTryPsk(cfg TLSServerCfg, hrrPfx string, ch string, cipher int64, alpn string) P {
	result := func() P {
		tkey := tlsservercfgTicketKey(cfg)
		if alEqual(tkey, "") {
			return nil
		} else {
			info := tlsChPskInfo(ch)
			if ((!alTruthy(alHead(info))) || alEqual(alTail(info), "")) {
				return nil
			} else {
				chPsk := tlsPskParseChExt(ch, alTail(info))
				if (chPsk == nil) {
					return nil
				} else {
					return tlsPskSelectIdentity(
						chPsk,
						ch,
						hrrPfx,
						tkey,
						cipher,
						alpn,
						tlsservercfgRequireClient(cfg),
						x509NowSeconds(),
					)
				}
			}
		}
	}()
	alAssert(alTruthy(pair(i64, tlsserverticket)), "ensures")
	return result
}

// Extend the transcript through EncryptedExtensions and the server identity messages, when not resuming.
// Certificate and other static messages are cached in the profile. Nil when signing fails.
// local
// !caps: !fs-ro
func tlsServerAuthTranscript(cfg TLSServerCfg, tr string, cipher int64, alpn string, resumed bool) *string {
	ee := tlsEeCacheGet(tlsservercfgEeCache(cfg), alpn)
	if alTruthy(resumed) {
		return alCat(tr, ee)
	} else {
		tr1 := alCat(tr, ee, tlsservercfgCertRequestMsg(cfg), tlsservercfgCertMsg(cfg))
		cv := tlsBuildCv(
			tlsservercfgKey(cfg),
			tlsservercfgKeyKind(cfg),
			tlsTh(cipher, tr1),
			nil,
			sysRandomBytes(32),
		)
		if (cv == nil) {
			return nil
		} else {
			return alCat(tr1, cv)
		}
	}
}

// Validate the PSK binder before sending ServerHello (+ CCS, unless already sent after HRR).
// On full handshakes, write ServerHello before signing so client key exchange overlaps server signing;
// on PSK resumptions (no signing), coalesce ServerHello + EncryptedExtensions + Finished into one socket write.
// local
// !caps: (!io !fs-ro)
func tlsServerHello(fd int64, cfg TLSServerCfg, deadline int64, hrrPfx string, ch string, hello Tlshello, cipher int64, ccsSent bool, kx struct{ Head int64; Tail string }, rbuf string, roff int64) *TLSConnection {
	rnd := tlsRandSet("", (kx.Head == tlsGroupHybrid()))
	ks := tlsServerKex(kx, alAt(rnd, 0), alAt(rnd, 2))
	sid := alAt(hello, 1)
	if (ks == nil) {
		return tlsAbort(fd)
	} else {
		alpn := tlsAlpnSelect(tlsservercfgAlpn(cfg), alAt(hello, 3))
		pskSel := tlsServerTryPsk(cfg, hrrPfx, ch, cipher, alpn)
		pskIdx := func() any { if (pskSel == nil) { return -1 }; return alHead(pskSel) }()
		if ((!(pskSel == nil)) && (pskIdx < 0)) {
			return tlsAbort(fd)
		} else {
			sh := tlsBuildServerHelloPsk(alAt(rnd, 1), kx.Head, alHead(ks), sid, cipher, pskIdx)
			shWire := tlsFrameServerPlain(sh, ((!alTruthy(ccsSent)) && (!(alEqual(sid, "")))))
			if (shWire == nil) {
				return tlsAbort(fd)
			} else if (!(pskSel == nil)) {
				return tlsServerEncryptedFlight(
					fd,
					cfg,
					deadline,
					alCat(hrrPfx, ch, sh),
					alTail(ks),
					cipher,
					alpn,
					pskSel,
					shWire,
					rbuf,
					roff,
				)
			} else if (!(alTruthy(tlsWriteServerFlight(fd, deadline, shWire)))) {
				return tlsAbort(fd)
			} else {
				return tlsServerEncryptedFlight(
					fd,
					cfg,
					deadline,
					alCat(hrrPfx, ch, sh),
					alTail(ks),
					cipher,
					alpn,
					nil,
					"",
					rbuf,
					roff,
				)
			}
		}
	}
}

// Seal the full or resumed flight before writing (coalescing sh-pfx on PSK resumption), then read the peer's flight.
// Signing, sealing or a short write fails closed without retrying any encrypted sequence number.
// local
// !caps: (!io !fs-ro)
func tlsServerEncryptedFlight(fd int64, cfg TLSServerCfg, deadline int64, tr string, shared string, cipher int64, alpn string, pskSel *struct{ Head int64; Tail Tlsserverticket }, shPfx string, rbuf string, roff int64) *TLSConnection {
	psk := func() any { if (pskSel == nil) { return "" }; return tlsserverticketPsk(alTail(pskSel)) }()
	hk := tlsPskDeriveHsSecrets(psk, shared, tlsTh(cipher, tr), cipher)
	auth := tlsServerAuthTranscript(cfg, tr, cipher, alpn, (!(pskSel == nil)))
	if (auth == nil) {
		return tlsAbort(fd)
	} else {
		trFin := alCat(auth, tlsBuildFinished(alGet(hk, alSym("s-hs")), tlsTh(cipher, auth)))
		wire0 := tlsSealServerFlight(hk, trFin, alLen(tr))
		wire := func() any {
			if (wire0 == nil) {
				return nil
			} else if (alLen(shPfx) == 0) {
				return wire0
			} else {
				return alCat(shPfx, wire0)
			}
		}()
		if ((wire == nil) || (!(alTruthy(tlsWriteServerFlight(fd, deadline, wire))))) {
			return tlsAbort(fd)
		} else if (pskSel == nil) {
			return tlsServerReadFin(fd, cfg, hk, trFin, deadline, cipher, alpn, rbuf, roff)
		} else {
			return tlsServerClientFin(
				fd,
				cfg,
				hk,
				trFin,
				trFin,
				deadline,
				tlsSeqZero(),
				"",
				true,
				cipher,
				alpn,
				tlsserverticketPeerCert(alTail(pskSel)),
				true,
				rbuf,
				roff,
			)
		}
	}
}

// Read the client's second flight. Without client authentication only Finished is expected; otherwise
// Certificate comes first, and an empty one is accepted only when a client certificate is optional.
// tr runs through server Finished and keys the application secrets.
// local
// !caps: (!io !fs-ro)
func tlsServerReadFin(fd int64, cfg TLSServerCfg, hk map[AlSym]string, tr string, deadline int64, cipher int64, alpn string, rbuf string, roff int64) *TLSConnection {
	if (tlsservercfgClientRoots(cfg) == nil) {
		return tlsServerClientFin(
			fd,
			cfg,
			hk,
			tr,
			tr,
			deadline,
			tlsSeqZero(),
			"",
			true,
			cipher,
			alpn,
			"",
			nil,
			rbuf,
			roff,
		)
	} else {
		cm := tlsReadHs(
			fd,
			deadline,
			hk[alSym("c-key")],
			hk[alSym("c-iv")],
			tlsSeqZero(),
			"",
			11,
			true,
			rbuf,
			roff,
		)
		if (cm == nil) {
			return tlsAbort(fd)
		} else if alTruthy(tlsEmptyCertMsg(alAt(cm, 0))) {
			if alTruthy(tlsservercfgRequireClient(cfg)) {
				return tlsAbort(fd)
			} else {
				return tlsServerClientFin(
					fd,
					cfg,
					hk,
					tr,
					alCat(tr, alAt(cm, 0)),
					deadline,
					alAt(cm, 2),
					alAt(cm, 1),
					nil,
					cipher,
					alpn,
					"",
					nil,
					alAt(cm, 3),
					alAt(cm, 4),
				)
			}
		} else {
			return tlsServerClientCert(fd, cfg, hk, tr, deadline, cm, cipher, alpn)
		}
	}
}

// Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
// CertificateVerify must sign the transcript through that Certificate with the client context.
// local
// !caps: (!io !fs-ro)
func tlsServerClientCert(fd int64, cfg TLSServerCfg, hk map[AlSym]string, tr string, deadline int64, cm TLSBufHs, cipher int64, alpn string) *TLSConnection {
	msg := alAt(cm, 0)
	ders := tlsExtractCertChain(msg)
	chain := func() any { if ((ders == nil) || (alLen(ders) > tlsMaxClientChain())) { return nil }; return x509ParseList(ders, nil) }()
	trusted := alAnd(
		(!(chain == nil)),
		func() any {
			return x509ValidateClientChain(chain, tlsservercfgClientRoots(cfg), x509NowSeconds())
		},
	)
	if (!alTruthy(trusted)) {
		return tlsAbort(fd)
	} else {
		tr2 := alCat(tr, msg)
		cv := tlsReadHs(
			fd,
			deadline,
			hk[alSym("c-key")],
			hk[alSym("c-iv")],
			alAt(cm, 2),
			alAt(cm, 1),
			15,
			nil,
			alAt(cm, 3),
			alAt(cm, 4),
		)
		if ((cv == nil) ||
			(!(alTruthy(tlsVerifyCv(alAt(cv, 0), x509certificatePublicKey(alHead(chain)), tr2, true, cipher))))) {
			return tlsAbort(fd)
		} else {
			return tlsServerClientFin(
				fd,
				cfg,
				hk,
				tr,
				alCat(tr2, alAt(cv, 0)),
				deadline,
				alAt(cv, 2),
				alAt(cv, 1),
				nil,
				cipher,
				alpn,
				alHead(ders),
				nil,
				alAt(cv, 3),
				alAt(cv, 4),
			)
		}
	}
}

// Emit an encrypted post-handshake NewSessionTicket (RFC 8446 §4.6.1) under server app keys when enabled.
// local
// !caps: (!io !fs-ro)
func tlsServerEmitTicket(conn TLSConnection, cfg TLSServerCfg, rms string, cipher int64, alpn string, peer string) *TLSConnection {
	tkey := tlsservercfgTicketKey(cfg)
	if alEqual(tkey, "") {
		return conn
	} else {
		rnd := sysRandomBytes(24)
		tnonce := alSub(rnd, 0, 8)
		ageAdd := bytesU32beAt(rnd, 8)
		nonce12 := alSub(rnd, 12, 24)
		life := tlsservercfgTicketLifetime(cfg)
		psk := tlsPskFromNonce(rms, tnonce)
		stkt := makeTlsserverticket(cipher, x509NowSeconds(), life, ageAdd, psk, alpn, peer)
		blob := tlsPskSealServerTicket(tkey, nonce12, stkt)
		nst := tlsPskBuildNst(life, ageAdd, tnonce, blob)
		rec := tlsSealTx(conn, 22, nst)
		ok := func() any { if (rec == nil) { return nil }; return acrTcpWrite(tlsconnectionFd(conn), rec, 10000) }()
		if (ok == nil) {
			return tlsAbortConnBang(conn)
		} else {
			return tlsUpdateSeq(conn, nil, tlsSeqNext(tlsconnectionSSeq(conn)))
		}
	}
}

// Verify the reassembled client Finished over ftr (the transcript through the client's last message),
// then derive application keys from tr (through server Finished) and emit NewSessionTicket if configured.
// local
// !caps: (!io !fs-ro)
func tlsServerClientFin(fd int64, cfg TLSServerCfg, hk map[AlSym]string, tr string, ftr string, deadline int64, seq Word64, buf string, allowCcs bool, cipher int64, alpn string, peer string, resumed bool, rbuf string, roff int64) *TLSConnection {
	fin := tlsReadHs(
		fd,
		deadline,
		hk[alSym("c-key")],
		hk[alSym("c-iv")],
		seq,
		buf,
		20,
		allowCcs,
		rbuf,
		roff,
	)
	if ((fin == nil) || (!(alEqual(alAt(fin, 1), "")))) {
		return tlsAbort(fd)
	} else {
		finHash := tlsTh(cipher, ftr)
		if (!(alTruthy(tlsFinishedOk(alAt(fin, 0), hk[alSym("c-hs")], finHash)))) {
			return tlsAbort(fd)
		} else {
			hs := hk[alSym("hs-secret")]
			appHash := func() any { if alEq(tr, ftr) { return finHash }; return tlsTh(cipher, tr) }()
			ak := tls13DeriveAppSecrets(hs, appHash, cipher)
			rms := tlsPskResumptionMaster(hs, tlsTh(cipher, alCat(ftr, alAt(fin, 0))))
			conn := tlsAppConnection(fd, ak, nil, cipher, alpn, peer, resumed, rms, alAt(fin, 3), alAt(fin, 4))
			return tlsServerEmitTicket(conn, cfg, rms, cipher, alpn, peer)
		}
	}
}

// Whether this side still owes the peer its own KeyUpdate.
// local
func tlsUpdateOwed(c TLSConnection) bool {
	return tlsconnmetaUpdateOwed(tlsconnectionMeta(c))
}

// Copy the state with one direction's traffic secret, key, IV and sequence replaced.
// local
func tlsSetDir(c TLSConnection, clientDir bool, secret string, key string, iv string, seq Word64, owed bool) TLSConnection {
	return makeTlsconnection(
		tlsconnectionFd(c),
		tlsconnectionClient(c),
		func() any { if alTruthy(clientDir) { return key }; return tlsconnectionCKey(c) }(),
		func() any { if alTruthy(clientDir) { return iv }; return tlsconnectionCIv(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionSKey(c) }; return key }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionSIv(c) }; return iv }(),
		func() any { if alTruthy(clientDir) { return seq }; return tlsconnectionCSeq(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionSSeq(c) }; return seq }(),
		func() any { if alTruthy(clientDir) { return secret }; return tlsconnectionCSecret(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionSSecret(c) }; return secret }(),
		tlsconnmetaWithUpdateOwed(tlsconnectionMeta(c), owed),
	)
}

// Copy the state with one current direction's record sequence advanced.
// local
func tlsUpdateSeq(c TLSConnection, clientDir bool, seq Word64) TLSConnection {
	return tlsSetDir(
		c,
		clientDir,
		func() any { if alTruthy(clientDir) { return tlsconnectionCSecret(c) }; return tlsconnectionSSecret(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionCKey(c) }; return tlsconnectionSKey(c) }(),
		func() any { if alTruthy(clientDir) { return tlsconnectionCIv(c) }; return tlsconnectionSIv(c) }(),
		seq,
		tlsUpdateOwed(c),
	)
}

// RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor under the suite hash,
// restart its sequence at zero, and record whether this side now owes the peer a KeyUpdate.
// When live SecretSlots are installed, derives next secret/key/IV SecretSlot -> SecretSlot and wipes old slots.
// local
func tlsRotate(c TLSConnection, clientDir bool, owed bool) TLSConnection {
	m := tlsconnectionMeta(c)
	ks := func() any { if alTruthy(clientDir) { return tlsconnmetaCKeySlot(m) }; return tlsconnmetaSKeySlot(m) }()
	ss := func() any { if alTruthy(clientDir) { return tlsconnmetaCSecSlot(m) }; return tlsconnmetaSSecSlot(m) }()
	if (ss > 0) {
		nx := tlsSlotNextTraffic(tlsconnmetaCipher(m), ss, ks)
		m1 := tlsconnmetaWithUpdateOwed(m, owed)
		m2 := func() any { if alTruthy(clientDir) { return tlsconnmetaWithCSecSlot(tlsconnmetaWithCKeySlot(m1, alAt(nx, 1)), alAt(nx, 0)) }; return tlsconnmetaWithSSecSlot(tlsconnmetaWithSKeySlot(m1, alAt(nx, 1)), alAt(nx, 0)) }()
		return makeTlsconnection(
			tlsconnectionFd(c),
			tlsconnectionClient(c),
			func() any { if alTruthy(clientDir) { return "" }; return tlsconnectionCKey(c) }(),
			func() any { if alTruthy(clientDir) { return alAt(nx, 2) }; return tlsconnectionCIv(c) }(),
			func() any { if alTruthy(clientDir) { return tlsconnectionSKey(c) }; return "" }(),
			func() any { if alTruthy(clientDir) { return tlsconnectionSIv(c) }; return alAt(nx, 2) }(),
			func() any { if alTruthy(clientDir) { return tlsSeqZero() }; return tlsconnectionCSeq(c) }(),
			func() any { if alTruthy(clientDir) { return tlsconnectionSSeq(c) }; return tlsSeqZero() }(),
			func() any { if alTruthy(clientDir) { return "" }; return tlsconnectionCSecret(c) }(),
			func() any { if alTruthy(clientDir) { return tlsconnectionSSecret(c) }; return "" }(),
			m2,
		)
	} else {
		nx := tlsNextTraffic(
			func() any { if alTruthy(clientDir) { return tlsconnectionCSecret(c) }; return tlsconnectionSSecret(c) }(),
			func() any { if alTruthy(clientDir) { return tlsconnectionCKey(c) }; return tlsconnectionSKey(c) }(),
		)
		return tlsSetDir(c, clientDir, alAt(nx, 0), alAt(nx, 1), alAt(nx, 2), tlsSeqZero(), owed)
	}
}

// This endpoint's write sequence (the client direction for a client).
// local
func tlsWriteSeq(c TLSConnection) Word64 {
	if alTruthy(tlsconnectionClient(c)) {
		return tlsconnectionCSeq(c)
	} else {
		return tlsconnectionSSeq(c)
	}
}

// Spend the complete original state before any key use, or the matching direction after duplex handoff.
// No consumed epoch is rolled back, even if the operation does not return to its caller.
// local
// !caps: !io
func tlsClaim(c TLSConnection, dir int64, retire bool) *TLSConnection {
	m := tlsconnectionMeta(c)
	e := tlsconnmetaEpoch(m)
	lane := tlsconnmetaLane(m)
	next := func() any {
		if (alTruthy(retire) || (e == 1152921504606846975) || (e == -1152921504606846976)) {
			return -1
		} else if (lane == 1) {
			return alWrap((e - 1))
		} else {
			return alWrap((e + 1))
		}
	}()
	if (((!(lane == 0)) && (!(lane == dir))) ||
		(!(alTruthy(acrTcpOwnerCas(tlsconnectionFd(c), lane, e, next))))) {
		return nil
	} else if ((!alTruthy(retire)) && (next == -1)) {
		return tlsAbortConnBang(c)
	} else {
		return tlsconnectionWithMeta(c, tlsconnmetaWithEpoch(m, next))
	}
}

// Effective key-length tag for record budget checks (16 AES-128, 33 AES-256, 32 ChaCha20).
// local
func tlsDirKlen(c TLSConnection, clientDir bool) int64 {
	m := tlsconnectionMeta(c)
	sl := func() any { if alTruthy(clientDir) { return tlsconnmetaCKeySlot(m) }; return tlsconnmetaSKeySlot(m) }()
	if (sl > 0) {
		return tlsSlotKlenTag(tlsconnmetaCipher(m))
	} else {
		return alLen(func() any { if alTruthy(clientDir) { return tlsconnectionCKey(c) }; return tlsconnectionSKey(c) }())
	}
}

// Seal one record of content type ct under this endpoint's current transmit key and sequence (nil when exhausted).
// local
func tlsSealTx(c TLSConnection, ct int64, body string) *string {
	client := tlsconnectionClient(c)
	m := tlsconnectionMeta(c)
	sl := func() any { if alTruthy(client) { return tlsconnmetaCKeySlot(m) }; return tlsconnmetaSKeySlot(m) }()
	seq := tlsWriteSeq(c)
	iv := func() any { if alTruthy(client) { return tlsconnectionCIv(c) }; return tlsconnectionSIv(c) }()
	if (tlsSeqCount(seq) >= tlsRecordLimit(tlsDirKlen(c, client), nil)) {
		return nil
	} else if (sl > 0) {
		return tlsSealSlot(tlsconnmetaCipher(m), sl, iv, seq, ct, body)
	} else {
		return tlsSeal(
			func() any { if alTruthy(client) { return tlsconnectionCKey(c) }; return tlsconnectionSKey(c) }(),
			iv,
			seq,
			ct,
			body,
		)
	}
}

// True once the next transmit record must be a KeyUpdate to keep the key within its RFC 8446 5.5 record budget.
// local
func tlsTxAtLimit(c TLSConnection) bool {
	return (tlsSeqCount(tlsWriteSeq(c)) >= alWrap((tlsRecordLimit(tlsDirKlen(c, tlsconnectionClient(c)), nil) - 1)))
}

// Seal a KeyUpdate under the current transmit key, then switch this side's sending keys (RFC 8446 4.6.3),
// returning (next state . sealed record); sending it settles any owed update.
// local
func tlsSealKu(c TLSConnection, request bool) *struct{ Head TLSConnection; Tail string } {
	rec := tlsSealTx(
		c,
		22,
		alCat(bytesByte(24), bytesU24Be(1), bytesByte(func() any { if alTruthy(request) { return 1 }; return 0 }())),
	)
	if (rec == nil) {
		return nil
	} else {
		return alCons(tlsRotate(c, tlsconnectionClient(c), nil), rec)
	}
}

// Flush the already sealed pending batch before deadline (absolute monotonic ns, or < 0 for the default
// 10 s per-batch budget). ACR resumes short sends from the exact offset in this string; nil means the
// offset is no longer available to TLS and this batch must never be retried.
// local
// !caps: !io
func tlsFlush(c TLSConnection, acc []string, deadline int64) bool {
	return ((acc == nil) ||
		alTruthy(func() any {
			left := tlsMsLeft(deadline)
			return alAnd(
				(!(left == 0)),
				func() any {
					return func() any {
						pending := func() any { if (alTail(acc) == nil) { return alHead(acc) }; return bytesConcat(reverse(acc)) }()
						return alEqual(acrTcpWriteOpt(
							tlsconnectionFd(c),
							pending,
							func() any { if (left < 0) { return 10000 }; return left }(),
						), alLen(pending))
					}()
				},
			)
		}()))
}

// Pure sealing step of acr-tls-write: seal any owed or budget KeyUpdate and then data from off in records of at
// most 16 KiB, at most 4 records per batch, as (state off sealed-records-newest-first); nil once a sequence is
// exhausted. Rotation happens before a key would protect its record budget, so no key exceeds it.
// local
func tlsSealBatch(c TLSConnection, data string, off int64, acc []string, n int64) *[]any {
	if (n >= 4) {
		return []any{c, off, acc}
	} else if (alTruthy(tlsUpdateOwed(c)) || ((off < alLen(data)) && alTruthy(tlsTxAtLimit(c)))) {
		ku := tlsSealKu(c, nil)
		if (ku == nil) {
			return nil
		} else {
			return tlsSealBatch(alHead(ku), data, off, alCons(alTail(ku), acc), alWrap((n + 1)))
		}
	} else if (off < alLen(data)) {
		end := tlsChunkEnd(data, off)
		rec := tlsSealTx(c, 23, alSub(data, off, end))
		if (rec == nil) {
			return nil
		} else {
			return tlsSealBatch(
				tlsUpdateSeq(c, tlsconnectionClient(c), tlsSeqNext(tlsWriteSeq(c))),
				data,
				end,
				alCons(rec, acc),
				alWrap((n + 1)),
			)
		}
	} else {
		return []any{c, off, acc}
	}
}

// Seal and write batches until data is sent. The transmit lane is already claimed, so only this call can seal
// these sequence numbers; a failed write is terminal (wiping all slots on c and any rotated successor before closing).
// local
// !caps: !io
func tlsWriteLoop(c TLSConnection, data string, off int64, deadline int64) *TLSConnection {
	b := tlsSealBatch(c, data, off, nil, 0)
	if (b == nil) {
		return tlsAbortConnBang(c)
	} else if (!(alTruthy(tlsFlush(c, alAt(b, 2), deadline)))) {
		tlsWipeConnSlotsBang(alAt(b, 0))
		return tlsAbortConnBang(c)
	} else if (alAt(b, 1) >= alLen(data)) {
		return alNarrow[*TLSConnection](alAt(b, 0))
	} else {
		return tlsWriteLoop(alAt(b, 0), data, alAt(b, 1), deadline)
	}
}

// Write application data, first sending any KeyUpdate the peer requested and rotating before a key reaches its
// record limit (2^23 AES-128-GCM, 2^36 ChaCha20-Poly1305). Use only the returned state: nil for a stale or
// handed-off state (the socket is left to its owner), and otherwise nil is terminal and closes the socket.
// !caps: !io
func acrTlsWrite(conn TLSConnection, data string) *TLSConnection {
	c := tlsClaim(conn, 1, nil)
	if (c == nil) {
		return nil
	} else {
		return tlsWriteLoop(c, data, 0, -1)
	}
}

// Write application data bounded by one absolute monotonic deadline (sys-time-ns / acr-monotonic-ns); a
// deadline <= 0 or already reached fails closed instead of waiting indefinitely. Use only the returned state:
// nil for a stale or handed-off state leaves the socket alone, otherwise nil is terminal and closes the socket.
// !caps: !io
func acrTlsWriteDeadline(conn TLSConnection, data string, deadlineNs int64) *TLSConnection {
	c := tlsClaim(conn, 1, nil)
	if (c == nil) {
		return nil
	} else if ((deadlineNs <= 0) || (tlsMsLeft(deadlineNs) == 0)) {
		return tlsAbortConnBang(c)
	} else {
		return tlsWriteLoop(c, data, 0, deadlineNs)
	}
}

// Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
// Use only the returned state; nil as for acr-tls-write.
// !caps: !io
func acrTlsKeyUpdate(conn TLSConnection, requestPeer bool) *TLSConnection {
	c := tlsClaim(conn, 1, nil)
	if (c == nil) {
		return nil
	} else {
		ku := tlsSealKu(c, requestPeer)
		if (ku == nil) {
			return tlsAbortConnBang(c)
		} else if alTruthy(tlsFlush(c, []any{alTail(ku)}, -1)) {
			return alHead(ku)
		} else {
			tlsWipeConnSlotsBang(alHead(ku))
			return tlsAbortConnBang(c)
		}
	}
}

// Atomically retire both directions of the original socket owner. A stale handoff has no side effects.
// !caps: !io
func acrTlsHandoff(conn TLSConnection) *TLSConnection {
	return tlsClaim(conn, 0, true)
}

// Consume the original state and create write-only and read-only owners for the WSS actor pair.
// One CAS retires the original epoch and enables both lanes without losing buffered input or sequences.
// Each lane receives strictly its own direction's SecretSlots (zeroing the peer lane's slots) so wipes never race.
// !caps: !io
func acrTlsHandoffDuplex(conn TLSConnection) *struct{ Head TLSConnection; Tail TLSConnection } {
	m := tlsconnectionMeta(conn)
	if ((tlsconnmetaLane(m) == 0) &&
		alTruthy(acrTcpOwnerCas(tlsconnectionFd(conn), 0, tlsconnmetaEpoch(m), -2))) {
		cli := tlsconnectionClient(conn)
		mTx0 := func() any { if alTruthy(cli) { return tlsconnmetaWithSSecSlot(tlsconnmetaWithSKeySlot(m, 0), 0) }; return tlsconnmetaWithCSecSlot(tlsconnmetaWithCKeySlot(m, 0), 0) }()
		mRx0 := func() any { if alTruthy(cli) { return tlsconnmetaWithCSecSlot(tlsconnmetaWithCKeySlot(m, 0), 0) }; return tlsconnmetaWithSSecSlot(tlsconnmetaWithSKeySlot(m, 0), 0) }()
		return alCons(tlsconnectionWithMeta(conn, tlsconnmetaWithEpoch(tlsconnmetaWithLane(mTx0, 1), -2)), tlsconnectionWithMeta(
			conn,
			tlsconnmetaWithUpdateOwed(tlsconnmetaWithEpoch(tlsconnmetaWithLane(mRx0, 2), 0), nil),
		))
	} else {
		panic("non-exhaustive")
	}
}

// Whether a record with sequence seq may still be opened under receive key rkey (RFC 8446 5.5 receive budget).
// local
func tlsRxBudgetOk(seq Word64, rkey string) bool {
	return (alTruthy(tlsSeqOk(seq)) && (tlsSeqCount(seq) < tlsRecordLimit(alLen(rkey), true)))
}

// One record short of the AES-128-GCM budget, a write seals a KeyUpdate under the old key before any data and the
// data at sequence 0 of the rotated key; one record earlier nothing rotates. ChaCha20 rotates only at 2^36 - 1,
// and a receive sequence at its budget is refused.
// local
func tlsLimitSelfCheck() bool {
	k := zeroBytes(16)
	iv := zeroBytes(12)
	sec := zeroBytes(32)
	lim := tlsRecordLimit(16, nil)
	seq := makeWord64(0, alWrap((lim - 1)))
	conn := makeTlsconnection(
		-1,
		true,
		k,
		iv,
		k,
		iv,
		seq,
		tlsSeqZero(),
		sec,
		sec,
		makeTlsconnmeta(nil, 4865, "", "", "", 0, 0, 0, nil, "", "", "", 0, 0, 0, 0, 0, 0),
	)
	b := tlsSealBatch(conn, "hi", 0, nil, 0)
	recs := func() any { if (b == nil) { return nil }; return reverse(alAt(b, 2)) }()
	ku := func() any {
		if (recs == nil) {
			return nil
		} else {
			return tlsAeadDecrypt(
				k,
				tlsNonce(iv, seq),
				alSub(alHead(recs), 0, 5),
				alSub(alHead(recs), 5, alLen(alHead(recs))),
			)
		}
	}()
	b2 := tlsSealBatch(tlsUpdateSeq(conn, true, makeWord64(0, alWrap((lim - 2)))), "hi", 0, nil, 0)
	ck := zeroBytes(32)
	cc := makeTlsconnection(
		-1,
		true,
		ck,
		iv,
		ck,
		iv,
		makeWord64(15, 4294967294),
		tlsSeqZero(),
		sec,
		sec,
		makeTlsconnmeta(nil, 4867, "", "", "", 0, 0, 0, nil, "", "", "", 0, 0, 0, 0, 0, 0),
	)
	return ((!(b == nil)) &&
		(alLen(recs) == 2) &&
		alEqual(ku, alCat(bytesByte(24), bytesU24Be(1), bytesByte(0), bytesByte(22))) &&
		alEqual(tlsconnectionCSecret(alAt(b, 0)), hkdfExpandLabel(sec, "traffic upd", "", 32)) &&
		alEqual(word64Be(tlsconnectionCSeq(alAt(b, 0))), word64Be(makeWord64(0, 1))) &&
		(!(b2 == nil)) &&
		(alLen(alAt(b2, 2)) == 1) &&
		alTruthy(tlsScrubbedP(acrTlsScrub(conn))) &&
		(!alTruthy(tlsTxAtLimit(cc))) &&
		alTruthy(tlsTxAtLimit(tlsUpdateSeq(cc, true, makeWord64(15, 4294967295)))) &&
		alTruthy(tlsRxBudgetOk(makeWord64(0, alWrap((tlsRecordLimit(16, true) - 1))), k)) &&
		(!(alTruthy(tlsRxBudgetOk(makeWord64(0, tlsRecordLimit(16, true)), k)))) &&
		(!(alTruthy(tlsRxBudgetOk(makeWord64(16, 0), ck)))))
}

// Ciphertext already read past the last record of conn (to carry into a split reader after acr-tls-handoff).
func acrTlsReadAhead(conn TLSConnection) string {
	m := tlsconnectionMeta(conn)
	b := tlsconnmetaRbuf(m)
	return alSub(b, tlsconnmetaRoff(m), alLen(b))
}

// RFC 8446 5.5 per-key record budget for a key of key-len bytes: the transmit rotation point (rx nil) or the
// receive rejection point (rx t), shared with the split-direction actors of lib/acr_grpc_tls.aln.
func acrTlsRecordLimit(keyLen int64, rx bool) int64 {
	return tlsRecordLimit(keyLen, rx)
}

// Capture a validated NewSessionTicket into client connection metadata (rejecting lifetime > 604800).
// local
func tlsPhCaptureTicket(c TLSConnection, m string, nowNs int64) *TLSConnection {
	if (!alTruthy(tlsTicketOk(m))) {
		return nil
	} else {
		life := bytesU32beAt(m, 4)
		if (life > tlsPskMaxLifetime()) {
			return nil
		} else {
			meta := tlsconnectionMeta(c)
			rms := tlsconnmetaResSecret(meta)
			recvSec := tlsAnchoredNowSec(tlsconnmetaTicketEpoch(meta), tlsconnmetaTicketBaseNs(meta), nowNs)
			if (alEqual(rms, "") || (recvSec <= 0)) {
				return c
			} else {
				tkt := tlsPskParseNst(
					m,
					rms,
					tlsconnmetaCipher(meta),
					tlsconnmetaAlpn(meta),
					tlsconnmetaPeerCert(meta),
					recvSec,
				)
				if (tkt == nil) {
					return c
				} else {
					return tlsconnectionWithMeta(
						c,
						tlsconnmetaWithTicket(meta, alCat(tlsconnmetaTicketScope(meta), tlsPskEncodeClientTicket(tkt))),
					)
				}
			}
		}
	}
}

// Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
// with nothing held (it changes keys); NewSessionTicket is validated and captured for PSK resumption.
// local
func tlsPhApply(c TLSConnection, msgs []string, aligned bool, nowNs int64) *TLSConnection {
	if (msgs == nil) {
		return c
	} else {
		m := alHead(msgs)
		if (alAt(m, 0) == 4) {
			c1 := tlsPhCaptureTicket(c, m, nowNs)
			if (c1 == nil) {
				return nil
			} else {
				return tlsPhApply(c1, alTail(msgs), aligned, nowNs)
			}
		} else if ((alAt(m, 0) == 24) && alTruthy(aligned) && (alTail(msgs) == nil) && (alAt(m, 4) <= 1)) {
			return tlsRotate(
				c,
				(!alTruthy(tlsconnectionClient(c))),
				alOr(tlsUpdateOwed(c), func() any { return (alAt(m, 4) == 1) }),
			)
		} else {
			return nil
		}
	}
}

// Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
// reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
// budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
// local
// !caps: (!io !e)
func tlsReadLoop[R any](conn TLSConnection, deadline int64, pend []string, have int64, want int64, budget int64, notify func() bool) *struct{ Head TLSConnection; Tail R } {
	client := tlsconnectionClient(conn)
	m := tlsconnectionMeta(conn)
	seq := func() any { if alTruthy(client) { return tlsconnectionSSeq(conn) }; return tlsconnectionCSeq(conn) }()
	rslot := func() any { if alTruthy(client) { return tlsconnmetaSKeySlot(m) }; return tlsconnmetaCKeySlot(m) }()
	rkey := func() any { if alTruthy(client) { return tlsconnectionSKey(conn) }; return tlsconnectionCKey(conn) }()
	rklen := tlsDirKlen(conn, (!alTruthy(client)))
	if ((budget <= 0) ||
		(!(alTruthy(tlsSeqOk(seq)) && (tlsSeqCount(seq) < tlsRecordLimit(rklen, true))))) {
		return nil
	} else {
		rr := tlsBufRecord(tlsconnectionFd(conn), tlsconnmetaRbuf(m), tlsconnmetaRoff(m), deadline)
		rec := func() any { if (rr == nil) { return nil }; return alAt(rr, 0) }()
		riv := func() any { if alTruthy(client) { return tlsconnectionSIv(conn) }; return tlsconnectionCIv(conn) }()
		dec := func() any {
			if (rec == nil) {
				return nil
			} else if (rslot > 0) {
				return tlsDecryptRecordSlot(rec, tlsconnmetaCipher(m), rslot, riv, seq)
			} else {
				return tlsDecryptRecord(rec, rkey, riv, seq)
			}
		}()
		if (dec == nil) {
			return nil
		} else {
			ct := alHead(dec)
			body := alTail(dec)
			c1 := tlsUpdateSeq(conn, (!alTruthy(client)), tlsSeqNext(seq))
			m1 := tlsconnmetaWithRbuf(
				tlsconnectionMeta(c1),
				func() any { if (rr == nil) { return "" }; return alAt(rr, 1) }(),
			)
			next := tlsconnectionWithMeta(
				c1,
				tlsconnmetaWithRoff(m1, func() any { if (rr == nil) { return 0 }; return alAt(rr, 2) }()),
			)
			if (ct == 22) {
				sp := tlsPhSplit(body, 0, pend, have, want, nil, client)
				if (sp == nil) {
					return nil
				} else {
					c2 := tlsPhApply(next, alAt(sp, 0), (alAt(sp, 2) == 0), sysTimeNs())
					if (c2 == nil) {
						return nil
					} else {
						m2 := tlsconnectionMeta(c2)
						signal := alAnd((tlsconnmetaLane(m2) == 2), func() any { return tlsconnmetaUpdateOwed(m2) })
						ready := func() any { if alTruthy(signal) { return tlsconnectionWithMeta(c2, tlsconnmetaWithUpdateOwed(m2, nil)) }; return c2 }()
						if (alTruthy(signal) && (!alTruthy(notify()))) {
							tlsWipeConnSlotsBang(ready)
							return nil
						} else {
							res := tlsReadLoop(
								ready,
								deadline,
								alAt(sp, 1),
								alAt(sp, 2),
								alAt(sp, 3),
								alWrap((budget - 1)),
								notify,
							)
							if (res == nil) {
								tlsWipeConnSlotsBang(ready)
								return nil
							} else {
								return res
							}
						}
					}
				}
			} else if (!(have == 0)) {
				return nil
			} else if ((ct == 23) ||
				((ct == 21) && (alLen(body) == 2) && (alAt(body, 0) == 1) && (alAt(body, 1) == 0))) {
				if ((!(ct == 23)) && (tlsconnmetaLane(tlsconnectionMeta(next)) == 2)) {
					tlsWipeConnSlotsBang(next)
				}
				return alCons(next, func() any { if (ct == 23) { return body }; return alSym("eof") }())
			} else {
				return nil
			}
		}
	}
}

// Join socket reads (newest first in acc) until have reaches need, sharing one deadline; nil on EOF, error or
// timeout (acr-tls-read's nil is terminal, so bytes read before it are dropped as the exact reader dropped them).
// A read asks for 4 KiB, the runtime's stack-buffer size, or for the missing bytes plus 4 KiB.
// local
// !caps: !io
func tlsFillLoop(fd int64, have int64, need int64, deadline int64, acc []string) *string {
	if (have >= need) {
		if (alTail(acc) == nil) {
			return alSliceHeadOpt(acc)
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		miss := alWrap((need - have))
		c := acrTcpReadOpt(
			fd,
			func() any { if (miss > 4096) { return alWrap((miss + 4096)) }; return 4096 }(),
			tlsMsLeft(deadline),
		)
		if ((c == nil) || (alLen(c) == 0)) {
			return nil
		} else {
			return tlsFillLoop(fd, alWrap((have + alLen(c))), need, deadline, alCons(c, acc))
		}
	}
}

// Read-ahead buffer buf extended to at least need bytes.
// local
// !caps: !io
func tlsFill(fd int64, buf string, need int64, deadline int64) *string {
	if (alLen(buf) >= need) {
		return buf
	} else if (alLen(buf) == 0) {
		return tlsFillLoop(fd, 0, need, deadline, nil)
	} else {
		return tlsFillLoop(fd, alLen(buf), need, deadline, []any{buf})
	}
}

// The read-ahead bytes buf[off..] extended to at least need bytes (from offset 0 once anything is read).
// local
// !caps: !io
func tlsFillAt(fd int64, buf string, off int64, need int64, deadline int64) *string {
	return tlsFill(
		fd,
		func() any { if (off == 0) { return buf }; return alSub(buf, off, alLen(buf)) }(),
		need,
		deadline,
	)
}

// Slice one bounded record out of the read-ahead bytes buf[off..], reading only what is missing, and return it with
// the buffer and offset of the bytes after it: queued small records cost one socket read between them instead of
// two per record, and slicing never copies the unread tail.
// local
// !caps: !io
func tlsBufRecord(fd int64, buf string, off int64, deadline int64) P {
	result := func() P {
		ok5 := (alWrap((alLen(buf) - off)) >= 5)
		b0 := func() any { if alTruthy(ok5) { return buf }; return tlsFillAt(fd, buf, off, 5, deadline) }()
		var b string = func() any { if (b0 == nil) { return "" }; return b0 }()
		o := func() any { if alTruthy(ok5) { return off }; return 0 }()
		hdr := func() any { if (b0 == nil) { return "" }; return alSub(b, o, alWrap((o + 5))) }()
		if (!alTruthy(tlsRecordHeaderOk(hdr))) {
			return nil
		} else {
			n := alWrap((5 + u16BeAt(hdr, 3)))
			okb := (alWrap((alLen(b) - o)) >= n)
			all := func() any { if alTruthy(okb) { return b }; return tlsFillAt(fd, b, o, n, deadline) }()
			o2 := func() any { if alTruthy(okb) { return o }; return 0 }()
			end := alWrap((o2 + n))
			if (all == nil) {
				return nil
			} else if (end == alLen(all)) {
				return []any{[]any{alAt(hdr, 0), hdr, alSub(all, alWrap((o2 + 5)), end)}, "", 0}
			} else {
				return []any{[]any{alAt(hdr, 0), hdr, alSub(all, alWrap((o2 + 5)), end)}, all, end}
			}
		}
	}()
	alAssert(alTruthy(tuple(tlsrecord, str, i64)), "ensures")
	return result
}

// Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
// its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
// local
func tlsPostHsSelfCheck() bool {
	sec := zeroBytes(32)
	iv := zeroBytes(12)
	conn := makeTlsconnection(
		-1,
		true,
		sec,
		iv,
		sec,
		iv,
		tlsSeqZero(),
		makeWord64(0, 7),
		sec,
		sec,
		makeTlsconnmeta(nil, 4867, "", "", "", 0, 0, 0, nil, "", "", "", 0, 0, 0, 0, 0, 0),
	)
	ku := alCat(bytesByte(24), bytesU24Be(1), bytesByte(1))
	nst := alCat(bytesByte(4), bytesU24Be(15), bytesU32Be(3600), bytesU32Be(0), bytesByte(1), "a", bytesU16Be(1), "b", bytesU16Be(0))
	both := tlsPhSplit(alCat(nst, ku), 0, nil, 0, -1, nil, true)
	rot := func() any { if (both == nil) { return nil }; return tlsPhApply(conn, alAt(both, 0), (alAt(both, 2) == 0), 0) }()
	half := tlsPhSplit(alSub(ku, 0, 2), 0, nil, 0, -1, nil, true)
	rest := func() any { if (half == nil) { return nil }; return tlsPhSplit(alSub(ku, 2, 5), 0, alAt(half, 1), alAt(half, 2), alAt(half, 3), nil, true) }()
	late := tlsPhSplit(alCat(ku, nst), 0, nil, 0, -1, nil, true)
	anc := tlsClientInstallTicketContext(
		makeTlsconnection(
			-1,
			true,
			sec,
			iv,
			sec,
			iv,
			tlsSeqZero(),
			tlsSeqZero(),
			sec,
			sec,
			makeTlsconnmeta(nil, 4867, "", "", "", 0, 0, 0, nil, sec, "", "", 0, 0, 0, 0, 0, 0),
		),
		sec,
		1796577727,
		27842997000000,
	)
	cap0 := tlsPhApply(anc, []any{nst}, true, 27843017000000)
	tkt0 := func() any { if (cap0 == nil) { return "" }; return acrTlsTakeTicket(cap0) }()
	cap1 := tlsPhApply(anc, []any{nst}, true, 27844017000000)
	tkt1 := func() any { if (cap1 == nil) { return "" }; return acrTlsTakeTicket(cap1) }()
	return ((!(rot == nil)) &&
		alTruthy(tlsUpdateOwed(rot)) &&
		alEqual(tlsconnectionSSecret(rot), hkdfExpandLabel(sec, "traffic upd", "", 32)) &&
		alEqual(word64Be(tlsconnectionSSeq(rot)), word64Be(tlsSeqZero())) &&
		alEqual(tlsconnectionCSecret(rot), sec) &&
		(alLen(tkt0) > 32) &&
		(!(tlsPskDecodeClientTicket(alSub(tkt0, 32, alLen(tkt0)), 1796577727) == nil)) &&
		(alLen(tkt1) > 32) &&
		(tlsPskDecodeClientTicket(alSub(tkt1, 32, alLen(tkt1)), 1796577727) == nil) &&
		(!(tlsPskDecodeClientTicket(alSub(tkt1, 32, alLen(tkt1)), 1796577728) == nil)) &&
		(!(half == nil)) &&
		(alAt(half, 0) == nil) &&
		(alAt(half, 2) == 2) &&
		(!(rest == nil)) &&
		(alLen(alAt(rest, 0)) == 1) &&
		(alAt(rest, 2) == 0) &&
		(!(late == nil)) &&
		(tlsPhApply(conn, alAt(late, 0), true, 0) == nil) &&
		(tlsPhApply(conn, []any{alCat(bytesByte(24), bytesU24Be(1), bytesByte(2))}, true, 0) == nil) &&
		(tlsPhSplit(nst, 0, nil, 0, -1, nil, nil) == nil) &&
		(tlsPhSplit(alCat(bytesByte(13), bytesU24Be(1), bytesByte(0)), 0, nil, 0, -1, nil, true) == nil) &&
		(tlsPhSplit(alCat(bytesByte(24), bytesU24Be(2), bytesU16Be(0)), 0, nil, 0, -1, nil, true) == nil))
}

// Spend the RX state before opening records. Failed claimed reads wipe slots & close; rejected claims leave socket alone.
// local
// !caps: (!io !e)
func tlsReadOwned[R any](conn TLSConnection, timeoutMs int64, notify func() bool) *struct{ Head TLSConnection; Tail R } {
	c := tlsClaim(conn, 2, nil)
	if (c == nil) {
		return nil
	} else {
		result := tlsReadLoop(c, tlsDeadline(timeoutMs), nil, 0, -1, 32, notify)
		if (result == nil) {
			return tlsAbortConnBang(c)
		} else {
			return result
		}
	}
}

// Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
// Unsplittable or stale state leaves the socket untouched; a claimed failed read closes it.
// !caps: !io
func acrTlsRead[R any](conn TLSConnection, timeoutMs int64) *struct{ Head TLSConnection; Tail R } {
	if (tlsconnmetaLane(tlsconnectionMeta(conn)) == 0) {
		return tlsReadOwned(
			conn,
			timeoutMs,
			func() any {
				return true
			},
		)
	} else {
		panic("non-exhaustive")
	}
}

// Read only from a duplex RX owner, notifying the writer as soon as an authenticated update is requested.
// !caps: (!io !e)
func acrTlsReadDuplex[R any](conn TLSConnection, timeoutMs int64, notify func() bool) *struct{ Head TLSConnection; Tail R } {
	if (tlsconnmetaLane(tlsconnectionMeta(conn)) == 2) {
		return tlsReadOwned(conn, timeoutMs, notify)
	} else {
		panic("non-exhaustive")
	}
}

// Seal and flush the terminal alert from a state whose epoch has already been retired.
// local
// !caps: !io
func tlsSendClose(c TLSConnection) bool {
	rec := tlsSealTx(c, 21, bytesU16Be(256))
	return ((!(rec == nil)) && alTruthy(tlsFlush(c, []any{rec}, -1)))
}

// Wipe all live SecretSlots on conn (idempotent no-op for already-wiped or 0 slots).
// local
func tlsWipeConnSlotsBang(c TLSConnection) bool {
	m := tlsconnectionMeta(c)
	return tlsSlotWipeAllBang(
		tlsconnmetaCKeySlot(m),
		tlsconnmetaSKeySlot(m),
		tlsconnmetaCSecSlot(m),
		tlsconnmetaSSecSlot(m),
	)
}

// Wipe all live SecretSlots on conn and abort the underlying socket, returning nil.
// local
// !caps: !io
func tlsAbortConnBang[A any](c TLSConnection) *A {
	tlsWipeConnSlotsBang(c)
	return tlsAbort(tlsconnectionFd(c))
}

// Export cipher and live SecretSlot handles #(cipher c-key-slot s-key-slot c-sec-slot s-sec-slot) for acr_grpc_tls.
func acrTlsDirSlots(conn TLSConnection) []any {
	m := tlsconnectionMeta(conn)
	return []any{
		tlsconnmetaCipher(m),
		tlsconnmetaCKeySlot(m),
		tlsconnmetaSKeySlot(m),
		tlsconnmetaCSecSlot(m),
		tlsconnmetaSSecSlot(m),
	}
}

// Wipe all live SecretSlots on c1 only when a rotation allocated distinct slot handles from c0.
// local
func tlsWipeIfRotatedBang(c1 TLSConnection, c0 TLSConnection) bool {
	m1 := tlsconnectionMeta(c1)
	m0 := tlsconnectionMeta(c0)
	if ((tlsconnmetaCKeySlot(m1) == tlsconnmetaCKeySlot(m0)) &&
		(tlsconnmetaSKeySlot(m1) == tlsconnmetaSKeySlot(m0)) &&
		(tlsconnmetaCSecSlot(m1) == tlsconnmetaCSecSlot(m0)) &&
		(tlsconnmetaSSecSlot(m1) == tlsconnmetaSSecSlot(m0))) {
		return true
	} else {
		return tlsWipeConnSlotsBang(c1)
	}
}

// Seal and write data batches, coalescing close_notify into the final socket write, then wipe all live SecretSlots.
// local
// !caps: !io
func tlsWriteCloseLoop(c TLSConnection, data string, off int64) bool {
	b := tlsSealBatch(c, data, off, nil, 0)
	if (b == nil) {
		tlsAbortConnBang(c)
		return nil
	} else {
		c1 := alAt(b, 0)
		nextOff := alAt(b, 1)
		recs := alAt(b, 2)
		if (nextOff < alLen(data)) {
			if alTruthy(tlsFlush(c, recs, -1)) {
				return tlsWriteCloseLoop(c1, data, nextOff)
			} else {
				tlsWipeIfRotatedBang(c1, c)
				tlsAbortConnBang(c)
				return nil
			}
		} else {
			rot := tlsTxAtLimit(c1)
			ku := func() any { if alTruthy(rot) { return tlsSealKu(c1, nil) }; return nil }()
			c3 := func() any { if alTruthy(rot) { return func() any { if (ku == nil) { return nil }; return alHead(ku) }() }; return c1 }()
			recs1 := func() any { if alTruthy(rot) { return func() any { if (ku == nil) { return nil }; return alCons(alTail(ku), recs) }() }; return recs }()
			cn := func() any { if (c3 == nil) { return nil }; return tlsSealTx(c3, 21, bytesU16Be(256)) }()
			ok := alAnd((!(cn == nil)), func() any { return tlsFlush(c, alCons(cn, recs1), -1) })
			tlsWipeConnSlotsBang(c)
			tlsWipeIfRotatedBang(c1, c)
			if (alTruthy(rot) && (!(c3 == nil))) {
				tlsWipeIfRotatedBang(c3, c1)
			}
			if alTruthy(ok) {
				return true
			} else {
				tlsAbort(tlsconnectionFd(c))
				return nil
			}
		}
	}
}

// Atomically retire TLS state, write data and close_notify in one flush, and deterministically wipe all SecretSlots.
// Returns nil without touching the socket if conn was already spent by a stream or handoff.
// !caps: !io
func acrTlsWriteAndCloseNotify(conn TLSConnection, data string) bool {
	c := tlsClaim(conn, 1, true)
	if (c == nil) {
		return nil
	} else {
		return tlsWriteCloseLoop(c, data, 0)
	}
}

// Consume TLS state, send close_notify, and deterministically wipe all live SecretSlots.
// !caps: !io
func acrTlsCloseNotify(conn TLSConnection) bool {
	c := tlsClaim(conn, 1, true)
	if (c == nil) {
		return nil
	} else {
		ok := tlsSendClose(c)
		tlsWipeConnSlotsBang(c)
		if alTruthy(ok) {
			return true
		} else {
			tlsAbort(tlsconnectionFd(c))
			return nil
		}
	}
}

// Consume the live state, send close_notify when possible, wipe all live SecretSlots, and release the socket once.
// !caps: !io
func acrTlsClose(conn TLSConnection) bool {
	c := tlsClaim(conn, 1, true)
	if (c == nil) {
		return nil
	} else {
		tlsSendClose(c)
		tlsWipeConnSlotsBang(c)
		return acrTcpClose(tlsconnectionFd(c))
	}
}

// Deterministically wipe all SecretSlots and return a scrubbed handle with empty strings and retired fd/epoch.
func acrTlsScrub(conn TLSConnection) TLSConnection {
	_w := tlsWipeConnSlotsBang(conn)
	m := tlsconnectionMeta(conn)
	return makeTlsconnection(
		-1,
		tlsconnectionClient(conn),
		"",
		"",
		"",
		"",
		tlsSeqZero(),
		tlsSeqZero(),
		"",
		"",
		makeTlsconnmeta(
			nil,
			tlsconnmetaCipher(m),
			tlsconnmetaAlpn(m),
			tlsconnmetaPeerCert(m),
			"",
			0,
			-1,
			0,
			tlsconnmetaResumed(m),
			"",
			"",
			"",
			0,
			0,
			0,
			0,
			0,
			0,
		),
	)
}

// True when an acr-tls-scrub result holds no key, IV, secret, ticket or read-ahead and a retired fd and epoch.
// local
func tlsScrubbedP(c TLSConnection) bool {
	m := tlsconnectionMeta(c)
	return ((tlsconnectionFd(c) == -1) &&
		(tlsconnmetaEpoch(m) == -1) &&
		alEqual(alCat(tlsconnectionCKey(c), tlsconnectionCIv(c), tlsconnectionSKey(c), tlsconnectionSIv(c), tlsconnectionCSecret(c), tlsconnectionSSecret(c), tlsconnmetaResSecret(m), tlsconnmetaTicket(m), tlsconnmetaRbuf(m)), ""))
}

// Live client and server application traffic secrets and resumption secret, concatenated (for SecretBuf vaults).
func acrTlsSessionSecrets(conn TLSConnection) string {
	return alCat(tlsconnectionCSecret(conn), tlsconnectionSSecret(conn), tlsconnmetaResSecret(tlsconnectionMeta(conn)))
}

// acr-tls-close, then return the scrubbed handle for the caller to rebind (the close result is not kept).
// !caps: !io
func acrTlsCloseScrub(conn TLSConnection) TLSConnection {
	_c := acrTlsClose(conn)
	return acrTlsScrub(conn)
}

// Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256), 4866 (TLS_AES_256_GCM_SHA384) or
// 4867 (TLS_CHACHA20_POLY1305_SHA256).
func acrTlsCipher(conn TLSConnection) int64 {
	return tlsconnmetaCipher(tlsconnectionMeta(conn))
}

// Negotiated ALPN protocol, or "" when none was agreed.
func acrTlsAlpn(conn TLSConnection) string {
	return tlsconnmetaAlpn(tlsconnectionMeta(conn))
}

// Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
func acrTlsUpdateOwed(conn TLSConnection) bool {
	return tlsUpdateOwed(conn)
}

// DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
// verified client certificate on an mTLS server connection, or "" when the peer sent none.
func acrTlsPeerCert(conn TLSConnection) string {
	return tlsconnmetaPeerCert(tlsconnectionMeta(conn))
}

// Whether this connection was resumed via RFC 8446 TLS 1.3 PSK (psk_dhe_ke).
func acrTlsResumed(conn TLSConnection) bool {
	return tlsconnmetaResumed(tlsconnectionMeta(conn))
}

// Latest serialized NewSessionTicket and its resumption secret, or "" if absent.
// Keep it in trusted confidential storage and reuse only via 'session-ticket.
func acrTlsTakeTicket(conn TLSConnection) string {
	return tlsconnmetaTicket(tlsconnectionMeta(conn))
}

// Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsConnActor[R any](fd int64, certDer string, privSeed string, handler func(map[AlSym]string) map[AlSym]R, reaper AlPid[Tlshttpsreapermsg]) bool {
	acrHttpsHandleConn(fd, certDer, privSeed, handler)
	{
		var me AlPid[Httpsworkermsg] = self()
		send(reaper, alCons(alSym("closed"), alCons(me, nil)))
	}
	return true
}

// Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
// killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
// After 'stop it exits once every worker has finished.
// local
// !caps: (!io !fs-ro !actors !e)
func httpsReaper[R any](certDer string, privSeed string, handler func(map[AlSym]string) map[AlSym]R, active map[AlPid[Httpsworkermsg]]int64, stopping bool) bool {
	if (alTruthy(stopping) && (alLen(active) == 0)) {
		return true
	} else {
		msg := recv()
		if (pairp(msg) && alEq(alHead(msg), alSym("accept"))) {
			fd := nth(1, msg)
			var me AlPid[Tlshttpsreapermsg] = self()
			var w AlPid[Httpsworkermsg] = spawn(
				func() any {
					return httpsConnActor(fd, certDer, privSeed, handler, me)
				},
				nil,
			)
			monitor(w)
			return httpsReaper(certDer, privSeed, handler, alPut(active, w, fd), stopping)
		} else if (pairp(msg) &&
			(alEq(alHead(msg), alSym("closed")) || alEq(alHead(msg), alSym("down"))) &&
			alHas(active, nth(1, msg))) {
			if alEq(alHead(msg), alSym("down")) {
				acrTcpClose(active[nth(1, msg)])
			}
			return httpsReaper(certDer, privSeed, handler, alDel(active, nth(1, msg)), stopping)
		} else if alEq(msg, alSym("stop")) {
			return httpsReaper(certDer, privSeed, handler, active, true)
		} else {
			return httpsReaper(certDer, privSeed, handler, active, stopping)
		}
	}
}

// Start HTTPS with a handler receiving :method, :path, :query and :body strings.
// The returned listener handle supplies the bound port and supports stop.
// !caps: (!io !fs-ro !actors !e)
func acrHttpsStart[R any](port int64, handler func(map[AlSym]string) map[AlSym]R, certDer string, privSeed string) map[AlSym]int64 {
	lr := acrTcpListen(port)
	if (lr == nil) {
		panic("acr-https-start: cannot listen")
	} else {
		lfd := alHead(lr)
		actualPort := alTail(lr)
		parent := self()
		reaper := spawn(
			func() any {
				return httpsReaper(certDer, privSeed, handler, map[any]any{}, nil)
			},
			nil,
		)
		srvPid := spawn(
			func() any {
				send(parent, []any{alSym("ready"), actualPort})
				return acrHttpsAcceptLoop(lfd, reaper)
			},
			nil,
		)
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			panic("acr-https-start timeout")
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("ready")) &&
				(alIsPair(alTail(__xar_m)) && (alTail(alTail(__xar_m)) == nil))) {
				p := alHead(alTail(__xar_m))
				_ = p
				return map[AlSym]int64{alSym("lfd"): lfd, alSym("port"): p}
			}
			panic("non-exhaustive")
		}
	}
}

// Get HTTPS server port.
func acrHttpsPort(handle map[AlSym]int64) int64 {
	return handle[alSym("port")]
}

// Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
// !caps: (!io !actors)
func acrHttpsStop(handle map[AlSym]int64) bool {
	acrTcpClose(handle[alSym("lfd")])
	return true
}

// Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
// Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
// Application Data records are tolerated, so an empty-record peer fails fast.
// local
// !caps: !io
func acrHttpsReadReqLoop(conn TLSConnection, deadline int64, acc Httpacc, maxLen int64, remEmpty int64) *struct{ Head TLSConnection; Tail string } {
	if (httpaccWant(acc) == -2) {
		return alCons(conn, httpAccBytes(acc))
	} else if ((httpaccWant(acc) >= 0) && (httpaccTotal(acc) >= httpaccWant(acc))) {
		return alCons(conn, alSub(httpAccBytes(acc), 0, httpaccWant(acc)))
	} else {
		rd := acrTlsRead(conn, tlsMsLeft(deadline))
		if ((rd == nil) || alEq(alTail(rd), alSym("eof"))) {
			return nil
		} else if (alLen(alTail(rd)) == 0) {
			if (remEmpty <= 0) {
				return nil
			} else {
				return acrHttpsReadReqLoop(alHead(rd), deadline, acc, maxLen, alWrap((remEmpty - 1)))
			}
		} else {
			next := httpAccPush(acc, alTail(rd), maxLen)
			if (next == nil) {
				return nil
			} else {
				return acrHttpsReadReqLoop(alHead(rd), deadline, next, maxLen, 16)
			}
		}
	}
}

// Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
// local
// !caps: (!io !fs-ro !actors !e)
func acrHttpsHandleConn[R any](fd int64, certDer string, privSeed string, handler func(map[AlSym]string) map[AlSym]R) bool {
	conn := tlsServerHs(fd, tlsServerCfg(certDer, privSeed), tlsDeadline(10000))
	if (conn == nil) {
		return nil
	} else {
		rd := acrHttpsReadReqLoop(conn, tlsDeadline(30000), httpAccNew(), 4194304, 16)
		if (rd == nil) {
			return acrTcpClose(tlsconnectionFd(conn))
		} else {
			conn2 := alHead(rd)
			respWire := buildHttpResp(callHttpHandler(handler, alTail(rd)))
			conn3 := acrTlsWrite(conn2, respWire)
			if (conn3 == nil) {
				return nil
			} else {
				return acrTlsClose(conn3)
			}
		}
	}
}

// Make an HTTPS GET request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
// !caps: (!io !fs-ro)
func acrHttpsGet(host string, port int64, path string) *string {
	return acrHttpsRequest(host, port, "GET", path, "", 10000)
}

// Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
// !caps: (!io !fs-ro)
func acrHttpsGetPinned(host string, port int64, path string, expectedPub string) *string {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return acrHttpsRequestImpl(host, port, "GET", path, "", expectedPub, 10000)
	}
}

// Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
// !caps: (!io !fs-ro)
func acrHttpsGetCa(host string, port int64, path string, caPemOrPath string) *string {
	return acrHttpsRequestCa(host, port, host, "GET", path, "", caPemOrPath, 10000)
}

// Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
// linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
// local
// !caps: !io
func acrHttpsReadLoop(conn TLSConnection, deadline int64, acc Httpacc, maxLen int64, remEmpty int64) *struct{ Head TLSConnection; Tail string } {
	if ((httpaccWant(acc) >= 0) && (httpaccTotal(acc) >= httpaccWant(acc))) {
		return alCons(conn, httpAccBytes(acc))
	} else {
		rd := acrTlsRead(conn, tlsMsLeft(deadline))
		if (rd == nil) {
			return nil
		} else if alEq(alTail(rd), alSym("eof")) {
			return alCons(alHead(rd), httpAccBytes(acc))
		} else if (alLen(alTail(rd)) == 0) {
			if (remEmpty <= 0) {
				return nil
			} else {
				return acrHttpsReadLoop(alHead(rd), deadline, acc, maxLen, alWrap((remEmpty - 1)))
			}
		} else {
			next := httpAccPush(acc, alTail(rd), maxLen)
			if (next == nil) {
				return nil
			} else {
				return acrHttpsReadLoop(alHead(rd), deadline, next, maxLen, 16)
			}
		}
	}
}

// Internal HTTPS request implementation: Ed25519 pubkey pinning, else system CA trust. timeout-ms bounds the
// whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
// local
// !caps: (!io !fs-ro)
func acrHttpsRequestImpl(host string, port int64, method string, path string, body string, pinPub string, timeoutMs int64) *string {
	reqPath := func() any { if (alLen(path) > 0) { return path }; return "/" }()
	if (!(alTruthy(httpsWireAtomP(host)) &&
		alTruthy(httpsWireAtomP(method)) &&
		alTruthy(httpsWireAtomP(reqPath)))) {
		return nil
	} else {
		deadline := tlsDeadline(timeoutMs)
		conn := func() any { if (alLen(pinPub) > 0) { return acrTlsConnectPinned(host, port, pinPub, timeoutMs) }; return acrTlsConnect(host, port, timeoutMs) }()
		return acrHttpsRequestConnection(conn, host, method, reqPath, body, deadline)
	}
}

// Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
// local
// !caps: !io
func acrHttpsRequestConnection(conn *TLSConnection, host string, method string, path string, body string, deadline int64) *string {
	reqPath := func() any { if (alLen(path) > 0) { return path }; return "/" }()
	if ((conn == nil) ||
		(!(alTruthy(httpsWireAtomP(host)) &&
			alTruthy(httpsWireAtomP(method)) &&
			alTruthy(httpsWireAtomP(reqPath))))) {
		if (conn == nil) {
			return nil
		} else {
			_ = acrTcpClose(tlsconnectionFd(conn))
			return nil
		}
	} else {
		req := alCat(method, " ", reqPath, " HTTP/1.1\r\n", "Host: ", host, "\r\n", "Content-Length: ", alStr(alLen(body)), "\r\n", "Connection: close\r\n\r\n", body)
		conn2 := acrTlsWrite(conn, req)
		if (conn2 == nil) {
			return nil
		} else {
			rdResult := acrHttpsReadLoop(conn2, deadline, httpAccNew(), 4194304, 16)
			if (rdResult == nil) {
				_ = acrTcpClose(tlsconnectionFd(conn2))
				return nil
			} else {
				conn3 := alHead(rdResult)
				resp := alTail(rdResult)
				acrTlsClose(conn3)
				bs := findHttpBodyStart(resp, 0)
				if (bs < 0) {
					return nil
				} else {
					cl := parseHttpContentLength(resp, 0, bs, -2)
					gotBody := alSub(resp, bs, alLen(resp))
					if (cl == -1) {
						return nil
					} else if ((cl >= 0) && (!(alLen(gotBody) == cl))) {
						return nil
					} else {
						return gotBody
					}
				}
			}
		}
	}
}

// Make an HTTPS request authenticated by the system CA bundle and the host identity (see acr-tls-connect).
// Returns the verified response body or nil.
// !caps: (!io !fs-ro)
func acrHttpsRequest(host string, port int64, method string, path string, body string, timeoutMs int64) *string {
	return acrHttpsRequestImpl(host, port, method, path, body, "", timeoutMs)
}

// Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
// !caps: (!io !fs-ro)
func acrHttpsRequestPinned(host string, port int64, method string, path string, body string, expectedPub string, timeoutMs int64) *string {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return acrHttpsRequestImpl(host, port, method, path, body, expectedPub, timeoutMs)
	}
}

// Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
// Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
// !caps: (!io !fs-ro)
func acrHttpsRequestCa(host string, port int64, sni string, method string, path string, body string, caPemOrPath string, timeoutMs int64) *string {
	reqPath := func() any { if (alLen(path) > 0) { return path }; return "/" }()
	if (!(alTruthy(httpsWireAtomP(host)) &&
		alTruthy(httpsWireAtomP(sni)) &&
		alTruthy(httpsWireAtomP(method)) &&
		alTruthy(httpsWireAtomP(reqPath)))) {
		return nil
	} else {
		deadline := tlsDeadline(timeoutMs)
		pem := x509LoadCaArgument(caPemOrPath)
		return acrHttpsRequestConnection(
			tlsConnectImpl(host, port, tlsClientCfg(sni, "", pem, true), timeoutMs),
			httpsHostHeader(sni),
			method,
			reqPath,
			body,
			deadline,
		)
	}
}

