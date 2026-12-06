// [Alien pure view (go) | 7 fns, 0 structs | 6 effectful]
package acr_http_client

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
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
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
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

// module acr_http_client

// export: httpclientresp, format-http-request-wire, read-http-response-loop, http-request-impl, tls-read-http-response-loop, https-fetch-pinned-impl

// import acr_net as net

// import acr_tls as tls

// import acr_http_parse

// Parsed HTTP/1.1 client response record returned by plain TCP and TLS 1.3 client readers.
type HttpClientResp = map[any]any /* record {:body string; :headers map[string]any; :reason string; :status int64; :version string} */

// Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
// Suppresses Content-Length when Transfer-Encoding is already supplied.
func formatHttpRequestWire[K any, U any](host string, port int64, method string, reqPath string, headers *map[K]U, body string, keepAlive bool) string {
	hdrs := func() any { if mapp(headers) { return headers }; return map[any]any{} }()
	reqBody := func() any { if stringp(body) { return body }; return "" }()
	reqLine := alCat(method, " ", reqPath, " HTTP/1.1\r\n")
	ft := formatHeadersTracked(hdrs, mapKeys(hdrs), []any{reqLine}, nil, nil, nil, nil, true, nil)
	h1 := alAt(ft, 0)
	hasCl := alAt(ft, 1)
	hasConn := alAt(ft, 2)
	hasTe := alAt(ft, 3)
	hasHost := alAt(ft, 4)
	hostHdr := func() any { if ((alLen(host) > 0) && (bytesFindByte(host, 0, 58) >= 0) && (!(alAt(host, 0) == 91))) { return alCat("[", host, "]") }; return host }()
	h2 := func() any { if alTruthy(hasHost) { return h1 }; return alCons(alCat("Host: ", hostHdr, ":", alStr(port), "\r\n"), h1) }()
	h3 := func() any { if alTruthy(hasConn) { return h2 }; return alCons(func() any { if alTruthy(keepAlive) { return "Connection: keep-alive\r\n" }; return "Connection: close\r\n" }(), h2) }()
	h4 := func() any {
		if (alTruthy(hasCl) ||
			alTruthy(hasTe) ||
			((alLen(reqBody) == 0) && (alEqual(method, "GET") || alEqual(method, "HEAD")))) {
			return h3
		} else {
			return alCons(alCat("Content-Length: ", alStr(alLen(reqBody)), "\r\n"), h3)
		}
	}()
	parts := func() any { if (alLen(reqBody) > 0) { return alCons(reqBody, alCons("\r\n", h4)) }; return alCons("\r\n", h4) }()
	return bytesConcat(reverse(parts))
}

// Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
// responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response.
// !caps: !io
func readHttpResponseLoop(fd int64, buf string, method string, timeoutMs int64, rem1xx int64) struct{ Head *HttpClientResp; Tail bool } {
	hr := readHeaderBlock(fd, buf, 65536, timeoutMs, 0)
	if (!(alEq(alAt(hr, 0), alSym("ok")))) {
		return struct{ Head *HttpClientResp; Tail bool }{Head: nil, Tail: nil}
	} else {
		hdrBlock := alAt(hr, 1)
		rest0 := alAt(hr, 2)
		hblen := alLen(hdrBlock)
		firstCrlf := stringFind(hdrBlock, "\r\n", 0)
		sline := func() any { if (firstCrlf >= 0) { return alSub(hdrBlock, 0, firstCrlf) }; return hdrBlock }()
		hdrStart := func() any { if (firstCrlf >= 0) { return alWrap((firstCrlf + 2)) }; return hblen }()
		sl := func() any { if alTruthy(httpHeadFramingOkP(hdrBlock)) { return parseStatusLine(sline) }; return []any{alSym("err"), "invalid header framing", 0, ""} }()
		if (!(alEq(alAt(sl, 0), alSym("ok")))) {
			return struct{ Head *HttpClientResp; Tail bool }{Head: nil, Tail: nil}
		} else {
			version := alAt(sl, 1)
			status := alAt(sl, 2)
			reason := alAt(sl, 3)
			headers0 := httpParseHeaders(hdrBlock, hdrStart, hblen)
			headers := func() any { if (headers0 == nil) { return map[any]any{} }; return headers0 }()
			hasTe := alHas(headers, "transfer-encoding")
			te0 := func() any { if alTruthy(hasTe) { return alGet(headers, "transfer-encoding") }; return "" }()
			te := func() any { if stringp(te0) { return te0 }; return "" }()
			hasCl := alHas(headers, "content-length")
			isInterim := ((status >= 100) && (status < 200) && (!(status == 101)))
			upgrade := ((status == 101) || (alEqual(method, "CONNECT") && (status >= 200) && (status < 300)))
			noBody := alOr(
				upgrade,
				func() any {
					return (alEqual(method, "HEAD") || (status == 204) || (status == 304))
				},
			)
			if (headers0 == nil) {
				return struct{ Head *HttpClientResp; Tail bool }{Head: nil, Tail: nil}
			} else if alTruthy(isInterim) {
				if (rem1xx <= 0) {
					return struct{ Head *HttpClientResp; Tail bool }{Head: nil, Tail: nil}
				} else {
					return readHttpResponseLoop(fd, rest0, method, timeoutMs, alWrap((rem1xx - 1)))
				}
			} else if alTruthy(noBody) {
				return struct{ Head *HttpClientResp; Tail bool }{Head: map[any]any{
					alSym(":status"): status,
					alSym(":reason"): reason,
					alSym(":version"): version,
					alSym(":headers"): headers,
					alSym(":body"): "",
				}, Tail: nil}
			} else if (alTruthy(hasTe) && alTruthy(hasCl)) {
				return struct{ Head *HttpClientResp; Tail bool }{Head: nil, Tail: nil}
			} else {
				cl0 := func() any { if alTruthy(hasCl) { return alGet(headers, "content-length") }; return "" }()
				cl := func() any { if (alTruthy(hasCl) && stringp(cl0)) { return httpParseNonnegInt(cl0) }; return -1 }()
				br := func() any {
					if alTruthy(hasTe) {
						if alEqual(httpAsciiLower(httpTrimOws(te)), "chunked") {
							return httpReadChunked(fd, rest0, 16777216, timeoutMs)
						} else {
							return []any{alSym("err"), "unsupported transfer encoding", ""}
						}
					} else if alTruthy(hasCl) {
						if ((cl >= 0) && (cl <= 16777216)) {
							return httpReadExactBody(fd, rest0, cl, timeoutMs)
						} else {
							return []any{alSym("err"), "invalid content length", ""}
						}
					} else if (alLen(rest0) > 0) {
						return readUntilEofLoop(fd, 16777216, timeoutMs, alLen(rest0), []any{rest0})
					} else {
						return readUntilEofLoop(fd, 16777216, timeoutMs, 0, nil)
					}
				}()
				if (!(alEq(alAt(br, 0), alSym("ok")))) {
					return struct{ Head *HttpClientResp; Tail bool }{Head: nil, Tail: nil}
				} else {
					return struct{ Head *HttpClientResp; Tail bool }{Head: map[any]any{
						alSym(":status"): status,
						alSym(":reason"): reason,
						alSym(":version"): version,
						alSym(":headers"): headers,
						alSym(":body"): alAt(br, 1),
					}, Tail: alAnd(
						alOr(hasTe, func() any { return hasCl }),
						func() any {
							return alAnd(
								(alLen(alAt(br, 2)) == 0),
								func() any {
									return alAnd(
										(!(alTruthy(hasTe) && alEqual(version, "HTTP/1.0"))),
										func() any {
											return httpShouldKeepAliveP(version, headers)
										},
									)
								},
							)
						},
					)}
				}
			}
		}
	}
}

// Reads and parses an HTTP/1.1 response from connected socket fd, returning response record or nil.
// local
// !caps: !io
func readHttpResponse(fd int64, method string, timeoutMs int64) *HttpClientResp {
	return alHead(readHttpResponseLoop(fd, "", method, timeoutMs, 16))
}

