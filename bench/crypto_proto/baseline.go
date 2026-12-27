// bench/crypto_proto/baseline.go -- Pure Go stdlib baseline (zero external modules)
// for Argon2id (64 MiB p=1/p=4 with goroutines), Noise_XX_25519_ChaChaPoly_SHA256, and age v1 X25519.
package main

import (
	"crypto/ecdh"
	"crypto/hmac"
	"crypto/sha256"
	"crypto/subtle"
	"encoding/base64"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"math/bits"
	"os"
	"strings"
	"sync"
	"time"
)

func hmacSHA256(key, msg []byte) [32]byte {
	h := hmac.New(sha256.New, key)
	h.Write(msg)
	var out [32]byte
	copy(out[:], h.Sum(nil))
	return out
}

func hkdfSHA256_32(salt, ikm []byte, info string) [32]byte {
	s := salt
	if len(s) == 0 {
		s = make([]byte, 32)
	}
	prk := hmacSHA256(s, ikm)
	buf := make([]byte, len(info)+1)
	copy(buf, info)
	buf[len(info)] = 1
	return hmacSHA256(prk[:], buf)
}

// x25519Key loads a private key once. Go computes its public key at the same time.
func x25519Key(priv []byte) *ecdh.PrivateKey {
	k, err := ecdh.X25519().NewPrivateKey(priv)
	if err != nil {
		panic(err)
	}
	return k
}

func x25519DH(k *ecdh.PrivateKey, pub []byte) []byte {
	p, err := ecdh.X25519().NewPublicKey(pub)
	if err != nil {
		panic(err)
	}
	s, err := k.ECDH(p)
	if err != nil {
		panic(err)
	}
	return s
}

// ---------- BLAKE2b & Argon2id ----------
var b2bIV = [8]uint64{
	0x6a09e667f3bcc908, 0xbb67ae8584caa73b, 0x3c6ef372fe94f82b, 0xa54ff53a5f1d36f1,
	0x510e527fade682d1, 0x9b05688c2b3e6c1f, 0x1f83d9abfb41bd6b, 0x5be0cd19137e2179,
}
var b2bSigma = [12][16]uint8{
	{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15},
	{14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3},
	{11, 8, 12, 0, 5, 2, 15, 13, 10, 14, 3, 6, 7, 1, 9, 4},
	{7, 9, 3, 1, 13, 12, 11, 14, 2, 6, 5, 10, 4, 0, 15, 8},
	{9, 0, 5, 7, 2, 4, 10, 15, 14, 1, 11, 12, 6, 8, 3, 13},
	{2, 12, 6, 10, 0, 11, 8, 3, 4, 13, 7, 5, 15, 14, 1, 9},
	{12, 5, 1, 15, 14, 13, 4, 10, 0, 7, 6, 3, 9, 2, 8, 11},
	{13, 11, 7, 14, 12, 1, 3, 9, 5, 0, 15, 4, 8, 6, 2, 10},
	{6, 15, 14, 9, 11, 3, 0, 8, 12, 2, 13, 7, 1, 4, 10, 5},
	{10, 2, 8, 4, 7, 6, 1, 5, 15, 11, 9, 14, 3, 12, 13, 0},
	{0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15},
	{14, 10, 4, 8, 9, 15, 13, 6, 1, 12, 0, 2, 11, 7, 5, 3},
}

func b2bCompress(h *[8]uint64, blk []byte, t uint64, last bool) {
	var m [16]uint64
	for i := 0; i < 16; i++ {
		m[i] = binary.LittleEndian.Uint64(blk[i*8:])
	}
	var v [16]uint64
	copy(v[:8], h[:])
	copy(v[8:], b2bIV[:])
	v[12] ^= t
	if last {
		v[14] = ^v[14]
	}
	g := func(a, b, c, d int, x, y uint64) {
		v[a] += v[b] + x
		v[d] = bits.RotateLeft64(v[d]^v[a], -32)
		v[c] += v[d]
		v[b] = bits.RotateLeft64(v[b]^v[c], -24)
		v[a] += v[b] + y
		v[d] = bits.RotateLeft64(v[d]^v[a], -16)
		v[c] += v[d]
		v[b] = bits.RotateLeft64(v[b]^v[c], -63)
	}
	for r := 0; r < 12; r++ {
		s := &b2bSigma[r]
		g(0, 4, 8, 12, m[s[0]], m[s[1]])
		g(1, 5, 9, 13, m[s[2]], m[s[3]])
		g(2, 6, 10, 14, m[s[4]], m[s[5]])
		g(3, 7, 11, 15, m[s[6]], m[s[7]])
		g(0, 5, 10, 15, m[s[8]], m[s[9]])
		g(1, 6, 11, 12, m[s[10]], m[s[11]])
		g(2, 7, 8, 13, m[s[12]], m[s[13]])
		g(3, 4, 9, 14, m[s[14]], m[s[15]])
	}
	for i := 0; i < 8; i++ {
		h[i] ^= v[i] ^ v[i+8]
	}
}

