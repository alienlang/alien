// [Alien pure view (go) | 7 fns, 0 structs | 5 effectful]
package acr_http_tls_buf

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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }

// module acr_http_tls_buf

// export: tls-read-chunk, tls-tail, tls-gather-delim

// import acr_tls as tls

// Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely).
// local
// !caps: !io
func tlsChunkDeadline(timeoutMs int64) int64 {
	if (timeoutMs < 0) {
		return -1
	} else {
		return alWrap((sysTimeNs() + alWrap((func() any { if (timeoutMs > 86400000) { return 86400000 }; return timeoutMs }() * 1000000))))
	}
}

// Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired.
// local
// !caps: !io
func tlsChunkMsLeft(deadlineNs int64) int64 {
	if (deadlineNs < 0) {
		return -1
	} else {
		left := alWrap((deadlineNs - sysTimeNs()))
		if (left <= 0) {
			return 0
		} else {
			return alWrap((alWrap(alDiv(left, 1000000)) + 1))
		}
	}
}

// Reads decrypted TLS application data, skipping up to rem-empty zero-length application-data records
// inside one deadline. RFC 8446 5.1 permits an empty fragment: it carries no data and is NOT end of
// stream, so it must keep the reader going rather than close the request like an authenticated
// close_notify would.
// local
// !caps: !io
func tlsReadChunkLoop(conn tls.Tlsconnection, deadlineNs int64, remEmpty int64) P {
	result := func() P {
		rd := tls.acrTlsRead(conn, tlsChunkMsLeft(deadlineNs))
		if (rd == nil) {
			return nil
		} else if alEq(alTail(rd), alSym("eof")) {
			return alCons(alHead(rd), "")
		} else if (!stringp(alTail(rd))) {
			return nil
		} else if (alLen(alTail(rd)) == 0) {
			if (remEmpty <= 0) {
				_ = tls.acrTlsClose(alHead(rd))
				return nil
			} else {
				return tlsReadChunkLoop(alHead(rd), deadlineNs, alWrap((remEmpty - 1)))
			}
		} else {
			return alCons(alHead(rd), alTail(rd))
		}
	}()
	alAssert(alTruthy(pair(tls.tlsconnection, str)), "ensures")
	return result
}

// Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where ""
// means authenticated close_notify EOF (never an empty record).
// !caps: !io
func tlsReadChunk(conn tls.Tlsconnection, timeoutMs int64) P {
	result := tlsReadChunkLoop(conn, tlsChunkDeadline(timeoutMs), 16)
	alAssert(alTruthy(pair(tls.tlsconnection, str)), "ensures")
	return result
}

// The last n bytes of s (all of s when shorter): the only bytes where a delimiter split across records can start.
func tlsTail(s string, n int64) string {
	m := alLen(s)
	if (m <= n) {
		return s
	} else {
		return alSub(s, alWrap((m - n)), m)
	}
}

// Pushes s on a stack of pieces (newest on top, each at least twice as long as the one above), merging while the
// top is shorter than twice the merged piece: at most log2(n) + 1 pieces and O(n log n) copying for any record sizes.
// local
func tlsPiecePush(pieces []string, s string) []string {
	if ((!(pieces == nil)) && (alLen(alHead(pieces)) < alWrap((2 * alLen(s))))) {
		return tlsPiecePush(alTail(pieces), alCat(alHead(pieces), s))
	} else {
		return alCons(s, pieces)
	}
}

// Gathers decrypted records after the total bytes held in pieces until delim appears, searching only each new record
// and the tail before it, so a peer sending 1-byte records costs neither quadratic copying nor a heap object per
// byte. Returns #(tag conn joined idx): 'ok with the delimiter offset, 'cap once cap bytes hold no delimiter,
// 'timeout or 'eof (idx is then the byte count held, 0 for a clean EOF).
// !caps: !io
func tlsGatherDelim(conn tls.Tlsconnection, pieces []string, total int64, tail string, delim string, cap_2 int64, timeoutMs int64) []any {
	rd := tlsReadChunk(conn, timeoutMs)
	if (rd == nil) {
		return []any{alSym("timeout"), conn, "", total}
	} else if (alLen(alTail(rd)) == 0) {
		return []any{alSym("eof"), alHead(rd), "", total}
	} else {
		data := alTail(rd)
		probe := func() any { if (alLen(tail) == 0) { return data }; return alCat(tail, data) }()
		k := stringFind(probe, delim, 0)
		n := alWrap((total + alLen(data)))
		if (k >= 0) {
			return []any{
				alSym("ok"),
				alHead(rd),
				func() any { if (pieces == nil) { return data }; return bytesConcat(reverse(alCons(data, pieces))) }(),
				alWrap((alWrap((total - alLen(tail))) + k)),
			}
		} else if (n >= cap_2) {
			return []any{alSym("cap"), alHead(rd), "", n}
		} else {
			return tlsGatherDelim(
				alHead(rd),
				tlsPiecePush(pieces, data),
				n,
				tlsTail(probe, alWrap((alLen(delim) - 1))),
				delim,
				cap_2,
				timeoutMs,
			)
		}
	}
}

