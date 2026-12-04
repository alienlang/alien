# [Alien pure view (python) | 91 fns, 0 structs | 30 effectful]
# effects: spawn=3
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
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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

# Reader result #(tag value rest): tag is 'ok or an error tag, value the bytes read (or the error
# detail), and rest the bytes already buffered past them.
type AcrHttp__RdRes = tuple[str, str, str]

# Parsed request line #(tag method path query version); an 'err result carries its detail as method.
type AcrHttp__ReqLine = tuple[str, str, str, str, str]

# Parsed status line #(tag version status reason); an 'err result carries its detail as version.
type AcrHttp__StatusLine = tuple[str, str, int, str]

# Header serialization state #(reversed-chunks has-content-length has-connection has-te has-host).
type AcrHttp__HdrState = tuple[list[str], bool, bool, bool, bool]

# Request, response, stream and server records are heterogeneous maps keyed by symbols. Under
# --strict-types their value type is a type parameter: a record is built as a mixed literal, then
# widened here at zero cost (the constant-false join only steers the type checker).
# local
def acr_http__hrec[U, V](m: dict[str, U]) -> dict[str, V]:
    e = (sym("hrec") if al_num_eq(0, 1) else m)
    return e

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
def acr_http__lower_chunks_loop(s: str, i: int, n: int, acc: list[str]) -> str:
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
# Rejects any value above the 61-bit fixnum maximum 1152921504606846975 instead of wrapping.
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
            if ((acc > 115292150460684697) or (al_num_eq(acc, 115292150460684697) and (d > 5))):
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

# Returns t if byte b is a control byte other than HTAB (never valid in field values or chunk extensions).
# local
def acr_http__ctl_byte_p(b: int) -> bool:
    return ((al_bool((b < 32)) and al_bool((not al_num_eq(b, 9)))) or al_bool(al_num_eq(b, 127)))

# Fast-path four visible ASCII bytes at once; anything else goes through the exact CTL check.
# With all input high bits clear, neither subtracting 0x20 after setting the high bits nor
# adding 1 can carry between byte lanes. The two tests require each lane to be in [32, 126].
# local
def acr_http__visible_ascii_word_p(w: int) -> bool:
    high = 2155905152
    return (
        al_bool(al_num_eq((w & high), 0)) and
        (
            al_bool(al_num_eq((al_wrap(((w | high) - 538976288)) & high), high)) and
            al_bool(al_num_eq((al_wrap((w + 16843009)) & high), 0))
        )
    )

# Returns t if s[i..n) holds no control bytes other than HTAB (obs-text remains valid).
# local
def acr_http__no_ctl_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif ((al_wrap((i + 4)) <= n) and al_truthy(acr_http__visible_ascii_word_p(bytes_u32_at(s, i)))):
        return acr_http__no_ctl_loop(s, al_wrap((i + 4)), n)
    elif al_truthy(acr_http__ctl_byte_p(al_at(s, i))):
        return None
    else:
        return acr_http__no_ctl_loop(s, al_wrap((i + 1)), n)

# Validates the text after chunk-size digits: end of line, or optional SP/HTAB then a ';' extension.
# Trailing whitespace without an extension and any junk byte are rejected (RFC 9112 7.1).
# local
def acr_http__chunk_ext_ok_p(s: str, i: int, n: int, saw_ws: bool) -> bool:
    if (i >= n):
        return al_bool((not al_truthy(saw_ws)))
    else:
        b = al_at(s, i)
        if (al_num_eq(b, 32) or al_num_eq(b, 9)):
            return acr_http__chunk_ext_ok_p(s, al_wrap((i + 1)), n, True)
        elif al_num_eq(b, 59):
            return acr_http__no_ctl_loop(s, al_wrap((i + 1)), n)
        else:
            return None

# Parses leading ASCII hex digits of a chunk-size line, returning -1 on invalid framing or a size
# above 2^60-1 so a lenient front end and this parser can never disagree on chunk boundaries.
# local
def acr_http__parse_hex_loop(s: str, i: int, n: int, acc: int, digits: int) -> int:
    if (i >= n):
        if (digits > 0):
            return acc
        else:
            return -1
    else:
        v = acr_http__hex_digit_val(al_at(s, i))
        if (v >= 0):
            if (acc > 72057594037927935):
                return -1
            else:
                return acr_http__parse_hex_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 16)) + v)), al_wrap((digits + 1)))
        elif ((digits > 0) and al_truthy(acr_http__chunk_ext_ok_p(s, i, n, None))):
            return acc
        else:
            return -1

# Parses an HTTP/1.1 chunk-size line strictly (1*HEXDIG with an optional ';ext'), returning -1 on error.
# local
def acr_http__parse_hex_int(s: str) -> int:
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
def acr_http__int_to_hex_loop(n: int, acc: list[str]) -> str:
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

# Returns a pre-formatted HTTP/1.1 status line for common status codes, or formats one on demand.
# local
def acr_http__format_status_line(code: int) -> str:
    __xar_case_k = code
    if al_equal(__xar_case_k, 200):
        return "HTTP/1.1 200 OK\r\n"
    elif al_equal(__xar_case_k, 201):
        return "HTTP/1.1 201 Created\r\n"
    elif al_equal(__xar_case_k, 202):
        return "HTTP/1.1 202 Accepted\r\n"
    elif al_equal(__xar_case_k, 204):
        return "HTTP/1.1 204 No Content\r\n"
    elif al_equal(__xar_case_k, 301):
        return "HTTP/1.1 301 Moved Permanently\r\n"
    elif al_equal(__xar_case_k, 302):
        return "HTTP/1.1 302 Found\r\n"
    elif al_equal(__xar_case_k, 304):
        return "HTTP/1.1 304 Not Modified\r\n"
    elif al_equal(__xar_case_k, 400):
        return "HTTP/1.1 400 Bad Request\r\n"
    elif al_equal(__xar_case_k, 401):
        return "HTTP/1.1 401 Unauthorized\r\n"
    elif al_equal(__xar_case_k, 403):
        return "HTTP/1.1 403 Forbidden\r\n"
    elif al_equal(__xar_case_k, 404):
        return "HTTP/1.1 404 Not Found\r\n"
    elif al_equal(__xar_case_k, 405):
        return "HTTP/1.1 405 Method Not Allowed\r\n"
    elif al_equal(__xar_case_k, 413):
        return "HTTP/1.1 413 Content Too Large\r\n"
    elif al_equal(__xar_case_k, 431):
        return "HTTP/1.1 431 Request Header Fields Too Large\r\n"
    elif al_equal(__xar_case_k, 500):
        return "HTTP/1.1 500 Internal Server Error\r\n"
    elif al_equal(__xar_case_k, 503):
        return "HTTP/1.1 503 Service Unavailable\r\n"
    else:
        return ("HTTP/1.1 " + str(code) + " " + acr_http__status_reason(code) + "\r\n")

# Extracts an integer option from opts map or returns default-val (non-integer values fall back too).
# local
def acr_http__opt_i64[U](opts: dict[str, U] | None, key: str, default_val: int) -> int:
    if (mapp(opts) and (key in opts)):
        v = (sym("opt") if al_num_eq(0, 1) else opts.get(key))
        if (numberp(v) and (not f64p(v))):
            return v
        else:
            return default_val
    else:
        return default_val

# Case-insensitive ASCII equality check of raw[lo..hi) against lowercase literal target.
# local
def acr_http__eq_ci_slice_loop(raw: str, lo: int, target: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    else:
        b0 = al_at(raw, al_wrap((lo + i)))
        b = (al_wrap((b0 + 32)) if ((b0 >= 65) and (b0 <= 90)) else b0)
        if al_num_eq(b, al_at(target, i)):
            return acr_http__eq_ci_slice_loop(raw, lo, target, al_wrap((i + 1)), n)
        else:
            return None

# Returns t if raw[lo..hi) equals lowercase ASCII string target case-insensitively.
# local
def acr_http__eq_ci_slice_p(raw: str, lo: int, hi: int, target: str) -> bool:
    n = al_len(target)
    return (
        al_or(string_eq_at(raw, lo, target), lambda: acr_http__eq_ci_slice_loop(raw, lo, target, 0, n))
        if al_num_eq(al_wrap((hi - lo)), n)
        else None
    )

# Canonicalizes common HTTP header names from raw[lo..hi) without allocating lowercase copies.
# local
def acr_http__intern_header_name(raw: str, lo: int, hi: int) -> str:
    n = al_wrap((hi - lo))
    if al_num_eq(n, 4):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "host")):
            return "host"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 6):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "accept")):
            return "accept"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 10):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "connection")):
            return "connection"
        elif al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "user-agent")):
            return "user-agent"
        elif al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "set-cookie")):
            return "set-cookie"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 12):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "content-type")):
            return "content-type"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 14):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "content-length")):
            return "content-length"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 15):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "accept-encoding")):
            return "accept-encoding"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    elif al_num_eq(n, 17):
        if al_truthy(acr_http__eq_ci_slice_p(raw, lo, hi, "transfer-encoding")):
            return "transfer-encoding"
        else:
            return acr_http__ascii_lower(al_sub(raw, lo, hi))
    else:
        return acr_http__ascii_lower(al_sub(raw, lo, hi))

