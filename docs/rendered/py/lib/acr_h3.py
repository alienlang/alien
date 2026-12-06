# [Alien pure view (python) | 124 fns, 10 structs | 28 effectful]
# effects: spawn=6
from __future__ import annotations
from dataclasses import dataclass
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
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_h3

# export: h3frame, h3data, h3headers, h3settings, h3goaway, h3cancelpush, h3maxpushid, h3unknown, h3request, h3response, h3server, h3client, make-h3request, h3request-method, h3request-path, h3request-authority, h3request-headers, h3request-body, make-h3response, h3response-status, h3response-headers, h3response-body, h3client-conn, qpack-static-count, qpack-static-entry, qpack-encode-int, qpack-decode-int, qpack-encode-field-section, qpack-decode-field-section, h3-encode-frame, h3-encode-frames, h3-decode-frames, h3-header-get, h3-parse-request, h3-parse-response, h3-control-check, h3-control-check-client, h3-request-frame-check, h3-uni-check, acr-h3-start, acr-h3-start-opts, acr-h3-port, acr-h3-stop, acr-h3-connect, acr-h3-request, acr-h3-goaway, acr-h3-client-polling, acr-h3-close

import acr_quic as q

# Emit the continuation bytes of a prefix integer, 7 bits at a time.
# local
def acr_h3__qint_tail(v: int, acc: list[str]) -> str:
    if (v < 128):
        return bytes_concat(reverse(cons(bytes_byte(v), acc)))
    else:
        return acr_h3__qint_tail((v >> 7), cons(bytes_byte((128 | (v & 127))), acc))

# Encode v with an n-bit prefix; flags supplies the bits above the prefix in the first byte.
def acr_h3__qpack_encode_int(flags: int, n: int, v: int) -> str:
    maxp = al_wrap((al_wrap((1 << (n & 63))) - 1))
    if (v < maxp):
        return bytes_byte((flags | v))
    else:
        return (bytes_byte((flags | maxp)) + acr_h3__qint_tail(al_wrap((v - maxp)), None))

# Largest prefix integer accepted (2^53 - 1), far below the fixnum range so sums never wrap.
# local
def acr_h3__qint_max() -> int:
    return 9007199254740991

# Fold continuation bytes, rejecting a shift beyond 49 bits and any value above qint-max, so a
# hostile encoding can never wrap into a negative index or length.
# local
def acr_h3__qint_loop(s: str, off: int, acc: int, shift: int) -> tuple[int, int] | None:
    if ((off >= al_len(s)) or (shift > 49)):
        return None
    elif (al_at(s, off) < 128):
        v = al_wrap((acc + al_wrap((al_at(s, off) << (shift & 63)))))
        if ((v < 0) or (v > acr_h3__qint_max())):
            return None
        else:
            return cons(v, al_wrap((off + 1)))
    else:
        return acr_h3__qint_loop(s, al_wrap((off + 1)), al_wrap((acc + al_wrap(((al_at(s, off) & 127) << (shift & 63))))), al_wrap((shift + 7)))

# Decode an n-bit prefix integer at off as (value . next-offset), or nil when truncated/oversized.
def acr_h3__qpack_decode_int(s: str, off: int, n: int) -> tuple[int, int] | None:
    if ((off < 0) or (off >= al_len(s)) or (n < 1) or (n > 8)):
        return None
    else:
        maxp = al_wrap((al_wrap((1 << (n & 63))) - 1))
        v = (al_at(s, off) & maxp)
        if (v < maxp):
            return cons(v, al_wrap((off + 1)))
        else:
            return acr_h3__qint_loop(s, al_wrap((off + 1)), maxp, 0)

# Encode a raw (non-Huffman) string literal with an n-bit length prefix under flags.
# local
def acr_h3__qstr(flags: int, n: int, s: str) -> str:
    return (acr_h3__qpack_encode_int(flags, n, al_len(s)) + s)

# Decode a string literal whose H bit is bit n of the first byte; Huffman strings are rejected.
# local
def acr_h3__qstr_dec(s: str, off: int, n: int) -> tuple[str, int] | None:
    if ((off >= al_len(s)) or
        al_num_eq((al_at(s, off) & al_wrap((1 << (n & 63)))), al_wrap((1 << (n & 63))))):
        return None
    else:
        r = acr_h3__qpack_decode_int(s, off, n)
        if ((r is None) or (head(r) < 0) or (al_wrap((tail(r) + head(r))) > al_len(s))):
            return None
        else:
            return cons(al_sub(s, tail(r), al_wrap((tail(r) + head(r)))), al_wrap((tail(r) + head(r))))

# Static table names, indexed 0..98.
# local
def acr_h3__st_names() -> list[str]:
    return [
        ":authority",
        ":path",
        "age",
        "content-disposition",
        "content-length",
        "cookie",
        "date",
        "etag",
        "if-modified-since",
        "if-none-match",
        "last-modified",
        "link",
        "location",
        "referer",
        "set-cookie",
        ":method",
        ":method",
        ":method",
        ":method",
        ":method",
        ":method",
        ":method",
        ":scheme",
        ":scheme",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        "accept",
        "accept",
        "accept-encoding",
        "accept-ranges",
        "access-control-allow-headers",
        "access-control-allow-headers",
        "access-control-allow-origin",
        "cache-control",
        "cache-control",
        "cache-control",
        "cache-control",
        "cache-control",
        "cache-control",
        "content-encoding",
        "content-encoding",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "content-type",
        "range",
        "strict-transport-security",
        "strict-transport-security",
        "strict-transport-security",
        "vary",
        "vary",
        "x-content-type-options",
        "x-xss-protection",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        ":status",
        "accept-language",
        "access-control-allow-credentials",
        "access-control-allow-credentials",
        "access-control-allow-headers",
        "access-control-allow-methods",
        "access-control-allow-methods",
        "access-control-allow-methods",
        "access-control-expose-headers",
        "access-control-request-headers",
        "access-control-request-method",
        "access-control-request-method",
        "alt-svc",
        "authorization",
        "content-security-policy",
        "early-data",
        "expect-ct",
        "forwarded",
        "if-range",
        "origin",
        "purpose",
        "server",
        "timing-allow-origin",
        "upgrade-insecure-requests",
        "user-agent",
        "x-forwarded-for",
        "x-frame-options",
        "x-frame-options"
    ]

# Static table values, indexed 0..98.
# local
def acr_h3__st_values() -> list[str]:
    return [
        "",
        "/",
        "0",
        "",
        "0",
        "",
        "",
        "",
        "",
        "",
        "",
        "",
        "",
        "",
        "",
        "CONNECT",
        "DELETE",
        "GET",
        "HEAD",
        "OPTIONS",
        "POST",
        "PUT",
        "http",
        "https",
        "103",
        "200",
        "304",
        "404",
        "503",
        "*/*",
        "application/dns-message",
        "gzip, deflate, br",
        "bytes",
        "cache-control",
        "content-type",
        "*",
        "max-age=0",
        "max-age=2592000",
        "max-age=604800",
        "no-cache",
        "no-store",
        "public, max-age=31536000",
        "br",
        "gzip",
        "application/dns-message",
        "application/javascript",
        "application/json",
        "application/x-www-form-urlencoded",
        "image/gif",
        "image/jpeg",
        "image/png",
        "text/css",
        "text/html; charset=utf-8",
        "text/plain",
        "text/plain;charset=utf-8",
        "bytes=0-",
        "max-age=31536000",
        "max-age=31536000; includesubdomains",
        "max-age=31536000; includesubdomains; preload",
        "accept-encoding",
        "origin",
        "nosniff",
        "1; mode=block",
        "100",
        "204",
        "206",
        "302",
        "400",
        "403",
        "421",
        "425",
        "500",
        "",
        "FALSE",
        "TRUE",
        "*",
        "get",
        "get, post, options",
        "options",
        "content-length",
        "content-type",
        "get",
        "post",
        "clear",
        "",
        "script-src 'none'; object-src 'none'; base-uri 'none'",
        "1",
        "",
        "",
        "",
        "",
        "prefetch",
        "",
        "*",
        "1",
        "",
        "",
        "deny",
        "sameorigin"
    ]

# Number of static table entries.
def acr_h3__qpack_static_count() -> int:
    return 99

# Static table entry i as (name . value); i must be 0..98.
def acr_h3__qpack_static_entry(i: int) -> tuple[str, str]:
    return cons(al_at(acr_h3__st_names(), i), al_at(acr_h3__st_values(), i))

# Index of the first entry matching name (and value when want-value), or -1.
# local
def acr_h3__st_find(ns: list[str], vs: list[str], name: str, value: str, want_value: bool, i: int) -> int:
    if (i >= 99):
        return -1
    elif (al_equal(al_at(ns, i), name) and
        ((not al_truthy(want_value)) or al_equal(al_at(vs, i), value))):
        return i
    else:
        return acr_h3__st_find(ns, vs, name, value, want_value, al_wrap((i + 1)))

# Fast-path static QPACK encoding for the common HTTP/3 pseudo-headers, returning "" on miss.
# local
def acr_h3__enc_field_fast(name: str, value: str) -> str:
    if (al_equal(name, ":method") and al_equal(value, "GET")):
        return bytes_byte(209)
    elif (al_equal(name, ":method") and al_equal(value, "POST")):
        return bytes_byte(212)
    elif (al_equal(name, ":scheme") and al_equal(value, "https")):
        return bytes_byte(215)
    elif (al_equal(name, ":status") and al_equal(value, "200")):
        return bytes_byte(217)
    elif (al_equal(name, ":path") and al_equal(value, "/")):
        return bytes_byte(193)
    elif al_equal(name, ":path"):
        return (bytes_byte(81) + acr_h3__qstr(0, 7, value))
    elif (al_equal(name, ":authority") and (al_len(value) > 0)):
        return (bytes_byte(80) + acr_h3__qstr(0, 7, value))
    else:
        return ""

# Encode one field line: indexed (static) when exact, else literal with static name reference,
# else literal with literal name; values are never Huffman coded and N (never-index) stays clear.
# local
def acr_h3__enc_field(ns: list[str], vs: list[str], name: str, value: str) -> str:
    fast = acr_h3__enc_field_fast(name, value)
    if (al_len(fast) > 0):
        return fast
    else:
        exact = acr_h3__st_find(ns, vs, name, value, True, 0)
        if (exact >= 0):
            return acr_h3__qpack_encode_int(192, 6, exact)
        else:
            ni = acr_h3__st_find(ns, vs, name, "", None, 0)
            if (ni >= 0):
                return (acr_h3__qpack_encode_int(80, 4, ni) + acr_h3__qstr(0, 7, value))
            else:
                return (acr_h3__qstr(32, 3, name) + acr_h3__qstr(0, 7, value))