// Validates the request target and performs the request for acr-http-request, returning the response or nil.
// !caps: !io
func httpRequestImpl[K any, U any](host string, port int64, method string, path string, headers *map[K]U, body string, timeoutMs int64) *HttpClientResp {
	reqPath := func() any { if (stringp(path) && (alLen(path) > 0)) { return path }; return "/" }()
	if (!(stringp(method) &&
		alTruthy(httpTokenRangeP(method, 0, alLen(method))) &&
		alTruthy(wireAtomP(reqPath)) &&
		alTruthy(wireAtomP(host)))) {
		return nil
	} else {
		return acrHttpSendRequest(host, port, method, reqPath, headers, body, timeoutMs)
	}
}

// Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
// local
// !caps: !io
func acrHttpSendRequest[K any, U any](host string, port int64, method string, reqPath string, headers *map[K]U, body string, timeoutMs int64) *HttpClientResp {
	fd := net.acrTcpConnectOpt(host, port, timeoutMs)
	if (fd == nil) {
		return nil
	} else {
		wire := formatHttpRequestWire(host, port, method, reqPath, headers, body, nil)
		nw := net.acrTcpWriteOpt(fd, wire, timeoutMs)
		if ((nw == nil) || (!(nw == alLen(wire)))) {
			net.acrTcpClose(fd)
			return nil
		} else {
			resp := readHttpResponse(fd, method, timeoutMs)
			net.acrTcpClose(fd)
			return resp
		}
	}
}

// Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
// (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp next-buf conn1)
// or #('err nil "" conn1).
// !caps: !io
func tlsReadHttpResponseLoop(conn tls.Tlsconnection, buf string, method string, timeoutMs int64, rem1xx int64) []any {
	_ = tlsReadHeaderBlock(conn, buf, 65536, timeoutMs, 0)
	if false {
		return []any{alSym("err"), nil, "", c1}
	}
	if false {
		hblen := alLen(hdrBlock)
		firstCrlf := stringFind(hdrBlock, "\r\n", 0)
		sline := func() any { if (firstCrlf >= 0) { return alSub(hdrBlock, 0, firstCrlf) }; return hdrBlock }()
		hdrStart := func() any { if (firstCrlf >= 0) { return alWrap((firstCrlf + 2)) }; return hblen }()
		sl := func() any { if alTruthy(httpHeadFramingOkP(hdrBlock)) { return parseStatusLine(sline) }; return []any{alSym("err"), "invalid header framing", 0, ""} }()
		if (!(alEq(alAt(sl, 0), alSym("ok")))) {
			return []any{alSym("err"), nil, "", c1}
		} else {
			version := alAt(sl, 1)
			status := alAt(sl, 2)
			reason := alAt(sl, 3)
			headers0 := httpParseHeaders(hdrBlock, hdrStart, hblen)
			headers := func() any { if (headers0 == nil) { return map[any]any{} }; return headers0 }()
			hasTe := alHas(headers, "transfer-encoding")
			te0 := func() any { if alTruthy(hasTe) { return alGet(headers, "transfer-encoding") }; return "" }()
			te := func() any { if stringp(te0) { return te0 }; return "" }()
			hasCl := alHas(headers, "content-length")
			isInterim := ((status >= 100) && (status < 200) && (!(status == 101)))
			upgrade := ((status == 101) || (alEqual(method, "CONNECT") && (status >= 200) && (status < 300)))
			noBody := alOr(
				upgrade,
				func() any {
					return (alEqual(method, "HEAD") || (status == 204) || (status == 304))
				},
			)
			if (headers0 == nil) {
				return []any{alSym("err"), nil, "", c1}
			} else if alTruthy(isInterim) {
				if (rem1xx <= 0) {
					return []any{alSym("err"), nil, "", c1}
				} else {
					return tlsReadHttpResponseLoop(c1, rest0, method, timeoutMs, alWrap((rem1xx - 1)))
				}
			} else if alTruthy(noBody) {
				return []any{
					alSym("ok"),
					map[any]any{
						alSym(":status"): status,
						alSym(":reason"): reason,
						alSym(":version"): version,
						alSym(":headers"): headers,
						alSym(":body"): "",
					},
					rest0,
					c1,
				}
			} else if (alTruthy(hasTe) && alTruthy(hasCl)) {
				return []any{alSym("err"), nil, "", c1}
			} else if alTruthy(hasTe) {
				if (!(alEqual(httpAsciiLower(httpTrimOws(te)), "chunked"))) {
					return []any{alSym("err"), nil, "", c1}
				} else {
					_ = tlsReadChunkedLoop(c1, rest0, 16777216, timeoutMs, 0, nil)
					if false {
						return []any{alSym("err"), nil, "", c2}
					}
					if false {
						return []any{alSym("err"), nil, "", c2}
					}
					if false {
						return []any{
							alSym("ok"),
							map[any]any{
								alSym(":status"): status,
								alSym(":reason"): reason,
								alSym(":version"): version,
								alSym(":headers"): headers,
								alSym(":body"): body,
							},
							rest1,
							c2,
						}
					}
					panic("non-exhaustive")
				}
			} else if alTruthy(hasCl) {
				cl0 := alGet(headers, "content-length")
				cl := func() any { if stringp(cl0) { return httpParseNonnegInt(cl0) }; return -1 }()
				if ((cl < 0) || (cl > 16777216)) {
					return []any{alSym("err"), nil, "", c1}
				} else {
					_ = tlsReadExactBody(c1, rest0, cl, timeoutMs)
					if false {
						return []any{alSym("err"), nil, "", c2}
					}
					if false {
						return []any{alSym("err"), nil, "", c2}
					}
					if false {
						return []any{
							alSym("ok"),
							map[any]any{
								alSym(":status"): status,
								alSym(":reason"): reason,
								alSym(":version"): version,
								alSym(":headers"): headers,
								alSym(":body"): body,
							},
							rest1,
							c2,
						}
					}
					panic("non-exhaustive")
				}
			} else {
				br := func() any { if (alLen(rest0) > 0) { return tlsReadUntilEofLoop(c1, 16777216, timeoutMs, alLen(rest0), []any{rest0}) }; return tlsReadUntilEofLoop(c1, 16777216, timeoutMs, 0, nil) }()
				_ = br
				if false {
					return []any{alSym("err"), nil, "", c2}
				}
				if false {
					return []any{alSym("err"), nil, "", c2}
				}
				if false {
					return []any{
						alSym("ok"),
						map[any]any{
							alSym(":status"): status,
							alSym(":reason"): reason,
							alSym(":version"): version,
							alSym(":headers"): headers,
							alSym(":body"): body,
						},
						rest1,
						c2,
					}
				}
				panic("non-exhaustive")
			}
		}
	}
	panic("non-exhaustive")
}