func blake2b(in []byte, outlen int) []byte {
	h := b2bIV
	h[0] ^= 0x01010000 ^ uint64(outlen)
	off := 0
	for len(in)-off > 128 {
		b2bCompress(&h, in[off:off+128], uint64(off+128), false)
		off += 128
	}
	var last [128]byte
	copy(last[:], in[off:])
	b2bCompress(&h, last[:], uint64(len(in)), true)
	var full [64]byte
	for i := 0; i < 8; i++ {
		binary.LittleEndian.PutUint64(full[i*8:], h[i])
	}
	out := make([]byte, outlen)
	copy(out, full[:outlen])
	return out
}

func argon2HPrime(in []byte, outlen int) []byte {
	buf := make([]byte, 4+len(in))
	binary.LittleEndian.PutUint32(buf, uint32(outlen))
	copy(buf[4:], in)
	if outlen <= 64 {
		return blake2b(buf, outlen)
	}
	r := (outlen+31)/32 - 2
	out := make([]byte, outlen)
	v := blake2b(buf, 64)
	copy(out[:32], v[:32])
	for i := 2; i <= r; i++ {
		v = blake2b(v, 64)
		copy(out[(i-1)*32:i*32], v[:32])
	}
	rem := outlen - 32*r
	copy(out[r*32:], blake2b(v, rem))
	return out
}

func fblamka(x, y uint64) uint64 {
	return x + y + 2*uint64(uint32(x))*uint64(uint32(y))
}

func a2GB(a, b, c, d *uint64) {
	*a = fblamka(*a, *b); *d = bits.RotateLeft64(*d^*a, -32)
	*c = fblamka(*c, *d); *b = bits.RotateLeft64(*b^*c, -24)
	*a = fblamka(*a, *b); *d = bits.RotateLeft64(*d^*a, -16)
	*c = fblamka(*c, *d); *b = bits.RotateLeft64(*b^*c, -63)
}

func a2P(v0, v1, v2, v3, v4, v5, v6, v7, v8, v9, v10, v11, v12, v13, v14, v15 *uint64) {
	a2GB(v0, v4, v8, v12); a2GB(v1, v5, v9, v13); a2GB(v2, v6, v10, v14); a2GB(v3, v7, v11, v15)
	a2GB(v0, v5, v10, v15); a2GB(v1, v6, v11, v12); a2GB(v2, v7, v8, v13); a2GB(v3, v4, v9, v14)
}

func argon2G(dst, x, y *[128]uint64, xorDst bool) {
	var r, z [128]uint64
	for i := 0; i < 128; i++ {
		r[i] = x[i] ^ y[i]
		z[i] = r[i]
	}
	for i := 0; i < 8; i++ {
		p := i * 16
		a2P(&z[p], &z[p+1], &z[p+2], &z[p+3], &z[p+4], &z[p+5], &z[p+6], &z[p+7],
			&z[p+8], &z[p+9], &z[p+10], &z[p+11], &z[p+12], &z[p+13], &z[p+14], &z[p+15])
	}
	for i := 0; i < 8; i++ {
		p := i * 2
		a2P(&z[p], &z[p+1], &z[p+16], &z[p+17], &z[p+32], &z[p+33], &z[p+48], &z[p+49],
			&z[p+64], &z[p+65], &z[p+80], &z[p+81], &z[p+96], &z[p+97], &z[p+112], &z[p+113])
	}
	if xorDst {
		for i := 0; i < 128; i++ {
			dst[i] ^= z[i] ^ r[i]
		}
	} else {
		for i := 0; i < 128; i++ {
			dst[i] = z[i] ^ r[i]
		}
	}
}

