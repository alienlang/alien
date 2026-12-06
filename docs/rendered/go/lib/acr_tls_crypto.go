// [Alien pure view (go) | 112 fns, 2 structs | 2 effectful]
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
func alVecRef(v any, i int64) any { return alAt(v, i) }
func alVecFromList(xs any) []any {
	if s, ok := xs.([]any); ok {
		out := make([]any, len(s))
		copy(out, s)
		return out
	}
	var out []any
	for p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {
		out = append(out, p.Head)
		xs = p.Tail
	}
	return out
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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case float64:
		return int64(v)
	default:
		return 0
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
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
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// module acr_tls_crypto

// export: bytes-ct-eq, ascii-lower-byte, random32, bytes-xor, bytes-u16-be, bytes-u24-be, bytes-u32-be, word64, make-word64, word64-hi, word64-lo, word64-be, u16-be-at, u24-be-at, decimal-to-le32, le32-decimal, u32, zero-bytes, field, fp-small, fp-load, fp-to-bytes, fp-eq, fp-select-limb, scalar-bit, x25519-clamp-scalar, tls-cipher-key-len, hkdf-extract-impl, hkdf-expand-impl, hkdf-expand-label-impl, derive-secret-impl, zero-key, tls13-derive-hs-secrets, tls13-derive-app-secrets, tls13-finished-verify, word64-add, sha512-impl, ed-d2, ed-d, ed-by, ed-sqrt-minus-one, ed-bx, ed-identity, ed-table-store, ed-table-entry, ed-expand-secret, ed-hash-to-scalar, p256-decode-public, ecdsa-p256-verify-impl, p256-scalar-ok, ecdsa-p256-public-key-impl, ecdsa-p256-sign-impl, rsa-pss-sha256-verify-impl, rsa-pkcs1-sha256-verify-impl, der-wrap, der-seq, der-bitstring, ed25519-oid, p256point

// import acr_net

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

// Read a fresh Linux CSPRNG UUID; do not substitute a predictable fallback on failure.
// local
// !caps: !fs-ro
func randomUuid() string {
	u := readFile("/proc/sys/kernel/random/uuid")
	if (alLen(u) == 37) {
		return u
	} else {
		panic("Could not read kernel random UUID")
	}
}

// Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits.
// !caps: !fs-ro
func random32() string {
	return sha256(alCat(randomUuid(), randomUuid(), randomUuid()))
}

// XOR equal-length byte strings from end to front to produce a forward byte list.
// local
func bytesXorLoop(a string, b string, i int64, acc []string) string {
	if (i < 0) {
		return bytesConcat(acc)
	} else {
		return bytesXorLoop(a, b, alWrap((i - 1)), alCons(bytesByte((alAt(a, i) ^ alAt(b, i))), acc))
	}
}

// XOR equal-length byte strings for the per-record nonce.
func bytesXor(a string, b string) string {
	return bytesXorLoop(a, b, alWrap((alLen(a) - 1)), nil)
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
	return (alWrap(alShl(alAt(s, i), 8)) | alAt(s, alWrap((i + 1))))
}

// Read 24-bit big-endian from string.
func u24BeAt(s string, i int64) int64 {
	return (alWrap(alShl(alAt(s, i), 16)) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 8)) | alAt(s, alWrap((i + 2)))))
}

// Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
// local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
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

// Build n zero bytes eight at a time; private so its recursion skips the exported entry checks.
// local
func zeroBytesRun(n int64) string {
	if (n <= 8) {
		return alSub(bytesU64(0), 0, n)
	} else {
		return alCat(bytesU64(0), zeroBytesRun(alWrap((n - 8))))
	}
}

// Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
func zeroBytes(n int64) string {
	return zeroBytesRun(n)
}

// Ten limbs in radix 2^25.5 (26 bits for even limbs, 25 for odd) span exactly 255 bits; 2^255 folds to 19
// modulo p. Limbs are kept nonnegative.
type Field = []int64 /* len=10 */

// Build the public field constants smaller than one limb.
func fpSmall(x int64) Field {
	return alPut(i64VecMake(10, 0), 0, x)
}

// Bit width of limb i.
// local
func fpWidth(i int64) int64 {
	if ((i & 1) == 0) {
		return 26
	} else {
		return 25
	}
}

// Load little-endian bytes into limbs i.. through a bit accumulator (always under 34 bits), ignoring bit 255.
// local
func fpLoadBits(s string, b int64, acc int64, nbits int64, i int64, v []int64 /* len=10 */) Field {
	if (i == 10) {
		return v
	} else if (nbits >= fpWidth(i)) {
		var v_2 []int64 /* len=10 */ = alPut(v, i, (acc & alWrap((alWrap(alShl(1, fpWidth(i))) - 1))))
		return fpLoadBits(s, b, alShr(acc, fpWidth(i)), alWrap((nbits - fpWidth(i))), alWrap((i + 1)), v_2)
	} else {
		return fpLoadBits(
			s,
			alWrap((b + 1)),
			(acc | alWrap(alShl(alAt(s, b), nbits))),
			alWrap((nbits + 8)),
			i,
			v,
		)
	}
}

// Load a 32-byte little-endian field element, ignoring bit 255.
func fpLoad(s string) Field {
	return fpLoadBits(s, 0, 0, 0, 0, i64VecMake(10, 0))
}

