# [Alien pure view (python) | 88 fns, 4 structs | 3 effectful]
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
def al_int(x):  # int: integers unchanged, f64 truncated toward zero, strings parsed leniently (leading space/tab/CR/LF skipped; "12abc" -> 12, "abc" -> 0)
    if type(x) is int: return x
    if type(x) is float:
        if x != x or x == float("inf") or x == float("-inf"): raise ValueError("int of a non-finite float")
        return int(x)
    if type(x) is str:
        i, n = 0, len(x)
        while i < n and x[i] in " \t\n\r": i += 1
        j = i + 1 if i < n and x[i] in "+-" else i
        k = j
        while k < n and "0" <= x[k] <= "9": k += 1
        return int(x[i:k]) if k > j else 0
    raise TypeError("int: unsupported operand")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls_asn1

# export: hostname-ip-literal, x509-endpoint-match, x509-hostname-match, pem-parse-certs, pem-load-system-ca, pem-parse-ec-key, x509-self-check, x509publickey, make-x509publickey, x509publickey-kind, x509publickey-key, x509publickey-exponent, x509certificate, x509certificate-tbs, x509certificate-sig-alg, x509certificate-signature, x509certificate-common-name, x509certificate-san-dns-names, x509certificate-san-ip-names, x509certificate-san-present, x509certificate-public-key, tls-extract-cert-ed25519-pub, x509-cert-pubkey, decimal-at, x509-now-seconds, x509-time-valid, x509pathres, make-x509pathres, x509pathres-ok, x509pathres-budget, x509-max-sig-checks, x509-issuer-eligible, x509-eku-permits, x509-without, x509-leaf-usage-ok, x509-parse-list, x509-parse-roots, x509-load-ca-argument, tls-extract-leaf-cert, tls-extract-cert-chain, x509extensions

import acr_net

import acr_tls_crypto

import result as r

import exp.x509_pqc as pqc

# Compare ASCII DNS names case-insensitively without allocating normalized copies.
# local
def acr_tls_asn1__dns_equal_loop(a: str, b: str, i: int) -> bool:
    return (
        True
        if al_num_eq(i, al_len(a))
        else (
            acr_tls_asn1__dns_equal_loop(a, b, al_wrap((i + 1)))
            if al_num_eq(ascii_lower_byte(al_at(a, i)), ascii_lower_byte(al_at(b, i)))
            else None
        )
    )

# Compare complete ASCII DNS names case-insensitively and reject embedded NUL bytes.
# local
def acr_tls_asn1__dns_equal(a: str, b: str) -> bool:
    return (
        (
            (acr_tls_asn1__dns_equal_loop(a, b, 0) if (bytes_find_byte(b, 0, 0) < 0) else None)
            if (bytes_find_byte(a, 0, 0) < 0)
            else None
        )
        if al_num_eq(al_len(a), al_len(b))
        else None
    )

# Parse one canonical IPv4 decimal octet (0..255, no leading zeros) at s[off..end).
# local
def acr_tls_asn1__parse_ipv4_octet(s: str, off: int, end: int, val: int, digits: int) -> tuple[int, int] | None:
    if (off >= end):
        if (digits > 0):
            return cons(val, off)
        else:
            return None
    else:
        c = al_at(s, off)
        if al_num_eq(c, 46):
            if (digits > 0):
                return cons(val, off)
            else:
                return None
        elif ((c >= 48) and (c <= 57)):
            if ((digits >= 3) or ((digits > 0) and al_num_eq(val, 0))):
                return None
            else:
                next = al_wrap((al_wrap((val * 10)) + al_wrap((c - 48))))
                if (next > 255):
                    return None
                else:
                    return acr_tls_asn1__parse_ipv4_octet(s, al_wrap((off + 1)), end, next, al_wrap((digits + 1)))
        else:
            return None

# Parse dotted-quad IPv4 literal into its 4-byte binary representation, or nil if not IPv4.
# local
def acr_tls_asn1__parse_ipv4_bytes(s: str) -> str | None:
    n = al_len(s)
    o1 = acr_tls_asn1__parse_ipv4_octet(s, 0, n, 0, 0)
    if ((o1 is None) or (tail(o1) >= n) or (not al_num_eq(al_at(s, tail(o1)), 46))):
        return None
    else:
        o2 = acr_tls_asn1__parse_ipv4_octet(s, al_wrap((tail(o1) + 1)), n, 0, 0)
        if ((o2 is None) or (tail(o2) >= n) or (not al_num_eq(al_at(s, tail(o2)), 46))):
            return None
        else:
            o3 = acr_tls_asn1__parse_ipv4_octet(s, al_wrap((tail(o2) + 1)), n, 0, 0)
            if ((o3 is None) or (tail(o3) >= n) or (not al_num_eq(al_at(s, tail(o3)), 46))):
                return None
            else:
                o4 = acr_tls_asn1__parse_ipv4_octet(s, al_wrap((tail(o3) + 1)), n, 0, 0)
                if ((o4 is None) or (not al_num_eq(tail(o4), n))):
                    return None
                else:
                    return (bytes_byte(head(o1)) + bytes_byte(head(o2)) + bytes_byte(head(o3)) + bytes_byte(head(o4)))

# Decode one ASCII hexadecimal digit to 0..15, or -1 on invalid input.
# local
def acr_tls_asn1__ipv6_hex_nibble(c: int) -> int:
    if ((c >= 48) and (c <= 57)):
        return al_wrap((c - 48))
    elif ((c >= 65) and (c <= 70)):
        return al_wrap((c - 55))
    elif ((c >= 97) and (c <= 102)):
        return al_wrap((c - 87))
    else:
        return -1

# Format one nibble 0..15 as a lowercase ASCII hex byte.
# local
def acr_tls_asn1__ipv6_nibble_char(n: int) -> str:
    return bytes_byte((al_wrap((48 + n)) if (n < 10) else al_wrap((87 + n))))

# Format a 16-byte binary IPv6 address as eight colon-separated 4-hex-digit groups.
# local
def acr_tls_asn1__format_ipv6_hex(raw: str, i: int, acc: list[str]) -> str:
    if (i >= 16):
        return bytes_concat(reverse(acc))
    else:
        hi = al_at(raw, i)
        lo = al_at(raw, al_wrap((i + 1)))
        grp = (acr_tls_asn1__ipv6_nibble_char((hi >> 4)) + acr_tls_asn1__ipv6_nibble_char((hi & 15)) + acr_tls_asn1__ipv6_nibble_char((lo >> 4)) + acr_tls_asn1__ipv6_nibble_char((lo & 15)))
        acc2 = (cons(grp, acc) if al_num_eq(i, 0) else cons(grp, cons(":", acc)))
        return acr_tls_asn1__format_ipv6_hex(raw, al_wrap((i + 2)), acc2)

# Parse one 1..4 hex-digit IPv6 group at s[off..end), returning (cons val next-off) or nil.
# local
def acr_tls_asn1__parse_ipv6_group(s: str, off: int, end: int, val: int, digits: int) -> tuple[int, int] | None:
    if (off >= end):
        if (digits > 0):
            return cons(val, off)
        else:
            return None
    else:
        c = al_at(s, off)
        if al_num_eq(c, 58):
            if (digits > 0):
                return cons(val, off)
            else:
                return None
        else:
            d = acr_tls_asn1__ipv6_hex_nibble(c)
            if ((d < 0) or (digits >= 4)):
                return None
            else:
                return acr_tls_asn1__parse_ipv6_group(s, al_wrap((off + 1)), end, (al_wrap((val << 4)) | d), al_wrap((digits + 1)))

# Parse colon-separated 16-bit IPv6 groups in non-empty slice s[off..end), returning nil on syntax error.
# local
def acr_tls_asn1__parse_ipv6_groups(s: str, off: int, end: int, acc: list[int]) -> list[int] | None:
    g = acr_tls_asn1__parse_ipv6_group(s, off, end, 0, 0)
    if (g is None):
        return None
    else:
        next = tail(g)
        acc2 = cons(head(g), acc)
        if al_num_eq(next, end):
            return reverse(acc2)
        elif (al_num_eq(al_at(s, next), 58) and (al_wrap((next + 1)) < end)):
            return acr_tls_asn1__parse_ipv6_groups(s, al_wrap((next + 1)), end, acc2)
        else:
            return None

# Prepend count zero 16-bit groups onto acc.
# local
def acr_tls_asn1__prepend_zeros(count: int, acc: list[int]) -> list[int]:
    if (count <= 0):
        return acc
    else:
        return acr_tls_asn1__prepend_zeros(al_wrap((count - 1)), cons(0, acc))

# Serialize a list of 16-bit big-endian IPv6 groups into a binary string.
# local
def acr_tls_asn1__encode_ipv6_groups(gs: list[int], acc: list[str]) -> str:
    if (gs is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls_asn1__encode_ipv6_groups(tail(gs), cons(bytes_u16_be(head(gs)), acc))

# Format a 16-bit value as four lowercase hex digits (one IPv6 group).
# local
def acr_tls_asn1__ipv6_hex16(v: int) -> str:
    return (acr_tls_asn1__ipv6_nibble_char(((v >> 12) & 15)) + acr_tls_asn1__ipv6_nibble_char(((v >> 8) & 15)) + acr_tls_asn1__ipv6_nibble_char(((v >> 4) & 15)) + acr_tls_asn1__ipv6_nibble_char((v & 15)))

# Index of the last ":" in s at or before byte i, or -1.
# local
def acr_tls_asn1__ipv6_last_colon(s: str, i: int) -> int:
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 58):
        return i
    else:
        return acr_tls_asn1__ipv6_last_colon(s, al_wrap((i - 1)))

# Rewrite the RFC 4291 section 2.2 trailing dotted quad (x:x:x:x:x:x:d.d.d.d, e.g. ::ffff:127.0.0.1) as its two
# 16-bit groups. Returns s unchanged when it has no dot, and "" (never a valid literal) when the text after the
# last colon is not a canonical IPv4 literal.
# local
def acr_tls_asn1__ipv6_expand_dotted_tail(s: str) -> str:
    if (bytes_find_byte(s, 0, 46) < 0):
        return s
    else:
        c = acr_tls_asn1__ipv6_last_colon(s, al_wrap((al_len(s) - 1)))
        v4 = (None if (c < 0) else acr_tls_asn1__parse_ipv4_bytes(al_sub(s, al_wrap((c + 1)), al_len(s))))
        if (v4 is None):
            return ""
        else:
            return (al_sub(s, 0, al_wrap((c + 1))) + acr_tls_asn1__ipv6_hex16((al_wrap((al_at(v4, 0) << 8)) | al_at(v4, 1))) + ":" + acr_tls_asn1__ipv6_hex16((al_wrap((al_at(v4, 2) << 8)) | al_at(v4, 3))))