func argon2id(pwd, salt string, mKiB, passes, lanes uint32) []byte {
	h0In := make([]byte, 40+len(pwd)+len(salt))
	pos := 0
	put := func(v uint32) { binary.LittleEndian.PutUint32(h0In[pos:], v); pos += 4 }
	put(lanes); put(32); put(mKiB); put(passes); put(19); put(2)
	put(uint32(len(pwd))); copy(h0In[pos:], pwd); pos += len(pwd)
	put(uint32(len(salt))); copy(h0In[pos:], salt); pos += len(salt)
	put(0); put(0)
	h0 := blake2b(h0In, 64)
	sl := mKiB / (4 * lanes)
	q := sl * 4
	mprime := q * lanes
	mem := make([][128]uint64, mprime)
	var seed [72]byte
	copy(seed[:64], h0)
	for l := uint32(0); l < lanes; l++ {
		for j := uint32(0); j < 2; j++ {
			binary.LittleEndian.PutUint32(seed[64:], j)
			binary.LittleEndian.PutUint32(seed[68:], l)
			blk := argon2HPrime(seed[:], 1024)
			dst := &mem[l*q+j]
			for k := 0; k < 128; k++ {
				dst[k] = binary.LittleEndian.Uint64(blk[k*8:])
			}
		}
	}
	runSlice := func(pass, slice, lane uint32) {
		indep := pass == 0 && slice < 2
		var zero, inp, tmp, addr [128]uint64
		start := uint32(0)
		if pass == 0 && slice == 0 {
			start = 2
		}
		if indep {
			inp[0], inp[1], inp[2] = uint64(pass), uint64(lane), uint64(slice)
			inp[3], inp[4], inp[5] = uint64(mprime), uint64(passes), 2
		}
		for idx := start; idx < sl; idx++ {
			curr := slice*sl + idx
			prev := curr - 1
			if curr == 0 {
				prev = q - 1
			}
			var j1, j2 uint32
			if indep {
				if (idx&127) == 0 || (pass == 0 && slice == 0 && idx == 2) {
					inp[6]++
					argon2G(&tmp, &zero, &inp, false)
					argon2G(&addr, &zero, &tmp, false)
				}
				w := addr[idx&127]
				j1, j2 = uint32(w), uint32(w>>32)
			} else {
				w := mem[lane*q+prev][0]
				j1, j2 = uint32(w), uint32(w>>32)
			}
			refLane := lane
			if !(pass == 0 && slice == 0) {
				refLane = j2 % lanes
			}
			var W uint32
			if pass == 0 {
				if slice == 0 {
					W = idx - 1
				} else if refLane == lane {
					W = slice*sl + idx - 1
				} else {
					W = slice * sl
					if idx == 0 {
						W--
					}
				}
			} else {
				if refLane == lane {
					W = q - sl + idx - 1
				} else {
					W = q - sl
					if idx == 0 {
						W--
					}
				}
			}
			x := (uint64(j1) * uint64(j1)) >> 32
			yrel := (uint64(W) * x) >> 32
			rel := W - 1 - uint32(yrel)
			spos := uint32(0)
			if pass != 0 && slice != 3 {
				spos = (slice + 1) * sl
			}
			refCol := (spos + rel) % q
			argon2G(&mem[lane*q+curr], &mem[lane*q+prev], &mem[refLane*q+refCol], pass > 0)
		}
	}
	for pass := uint32(0); pass < passes; pass++ {
		for slice := uint32(0); slice < 4; slice++ {
			if lanes == 1 {
				runSlice(pass, slice, 0)
			} else {
				var wg sync.WaitGroup
				wg.Add(int(lanes))
				for l := uint32(0); l < lanes; l++ {
					go func(lane uint32) {
						defer wg.Done()
						runSlice(pass, slice, lane)
					}(l)
				}
				wg.Wait()
			}
		}
	}
	fin := mem[q-1]
	for l := uint32(1); l < lanes; l++ {
		lb := &mem[l*q+q-1]
		for k := 0; k < 128; k++ {
			fin[k] ^= lb[k]
		}
	}
	var blk [1024]byte
	for k := 0; k < 128; k++ {
		binary.LittleEndian.PutUint64(blk[k*8:], fin[k])
	}
	return argon2HPrime(blk[:], 32)
}

