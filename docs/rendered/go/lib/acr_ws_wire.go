// [Alien pure view (go) | 60 fns, 0 structs | 3 effectful]
package acr_ws_wire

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
func alGet(m map[any]any, k any) any { return m[k] }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }

// module acr_ws_wire

// export: u16-be-at, u32-be-at, acr-ws-sha1, acr-ws-base64-encode, acr-ws-accept-key, ws-valid-client-key-p, bytes-ct-eq, acr-ws-rand-bytes, trim-ows, wire-atom-p, header-has-token-ci, head-framing-ok-p, parse-headers-loop, ws-xor-mask-chunks, ws-unmask, encode-ws-frame, ws-valid-utf8-p, encode-close-payload, ws-valid-opcode-p, ws-valid-close-code-p, ws-fast-plen

// Mask a fixnum to unsigned 32 bits.
// local
func u32(x int64) int64 {
	return (x & 4294967295)
}

// Add two 32-bit words modulo 2^32.
// local
func u32Plus(a int64, b int64) int64 {
	return (alWrap((a + b)) & 4294967295)
}

// Overflow-safe 32-bit left rotation by n (1 <= n <= 31) within 61-bit signed fixnums.
// local
func u32Rotl(v int64, n int64) int64 {
	v32 := (v & 4294967295)
	rshift := alWrap((32 - n))
	loMask := alWrap((alWrap(alShl(1, rshift)) - 1))
	return (alWrap(alShl((v32 & loMask), n)) | alShr(v32, rshift))
}

// Encode an unsigned 32-bit word as 4 big-endian bytes.
// local
func bytesU32Be(v int64) string {
	return alCat(bytesByte((alShr(v, 24) & 255)), bytesByte((alShr(v, 16) & 255)), bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255)))
}

// Encode an unsigned 16-bit word as 2 big-endian bytes.
// local
func bytesU16Be(v int64) string {
	return alCat(bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255)))
}

// Read an unsigned 16-bit big-endian integer from s at byte offset i.
func u16BeAt(s string, i int64) int64 {
	return (alWrap(alShl(alAt(s, i), 8)) | alAt(s, alWrap((i + 1))))
}

// Read an unsigned 32-bit big-endian integer from s at byte offset i.
func u32BeAt(s string, i int64) int64 {
	return (alWrap(alShl(u16BeAt(s, i), 16)) | u16BeAt(s, alWrap((i + 2))))
}

// Build n zero bytes tail-recursively.
// local
func zeroBytesLoop(n int64, acc []string) string {
	if (n <= 0) {
		return bytesConcat(acc)
	} else if (n >= 8) {
		return zeroBytesLoop(alWrap((n - 8)), alCons(bytesU64(0), acc))
	} else {
		return zeroBytesLoop(0, alCons(alSub(bytesU64(0), 0, n), acc))
	}
}

// Return a string of n zero bytes.
// local
func zeroBytes(n int64) string {
	return zeroBytesLoop(n, nil)
}

// Pad message according to RFC 3174 Section 4 (0x80, zero pad to 56 mod 64, 64-bit BE bit length).
// local
func sha1Pad(msg string) string {
	ml := alLen(msg)
	mlBits := (ml * 8)
	rem := alMod(alWrap((ml + 1)), 64)
	zerosNeeded := func() any { if (rem <= 56) { return alWrap((56 - rem)) }; return alWrap((120 - rem)) }()
	hiBits := alInt(alDiv(mlBits, 4294967296))
	loBits := alInt(alMod(mlBits, 4294967296))
	return alCat(msg, bytesByte(128), zeroBytes(zerosNeeded), bytesU32Be(hiBits), bytesU32Be(loBits))
}

