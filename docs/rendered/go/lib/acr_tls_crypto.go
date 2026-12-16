// [Alien pure view (go) | 70 fns, 2 structs | 0 effectful]
package acr_tls_crypto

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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// module acr_tls_crypto

// export: bytes-ct-eq, ascii-lower-byte, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, tls-cipher-key-len, tls-cipher-hash-len, tls-hash, tls-th, tls-hmac, tls-traffic-key, tls-traffic-iv, tls-key-cipher, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, hkdf-extract-h, hkdf-expand-label-h, derive-secret-h, sha384-impl, hmac-sha384-impl, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, mgf1-h, mgf1-sha256, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

// import crypto_scalar25519

// import result as r

// import x509_crypto as x509c

// Accumulate differences in four lanes where possible; the trip count depends only on length.
// local
func bytesCtEqLoop(a string, b string, i int64, n int64, diff int64) bool {
	if (i >= n) {
		return (diff == 0)
	} else if (alWrap((i + 4)) <= n) {
		return bytesCtEqLoop(a, b, alWrap((i + 4)), n, (diff | (bytesU32At(a, i) ^ bytesU32At(b, i))))
	} else {
		return bytesCtEqLoop(a, b, alWrap((i + 1)), n, (diff | (alAt(a, i) ^ alAt(b, i))))
	}
}

// Constant-time byte-string equality comparison for MAC/Finished verification.
func bytesCtEq(a string, b string) bool {
	na := alLen(a)
	nb := alLen(b)
	if (!(na == nb)) {
		return nil
	} else {
		return bytesCtEqLoop(a, b, 0, na, 0)
	}
}

// Lowercase one ASCII byte while leaving nonletters unchanged.
func asciiLowerByte(c int64) int64 {
	if ((c >= 65) && (c <= 90)) {
		return alWrap((c + 32))
	} else {
		return c
	}
}

// XOR equal-length byte strings into sb without secret-indexed table lookups.
// local
// !unique: sb: !strbuf
func bytesXorLoop(a string, b string, i int64, n int64, sb Strbuf) string {
	if (i >= n) {
		return strbufToStr(sb)
	} else {
		return bytesXorLoop(a, b, alWrap((i + 1)), n, strbufPushByteBang(sb, (alAt(a, i) ^ alAt(b, i))))
	}
}

// XOR equal-length byte strings for the per-record nonce.
func bytesXor(a string, b string) string {
	n := alLen(a)
	return bytesXorLoop(a, b, 0, n, strbufNew(n))
}

// Encode 16-bit big-endian.
func bytesU16Be(v int64) string {
	return alCat(bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255)))
}

// Encode 24-bit big-endian.
func bytesU24Be(v int64) string {
	return alCat(bytesByte((alShr(v, 16) & 255)), bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255)))
}

// Serialize an unsigned 32-bit word without shifting BigInts.
func bytesU32Be(v int64) string {
	return alCat(bytesByte(alShr(v, 24)), bytesByte(alShr(v, 16)), bytesByte(alShr(v, 8)), bytesByte(v))
}

// Represent an unsigned 64-bit word as two independent fixnum lanes.
type Word64 struct {
	Hi int64
	Lo int64
}

func makeWord64(hi int64, lo int64) Word64 {
	return Word64{Hi: hi, Lo: lo}
}

// Serialize the two lanes most-significant first, including values beyond the fixnum range.
func word64Be(v Word64) string {
	return alCat(bytesU32Be(word64Hi(v)), bytesU32Be(word64Lo(v)))
}

// Read 16-bit big-endian from string.
func u16BeAt(s string, i int64) int64 {
	return bytesU16beAt(s, i)
}

// Read 24-bit big-endian from string.
func u24BeAt(s string, i int64) int64 {
	return (alWrap(alShl(alAt(s, i), 16)) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 8)) | alAt(s, alWrap((i + 2)))))
}

// Encode the exact integer written in decimal text as 32 little-endian bytes, for public constants in self-checks
// (strict typing has no BigInt type; secret Ed25519 scalars use crypto_scalar25519 instead).
func decimalToLe32(dec string) string {
	number := alInt(dec)
	radix := alBigInt("18446744073709551616")
	hi := alDiv(number, radix)
	hi2 := alDiv(hi, radix)
	return alCat(bytesU64(alMod(number, radix)), bytesU64(alMod(hi, radix)), bytesU64(alMod(hi2, radix)), bytesU64(alDiv(hi2, radix)))
}

// Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value.
func le32Decimal(input string) string {
	radix := alBigInt("18446744073709551616")
	return alStr((bytesU64At(input, 0) + (radix * (bytesU64At(input, 8) + (radix * (bytesU64At(input, 16) + (radix * bytesU64At(input, 24))))))))
}

// Mask a fixnum to the low 32 bits.
func u32(x int64) int64 {
	return (x & 4294967295)
}

// Fill n zero bytes into an exact-sized affine strbuf (CT-clean, zero bytes-u64 or sub calls).
// local
// !unique: sb: !strbuf
func zeroBytesLoop(n int64, sb Strbuf) string {
	if (n <= 0) {
		return strbufToStr(sb)
	} else if (n >= 4) {
		return zeroBytesLoop(alWrap((n - 4)), strbufPushU32Bang(sb, 0))
	} else {
		return zeroBytesLoop(alWrap((n - 1)), strbufPushByteBang(sb, 0))
	}
}

// Build the zero padding bytes needed by HKDF, SHA-512 and AEAD.
func zeroBytes(n int64) string {
	if (n <= 0) {
		return ""
	} else {
		return zeroBytesLoop(n, strbufNew(n))
	}
}

// AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32
// (TLS_AES_256_GCM_SHA384 0x1302 and TLS_CHACHA20_POLY1305_SHA256 0x1303).
func tlsCipherKeyLen(cipher int64) int64 {
	if (cipher == 4865) {
		return 16
	} else {
		return 32
	}
}

// Hash.length of a suite's transcript hash and HKDF: 48 for TLS_AES_256_GCM_SHA384 (0x1302), else 32.
func tlsCipherHashLen(cipher int64) int64 {
	if (cipher == 4866) {
		return 48
	} else {
		return 32
	}
}

// Hash msg with SHA-384 when hl is 48 and SHA-256 otherwise.
func tlsHash(hl int64, msg string) string {
	if (hl == 48) {
		return sha384Impl(msg)
	} else {
		return sha256(msg)
	}
}

// Transcript-Hash(msgs) under the negotiated suite's hash.
func tlsTh(cipher int64, msgs string) string {
	return tlsHash(tlsCipherHashLen(cipher), msgs)
}

// HMAC with SHA-384 when hl is 48 and SHA-256 otherwise.
func tlsHmac(hl int64, key string, msg string) string {
	if (hl == 48) {
		return hmacSha384Impl(key, msg)
	} else {
		return hmacSha256(key, msg)
	}
}

// Record protection key from a traffic secret. An AES-256-GCM key carries one trailing 0x02 suite byte
// (33 bytes), so record sealing and the RFC 8446 5.5 budget dispatch on key length alone:
// 16 AES-128-GCM, 32 ChaCha20-Poly1305, 33 AES-256-GCM.
func tlsTrafficKey(cipher int64, secret string) string {
	k := hkdfExpandLabelH(tlsCipherHashLen(cipher), secret, "key", "", tlsCipherKeyLen(cipher))
	if (cipher == 4866) {
		return alCat(k, bytesByte(2))
	} else {
		return k
	}
}

// Record protection IV (12 bytes) from a traffic secret under the suite's hash.
func tlsTrafficIv(cipher int64, secret string) string {
	return hkdfExpandLabelH(tlsCipherHashLen(cipher), secret, "iv", "", 12)
}

// Suite of a record key as tls-traffic-key builds it: 16 bytes 0x1301, 33 bytes 0x1302, else 0x1303.
func tlsKeyCipher(key string) int64 {
	if (alLen(key) == 16) {
		return 4865
	} else if (alLen(key) == 33) {
		return 4866
	} else {
		return 4867
	}
}

// HKDF-Extract(salt, ikm) = HMAC-Hash(salt, ikm) with the hl-byte hash.
func hkdfExtractH(hl int64, salt string, ikm string) string {
	return tlsHmac(hl, salt, ikm)
}

// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
func hkdfExtractImpl(salt string, ikm string) string {
	return hmacSha256(salt, ikm)
}

