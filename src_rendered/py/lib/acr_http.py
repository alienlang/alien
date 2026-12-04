# [Alien pure view (python) | 59 fns, 0 structs | 26 effectful]
# effects: spawn=2
from __future__ import annotations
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_http

# export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-router, acr-http-request, acr-http-get, acr-http-post

import acr_net as net

import acr_supervisor as sup

# Returns t if ASCII byte b is HTTP optional whitespace (SP, HTAB, CR, LF).
# local
def acr_http__ows_byte_p(b: int) -> bool:
    return (
        al_bool(al_num_eq(b, 32)) or
        (al_bool(al_num_eq(b, 9)) or (al_bool(al_num_eq(b, 13)) or al_bool(al_num_eq(b, 10))))
    )

# Scans forward from i to find the first uppercase ASCII letter 'A'..'Z', or returns n.
# local
def acr_http__find_upper_loop(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    elif al_truthy((lambda b: (al_bool((b >= 65)) and al_bool((b <= 90))))(al_at(s, i))):
        return i
    else:
        return acr_http__find_upper_loop(s, al_wrap((i + 1)), n)

# Builds lowercased byte chunks for s[i..n), copying unchanged runs as slices.
# local
def acr_http__lower_chunks_loop(s: str, i: int, n: int, acc: list[Any]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        u = acr_http__find_upper_loop(s, i, n)
        if (u >= n):
            return bytes_concat(reverse((cons(al_sub(s, i, n), acc) if (n > i) else acc)))
        else:
            acc1 = (cons(al_sub(s, i, u), acc) if (u > i) else acc)
            lb = bytes_byte(al_wrap((al_at(s, u) + 32)))
            return acr_http__lower_chunks_loop(s, al_wrap((u + 1)), n, cons(lb, acc1))

# Converts ASCII uppercase letters in s to lowercase, returning s zero-copy if already lowercase.
# local
def acr_http__ascii_lower(s: str) -> str:
    n = al_len(s)
    u = acr_http__find_upper_loop(s, 0, n)
    if (u >= n):
        return s
    else:
        return acr_http__lower_chunks_loop(s, 0, n, None)

# Advances index i past leading HTTP optional whitespace.
# local
def acr_http__trim_left_idx(s: str, i: int, n: int) -> int:
    if ((i >= n) or (not al_truthy(acr_http__ows_byte_p(al_at(s, i))))):
        return i
    else:
        return acr_http__trim_left_idx(s, al_wrap((i + 1)), n)

# Retreats index hi past trailing HTTP optional whitespace.
# local
def acr_http__trim_right_idx(s: str, lo: int, hi: int) -> int:
    if ((hi <= lo) or (not al_truthy(acr_http__ows_byte_p(al_at(s, al_wrap((hi - 1))))))):
        return hi
    else:
        return acr_http__trim_right_idx(s, lo, al_wrap((hi - 1)))

# Trims leading and trailing HTTP optional whitespace from s.
# local
def acr_http__trim_ows(s: str) -> str:
    n = al_len(s)
    lo = acr_http__trim_left_idx(s, 0, n)
    hi = acr_http__trim_right_idx(s, lo, n)
    if (al_num_eq(lo, 0) and al_num_eq(hi, n)):
        return s
    else:
        return al_sub(s, lo, hi)

# Parses non-empty ASCII decimal digits into a non-negative i64, or returns -1 on error.
# local
def acr_http__parse_uint_loop(s: str, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        b = al_at(s, i)
        if ((b < 48) or (b > 57)):
            return -1
        else:
            d = al_wrap((b - 48))
            if (acc > 115292150460684697):
                return -1
            else:
                return acr_http__parse_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + d)))

# Parses a trimmed non-negative decimal integer string, returning -1 on invalid input.
# local
def acr_http__parse_nonneg_int(raw: str) -> int:
    s = acr_http__trim_ows(raw)
    n = al_len(s)
    if al_num_eq(n, 0):
        return -1
    else:
        return acr_http__parse_uint_loop(s, 0, n, 0)

# Converts an ASCII hex digit byte to 0..15, or returns -1 if not a hex digit.
# local
def acr_http__hex_digit_val(b: int) -> int:
    if ((b >= 48) and (b <= 57)):
        return al_wrap((b - 48))
    elif ((b >= 97) and (b <= 102)):
        return al_wrap((b - 87))
    elif ((b >= 65) and (b <= 70)):
        return al_wrap((b - 55))
    else:
        return -1

# Parses leading ASCII hex digits until end-of-string, ';', or whitespace, returning -1 on invalid input.
# local
def acr_http__parse_hex_loop(s: str, i: int, n: int, acc: int, digits: int) -> int:
    if (i >= n):
        if (digits > 0):
            return acc
        else:
            return -1
    else:
        b = al_at(s, i)
        v = acr_http__hex_digit_val(b)
        if (v >= 0):
            if (acc > 72057594037927935):
                return -1
            else:
                return acr_http__parse_hex_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 16)) + v)), al_wrap((digits + 1)))
        elif ((digits > 0) and (al_num_eq(b, 59) or al_truthy(acr_http__ows_byte_p(b)))):
            return acc
        else:
            return -1

# Parses an HTTP/1.1 chunk-size hex prefix (allowing optional ';ext' suffix), returning -1 on error.
# local
def acr_http__parse_hex_int(raw: str) -> int:
    s = acr_http__trim_ows(raw)
    n = al_len(s)
    if al_num_eq(n, 0):
        return -1
    else:
        return acr_http__parse_hex_loop(s, 0, n, 0, 0)

# Encodes a single 0..15 nibble into its lowercase ASCII hex byte string.
# local
def acr_http__nibble_to_hex(d: int) -> str:
    return bytes_byte((al_wrap((48 + d)) if (d < 10) else al_wrap((87 + d))))

