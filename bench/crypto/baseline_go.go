// bench/crypto/baseline_go.go -- Go standard-library arm for the classical + PQC crypto benchmark suite.
// Build: go build -o go-arm bench/crypto/baseline_go.go   (stdlib only, no external modules)
// Usage: go-arm verify | go-arm <workload>
// Every workload mirrors bench/crypto/alien_arm.aln exactly: same inputs, same iteration counts, same
// chaining, and `verify` prints the SHA-256 of each workload's final output for bit-exact cross-checks.
// Requires Go >= 1.26 (crypto/sha3, crypto/mlkem, crypto/mlkem/mlkemtest, crypto/mldsa,
// ecdsa.ParseRawPrivateKey, deterministic RFC 6979 ecdsa signing with a nil random source).
package main

import (
	"bytes"
	"crypto"
	"crypto/aes"
	"crypto/cipher"
	"crypto/ecdh"
	"crypto/ecdsa"
	"crypto/ed25519"
	"crypto/elliptic"
	"crypto/mldsa"
	"crypto/mlkem"
	"crypto/mlkem/mlkemtest"
	"crypto/sha256"
	"crypto/sha3"
	"crypto/sha512"
	"encoding/asn1"
	"encoding/hex"
	"fmt"
	"math/big"
	"os"
	"runtime"
	"time"
)

func gen(n int, mul, add int) []byte {
	b := make([]byte, n)
	for i := range b {
		b[i] = byte((i*mul + add) & 255)
	}
	return b
}

func must(err error, what string) {
	if err != nil {
		fmt.Fprintf(os.Stderr, "go-arm: %s: %v\n", what, err)
		os.Exit(1)
	}
}

func check(ok bool, what string) {
	if !ok {
		fmt.Fprintf(os.Stderr, "go-arm: verification failed: %s\n", what)
		os.Exit(1)
	}
}

// aeadLoop seals pt, opens it back, and feeds the ciphertext forward as the next plaintext.
func aeadLoop(a cipher.AEAD, n int, nonce []byte) []byte {
	pt, aad := gen(16384, 131, 17), gen(16, 37, 3)
	ct := make([]byte, 0, len(pt)+16)
	back := make([]byte, 0, len(pt))
	var err error
	for i := 0; i < n; i++ {
		ct = a.Seal(ct[:0], nonce, pt, aad)
		back, err = a.Open(back[:0], nonce, ct, aad)
		must(err, "aead open")
		copy(pt, ct[:len(pt)])
	}
	return ct
}

func wAES(n int) []byte {
	blk, err := aes.NewCipher(gen(16, 37, 1))
	must(err, "aes")
	g, err := cipher.NewGCM(blk)
	must(err, "gcm")
	return aeadLoop(g, n, gen(12, 37, 2))
}

func wAES256(n int) []byte {
	blk, err := aes.NewCipher(gen(32, 37, 13))
	must(err, "aes")
	g, err := cipher.NewGCM(blk)
	must(err, "gcm")
	return aeadLoop(g, n, gen(12, 37, 14))
}

func wSHA256(n int) []byte {
	buf := gen(65536, 131, 17)
	var d [32]byte
	for i := 0; i < n; i++ {
		d = sha256.Sum256(buf)
	}
	return d[:]
}

func wSHA512(n int) []byte {
	buf := gen(65536, 131, 17)
	var d [64]byte
	for i := 0; i < n; i++ {
		d = sha512.Sum512(buf)
	}
	return d[:]
}

func wSHA3(n int) []byte {
	buf := gen(16384, 131, 17)
	var d [32]byte
	for i := 0; i < n; i++ {
		d = sha3.Sum256(buf)
	}
	return d[:]
}