// ---------- ChaCha20-Poly1305 (RFC 8439) ----------
func chachaBlock(key []byte, ctr uint32, nonce []byte, out *[64]byte) {
	st := [16]uint32{
		0x61707865, 0x3320646e, 0x79622d32, 0x6b206574,
		binary.LittleEndian.Uint32(key[0:]), binary.LittleEndian.Uint32(key[4:]),
		binary.LittleEndian.Uint32(key[8:]), binary.LittleEndian.Uint32(key[12:]),
		binary.LittleEndian.Uint32(key[16:]), binary.LittleEndian.Uint32(key[20:]),
		binary.LittleEndian.Uint32(key[24:]), binary.LittleEndian.Uint32(key[28:]),
		ctr, binary.LittleEndian.Uint32(nonce[0:]),
		binary.LittleEndian.Uint32(nonce[4:]), binary.LittleEndian.Uint32(nonce[8:]),
	}
	x := st
	qr := func(a, b, c, d int) {
		x[a] += x[b]; x[d] = bits.RotateLeft32(x[d]^x[a], 16)
		x[c] += x[d]; x[b] = bits.RotateLeft32(x[b]^x[c], 12)
		x[a] += x[b]; x[d] = bits.RotateLeft32(x[d]^x[a], 8)
		x[c] += x[d]; x[b] = bits.RotateLeft32(x[b]^x[c], 7)
	}
	for i := 0; i < 10; i++ {
		qr(0, 4, 8, 12); qr(1, 5, 9, 13); qr(2, 6, 10, 14); qr(3, 7, 11, 15)
		qr(0, 5, 10, 15); qr(1, 6, 11, 12); qr(2, 7, 8, 13); qr(3, 4, 9, 14)
	}
	for i := 0; i < 16; i++ {
		binary.LittleEndian.PutUint32(out[i*4:], x[i]+st[i])
	}
}

func chachaXOR(key []byte, ctr uint32, nonce, in, out []byte) {
	var ks [64]byte
	for off := 0; off < len(in); off += 64 {
		chachaBlock(key, ctr, nonce, &ks)
		ctr++
		take := len(in) - off
		if take > 64 {
			take = 64
		}
		for i := 0; i < take; i++ {
			out[off+i] = in[off+i] ^ ks[i]
		}
	}
}

type poly1305 struct {
	r   [5]uint32
	s   [4]uint32
	h   [5]uint32
	pad [4]uint32
}

func polyInit(key []byte) poly1305 {
	var p poly1305
	p.r[0] = binary.LittleEndian.Uint32(key[0:]) & 0x3ffffff
	p.r[1] = (binary.LittleEndian.Uint32(key[3:]) >> 2) & 0x3ffff03
	p.r[2] = (binary.LittleEndian.Uint32(key[6:]) >> 4) & 0x3ffc0ff
	p.r[3] = (binary.LittleEndian.Uint32(key[9:]) >> 6) & 0x3f03fff
	p.r[4] = (binary.LittleEndian.Uint32(key[12:]) >> 8) & 0x00fffff
	for i := 0; i < 4; i++ {
		p.s[i] = p.r[i+1] * 5
		p.pad[i] = binary.LittleEndian.Uint32(key[16+i*4:])
	}
	return p
}

func (p *poly1305) block(b []byte) {
	h0 := p.h[0] + (binary.LittleEndian.Uint32(b[0:]) & 0x3ffffff)
	h1 := p.h[1] + ((binary.LittleEndian.Uint32(b[3:]) >> 2) & 0x3ffffff)
	h2 := p.h[2] + ((binary.LittleEndian.Uint32(b[6:]) >> 4) & 0x3ffffff)
	h3 := p.h[3] + ((binary.LittleEndian.Uint32(b[9:]) >> 6) & 0x3ffffff)
	h4 := p.h[4] + ((binary.LittleEndian.Uint32(b[12:]) >> 8) | (1 << 24))
	r0, r1, r2, r3, r4 := uint64(p.r[0]), uint64(p.r[1]), uint64(p.r[2]), uint64(p.r[3]), uint64(p.r[4])
	s1, s2, s3, s4 := uint64(p.s[0]), uint64(p.s[1]), uint64(p.s[2]), uint64(p.s[3])
	d0 := uint64(h0)*r0 + uint64(h1)*s4 + uint64(h2)*s3 + uint64(h3)*s2 + uint64(h4)*s1
	d1 := uint64(h0)*r1 + uint64(h1)*r0 + uint64(h2)*s4 + uint64(h3)*s3 + uint64(h4)*s2
	d2 := uint64(h0)*r2 + uint64(h1)*r1 + uint64(h2)*r0 + uint64(h3)*s4 + uint64(h4)*s3
	d3 := uint64(h0)*r3 + uint64(h1)*r2 + uint64(h2)*r1 + uint64(h3)*r0 + uint64(h4)*s4
	d4 := uint64(h0)*r4 + uint64(h1)*r3 + uint64(h2)*r2 + uint64(h3)*r1 + uint64(h4)*r0
	c := uint32(d0 >> 26); h0 = uint32(d0) & 0x3ffffff; d1 += uint64(c)
	c = uint32(d1 >> 26); h1 = uint32(d1) & 0x3ffffff; d2 += uint64(c)
	c = uint32(d2 >> 26); h2 = uint32(d2) & 0x3ffffff; d3 += uint64(c)
	c = uint32(d3 >> 26); h3 = uint32(d3) & 0x3ffffff; d4 += uint64(c)
	c = uint32(d4 >> 26); h4 = uint32(d4) & 0x3ffffff; h0 += c * 5
	c = h0 >> 26; h0 &= 0x3ffffff; h1 += c
	p.h = [5]uint32{h0, h1, h2, h3, h4}
}