// Derive HKDF blocks with a one-byte counter into an exact-sized affine strbuf (zero 1-byte sub interning).
// local
// !unique: sb: !strbuf
func hkdfExpandLoop(hl int64, bsz int64, prk string, info string, n int64, done int64, i int64, prev string, sb Strbuf) string {
	if (done >= n) {
		return strbufToStr(sb)
	} else {
		var mb Strbuf = strbufNew(alWrap((alWrap((alLen(prev) + alLen(info))) + 1))) // !unique
		var mb_2 Strbuf = strbufPushStrBang(mb, prev) // !unique
		var mb_3 Strbuf = strbufPushStrBang(mb_2, info) // !unique
		var mb_4 Strbuf = strbufPushByteBang(mb_3, i) // !unique
		block := tlsHmac(hl, prk, strbufToStr(mb_4))
		rem := alWrap((n - done))
		if (rem >= bsz) {
			var sb1 Strbuf = strbufPushStrBang(sb, block) // !unique
			return hkdfExpandLoop(hl, bsz, prk, info, n, alWrap((done + bsz)), alWrap((i + 1)), block, sb1)
		} else {
			var sb1 Strbuf = strbufPushSliceBang(sb, block, 0, rem) // !unique
			return strbufToStr(sb1)
		}
	}
}

// Expand up to 255 hash blocks as required by RFC 5869 (stack-only native path for SHA-256, CT strbuf for SHA-384).
// local
func hkdfExpandH(hl int64, prk string, info string, length int64) string {
	if (!((hl == 32) || (hl == 48))) {
		panic("Invalid HKDF hash length")
	} else if ((length < 0) || (length > alWrap((255 * hl)))) {
		panic("Invalid HKDF output length")
	} else if (hl == 32) {
		return bytesHkdfSha256Expand(prk, info, length)
	} else {
		return hkdfExpandLoop(hl, hl, prk, info, length, 0, 1, "", strbufNew(length))
	}
}

// Expand up to 255 SHA-256 blocks as required by RFC 5869 (stack-only native kernel).
func hkdfExpandImpl(prk string, info string, length int64) string {
	if ((length < 0) || (length > 8160)) {
		panic("Invalid HKDF output length")
	} else {
		return bytesHkdfSha256Expand(prk, info, length)
	}
}

// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding, with the hl-byte hash.
func hkdfExpandLabelH(hl int64, secret string, label string, context string, length int64) string {
	if (!((hl == 32) || (hl == 48))) {
		panic("Invalid HKDF hash length")
	} else if (alEqual(label, "") ||
		(alLen(label) > 249) ||
		(alLen(context) > 255) ||
		(length < 0) ||
		(length > alWrap((255 * hl)))) {
		panic("Invalid TLS HKDF label or length")
	} else if (hl == 32) {
		return bytesHkdfSha256ExpandLabel(secret, label, context, length)
	} else {
		tlsLabel := alCat("tls13 ", label)
		var ib Strbuf = strbufNew(alWrap((4 + alWrap((alLen(tlsLabel) + alLen(context)))))) // !unique
		var ib_2 Strbuf = strbufPushByteBang(ib, (alShr(length, 8) & 255)) // !unique
		var ib_3 Strbuf = strbufPushByteBang(ib_2, (length & 255)) // !unique
		var ib_4 Strbuf = strbufPushByteBang(ib_3, alLen(tlsLabel)) // !unique
		var ib_5 Strbuf = strbufPushStrBang(ib_4, tlsLabel) // !unique
		var ib_6 Strbuf = strbufPushByteBang(ib_5, alLen(context)) // !unique
		var ib_7 Strbuf = strbufPushStrBang(ib_6, context) // !unique
		return hkdfExpandH(hl, secret, strbufToStr(ib_7), length)
	}
}

// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding (SHA-256, zero intermediate allocs).
func hkdfExpandLabelImpl(secret string, label string, context string, length int64) string {
	if (alEqual(label, "") ||
		(alLen(label) > 249) ||
		(alLen(context) > 255) ||
		(length < 0) ||
		(length > 8160)) {
		panic("Invalid TLS HKDF label or length")
	} else {
		return bytesHkdfSha256ExpandLabel(secret, label, context, length)
	}
}

// Derive-Secret(secret, label, messages) for the hl-byte hash.
func deriveSecretH(hl int64, secret string, label string, messages string) string {
	return hkdfExpandLabelH(hl, secret, label, tlsHash(hl, messages), hl)
}