// Fill the 80-word SHA-1 message schedule in-place on a uniquely owned 80-limb !i64-vec.
// local
func sha1Schedule(msg string, off int64, tIdx int64, w []int64 /* len=80 */) []int64 /* len=80 */ {
	if (tIdx >= 80) {
		return w
	} else {
		word := func() any {
			if (tIdx < 16) {
				return u32BeAt(msg, alWrap((off + alWrap((tIdx * 4)))))
			} else {
				return u32Rotl(
					((alVecRef(w, alWrap((tIdx - 3))) ^ alVecRef(w, alWrap((tIdx - 8)))) ^ (alVecRef(w, alWrap((tIdx - 14))) ^ alVecRef(w, alWrap((tIdx - 16))))),
					1,
				)
			}
		}()
		var w1 []int64 /* len=80 */ = i64VecSet(w, tIdx, word)
		return sha1Schedule(msg, off, alWrap((tIdx + 1)), w1)
	}
}

// Run the 80 SHA-1 compression rounds on one 64-byte block and return updated (tuple h0..h4).
// local
func sha1Rounds(w []int64 /* len=80 */, tIdx int64, a int64, b int64, c int64, d int64, e int64, h0 int64, h1 int64, h2 int64, h3 int64, h4 int64) []any {
	if (tIdx >= 80) {
		return []any{u32Plus(h0, a), u32Plus(h1, b), u32Plus(h2, c), u32Plus(h3, d), u32Plus(h4, e)}
	} else {
		nb := (b ^ 4294967295)
		f := func() any {
			if (tIdx < 20) {
				return ((b & c) | (nb & d))
			} else if (tIdx < 40) {
				return ((b ^ c) ^ d)
			} else if (tIdx < 60) {
				return (((b & c) | (b & d)) | (c & d))
			} else {
				return ((b ^ c) ^ d)
			}
		}()
		k := func() any {
			if (tIdx < 20) {
				return 1518500249
			} else if (tIdx < 40) {
				return 1859775393
			} else if (tIdx < 60) {
				return 2400959708
			} else {
				return 3395469782
			}
		}()
		temp := u32Plus(u32Plus(u32Plus(u32Rotl(a, 5), f), u32Plus(e, k)), alVecRef(w, tIdx))
		return sha1Rounds(w, alWrap((tIdx + 1)), temp, a, u32Rotl(b, 30), c, d, h0, h1, h2, h3, h4)
	}
}

// Process all 64-byte blocks of padded message and emit the 20-byte big-endian digest.
// local
func sha1Blocks(padded string, off int64, n int64, h0 int64, h1 int64, h2 int64, h3 int64, h4 int64) string {
	if (off >= n) {
		return alCat(bytesU32Be(h0), bytesU32Be(h1), bytesU32Be(h2), bytesU32Be(h3), bytesU32Be(h4))
	} else {
		w := sha1Schedule(padded, off, 0, i64VecMake(80, 0))
		nh := sha1Rounds(w, 0, h0, h1, h2, h3, h4, h0, h1, h2, h3, h4)
		return sha1Blocks(
			padded,
			alWrap((off + 64)),
			n,
			alAt(nh, 0),
			alAt(nh, 1),
			alAt(nh, 2),
			alAt(nh, 3),
			alAt(nh, 4),
		)
	}
}

// Compute the raw 20-byte SHA-1 digest of msg (RFC 3174).
func acrWsSha1(msg string) string {
	padded := sha1Pad(msg)
	return sha1Blocks(padded, 0, alLen(padded), 1732584193, 4023233417, 2562383102, 271733878, 3285377520)
}

// Map a 6-bit index 0..63 to its RFC 4648 standard Base64 character byte.
// local
func b64CharByte(idx int64) string {
	return bytesByte(
		func() any {
			if (idx < 26) {
				return alWrap((65 + idx))
			} else if (idx < 52) {
				return alWrap((71 + idx))
			} else if (idx < 62) {
				return alWrap((idx - 4))
			} else if (idx == 62) {
				return 43
			} else {
				return 47
			}
		}(),
	)
}