func (p *poly1305) updatePadded(m []byte) {
	off := 0
	for off+16 <= len(m) {
		p.block(m[off : off+16])
		off += 16
	}
	if off < len(m) {
		var b [16]byte
		copy(b[:], m[off:])
		p.block(b[:])
	}
}

func (p *poly1305) finish(tag []byte) {
	h0, h1, h2, h3, h4 := p.h[0], p.h[1], p.h[2], p.h[3], p.h[4]
	c := h1 >> 26; h1 &= 0x3ffffff; h2 += c
	c = h2 >> 26; h2 &= 0x3ffffff; h3 += c
	c = h3 >> 26; h3 &= 0x3ffffff; h4 += c
	c = h4 >> 26; h4 &= 0x3ffffff; h0 += c * 5
	c = h0 >> 26; h0 &= 0x3ffffff; h1 += c
	g0 := h0 + 5; c = g0 >> 26; g0 &= 0x3ffffff
	g1 := h1 + c; c = g1 >> 26; g1 &= 0x3ffffff
	g2 := h2 + c; c = g2 >> 26; g2 &= 0x3ffffff
	g3 := h3 + c; c = g3 >> 26; g3 &= 0x3ffffff
	g4 := h4 + c - (1 << 26)
	mask := (g4 >> 31) - 1
	h0 = (h0 & ^mask) | (g0 & mask); h1 = (h1 & ^mask) | (g1 & mask)
	h2 = (h2 & ^mask) | (g2 & mask); h3 = (h3 & ^mask) | (g3 & mask)
	h4 = (h4 & ^mask) | (g4 & mask)
	f := uint64(h0|(h1<<26)) + uint64(p.pad[0]); binary.LittleEndian.PutUint32(tag[0:], uint32(f))
	f = uint64((h1>>6)|(h2<<20)) + uint64(p.pad[1]) + (f >> 32); binary.LittleEndian.PutUint32(tag[4:], uint32(f))
	f = uint64((h2>>12)|(h3<<14)) + uint64(p.pad[2]) + (f >> 32); binary.LittleEndian.PutUint32(tag[8:], uint32(f))
	f = uint64((h3>>18)|(h4<<8)) + uint64(p.pad[3]) + (f >> 32); binary.LittleEndian.PutUint32(tag[12:], uint32(f))
}

func aeadSeal(key, nonce, ad, pt, out []byte) {
	var otk [64]byte
	chachaBlock(key, 0, nonce, &otk)
	chachaXOR(key, 1, nonce, pt, out[:len(pt)])
	p := polyInit(otk[:32])
	p.updatePadded(ad)
	p.updatePadded(out[:len(pt)])
	var lens [16]byte
	binary.LittleEndian.PutUint64(lens[0:], uint64(len(ad)))
	binary.LittleEndian.PutUint64(lens[8:], uint64(len(pt)))
	p.block(lens[:])
	p.finish(out[len(pt):])
}

func aeadOpen(key, nonce, ad, ctTag, out []byte) bool {
	if len(ctTag) < 16 {
		return false
	}
	ctlen := len(ctTag) - 16
	var otk [64]byte
	chachaBlock(key, 0, nonce, &otk)
	p := polyInit(otk[:32])
	p.updatePadded(ad)
	p.updatePadded(ctTag[:ctlen])
	var lens [16]byte
	binary.LittleEndian.PutUint64(lens[0:], uint64(len(ad)))
	binary.LittleEndian.PutUint64(lens[8:], uint64(ctlen))
	p.block(lens[:])
	var exp [16]byte
	p.finish(exp[:])
	if subtle.ConstantTimeCompare(exp[:], ctTag[ctlen:]) != 1 {
		return false
	}
	chachaXOR(key, 1, nonce, ctTag[:ctlen], out[:ctlen])
	return true
}

