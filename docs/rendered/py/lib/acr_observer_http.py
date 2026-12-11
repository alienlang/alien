# [Alien pure view (python) | 21 fns, 1 structs | 0 effectful]
from __future__ import annotations
from dataclasses import dataclass
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_observer_http

# export: queryparamres, qpmissing, qpfound, qpduplicate, parse-nonneg-i64, parse-pos-i64, const-time-eq-p, origin-loopback-syntax-p, allowed-origin-p, host-header-ok-p, parse-unique-query-param, json-escape-str, json-str, html-escape-str, bytes-to-hex

# Result of parsing a unique HTTP query parameter (distinguishing missing, found, and duplicate).
@dataclass(frozen=True)
class AcrObserverHttp__QpMissing:
    pass

@dataclass(frozen=True)
class AcrObserverHttp__QpFound:
    val: str

@dataclass(frozen=True)
class AcrObserverHttp__QpDuplicate:
    pass

AcrObserverHttp__QueryParamRes = AcrObserverHttp__QpMissing | AcrObserverHttp__QpFound | AcrObserverHttp__QpDuplicate

# Convert a 4-bit nibble 0..15 into its lowercase hexadecimal ASCII character.
# local
def acr_observer_http__hex_digit(n: int) -> str:
    return bytes_byte((al_wrap((48 + n)) if (n < 10) else al_wrap((87 + n))))

# Escape a single byte according to RFC 8259 JSON string rules.
# local
def acr_observer_http__json_escape_byte(b: int) -> str:
    if al_num_eq(b, 34):
        return "\\\""
    elif al_num_eq(b, 92):
        return "\\\\"
    elif al_num_eq(b, 8):
        return "\\b"
    elif al_num_eq(b, 12):
        return "\\f"
    elif al_num_eq(b, 10):
        return "\\n"
    elif al_num_eq(b, 13):
        return "\\r"
    elif al_num_eq(b, 9):
        return "\\t"
    elif (b < 32):
        return ("\\u00" + acr_observer_http__hex_digit((b >> 4)) + acr_observer_http__hex_digit((b & 15)))
    else:
        return bytes_byte(b)

# Tail-recursively escape bytes of s for RFC 8259 JSON string output.
# local
def acr_observer_http__json_escape_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        return acr_observer_http__json_escape_loop(s, al_wrap((i + 1)), n, cons(acr_observer_http__json_escape_byte(al_at(s, i)), acc))

# Escape string s for safe embedding inside double-quoted RFC 8259 JSON strings.
def acr_observer_http__json_escape_str(s: str) -> str:
    return acr_observer_http__json_escape_loop(s, 0, al_len(s), None)

# Wrap string s in double quotes with full RFC 8259 JSON escaping.
def acr_observer_http__json_str(s: str) -> str:
    return ("\"" + acr_observer_http__json_escape_str(s) + "\"")

# Escape a single byte for safe HTML text and attribute rendering (XSS prevention).
# local
def acr_observer_http__html_escape_byte(b: int) -> str:
    if al_num_eq(b, 38):
        return "&amp;"
    elif al_num_eq(b, 60):
        return "&lt;"
    elif al_num_eq(b, 62):
        return "&gt;"
    elif al_num_eq(b, 34):
        return "&quot;"
    elif al_num_eq(b, 39):
        return "&#39;"
    else:
        return bytes_byte(b)

# Tail-recursively escape bytes of s for HTML XSS safety.
# local
def acr_observer_http__html_escape_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        return acr_observer_http__html_escape_loop(s, al_wrap((i + 1)), n, cons(acr_observer_http__html_escape_byte(al_at(s, i)), acc))

# Escape HTML metacharacters (&, <, >, ", ') to prevent XSS injection.
def acr_observer_http__html_escape_str(s: str) -> str:
    return acr_observer_http__html_escape_loop(s, 0, al_len(s), None)

