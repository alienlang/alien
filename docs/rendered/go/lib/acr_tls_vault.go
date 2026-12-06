// [Alien pure view (go) | 6 fns, 0 structs | 6 effectful]
package acr_tls_vault

// Alien semantics helpers used below
type AlSym string

func alSym(s string) AlSym { return AlSym(s) }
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

// import exp.crypto_secret as cs

// export: acr-tls-ticket-vault-new, acr-tls-ticket-vault-from, acr-tls-server-cfg-vault, acr-tls-ticket-vault-take, acr-tls-ticket-vault-opts, acr-tls-scrub-ticket!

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

