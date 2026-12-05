// [Alien pure view (go) | 19 fns, 2 structs | 11 effectful]
package acr_grpc_tls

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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_grpc_tls

// export: grpc-send, grpctlsdir, make-grpctlsdir, grpctlsdir-secret, grpctlsdir-key, grpctlsdir-iv, grpctlsdir-seq-hi, grpctlsdir-seq-lo, grpctlspost, make-grpctlspost, grpctlspost-parts, grpctlspost-have, grpctlspost-need, tls-until, tls-left, tls-dir-live, tls-dir-next, tls-dir-rotate, tls-record-write, tls-write-update, tls-record-read, tls-ticket-ok, tr-watch, tr-read, tr-write-all, tr-close

// import acr_net as net

// import acr_h2 as h2

// import acr_tls as tls

// import acr_grpc_codec as gc

// Catch mailbox-full errors on control paths that must still release ownership.
// !caps: (!actors !try)
func grpcSend[M any](to AlPid[M], msg M) bool {
	r := xaTry(
		func() bool {
			send(to, msg)
			return true
		},
	)
	return (vecp(r) && alEq(alAt(r, 0), alSym("ok")))
}

// A single TLS application direction; each actor owns only its own record keys and sequence.
type GrpcTlsDir struct {
	Secret string
	Key string
	Iv string
	SeqHi int64
	SeqLo int64
}

func makeGrpctlsdir(secret string, key string, iv string, seqHi int64, seqLo int64) GrpcTlsDir {
	return GrpcTlsDir{Secret: secret, Key: key, Iv: iv, SeqHi: seqHi, SeqLo: seqLo}
}

// Create an I/O deadline once, not once per record or TCP wait.
// !caps: !io
func tlsUntil(ms int64) int64 {
	if (ms < 0) {
		return -1
	} else {
		return alWrap((net.acrMonotonicNs() + alWrap((gc.imin(ms, 86400000) * 1000000))))
	}
}

// Get the remaining budget for a record-layer socket operation.
// !caps: !io
func tlsLeft(until int64) int64 {
	if (until < 0) {
		return -1
	} else {
		return gc.msUntil(until, net.acrMonotonicNs())
	}
}

// Reserve the final record number to detect exhaustion before nonce reuse.
func tlsDirLive(d GrpcTlsDir) bool {
	return (!((grpctlsdirSeqHi(d) == 4294967295) && (grpctlsdirSeqLo(d) == 4294967295)))
}

// Advance after exactly one successfully authenticated or transmitted record.
func tlsDirNext(d GrpcTlsDir) GrpcTlsDir {
	lo := alWrap((grpctlsdirSeqLo(d) + 1))
	if (lo > 4294967295) {
		return grpctlsdirWithSeqHi(grpctlsdirWithSeqLo(d, 0), alWrap((grpctlsdirSeqHi(d) + 1)))
	} else {
		return grpctlsdirWithSeqLo(d, lo)
	}
}

// KeyUpdate installs the next traffic secret and restarts this direction at sequence zero.
func tlsDirRotate(d GrpcTlsDir) GrpcTlsDir {
	sec := tls.hkdfExpandLabel(grpctlsdirSecret(d), "traffic upd", "", 32)
	return makeGrpctlsdir(
		sec,
		tls.hkdfExpandLabel(sec, "key", "", alLen(grpctlsdirKey(d))),
		tls.hkdfExpandLabel(sec, "iv", "", 12),
		0,
		0,
	)
}

// XOR the TLS static IV and padded sequence number, both exactly twelve bytes.
// local
func tlsNonceXor(iv string, seq string, i int64, acc []string) string {
	if (i < 0) {
		return bytesConcat(acc)
	} else {
		return tlsNonceXor(iv, seq, alWrap((i - 1)), alCons(bytesByte((alAt(iv, i) ^ alAt(seq, i))), acc))
	}
}

// Derive the nonce from the current direction's record sequence.
// local
func tlsDirNonce(d GrpcTlsDir) string {
	return tlsNonceXor(
		grpctlsdirIv(d),
		alCat(gc.u32Be(0), gc.u32Be(grpctlsdirSeqHi(d)), gc.u32Be(grpctlsdirSeqLo(d))),
		11,
		nil,
	)
}

