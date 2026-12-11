// [Alien pure view (go) | 11 fns, 0 structs | 11 effectful]
package acr_tls_vault

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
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

// module acr_tls_vault

// import acr_tls

// import crypto_secret as cs

// export: acr-tls-ticket-vault-new, acr-tls-ticket-vault-from, acr-tls-server-cfg-vault, acr-tls-ticket-vault-take, acr-tls-ticket-vault-opts, acr-tls-scrub-ticket!, acr-tls-ephemeral-vault-new, acr-tls-connect-vault, acr-tls-secrets-vault, acr-tls-scrub-conn!

// Fresh 32-byte server ticket encryption key drawn from the OS CSPRNG into a SecretBuf.
// !caps: (!ffi !fs-ro)
func acrTlsTicketVaultNew() cs.Secretbuf {
	return cs.secretRandom(32)
}

// SecretBuf holding a copy of a caller-supplied ticket key or passphrase (the caller's str is not wiped).
// !caps: (!ffi !fs-ro)
func acrTlsTicketVaultFrom(raw string) cs.Secretbuf {
	if (alLen(raw) == 0) {
		panic("acr_tls_vault: ticket key must be nonempty")
	} else {
		return cs.secretFromBytes(raw)
	}
}

// acr-tls-server-cfg-opts with 'ticket-key taken from the vault (session tickets enabled under that key).
// !caps: (!io !fs-ro !ffi)
func acrTlsServerCfgVault(certDer string, key string, opts map[AlSym]string, vault cs.Secretbuf) *Tlsservercfg {
	return acrTlsServerCfgOpts(certDer, key, alPut(opts, alSym("ticket-key"), cs.secretToBytes(vault)))
}

// Move the connection's latest serialized resumption ticket into a SecretBuf; nil when none was received.
// !caps: (!ffi !fs-ro)
func acrTlsTicketVaultTake(conn Tlsconnection) *cs.Secretbuf {
	t0 := acrTlsTakeTicket(conn)
	if (alLen(t0) == 0) {
		return nil
	} else {
		return cs.secretFromBytes(t0)
	}
}

// Client connect options with 'session-ticket set from a vaulted ticket (for acr-tls-connect-opts).
// !caps: !ffi
func acrTlsTicketVaultOpts(opts map[AlSym]string, vault cs.Secretbuf) map[AlSym]string {
	return alNarrow[map[AlSym]string](alPut(opts, alSym("session-ticket"), cs.secretToBytes(vault)))
}

// Wipe (DSE-immune ffi-zeroize!), audit and unmap a vaulted ticket key or ticket; returns t.
// !caps: !ffi
func acrTlsScrubTicketBang(vault cs.Secretbuf) bool {
	return cs.secretFreeBang(vault)
}

// Fresh single-use 32-byte ephemeral handshake seed from the OS CSPRNG in a best-effort mlock'ed SecretBuf.
// !caps: (!ffi !fs-ro)
func acrTlsEphemeralVaultNew() cs.Secretbuf {
	return cs.secretLockBang(cs.secretRandom(32))
}

// acr-tls-connect-opts with the ephemeral X25519 / ML-KEM-768 shares and hello random derived from the vaulted
// 32-byte seed; the vault is retired (wiped, still mapped, rejected by live accessors) before the connect.
// !caps: (!io !fs-ro !ffi)
func acrTlsConnectVault(host string, port int64, sni string, opts map[AlSym]string, vault cs.Secretbuf) *Tlsconnection {
	seed := cs.secretToBytes(vault)
	if (!(alLen(seed) == 32)) {
		panic("acr_tls_vault: ephemeral seed vault must hold 32 bytes")
	} else {
		_r := cs.secretRetireBang(vault)
		return acrTlsConnectOpts(host, port, sni, alPut(opts, alSym("ephemeral-seed"), seed))
	}
}

// SecretBuf with the connection's client and server application traffic secrets and resumption secret
// (c-secret || s-secret || res-secret, each Hash.length bytes) for key exporters; the handle is unchanged.
// !caps: (!ffi !fs-ro)
func acrTlsSecretsVault(conn Tlsconnection) cs.Secretbuf {
	return cs.secretLockBang(cs.secretFromBytes(acrTlsSessionSecrets(conn)))
}

// Wipe, audit and unmap every vault in vs (live or retired), each exactly once.
// local
// !caps: !ffi
func scrubVaults(vs []cs.Secretbuf) bool {
	if (vs == nil) {
		return true
	} else if alTruthy(cs.secretRetiredP(alHead(vs))) {
		_u := cs.secretUnmapBang(alHead(vs))
		return scrubVaults(alTail(vs))
	} else {
		_f := cs.secretFreeBang(alHead(vs))
		return scrubVaults(alTail(vs))
	}
}

// Handshake completion or close: scrub every vault in vs (ephemeral seeds, exported secrets, tickets), then
// return the acr-tls-scrub copy of conn for the caller to rebind.
// !caps: !ffi
func acrTlsScrubConnBang(conn Tlsconnection, vs []cs.Secretbuf) Tlsconnection {
	_v := scrubVaults(vs)
	return acrTlsScrub(conn)
}