# Builds reversed lowercase hex digit chunks for positive integer n.
# local
def acr_http__int_to_hex_loop(n: int, acc: list[Any]) -> str:
    if al_num_eq(n, 0):
        return bytes_concat(acc)
    else:
        return acr_http__int_to_hex_loop(al_div(n, 16), cons(acr_http__nibble_to_hex((n % 16)), acc))

# Formats a non-negative integer as a lowercase hexadecimal string.
# local
def acr_http__int_to_hex(n: int) -> str:
    if (n <= 0):
        return "0"
    else:
        return acr_http__int_to_hex_loop(n, None)

# Returns t if lowercase needle appears inside haystack (case-insensitive).
# local
def acr_http__str_contains_ci(haystack: str, needle_lower: str) -> bool:
    return al_bool((string_find(acr_http__ascii_lower(haystack), needle_lower, 0) >= 0))

# Returns t if string s begins with prefix.
# local
def acr_http__starts_with_p(s: str, prefix: str) -> bool:
    ns = al_len(s)
    np = al_len(prefix)
    return (string_eq_at(s, 0, prefix) if (np <= ns) else None)

# Returns the standard HTTP/1.1 reason phrase for status code.
# local
def acr_http__status_reason(code: int) -> str:
    __xar_case_k = code
    if al_equal(__xar_case_k, 200):
        return "OK"
    elif al_equal(__xar_case_k, 201):
        return "Created"
    elif al_equal(__xar_case_k, 202):
        return "Accepted"
    elif al_equal(__xar_case_k, 204):
        return "No Content"
    elif al_equal(__xar_case_k, 301):
        return "Moved Permanently"
    elif al_equal(__xar_case_k, 302):
        return "Found"
    elif al_equal(__xar_case_k, 304):
        return "Not Modified"
    elif al_equal(__xar_case_k, 307):
        return "Temporary Redirect"
    elif al_equal(__xar_case_k, 308):
        return "Permanent Redirect"
    elif al_equal(__xar_case_k, 400):
        return "Bad Request"
    elif al_equal(__xar_case_k, 401):
        return "Unauthorized"
    elif al_equal(__xar_case_k, 403):
        return "Forbidden"
    elif al_equal(__xar_case_k, 404):
        return "Not Found"
    elif al_equal(__xar_case_k, 405):
        return "Method Not Allowed"
    elif al_equal(__xar_case_k, 408):
        return "Request Timeout"
    elif al_equal(__xar_case_k, 409):
        return "Conflict"
    elif al_equal(__xar_case_k, 413):
        return "Content Too Large"
    elif al_equal(__xar_case_k, 422):
        return "Unprocessable Content"
    elif al_equal(__xar_case_k, 429):
        return "Too Many Requests"
    elif al_equal(__xar_case_k, 431):
        return "Request Header Fields Too Large"
    elif al_equal(__xar_case_k, 500):
        return "Internal Server Error"
    elif al_equal(__xar_case_k, 501):
        return "Not Implemented"
    elif al_equal(__xar_case_k, 502):
        return "Bad Gateway"
    elif al_equal(__xar_case_k, 503):
        return "Service Unavailable"
    elif al_equal(__xar_case_k, 504):
        return "Gateway Timeout"
    else:
        return "OK"

# Extracts an integer option from opts map or returns default-val.
# local
def acr_http__opt_i64(opts, key, default_val: int) -> int:
    if (mapp(opts) and (key in opts)):
        v = opts.get(key)
        if (numberp(v) and (not f64p(v))):
            return v
        else:
            return default_val
    else:
        return default_val

# Parses header lines from raw[pos..n) into a map with lowercased header names.
# local
def acr_http__parse_headers_loop(raw: str, pos: int, n: int, acc: dict[Any, Any]) -> dict[Any, Any]:
    if (pos >= n):
        return acc
    else:
        crlf = string_find(raw, "\r\n", pos)
        eol = (crlf if (crlf >= 0) else n)
        next_pos = (al_wrap((crlf + 2)) if (crlf >= 0) else n)
        if al_num_eq(eol, pos):
            return acr_http__parse_headers_loop(raw, next_pos, n, acc)
        else:
            colon = bytes_find_byte(raw, pos, 58)
            if ((colon < 0) or (colon >= eol)):
                return acr_http__parse_headers_loop(raw, next_pos, n, acc)
            else:
                k = acr_http__ascii_lower(acr_http__trim_ows(al_sub(raw, pos, colon)))
                v = acr_http__trim_ows(al_sub(raw, al_wrap((colon + 1)), eol))
                acc1 = (acc if al_num_eq(al_len(k), 0) else (map_put(acc, k, (acc.get(k) + ", " + v)) if (k in acc) else map_put(acc, k, v)))
                return acr_http__parse_headers_loop(raw, next_pos, n, acc1)

# Parses an HTTP/1.1 request line into (list 'ok method path query version) or (cons 'err msg).
# local
def acr_http__parse_request_line(line: str):
    n = al_len(line)
    sp1 = bytes_find_byte(line, 0, 32)
    if (sp1 <= 0):
        return cons(sym("err"), "bad request line")
    else:
        sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32)
        if ((sp2 <= al_wrap((sp1 + 1))) or (al_wrap((sp2 + 1)) >= n)):
            return cons(sym("err"), "bad request line")
        else:
            method = al_sub(line, 0, sp1)
            target = al_sub(line, al_wrap((sp1 + 1)), sp2)
            version = al_sub(line, al_wrap((sp2 + 1)), n)
            qidx = bytes_find_byte(target, 0, 63)
            path = (al_sub(target, 0, qidx) if (qidx >= 0) else target)
            query = (al_sub(target, al_wrap((qidx + 1)), al_len(target)) if (qidx >= 0) else "")
            return [sym("ok"), method, path, query, version]