# Parse an RFC 4291 IPv6 literal (supporting :: compression, a trailing dotted-quad IPv4 part and optional
# brackets) to 16 bytes, or nil.
# local
def acr_tls_asn1__parse_ipv6_bytes(s0: str) -> str | None:
    n0 = al_len(s0)
    s = acr_tls_asn1__ipv6_expand_dotted_tail((
        al_sub(s0, 1, al_wrap((n0 - 1)))
        if ((n0 >= 2) and al_num_eq(al_at(s0, 0), 91) and al_num_eq(al_at(s0, al_wrap((n0 - 1))), 93))
        else s0
    ))
    n = al_len(s)
    dpos = string_find(s, "::", 0)
    if (dpos < 0):
        gs = (None if al_num_eq(n, 0) else acr_tls_asn1__parse_ipv6_groups(s, 0, n, None))
        if ((gs is None) or (not al_num_eq(al_len(gs), 8))):
            return None
        else:
            return acr_tls_asn1__encode_ipv6_groups(gs, None)
    elif (string_find(s, "::", al_wrap((dpos + 2))) >= 0):
        return None
    else:
        rstart = al_wrap((dpos + 2))
        left_ok = al_bool(al_num_eq(dpos, 0))
        right_ok = al_bool(al_num_eq(rstart, n))
        left = (None if al_truthy(left_ok) else acr_tls_asn1__parse_ipv6_groups(s, 0, dpos, None))
        right = (None if al_truthy(right_ok) else acr_tls_asn1__parse_ipv6_groups(s, rstart, n, None))
        if (((not al_truthy(left_ok)) and (left is None)) or
            ((not al_truthy(right_ok)) and (right is None))):
            return None
        else:
            missing = al_wrap((8 - al_wrap((al_len(left) + al_len(right)))))
            if (missing <= 0):
                return None
            else:
                return acr_tls_asn1__encode_ipv6_groups(append(left, acr_tls_asn1__prepend_zeros(missing, right)), None)

# Return t if s is a valid IPv4 or IPv6 literal (or contains a colon), never misclassifying digit-leading DNS names.
def acr_tls_asn1__hostname_ip_literal(s: str) -> bool:
    return (
        al_bool((bytes_find_byte(s, 0, 58) >= 0)) or
        (
            al_bool((not (acr_tls_asn1__parse_ipv4_bytes(s) is None))) or
            al_bool((not (acr_tls_asn1__parse_ipv6_bytes(s) is None)))
        )
    )

# Drop one trailing root dot from an absolute DNS name; RFC 6125 compares names without it.
# local
def acr_tls_asn1__dns_strip_root_dot(s: str) -> str:
    if ((al_len(s) > 0) and al_num_eq(al_at(s, al_wrap((al_len(s) - 1))), 46)):
        return al_sub(s, 0, al_wrap((al_len(s) - 1)))
    else:
        return s

# Return t if DNS name s is empty or has an empty label (a leading or trailing dot, or two adjacent dots).
# local
def acr_tls_asn1__dns_empty_label_p(s: str) -> bool:
    return (
        al_bool(al_num_eq(al_len(s), 0)) or
        (
            al_bool(al_num_eq(al_at(s, 0), 46)) or
            (
                al_bool(al_num_eq(al_at(s, al_wrap((al_len(s) - 1))), 46)) or
                al_bool((string_find(s, "..", 0) >= 0))
            )
        )
    )

# Match one RFC 6125 DNS identity after dropping one trailing root dot from each side: an exact name, or a
# single left-most "*" label standing for one non-empty host label over a suffix of at least two labels.
# Empty labels, NULs, IP literals (as host or pattern), a "*" in the host and any other "*" never match.
# local
def acr_tls_asn1__hostname_dns_pattern_match(host0: str, pattern0: str) -> bool:
    host = acr_tls_asn1__dns_strip_root_dot(host0)
    pattern = acr_tls_asn1__dns_strip_root_dot(pattern0)
    if (al_truthy(acr_tls_asn1__dns_empty_label_p(host)) or
        al_truthy(acr_tls_asn1__dns_empty_label_p(pattern)) or
        (bytes_find_byte(host, 0, 0) >= 0) or
        (bytes_find_byte(pattern, 0, 0) >= 0) or
        (bytes_find_byte(host, 0, 42) >= 0) or
        al_truthy(acr_tls_asn1__hostname_ip_literal(host)) or
        al_truthy(acr_tls_asn1__hostname_ip_literal(pattern))):
        return None
    elif (not ((al_len(pattern) > 2) and
        al_num_eq(al_at(pattern, 0), 42) and
        al_num_eq(al_at(pattern, 1), 46))):
        return (acr_tls_asn1__dns_equal(host, pattern) if (bytes_find_byte(pattern, 0, 42) < 0) else None)
    else:
        suffix = al_sub(pattern, 1, al_len(pattern))
        dot2 = bytes_find_byte(suffix, 1, 46)
        split = bytes_find_byte(host, 0, 46)
        return (
            (
                (
                    (
                        acr_tls_asn1__dns_equal(al_sub(host, split, al_len(host)), suffix)
                        if al_num_eq(al_wrap((al_len(host) - split)), al_len(suffix))
                        else None
                    )
                    if (split > 0)
                    else None
                )
                if (dot2 >= 0)
                else None
            )
            if (bytes_find_byte(suffix, 0, 42) < 0)
            else None
        )

# Match one IPv4 or IPv6 literal against a presented iPAddress SAN string.
# local
def acr_tls_asn1__hostname_ip_pattern_match(host: str, pattern: str) -> bool:
    if (al_num_eq(al_len(host), 0) or
        al_num_eq(al_len(pattern), 0) or
        (bytes_find_byte(host, 0, 0) >= 0) or
        (bytes_find_byte(pattern, 0, 0) >= 0)):
        return None
    elif (not (acr_tls_asn1__parse_ipv6_bytes(host) is None)):
        hb = acr_tls_asn1__parse_ipv6_bytes(host)
        pb = acr_tls_asn1__parse_ipv6_bytes(pattern)
        return (al_bool((not (hb is None))) and (al_bool((not (pb is None))) and al_equal(hb, pb)))
    elif (not (acr_tls_asn1__parse_ipv4_bytes(host) is None)):
        hb = acr_tls_asn1__parse_ipv4_bytes(host)
        pb = acr_tls_asn1__parse_ipv4_bytes(pattern)
        return (al_bool((not (hb is None))) and (al_bool((not (pb is None))) and al_equal(hb, pb)))
    else:
        return None

# Match one RFC 6125 DNS or IP identity, allowing wildcards only on non-IP DNS names.
# local
def acr_tls_asn1__hostname_pattern_match(host: str, pattern: str) -> bool:
    if al_truthy(acr_tls_asn1__hostname_ip_literal(host)):
        return acr_tls_asn1__hostname_ip_pattern_match(host, pattern)
    else:
        return acr_tls_asn1__hostname_dns_pattern_match(host, pattern)

# Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
def acr_tls_asn1__x509_endpoint_match(host: str, san_dns: list[str], san_ips: list[str], common_name: str, san_present: bool) -> bool:
    if al_truthy(acr_tls_asn1__hostname_ip_literal(host)):
        return acr_tls_asn1__hostname_ip_any_match(host, san_ips)
    elif al_truthy(san_present):
        return acr_tls_asn1__hostname_dns_any_match(host, san_dns)
    else:
        return acr_tls_asn1__hostname_dns_pattern_match(host, common_name)

# Match a host against SAN identities, falling back to CN only when SAN is absent.
def acr_tls_asn1__x509_hostname_match(host: str, san_names: list[str], common_name: str, san_present: bool) -> bool:
    if al_truthy(acr_tls_asn1__hostname_ip_literal(host)):
        return (acr_tls_asn1__hostname_ip_any_match(host, san_names) if al_truthy(san_present) else None)
    elif al_truthy(san_present):
        return acr_tls_asn1__hostname_dns_any_match(host, san_names)
    else:
        return acr_tls_asn1__hostname_dns_pattern_match(host, common_name)

# Match a DNS host against any presented dNSName SAN identity.
# local
def acr_tls_asn1__hostname_dns_any_match(host: str, names: list[str]) -> bool:
    return (
        al_or(
            acr_tls_asn1__hostname_dns_pattern_match(host, head(names)),
            lambda: acr_tls_asn1__hostname_dns_any_match(host, tail(names))
        )
        if (not (names is None))
        else None
    )

# Match an IP literal against any presented iPAddress SAN identity.
# local
def acr_tls_asn1__hostname_ip_any_match(host: str, names: list[str]) -> bool:
    return (
        al_or(
            acr_tls_asn1__hostname_ip_pattern_match(host, head(names)),
            lambda: acr_tls_asn1__hostname_ip_any_match(host, tail(names))
        )
        if (not (names is None))
        else None
    )

# Decode one Base64 character, returning -1 for whitespace and -2 for invalid input.
# local
def acr_tls_asn1__base64_value(c: int) -> int:
    if ((c >= 65) and (c <= 90)):
        return al_wrap((c - 65))
    elif ((c >= 97) and (c <= 122)):
        return al_wrap((c - 71))
    elif ((c >= 48) and (c <= 57)):
        return al_wrap((al_wrap((c - 48)) + 52))
    elif al_num_eq(c, 43):
        return 62
    elif al_num_eq(c, 47):
        return 63
    elif (al_num_eq(c, 9) or al_num_eq(c, 10) or al_num_eq(c, 13) or al_num_eq(c, 32)):
        return -1
    else:
        return -2

# Decode strict padded Base64 while ignoring ASCII whitespace.
# local
def acr_tls_asn1__base64_decode_loop(s: str, i: int, bits: int, nbits: int, padded: bool, acc: list[str]) -> str | None:
    if (i >= al_len(s)):
        if ((nbits >= 6) or
            ((nbits > 0) and (not al_num_eq((bits & al_wrap((al_wrap((1 << (nbits & 63))) - 1))), 0)))):
            return None
        else:
            return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 61):
            return acr_tls_asn1__base64_padding_only(s, al_wrap((i + 1)), bits, nbits, acc)
        else:
            v = acr_tls_asn1__base64_value(c)
            if al_num_eq(v, -1):
                return acr_tls_asn1__base64_decode_loop(s, al_wrap((i + 1)), bits, nbits, padded, acc)
            elif ((v < 0) or al_truthy(padded)):
                return None
            else:
                next = (al_wrap((bits << 6)) | v)
                count = al_wrap((nbits + 6))
                if (count >= 8):
                    return acr_tls_asn1__base64_decode_loop(s, al_wrap((i + 1)), next, al_wrap((count - 8)), None, cons(bytes_byte(((next >> (al_wrap((count - 8)) & 63)) & 255)), acc))
                else:
                    return acr_tls_asn1__base64_decode_loop(s, al_wrap((i + 1)), next, count, None, acc)

# Accept only padding and whitespace after the first Base64 equals sign.
# local
def acr_tls_asn1__base64_padding_only(s: str, i: int, bits: int, nbits: int, acc: list[str]) -> str | None:
    if (i >= al_len(s)):
        if (al_num_eq(nbits, 0) or
            (nbits >= 6) or
            (not al_num_eq((bits & al_wrap((al_wrap((1 << (nbits & 63))) - 1))), 0))):
            return None
        else:
            return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 61) or al_num_eq(acr_tls_asn1__base64_value(c), -1)):
            return acr_tls_asn1__base64_padding_only(s, al_wrap((i + 1)), bits, nbits, acc)
        else:
            return None

# Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
def acr_tls_asn1__pem_parse_certs(pem: str) -> list[str]:
    return acr_tls_asn1__pem_cert_loop(pem, 0, None)

# Scan a PEM bundle without accepting unterminated or mislabeled blocks.
# local
def acr_tls_asn1__pem_cert_loop(pem: str, off: int, acc: list[str]) -> list[str]:
    begin = "-----BEGIN CERTIFICATE-----"
    finish = "-----END CERTIFICATE-----"
    start = string_find(pem, begin, off)
    if (start < 0):
        return reverse(acc)
    else:
        body = al_wrap((start + al_len(begin)))
        end = string_find(pem, finish, body)
        if (end < 0):
            return reverse(acc)
        else:
            der = acr_tls_asn1__base64_decode_loop(al_sub(pem, body, end), 0, 0, 0, None, None)
            return acr_tls_asn1__pem_cert_loop(pem, al_wrap((end + al_len(finish))), (acc if (der is None) else cons(der, acc)))

# Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
# !caps: (!fs-ro !try)
def acr_tls_asn1__pem_load_system_ca() -> str:
    first = xa_try((lambda : read_file("/etc/ssl/certs/ca-certificates.crt")))
    if al_eq(al_at(first, 0), sym("ok")):
        return al_at(first, 1)
    else:
        second = xa_try((lambda : read_file("/etc/pki/tls/certs/ca-bundle.crt")))
        if al_eq(al_at(second, 0), sym("ok")):
            return al_at(second, 1)
        else:
            return ""

# DER OID value octets for id-ecPublicKey (1.2.840.10045.2.1).
# local
def acr_tls_asn1__oid_ec_public_key() -> str:
    return (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(206) + bytes_byte(61) + bytes_byte(2) + bytes_byte(1))

# DER OID value octets for prime256v1 / secp256r1 (1.2.840.10045.3.1.7).
# local
def acr_tls_asn1__oid_prime256v1() -> str:
    return (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(206) + bytes_byte(61) + bytes_byte(3) + bytes_byte(1) + bytes_byte(7))

# True when tlv is an OID TLV whose value octets equal oid.
# local
def acr_tls_asn1__der_tlv_oid_is(der: str, tlv: list[int] | None, oid: str) -> bool:
    return (
        al_bool((not (tlv is None))) and
        (al_bool(al_num_eq(nth(0, tlv), 6)) and al_equal(al_sub(der, nth(1, tlv), nth(2, tlv)), oid))
    )

# Check optional ECPrivateKey [1] publicKey: absent, or a BIT STRING holding exactly d*G.
# local
def acr_tls_asn1__sec1_public_ok(der: str, tlv: list[int] | None, end: int, d: str) -> bool:
    if (tlv is None):
        return True
    elif ((not al_num_eq(nth(0, tlv), 161)) or (not al_num_eq(nth(3, tlv), end))):
        return None
    else:
        bits = acr_tls_asn1__der_read_tlv(der, nth(1, tlv), nth(2, tlv))
        return (
            al_bool((not (bits is None))) and
            (
                al_bool(al_num_eq(nth(0, bits), 3)) and
                (
                    al_bool(al_num_eq(nth(3, bits), nth(2, tlv))) and
                    (
                        al_bool(al_num_eq(al_wrap((nth(2, bits) - nth(1, bits))), 66)) and
                        (
                            al_bool(al_num_eq(al_at(der, nth(1, bits)), 0)) and
                            al_equal(al_sub(der, al_wrap((nth(1, bits) + 1)), nth(2, bits)), ecdsa_p256_public_key_impl(d))
                        )
                    )
                )
            )
        )

# Parse a SEC 1 ECPrivateKey spanning der[start..end) on prime256v1: version 1, a 32-byte scalar in
# [1, n), optional [0] curve (required unless curve-known) and optional [1] matching public key.
# local
def acr_tls_asn1__parse_sec1_p256(der: str, start: int, end: int, curve_known: bool) -> str | None:
    seq = acr_tls_asn1__der_read_tlv(der, start, end)
    ok_seq = (
        al_bool((not (seq is None))) and
        (al_bool(al_num_eq(nth(0, seq), 48)) and al_bool(al_num_eq(nth(3, seq), end)))
    )
    ver = (acr_tls_asn1__der_read_tlv(der, nth(1, seq), nth(2, seq)) if al_truthy(ok_seq) else None)
    ok_ver = (
        al_bool((not (ver is None))) and
        (
            al_bool(al_num_eq(nth(0, ver), 2)) and
            (
                al_bool(al_num_eq(al_wrap((nth(2, ver) - nth(1, ver))), 1)) and
                al_bool(al_num_eq(al_at(der, nth(1, ver)), 1))
            )
        )
    )
    key = (acr_tls_asn1__der_read_tlv(der, nth(3, ver), nth(2, seq)) if al_truthy(ok_ver) else None)
    if ((key is None) or
        (not al_num_eq(nth(0, key), 4)) or
        (not al_num_eq(al_wrap((nth(2, key) - nth(1, key))), 32))):
        return None
    else:
        d = al_sub(der, nth(1, key), nth(2, key))
        stop = nth(2, seq)
        after_key = nth(3, key)
        t0 = (None if al_num_eq(after_key, stop) else acr_tls_asn1__der_read_tlv(der, after_key, stop))
        params = (t0 if ((not (t0 is None)) and al_num_eq(nth(0, t0), 160)) else None)
        after_params = (after_key if (params is None) else nth(3, params))
        t1 = (None if al_num_eq(after_params, stop) else acr_tls_asn1__der_read_tlv(der, after_params, stop))
        curve = (None if (params is None) else acr_tls_asn1__der_read_tlv(der, nth(1, params), nth(2, params)))
        curve_ok = (
            curve_known
            if (params is None)
            else (
                al_bool(al_num_eq(nth(3, curve), nth(2, params)))
                if al_truthy(acr_tls_asn1__der_tlv_oid_is(der, curve, acr_tls_asn1__oid_prime256v1()))
                else None
            )
        )
        if ((al_num_eq(after_params, stop) or (not (t1 is None))) and
            al_truthy(curve_ok) and
            al_truthy(p256_scalar_ok(d)) and
            al_truthy(acr_tls_asn1__sec1_public_ok(der, t1, stop, d))):
            return d
        else:
            return None

# Parse a PKCS #8 PrivateKeyInfo for Ed25519 (32-byte CurvePrivateKey) or id-ecPublicKey on prime256v1.
# local
def acr_tls_asn1__parse_pkcs8_key(der: str) -> tuple[str, str] | None:
    seq = acr_tls_asn1__der_read_tlv(der, 0, al_len(der))
    ok_seq = (
        al_bool((not (seq is None))) and
        (al_bool(al_num_eq(nth(0, seq), 48)) and al_bool(al_num_eq(nth(3, seq), al_len(der))))
    )
    ver = (acr_tls_asn1__der_read_tlv(der, nth(1, seq), nth(2, seq)) if al_truthy(ok_seq) else None)
    ok_ver = (
        al_bool((not (ver is None))) and
        (
            al_bool(al_num_eq(nth(0, ver), 2)) and
            (
                al_bool(al_num_eq(al_wrap((nth(2, ver) - nth(1, ver))), 1)) and
                al_bool((al_at(der, nth(1, ver)) <= 1))
            )
        )
    )
    alg = (acr_tls_asn1__der_read_tlv(der, nth(3, ver), nth(2, seq)) if al_truthy(ok_ver) else None)
    oid = (
        None
        if ((alg is None) or (not al_num_eq(nth(0, alg), 48)))
        else acr_tls_asn1__der_read_tlv(der, nth(1, alg), nth(2, alg))
    )
    key = (None if (oid is None) else acr_tls_asn1__der_read_tlv(der, nth(3, alg), nth(2, seq)))
    if ((key is None) or (not al_num_eq(nth(0, key), 4))):
        return None
    elif (acr_tls_asn1__x509_mldsa_alg_level(der, alg) > 0):
        return acr_tls_asn1__parse_pkcs8_mldsa(der)
    elif (al_truthy(acr_tls_asn1__der_tlv_oid_is(der, oid, (bytes_byte(43) + bytes_byte(101) + bytes_byte(112)))) and
        al_num_eq(nth(3, oid), nth(2, alg))):
        inner = acr_tls_asn1__der_read_tlv(der, nth(1, key), nth(2, key))
        if ((not (inner is None)) and
            al_num_eq(nth(0, inner), 4) and
            al_num_eq(nth(3, inner), nth(2, key)) and
            al_num_eq(al_wrap((nth(2, inner) - nth(1, inner))), 32)):
            return cons(sym("ed25519"), al_sub(der, nth(1, inner), nth(2, inner)))
        else:
            return None
    elif al_truthy(acr_tls_asn1__der_tlv_oid_is(der, oid, acr_tls_asn1__oid_ec_public_key())):
        curve = (
            None
            if al_num_eq(nth(3, oid), nth(2, alg))
            else acr_tls_asn1__der_read_tlv(der, nth(3, oid), nth(2, alg))
        )
        if (al_truthy(acr_tls_asn1__der_tlv_oid_is(der, curve, acr_tls_asn1__oid_prime256v1())) and
            al_num_eq(nth(3, curve), nth(2, alg))):
            d = acr_tls_asn1__parse_sec1_p256(der, nth(1, key), nth(2, key), True)
            if (d is None):
                return None
            else:
                return cons(sym("p256"), d)
        else:
            return None
    else:
        return None

# Decode an ML-DSA PKCS #8 key (seed, expandedKey or both, checked by exp.x509_pqc) to (cons 'mldsaNN seed);
# nil for an expanded-only key, since TLS signing needs the 32-byte seed.
# local
def acr_tls_asn1__parse_pkcs8_mldsa(der: str) -> tuple[str, str] | None:
    __xar_m = pqc.mldsa_pkcs8_decode(der)
    if False:
        if al_num_eq(al_len(pqc.mldsaprivkey_seed(k)), 32):
            return cons(pqc.mldsa_kind(pqc.mldsaprivkey_level(k)), pqc.mldsaprivkey_seed(k))
        else:
            return None
    elif False:
        return None
    else:
        return None

# Base64-decode the body of the first PEM block labelled label, or nil if absent, unterminated or malformed.
# local
def acr_tls_asn1__pem_block(pem: str, label: str) -> str | None:
    begin = ("-----BEGIN " + label + "-----")
    finish = ("-----END " + label + "-----")
    at = string_find(pem, begin, 0)
    if (at < 0):
        return None
    else:
        body = al_wrap((at + al_len(begin)))
        stop = string_find(pem, finish, body)
        if (stop < 0):
            return None
        else:
            return acr_tls_asn1__base64_decode_loop(al_sub(pem, body, stop), 0, 0, 0, None, None)

# Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
# (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
# (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
def acr_tls_asn1__pem_parse_ec_key(pem: str) -> tuple[str, str] | None:
    sec1 = acr_tls_asn1__pem_block(pem, "EC PRIVATE KEY")
    if (not (sec1 is None)):
        d = acr_tls_asn1__parse_sec1_p256(sec1, 0, al_len(sec1), None)
        if (d is None):
            return None
        else:
            return cons(sym("p256"), d)
    else:
        pk8 = acr_tls_asn1__pem_block(pem, "PRIVATE KEY")
        if (pk8 is None):
            return None
        else:
            return acr_tls_asn1__parse_pkcs8_key(pk8)

# Decode a BasicConstraints extnValue given as a byte list, or nil when x509-parse-basic-constraints rejects it.
# local
def acr_tls_asn1__x509_bc_probe(bytes: list[int], acc: list[str]) -> AcrTlsAsn1__X509Extensions | None:
    if (bytes is None):
        der = bytes_concat(reverse(acc))
        return acr_tls_asn1__x509_parse_basic_constraints(der, 0, al_len(der), acr_tls_asn1__x509_extension_defaults())
    else:
        return acr_tls_asn1__x509_bc_probe(tail(bytes), cons(bytes_byte(head(bytes)), acc))

# A CA certificate stub valid from nb through na, for validity-window checks.
# local
def acr_tls_asn1__x509_window_cert(nb: int, na: int) -> AcrTlsAsn1__X509Certificate:
    return acr_tls_asn1__make_x509certificate(
        "",
        "",
        sym("none"),
        "",
        "",
        "",
        nb,
        na,
        "",
        None,
        None,
        None,
        True,
        -1,
        None,
        None,
        None,
        True,
        acr_tls_asn1__make_x509publickey(sym("none"), "", 0),
        True
    )

# Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
# certificate validity window under the trailing epoch clock.
def acr_tls_asn1__x509_self_check() -> bool:
    empty = acr_tls_asn1__x509_bc_probe([48, 0], None)
    ca = acr_tls_asn1__x509_bc_probe([48, 3, 1, 1, 255], None)
    ca0 = acr_tls_asn1__x509_bc_probe([48, 6, 1, 1, 255, 2, 1, 0], None)
    v6 = acr_tls_asn1__parse_ipv6_bytes("::ffff:127.0.0.1")
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            al_bool((not al_truthy(acr_tls_asn1__x509_issuer_valid(acr_tls_asn1__x509_window_cert(0, 999), 1000))))
                                                                                                                                            if al_truthy(acr_tls_asn1__x509_issuer_valid(acr_tls_asn1__x509_window_cert(0, 1000), 1000))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if (not al_truthy(acr_tls_asn1__x509_issuer_valid(acr_tls_asn1__x509_window_cert(1002, 2000), 1000)))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(acr_tls_asn1__x509_issuer_valid(acr_tls_asn1__x509_window_cert(1001, 2000), 1000))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if (acr_tls_asn1__parse_ipv6_bytes("1.2.3.4") is None)
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if (acr_tls_asn1__parse_ipv6_bytes("::ffff:1.2.3.4:5") is None)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if (acr_tls_asn1__parse_ipv6_bytes("1:2:3:4:5:6:7:1.2.3.4") is None)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if (acr_tls_asn1__parse_ipv6_bytes("::ffff:127.0.0.256") is None)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_equal(acr_tls_asn1__parse_ipv6_bytes("[::1.2.3.4]"), acr_tls_asn1__parse_ipv6_bytes("::102:304"))
                                                                                                                else None
                                                                                                            )
                                                                                                            if (not (acr_tls_asn1__parse_ipv6_bytes("[::1.2.3.4]") is None))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_equal(v6, acr_tls_asn1__parse_ipv6_bytes("0:0:0:0:0:ffff:7f00:1"))
                                                                                                        else None
                                                                                                    )
                                                                                                    if (not (v6 is None))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(acr_tls_asn1__hostname_dns_pattern_match("a.example.com", "*.example.com."))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(acr_tls_asn1__hostname_dns_pattern_match("www.example.com.", "www.example.com"))
                                                                                            else None
                                                                                        )
                                                                                        if (not al_truthy(acr_tls_asn1__hostname_dns_pattern_match("www.example.com..", "www.example.com")))
                                                                                        else None
                                                                                    )
                                                                                    if (not al_truthy(acr_tls_asn1__hostname_dns_pattern_match("127.0.0.1.", "127.0.0.1.")))
                                                                                    else None
                                                                                )
                                                                                if (not al_truthy(acr_tls_asn1__hostname_dns_pattern_match("a.b.com", "*.*.com")))
                                                                                else None
                                                                            )
                                                                            if (not al_truthy(acr_tls_asn1__hostname_dns_pattern_match("a..com", "*..com")))
                                                                            else None
                                                                        )
                                                                        if (not al_truthy(acr_tls_asn1__hostname_dns_pattern_match("bank.com", "*.com")))
                                                                        else None
                                                                    )
                                                                    if (not al_truthy(acr_tls_asn1__hostname_dns_pattern_match("bank.com.", "*.com.")))
                                                                    else None
                                                                )
                                                                if (acr_tls_asn1__x509_bc_probe([48, 3, 4, 1, 0], None) is None)
                                                                else None
                                                            )
                                                            if (acr_tls_asn1__x509_bc_probe([48, 8, 1, 1, 255, 2, 1, 0, 5, 0], None) is None)
                                                            else None
                                                        )
                                                        if (acr_tls_asn1__x509_bc_probe([48, 5, 1, 1, 255, 255, 255], None) is None)
                                                        else None
                                                    )
                                                    if (acr_tls_asn1__x509_bc_probe([48, 4, 1, 2, 255, 255], None) is None)
                                                    else None
                                                )
                                                if (acr_tls_asn1__x509_bc_probe([48, 3, 1, 1, 1], None) is None)
                                                else None
                                            )
                                            if (acr_tls_asn1__x509_bc_probe([48, 2, 255, 255], None) is None)
                                            else None
                                        )
                                        if al_num_eq(acr_tls_asn1__x509extensions_path_len(ca0), 0)
                                        else None
                                    )
                                    if al_truthy(acr_tls_asn1__x509extensions_is_ca(ca0))
                                    else None
                                )
                                if (not (ca0 is None))
                                else None
                            )
                            if al_num_eq(acr_tls_asn1__x509extensions_path_len(ca), -1)
                            else None
                        )
                        if al_truthy(acr_tls_asn1__x509extensions_is_ca(ca))
                        else None
                    )
                    if (not (ca is None))
                    else None
                )
                if al_num_eq(acr_tls_asn1__x509extensions_path_len(empty), -1)
                else None
            )
            if (not al_truthy(acr_tls_asn1__x509extensions_is_ca(empty)))
            else None
        )
        if (not (empty is None))
        else None
    )

# Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
# local
def acr_tls_asn1__der_read_tlv(buf: str, off: int, end: int) -> list[int] | None:
    if (al_wrap((off + 2)) > end):
        return None
    else:
        tag = al_at(buf, off)
        l0 = al_at(buf, al_wrap((off + 1)))
        if (l0 < 128):
            vstart = al_wrap((off + 2))
            vend = al_wrap((al_wrap((off + 2)) + l0))
            if (vend > end):
                return None
            else:
                return [tag, vstart, vend, vend]
        elif al_num_eq(l0, 129):
            if (al_wrap((off + 3)) > end):
                return None
            else:
                vlen = al_at(buf, al_wrap((off + 2)))
                vstart = al_wrap((off + 3))
                vend = al_wrap((vstart + vlen))
                if ((vlen < 128) or (vend > end)):
                    return None
                else:
                    return [tag, vstart, vend, vend]
        elif al_num_eq(l0, 130):
            if (al_wrap((off + 4)) > end):
                return None
            else:
                vlen = (al_wrap((al_at(buf, al_wrap((off + 2))) << 8)) | al_at(buf, al_wrap((off + 3))))
                vstart = al_wrap((off + 4))
                vend = al_wrap((vstart + vlen))
                if ((vlen < 256) or (vend > end)):
                    return None
                else:
                    return [tag, vstart, vend, vend]
        else:
            return None

# Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER.
# local
def acr_tls_asn1__der_skip_n(buf: str, off: int, end: int, n: int) -> int:
    if (n <= 0):
        return off
    else:
        tlv = acr_tls_asn1__der_read_tlv(buf, off, end)
        if (tlv is None):
            return -1
        else:
            return acr_tls_asn1__der_skip_n(buf, nth(3, tlv), end, al_wrap((n - 1)))

# Public-key material decoded from SubjectPublicKeyInfo.
@dataclass(frozen=True)
class AcrTlsAsn1__X509PublicKey:
    kind: str
    key: str
    exponent: int

# Parsed extension state accumulated while walking an Extensions sequence.
@dataclass(frozen=True)
class AcrTlsAsn1__X509Extensions:
    san_dns_names: list[str]
    san_ip_names: list[str]
    san_present: bool
    is_ca: bool
    path_len: int
    key_usage_present: bool
    key_cert_sign: bool
    digital_signature: bool
    eku_server_auth: bool
    eku_client_auth: bool

# Parsed certificate fields required by path and endpoint validation.
@dataclass(frozen=True)
class AcrTlsAsn1__X509Certificate:
    der: str
    tbs: str
    sig_alg: str
    signature: str
    issuer: str
    subject: str
    not_before: int
    not_after: int
    common_name: str
    san_dns_names: list[str]
    san_ip_names: list[str]
    san_present: bool
    is_ca: bool
    path_len: int
    key_usage_present: bool
    key_cert_sign: bool
    digital_signature: bool
    eku_server_auth: bool
    public_key: AcrTlsAsn1__X509PublicKey
    eku_client_auth: bool

# Compare an OID value against its compact DER value octets.
# local
def acr_tls_asn1__der_oid_equal(buf: str, tlv: list[int], value: str) -> bool:
    return (al_bool(al_num_eq(nth(0, tlv), 6)) and al_equal(al_sub(buf, nth(1, tlv), nth(2, tlv)), value))

# ML-DSA level (44, 65 or 87) of an AlgorithmIdentifier TLV holding exactly an id-ml-dsa-* OID with absent
# parameters, else 0.
# local
def acr_tls_asn1__x509_mldsa_alg_level(buf: str, alg: list[int]) -> int:
    v = al_sub(buf, nth(1, alg), nth(2, alg))
    if (not al_num_eq(al_len(v), 11)):
        return 0
    elif al_equal(v, al_sub(pqc.mldsa_alg_id_der(44), 2, 13)):
        return 44
    elif al_equal(v, al_sub(pqc.mldsa_alg_id_der(65), 2, 13)):
        return 65
    elif al_equal(v, al_sub(pqc.mldsa_alg_id_der(87), 2, 13)):
        return 87
    else:
        return 0

