// [Alien pure view (go) | 150 fns, 0 structs | 34 effectful]
// effects: spawn=2
package acr_tls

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
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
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
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_tls

// export: x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-accept, acr-tls-read, acr-tls-write, acr-tls-close, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-request, acr-https-request-pinned

// import acr_net

// Tail-recursive constant-time byte-string comparison helper.
// local
func bytesCtEqLoop(a string, b string, i int64, n int64, diff int64) bool {
	if (i >= n) {
		return (diff == 0)
	} else {
		return bytesCtEqLoop(a, b, alWrap((i + 1)), n, (diff | (alAt(a, i) ^ alAt(b, i))))
	}
}

// Constant-time byte-string equality comparison for MAC/Finished verification.
// local
func bytesCtEq(a string, b string) bool {
	na := alLen(a)
	nb := alLen(b)
	if (!(na == nb)) {
		return nil
	} else {
		return bytesCtEqLoop(a, b, 0, na, 0)
	}
}

// Convert integer to decimal string.
// local
func numberToString(n any) any {
	return alStr(n)
}

// Tail-recursive binary exponentiation helper (BigInt-safe).
// local
func exptLoop(b any, e any, acc any) any {
	if (e == 0) {
		return acc
	} else {
		return exptLoop(
			(b * b),
			alDiv(e, 2),
			func() any { if (alMod(e, 2) == 1) { return (acc * b) }; return acc }(),
		)
	}
}

// Compute integer power b^e (BigInt-safe).
// local
func expt(b any, e any) any {
	return exptLoop(b, e, 1)
}

// Tail-recursive helper converting a list of byte ints into single-byte strings.
// local
func bytesFromListLoop(lst any, acc any) any {
	if (lst == nil) {
		return bytesConcat(reverse(acc))
	} else {
		return bytesFromListLoop(alTail(lst), alCons(bytesByte(alHead(lst)), acc))
	}
}

// Build a byte string from a list of byte integers.
// local
func bytesFromList(lst any) any {
	return bytesFromListLoop(lst, nil)
}

// Tail-recursive helper gathering random bytes from kernel CSPRNG.
// local
// !caps: !fs-ro
func randomBytesLoop(n int64, ctr int64, acc string) any {
	if (alLen(acc) >= n) {
		return alSub(acc, 0, n)
	} else {
		u := readFile("/proc/sys/kernel/random/uuid")
		chunk := sha256(alCat(u, ":", alStr(ctr)))
		return randomBytesLoop(n, alWrap((ctr + 1)), alCat(acc, chunk))
	}
}

// Return n bytes of cryptographic randomness using kernel CSPRNG with zero forks.
// local
// !caps: !fs-ro
func randomBytes(n int64) any {
	return randomBytesLoop(n, 0, "")
}

// XOR two equal-length byte strings.
// local
func bytesXor(a string, b string) any {
	n := alLen(a)
	return bytesFromList(
		func() any {
			__nl := func(__nl any, i any, acc any) any {
				if (i >= n) {
					return reverse(acc)
				} else {
					return __nl(__nl, alWrap((i + 1)), alCons((alAt(a, i) ^ alAt(b, i)), acc))
				}
			}
			return __nl(__nl, 0, nil)
		}(),
	)
}

// Encode 16-bit big-endian.
// local
func bytesU16Be(v int64) any {
	return alCat(bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255)))
}

// Encode 24-bit big-endian.
// local
func bytesU24Be(v int64) any {
	return alCat(bytesByte((alShr(v, 16) & 255)), bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255)))
}

// Encode 64-bit big-endian.
// local
func bytesU64Be(v int64) any {
	return alCat(bytesByte((alShr(v, 56) & 255)), bytesByte((alShr(v, 48) & 255)), bytesByte((alShr(v, 40) & 255)), bytesByte((alShr(v, 32) & 255)), bytesByte((alShr(v, 24) & 255)), bytesByte((alShr(v, 16) & 255)), bytesByte((alShr(v, 8) & 255)), bytesByte((v & 255)))
}

// Read 16-bit big-endian from string.
// local
func u16BeAt(s string, i int64) any {
	return (alWrap(alShl(alAt(s, i), 8)) | alAt(s, alWrap((i + 1))))
}

// Read 24-bit big-endian from string.
// local
func u24BeAt(s string, i int64) any {
	return (alWrap(alShl(alAt(s, i), 16)) | (alWrap(alShl(alAt(s, alWrap((i + 1))), 8)) | alAt(s, alWrap((i + 2)))))
}

// Encode BigInt as 32-byte little-endian string.
// local
func bigintToBytes32(n any) any {
	return bytesFromList(
		func() any {
			__nl := func(__nl any, i any, v any, acc any) any {
				if (i >= 32) {
					return reverse(acc)
				} else {
					return __nl(__nl, alWrap((i + 1)), alDiv(v, 256), alCons(alInt(alMod(v, 256)), acc))
				}
			}
			return __nl(__nl, 0, n, nil)
		}(),
	)
}

// Decode 32-byte little-endian string to BigInt.
// local
func bytes32ToBigint(s string) any {
	__nl := func(__nl any, i any, acc any) any {
		if (i < 0) {
			return acc
		} else {
			return __nl(__nl, alWrap((i - 1)), ((acc * 256) + alAt(s, i)))
		}
	}
	return __nl(__nl, 31, 0)
}

// Mask to 32 bits.
// local
func u32(x any) any {
	return (x & 4294967295)
}

// Wrapping 32-bit add.
// local
func u32Plus(a any, b any) any {
	return u32(alWrap((a + b)))
}

// 32-bit left rotate.
// local
func u32Rotl(v int64, n int64) any {
	return u32((alWrap(alShl(v, n)) | alShr((v & 4294967295), alWrap((32 - n)))))
}

// Make n zero bytes.
// local
func zeroBytes(n int64) any {
	return bytesFromList(
		func() any {
			__nl := func(__nl any, i any, acc any) any {
				if (i >= n) {
					return reverse(acc)
				} else {
					return __nl(__nl, alWrap((i + 1)), alCons(0, acc))
				}
			}
			return __nl(__nl, 0, nil)
		}(),
	)
}

// Curve25519 prime p = 2^255 - 19.
// local
func x25519P() any {
	return alBigInt("57896044618658097711785492504343953926634992332820282019728792003956564819949")
}

// Montgomery ladder constant a24 = 121665.
// local
func x25519A24() any {
	return 121665
}

// Modular add mod p.
// local
func fpAdd(a any, b any) any {
	return alMod((a + b), x25519P())
}

// Modular sub mod p.
// local
func fpSub(a any, b any) any {
	return alMod(((a - b) + x25519P()), x25519P())
}

// Modular mul mod p.
// local
func fpMul(a any, b any) any {
	return alMod((a * b), x25519P())
}

// Modular exponentiation (square-and-multiply).
// local
func fpPow(base any, expVal any) any {
	__nl := func(__nl any, b any, e any, acc any) any {
		if (e == 0) {
			return acc
		} else {
			return __nl(__nl, fpMul(b, b), alDiv(e, 2), func() any { if (alMod(e, 2) == 1) { return fpMul(acc, b) }; return acc }())
		}
	}
	return __nl(__nl, alMod(base, x25519P()), expVal, 1)
}

// Modular inverse via Fermat (z^(p-2) mod p).
// local
func fpInv(z any) any {
	return fpPow(z, (x25519P() - 2))
}

// Clamp X25519 scalar per RFC 7748.
// local
func x25519ClampScalar(k string) any {
	b0 := (alAt(k, 0) & 248)
	b31 := ((alAt(k, 31) & 127) | 64)
	clamped := alCat(bytesByte(b0), alSub(k, 1, 31), bytesByte(b31))
	return bytes32ToBigint(clamped)
}

// X25519 Montgomery ladder scalar multiplication returning 32 bytes (RFC 7748 §5 masks bit 255 of u).
func x25519Scalarmult(k string, u string) any {
	scalar := x25519ClampScalar(k)
	uMasked := alCat(alSub(u, 0, 31), bytesByte((alAt(u, 31) & 127)))
	uVal := alMod(bytes32ToBigint(uMasked), x25519P())
	__nl := func(__nl any, i any, x2 any, z2 any, x3 any, z3 any, swap any) any {
		if (i < 0) {
			rx2 := func() any { if (swap == 1) { return x3 }; return x2 }()
			rz2 := func() any { if (swap == 1) { return z3 }; return z2 }()
			return bigintToBytes32(fpMul(rx2, fpInv(rz2)))
		} else {
			bit := alInt(alMod(alDiv(scalar, expt(2, i)), 2))
			s := (swap ^ bit)
			nx2 := func() any { if (s == 1) { return x3 }; return x2 }()
			nz2 := func() any { if (s == 1) { return z3 }; return z2 }()
			nx3 := func() any { if (s == 1) { return x2 }; return x3 }()
			nz3 := func() any { if (s == 1) { return z2 }; return z3 }()
			a := fpAdd(nx2, nz2)
			aa := fpMul(a, a)
			b := fpSub(nx2, nz2)
			bb := fpMul(b, b)
			e := fpSub(aa, bb)
			c := fpAdd(nx3, nz3)
			d := fpSub(nx3, nz3)
			da := fpMul(d, a)
			cb := fpMul(c, b)
			rx3 := fpMul(fpAdd(da, cb), fpAdd(da, cb))
			rz3 := fpMul(uVal, fpMul(fpSub(da, cb), fpSub(da, cb)))
			rx2 := fpMul(aa, bb)
			rz2 := fpMul(e, fpAdd(aa, fpMul(x25519A24(), e)))
			return __nl(__nl, alWrap((i - 1)), rx2, rz2, rx3, rz3, bit)
		}
	}
	return __nl(__nl, 254, 1, 0, uVal, 1, 0)
}

// X25519 base-point multiplication (u = 9).
func x25519Base(k string) any {
	base9 := alCat(bytesByte(9), zeroBytes(31))
	return x25519Scalarmult(k, base9)
}

// ChaCha20 quarter-round on 4 state words.
// local
func qr(a int64, b int64, c int64, d int64) any {
	a_2 := u32Plus(a, b)
	d_2 := u32Rotl((d ^ a_2), 16)
	c_2 := u32Plus(c, d_2)
	b_2 := u32Rotl((b ^ c_2), 12)
	a_3 := u32Plus(a_2, b_2)
	d_3 := u32Rotl((d_2 ^ a_3), 8)
	c_3 := u32Plus(c_2, d_3)
	b_3 := u32Rotl((b_2 ^ c_3), 7)
	return []any{a_3, b_3, c_3, d_3}
}

// Initialize ChaCha20 state from key(32), nonce(12), counter.
// local
func chacha20InitState(key string, counter int64, nonce string) any {
	return []any{
		1634760805,
		857760878,
		2036477234,
		1797285236,
		bytesU32At(key, 0),
		bytesU32At(key, 4),
		bytesU32At(key, 8),
		bytesU32At(key, 12),
		bytesU32At(key, 16),
		bytesU32At(key, 20),
		bytesU32At(key, 24),
		bytesU32At(key, 28),
		counter,
		bytesU32At(nonce, 0),
		bytesU32At(nonce, 4),
		bytesU32At(nonce, 8),
	}
}

// Apply a quarter-round to 4 positions in a 16-word state vec.
// local
func qrState(s []any, a int64, b int64, c int64, d int64) any {
	q := qr(alAt(s, a), alAt(s, b), alAt(s, c), alAt(s, d))
	return alPut(alPut(alPut(alPut(s, a, nth(0, q)), b, nth(1, q)), c, nth(2, q)), d, nth(3, q))
}