// Internal implementation of acr-https-fetch-pinned returning (? HttpClientResp).
// !caps: (!io !fs-ro)
func httpsFetchPinnedImpl[K any, U any](host string, port int64, method string, path string, headers *map[K]U, body string, expectedPub string, timeoutMs int64) *HttpClientResp {
	reqPath := func() any { if (stringp(path) && (alLen(path) > 0)) { return path }; return "/" }()
	if (!(stringp(method) &&
		alTruthy(httpTokenRangeP(method, 0, alLen(method))) &&
		alTruthy(wireAtomP(reqPath)) &&
		alTruthy(wireAtomP(host)) &&
		(alLen(expectedPub) == 32))) {
		return nil
	} else {
		conn := tls.acrTlsConnectPinned(host, port, expectedPub, timeoutMs)
		if (conn == nil) {
			return nil
		} else {
			wire := formatHttpRequestWire(host, port, method, reqPath, headers, body, nil)
			c2 := tls.acrTlsWrite(conn, wire)
			if (c2 == nil) {
				return nil
			} else {
				rr := tlsReadHttpResponseLoop(c2, "", method, timeoutMs, 16)
				tls.acrTlsClose(alAt(rr, 3))
				if alEq(alAt(rr, 0), alSym("ok")) {
					return alNarrow[*HttpClientResp](alAt(rr, 1))
				} else {
					panic("non-exhaustive")
				}
			}
		}
	}
}