# Map supported X.509 signature OIDs to internal names ('mldsa44/'mldsa65/'mldsa87 for pure ML-DSA).
# local
def acr_tls_asn1__x509_signature_kind(buf: str, alg: list[int]) -> str | None:
    oid = acr_tls_asn1__der_read_tlv(buf, nth(1, alg), nth(2, alg))
    lvl = acr_tls_asn1__x509_mldsa_alg_level(buf, alg)
    if (oid is None):
        return None
    else:
        v = al_sub(buf, nth(1, oid), nth(2, oid))
        if (lvl > 0):
            return pqc.mldsa_kind(lvl)
        elif al_equal(v, (bytes_byte(43) + bytes_byte(101) + bytes_byte(112))):
            return sym("ed25519")
        elif al_equal(v, (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(206) + bytes_byte(61) + bytes_byte(4) + bytes_byte(3) + bytes_byte(2))):
            return sym("ecdsa-sha256")
        elif al_equal(v, (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(134) + bytes_byte(247) + bytes_byte(13) + bytes_byte(1) + bytes_byte(1) + bytes_byte(11))):
            return sym("rsa-sha256")
        elif al_equal(v, (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(134) + bytes_byte(247) + bytes_byte(13) + bytes_byte(1) + bytes_byte(1) + bytes_byte(10))):
            return sym("rsa-pss-sha256")
        else:
            return None

# Read a small nonnegative DER INTEGER, rejecting values outside fixnum range.
# local
def acr_tls_asn1__der_small_uint_loop(buf: str, off: int, end: int, v: int) -> int | None:
    if al_num_eq(off, end):
        return v
    elif (v > 4503599627370495):
        return None
    else:
        return acr_tls_asn1__der_small_uint_loop(buf, al_wrap((off + 1)), end, al_wrap((al_wrap((v * 256)) + al_at(buf, off))))

# Decode one canonical DER INTEGER used for exponents and path lengths.
# local
def acr_tls_asn1__der_unsigned_value(buf: str, tlv: list[int]) -> int | None:
    start = nth(1, tlv)
    end = nth(2, tlv)
    n = al_wrap((end - start))
    if ((not al_num_eq(nth(0, tlv), 2)) or
        al_num_eq(n, 0) or
        (not al_num_eq((al_at(buf, start) & 128), 0)) or
        ((n > 1) and
            al_num_eq(al_at(buf, start), 0) and
            al_num_eq((al_at(buf, al_wrap((start + 1))) & 128), 0))):
        return None
    else:
        return acr_tls_asn1__der_small_uint_loop(buf, start, end, 0)

# Decode Ed25519, P-256, RSA or exact-length ML-DSA-44/65/87 SubjectPublicKeyInfo.
# local
def acr_tls_asn1__x509_parse_spki(buf: str, spki: list[int]) -> AcrTlsAsn1__X509PublicKey | None:
    alg = acr_tls_asn1__der_read_tlv(buf, nth(1, spki), nth(2, spki))
    bits = (None if (alg is None) else acr_tls_asn1__der_read_tlv(buf, nth(3, alg), nth(2, spki)))
    if ((alg is None) or
        (bits is None) or
        (not al_num_eq(nth(0, alg), 48)) or
        (not al_num_eq(nth(0, bits), 3)) or
        (nth(2, bits) <= nth(1, bits)) or
        (not al_num_eq(al_at(buf, nth(1, bits)), 0)) or
        (not al_num_eq(nth(3, bits), nth(2, spki)))):
        return None
    else:
        oid = acr_tls_asn1__der_read_tlv(buf, nth(1, alg), nth(2, alg))
        key = al_sub(buf, al_wrap((nth(1, bits) + 1)), nth(2, bits))
        lvl = acr_tls_asn1__x509_mldsa_alg_level(buf, alg)
        if (oid is None):
            return None
        else:
            ov = al_sub(buf, nth(1, oid), nth(2, oid))
            if (lvl > 0):
                if al_num_eq(al_len(key), pqc.mldsa_pk_len(lvl)):
                    return acr_tls_asn1__make_x509publickey(pqc.mldsa_kind(lvl), key, 0)
                else:
                    return None
            elif al_equal(ov, (bytes_byte(43) + bytes_byte(101) + bytes_byte(112))):
                if (al_num_eq(al_len(key), 32) and al_num_eq(nth(3, oid), nth(2, alg))):
                    return acr_tls_asn1__make_x509publickey(sym("ed25519"), key, 0)
                else:
                    return None
            elif al_equal(ov, (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(206) + bytes_byte(61) + bytes_byte(2) + bytes_byte(1))):
                curve = acr_tls_asn1__der_read_tlv(buf, nth(3, oid), nth(2, alg))
                if ((not (curve is None)) and
                    al_truthy(acr_tls_asn1__der_oid_equal(buf, curve, (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(206) + bytes_byte(61) + bytes_byte(3) + bytes_byte(1) + bytes_byte(7)))) and
                    (not (p256_decode_public(key) is None))):
                    return acr_tls_asn1__make_x509publickey(sym("p256"), key, 0)
                else:
                    return None
            elif al_equal(ov, (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(134) + bytes_byte(247) + bytes_byte(13) + bytes_byte(1) + bytes_byte(1) + bytes_byte(1))):
                return acr_tls_asn1__x509_parse_rsa_key(key)
            else:
                return None

# Decode the RSAPublicKey SEQUENCE nested in an RSA SPKI bit string.
# local
def acr_tls_asn1__x509_parse_rsa_key(wire: str) -> AcrTlsAsn1__X509PublicKey | None:
    seq = acr_tls_asn1__der_read_tlv(wire, 0, al_len(wire))
    if ((seq is None) or
        (not al_num_eq(nth(0, seq), 48)) or
        (not al_num_eq(nth(3, seq), al_len(wire)))):
        return None
    else:
        nt = acr_tls_asn1__der_read_tlv(wire, nth(1, seq), nth(2, seq))
        et = (None if (nt is None) else acr_tls_asn1__der_read_tlv(wire, nth(3, nt), nth(2, seq)))
        if ((nt is None) or (et is None) or (not al_num_eq(nth(3, et), nth(2, seq)))):
            return None
        else:
            e = acr_tls_asn1__der_unsigned_value(wire, et)
            n_start = nth(1, nt)
            n_start_2 = (
                al_wrap((n_start + 1))
                if ((nth(2, nt) > n_start) and al_num_eq(al_at(wire, n_start), 0))
                else n_start
            )
            n_len = al_wrap((nth(2, nt) - n_start_2))
            if ((e is None) or
                (not al_num_eq(nth(0, nt), 2)) or
                (n_len < 256) or
                (n_len > 512) or
                (al_wrap((nth(2, nt) - nth(1, nt))) <= 1) or
                (not al_num_eq(al_at(wire, nth(1, nt)), 0)) or
                (not al_num_eq((al_at(wire, n_start_2) & 128), 128)) or
                al_num_eq((al_at(wire, al_wrap((nth(1, nt) + 1))) & 128), 0) or
                (e <= 1) or
                al_num_eq((e & 1), 0)):
                return None
            else:
                return acr_tls_asn1__make_x509publickey(sym("rsa"), al_sub(wire, n_start_2, nth(2, nt)), e)

# Parse two decimal digits at a fixed offset, returning -1 on malformed input.
# local
def acr_tls_asn1__decimal_2(s: str, off: int) -> int:
    if ((al_wrap((off + 2)) > al_len(s)) or
        (al_at(s, off) < 48) or
        (al_at(s, off) > 57) or
        (al_at(s, al_wrap((off + 1))) < 48) or
        (al_at(s, al_wrap((off + 1))) > 57)):
        return -1
    else:
        return al_wrap((al_wrap((al_wrap((al_at(s, off) - 48)) * 10)) + al_wrap((al_at(s, al_wrap((off + 1))) - 48))))

# Gregorian leap-year predicate.
# local
def acr_tls_asn1__leap_year(year: int) -> bool:
    return (
        al_bool(al_num_eq((year % 400), 0)) or
        (al_bool((not al_num_eq((year % 100), 0))) and al_bool(al_num_eq((year % 4), 0)))
    )

# Count complete days before a year from the Unix epoch.
# local
def acr_tls_asn1__days_before_year(year: int, cur: int, days: int) -> int:
    if (cur >= year):
        return days
    else:
        return acr_tls_asn1__days_before_year(year, al_wrap((cur + 1)), al_wrap((days + (366 if al_truthy(acr_tls_asn1__leap_year(cur)) else 365))))

# Days in one Gregorian month.
# local
def acr_tls_asn1__month_days(year: int, month: int) -> int:
    if (al_num_eq(month, 1) or
        al_num_eq(month, 3) or
        al_num_eq(month, 5) or
        al_num_eq(month, 7) or
        al_num_eq(month, 8) or
        al_num_eq(month, 10) or
        al_num_eq(month, 12)):
        return 31
    elif al_num_eq(month, 2):
        if al_truthy(acr_tls_asn1__leap_year(year)):
            return 29
        else:
            return 28
    else:
        return 30

# Count complete days before a month.
# local
def acr_tls_asn1__days_before_month(year: int, month: int, cur: int, days: int) -> int:
    if (cur >= month):
        return days
    else:
        return acr_tls_asn1__days_before_month(year, month, al_wrap((cur + 1)), al_wrap((days + acr_tls_asn1__month_days(year, cur))))

# Convert a validated UTC calendar tuple to Unix seconds.
# local
def acr_tls_asn1__calendar_to_epoch(year: int, month: int, day: int, hour: int, minute: int, second: int) -> int:
    if ((year < 1970) or
        (year > 9999) or
        (month < 1) or
        (month > 12) or
        (day < 1) or
        (day > acr_tls_asn1__month_days(year, month)) or
        (hour < 0) or
        (hour > 23) or
        (minute < 0) or
        (minute > 59) or
        (second < 0) or
        (second > 59)):
        return -1
    else:
        return al_wrap((al_wrap((al_wrap((acr_tls_asn1__days_before_year(year, 1970, 0) + al_wrap((acr_tls_asn1__days_before_month(year, month, 1, 0) + al_wrap((day - 1)))))) * 86400)) + al_wrap((al_wrap((hour * 3600)) + al_wrap((al_wrap((minute * 60)) + second))))))

# Decode canonical Zulu UTCTime or GeneralizedTime to Unix seconds, rejecting non-digit years.
# local
def acr_tls_asn1__x509_time(buf: str, tlv: list[int]) -> int:
    s = al_sub(buf, nth(1, tlv), nth(2, tlv))
    tag = nth(0, tlv)
    general = al_bool(al_num_eq(tag, 24))
    want = (15 if al_truthy(general) else 13)
    if ((not (al_truthy(general) or al_num_eq(tag, 23))) or
        (not al_num_eq(al_len(s), want)) or
        (not al_num_eq(al_at(s, al_wrap((want - 1))), 90))):
        return -1
    else:
        yy = acr_tls_asn1__decimal_2(s, 0)
        ylo = (acr_tls_asn1__decimal_2(s, 2) if al_truthy(general) else 0)
        if ((yy < 0) or (ylo < 0)):
            return -1
        else:
            year = (al_wrap((al_wrap((yy * 100)) + ylo)) if al_truthy(general) else (al_wrap((1900 + yy)) if (yy >= 50) else al_wrap((2000 + yy))))
            off = (4 if al_truthy(general) else 2)
            return acr_tls_asn1__calendar_to_epoch(year, acr_tls_asn1__decimal_2(s, off), acr_tls_asn1__decimal_2(s, al_wrap((off + 2))), acr_tls_asn1__decimal_2(s, al_wrap((off + 4))), acr_tls_asn1__decimal_2(s, al_wrap((off + 6))), acr_tls_asn1__decimal_2(s, al_wrap((off + 8))))