// Encode 3-byte triplets from data[i..n) into reversed 4-char chunks.
// local
func b64EncLoop(data string, i int64, n int64, acc []string) string {
	rem := alWrap((n - i))
	if (rem <= 0) {
		return bytesConcat(reverse(acc))
	} else if (rem >= 3) {
		b0 := alAt(data, i)
		b1 := alAt(data, alWrap((i + 1)))
		b2 := alAt(data, alWrap((i + 2)))
		c0 := b64CharByte(alShr(b0, 2))
		c1 := b64CharByte((alWrap(alShl((b0 & 3), 4)) | alShr(b1, 4)))
		c2 := b64CharByte((alWrap(alShl((b1 & 15), 2)) | alShr(b2, 6)))
		c3 := b64CharByte((b2 & 63))
		return b64EncLoop(data, alWrap((i + 3)), n, alCons(alCat(c0, c1, c2, c3), acc))
	} else if (rem == 2) {
		b0 := alAt(data, i)
		b1 := alAt(data, alWrap((i + 1)))
		c0 := b64CharByte(alShr(b0, 2))
		c1 := b64CharByte((alWrap(alShl((b0 & 3), 4)) | alShr(b1, 4)))
		c2 := b64CharByte(alWrap(alShl((b1 & 15), 2)))
		return bytesConcat(reverse(alCons(alCat(c0, c1, c2, "="), acc)))
	} else {
		b0 := alAt(data, i)
		c0 := b64CharByte(alShr(b0, 2))
		c1 := b64CharByte(alWrap(alShl((b0 & 3), 4)))
		return bytesConcat(reverse(alCons(alCat(c0, c1, "=="), acc)))
	}
}

// Encode raw byte string data using standard RFC 4648 Base64 with '=' padding.
func acrWsBase64Encode(data string) string {
	return b64EncLoop(data, 0, alLen(data), nil)
}

// Compute RFC 6455 Sec-WebSocket-Accept = Base64(SHA-1(key + GUID)).
func acrWsAcceptKey(clientKey string) string {
	return acrWsBase64Encode(acrWsSha1(alCat(clientKey, "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")))
}

// Return t if c is a valid RFC 4648 Base64 data character (A-Z, a-z, 0-9, +, /).
// local
func b64DataCharP(c int64) bool {
	return (((c >= 65) && (c <= 90)) ||
		((c >= 97) && (c <= 122)) ||
		((c >= 48) && (c <= 57)) ||
		(c == 43) ||
		(c == 47))
}

// Validate that s[i..end) contains only Base64 data characters.
// local
func b64CharsOkLoop(s string, i int64, end int64) bool {
	if (i >= end) {
		return true
	} else if alTruthy(b64DataCharP(alAt(s, i))) {
		return b64CharsOkLoop(s, alWrap((i + 1)), end)
	} else {
		return nil
	}
}

// Return t if c is a valid final Base64 character for 16 bytes (zero low 4 pad bits: A, Q, g, w).
// local
func b64Pad4CharP(c int64) bool {
	return ((c == 65) || (c == 81) || (c == 103) || (c == 119))
}

// Validate an RFC 6455 Sec-WebSocket-Key: canonical Base64 of 16 bytes (24 chars ending in "[AQgw]==").
func wsValidClientKeyP(key string) bool {
	return alAnd(
		(alLen(key) == 24),
		func() any {
			return alAnd(
				(alAt(key, 22) == 61),
				func() any {
					return alAnd(
						(alAt(key, 23) == 61),
						func() any {
							return alAnd(b64Pad4CharP(alAt(key, 21)), func() any { return b64CharsOkLoop(key, 0, 21) })
						},
					)
				},
			)
		},
	)
}

// Constant-time byte-string equality check for Sec-WebSocket-Accept verification.
func bytesCtEqLoop(a string, b string, i int64, n int64, diff int64) bool {
	if (i >= n) {
		return (diff == 0)
	} else {
		return bytesCtEqLoop(a, b, alWrap((i + 1)), n, (diff | (alAt(a, i) ^ alAt(b, i))))
	}
}