// Apply 20 rounds (10 double-rounds) of ChaCha20.
// local
func chacha20Rounds(st []any) any {
	__nl := func(__nl any, r any, s any) any {
		if (r >= 10) {
			return s
		} else {
			s_2 := qrState(s, 0, 4, 8, 12)
			s_3 := qrState(s_2, 1, 5, 9, 13)
			s_4 := qrState(s_3, 2, 6, 10, 14)
			s_5 := qrState(s_4, 3, 7, 11, 15)
			s_6 := qrState(s_5, 0, 5, 10, 15)
			s_7 := qrState(s_6, 1, 6, 11, 12)
			s_8 := qrState(s_7, 2, 7, 8, 13)
			s_9 := qrState(s_8, 3, 4, 9, 14)
			return __nl(__nl, alWrap((r + 1)), s_9)
		}
	}
	return __nl(__nl, 0, st)
}

// Produce 64-byte ChaCha20 block.
func chacha20Block(key string, counter int64, nonce string) any {
	init := chacha20InitState(key, counter, nonce)
	mixed := chacha20Rounds(init)
	return bytesConcat(
		func() any {
			__nl := func(__nl any, i any, acc any) any {
				if (i >= 16) {
					return reverse(acc)
				} else {
					return __nl(__nl, alWrap((i + 1)), alCons(bytesU32(u32Plus(alAt(init, i), alAt(mixed, i))), acc))
				}
			}
			return __nl(__nl, 0, nil)
		}(),
	)
}

// Encrypt/decrypt with ChaCha20 stream cipher.
func chacha20Encrypt(key string, counter int64, nonce string, plaintext string) any {
	n := alLen(plaintext)
	__nl := func(__nl any, i any, ctr any, acc any) any {
		if (i >= n) {
			return bytesConcat(reverse(acc))
		} else {
			block := chacha20Block(key, ctr, nonce)
			remaining := alWrap((n - i))
			chunkLen := func() any { if (remaining > 64) { return 64 }; return remaining }()
			ptChunk := alSub(plaintext, i, alWrap((i + chunkLen)))
			ksChunk := alSub(block, 0, chunkLen)
			ctChunk := bytesXor(ptChunk, ksChunk)
			return __nl(__nl, alWrap((i + 64)), alWrap((ctr + 1)), alCons(ctChunk, acc))
		}
	}
	return __nl(__nl, 0, counter, nil)
}

// Poly1305 prime p = 2^130 - 5.
// local
func poly1305P() any {
	return alBigInt("1361129467683753853853498429727072845819")
}

// Clamp Poly1305 r value per RFC 8439.
// local
func poly1305Clamp(rBytes string) any {
	b0 := alAt(rBytes, 0)
	b1 := alAt(rBytes, 1)
	b2 := alAt(rBytes, 2)
	b3 := (alAt(rBytes, 3) & 15)
	b4 := (alAt(rBytes, 4) & 252)
	b5 := alAt(rBytes, 5)
	b6 := alAt(rBytes, 6)
	b7 := (alAt(rBytes, 7) & 15)
	b8 := (alAt(rBytes, 8) & 252)
	b9 := alAt(rBytes, 9)
	b10 := alAt(rBytes, 10)
	b11 := (alAt(rBytes, 11) & 15)
	b12 := (alAt(rBytes, 12) & 252)
	b13 := alAt(rBytes, 13)
	b14 := alAt(rBytes, 14)
	b15 := (alAt(rBytes, 15) & 15)
	clamped := alCat(bytesByte(b0), bytesByte(b1), bytesByte(b2), bytesByte(b3), bytesByte(b4), bytesByte(b5), bytesByte(b6), bytesByte(b7), bytesByte(b8), bytesByte(b9), bytesByte(b10), bytesByte(b11), bytesByte(b12), bytesByte(b13), bytesByte(b14), bytesByte(b15))
	return bytes32ToBigint(alCat(clamped, zeroBytes(16)))
}

// Compute Poly1305 MAC (16 bytes) over msg with one-time key (32 bytes).
func poly1305Mac(key string, msg string) any {
	r := poly1305Clamp(alSub(key, 0, 16))
	s := bytes32ToBigint(alCat(alSub(key, 16, 32), zeroBytes(16)))
	n := alLen(msg)
	__nl := func(__nl any, i any, acc any) any {
		if (i >= n) {
			final := alMod((acc + s), expt(2, 128))
			return alSub(bigintToBytes32(final), 0, 16)
		} else {
			remaining := alWrap((n - i))
			chunkLen := func() any { if (remaining > 16) { return 16 }; return remaining }()
			chunk := alSub(msg, i, alWrap((i + chunkLen)))
			blockBytes := alCat(chunk, bytesByte(1))
			blockVal := bytes32ToBigint(alCat(blockBytes, zeroBytes(alWrap((31 - chunkLen)))))
			acc_2 := alMod(((acc + blockVal) * r), poly1305P())
			return __nl(__nl, alWrap((i + 16)), acc_2)
		}
	}
	return __nl(__nl, 0, 0)
}

// Pad to 16-byte boundary.
// local
func aeadPad16(data string) any {
	rem := alMod(alLen(data), 16)
	if (rem == 0) {
		return ""
	} else {
		return zeroBytes(alWrap((16 - alInt(rem))))
	}
}

// Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct).
// local
func aeadConstruct(aad string, ct string) any {
	return alCat(aad, aeadPad16(aad), ct, aeadPad16(ct), bytesU64(alLen(aad)), bytesU64(alLen(ct)))
}

// AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
func aeadEncrypt(key string, nonce string, aad string, plaintext string) any {
	polyKey := alSub(chacha20Block(key, 0, nonce), 0, 32)
	ct := chacha20Encrypt(key, 1, nonce, plaintext)
	__th_1 := ct
	__th_2 := aeadConstruct(aad, __th_1)
	__th_3 := poly1305Mac(polyKey, __th_2)
	return alCat(ct, __th_3)
}

// AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch.
func aeadDecrypt(key string, nonce string, aad string, ciphertextTag string) any {
	total := alLen(ciphertextTag)
	if (total < 16) {
		return nil
	} else {
		ctLen := alWrap((total - 16))
		ct := alSub(ciphertextTag, 0, ctLen)
		tag := alSub(ciphertextTag, ctLen, total)
		polyKey := alSub(chacha20Block(key, 0, nonce), 0, 32)
		macData := aeadConstruct(aad, ct)
		expected := poly1305Mac(polyKey, macData)
		if alTruthy(bytesCtEq(tag, expected)) {
			return chacha20Encrypt(key, 1, nonce, ct)
		} else {
			return nil
		}
	}
}

// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
func hkdfExtract(salt string, ikm string) any {
	return hmacSha256(salt, ikm)
}

// HKDF-Expand(prk, info, length).
func hkdfExpand(prk string, info string, length int64) any {
	__nl := func(__nl any, i any, prev any, acc any) any {
		if (alLen(acc) >= length) {
			return alSub(acc, 0, length)
		} else {
			block := hmacSha256(prk, alCat(prev, info, bytesByte(i)))
			return __nl(__nl, alWrap((i + 1)), block, alCat(acc, block))
		}
	}
	return __nl(__nl, 1, "", "")
}

// TLS 1.3 HKDF-Expand-Label.
func hkdfExpandLabel(secret string, label string, context string, length int64) any {
	tlsLabel := alCat("tls13 ", label)
	hkdfLabel := alCat(bytesU16Be(length), bytesByte(alLen(tlsLabel)), tlsLabel, bytesByte(alLen(context)), context)
	return hkdfExpand(secret, hkdfLabel, length)
}

// Derive-Secret for TLS 1.3 key schedule.
func deriveSecret(secret string, label string, messages string) any {
	return hkdfExpandLabel(secret, label, sha256(messages), 32)
}

// 32 zero bytes for HKDF inputs.
// local
func zeroKey() any {
	return zeroBytes(32)
}

// Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash.
// local
func tls13DeriveHsSecrets(sharedSecret string, helloHash string) any {
	earlySecret := hkdfExtract(zeroKey(), zeroKey())
	derived := deriveSecret(earlySecret, "derived", "")
	hsSecret := hkdfExtract(derived, sharedSecret)
	cHs := hkdfExpandLabel(hsSecret, "c hs traffic", helloHash, 32)
	sHs := hkdfExpandLabel(hsSecret, "s hs traffic", helloHash, 32)
	cKey := hkdfExpandLabel(cHs, "key", "", 32)
	cIv := hkdfExpandLabel(cHs, "iv", "", 12)
	sKey := hkdfExpandLabel(sHs, "key", "", 32)
	sIv := hkdfExpandLabel(sHs, "iv", "", 12)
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

// Derive TLS 1.3 application secrets.
// local
func tls13DeriveAppSecrets(hsSecret string, fullHash string) any {
	derived := deriveSecret(hsSecret, "derived", "")
	master := hkdfExtract(derived, zeroKey())
	cAp := hkdfExpandLabel(master, "c ap traffic", fullHash, 32)
	sAp := hkdfExpandLabel(master, "s ap traffic", fullHash, 32)
	cKey := hkdfExpandLabel(cAp, "key", "", 32)
	cIv := hkdfExpandLabel(cAp, "iv", "", 12)
	sKey := hkdfExpandLabel(sAp, "key", "", 32)
	sIv := hkdfExpandLabel(sAp, "iv", "", 12)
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
// local
func tls13FinishedVerify(baseKey string, th string) any {
	fk := hkdfExpandLabel(baseKey, "finished", "", 32)
	return hmacSha256(fk, th)
}

// XOR two BigInts as 64-bit values.
// local
func bigXor64(a any, b any) any {
	a_2 := alMod(a, expt(2, 64))
	b_2 := alMod(b, expt(2, 64))
	__nl := func(__nl any, i any, acc any) any {
		if (i >= 64) {
			return acc
		} else {
			ba := alInt(alMod(alDiv(a_2, expt(2, i)), 2))
			bb := alInt(alMod(alDiv(b_2, expt(2, i)), 2))
			bx := (ba ^ bb)
			return __nl(__nl, alWrap((i + 1)), func() any { if (bx == 1) { return (acc + expt(2, i)) }; return acc }())
		}
	}
	return __nl(__nl, 0, 0)
}

// BigInt right-rotate for 64-bit values.
// local
func bigRotr64(v any, n any) any {
	return (alDiv(alMod(v, expt(2, 64)), expt(2, n)) + (alMod(v, expt(2, n)) * expt(2, (64 - n))))
}

// BigInt right-shift for 64-bit values.
// local
func bigShr64(v any, n any) any {
	return alDiv(alMod(v, expt(2, 64)), expt(2, n))
}

// BigInt 64-bit mask.
// local
func bigMask64(v any) any {
	return alMod(v, expt(2, 64))
}

// XOR three 64-bit BigInts.
// local
func xor364(a any, b any, c any) any {
	return bigXor64(bigXor64(a, b), c)
}

// SHA-512 Ch(x,y,z) bitwise.
// local
func sha512Ch(x any, y any, z any) any {
	x_2 := alMod(x, expt(2, 64))
	y_2 := alMod(y, expt(2, 64))
	z_2 := alMod(z, expt(2, 64))
	__nl := func(__nl any, i any, acc any) any {
		if (i >= 64) {
			return acc
		} else {
			bx := alInt(alMod(alDiv(x_2, expt(2, i)), 2))
			by := alInt(alMod(alDiv(y_2, expt(2, i)), 2))
			bz := alInt(alMod(alDiv(z_2, expt(2, i)), 2))
			bit := ((bx & by) ^ ((bx ^ 1) & bz))
			return __nl(__nl, alWrap((i + 1)), func() any { if (bit == 1) { return (acc + expt(2, i)) }; return acc }())
		}
	}
	return __nl(__nl, 0, 0)
}

// SHA-512 Maj(x,y,z) bitwise.
// local
func sha512Maj(x any, y any, z any) any {
	x_2 := alMod(x, expt(2, 64))
	y_2 := alMod(y, expt(2, 64))
	z_2 := alMod(z, expt(2, 64))
	__nl := func(__nl any, i any, acc any) any {
		if (i >= 64) {
			return acc
		} else {
			bx := alInt(alMod(alDiv(x_2, expt(2, i)), 2))
			by := alInt(alMod(alDiv(y_2, expt(2, i)), 2))
			bz := alInt(alMod(alDiv(z_2, expt(2, i)), 2))
			bit := (((bx & by) ^ (bx & bz)) ^ (by & bz))
			return __nl(__nl, alWrap((i + 1)), func() any { if (bit == 1) { return (acc + expt(2, i)) }; return acc }())
		}
	}
	return __nl(__nl, 0, 0)
}

// SHA-512 lowercase sigma0.
// local
func sha512S0(x any) any {
	return xor364(bigRotr64(x, 1), bigRotr64(x, 8), bigShr64(x, 7))
}

// SHA-512 lowercase sigma1.
// local
func sha512S1(x any) any {
	return xor364(bigRotr64(x, 19), bigRotr64(x, 61), bigShr64(x, 6))
}

// SHA-512 uppercase Sigma0.
// local
func sha512CapS0(x any) any {
	return xor364(bigRotr64(x, 28), bigRotr64(x, 34), bigRotr64(x, 39))
}

// SHA-512 uppercase Sigma1.
// local
func sha512CapS1(x any) any {
	return xor364(bigRotr64(x, 14), bigRotr64(x, 18), bigRotr64(x, 41))
}

// Read 64-bit big-endian from byte string.
// local
func getU64Be(s string, i int64) any {
	__nl := func(__nl any, j any, acc any) any {
		if (j >= 8) {
			return acc
		} else {
			return __nl(__nl, alWrap((j + 1)), ((acc * 256) + alAt(s, alWrap((i + j)))))
		}
	}
	return __nl(__nl, 0, 0)
}

// Encode 64-bit BigInt as 8 big-endian bytes.
// local
func putU64Be(v any) any {
	return bytesFromList(
		func() any {
			__nl := func(__nl any, i any, acc any) any {
				if (i >= 8) {
					return acc
				} else {
					return __nl(__nl, alWrap((i + 1)), alCons(alInt(alMod(alDiv(v, expt(2, alWrap((i * 8)))), 256)), acc))
				}
			}
			return __nl(__nl, 0, nil)
		}(),
	)
}

// SHA-512 round constants.
// local
func sha512K() any {
	return []any{
		4794697086780616226,
		8158064640168781261,
		alBigInt("13096744586834688815"),
		alBigInt("16840607885511220156"),
		4131703408338449720,
		6480981068601479193,
		alBigInt("10538285296894168987"),
		alBigInt("12329834152419229976"),
		alBigInt("15566598209576043074"),
		1334009975649890238,
		2608012711638119052,
		6128411473006802146,
		8268148722764581231,
		alBigInt("9286055187155687089"),
		alBigInt("11230858885718282805"),
		alBigInt("13951009754708518548"),
		alBigInt("16472876342353939154"),
		alBigInt("17275323862435702243"),
		1135362057144423861,
		2597628984639134821,
		3308224258029322869,
		5365058923640841347,
		6679025012923562964,
		8573033837759648693,
		alBigInt("10970295158949994411"),
		alBigInt("12119686244451234320"),
		alBigInt("12683024718118986047"),
		alBigInt("13788192230050041572"),
		alBigInt("14330467153632333762"),
		alBigInt("15395433587784984357"),
		489312712824947311,
		1452737877330783856,
		2861767655752347644,
		3322285676063803686,
		5560940570517711597,
		5996557281743188959,
		7280758554555802590,
		8532644243296465576,
		alBigInt("9350256976987008742"),
		alBigInt("10552545826968843579"),
		alBigInt("11727347734174303076"),
		alBigInt("12113106623233404929"),
		alBigInt("14000437183269869457"),
		alBigInt("14369950271660146224"),
		alBigInt("15101387698204529176"),
		alBigInt("15463397548674623760"),
		alBigInt("17586052441742319658"),
		1182934255886127544,
		1847814050463011016,
		2177327727835720531,
		2830643537854262169,
		3796741975233480872,
		4115178125766777443,
		5681478168544905931,
		6601373596472566643,
		7507060721942968483,
		8399075790359081724,
		8693463985226723168,
		alBigInt("9568029438360202098"),
		alBigInt("10144078919501101548"),
		alBigInt("10430055236837252648"),
		alBigInt("11840083180663258601"),
		alBigInt("13761210420658862357"),
		alBigInt("14299343276471374635"),
		alBigInt("14566680578165727644"),
		alBigInt("15097957966210449927"),
		alBigInt("16922976911328602910"),
		alBigInt("17689382322260857208"),
		500013540394364858,
		748580250866718886,
		1242879168328830382,
		1977374033974150939,
		2944078676154940804,
		3659926193048069267,
		4368137639120453308,
		4836135668995329356,
		5532061633213252278,
		6448918945643986474,
		6902733635092675308,
		7801388544844847127,
	}
}

// SHA-512 initial hash values.
// local
func sha512H0() any {
	return []any{
		7640891576956012808,
		alBigInt("13503953896175478587"),
		4354685564936845355,
		alBigInt("11912009170470909681"),
		5840696475078001361,
		alBigInt("11170449401992604703"),
		2270897969802886507,
		6620516959819538809,
	}
}

// Pad message for SHA-512.
// local
func sha512Pad(msg string) any {
	ml := alLen(msg)
	mlBits := (ml * 8)
	padded := alCat(msg, bytesByte(128))
	pl := alLen(padded)
	rem := alMod(pl, 128)
	zerosNeeded := func() any { if (alInt(rem) > 112) { return alWrap((240 - alInt(rem))) }; return alWrap((112 - alInt(rem))) }()
	padded_2 := alCat(padded, zeroBytes(zerosNeeded))
	padded_3 := alCat(padded_2, putU64Be(0), putU64Be(mlBits))
	return padded_3
}

// Process one SHA-512 block (128 bytes).
// local
func sha512Block(blk string, h []any) any {
	k := sha512K()
	w := func() any {
		__nl := func(__nl any, i any, wv any) any {
			if (i >= 80) {
				return wv
			} else if (i < 16) {
				return __nl(__nl, alWrap((i + 1)), alPut(wv, i, getU64Be(blk, alWrap((i * 8)))))
			} else {
				w2 := alAt(wv, alWrap((i - 2)))
				w7 := alAt(wv, alWrap((i - 7)))
				w15 := alAt(wv, alWrap((i - 15)))
				w16 := alAt(wv, alWrap((i - 16)))
				val := bigMask64((sha512S1(w2) + (w7 + (sha512S0(w15) + w16))))
				return __nl(__nl, alWrap((i + 1)), alPut(wv, i, val))
			}
		}
		return __nl(__nl, 0, []any{
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
			0,
		})
	}()
	__nl := func(__nl any, i any, a any, b any, c any, d any, e any, f any, g any, hh any) any {
		if (i >= 80) {
			return []any{
				bigMask64((alAt(h, 0) + a)),
				bigMask64((alAt(h, 1) + b)),
				bigMask64((alAt(h, 2) + c)),
				bigMask64((alAt(h, 3) + d)),
				bigMask64((alAt(h, 4) + e)),
				bigMask64((alAt(h, 5) + f)),
				bigMask64((alAt(h, 6) + g)),
				bigMask64((alAt(h, 7) + hh)),
			}
		} else {
			t1 := bigMask64((hh + (sha512CapS1(e) + (sha512Ch(e, f, g) + (alAt(k, i) + alAt(w, i))))))
			t2 := bigMask64((sha512CapS0(a) + sha512Maj(a, b, c)))
			return __nl(__nl, alWrap((i + 1)), bigMask64((t1 + t2)), a, b, c, bigMask64((d + t1)), e, f, g)
		}
	}
	return __nl(__nl, 0, alAt(h, 0), alAt(h, 1), alAt(h, 2), alAt(h, 3), alAt(h, 4), alAt(h, 5), alAt(h, 6), alAt(h, 7))
}

// Compute SHA-512 hash (64-byte raw digest).
func sha512(msg string) any {
	padded := sha512Pad(msg)
	nblocks := alDiv(alLen(padded), 128)
	__nl := func(__nl any, i any, h any) any {
		if (i >= nblocks) {
			return bytesConcat(
				func() any {
					__nl_2 := func(__nl any, j any, acc any) any {
						if (j >= 8) {
							return reverse(acc)
						} else {
							return __nl(__nl, alWrap((j + 1)), alCons(putU64Be(alAt(h, j)), acc))
						}
					}
					return __nl_2(__nl_2, 0, nil)
				}(),
			)
		} else {
			return __nl(__nl, alWrap((i + 1)), sha512Block(alSub(padded, alWrap((i * 128)), alWrap((alWrap((i + 1)) * 128))), h))
		}
	}
	return __nl(__nl, 0, sha512H0())
}

// Ed25519 prime (same as X25519).
// local
func edP() any {
	return x25519P()
}

// Ed25519 curve constant d = -121665 / 121666 mod p.
// local
func edD() any {
	return alBigInt("37095705934669439343138083508754565189542113879843219016388785533085940283555")
}

// Ed25519 group order L.
// local
func edL() any {
	return alBigInt("7237005577332262213973186563042994240857116359379907606001950938285454250989")
}

// Ed25519 base point y coordinate (4/5 mod p).
// local
func edBy() any {
	return alBigInt("46316835694926478169428394003475163141307993866256225615783033603165251855960")
}

// Recover x from y for Ed25519.
// local
func edRecoverX(y any) any {
	y2 := fpMul(y, y)
	num := fpSub(y2, 1)
	den := fpAdd(fpMul(edD(), y2), 1)
	x2 := fpMul(num, fpInv(den))
	x := fpPow(x2, alDiv((edP() + 3), 8))
	x_2 := func() any { if (!(fpMul(x, x) == x2)) { return fpMul(x, fpPow(2, alDiv((edP() - 1), 4))) }; return x }()
	x_3 := func() any { if (alMod(x_2, 2) == 1) { return fpSub(edP(), x_2) }; return x_2 }()
	return x_3
}

// Ed25519 base point x coordinate.
// local
func edBx() any {
	return alBigInt("15112221349535400772501151409588531511454012693041857206046113283949847762202")
}

// Ed25519 base point in extended coordinates (x, y, z, t).
// local
func edB() any {
	return []any{edBx(), edBy(), 1, fpMul(edBx(), edBy())}
}

// Ed25519 identity point.
// local
func edIdentity() any {
	return []any{0, 1, 1, 0}
}

// Ed25519 extended point addition.
// local
func edPointAdd(p1 any, p2 any) any {
	x1 := nth(0, p1)
	y1 := nth(1, p1)
	z1 := nth(2, p1)
	t1 := nth(3, p1)
	x2 := nth(0, p2)
	y2 := nth(1, p2)
	z2 := nth(2, p2)
	t2 := nth(3, p2)
	a := fpMul(fpSub(y1, x1), fpSub(y2, x2))
	b := fpMul(fpAdd(y1, x1), fpAdd(y2, x2))
	c := fpMul(fpMul(2, fpMul(edD(), t1)), t2)
	dd := fpMul(2, fpMul(z1, z2))
	e := fpSub(b, a)
	f := fpSub(dd, c)
	g := fpAdd(dd, c)
	hv := fpAdd(b, a)
	x3 := fpMul(e, f)
	y3 := fpMul(g, hv)
	t3 := fpMul(e, hv)
	z3 := fpMul(f, g)
	return []any{x3, y3, z3, t3}
}

// Ed25519 scalar multiplication via double-and-add.
// local
func edScalarmult(scalar any, point any) any {
	__nl := func(__nl any, i any, acc any) any {
		if (i < 0) {
			return acc
		} else {
			acc2 := edPointAdd(acc, acc)
			bit := alInt(alMod(alDiv(scalar, expt(2, i)), 2))
			acc2_2 := func() any { if (bit == 1) { return edPointAdd(acc2, point) }; return acc2 }()
			return __nl(__nl, alWrap((i - 1)), acc2_2)
		}
	}
	return __nl(__nl, 255, edIdentity())
}

// Encode Ed25519 point to 32 bytes.
// local
func edEncodePoint(pt any) any {
	x := nth(0, pt)
	y := nth(1, pt)
	z := nth(2, pt)
	zi := fpInv(z)
	xn := fpMul(x, zi)
	yn := fpMul(y, zi)
	enc := bigintToBytes32(yn)
	if (alMod(xn, 2) == 1) {
		return alCat(alSub(enc, 0, 31), bytesByte((alAt(enc, 31) | 128)))
	} else {
		return enc
	}
}

// Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
// local
func edDecodePoint(s string) any {
	y := bytes32ToBigint(alCat(alSub(s, 0, 31), bytesByte((alAt(s, 31) & 127))))
	xSign := (alAt(s, 31) & 128)
	if (y >= edP()) {
		return nil
	} else {
		y2 := fpMul(y, y)
		num := fpSub(y2, 1)
		den := fpAdd(fpMul(edD(), y2), 1)
		x2 := fpMul(num, fpInv(den))
		x := fpPow(x2, alDiv((edP() + 3), 8))
		x_2 := func() any { if (!(fpMul(x, x) == x2)) { return fpMul(x, fpPow(2, alDiv((edP() - 1), 4))) }; return x }()
		if (!(fpMul(x_2, x_2) == x2)) {
			return nil
		} else if ((x_2 == 0) && (!(xSign == 0))) {
			return nil
		} else {
			x_3 := func() any {
				if ((alMod(x_2, 2) == 0) && (!(xSign == 0))) {
					return fpSub(edP(), x_2)
				} else if ((alMod(x_2, 2) == 1) && (xSign == 0)) {
					return fpSub(edP(), x_2)
				} else {
					return x_2
				}
			}()
			return []any{x_3, y, 1, fpMul(x_3, y)}
		}
	}
}

// Expand Ed25519 secret: returns (cons scalar prefix).
// local
func edExpandSecret(seed string) any {
	h := sha512(seed)
	aBytes := alSub(h, 0, 32)
	b0 := (alAt(aBytes, 0) & 248)
	b31 := ((alAt(aBytes, 31) & 63) | 64)
	a := bytes32ToBigint(alCat(bytesByte(b0), alSub(aBytes, 1, 31), bytesByte(b31)))
	return alCons(a, alSub(h, 32, 64))
}

// Compute Ed25519 public key from seed.
// local
func ed25519Pubkey(seed string) any {
	expanded := edExpandSecret(seed)
	a := alHead(expanded)
	return edEncodePoint(edScalarmult(a, edB()))
}

// Reduce 64-byte hash mod L.
// local
func edHashToScalar(h string) any {
	__nl := func(__nl any, i any, acc any) any {
		if (i < 0) {
			return alMod(acc, edL())
		} else {
			return __nl(__nl, alWrap((i - 1)), ((acc * 256) + alAt(h, i)))
		}
	}
	return __nl(__nl, 63, 0)
}

// Sign a message with Ed25519 (returns 64-byte signature).
func ed25519Sign(seed string, msg string) any {
	expanded := edExpandSecret(seed)
	a := alHead(expanded)
	prefix := alTail(expanded)
	pub := edEncodePoint(edScalarmult(a, edB()))
	rHash := sha512(alCat(prefix, msg))
	rSc := edHashToScalar(rHash)
	rEnc := edEncodePoint(edScalarmult(rSc, edB()))
	kHash := sha512(alCat(rEnc, pub, msg))
	k := edHashToScalar(kHash)
	sv := alMod((rSc + (k * a)), edL())
	return alCat(rEnc, bigintToBytes32(sv))
}

// Verify Ed25519 signature with strict validation.
func ed25519Verify(pub string, msg string, sig string) any {
	if ((!(alLen(pub) == 32)) || (!(alLen(sig) == 64))) {
		return nil
	} else {
		rBytes := alSub(sig, 0, 32)
		sv := bytes32ToBigint(alSub(sig, 32, 64))
		if ((sv < 0) || (sv >= edL())) {
			return nil
		} else {
			rPt := edDecodePoint(rBytes)
			aPt := edDecodePoint(pub)
			if ((rPt == nil) || (aPt == nil)) {
				return nil
			} else if ((nth(0, aPt) == 0) && (nth(1, aPt) == 1)) {
				return nil
			} else {
				cofactorEnc := edEncodePoint(edScalarmult(8, aPt))
				if alEqual(cofactorEnc, edEncodePoint(edIdentity())) {
					return nil
				} else {
					kHash := sha512(alCat(rBytes, pub, msg))
					k := edHashToScalar(kHash)
					sb := edScalarmult(sv, edB())
					ka := edScalarmult(k, aPt)
					rka := edPointAdd(rPt, ka)
					lhs := edEncodePoint(sb)
					rhs := edEncodePoint(rka)
					return alEqual(lhs, rhs)
				}
			}
		}
	}
}

// DER encode length.
// local
func derLength(n int64) any {
	if (n < 128) {
		return bytesByte(n)
	} else if (n < 256) {
		return alCat(bytesByte(129), bytesByte(n))
	} else {
		return alCat(bytesByte(130), bytesU16Be(n))
	}
}

// DER wrap content with tag.
// local
func derWrap(tag int64, content string) any {
	return alCat(bytesByte(tag), derLength(alLen(content)), content)
}

// DER SEQUENCE.
// local
func derSeq(content any) any {
	return derWrap(48, content)
}

// DER BIT STRING with 0 unused bits.
// local
func derBitstring(content string) any {
	return derWrap(3, alCat(bytesByte(0), content))
}

// Ed25519 OID: 1.3.101.112.
// local
func ed25519Oid() any {
	return alCat(bytesByte(6), bytesByte(3), bytesByte(43), bytesByte(101), bytesByte(112))
}

// Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
// !caps: !fs-ro
func acrTlsSelfSignedCert() any {
	seed := randomBytes(32)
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
	return alCons(cert, seed)
}

// Write a TLS plaintext record to fd.
// local
// !caps: !io
func tlsWriteRecord(fd int64, ct int64, body string) any {
	hdr := alCat(bytesByte(ct), bytesByte(3), bytesByte(3), bytesU16Be(alLen(body)))
	return acrTcpWrite(fd, alCat(hdr, body), 10000)
}

// Build nonce by XORing IV with sequence number.
// local
func tlsNonce(iv string, seq int64) any {
	seqBytes := alCat(zeroBytes(4), bytesU64Be(seq))
	return bytesXor(iv, seqBytes)
}

// Write an encrypted TLS 1.3 record.
// local
// !caps: !io
func tlsWriteEnc(fd int64, key string, iv string, seq int64, ct int64, body string) any {
	inner := alCat(body, bytesByte(ct))
	nonce := tlsNonce(iv, seq)
	encLen := alWrap((alLen(inner) + 16))
	aad := alCat(bytesByte(23), bytesByte(3), bytesByte(3), bytesU16Be(encLen))
	encrypted := aeadEncrypt(key, nonce, aad, inner)
	return acrTcpWrite(fd, alCat(aad, encrypted), 10000)
}

// Tail-recursive helper reading exact remaining bytes from fd.
// local
// !caps: !io
func tcpReadExactLoop(fd int64, remaining int64, timeoutMs int64, acc string) any {
	if (remaining <= 0) {
		return acc
	} else {
		chunk := acrTcpRead(fd, remaining, timeoutMs)
		if ((chunk == nil) || alEqual(chunk, "")) {
			return nil
		} else {
			return tcpReadExactLoop(fd, alWrap((remaining - alLen(chunk))), timeoutMs, alCat(acc, chunk))
		}
	}
}

// Read exactly n bytes from fd.
// local
// !caps: !io
func tcpReadExact(fd int64, n int64, timeoutMs int64) any {
	return tcpReadExactLoop(fd, n, timeoutMs, "")
}

// Read one TLS record. Returns (cons content-type body) or nil.
// local
// !caps: !io
func tlsReadRecord(fd int64, timeoutMs int64) any {
	hdr := tcpReadExact(fd, 5, timeoutMs)
	if (hdr == nil) {
		return nil
	} else {
		ct := alAt(hdr, 0)
		recLen := u16BeAt(hdr, 3)
		body := tcpReadExact(fd, recLen, timeoutMs)
		if (body == nil) {
			return nil
		} else {
			return alCons(ct, body)
		}
	}
}

// Decrypt a TLS 1.3 encrypted record. Returns (cons inner-ct plaintext) or nil.
// local
func tlsDecryptRecord(body string, key string, iv string, seq int64) any {
	nonce := tlsNonce(iv, seq)
	aad := alCat(bytesByte(23), bytesByte(3), bytesByte(3), bytesU16Be(alLen(body)))
	inner := aeadDecrypt(key, nonce, aad, body)
	if (inner == nil) {
		return nil
	} else {
		__nl := func(__nl any, i any) any {
			if (i < 0) {
				return nil
			} else {
				b := alAt(inner, i)
				if (b == 0) {
					return __nl(__nl, alWrap((i - 1)))
				} else {
					return alCons(b, alSub(inner, 0, i))
				}
			}
		}
		return __nl(__nl, alWrap((alLen(inner) - 1)))
	}
}

// Build ClientHello handshake message.
// local
func tlsBuildClientHello(random string, pubKey string) any {
	ciphers := alCat(bytesU16Be(2), bytesByte(19), bytesByte(3))
	comp := alCat(bytesByte(1), bytesByte(0))
	extVer := alCat(bytesU16Be(43), bytesU16Be(3), bytesByte(2), bytesByte(3), bytesByte(4))
	extGrp := alCat(bytesU16Be(10), bytesU16Be(4), bytesU16Be(2), bytesU16Be(29))
	extSig := alCat(bytesU16Be(13), bytesU16Be(4), bytesU16Be(2), bytesByte(8), bytesByte(7))
	ke := alCat(bytesU16Be(29), bytesU16Be(32), pubKey)
	extKs := alCat(bytesU16Be(51), bytesU16Be(alWrap((2 + alLen(ke)))), bytesU16Be(alLen(ke)), ke)
	sniHost := "localhost"
	sniE := alCat(bytesByte(0), bytesU16Be(alLen(sniHost)), sniHost)
	extSni := alCat(bytesU16Be(0), bytesU16Be(alWrap((2 + alLen(sniE)))), bytesU16Be(alLen(sniE)), sniE)
	exts := alCat(extSni, extVer, extGrp, extSig, extKs)
	chBody := alCat(bytesByte(3), bytesByte(3), random, bytesByte(0), ciphers, comp, bytesU16Be(alLen(exts)), exts)
	return alCat(bytesByte(1), bytesU24Be(alLen(chBody)), chBody)
}

// Build ServerHello handshake message.
// local
func tlsBuildServerHello(random string, pubKey string, sessionId string) any {
	extVer := alCat(bytesU16Be(43), bytesU16Be(2), bytesByte(3), bytesByte(4))
	extKs := alCat(bytesU16Be(51), bytesU16Be(36), bytesU16Be(29), bytesU16Be(32), pubKey)
	exts := alCat(extVer, extKs)
	shBody := alCat(bytesByte(3), bytesByte(3), random, bytesByte(alLen(sessionId)), sessionId, bytesByte(19), bytesByte(3), bytesByte(0), bytesU16Be(alLen(exts)), exts)
	return alCat(bytesByte(2), bytesU24Be(alLen(shBody)), shBody)
}

// Parse ServerHello to extract X25519 public key (fully bounds-checked).
// local
func tlsParseServerHello(sh string) any {
	slen := alLen(sh)
	if ((slen < 4) || (!(alAt(sh, 0) == 2))) {
		return nil
	} else {
		blen := u24BeAt(sh, 1)
		if (alWrap((4 + blen)) > slen) {
			return nil
		} else {
			b := alSub(sh, 4, alWrap((4 + blen)))
			bn := alLen(b)
			if (bn < 40) {
				return nil
			} else {
				sidLen := alAt(b, 34)
				off := alWrap((38 + sidLen))
				if (alWrap((off + 2)) > bn) {
					return nil
				} else {
					extLen := u16BeAt(b, off)
					estart := alWrap((off + 2))
					eend := alWrap((estart + extLen))
					if (eend > bn) {
						return nil
					} else {
						__nl := func(__nl any, i any) any {
							if (i >= eend) {
								return nil
							} else if (alWrap((i + 4)) > eend) {
								return nil
							} else {
								etype := u16BeAt(b, i)
								elen := u16BeAt(b, alWrap((i + 2)))
								eoff := alWrap((i + 4))
								if (alWrap((eoff + elen)) > eend) {
									return nil
								} else if (etype == 51) {
									if (elen < 4) {
										return nil
									} else {
										klen := u16BeAt(b, alWrap((eoff + 2)))
										if (alWrap((alWrap((eoff + 4)) + klen)) > alWrap((eoff + elen))) {
											return nil
										} else {
											return alSub(b, alWrap((eoff + 4)), alWrap((alWrap((eoff + 4)) + klen)))
										}
									}
								} else {
									return __nl(__nl, alWrap((eoff + elen)))
								}
							}
						}
						return __nl(__nl, estart)
					}
				}
			}
		}
	}
}

// Parse ClientHello to extract X25519 public key (bounds-checked).
// local
func tlsParseClientHello(ch string) any {
	clen := alLen(ch)
	if ((clen < 4) || (!(alAt(ch, 0) == 1))) {
		return nil
	} else {
		blen := u24BeAt(ch, 1)
		if (alWrap((4 + blen)) > clen) {
			return nil
		} else {
			b := alSub(ch, 4, alWrap((4 + blen)))
			bn := alLen(b)
			if (bn < 38) {
				return nil
			} else {
				sidLen := alAt(b, 34)
				off := alWrap((35 + sidLen))
				if (alWrap((off + 2)) > bn) {
					return nil
				} else {
					csLen := u16BeAt(b, off)
					off_2 := alWrap((alWrap((off + 2)) + csLen))
					if (alWrap((off_2 + 1)) > bn) {
						return nil
					} else {
						cmLen := alAt(b, off_2)
						off_3 := alWrap((alWrap((off_2 + 1)) + cmLen))
						if (alWrap((off_3 + 2)) > bn) {
							return nil
						} else {
							extLen := u16BeAt(b, off_3)
							estart := alWrap((off_3 + 2))
							eend := alWrap((estart + extLen))
							if (eend > bn) {
								return nil
							} else {
								__nl := func(__nl any, i any) any {
									if (i >= eend) {
										return nil
									} else if (alWrap((i + 4)) > eend) {
										return nil
									} else {
										etype := u16BeAt(b, i)
										elen := u16BeAt(b, alWrap((i + 2)))
										eoff := alWrap((i + 4))
										if (alWrap((eoff + elen)) > eend) {
											return nil
										} else if (etype == 51) {
											si := alWrap((eoff + 2))
											__nl_2 := func(__nl any, j any) any {
												if (j >= alWrap((eoff + elen))) {
													return nil
												} else if (alWrap((j + 4)) > eend) {
													return nil
												} else {
													grp := u16BeAt(b, j)
													klen := u16BeAt(b, alWrap((j + 2)))
													if (alWrap((alWrap((j + 4)) + klen)) > eend) {
														return nil
													} else if (grp == 29) {
														return alSub(b, alWrap((j + 4)), alWrap((alWrap((j + 4)) + klen)))
													} else {
														return __nl(__nl, alWrap((alWrap((j + 4)) + klen)))
													}
												}
											}
											return __nl_2(__nl_2, si)
										} else {
											return __nl(__nl, alWrap((eoff + elen)))
										}
									}
								}
								return __nl(__nl, estart)
							}
						}
					}
				}
			}
		}
	}
}

// Extract session ID from ClientHello (bounds-checked).
// local
func tlsParseChSessionId(ch string) any {
	if (alLen(ch) < 39) {
		return ""
	} else {
		b := alSub(ch, 4, alLen(ch))
		sidLen := alAt(b, 34)
		if ((sidLen == 0) || (alWrap((35 + sidLen)) > alLen(b))) {
			return ""
		} else {
			return alSub(b, 35, alWrap((35 + sidLen)))
		}
	}
}

// Build EncryptedExtensions (empty).
// local
func tlsBuildEe() any {
	body := bytesU16Be(0)
	return alCat(bytesByte(8), bytesU24Be(alLen(body)), body)
}

// Build Certificate message.
// local
func tlsBuildCert(certDer string) any {
	entry := alCat(bytesU24Be(alLen(certDer)), certDer, bytesU16Be(0))
	clist := alCat(bytesByte(0), bytesU24Be(alLen(entry)), entry)
	return alCat(bytesByte(11), bytesU24Be(alLen(clist)), clist)
}

// Build CertificateVerify message.
// local
func tlsBuildCv(seed string, th string) any {
	ctx := alCat(bytesFromList(
		func() any {
			__nl := func(__nl any, i any, acc any) any {
				if (i >= 64) {
					return reverse(acc)
				} else {
					return __nl(__nl, alWrap((i + 1)), alCons(32, acc))
				}
			}
			return __nl(__nl, 0, nil)
		}(),
	), "TLS 1.3, server CertificateVerify", bytesByte(0), th)
	sig := ed25519Sign(seed, ctx)
	body := alCat(bytesByte(8), bytesByte(7), bytesU16Be(alLen(sig)), sig)
	return alCat(bytesByte(15), bytesU24Be(alLen(body)), body)
}

// Build Finished message.
// local
func tlsBuildFinished(baseKey string, th string) any {
	verify := tls13FinishedVerify(baseKey, th)
	return alCat(bytesByte(20), bytesU24Be(alLen(verify)), verify)
}

// Internal TLS 1.3 client connector with optional 32-byte pinned Ed25519 public key ("" disables pin).
// local
// !caps: (!io !fs-ro)
func tlsConnectImpl(host string, port int64, pinPub string, timeoutMs int64) any {
	fd := acrTcpConnect(host, port, timeoutMs)
	if (fd == nil) {
		return nil
	} else {
		priv := randomBytes(32)
		pub := x25519Base(priv)
		cr := randomBytes(32)
		ch := tlsBuildClientHello(cr, pub)
		wr := tlsWriteRecord(fd, 22, ch)
		rec := tlsReadRecord(fd, timeoutMs)
		if (rec == nil) {
			_ = acrTcpClose(fd)
			return nil
		} else {
			sh := alTail(rec)
			spub := tlsParseServerHello(sh)
			if ((spub == nil) || (!(alLen(spub) == 32))) {
				_ = acrTcpClose(fd)
				return nil
			} else {
				shared := x25519Scalarmult(priv, spub)
				if alTruthy(bytesCtEq(shared, zeroBytes(32))) {
					_ = acrTcpClose(fd)
					return nil
				} else {
					hh := sha256(alCat(ch, sh))
					hk := tls13DeriveHsSecrets(shared, hh)
					return tlsClientProcessHs(fd, hk, ch, sh, pinPub, timeoutMs)
				}
			}
		}
	}
}

// Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
// Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
// !caps: (!io !fs-ro)
func acrTlsConnectPinned(host string, port int64, expectedPub string, timeoutMs int64) any {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return tlsConnectImpl(host, port, expectedPub, timeoutMs)
	}
}

// Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
// Use acr-tls-connect-pinned when authenticating a specific server identity.
// !caps: (!io !fs-ro)
func acrTlsConnect(host string, port int64, timeoutMs int64) any {
	return tlsConnectImpl(host, port, "", timeoutMs)
}

// Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
// local
func derReadTlv(buf string, off int64, end int64) any {
	if (alWrap((off + 2)) > end) {
		return nil
	} else {
		tag := alAt(buf, off)
		l0 := alAt(buf, alWrap((off + 1)))
		if (l0 < 128) {
			vstart := alWrap((off + 2))
			vend := alWrap((alWrap((off + 2)) + l0))
			if (vend > end) {
				return nil
			} else {
				return []any{tag, vstart, vend, vend}
			}
		} else if (l0 == 129) {
			if (alWrap((off + 3)) > end) {
				return nil
			} else {
				vlen := alAt(buf, alWrap((off + 2)))
				vstart := alWrap((off + 3))
				vend := alWrap((vstart + vlen))
				if (vend > end) {
					return nil
				} else {
					return []any{tag, vstart, vend, vend}
				}
			}
		} else if (l0 == 130) {
			if (alWrap((off + 4)) > end) {
				return nil
			} else {
				vlen := (alWrap(alShl(alAt(buf, alWrap((off + 2))), 8)) | alAt(buf, alWrap((off + 3))))
				vstart := alWrap((off + 4))
				vend := alWrap((vstart + vlen))
				if (vend > end) {
					return nil
				} else {
					return []any{tag, vstart, vend, vend}
				}
			}
		} else {
			return nil
		}
	}
}

// Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER.
// local
func derSkipN(buf string, off int64, end int64, n int64) int64 {
	if (n <= 0) {
		return off
	} else {
		tlv := derReadTlv(buf, off, end)
		if (tlv == nil) {
			return -1
		} else {
			return derSkipN(buf, nth(3, tlv), end, alWrap((n - 1)))
		}
	}
}

// Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo.
// local
func tlsExtractCertEd25519Pub(certDer string) any {
	n := alLen(certDer)
	cTlv := derReadTlv(certDer, 0, n)
	if ((cTlv == nil) || (!(nth(0, cTlv) == 48))) {
		return nil
	} else {
		tbs := derReadTlv(certDer, nth(1, cTlv), nth(2, cTlv))
		if ((tbs == nil) || (!(nth(0, tbs) == 48))) {
			return nil
		} else {
			tstart := nth(1, tbs)
			tend := nth(2, tbs)
			first := derReadTlv(certDer, tstart, tend)
			if (first == nil) {
				return nil
			} else {
				afterVer := func() any { if (nth(0, first) == 160) { return nth(3, first) }; return tstart }()
				spkiOff := derSkipN(certDer, afterVer, tend, 5)
				if (spkiOff < 0) {
					return nil
				} else {
					spki := derReadTlv(certDer, spkiOff, tend)
					if ((spki == nil) || (!(nth(0, spki) == 48))) {
						return nil
					} else {
						alg := derReadTlv(certDer, nth(1, spki), nth(2, spki))
						bs := func() any { if (alg == nil) { return nil }; return derReadTlv(certDer, nth(3, alg), nth(2, spki)) }()
						if ((alg == nil) || (!(nth(0, alg) == 48)) || (bs == nil) || (!(nth(0, bs) == 3))) {
							return nil
						} else {
							oidTlv := derReadTlv(certDer, nth(1, alg), nth(2, alg))
							bsStart := nth(1, bs)
							bsEnd := nth(2, bs)
							if ((oidTlv == nil) ||
								(!(nth(0, oidTlv) == 6)) ||
								(!(alEqual(alSub(certDer, nth(1, oidTlv), nth(2, oidTlv)), bytesConcat([]any{bytesByte(43), bytesByte(101), bytesByte(112)})))) ||
								(!(alWrap((bsEnd - bsStart)) == 33)) ||
								(!(alAt(certDer, bsStart) == 0))) {
								return nil
							} else {
								return alSub(certDer, alWrap((bsStart + 1)), bsEnd)
							}
						}
					}
				}
			}
		}
	}
}

// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
func acrTlsCertPubkey(certDer string) any {
	return tlsExtractCertEd25519Pub(certDer)
}

// Extract leaf certificate DER bytes from a TLS Certificate handshake message.
// local
func tlsExtractLeafCert(msg string) any {
	n := alLen(msg)
	if (n < 11) {
		return nil
	} else {
		certLen := u24BeAt(msg, 8)
		if (alWrap((11 + certLen)) > n) {
			return nil
		} else {
			return alSub(msg, 11, alWrap((11 + certLen)))
		}
	}
}

// Build CertificateVerify context bytes for signature verification.
// local
func tlsCvContext(thHash string) any {
	return alCat(bytesFromList(
		func() any {
			__nl := func(__nl any, i any, acc any) any {
				if (i >= 64) {
					return reverse(acc)
				} else {
					return __nl(__nl, alWrap((i + 1)), alCons(32, acc))
				}
			}
			return __nl(__nl, 0, nil)
		}(),
	), "TLS 1.3, server CertificateVerify", bytesByte(0), thHash)
}

// Parse and verify CertificateVerify message; returns t if valid, nil otherwise.
// local
func tlsVerifyCv(msg string, certPub string, transcript string) any {
	if (alLen(msg) < 8) {
		return nil
	} else {
		schemeHi := alAt(msg, 4)
		schemeLo := alAt(msg, 5)
		sigLen := u16BeAt(msg, 6)
		if ((!(schemeHi == 8)) || (!(schemeLo == 7))) {
			return nil
		} else if (!(sigLen == 64)) {
			return nil
		} else if (alLen(msg) < alWrap((8 + sigLen))) {
			return nil
		} else {
			sig := alSub(msg, 8, alWrap((8 + sigLen)))
			ctx := tlsCvContext(sha256(transcript))
			return ed25519Verify(certPub, ctx, sig)
		}
	}
}

// Parse handshake messages, authenticating Certificate (plus optional pubkey pin), CertificateVerify, and Finished.
// Returns (list 'done full-tr) | (list 'more tr remaining seen-cert seen-cv cert-pub) | 'err.
// local
func tlsClientConsumeHs(buf string, off int64, tr string, sHs string, pinPub string, seenCert bool, seenCv bool, certPub string) any {
	n := alLen(buf)
	if (off >= n) {
		return []any{alSym("more"), tr, "", seenCert, seenCv, certPub}
	} else if (alWrap((off + 4)) > n) {
		return []any{alSym("more"), tr, alSub(buf, off, n), seenCert, seenCv, certPub}
	} else {
		ht := alAt(buf, off)
		mlen := alWrap((alWrap(alShl(alAt(buf, alWrap((off + 1))), 16)) + alWrap((alWrap(alShl(alAt(buf, alWrap((off + 2))), 8)) + alAt(buf, alWrap((off + 3)))))))
		end := alWrap((alWrap((off + 4)) + mlen))
		if (end > n) {
			return []any{alSym("more"), tr, alSub(buf, off, n), seenCert, seenCv, certPub}
		} else {
			msg := alSub(buf, off, end)
			if (ht == 11) {
				leaf := tlsExtractLeafCert(msg)
				pub := func() any { if (leaf == nil) { return nil }; return tlsExtractCertEd25519Pub(leaf) }()
				if ((pub == nil) || ((alLen(pinPub) > 0) && (!(alTruthy(bytesCtEq(pub, pinPub)))))) {
					return alSym("err")
				} else {
					return tlsClientConsumeHs(buf, end, alCat(tr, msg), sHs, pinPub, true, seenCv, pub)
				}
			} else if (ht == 15) {
				if (!alTruthy(seenCert)) {
					return alSym("err")
				} else if (!(alTruthy(tlsVerifyCv(msg, certPub, tr)))) {
					return alSym("err")
				} else {
					return tlsClientConsumeHs(buf, end, alCat(tr, msg), sHs, pinPub, seenCert, true, certPub)
				}
			} else if (ht == 20) {
				if ((!alTruthy(seenCert)) || (!alTruthy(seenCv))) {
					return alSym("err")
				} else {
					expected := tls13FinishedVerify(sHs, sha256(tr))
					got := alSub(msg, 4, alLen(msg))
					if alTruthy(bytesCtEq(got, expected)) {
						return []any{alSym("done"), alCat(tr, msg)}
					} else {
						return alSym("err")
					}
				}
			} else {
				return tlsClientConsumeHs(buf, end, alCat(tr, msg), sHs, pinPub, seenCert, seenCv, certPub)
			}
		}
	}
}

// Tail-recursive client handshake record reader with server authentication state.
// local
// !caps: !io
func tlsClientHsLoop(fd int64, hk map[any]any, sk string, siv string, sHs string, pinPub string, seq int64, tr string, hsBuf string, timeoutMs int64, seenCert bool, seenCv bool, certPub string) any {
	rec := tlsReadRecord(fd, timeoutMs)
	if (rec == nil) {
		_ = acrTcpClose(fd)
		return nil
	} else {
		ct := alHead(rec)
		body := alTail(rec)
		if (ct == 20) {
			return tlsClientHsLoop(
				fd,
				hk,
				sk,
				siv,
				sHs,
				pinPub,
				seq,
				tr,
				hsBuf,
				timeoutMs,
				seenCert,
				seenCv,
				certPub,
			)
		} else if (ct == 23) {
			dec := tlsDecryptRecord(body, sk, siv, seq)
			if (dec == nil) {
				_ = acrTcpClose(fd)
				return nil
			} else {
				ict := alHead(dec)
				ibody := alTail(dec)
				if (!(ict == 22)) {
					return tlsClientHsLoop(
						fd,
						hk,
						sk,
						siv,
						sHs,
						pinPub,
						alWrap((seq + 1)),
						tr,
						hsBuf,
						timeoutMs,
						seenCert,
						seenCv,
						certPub,
					)
				} else {
					combined := alCat(hsBuf, ibody)
					st := tlsClientConsumeHs(combined, 0, tr, sHs, pinPub, seenCert, seenCv, certPub)
					if alEq(st, alSym("err")) {
						_ = acrTcpClose(fd)
						return nil
					} else if alEq(alHead(st), alSym("done")) {
						return tlsClientSendFinished(fd, hk, nth(1, st), timeoutMs)
					} else {
						return tlsClientHsLoop(
							fd,
							hk,
							sk,
							siv,
							sHs,
							pinPub,
							alWrap((seq + 1)),
							nth(1, st),
							nth(2, st),
							timeoutMs,
							nth(3, st),
							nth(4, st),
							nth(5, st),
						)
					}
				}
			}
		} else {
			_ = acrTcpClose(fd)
			return nil
		}
	}
}

// Process server handshake (EncryptedExtensions, Certificate, CertVerify, Finished).
// local
// !caps: !io
func tlsClientProcessHs(fd int64, hk map[any]any, ch string, sh string, pinPub string, timeoutMs int64) any {
	sk := alGet(hk, alSym("s-key"))
	siv := alGet(hk, alSym("s-iv"))
	sHs := alGet(hk, alSym("s-hs"))
	return tlsClientHsLoop(fd, hk, sk, siv, sHs, pinPub, 0, alCat(ch, sh), "", timeoutMs, nil, nil, "")
}

// Send client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished).
// local
// !caps: !io
func tlsClientSendFinished(fd int64, hk map[any]any, transcript string, timeoutMs int64) any {
	cHs := alGet(hk, alSym("c-hs"))
	cKey := alGet(hk, alSym("c-key"))
	cIv := alGet(hk, alSym("c-iv"))
	hsSecret := alGet(hk, alSym("hs-secret"))
	wr1 := tlsWriteRecord(fd, 20, bytesByte(1))
	fh := sha256(transcript)
	cFin := tlsBuildFinished(cHs, fh)
	wr2 := tlsWriteEnc(fd, cKey, cIv, 0, 22, cFin)
	ak := tls13DeriveAppSecrets(hsSecret, fh)
	return map[any]any{
		alSym("fd"): fd,
		alSym("c-key"): alGet(ak, alSym("c-key")),
		alSym("c-iv"): alGet(ak, alSym("c-iv")),
		alSym("s-key"): alGet(ak, alSym("s-key")),
		alSym("s-iv"): alGet(ak, alSym("s-iv")),
		alSym("c-seq"): 0,
		alSym("s-seq"): 0,
		alSym("role"): alSym("client"),
	}
}

// Accept TLS 1.3 connection as server. Returns conn map or nil.
// !caps: (!io !fs-ro)
func acrTlsAccept(lfd int64, certDer string, privSeed string, timeoutMs int64) any {
	fd := acrTcpAccept(lfd, timeoutMs)
	if (fd == nil) {
		return nil
	} else {
		return tlsServerHs(fd, certDer, privSeed, timeoutMs)
	}
}

// Perform server-side TLS 1.3 handshake on accepted fd.
// local
// !caps: (!io !fs-ro)
func tlsServerHs(fd int64, certDer string, privSeed string, timeoutMs int64) any {
	rec := tlsReadRecord(fd, timeoutMs)
	if (rec == nil) {
		_ = acrTcpClose(fd)
		return nil
	} else {
		ch := alTail(rec)
		cpub := tlsParseClientHello(ch)
		if ((cpub == nil) || (!(alLen(cpub) == 32))) {
			_ = acrTcpClose(fd)
			return nil
		} else {
			sid := tlsParseChSessionId(ch)
			priv := randomBytes(32)
			pub := x25519Base(priv)
			sr := randomBytes(32)
			sh := tlsBuildServerHello(sr, pub, sid)
			wr1 := tlsWriteRecord(fd, 22, sh)
			wr2 := tlsWriteRecord(fd, 20, bytesByte(1))
			shared := x25519Scalarmult(priv, cpub)
			if alTruthy(bytesCtEq(shared, zeroBytes(32))) {
				_ = acrTcpClose(fd)
				return nil
			} else {
				hh := sha256(alCat(ch, sh))
				hk := tls13DeriveHsSecrets(shared, hh)
				sk := alGet(hk, alSym("s-key"))
				siv := alGet(hk, alSym("s-iv"))
				sHs := alGet(hk, alSym("s-hs"))
				cHs := alGet(hk, alSym("c-hs"))
				ck := alGet(hk, alSym("c-key"))
				civ := alGet(hk, alSym("c-iv"))
				hsSecret := alGet(hk, alSym("hs-secret"))
				tr := alCat(ch, sh)
				ee := tlsBuildEe()
				wr3 := tlsWriteEnc(fd, sk, siv, 0, 22, ee)
				tr_2 := alCat(tr, ee)
				certMsg := tlsBuildCert(certDer)
				wr4 := tlsWriteEnc(fd, sk, siv, 1, 22, certMsg)
				tr_3 := alCat(tr_2, certMsg)
				cv := tlsBuildCv(privSeed, sha256(tr_3))
				wr5 := tlsWriteEnc(fd, sk, siv, 2, 22, cv)
				tr_4 := alCat(tr_3, cv)
				fh := sha256(tr_4)
				sFin := tlsBuildFinished(sHs, fh)
				wr6 := tlsWriteEnc(fd, sk, siv, 3, 22, sFin)
				tr_5 := alCat(tr_4, sFin)
				return tlsServerReadFin(fd, ck, civ, cHs, hsSecret, tr_5, timeoutMs)
			}
		}
	}
}

// Tail-recursive helper reading client Finished record.
// local
// !caps: !io
func tlsServerReadFinLoop(fd int64, ck string, civ string, cHs string, hsSecret string, tr string, timeoutMs int64, seq int64) any {
	rec := tlsReadRecord(fd, timeoutMs)
	if (rec == nil) {
		_ = acrTcpClose(fd)
		return nil
	} else {
		ct := alHead(rec)
		body := alTail(rec)
		if (ct == 20) {
			return tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, seq)
		} else if (ct == 23) {
			dec := tlsDecryptRecord(body, ck, civ, seq)
			if (dec == nil) {
				_ = acrTcpClose(fd)
				return nil
			} else {
				ict := alHead(dec)
				ibody := alTail(dec)
				if ((ict == 22) && (alAt(ibody, 0) == 20)) {
					fh := sha256(tr)
					expected := tls13FinishedVerify(cHs, fh)
					got := alSub(ibody, 4, alLen(ibody))
					if alTruthy(bytesCtEq(got, expected)) {
						ak := tls13DeriveAppSecrets(hsSecret, fh)
						return map[any]any{
							alSym("fd"): fd,
							alSym("c-key"): alGet(ak, alSym("c-key")),
							alSym("c-iv"): alGet(ak, alSym("c-iv")),
							alSym("s-key"): alGet(ak, alSym("s-key")),
							alSym("s-iv"): alGet(ak, alSym("s-iv")),
							alSym("c-seq"): 0,
							alSym("s-seq"): 0,
							alSym("role"): alSym("server"),
						}
					} else {
						_ = acrTcpClose(fd)
						return nil
					}
				} else {
					return tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, alWrap((seq + 1)))
				}
			}
		} else {
			_ = acrTcpClose(fd)
			return nil
		}
	}
}