# Extract the first commonName value from a Name.
# local
def acr_tls_asn1__x509_name_cn(buf: str, name: list[int], off: int) -> str:
    if (off >= nth(2, name)):
        return ""
    else:
        setv = acr_tls_asn1__der_read_tlv(buf, off, nth(2, name))
        if ((setv is None) or (not al_num_eq(nth(0, setv), 49))):
            return ""
        else:
            seq = acr_tls_asn1__der_read_tlv(buf, nth(1, setv), nth(2, setv))
            if ((seq is None) or (not al_num_eq(nth(0, seq), 48))):
                return acr_tls_asn1__x509_name_cn(buf, name, nth(3, setv))
            else:
                oid = acr_tls_asn1__der_read_tlv(buf, nth(1, seq), nth(2, seq))
                val = (None if (oid is None) else acr_tls_asn1__der_read_tlv(buf, nth(3, oid), nth(2, seq)))
                if ((not (oid is None)) and
                    (not (val is None)) and
                    al_truthy(acr_tls_asn1__der_oid_equal(buf, oid, (bytes_byte(85) + bytes_byte(4) + bytes_byte(3))))):
                    return al_sub(buf, nth(1, val), nth(2, val))
                else:
                    return acr_tls_asn1__x509_name_cn(buf, name, nth(3, setv))

# Default extension state: DNS/IP SANs, SAN-presence, CA, pathLen, KU, keyCertSign, digitalSignature,
# EKU serverAuth and EKU clientAuth (an absent EKU permits every purpose).
# local
def acr_tls_asn1__x509_extension_defaults() -> AcrTlsAsn1__X509Extensions:
    return acr_tls_asn1__make_x509extensions(None, None, None, None, -1, None, None, None, True, True)

# Decode dNSName and IPv4/IPv6 iPAddress GeneralNames into typed lists, or nil on malformed SAN DER.
# local
def acr_tls_asn1__x509_san_loop(buf: str, off: int, end: int, dns_acc: list[str], ip_acc: list[str]) -> tuple[list[str], list[str]] | None:
    if al_num_eq(off, end):
        return cons(reverse(dns_acc), reverse(ip_acc))
    else:
        name = acr_tls_asn1__der_read_tlv(buf, off, end)
        if (name is None):
            return None
        elif al_num_eq(nth(0, name), 130):
            return acr_tls_asn1__x509_san_loop(buf, nth(3, name), end, cons(al_sub(buf, nth(1, name), nth(2, name)), dns_acc), ip_acc)
        elif al_num_eq(nth(0, name), 135):
            n = al_wrap((nth(2, name) - nth(1, name)))
            if al_num_eq(n, 4):
                return acr_tls_asn1__x509_san_loop(buf, nth(3, name), end, dns_acc, cons(
                    (str(al_at(buf, nth(1, name))) + "." + str(al_at(buf, al_wrap((nth(1, name) + 1)))) + "." + str(al_at(buf, al_wrap((nth(1, name) + 2)))) + "." + str(al_at(buf, al_wrap((nth(1, name) + 3))))),
                    ip_acc
                ))
            elif al_num_eq(n, 16):
                return acr_tls_asn1__x509_san_loop(buf, nth(3, name), end, dns_acc, cons(acr_tls_asn1__format_ipv6_hex(al_sub(buf, nth(1, name), nth(2, name)), 0, None), ip_acc))
            else:
                return None
        else:
            return acr_tls_asn1__x509_san_loop(buf, nth(3, name), end, dns_acc, ip_acc)

# Validate X.690 DER OID value octets: non-empty, terminated, no leading 0x80 subidentifier padding.
# local
def acr_tls_asn1__der_oid_valid_loop(buf: str, off: int, end: int, at_start: bool) -> bool:
    if (off >= end):
        return at_start
    else:
        b = al_at(buf, off)
        if (al_truthy(at_start) and al_num_eq(b, 128)):
            return None
        elif (b >= 128):
            return acr_tls_asn1__der_oid_valid_loop(buf, al_wrap((off + 1)), end, None)
        else:
            return acr_tls_asn1__der_oid_valid_loop(buf, al_wrap((off + 1)), end, True)

# Validate all EKU OID TLVs in a SEQUENCE and return (cons has-server-auth has-client-auth), where
# anyExtendedKeyUsage grants both, or nil on malformed DER.
# local
def acr_tls_asn1__x509_eku_walk(buf: str, off: int, end: int, server: bool, client: bool) -> tuple[bool, bool] | None:
    if (off >= end):
        return cons(server, client)
    else:
        tlv = acr_tls_asn1__der_read_tlv(buf, off, end)
        if ((tlv is None) or
            (not al_num_eq(nth(0, tlv), 6)) or
            (nth(1, tlv) >= nth(2, tlv)) or
            (not al_truthy(acr_tls_asn1__der_oid_valid_loop(buf, nth(1, tlv), nth(2, tlv), True)))):
            return None
        else:
            ov = al_sub(buf, nth(1, tlv), nth(2, tlv))
            kp = (bytes_byte(43) + bytes_byte(6) + bytes_byte(1) + bytes_byte(5) + bytes_byte(5) + bytes_byte(7) + bytes_byte(3))
            any = al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(37) + bytes_byte(0)))
            return acr_tls_asn1__x509_eku_walk(buf, nth(3, tlv), end, (
                server
                if al_truthy(server)
                else (any if al_truthy(any) else al_equal(ov, (kp + bytes_byte(1))))
            ), (
                client
                if al_truthy(client)
                else (any if al_truthy(any) else al_equal(ov, (kp + bytes_byte(2))))
            ))

# Apply one recognized X.509 extension to the path-validation state.
# local
def acr_tls_asn1__x509_apply_extension(buf: str, ext: list[int], state: AcrTlsAsn1__X509Extensions) -> AcrTlsAsn1__X509Extensions | None:
    oid = acr_tls_asn1__der_read_tlv(buf, nth(1, ext), nth(2, ext))
    next0 = (None if (oid is None) else acr_tls_asn1__der_read_tlv(buf, nth(3, oid), nth(2, ext)))
    critical = (al_bool((not (next0 is None))) and al_bool(al_num_eq(nth(0, next0), 1)))
    value = (acr_tls_asn1__der_read_tlv(buf, nth(3, next0), nth(2, ext)) if al_truthy(critical) else next0)
    if ((oid is None) or
        (value is None) or
        (not al_num_eq(nth(0, value), 4)) or
        (not al_num_eq(nth(3, value), nth(2, ext)))):
        return None
    else:
        ov = al_sub(buf, nth(1, oid), nth(2, oid))
        inner_start = nth(1, value)
        inner_end = nth(2, value)
        if al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(17))):
            seq = acr_tls_asn1__der_read_tlv(buf, inner_start, inner_end)
            if ((seq is None) or (not al_num_eq(nth(0, seq), 48)) or (not al_num_eq(nth(3, seq), inner_end))):
                return None
            else:
                parsed = acr_tls_asn1__x509_san_loop(buf, nth(1, seq), nth(2, seq), None, None)
                if (parsed is None):
                    return None
                else:
                    return acr_tls_asn1__make_x509extensions(
                        head(parsed),
                        tail(parsed),
                        True,
                        acr_tls_asn1__x509extensions_is_ca(state),
                        acr_tls_asn1__x509extensions_path_len(state),
                        acr_tls_asn1__x509extensions_key_usage_present(state),
                        acr_tls_asn1__x509extensions_key_cert_sign(state),
                        acr_tls_asn1__x509extensions_digital_signature(state),
                        acr_tls_asn1__x509extensions_eku_server_auth(state),
                        acr_tls_asn1__x509extensions_eku_client_auth(state)
                    )
        elif al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(19))):
            return acr_tls_asn1__x509_parse_basic_constraints(buf, inner_start, inner_end, state)
        elif al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(30))):
            return None
        elif al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(15))):
            bits = acr_tls_asn1__der_read_tlv(buf, inner_start, inner_end)
            if ((bits is None) or
                (not al_num_eq(nth(0, bits), 3)) or
                (not al_num_eq(nth(3, bits), inner_end)) or
                (al_wrap((nth(2, bits) - nth(1, bits))) < 2)):
                return None
            else:
                unused = al_at(buf, nth(1, bits))
                last = al_at(buf, al_wrap((nth(2, bits) - 1)))
                b0 = al_at(buf, al_wrap((nth(1, bits) + 1)))
                if ((unused > 7) or
                    (not al_num_eq((last & al_wrap((al_wrap((1 << (unused & 63))) - 1))), 0)) or
                    al_num_eq((last & al_wrap((1 << (unused & 63)))), 0)):
                    return None
                else:
                    return acr_tls_asn1__make_x509extensions(
                        acr_tls_asn1__x509extensions_san_dns_names(state),
                        acr_tls_asn1__x509extensions_san_ip_names(state),
                        acr_tls_asn1__x509extensions_san_present(state),
                        acr_tls_asn1__x509extensions_is_ca(state),
                        acr_tls_asn1__x509extensions_path_len(state),
                        True,
                        al_bool((not al_num_eq((b0 & 4), 0))),
                        al_bool((not al_num_eq((b0 & 128), 0))),
                        acr_tls_asn1__x509extensions_eku_server_auth(state),
                        acr_tls_asn1__x509extensions_eku_client_auth(state)
                    )
        elif al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(37))):
            seq = acr_tls_asn1__der_read_tlv(buf, inner_start, inner_end)
            if ((seq is None) or
                (not al_num_eq(nth(0, seq), 48)) or
                (not al_num_eq(nth(3, seq), inner_end)) or
                (nth(1, seq) >= nth(2, seq))):
                return None
            else:
                ek = acr_tls_asn1__x509_eku_walk(buf, nth(1, seq), nth(2, seq), None, None)
                if (ek is None):
                    return None
                else:
                    return acr_tls_asn1__make_x509extensions(
                        acr_tls_asn1__x509extensions_san_dns_names(state),
                        acr_tls_asn1__x509extensions_san_ip_names(state),
                        acr_tls_asn1__x509extensions_san_present(state),
                        acr_tls_asn1__x509extensions_is_ca(state),
                        acr_tls_asn1__x509extensions_path_len(state),
                        acr_tls_asn1__x509extensions_key_usage_present(state),
                        acr_tls_asn1__x509extensions_key_cert_sign(state),
                        acr_tls_asn1__x509extensions_digital_signature(state),
                        head(ek),
                        tail(ek)
                    )
        elif al_truthy(critical):
            return None
        else:
            return state