// wX25519 runs the RFC 7748 section 5.2 iteration (k, u) <- (X25519(k, u), k) through crypto/ecdh.
func wX25519(n int) []byte {
	k, u := make([]byte, 32), make([]byte, 32)
	k[0], u[0] = 9, 9
	c := ecdh.X25519()
	for i := 0; i < n; i++ {
		sk, err := c.NewPrivateKey(k)
		must(err, "x25519 sk")
		pk, err := c.NewPublicKey(u)
		must(err, "x25519 pk")
		r, err := sk.ECDH(pk)
		must(err, "x25519")
		u, k = k, r
	}
	return k
}

func wEdSign(n int) []byte {
	sk := ed25519.NewKeyFromSeed(gen(32, 37, 6))
	msg := gen(64, 37, 7)
	for i := 0; i < n; i++ {
		msg = ed25519.Sign(sk, msg)
	}
	return msg
}

func wEdVerify(n int) []byte {
	sk := ed25519.NewKeyFromSeed(gen(32, 37, 6))
	pk := sk.Public().(ed25519.PublicKey)
	msg := gen(64, 37, 7)
	sig := ed25519.Sign(sk, msg)
	for i := 0; i < n; i++ {
		check(ed25519.Verify(pk, msg, sig), "ed25519 verify")
	}
	return sig
}

func p256Key() *ecdsa.PrivateKey {
	k, err := ecdsa.ParseRawPrivateKey(elliptic.P256(), gen(32, 37, 8))
	must(err, "p256 key")
	return k
}

type ecSig struct{ R, S *big.Int }

// p256SignRS signs SHA-256(msg) deterministically (RFC 6979, nil random source) and returns r||s.
func p256SignRS(k *ecdsa.PrivateKey, msg []byte) []byte {
	d := sha256.Sum256(msg)
	der, err := k.Sign(nil, d[:], crypto.SHA256)
	must(err, "p256 sign")
	var s ecSig
	_, err = asn1.Unmarshal(der, &s)
	must(err, "der decode")
	out := make([]byte, 64)
	s.R.FillBytes(out[:32])
	s.S.FillBytes(out[32:])
	return out
}

func wP256Sign(n int) []byte {
	k := p256Key()
	msg := gen(64, 37, 7)
	for i := 0; i < n; i++ {
		msg = p256SignRS(k, msg)
	}
	return msg
}

func wP256Verify(n int) []byte {
	k := p256Key()
	msg := gen(64, 37, 7)
	rs := p256SignRS(k, msg)
	r, s := new(big.Int).SetBytes(rs[:32]), new(big.Int).SetBytes(rs[32:])
	for i := 0; i < n; i++ {
		d := sha256.Sum256(msg)
		check(ecdsa.Verify(&k.PublicKey, d[:], r, s), "p256 verify")
	}
	return rs
}

func kemKey(d, z []byte) *mlkem.DecapsulationKey768 {
	k, err := mlkem.NewDecapsulationKey768(append(append([]byte{}, d...), z...))
	must(err, "mlkem keygen")
	return k
}

func wKemKeygen(n int) []byte {
	d, z := gen(32, 37, 9), gen(32, 37, 10)
	var ek []byte
	for i := 0; i < n; i++ {
		ek = kemKey(d, z).EncapsulationKey().Bytes()
		d = ek[:32]
	}
	return ek
}

func wKemEncaps(n int) []byte {
	ek := kemKey(gen(32, 37, 9), gen(32, 37, 10)).EncapsulationKey()
	m := gen(32, 37, 11)
	var ct []byte
	for i := 0; i < n; i++ {
		ss, c, err := mlkemtest.Encapsulate768(ek, m)
		must(err, "mlkem encaps")
		ct, m = c, ss
	}
	return append(ct, m...)
}

func wKemDecaps(n int) []byte {
	dk := kemKey(gen(32, 37, 9), gen(32, 37, 10))
	ss, ct, err := mlkemtest.Encapsulate768(dk.EncapsulationKey(), gen(32, 37, 11))
	must(err, "mlkem encaps")
	for i := 0; i < n; i++ {
		got, err := dk.Decapsulate(ct)
		must(err, "mlkem decaps")
		check(bytes.Equal(got, ss), "mlkem768 decaps")
	}
	return ss
}