// Copy limbs i.. of a into the unique vector v.
// local
func fpCopy(a Field, v []int64 /* len=10 */, i int64) []int64 /* len=10 */ {
	if (i == 10) {
		return v
	} else {
		var v_2 []int64 /* len=10 */ = alPut(v, i, alVecRef(a, i))
		return fpCopy(a, v_2, alWrap((i + 1)))
	}
}

// One carry pass from limb i with incoming carry c, masking each limb to its width; the carry out of limb 9 is
// added back to limb 0 times fold (19, or 0 to drop bit 255).
// local
func fpNormPass(v []int64 /* len=10 */, i int64, c int64, fold int64) []int64 /* len=10 */ {
	if (i == 10) {
		x := alWrap((alVecRef(v, 0) + alWrap((c * fold))))
		var v_2 []int64 /* len=10 */ = alPut(v, 0, x)
		return v_2
	} else {
		x := alWrap((alVecRef(v, i) + c))
		var v_2 []int64 /* len=10 */ = alPut(v, i, (x & alWrap((alWrap(alShl(1, fpWidth(i))) - 1))))
		return fpNormPass(v_2, alWrap((i + 1)), alShr(x, fpWidth(i)), fold)
	}
}

// Two carry passes bring a reduced element (every limb within its width except limb 1, below 2^25 + 2^13) into
// [0, 2^255) with every limb within its width.
// local
func fpNormalize(a Field) Field {
	var v []int64 /* len=10 */ = fpNormPass(fpCopy(a, i64VecMake(10, 0), 0), 0, 0, 19)
	return fpNormPass(v, 0, 0, 19)
}

// Carry out of limb 9 when 19 is added to normalized limbs: 1 exactly when the value is at least p.
// local
func fpGeP(v Field, i int64, c int64) int64 {
	if (i == 10) {
		return c
	} else {
		return fpGeP(v, alWrap((i + 1)), alShr(alWrap((alVecRef(v, i) + c)), fpWidth(i)))
	}
}

// Pack normalized limbs i.. into little-endian bytes through a bit accumulator (always under 34 bits).
// local
func fpPack(v Field, i int64, acc int64, nbits int64, out []string) string {
	if (nbits >= 8) {
		return fpPack(v, i, alShr(acc, 8), alWrap((nbits - 8)), alCons(bytesByte((acc & 255)), out))
	} else if (i == 10) {
		return bytesConcat(reverse(alCons(bytesByte(acc), out)))
	} else {
		return fpPack(
			v,
			alWrap((i + 1)),
			(acc | alWrap(alShl(alVecRef(v, i), nbits))),
			alWrap((nbits + fpWidth(i))),
			out,
		)
	}
}

// Canonical 32-byte encoding without data-dependent branches: after normalizing into [0, 2^255), p is subtracted
// (add 19, drop bit 255) exactly when the value is at least p.
func fpToBytes(a Field) string {
	n := fpNormalize(a)
	x0 := alWrap((alVecRef(n, 0) + alWrap((19 * fpGeP(n, 0, 19)))))
	var v []int64 /* len=10 */ = fpCopy(n, i64VecMake(10, 0), 0)
	var v_2 []int64 /* len=10 */ = alPut(v, 0, x0)
	return fpPack(fpNormPass(v_2, 0, 0, 0), 0, 0, 0, nil)
}

// Public curve-point validation compares canonical field encodings.
func fpEq(a Field, b Field) bool {
	return alEqual(fpToBytes(a), fpToBytes(b))
}

// One limb of a masked coordinate selection.
func fpSelectLimb(a Field, b Field, mask int64, i int64) int64 {
	x := alVecRef(a, i)
	return (x ^ (mask & (x ^ alVecRef(b, i))))
}

// Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt.
func scalarBit(s string, i int64) int64 {
	return (alShr(alAt(s, alShr(i, 3)), (i & 7)) & 1)
}

// Clear the low three bits and top bit, then set bit 254 (RFC 7748).
func x25519ClampScalar(k string) string {
	return alCat(bytesByte((alAt(k, 0) & 248)), alSub(k, 1, 31), bytesByte(((alAt(k, 31) & 127) | 64)))
}

// AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32.
func tlsCipherKeyLen(cipher int64) int64 {
	if (cipher == 4865) {
		return 16
	} else {
		return 32
	}
}

// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
func hkdfExtractImpl(salt string, ikm string) string {
	return hmacSha256(salt, ikm)
}

// Derive HKDF blocks with a one-byte counter that terminates before it can wrap.
// local
func hkdfExpandLoop(prk string, info string, n int64, i int64, prev string, acc string) string {
	if (alLen(acc) >= n) {
		return alSub(acc, 0, n)
	} else {
		block := hmacSha256(prk, alCat(prev, info, bytesByte(i)))
		return hkdfExpandLoop(prk, info, n, alWrap((i + 1)), block, alCat(acc, block))
	}
}

// Expand up to 255 SHA-256 blocks as required by RFC 5869.
func hkdfExpandImpl(prk string, info string, length int64) string {
	if ((length < 0) || (length > 8160)) {
		panic("Invalid HKDF output length")
	} else {
		return hkdfExpandLoop(prk, info, length, 1, "", "")
	}
}

// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
func hkdfExpandLabelImpl(secret string, label string, context string, length int64) string {
	tlsLabel := alCat("tls13 ", label)
	if (alEqual(label, "") ||
		(alLen(tlsLabel) > 255) ||
		(alLen(context) > 255) ||
		(length < 0) ||
		(length > 8160)) {
		panic("Invalid TLS HKDF label or length")
	} else {
		return hkdfExpandImpl(
			secret,
			alCat(bytesU16Be(length), bytesByte(alLen(tlsLabel)), tlsLabel, bytesByte(alLen(context)), context),
			length,
		)
	}
}