// ---------- Noise XX ----------
type noiseCS struct {
	k    [32]byte
	hasK bool
	n    uint64
}
type noiseSS struct {
	cs noiseCS
	ck [32]byte
	h  [32]byte
}

func noiseNonce(n uint64) [12]byte {
	var out [12]byte
	binary.LittleEndian.PutUint64(out[4:], n)
	return out
}
func (ss *noiseSS) mixHash(d []byte) {
	h := sha256.New()
	h.Write(ss.h[:])
	h.Write(d)
	copy(ss.h[:], h.Sum(nil))
}
func noiseHKDF2(ck []byte, ikm []byte) ([32]byte, [32]byte) {
	tk := hmacSHA256(ck, ikm)
	o1 := hmacSHA256(tk[:], []byte{1})
	var m2 [33]byte
	copy(m2[:32], o1[:])
	m2[32] = 2
	o2 := hmacSHA256(tk[:], m2[:])
	return o1, o2
}
func (ss *noiseSS) mixKey(ikm []byte) {
	ss.ck, ss.cs.k = noiseHKDF2(ss.ck[:], ikm)
	ss.cs.hasK = true
	ss.cs.n = 0
}
func (ss *noiseSS) encHash(pt []byte) []byte {
	var out []byte
	if ss.cs.hasK {
		out = make([]byte, len(pt)+16)
		nn := noiseNonce(ss.cs.n)
		ss.cs.n++
		aeadSeal(ss.cs.k[:], nn[:], ss.h[:], pt, out)
	} else {
		out = append([]byte(nil), pt...)
	}
	ss.mixHash(out)
	return out
}
func (ss *noiseSS) decHash(ct []byte) []byte {
	var out []byte
	if ss.cs.hasK {
		out = make([]byte, len(ct)-16)
		nn := noiseNonce(ss.cs.n)
		ss.cs.n++
		if !aeadOpen(ss.cs.k[:], nn[:], ss.h[:], ct, out) {
			panic("noise decrypt failed")
		}
	} else {
		out = append([]byte(nil), ct...)
	}
	ss.mixHash(ct)
	return out
}

// noiseXXHandshake takes loaded static keys and loads each ephemeral key once.
func noiseXXHandshake(is, rs *ecdh.PrivateKey, iePr, rePr []byte) (noiseCS, noiseCS, [32]byte) {
	const proto = "Noise_XX_25519_ChaChaPoly_SHA256"
	var I, R noiseSS
	copy(I.h[:], proto); copy(I.ck[:], proto)
	copy(R.h[:], proto); copy(R.ck[:], proto)
	I.mixHash([]byte("bench")); R.mixHash([]byte("bench"))
	isPu, rsPu := is.PublicKey().Bytes(), rs.PublicKey().Bytes()
	ie := x25519Key(iePr)
	iePu := ie.PublicKey().Bytes()
	// msg 0
	I.mixHash(iePu); m0p := I.encHash(nil)
	R.mixHash(iePu); R.decHash(m0p)
	// msg 1
	re := x25519Key(rePr)
	rePu := re.PublicKey().Bytes()
	R.mixHash(rePu)
	R.mixKey(x25519DH(re, iePu))
	s1 := R.encHash(rsPu)
	R.mixKey(x25519DH(rs, iePu))
	p1 := R.encHash(nil)
	I.mixHash(rePu)
	I.mixKey(x25519DH(ie, rePu))
	rrs := I.decHash(s1)
	I.mixKey(x25519DH(ie, rrs))
	I.decHash(p1)
	// msg 2
	s2 := I.encHash(isPu)
	I.mixKey(x25519DH(is, rePu))
	p2 := I.encHash(nil)
	ris := R.decHash(s2)
	R.mixKey(x25519DH(re, ris))
	R.decHash(p2)
	k1, _ := noiseHKDF2(I.ck[:], nil)
	k2, _ := noiseHKDF2(R.ck[:], nil)
	return noiseCS{k: k1, hasK: true}, noiseCS{k: k2, hasK: true}, R.h
}

// ---------- age v1 X25519 ----------
var b64np = base64.RawStdEncoding

