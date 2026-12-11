// [Alien pure view (go) | 6 fns, 0 structs | 5 effectful]
package acr_quic_pqc

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// module acr_quic_pqc

// import acr_quic as q

// import acr_quic_crypto as qc

// import crypto_secret as cs

// export: quic-mldsa-server-config, quic-new-mldsa-server-config, quic-secret-vault, quic-ku-vault-next!, quic-vault-packet-keys, quic-vault-scrub-all!

// Server QuicConfig for a FIPS 204 ML-DSA-level (44, 65, 87) identity from the 32-byte seed xi, with the
// quic-server-config defaults (30 s idle, 1 MiB / 256 KiB windows, 100 streams); nil for a bad level or seed.
// Its quicconfig-pub is the ML-DSA public key clients pin.
func quicMldsaServerConfig(level int64, xi string, alpn string) *q.Quicconfig {
	c := func() any { if (alLen(xi) == 32) { return qc.quicMldsaCert(level, xi) }; return nil }()
	if (c == nil) {
		return nil
	} else {
		return q.makeQuicconfig(
			qc.quicMldsaIdBlob(level, xi, alHead(c)),
			alTail(c),
			alpn,
			0,
			30000,
			1048576,
			262144,
			100,
		)
	}
}

// quic-mldsa-server-config with a fresh seed from the OS CSPRNG.
// !caps: !fs-ro
func quicNewMldsaServerConfig(level int64, alpn string) *q.Quicconfig {
	return quicMldsaServerConfig(level, cs.csprngBytes(32), alpn)
}

// Best-effort mlock'ed SecretBuf holding a copy of a 32-byte (SHA-256) or 48-byte (SHA-384) 1-RTT traffic secret;
// the caller's str is not wiped.
// !caps: (!ffi !fs-ro)
func quicSecretVault(secret string) cs.Secretbuf {
	if alTruthy(qc.quicSecretLenOk(secret)) {
		return cs.secretLockBang(cs.secretFromBytes(secret))
	} else {
		panic("acr_quic_pqc: 1-RTT traffic secret must be 32 or 48 bytes")
	}
}

// RFC 9001 Section 6.1 key update of a vaulted secret: the next-phase secret (same length and hash) in a new
// vault, after the previous phase is wiped, audited and unmapped; only the returned handle stays valid.
// !caps: (!ffi !fs-ro)
func quicKuVaultNextBang(v cs.Secretbuf) cs.Secretbuf {
	nx := quicSecretVault(
		cs.secretWithBytes(
			v,
			func(b string) any {
				return qc.quicKuSecret(b)
			},
		),
	)
	_f := cs.secretFreeBang(v)
	return nx
}

// RFC 9001 Section 5.1 packet protection material (key iv hp) of a vaulted secret for cipher.
// !caps: !ffi
func quicVaultPacketKeys(cipher int64, v cs.Secretbuf) []string {
	return cs.secretWithBytes(
		v,
		func(b string) any {
			return qc.quicPacketKeys(cipher, b)
		},
	)
}

// Connection teardown: wipe, audit and unmap every vaulted secret; returns t.
// !caps: !ffi
func quicVaultScrubAllBang(vs []cs.Secretbuf) bool {
	return cs.secretFreeAllBang(vs)
}