// Constant-time equality comparison for two byte strings.
func bytesCtEq(a string, b string) bool {
	na := alLen(a)
	nb := alLen(b)
	if (!(na == nb)) {
		return nil
	} else {
		return bytesCtEqLoop(a, b, 0, na, 0)
	}
}

// Read one fresh Linux kernel CSPRNG UUID via ACR dirty I/O pool (fails closed on error).
// local
// !caps: !fs-ro
func kernelRandomUuid() string {
	u := readFile("/proc/sys/kernel/random/uuid")
	if (alLen(u) == 37) {
		return u
	} else {
		panic("acr_ws: could not read kernel CSPRNG UUID")
	}
}

// Accumulate n cryptographic random bytes in 32-byte SHA-256 blocks from fresh kernel UUIDs.
// local
// !caps: !fs-ro
func randBytesLoop(rem int64, ctr int64, acc []string) string {
	if (rem <= 0) {
		return bytesConcat(reverse(acc))
	} else {
		u0 := kernelRandomUuid()
		u1 := func() any { if (rem > 16) { return kernelRandomUuid() }; return "" }()
		blk := sha256(alCat(u0, ":", u1, ":", alStr(ctr)))
		if (rem <= 32) {
			return bytesConcat(reverse(alCons(alSub(blk, 0, rem), acc)))
		} else {
			return randBytesLoop(alWrap((rem - 32)), alWrap((ctr + 1)), alCons(blk, acc))
		}
	}
}

// Generate n cryptographic random bytes using Linux kernel CSPRNG entropy (0 <= n <= 1048576).
// !caps: !fs-ro
func acrWsRandBytes(n int64) string {
	if (n <= 0) {
		return ""
	} else if (n > 1048576) {
		panic("acr_ws: acr-ws-rand-bytes n exceeds maximum")
	} else {
		return randBytesLoop(n, 0, nil)
	}
}

// Return t if byte b is HTTP optional whitespace (SP or HTAB).
// local
func owsByteP(b int64) bool {
	return ((b == 32) || (b == 9))
}

// Advance index past leading HTTP optional whitespace.
// local
func trimLeft(s string, i int64, n int64) int64 {
	if ((i >= n) || (!(alTruthy(owsByteP(alAt(s, i)))))) {
		return i
	} else {
		return trimLeft(s, alWrap((i + 1)), n)
	}
}

// Retreat index past trailing HTTP optional whitespace.
// local
func trimRight(s string, lo int64, hi int64) int64 {
	if ((hi <= lo) || (!(alTruthy(owsByteP(alAt(s, alWrap((hi - 1)))))))) {
		return hi
	} else {
		return trimRight(s, lo, alWrap((hi - 1)))
	}
}

// Trim leading and trailing HTTP optional whitespace from s.
func trimOws(s string) string {
	n := alLen(s)
	lo := trimLeft(s, 0, n)
	hi := trimRight(s, lo, n)
	if ((lo == 0) && (hi == n)) {
		return s
	} else {
		return alSub(s, lo, hi)
	}
}

// Return t if byte b is an uppercase ASCII letter.
// local
func asciiUpperP(b int64) bool {
	return ((b >= 65) && (b <= 90))
}

// Convert ASCII uppercase letters in s[i..n) to lowercase.
// local
func asciiLowerLoop(s string, i int64, n int64, acc []string) string {
	if (i >= n) {
		return bytesConcat(reverse(acc))
	} else {
		b := alAt(s, i)
		return asciiLowerLoop(
			s,
			alWrap((i + 1)),
			n,
			alCons(bytesByte(func() any { if alTruthy(asciiUpperP(b)) { return alWrap((b + 32)) }; return b }()), acc),
		)
	}
}