# Parses an HTTP/1.1 status line into (list 'ok version status-i64 reason) or (cons 'err msg).
# local
def acr_http__parse_status_line(line: str):
    n = al_len(line)
    sp1 = bytes_find_byte(line, 0, 32)
    if (sp1 <= 0):
        return cons(sym("err"), "bad status line")
    else:
        version = al_sub(line, 0, sp1)
        sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32)
        code_str = (al_sub(line, al_wrap((sp1 + 1)), sp2) if (sp2 >= 0) else al_sub(line, al_wrap((sp1 + 1)), n))
        reason = (al_sub(line, al_wrap((sp2 + 1)), n) if ((sp2 >= 0) and (al_wrap((sp2 + 1)) < n)) else "")
        code = acr_http__parse_nonneg_int(code_str)
        if ((code < 100) or (code > 999)):
            return cons(sym("err"), "invalid status code")
        else:
            return [sym("ok"), version, code, reason]

# Determines whether an HTTP connection should be kept alive given version and lowercased headers.
# local
def acr_http__should_keep_alive_p(version: str, headers: dict[Any, Any]) -> bool:
    conn = (headers.get("connection") if ("connection" in headers) else "")
    if ((al_len(conn) > 0) and al_truthy(acr_http__str_contains_ci(conn, "close"))):
        return None
    elif al_equal(version, "HTTP/1.0"):
        return (acr_http__str_contains_ci(conn, "keep-alive") if (al_len(conn) > 0) else None)
    else:
        return True

# Reads bytes from fd until "\r\n\r\n" is found (bounded by max-bytes), returning
# (list 'ok header-block rest-buf) or (cons err-tag detail).
# local
# !caps: !io
def acr_http__read_header_block(fd: int, buf: str, max_bytes: int, timeout_ms: int, scan_from: int):
    idx = string_find(buf, "\r\n\r\n", scan_from)
    if (idx >= 0):
        if (idx > max_bytes):
            return cons(sym("too-large"), "header too large")
        else:
            return [sym("ok"), al_sub(buf, 0, idx), al_sub(buf, al_wrap((idx + 4)), al_len(buf))]
    else:
        blen = al_len(buf)
        if (blen >= al_wrap((max_bytes + 4))):
            return cons(sym("too-large"), "header too large")
        else:
            rem = al_wrap((al_wrap((max_bytes + 4)) - blen))
            want = (rem if (rem < 4096) else 4096)
            chunk = net.acr_tcp_read(fd, want, timeout_ms)
            if (chunk is None):
                return cons(sym("timeout"), "header read timeout")
            elif al_num_eq(al_len(chunk), 0):
                if al_num_eq(blen, 0):
                    return cons(sym("eof"), "clean eof")
                else:
                    return cons(sym("eof-partial"), "unexpected eof in headers")
            else:
                next_buf = (chunk if al_num_eq(blen, 0) else (buf + chunk))
                next_scan = (al_wrap((blen - 3)) if (blen > 3) else 0)
                return acr_http__read_header_block(fd, next_buf, max_bytes, timeout_ms, next_scan)

# Reads remaining bytes into reversed chunk list until exactly want bytes are collected.
# local
# !caps: !io
def acr_http__read_exact_loop(fd: int, want: int, got: int, timeout_ms: int, chunks: list[Any]):
    if (got >= want):
        return [sym("ok"), bytes_concat(reverse(chunks)), ""]
    else:
        rem = al_wrap((want - got))
        ask = (rem if (rem < 16384) else 16384)
        chunk = net.acr_tcp_read(fd, ask, timeout_ms)
        if ((chunk is None) or al_num_eq(al_len(chunk), 0)):
            return cons(sym("err"), "unexpected eof or timeout reading body")
        else:
            return acr_http__read_exact_loop(fd, want, al_wrap((got + al_len(chunk))), timeout_ms, cons(chunk, chunks))

# Reads exactly want bytes starting from buf then fd, returning (list 'ok body rest-buf) or (cons 'err msg).
# local
# !caps: !io
def acr_http__read_exact_body(fd: int, buf: str, want: int, timeout_ms: int):
    blen = al_len(buf)
    if (want <= 0):
        return [sym("ok"), "", buf]
    elif (blen >= want):
        return [sym("ok"), al_sub(buf, 0, want), al_sub(buf, want, blen)]
    elif al_num_eq(blen, 0):
        return acr_http__read_exact_loop(fd, want, 0, timeout_ms, None)
    else:
        return acr_http__read_exact_loop(fd, want, blen, timeout_ms, [buf])

# Reads bytes until "\r\n" (bounded by max-line), returning (list 'ok line rest-buf) or (cons 'err msg).
# local
# !caps: !io
def acr_http__read_line_crlf(fd: int, buf: str, max_line: int, timeout_ms: int, scan_from: int):
    idx = string_find(buf, "\r\n", scan_from)
    if (idx >= 0):
        if (idx > max_line):
            return cons(sym("err"), "line too long")
        else:
            return [sym("ok"), al_sub(buf, 0, idx), al_sub(buf, al_wrap((idx + 2)), al_len(buf))]
    else:
        blen = al_len(buf)
        if (blen >= al_wrap((max_line + 2))):
            return cons(sym("err"), "line too long")
        else:
            rem = al_wrap((al_wrap((max_line + 2)) - blen))
            want = (rem if (rem < 1024) else 1024)
            chunk = net.acr_tcp_read(fd, want, timeout_ms)
            if ((chunk is None) or al_num_eq(al_len(chunk), 0)):
                return cons(sym("err"), "unexpected eof or timeout reading line")
            else:
                next_buf = (chunk if al_num_eq(blen, 0) else (buf + chunk))
                next_scan = (al_wrap((blen - 1)) if (blen > 1) else 0)
                return acr_http__read_line_crlf(fd, next_buf, max_line, timeout_ms, next_scan)

# Consumes trailing chunked headers until an empty CRLF line, returning (list 'ok rest-buf) or (cons 'err msg).
# local
# !caps: !io
def acr_http__consume_trailers(fd: int, buf: str, timeout_ms: int, max_lines: int):
    if (max_lines <= 0):
        return cons(sym("err"), "too many trailer lines")
    else:
        lr = acr_http__read_line_crlf(fd, buf, 8192, timeout_ms, 0)
        if (not al_eq(head(lr), sym("ok"))):
            return lr
        else:
            line = nth(1, lr)
            rest = nth(2, lr)
            if al_num_eq(al_len(line), 0):
                return [sym("ok"), rest]
            else:
                return acr_http__consume_trailers(fd, rest, timeout_ms, al_wrap((max_lines - 1)))