# Decode BasicConstraints strictly: the SEQUENCE holds an optional cA BOOLEAN (exactly one 0x00 or 0xFF octet)
# and then an optional canonical pathLenConstraint INTEGER, nothing else; any other or trailing content is nil.
# local
def acr_tls_asn1__x509_parse_basic_constraints(buf: str, start: int, end: int, state: AcrTlsAsn1__X509Extensions) -> AcrTlsAsn1__X509Extensions | None:
    seq = acr_tls_asn1__der_read_tlv(buf, start, end)
    if ((seq is None) or (not al_num_eq(nth(0, seq), 48)) or (not al_num_eq(nth(3, seq), end))):
        return None
    else:
        cend = nth(2, seq)
        first = (None if al_num_eq(nth(1, seq), cend) else acr_tls_asn1__der_read_tlv(buf, nth(1, seq), cend))
        bool_p = (al_bool((not (first is None))) and al_bool(al_num_eq(nth(0, first), 1)))
        bval = (
            al_at(buf, nth(1, first))
            if (al_truthy(bool_p) and al_num_eq(al_wrap((nth(2, first) - nth(1, first))), 1))
            else -1
        )
        poff = (nth(3, first) if al_truthy(bool_p) else nth(1, seq))
        pt = (None if al_num_eq(poff, cend) else acr_tls_asn1__der_read_tlv(buf, poff, cend))
        pv = (-1 if (pt is None) else acr_tls_asn1__der_unsigned_value(buf, pt))
        if (((first is None) and (not al_num_eq(nth(1, seq), cend))) or
            (al_truthy(bool_p) and (not al_num_eq(bval, 0)) and (not al_num_eq(bval, 255))) or
            ((pt is None) and (not al_num_eq(poff, cend))) or
            ((not (pt is None)) and ((pv is None) or (not al_num_eq(nth(3, pt), cend))))):
            return None
        else:
            return acr_tls_asn1__make_x509extensions(
                acr_tls_asn1__x509extensions_san_dns_names(state),
                acr_tls_asn1__x509extensions_san_ip_names(state),
                acr_tls_asn1__x509extensions_san_present(state),
                al_bool(al_num_eq(bval, 255)),
                (-1 if (pt is None) else al_int(pv)),
                acr_tls_asn1__x509extensions_key_usage_present(state),
                acr_tls_asn1__x509extensions_key_cert_sign(state),
                acr_tls_asn1__x509extensions_digital_signature(state),
                acr_tls_asn1__x509extensions_eku_server_auth(state),
                acr_tls_asn1__x509extensions_eku_client_auth(state)
            )

# Walk the Extensions SEQUENCE and reject duplicates.
# local
def acr_tls_asn1__x509_extensions_loop(buf: str, off: int, end: int, seen: dict[str, bool], state: AcrTlsAsn1__X509Extensions) -> AcrTlsAsn1__X509Extensions | None:
    if al_num_eq(off, end):
        return state
    else:
        ext = acr_tls_asn1__der_read_tlv(buf, off, end)
        if ((ext is None) or (not al_num_eq(nth(0, ext), 48))):
            return None
        else:
            oid = acr_tls_asn1__der_read_tlv(buf, nth(1, ext), nth(2, ext))
            if (oid is None):
                return None
            else:
                ov = al_sub(buf, nth(1, oid), nth(2, oid))
                if (ov in seen):
                    return None
                else:
                    next = acr_tls_asn1__x509_apply_extension(buf, ext, state)
                    if (next is None):
                        return None
                    else:
                        return acr_tls_asn1__x509_extensions_loop(buf, nth(3, ext), end, map_put(seen, ov, True), next)

# Decode the optional v3 Extensions wrapper.
# local
def acr_tls_asn1__x509_parse_extensions(buf: str, off: int, end: int) -> AcrTlsAsn1__X509Extensions | None:
    if al_num_eq(off, end):
        return acr_tls_asn1__x509_extension_defaults()
    else:
        wrap = acr_tls_asn1__der_read_tlv(buf, off, end)
        if ((wrap is None) or (not al_num_eq(nth(0, wrap), 163)) or (not al_num_eq(nth(3, wrap), end))):
            return None
        else:
            seq = acr_tls_asn1__der_read_tlv(buf, nth(1, wrap), nth(2, wrap))
            if ((seq is None) or
                (not al_num_eq(nth(0, seq), 48)) or
                (not al_num_eq(nth(3, seq), nth(2, wrap)))):
                return None
            else:
                return acr_tls_asn1__x509_extensions_loop(buf, nth(1, seq), nth(2, seq), {}, acr_tls_asn1__x509_extension_defaults())

# Parse the X.509 fields needed for TLS authentication and path validation.
# local
def acr_tls_asn1__x509_parse_certificate(der: str) -> AcrTlsAsn1__X509Certificate | None:
    cert = acr_tls_asn1__der_read_tlv(der, 0, al_len(der))
    if ((cert is None) or
        (not al_num_eq(nth(0, cert), 48)) or
        (not al_num_eq(nth(3, cert), al_len(der)))):
        return None
    else:
        tbs = acr_tls_asn1__der_read_tlv(der, nth(1, cert), nth(2, cert))
        outer_alg = (None if (tbs is None) else acr_tls_asn1__der_read_tlv(der, nth(3, tbs), nth(2, cert)))
        sigbits = (
            None
            if (outer_alg is None)
            else acr_tls_asn1__der_read_tlv(der, nth(3, outer_alg), nth(2, cert))
        )
        if ((tbs is None) or
            (outer_alg is None) or
            (sigbits is None) or
            (not al_num_eq(nth(0, tbs), 48)) or
            (not al_num_eq(nth(0, outer_alg), 48)) or
            (not al_num_eq(nth(0, sigbits), 3)) or
            (nth(2, sigbits) <= nth(1, sigbits)) or
            (not al_num_eq(nth(3, sigbits), nth(2, cert))) or
            (not al_num_eq(al_at(der, nth(1, sigbits)), 0))):
            return None
        else:
            first = acr_tls_asn1__der_read_tlv(der, nth(1, tbs), nth(2, tbs))
            base = (nth(3, first) if ((not (first is None)) and al_num_eq(nth(0, first), 160)) else nth(1, tbs))
            serial = acr_tls_asn1__der_read_tlv(der, base, nth(2, tbs))
            inner_alg = (None if (serial is None) else acr_tls_asn1__der_read_tlv(der, nth(3, serial), nth(2, tbs)))
            issuer = (
                None
                if (inner_alg is None)
                else acr_tls_asn1__der_read_tlv(der, nth(3, inner_alg), nth(2, tbs))
            )
            validity = (None if (issuer is None) else acr_tls_asn1__der_read_tlv(der, nth(3, issuer), nth(2, tbs)))
            subject = (None if (validity is None) else acr_tls_asn1__der_read_tlv(der, nth(3, validity), nth(2, tbs)))
            spki = (None if (subject is None) else acr_tls_asn1__der_read_tlv(der, nth(3, subject), nth(2, tbs)))
            if ((serial is None) or
                (inner_alg is None) or
                (issuer is None) or
                (validity is None) or
                (subject is None) or
                (spki is None) or
                (not al_num_eq(nth(0, issuer), 48)) or
                (not al_num_eq(nth(0, validity), 48)) or
                (not al_num_eq(nth(0, subject), 48)) or
                (not al_num_eq(nth(0, spki), 48)) or
                (not al_equal(al_sub(der, nth(3, serial), nth(3, inner_alg)), al_sub(der, nth(3, tbs), nth(3, outer_alg))))):
                return None
            else:
                nb = acr_tls_asn1__der_read_tlv(der, nth(1, validity), nth(2, validity))
                na = (None if (nb is None) else acr_tls_asn1__der_read_tlv(der, nth(3, nb), nth(2, validity)))
                key = acr_tls_asn1__x509_parse_spki(der, spki)
                ext = acr_tls_asn1__x509_parse_extensions(der, nth(3, spki), nth(2, tbs))
                kind = acr_tls_asn1__x509_signature_kind(der, outer_alg)
                nb_sec = (-1 if (nb is None) else acr_tls_asn1__x509_time(der, nb))
                na_sec = (-1 if (na is None) else acr_tls_asn1__x509_time(der, na))
                if ((nb is None) or
                    (na is None) or
                    (key is None) or
                    (ext is None) or
                    (kind is None) or
                    (nb_sec < 0) or
                    (na_sec < 0) or
                    (nb_sec > na_sec) or
                    (not al_num_eq(nth(3, na), nth(2, validity)))):
                    return None
                else:
                    return acr_tls_asn1__make_x509certificate(
                        der,
                        al_sub(der, nth(1, cert), nth(3, tbs)),
                        kind,
                        al_sub(der, al_wrap((nth(1, sigbits) + 1)), nth(2, sigbits)),
                        al_sub(der, nth(3, inner_alg), nth(3, issuer)),
                        al_sub(der, nth(3, validity), nth(3, subject)),
                        nb_sec,
                        na_sec,
                        acr_tls_asn1__x509_name_cn(der, subject, nth(1, subject)),
                        acr_tls_asn1__x509extensions_san_dns_names(ext),
                        acr_tls_asn1__x509extensions_san_ip_names(ext),
                        acr_tls_asn1__x509extensions_san_present(ext),
                        acr_tls_asn1__x509extensions_is_ca(ext),
                        acr_tls_asn1__x509extensions_path_len(ext),
                        acr_tls_asn1__x509extensions_key_usage_present(ext),
                        acr_tls_asn1__x509extensions_key_cert_sign(ext),
                        acr_tls_asn1__x509extensions_digital_signature(ext),
                        acr_tls_asn1__x509extensions_eku_server_auth(ext),
                        key,
                        acr_tls_asn1__x509extensions_eku_client_auth(ext)
                    )

# Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo.
def acr_tls_asn1__tls_extract_cert_ed25519_pub(cert_der: str) -> str | None:
    n = al_len(cert_der)
    c_tlv = acr_tls_asn1__der_read_tlv(cert_der, 0, n)
    if ((c_tlv is None) or (not al_num_eq(nth(0, c_tlv), 48)) or (not al_num_eq(nth(3, c_tlv), n))):
        return None
    else:
        tbs = acr_tls_asn1__der_read_tlv(cert_der, nth(1, c_tlv), nth(2, c_tlv))
        if ((tbs is None) or (not al_num_eq(nth(0, tbs), 48))):
            return None
        else:
            tstart = nth(1, tbs)
            tend = nth(2, tbs)
            first = acr_tls_asn1__der_read_tlv(cert_der, tstart, tend)
            if (first is None):
                return None
            else:
                after_ver = (nth(3, first) if al_num_eq(nth(0, first), 160) else tstart)
                spki_off = acr_tls_asn1__der_skip_n(cert_der, after_ver, tend, 5)
                if (spki_off < 0):
                    return None
                else:
                    spki = acr_tls_asn1__der_read_tlv(cert_der, spki_off, tend)
                    if ((spki is None) or (not al_num_eq(nth(0, spki), 48))):
                        return None
                    else:
                        alg = acr_tls_asn1__der_read_tlv(cert_der, nth(1, spki), nth(2, spki))
                        bs = (None if (alg is None) else acr_tls_asn1__der_read_tlv(cert_der, nth(3, alg), nth(2, spki)))
                        if ((alg is None) or
                            (not al_num_eq(nth(0, alg), 48)) or
                            (bs is None) or
                            (not al_num_eq(nth(0, bs), 3))):
                            return None
                        else:
                            oid_tlv = acr_tls_asn1__der_read_tlv(cert_der, nth(1, alg), nth(2, alg))
                            bs_start = nth(1, bs)
                            bs_end = nth(2, bs)
                            if ((oid_tlv is None) or
                                (not al_num_eq(nth(0, oid_tlv), 6)) or
                                (not al_num_eq(nth(3, oid_tlv), nth(2, alg))) or
                                (not al_num_eq(nth(3, bs), nth(2, spki))) or
                                (not al_equal(al_sub(cert_der, nth(1, oid_tlv), nth(2, oid_tlv)), bytes_concat([bytes_byte(43), bytes_byte(101), bytes_byte(112)]))) or
                                (not al_num_eq(al_wrap((bs_end - bs_start)), 33)) or
                                (not al_num_eq(al_at(cert_der, bs_start), 0))):
                                return None
                            else:
                                return al_sub(cert_der, al_wrap((bs_start + 1)), bs_end)

# Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
def acr_tls_asn1__x509_cert_pubkey(cert_der: str) -> str | None:
    return acr_tls_asn1__tls_extract_cert_ed25519_pub(cert_der)

# Parse a decimal integer beginning at off, stopping at the first nondigit.
def acr_tls_asn1__decimal_at(s: str, off: int, v: int) -> int:
    if (off >= al_len(s)):
        return v
    else:
        c = al_at(s, off)
        if ((c >= 48) and (c <= 57)):
            return acr_tls_asn1__decimal_at(s, al_wrap((off + 1)), al_wrap((al_wrap((v * 10)) + al_wrap((c - 48)))))
        else:
            return v

# Obtain current Unix epoch seconds: combines /proc/stat btime + /proc/uptime and refines with
# /sys/class/rtc/rtc0/since_epoch when present and within [-1, +3]s (eliminating floor(btime)+floor(uptime)
# 0..1.99s truncation lag and preventing a +2s->+3s boundary flap back to proc-now, while still rejecting
# unsynced or local-time hardware RTCs).
# !caps: !fs-ro
def acr_tls_asn1__x509_now_seconds() -> int:
    stat = read_file("/proc/stat")
    at = string_find(stat, "btime ", 0)
    uptime = read_file("/proc/uptime")
    proc_now = (
        -1
        if (at < 0)
        else al_wrap((acr_tls_asn1__decimal_at(stat, al_wrap((at + 6)), 0) + acr_tls_asn1__decimal_at(uptime, 0, 0)))
    )
    if ((proc_now < 0) or (sys_stat("/sys/class/rtc/rtc0/since_epoch") is None)):
        return proc_now
    else:
        rtc_s = read_file("/sys/class/rtc/rtc0/since_epoch")
        if ((al_len(rtc_s) > 0) and (al_at(rtc_s, 0) >= 48) and (al_at(rtc_s, 0) <= 57)):
            rtc = acr_tls_asn1__decimal_at(rtc_s, 0, 0)
            diff = al_wrap((rtc - proc_now))
            if ((diff >= -1) and (diff <= 3)):
                return rtc
            else:
                return proc_now
        else:
            return proc_now

# Whole seconds the true time may exceed x509-now-seconds: that clock is floor(btime) + floor(uptime), trailing
# true time by under 2 s, so a certificate whose notBefore is the next second may already be valid.
# local
def acr_tls_asn1__x509_clock_slack() -> int:
    return 1

# Return t if cert's validity period can contain the true time, which lies in [now, now + 2) seconds: a
# certificate issued within the last 2 s is never read as not yet valid (notAfter keeps the lower bound).
def acr_tls_asn1__x509_time_valid(cert: AcrTlsAsn1__X509Certificate, now: int) -> bool:
    return (
        al_bool((al_wrap((now + acr_tls_asn1__x509_clock_slack())) >= acr_tls_asn1__x509certificate_not_before(cert))) and
        al_bool((now <= acr_tls_asn1__x509certificate_not_after(cert)))
    )

# Require current validity and CA/keyCertSign constraints for an issuing certificate.
# local
def acr_tls_asn1__x509_issuer_valid(cert: AcrTlsAsn1__X509Certificate, now: int) -> bool:
    return (
        (
            (
                True
                if (not al_truthy(acr_tls_asn1__x509certificate_key_usage_present(cert)))
                else acr_tls_asn1__x509certificate_key_cert_sign(cert)
            )
            if al_truthy(acr_tls_asn1__x509certificate_is_ca(cert))
            else None
        )
        if al_truthy(acr_tls_asn1__x509_time_valid(cert, now))
        else None
    )

# Outcome of one path search: ok when a trusted path was found, budget the signature-verification
# allowance left, so an exhaustive search can never cost more checks than it started with.
@dataclass(frozen=True)
class AcrTlsAsn1__X509PathRes:
    ok: bool
    budget: int

# Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
# Colliding CA candidates would otherwise make path building factorial in the chain length.
def acr_tls_asn1__x509_max_sig_checks() -> int:
    return 100

# Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
def acr_tls_asn1__x509_issuer_eligible(cert: AcrTlsAsn1__X509Certificate, issuer: AcrTlsAsn1__X509Certificate, now: int, ca_below: int) -> bool:
    return (
        (
            (
                al_bool((acr_tls_asn1__x509certificate_path_len(issuer) < 0)) or
                al_bool((ca_below <= acr_tls_asn1__x509certificate_path_len(issuer)))
            )
            if al_truthy(acr_tls_asn1__x509_issuer_valid(issuer, now))
            else None
        )
        if al_equal(acr_tls_asn1__x509certificate_issuer(cert), acr_tls_asn1__x509certificate_subject(issuer))
        else None
    )

# EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
def acr_tls_asn1__x509_eku_permits(cert: AcrTlsAsn1__X509Certificate, client_auth: bool) -> bool:
    if al_truthy(client_auth):
        return acr_tls_asn1__x509certificate_eku_client_auth(cert)
    else:
        return acr_tls_asn1__x509certificate_eku_server_auth(cert)

# Drop every intermediate whose DER equals used, so a path never revisits a certificate.
def acr_tls_asn1__x509_without(certs: list[AcrTlsAsn1__X509Certificate], used: AcrTlsAsn1__X509Certificate, acc: list[AcrTlsAsn1__X509Certificate]) -> list[AcrTlsAsn1__X509Certificate]:
    if (certs is None):
        return reverse(acc)
    elif al_equal(acr_tls_asn1__x509certificate_der(head(certs)), acr_tls_asn1__x509certificate_der(used)):
        return acr_tls_asn1__x509_without(tail(certs), used, acc)
    else:
        return acr_tls_asn1__x509_without(tail(certs), used, cons(head(certs), acc))

# Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
def acr_tls_asn1__x509_leaf_usage_ok(cert: AcrTlsAsn1__X509Certificate, client_auth: bool) -> bool:
    return (
        acr_tls_asn1__x509_eku_permits(cert, client_auth)
        if al_truthy((
            True
            if (not al_truthy(acr_tls_asn1__x509certificate_key_usage_present(cert)))
            else acr_tls_asn1__x509certificate_digital_signature(cert)
        ))
        else None
    )

# Parse all certificates in a DER list, failing closed if any is malformed.
def acr_tls_asn1__x509_parse_list(ders: list[str], acc: list[AcrTlsAsn1__X509Certificate]) -> list[AcrTlsAsn1__X509Certificate] | None:
    if (ders is None):
        return reverse(acc)
    else:
        cert = acr_tls_asn1__x509_parse_certificate(head(ders))
        if (cert is None):
            return None
        else:
            return acr_tls_asn1__x509_parse_list(tail(ders), cons(cert, acc))

# Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms.
def acr_tls_asn1__x509_parse_roots(ders: list[str], acc: list[AcrTlsAsn1__X509Certificate]) -> list[AcrTlsAsn1__X509Certificate]:
    if (ders is None):
        return reverse(acc)
    else:
        cert = acr_tls_asn1__x509_parse_certificate(head(ders))
        return acr_tls_asn1__x509_parse_roots(tail(ders), (acc if (cert is None) else cons(cert, acc)))

# Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path.
# !caps: !fs-ro
def acr_tls_asn1__x509_load_ca_argument(pem_or_path: str) -> str:
    if al_num_eq(al_len(pem_or_path), 0):
        return ""
    elif (string_find(pem_or_path, "-----BEGIN CERTIFICATE-----", 0) >= 0):
        return pem_or_path
    else:
        return read_file(pem_or_path)

# Check each CertificateEntry length without treating the chain as PKI trust. This client requests
# no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
# local
def acr_tls_asn1__tls_cert_entries_ok(msg: str, i: int, end: int) -> bool:
    if al_num_eq(i, end):
        return True
    elif (al_wrap((i + 5)) > end):
        return None
    else:
        n = u24_be_at(msg, i)
        ext = al_wrap((al_wrap((i + 3)) + n))
        off = al_wrap((ext + 2))
        return (
            (
                (
                    acr_tls_asn1__tls_cert_entries_ok(msg, off, end)
                    if al_num_eq(u16_be_at(msg, ext), 0)
                    else None
                )
                if (off <= end)
                else None
            )
            if (n > 0)
            else None
        )

# Extract leaf DER only from a well-framed server Certificate with an empty request context.
def acr_tls_asn1__tls_extract_leaf_cert(msg: str) -> str | None:
    n = al_len(msg)
    if ((n >= 14) and
        al_num_eq(al_at(msg, 4), 0) and
        al_num_eq(u24_be_at(msg, 5), al_wrap((n - 8))) and
        al_truthy(acr_tls_asn1__tls_cert_entries_ok(msg, 8, n))):
        return al_sub(msg, 11, al_wrap((11 + u24_be_at(msg, 8))))
    else:
        return None

# Collect every DER certificate from a validated TLS Certificate list.
# local
def acr_tls_asn1__tls_cert_list_loop(msg: str, i: int, end: int, acc: list[str]) -> list[str]:
    if al_num_eq(i, end):
        return reverse(acc)
    else:
        n = u24_be_at(msg, i)
        cert_end = al_wrap((al_wrap((i + 3)) + n))
        next = al_wrap((al_wrap((cert_end + 2)) + u16_be_at(msg, cert_end)))
        return acr_tls_asn1__tls_cert_list_loop(msg, next, end, cons(al_sub(msg, al_wrap((i + 3)), cert_end), acc))

# Extract a complete, nonempty DER chain from a framed TLS Certificate message.
def acr_tls_asn1__tls_extract_cert_chain(msg: str) -> list[str] | None:
    n = al_len(msg)
    if ((n >= 14) and
        al_num_eq(al_at(msg, 4), 0) and
        al_num_eq(u24_be_at(msg, 5), al_wrap((n - 8))) and
        al_truthy(acr_tls_asn1__tls_cert_entries_ok(msg, 8, n))):
        out = acr_tls_asn1__tls_cert_list_loop(msg, 8, n, None)
        if (out is None):
            return None
        else:
            return out
    else:
        return None