// Convert s to ASCII lowercase.
// local
func asciiLower(s string) string {
	return asciiLowerLoop(s, 0, alLen(s), nil)
}

// Return t if s contains no SP, HTAB, CTL, or DEL bytes (safe in request-target / Host).
// local
func wireAtomLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(func() any {
		b := alAt(s, i)
		return ((b <= 32) || (b == 127))
	}()) {
		return nil
	} else {
		return wireAtomLoop(s, alWrap((i + 1)), n)
	}
}

// Validate that s is non-empty and contains no whitespace or control bytes.
func wireAtomP(s string) bool {
	return alAnd((alLen(s) > 0), func() any { return wireAtomLoop(s, 0, alLen(s)) })
}

// Check whether comma-separated token list val contains token needle-lc (case-insensitive).
// local
func hasTokenCiLoop(s string, pos int64, n int64, needleLc string) bool {
	if (pos >= n) {
		return nil
	} else {
		comma := bytesFindByte(s, pos, 44)
		end := func() any { if (comma < 0) { return n }; return comma }()
		tok := asciiLower(trimOws(alSub(s, pos, end)))
		if alEqual(tok, needleLc) {
			return true
		} else if (comma < 0) {
			return nil
		} else {
			return hasTokenCiLoop(s, alWrap((comma + 1)), n, needleLc)
		}
	}
}

// Return t if comma-separated header value val contains token needle-lc.
func headerHasTokenCi(val string, needleLc string) bool {
	return hasTokenCiLoop(val, 0, alLen(val), needleLc)
}

// Return t if byte b is a control byte other than HTAB.
// local
func ctlByteP(b int64) bool {
	return (((b < 32) && (!(b == 9))) || (b == 127))
}

// Return t if s[i..n) contains no control bytes other than HTAB.
// local
func noCtlLoop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if alTruthy(ctlByteP(alAt(s, i))) {
		return nil
	} else {
		return noCtlLoop(s, alWrap((i + 1)), n)
	}
}

// Return t if every LF in s from pos onward is preceded by CR.
// local
func lfPairedLoop(s string, pos int64) bool {
	i := bytesFindByte(s, pos, 10)
	if (i < 0) {
		return true
	} else if ((i == 0) || (!(alAt(s, alWrap((i - 1))) == 13))) {
		return nil
	} else {
		return lfPairedLoop(s, alWrap((i + 1)))
	}
}

// Return t if every CR in s[pos..n) is followed by LF.
// local
func crPairedLoop(s string, pos int64, n int64) bool {
	i := bytesFindByte(s, pos, 13)
	if (i < 0) {
		return true
	} else if ((alWrap((i + 1)) >= n) || (!(alAt(s, alWrap((i + 1))) == 10))) {
		return nil
	} else {
		return crPairedLoop(s, alWrap((i + 1)), n)
	}
}

// Return t if an HTTP Upgrade header block has no NUL byte and no bare CR or bare LF.
func headFramingOkP(blk string) bool {
	return alAnd(
		(bytesFindByte(blk, 0, 0) < 0),
		func() any {
			return alAnd(crPairedLoop(blk, 0, alLen(blk)), func() any { return lfPairedLoop(blk, 0) })
		},
	)
}

// Validate the field-name token directly in the source. No whitespace is allowed before the colon.
// local
func headerNameLoop(s string, i int64, end int64) bool {
	if (i == end) {
		return true
	} else {
		b := alAt(s, i)
		return alAnd(
			alOr(
				((b >= 48) && (b <= 57)),
				func() any {
					return alOr(
						asciiUpperP(b),
						func() any {
							return (((b >= 97) && (b <= 122)) ||
								(b == 33) ||
								((b >= 35) && (b <= 39)) ||
								(b == 42) ||
								(b == 43) ||
								(b == 45) ||
								(b == 46) ||
								(b == 94) ||
								(b == 95) ||
								(b == 96) ||
								(b == 124) ||
								(b == 126))
						},
					)
				},
			),
			func() any {
				return headerNameLoop(s, alWrap((i + 1)), end)
			},
		)
	}
}