# Returns t if byte b is an RFC 9110 tchar (field-name and method token constituent).
# local
def acr_http__tchar_p(b: int) -> bool:
    return (
        (al_bool((b >= 97)) and al_bool((b <= 122))) or
        (
            (al_bool((b >= 65)) and al_bool((b <= 90))) or
            (
                (al_bool((b >= 48)) and al_bool((b <= 57))) or
                (
                    al_bool(al_num_eq(b, 45)) or
                    (
                        al_bool(al_num_eq(b, 95)) or
                        (
                            al_bool(al_num_eq(b, 46)) or
                            (
                                al_bool(al_num_eq(b, 33)) or
                                (
                                    al_bool(al_num_eq(b, 35)) or
                                    (
                                        al_bool(al_num_eq(b, 36)) or
                                        (
                                            al_bool(al_num_eq(b, 37)) or
                                            (
                                                al_bool(al_num_eq(b, 38)) or
                                                (
                                                    al_bool(al_num_eq(b, 39)) or
                                                    (
                                                        al_bool(al_num_eq(b, 42)) or
                                                        (
                                                            al_bool(al_num_eq(b, 43)) or
                                                            (
                                                                al_bool(al_num_eq(b, 94)) or
                                                                (al_bool(al_num_eq(b, 96)) or (al_bool(al_num_eq(b, 124)) or al_bool(al_num_eq(b, 126))))
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Returns t if every byte of s[i..n) is a tchar.
# local
def acr_http__token_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy(acr_http__tchar_p(al_at(s, i))):
        return acr_http__token_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Returns t if s[lo..hi) is a non-empty RFC 9110 token.
# local
def acr_http__token_range_p(s: str, lo: int, hi: int) -> bool:
    return (acr_http__token_loop(s, lo, hi) if (lo < hi) else None)

# Returns t if s[i..n) has no byte that could split a request line (SP, HTAB, CTL, or DEL).
# local
def acr_http__atom_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((lambda b: (al_bool((b <= 32)) or al_bool(al_num_eq(b, 127))))(al_at(s, i))):
        return None
    else:
        return acr_http__atom_loop(s, al_wrap((i + 1)), n)

# Returns t if s is non-empty and safe to place between spaces of an HTTP request line or in Host.
# local
def acr_http__wire_atom_p(s: str) -> bool:
    return ((acr_http__atom_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None) if stringp(s) else None)

# Returns t if every LF found in s at or after pos is directly preceded by CR.
# local
def acr_http__lf_paired_loop(s: str, pos: int) -> bool:
    i = bytes_find_byte(s, pos, 10)
    if (i < 0):
        return True
    elif (al_num_eq(i, 0) or (not al_num_eq(al_at(s, al_wrap((i - 1))), 13))):
        return None
    else:
        return acr_http__lf_paired_loop(s, al_wrap((i + 1)))

# Returns t if every CR found in s[pos..n) is directly followed by LF.
# local
def acr_http__cr_paired_loop(s: str, pos: int, n: int) -> bool:
    i = bytes_find_byte(s, pos, 13)
    if (i < 0):
        return True
    elif ((al_wrap((i + 1)) >= n) or (not al_num_eq(al_at(s, al_wrap((i + 1))), 10))):
        return None
    else:
        return acr_http__cr_paired_loop(s, al_wrap((i + 1)), n)

# Returns t if a request head has no NUL byte and no bare CR or bare LF, so every recipient that
# honors bare LF line ends or NUL truncation sees exactly the same field lines as this parser.
# local
def acr_http__head_framing_ok_p(blk: str) -> bool:
    return (
        (
            acr_http__lf_paired_loop(blk, 0)
            if al_truthy(acr_http__cr_paired_loop(blk, 0, al_len(blk)))
            else None
        )
        if (bytes_find_byte(blk, 0, 0) < 0)
        else None
    )

# Prefixes ", " separators onto duplicate field values given newest-first, yielding arrival order.
# local
def acr_http__dup_chunks_loop(rev_extras: list[str], acc: list[str]) -> list[str]:
    if (rev_extras is None):
        return acc
    else:
        return acr_http__dup_chunks_loop(tail(rev_extras), cons(", ", cons(head(rev_extras), acc)))

# Rewrites each duplicated field in acc to its values joined by ", " in arrival order; Set-Cookie becomes
# a list instead, since a cookie's Expires attribute holds a comma (RFC 9110 5.3).
# local
def acr_http__merge_dups_loop[V](acc0: dict[str, V], dups: dict[str, list[str]], keys: list[str]) -> dict[str, V]:
    acc = (sym("acc") if al_num_eq(0, 1) else acc0)
    if (keys is None):
        return acc
    else:
        k = head(keys)
        nv = (
            cons(acc.get(k), reverse(dups.get(k)))
            if al_equal(k, "set-cookie")
            else bytes_concat(cons(acc.get(k), acr_http__dup_chunks_loop(dups.get(k), None)))
        )
        return acr_http__merge_dups_loop(map_put(acc, k, nv), dups, tail(keys))

# Parses header lines from raw[pos..n) into a map keyed by interned lowercase names, joining repeated
# fields as merge-dups-loop does (repeats are buffered newest-first in dups so joining stays linear).
# Strict mode (requests) returns nil on obs-fold, a missing colon, a non-token name (including
# whitespace before the colon), or a control byte in a value; lenient mode (client responses)
# skips lines without a colon and trims whitespace around names.
# local
def acr_http__parse_headers_loop(raw: str, pos: int, n: int, acc: dict[str, str], dups: dict[str, list[str]], ndups: int, strict: bool) -> dict[str, str] | None:
    if (pos >= n):
        if al_num_eq(ndups, 0):
            return acc
        else:
            return acr_http__merge_dups_loop(acc, dups, map_keys(dups))
    else:
        crlf = string_find(raw, "\r\n", pos)
        eol = (crlf if (crlf >= 0) else n)
        next_pos = (al_wrap((crlf + 2)) if (crlf >= 0) else n)
        if al_num_eq(eol, pos):
            return acr_http__parse_headers_loop(raw, next_pos, n, acc, dups, ndups, strict)
        else:
            colon = bytes_find_byte(raw, pos, 58)
            if (al_truthy(strict) and
                ((colon < 0) or
                    (colon >= eol) or
                    (not al_truthy(acr_http__token_range_p(raw, pos, colon))) or
                    (not al_truthy(acr_http__no_ctl_loop(raw, al_wrap((colon + 1)), eol))))):
                return None
            elif ((colon < 0) or (colon >= eol)):
                return acr_http__parse_headers_loop(raw, next_pos, n, acc, dups, ndups, strict)
            else:
                klo = (pos if al_truthy(strict) else acr_http__trim_left_idx(raw, pos, colon))
                khi = (colon if al_truthy(strict) else acr_http__trim_right_idx(raw, klo, colon))
                if (khi <= klo):
                    return acr_http__parse_headers_loop(raw, next_pos, n, acc, dups, ndups, strict)
                else:
                    k = acr_http__intern_header_name(raw, klo, khi)
                    vlo = acr_http__trim_left_idx(raw, al_wrap((colon + 1)), eol)
                    vhi = acr_http__trim_right_idx(raw, vlo, eol)
                    v = (al_sub(raw, vlo, vhi) if (vlo < vhi) else "")
                    if (k in acc):
                        return acr_http__parse_headers_loop(raw, next_pos, n, acc, map_put(dups, k, cons(v, (dups.get(k) if (k in dups) else None))), al_wrap((ndups + 1)), strict)
                    else:
                        return acr_http__parse_headers_loop(raw, next_pos, n, map_put(acc, k, v), dups, ndups, strict)

# Returns a canonical static method string when raw[lo..hi) matches a common HTTP method.
# local
def acr_http__intern_method(raw: str, lo: int, hi: int) -> str:
    n = al_wrap((hi - lo))
    if (al_num_eq(n, 3) and al_truthy(string_eq_at(raw, lo, "GET"))):
        return "GET"
    elif (al_num_eq(n, 4) and al_truthy(string_eq_at(raw, lo, "POST"))):
        return "POST"
    elif (al_num_eq(n, 4) and al_truthy(string_eq_at(raw, lo, "HEAD"))):
        return "HEAD"
    elif (al_num_eq(n, 3) and al_truthy(string_eq_at(raw, lo, "PUT"))):
        return "PUT"
    elif (al_num_eq(n, 6) and al_truthy(string_eq_at(raw, lo, "DELETE"))):
        return "DELETE"
    else:
        return al_sub(raw, lo, hi)

# Returns a canonical static HTTP version string when raw[lo..hi) matches HTTP/1.1 or HTTP/1.0.
# local
def acr_http__intern_version(raw: str, lo: int, hi: int) -> str:
    n = al_wrap((hi - lo))
    if (al_num_eq(n, 8) and al_truthy(string_eq_at(raw, lo, "HTTP/1.1"))):
        return "HTTP/1.1"
    elif (al_num_eq(n, 8) and al_truthy(string_eq_at(raw, lo, "HTTP/1.0"))):
        return "HTTP/1.0"
    else:
        return al_sub(raw, lo, hi)

# Returns t if raw[lo..hi) is "HTTP/1." followed by a single minor-version digit.
# local
def acr_http__http1_version_range_p(raw: str, lo: int, hi: int) -> bool:
    return (
        (
            (lambda d: (al_bool((d >= 48)) and al_bool((d <= 57))))(al_at(raw, al_wrap((lo + 7))))
            if al_truthy(string_eq_at(raw, lo, "HTTP/1."))
            else None
        )
        if al_num_eq(al_wrap((hi - lo)), 8)
        else None
    )

# Parses an HTTP/1.1 request line from raw[0..n) into #('ok method path query version) or
# #('err detail "" "" ""), requiring a token method, a target without SP or control bytes, and HTTP/1.x.
# local
def acr_http__parse_request_line_range(raw: str, n: int) -> AcrHttp__ReqLine:
    sp1 = bytes_find_byte(raw, 0, 32)
    if ((sp1 <= 0) or (sp1 >= n)):
        return [sym("err"), "bad request line", "", "", ""]
    else:
        sp2 = bytes_find_byte(raw, al_wrap((sp1 + 1)), 32)
        if ((sp2 <= al_wrap((sp1 + 1))) or (al_wrap((sp2 + 1)) >= n)):
            return [sym("err"), "bad request line", "", "", ""]
        else:
            tlo = al_wrap((sp1 + 1))
            if (not (al_truthy(acr_http__token_range_p(raw, 0, sp1)) and
                al_truthy(acr_http__atom_loop(raw, tlo, sp2)) and
                al_truthy(acr_http__http1_version_range_p(raw, al_wrap((sp2 + 1)), n)))):
                return [sym("err"), "bad request line", "", "", ""]
            else:
                method = acr_http__intern_method(raw, 0, sp1)
                qidx = bytes_find_byte(raw, tlo, 63)
                has_q = (al_bool((qidx >= tlo)) and al_bool((qidx < sp2)))
                path = (al_sub(raw, tlo, qidx) if al_truthy(has_q) else al_sub(raw, tlo, sp2))
                query = (al_sub(raw, al_wrap((qidx + 1)), sp2) if al_truthy(has_q) else "")
                version = acr_http__intern_version(raw, al_wrap((sp2 + 1)), n)
                return [sym("ok"), method, path, query, version]

# Parses an HTTP/1.1 status line into #('ok version status reason) or #('err detail 0 "").
# local
def acr_http__parse_status_line(line: str) -> AcrHttp__StatusLine:
    n = al_len(line)
    sp1 = bytes_find_byte(line, 0, 32)
    if (sp1 <= 0):
        return [sym("err"), "bad status line", 0, ""]
    else:
        version = al_sub(line, 0, sp1)
        sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32)
        code_str = (al_sub(line, al_wrap((sp1 + 1)), sp2) if (sp2 >= 0) else al_sub(line, al_wrap((sp1 + 1)), n))
        reason = (al_sub(line, al_wrap((sp2 + 1)), n) if ((sp2 >= 0) and (al_wrap((sp2 + 1)) < n)) else "")
        code = acr_http__parse_nonneg_int(code_str)
        if ((code < 100) or (code > 999)):
            return [sym("err"), "invalid status code", 0, ""]
        else:
            return [sym("ok"), version, code, reason]

# Scans comma-separated HTTP header tokens in val[pos..n) for an exact case-insensitive match to target-lower.
# local
def acr_http__header_has_token_ci_loop(val: str, pos: int, n: int, target_lower: str) -> bool:
    if (pos >= n):
        return None
    else:
        comma = bytes_find_byte(val, pos, 44)
        seg_end = (comma if (comma >= 0) else n)
        lo = acr_http__trim_left_idx(val, pos, seg_end)
        hi = acr_http__trim_right_idx(val, lo, seg_end)
        if al_truthy(acr_http__eq_ci_slice_p(val, lo, hi, target_lower)):
            return True
        elif (comma < 0):
            return None
        else:
            return acr_http__header_has_token_ci_loop(val, al_wrap((comma + 1)), n, target_lower)

# Returns t if comma-separated HTTP header value val contains exact token target-lower (case-insensitive).
# local
def acr_http__header_has_token_ci_p(val: str, target_lower: str) -> bool:
    return acr_http__header_has_token_ci_loop(val, 0, al_len(val), target_lower)

# Determines whether an HTTP connection should be kept alive given version and lowercased headers.
# local
def acr_http__should_keep_alive_p(version: str, headers: dict[str, str]) -> bool:
    conn = (headers.get("connection") if ("connection" in headers) else "")
    if al_num_eq(al_len(conn), 0):
        return al_bool((not al_equal(version, "HTTP/1.0")))
    elif (al_equal(conn, "keep-alive") or al_equal(conn, "Keep-Alive")):
        return True
    elif (al_equal(conn, "close") or al_equal(conn, "Close")):
        return None
    elif al_truthy(acr_http__header_has_token_ci_p(conn, "close")):
        return None
    elif al_equal(version, "HTTP/1.0"):
        return acr_http__header_has_token_ci_p(conn, "keep-alive")
    else:
        return True

# Reads bytes from fd until "\r\n\r\n" is found (bounded by max-bytes), returning
# #('ok header-block rest-buf) or #(err-tag detail "").
# local
# !caps: !io
def acr_http__read_header_block(fd: int, buf: str, max_bytes: int, timeout_ms: int, scan_from: int) -> AcrHttp__RdRes:
    blen = al_len(buf)
    if al_num_eq(blen, 0):
        rem = al_wrap((max_bytes + 4))
        want = (rem if (rem < 4096) else 4096)
        chunk = net.acr_tcp_read_opt(fd, want, timeout_ms)
        if (chunk is None):
            return [sym("timeout"), "header read timeout", ""]
        elif al_num_eq(al_len(chunk), 0):
            return [sym("eof"), "clean eof", ""]
        else:
            return acr_http__read_header_block(fd, chunk, max_bytes, timeout_ms, 0)
    else:
        idx = string_find(buf, "\r\n\r\n", scan_from)
        if (idx >= 0):
            if (idx > max_bytes):
                return [sym("too-large"), "header too large", ""]
            else:
                after = al_wrap((idx + 4))
                return [sym("ok"), al_sub(buf, 0, idx), ("" if al_num_eq(after, blen) else al_sub(buf, after, blen))]
        elif (blen >= al_wrap((max_bytes + 4))):
            return [sym("too-large"), "header too large", ""]
        else:
            rem = al_wrap((al_wrap((max_bytes + 4)) - blen))
            want = (rem if (rem < 4096) else 4096)
            chunk = net.acr_tcp_read_opt(fd, want, timeout_ms)
            if (chunk is None):
                return [sym("timeout"), "header read timeout", ""]
            elif al_num_eq(al_len(chunk), 0):
                return [sym("eof-partial"), "unexpected eof in headers", ""]
            else:
                next_buf = (buf + chunk)
                next_scan = (al_wrap((blen - 3)) if (blen > 3) else 0)
                return acr_http__read_header_block(fd, next_buf, max_bytes, timeout_ms, next_scan)

# Reads remaining bytes into reversed chunk list until exactly want bytes are collected.
# local
# !caps: !io
def acr_http__read_exact_loop(fd: int, want: int, got: int, timeout_ms: int, chunks: list[str]) -> AcrHttp__RdRes:
    if (got >= want):
        return [sym("ok"), bytes_concat(reverse(chunks)), ""]
    else:
        rem = al_wrap((want - got))
        ask = (rem if (rem < 16384) else 16384)
        chunk = net.acr_tcp_read_opt(fd, ask, timeout_ms)
        if ((chunk is None) or al_num_eq(al_len(chunk), 0)):
            return [sym("err"), "unexpected eof or timeout reading body", ""]
        else:
            return acr_http__read_exact_loop(fd, want, al_wrap((got + al_len(chunk))), timeout_ms, cons(chunk, chunks))

# Reads exactly want bytes starting from buf then fd, returning #('ok body rest-buf) or #('err detail "").
# local
# !caps: !io
def acr_http__read_exact_body(fd: int, buf: str, want: int, timeout_ms: int) -> AcrHttp__RdRes:
    blen = al_len(buf)
    if (want <= 0):
        return [sym("ok"), "", buf]
    elif (blen >= want):
        return [sym("ok"), al_sub(buf, 0, want), al_sub(buf, want, blen)]
    elif al_num_eq(blen, 0):
        return acr_http__read_exact_loop(fd, want, 0, timeout_ms, None)
    else:
        return acr_http__read_exact_loop(fd, want, blen, timeout_ms, [buf])

# Reads bytes until "\r\n" (bounded by max-line), returning #('ok line rest-buf) or #('err detail "").
# local
# !caps: !io
def acr_http__read_line_crlf(fd: int, buf: str, max_line: int, timeout_ms: int, scan_from: int) -> AcrHttp__RdRes:
    idx = string_find(buf, "\r\n", scan_from)
    if (idx >= 0):
        if (idx > max_line):
            return [sym("err"), "line too long", ""]
        else:
            return [sym("ok"), al_sub(buf, 0, idx), al_sub(buf, al_wrap((idx + 2)), al_len(buf))]
    else:
        blen = al_len(buf)
        if (blen >= al_wrap((max_line + 2))):
            return [sym("err"), "line too long", ""]
        else:
            rem = al_wrap((al_wrap((max_line + 2)) - blen))
            want = (rem if (rem < 1024) else 1024)
            chunk = net.acr_tcp_read_opt(fd, want, timeout_ms)
            if ((chunk is None) or al_num_eq(al_len(chunk), 0)):
                return [sym("err"), "unexpected eof or timeout reading line", ""]
            else:
                next_buf = (chunk if al_num_eq(blen, 0) else (buf + chunk))
                next_scan = (al_wrap((blen - 1)) if (blen > 1) else 0)
                return acr_http__read_line_crlf(fd, next_buf, max_line, timeout_ms, next_scan)

# Consumes trailing chunked headers until an empty CRLF line, returning #('ok "" rest-buf) or #('err detail "").
# Trailer lines holding control bytes (a bare CR or LF line end) are rejected so the trailer section
# cannot end at a different offset for a recipient that honors bare LF.
# local
# !caps: !io
def acr_http__consume_trailers(fd: int, buf: str, timeout_ms: int, max_lines: int) -> AcrHttp__RdRes:
    if (max_lines <= 0):
        return [sym("err"), "too many trailer lines", ""]
    else:
        lr = acr_http__read_line_crlf(fd, buf, 8192, timeout_ms, 0)
        if (not al_eq(al_at(lr, 0), sym("ok"))):
            return lr
        else:
            line = al_at(lr, 1)
            rest = al_at(lr, 2)
            if al_num_eq(al_len(line), 0):
                return [sym("ok"), "", rest]
            elif (not al_truthy(acr_http__no_ctl_loop(line, 0, al_len(line)))):
                return [sym("err"), "invalid trailer line", ""]
            else:
                return acr_http__consume_trailers(fd, rest, timeout_ms, al_wrap((max_lines - 1)))

# Reads HTTP/1.1 chunked transfer-encoded body chunks, returning #('ok body rest-buf),
# #('body-too-large detail ""), or #('err detail ""). Checks 61-bit sum wrap before max-body - total.
# local
# !caps: !io
def acr_http__read_chunked_loop(fd: int, buf: str, max_body: int, timeout_ms: int, total: int, parts: list[str]) -> AcrHttp__RdRes:
    lr = acr_http__read_line_crlf(fd, buf, 1024, timeout_ms, 0)
    if (not al_eq(al_at(lr, 0), sym("ok"))):
        return lr
    else:
        sz_line = al_at(lr, 1)
        buf1 = al_at(lr, 2)
        sz = acr_http__parse_hex_int(sz_line)
        if (sz < 0):
            return [sym("err"), "invalid chunk size", ""]
        elif al_num_eq(sz, 0):
            tr = acr_http__consume_trailers(fd, buf1, timeout_ms, 64)
            if (not al_eq(al_at(tr, 0), sym("ok"))):
                return tr
            else:
                return [sym("ok"), bytes_concat(reverse(parts)), al_at(tr, 2)]
        elif (sz > al_wrap((1152921504606846975 - total))):
            return [sym("err"), "chunk size overflow", ""]
        elif (sz > al_wrap((max_body - total))):
            return [sym("body-too-large"), "chunked body too large", ""]
        else:
            br = acr_http__read_exact_body(fd, buf1, sz, timeout_ms)
            if (not al_eq(al_at(br, 0), sym("ok"))):
                return br
            else:
                chunk_data = al_at(br, 1)
                buf2 = al_at(br, 2)
                cr = acr_http__read_exact_body(fd, buf2, 2, timeout_ms)
                if (not al_eq(al_at(cr, 0), sym("ok"))):
                    return cr
                elif (not al_equal(al_at(cr, 1), "\r\n")):
                    return [sym("err"), "missing chunk CRLF", ""]
                else:
                    return acr_http__read_chunked_loop(fd, al_at(cr, 2), max_body, timeout_ms, al_wrap((total + sz)), cons(chunk_data, parts))

# Reads all remaining bytes from fd until clean EOF, bounded by max-body.
# local
# !caps: !io
def acr_http__read_until_eof_loop(fd: int, max_body: int, timeout_ms: int, total: int, chunks: list[str]) -> AcrHttp__RdRes:
    if (total >= max_body):
        return [sym("err"), "body too large", ""]
    else:
        rem = al_wrap((max_body - total))
        ask = (rem if (rem < 16384) else 16384)
        chunk = net.acr_tcp_read_opt(fd, ask, timeout_ms)
        if (chunk is None):
            return [sym("err"), "timeout reading body", ""]
        elif al_num_eq(al_len(chunk), 0):
            return [sym("ok"), bytes_concat(reverse(chunks)), ""]
        else:
            return acr_http__read_until_eof_loop(fd, max_body, timeout_ms, al_wrap((total + al_len(chunk))), cons(chunk, chunks))

# Builds an HTTP response map with :status, :headers, and :body fields.
def acr_http__acr_http_response[K, U, V](status: int, headers: dict[K, U] | None, body: str) -> dict[str, V]:
    return acr_http__hrec({
        sym(":status"): status,
        sym(":headers"): (headers if mapp(headers) else {}),
        sym(":body"): (body if stringp(body) else "")
    })

# Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8.
def acr_http__acr_http_json[V](status: int, body: str) -> dict[str, V]:
    return acr_http__acr_http_response(status, {"content-type": "application/json; charset=utf-8"}, body)

# Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8.
def acr_http__acr_http_text[V](status: int, body: str) -> dict[str, V]:
    return acr_http__acr_http_response(status, {"content-type": "text/plain; charset=utf-8"}, body)

# Strip CR/LF/NUL bytes from header names/values to prevent HTTP response splitting / CRLF injection.
# local
def acr_http__strip_crlf_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 13) or al_num_eq(c, 10) or al_num_eq(c, 0)):
            return acr_http__strip_crlf_loop(s, al_wrap((i + 1)), n, acc)
        else:
            return acr_http__strip_crlf_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(c), acc))

# Sanitize a header token or value string by removing any CR, LF, or NUL bytes (zero-copy when clean).
# bytes-find-byte takes (s start byte): each probe scans the whole string from index 0.
# local
def acr_http__sanitize_hdr_str(s: str) -> str:
    if ((bytes_find_byte(s, 0, 13) < 0) and
        (bytes_find_byte(s, 0, 10) < 0) and
        (bytes_find_byte(s, 0, 0) < 0)):
        return s
    else:
        return acr_http__strip_crlf_loop(s, 0, al_len(s), None)

# Serializes one reversed "Name: cookie" line per element of cookies (none for an empty list), because a
# cookie's Expires attribute holds a comma and repeated Set-Cookie fields cannot be joined.
# local
def acr_http__format_cookies_loop[C](ks: str, cookies0: C, acc: list[str]) -> list[str]:
    cookies = (sym("cs") if al_num_eq(0, 1) else cookies0)
    if pairp(cookies):
        return acr_http__format_cookies_loop(ks, tail(cookies), cons((ks + ": " + acr_http__sanitize_hdr_str(str(head(cookies))) + "\r\n"), acc))
    else:
        return acc

# Serializes a headers map into reversed "Name: Value\r\n" chunks, one line per cookie for a Set-Cookie list,
# and returns #(chunks has-cl has-conn has-te has-host). drop-cl / drop-te omit Content-Length /
# Transfer-Encoding fields (names compared OWS-trimmed) of a message whose framing the caller writes itself.
# local
def acr_http__format_headers_tracked[K, U](hdrs: dict[K, U], keys: list[K], acc: list[str], has_cl: bool, has_conn: bool, has_te: bool, has_host: bool, drop_cl: bool, drop_te: bool) -> AcrHttp__HdrState:
    if (keys is None):
        return [acc, has_cl, has_conn, has_te, has_host]
    else:
        k0 = head(keys)
        ks = acr_http__sanitize_hdr_str(str(k0))
        v = (sym("v") if al_num_eq(0, 1) else hdrs.get(k0))
        klen = al_len(ks)
        kt = acr_http__trim_ows(ks)
        ktlen = al_len(kt)
        if ((al_truthy(drop_cl) and
                al_num_eq(ktlen, 14) and
                al_truthy(acr_http__eq_ci_slice_p(kt, 0, 14, "content-length"))) or
            (al_truthy(drop_te) and
                al_num_eq(ktlen, 17) and
                al_truthy(acr_http__eq_ci_slice_p(kt, 0, 17, "transfer-encoding")))):
            return acr_http__format_headers_tracked(hdrs, tail(keys), acc, has_cl, has_conn, has_te, has_host, drop_cl, drop_te)
        else:
            lines = (
                acr_http__format_cookies_loop(ks, v, acc)
                if (al_num_eq(klen, 10) and
                    al_truthy(acr_http__eq_ci_slice_p(ks, 0, 10, "set-cookie")) and
                    ((v is None) or pairp(v)))
                else cons((ks + ": " + acr_http__sanitize_hdr_str(str(v)) + "\r\n"), acc)
            )
            return acr_http__format_headers_tracked(hdrs, tail(keys), lines, (
                has_cl
                if al_truthy(has_cl)
                else (acr_http__eq_ci_slice_p(ks, 0, 14, "content-length") if al_num_eq(klen, 14) else None)
            ), (
                has_conn
                if al_truthy(has_conn)
                else (acr_http__eq_ci_slice_p(ks, 0, 10, "connection") if al_num_eq(klen, 10) else None)
            ), (
                has_te
                if al_truthy(has_te)
                else (acr_http__eq_ci_slice_p(ks, 0, 17, "transfer-encoding") if al_num_eq(klen, 17) else None)
            ), (
                has_host
                if al_truthy(has_host)
                else (acr_http__eq_ci_slice_p(ks, 0, 4, "host") if al_num_eq(klen, 4) else None)
            ), drop_cl, drop_te)

# Returns t if status forbids a response body and an implied Content-Length (1xx, 204, 304).
# local
def acr_http__status_no_body_p[A](status: A) -> bool:
    s = (sym("status") if al_num_eq(0, 1) else status)
    return (
        numberp(s) and
        (
            al_bool((not f64p(s))) and
            (
                (al_bool((s >= 100)) and al_bool((s < 200))) or
                (al_bool(al_num_eq(s, 204)) or al_bool(al_num_eq(s, 304)))
            )
        )
    )

# Returns t if status is informational (1xx), which a client never takes as the final response to a request.
# local
def acr_http__status_interim_p[A](status: A) -> bool:
    s = (sym("status") if al_num_eq(0, 1) else status)
    return (numberp(s) and (al_bool((not f64p(s))) and (al_bool((s >= 100)) and al_bool((s < 200)))))

# Returns t if any header entry in hdrs specifies Connection containing exact token "close".
# local
def acr_http__headers_close_loop[K, U](hdrs: dict[K, U], keys: list[K]) -> bool:
    if (keys is None):
        return None
    else:
        k0 = head(keys)
        ks = acr_http__sanitize_hdr_str(str(k0))
        if (al_num_eq(al_len(ks), 10) and
            al_truthy(acr_http__eq_ci_slice_p(ks, 0, 10, "connection")) and
            al_truthy(acr_http__header_has_token_ci_p(acr_http__sanitize_hdr_str(str(hdrs.get(k0))), "close"))):
            return True
        else:
            return acr_http__headers_close_loop(hdrs, tail(keys))

# Returns t if headers map hdrs explicitly sets a Connection header with exact token "close".
# local
def acr_http__headers_closes_conn_p[K, U](hdrs: dict[K, U]) -> bool:
    return acr_http__headers_close_loop(hdrs, map_keys(hdrs))

# Returns t if response map resp explicitly sets a Connection header with exact token "close".
# local
def acr_http__resp_closes_conn_p[V](resp0: dict[str, V]) -> bool:
    resp = (sym("resp") if al_num_eq(0, 1) else resp0)
    if ((sym(":headers") in resp) and mapp(resp.get(sym(":headers")))):
        return acr_http__headers_closes_conn_p(resp.get(sym(":headers")))
    else:
        return None

# Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write. For HEAD
# requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
# carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
# response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
# local
# !caps: !io
def acr_http__write_http_response[V](fd: int, resp0: dict[str, V], keep_alive: bool, timeout_ms: int, head_p: bool) -> bool:
    resp = (sym("resp") if al_num_eq(0, 1) else resp0)
    status = (resp.get(sym(":status")) if (sym(":status") in resp) else 200)
    hdrs = (
        resp.get(sym(":headers"))
        if ((sym(":headers") in resp) and mapp(resp.get(sym(":headers"))))
        else {}
    )
    body0 = (resp.get(sym(":body")) if ((sym(":body") in resp) and stringp(resp.get(sym(":body")))) else "")
    no_body = acr_http__status_no_body_p(status)
    body = ("" if (al_truthy(head_p) or al_truthy(no_body)) else body0)
    cl_line = ("" if al_truthy(no_body) else ("content-length: " + str(al_len(body0)) + "\r\n"))
    status_line = acr_http__format_status_line(status)
    hlen = al_len(hdrs)
    conn_hdr = ("connection: keep-alive\r\n\r\n" if al_truthy(keep_alive) else "connection: close\r\n\r\n")
    wire = ((status_line + cl_line + conn_hdr + body) if al_num_eq(hlen, 0) else ((status_line + "content-type: " + acr_http__sanitize_hdr_str(str(hdrs.get("content-type"))) + "\r\n" + cl_line + conn_hdr + body) if (al_num_eq(hlen, 1) and ("content-type" in hdrs)) else (
        lambda keep_cl:
            (
                lambda ft:
                    (
                        lambda h1:
                            (
                                lambda has_cl:
                                    (
                                        lambda has_conn:
                                            (
                                                lambda has_te:
                                                    (
                                                        lambda h2:
                                                            (
                                                                lambda h3:
                                                                    (
                                                                        lambda parts:
                                                                            bytes_concat(reverse(parts))
                                                                    )((cons(body, cons("\r\n", h3)) if (al_len(body) > 0) else cons("\r\n", h3)))
                                                            )((
                                                                    h2
                                                                    if al_truthy(has_conn)
                                                                    else cons(("connection: keep-alive\r\n" if al_truthy(keep_alive) else "connection: close\r\n"), h2)
                                                                ))
                                                    )((h1 if (al_truthy(no_body) or al_truthy(has_cl) or al_truthy(has_te)) else cons(cl_line, h1)))
                                            )(al_at(ft, 3))
                                    )(al_at(ft, 2))
                            )(al_at(ft, 1))
                    )(al_at(ft, 0))
            )(acr_http__format_headers_tracked(hdrs, map_keys(hdrs), [status_line], None, None, None, None, al_bool((not al_truthy(keep_cl))), True))
    )((
            head_p
            if al_truthy(head_p)
            else (numberp(status) and (al_bool((not f64p(status))) and al_bool(al_num_eq(status, 304))))
        ))))
    nw = net.acr_tcp_write_opt(fd, wire, timeout_ms)
    return (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(wire))))

# Starts a chunked HTTP/1.1 or SSE response stream on req (or raw socket fd), writing headers immediately
# (handler Content-Length / Transfer-Encoding are replaced by chunked framing; a 1xx status never keeps the
# connection alive). Returns a stream handle map to pass to acr-http-stream-chunk and acr-http-stream-end.
# !caps: !io
def acr_http__acr_http_stream_start[A, K, U, V](req_or_fd: A, status: int, headers: dict[K, U] | None) -> dict[str, V]:
    rq = (sym("req") if al_num_eq(0, 1) else req_or_fd)
    is_req = mapp(rq)
    fd = (rq.get(sym(":fd")) if al_truthy(is_req) else rq)
    ka = (
        rq.get(sym(":keep-alive"))
        if (al_truthy(is_req) and
            (sym(":keep-alive") in rq) and
            (not al_truthy(acr_http__status_interim_p(status))))
        else None
    )
    tmo = (
        rq.get(sym(":write-timeout-ms"))
        if (al_truthy(is_req) and (sym(":write-timeout-ms") in rq))
        else 15000
    )
    hdrs = (headers if mapp(headers) else {})
    ka_eff = (al_bool((not al_truthy(acr_http__headers_closes_conn_p(hdrs)))) if al_truthy(ka) else None)
    status_line = acr_http__format_status_line(status)
    ft = acr_http__format_headers_tracked(hdrs, map_keys(hdrs), [status_line], None, None, None, None, True, True)
    h1 = al_at(ft, 0)
    has_conn = al_at(ft, 2)
    h2 = cons("transfer-encoding: chunked\r\n", h1)
    h3 = (
        h2
        if al_truthy(has_conn)
        else cons(("connection: keep-alive\r\n" if al_truthy(ka_eff) else "connection: close\r\n"), h2)
    )
    wire = bytes_concat(reverse(cons("\r\n", h3)))
    nw = net.acr_tcp_write_opt(fd, wire, tmo)
    ok = (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(wire))))
    return acr_http__hrec({sym(":fd"): fd, sym(":keep-alive"): ka_eff, sym(":timeout-ms"): tmo, sym(":ok"): ok})

# Writes one HTTP/1.1 chunked transfer-encoding frame to stream handle st, returning t on success or nil on error.
# !caps: !io
def acr_http__acr_http_stream_chunk[V](st0: dict[str, V], data: str) -> bool:
    st = (sym("stream") if al_num_eq(0, 1) else st0)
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
            nw = net.acr_tcp_write_opt(fd, frame, tmo)
            return (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, al_len(frame))))

# Finalizes a chunked HTTP/1.1 stream by writing the terminating "0\r\n\r\n" chunk.
# Returns a streamed completion marker map so handlers can return it directly.
# !caps: !io
def acr_http__acr_http_stream_end[U, V](st0: dict[str, U]) -> dict[str, V]:
    st = (sym("stream") if al_num_eq(0, 1) else st0)
    if (not al_truthy(st.get(sym(":ok")))):
        return acr_http__hrec({sym(":streamed"): True, sym(":keep-alive"): None, sym(":ok"): None})
    else:
        fd = st.get(sym(":fd"))
        tmo = st.get(sym(":timeout-ms"))
        nw = net.acr_tcp_write_opt(fd, "0\r\n\r\n", tmo)
        ok = (al_bool((not (nw is None))) and al_bool(al_num_eq(nw, 5)))
        return acr_http__hrec({
            sym(":streamed"): True,
            sym(":keep-alive"): (st.get(sym(":keep-alive")) if al_truthy(ok) else None),
            sym(":ok"): ok
        })

# Checks whether route method matches request method ("*" matches any method).
# local
def acr_http__route_method_ok_p(route_method: str, req_method: str) -> bool:
    return (al_equal(route_method, "*") or al_equal(route_method, req_method))

# Dispatches req against routes list: supports (list 'prefix method prefix handler)
# and (list method pattern handler) where trailing "*" denotes a prefix route.
# local
# !caps: (!io !actors !dyn)
def acr_http__router_dispatch_loop[R, V, W](routes: list[R], req: dict[str, V], method: str, path: str) -> dict[str, W]:
    if (routes is None):
        return acr_http__acr_http_text(404, "Not Found")
    else:
        r0 = (sym("route") if al_num_eq(0, 1) else head(routes))
        if (pairp(r0) and al_eq(head(r0), sym("prefix"))):
            rm = nth(1, r0)
            rp = nth(2, r0)
            rfn = nth(3, r0)
            if (al_truthy(acr_http__route_method_ok_p(rm, method)) and
                al_truthy(acr_http__starts_with_p(path, rp))):
                return rfn(req)
            else:
                return acr_http__router_dispatch_loop(tail(routes), req, method, path)
        elif pairp(r0):
            rm = nth(0, r0)
            rp = nth(1, r0)
            rfn = nth(2, r0)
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
def acr_http__acr_http_router[R, V, W](routes: list[R]) -> Callable[[dict[str, V]], dict[str, W]]:
    return (lambda req: (
        lambda rq:
            acr_http__router_dispatch_loop(routes, req, rq.get(sym(":method")), rq.get(sym(":path")))
    )((sym("req") if al_num_eq(0, 1) else req)))

# Parses one complete HTTP/1.1 request from fd + leftover buf, returning #('ok "" req next-buf)
# or #(err-tag detail nil ""). The request head is validated strictly (CRLF-only framing, no NUL,
# token field names, no obs-fold) before any framing decision is taken from its fields.
# local
# !caps: !io
def acr_http__read_http_request[V](fd: int, buf: str, cfg: dict[str, int]) -> tuple[str, str, dict[str, V] | None, str]:
    max_hdr = cfg.get(sym(":max-header-bytes"))
    max_body = cfg.get(sym(":max-body-bytes"))
    rd_tmo = cfg.get(sym(":read-timeout-ms"))
    wr_tmo = cfg.get(sym(":write-timeout-ms"))
    hr = acr_http__read_header_block(fd, buf, max_hdr, rd_tmo, 0)
    if (not al_eq(al_at(hr, 0), sym("ok"))):
        return [al_at(hr, 0), al_at(hr, 1), None, ""]
    else:
        hdr_block = al_at(hr, 1)
        rest0 = al_at(hr, 2)
        hblen = al_len(hdr_block)
        first_crlf = string_find(hdr_block, "\r\n", 0)
        rline_end = (first_crlf if (first_crlf >= 0) else hblen)
        hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else hblen)
        rl = (
            acr_http__parse_request_line_range(hdr_block, rline_end)
            if al_truthy(acr_http__head_framing_ok_p(hdr_block))
            else [sym("err"), "invalid header framing", "", "", ""]
        )
        headers = (
            acr_http__parse_headers_loop(hdr_block, hdr_start, hblen, {}, {}, 0, True)
            if al_eq(al_at(rl, 0), sym("ok"))
            else None
        )
        if (not al_eq(al_at(rl, 0), sym("ok"))):
            return [sym("bad-request"), al_at(rl, 1), None, ""]
        elif (headers is None):
            return [sym("bad-request"), "invalid header field", None, ""]
        else:
            method = al_at(rl, 1)
            path = al_at(rl, 2)
            query = al_at(rl, 3)
            version = al_at(rl, 4)
            ka = acr_http__should_keep_alive_p(version, headers)
            has_te = al_bool(("transfer-encoding" in headers))
            te = (headers.get("transfer-encoding") if al_truthy(has_te) else "")
            has_cl = al_bool(("content-length" in headers))
            if (al_truthy(has_te) and al_truthy(has_cl)):
                return [sym("bad-request"), "conflicting transfer-encoding and content-length", None, ""]
            elif al_truthy(has_te):
                if (not al_equal(acr_http__ascii_lower(acr_http__trim_ows(te)), "chunked")):
                    return [sym("bad-request"), "unsupported transfer-encoding", None, ""]
                else:
                    br = acr_http__read_chunked_loop(fd, rest0, max_body, rd_tmo, 0, None)
                    if al_eq(al_at(br, 0), sym("body-too-large")):
                        return [sym("body-too-large"), al_at(br, 1), None, ""]
                    elif (not al_eq(al_at(br, 0), sym("ok"))):
                        return [sym("bad-request"), al_at(br, 1), None, ""]
                    else:
                        return [
                            sym("ok"),
                            "",
                            acr_http__hrec({
                                sym(":method"): method,
                                sym(":path"): path,
                                sym(":query"): query,
                                sym(":version"): version,
                                sym(":headers"): headers,
                                sym(":body"): al_at(br, 1),
                                sym(":fd"): fd,
                                sym(":keep-alive"): ka,
                                sym(":write-timeout-ms"): wr_tmo
                            }),
                            al_at(br, 2)
                        ]
            elif al_truthy(has_cl):
                cl = acr_http__parse_nonneg_int(headers.get("content-length"))
                if (cl < 0):
                    return [sym("bad-request"), "invalid content-length", None, ""]
                elif (cl > max_body):
                    return [sym("body-too-large"), "body too large", None, ""]
                else:
                    br = acr_http__read_exact_body(fd, rest0, cl, rd_tmo)
                    if (not al_eq(al_at(br, 0), sym("ok"))):
                        return [sym("bad-request"), al_at(br, 1), None, ""]
                    else:
                        return [
                            sym("ok"),
                            "",
                            acr_http__hrec({
                                sym(":method"): method,
                                sym(":path"): path,
                                sym(":query"): query,
                                sym(":version"): version,
                                sym(":headers"): headers,
                                sym(":body"): al_at(br, 1),
                                sym(":fd"): fd,
                                sym(":keep-alive"): ka,
                                sym(":write-timeout-ms"): wr_tmo
                            }),
                            al_at(br, 2)
                        ]
            else:
                return [
                    sym("ok"),
                    "",
                    acr_http__hrec({
                        sym(":method"): method,
                        sym(":path"): path,
                        sym(":query"): query,
                        sym(":version"): version,
                        sym(":headers"): headers,
                        sym(":body"): "",
                        sym(":fd"): fd,
                        sym(":keep-alive"): ka,
                        sym(":write-timeout-ms"): wr_tmo
                    }),
                    rest0
                ]

# Serves sequential HTTP/1.1 keep-alive requests on one accepted TCP connection. A 1xx handler response
# ends it, or the peer would take the answer to its next pipelined request as this one's final response.
# local
# !caps: (!io !actors !dyn)
def acr_http__conn_serve_loop[V, W](fd: int, buf: str, handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], rem_reqs: int) -> str:
    if (rem_reqs <= 0):
        return sym("max-requests")
    else:
        rr = acr_http__read_http_request(fd, buf, cfg)
        req0 = al_at(rr, 2)
        if ((not al_eq(al_at(rr, 0), sym("ok"))) or (req0 is None)):
            tag = al_at(rr, 0)
            wr_tmo = cfg.get(sym(":write-timeout-ms"))
            if al_eq(tag, sym("too-large")):
                acr_http__write_http_response(fd, acr_http__acr_http_text(431, "Request Header Fields Too Large"), None, wr_tmo, None)
            elif al_eq(tag, sym("body-too-large")):
                acr_http__write_http_response(fd, acr_http__acr_http_text(413, "Content Too Large"), None, wr_tmo, None)
            elif al_eq(tag, sym("bad-request")):
                acr_http__write_http_response(fd, acr_http__acr_http_text(400, "Bad Request"), None, wr_tmo, None)
            else:
                None
            return tag
        else:
            req1 = (sym("req") if al_num_eq(0, 1) else req0)
            next_buf = al_at(rr, 3)
            ka = (al_bool((rem_reqs > 1)) if al_truthy(req1.get(sym(":keep-alive"))) else None)
            req = (req1 if al_eq(req1.get(sym(":keep-alive")), ka) else map_put(req1, sym(":keep-alive"), ka))
            wr_tmo = cfg.get(sym(":write-timeout-ms"))
            head_p = al_equal(req.get(sym(":method")), "HEAD")
            resp = (sym("resp") if al_num_eq(0, 1) else handler(req))
            if (mapp(resp) and al_truthy(resp.get(sym(":streamed")))):
                if (al_truthy(ka) and al_truthy(resp.get(sym(":keep-alive")))):
                    return acr_http__conn_serve_loop(fd, next_buf, handler, cfg, al_wrap((rem_reqs - 1)))
                else:
                    return sym("stream-done")
            elif mapp(resp):
                ka2 = (
                    (
                        al_bool((not al_truthy(acr_http__status_interim_p(resp.get(sym(":status")))))) and
                        al_bool((not al_truthy(acr_http__resp_closes_conn_p(resp))))
                    )
                    if al_truthy(ka)
                    else None
                )
                wok = acr_http__write_http_response(fd, resp, ka2, wr_tmo, head_p)
                if (al_truthy(wok) and al_truthy(ka2)):
                    return acr_http__conn_serve_loop(fd, next_buf, handler, cfg, al_wrap((rem_reqs - 1)))
                else:
                    return sym("done")
            else:
                acr_http__write_http_response(fd, acr_http__acr_http_text(500, "Invalid Handler Response"), None, wr_tmo, None)
                return sym("bad-resp")

# Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting.
# local
# !caps: (!io !actors !dyn)
def acr_http__conn_actor[V, W](fd: int, handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], reaper: Pid) -> str:
    acr_http__conn_serve_loop(fd, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")))
    net.acr_tcp_close(fd)
    send(reaper, [sym("closed"), self()])
    return sym("ok")

# Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
# and immediately closes any client fd whose connection actor crashed before normal cleanup.
# local
# !caps: (!io !actors !dyn)
def acr_http__conn_reaper_loop[V, W](handler: Callable[[dict[str, V]], dict[str, W]], cfg: dict[str, int], reaper_self: Pid, active: dict[Pid, int]) -> str:
    msg = recv()
    if (numberp(msg) and (not f64p(msg))):
        cfd = msg
        cpid = spawn((lambda : acr_http__conn_actor(cfd, handler, cfg, reaper_self)), None)
        monitor(cpid)
        return acr_http__conn_reaper_loop(handler, cfg, reaper_self, map_put(active, cpid, cfd))
    elif (pairp(msg) and al_eq(head(msg), sym("accept"))):
        cfd = nth(1, msg)
        cpid = spawn((lambda : acr_http__conn_actor(cfd, handler, cfg, reaper_self)), None)
        monitor(cpid)
        return acr_http__conn_reaper_loop(handler, cfg, reaper_self, map_put(active, cpid, cfd))
    elif (pairp(msg) and al_eq(head(msg), sym("closed"))):
        cpid = nth(1, msg)
        next_active = (map_del(active, cpid) if (cpid in active) else active)
        return acr_http__conn_reaper_loop(handler, cfg, reaper_self, next_active)
    elif (pairp(msg) and al_eq(head(msg), sym("down"))):
        cpid = nth(1, msg)
        reason = nth(2, msg)
        if (cpid in active):
            if (not al_eq(reason, sym("normal"))):
                net.acr_tcp_close(active.get(cpid))
            return acr_http__conn_reaper_loop(handler, cfg, reaper_self, map_del(active, cpid))
        else:
            return acr_http__conn_reaper_loop(handler, cfg, reaper_self, active)
    elif (pairp(msg) and al_eq(head(msg), sym("stop"))):
        send(nth(1, msg), [sym("reaper-stopped"), reaper_self])
        return sym("stopped")
    else:
        return acr_http__conn_reaper_loop(handler, cfg, reaper_self, active)

# Supervised TCP accept loop forwarding each accepted client fd to the connection reaper.
# local
# !caps: (!io !actors)
def acr_http__accept_loop_actor(lfd: int, reaper: Pid, poll_ms: int) -> str:
    cfd = net.acr_tcp_accept_opt(lfd, poll_ms)
    if (not (cfd is None)):
        send(reaper, cfd)
    return acr_http__accept_loop_actor(lfd, reaper, poll_ms)

# Binds, supervises and wires the server actors for acr-http-start, returning the handle map or nil.
# local
# !caps: (!io !actors !dyn)
def acr_http__http_start_impl[U, V, W, X](port: int, handler: Callable[[dict[str, V]], dict[str, W]], opts: dict[str, U] | None) -> dict[str, X] | None:
    lp = net.acr_tcp_listen_opt(port)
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
        reaper = spawn((lambda : acr_http__conn_reaper_loop(handler, cfg, self(), {})), None)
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
        return acr_http__hrec({sym(":lfd"): lfd, sym(":port"): bound_port, sym(":sup"): sup_pid, sym(":reaper"): reaper})

# Starts a supervised green-actor HTTP/1.1 server on port (0 for ephemeral 127.0.0.1 port) with opts map.
# Returns a server handle map on success, or nil if binding fails (gradual result, like acr_net's compat API).
# !caps: (!io !actors !dyn)
def acr_http__acr_http_start[U, V, W, R](port: int, handler: Callable[[dict[str, V]], dict[str, W]], opts: dict[str, U] | None) -> R:
    srv = (sym("server") if al_num_eq(0, 1) else acr_http__http_start_impl(port, handler, opts))
    return srv

# Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map.
# !caps: (!io !actors !dyn)
def acr_http__acr_http_listen[V, W, R](port: int, handler: Callable[[dict[str, V]], dict[str, W]]) -> R:
    return acr_http__acr_http_start(port, handler, {})

# Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options.
# !caps: (!io !actors !dyn)
def acr_http__acr_http_serve[V, W, R](port: int, handler: Callable[[dict[str, V]], dict[str, W]]) -> R:
    return acr_http__acr_http_start(port, handler, {})

# Returns the bound TCP port number of a running HTTP server handle.
def acr_http__acr_http_port[V](handle: dict[str, V]) -> int:
    h = (sym("handle") if al_num_eq(0, 1) else handle)
    return h.get(sym(":port"))

# Cleanly stops a running HTTP server: shuts down supervisor, closes listener socket, and stops reaper.
# !caps: (!io !actors)
def acr_http__acr_http_stop[V](handle0: dict[str, V]) -> bool:
    handle = (sym("handle") if al_num_eq(0, 1) else handle0)
    sup_pid = handle.get(sym(":sup"))
    lfd = handle.get(sym(":lfd"))
    reaper = handle.get(sym(":reaper"))
    me = self()
    send(sup_pid, [sym("stop"), me])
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

# Reads a final response body from buf then fd: none for HEAD/101/204/304, else chunked, Content-Length,
# or until EOF. Returns #(ok body rest) or #(err msg "").
# local
# !caps: !io
def acr_http__read_response_body(fd: int, method: str, status: int, headers: dict[str, str], buf: str, timeout_ms: int) -> tuple[str, str, str]:
    te = (headers.get("transfer-encoding") if ("transfer-encoding" in headers) else "")
    if (al_equal(method, "HEAD") or
        al_num_eq(status, 101) or
        al_num_eq(status, 204) or
        al_num_eq(status, 304)):
        return [sym("ok"), "", buf]
    elif ((al_len(te) > 0) and al_truthy(acr_http__str_contains_ci(te, "chunked"))):
        return acr_http__read_chunked_loop(fd, buf, 16777216, timeout_ms, 0, None)
    elif ("content-length" in headers):
        cl = acr_http__parse_nonneg_int(headers.get("content-length"))
        if ((cl < 0) or (cl > 16777216)):
            return [sym("err"), "invalid content-length", ""]
        else:
            return acr_http__read_exact_body(fd, buf, cl, timeout_ms)
    elif (al_len(buf) > 0):
        return acr_http__read_until_eof_loop(fd, 16777216, timeout_ms, al_len(buf), [buf])
    else:
        return acr_http__read_until_eof_loop(fd, 16777216, timeout_ms, 0, None)

# Reads the final HTTP/1.1 response from buf then fd, skipping up to remaining 1xx interim responses (100,
# 103, ...) and keeping the bytes after each; 101 is final with no body. Returns the response map or nil.
# local
# !caps: !io
def acr_http__read_http_response[V](fd: int, method: str, timeout_ms: int, buf: str, remaining: int) -> dict[str, V] | None:
    hr = acr_http__read_header_block(fd, buf, 65536, timeout_ms, 0)
    if (not al_eq(al_at(hr, 0), sym("ok"))):
        return None
    else:
        hdr_block = al_at(hr, 1)
        rest0 = al_at(hr, 2)
        hblen = al_len(hdr_block)
        first_crlf = string_find(hdr_block, "\r\n", 0)
        sline = (al_sub(hdr_block, 0, first_crlf) if (first_crlf >= 0) else hdr_block)
        hdr_start = (al_wrap((first_crlf + 2)) if (first_crlf >= 0) else hblen)
        sl = acr_http__parse_status_line(sline)
        if (not al_eq(al_at(sl, 0), sym("ok"))):
            return None
        elif ((al_at(sl, 2) < 200) and (not al_num_eq(al_at(sl, 2), 101))):
            if (remaining > 0):
                return acr_http__read_http_response(fd, method, timeout_ms, rest0, al_wrap((remaining - 1)))
            else:
                return None
        else:
            status = al_at(sl, 2)
            headers0 = acr_http__parse_headers_loop(hdr_block, hdr_start, hblen, {}, {}, 0, None)
            headers = ({} if (headers0 is None) else headers0)
            br = acr_http__read_response_body(fd, method, status, headers, rest0, timeout_ms)
            if al_eq(al_at(br, 0), sym("ok")):
                return acr_http__hrec({
                    sym(":status"): status,
                    sym(":reason"): al_at(sl, 3),
                    sym(":version"): al_at(sl, 1),
                    sym(":headers"): headers,
                    sym(":body"): al_at(br, 1)
                })
            else:
                return None

# Validates the request target and performs the request for acr-http-request, returning the response or nil.
# local
# !caps: !io
def acr_http__http_request_impl[K, U, V](host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> dict[str, V] | None:
    req_path = (path if (stringp(path) and (al_len(path) > 0)) else "/")
    if (not (stringp(method) and
        al_truthy(acr_http__token_range_p(method, 0, al_len(method))) and
        al_truthy(acr_http__wire_atom_p(req_path)) and
        al_truthy(acr_http__wire_atom_p(host)))):
        return None
    else:
        return acr_http__acr_http_send_request(host, port, method, req_path, headers, body, timeout_ms)

# Performs an HTTP/1.1 request to host:port with method, path, headers map, body, and timeout-ms.
# Supports Content-Length and Transfer-Encoding: chunked responses; returns response map or nil
# (a gradual result, like acr_net's compat API, so callers keep using it without a nil check).
# Returns nil without connecting when method is not a token or path/host hold SP, CTL, or DEL bytes,
# so caller-supplied strings can never inject extra header lines or a second pipelined request.
# !caps: !io
def acr_http__acr_http_request[K, U, R](host: str, port: int, method: str, path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> R:
    resp = (
        sym("resp")
        if al_num_eq(0, 1)
        else acr_http__http_request_impl(host, port, method, path, headers, body, timeout_ms)
    )
    return resp

# Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
# local
# !caps: !io
def acr_http__acr_http_send_request[K, U, V](host: str, port: int, method: str, req_path: str, headers: dict[K, U] | None, body: str, timeout_ms: int) -> dict[str, V] | None:
    fd = net.acr_tcp_connect_opt(host, port, timeout_ms)
    if (fd is None):
        return None
    else:
        hdrs = (headers if mapp(headers) else {})
        req_body = (body if stringp(body) else "")
        req_line = (method + " " + req_path + " HTTP/1.1\r\n")
        ft = acr_http__format_headers_tracked(hdrs, map_keys(hdrs), [req_line], None, None, None, None, True, None)
        h1 = al_at(ft, 0)
        has_cl = al_at(ft, 1)
        has_conn = al_at(ft, 2)
        has_te = al_at(ft, 3)
        has_host = al_at(ft, 4)
        h2 = (h1 if al_truthy(has_host) else cons(("Host: " + host + ":" + str(port) + "\r\n"), h1))
        h3 = (h2 if al_truthy(has_conn) else cons("Connection: close\r\n", h2))
        h4 = (
            h3
            if (al_truthy(has_cl) or
                al_truthy(has_te) or
                (al_num_eq(al_len(req_body), 0) and (al_equal(method, "GET") or al_equal(method, "HEAD"))))
            else cons(("Content-Length: " + str(al_len(req_body)) + "\r\n"), h3)
        )
        parts = (cons(req_body, cons("\r\n", h4)) if (al_len(req_body) > 0) else cons("\r\n", h4))
        wire = bytes_concat(reverse(parts))
        nw = net.acr_tcp_write_opt(fd, wire, timeout_ms)
        if ((nw is None) or (not al_num_eq(nw, al_len(wire)))):
            net.acr_tcp_close(fd)
            return None
        else:
            resp = acr_http__read_http_response(fd, method, timeout_ms, "", 16)
            net.acr_tcp_close(fd)
            return resp

# Convenience HTTP/1.1 GET client returning response map or nil on error.
# !caps: !io
def acr_http__acr_http_get[R](host: str, port: int, path: str) -> R:
    return acr_http__acr_http_request(host, port, "GET", path, {}, "", 10000)

# Convenience HTTP/1.1 POST client returning response map or nil on error.
# !caps: !io
def acr_http__acr_http_post[K, U, R](host: str, port: int, path: str, headers: dict[K, U] | None, body: str) -> R:
    return acr_http__acr_http_request(host, port, "POST", path, headers, body, 10000)