// Derive-Secret for TLS 1.3 key schedule.
func deriveSecretImpl(secret string, label string, messages string) string {
	return deriveSecretH(32, secret, label, messages)
}

// 32 zero bytes for HKDF inputs.
func zeroKey() string {
	return zeroBytes(32)
}

// Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20).
func tls13DeriveHsSecrets(sharedSecret string, helloHash string, keyLen int64) map[AlSym]string {
	earlySecret := hkdfExtractImpl(zeroKey(), zeroKey())
	derived := deriveSecretImpl(earlySecret, "derived", "")
	hsSecret := hkdfExtractImpl(derived, sharedSecret)
	cHs := hkdfExpandLabelImpl(hsSecret, "c hs traffic", helloHash, 32)
	sHs := hkdfExpandLabelImpl(hsSecret, "s hs traffic", helloHash, 32)
	cKey := hkdfExpandLabelImpl(cHs, "key", "", keyLen)
	cIv := hkdfExpandLabelImpl(cHs, "iv", "", 12)
	sKey := hkdfExpandLabelImpl(sHs, "key", "", keyLen)
	sIv := hkdfExpandLabelImpl(sHs, "iv", "", 12)
	return map[AlSym]string{
		alSym("hs-secret"): hsSecret,
		alSym("c-hs"): cHs,
		alSym("s-hs"): sHs,
		alSym("c-key"): cKey,
		alSym("c-iv"): cIv,
		alSym("s-key"): sKey,
		alSym("s-iv"): sIv,
	}
}

// Derive TLS 1.3 application secrets and record keys of cipher from the hash through server Finished.
func tls13DeriveAppSecrets(hsSecret string, fullHash string, cipher int64) map[AlSym]string {
	hl := tlsCipherHashLen(cipher)
	derived := deriveSecretH(hl, hsSecret, "derived", "")
	master := hkdfExtractH(hl, derived, zeroBytes(hl))
	cAp := hkdfExpandLabelH(hl, master, "c ap traffic", fullHash, hl)
	sAp := hkdfExpandLabelH(hl, master, "s ap traffic", fullHash, hl)
	return map[AlSym]string{
		alSym("c-key"): tlsTrafficKey(cipher, cAp),
		alSym("c-iv"): tlsTrafficIv(cipher, cAp),
		alSym("s-key"): tlsTrafficKey(cipher, sAp),
		alSym("s-iv"): tlsTrafficIv(cipher, sAp),
		alSym("c-ap"): cAp,
		alSym("s-ap"): sAp,
	}
}

// Compute Finished verify_data; a 48-byte base key is a SHA-384 traffic secret, any other a SHA-256 one.
func tls13FinishedVerify(baseKey string, th string) string {
	hl := func() any { if (alLen(baseKey) == 48) { return 48 }; return 32 }()
	fk := hkdfExpandLabelH(hl, baseKey, "finished", "", hl)
	return tlsHmac(hl, fk, th)
}

// Add two SHA-512 words, propagating the low-lane carry before truncating.
func word64Add(a Word64, b Word64) Word64 {
	lo := alWrap((word64Lo(a) + word64Lo(b)))
	return makeWord64(u32(alWrap((alWrap((word64Hi(a) + word64Hi(b))) + alShr(lo, 32)))), u32(lo))
}

// Compute the raw, 64-byte SHA-512 digest (`bytes-sha512` runtime builtin).
func sha512Impl(msg string) string {
	return bytesSha512(msg)
}

// Compute the raw, 48-byte SHA-384 digest (`bytes-sha384` runtime builtin).
func sha384Impl(msg string) string {
	return bytesSha384(msg)
}

// XOR every byte of s[0..n) with the constant c without secret-indexed table lookups.
// local
// !unique: sb: !strbuf
func xorConstBytes(s string, c int64, i int64, n int64, sb Strbuf) string {
	if (i >= n) {
		return strbufToStr(sb)
	} else {
		return xorConstBytes(s, c, alWrap((i + 1)), n, strbufPushByteBang(sb, (alAt(s, i) ^ c)))
	}
}