// Parse HTTP header lines from raw[pos..n) into a lowercase-keyed map (joining duplicates with ", ").
// Reject obs-fold, invalid field names, and control bytes in values.
func parseHeadersLoop(raw string, pos int64, n int64, acc map[string]string) *map[string]string {
	if (pos >= n) {
		return acc
	} else {
		crlf := stringFind(raw, "\r\n", pos)
		eol := func() any { if (crlf >= 0) { return crlf }; return n }()
		nextPos := func() any { if (crlf >= 0) { return alWrap((crlf + 2)) }; return n }()
		colon := bytesFindByte(raw, pos, 58)
		if ((colon <= pos) ||
			(colon >= eol) ||
			(!(alTruthy(headerNameLoop(raw, pos, colon)))) ||
			(!(alTruthy(noCtlLoop(raw, alWrap((colon + 1)), eol))))) {
			return nil
		} else {
			k := asciiLower(alSub(raw, pos, colon))
			v := trimOws(alSub(raw, alWrap((colon + 1)), eol))
			v1 := func() any { if alHas(acc, k) { return alCat(alGet(acc, k), ", ", v) }; return v }()
			return parseHeadersLoop(raw, nextPos, n, alPut(acc, k, v1))
		}
	}
}

// Prepend the last few non-word-aligned payload bytes (payload byte i at data[base + i]) in wire order.
// local
func xorMaskTail(data string, base int64, end int64, stop int64, maskU32 int64, acc []string) []string {
	if (end == stop) {
		return acc
	} else {
		i := alWrap((end - 1))
		k := (alShr(maskU32, alWrap(alShl((i & 3), 3))) & 255)
		return xorMaskTail(
			data,
			base,
			i,
			stop,
			maskU32,
			alCons(bytesByte((alAt(data, alWrap((base + i))) ^ k)), acc),
		)
	}
}

// XOR eight payload bytes per iteration using two fixnum-safe words, prepending the chunks in wire order
// without a reversal; returns the chunk list.
// local
func xorMaskWords(data string, base int64, end int64, maskU32 int64, acc []string) []string {
	if (end == 0) {
		return acc
	} else {
		i := alWrap((end - 8))
		lo := bytesU32((bytesU32At(data, alWrap((base + i))) ^ maskU32))
		hi := bytesU32((bytesU32At(data, alWrap((base + alWrap((i + 4))))) ^ maskU32))
		return xorMaskWords(data, base, i, maskU32, alCons(lo, alCons(hi, acc)))
	}
}

// RFC 6455 XOR masking/unmasking of the n bytes data[base..base+n) with a 4-byte key, as a wire-order chunk
// list (masking is relative to the payload start, so base only selects where the payload lies).
func wsXorMaskChunks(data string, base int64, n int64, maskU32 int64) []string {
	aligned := (n & -8)
	return xorMaskWords(data, base, aligned, maskU32, xorMaskTail(data, base, n, aligned, maskU32, nil))
}

// Unmask the payload directly from its enclosing buffer, with the key at mask-off.
func wsUnmask(buf string, base int64, n int64, maskOff int64) string {
	if (n == 0) {
		return ""
	} else {
		return bytesConcat(wsXorMaskChunks(buf, base, n, bytesU32At(buf, maskOff)))
	}
}

// Encode the RFC 6455 payload-length field (7-bit, 16-bit or 64-bit form) with the mask bit mbit.
// local
func wsLenHdr(plen int64, mbit int64) string {
	if (plen <= 125) {
		return bytesByte((mbit | plen))
	} else if (plen <= 65535) {
		return alCat(bytesByte((mbit | 126)), bytesU16Be(plen))
	} else {
		return alCat(bytesByte((mbit | 127)), bytesU32Be(alShr(plen, 32)), bytesU32Be((plen & 4294967295)))
	}
}