# Encode raw binary bytes as a lowercase hexadecimal string.
# local
def acr_observer_http__bytes_to_hex_loop(b: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        v = al_at(b, i)
        return acr_observer_http__bytes_to_hex_loop(b, al_wrap((i + 1)), n, cons(acr_observer_http__hex_digit((v & 15)), cons(acr_observer_http__hex_digit((v >> 4)), acc)))

# Encode raw bytes as lowercase hexadecimal (two characters per byte, high nibble first).
def acr_observer_http__bytes_to_hex(b: str) -> str:
    return acr_observer_http__bytes_to_hex_loop(b, 0, al_len(b), None)

# Constant-time byte comparison loop accumulating XOR differences across all bytes.
# local
def acr_observer_http__const_time_eq_loop(a: str, b: str, i: int, n: int, diff: int) -> bool:
    if (i >= n):
        return al_bool(al_num_eq(diff, 0))
    else:
        return acr_observer_http__const_time_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))

# Constant-time equality check for non-empty secret tokens; returns nil if empty or length differs.
def acr_observer_http__const_time_eq_p(a: str, b: str) -> bool:
    na = al_len(a)
    nb = al_len(b)
    if ((na <= 0) or (not al_num_eq(na, nb))):
        return None
    else:
        return acr_observer_http__const_time_eq_loop(a, b, 0, na, 0)

# Parse a non-negative base-10 ASCII integer strictly within signed 61-bit fixnum (<= 2^60 - 1).
# Returns -1 on non-digit bytes or overflow (never wraps 2^61 + 1 to 1).
# local
def acr_observer_http__parse_nonneg_i64_loop(s: str, i: int, n: int, acc: int) -> int:
    if (i >= n):
        return acc
    else:
        c = al_at(s, i)
        if ((c < 48) or (c > 57)):
            return -1
        else:
            d = al_wrap((c - 48))
            if ((acc > 115292150460684697) or (al_num_eq(acc, 115292150460684697) and (d > 5))):
                return -1
            else:
                return acr_observer_http__parse_nonneg_i64_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + d)))

# Parse s as a non-negative 61-bit fixnum, returning -1 on empty, non-decimal, or overflow.
def acr_observer_http__parse_nonneg_i64(s: str) -> int:
    if (al_len(s) <= 0):
        return -1
    else:
        return acr_observer_http__parse_nonneg_i64_loop(s, 0, al_len(s), 0)

# Parse s as a strictly positive 61-bit fixnum (1 .. 2^60 - 1), returning -1 on invalid/overflow.
def acr_observer_http__parse_pos_i64(s: str) -> int:
    v = acr_observer_http__parse_nonneg_i64(s)
    if (v <= 0):
        return -1
    else:
        return v

# Validate that an Origin header (if non-empty) has valid loopback http:// syntax with port 1..65535.
def acr_observer_http__origin_loopback_syntax_p(origin: str) -> bool:
    n = al_len(origin)
    if al_num_eq(n, 0):
        return True
    else:
        port_str = (al_sub(origin, 17, n) if ((n > 17) and al_equal(al_sub(origin, 0, 17), "http://127.0.0.1:")) else (al_sub(origin, 17, n) if ((n > 17) and al_equal(al_sub(origin, 0, 17), "http://localhost:")) else (al_sub(origin, 13, n) if ((n > 13) and al_equal(al_sub(origin, 0, 13), "http://[::1]:")) else ("80" if (al_equal(origin, "http://127.0.0.1") or
            al_equal(origin, "http://localhost") or
            al_equal(origin, "http://[::1]")) else ""))))
        p = acr_observer_http__parse_pos_i64(port_str)
        return (al_bool((p >= 1)) and al_bool((p <= 65535)))