// Read client Finished and derive app keys (RFC 8446 §7.1: app hash is up to server Finished).
// local
// !caps: !io
func tlsServerReadFin(fd int64, ck string, civ string, cHs string, hsSecret string, tr string, timeoutMs int64) any {
	return tlsServerReadFinLoop(fd, ck, civ, cHs, hsSecret, tr, timeoutMs, 0)
}

// Tail-recursive chunked TLS record writer (seq capped at 2^50; closes fd on error to prevent AEAD nonce reuse).
// local
// !caps: !io
func tlsWriteLoop(fd int64, role AlSym, key string, iv string, data string, off int64, s int64, conn map[any]any) any {
	if (off >= alLen(data)) {
		if alEq(role, alSym("client")) {
			return alPut(conn, alSym("c-seq"), s)
		} else {
			return alPut(conn, alSym("s-seq"), s)
		}
	} else if (s >= 1125899906842624) {
		acrTcpClose(fd)
		return nil
	} else {
		rem := alWrap((alLen(data) - off))
		chunkLen := func() any { if (rem > 16384) { return 16384 }; return rem }()
		chunk := alSub(data, off, alWrap((off + chunkLen)))
		wr := tlsWriteEnc(fd, key, iv, s, 23, chunk)
		if (wr == nil) {
			acrTcpClose(fd)
			return nil
		} else {
			return tlsWriteLoop(fd, role, key, iv, data, alWrap((off + chunkLen)), alWrap((s + 1)), conn)
		}
	}
}