func dsaKey() *mldsa.PrivateKey {
	k, err := mldsa.NewPrivateKey(mldsa.MLDSA65(), gen(32, 37, 12))
	must(err, "mldsa keygen")
	return k
}

func wDsaKeygen(n int) []byte {
	xi := gen(32, 37, 12)
	var pk []byte
	for i := 0; i < n; i++ {
		k, err := mldsa.NewPrivateKey(mldsa.MLDSA65(), xi)
		must(err, "mldsa keygen")
		pk = k.PublicKey().Bytes()
		xi = pk[:32]
	}
	return pk
}

func wDsaSign(n int) []byte {
	k := dsaKey()
	msg := gen(64, 37, 7)
	opts := &mldsa.Options{}
	for i := 0; i < n; i++ {
		sig, err := k.SignDeterministic(msg, opts)
		must(err, "mldsa sign")
		msg = sig
	}
	return msg
}

func wDsaVerify(n int) []byte {
	k := dsaKey()
	msg := gen(64, 37, 7)
	opts := &mldsa.Options{}
	sig, err := k.SignDeterministic(msg, opts)
	must(err, "mldsa sign")
	pk := k.PublicKey()
	for i := 0; i < n; i++ {
		must(mldsa.Verify(pk, msg, sig, opts), "mldsa65 verify")
	}
	return sig
}

type workload struct {
	name  string
	iters int
	run   func(int) []byte
}

// workloads is ordered and sized exactly like bench/crypto/alien_arm.aln `iters`. A nil run marks a
// primitive the Go standard library does not export (ChaCha20-Poly1305 lives in golang.org/x/crypto),
// reported as SKIP rather than pulling in an external module.
var workloads = []workload{
	{"aes128gcm_16k", 20000, wAES}, {"aes256gcm_16k", 20000, wAES256},
	{"chacha20poly1305_16k", 10000, nil},
	{"sha256_64k", 10000, wSHA256}, {"sha512_64k", 10000, wSHA512},
	{"sha3_256_16k", 2000, wSHA3},
	{"x25519", 1000, wX25519}, {"ed25519_sign", 1000, wEdSign},
	{"ed25519_verify", 1000, wEdVerify}, {"p256_sign", 1000, wP256Sign},
	{"p256_verify", 1000, wP256Verify}, {"mlkem768_keygen", 1000, wKemKeygen},
	{"mlkem768_encaps", 1000, wKemEncaps}, {"mlkem768_decaps", 1000, wKemDecaps},
	{"mldsa65_keygen", 300, wDsaKeygen}, {"mldsa65_sign", 100, wDsaSign},
	{"mldsa65_verify", 300, wDsaVerify},
}

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintln(os.Stderr, "usage: go-arm version|verify|<workload>")
		os.Exit(2)
	}
	if os.Args[1] == "version" {
		fmt.Println(runtime.Version())
		return
	}
	if os.Args[1] == "verify" {
		for _, w := range workloads {
			if w.run == nil {
				fmt.Printf("%s/%d=SKIP\n", w.name, w.iters)
				continue
			}
			d := sha256.Sum256(w.run(w.iters))
			fmt.Printf("%s/%d=%s\n", w.name, w.iters, hex.EncodeToString(d[:]))
		}
		return
	}
	for _, w := range workloads {
		if w.name != os.Args[1] {
			continue
		}
		if w.run == nil {
			fmt.Println("SKIP")
			return
		}
		warm := w.iters / 10
		if warm < 1 {
			warm = 1
		}
		w.run(warm)
		t0 := time.Now()
		w.run(w.iters)
		fmt.Printf("%.6f\n", float64(time.Since(t0).Nanoseconds())/1e6)
		return
	}
	fmt.Fprintf(os.Stderr, "unknown workload: %s\n", os.Args[1])
	os.Exit(2)
}