// Encrypt one TLSInnerPlaintext using the negotiated cipher's key and the exact outer header as AAD.
// !caps: !io
func tlsRecordWrite(fd int64, d GrpcTlsDir, typ int64, body string, until int64) bool {
	if (!alTruthy(tlsDirLive(d))) {
		return nil
	} else {
		key := grpctlsdirKey(d)
		nonce := tlsDirNonce(d)
		header := alCat(bytesByte(23), gc.u16Be(771), gc.u16Be(alWrap((alLen(body) + 17))))
		inner := alCat(body, bytesByte(typ))
		wire := alCat(header, func() any { if (alLen(key) == 16) { return tls.aes128GcmEncrypt(key, nonce, header, inner) }; return tls.aeadEncrypt(key, nonce, header, inner) }())
		left := tlsLeft(until)
		return ((!(left == 0)) && alEqual(net.acrTcpWriteOpt(fd, wire, left), alLen(wire)))
	}
}

// Emit one KeyUpdate under the old key; return the next write epoch only on success.
// !caps: !io
func tlsWriteUpdate(fd int64, d GrpcTlsDir, request bool, until int64) *GrpcTlsDir {
	if alTruthy(tlsRecordWrite(
		fd,
		d,
		22,
		alCat(bytesByte(24), gc.u32Be(func() any { if alTruthy(request) { return 257 }; return 256 }())),
		until,
	)) {
		return tlsDirRotate(d)
	} else {
		panic("non-exhaustive")
	}
}

// Read exact record bytes under one absolute deadline, even if bytes arrive a little at a time.
// local
// !caps: !io
func tlsReadExact(fd int64, n int64, until int64, acc []string) *string {
	if (n == 0) {
		return bytesConcat(reverse(acc))
	} else {
		left := tlsLeft(until)
		c := func() any { if (left == 0) { return nil }; return net.acrTcpReadOpt(fd, n, left) }()
		if ((c == nil) || (alLen(c) == 0)) {
			return nil
		} else {
			return tlsReadExact(fd, alWrap((n - alLen(c))), until, alCons(c, acc))
		}
	}
}

// Remove authenticated padding and reject invalid inner types or oversized content.
// local
func tlsInner(s string, i int64) *struct{ Head int64; Tail string } {
	if (i < 0) {
		return nil
	} else {
		typ := alAt(s, i)
		if (typ == 0) {
			return tlsInner(s, alWrap((i - 1)))
		} else if ((i <= 16384) && ((typ == 23) || ((i > 0) && ((typ == 21) || (typ == 22))))) {
			return alCons(typ, alSub(s, 0, i))
		} else {
			return nil
		}
	}
}

// Authenticate exactly one encrypted application-epoch record, keeping its type visible.
// !caps: !io
func tlsRecordRead(fd int64, d GrpcTlsDir, until int64) *struct{ Head int64; Tail string } {
	header := func() any { if alTruthy(tlsDirLive(d)) { return tlsReadExact(fd, 5, until, nil) }; return nil }()
	if ((header == nil) || (!(alAt(header, 0) == 23)) || (!(gc.rdU16(header, 1) == 771))) {
		return nil
	} else {
		n := gc.rdU16(header, 3)
		wire := func() any { if ((n >= 17) && (n <= 16640)) { return tlsReadExact(fd, n, until, nil) }; return nil }()
		key := grpctlsdirKey(d)
		nonce := tlsDirNonce(d)
		inner := func() any {
			if (wire == nil) {
				return nil
			} else if (alLen(key) == 16) {
				return tls.aes128GcmDecrypt(key, nonce, header, wire)
			} else {
				return tls.aeadDecrypt(key, nonce, header, wire)
			}
		}()
		if (inner == nil) {
			return nil
		} else {
			return tlsInner(inner, alWrap((alLen(inner) - 1)))
		}
	}
}

// Skip length-prefixed NewSessionTicket extensions, rejecting any truncated extension.
// local
func tlsTicketExtensions(msg string, off int64, end int64) bool {
	if (off == end) {
		return true
	} else if (alWrap((off + 4)) > end) {
		return nil
	} else {
		return tlsTicketExtensions(msg, alWrap((alWrap((off + 4)) + gc.rdU16(msg, alWrap((off + 2))))), end)
	}
}