# Reads HTTP/1.1 chunked transfer-encoded body chunks, returning (list 'ok body rest-buf) or (cons 'err msg).
# local
# !caps: !io
def acr_http__read_chunked_loop(fd: int, buf: str, max_body: int, timeout_ms: int, total: int, parts: list[Any]):
    lr = acr_http__read_line_crlf(fd, buf, 1024, timeout_ms, 0)
    if (not al_eq(head(lr), sym("ok"))):
        return lr
    else:
        sz_line = nth(1, lr)
        buf1 = nth(2, lr)
        sz = acr_http__parse_hex_int(sz_line)
        if (sz < 0):
            return cons(sym("err"), "invalid chunk size")
        elif al_num_eq(sz, 0):
            tr = acr_http__consume_trailers(fd, buf1, timeout_ms, 64)
            if (not al_eq(head(tr), sym("ok"))):
                return tr
            else:
                return [sym("ok"), bytes_concat(reverse(parts)), nth(1, tr)]
        elif (al_wrap((total + sz)) > max_body):
            return cons(sym("err"), "chunked body too large")
        else:
            br = acr_http__read_exact_body(fd, buf1, sz, timeout_ms)
            if (not al_eq(head(br), sym("ok"))):
                return br
            else:
                chunk_data = nth(1, br)
                buf2 = nth(2, br)
                cr = acr_http__read_exact_body(fd, buf2, 2, timeout_ms)
                if (not al_eq(head(cr), sym("ok"))):
                    return cr
                elif (not al_equal(nth(1, cr), "\r\n")):
                    return cons(sym("err"), "missing chunk CRLF")
                else:
                    return acr_http__read_chunked_loop(fd, nth(2, cr), max_body, timeout_ms, al_wrap((total + sz)), cons(chunk_data, parts))

# Reads all remaining bytes from fd until clean EOF, bounded by max-body.
# local
# !caps: !io
def acr_http__read_until_eof_loop(fd: int, max_body: int, timeout_ms: int, total: int, chunks: list[Any]):
    if (total >= max_body):
        return cons(sym("err"), "body too large")
    else:
        rem = al_wrap((max_body - total))
        ask = (rem if (rem < 16384) else 16384)
        chunk = net.acr_tcp_read(fd, ask, timeout_ms)
        if (chunk is None):
            return cons(sym("err"), "timeout reading body")
        elif al_num_eq(al_len(chunk), 0):
            return [sym("ok"), bytes_concat(reverse(chunks)), ""]
        else:
            return acr_http__read_until_eof_loop(fd, max_body, timeout_ms, al_wrap((total + al_len(chunk))), cons(chunk, chunks))

# Builds an HTTP response map with :status, :headers, and :body fields.
def acr_http__acr_http_response(status: int, headers, body: str) -> dict[Any, Any]:
    return {
        sym(":status"): status,
        sym(":headers"): (headers if mapp(headers) else {}),
        sym(":body"): (body if stringp(body) else "")
    }

# Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8.
def acr_http__acr_http_json(status: int, body: str) -> dict[Any, Any]:
    return acr_http__acr_http_response(status, {"content-type": "application/json; charset=utf-8"}, body)

# Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8.
def acr_http__acr_http_text(status: int, body: str) -> dict[Any, Any]:
    return acr_http__acr_http_response(status, {"content-type": "text/plain; charset=utf-8"}, body)

# Returns t if headers map contains any key matching lower-name case-insensitively.
# local
def acr_http__has_header_ci_loop(hdrs: dict[Any, Any], keys: list[Any], lower_name: str) -> bool:
    if (keys is None):
        return None
    elif al_equal(acr_http__ascii_lower(str(head(keys))), lower_name):
        return True
    else:
        return acr_http__has_header_ci_loop(hdrs, tail(keys), lower_name)

# Checks whether headers map contains a header name case-insensitively.
# local
def acr_http__has_header_ci(hdrs: dict[Any, Any], lower_name: str) -> bool:
    if mapp(hdrs):
        return acr_http__has_header_ci_loop(hdrs, map_keys(hdrs), lower_name)
    else:
        return None

# Strip CR/LF bytes from header names/values to prevent HTTP response splitting / CRLF injection.
# local
def acr_http__strip_crlf_loop(s: str, i: int, n: int, acc: list[Any]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 13) or al_num_eq(c, 10)):
            return acr_http__strip_crlf_loop(s, al_wrap((i + 1)), n, acc)
        else:
            return acr_http__strip_crlf_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(c), acc))

# Sanitize a header token or value string by removing any CR or LF bytes.
# local
def acr_http__sanitize_hdr_str(s: str) -> str:
    if ((bytes_find_byte(s, 13, 0) < 0) and (bytes_find_byte(s, 10, 0) < 0)):
        return s
    else:
        return acr_http__strip_crlf_loop(s, 0, al_len(s), None)

# Serializes a headers map into reversed "Name: Value\r\n" string chunks.
# local
def acr_http__format_headers_loop(hdrs: dict[Any, Any], keys: list[Any], acc: list[Any]) -> list[Any]:
    if (keys is None):
        return acc
    else:
        k = head(keys)
        ks = acr_http__sanitize_hdr_str(str(k))
        vs = acr_http__sanitize_hdr_str(str(hdrs.get(k)))
        return acr_http__format_headers_loop(hdrs, tail(keys), cons((ks + ": " + vs + "\r\n"), acc))