// RFC 2104 / RFC 4231 HMAC-SHA384 (128-byte block; longer keys are hashed first).
func hmacSha384Impl(key string, msg string) string {
	k := func() any { if (alLen(key) > 128) { return sha384Impl(key) }; return key }()
	kb := alCat(k, zeroBytes(alWrap((128 - alLen(k)))))
	return sha384Impl(alCat(xorConstBytes(kb, 92, 0, 128, strbufNew(128)), sha384Impl(alCat(xorConstBytes(kb, 54, 0, 128, strbufNew(128)), msg))))
}

// Expand Ed25519 secret: returns (cons scalar prefix).
func edExpandSecret(seed string) struct{ Head string; Tail string } {
	h := sha512Impl(seed)
	aBytes := alSub(h, 0, 32)
	b0 := (alAt(aBytes, 0) & 248)
	b31 := ((alAt(aBytes, 31) & 63) | 64)
	a := alCat(bytesByte(b0), alSub(aBytes, 1, 31), bytesByte(b31))
	return struct{ Head string; Tail string }{Head: a, Tail: alSub(h, 32, 64)}
}

// Reduce the 64-byte little-endian hash modulo the group order with the constant-time fixed-limb
// crypto_scalar25519 reduction (no BigInt or decimal-string conversion of secret nonces).
func edHashToScalar(h string) string {
	return edReduce64Ct(h)
}

// Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
// it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
type P256Point struct {
	X string
	Y string
	Z string
}

func makeP256point(x string, y string, z string) P256Point {
	return P256Point{X: x, Y: y, Z: z}
}

// Return the P-256 identity point.
// local
func p256Infinity() P256Point {
	return makeP256point("0", "1", "0")
}

// Double a Jacobian point using the a=-3 formulas from SEC 1.
// local
func p256Double(p P256Point) P256Point {
	y := alInt(p256pointY(p))
	z := alInt(p256pointZ(p))
	if ((z == 0) || (y == 0)) {
		return p256Infinity()
	} else {
		pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
		x := alInt(p256pointX(p))
		yy := alMod((y * y), pp)
		yyyy := alMod((yy * yy), pp)
		zz := alMod((z * z), pp)
		s := alMod((4 * (x * yy)), pp)
		m := alMod((3 * (alMod((x - zz), pp) * alMod((x + zz), pp))), pp)
		nx := alMod(((m * m) - (2 * s)), pp)
		ny := alMod(((m * alMod((s - nx), pp)) - (8 * yyyy)), pp)
		nz := alMod((2 * (y * z)), pp)
		return makeP256point(alStr(nx), alStr(ny), alStr(nz))
	}
}

// Add two Jacobian points, handling identity, equality and opposite points explicitly.
// local
func p256Add(p P256Point, q P256Point) P256Point {
	pz := alInt(p256pointZ(p))
	qz := alInt(p256pointZ(q))
	if (pz == 0) {
		return q
	} else if (qz == 0) {
		return p
	} else {
		pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
		z1z1 := alMod((pz * pz), pp)
		z2z2 := alMod((qz * qz), pp)
		u1 := alMod((alInt(p256pointX(p)) * z2z2), pp)
		u2 := alMod((alInt(p256pointX(q)) * z1z1), pp)
		s1 := alMod((alInt(p256pointY(p)) * (qz * z2z2)), pp)
		s2 := alMod((alInt(p256pointY(q)) * (pz * z1z1)), pp)
		if (u1 == u2) {
			if (s1 == s2) {
				return p256Double(p)
			} else {
				return p256Infinity()
			}
		} else {
			h := alMod((u2 - u1), pp)
			r_2 := alMod((s2 - s1), pp)
			hh := alMod((h * h), pp)
			hhh := alMod((h * hh), pp)
			v := alMod((u1 * hh), pp)
			nx := alMod((((r_2 * r_2) - hhh) - (2 * v)), pp)
			ny := alMod(((r_2 * alMod((v - nx), pp)) - (s1 * hhh)), pp)
			nz := alMod((h * (pz * qz)), pp)
			return makeP256point(alStr(nx), alStr(ny), alStr(nz))
		}
	}
}

// Multiply a public P-256 point with double-and-add using a serialized scalar.
// local
func p256MulLoop(kStr string, p P256Point, acc P256Point) P256Point {
	k := alInt(kStr)
	if (k == 0) {
		return acc
	} else {
		return p256MulLoop(
			alStr(alDiv(k, 2)),
			p256Double(p),
			func() any { if (alMod(k, 2) == 1) { return p256Add(acc, p) }; return acc }(),
		)
	}
}