// Tickets are deliberately not cached, but must still have well-formed vectors.
func tlsTicketOk(msg string) bool {
	end := alLen(msg)
	return alAnd(
		(end >= 17),
		func() any {
			return func() any {
				ticket := alWrap((13 + alAt(msg, 12)))
				return alAnd(
					(alWrap((ticket + 2)) <= end),
					func() any {
						return func() any {
							n := gc.rdU16(msg, ticket)
							ext := alWrap((alWrap((ticket + 2)) + n))
							return alAnd(
								(n > 0),
								func() any {
									return alAnd(
										(alWrap((ext + 2)) <= end),
										func() any {
											return alAnd(
												(alWrap((alWrap((ext + 2)) + gc.rdU16(msg, ext))) == end),
												func() any {
													return tlsTicketExtensions(msg, alWrap((ext + 2)), end)
												},
											)
										},
									)
								},
							)
						}()
					},
				)
			}()
		},
	)
}

// A bounded in-progress post-handshake message, with fragments held newest first.
type GrpcTlsPost struct {
	Parts []string
	Have int64
	Need int64
}

func makeGrpctlspost(parts []string, have int64, need int64) GrpcTlsPost {
	return GrpcTlsPost{Parts: parts, Have: have, Need: need}
}

// Monitor an actor-backed transport's reader so a blocked read wakes if it exits.
// !caps: !actors
func trWatch(tr h2.H2transport) bool {
	_ = tr
	if false {
		monitor(reader)
		return true
	}
	return nil
}

// Read up to max-bytes from tr waiting indefinitely; "" on EOF and nil on error.
// !caps: (!io !actors)
func trRead(tr h2.H2transport, maxBytes int64) *string {
	__xar_m := tr
	if false {
		return net.acrTcpReadOpt(fd, maxBytes, -1)
	}
	if false {
		var me AlPid[h2.H2transportreply] = self()
		send(reader, h2.h2trread(me, maxBytes, -1))
		__xar_msg := alRecv() // recv-match
		if false {
			if alEqual(from, reader) {
				return data
			}
		}
		if (alIsPair(__xar_msg) &&
			(alHead(__xar_msg) == alSym("down")) &&
			(alIsPair(alTail(__xar_msg)) &&
				(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
			p := alHead(alTail(__xar_msg))
			_ = p
			if alEqual(p, reader) {
				return nil
			}
		}
		panic("non-exhaustive")
	}
	panic("non-exhaustive")
}

// Write all bytes under one budget, treating a full writer mailbox as a transport failure.
// !caps: (!io !actors !try)
func trWriteAll(tr h2.H2transport, data string, tmo int64) bool {
	__xar_m := tr
	if false {
		w := net.acrTcpWriteOpt(fd, data, tmo)
		return ((!(w == nil)) && (w >= alLen(data)))
	}
	if false {
		var me AlPid[h2.H2transportreply] = self()
		return alAnd(
			grpcSend(writer, h2.h2trwrite(me, data, tmo)),
			func() any {
				return func() any {
					w := func() any {
						__xar_msg := alRecvTimeout(tmo) // recv-match
						if __xar_msg == nil {
							return nil
						} else {
							__xar_m_2 := alAt(__xar_msg, 1)
							if false {
								if alEqual(from, writer) {
									return wrote
								}
							}
							return nil
						}
					}()
					return ((!(w == nil)) && (w >= alLen(data)))
				}()
			},
		)
	}
	panic("non-exhaustive")
}

// Close the transport and report success only when its socket closure is confirmed.
// !caps: (!io !actors !try)
func trClose(tr h2.H2transport) bool {
	__xar_m := tr
	if false {
		return net.acrTcpClose(fd)
	}
	if false {
		var me AlPid[h2.H2transportreply] = self()
		ok := alAnd(
			grpcSend(writer, h2.h2trclose(me)),
			func() any {
				return func() any {
					__xar_msg := alRecvTimeout(5000) // recv-match
					if __xar_msg == nil {
						return nil
					} else {
						__xar_m_2 := alAt(__xar_msg, 1)
						if false {
							if alEqual(from, writer) {
								return res
							}
						}
						return nil
					}
				}()
			},
		)
		grpcSend(reader, h2.h2trclose(me))
		return ok
	}
	panic("non-exhaustive")
}