// Derive-Secret for TLS 1.3 key schedule.
func deriveSecretImpl(secret string, label string, messages string) string {
	return hkdfExpandLabelImpl(secret, label, sha256(messages), 32)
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
	return map[any]any{
		alSym("hs-secret"): hsSecret,
		alSym("c-hs"): cHs,
		alSym("s-hs"): sHs,
		alSym("c-key"): cKey,
		alSym("c-iv"): cIv,
		alSym("s-key"): sKey,
		alSym("s-iv"): sIv,
	}
}

// Derive TLS 1.3 application secrets from the hash through server Finished, with suite key-len.
func tls13DeriveAppSecrets(hsSecret string, fullHash string, keyLen int64) map[AlSym]string {
	derived := deriveSecretImpl(hsSecret, "derived", "")
	master := hkdfExtractImpl(derived, zeroKey())
	cAp := hkdfExpandLabelImpl(master, "c ap traffic", fullHash, 32)
	sAp := hkdfExpandLabelImpl(master, "s ap traffic", fullHash, 32)
	cKey := hkdfExpandLabelImpl(cAp, "key", "", keyLen)
	cIv := hkdfExpandLabelImpl(cAp, "iv", "", 12)
	sKey := hkdfExpandLabelImpl(sAp, "key", "", keyLen)
	sIv := hkdfExpandLabelImpl(sAp, "iv", "", 12)
	return map[any]any{
		alSym("c-key"): cKey,
		alSym("c-iv"): cIv,
		alSym("s-key"): sKey,
		alSym("s-iv"): sIv,
		alSym("c-ap"): cAp,
		alSym("s-ap"): sAp,
	}
}

// Compute finished verify data.
func tls13FinishedVerify(baseKey string, th string) string {
	fk := hkdfExpandLabelImpl(baseKey, "finished", "", 32)
	return hmacSha256(fk, th)
}

// Add two SHA-512 words, propagating the low-lane carry before truncating.
func word64Add(a Word64, b Word64) Word64 {
	lo := alWrap((word64Lo(a) + word64Lo(b)))
	return makeWord64(u32(alWrap((alWrap((word64Hi(a) + word64Hi(b))) + alShr(lo, 32)))), u32(lo))
}

// Rotate right across the two lanes; SHA-512 never requests a multiple of 32.
// local
func word64Rotr(v Word64, n int64) Word64 {
	lo := word64Lo(v)
	hi := word64Hi(v)
	a := func() any { if (n < 32) { return hi }; return lo }()
	b := func() any { if (n < 32) { return lo }; return hi }()
	k := (n & 31)
	return makeWord64(
		u32((alShr(a, k) | alWrap(alShl(b, alWrap((32 - k)))))),
		u32((alShr(b, k) | alWrap(alShl(a, alWrap((32 - k)))))),
	)
}

// Shift by the public schedule count, which is always strictly between zero and 32.
// local
func word64Shr(v Word64, n int64) Word64 {
	return makeWord64(
		alShr(word64Hi(v), n),
		u32((alShr(word64Lo(v), n) | alWrap(alShl(word64Hi(v), alWrap((32 - n)))))),
	)
}

// XOR the three outputs of a SHA-512 sigma function without extra intermediate words.
// local
func word64Xor3(a Word64, b Word64, c Word64) Word64 {
	return makeWord64(
		((word64Hi(a) ^ word64Hi(b)) ^ word64Hi(c)),
		((word64Lo(a) ^ word64Lo(b)) ^ word64Lo(c)),
	)
}

// Select y or z bitwise with x as the per-lane mask.
// local
func choose32(x int64, y int64, z int64) int64 {
	return (z ^ (x & (y ^ z)))
}

// Apply SHA-512's choose operation independently to the two lanes.
// local
func sha512Ch(x Word64, y Word64, z Word64) Word64 {
	return makeWord64(
		choose32(word64Hi(x), word64Hi(y), word64Hi(z)),
		choose32(word64Lo(x), word64Lo(y), word64Lo(z)),
	)
}

// Take the majority of three bits in parallel across a lane.
// local
func majority32(x int64, y int64, z int64) int64 {
	return ((x & y) | ((x | y) & z))
}

// Apply SHA-512's majority operation independently to the two lanes.
// local
func sha512Maj(x Word64, y Word64, z Word64) Word64 {
	return makeWord64(
		majority32(word64Hi(x), word64Hi(y), word64Hi(z)),
		majority32(word64Lo(x), word64Lo(y), word64Lo(z)),
	)
}

// SHA-512 lowercase sigma0 combines shifts used by the message schedule.
// local
func sha512S0(x Word64) Word64 {
	return word64Xor3(word64Rotr(x, 1), word64Rotr(x, 8), word64Shr(x, 7))
}

// SHA-512 lowercase sigma1 combines shifts used by the message schedule.
// local
func sha512S1(x Word64) Word64 {
	return word64Xor3(word64Rotr(x, 19), word64Rotr(x, 61), word64Shr(x, 6))
}

// SHA-512 uppercase Sigma0 mixes the a lane of the compressor.
// local
func sha512CapS0(x Word64) Word64 {
	return word64Xor3(word64Rotr(x, 28), word64Rotr(x, 34), word64Rotr(x, 39))
}