func ageEncrypt(recPub, pt, fk, ephSec, pnonce []byte) []byte {
	eph := x25519Key(ephSec)
	ephPub := eph.PublicKey().Bytes()
	sh := x25519DH(eph, recPub)
	salt := append(append([]byte(nil), ephPub...), recPub...)
	wk := hkdfSHA256_32(salt, sh, "age-encryption.org/v1/X25519")
	var wrapped [32]byte
	var z12 [12]byte
	aeadSeal(wk[:], z12[:], nil, fk, wrapped[:])
	noMac := fmt.Sprintf("age-encryption.org/v1\n-> X25519 %s\n%s\n---",
		b64np.EncodeToString(ephPub), b64np.EncodeToString(wrapped[:]))
	mk := hkdfSHA256_32(nil, fk, "header")
	mac := hmacSHA256(mk[:], []byte(noMac))
	hdr := noMac + " " + b64np.EncodeToString(mac[:]) + "\n"
	pk := hkdfSHA256_32(pnonce, fk, "payload")
	nchunks := (len(pt) + 65535) / 65536
	if len(pt) == 0 {
		nchunks = 1
	}
	out := make([]byte, len(hdr)+16+len(pt)+nchunks*16)
	pos := copy(out, hdr)
	pos += copy(out[pos:], pnonce)
	var ctr uint64
	for off := 0; ; {
		take := len(pt) - off
		if take > 65536 {
			take = 65536
		}
		fin := off+take == len(pt)
		var nn [12]byte
		binary.BigEndian.PutUint64(nn[3:11], ctr)
		if fin {
			nn[11] = 1
		}
		aeadSeal(pk[:], nn[:], nil, pt[off:off+take], out[pos:pos+take+16])
		pos += take + 16
		if fin {
			break
		}
		off += take
		ctr++
	}
	return out[:pos]
}

func ageDecrypt(id *ecdh.PrivateKey, ct []byte) []byte {
	s := string(ct[:256])
	lines := strings.SplitN(s, "\n", 5)
	ephPub, _ := b64np.DecodeString(strings.TrimPrefix(lines[1], "-> X25519 "))
	wrapped, _ := b64np.DecodeString(lines[2])
	mac, _ := b64np.DecodeString(strings.TrimPrefix(lines[3], "--- "))
	sh := x25519DH(id, ephPub)
	salt := append(append([]byte(nil), ephPub...), id.PublicKey().Bytes()...)
	wk := hkdfSHA256_32(salt, sh, "age-encryption.org/v1/X25519")
	var z12 [12]byte
	var fk [16]byte
	if !aeadOpen(wk[:], z12[:], nil, wrapped, fk[:]) {
		panic("unwrap failed")
	}
	noMacLen := len(lines[0]) + 1 + len(lines[1]) + 1 + len(lines[2]) + 1 + 3
	mk := hkdfSHA256_32(nil, fk[:], "header")
	emac := hmacSHA256(mk[:], ct[:noMacLen])
	if subtle.ConstantTimeCompare(mac, emac[:]) != 1 {
		panic("mac failed")
	}
	pos := len(lines[0]) + 1 + len(lines[1]) + 1 + len(lines[2]) + 1 + len(lines[3]) + 1
	pk := hkdfSHA256_32(ct[pos:pos+16], fk[:], "payload")
	pos += 16
	out := make([]byte, len(ct)-pos)
	outPos := 0
	var ctr uint64
	for pos < len(ct) {
		rem := len(ct) - pos
		fin := rem <= 65552
		take := rem
		if !fin {
			take = 65552
		}
		var nn [12]byte
		binary.BigEndian.PutUint64(nn[3:11], ctr)
		if fin {
			nn[11] = 1
		}
		if !aeadOpen(pk[:], nn[:], nil, ct[pos:pos+take], out[outPos:outPos+take-16]) {
			panic("stream failed")
		}
		outPos += take - 16
		pos += take
		ctr++
	}
	return out[:outPos]
}

func key32(seed byte) []byte {
	b := make([]byte, 32)
	for i := 0; i < 32; i++ {
		b[i] = byte((i*37 + int(seed)) & 0xff)
	}
	return b
}

func makePayload10m() []byte {
	b := make([]byte, 10485760)
	for i := range b {
		b[i] = byte((i*131 + 17) & 0xff)
	}
	return b
}