// Encode one complete RFC 6455 frame (masked with 4-byte mask4 iff masked-p is true); a masked frame is
// assembled in one concatenation of the header and the masked payload chunks.
func encodeWsFrame(opcode int64, fin bool, maskedP bool, mask4 string, payload string) string {
	b0 := (func() any { if alTruthy(fin) { return 128 }; return 0 }() | (opcode & 15))
	plen := alLen(payload)
	if alTruthy(maskedP) {
		return bytesConcat(alCons(bytesByte(b0), alCons(wsLenHdr(plen, 128), alCons(mask4, wsXorMaskChunks(payload, 0, plen, bytesU32At(mask4, 0))))))
	} else {
		return alCat(bytesByte(b0), wsLenHdr(plen, 0), payload)
	}
}

// Return t if byte b is a valid RFC 3629 UTF-8 continuation byte (0x80..0xBF).
// local
func utf8ContP(b int64) bool {
	return ((b >= 128) && (b <= 191))
}

// Strictly validate s[i..n) as RFC 3629 UTF-8 (rejects invalid leads, truncations, overlongs, surrogates, >U+10FFFF).
// local
func wsValidUtf8Loop(s string, i int64, n int64) bool {
	if (i >= n) {
		return true
	} else if ((alWrap((n - i)) >= 4) && ((bytesU32At(s, i) & 2155905152) == 0)) {
		return wsValidUtf8Loop(s, alWrap((i + 4)), n)
	} else {
		b0 := alAt(s, i)
		if (b0 <= 127) {
			return wsValidUtf8Loop(s, alWrap((i + 1)), n)
		} else if ((b0 >= 194) && (b0 <= 223)) {
			if ((alWrap((i + 1)) < n) && alTruthy(utf8ContP(alAt(s, alWrap((i + 1)))))) {
				return wsValidUtf8Loop(s, alWrap((i + 2)), n)
			} else {
				panic("non-exhaustive")
			}
		} else if (b0 == 224) {
			if ((alWrap((i + 2)) < n) &&
				alTruthy(func() any {
					b1 := alAt(s, alWrap((i + 1)))
					return ((b1 >= 160) && (b1 <= 191))
				}()) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 2)))))) {
				return wsValidUtf8Loop(s, alWrap((i + 3)), n)
			} else {
				panic("non-exhaustive")
			}
		} else if (((b0 >= 225) && (b0 <= 236)) || ((b0 >= 238) && (b0 <= 239))) {
			if ((alWrap((i + 2)) < n) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 1))))) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 2)))))) {
				return wsValidUtf8Loop(s, alWrap((i + 3)), n)
			} else {
				panic("non-exhaustive")
			}
		} else if (b0 == 237) {
			if ((alWrap((i + 2)) < n) &&
				alTruthy(func() any {
					b1 := alAt(s, alWrap((i + 1)))
					return ((b1 >= 128) && (b1 <= 159))
				}()) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 2)))))) {
				return wsValidUtf8Loop(s, alWrap((i + 3)), n)
			} else {
				panic("non-exhaustive")
			}
		} else if (b0 == 240) {
			if ((alWrap((i + 3)) < n) &&
				alTruthy(func() any {
					b1 := alAt(s, alWrap((i + 1)))
					return ((b1 >= 144) && (b1 <= 191))
				}()) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 2))))) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 3)))))) {
				return wsValidUtf8Loop(s, alWrap((i + 4)), n)
			} else {
				panic("non-exhaustive")
			}
		} else if ((b0 >= 241) && (b0 <= 243)) {
			if ((alWrap((i + 3)) < n) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 1))))) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 2))))) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 3)))))) {
				return wsValidUtf8Loop(s, alWrap((i + 4)), n)
			} else {
				panic("non-exhaustive")
			}
		} else if (b0 == 244) {
			if ((alWrap((i + 3)) < n) &&
				alTruthy(func() any {
					b1 := alAt(s, alWrap((i + 1)))
					return ((b1 >= 128) && (b1 <= 143))
				}()) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 2))))) &&
				alTruthy(utf8ContP(alAt(s, alWrap((i + 3)))))) {
				return wsValidUtf8Loop(s, alWrap((i + 4)), n)
			} else {
				panic("non-exhaustive")
			}
		} else {
			return nil
		}
	}
}

