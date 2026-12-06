# [Alien pure view (python) | 7 fns, 0 structs | 6 effectful]
from __future__ import annotations
from typing import Annotated, Any
def cons(a, b): return (a, b)
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_http_client

# export: httpclientresp, format-http-request-wire, read-http-response-loop, http-request-impl, tls-read-http-response-loop, https-fetch-pinned-impl

import acr_net as net

import acr_tls as tls

import acr_http_parse

# Parsed HTTP/1.1 client response record returned by plain TCP and TLS 1.3 client readers.
type AcrHttpClient__HttpClientResp = Annotated[dict[_AlSym, Any], "record :body str, :headers (map str (or str (list str))), :reason str, :status i64, :version str"]

# Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
# Suppresses Content-Length when Transfer-Encoding is already supplied.
def acr_http_client__format_http_request_wire[K, U](host: str, port: int, method: str, req_path: str, headers: dict[K, U] | None, body: str, keep_alive: bool) -> str:
    hdrs = (headers if mapp(headers) else {})
    req_body = (body if stringp(body) else "")
    req_line = (method + " " + req_path + " HTTP/1.1\r\n")
    ft = format_headers_tracked(hdrs, map_keys(hdrs), [req_line], None, None, None, None, True, None)
    h1 = al_at(ft, 0)
    has_cl = al_at(ft, 1)
    has_conn = al_at(ft, 2)
    has_te = al_at(ft, 3)
    has_host = al_at(ft, 4)
    host_hdr = (
        ("[" + host + "]")
        if ((al_len(host) > 0) and
            (bytes_find_byte(host, 0, 58) >= 0) and
            (not al_num_eq(al_at(host, 0), 91)))
        else host
    )
    h2 = (h1 if al_truthy(has_host) else cons(("Host: " + host_hdr + ":" + str(port) + "\r\n"), h1))
    h3 = (
        h2
        if al_truthy(has_conn)
        else cons(("Connection: keep-alive\r\n" if al_truthy(keep_alive) else "Connection: close\r\n"), h2)
    )
    h4 = (
        h3
        if (al_truthy(has_cl) or
            al_truthy(has_te) or
            (al_num_eq(al_len(req_body), 0) and (al_equal(method, "GET") or al_equal(method, "HEAD"))))
        else cons(("Content-Length: " + str(al_len(req_body)) + "\r\n"), h3)
    )
    parts = (cons(req_body, cons("\r\n", h4)) if (al_len(req_body) > 0) else cons("\r\n", h4))
    return bytes_concat(reverse(parts))

# Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
# responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response.
# !caps: !io
def acr_http_client__read_http_response_loop(fd: int, buf: str, method: str, timeout_ms: int, rem_1xx: int) -> tuple[AcrHttpClient__HttpClientResp | None, bool]:
    hr = read_header_block(fd, buf, 65536, timeout_ms, 0)
    if (not al_eq(al_at(hr, 0), sym("ok"))):
        return cons(None, None)
    else:
        hdr_block = al_at(hr, 1)
        rest0 = al_at(hr, 2)
        hblen = al_len(hdr_block)
        first_crlf = string_find(hdr_block, "\r\n", 0)
        sline = (al_sub(hdr_block, 0, first_crlf) if (first_crlf >= 0) else hdr_block)
        hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else hblen)
        sl = (
            parse_status_line(sline)
            if al_truthy(http_head_framing_ok_p(hdr_block))
            else [sym("err"), "invalid header framing", 0, ""]
        )
        if (not al_eq(al_at(sl, 0), sym("ok"))):
            return cons(None, None)
        else:
            version = al_at(sl, 1)
            status = al_at(sl, 2)
            reason = al_at(sl, 3)
            headers0 = http_parse_headers(hdr_block, hdr_start, hblen)
            headers = ({} if (headers0 is None) else headers0)
            has_te = al_bool(("transfer-encoding" in headers))
            te0 = (headers.get("transfer-encoding") if al_truthy(has_te) else "")
            te = (te0 if stringp(te0) else "")
            has_cl = al_bool(("content-length" in headers))
            is_interim = (
                al_bool((status >= 100)) and
                (al_bool((status < 200)) and al_bool((not al_num_eq(status, 101))))
            )
            upgrade = (
                al_bool(al_num_eq(status, 101)) or
                (al_equal(method, "CONNECT") and (al_bool((status >= 200)) and al_bool((status < 300))))
            )
            no_body = (
                upgrade
                if al_truthy(upgrade)
                else (
                    al_equal(method, "HEAD") or
                    (al_bool(al_num_eq(status, 204)) or al_bool(al_num_eq(status, 304)))
                )
            )
            if (headers0 is None):
                return cons(None, None)
            elif al_truthy(is_interim):
                if (rem_1xx <= 0):
                    return cons(None, None)
                else:
                    return acr_http_client__read_http_response_loop(fd, rest0, method, timeout_ms, al_wrap((rem_1xx - 1)))
            elif al_truthy(no_body):
                return cons(
                    {
                        sym(":status"): status,
                        sym(":reason"): reason,
                        sym(":version"): version,
                        sym(":headers"): headers,
                        sym(":body"): ""
                    },
                    None
                )
            elif (al_truthy(has_te) and al_truthy(has_cl)):
                return cons(None, None)
            else:
                cl0 = (headers.get("content-length") if al_truthy(has_cl) else "")
                cl = (http_parse_nonneg_int(cl0) if (al_truthy(has_cl) and stringp(cl0)) else -1)
                br = ((
                    http_read_chunked(fd, rest0, 16777216, timeout_ms)
                    if al_equal(http_ascii_lower(http_trim_ows(te)), "chunked")
                    else [sym("err"), "unsupported transfer encoding", ""]
                ) if al_truthy(has_te) else ((
                    http_read_exact_body(fd, rest0, cl, timeout_ms)
                    if ((cl >= 0) and (cl <= 16777216))
                    else [sym("err"), "invalid content length", ""]
                ) if al_truthy(has_cl) else (read_until_eof_loop(fd, 16777216, timeout_ms, al_len(rest0), [rest0]) if (al_len(rest0) > 0) else read_until_eof_loop(fd, 16777216, timeout_ms, 0, None))))
                if (not al_eq(al_at(br, 0), sym("ok"))):
                    return cons(None, None)
                else:
                    return cons(
                        {
                            sym(":status"): status,
                            sym(":reason"): reason,
                            sym(":version"): version,
                            sym(":headers"): headers,
                            sym(":body"): al_at(br, 1)
                        },
                        (
                            (
                                (
                                    http_should_keep_alive_p(version, headers)
                                    if (not (al_truthy(has_te) and al_equal(version, "HTTP/1.0")))
                                    else None
                                )
                                if al_num_eq(al_len(al_at(br, 2)), 0)
                                else None
                            )
                            if al_truthy((has_te if al_truthy(has_te) else has_cl))
                            else None
                        )
                    )