// SHA-512 uppercase Sigma1 mixes the e lane of the compressor.
// local
func sha512CapS1(x Word64) Word64 {
	return word64Xor3(word64Rotr(x, 14), word64Rotr(x, 18), word64Rotr(x, 41))
}

// Read a 32-bit word in SHA-512's big-endian wire order.
// local
func u32BeAt(s string, i int64) int64 {
	return (alWrap(alShl(u16BeAt(s, i), 16)) | u16BeAt(s, alWrap((i + 2))))
}

// Read a full packed word without needing an unsigned integer type.
// local
func getU64Be(s string, i int64) Word64 {
	return makeWord64(u32BeAt(s, i), u32BeAt(s, alWrap((i + 4))))
}

// SHA-512 round constants.
// local
func sha512K() []Word64 /* len=80 */ {
	return []any{
		makeWord64(1116352408, 3609767458),
		makeWord64(1899447441, 602891725),
		makeWord64(3049323471, 3964484399),
		makeWord64(3921009573, 2173295548),
		makeWord64(961987163, 4081628472),
		makeWord64(1508970993, 3053834265),
		makeWord64(2453635748, 2937671579),
		makeWord64(2870763221, 3664609560),
		makeWord64(3624381080, 2734883394),
		makeWord64(310598401, 1164996542),
		makeWord64(607225278, 1323610764),
		makeWord64(1426881987, 3590304994),
		makeWord64(1925078388, 4068182383),
		makeWord64(2162078206, 991336113),
		makeWord64(2614888103, 633803317),
		makeWord64(3248222580, 3479774868),
		makeWord64(3835390401, 2666613458),
		makeWord64(4022224774, 944711139),
		makeWord64(264347078, 2341262773),
		makeWord64(604807628, 2007800933),
		makeWord64(770255983, 1495990901),
		makeWord64(1249150122, 1856431235),
		makeWord64(1555081692, 3175218132),
		makeWord64(1996064986, 2198950837),
		makeWord64(2554220882, 3999719339),
		makeWord64(2821834349, 766784016),
		makeWord64(2952996808, 2566594879),
		makeWord64(3210313671, 3203337956),
		makeWord64(3336571891, 1034457026),
		makeWord64(3584528711, 2466948901),
		makeWord64(113926993, 3758326383),
		makeWord64(338241895, 168717936),
		makeWord64(666307205, 1188179964),
		makeWord64(773529912, 1546045734),
		makeWord64(1294757372, 1522805485),
		makeWord64(1396182291, 2643833823),
		makeWord64(1695183700, 2343527390),
		makeWord64(1986661051, 1014477480),
		makeWord64(2177026350, 1206759142),
		makeWord64(2456956037, 344077627),
		makeWord64(2730485921, 1290863460),
		makeWord64(2820302411, 3158454273),
		makeWord64(3259730800, 3505952657),
		makeWord64(3345764771, 106217008),
		makeWord64(3516065817, 3606008344),
		makeWord64(3600352804, 1432725776),
		makeWord64(4094571909, 1467031594),
		makeWord64(275423344, 851169720),
		makeWord64(430227734, 3100823752),
		makeWord64(506948616, 1363258195),
		makeWord64(659060556, 3750685593),
		makeWord64(883997877, 3785050280),
		makeWord64(958139571, 3318307427),
		makeWord64(1322822218, 3812723403),
		makeWord64(1537002063, 2003034995),
		makeWord64(1747873779, 3602036899),
		makeWord64(1955562222, 1575990012),
		makeWord64(2024104815, 1125592928),
		makeWord64(2227730452, 2716904306),
		makeWord64(2361852424, 442776044),
		makeWord64(2428436474, 593698344),
		makeWord64(2756734187, 3733110249),
		makeWord64(3204031479, 2999351573),
		makeWord64(3329325298, 3815920427),
		makeWord64(3391569614, 3928383900),
		makeWord64(3515267271, 566280711),
		makeWord64(3940187606, 3454069534),
		makeWord64(4118630271, 4000239992),
		makeWord64(116418474, 1914138554),
		makeWord64(174292421, 2731055270),
		makeWord64(289380356, 3203993006),
		makeWord64(460393269, 320620315),
		makeWord64(685471733, 587496836),
		makeWord64(852142971, 1086792851),
		makeWord64(1017036298, 365543100),
		makeWord64(1126000580, 2618297676),
		makeWord64(1288033470, 3409855158),
		makeWord64(1501505948, 4234509866),
		makeWord64(1607167915, 987167468),
		makeWord64(1816402316, 1246189591),
	}
}

// SHA-512 initial hash values.
// local
func sha512H0() []Word64 /* len=8 */ {
	return []any{
		makeWord64(1779033703, 4089235720),
		makeWord64(3144134277, 2227873595),
		makeWord64(1013904242, 4271175723),
		makeWord64(2773480762, 1595750129),
		makeWord64(1359893119, 2917565137),
		makeWord64(2600822924, 725511199),
		makeWord64(528734635, 4215389547),
		makeWord64(1541459225, 327033209),
	}
}