// Write application data over TLS.
// !caps: !io
func acrTlsWrite(conn map[any]any, data string) any {
	role := alGet(conn, alSym("role"))
	key := func() any { if alEq(role, alSym("client")) { return alGet(conn, alSym("c-key")) }; return alGet(conn, alSym("s-key")) }()
	iv := func() any { if alEq(role, alSym("client")) { return alGet(conn, alSym("c-iv")) }; return alGet(conn, alSym("s-iv")) }()
	seq := func() any { if alEq(role, alSym("client")) { return alGet(conn, alSym("c-seq")) }; return alGet(conn, alSym("s-seq")) }()
	fd := alGet(conn, alSym("fd"))
	return tlsWriteLoop(fd, role, key, iv, data, 0, seq, conn)
}

// Tail-recursive TLS application record reader.
// local
// !caps: !io
func tlsReadLoop(fd int64, role AlSym, key string, iv string, conn map[any]any, timeoutMs int64, s int64) any {
	rec := tlsReadRecord(fd, timeoutMs)
	if (rec == nil) {
		return nil
	} else {
		ct := alHead(rec)
		body := alTail(rec)
		if (ct == 20) {
			return tlsReadLoop(fd, role, key, iv, conn, timeoutMs, s)
		} else if (ct == 23) {
			dec := tlsDecryptRecord(body, key, iv, s)
			if (dec == nil) {
				return nil
			} else {
				ict := alHead(dec)
				ibody := alTail(dec)
				if (ict == 23) {
					c := func() any { if alEq(role, alSym("client")) { return alPut(conn, alSym("s-seq"), alWrap((s + 1))) }; return alPut(conn, alSym("c-seq"), alWrap((s + 1))) }()
					return alCons(c, ibody)
				} else if (ict == 22) {
					return tlsReadLoop(fd, role, key, iv, conn, timeoutMs, alWrap((s + 1)))
				} else if (ict == 21) {
					if ((alLen(ibody) >= 2) && (alAt(ibody, 1) == 0)) {
						c := func() any { if alEq(role, alSym("client")) { return alPut(conn, alSym("s-seq"), alWrap((s + 1))) }; return alPut(conn, alSym("c-seq"), alWrap((s + 1))) }()
						return alCons(c, alSym("eof"))
					} else {
						return nil
					}
				} else {
					return tlsReadLoop(fd, role, key, iv, conn, timeoutMs, alWrap((s + 1)))
				}
			}
		} else {
			return nil
		}
	}
}