func main() {
	act := "verify"
	if len(os.Args) > 1 {
		act = os.Args[1]
	}
	switch act {
	case "verify":
		a1 := argon2id("correct horse battery staple", "0123456789abcdef", 65536, 1, 1)
		a4 := argon2id("correct horse battery staple", "0123456789abcdef", 65536, 1, 4)
		is, rs, iePr, rePr := x25519Key(key32(1)), x25519Key(key32(2)), key32(3), key32(4)
		var isend, rrecv noiseCS
		var h [32]byte
		for i := 0; i < 10; i++ {
			isend, rrecv, h = noiseXXHandshake(is, rs, iePr, rePr)
		}
		pt10 := makePayload10m()
		ctbuf, ptbuf := make([]byte, 65528), make([]byte, 65512)
		for i := 0; i < 160; i++ {
			nn := noiseNonce(isend.n); isend.n++
			aeadSeal(isend.k[:], nn[:], nil, pt10[:65512], ctbuf)
			nn2 := noiseNonce(rrecv.n); rrecv.n++
			if !aeadOpen(rrecv.k[:], nn2[:], nil, ctbuf, ptbuf) {
				panic("tr fail")
			}
		}
		comb := append(append([]byte(nil), ctbuf...), ptbuf...)
		nth := sha256.Sum256(comb)
		ap, ae, afk, an := x25519Key(key32(10)), key32(11), key32(12)[:16], key32(13)[:16]
		apu := ap.PublicKey().Bytes()
		actBytes := ageEncrypt(apu, pt10, afk, ae, an)
		aptBytes := ageDecrypt(ap, actBytes)
		hEnc := sha256.Sum256(actBytes)
		hDec := sha256.Sum256(aptBytes)
		fmt.Printf("argon2_p1=%s\nargon2_p4=%s\nnoise_hs=%s\nnoise_tr=%s\nage_enc=%s\nage_dec=%s\n",
			hex.EncodeToString(a1), hex.EncodeToString(a4), hex.EncodeToString(h[:]),
			hex.EncodeToString(nth[:]), hex.EncodeToString(hEnc[:]), hex.EncodeToString(hDec[:]))
	case "argon2_p1":
		t0 := time.Now()
		_ = argon2id("correct horse battery staple", "0123456789abcdef", 65536, 1, 1)
		fmt.Printf("%.3f\n", float64(time.Since(t0).Nanoseconds())/1e6)
	case "argon2_p4":
		t0 := time.Now()
		_ = argon2id("correct horse battery staple", "0123456789abcdef", 65536, 1, 4)
		fmt.Printf("%.3f\n", float64(time.Since(t0).Nanoseconds())/1e6)
	case "noise_hs":
		is, rs, iePr, rePr := x25519Key(key32(1)), x25519Key(key32(2)), key32(3), key32(4)
		t0 := time.Now()
		for i := 0; i < 1000; i++ {
			noiseXXHandshake(is, rs, iePr, rePr)
		}
		fmt.Printf("%.3f\n", float64(time.Since(t0).Nanoseconds())/1e6)
	case "noise_tr":
		is, rs, iePr, rePr := x25519Key(key32(1)), x25519Key(key32(2)), key32(3), key32(4)
		isend, rrecv, _ := noiseXXHandshake(is, rs, iePr, rePr)
		pt10 := makePayload10m()
		ctbuf, ptbuf := make([]byte, 65528), make([]byte, 65512)
		t0 := time.Now()
		for i := 0; i < 160; i++ {
			nn := noiseNonce(isend.n); isend.n++
			aeadSeal(isend.k[:], nn[:], nil, pt10[:65512], ctbuf)
			nn2 := noiseNonce(rrecv.n); rrecv.n++
			if !aeadOpen(rrecv.k[:], nn2[:], nil, ctbuf, ptbuf) {
				panic("tr fail")
			}
		}
		fmt.Printf("%.3f\n", float64(time.Since(t0).Nanoseconds())/1e6)
	case "age_enc":
		ap, ae, afk, an := x25519Key(key32(10)), key32(11), key32(12)[:16], key32(13)[:16]
		apu := ap.PublicKey().Bytes()
		pt10 := makePayload10m()
		t0 := time.Now()
		_ = ageEncrypt(apu, pt10, afk, ae, an)
		fmt.Printf("%.3f\n", float64(time.Since(t0).Nanoseconds())/1e6)
	case "age_dec":
		ap, ae, afk, an := x25519Key(key32(10)), key32(11), key32(12)[:16], key32(13)[:16]
		apu := ap.PublicKey().Bytes()
		pt10 := makePayload10m()
		ct := ageEncrypt(apu, pt10, afk, ae, an)
		t0 := time.Now()
		_ = ageDecrypt(ap, ct)
		fmt.Printf("%.3f\n", float64(time.Since(t0).Nanoseconds())/1e6)
	}
}