# Validate that an Origin header (if non-empty) exactly matches our bound loopback HTTP origin.
def acr_observer_http__allowed_origin_p(origin: str, http_port: int) -> bool:
    if al_num_eq(al_len(origin), 0):
        return True
    elif ((http_port <= 0) or (http_port > 65535)):
        return None
    else:
        pstr = str(http_port)
        return (
            al_equal(origin, ("http://127.0.0.1:" + pstr)) or
            (
                al_equal(origin, ("http://localhost:" + pstr)) or
                (
                    al_equal(origin, ("http://[::1]:" + pstr)) or
                    (
                        al_bool(al_num_eq(http_port, 80)) and
                        (
                            al_equal(origin, "http://127.0.0.1") or
                            (al_equal(origin, "http://localhost") or al_equal(origin, "http://[::1]"))
                        )
                    )
                )
            )
        )

# Accept a non-empty loopback Host (127.0.0.1, localhost, [::1], optional port 1..65535) so a
# DNS-rebinding page (Host: attacker.example) cannot read the dashboard, its kill token, or the JSON APIs.
# local
def acr_observer_http__loopback_host_p(host0: str) -> bool:
    host = string_downcase(host0)
    n = al_len(host)
    c = (9 if al_truthy(string_eq_at(host, 0, "127.0.0.1")) else (9 if al_truthy(string_eq_at(host, 0, "localhost")) else (5 if al_truthy(string_eq_at(host, 0, "[::1]")) else -1)))
    return (
        al_bool((c >= 0)) and
        (
            al_bool(al_num_eq(n, c)) or
            (
                al_bool(al_num_eq(al_at(host, c), 58)) and
                (
                    al_bool((acr_observer_http__parse_pos_i64(al_sub(host, al_wrap((c + 1)), n)) <= 65535)) and
                    al_bool((acr_observer_http__parse_pos_i64(al_sub(host, al_wrap((c + 1)), n)) > 0))
                )
            )
        )
    )

# Accept an absent Host field (HTTP/1.0, already gated by the HTTP parser) or a loopback one, and refuse
# an explicitly empty "Host:" value, which carries no authority the loopback check could vouch for.
def acr_observer_http__host_header_ok_p(present: bool, host: str) -> bool:
    return (
        True
        if (not al_truthy(present))
        else (acr_observer_http__loopback_host_p(host) if (al_len(host) > 0) else None)
    )

# Scan an entire HTTP query string for key, detecting missing, unique, or duplicate occurrences.
# local
def acr_observer_http__find_unique_query_param_loop(q: str, pos: int, qlen: int, key: str, klen: int, prefix: str, plen: int, found: bool, val: str) -> AcrObserverHttp__QueryParamRes:
    if (pos >= qlen):
        if al_truthy(found):
            return AcrObserverHttp__QpFound(val)
        else:
            return AcrObserverHttp__QpMissing()
    else:
        amp = string_find(q, "&", pos)
        seg_end = (amp if (amp >= 0) else qlen)
        seg_len = al_wrap((seg_end - pos))
        next_pos = (al_wrap((amp + 1)) if (amp >= 0) else qlen)
        is_kv = (al_bool((seg_len >= plen)) and al_equal(al_sub(q, pos, al_wrap((pos + plen))), prefix))
        is_bare = (al_bool(al_num_eq(seg_len, klen)) and al_equal(al_sub(q, pos, seg_end), key))
        if (al_truthy(is_kv) or al_truthy(is_bare)):
            if al_truthy(found):
                return AcrObserverHttp__QpDuplicate()
            else:
                return acr_observer_http__find_unique_query_param_loop(q, next_pos, qlen, key, klen, prefix, plen, True, (al_sub(q, al_wrap((pos + plen)), seg_end) if al_truthy(is_kv) else ""))
        else:
            return acr_observer_http__find_unique_query_param_loop(q, next_pos, qlen, key, klen, prefix, plen, found, val)

# Extract a unique query parameter value for key, returning QpDuplicate if repeated.
def acr_observer_http__parse_unique_query_param(q: str, key: str) -> AcrObserverHttp__QueryParamRes:
    prefix = (key + "=")
    return acr_observer_http__find_unique_query_param_loop(q, 0, al_len(q), key, al_len(key), prefix, al_len(prefix), None, "")