# Encode field lines in order.
# local
def acr_h3__enc_fields(ns: list[str], vs: list[str], fs: list[tuple[str, str]], acc: list[str]) -> str:
    if (fs is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_h3__enc_fields(ns, vs, tail(fs), cons(acr_h3__enc_field(ns, vs, head(head(fs)), tail(head(fs))), acc))

# Encode a field section: zero Required Insert Count and Delta Base prefix, then the field lines.
def acr_h3__qpack_encode_field_section(fields: list[tuple[str, str]]) -> str:
    return (bytes_byte(0) + bytes_byte(0) + acr_h3__enc_fields(acr_h3__st_names(), acr_h3__st_values(), fields, None))

# Decode one field line at off as ((name . value) . next), or nil for dynamic references or errors; the
# never-index N bit (0x20 of a name reference, 0x10 of a literal name) is accepted either way.
# local
def acr_h3__dec_field(ns: list[str], vs: list[str], s: str, off: int) -> tuple[tuple[str, str], int] | None:
    b = al_at(s, off)
    if al_num_eq((b & 192), 192):
        r = acr_h3__qpack_decode_int(s, off, 6)
        if ((r is None) or (head(r) < 0) or (head(r) >= 99)):
            return None
        else:
            return cons(cons(al_at(ns, head(r)), al_at(vs, head(r))), tail(r))
    elif al_num_eq((b & 208), 80):
        r = acr_h3__qpack_decode_int(s, off, 4)
        if ((r is None) or (head(r) < 0) or (head(r) >= 99)):
            return None
        else:
            v = acr_h3__qstr_dec(s, tail(r), 7)
            if (v is None):
                return None
            else:
                return cons(cons(al_at(ns, head(r)), head(v)), tail(v))
    elif al_num_eq((b & 224), 32):
        nm = acr_h3__qstr_dec(s, off, 3)
        if (nm is None):
            return None
        else:
            v = acr_h3__qstr_dec(s, tail(nm), 7)
            if (v is None):
                return None
            else:
                return cons(cons(head(nm), head(v)), tail(v))
    else:
        return None

# Advertised SETTINGS_MAX_FIELD_SECTION_SIZE: the most uncompressed field section bytes accepted,
# counted as name + value + 32 per field line (RFC 9114 Section 4.2.2).
# local
def acr_h3__max_field_section_size() -> int:
    return 65536

# Most field lines accepted in one field section.
# local
def acr_h3__max_field_lines() -> int:
    return 1024

# Decode field lines until the end of the section, failing as soon as the decoded size (size so far)
# or the line count passes its limit, so a small encoded block cannot expand without bound.
# local
def acr_h3__dec_fields(ns: list[str], vs: list[str], s: str, off: int, size: int, n: int, acc: list[tuple[str, str]]) -> list[tuple[str, str]] | None:
    if (off >= al_len(s)):
        return reverse(acc)
    else:
        r = acr_h3__dec_field(ns, vs, s, off)
        if (r is None):
            return None
        else:
            sz = al_wrap((size + al_wrap((32 + al_wrap((al_len(head(head(r))) + al_len(tail(head(r)))))))))
            if ((sz > acr_h3__max_field_section_size()) or (n >= acr_h3__max_field_lines())):
                return None
            else:
                return acr_h3__dec_fields(ns, vs, s, tail(r), sz, al_wrap((n + 1)), cons(head(r), acc))

# Decode a field section; a nonzero Required Insert Count (dynamic table use) is rejected, as is a
# Sign bit of 1, whose Base would be negative (RFC 9204 Section 4.5.1.2); any Delta Base with Sign 0 is
# allowed since the section references no dynamic entry. Sections larger than the advertised
# field section size are rejected, and an empty section decodes to the empty list.
def acr_h3__qpack_decode_field_section(s: str) -> list[tuple[str, str]] | None:
    ric = acr_h3__qpack_decode_int(s, 0, 8)
    if ((ric is None) or
        (not al_num_eq(head(ric), 0)) or
        (tail(ric) >= al_len(s)) or
        al_num_eq((al_at(s, tail(ric)) & 128), 128)):
        return None
    else:
        base = acr_h3__qpack_decode_int(s, tail(ric), 7)
        if (base is None):
            return None
        else:
            return acr_h3__dec_fields(acr_h3__st_names(), acr_h3__st_values(), s, tail(base), 0, 0, None)

# Value of the first field named name, or "".
def acr_h3__h3_header_get(fs: list[tuple[str, str]], name: str) -> str:
    if (fs is None):
        return ""
    elif al_equal(head(head(fs)), name):
        return tail(head(fs))
    else:
        return acr_h3__h3_header_get(tail(fs), name)

# HTTP/3 frames; H3Unknown keeps reserved/unknown frame types so receivers can skip them.
@dataclass(frozen=True)
class AcrH3__H3Data:
    data: str

@dataclass(frozen=True)
class AcrH3__H3Headers:
    block: str

@dataclass(frozen=True)
class AcrH3__H3Settings:
    pairs: list[tuple[int, int]]

@dataclass(frozen=True)
class AcrH3__H3Goaway:
    id: int

@dataclass(frozen=True)
class AcrH3__H3CancelPush:
    id: int

@dataclass(frozen=True)
class AcrH3__H3MaxPushId:
    id: int

@dataclass(frozen=True)
class AcrH3__H3Unknown:
    ftype: int
    payload: str

AcrH3__H3Frame = AcrH3__H3Data | AcrH3__H3Headers | AcrH3__H3Settings | AcrH3__H3Goaway | AcrH3__H3CancelPush | AcrH3__H3MaxPushId | AcrH3__H3Unknown

# Encode a varint the library produced itself; an out-of-range value is a bug.
# local
def acr_h3__vlq(v: int) -> str:
    e = q.quic_vlq_encode(v)
    if (e is None):
        raise RuntimeError("acr_h3: varint out of range")
    else:
        return e

# Encode SETTINGS identifier/value pairs.
# local
def acr_h3__enc_settings(ps: list[tuple[int, int]], acc: list[str]) -> str:
    if (ps is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_h3__enc_settings(tail(ps), cons((acr_h3__vlq(head(head(ps))) + acr_h3__vlq(tail(head(ps)))), acc))

# Frame type and payload of a frame.
# local
def acr_h3__frame_parts(f: AcrH3__H3Frame) -> tuple[int, str]:
    match f:
        case AcrH3__H3Data(d):
            return cons(0, d)
        case AcrH3__H3Headers(b):
            return cons(1, b)
        case AcrH3__H3Settings(ps):
            return cons(4, acr_h3__enc_settings(ps, None))
        case AcrH3__H3Goaway(id):
            return cons(7, acr_h3__vlq(id))
        case AcrH3__H3CancelPush(id):
            return cons(3, acr_h3__vlq(id))
        case AcrH3__H3MaxPushId(id):
            return cons(13, acr_h3__vlq(id))
        case AcrH3__H3Unknown(ft, p):
            return cons(ft, p)

# Wire encoding: type varint, length varint, payload.
def acr_h3__h3_encode_frame(f: AcrH3__H3Frame) -> str:
    p = acr_h3__frame_parts(f)
    return (acr_h3__vlq(head(p)) + acr_h3__vlq(al_len(tail(p))) + tail(p))

# Concatenated wire encoding of several frames.
def acr_h3__h3_encode_frames(fs: list[AcrH3__H3Frame]) -> str:
    return bytes_concat(acr_h3__h3_enc_list(fs, None))

# Encode frames into an ordered chunk list.
# local
def acr_h3__h3_enc_list(fs: list[AcrH3__H3Frame], acc: list[str]) -> list[str]:
    if (fs is None):
        return reverse(acc)
    else:
        return acr_h3__h3_enc_list(tail(fs), cons(acr_h3__h3_encode_frame(head(fs)), acc))

# True for identifiers reserved for greasing (0x1f * N + 0x21).
# local
def acr_h3__reserved_id(v: int) -> bool:
    return (al_bool((v >= 33)) and al_bool(al_num_eq((al_wrap((v - 33)) % 31), 0)))

# True when a SETTINGS payload is a complete list of pairs with no duplicate and no HTTP/2-only ids;
# seen ids live in a map so the duplicate check stays linear.
# local
def acr_h3__settings_valid(s: str, off: int, seen: dict[int, bool]) -> bool:
    if (off >= al_len(s)):
        return True
    else:
        k = q.quic_vlq_decode(s, off)
        if (k is None):
            return None
        else:
            v = q.quic_vlq_decode(s, tail(k))
            if (v is None):
                return None
            elif (al_num_eq(head(k), 0) or ((head(k) >= 2) and (head(k) <= 5))):
                return None
            elif (head(k) in seen):
                return None
            else:
                return acr_h3__settings_valid(s, tail(v), map_put(seen, head(k), True))

# Bind adjacent QUIC varint results without attempting the second read when the first fails.
# macro
def acr_h3__with_vlq_pair(names, s, off, *body):
    fst = head(names)
    snd = head(tail(names))
    return [sym("let*"), [[fst, [sym("q/quic-vlq-decode"), s, off]], [snd, [sym("if"), [sym("null"), fst], None, [sym("q/quic-vlq-decode"), s, [sym("cdr"), fst]]]]], *body]

# Decode the pairs of a validated SETTINGS payload.
# local
def acr_h3__dec_settings(s: str, off: int, acc: list[tuple[int, int]]) -> list[tuple[int, int]]:
    return acr_h3__with_vlq_pair(k(v), s, off, (
        reverse(acc)
        if ((k is None) or (v is None))
        else acr_h3__dec_settings(s, tail(v), cons(cons(head(k), head(v)), acc))
    ))

# Decode a payload that must be exactly one varint.
# local
def acr_h3__dec_one(p: str) -> int:
    r = q.quic_vlq_decode(p, 0)
    if ((not (r is None)) and al_num_eq(tail(r), al_len(p))):
        return head(r)
    else:
        return -1

# Build a frame of type ft from its payload; nil for malformed payloads, PUSH_PROMISE and HTTP/2 types.
# local
def acr_h3__make_frame(ft: int, p: str) -> AcrH3__H3Frame | None:
    if al_num_eq(ft, 0):
        return AcrH3__H3Data(p)
    elif al_num_eq(ft, 1):
        return AcrH3__H3Headers(p)
    elif al_num_eq(ft, 4):
        if al_truthy(acr_h3__settings_valid(p, 0, {})):
            return AcrH3__H3Settings(acr_h3__dec_settings(p, 0, None))
        else:
            return None
    elif (al_num_eq(ft, 3) or al_num_eq(ft, 7) or al_num_eq(ft, 13)):
        v = acr_h3__dec_one(p)
        if (v < 0):
            return None
        elif al_num_eq(ft, 3):
            return AcrH3__H3CancelPush(v)
        elif al_num_eq(ft, 7):
            return AcrH3__H3Goaway(v)
        else:
            return AcrH3__H3MaxPushId(v)
    elif (al_num_eq(ft, 2) or
        al_num_eq(ft, 5) or
        al_num_eq(ft, 6) or
        al_num_eq(ft, 8) or
        al_num_eq(ft, 9)):
        return None
    else:
        return AcrH3__H3Unknown(ft, p)

# Status of the frame at off: 1 complete, 0 incomplete, -1 malformed (a varint that does not decode
# although 8 bytes are present); bounds use subtraction so a huge length cannot wrap.
# local
def acr_h3__frame_status(s: str, off: int) -> int:
    t1 = q.quic_vlq_decode(s, off)
    if (t1 is None):
        if (8 <= al_wrap((al_len(s) - off))):
            return -1
        else:
            return 0
    else:
        l1 = q.quic_vlq_decode(s, tail(t1))
        if (l1 is None):
            if (8 <= al_wrap((al_len(s) - tail(t1)))):
                return -1
            else:
                return 0
        elif ((head(l1) < 0) or (head(l1) > al_wrap((al_len(s) - tail(l1))))):
            return 0
        else:
            return 1

# Decode the complete frame at off as (frame . next).
# local
def acr_h3__frame_at(s: str, off: int) -> tuple[AcrH3__H3Frame, int] | None:
    return acr_h3__with_vlq_pair(t1(l1), s, off, (
        None
        if ((t1 is None) or (l1 is None))
        else (
            lambda p0:
                (
                    lambda n:
                        (
                            lambda f:
                                (None if (f is None) else cons(f, al_wrap((p0 + n))))
                        )((
                                None
                                if ((n < 0) or (n > al_wrap((al_len(s) - p0))))
                                else acr_h3__make_frame(head(t1), al_sub(s, p0, al_wrap((p0 + n))))
                            ))
                )(head(l1))
        )(tail(l1))
    ))

# Decode every frame in a complete buffer.
# local
def acr_h3__dec_frames(s: str, off: int, acc: list[AcrH3__H3Frame]) -> list[AcrH3__H3Frame] | None:
    if (off >= al_len(s)):
        return reverse(acc)
    else:
        r = acr_h3__frame_at(s, off)
        if (r is None):
            return None
        else:
            return acr_h3__dec_frames(s, tail(r), cons(head(r), acc))

# Decode a complete sequence of frames (a finished request or response stream), or nil.
def acr_h3__h3_decode_frames(s: str) -> list[AcrH3__H3Frame] | None:
    return acr_h3__dec_frames(s, 0, None)

# An HTTP/3 request as seen by handlers (headers exclude pseudo-header fields).
@dataclass(frozen=True)
class AcrH3__H3Request:
    method: str
    path: str
    authority: str
    headers: list[tuple[str, str]]
    body: str

# An HTTP/3 response (headers exclude :status).
@dataclass(frozen=True)
class AcrH3__H3Response:
    status: int
    headers: list[tuple[str, str]]
    body: str

# Control protocol of HTTP/3 server and client helper actors. H3Charge asks a server connection
# actor to reserve n buffered request-body bytes for the sending stream (n <= 0 releases, unanswered).
@dataclass(frozen=True)
class AcrH3__H3Stop:
    reply: Pid[AcrH3__H3Ack]
    tag: int

@dataclass(frozen=True)
class AcrH3__H3GoawaySeen:
    id: int

@dataclass(frozen=True)
class AcrH3__H3Query:
    reply: Pid[AcrH3__H3Ack]
    tag: int

@dataclass(frozen=True)
class AcrH3__H3Polling:
    reply: Pid[AcrH3__H3Ack]
    tag: int

@dataclass(frozen=True)
class AcrH3__H3Claim:
    reply: Pid[AcrH3__H3Ack]
    tag: int
    ty: int

@dataclass(frozen=True)
class AcrH3__H3Charge:
    reply: Pid[AcrH3__H3Ack]
    tag: int
    n: int

AcrH3__H3Ctl = AcrH3__H3Stop | AcrH3__H3GoawaySeen | AcrH3__H3Query | AcrH3__H3Polling | AcrH3__H3Claim | AcrH3__H3Charge

# Replies to H3Stop, H3Query, H3Polling, H3Claim and a positive H3Charge (1 granted, 0 refused).
@dataclass(frozen=True)
class AcrH3__H3Ok:
    tag: int
    v: int

AcrH3__H3Ack = AcrH3__H3Ok

# Running HTTP/3 server handle.
@dataclass(frozen=True)
class AcrH3__H3Server:
    lst: q.Quiclistener
    pid: Pid[AcrH3__H3Ctl]
    port: int

# Connected HTTP/3 client handle: QUIC connection, control stream id and helper actor.
@dataclass(frozen=True)
class AcrH3__H3Client:
    conn: q.Quicconn
    ctl_sid: int
    ctl: Pid[AcrH3__H3Ctl]
    host: str

# Our SETTINGS: no dynamic table, no blocked streams, 64 KiB field sections, plus one grease pair.
# local
def acr_h3__our_settings() -> AcrH3__H3Frame:
    return AcrH3__H3Settings([cons(1, 0), cons(7, 0), cons(6, 65536), cons(64, 7)])

# Control stream preface: stream type 0x00, SETTINGS, then a reserved frame receivers must skip.
# local
def acr_h3__control_preface() -> str:
    return (bytes_byte(0) + acr_h3__h3_encode_frame(acr_h3__our_settings()) + acr_h3__h3_encode_frame(AcrH3__H3Unknown(33, "grease")))

# Lowercase ASCII header names (RFC 9114 Section 4.2 requires lowercase field names).
# local
def acr_h3__lower_loop(s: str, i: int, acc: list[str]) -> str:
    if (i >= al_len(s)):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        return acr_h3__lower_loop(s, al_wrap((i + 1)), cons(bytes_byte((al_wrap((c + 32)) if ((c >= 65) and (c <= 90)) else c)), acc))

# Lowercase every header name.
# local
def acr_h3__lower_headers(hs: list[tuple[str, str]], acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (hs is None):
        return reverse(acc)
    else:
        return acr_h3__lower_headers(tail(hs), cons(cons(acr_h3__lower_loop(head(head(hs)), 0, None), tail(head(hs))), acc))

# True for an RFC 9110 tchar that may appear in an HTTP/3 field name: lowercase letters, digits and
# !#$%&'*+-.^_`|~ (uppercase is malformed in HTTP/3, RFC 9114 Section 4.2).
# local
def acr_h3__tchar_lower(c: int) -> bool:
    return (
        (al_bool((c >= 97)) and al_bool((c <= 122))) or
        (
            (al_bool((c >= 48)) and al_bool((c <= 57))) or
            (
                al_bool(al_num_eq(c, 33)) or
                (
                    al_bool(al_num_eq(c, 35)) or
                    (
                        al_bool(al_num_eq(c, 36)) or
                        (
                            al_bool(al_num_eq(c, 37)) or
                            (
                                al_bool(al_num_eq(c, 38)) or
                                (
                                    al_bool(al_num_eq(c, 39)) or
                                    (
                                        al_bool(al_num_eq(c, 42)) or
                                        (
                                            al_bool(al_num_eq(c, 43)) or
                                            (
                                                al_bool(al_num_eq(c, 45)) or
                                                (
                                                    al_bool(al_num_eq(c, 46)) or
                                                    (
                                                        al_bool(al_num_eq(c, 94)) or
                                                        (
                                                            al_bool(al_num_eq(c, 95)) or
                                                            (al_bool(al_num_eq(c, 96)) or (al_bool(al_num_eq(c, 124)) or al_bool(al_num_eq(c, 126))))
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

# True when s[i..] is non-empty and made only of lowercase tchar bytes (an RFC 9110 token).
# local
def acr_h3__token_lower(s: str, i: int) -> bool:
    if (i >= al_len(s)):
        return al_bool((i > 0))
    elif al_truthy(acr_h3__tchar_lower(al_at(s, i))):
        return acr_h3__token_lower(s, al_wrap((i + 1)))
    else:
        return None

# True for any RFC 9110 tchar byte (including uppercase letters, used to validate :method).
# local
def acr_h3__tchar(c: int) -> bool:
    return (True if ((c >= 65) and (c <= 90)) else acr_h3__tchar_lower(c))

# True when s[i..] is non-empty and made only of RFC 9110 tchar bytes.
# local
def acr_h3__token_ok(s: str, i: int) -> bool:
    if (i >= al_len(s)):
        return al_bool((i > 0))
    elif al_truthy(acr_h3__tchar(al_at(s, i))):
        return acr_h3__token_ok(s, al_wrap((i + 1)))
    else:
        return None

# True for an ASCII letter (A-Z or a-z).
# local
def acr_h3__alpha_p(c: int) -> bool:
    return ((al_bool((c >= 65)) and al_bool((c <= 90))) or (al_bool((c >= 97)) and al_bool((c <= 122))))

# True when s[i..] matches RFC 3986 Section 3.1 scheme tail characters (ALPHA / DIGIT / "+" / "-" / ".").
# local
def acr_h3__scheme_tail(s: str, i: int) -> bool:
    if (i >= al_len(s)):
        return True
    else:
        c = al_at(s, i)
        if (al_truthy(acr_h3__alpha_p(c)) or
            ((c >= 48) and (c <= 57)) or
            al_num_eq(c, 43) or
            al_num_eq(c, 45) or
            al_num_eq(c, 46)):
            return acr_h3__scheme_tail(s, al_wrap((i + 1)))
        else:
            return None

# True when s is a valid RFC 3986 URI scheme.
# local
def acr_h3__scheme_ok(s: str) -> bool:
    return (
        (acr_h3__scheme_tail(s, 1) if al_truthy(acr_h3__alpha_p(al_at(s, 0))) else None)
        if (al_len(s) > 0)
        else None
    )

# True when s contains ASCII space or horizontal tab.
# local
def acr_h3__has_ws(s: str) -> bool:
    return (al_bool((bytes_find_byte(s, 0, 32) >= 0)) or al_bool((bytes_find_byte(s, 0, 9) >= 0)))

# True when s is a well-formed :authority or host value (non-empty, no whitespace, userinfo or path/query/fragment).
# local
def acr_h3__authority_ok(s: str) -> bool:
    return (
        al_bool((al_len(s) > 0)) and
        (
            al_bool((not al_truthy(acr_h3__has_ws(s)))) and
            (
                al_bool((bytes_find_byte(s, 0, 64) < 0)) and
                (
                    al_bool((bytes_find_byte(s, 0, 47) < 0)) and
                    (al_bool((bytes_find_byte(s, 0, 63) < 0)) and al_bool((bytes_find_byte(s, 0, 35) < 0)))
                )
            )
        )
    )

# True when n is a valid field name: a lowercase token, or ':' followed by one for pseudo-headers.
# local
def acr_h3__name_ok(n: str) -> bool:
    if al_truthy(acr_h3__pseudo_p(n)):
        return (acr_h3__token_lower(al_sub(n, 1, al_len(n)), 0) if (al_len(n) > 1) else None)
    else:
        return acr_h3__token_lower(n, 0)

# True for a byte allowed in a field value: HTAB, SP, VCHAR or obs-text (RFC 9110 Section 5.5).
# local
def acr_h3__value_byte(b: int) -> bool:
    return (
        al_bool(al_num_eq(b, 9)) or
        ((al_bool((b >= 32)) and al_bool((b <= 126))) or al_bool((b >= 128)))
    )

# True when s[i..] holds only field value bytes.
# local
def acr_h3__value_bytes(s: str, i: int) -> bool:
    if (i >= al_len(s)):
        return True
    elif al_truthy(acr_h3__value_byte(al_at(s, i))):
        return acr_h3__value_bytes(s, al_wrap((i + 1)))
    else:
        return None

# True when b is SP or HTAB.
# local
def acr_h3__ows_byte(b: int) -> bool:
    return (al_bool(al_num_eq(b, 32)) or al_bool(al_num_eq(b, 9)))

# True when s is not a valid field-content sequence: a control byte (NUL, CR, LF and other CTLs, DEL)
# or leading/trailing SP/HTAB makes the field malformed (RFC 9114 Sections 4.2 and 10.3).
# local
def acr_h3__has_ctl(s: str) -> bool:
    return (
        True
        if (not al_truthy(acr_h3__value_bytes(s, 0)))
        else (
            al_or(
                acr_h3__ows_byte(al_at(s, 0)),
                lambda: acr_h3__ows_byte(al_at(s, al_wrap((al_len(s) - 1))))
            )
            if (al_len(s) > 0)
            else None
        )
    )

# True when field names are lowercase RFC 9110 tokens, every value is valid field-content and every
# pseudo-header precedes the regular fields.
# local
def acr_h3__fields_valid(fs: list[tuple[str, str]], seen_regular: bool) -> bool:
    if (fs is None):
        return True
    else:
        n = head(head(fs))
        pseudo = acr_h3__pseudo_p(n)
        if ((not al_truthy(acr_h3__name_ok(n))) or al_truthy(acr_h3__has_ctl(tail(head(fs))))):
            return None
        elif (al_truthy(pseudo) and al_truthy(seen_regular)):
            return None
        else:
            return acr_h3__fields_valid(tail(fs), (seen_regular if al_truthy(seen_regular) else al_bool((not al_truthy(pseudo)))))

# True for a pseudo-header field name (leading colon).
# local
def acr_h3__pseudo_p(n: str) -> bool:
    return (al_bool((al_len(n) > 0)) and al_bool(al_num_eq(al_at(n, 0), 58)))

# True for connection-specific fields that make an HTTP/3 message malformed (RFC 9114 Section 4.2);
# te is allowed only with the value "trailers".
# local
def acr_h3__conn_specific(n: str, v: str) -> bool:
    return (
        al_equal(n, "connection") or
        (
            al_equal(n, "keep-alive") or
            (
                al_equal(n, "proxy-connection") or
                (
                    al_equal(n, "transfer-encoding") or
                    (al_equal(n, "upgrade") or (al_equal(n, "te") and al_bool((not al_equal(v, "trailers")))))
                )
            )
        )
    )

# True when every pseudo-header is one of allowed and appears once, and no connection-specific
# field is present (RFC 9114 Sections 4.2 and 4.3).
# local
def acr_h3__fields_allowed(fs: list[tuple[str, str]], allowed: list[str], seen: list[str]) -> bool:
    if (fs is None):
        return True
    else:
        n = head(head(fs))
        if al_truthy(acr_h3__conn_specific(n, tail(head(fs)))):
            return None
        elif al_truthy(acr_h3__pseudo_p(n)):
            if ((member(n, allowed) is None) or (not (member(n, seen) is None))):
                return None
            else:
                return acr_h3__fields_allowed(tail(fs), allowed, cons(n, seen))
        else:
            return acr_h3__fields_allowed(tail(fs), allowed, seen)

# Number of fields named name.
# local
def acr_h3__count_field(fs: list[tuple[str, str]], name: str, acc: int) -> int:
    if (fs is None):
        return acc
    else:
        return acr_h3__count_field(tail(fs), name, (al_wrap((acc + 1)) if al_equal(head(head(fs)), name) else acc))

# True when :authority and host headers (when present) are valid and consistent (RFC 9114 Section 4.3.1).
# local
def acr_h3__host_authority_ok(fs: list[tuple[str, str]]) -> bool:
    ac = acr_h3__count_field(fs, ":authority", 0)
    hc = acr_h3__count_field(fs, "host", 0)
    au = acr_h3__h3_header_get(fs, ":authority")
    ho = acr_h3__h3_header_get(fs, "host")
    return (
        (
            (
                True
                if al_num_eq(hc, 0)
                else (
                    (
                        al_bool(al_num_eq(ac, 0)) or
                        al_equal(acr_h3__lower_loop(au, 0, None), acr_h3__lower_loop(ho, 0, None))
                    )
                    if al_truthy(acr_h3__authority_ok(ho))
                    else None
                )
            )
            if al_truthy((True if al_num_eq(ac, 0) else acr_h3__authority_ok(au)))
            else None
        )
        if (hc <= 1)
        else None
    )

# True when :path is valid for the request scheme and method (RFC 9114 Section 4.3.1).
# local
def acr_h3__path_ok(m: str, sc: str, p: str) -> bool:
    sl = acr_h3__lower_loop(sc, 0, None)
    return (
        al_bool((al_len(p) > 0)) and
        (
            al_bool((not al_truthy(acr_h3__has_ws(p)))) and
            (
                al_bool((not (al_equal(sl, "http") or al_equal(sl, "https")))) or
                (al_bool(al_num_eq(al_at(p, 0), 47)) or (al_equal(m, "OPTIONS") and al_equal(p, "*")))
            )
        )
    )

# True for a well-formed request header section: valid names/values, only request pseudo-headers, each at
# most once, valid :method token, consistent :authority/host, and :scheme plus :path for every method but CONNECT.
# local
def acr_h3__request_fields_ok(fs: list[tuple[str, str]]) -> bool:
    m = acr_h3__h3_header_get(fs, ":method")
    sc = acr_h3__h3_header_get(fs, ":scheme")
    p = acr_h3__h3_header_get(fs, ":path")
    return (
        (
            (
                (
                    (
                        (
                            al_bool(al_num_eq(acr_h3__count_field(fs, ":scheme", 0), 0)) and
                            (
                                al_bool(al_num_eq(acr_h3__count_field(fs, ":path", 0), 0)) and
                                al_bool(al_num_eq(acr_h3__count_field(fs, ":authority", 0), 1))
                            )
                        )
                        if al_equal(m, "CONNECT")
                        else (acr_h3__path_ok(m, sc, p) if al_truthy(acr_h3__scheme_ok(sc)) else None)
                    )
                    if al_truthy(acr_h3__host_authority_ok(fs))
                    else None
                )
                if al_truthy(acr_h3__token_ok(m, 0))
                else None
            )
            if al_truthy(acr_h3__fields_allowed(fs, [":method", ":scheme", ":authority", ":path"], None))
            else None
        )
        if al_truthy(acr_h3__fields_valid(fs, None))
        else None
    )

# True for a well-formed response header section: valid names and exactly one :status pseudo-header.
# local
def acr_h3__response_fields_ok(fs: list[tuple[str, str]]) -> bool:
    return (
        (
            al_bool(al_num_eq(acr_h3__count_field(fs, ":status", 0), 1))
            if al_truthy(acr_h3__fields_allowed(fs, [":status"], None))
            else None
        )
        if al_truthy(acr_h3__fields_valid(fs, None))
        else None
    )

# True when a trailer section decodes and is well formed: valid names, no pseudo-headers and no
# connection-specific fields (RFC 9114 Section 4.1).
# local
def acr_h3__trailers_ok(blk: str) -> bool:
    fs = acr_h3__qpack_decode_field_section(blk)
    return (
        (acr_h3__fields_allowed(fs, None, None) if al_truthy(acr_h3__fields_valid(fs, None)) else None)
        if (not (fs is None))
        else None
    )

# Regular (non-pseudo) fields in order.
# local
def acr_h3__regular_fields(fs: list[tuple[str, str]], acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (fs is None):
        return reverse(acc)
    else:
        return acr_h3__regular_fields(tail(fs), (acc if al_truthy(acr_h3__pseudo_p(head(head(fs)))) else cons(head(fs), acc)))

# Concatenate DATA payloads, skipping unknown frames; nil when HEADERS appear after DATA except one
# valid trailer section, or when anything follows the trailers.
# local
def acr_h3__data_body(fs: list[AcrH3__H3Frame], acc: list[str], trailers: bool) -> str | None:
    if (fs is None):
        return bytes_concat(reverse(acc))
    else:
        match head(fs):
            case AcrH3__H3Data(d):
                if al_truthy(trailers):
                    return None
                else:
                    return acr_h3__data_body(tail(fs), cons(d, acc), None)
            case AcrH3__H3Headers(b):
                if (al_truthy(trailers) or (not al_truthy(acr_h3__trailers_ok(b)))):
                    return None
                else:
                    return acr_h3__data_body(tail(fs), acc, True)
            case AcrH3__H3Unknown(_, _):
                return acr_h3__data_body(tail(fs), acc, trailers)
            case _:
                return None

# Drop leading unknown frames.
# local
def acr_h3__skip_unknown(fs: list[AcrH3__H3Frame]) -> list[AcrH3__H3Frame]:
    if (fs is None):
        return fs
    else:
        match head(fs):
            case AcrH3__H3Unknown(_, _):
                return acr_h3__skip_unknown(tail(fs))
            case _:
                return fs

# Split DATA bodies into frames of at most 16 KiB.
# local
def acr_h3__data_frames(body: str, off: int, acc: list[AcrH3__H3Frame]) -> list[AcrH3__H3Frame]:
    if (off >= al_len(body)):
        return reverse(acc)
    else:
        e = (al_wrap((off + 16384)) if (al_wrap((off + 16384)) < al_len(body)) else al_len(body))
        return acr_h3__data_frames(body, e, cons(AcrH3__H3Data(al_sub(body, off, e)), acc))

# Parse a complete request stream into an H3Request, or nil when malformed (H3_MESSAGE_ERROR).
def acr_h3__h3_parse_request(wire: str) -> AcrH3__H3Request | None:
    fs0 = acr_h3__h3_decode_frames(wire)
    if (fs0 is None):
        return None
    else:
        fs = acr_h3__skip_unknown(fs0)
        if (fs is None):
            return None
        else:
            match head(fs):
                case AcrH3__H3Headers(blk):
                    fields = acr_h3__qpack_decode_field_section(blk)
                    body = acr_h3__data_body(tail(fs), None, None)
                    if ((fields is None) or
                        (body is None) or
                        (not al_truthy(acr_h3__request_fields_ok(fields))) or
                        (not al_truthy(acr_h3__length_ok(fields, al_len(body), True)))):
                        return None
                    else:
                        return acr_h3__make_h3request(
                            acr_h3__h3_header_get(fields, ":method"),
                            acr_h3__h3_header_get(fields, ":path"),
                            acr_h3__h3_header_get(fields, ":authority"),
                            acr_h3__regular_fields(fields, None),
                            body
                        )
                case _:
                    return None

# Parse a decimal string of 1..18 digits, or -1.
# local
def acr_h3__parse_dec(s: str, i: int, acc: int) -> int:
    if (al_num_eq(al_len(s), 0) or (al_len(s) > 18)):
        return -1
    elif (i >= al_len(s)):
        return acc
    elif ((al_at(s, i) >= 48) and (al_at(s, i) <= 57)):
        return acr_h3__parse_dec(s, al_wrap((i + 1)), al_wrap((al_wrap((acc * 10)) + al_wrap((al_at(s, i) - 48)))))
    else:
        return -1

# True when content-length appears at most once with a decimal value that (when check) equals the
# received body length; duplicate, empty or non-numeric values are malformed.
# local
def acr_h3__length_ok(fields: list[tuple[str, str]], n: int, check: bool) -> bool:
    k = acr_h3__count_field(fields, "content-length", 0)
    if al_num_eq(k, 0):
        return True
    elif (k > 1):
        return None
    else:
        v = acr_h3__parse_dec(acr_h3__h3_header_get(fields, "content-length"), 0, 0)
        return (al_bool((v >= 0)) and (al_bool((not al_truthy(check))) or al_bool(al_num_eq(v, n))))

# Parse a three-digit :status value, or -1.
# local
def acr_h3__parse_status(s: str) -> int:
    if (not al_num_eq(al_len(s), 3)):
        return -1
    else:
        a = al_wrap((al_at(s, 0) - 48))
        b = al_wrap((al_at(s, 1) - 48))
        c = al_wrap((al_at(s, 2) - 48))
        if ((a < 1) or (a > 9) or (b < 0) or (b > 9) or (c < 0) or (c > 9)):
            return -1
        else:
            return al_wrap((al_wrap((a * 100)) + al_wrap((al_wrap((b * 10)) + c))))

# Skip interim (1xx) response header blocks after validating them; 101 is not valid in HTTP/3 and
# content-length or transfer-encoding on a 1xx response is malformed (RFC 9110 Sections 8.6, 15.2).
# local
def acr_h3__final_response(fs: list[AcrH3__H3Frame]) -> tuple[list[tuple[str, str]], list[AcrH3__H3Frame]] | None:
    fs1 = acr_h3__skip_unknown(fs)
    if (fs1 is None):
        return None
    else:
        match head(fs1):
            case AcrH3__H3Headers(blk):
                fields = acr_h3__qpack_decode_field_section(blk)
                if ((fields is None) or (not al_truthy(acr_h3__response_fields_ok(fields)))):
                    return None
                else:
                    st = acr_h3__parse_status(acr_h3__h3_header_get(fields, ":status"))
                    if ((st < 0) or al_num_eq(st, 101)):
                        return None
                    elif (st < 200):
                        if ((acr_h3__count_field(fields, "content-length", 0) > 0) or
                            (acr_h3__count_field(fields, "transfer-encoding", 0) > 0)):
                            return None
                        else:
                            return acr_h3__final_response(tail(fs1))
                    else:
                        return cons(fields, tail(fs1))
            case _:
                return None

# True for a final response that never has content: any response to HEAD, 204 and 304 (RFC 9110
# Section 6.4.1); its DATA must be empty and its content-length is not compared with the body.
# local
def acr_h3__no_content(status: int, head_2: bool) -> bool:
    return (
        head_2
        if al_truthy(head_2)
        else (al_bool(al_num_eq(status, 204)) or al_bool(al_num_eq(status, 304)))
    )

# Parse a complete response stream (interim 1xx blocks skipped; HEAD, 204 and 304 responses must
# carry no DATA bytes and skip the content-length body comparison) into an H3Response, or nil when
# malformed.
def acr_h3__h3_parse_response(wire: str, head_2: bool) -> AcrH3__H3Response | None:
    fs = acr_h3__h3_decode_frames(wire)
    if (fs is None):
        return None
    else:
        fr = acr_h3__final_response(fs)
        if (fr is None):
            return None
        else:
            fields = head(fr)
            body = acr_h3__data_body(tail(fr), None, None)
            status = acr_h3__parse_status(acr_h3__h3_header_get(fields, ":status"))
            if ((body is None) or
                (status < 0) or
                (al_truthy(acr_h3__no_content(status, head_2)) and (al_len(body) > 0)) or
                (not al_truthy(acr_h3__length_ok(fields, al_len(body), al_bool((not al_truthy(acr_h3__no_content(status, head_2)))))))):
                return None
            else:
                return acr_h3__make_h3response(status, acr_h3__regular_fields(fields, None), body)

# Drop pseudo-headers, content-length and connection-specific fields from application headers so
# the library-generated message stays well formed.
# local
def acr_h3__user_headers(hs: list[tuple[str, str]], acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (hs is None):
        return reverse(acc)
    else:
        n = head(head(hs))
        return acr_h3__user_headers(tail(hs), (
            acc
            if (al_truthy(acr_h3__pseudo_p(n)) or
                al_equal(n, "content-length") or
                al_equal(n, "te") or
                al_truthy(acr_h3__conn_specific(n, tail(head(hs)))))
            else cons(head(hs), acc)
        ))

# Wire form of a response: HEADERS (with :status and content-length) and DATA frames; 204 and 304
# responses carry neither content-length nor DATA (RFC 9110 Sections 8.6, 15.3.5, 15.4.5) and HEAD
# responses keep content-length without DATA.
# local
def acr_h3__response_wire(r: AcrH3__H3Response, head_2: bool) -> str:
    body = acr_h3__h3response_body(r)
    st = acr_h3__h3response_status(r)
    bare = (al_bool(al_num_eq(st, 204)) or al_bool(al_num_eq(st, 304)))
    fields = append(
        [cons(":status", str(st))],
        acr_h3__user_headers(acr_h3__lower_headers(acr_h3__h3response_headers(r), None), None),
        (None if al_truthy(bare) else [cons("content-length", str(al_len(body)))])
    )
    return acr_h3__h3_encode_frames(cons(
        AcrH3__H3Headers(acr_h3__qpack_encode_field_section(fields)),
        (None if (al_truthy(head_2) or al_truthy(bare)) else acr_h3__data_frames(body, 0, None))
    ))

# H3 connection error for the first frame that may not appear on a request stream (RFC 9114 Sections
# 7.1, 7.2): HTTP/2-only types (0x02, 0x06, 0x08, 0x09) and control-only frames (CANCEL_PUSH,
# SETTINGS, GOAWAY, MAX_PUSH_ID) are H3_FRAME_UNEXPECTED (261), as is a client's PUSH_PROMISE; a
# server's PUSH_PROMISE is H3_ID_ERROR (264) since push is never enabled, and a frame truncated by the
# end of the stream is H3_FRAME_ERROR (262). Returns 0 when every frame is permitted.
# local
def acr_h3__request_frame_code(s: str, off: int, from_server: bool) -> int:
    if (off >= al_len(s)):
        return 0
    else:
        return acr_h3__with_vlq_pair(t1(l1), s, off, (
            lambda ft:
                (261 if (al_num_eq(ft, 2) or
                    al_num_eq(ft, 3) or
                    al_num_eq(ft, 4) or
                    al_num_eq(ft, 6) or
                    al_num_eq(ft, 7) or
                    al_num_eq(ft, 8) or
                    al_num_eq(ft, 9) or
                    al_num_eq(ft, 13)) else ((264 if al_truthy(from_server) else 261) if al_num_eq(ft, 5) else (262 if ((l1 is None) or (head(l1) > al_wrap((al_len(s) - tail(l1))))) else acr_h3__request_frame_code(s, al_wrap((tail(l1) + head(l1))), from_server))))
        )((-1 if (t1 is None) else head(t1))))

# Test hook: the H3 connection error for a complete request (from-server nil) or response stream, or 0.
def acr_h3__h3_request_frame_check(wire: str, from_server: bool) -> int:
    return acr_h3__request_frame_code(wire, 0, from_server)

# Read a stream to FIN within deadline-ns, refusing more than limit bytes; nil on error or timeout.
# local
# !caps: (!io !actors)
def acr_h3__read_to_fin(c: q.Quicconn, sid: int, acc: list[str], total: int, limit: int, deadline: int) -> str | None:
    left = al_wrap((al_wrap((deadline - sys_time_ns())) // 1000000))
    if (left <= 0):
        return None
    else:
        r = q.quic_stream_recv(c, sid, (left if (left < 5000) else 5000))
        if (r is None):
            return None
        elif (al_wrap((total + al_len(head(r)))) > limit):
            return None
        elif al_truthy(tail(r)):
            return bytes_concat(reverse(cons(head(r), acc)))
        else:
            return acr_h3__read_to_fin(c, sid, cons(head(r), acc), al_wrap((total + al_len(head(r)))), limit, deadline)

# Outcome of examining the start of a control stream buffer: code 0 means more data is needed, 1
# means one frame was consumed (next offset, GOAWAY id or -1, SETTINGS flag), and any code >= 256
# is the H3 error to close the connection with.
@dataclass(frozen=True)
class AcrH3__H3CtlStep:
    code: int
    next: int
    goaway: int
    settings: bool

# Largest control stream buffer kept while waiting for a frame to complete (64 KiB).
# local
def acr_h3__ctl_buf_max() -> int:
    return 65536

# H3 error for a complete control frame that failed to decode: malformed SETTINGS is
# H3_SETTINGS_ERROR, other malformed known frames H3_FRAME_ERROR and reserved HTTP/2 or
# PUSH_PROMISE types H3_FRAME_UNEXPECTED, all preceded by the SETTINGS-first rule.
# local
def acr_h3__bad_ctl_code(buf: str, got: bool) -> int:
    t1 = q.quic_vlq_decode(buf, 0)
    ft = (-1 if (t1 is None) else head(t1))
    if al_num_eq(ft, 4):
        if al_truthy(got):
            return 261
        else:
            return 265
    elif (not al_truthy(got)):
        return 266
    elif (al_num_eq(ft, 3) or al_num_eq(ft, 7) or al_num_eq(ft, 13)):
        return 262
    else:
        return 261

# Declared payload length of the frame at the start of buf, or -1 while its header is incomplete.
# local
def acr_h3__declared_len(buf: str) -> int:
    return acr_h3__with_vlq_pair(t1(l1), buf, 0, (-1 if (l1 is None) else head(l1)))

# Apply the control stream rules (RFC 9114 Sections 5.2, 6.2.1, 7.2) to the first frame in buf:
# SETTINGS must come first and only once, DATA/HEADERS are unexpected, and a buffer or declared frame
# payload over 64 KiB is H3_EXCESSIVE_LOAD before anything is decoded. A GOAWAY id may never exceed
# the previous one (last, -1 = none) and a client (the receiving side is a client) needs a
# client-initiated bidirectional stream id in GOAWAY (else H3_ID_ERROR) and never accepts MAX_PUSH_ID.
# local
def acr_h3__control_next(buf: str, got: bool, client: bool, last: int) -> AcrH3__H3CtlStep:
    st = acr_h3__frame_status(buf, 0)
    if (st < 0):
        return acr_h3__make_h3ctlstep(262, 0, -1, None)
    elif (acr_h3__declared_len(buf) > acr_h3__ctl_buf_max()):
        return acr_h3__make_h3ctlstep(263, 0, -1, None)
    elif al_num_eq(st, 0):
        if (al_len(buf) > al_wrap((acr_h3__ctl_buf_max() + 16))):
            return acr_h3__make_h3ctlstep(263, 0, -1, None)
        else:
            return acr_h3__make_h3ctlstep(0, 0, -1, None)
    else:
        r = acr_h3__frame_at(buf, 0)
        if (r is None):
            return acr_h3__make_h3ctlstep(acr_h3__bad_ctl_code(buf, got), 0, -1, None)
        else:
            nx = tail(r)
            match head(r):
                case AcrH3__H3Settings(_):
                    if al_truthy(got):
                        return acr_h3__make_h3ctlstep(261, 0, -1, None)
                    else:
                        return acr_h3__make_h3ctlstep(1, nx, -1, True)
                case AcrH3__H3Goaway(id):
                    if (not al_truthy(got)):
                        return acr_h3__make_h3ctlstep(266, 0, -1, None)
                    elif ((al_truthy(client) and (not al_num_eq((id & 3), 0))) or ((last >= 0) and (id > last))):
                        return acr_h3__make_h3ctlstep(264, 0, -1, None)
                    else:
                        return acr_h3__make_h3ctlstep(1, nx, id, None)
                case AcrH3__H3Unknown(_, _):
                    if al_truthy(got):
                        return acr_h3__make_h3ctlstep(1, nx, -1, None)
                    else:
                        return acr_h3__make_h3ctlstep(266, 0, -1, None)
                case AcrH3__H3MaxPushId(_):
                    if (not al_truthy(got)):
                        return acr_h3__make_h3ctlstep(266, 0, -1, None)
                    elif al_truthy(client):
                        return acr_h3__make_h3ctlstep(261, 0, -1, None)
                    else:
                        return acr_h3__make_h3ctlstep(1, nx, -1, None)
                case AcrH3__H3CancelPush(_):
                    if al_truthy(got):
                        return acr_h3__make_h3ctlstep(1, nx, -1, None)
                    else:
                        return acr_h3__make_h3ctlstep(266, 0, -1, None)
                case _:
                    return acr_h3__make_h3ctlstep((261 if al_truthy(got) else 266), 0, -1, None)

# Fold control-next over a whole buffer, returning the first H3 error code or 0.
# local
def acr_h3__ctl_check(buf: str, got: bool, client: bool, last: int) -> int:
    s = acr_h3__control_next(buf, got, client, last)
    if al_num_eq(acr_h3__h3ctlstep_code(s), 1):
        return acr_h3__ctl_check(al_sub(buf, acr_h3__h3ctlstep_next(s), al_len(buf)), (got if al_truthy(got) else acr_h3__h3ctlstep_settings(s)), client, (acr_h3__h3ctlstep_goaway(s) if (acr_h3__h3ctlstep_goaway(s) >= 0) else last))
    else:
        return acr_h3__h3ctlstep_code(s)

# Test hook: run the control stream rules a server applies to a client's control stream bytes
# (after the stream type); returns the H3 error code the connection would close with, or 0.
def acr_h3__h3_control_check(buf: str) -> int:
    return acr_h3__ctl_check(buf, None, None, -1)

# Test hook: the control stream rules a client applies to a server's control stream bytes.
def acr_h3__h3_control_check_client(buf: str) -> int:
    return acr_h3__ctl_check(buf, None, True, -1)

# H3 error for a new peer unidirectional stream of type ty given the critical types already seen:
# push streams and duplicate control/QPACK streams are H3_STREAM_CREATION_ERROR (259), else 0.
def acr_h3__h3_uni_check(claimed: list[int], ty: int) -> int:
    if al_num_eq(ty, 1):
        return 259
    elif ((al_num_eq(ty, 0) or al_num_eq(ty, 2) or al_num_eq(ty, 3)) and
        (not (member(ty, claimed) is None))):
        return 259
    else:
        return 0

# True while the QUIC connection is still open (a closed or vanished connection ends reads quietly).
# local
# !caps: (!io !actors)
def acr_h3__conn_open(c: q.Quicconn) -> bool:
    st = q.quic_stats(c)
    return (al_bool((not (st is None))) and al_bool((q.quicstats_state(st) < 2)))

# A critical stream ended: close with H3_CLOSED_CRITICAL_STREAM unless the connection is already closing.
# local
# !caps: (!io !actors)
def acr_h3__critical_closed(c: q.Quicconn) -> str:
    if al_truthy(acr_h3__conn_open(c)):
        q.quic_close(c, 260, "critical stream closed")
        return sym("error")
    else:
        return sym("closed")

# Read and act on a peer control stream: SETTINGS first, GOAWAY reported to owner; violations close
# the connection with the H3 error from control-next, and the stream ending closes it with 260.
# local
# !caps: (!io !actors)
def acr_h3__control_loop(c: q.Quicconn, sid: int, buf: str, got_settings: bool, owner: Pid[AcrH3__H3Ctl], client: bool, last: int) -> str:
    s = acr_h3__control_next(buf, got_settings, client, last)
    code = acr_h3__h3ctlstep_code(s)
    if (code >= 256):
        q.quic_close(c, code, "control stream error")
        return sym("error")
    elif al_num_eq(code, 1):
        if (acr_h3__h3ctlstep_goaway(s) >= 0):
            send(owner, AcrH3__H3GoawaySeen(acr_h3__h3ctlstep_goaway(s)))
        return acr_h3__control_loop(c, sid, al_sub(buf, acr_h3__h3ctlstep_next(s), al_len(buf)), (got_settings if al_truthy(got_settings) else acr_h3__h3ctlstep_settings(s)), owner, client, (acr_h3__h3ctlstep_goaway(s) if (acr_h3__h3ctlstep_goaway(s) >= 0) else last))
    else:
        r = q.quic_stream_recv(c, sid, 30000)
        if (r is None):
            return acr_h3__critical_closed(c)
        elif al_truthy(tail(r)):
            return acr_h3__critical_closed(c)
        else:
            return acr_h3__control_loop(c, sid, (buf + head(r)), got_settings, owner, client, last)

# Discard the rest of an unknown unidirectional stream.
# local
# !caps: (!io !actors)
def acr_h3__drain_loop(c: q.Quicconn, sid: int) -> str:
    r = q.quic_stream_recv(c, sid, 30000)
    if ((r is None) or al_truthy(tail(r))):
        return sym("done")
    else:
        return acr_h3__drain_loop(c, sid)

# Discard QPACK encoder/decoder instructions (the dynamic table is disabled); the stream ending is
# H3_CLOSED_CRITICAL_STREAM.
# local
# !caps: (!io !actors)
def acr_h3__critical_drain(c: q.Quicconn, sid: int) -> str:
    r = q.quic_stream_recv(c, sid, 30000)
    if ((r is None) or al_truthy(tail(r))):
        return acr_h3__critical_closed(c)
    else:
        return acr_h3__critical_drain(c, sid)

# Ask the connection owner to register a critical stream type; returns the H3 error code (0 = ok,
# -1 when the owner did not answer).
# local
# !caps: (!io !actors)
def acr_h3__claim_type(owner: Pid[AcrH3__H3Ctl], ty: int) -> int:
    tag = sys_time_ns()
    send(owner, AcrH3__H3Claim(self(), tag, ty))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return -1
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH3__H3Ok(tg, v) if al_num_eq(tg, tag):
                return v

# Peer unidirectional stream: dispatch on the stream type varint (at most 8 bytes; larger types
# are unknown and drained); control and QPACK streams are registered with the owner first.
# local
# !caps: (!io !actors)
def acr_h3__uni_stream(c: q.Quicconn, sid: int, owner: Pid[AcrH3__H3Ctl], buf: str, client: bool) -> str:
    ty = q.quic_vlq_decode(buf, 0)
    if ((ty is None) and (al_len(buf) >= 8)):
        return acr_h3__drain_loop(c, sid)
    elif (ty is None):
        r = q.quic_stream_recv(c, sid, 30000)
        if ((r is None) or (al_truthy(tail(r)) and al_num_eq(al_len(head(r)), 0))):
            return sym("closed")
        else:
            return acr_h3__uni_stream(c, sid, owner, (buf + head(r)), client)
    elif (head(ty) > 3):
        return acr_h3__drain_loop(c, sid)
    else:
        code = acr_h3__claim_type(owner, head(ty))
        rest = al_sub(buf, tail(ty), al_len(buf))
        if (code < 0):
            return sym("closed")
        elif (code > 0):
            q.quic_close(c, code, "unidirectional stream not allowed")
            return sym("error")
        elif al_num_eq(head(ty), 0):
            return acr_h3__control_loop(c, sid, rest, None, owner, client, -1)
        else:
            return acr_h3__critical_drain(c, sid)

# Largest request (frames as received) one stream may buffer before it is refused (16 MiB).
# local
def acr_h3__max_request_bytes() -> int:
    return 16777216

# Default request-body bytes one server connection may buffer across all of its unfinished request
# streams (16 MiB, the acr_h2 per-connection cap; acr-h3-start-opts sets another); without it a single peer
# could pin up to 100 streams x 16 MiB, since QUIC keeps granting credit while each stream's reader consumes.
# local
def acr_h3__conn_body_budget() -> int:
    return 16777216

# Bytes each request stream buffers before charging the connection budget, and the reservation step
# after that, so requests up to 64 KiB never message the connection actor.
# local
def acr_h3__body_quantum() -> int:
    return 65536

# Ask the connection actor to reserve n more buffered request bytes for this stream; nil when the
# connection budget is exhausted or the actor does not answer.
# local
# !caps: (!io !actors)
def acr_h3__reserve(owner: Pid[AcrH3__H3Ctl], n: int) -> bool:
    tag = sys_time_ns()
    send(owner, AcrH3__H3Charge(self(), tag, n))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH3__H3Ok(tg, v) if al_num_eq(tg, tag):
                return al_bool(al_num_eq(v, 1))

# Outcome of reading one request stream: the frames (nil on error, timeout, size limit or refusal),
# the bytes reserved from the connection budget (to release) and whether the budget refused it.
@dataclass(frozen=True)
class AcrH3__H3Body:
    wire: str | None
    held: int
    refused: bool

# Server read-to-fin: past the free first quantum, buffered bytes are reserved from the connection
# budget one quantum at a time, and a refusal stops buffering at once.
# local
# !caps: (!io !actors)
def acr_h3__read_request(c: q.Quicconn, sid: int, owner: Pid[AcrH3__H3Ctl], acc: list[str], total: int, held: int, deadline: int) -> AcrH3__H3Body:
    left = al_wrap((al_wrap((deadline - sys_time_ns())) // 1000000))
    if (left <= 0):
        return acr_h3__make_h3body(None, held, None)
    else:
        r = q.quic_stream_recv(c, sid, (left if (left < 5000) else 5000))
        if (r is None):
            return acr_h3__make_h3body(None, held, None)
        else:
            n = al_wrap((total + al_len(head(r))))
            need = al_wrap((n - al_wrap((acr_h3__body_quantum() + held))))
            grant = (
                0
                if (need <= 0)
                else al_wrap((acr_h3__body_quantum() * al_wrap((al_wrap((need + al_wrap((acr_h3__body_quantum() - 1)))) // acr_h3__body_quantum()))))
            )
            if (n > acr_h3__max_request_bytes()):
                return acr_h3__make_h3body(None, held, None)
            elif ((grant > 0) and (not al_truthy(acr_h3__reserve(owner, grant)))):
                return acr_h3__make_h3body(None, held, True)
            elif al_truthy(tail(r)):
                return acr_h3__make_h3body(bytes_concat(reverse(cons(head(r), acc))), al_wrap((held + grant)), None)
            else:
                return acr_h3__read_request(c, sid, owner, cons(head(r), acc), n, al_wrap((held + grant)), deadline)

# Discard the rest of a refused request stream until FIN, reset or the deadline: without
# STOP_SENDING the peer keeps sending, and only reading returns that flow-control credit.
# local
# !caps: (!io !actors)
def acr_h3__drain_until(c: q.Quicconn, sid: int, deadline: int) -> str:
    left = al_wrap((al_wrap((deadline - sys_time_ns())) // 1000000))
    if (left <= 0):
        return sym("drained")
    else:
        r = q.quic_stream_recv(c, sid, (left if (left < 5000) else 5000))
        if ((r is None) or al_truthy(tail(r))):
            return sym("drained")
        else:
            return acr_h3__drain_until(c, sid, deadline)

# Request stream actor: read within the connection budget, release the reservation, run the
# handler and write the response with FIN. A frame that may not appear on a request stream closes the
# connection with its H3 error code; a malformed or oversized request resets the stream with
# H3_MESSAGE_ERROR and a budget refusal with H3_EXCESSIVE_LOAD, then the rest is drained.
# The !e parameter publishes the handler's capabilities, so calling it needs no dynamic dispatch.
# local
# !caps: (!io !actors !e)
def acr_h3__request_actor(c: q.Quicconn, sid: int, owner: Pid[AcrH3__H3Ctl], handler: Callable[[AcrH3__H3Request], AcrH3__H3Response]) -> str:
    deadline = al_wrap((sys_time_ns() + 30000000000))
    rd = acr_h3__read_request(c, sid, owner, None, 0, 0, deadline)
    _rel = (
        send(owner, AcrH3__H3Charge(self(), 0, al_wrap((0 - acr_h3__h3body_held(rd)))))
        if (acr_h3__h3body_held(rd) > 0)
        else None
    )
    wire = acr_h3__h3body_wire(rd)
    code = (0 if (wire is None) else acr_h3__request_frame_code(wire, 0, None))
    req = (None if ((wire is None) or (code > 0)) else acr_h3__h3_parse_request(wire))
    if (code > 0):
        q.quic_close(c, code, "frame not allowed on request stream")
        return sym("error")
    elif (req is None):
        q.quic_stream_reset(c, sid, (263 if al_truthy(acr_h3__h3body_refused(rd)) else 270))
        if (wire is None):
            return acr_h3__drain_until(c, sid, deadline)
        else:
            return sym("malformed")
    else:
        resp = handler(req)
        q.quic_stream_send(
            c,
            sid,
            acr_h3__response_wire(resp, al_equal(acr_h3__h3request_method(req), "HEAD")),
            True
        )
        return sym("served")

# Per-connection request-body accounting: the byte cap, the bytes currently reserved and each request
# actor's share (released when its body is complete or the actor exits).
@dataclass(frozen=True)
class AcrH3__H3Budget:
    cap: int
    held: int
    charged: dict[Pid[AcrH3__H3Ack], int]

# Apply one H3Charge of n bytes from requester r (n <= 0 releases at most what r holds): returns
# (reply . budget), reply 1 when granted and 0 when the cap would be exceeded.
# local
def acr_h3__budget_step(b: AcrH3__H3Budget, r: Pid[AcrH3__H3Ack], n: int) -> tuple[int, AcrH3__H3Budget]:
    charged = acr_h3__h3budget_charged(b)
    held = acr_h3__h3budget_held(b)
    have = al_map_get_or(charged, r, 0)
    d = ((n if (al_wrap((held + n)) <= acr_h3__h3budget_cap(b)) else 0) if (n > 0) else (al_wrap((0 - have)) if (have < al_wrap((0 - n))) else n))
    left = al_wrap((have + d))
    return cons(
        (1 if ((n <= 0) or (d > 0)) else 0),
        acr_h3__make_h3budget(
            acr_h3__h3budget_cap(b),
            al_wrap((held + d)),
            (map_put(charged, r, left) if (left > 0) else (map_del(charged, r) if (r in charged) else charged))
        )
    )

# Release whatever an exited request actor p still held.
# local
def acr_h3__budget_drop(b: AcrH3__H3Budget, p: Pid[AcrH3__H3Ack]) -> AcrH3__H3Budget:
    charged = acr_h3__h3budget_charged(b)
    if (p in charged):
        return acr_h3__make_h3budget(
            acr_h3__h3budget_cap(b),
            al_wrap((acr_h3__h3budget_held(b) - charged.get(p))),
            map_del(charged, p)
        )
    else:
        return b

# Remove one entry from a request tracking map if present.
# local
def acr_h3__untrack(active: dict[Pid[AcrH3__H3Ctl], int], p: Pid[AcrH3__H3Ctl]) -> dict[Pid[AcrH3__H3Ctl], int]:
    if (p in active):
        return map_del(active, p)
    else:
        return active

# Wait for in-flight requests to finish (bounded), then close with H3_NO_ERROR. Budget requests keep
# being answered so uploads already in flight can complete during the drain.
# local
# !caps: (!io !actors)
def acr_h3__conn_drain(c: q.Quicconn, active: dict[Pid[AcrH3__H3Ctl], int], deadline: int, bud: AcrH3__H3Budget) -> bool:
    if (al_num_eq(al_len(map_keys(active)), 0) or (sys_time_ns() >= deadline)):
        return q.quic_close(c, 256, "server shutdown")
    else:
        __xar_msg = recv_timeout(50)  # recv-match
        if __xar_msg is None:
            return acr_h3__conn_drain(c, active, deadline, bud)
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [_xa_m0, p, _] if _xa_m0 == sym("down"):
                    return acr_h3__conn_drain(c, acr_h3__untrack(active, p), deadline, acr_h3__budget_drop(bud, p))
                case AcrH3__H3Charge(reply, rtag, n):
                    r = acr_h3__budget_step(bud, reply, n)
                    if (n > 0):
                        send(reply, AcrH3__H3Ok(rtag, head(r)))
                    return acr_h3__conn_drain(c, active, deadline, tail(r))

# Per-connection server actor: control stream, request dispatch, critical unidirectional stream
# registration (claimed types), the request-body budget and graceful GOAWAY shutdown.
# local
# !caps: (!io !actors !e)
def acr_h3__server_conn(c: q.Quicconn, handler: Callable[[AcrH3__H3Request], AcrH3__H3Response], ctl_sid: int, tag: int, active: dict[Pid[AcrH3__H3Ctl], int], max_bidi: int, claimed: list[int], bud: AcrH3__H3Budget) -> str:
    __xar_msg = recv_timeout(60000)  # recv-match
    if __xar_msg is None:
        return acr_h3__server_conn(c, handler, ctl_sid, tag, active, max_bidi, claimed, bud)
    else:
        __xar_m = __xar_msg[1]
        if (False and al_num_eq(tg, tag)):
            if (sid >= 0):
                me = self()
                p = (
                    spawn((lambda : acr_h3__uni_stream(c, sid, me, "", None)), None)
                    if al_num_eq((sid & 2), 2)
                    else spawn((lambda : acr_h3__request_actor(c, sid, me, handler)), None)
                )
                ntag = sys_time_ns()
                monitor(p)
                q.quic_accept_stream_async(c, ntag, 1000)
                return acr_h3__server_conn(c, handler, ctl_sid, ntag, (active if al_num_eq((sid & 2), 2) else map_put(active, p, sid)), (max_bidi if al_num_eq((sid & 2), 2) else (sid if (sid > max_bidi) else max_bidi)), claimed, bud)
            else:
                if (not al_truthy(acr_h3__conn_open(c))):
                    return sym("closed")
                else:
                    ntag = sys_time_ns()
                    q.quic_accept_stream_async(c, ntag, 1000)
                    return acr_h3__server_conn(c, handler, ctl_sid, ntag, active, max_bidi, claimed, bud)
        elif isinstance(__xar_m, AcrH3__H3Claim):
            reply = __xar_m.reply
            rtag = __xar_m.tag
            ty = __xar_m.ty
            code = acr_h3__h3_uni_check(claimed, ty)
            send(reply, AcrH3__H3Ok(rtag, code))
            return acr_h3__server_conn(c, handler, ctl_sid, tag, active, max_bidi, (cons(ty, claimed) if al_num_eq(code, 0) else claimed), bud)
        elif isinstance(__xar_m, AcrH3__H3Charge):
            reply = __xar_m.reply
            rtag = __xar_m.tag
            n = __xar_m.n
            r = acr_h3__budget_step(bud, reply, n)
            if (n > 0):
                send(reply, AcrH3__H3Ok(rtag, head(r)))
            return acr_h3__server_conn(c, handler, ctl_sid, tag, active, max_bidi, claimed, tail(r))
        elif (is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))):
            p = head(tail(__xar_m))
            reason = head(tail(tail(__xar_m)))
            if ((p in active) and (not al_eq(reason, sym("normal")))):
                q.quic_stream_reset(c, active.get(p), 258)
            return acr_h3__server_conn(c, handler, ctl_sid, tag, acr_h3__untrack(active, p), max_bidi, claimed, acr_h3__budget_drop(bud, p))
        elif isinstance(__xar_m, AcrH3__H3Stop):
            reply = __xar_m.reply
            rtag = __xar_m.tag
            goaway = (0 if (max_bidi < 0) else al_wrap((max_bidi + 4)))
            q.quic_stream_send(c, ctl_sid, acr_h3__h3_encode_frame(AcrH3__H3Goaway(goaway)), None)
            acr_h3__conn_drain(c, active, al_wrap((sys_time_ns() + 5000000000)), bud)
            send(reply, AcrH3__H3Ok(rtag, goaway))
            return sym("stopped")
        elif isinstance(__xar_m, AcrH3__H3GoawaySeen):
            return acr_h3__server_conn(c, handler, ctl_sid, tag, active, max_bidi, claimed, bud)
        else:
            return None

# Per-connection actor entry: open the control stream, then serve with a request-body budget of cap bytes.
# local
# !caps: (!io !actors !e)
def acr_h3__server_conn_start(c: q.Quicconn, handler: Callable[[AcrH3__H3Request], AcrH3__H3Response], cap: int) -> str:
    ctl = q.quic_open_stream(c, None)
    tag = sys_time_ns()
    if (ctl < 0):
        q.quic_close(c, 259, "cannot open control stream")
        return sym("error")
    else:
        q.quic_stream_send(c, ctl, acr_h3__control_preface(), None)
        q.quic_accept_stream_async(c, tag, 1000)
        return acr_h3__server_conn(c, handler, ctl, tag, {}, -1, None, acr_h3__make_h3budget(cap, 0, {}))

# Ask every connection actor to shut down gracefully, all at once.
# local
# !caps: !actors
def acr_h3__send_stops(ps: list[Pid[AcrH3__H3Ctl]], tag: int) -> bool:
    if (ps is None):
        return True
    else:
        send(head(ps), AcrH3__H3Stop(self(), tag))
        return acr_h3__send_stops(tail(ps), tag)

# Wait (bounded by deadline) until every connection actor acknowledged or exited.
# local
# !caps: (!io !actors)
def acr_h3__await_stops(ps: list[Pid[AcrH3__H3Ctl]], tag: int, deadline: int) -> bool:
    left = al_wrap((al_wrap((deadline - sys_time_ns())) // 1000000))
    if ((ps is None) or (left <= 0)):
        return al_bool((ps is None))
    else:
        __xar_msg = recv_timeout(left)  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [_xa_m0, p, _] if _xa_m0 == sym("down"):
                    return acr_h3__await_stops(acr_h3__remove_pid(ps, p, None), tag, deadline)
                case AcrH3__H3Ok(tg, _) if al_num_eq(tg, tag):
                    return acr_h3__await_stops(ps, tag, deadline)

# Remove a pid from a list.
# local
def acr_h3__remove_pid(ps: list[Pid[AcrH3__H3Ctl]], p: Pid[AcrH3__H3Ctl], acc: list[Pid[AcrH3__H3Ctl]]) -> list[Pid[AcrH3__H3Ctl]]:
    if (ps is None):
        return reverse(acc)
    elif al_equal(head(ps), p):
        return acr_h3__remove_pid(tail(ps), p, acc)
    else:
        return acr_h3__remove_pid(tail(ps), p, cons(head(ps), acc))

# Acceptor actor: accept QUIC connections and spawn a server actor (request-body budget cap) for each
# until stopped.
# local
# !caps: (!io !actors !e)
def acr_h3__acceptor(l: q.Quiclistener, handler: Callable[[AcrH3__H3Request], AcrH3__H3Response], tag: int, conns: list[Pid[AcrH3__H3Ctl]], cap: int) -> str:
    __xar_msg = recv_timeout(60000)  # recv-match
    if __xar_msg is None:
        return acr_h3__acceptor(l, handler, tag, conns, cap)
    else:
        __xar_m = __xar_msg[1]
        if (False and al_num_eq(tg, tag)):
            ntag = sys_time_ns()
            q.quic_accept_async(l, ntag, 1000)
            if al_truthy(pidp(p)):
                qc = q.make_quicconn(p, None)
                cp = spawn((lambda : acr_h3__server_conn_start(qc, handler, cap)), None)
                monitor(cp)
                return acr_h3__acceptor(l, handler, ntag, cons(cp, conns), cap)
            else:
                return acr_h3__acceptor(l, handler, ntag, conns, cap)
        elif (is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))):
            p = head(tail(__xar_m))
            return acr_h3__acceptor(l, handler, tag, acr_h3__remove_pid(conns, p, None), cap)
        elif isinstance(__xar_m, AcrH3__H3Stop):
            reply = __xar_m.reply
            rtag = __xar_m.tag
            tag2 = sys_time_ns()
            acr_h3__send_stops(conns, tag2)
            acr_h3__await_stops(conns, tag2, al_wrap((sys_time_ns() + 20000000000)))
            q.quic_listener_close(l)
            send(reply, AcrH3__H3Ok(rtag, al_len(conns)))
            return sym("stopped")
        else:
            return None

# Start an HTTP/3 server on 127.0.0.1-or-any host:port with an Ed25519 identity config, holding at most
# max-buffered bytes of unfinished request bodies per connection (a request past it is refused with
# H3_EXCESSIVE_LOAD, so it also bounds the largest request body).
# !caps: (!io !actors !fs-ro !e)
def acr_h3__acr_h3_start_opts(host: str, port: int, cfg: q.Quicconfig, handler: Callable[[AcrH3__H3Request], AcrH3__H3Response], max_buffered: int) -> AcrH3__H3Server | None:
    l = q.quic_listen(host, port, cfg)
    cap = (0 if (max_buffered < 0) else max_buffered)
    if (l is None):
        return None
    else:
        p = spawn(
            (lambda : (
                lambda tag:
                    (q.quic_accept_async(l, tag, 1000), acr_h3__acceptor(l, handler, tag, None, cap))[-1]
            )(sys_time_ns())),
            None
        )
        return acr_h3__make_h3server(l, p, q.quic_listener_port(l))

# Start an HTTP/3 server with the default 16 MiB per-connection request-body budget.
# !caps: (!io !actors !fs-ro !e)
def acr_h3__acr_h3_start(host: str, port: int, cfg: q.Quicconfig, handler: Callable[[AcrH3__H3Request], AcrH3__H3Response]) -> AcrH3__H3Server | None:
    return acr_h3__acr_h3_start_opts(host, port, cfg, handler, acr_h3__conn_body_budget())

# Bound UDP port of a server.
def acr_h3__acr_h3_port(s: AcrH3__H3Server) -> int:
    return acr_h3__h3server_port(s)

# Gracefully stop: GOAWAY on every connection, drain in-flight requests, CONNECTION_CLOSE
# with H3_NO_ERROR, then close the listener. Returns t once stopped.
# !caps: (!io !actors)
def acr_h3__acr_h3_stop(s: AcrH3__H3Server) -> bool:
    tag = sys_time_ns()
    send(acr_h3__h3server_pid(s), AcrH3__H3Stop(self(), tag))
    __xar_msg = recv_timeout(30000)  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH3__H3Ok(tg, _) if al_num_eq(tg, tag):
                return True

# Client helper actor: read server unidirectional streams (a server-initiated bidirectional stream is
# H3_STREAM_CREATION_ERROR, RFC 9114 Section 6.1), register critical stream types and remember the
# GOAWAY id (-1 = none, validated by control-next); once the QUIC connection is gone (negative accept reply, :DOWN
# of the monitored QUIC actor, or a failed liveness check on the idle timeout) it stops polling.
# local
# !caps: (!io !actors)
def acr_h3__client_ctl(c: q.Quicconn, tag: int, goaway: int, claimed: list[int]) -> str:
    __xar_msg = recv_timeout(60000)  # recv-match
    if __xar_msg is None:
        if al_truthy(acr_h3__conn_open(c)):
            return acr_h3__client_ctl(c, tag, goaway, claimed)
        else:
            return acr_h3__client_ctl_closed(goaway)
    else:
        __xar_m = __xar_msg[1]
        if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("down")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and
            (lambda p: al_equal(p, q.quicconn_pid(c)))(head(tail(__xar_m)))):
            p = head(tail(__xar_m))
            return acr_h3__client_ctl_closed(goaway)
        elif (False and al_num_eq(tg, tag)):
            if ((sid < 0) and (not al_truthy(acr_h3__conn_open(c)))):
                return acr_h3__client_ctl_closed(goaway)
            elif ((sid >= 0) and al_num_eq((sid & 2), 0)):
                q.quic_close(c, 259, "server-initiated bidirectional stream")
                return acr_h3__client_ctl_closed(goaway)
            else:
                ntag = sys_time_ns()
                me = self()
                if (sid >= 0):
                    spawn((lambda : acr_h3__uni_stream(c, sid, me, "", True)), None)
                q.quic_accept_stream_async(c, ntag, 1000)
                return acr_h3__client_ctl(c, ntag, goaway, claimed)
        elif isinstance(__xar_m, AcrH3__H3Claim):
            reply = __xar_m.reply
            rtag = __xar_m.tag
            ty = __xar_m.ty
            code = acr_h3__h3_uni_check(claimed, ty)
            send(reply, AcrH3__H3Ok(rtag, code))
            return acr_h3__client_ctl(c, tag, goaway, (cons(ty, claimed) if al_num_eq(code, 0) else claimed))
        elif isinstance(__xar_m, AcrH3__H3GoawaySeen):
            id = __xar_m.id
            if ((goaway >= 0) and (id > goaway)):
                q.quic_close(c, 264, "GOAWAY id increased")
                return acr_h3__client_ctl(c, tag, goaway, claimed)
            else:
                return acr_h3__client_ctl(c, tag, id, claimed)
        elif isinstance(__xar_m, AcrH3__H3Query):
            reply = __xar_m.reply
            rtag = __xar_m.tag
            send(reply, AcrH3__H3Ok(rtag, goaway))
            return acr_h3__client_ctl(c, tag, goaway, claimed)
        elif isinstance(__xar_m, AcrH3__H3Polling):
            reply = __xar_m.reply
            rtag = __xar_m.tag
            send(reply, AcrH3__H3Ok(rtag, 1))
            return acr_h3__client_ctl(c, tag, goaway, claimed)
        elif isinstance(__xar_m, AcrH3__H3Stop):
            reply = __xar_m.reply
            rtag = __xar_m.tag
            send(reply, AcrH3__H3Ok(rtag, goaway))
            return sym("stopped")
        else:
            return None

# Client helper after the QUIC connection closed: answer queries without polling the connection and
# exit on H3Stop or after 60 s without messages.
# local
# !caps: !actors
def acr_h3__client_ctl_closed(goaway: int) -> str:
    __xar_msg = recv_timeout(60000)  # recv-match
    if __xar_msg is None:
        return sym("closed")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH3__H3GoawaySeen(id):
                return acr_h3__client_ctl_closed((id if (goaway < 0) else goaway))
            case AcrH3__H3Claim(reply, rtag, _):
                send(reply, AcrH3__H3Ok(rtag, 0))
                return acr_h3__client_ctl_closed(goaway)
            case AcrH3__H3Query(reply, rtag):
                send(reply, AcrH3__H3Ok(rtag, goaway))
                return acr_h3__client_ctl_closed(goaway)
            case AcrH3__H3Polling(reply, rtag):
                send(reply, AcrH3__H3Ok(rtag, 0))
                return acr_h3__client_ctl_closed(goaway)
            case AcrH3__H3Stop(reply, rtag):
                send(reply, AcrH3__H3Ok(rtag, goaway))
                return sym("closed")

# Connect to an HTTP/3 server: QUIC handshake (ALPN from cfg), control stream with SETTINGS.
# !caps: (!io !actors !fs-ro)
def acr_h3__acr_h3_connect(host: str, port: int, cfg: q.Quicconfig, tmo: int) -> AcrH3__H3Client | None:
    c = q.quic_connect(host, port, cfg, tmo)
    if (c is None):
        return None
    else:
        ctl = q.quic_open_stream(c, None)
        if ((ctl < 0) or (not al_truthy(q.quic_stream_send(c, ctl, acr_h3__control_preface(), None)))):
            q.quic_close(c, 258, "control stream")
            return None
        else:
            p = spawn(
                (lambda : (
                    lambda tag:
                        (monitor(q.quicconn_pid(c)), q.quic_accept_stream_async(c, tag, 1000), acr_h3__client_ctl(c, tag, -1, None))[-1]
                )(sys_time_ns())),
                None
            )
            return acr_h3__make_h3client(c, ctl, p, host)

# GOAWAY stream id received from the server, or -1 when none arrived yet.
# !caps: (!io !actors)
def acr_h3__acr_h3_goaway(cl: AcrH3__H3Client) -> int:
    tag = sys_time_ns()
    send(acr_h3__h3client_ctl(cl), AcrH3__H3Query(self(), tag))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return -1
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH3__H3Ok(tg, v) if al_num_eq(tg, tag):
                return v

# Diagnostic hook: 1 while the client helper still polls the QUIC connection for peer streams, 0
# once it noticed the connection is gone, -1 when the helper does not answer.
# !caps: (!io !actors)
def acr_h3__acr_h3_client_polling(cl: AcrH3__H3Client) -> int:
    tag = sys_time_ns()
    send(acr_h3__h3client_ctl(cl), AcrH3__H3Polling(self(), tag))
    __xar_msg = recv_timeout(5000)  # recv-match
    if __xar_msg is None:
        return -1
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH3__H3Ok(tg, v) if al_num_eq(tg, tag):
                return v

# Send one request on a new bidirectional stream and wait up to tmo ms for the full response.
# Returns nil after GOAWAY, on stream errors, malformed responses or timeout; a frame that may not
# appear on a request stream also closes the connection with its H3 error code.
# !caps: (!io !actors)
def acr_h3__acr_h3_request(cl: AcrH3__H3Client, method: str, path: str, headers: list[tuple[str, str]], body: str, tmo: int) -> AcrH3__H3Response | None:
    if (acr_h3__acr_h3_goaway(cl) >= 0):
        return None
    else:
        c = acr_h3__h3client_conn(cl)
        sid = q.quic_open_stream(c, True)
        fields = append(
            [
                cons(":method", method),
                cons(":scheme", "https"),
                cons(":authority", acr_h3__h3client_host(cl)),
                cons(":path", path)
            ],
            acr_h3__user_headers(acr_h3__lower_headers(headers, None), None),
            ([cons("content-length", str(al_len(body)))] if (al_len(body) > 0) else None)
        )
        wire = acr_h3__h3_encode_frames(cons(
            AcrH3__H3Headers(acr_h3__qpack_encode_field_section(fields)),
            acr_h3__data_frames(body, 0, None)
        ))
        if ((sid < 0) or (not al_truthy(q.quic_stream_send(c, sid, wire, True)))):
            return None
        else:
            resp = acr_h3__read_to_fin(c, sid, None, 0, 67108864, al_wrap((sys_time_ns() + al_wrap((tmo * 1000000)))))
            code = (0 if (resp is None) else acr_h3__request_frame_code(resp, 0, True))
            if (resp is None):
                return None
            elif (code > 0):
                q.quic_close(c, code, "frame not allowed on request stream")
                return None
            else:
                return acr_h3__h3_parse_response(resp, al_equal(method, "HEAD"))

# Close the client: GOAWAY on the control stream, then CONNECTION_CLOSE with H3_NO_ERROR.
# !caps: (!io !actors)
def acr_h3__acr_h3_close(cl: AcrH3__H3Client) -> bool:
    c = acr_h3__h3client_conn(cl)
    tag = sys_time_ns()
    q.quic_stream_send(
        c,
        acr_h3__h3client_ctl_sid(cl),
        acr_h3__h3_encode_frame(AcrH3__H3Goaway(0)),
        None
    )
    send(acr_h3__h3client_ctl(cl), AcrH3__H3Stop(self(), tag))
    __xar_msg = recv_timeout(2000)  # recv-match
    if __xar_msg is None:
        None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrH3__H3Ok(tg, _) if al_num_eq(tg, tag):
                True
    return q.quic_close(c, 256, "client done")