# Serializes and writes a complete non-chunked HTTP/1.1 response to fd.
# local
# !caps: !io
def acr_http__write_http_response(fd: int, resp: dict[Any, Any], keep_alive: bool, timeout_ms: int) -> bool:
    status = (resp.get(sym(":status")) if (sym(":status") in resp) else 200)
    hdrs = (
        resp.get(sym(":headers"))
        if ((sym(":headers") in resp) and mapp(resp.get(sym(":headers"))))
        else {}
    )
    body = (resp.get(sym(":body")) if ((sym(":body") in resp) and stringp(resp.get(sym(":body")))) else "")
    status_line = ("HTTP/1.1 " + str(status) + " " + acr_http__status_reason(status) + "\r\n")
    h1 = acr_http__format_headers_loop(hdrs, map_keys(hdrs), [status_line])
    h2 = (
        h1
        if al_truthy(acr_http__has_header_ci(hdrs, "content-length"))
        else cons(("content-length: " + str(al_len(body)) + "\r\n"), h1)
    )
    h3 = (
        h2
        if al_truthy(acr_http__has_header_ci(hdrs, "connection"))
        else cons(("connection: keep-alive\r\n" if al_truthy(keep_alive) else "connection: close\r\n"), h2)
    )
    parts = (cons(body, cons("\r\n", h3)) if (al_len(body) > 0) else cons("\r\n", h3))
    wire = bytes_concat(reverse(parts))
    nw = net.acr_tcp_write(fd, wire, timeout_ms)
    return (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(wire))))

# Starts a chunked HTTP/1.1 or SSE response stream on req (or raw socket fd), writing headers immediately.
# Returns a stream handle map to pass to acr-http-stream-chunk and acr-http-stream-end.
# !caps: !io
def acr_http__acr_http_stream_start(req_or_fd, status: int, headers) -> dict[Any, Any]:
    is_req = mapp(req_or_fd)
    fd = (req_or_fd.get(sym(":fd")) if al_truthy(is_req) else req_or_fd)
    ka = (
        req_or_fd.get(sym(":keep-alive"))
        if (al_truthy(is_req) and (sym(":keep-alive") in req_or_fd))
        else None
    )
    tmo = (
        req_or_fd.get(sym(":write-timeout-ms"))
        if (al_truthy(is_req) and (sym(":write-timeout-ms") in req_or_fd))
        else 15000
    )
    hdrs = (headers if mapp(headers) else {})
    status_line = ("HTTP/1.1 " + str(status) + " " + acr_http__status_reason(status) + "\r\n")
    h1 = acr_http__format_headers_loop(hdrs, map_keys(hdrs), [status_line])
    h2 = (
        h1
        if al_truthy(acr_http__has_header_ci(hdrs, "transfer-encoding"))
        else cons("transfer-encoding: chunked\r\n", h1)
    )
    h3 = (
        h2
        if al_truthy(acr_http__has_header_ci(hdrs, "connection"))
        else cons(("connection: keep-alive\r\n" if al_truthy(ka) else "connection: close\r\n"), h2)
    )
    wire = bytes_concat(reverse(cons("\r\n", h3)))
    nw = net.acr_tcp_write(fd, wire, tmo)
    ok = (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(wire))))
    return {sym(":fd"): fd, sym(":keep-alive"): ka, sym(":timeout-ms"): tmo, sym(":ok"): ok}

# Writes one HTTP/1.1 chunked transfer-encoding frame to stream handle st, returning t on success or nil on error.
# !caps: !io
def acr_http__acr_http_stream_chunk(st: dict[Any, Any], data: str) -> bool:
    if (not al_truthy(st.get(sym(":ok")))):
        return None
    else:
        n = al_len(data)
        if al_num_eq(n, 0):
            return True
        else:
            fd = st.get(sym(":fd"))
            tmo = st.get(sym(":timeout-ms"))
            frame = (acr_http__int_to_hex(n) + "\r\n" + data + "\r\n")
            nw = net.acr_tcp_write(fd, frame, tmo)
            return (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(frame))))

# Finalizes a chunked HTTP/1.1 stream by writing the terminating "0\r\n\r\n" chunk.
# Returns a streamed completion marker map so handlers can return it directly.
# !caps: !io
def acr_http__acr_http_stream_end(st: dict[Any, Any]) -> dict[Any, Any]:
    if (not al_truthy(st.get(sym(":ok")))):
        return {sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None}
    else:
        fd = st.get(sym(":fd"))
        tmo = st.get(sym(":timeout-ms"))
        nw = net.acr_tcp_write(fd, "0\r\n\r\n", tmo)
        ok = (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, 5)))
        return {
            sym(":streamed"): True,
            sym(":keep-alive"): (st.get(sym(":keep-alive")) if al_truthy(ok) else None),
            sym(":ok"): ok
        }

# Checks whether route method matches request method ("*" matches any method).
# local
def acr_http__route_method_ok_p(route_method: str, req_method: str) -> bool:
    return (al_equal(route_method, "*") or al_equal(route_method, req_method))

# Dispatches req against routes list: supports (list 'prefix method prefix handler)
# and (list method pattern handler) where trailing "*" denotes a prefix route.
# local
# !caps: (!io !actors !dyn)
def acr_http__router_dispatch_loop(routes, req: dict[Any, Any], method: str, path: str):
    if (routes is None):
        return acr_http__acr_http_text(404, "Not Found")
    else:
        r = head(routes)
        if (pairp(r) and al_eq(head(r), sym("prefix"))):
            rm = nth(1, r)
            rp = nth(2, r)
            rfn = nth(3, r)
            if (al_truthy(acr_http__route_method_ok_p(rm, method)) and
                al_truthy(acr_http__starts_with_p(path, rp))):
                return rfn(req)
            else:
                return acr_http__router_dispatch_loop(tail(routes), req, method, path)
        elif pairp(r):
            rm = nth(0, r)
            rp = nth(1, r)
            rfn = nth(2, r)
            rplen = al_len(rp)
            matched = (None if (not al_truthy(acr_http__route_method_ok_p(rm, method))) else (acr_http__starts_with_p(path, al_sub(rp, 0, al_wrap((rplen - 1)))) if ((rplen > 0) and al_num_eq(al_at(rp, al_wrap((rplen - 1))), 42)) else al_equal(path, rp)))
            if al_truthy(matched):
                return rfn(req)
            else:
                return acr_http__router_dispatch_loop(tail(routes), req, method, path)
        else:
            return acr_http__router_dispatch_loop(tail(routes), req, method, path)

# Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback.
# !caps: (!io !actors !dyn)
def acr_http__acr_http_router(routes: list[Any]):
    return (lambda req: acr_http__router_dispatch_loop(routes, req, req.get(sym(":method")), req.get(sym(":path"))))

# Parses one complete HTTP/1.1 request from fd + leftover buf, returning (list 'ok req next-buf)
# or (cons err-tag detail).
# local
# !caps: !io
def acr_http__read_http_request(fd: int, buf: str, cfg: dict[Any, Any]):
    max_hdr = cfg.get(sym(":max-header-bytes"))
    max_body = cfg.get(sym(":max-body-bytes"))
    rd_tmo = cfg.get(sym(":read-timeout-ms"))
    wr_tmo = cfg.get(sym(":write-timeout-ms"))
    hr = acr_http__read_header_block(fd, buf, max_hdr, rd_tmo, 0)
    if (not al_eq(head(hr), sym("ok"))):
        return hr
    else:
        hdr_block = nth(1, hr)
        rest0 = nth(2, hr)
        hblen = al_len(hdr_block)
        first_crlf = string_find(hdr_block, "\r\n", 0)
        rline = (al_sub(hdr_block, 0, first_crlf) if (first_crlf >= 0) else hdr_block)
        hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else hblen)
        rl = acr_http__parse_request_line(rline)
        if (not al_eq(head(rl), sym("ok"))):
            return cons(sym("bad-request"), tail(rl))
        else:
            method = nth(1, rl)
            path = nth(2, rl)
            query = nth(3, rl)
            version = nth(4, rl)
            headers = acr_http__parse_headers_loop(hdr_block, hdr_start, hblen, {})
            ka = acr_http__should_keep_alive_p(version, headers)
            te = (headers.get("transfer-encoding") if ("transfer-encoding" in headers) else "")
            has_cl = al_bool(("content-length" in headers))
            if ((al_len(te) > 0) and al_truthy(has_cl)):
                return cons(sym("bad-request"), "conflicting transfer-encoding and content-length")
            elif (al_len(te) > 0):
                if (not al_equal(acr_http__ascii_lower(acr_http__trim_ows(te)), "chunked")):
                    return cons(sym("bad-request"), "unsupported transfer-encoding")
                else:
                    br = acr_http__read_chunked_loop(fd, rest0, max_body, rd_tmo, 0, None)
                    if (not al_eq(head(br), sym("ok"))):
                        return cons(sym("bad-request"), tail(br))
                    else:
                        return [
                            sym("ok"),
                            {
                                sym(":method"): method,
                                sym(":path"): path,
                                sym(":query"): query,
                                sym(":version"): version,
                                sym(":headers"): headers,
                                sym(":body"): nth(1, br),
                                sym(":fd"): fd,
                                sym(":keep-alive"): ka,
                                sym(":write-timeout-ms"): wr_tmo
                            },
                            nth(2, br)
                        ]
            elif al_truthy(has_cl):
                cl = acr_http__parse_nonneg_int(headers.get("content-length"))
                if (cl < 0):
                    return cons(sym("bad-request"), "invalid content-length")
                elif (cl > max_body):
                    return cons(sym("too-large"), "body too large")
                else:
                    br = acr_http__read_exact_body(fd, rest0, cl, rd_tmo)
                    if (not al_eq(head(br), sym("ok"))):
                        return cons(sym("bad-request"), tail(br))
                    else:
                        return [
                            sym("ok"),
                            {
                                sym(":method"): method,
                                sym(":path"): path,
                                sym(":query"): query,
                                sym(":version"): version,
                                sym(":headers"): headers,
                                sym(":body"): nth(1, br),
                                sym(":fd"): fd,
                                sym(":keep-alive"): ka,
                                sym(":write-timeout-ms"): wr_tmo
                            },
                            nth(2, br)
                        ]
            else:
                return [
                    sym("ok"),
                    {
                        sym(":method"): method,
                        sym(":path"): path,
                        sym(":query"): query,
                        sym(":version"): version,
                        sym(":headers"): headers,
                        sym(":body"): "",
                        sym(":fd"): fd,
                        sym(":keep-alive"): ka,
                        sym(":write-timeout-ms"): wr_tmo
                    },
                    rest0
                ]

# Serves sequential HTTP/1.1 keep-alive requests on one accepted TCP connection.
# local
# !caps: (!io !actors !dyn)
def acr_http__conn_serve_loop(fd: int, buf: str, handler: Any, cfg: dict[Any, Any], rem_reqs: int):
    if (rem_reqs <= 0):
        return sym("max-requests")
    else:
        rr = acr_http__read_http_request(fd, buf, cfg)
        if (not al_eq(head(rr), sym("ok"))):
            tag = head(rr)
            wr_tmo = cfg.get(sym(":write-timeout-ms"))
            if al_eq(tag, sym("too-large")):
                acr_http__write_http_response(fd, acr_http__acr_http_text(431, "Request Too Large"), None, wr_tmo)
            elif al_eq(tag, sym("bad-request")):
                acr_http__write_http_response(fd, acr_http__acr_http_text(400, "Bad Request"), None, wr_tmo)
            else:
                None
            return tag
        else:
            req = nth(1, rr)
            next_buf = nth(2, rr)
            ka = (al_bool((rem_reqs > 1)) if al_truthy(req.get(sym(":keep-alive"))) else None)
            wr_tmo = cfg.get(sym(":write-timeout-ms"))
            resp = handler(req)
            if (mapp(resp) and al_truthy(resp.get(sym(":streamed")))):
                if (al_truthy(ka) and al_truthy(resp.get(sym(":keep-alive")))):
                    return acr_http__conn_serve_loop(fd, next_buf, handler, cfg, al_wrap((rem_reqs - 1)))
                else:
                    return sym("stream-done")
            elif mapp(resp):
                wok = acr_http__write_http_response(fd, resp, ka, wr_tmo)
                if (al_truthy(wok) and al_truthy(ka)):
                    return acr_http__conn_serve_loop(fd, next_buf, handler, cfg, al_wrap((rem_reqs - 1)))
                else:
                    return sym("done")
            else:
                acr_http__write_http_response(fd, acr_http__acr_http_text(500, "Invalid Handler Response"), None, wr_tmo)
                return sym("bad-resp")

# Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting.
# local
# !caps: (!io !actors !dyn)
def acr_http__conn_actor(fd: int, handler: Any, cfg: dict[Any, Any], reaper: Pid):
    acr_http__conn_serve_loop(fd, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")))
    net.acr_tcp_close(fd)
    send(reaper, [sym("closed"), self()])
    return sym("ok")

# Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
# and immediately closes any client fd whose connection actor crashed before normal cleanup.
# local
# !caps: (!io !actors !dyn)
def acr_http__conn_reaper_loop(handler: Any, cfg: dict[Any, Any], active: dict[Any, Any]):
    msg = recv()
    if (pairp(msg) and al_eq(head(msg), sym("accept"))):
        cfd = nth(1, msg)
        reaper_self = self()
        cpid = spawn((lambda : acr_http__conn_actor(cfd, handler, cfg, reaper_self)), None)
        monitor(cpid)
        return acr_http__conn_reaper_loop(handler, cfg, map_put(active, cpid, cfd))
    elif (pairp(msg) and al_eq(head(msg), sym("closed"))):
        cpid = nth(1, msg)
        next_active = (map_del(active, cpid) if (cpid in active) else active)
        return acr_http__conn_reaper_loop(handler, cfg, next_active)
    elif (pairp(msg) and al_eq(head(msg), sym("down"))):
        cpid = nth(1, msg)
        reason = nth(2, msg)
        if (cpid in active):
            if (not al_eq(reason, sym("normal"))):
                net.acr_tcp_close(active.get(cpid))
            return acr_http__conn_reaper_loop(handler, cfg, map_del(active, cpid))
        else:
            return acr_http__conn_reaper_loop(handler, cfg, active)
    elif (pairp(msg) and al_eq(head(msg), sym("stop"))):
        send(nth(1, msg), [sym("reaper-stopped"), self()])
        return sym("stopped")
    else:
        return acr_http__conn_reaper_loop(handler, cfg, active)

# Supervised TCP accept loop forwarding each accepted client fd to the connection reaper.
# local
# !caps: (!io !actors)
def acr_http__accept_loop_actor(lfd: int, reaper: Pid, poll_ms: int):
    cfd = net.acr_tcp_accept(lfd, poll_ms)
    if (not (cfd is None)):
        send(reaper, [sym("accept"), cfd])
    return acr_http__accept_loop_actor(lfd, reaper, poll_ms)

# Starts a supervised green-actor HTTP/1.1 server on port (0 for ephemeral 127.0.0.1 port) with opts map.
# Returns a server handle map on success, or nil if binding fails.
# !caps: (!io !actors !dyn)
def acr_http__acr_http_start(port: int, handler: Any, opts):
    lp = net.acr_tcp_listen(port)
    if (lp is None):
        return None
    else:
        lfd = head(lp)
        bound_port = tail(lp)
        cfg = {
            sym(":read-timeout-ms"): acr_http__opt_i64(opts, sym(":read-timeout-ms"), 15000),
            sym(":write-timeout-ms"): acr_http__opt_i64(opts, sym(":write-timeout-ms"), 15000),
            sym(":max-header-bytes"): acr_http__opt_i64(opts, sym(":max-header-bytes"), 65536),
            sym(":max-body-bytes"): acr_http__opt_i64(opts, sym(":max-body-bytes"), 16777216),
            sym(":max-keep-alive-requests"): acr_http__opt_i64(opts, sym(":max-keep-alive-requests"), 1000)
        }
        poll_ms = acr_http__opt_i64(opts, sym(":accept-poll-ms"), 200)
        reaper = spawn((lambda : acr_http__conn_reaper_loop(handler, cfg, {})), None)
        specs = [[sym("http-listener"), acr_http__accept_loop_actor, [lfd, reaper, poll_ms]]]
        sup_pid = sup.start_supervisor_opts(sym("one-for-one"), specs, 100, 60)
        _ready = (
            lambda __xar_msg:
                (
                    sym("timeout")
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda p: sym("ok"))(head(tail(__xar_m)))
                                if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("sup-ready")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, sup_pid))(head(tail(__xar_m))))
                                else None
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(5000))
        return {sym(":lfd"): lfd, sym(":port"): bound_port, sym(":sup"): sup_pid, sym(":reaper"): reaper}

# Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map.
# !caps: (!io !actors !dyn)
def acr_http__acr_http_listen(port: int, handler: Any):
    return acr_http__acr_http_start(port, handler, {})

# Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options.
# !caps: (!io !actors !dyn)
def acr_http__acr_http_serve(port: int, handler: Any):
    return acr_http__acr_http_start(port, handler, {})

# Returns the bound TCP port number of a running HTTP server handle.
def acr_http__acr_http_port(handle: dict[Any, Any]) -> int:
    return handle.get(sym(":port"))

# Cleanly stops a running HTTP server: shuts down supervisor, closes listener socket, and stops reaper.
# !caps: (!io !actors)
def acr_http__acr_http_stop(handle: dict[Any, Any]) -> bool:
    sup_pid = handle.get(sym(":sup"))
    lfd = handle.get(sym(":lfd"))
    reaper = handle.get(sym(":reaper"))
    me = self()
    send(sup_pid, sym("stop"))
    net.acr_tcp_close(lfd)
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        sym("timeout")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p] if (_xa_m0 == sym("sup-stopped") and al_equal(p, sup_pid)):
                sym("ok")
    send(reaper, [sym("stop"), me])
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        sym("timeout")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p] if (_xa_m0 == sym("reaper-stopped") and al_equal(p, reaper)):
                sym("ok")
    return True