// Read application data from TLS. Returns (cons updated-conn str), (cons updated-conn 'eof) on
// authenticated close_notify, or nil on transport/timeout/AEAD error.
// !caps: !io
func acrTlsRead(conn map[any]any, timeoutMs int64) any {
	role := alGet(conn, alSym("role"))
	key := func() any { if alEq(role, alSym("client")) { return alGet(conn, alSym("s-key")) }; return alGet(conn, alSym("c-key")) }()
	iv := func() any { if alEq(role, alSym("client")) { return alGet(conn, alSym("s-iv")) }; return alGet(conn, alSym("c-iv")) }()
	seq := func() any { if alEq(role, alSym("client")) { return alGet(conn, alSym("s-seq")) }; return alGet(conn, alSym("c-seq")) }()
	fd := alGet(conn, alSym("fd"))
	return tlsReadLoop(fd, role, key, iv, conn, timeoutMs, seq)
}

// Close TLS connection with close_notify.
// !caps: !io
func acrTlsClose(conn map[any]any) any {
	fd := alGet(conn, alSym("fd"))
	role := alGet(conn, alSym("role"))
	key := func() any { if alEq(role, alSym("client")) { return alGet(conn, alSym("c-key")) }; return alGet(conn, alSym("s-key")) }()
	iv := func() any { if alEq(role, alSym("client")) { return alGet(conn, alSym("c-iv")) }; return alGet(conn, alSym("s-iv")) }()
	seq := func() any { if alEq(role, alSym("client")) { return alGet(conn, alSym("c-seq")) }; return alGet(conn, alSym("s-seq")) }()
	tlsWriteEnc(fd, key, iv, seq, 21, alCat(bytesByte(1), bytesByte(0)))
	return acrTcpClose(fd)
}