// Return t iff byte string s is valid RFC 3629 UTF-8.
func wsValidUtf8P(s string) bool {
	return wsValidUtf8Loop(s, 0, alLen(s))
}

// Retreat cut index past any trailing UTF-8 continuation bytes so s[0..cut) stays valid UTF-8.
// local
func utf8TruncateLoop(s string, cut int64) int64 {
	if (cut <= 0) {
		return 0
	} else if alTruthy(utf8ContP(alAt(s, cut))) {
		return utf8TruncateLoop(s, alWrap((cut - 1)))
	} else {
		return cut
	}
}

// Truncate valid UTF-8 string s to at most max-bytes on a UTF-8 code-point boundary.
// local
func utf8Truncate(s string, maxBytes int64) string {
	if (alLen(s) <= maxBytes) {
		return s
	} else {
		return alSub(s, 0, utf8TruncateLoop(s, maxBytes))
	}
}

// Encode a Close frame payload (2-byte big-endian code + UTF-8 reason truncated safely to <= 123 bytes).
func encodeClosePayload(code int64, reason string) string {
	if (code <= 0) {
		return ""
	} else {
		return alCat(bytesU16Be(code), utf8Truncate(reason, 123))
	}
}

// Return t iff opcode is a valid RFC 6455 opcode (0, 1, 2, 8, 9, 10).
func wsValidOpcodeP(op int64) bool {
	return ((op == 0) || (op == 1) || (op == 2) || (op == 8) || (op == 9) || (op == 10))
}

// Return t iff code is a legal RFC 6455 Section 7.4.1/7.4.2 on-the-wire close status code under the IANA
// WebSocket Close Code registry: 1000-1003, 1007-1014 (assigned), and 3000-4999 (registered/private use).
// Rejects 0-999, 1004-1006 and 1015 (reserved, MUST NOT appear on the wire), unassigned 1016-2999, and 5000+.
func wsValidCloseCodeP(code int64) bool {
	return (((code >= 1000) && (code <= 1003)) ||
		((code >= 1007) && (code <= 1014)) ||
		((code >= 3000) && (code <= 4999)))
}

// Payload length of a frame whose header starts buf when it passes every check read-one-frame applies (the
// 7/16/64-bit forms, minimal encoding, 64-bit MSB clear, max-frame-bytes), else -1; ext is the extended-length
// byte count (0, 2 or 8) and buf holds at least 2 + ext bytes.
func wsFastPlen(buf string, len7 int64, ext int64, maxFrameBytes int64) int64 {
	if (ext == 0) {
		if (len7 > maxFrameBytes) {
			return -1
		} else {
			return len7
		}
	} else if (ext == 2) {
		plen := u16BeAt(buf, 2)
		if ((plen < 126) || (plen > maxFrameBytes)) {
			return -1
		} else {
			return plen
		}
	} else {
		hi := u32BeAt(buf, 2)
		lo := u32BeAt(buf, 6)
		maxHi := alShr(maxFrameBytes, 32)
		maxLo := (maxFrameBytes & 4294967295)
		if ((!((hi & 2147483648) == 0)) ||
			((hi == 0) && (lo < 65536)) ||
			(hi > maxHi) ||
			((hi == maxHi) && (lo > maxLo))) {
			return -1
		} else {
			return (alWrap(alShl(hi, 32)) | lo)
		}
	}
}