# Reads and parses an HTTP/1.1 response from connected socket fd, returning response map or nil.
# local
# !caps: !io
def acr_http__read_http_response(fd: int, method: str, timeout_ms: int):
    hr = acr_http__read_header_block(fd, "", 65536, timeout_ms, 0)
    if (not al_eq(head(hr), sym("ok"))):
        return None
    else:
        hdr_block = nth(1, hr)
        rest0 = nth(2, hr)
        hblen = al_len(hdr_block)
        first_crlf = string_find(hdr_block, "\r\n", 0)
        sline = (al_sub(hdr_block, 0, first_crlf) if (first_crlf >= 0) else hdr_block)
        hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else hblen)
        sl = acr_http__parse_status_line(sline)
        if (not al_eq(head(sl), sym("ok"))):
            return None
        else:
            version = nth(1, sl)
            status = nth(2, sl)
            reason = nth(3, sl)
            headers = acr_http__parse_headers_loop(hdr_block, hdr_start, hblen, {})
            te = (headers.get("transfer-encoding") if ("transfer-encoding" in headers) else "")
            has_cl = al_bool(("content-length" in headers))
            no_body = (
                al_equal(method, "HEAD") or
                (al_bool(al_num_eq(status, 204)) or al_bool(al_num_eq(status, 304)))
            )
            if al_truthy(no_body):
                return {
                    sym(":status"): status,
                    sym(":reason"): reason,
                    sym(":version"): version,
                    sym(":headers"): headers,
                    sym(":body"): ""
                }
            elif ((al_len(te) > 0) and al_truthy(acr_http__str_contains_ci(te, "chunked"))):
                br = acr_http__read_chunked_loop(fd, rest0, 16777216, timeout_ms, 0, None)
                if (not al_eq(head(br), sym("ok"))):
                    return None
                else:
                    return {
                        sym(":status"): status,
                        sym(":reason"): reason,
                        sym(":version"): version,
                        sym(":headers"): headers,
                        sym(":body"): nth(1, br)
                    }
            elif al_truthy(has_cl):
                cl = acr_http__parse_nonneg_int(headers.get("content-length"))
                if ((cl < 0) or (cl > 16777216)):
                    return None
                else:
                    br = acr_http__read_exact_body(fd, rest0, cl, timeout_ms)
                    if (not al_eq(head(br), sym("ok"))):
                        return None
                    else:
                        return {
                            sym(":status"): status,
                            sym(":reason"): reason,
                            sym(":version"): version,
                            sym(":headers"): headers,
                            sym(":body"): nth(1, br)
                        }
            else:
                br = (
                    acr_http__read_until_eof_loop(fd, 16777216, timeout_ms, al_len(rest0), [rest0])
                    if (al_len(rest0) > 0)
                    else acr_http__read_until_eof_loop(fd, 16777216, timeout_ms, 0, None)
                )
                if (not al_eq(head(br), sym("ok"))):
                    return None
                else:
                    return {
                        sym(":status"): status,
                        sym(":reason"): reason,
                        sym(":version"): version,
                        sym(":headers"): headers,
                        sym(":body"): nth(1, br)
                    }

# Performs an HTTP/1.1 request to host:port with method, path, headers map, body, and timeout-ms.
# Supports Content-Length and Transfer-Encoding: chunked responses; returns response map or nil.
# !caps: !io
def acr_http__acr_http_request(host: str, port: int, method: str, path: str, headers, body: str, timeout_ms: int):
    fd = net.acr_tcp_connect(host, port, timeout_ms)
    if (fd is None):
        return None
    else:
        hdrs = (headers if mapp(headers) else {})
        req_body = (body if stringp(body) else "")
        req_path = (path if (stringp(path) and (al_len(path) > 0)) else "/")
        req_line = (method + " " + req_path + " HTTP/1.1\r\n")
        h1 = acr_http__format_headers_loop(hdrs, map_keys(hdrs), [req_line])
        h2 = (
            h1
            if al_truthy(acr_http__has_header_ci(hdrs, "host"))
            else cons(("Host: " + host + ":" + str(port) + "\r\n"), h1)
        )
        h3 = (
            h2
            if al_truthy(acr_http__has_header_ci(hdrs, "connection"))
            else cons("Connection: close\r\n", h2)
        )
        h4 = (
            h3
            if (al_truthy(acr_http__has_header_ci(hdrs, "content-length")) or
                (al_num_eq(al_len(req_body), 0) and (al_equal(method, "GET") or al_equal(method, "HEAD"))))
            else cons(("Content-Length: " + str(al_len(req_body)) + "\r\n"), h3)
        )
        parts = (cons(req_body, cons("\r\n", h4)) if (al_len(req_body) > 0) else cons("\r\n", h4))
        wire = bytes_concat(reverse(parts))
        nw = net.acr_tcp_write(fd, wire, timeout_ms)
        if ((nw is None) or (not al_num_eq(nw, al_len(wire)))):
            net.acr_tcp_close(fd)
            return None
        else:
            resp = acr_http__read_http_response(fd, method, timeout_ms)
            net.acr_tcp_close(fd)
            return resp

# Convenience HTTP/1.1 GET client returning response map or nil on error.
# !caps: !io
def acr_http__acr_http_get(host: str, port: int, path: str):
    return acr_http__acr_http_request(host, port, "GET", path, {}, "", 10000)

# Convenience HTTP/1.1 POST client returning response map or nil on error.
# !caps: !io
def acr_http__acr_http_post(host: str, port: int, path: str, headers, body: str):
    return acr_http__acr_http_request(host, port, "POST", path, headers, body, 10000)