// Pad message for SHA-512.
// local
func sha512Pad(msg string) string {
	ml := alLen(msg)
	mlBits := (ml * 8)
	padded := alCat(msg, bytesByte(128))
	pl := alLen(padded)
	rem := alMod(pl, 128)
	zerosNeeded := func() any { if (alInt(rem) > 112) { return alWrap((240 - alInt(rem))) }; return alWrap((112 - alInt(rem))) }()
	padded_2 := alCat(padded, zeroBytes(zerosNeeded))
	padded_3 := alCat(padded_2, bytesU64(0), bytesU32Be(alDiv(mlBits, 4294967296)), bytesU32Be(alMod(mlBits, 4294967296)))
	return padded_3
}

// Fill the 80-word message schedule, with the first 16 words loaded from the block.
// local
func sha512Schedule(msg string, off int64, i int64, w []Word64 /* len=80 */) []Word64 /* len=80 */ {
	if (i == 80) {
		return w
	} else {
		x := func() any {
			if (i < 16) {
				return getU64Be(msg, alWrap((off + alWrap((i * 8)))))
			} else {
				return word64Add(
					word64Add(sha512S1(alAt(w, alWrap((i - 2)))), alAt(w, alWrap((i - 7)))),
					word64Add(sha512S0(alAt(w, alWrap((i - 15)))), alAt(w, alWrap((i - 16)))),
				)
			}
		}()
		return sha512Schedule(msg, off, alWrap((i + 1)), alPut(w, i, x))
	}
}

// Compress 80 rounds, then add the chaining state modulo 2^64.
// local
func sha512Rounds(k []Word64 /* len=80 */, w []Word64 /* len=80 */, h []Word64 /* len=8 */, i int64, a Word64, b Word64, c Word64, d Word64, e Word64, f Word64, g Word64, hh Word64) []Word64 /* len=8 */ {
	if (i == 80) {
		return []any{
			word64Add(alAt(h, 0), a),
			word64Add(alAt(h, 1), b),
			word64Add(alAt(h, 2), c),
			word64Add(alAt(h, 3), d),
			word64Add(alAt(h, 4), e),
			word64Add(alAt(h, 5), f),
			word64Add(alAt(h, 6), g),
			word64Add(alAt(h, 7), hh),
		}
	} else {
		t1 := word64Add(
			word64Add(word64Add(hh, sha512CapS1(e)), sha512Ch(e, f, g)),
			word64Add(alAt(k, i), alAt(w, i)),
		)
		t2 := word64Add(sha512CapS0(a), sha512Maj(a, b, c))
		return sha512Rounds(k, w, h, alWrap((i + 1)), word64Add(t1, t2), a, b, c, word64Add(d, t1), e, f, g)
	}
}

// Walk SHA-512 blocks without copying a block or rebuilding round constants.
// local
func sha512Loop(msg string, off int64, k []Word64 /* len=80 */, h []Word64 /* len=8 */) string {
	if (off >= alLen(msg)) {
		return alCat(word64Be(alAt(h, 0)), word64Be(alAt(h, 1)), word64Be(alAt(h, 2)), word64Be(alAt(h, 3)), word64Be(alAt(h, 4)), word64Be(alAt(h, 5)), word64Be(alAt(h, 6)), word64Be(alAt(h, 7)))
	} else {
		z := makeWord64(0, 0)
		w := sha512Schedule(
			msg,
			off,
			0,
			[]any{
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
				z,
			},
		)
		return sha512Loop(
			msg,
			alWrap((off + 128)),
			k,
			sha512Rounds(
				k,
				w,
				h,
				0,
				alAt(h, 0),
				alAt(h, 1),
				alAt(h, 2),
				alAt(h, 3),
				alAt(h, 4),
				alAt(h, 5),
				alAt(h, 6),
				alAt(h, 7),
			),
		)
	}
}

// Compute the raw, 64-byte SHA-512 digest.
func sha512Impl(msg string) string {
	return sha512Loop(sha512Pad(msg), 0, sha512K(), sha512H0())
}

// Twice the Edwards constant, used in the extended-coordinate addition formula.
func edD2() Field {
	return alVecFromList([]any{
		45281625,
		27714825,
		36363642,
		13898781,
		229458,
		15978800,
		54557047,
		27058993,
		29715967,
		9444199,
	})
}

// Ed25519 curve constant d = -121665 / 121666 mod p.
func edD() Field {
	return alVecFromList([]any{
		56195235,
		13857412,
		51736253,
		6949390,
		114729,
		24766616,
		60832955,
		30306712,
		48412415,
		21499315,
	})
}

// Ed25519 base point y coordinate (4/5 mod p).
func edBy() Field {
	return alVecFromList([]any{
		40265304,
		26843545,
		13421772,
		20132659,
		26843545,
		6710886,
		53687091,
		13421772,
		40265318,
		26843545,
	})
}

// RFC 8032 square root of -1, used when the first root candidate has the opposite square.
func edSqrtMinusOne() Field {
	return alVecFromList([]any{
		34513072,
		25610706,
		9377949,
		3500415,
		12389472,
		33281959,
		41962654,
		31548777,
		326685,
		11406482,
	})
}

// Ed25519 base point x coordinate.
func edBx() Field {
	return alVecFromList([]any{
		52811034,
		25909283,
		16144682,
		17082669,
		27570973,
		30858332,
		40966398,
		8378388,
		20764389,
		8758491,
	})
}

// Ed25519 identity point.
func edIdentity() []Field {
	return []any{fpSmall(0), fpSmall(1), fpSmall(1), fpSmall(0)}
}