# Reads and parses an HTTP/1.1 response from connected socket fd, returning response record or nil.
# local
# !caps: !io
def acr_http_client__read_http_response(fd: int, method: str, timeout_ms: int) -> AcrHttpClient__HttpClientResp | None:
    return head(acr_http_client__read_http_response_loop(fd, "", method, timeout_ms, 16))

# Validates the request target and performs the request for acr-http-request, returning the response or nil.
# !caps: !io
def acr_http_client__http_request_impl[K, U](host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> AcrHttpClient__HttpClientResp | None:
    req_path = (path if (stringp(path) and (al_len(path) > 0)) else "/")
    if (not (stringp(method) and
        al_truthy(http_token_range_p(method, 0, al_len(method))) and
        al_truthy(wire_atom_p(req_path)) and
        al_truthy(wire_atom_p(host)))):
        return None
    else:
        return acr_http_client__acr_http_send_request(host, port, method, req_path, headers, body, timeout_ms)

# Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
# local
# !caps: !io
def acr_http_client__acr_http_send_request[K, U](host: str, port: int, method: str, req_path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> AcrHttpClient__HttpClientResp | None:
    fd = net.acr_tcp_connect_opt(host, port, timeout_ms)
    if (fd is None):
        return None
    else:
        wire = acr_http_client__format_http_request_wire(host, port, method, req_path, headers, body, None)
        nw = net.acr_tcp_write_opt(fd, wire, timeout_ms)
        if ((nw is None) or (not al_num_eq(nw, al_len(wire)))):
            net.acr_tcp_close(fd)
            return None
        else:
            resp = acr_http_client__read_http_response(fd, method, timeout_ms)
            net.acr_tcp_close(fd)
            return resp

# Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
# (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp next-buf conn1)
# or #('err nil "" conn1).
# !caps: !io
def acr_http_client__tls_read_http_response_loop(conn: tls.Tlsconnection, buf: str, method: str, timeout_ms: int, rem_1xx: int) -> tuple[str, AcrHttpClient__HttpClientResp | None, str, tls.Tlsconnection]:
    __xar_m = tls_read_header_block(conn, buf, 65536, timeout_ms, 0)
    if False:
        return [sym("err"), None, "", c1]
    elif False:
        hblen = al_len(hdr_block)
        first_crlf = string_find(hdr_block, "\r\n", 0)
        sline = (al_sub(hdr_block, 0, first_crlf) if (first_crlf >= 0) else hdr_block)
        hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else hblen)
        sl = (
            parse_status_line(sline)
            if al_truthy(http_head_framing_ok_p(hdr_block))
            else [sym("err"), "invalid header framing", 0, ""]
        )
        if (not al_eq(al_at(sl, 0), sym("ok"))):
            return [sym("err"), None, "", c1]
        else:
            version = al_at(sl, 1)
            status = al_at(sl, 2)
            reason = al_at(sl, 3)
            headers0 = http_parse_headers(hdr_block, hdr_start, hblen)
            headers = ({} if (headers0 is None) else headers0)
            has_te = al_bool(("transfer-encoding" in headers))
            te0 = (headers.get("transfer-encoding") if al_truthy(has_te) else "")
            te = (te0 if stringp(te0) else "")
            has_cl = al_bool(("content-length" in headers))
            is_interim = (
                al_bool((status >= 100)) and
                (al_bool((status < 200)) and al_bool((not al_num_eq(status, 101))))
            )
            upgrade = (
                al_bool(al_num_eq(status, 101)) or
                (al_equal(method, "CONNECT") and (al_bool((status >= 200)) and al_bool((status < 300))))
            )
            no_body = (
                upgrade
                if al_truthy(upgrade)
                else (
                    al_equal(method, "HEAD") or
                    (al_bool(al_num_eq(status, 204)) or al_bool(al_num_eq(status, 304)))
                )
            )
            if (headers0 is None):
                return [sym("err"), None, "", c1]
            elif al_truthy(is_interim):
                if (rem_1xx <= 0):
                    return [sym("err"), None, "", c1]
                else:
                    return acr_http_client__tls_read_http_response_loop(c1, rest0, method, timeout_ms, al_wrap((rem_1xx - 1)))
            elif al_truthy(no_body):
                return [
                    sym("ok"),
                    {
                        sym(":status"): status,
                        sym(":reason"): reason,
                        sym(":version"): version,
                        sym(":headers"): headers,
                        sym(":body"): ""
                    },
                    rest0,
                    c1
                ]
            elif (al_truthy(has_te) and al_truthy(has_cl)):
                return [sym("err"), None, "", c1]
            elif al_truthy(has_te):
                if (not al_equal(http_ascii_lower(http_trim_ows(te)), "chunked")):
                    return [sym("err"), None, "", c1]
                else:
                    __xar_m_2 = tls_read_chunked_loop(c1, rest0, 16777216, timeout_ms, 0, None)
                    if False:
                        return [sym("err"), None, "", c2]
                    elif False:
                        return [sym("err"), None, "", c2]
                    elif False:
                        return [
                            sym("ok"),
                            {
                                sym(":status"): status,
                                sym(":reason"): reason,
                                sym(":version"): version,
                                sym(":headers"): headers,
                                sym(":body"): body
                            },
                            rest1,
                            c2
                        ]
                    else:
                        return None
            elif al_truthy(has_cl):
                cl0 = headers.get("content-length")
                cl = (http_parse_nonneg_int(cl0) if stringp(cl0) else -1)
                if ((cl < 0) or (cl > 16777216)):
                    return [sym("err"), None, "", c1]
                else:
                    __xar_m_2 = tls_read_exact_body(c1, rest0, cl, timeout_ms)
                    if False:
                        return [sym("err"), None, "", c2]
                    elif False:
                        return [sym("err"), None, "", c2]
                    elif False:
                        return [
                            sym("ok"),
                            {
                                sym(":status"): status,
                                sym(":reason"): reason,
                                sym(":version"): version,
                                sym(":headers"): headers,
                                sym(":body"): body
                            },
                            rest1,
                            c2
                        ]
                    else:
                        return None
            else:
                br = (
                    tls_read_until_eof_loop(c1, 16777216, timeout_ms, al_len(rest0), [rest0])
                    if (al_len(rest0) > 0)
                    else tls_read_until_eof_loop(c1, 16777216, timeout_ms, 0, None)
                )
                __xar_m_2 = br
                if False:
                    return [sym("err"), None, "", c2]
                elif False:
                    return [sym("err"), None, "", c2]
                elif False:
                    return [
                        sym("ok"),
                        {
                            sym(":status"): status,
                            sym(":reason"): reason,
                            sym(":version"): version,
                            sym(":headers"): headers,
                            sym(":body"): body
                        },
                        rest1,
                        c2
                    ]
                else:
                    return None
    else:
        return None

# Internal implementation of acr-https-fetch-pinned returning (? HttpClientResp).
# !caps: (!io !fs-ro)
def acr_http_client__https_fetch_pinned_impl[K, U](host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, expected_pub: str, timeout_ms: int) -> AcrHttpClient__HttpClientResp | None:
    req_path = (path if (stringp(path) and (al_len(path) > 0)) else "/")
    if (not (stringp(method) and
        al_truthy(http_token_range_p(method, 0, al_len(method))) and
        al_truthy(wire_atom_p(req_path)) and
        al_truthy(wire_atom_p(host)) and
        al_num_eq(al_len(expected_pub), 32))):
        return None
    else:
        conn = tls.acr_tls_connect_pinned(host, port, expected_pub, timeout_ms)
        if (conn is None):
            return None
        else:
            wire = acr_http_client__format_http_request_wire(host, port, method, req_path, headers, body, None)
            c2 = tls.acr_tls_write(conn, wire)
            if (c2 is None):
                return None
            else:
                rr = acr_http_client__tls_read_http_response_loop(c2, "", method, timeout_ms, 16)
                tls.acr_tls_close(al_at(rr, 3))
                if al_eq(al_at(rr, 0), sym("ok")):
                    return al_at(rr, 1)
                else:
                    return None