// Tail-recursive HTTPS accept loop.
// local
// !caps: (!io !fs-ro !actors !dyn)
func acrHttpsAcceptLoop(lfd int64, certDer string, privSeed string, handler any) any {
	fd := acrTcpAccept(lfd, 60000)
	if (!(fd == nil)) {
		spawn(
			func() any {
				return acrHttpsHandleConn(fd, certDer, privSeed, handler)
			},
			nil,
		)
		return acrHttpsAcceptLoop(lfd, certDer, privSeed, handler)
	} else {
		return nil
	}
}

// Start HTTPS server. Returns handle map.
// !caps: (!io !fs-ro !actors !dyn)
func acrHttpsStart(port int64, handler any, certDer string, privSeed string) any {
	lr := acrTcpListen(port)
	lfd := alHead(lr)
	actualPort := alTail(lr)
	parent := self()
	srvPid := spawn(
		func() any {
			send(parent, []any{alSym("ready"), actualPort})
			return acrHttpsAcceptLoop(lfd, certDer, privSeed, handler)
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
			return map[any]any{alSym("lfd"): lfd, alSym("port"): p, alSym("pid"): srvPid}
		}
		return nil
	}
}

// Get HTTPS server port.
func acrHttpsPort(handle map[any]any) int64 {
	return alGet(handle, alSym("port"))
}

// Stop HTTPS server.
// !caps: (!io !actors)
func acrHttpsStop(handle map[any]any) any {
	acrTcpClose(alGet(handle, alSym("lfd")))
	return true
}