// Copy the four 10-limb coordinates of one point into its 40-limb slot of a flat table.
func edTableStore(tbl []int64 /* len=640 */, pt []Field, base int64, i int64) []int64 /* len=640 */ {
	if (i == 40) {
		return tbl
	} else {
		var tbl_2 []int64 /* len=640 */ = alPut(tbl, alWrap((base + i)), alVecRef(nth(alWrap(alDiv(i, 10)), pt), alMod(i, 10)))
		return edTableStore(tbl_2, pt, base, alWrap((i + 1)))
	}
}

// Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches.
// local
func edDigitMasks(digit int64, m []int64 /* len=16 */, j int64) []int64 /* len=16 */ {
	if (j == 16) {
		return m
	} else {
		var m_2 []int64 /* len=16 */ = alPut(m, j, alWrap((0 - (alShr(alWrap(((j ^ digit) - 1)), 8) & 1))))
		return edDigitMasks(digit, m_2, alWrap((j + 1)))
	}
}

// OR one limb of every table entry under its mask; all sixteen entries are read for every digit.
// local
func edTableLimb(tbl []int64 /* len=640 */, masks []int64 /* len=16 */, off int64, j int64, acc int64) int64 {
	if (j == 16) {
		return acc
	} else {
		return edTableLimb(
			tbl,
			masks,
			alWrap((off + 40)),
			alWrap((j + 1)),
			(acc | (alVecRef(masks, j) & alVecRef(tbl, off))),
		)
	}
}

// Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index.
// local
func edTableCoord(tbl []int64 /* len=640 */, masks *[]int64 /* len=16 */, digit int64, c int64, v []int64 /* len=10 */, i int64) Field {
	if (i == 10) {
		return v
	} else {
		off := alWrap((alWrap((c * 10)) + i))
		x := func() any { if (masks == nil) { return alVecRef(tbl, alWrap((alWrap((digit * 40)) + off))) }; return edTableLimb(tbl, masks, off, 0, 0) }()
		var v_2 []int64 /* len=10 */ = alPut(v, i, x)
		return edTableCoord(tbl, masks, digit, c, v_2, alWrap((i + 1)))
	}
}

// Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index.
func edTableEntry(tbl []int64 /* len=640 */, digit int64, secret bool) []Field {
	masks := func() any { if alTruthy(secret) { return edDigitMasks(digit, i64VecMake(16, 0), 0) }; return nil }()
	return []any{
		edTableCoord(tbl, masks, digit, 0, i64VecMake(10, 0), 0),
		edTableCoord(tbl, masks, digit, 1, i64VecMake(10, 0), 0),
		edTableCoord(tbl, masks, digit, 2, i64VecMake(10, 0), 0),
		edTableCoord(tbl, masks, digit, 3, i64VecMake(10, 0), 0),
	}
}

// Expand Ed25519 secret: returns (cons scalar prefix).
func edExpandSecret(seed string) struct{ Head string; Tail string } {
	h := sha512Impl(seed)
	aBytes := alSub(h, 0, 32)
	b0 := (alAt(aBytes, 0) & 248)
	b31 := ((alAt(aBytes, 31) & 63) | 64)
	a := alCat(bytesByte(b0), alSub(aBytes, 1, 31), bytesByte(b31))
	return alCons(a, alSub(h, 32, 64))
}

// Reduce the 64-byte little-endian hash modulo the group order.
func edHashToScalar(h string) string {
	return decimalToLe32(alStr(alMod((alInt(le32Decimal(alSub(h, 0, 32))) + (alBigInt("115792089237316195423570985008687907853269984665640564039457584007913129639936") * alInt(le32Decimal(alSub(h, 32, 64))))), alBigInt("7237005577332262213973186563042994240857116359379907606001950938285454250989"))))
}

// Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits.
// local
func decimalMulByteLoop(s string, i int64, carry int64, acc string) string {
	if (i < 0) {
		if (carry == 0) {
			return acc
		} else {
			return alCat(alStr(carry), acc)
		}
	} else {
		v := alWrap((alWrap((alWrap((alAt(s, i) - 48)) * 256)) + carry))
		digit := alMod(v, 10)
		return decimalMulByteLoop(
			s,
			alWrap((i - 1)),
			alWrap(alDiv(v, 10)),
			alCat(bytesByte(alWrap((48 + digit))), acc),
		)
	}
}

// Decode bytes to a decimal string so arbitrary integers never cross a typed boundary.
// local
func beToDecimalLoop(s string, i int64, v string) string {
	if (i >= alLen(s)) {
		return v
	} else {
		return beToDecimalLoop(
			s,
			alWrap((i + 1)),
			decimalMulByteLoop(v, alWrap((alLen(v) - 1)), alAt(s, i), ""),
		)
	}
}

// Emit fixed-width bytes while carrying the exact value as a decimal string.
// local
func intStringToBeLoop(v string, n int64, acc []string) string {
	if (n == 0) {
		return bytesConcat(acc)
	} else {
		number := alInt(v)
		return intStringToBeLoop(
			alStr(alDiv(number, 256)),
			alWrap((n - 1)),
			alCons(bytesByte(alInt(alMod(number, 256))), acc),
		)
	}
}

// Count significant bits while carrying the exact value as decimal text.
// local
func intBitLength(v string, n int64) int64 {
	number := alInt(v)
	if (number == 0) {
		return n
	} else {
		return intBitLength(alStr(alDiv(number, 2)), alWrap((n + 1)))
	}
}