// Convert a non-infinity Jacobian x coordinate to serialized affine form.
// local
func p256AffineX(p P256Point) string {
	pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
	zi := x509c.modPow(alMod(alInt(p256pointZ(p)), pp), (pp - 2), pp)
	zi2 := alMod((zi * zi), pp)
	return alStr(alMod((alInt(p256pointX(p)) * zi2), pp))
}

// Validate and decode an uncompressed SEC1 P-256 public point.
func p256DecodePublic(wire string) *P256Point {
	if ((!(alLen(wire) == 65)) || (!(alAt(wire, 0) == 4))) {
		return nil
	} else {
		pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
		x := x509c.bytesToUint(alSub(wire, 1, 33))
		y := x509c.bytesToUint(alSub(wire, 33, 65))
		if ((x >= pp) ||
			(y >= pp) ||
			(!(alMod((y * y), pp) == alMod(((((x * x) * x) - (3 * x)) + alBigInt("41058363725152142129326129780047268409114441015993725554835256314039467401291")), pp)))) {
			return nil
		} else {
			return makeP256point(alStr(x), alStr(y), "1")
		}
	}
}

// Parse one canonical positive DER INTEGER and return its value and next offset.
// local
func derPositiveInteger(s string, off int64, end int64) *struct{ Head string; Tail int64 } {
	if ((alWrap((off + 2)) > end) || (!(alAt(s, off) == 2))) {
		return nil
	} else {
		n := alAt(s, alWrap((off + 1)))
		start := alWrap((off + 2))
		next := alWrap((start + n))
		if ((n == 0) ||
			(n >= 128) ||
			(next > end) ||
			(!((alAt(s, start) & 128) == 0)) ||
			((n > 1) && (alAt(s, start) == 0) && ((alAt(s, alWrap((start + 1))) & 128) == 0))) {
			return nil
		} else {
			return alCons(alStr(x509c.bytesToUint(alSub(s, start, next))), next)
		}
	}
}

// Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
// local
func ecdsaDerRs(sig string) *struct{ Head string; Tail string } {
	if ((alLen(sig) < 6) ||
		(!(alAt(sig, 0) == 48)) ||
		(!(alAt(sig, 1) == alWrap((alLen(sig) - 2)))) ||
		(alLen(sig) >= 128)) {
		return nil
	} else {
		r_2 := derPositiveInteger(sig, 2, alLen(sig))
		if (r_2 == nil) {
			return nil
		} else {
			s := derPositiveInteger(sig, alTail(r_2), alLen(sig))
			if ((s == nil) || (!(alTail(s) == alLen(sig)))) {
				return nil
			} else {
				return alCons(alHead(r_2), alHead(s))
			}
		}
	}
}

// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
func ecdsaP256VerifyImpl(publicKey string, msg string, signature string) bool {
	q := p256DecodePublic(publicKey)
	rs := ecdsaDerRs(signature)
	if ((q == nil) || (rs == nil)) {
		return nil
	} else {
		pn := alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369")
		r_2 := alInt(alHead(rs))
		s := alInt(alTail(rs))
		if ((r_2 <= 0) || (r_2 >= pn) || (s <= 0) || (s >= pn)) {
			return nil
		} else {
			w := x509c.modPow(alMod(s, pn), (pn - 2), pn)
			z := x509c.bytesToUint(sha256(msg))
			u1 := alMod((z * w), pn)
			u2 := alMod((r_2 * w), pn)
			g := makeP256point(
				"48439561293906451759052585252797914202762949526041747995844080717082404635286",
				"36134250956749795798585127919587881956611106672985015071877198253568414405109",
				"1",
			)
			rpoint := p256Add(p256MulLoop(alStr(u1), g, p256Infinity()), p256MulLoop(alStr(u2), q, p256Infinity()))
			return ((!(alInt(p256pointZ(rpoint)) == 0)) && (alMod(alInt(p256AffineX(rpoint)), pn) == r_2))
		}
	}
}

// A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n, checked branch-free on fixed
// radix-2^52 limbs by x509_crypto (no BigInt conversion of the secret; only the accept bit is released).
func p256ScalarOk(d string) bool {
	return x509c.p256ScalarOkP(d)
}

// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range,
// with the constant-time fixed-window Montgomery ladder of x509_crypto.
func ecdsaP256PublicKeyImpl(privateKey string) *string {
	_ = x509c.p256PublicKey(privateKey)
	if false {
		return pub
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
}

// Minimal positive DER INTEGER for a 32-byte unsigned big-endian public value (zero bytes stripped from i).
// local
func derUint32Bytes(v string, i int64) string {
	if ((i < 31) && (alAt(v, i) == 0)) {
		return derUint32Bytes(v, alWrap((i + 1)))
	} else if (alAt(v, i) >= 128) {
		return derWrap(2, alCat(bytesByte(0), alSub(v, i, 32)))
	} else {
		return derWrap(2, alSub(v, i, 32))
	}
}

// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key outside
// 1 <= d < n. The secret scalars d, k, k^-1 and s stay in x509_crypto fixed-limb Montgomery arithmetic.
func ecdsaP256SignImpl(privateKey string, msg string) *string {
	_ = x509c.p256Sign(privateKey, msg)
	if false {
		return derSeq(alCat(derUint32Bytes(alHead(rs), 0), derUint32Bytes(alTail(rs), 0)))
	}
	if false {
		return nil
	}
	panic("non-exhaustive")
}

// Expand RFC 8017 MGF1 blocks (hl=32 SHA-256 or hl=48 SHA-384) into an exact-sized affine strbuf (zero sub interning).
// local
// !unique: sb: !strbuf
func mgf1Loop(hl int64, seed string, maskLen int64, done int64, counter int64, sb Strbuf) string {
	if (done >= maskLen) {
		return strbufToStr(sb)
	} else {
		var mb Strbuf = strbufNew(alWrap((alLen(seed) + 4))) // !unique
		var mb_2 Strbuf = strbufPushStrBang(mb, seed) // !unique
		var mb_3 Strbuf = strbufPushByteBang(mb_2, (alShr(counter, 24) & 255)) // !unique
		var mb_4 Strbuf = strbufPushByteBang(mb_3, (alShr(counter, 16) & 255)) // !unique
		var mb_5 Strbuf = strbufPushByteBang(mb_4, (alShr(counter, 8) & 255)) // !unique
		var mb_6 Strbuf = strbufPushByteBang(mb_5, (counter & 255)) // !unique
		block := tlsHash(hl, strbufToStr(mb_6))
		rem := alWrap((maskLen - done))
		if (rem >= hl) {
			var sb1 Strbuf = strbufPushStrBang(sb, block) // !unique
			return mgf1Loop(hl, seed, maskLen, alWrap((done + hl)), alWrap((counter + 1)), sb1)
		} else {
			var sb1 Strbuf = strbufPushSliceBang(sb, block, 0, rem) // !unique
			return strbufToStr(sb1)
		}
	}
}

// RFC 8017 MGF1 using SHA-256 (hl=32) or SHA-384 (hl=48) with exact pre-sized strbuf output.
func mgf1H(hl int64, seed string, maskLen int64) string {
	if (!((hl == 32) || (hl == 48))) {
		panic("Invalid MGF1 hash length")
	} else if ((maskLen < 0) || (maskLen > alWrap((4294967296 * hl)))) {
		panic("Invalid MGF1 mask length")
	} else if (maskLen == 0) {
		return ""
	} else {
		return mgf1Loop(hl, seed, maskLen, 0, 0, strbufNew(maskLen))
	}
}

// MGF1 with SHA-256.
func mgf1Sha256(seed string, maskLen int64) string {
	return mgf1H(32, seed, maskLen)
}

// Require a run of zero bytes followed by the PSS 0x01 delimiter.
// local
func pssDbPrefixOk(db string, i int64, one int64) bool {
	if (i == one) {
		return (alAt(db, i) == 1)
	} else if (!(alAt(db, i) == 0)) {
		return nil
	} else {
		return pssDbPrefixOk(db, alWrap((i + 1)), one)
	}
}

// Recover a fixed-width RSA encoded message using binary BigInt arithmetic after checking lengths up front.
// local
func rsaRecover(modulus string, exponent int64, signature string) *string {
	k := alLen(modulus)
	if ((k < 256) ||
		(k > 512) ||
		(!(alLen(signature) == k)) ||
		(exponent <= 1) ||
		((exponent & 1) == 0) ||
		(!((alAt(modulus, 0) & 128) == 128)) ||
		((alAt(modulus, alWrap((k - 1))) & 1) == 0)) {
		return nil
	} else {
		n := x509c.bytesToUint(modulus)
		s := x509c.bytesToUint(signature)
		if ((s >= n) || (n == 0)) {
			return nil
		} else {
			_ = x509c.uintToBytesBe(x509c.modPow(s, exponent, n), k)
			if false {
				return b
			}
			if false {
				return nil
			}
			panic("non-exhaustive")
		}
	}
}

// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
func rsaPssSha256VerifyImpl(modulus string, exponent int64, msg string, signature string) bool {
	em := rsaRecover(modulus, exponent, signature)
	if (em == nil) {
		return nil
	} else {
		emLen := alLen(em)
		emBits := alWrap((alWrap((emLen * 8)) - 1))
		unused := alWrap((alWrap((emLen * 8)) - emBits))
		dbLen := alWrap((emLen - 33))
		if ((dbLen <= 32) || (unused < 1) || (unused > 8) || (!(alAt(em, alWrap((emLen - 1))) == 188))) {
			return nil
		} else {
			masked := alSub(em, 0, dbLen)
			h := alSub(em, dbLen, alWrap((emLen - 1)))
			mask := mgf1Sha256(h, dbLen)
			db0 := bytesXor(masked, mask)
			topMask := alShr(255, unused)
			db := alCat(bytesByte((alAt(db0, 0) & topMask)), alSub(db0, 1, dbLen))
			one := alWrap((dbLen - 33))
			salt := alSub(db, alWrap((dbLen - 32)), dbLen)
			hp := sha256(alCat(zeroBytes(8), sha256(msg), salt))
			return (((alAt(masked, 0) & (topMask ^ 255)) == 0) &&
				alTruthy(pssDbPrefixOk(db, 0, one)) &&
				alTruthy(bytesCtEq(h, hp)))
		}
	}
}

// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
func rsaPkcs1Sha256VerifyImpl(modulus string, exponent int64, msg string, signature string) bool {
	em := rsaRecover(modulus, exponent, signature)
	prefix := alCat(bytesByte(48), bytesByte(49), bytesByte(48), bytesByte(13), bytesByte(6), bytesByte(9), bytesByte(96), bytesByte(134), bytesByte(72), bytesByte(1), bytesByte(101), bytesByte(3), bytesByte(4), bytesByte(2), bytesByte(1), bytesByte(5), bytesByte(0), bytesByte(4), bytesByte(32))
	if (em == nil) {
		return nil
	} else {
		tail := alCat(prefix, sha256(msg))
		sep := alWrap((alLen(em) - alLen(tail)))
		psEnd := alWrap((sep - 1))
		return ((psEnd >= 10) &&
			(alAt(em, 0) == 0) &&
			(alAt(em, 1) == 1) &&
			alTruthy(rsaPkcsPaddingOk(em, 2, psEnd)) &&
			(alAt(em, psEnd) == 0) &&
			alTruthy(bytesCtEq(alSub(em, sep, alLen(em)), tail)))
	}
}

// Check every PKCS1 v1.5 padding byte is 0xff.
// local
func rsaPkcsPaddingOk(em string, i int64, end int64) bool {
	return ((i >= end) || ((alAt(em, i) == 255) && alTruthy(rsaPkcsPaddingOk(em, alWrap((i + 1)), end))))
}

// DER encode length.
// local
func derLength(n int64) string {
	if (n < 128) {
		return bytesByte(n)
	} else if (n < 256) {
		return alCat(bytesByte(129), bytesByte(n))
	} else {
		return alCat(bytesByte(130), bytesU16Be(n))
	}
}

// DER wrap content with tag.
func derWrap(tag int64, content string) string {
	return alCat(bytesByte(tag), derLength(alLen(content)), content)
}

// DER SEQUENCE.
func derSeq(content string) string {
	return derWrap(48, content)
}

// DER BIT STRING with 0 unused bits.
func derBitstring(content string) string {
	return derWrap(3, alCat(bytesByte(0), content))
}

// Ed25519 OID: 1.3.101.112.
func ed25519Oid() string {
	return alCat(bytesByte(6), bytesByte(3), bytesByte(43), bytesByte(101), bytesByte(112))
}