// Read complete HTTP request (headers + declared Content-Length body) over TLS before dispatch.
// local
// !caps: !io
func acrHttpsReadReqLoop(conn map[any]any, timeoutMs int64, acc string, maxLen int64) any {
	if (alLen(acc) >= maxLen) {
		return nil
	} else {
		bs := findHttpBodyStart(acc, 0)
		if (bs >= 0) {
			cl := parseHttpContentLength(acc, 0, bs, -2)
			if (cl == -1) {
				return nil
			} else if (cl == -2) {
				return alCons(conn, acc)
			} else if (alWrap((alLen(acc) - bs)) >= cl) {
				return alCons(conn, alSub(acc, 0, alWrap((bs + cl))))
			} else {
				rd := acrTlsRead(conn, timeoutMs)
				if ((rd == nil) || alEq(alTail(rd), alSym("eof"))) {
					return nil
				} else {
					return acrHttpsReadReqLoop(alHead(rd), timeoutMs, alCat(acc, alTail(rd)), maxLen)
				}
			}
		} else {
			rd := acrTlsRead(conn, timeoutMs)
			if ((rd == nil) || alEq(alTail(rd), alSym("eof"))) {
				return nil
			} else {
				return acrHttpsReadReqLoop(alHead(rd), timeoutMs, alCat(acc, alTail(rd)), maxLen)
			}
		}
	}
}

// Handle one HTTPS connection (reads complete HTTP request before dispatch; never reuses AEAD nonces).
// local
// !caps: (!io !fs-ro !actors !dyn)
func acrHttpsHandleConn(fd int64, certDer string, privSeed string, handler any) any {
	conn := tlsServerHs(fd, certDer, privSeed, 10000)
	if (conn == nil) {
		return acrTcpClose(fd)
	} else {
		rd := acrHttpsReadReqLoop(conn, 10000, "", 4194304)
		if (rd == nil) {
			return acrTcpClose(alGet(conn, alSym("fd")))
		} else {
			conn2 := alHead(rd)
			respWire := buildHttpResp(handler(parseHttpReq(alTail(rd))))
			conn3 := acrTlsWrite(conn2, respWire)
			if (conn3 == nil) {
				return nil
			} else {
				return acrTlsClose(conn3)
			}
		}
	}
}

// Parse simple HTTP request.
// local
func parseHttpReq(data string) any {
	nl := func() any {
		__nl := func(__nl any, i any) any {
			if (i >= alLen(data)) {
				return alLen(data)
			} else if ((alAt(data, i) == 13) &&
				(alWrap((i + 1)) < alLen(data)) &&
				(alAt(data, alWrap((i + 1))) == 10)) {
				return i
			} else {
				return __nl(__nl, alWrap((i + 1)))
			}
		}
		return __nl(__nl, 0)
	}()
	rl := alSub(data, 0, nl)
	sp1 := func() any {
		__nl := func(__nl any, i any) any {
			if (i >= alLen(rl)) {
				return 0
			} else if (alAt(rl, i) == 32) {
				return i
			} else {
				return __nl(__nl, alWrap((i + 1)))
			}
		}
		return __nl(__nl, 0)
	}()
	method := alSub(rl, 0, sp1)
	rest := alSub(rl, alWrap((sp1 + 1)), alLen(rl))
	sp2 := func() any {
		__nl := func(__nl any, i any) any {
			if (i >= alLen(rest)) {
				return alLen(rest)
			} else if (alAt(rest, i) == 32) {
				return i
			} else {
				return __nl(__nl, alWrap((i + 1)))
			}
		}
		return __nl(__nl, 0)
	}()
	fpath := alSub(rest, 0, sp2)
	qpos := func() any {
		__nl := func(__nl any, i any) any {
			if (i >= alLen(fpath)) {
				return alLen(fpath)
			} else if (alAt(fpath, i) == 63) {
				return i
			} else {
				return __nl(__nl, alWrap((i + 1)))
			}
		}
		return __nl(__nl, 0)
	}()
	path := alSub(fpath, 0, qpos)
	query := func() any { if (qpos < alLen(fpath)) { return alSub(fpath, alWrap((qpos + 1)), alLen(fpath)) }; return "" }()
	bstart := func() any {
		__nl := func(__nl any, i any) any {
			if (alWrap((i + 3)) >= alLen(data)) {
				return alLen(data)
			} else if ((alAt(data, i) == 13) &&
				(alAt(data, alWrap((i + 1))) == 10) &&
				(alAt(data, alWrap((i + 2))) == 13) &&
				(alAt(data, alWrap((i + 3))) == 10)) {
				return alWrap((i + 4))
			} else {
				return __nl(__nl, alWrap((i + 1)))
			}
		}
		return __nl(__nl, 0)
	}()
	body := func() any { if (bstart < alLen(data)) { return alSub(data, bstart, alLen(data)) }; return "" }()
	return map[any]any{
		alSym(":method"): method,
		alSym(":path"): path,
		alSym(":query"): query,
		alSym(":body"): body,
		alSym(":headers"): map[any]any{},
	}
}

// Build simple HTTP response.
// local
func buildHttpResp(resp map[any]any) any {
	status := func() any { if alHas(resp, alSym(":status")) { return alGet(resp, alSym(":status")) }; return 200 }()
	body := func() any { if alHas(resp, alSym(":body")) { return alGet(resp, alSym(":body")) }; return "" }()
	ct := func() any { if alHas(resp, alSym(":content-type")) { return alGet(resp, alSym(":content-type")) }; return "text/plain" }()
	return alCat("HTTP/1.1 ", numberToString(status), " OK\r\n", "Content-Type: ", ct, "\r\n", "Content-Length: ", numberToString(alLen(body)), "\r\n", "Connection: close\r\n\r\n", body)
}

// Make HTTPS GET request (unpinned).
// !caps: (!io !fs-ro)
func acrHttpsGet(host string, port int64, path string) any {
	return acrHttpsRequest(host, port, "GET", path, "", 10000)
}

// Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
// !caps: (!io !fs-ro)
func acrHttpsGetPinned(host string, port int64, path string, expectedPub string) any {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return acrHttpsRequestImpl(host, port, "GET", path, "", expectedPub, 10000)
	}
}

// Find the byte offset right after "\r\n\r\n" in an HTTP response (or -1 if incomplete).
// local
func findHttpBodyStart(resp string, i int64) int64 {
	if (alWrap((i + 3)) >= alLen(resp)) {
		return -1
	} else if ((alAt(resp, i) == 13) &&
		(alAt(resp, alWrap((i + 1))) == 10) &&
		(alAt(resp, alWrap((i + 2))) == 13) &&
		(alAt(resp, alWrap((i + 3))) == 10)) {
		return alWrap((i + 4))
	} else {
		return findHttpBodyStart(resp, alWrap((i + 1)))
	}
}

// Parse decimal digits starting at s[i..end) after optional spaces/tabs, returning -1 on invalid.
// local
func parseClDigits(s string, i int64, end int64, acc int64, nd int64) int64 {
	if (i >= end) {
		if (nd > 0) {
			return acc
		} else {
			return -1
		}
	} else {
		c := alAt(s, i)
		if ((nd == 0) && ((c == 32) || (c == 9))) {
			return parseClDigits(s, alWrap((i + 1)), end, acc, 0)
		} else if ((c >= 48) && (c <= 57)) {
			return parseClDigits(
				s,
				alWrap((i + 1)),
				end,
				alWrap((alWrap((acc * 10)) + alWrap((c - 48)))),
				alWrap((nd + 1)),
			)
		} else if ((c == 13) || (c == 10) || (c == 32) || (c == 9)) {
			if (nd > 0) {
				return acc
			} else {
				return -1
			}
		} else {
			return -1
		}
	}
}

// Case-insensitive prefix check for "content-length:" at s[i..end).
// local
func isClHeaderAt(s string, i int64, end int64, pat string, j int64) bool {
	if (j >= alLen(pat)) {
		return true
	} else if (alWrap((i + j)) >= end) {
		return nil
	} else {
		c := alAt(s, alWrap((i + j)))
		lc := func() any { if ((c >= 65) && (c <= 90)) { return alWrap((c + 32)) }; return c }()
		if (lc == alAt(pat, j)) {
			return isClHeaderAt(s, i, end, pat, alWrap((j + 1)))
		} else {
			panic("non-exhaustive")
		}
	}
}

// Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
// Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
// local
func parseHttpContentLength(hdrs string, i int64, end int64, found int64) int64 {
	if (i >= end) {
		return found
	} else {
		nl0 := bytesFindByte(hdrs, i, 10)
		nextI := func() any { if ((nl0 < 0) || (nl0 >= end)) { return end }; return alWrap((nl0 + 1)) }()
		if alTruthy(isClHeaderAt(hdrs, i, end, "transfer-encoding:", 0)) {
			return -1
		} else if alTruthy(isClHeaderAt(hdrs, i, end, "content-length:", 0)) {
			if (!(found == -2)) {
				return -1
			} else {
				v := parseClDigits(hdrs, alWrap((i + 15)), end, 0, 0)
				if (v < 0) {
					return -1
				} else {
					return parseHttpContentLength(hdrs, nextI, end, v)
				}
			}
		} else {
			return parseHttpContentLength(hdrs, nextI, end, found)
		}
	}
}

// Read HTTPS response records until authenticated close_notify ('eof), rejecting truncated/error reads.
// local
// !caps: !io
func acrHttpsReadLoop(conn map[any]any, timeoutMs int64, acc string, maxLen int64) any {
	if (alLen(acc) >= maxLen) {
		return nil
	} else {
		rd := acrTlsRead(conn, timeoutMs)
		if (rd == nil) {
			return nil
		} else if alEq(alTail(rd), alSym("eof")) {
			return alCons(alHead(rd), acc)
		} else {
			conn2 := alHead(rd)
			data := alTail(rd)
			acc2 := alCat(acc, data)
			bs := findHttpBodyStart(acc2, 0)
			if (bs >= 0) {
				cl := parseHttpContentLength(acc2, 0, bs, -2)
				if (cl == -1) {
					return nil
				} else if ((cl >= 0) && (alWrap((alLen(acc2) - bs)) >= cl)) {
					return alCons(conn2, acc2)
				} else {
					return acrHttpsReadLoop(conn2, timeoutMs, acc2, maxLen)
				}
			} else {
				return acrHttpsReadLoop(conn2, timeoutMs, acc2, maxLen)
			}
		}
	}
}

// Internal HTTPS request implementation with optional Ed25519 pubkey pinning.
// local
// !caps: (!io !fs-ro)
func acrHttpsRequestImpl(host string, port int64, method string, path string, body string, pinPub string, timeoutMs int64) any {
	conn := func() any { if (alLen(pinPub) > 0) { return acrTlsConnectPinned(host, port, pinPub, timeoutMs) }; return acrTlsConnect(host, port, timeoutMs) }()
	if (conn == nil) {
		return nil
	} else {
		req := alCat(method, " ", path, " HTTP/1.1\r\n", "Host: ", host, "\r\n", "Content-Length: ", numberToString(alLen(body)), "\r\n", "Connection: close\r\n\r\n", body)
		conn2 := acrTlsWrite(conn, req)
		if (conn2 == nil) {
			return nil
		} else {
			rdResult := acrHttpsReadLoop(conn2, timeoutMs, "", 4194304)
			if (rdResult == nil) {
				_ = acrTcpClose(alGet(conn2, alSym("fd")))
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

// Make HTTPS request (unpinned). Returns verified response body or nil.
// !caps: (!io !fs-ro)
func acrHttpsRequest(host string, port int64, method string, path string, body string, timeoutMs int64) any {
	return acrHttpsRequestImpl(host, port, method, path, body, "", timeoutMs)
}

// Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
// !caps: (!io !fs-ro)
func acrHttpsRequestPinned(host string, port int64, method string, path string, body string, expectedPub string, timeoutMs int64) any {
	if (!(alLen(expectedPub) == 32)) {
		return nil
	} else {
		return acrHttpsRequestImpl(host, port, method, path, body, expectedPub, timeoutMs)
	}
}