// Binary modular exponentiation with exact state serialized across recursive calls.
// local
func modPowLoop(baseStr string, expStr string, mStr string, accStr string) string {
	base := alInt(baseStr)
	exp := alInt(expStr)
	m := alInt(mStr)
	acc := alInt(accStr)
	if (exp == 0) {
		return accStr
	} else {
		return modPowLoop(
			alStr(alMod((base * base), m)),
			alStr(alDiv(exp, 2)),
			mStr,
			alStr(func() any { if (alMod(exp, 2) == 1) { return alMod((acc * base), m) }; return acc }()),
		)
	}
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
			r := alMod((s2 - s1), pp)
			hh := alMod((h * h), pp)
			hhh := alMod((h * hh), pp)
			v := alMod((u1 * hh), pp)
			nx := alMod((((r * r) - hhh) - (2 * v)), pp)
			ny := alMod(((r * alMod((v - nx), pp)) - (s1 * hhh)), pp)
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
	zi := alInt(modPowLoop(alStr(alMod(alInt(p256pointZ(p)), pp)), alStr((pp - 2)), alStr(pp), "1"))
	zi2 := alMod((zi * zi), pp)
	return alStr(alMod((alInt(p256pointX(p)) * zi2), pp))
}

// Validate and decode an uncompressed SEC1 P-256 public point.
func p256DecodePublic(wire string) *P256Point {
	if ((!(alLen(wire) == 65)) || (!(alAt(wire, 0) == 4))) {
		return nil
	} else {
		pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
		x := alInt(beToDecimalLoop(alSub(wire, 1, 33), 0, "0"))
		y := alInt(beToDecimalLoop(alSub(wire, 33, 65), 0, "0"))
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
			return alCons(alStr(alInt(beToDecimalLoop(alSub(s, start, next), 0, "0"))), next)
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
		r := derPositiveInteger(sig, 2, alLen(sig))
		if (r == nil) {
			return nil
		} else {
			s := derPositiveInteger(sig, alTail(r), alLen(sig))
			if ((s == nil) || (!(alTail(s) == alLen(sig)))) {
				return nil
			} else {
				return alCons(alHead(r), alHead(s))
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
		r := alInt(alHead(rs))
		s := alInt(alTail(rs))
		if ((r <= 0) || (r >= pn) || (s <= 0) || (s >= pn)) {
			return nil
		} else {
			w := alInt(modPowLoop(alStr(alMod(s, pn)), alStr((pn - 2)), alStr(pn), "1"))
			z := alInt(beToDecimalLoop(sha256(msg), 0, "0"))
			u1 := alMod((z * w), pn)
			u2 := alMod((r * w), pn)
			g := makeP256point(
				"48439561293906451759052585252797914202762949526041747995844080717082404635286",
				"36134250956749795798585127919587881956611106672985015071877198253568414405109",
				"1",
			)
			rpoint := p256Add(p256MulLoop(alStr(u1), g, p256Infinity()), p256MulLoop(alStr(u2), q, p256Infinity()))
			return ((!(alInt(p256pointZ(rpoint)) == 0)) && (alMod(alInt(p256AffineX(rpoint)), pn) == r))
		}
	}
}

// The NIST P-256 base point G in Jacobian form.
// local
func p256Generator() P256Point {
	return makeP256point(
		"48439561293906451759052585252797914202762949526041747995844080717082404635286",
		"36134250956749795798585127919587881956611106672985015071877198253568414405109",
		"1",
	)
}

// Montgomery ladder over the 33-byte big-endian scalar kb from bit i down to 0, keeping r1 = r0 + G.
// Each step performs exactly one add and one double whatever the bit, so the step sequence is fixed.
// local
func p256Ladder(kb string, i int64, r0 P256Point, r1 P256Point) P256Point {
	if (i < 0) {
		return r0
	} else {
		bit := (alShr(alAt(kb, alWrap((32 - alShr(i, 3)))), (i & 7)) & 1)
		sum := p256Add(r0, r1)
		dbl := p256Double(func() any { if (bit == 1) { return r1 }; return r0 }())
		if (bit == 1) {
			return p256Ladder(kb, alWrap((i - 1)), sum, dbl)
		} else {
			return p256Ladder(kb, alWrap((i - 1)), dbl, sum)
		}
	}
}

// Multiply G by a secret scalar 1 <= k < n given as 32 bytes. k + n (or k + 2n) lies in [2^256, 2^257) and is
// congruent to k, so every signature runs 257 ladder steps whatever the leading zero bits of k (n is the order).
// local
func p256MulBaseSecret(kb string) P256Point {
	pn := alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369")
	k1 := (alInt(beToDecimalLoop(kb, 0, "0")) + pn)
	k2 := func() any { if (k1 < alBigInt("115792089237316195423570985008687907853269984665640564039457584007913129639936")) { return (k1 + pn) }; return k1 }()
	return p256Ladder(
		intStringToBeLoop(alStr(k2), 33, nil),
		255,
		p256Generator(),
		p256Double(p256Generator()),
	)
}

// Encode a non-infinity Jacobian point as an uncompressed 65-byte SEC1 point (p is the field prime).
// local
func p256EncodeAffine(p P256Point) string {
	pp := alBigInt("115792089210356248762697446949407573530086143415290314195533631308867097853951")
	zi := alInt(modPowLoop(alStr(alMod(alInt(p256pointZ(p)), pp)), alStr((pp - 2)), alStr(pp), "1"))
	zi2 := alMod((zi * zi), pp)
	zi3 := alMod((zi2 * zi), pp)
	return alCat(bytesByte(4), intStringToBeLoop(alStr(alMod((alInt(p256pointX(p)) * zi2), pp)), 32, nil), intStringToBeLoop(alStr(alMod((alInt(p256pointY(p)) * zi3), pp)), 32, nil))
}

// A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n.
func p256ScalarOk(d string) bool {
	return ((alLen(d) == 32) &&
		alTruthy(func() any {
			v := alInt(beToDecimalLoop(d, 0, "0"))
			return ((v > 0) &&
				(v < alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369")))
		}()))
}

// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
func ecdsaP256PublicKeyImpl(privateKey string) *string {
	if (!alTruthy(p256ScalarOk(privateKey))) {
		return nil
	} else {
		return p256EncodeAffine(p256MulBaseSecret(privateKey))
	}
}

// Minimal positive DER INTEGER for a 32-byte unsigned big-endian value (zero bytes stripped from i).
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

// One ECDSA attempt with nonce bytes kb (1 <= k < n): DER ECDSA-Sig-Value, or nil if r or s is zero.
// local
func ecdsaP256SignWith(dBytes string, zBytes string, kb string) *string {
	pn := alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369")
	d := alInt(beToDecimalLoop(dBytes, 0, "0"))
	z := alInt(beToDecimalLoop(zBytes, 0, "0"))
	k := alInt(beToDecimalLoop(kb, 0, "0"))
	r := alMod(alInt(p256AffineX(p256MulBaseSecret(kb))), pn)
	s := alMod((alInt(modPowLoop(alStr(alMod(k, pn)), alStr((pn - 2)), alStr(pn), "1")) * (z + (r * d))), pn)
	if ((r == 0) || (s == 0)) {
		return nil
	} else {
		return derSeq(alCat(derUint32Bytes(intStringToBeLoop(alStr(r), 32, nil), 0), derUint32Bytes(intStringToBeLoop(alStr(s), 32, nil), 0)))
	}
}

// RFC 6979 3.2 step h for qlen = hlen = 256: T = V = HMAC_K(V); sign when 1 <= T < n and r, s are
// nonzero, else K = HMAC_K(V || 0x00), V = HMAC_K(V) and retry (bounded; failure is astronomically rare).
// local
func ecdsaRfc6979Loop(d string, z string, kk string, v0 string, tries int64) *string {
	if (tries <= 0) {
		return nil
	} else {
		v := hmacSha256(kk, v0)
		sig := func() any { if alTruthy(p256ScalarOk(v)) { return ecdsaP256SignWith(d, z, v) }; return nil }()
		if (!(sig == nil)) {
			return sig
		} else {
			kk2 := hmacSha256(kk, alCat(v, bytesByte(0)))
			return ecdsaRfc6979Loop(d, z, kk2, hmacSha256(kk2, v), alWrap((tries - 1)))
		}
	}
}

// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
// outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
func ecdsaP256SignImpl(privateKey string, msg string) *string {
	if (!alTruthy(p256ScalarOk(privateKey))) {
		return nil
	} else {
		h1 := intStringToBeLoop(
			alStr(alMod(alInt(beToDecimalLoop(sha256(msg), 0, "0")), alBigInt("115792089210356248762697446949407573529996955224135760342422259061068512044369"))),
			32,
			nil,
		)
		one := bytesU64(72340172838076673)
		v0 := alCat(one, one, one, one)
		k1 := hmacSha256(zeroBytes(32), alCat(v0, bytesByte(0), privateKey, h1))
		v1 := hmacSha256(k1, v0)
		k2 := hmacSha256(k1, alCat(v1, bytesByte(1), privateKey, h1))
		return ecdsaRfc6979Loop(privateKey, h1, k2, hmacSha256(k2, v1), 64)
	}
}

// Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced.
// local
func mgf1Loop(seed string, maskLen int64, counter int64, acc string) string {
	if (alLen(acc) >= maskLen) {
		return alSub(acc, 0, maskLen)
	} else {
		return mgf1Loop(
			seed,
			maskLen,
			alWrap((counter + 1)),
			alCat(acc, sha256(alCat(seed, bytesU32Be(counter)))),
		)
	}
}

// MGF1 with SHA-256.
// local
func mgf1Sha256(seed string, maskLen int64) string {
	return mgf1Loop(seed, maskLen, 0, "")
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

// Recover a fixed-width RSA encoded message after checking signature range.
// local
func rsaRecover(modulus string, exponent int64, signature string) *string {
	n := alInt(beToDecimalLoop(modulus, 0, "0"))
	s := alInt(beToDecimalLoop(signature, 0, "0"))
	k := alLen(modulus)
	if ((k < 256) ||
		(k > 512) ||
		(!(alLen(signature) == k)) ||
		(exponent <= 1) ||
		((exponent & 1) == 0) ||
		(s >= n) ||
		(n == 0) ||
		(alMod(n, 2) == 0) ||
		(!((alAt(modulus, 0) & 128) == 128))) {
		return nil
	} else {
		return intStringToBeLoop(modPowLoop(alStr(alMod(s, n)), alStr(exponent), alStr(n), "1"), k, nil)
	}
}

// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
func rsaPssSha256VerifyImpl(modulus string, exponent int64, msg string, signature string) bool {
	em := rsaRecover(modulus, exponent, signature)
	if (em == nil) {
		return nil
	} else {
		emLen := alLen(em)
		emBits := alWrap((intBitLength(beToDecimalLoop(modulus, 0, "0"), 0) - 1))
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

