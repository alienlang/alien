# [Alien pure view (python) | 423 fns, 12 structs | 64 effectful]
# effects: spawn=3
from __future__ import annotations
from dataclasses import dataclass
from typing import Annotated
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
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls

# export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, acr-tls-close-notify, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

import acr_net

# Accumulate differences in four lanes where possible; the trip count depends only on length.
# local
def acr_tls__bytes_ct_eq_loop(a: str, b: str, i: int, n: int, diff: int) -> bool:
    if (i >= n):
        return al_bool(al_num_eq(diff, 0))
    elif (al_wrap((i + 4)) <= n):
        return acr_tls__bytes_ct_eq_loop(a, b, al_wrap((i + 4)), n, (diff | (bytes_u32_at(a, i) ^ bytes_u32_at(b, i))))
    else:
        return acr_tls__bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))

# Constant-time byte-string equality comparison for MAC/Finished verification.
# local
def acr_tls__bytes_ct_eq(a: str, b: str) -> bool:
    na = al_len(a)
    nb = al_len(b)
    if (not al_num_eq(na, nb)):
        return None
    else:
        return acr_tls__bytes_ct_eq_loop(a, b, 0, na, 0)

# Format a decimal length or HTTP status on the wire.
# local
def acr_tls__number_to_string(n: int) -> str:
    return str(n)

# Lowercase one ASCII byte while leaving nonletters unchanged.
# local
def acr_tls__ascii_lower_byte(c: int) -> int:
    if ((c >= 65) and (c <= 90)):
        return al_wrap((c + 32))
    else:
        return c

# Compare ASCII DNS names case-insensitively without allocating normalized copies.
# local
def acr_tls__dns_equal_loop(a: str, b: str, i: int) -> bool:
    return (
        True
        if al_num_eq(i, al_len(a))
        else (
            acr_tls__dns_equal_loop(a, b, al_wrap((i + 1)))
            if al_num_eq(acr_tls__ascii_lower_byte(al_at(a, i)), acr_tls__ascii_lower_byte(al_at(b, i)))
            else None
        )
    )

# Compare complete ASCII DNS names case-insensitively and reject embedded NUL bytes.
# local
def acr_tls__dns_equal(a: str, b: str) -> bool:
    return (
        (
            (acr_tls__dns_equal_loop(a, b, 0) if (bytes_find_byte(b, 0, 0) < 0) else None)
            if (bytes_find_byte(a, 0, 0) < 0)
            else None
        )
        if al_num_eq(al_len(a), al_len(b))
        else None
    )

# Parse one canonical IPv4 decimal octet (0..255, no leading zeros) at s[off..end).
# local
def acr_tls__parse_ipv4_octet(s: str, off: int, end: int, val: int, digits: int) -> tuple[int, int] | None:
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
                    return acr_tls__parse_ipv4_octet(s, al_wrap((off + 1)), end, next, al_wrap((digits + 1)))
        else:
            return None

# Parse dotted-quad IPv4 literal into its 4-byte binary representation, or nil if not IPv4.
# local
def acr_tls__parse_ipv4_bytes(s: str) -> str | None:
    n = al_len(s)
    o1 = acr_tls__parse_ipv4_octet(s, 0, n, 0, 0)
    if ((o1 is None) or (tail(o1) >= n) or (not al_num_eq(al_at(s, tail(o1)), 46))):
        return None
    else:
        o2 = acr_tls__parse_ipv4_octet(s, al_wrap((tail(o1) + 1)), n, 0, 0)
        if ((o2 is None) or (tail(o2) >= n) or (not al_num_eq(al_at(s, tail(o2)), 46))):
            return None
        else:
            o3 = acr_tls__parse_ipv4_octet(s, al_wrap((tail(o2) + 1)), n, 0, 0)
            if ((o3 is None) or (tail(o3) >= n) or (not al_num_eq(al_at(s, tail(o3)), 46))):
                return None
            else:
                o4 = acr_tls__parse_ipv4_octet(s, al_wrap((tail(o3) + 1)), n, 0, 0)
                if ((o4 is None) or (not al_num_eq(tail(o4), n))):
                    return None
                else:
                    return (bytes_byte(head(o1)) + bytes_byte(head(o2)) + bytes_byte(head(o3)) + bytes_byte(head(o4)))

# Decode one ASCII hexadecimal digit to 0..15, or -1 on invalid input.
# local
def acr_tls__ipv6_hex_nibble(c: int) -> int:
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
def acr_tls__ipv6_nibble_char(n: int) -> str:
    return bytes_byte((al_wrap((48 + n)) if (n < 10) else al_wrap((87 + n))))

# Format a 16-byte binary IPv6 address as eight colon-separated 4-hex-digit groups.
# local
def acr_tls__format_ipv6_hex(raw: str, i: int, acc: list[str]) -> str:
    if (i >= 16):
        return bytes_concat(reverse(acc))
    else:
        hi = al_at(raw, i)
        lo = al_at(raw, al_wrap((i + 1)))
        grp = (acr_tls__ipv6_nibble_char((hi >> 4)) + acr_tls__ipv6_nibble_char((hi & 15)) + acr_tls__ipv6_nibble_char((lo >> 4)) + acr_tls__ipv6_nibble_char((lo & 15)))
        acc2 = (cons(grp, acc) if al_num_eq(i, 0) else cons(grp, cons(":", acc)))
        return acr_tls__format_ipv6_hex(raw, al_wrap((i + 2)), acc2)

# Parse one 1..4 hex-digit IPv6 group at s[off..end), returning (cons val next-off) or nil.
# local
def acr_tls__parse_ipv6_group(s: str, off: int, end: int, val: int, digits: int) -> tuple[int, int] | None:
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
            d = acr_tls__ipv6_hex_nibble(c)
            if ((d < 0) or (digits >= 4)):
                return None
            else:
                return acr_tls__parse_ipv6_group(s, al_wrap((off + 1)), end, (al_wrap((val << 4)) | d), al_wrap((digits + 1)))

# Parse colon-separated 16-bit IPv6 groups in non-empty slice s[off..end), returning nil on syntax error.
# local
def acr_tls__parse_ipv6_groups(s: str, off: int, end: int, acc: list[int]) -> list[int] | None:
    g = acr_tls__parse_ipv6_group(s, off, end, 0, 0)
    if (g is None):
        return None
    else:
        next = tail(g)
        acc2 = cons(head(g), acc)
        if al_num_eq(next, end):
            return reverse(acc2)
        elif (al_num_eq(al_at(s, next), 58) and (al_wrap((next + 1)) < end)):
            return acr_tls__parse_ipv6_groups(s, al_wrap((next + 1)), end, acc2)
        else:
            return None

# Prepend count zero 16-bit groups onto acc.
# local
def acr_tls__prepend_zeros(count: int, acc: list[int]) -> list[int]:
    if (count <= 0):
        return acc
    else:
        return acr_tls__prepend_zeros(al_wrap((count - 1)), cons(0, acc))

# Serialize a list of 16-bit big-endian IPv6 groups into a binary string.
# local
def acr_tls__encode_ipv6_groups(gs: list[int], acc: list[str]) -> str:
    if (gs is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls__encode_ipv6_groups(tail(gs), cons(acr_tls__bytes_u16_be(head(gs)), acc))

# Format a 16-bit value as four lowercase hex digits (one IPv6 group).
# local
def acr_tls__ipv6_hex16(v: int) -> str:
    return (acr_tls__ipv6_nibble_char(((v >> 12) & 15)) + acr_tls__ipv6_nibble_char(((v >> 8) & 15)) + acr_tls__ipv6_nibble_char(((v >> 4) & 15)) + acr_tls__ipv6_nibble_char((v & 15)))

# Index of the last ":" in s at or before byte i, or -1.
# local
def acr_tls__ipv6_last_colon(s: str, i: int) -> int:
    if (i < 0):
        return -1
    elif al_num_eq(al_at(s, i), 58):
        return i
    else:
        return acr_tls__ipv6_last_colon(s, al_wrap((i - 1)))

# Rewrite the RFC 4291 section 2.2 trailing dotted quad (x:x:x:x:x:x:d.d.d.d, e.g. ::ffff:127.0.0.1) as its two
# 16-bit groups. Returns s unchanged when it has no dot, and "" (never a valid literal) when the text after the
# last colon is not a canonical IPv4 literal.
# local
def acr_tls__ipv6_expand_dotted_tail(s: str) -> str:
    if (bytes_find_byte(s, 0, 46) < 0):
        return s
    else:
        c = acr_tls__ipv6_last_colon(s, al_wrap((al_len(s) - 1)))
        v4 = (None if (c < 0) else acr_tls__parse_ipv4_bytes(al_sub(s, al_wrap((c + 1)), al_len(s))))
        if (v4 is None):
            return ""
        else:
            return (al_sub(s, 0, al_wrap((c + 1))) + acr_tls__ipv6_hex16((al_wrap((al_at(v4, 0) << 8)) | al_at(v4, 1))) + ":" + acr_tls__ipv6_hex16((al_wrap((al_at(v4, 2) << 8)) | al_at(v4, 3))))

# Parse an RFC 4291 IPv6 literal (supporting :: compression, a trailing dotted-quad IPv4 part and optional
# brackets) to 16 bytes, or nil.
# local
def acr_tls__parse_ipv6_bytes(s0: str) -> str | None:
    n0 = al_len(s0)
    s = acr_tls__ipv6_expand_dotted_tail((
        al_sub(s0, 1, al_wrap((n0 - 1)))
        if ((n0 >= 2) and al_num_eq(al_at(s0, 0), 91) and al_num_eq(al_at(s0, al_wrap((n0 - 1))), 93))
        else s0
    ))
    n = al_len(s)
    dpos = string_find(s, "::", 0)
    if (dpos < 0):
        gs = (None if al_num_eq(n, 0) else acr_tls__parse_ipv6_groups(s, 0, n, None))
        if ((gs is None) or (not al_num_eq(al_len(gs), 8))):
            return None
        else:
            return acr_tls__encode_ipv6_groups(gs, None)
    elif (string_find(s, "::", al_wrap((dpos + 2))) >= 0):
        return None
    else:
        rstart = al_wrap((dpos + 2))
        left_ok = al_bool(al_num_eq(dpos, 0))
        right_ok = al_bool(al_num_eq(rstart, n))
        left = (None if al_truthy(left_ok) else acr_tls__parse_ipv6_groups(s, 0, dpos, None))
        right = (None if al_truthy(right_ok) else acr_tls__parse_ipv6_groups(s, rstart, n, None))
        if (((not al_truthy(left_ok)) and (left is None)) or
            ((not al_truthy(right_ok)) and (right is None))):
            return None
        else:
            missing = al_wrap((8 - al_wrap((al_len(left) + al_len(right)))))
            if (missing <= 0):
                return None
            else:
                return acr_tls__encode_ipv6_groups(append(left, acr_tls__prepend_zeros(missing, right)), None)

# Return t if s is a valid IPv4 or IPv6 literal (or contains a colon), never misclassifying digit-leading DNS names.
# local
def acr_tls__hostname_ip_literal(s: str) -> bool:
    return (
        al_bool((bytes_find_byte(s, 0, 58) >= 0)) or
        (
            al_bool((not (acr_tls__parse_ipv4_bytes(s) is None))) or
            al_bool((not (acr_tls__parse_ipv6_bytes(s) is None)))
        )
    )

# Drop one trailing root dot from an absolute DNS name; RFC 6125 compares names without it.
# local
def acr_tls__dns_strip_root_dot(s: str) -> str:
    if ((al_len(s) > 0) and al_num_eq(al_at(s, al_wrap((al_len(s) - 1))), 46)):
        return al_sub(s, 0, al_wrap((al_len(s) - 1)))
    else:
        return s

# Return t if DNS name s is empty or has an empty label (a leading or trailing dot, or two adjacent dots).
# local
def acr_tls__dns_empty_label_p(s: str) -> bool:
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
def acr_tls__hostname_dns_pattern_match(host0: str, pattern0: str) -> bool:
    host = acr_tls__dns_strip_root_dot(host0)
    pattern = acr_tls__dns_strip_root_dot(pattern0)
    if (al_truthy(acr_tls__dns_empty_label_p(host)) or
        al_truthy(acr_tls__dns_empty_label_p(pattern)) or
        (bytes_find_byte(host, 0, 0) >= 0) or
        (bytes_find_byte(pattern, 0, 0) >= 0) or
        (bytes_find_byte(host, 0, 42) >= 0) or
        al_truthy(acr_tls__hostname_ip_literal(host)) or
        al_truthy(acr_tls__hostname_ip_literal(pattern))):
        return None
    elif (not ((al_len(pattern) > 2) and
        al_num_eq(al_at(pattern, 0), 42) and
        al_num_eq(al_at(pattern, 1), 46))):
        return (acr_tls__dns_equal(host, pattern) if (bytes_find_byte(pattern, 0, 42) < 0) else None)
    else:
        suffix = al_sub(pattern, 1, al_len(pattern))
        dot2 = bytes_find_byte(suffix, 1, 46)
        split = bytes_find_byte(host, 0, 46)
        return (
            (
                (
                    (
                        acr_tls__dns_equal(al_sub(host, split, al_len(host)), suffix)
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
def acr_tls__hostname_ip_pattern_match(host: str, pattern: str) -> bool:
    if (al_num_eq(al_len(host), 0) or
        al_num_eq(al_len(pattern), 0) or
        (bytes_find_byte(host, 0, 0) >= 0) or
        (bytes_find_byte(pattern, 0, 0) >= 0)):
        return None
    elif (not (acr_tls__parse_ipv6_bytes(host) is None)):
        hb = acr_tls__parse_ipv6_bytes(host)
        pb = acr_tls__parse_ipv6_bytes(pattern)
        return (al_bool((not (hb is None))) and (al_bool((not (pb is None))) and al_equal(hb, pb)))
    elif (not (acr_tls__parse_ipv4_bytes(host) is None)):
        hb = acr_tls__parse_ipv4_bytes(host)
        pb = acr_tls__parse_ipv4_bytes(pattern)
        return (al_bool((not (hb is None))) and (al_bool((not (pb is None))) and al_equal(hb, pb)))
    else:
        return None

# Match one RFC 6125 DNS or IP identity, allowing wildcards only on non-IP DNS names.
# local
def acr_tls__hostname_pattern_match(host: str, pattern: str) -> bool:
    if al_truthy(acr_tls__hostname_ip_literal(host)):
        return acr_tls__hostname_ip_pattern_match(host, pattern)
    else:
        return acr_tls__hostname_dns_pattern_match(host, pattern)

# Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
# local
def acr_tls__x509_endpoint_match(host: str, san_dns: list[str], san_ips: list[str], common_name: str, san_present: bool) -> bool:
    if al_truthy(acr_tls__hostname_ip_literal(host)):
        return acr_tls__hostname_ip_any_match(host, san_ips)
    elif al_truthy(san_present):
        return acr_tls__hostname_dns_any_match(host, san_dns)
    else:
        return acr_tls__hostname_dns_pattern_match(host, common_name)

# Match a host against SAN identities, falling back to CN only when SAN is absent.
def acr_tls__acr_tls_hostname_match(host: str, san_names: list[str], common_name: str, san_present: bool) -> bool:
    if al_truthy(acr_tls__hostname_ip_literal(host)):
        return (acr_tls__hostname_ip_any_match(host, san_names) if al_truthy(san_present) else None)
    elif al_truthy(san_present):
        return acr_tls__hostname_dns_any_match(host, san_names)
    else:
        return acr_tls__hostname_dns_pattern_match(host, common_name)

# Match a DNS host against any presented dNSName SAN identity.
# local
def acr_tls__hostname_dns_any_match(host: str, names: list[str]) -> bool:
    return (
        al_or(
            acr_tls__hostname_dns_pattern_match(host, head(names)),
            lambda: acr_tls__hostname_dns_any_match(host, tail(names))
        )
        if (not (names is None))
        else None
    )

# Match an IP literal against any presented iPAddress SAN identity.
# local
def acr_tls__hostname_ip_any_match(host: str, names: list[str]) -> bool:
    return (
        al_or(
            acr_tls__hostname_ip_pattern_match(host, head(names)),
            lambda: acr_tls__hostname_ip_any_match(host, tail(names))
        )
        if (not (names is None))
        else None
    )

# Decode one Base64 character, returning -1 for whitespace and -2 for invalid input.
# local
def acr_tls__base64_value(c: int) -> int:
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
def acr_tls__base64_decode_loop(s: str, i: int, bits: int, nbits: int, padded: bool, acc: list[str]) -> str | None:
    if (i >= al_len(s)):
        if ((nbits >= 6) or
            ((nbits > 0) and (not al_num_eq((bits & al_wrap((al_wrap((1 << (nbits & 63))) - 1))), 0)))):
            return None
        else:
            return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if al_num_eq(c, 61):
            return acr_tls__base64_padding_only(s, al_wrap((i + 1)), bits, nbits, acc)
        else:
            v = acr_tls__base64_value(c)
            if al_num_eq(v, -1):
                return acr_tls__base64_decode_loop(s, al_wrap((i + 1)), bits, nbits, padded, acc)
            elif ((v < 0) or al_truthy(padded)):
                return None
            else:
                next = (al_wrap((bits << 6)) | v)
                count = al_wrap((nbits + 6))
                if (count >= 8):
                    return acr_tls__base64_decode_loop(s, al_wrap((i + 1)), next, al_wrap((count - 8)), None, cons(bytes_byte(((next >> (al_wrap((count - 8)) & 63)) & 255)), acc))
                else:
                    return acr_tls__base64_decode_loop(s, al_wrap((i + 1)), next, count, None, acc)

# Accept only padding and whitespace after the first Base64 equals sign.
# local
def acr_tls__base64_padding_only(s: str, i: int, bits: int, nbits: int, acc: list[str]) -> str | None:
    if (i >= al_len(s)):
        if (al_num_eq(nbits, 0) or
            (nbits >= 6) or
            (not al_num_eq((bits & al_wrap((al_wrap((1 << (nbits & 63))) - 1))), 0))):
            return None
        else:
            return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 61) or al_num_eq(acr_tls__base64_value(c), -1)):
            return acr_tls__base64_padding_only(s, al_wrap((i + 1)), bits, nbits, acc)
        else:
            return None

# Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
def acr_tls__acr_tls_parse_pem(pem: str) -> list[str]:
    return acr_tls__pem_cert_loop(pem, 0, None)

# Scan a PEM bundle without accepting unterminated or mislabeled blocks.
# local
def acr_tls__pem_cert_loop(pem: str, off: int, acc: list[str]) -> list[str]:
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
            der = acr_tls__base64_decode_loop(al_sub(pem, body, end), 0, 0, 0, None, None)
            return acr_tls__pem_cert_loop(pem, al_wrap((end + al_len(finish))), (acc if (der is None) else cons(der, acc)))

# Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
# !caps: (!fs-ro !try)
def acr_tls__acr_tls_load_system_ca() -> str:
    first = xa_try((lambda : read_file("/etc/ssl/certs/ca-certificates.crt")))
    if al_eq(al_at(first, 0), sym("ok")):
        return al_at(first, 1)
    else:
        second = xa_try((lambda : read_file("/etc/pki/tls/certs/ca-bundle.crt")))
        if al_eq(al_at(second, 0), sym("ok")):
            return al_at(second, 1)
        else:
            return ""

# Read a fresh Linux CSPRNG UUID; do not substitute a predictable fallback on failure.
# local
# !caps: !fs-ro
def acr_tls__random_uuid() -> str:
    u = read_file("/proc/sys/kernel/random/uuid")
    if al_num_eq(al_len(u), 37):
        return u
    else:
        raise RuntimeError("Could not read kernel random UUID")

# Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits.
# local
# !caps: !fs-ro
def acr_tls__random32() -> str:
    return sha256((acr_tls__random_uuid() + acr_tls__random_uuid() + acr_tls__random_uuid()))

# XOR equal-length byte strings from end to front to produce a forward byte list.
# local
def acr_tls__bytes_xor_loop(a: str, b: str, i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        return acr_tls__bytes_xor_loop(a, b, al_wrap((i - 1)), cons(bytes_byte((al_at(a, i) ^ al_at(b, i))), acc))

# XOR equal-length byte strings for the per-record nonce.
# local
def acr_tls__bytes_xor(a: str, b: str) -> str:
    return acr_tls__bytes_xor_loop(a, b, al_wrap((al_len(a) - 1)), None)

# Encode 16-bit big-endian.
# local
def acr_tls__bytes_u16_be(v: int) -> str:
    return (bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Encode 24-bit big-endian.
# local
def acr_tls__bytes_u24_be(v: int) -> str:
    return (bytes_byte(((v >> 16) & 255)) + bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Serialize an unsigned 32-bit word without shifting BigInts.
# local
def acr_tls__bytes_u32_be(v: int) -> str:
    return (bytes_byte((v >> 24)) + bytes_byte((v >> 16)) + bytes_byte((v >> 8)) + bytes_byte(v))

# Represent an unsigned 64-bit word as two independent fixnum lanes.
@dataclass(frozen=True)
class AcrTls__Word64:
    hi: int
    lo: int

# Serialize the two lanes most-significant first, including values beyond the fixnum range.
# local
def acr_tls__word64_be(v: AcrTls__Word64) -> str:
    return (acr_tls__bytes_u32_be(acr_tls__word64_hi(v)) + acr_tls__bytes_u32_be(acr_tls__word64_lo(v)))

# Read 16-bit big-endian from string.
# local
def acr_tls__u16_be_at(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))

# Read 24-bit big-endian from string.
# local
def acr_tls__u24_be_at(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))

# Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
# local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
# local
def acr_tls__decimal_to_le32(dec: str) -> str:
    number = al_int(dec)
    radix = 18446744073709551616
    hi = al_div(number, radix)
    hi2 = al_div(hi, radix)
    return (bytes_u64((number % radix)) + bytes_u64((hi % radix)) + bytes_u64((hi2 % radix)) + bytes_u64(al_div(hi2, radix)))

# Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value.
# local
def acr_tls__le32_decimal(input: str) -> str:
    radix = 18446744073709551616
    return str((bytes_u64_at(input, 0) + (radix * (bytes_u64_at(input, 8) + (radix * (bytes_u64_at(input, 16) + (radix * bytes_u64_at(input, 24))))))))

# Mask a fixnum to the low 32 bits.
# local
def acr_tls__u32(x: int) -> int:
    return (x & 4294967295)

# Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
# local
def acr_tls__zero_bytes(n: int) -> str:
    if (n <= 8):
        return al_sub(bytes_u64(0), 0, n)
    else:
        return (bytes_u64(0) + acr_tls__zero_bytes(al_wrap((n - 8))))

# Fifteen radix-2^17 limbs span exactly 255 bits. 2^255 folds to 19 modulo p.
type AcrTls__Field = Annotated[list[int], 15]

# Emit n unrolled 15-limb radix-2^17 carry passes folding 2^255 -> 19, then pack into a Field vector.
# macro
def acr_tls__fp_reduce_passes(n):
    limb = (lambda i: string_to_symbol(("v" + str(i))))
    add_pass = (lambda self, i, acc: (
        cons([sym("v0"), [sym("fx+"), sym("v0"), [sym("fx*"), sym("c"), 19]]], acc)
        if (i >= 15)
        else (
            lambda v:
                (
                    lambda acc1:
                        (
                            lambda acc2:
                                (lambda acc3: self(self, (i + 1), acc3))(cons([v, [sym("fxand"), v, 131071]], acc2))
                        )(cons([sym("c"), [sym("fxshr"), v, 17]], acc1))
                )((acc if al_num_eq(i, 0) else cons([v, [sym("fx+"), v, sym("c")]], acc)))
        )(limb(i))
    ))
    passes = (lambda self, p, acc: (acc if (p >= n) else self(self, (p + 1), add_pass(add_pass, 0, acc))))
    limbs = (lambda self, i, acc: (acc if (i < 0) else self(self, (i - 1), cons(limb(i), acc))))
    bnds = reverse(
        cons(
            [
                [sym("r"), [sym("!i64-vec"), 15]],
                [sym("i64-vec-from-list"), cons(sym("list"), limbs(limbs, 14, None))]
            ],
            passes(passes, 0, None)
        )
    )
    return [sym("let*"), bnds, sym("r")]

# Emit a 15-limb fp-reduce call applying binary op to corresponding limbs of a and b.
# macro
def acr_tls__fp_binop_reduce(op, a, b):
    go = (lambda self, i, acc: (
        cons(sym("fp-reduce"), acc)
        if (i < 0)
        else self(self, (i - 1), cons([op, [sym("i64-vec-ref"), a, i], [sym("i64-vec-ref"), b, i]], acc))
    ))
    return go(go, 14, None)

# Emit a 15-limb fp-reduce call scaling each limb of a by constant or scalar k.
# macro
def acr_tls__fp_scale_reduce(a, k):
    go = (lambda self, i, acc: (
        cons(sym("fp-reduce"), acc)
        if (i < 0)
        else self(self, (i - 1), cons([sym("fx*"), k, [sym("i64-vec-ref"), a, i]], acc))
    ))
    return go(go, 14, None)

# Emit a 15-limb masked selection packed into a Field vector.
# macro
def acr_tls__fp_select_limbs(a, b, mask):
    go = (lambda self, i, acc: (
        [sym("i64-vec-from-list"), cons(sym("list"), acc)]
        if (i < 0)
        else self(self, (i - 1), cons([sym("fp-select-limb"), a, b, mask, i], acc))
    ))
    return go(go, 14, None)

# Emit unrolled 15-limb schoolbook multiplication with left-linear fx+ chains and 2^255 -> 19 folding.
# macro
def acr_tls__fp_mul_body(a, b):
    lsym = (lambda pfx, i: string_to_symbol((pfx + str(i))))
    sum_fold = (lambda self, acc, xs: (acc if (xs is None) else self(self, [sym("fx+"), acc, head(xs)], tail(xs))))
    sum_list = (lambda xs: sum_fold(sum_fold, head(xs), tail(xs)))
    loads = (lambda self, pfx, vec_2, i, acc: (
        acc
        if (i < 0)
        else self(self, pfx, vec_2, (i - 1), cons([lsym(pfx, i), [sym("i64-vec-ref"), vec_2, i]], acc))
    ))
    terms = (lambda self, i, hi, k, acc: (
        reverse(acc)
        if (i > hi)
        else self(self, (i + 1), hi, k, cons([sym("fx*"), lsym("a", i), lsym("b", (k - i))], acc))
    ))
    coeff = (lambda k: (
        lambda lo:
            (
                lo
                if al_num_eq(k, 14)
                else [sym("fx+"), lo, [sym("fx*"), 19, sum_list(terms(terms, (k + 1), 14, (k + 15), None))]]
            )
    )(sum_list(terms(terms, 0, k, k, None))))
    coeffs = (lambda self, k, acc: (acc if (k < 0) else self(self, (k - 1), cons(coeff(k), acc))))
    bnds = loads(loads, "a", a, 14, loads(loads, "b", b, 14, None))
    return [sym("let*"), bnds, cons(sym("fp-reduce"), coeffs(coeffs, 14, None))]

# Emit unrolled 15-limb squaring exploiting off-diagonal symmetry (2x low, 38x high, 19x high diagonal).
# macro
def acr_tls__fp_square_body(a):
    asym = (lambda i: string_to_symbol(("a" + str(i))))
    sum_fold = (lambda self, acc, xs: (acc if (xs is None) else self(self, [sym("fx+"), acc, head(xs)], tail(xs))))
    sum_list = (lambda xs: sum_fold(sum_fold, head(xs), tail(xs)))
    loads = (lambda self, i, acc: (acc if (i < 0) else self(self, (i - 1), cons([asym(i), [sym("i64-vec-ref"), a, i]], acc))))
    pairs = (lambda self, i, hi, sum_2, acc: (
        reverse(acc)
        if (i > hi)
        else self(self, (i + 1), hi, sum_2, cons([sym("fx*"), asym(i), asym((sum_2 - i))], acc))
    ))
    coeff = (lambda k: (
        lambda even_k:
            (
                lambda lo_diag:
                    (
                        lambda lo_hi:
                            (
                                lambda lo_ps:
                                    (
                                        lambda hi_sum:
                                            (
                                                lambda hi_diag:
                                                    (
                                                        lambda hi_hi:
                                                            (
                                                                lambda hi_ps:
                                                                    (lambda parts: sum_list(parts))(append(lo_diag, append(lo_ps, append(hi_diag, hi_ps))))
                                                            )((
                                                                    [[sym("fx*"), 38, sum_list(pairs(pairs, (k + 1), hi_hi, hi_sum, None))]]
                                                                    if ((k + 1) <= hi_hi)
                                                                    else None
                                                                ))
                                                    )((al_div((hi_sum - 1), 2) if al_truthy(even_k) else (al_div(hi_sum, 2) - 1)))
                                            )((
                                                    None
                                                    if al_truthy(even_k)
                                                    else (lambda m: [[sym("fx*"), 19, [sym("fx*"), asym(m), asym(m)]]])(al_div(hi_sum, 2))
                                                ))
                                    )((k + 15))
                            )(([[sym("fx*"), 2, sum_list(pairs(pairs, 0, lo_hi, k, None))]] if (lo_hi >= 0) else None))
                    )(((al_div(k, 2) - 1) if al_truthy(even_k) else al_div((k - 1), 2)))
            )(((lambda m: [[sym("fx*"), asym(m), asym(m)]])(al_div(k, 2)) if al_truthy(even_k) else None))
    )(al_bool(al_num_eq((k % 2), 0))))
    coeffs = (lambda self, k, acc: (acc if (k < 0) else self(self, (k - 1), cons(coeff(k), acc))))
    return [sym("let*"), loads(loads, 14, None), cons(sym("fp-reduce"), coeffs(coeffs, 14, None))]

# Reduce fifteen unreduced limb sums through three unrolled carry passes and materialize one Field vector.
# local
def acr_tls__fp_reduce(v0: int, v1: int, v2: int, v3: int, v4: int, v5: int, v6: int, v7: int, v8: int, v9: int, v10: int, v11: int, v12: int, v13: int, v14: int) -> AcrTls__Field:
    return acr_tls__fp_reduce_passes(3)

# Add two field elements modulo p.
# local
def acr_tls__fp_add(a: AcrTls__Field, b: AcrTls__Field) -> AcrTls__Field:
    return acr_tls__fp_binop_reduce(fx_plus_, a, b)

# Subtract two field elements modulo p; negative limbs are carried with arithmetic shifts.
# local
def acr_tls__fp_sub(a: AcrTls__Field, b: AcrTls__Field) -> AcrTls__Field:
    return acr_tls__fp_binop_reduce(fx_, a, b)

# Reduced schoolbook product. In coefficient k, terms with i+j=k+15 contribute 19*a[i]*b[j].
# Each coefficient is below 15*19*2^34 < 2^43, well within signed fixnums.
# local
def acr_tls__fp_mul(a: AcrTls__Field, b: AcrTls__Field) -> AcrTls__Field:
    return acr_tls__fp_mul_body(a, b)

# Multiply by the public Montgomery coefficient without a full convolution.
# local
def acr_tls__fp_scale(a: AcrTls__Field, k: int) -> AcrTls__Field:
    return acr_tls__fp_scale_reduce(a, k)

# Build the public field constants smaller than one limb.
# local
def acr_tls__fp_small(x: int) -> AcrTls__Field:
    return map_put(([0] * 15), 0, x)

# Load successive 17-bit little-endian digits, ignoring bit 255.
# local
def acr_tls__fp_load(s: str, i: int, v: Annotated[list[int], 15]) -> AcrTls__Field:
    if al_num_eq(i, 15):
        return v
    else:
        bit = al_wrap((i * 17))
        off = (bit >> 3)
        x = (al_at(s, off) | (al_wrap((al_at(s, al_wrap((off + 1))) << 8)) | al_wrap((al_at(s, al_wrap((off + 2))) << 16))))
        v_2: Annotated[list[int], 15] = map_put(v, i, ((x >> ((bit & 7) & 63)) & 131071))
        return acr_tls__fp_load(s, al_wrap((i + 1)), v_2)

# Evaluate whether every limb above limb zero is all ones, without early exits.
# local
def acr_tls__fp_high_difference(v: AcrTls__Field, i: int, d: int) -> int:
    if al_num_eq(i, 15):
        return d
    else:
        return acr_tls__fp_high_difference(v, al_wrap((i + 1)), (d | (al_vec_ref(v, i) ^ 131071)))

# Serialize the field value one byte at a time; the subtraction mask selects v or v-p.
# local
def acr_tls__fp_store(v: AcrTls__Field, low: int, high_mask: int, i: int, acc: list[str]) -> str:
    if (i < 0):
        return bytes_concat(acc)
    else:
        bit = al_wrap((i * 8))
        j = al_wrap((bit // 17))
        shift = (bit % 17)
        a = (low if al_num_eq(j, 0) else (high_mask & al_vec_ref(v, j)))
        b = (0 if al_num_eq(j, 14) else (high_mask & al_vec_ref(v, al_wrap((j + 1)))))
        x = (a | al_wrap((b << 17)))
        return acr_tls__fp_store(v, low, high_mask, al_wrap((i - 1)), cons(bytes_byte((x >> (shift & 63))), acc))

# Canonicalize [0, 2^255) by subtracting p precisely when all high limbs are full and low >= p mod 2^17.
# local
def acr_tls__fp_to_bytes(v: AcrTls__Field) -> str:
    lo = v[0]
    sub_mask = ((al_wrap((acr_tls__fp_high_difference(v, 1, 0) - 1)) >> 17) & al_wrap((-(al_wrap((lo + 19)) >> 17))))
    low = al_wrap((lo - (sub_mask & 131053)))
    return acr_tls__fp_store(v, low, (sub_mask ^ -1), 31, None)

# Public curve-point validation compares canonical field encodings.
# local
def acr_tls__fp_eq(a: AcrTls__Field, b: AcrTls__Field) -> bool:
    return al_equal(acr_tls__fp_to_bytes(a), acr_tls__fp_to_bytes(b))

# One limb of a masked coordinate selection.
# local
def acr_tls__fp_select_limb(a: AcrTls__Field, b: AcrTls__Field, mask: int, i: int) -> int:
    x = al_vec_ref(a, i)
    return (x ^ (mask & (x ^ al_vec_ref(b, i))))

# Keep the first coordinate for bit zero or the second for bit one, with a mask rather than a branch on
# an X25519 scalar bit.
# local
def acr_tls__fp_select(a: AcrTls__Field, b: AcrTls__Field, bit: int) -> AcrTls__Field:
    mask = al_wrap((-bit))
    r: Annotated[list[int], 15] = acr_tls__fp_select_limbs(a, b, mask)
    return r

# Square in radix 2^17. Off-diagonal terms occur twice; terms beyond limb 14 fold by 19.
# The access pattern is fixed and the coefficient bound matches fp-mul.
# local
def acr_tls__fp_square(a: AcrTls__Field) -> AcrTls__Field:
    return acr_tls__fp_square_body(a)

# Repeated squares over a fixed field exponent or addition-chain segment.
# local
def acr_tls__fp_squares(a: AcrTls__Field, count: int) -> AcrTls__Field:
    if al_num_eq(count, 0):
        return a
    else:
        return acr_tls__fp_squares(acr_tls__fp_square(a), al_wrap((count - 1)))

# Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root.
# local
def acr_tls__fp_chain250(z: AcrTls__Field) -> tuple[AcrTls__Field, AcrTls__Field]:
    z2 = acr_tls__fp_square(z)
    z8 = acr_tls__fp_squares(z2, 2)
    z9 = acr_tls__fp_mul(z, z8)
    z11 = acr_tls__fp_mul(z2, z9)
    p5 = acr_tls__fp_mul(acr_tls__fp_square(z11), z9)
    p10 = acr_tls__fp_mul(acr_tls__fp_squares(p5, 5), p5)
    p20 = acr_tls__fp_mul(acr_tls__fp_squares(p10, 10), p10)
    p40 = acr_tls__fp_mul(acr_tls__fp_squares(p20, 20), p20)
    p50 = acr_tls__fp_mul(acr_tls__fp_squares(p40, 10), p10)
    p100 = acr_tls__fp_mul(acr_tls__fp_squares(p50, 50), p50)
    p200 = acr_tls__fp_mul(acr_tls__fp_squares(p100, 100), p100)
    p250 = acr_tls__fp_mul(acr_tls__fp_squares(p200, 50), p50)
    return cons(p250, z11)

# Invert with the fixed exponent p-2. Zero maps to zero for the X25519 ladder.
# local
def acr_tls__fp_inv(z: AcrTls__Field) -> AcrTls__Field:
    chain = acr_tls__fp_chain250(z)
    return acr_tls__fp_mul(acr_tls__fp_squares(head(chain), 5), tail(chain))

# Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt.
# local
def acr_tls__scalar_bit(s: str, i: int) -> int:
    return ((al_at(s, (i >> 3)) >> ((i & 7) & 63)) & 1)

# Clear the low three bits and top bit, then set bit 254 (RFC 7748).
# local
def acr_tls__x25519_clamp_scalar(k: str) -> str:
    return (bytes_byte((al_at(k, 0) & 248)) + al_sub(k, 1, 31) + bytes_byte(((al_at(k, 31) & 127) | 64)))

# Advance the RFC 7748 Montgomery ladder in projective coordinates.
# The ladder uses fixed-width field operations and masked swaps on every scalar bit.
# local
def acr_tls__x25519_ladder(scalar: str, u: AcrTls__Field, i: int, x2: AcrTls__Field, z2: AcrTls__Field, x3: AcrTls__Field, z3: AcrTls__Field, swap: int) -> str:
    if (i < 0):
        x = acr_tls__fp_select(x2, x3, swap)
        z = acr_tls__fp_select(z2, z3, swap)
        return acr_tls__fp_to_bytes(acr_tls__fp_mul(x, acr_tls__fp_inv(z)))
    else:
        bit = acr_tls__scalar_bit(scalar, i)
        s = (swap ^ bit)
        nx2 = acr_tls__fp_select(x2, x3, s)
        nz2 = acr_tls__fp_select(z2, z3, s)
        nx3 = acr_tls__fp_select(x3, x2, s)
        nz3 = acr_tls__fp_select(z3, z2, s)
        a = acr_tls__fp_add(nx2, nz2)
        aa = acr_tls__fp_square(a)
        b = acr_tls__fp_sub(nx2, nz2)
        bb = acr_tls__fp_square(b)
        e = acr_tls__fp_sub(aa, bb)
        c = acr_tls__fp_add(nx3, nz3)
        d = acr_tls__fp_sub(nx3, nz3)
        da = acr_tls__fp_mul(d, a)
        cb = acr_tls__fp_mul(c, b)
        sum_2 = acr_tls__fp_add(da, cb)
        diff = acr_tls__fp_sub(da, cb)
        return acr_tls__x25519_ladder(scalar, u, al_wrap((i - 1)), acr_tls__fp_mul(aa, bb), acr_tls__fp_mul(e, acr_tls__fp_add(aa, acr_tls__fp_scale(e, 121665))), acr_tls__fp_square(sum_2), acr_tls__fp_mul(u, acr_tls__fp_square(diff)), bit)

# Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
def acr_tls__x25519_scalarmult(k: str, u: str) -> str:
    if ((not al_num_eq(al_len(k), 32)) or (not al_num_eq(al_len(u), 32))):
        raise RuntimeError("X25519 requires 32-byte inputs")
    else:
        coord = acr_tls__fp_load(u, 0, ([0] * 15))
        return acr_tls__x25519_ladder(acr_tls__x25519_clamp_scalar(k), coord, 254, acr_tls__fp_small(1), acr_tls__fp_small(0), coord, acr_tls__fp_small(1), 0)

# X25519 base-point multiplication (u = 9).
def acr_tls__x25519_base(k: str) -> str:
    base9 = (bytes_byte(9) + acr_tls__zero_bytes(31))
    return acr_tls__x25519_scalarmult(k, base9)

# Emit 20-round unrolled ChaCha20 keystream XOR into flat let* locals so state stays in registers.
# macro
def acr_tls__chacha20_unrolled_xor64(key, ctr, nonce, data, off):
    xsym = (lambda i: string_to_symbol(("x" + str(i))))
    rot32 = (lambda v, l, r: [sym("fxand"), [sym("fxor"), [sym("fxshl"), v, l], [sym("fxshr"), v, r]], 4294967295])
    qr_step = (lambda a, b, d, l, r, acc: cons(
        [d, rot32(d, l, r)],
        cons([d, [sym("fxxor"), d, a]], cons([a, [sym("fxand"), [sym("fx+"), a, b], 4294967295]], acc))
    ))
    qr = (lambda ia, ib, ic, id, acc: (
        lambda a, b, c, d:
            qr_step(c, d, b, 7, 25, qr_step(a, b, d, 8, 24, qr_step(c, d, b, 12, 20, qr_step(a, b, d, 16, 16, acc))))
    )(xsym(ia), xsym(ib), xsym(ic), xsym(id)))
    dr = (lambda acc: qr(3, 4, 9, 14, qr(2, 7, 8, 13, qr(1, 6, 11, 12, qr(0, 5, 10, 15, qr(3, 7, 11, 15, qr(2, 6, 10, 14, qr(1, 5, 9, 13, qr(0, 4, 8, 12, acc)))))))))
    rounds = (lambda self, n, acc: (acc if (n <= 0) else self(self, (n - 1), dr(acc))))
    init_bnds = [
        [sym("k0"), [sym("bytes-u32-at"), key, 0]],
        [sym("k1"), [sym("bytes-u32-at"), key, 4]],
        [sym("k2"), [sym("bytes-u32-at"), key, 8]],
        [sym("k3"), [sym("bytes-u32-at"), key, 12]],
        [sym("k4"), [sym("bytes-u32-at"), key, 16]],
        [sym("k5"), [sym("bytes-u32-at"), key, 20]],
        [sym("k6"), [sym("bytes-u32-at"), key, 24]],
        [sym("k7"), [sym("bytes-u32-at"), key, 28]],
        [sym("n0"), [sym("bytes-u32-at"), nonce, 0]],
        [sym("n1"), [sym("bytes-u32-at"), nonce, 4]],
        [sym("n2"), [sym("bytes-u32-at"), nonce, 8]],
        [sym("x0"), 1634760805],
        [sym("x1"), 857760878],
        [sym("x2"), 2036477234],
        [sym("x3"), 1797285236],
        [sym("x4"), sym("k0")],
        [sym("x5"), sym("k1")],
        [sym("x6"), sym("k2")],
        [sym("x7"), sym("k3")],
        [sym("x8"), sym("k4")],
        [sym("x9"), sym("k5")],
        [sym("x10"), sym("k6")],
        [sym("x11"), sym("k7")],
        [sym("x12"), ctr],
        [sym("x13"), sym("n0")],
        [sym("x14"), sym("n1")],
        [sym("x15"), sym("n2")]
    ]
    inits = [
        1634760805,
        857760878,
        2036477234,
        1797285236,
        sym("k0"),
        sym("k1"),
        sym("k2"),
        sym("k3"),
        sym("k4"),
        sym("k5"),
        sym("k6"),
        sym("k7"),
        ctr,
        sym("n0"),
        sym("n1"),
        sym("n2")
    ]
    out_words = (lambda self, i, ys, acc: (
        cons(sym("cat"), reverse(acc))
        if (ys is None)
        else (
            lambda pos:
                self(self, (i + 1), tail(ys), cons(
                    [
                        sym("bytes-u32"),
                        [sym("fxxor"), [sym("fx+"), xsym(i), head(ys)], [sym("bytes-u32-at"), data, pos]]
                    ],
                    acc
                ))
        )((off if al_num_eq(i, 0) else [sym("fx+"), off, (i * 4)]))
    ))
    all_bnds = reverse(rounds(rounds, 10, reverse(init_bnds)))
    return [sym("let*"), all_bnds, out_words(out_words, 0, inits, None)]

# XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
# are unrolled at compile time into flat locals so the state stays in registers/frame.
# local
def acr_tls__chacha20_xor64(key: str, ctr: int, nonce: str, data: str, off: int) -> str:
    return acr_tls__chacha20_unrolled_xor64(key, ctr, nonce, data, off)

# Produce a block after the caller has checked key, nonce and counter bounds.
# local
def acr_tls__chacha20_block_core(key: str, counter: int, nonce: str) -> str:
    return acr_tls__chacha20_xor64(key, counter, nonce, acr_tls__zero_bytes(64), 0)

# Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
# local
def acr_tls__chacha20_inputs_ok(key: str, ctr: int, nonce: str, n: int) -> bool:
    return (
        al_bool(al_num_eq(al_len(key), 32)) and
        (
            al_bool(al_num_eq(al_len(nonce), 12)) and
            (
                al_bool((ctr >= 0)) and
                (al_bool((ctr <= 4294967295)) and al_bool((n <= ((4294967296 - ctr) * 64))))
            )
        )
    )

# Produce one 64-byte ChaCha20 block; reject invalid inputs before doing word arithmetic.
def acr_tls__chacha20_block(key: str, counter: int, nonce: str) -> str:
    if al_truthy(acr_tls__chacha20_inputs_ok(key, counter, nonce, 64)):
        return acr_tls__chacha20_block_core(key, counter, nonce)
    else:
        raise RuntimeError("Invalid ChaCha20 key, nonce or counter")

# Encrypt/decrypt data[off..end) in place-read 64-byte blocks, one output string per block, joined once.
# Only a final partial block slices its input and keystream.
# local
def acr_tls__chacha20_stream(key: str, ctr: int, nonce: str, data: str, off: int, end: int, acc: list[str]) -> str:
    rem = al_wrap((end - off))
    if (rem <= 0):
        return bytes_concat(reverse(acc))
    elif (rem >= 64):
        return acr_tls__chacha20_stream(key, al_wrap((ctr + 1)), nonce, data, al_wrap((off + 64)), end, cons(acr_tls__chacha20_xor64(key, ctr, nonce, data, off), acc))
    else:
        return bytes_concat(
            reverse(
                cons(
                    acr_tls__bytes_xor(al_sub(data, off, end), al_sub((acr_tls__chacha20_block_core(key, ctr, nonce)), 0, rem)),
                    acc
                )
            )
        )

# Encrypt/decrypt a stream without ever reusing block counter zero on overflow.
def acr_tls__chacha20_encrypt(key: str, counter: int, nonce: str, plaintext: str) -> str:
    if al_truthy(acr_tls__chacha20_inputs_ok(key, counter, nonce, al_len(plaintext))):
        return acr_tls__chacha20_stream(key, counter, nonce, plaintext, 0, al_len(plaintext), None)
    else:
        raise RuntimeError("Invalid ChaCha20 key, nonce or counter range")

# Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
# local
def acr_tls__poly1305_finish(key: str, h0: int, h1: int, h2: int, h3: int, h4: int) -> str:
    mask = 67108863
    h2_2 = al_wrap((h2 + (h1 >> 26)))
    h1_2 = (h1 & mask)
    h3_2 = al_wrap((h3 + (h2_2 >> 26)))
    h2_3 = (h2_2 & mask)
    h4_2 = al_wrap((h4 + (h3_2 >> 26)))
    h3_3 = (h3_2 & mask)
    h0_2 = al_wrap((h0 + al_wrap(((h4_2 >> 26) * 5))))
    h4_3 = (h4_2 & mask)
    h1_3 = al_wrap((h1_2 + (h0_2 >> 26)))
    h0_3 = (h0_2 & mask)
    g0 = al_wrap((h0_3 + 5))
    g1 = al_wrap((h1_3 + (g0 >> 26)))
    g2 = al_wrap((h2_3 + (g1 >> 26)))
    g3 = al_wrap((h3_3 + (g2 >> 26)))
    g4 = al_wrap((al_wrap((h4_3 + (g3 >> 26))) - 67108864))
    keep = (g4 >> 26)
    reduce = (keep ^ -1)
    h0_4 = ((h0_3 & keep) | ((g0 & mask) & reduce))
    h1_4 = ((h1_3 & keep) | ((g1 & mask) & reduce))
    h2_4 = ((h2_3 & keep) | ((g2 & mask) & reduce))
    h3_4 = ((h3_3 & keep) | ((g3 & mask) & reduce))
    h4_4 = ((h4_3 & keep) | (g4 & reduce))
    f0 = al_wrap((acr_tls__u32((h0_4 | al_wrap((h1_4 << 26)))) + bytes_u32_at(key, 16)))
    f1 = al_wrap((al_wrap((acr_tls__u32(((h1_4 >> 6) | al_wrap((h2_4 << 20)))) + bytes_u32_at(key, 20))) + (f0 >> 32)))
    f2 = al_wrap((al_wrap((acr_tls__u32(((h2_4 >> 12) | al_wrap((h3_4 << 14)))) + bytes_u32_at(key, 24))) + (f1 >> 32)))
    f3 = al_wrap((al_wrap((acr_tls__u32(((h3_4 >> 18) | al_wrap((h4_4 << 8)))) + bytes_u32_at(key, 28))) + (f2 >> 32)))
    return (bytes_u32(f0) + bytes_u32(f1) + bytes_u32(f2) + bytes_u32(f3))

# Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
# then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
# terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
# local
def acr_tls__poly1305_loop(key: str, msg: str, i: int, n: int, segs: list[tuple[str, int]], padded: bool, r0: int, r1: int, r2: int, r3: int, r4: int, h0: int, h1: int, h2: int, h3: int, h4: int) -> str:
    remaining = al_wrap((n - i))
    if (remaining > 0):
        mask = 67108863
        full = (padded if al_truthy(padded) else al_bool((remaining >= 16)))
        block = (msg if (remaining >= 16) else ((al_sub(msg, i, n) + acr_tls__zero_bytes(16)) if al_truthy(padded) else (al_sub(msg, i, n) + bytes_u64(1) + bytes_u64(0))))
        off = (i if (remaining >= 16) else 0)
        hibit = (16777216 if al_truthy(full) else 0)
        h0_2 = al_wrap((h0 + (bytes_u32_at(block, off) & mask)))
        h1_2 = al_wrap((h1 + ((bytes_u32_at(block, al_wrap((off + 3))) >> 2) & mask)))
        h2_2 = al_wrap((h2 + ((bytes_u32_at(block, al_wrap((off + 6))) >> 4) & mask)))
        h3_2 = al_wrap((h3 + ((bytes_u32_at(block, al_wrap((off + 9))) >> 6) & mask)))
        h4_2 = al_wrap((h4 + al_wrap(((bytes_u32_at(block, al_wrap((off + 12))) >> 8) + hibit))))
        s1 = al_wrap((r1 * 5))
        s2 = al_wrap((r2 * 5))
        s3 = al_wrap((r3 * 5))
        s4 = al_wrap((r4 * 5))
        d0 = al_wrap((al_wrap((al_wrap((h0_2 * r0)) + al_wrap((h1_2 * s4)))) + al_wrap((al_wrap((h2_2 * s3)) + al_wrap((al_wrap((h3_2 * s2)) + al_wrap((h4_2 * s1))))))))
        d1 = al_wrap((al_wrap((al_wrap((h0_2 * r1)) + al_wrap((h1_2 * r0)))) + al_wrap((al_wrap((h2_2 * s4)) + al_wrap((al_wrap((h3_2 * s3)) + al_wrap((h4_2 * s2))))))))
        d2 = al_wrap((al_wrap((al_wrap((h0_2 * r2)) + al_wrap((h1_2 * r1)))) + al_wrap((al_wrap((h2_2 * r0)) + al_wrap((al_wrap((h3_2 * s4)) + al_wrap((h4_2 * s3))))))))
        d3 = al_wrap((al_wrap((al_wrap((h0_2 * r3)) + al_wrap((h1_2 * r2)))) + al_wrap((al_wrap((h2_2 * r1)) + al_wrap((al_wrap((h3_2 * r0)) + al_wrap((h4_2 * s4))))))))
        d4 = al_wrap((al_wrap((al_wrap((h0_2 * r4)) + al_wrap((h1_2 * r3)))) + al_wrap((al_wrap((h2_2 * r2)) + al_wrap((al_wrap((h3_2 * r1)) + al_wrap((h4_2 * r0))))))))
        d1_2 = al_wrap((d1 + (d0 >> 26)))
        d2_2 = al_wrap((d2 + (d1_2 >> 26)))
        d3_2 = al_wrap((d3 + (d2_2 >> 26)))
        d4_2 = al_wrap((d4 + (d3_2 >> 26)))
        a0 = al_wrap(((d0 & mask) + al_wrap(((d4_2 >> 26) * 5))))
        return acr_tls__poly1305_loop(key, msg, al_wrap((i + 16)), n, segs, padded, r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask))
    elif (segs is None):
        return acr_tls__poly1305_finish(key, h0, h1, h2, h3, h4)
    else:
        seg = head(segs)
        return acr_tls__poly1305_loop(key, head(seg), 0, tail(seg), tail(segs), padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4)

# Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs.
# local
def acr_tls__poly1305_run(key: str, msg: str, n: int, segs: list[tuple[str, int]], padded: bool) -> str:
    return acr_tls__poly1305_loop(key, msg, 0, n, segs, padded, (bytes_u32_at(key, 0) & 67108863), ((bytes_u32_at(key, 3) >> 2) & 67108611), ((bytes_u32_at(key, 6) >> 4) & 67092735), ((bytes_u32_at(key, 9) >> 6) & 66076671), ((bytes_u32_at(key, 12) >> 8) & 1048575), 0, 0, 0, 0, 0)

# Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
def acr_tls__poly1305_mac(key: str, msg: str) -> str:
    if (not al_num_eq(al_len(key), 32)):
        raise RuntimeError("Poly1305 requires a 32-byte key")
    else:
        return acr_tls__poly1305_run(key, msg, al_len(msg), None, None)

# RFC 8439 2.8 tag over pad16(aad) || pad16(ct[0..ct-len)) || len(aad) || len(ct), absorbing every part
# in place instead of first concatenating the whole construction.
# local
def acr_tls__aead_tag(poly_key: str, aad: str, ct: str, ct_len: int) -> str:
    return acr_tls__poly1305_run(poly_key, aad, al_len(aad), [cons(ct, ct_len), cons((bytes_u64(al_len(aad)) + bytes_u64(ct_len)), 16)], True)

# AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
def acr_tls__aead_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    poly_key = al_sub((acr_tls__chacha20_block(key, 0, nonce)), 0, 32)
    ct = acr_tls__chacha20_encrypt(key, 1, nonce, plaintext)
    return (ct + acr_tls__aead_tag(poly_key, aad, ct, al_len(ct)))

# AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. The tag is checked in constant
# time over the ciphertext prefix in place, before any plaintext is produced.
def acr_tls__aead_decrypt(key: str, nonce: str, aad: str, ciphertext_tag: str) -> str | None:
    total = al_len(ciphertext_tag)
    if ((total < 16) or
        (not al_truthy(acr_tls__chacha20_inputs_ok(key, 1, nonce, al_wrap((total - 16)))))):
        return None
    else:
        ct_len = al_wrap((total - 16))
        poly_key = al_sub((acr_tls__chacha20_block(key, 0, nonce)), 0, 32)
        expected = acr_tls__aead_tag(poly_key, aad, ciphertext_tag, ct_len)
        if al_truthy(acr_tls__bytes_ct_eq(al_sub(ciphertext_tag, ct_len, total), expected)):
            return acr_tls__chacha20_stream(key, 1, nonce, ciphertext_tag, 0, ct_len, None)
        else:
            return None

# Concatenate 16 byte values into one S-box row.
# local
def acr_tls__bytes16(a: int, b: int, c: int, d: int, e: int, f: int, g: int, h: int, i: int, j: int, k: int, l: int, m: int, n: int, o: int, p: int) -> str:
    return (bytes_byte(a) + bytes_byte(b) + bytes_byte(c) + bytes_byte(d) + bytes_byte(e) + bytes_byte(f) + bytes_byte(g) + bytes_byte(h) + bytes_byte(i) + bytes_byte(j) + bytes_byte(k) + bytes_byte(l) + bytes_byte(m) + bytes_byte(n) + bytes_byte(o) + bytes_byte(p))

# FIPS 197 forward S-box (SubBytes lookup table), indexed by the input byte.
# local
def acr_tls__aes_sbox() -> str:
    return bytes_concat(
        [
            acr_tls__bytes16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
            acr_tls__bytes16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
            acr_tls__bytes16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
            acr_tls__bytes16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
            acr_tls__bytes16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
            acr_tls__bytes16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
            acr_tls__bytes16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
            acr_tls__bytes16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
            acr_tls__bytes16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
            acr_tls__bytes16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
            acr_tls__bytes16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
            acr_tls__bytes16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
            acr_tls__bytes16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
            acr_tls__bytes16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
            acr_tls__bytes16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
            acr_tls__bytes16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22)
        ]
    )

# GF(2^8) doubling modulo the AES polynomial x^8+x^4+x^3+x+1, branch-free in the input byte.
# local
def acr_tls__aes_xtime(a: int) -> int:
    return ((al_wrap((a << 1)) & 255) ^ (27 & al_wrap((0 - (a >> 7)))))

# Eleven AES-128 round keys as 44 little-endian 32-bit words.
type AcrTls__AesKeys = list[int]

# S-box lookup of byte (w >> sh), placed back at bit sh. Bounds-checked byte indexing into the table.
# local
def acr_tls__aes_sub_shift(sbox: str, a: int, b: int, c: int, d: int) -> int:
    return ((al_at(sbox, (a & 255)) | al_wrap((al_at(sbox, ((b >> 8) & 255)) << 8))) | (al_wrap((al_at(sbox, ((c >> 16) & 255)) << 16)) | al_wrap((al_at(sbox, (d >> 24)) << 24))))

# MixColumns of one little-endian packed column u, then AddRoundKey rk.
# local
def acr_tls__aes_mix_column(u: int, rk: int) -> int:
    r1 = (((u >> 8) | al_wrap((u << 24))) & 4294967295)
    t0 = (u ^ r1)
    xt = (al_wrap(((t0 & 2139062143) << 1)) ^ al_wrap((((t0 >> 7) & 16843009) * 27)))
    r2 = (((t0 >> 16) | al_wrap((t0 << 16))) & 4294967295)
    return ((xt ^ r1) ^ (r2 ^ rk))

# FIPS 197 5.2 key expansion in little-endian words, carrying the previous four words: RotWord is a
# one-byte right rotation and Rcon lands in the low byte. Branches depend only on the public index.
# local
def acr_tls__aes128_expand(sbox: str, i: int, rcon: int, w0: int, w1: int, w2: int, w3: int, acc: list[int]) -> list[int]:
    if al_num_eq(i, 44):
        return reverse(acc)
    else:
        word0 = al_bool(al_num_eq((i & 3), 0))
        rot = ((w3 >> 8) | al_wrap(((w3 & 255) << 24)))
        w = (
            ((w0 ^ rcon) ^ acr_tls__aes_sub_shift(sbox, rot, rot, rot, rot))
            if al_truthy(word0)
            else (w0 ^ w3)
        )
        return acr_tls__aes128_expand(sbox, al_wrap((i + 1)), (acr_tls__aes_xtime(rcon) if al_truthy(word0) else rcon), w1, w2, w3, w, cons(w, acc))

# Load the 16-byte key as round key 0 and expand the remaining ten round keys into one packed vector.
# local
def acr_tls__aes128_key_schedule(sbox: str, key: str) -> AcrTls__AesKeys:
    k0 = bytes_u32_at(key, 0)
    k1 = bytes_u32_at(key, 4)
    k2 = bytes_u32_at(key, 8)
    k3 = bytes_u32_at(key, 12)
    ks = list(acr_tls__aes128_expand(sbox, 4, 1, k0, k1, k2, k3, [k3, k2, k1, k0]))
    return ks

# Emit 10-round unrolled AES-128 encryption and XOR with data[off..off+16) in flat let* locals.
# macro
def acr_tls__aes128_unrolled_xor(sbox, ks, w0, w1, w2, w3, data, off):
    add_round = (lambda r, acc: (
        lambda base:
            cons(
                [sym("s3"), sym("t3")],
                cons(
                    [sym("s2"), sym("t2")],
                    cons(
                        [sym("s1"), sym("t1")],
                        cons(
                            [sym("s0"), sym("t0")],
                            cons(
                                [
                                    sym("t3"),
                                    [
                                        sym("aes-mix-column"),
                                        [sym("aes-sub-shift"), sbox, sym("s3"), sym("s0"), sym("s1"), sym("s2")],
                                        [sym("i64-vec-ref"), ks, (base + 3)]
                                    ]
                                ],
                                cons(
                                    [
                                        sym("t2"),
                                        [
                                            sym("aes-mix-column"),
                                            [sym("aes-sub-shift"), sbox, sym("s2"), sym("s3"), sym("s0"), sym("s1")],
                                            [sym("i64-vec-ref"), ks, (base + 2)]
                                        ]
                                    ],
                                    cons(
                                        [
                                            sym("t1"),
                                            [
                                                sym("aes-mix-column"),
                                                [sym("aes-sub-shift"), sbox, sym("s1"), sym("s2"), sym("s3"), sym("s0")],
                                                [sym("i64-vec-ref"), ks, (base + 1)]
                                            ]
                                        ],
                                        cons(
                                            [
                                                sym("t0"),
                                                [
                                                    sym("aes-mix-column"),
                                                    [sym("aes-sub-shift"), sbox, sym("s0"), sym("s1"), sym("s2"), sym("s3")],
                                                    [sym("i64-vec-ref"), ks, base]
                                                ]
                                            ],
                                            acc
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
    )((r * 4)))
    rounds = (lambda self, r, acc: (acc if (r >= 10) else self(self, (r + 1), add_round(r, acc))))
    init = [
        [sym("s3"), [sym("fxxor"), w3, [sym("i64-vec-ref"), ks, 3]]],
        [sym("s2"), [sym("fxxor"), w2, [sym("i64-vec-ref"), ks, 2]]],
        [sym("s1"), [sym("fxxor"), w1, [sym("i64-vec-ref"), ks, 1]]],
        [sym("s0"), [sym("fxxor"), w0, [sym("i64-vec-ref"), ks, 0]]]
    ]
    final_word = (lambda a, b, c, d, ki, byte_off: (
        lambda pos:
            [
                sym("bytes-u32"),
                [
                    sym("fxxor"),
                    [sym("fxxor"), [sym("aes-sub-shift"), sbox, a, b, c, d], [sym("i64-vec-ref"), ks, ki]],
                    [sym("bytes-u32-at"), data, pos]
                ]
            ]
    )((off if al_num_eq(byte_off, 0) else [sym("fx+"), off, byte_off])))
    return [
        sym("let*"),
        reverse(rounds(rounds, 1, init)),
        [
            sym("cat"),
            final_word(sym("s0"), sym("s1"), sym("s2"), sym("s3"), 40, 0),
            final_word(sym("s1"), sym("s2"), sym("s3"), sym("s0"), 41, 4),
            final_word(sym("s2"), sym("s3"), sym("s0"), sym("s1"), 42, 8),
            final_word(sym("s3"), sym("s0"), sym("s1"), sym("s2"), 43, 12)
        ]
    ]

# Encrypt the little-endian input words w0..w3 under ks and XOR the result with data[off..off+16).
# All ten rounds are unrolled at compile time into flat locals so state stays in registers.
# local
def acr_tls__aes_xor_block(sbox: str, ks: AcrTls__AesKeys, w0: int, w1: int, w2: int, w3: int, data: str, off: int) -> str:
    return acr_tls__aes128_unrolled_xor(sbox, ks, w0, w1, w2, w3, data, off)

# Encrypt one 16-byte block.
# local
def acr_tls__aes128_block(sbox: str, ks: AcrTls__AesKeys, input: str) -> str:
    return acr_tls__aes_xor_block(sbox, ks, bytes_u32_at(input, 0), bytes_u32_at(input, 4), bytes_u32_at(input, 8), bytes_u32_at(input, 12), acr_tls__zero_bytes(16), 0)

# Reverse the byte order of a 32-bit word, converting between little-endian loads and GHASH lanes.
# local
def acr_tls__bswap32(v: int) -> int:
    return ((al_wrap(((v & 255) << 24)) | al_wrap(((v & 65280) << 8))) | (((v >> 8) & 65280) | (v >> 24)))

# XOR two 16-byte blocks in four 32-bit lanes.
# local
def acr_tls__block16_xor(a: str, b: str) -> str:
    return (bytes_u32((bytes_u32_at(a, 0) ^ bytes_u32_at(b, 0))) + bytes_u32((bytes_u32_at(a, 4) ^ bytes_u32_at(b, 4))) + bytes_u32((bytes_u32_at(a, 8) ^ bytes_u32_at(b, 8))) + bytes_u32((bytes_u32_at(a, 12) ^ bytes_u32_at(b, 12))))

# Carry-less 32x16-bit product (48 bits) of x (split into 3 bit classes mod 3) and y. Branch-free.
# local
def acr_tls__clmul_32x16(xa: int, xb: int, xc: int, y: int) -> int:
    ya = (y & 37449)
    yb = (y & 9362)
    yc = (y & 18724)
    return (((((al_wrap((xa * ya)) ^ al_wrap((xb * yc))) ^ al_wrap((xc * yb))) & 40210710958665) | (((al_wrap((xa * yb)) ^ al_wrap((xb * ya))) ^ al_wrap((xc * yc))) & 80421421917330)) | (((al_wrap((xa * yc)) ^ al_wrap((xb * yb))) ^ al_wrap((xc * ya))) & 160842843834660))

# Right shift of a 128-bit value by s, for the word whose next higher word is hi.
# local
def acr_tls__shr128_word(hi: int, lo: int, s: int) -> int:
    return (((lo >> (s & 63)) | al_wrap((hi << (al_wrap((32 - s)) & 63)))) & 4294967295)

# Emit branch-free Karatsuba GF(2^128) multiplication of (y xor block) * h into z0..z3, then evaluate body.
# macro
def acr_tls__ghash_karatsuba_step(data, off, y0, y1, y2, y3, h0, h1, h2, h3, body):
    psym = (lambda pfx, name: string_to_symbol((pfx + name)))
    clmul32 = (lambda pfx, x_expr, y_expr, out0, out1, acc: (
        lambda vx, vy, xa, xb, xc, rl, rh:
            cons(
                [out1, [sym("fxxor"), [sym("fxshr"), rh, 16], [sym("fxshr"), rl, 32]]],
                cons(
                    [out0, [sym("fxand"), [sym("fxxor"), rl, [sym("fxshl"), rh, 16]], 4294967295]],
                    cons(
                        [rh, [sym("clmul-32x16"), xa, xb, xc, [sym("fxshr"), vy, 16]]],
                        cons(
                            [rl, [sym("clmul-32x16"), xa, xb, xc, [sym("fxand"), vy, 65535]]],
                            cons(
                                [xc, [sym("fxand"), vx, 613566756]],
                                cons(
                                    [xb, [sym("fxand"), vx, 2454267026]],
                                    cons([xa, [sym("fxand"), vx, 1227133513]], cons([vy, y_expr], cons([vx, x_expr], acc)))
                                )
                            )
                        )
                    )
                )
            )
    )(psym(pfx, "_x"), psym(pfx, "_y"), psym(pfx, "_xa"), psym(pfx, "_xb"), psym(pfx, "_xc"), psym(pfx, "_rl"), psym(pfx, "_rh")))
    clmul64 = (lambda pfx, u1_e, u0_e, v1_e, v0_e, acc: (
        lambda u1:
            (
                lambda u0:
                    (
                        lambda v1:
                            (
                                lambda v0:
                                    (
                                        lambda l0:
                                            (
                                                lambda l1:
                                                    (
                                                        lambda hh0:
                                                            (
                                                                lambda hh1:
                                                                    (
                                                                        lambda m0:
                                                                            (
                                                                                lambda m1:
                                                                                    (
                                                                                        lambda acc0:
                                                                                            (
                                                                                                lambda acc1:
                                                                                                    (
                                                                                                        lambda acc2:
                                                                                                            (
                                                                                                                lambda acc3:
                                                                                                                    cons(
                                                                                                                        [psym(pfx, "0"), l0],
                                                                                                                        cons(
                                                                                                                            [psym(pfx, "1"), [sym("fxxor"), l1, [sym("fxxor"), m0, [sym("fxxor"), l0, hh0]]]],
                                                                                                                            cons(
                                                                                                                                [psym(pfx, "2"), [sym("fxxor"), hh0, [sym("fxxor"), m1, [sym("fxxor"), l1, hh1]]]],
                                                                                                                                cons([psym(pfx, "3"), hh1], acc3)
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                            )(clmul32((pfx + "_m"), [sym("fxxor"), u0, u1], [sym("fxxor"), v0, v1], m0, m1, acc2))
                                                                                                    )(clmul32((pfx + "_h"), u1, v1, hh0, hh1, acc1))
                                                                                            )(clmul32((pfx + "_l"), u0, v0, l0, l1, acc0))
                                                                                    )(cons([v0, v0_e], cons([v1, v1_e], cons([u0, u0_e], cons([u1, u1_e], acc)))))
                                                                            )(psym(pfx, "_m1"))
                                                                    )(psym(pfx, "_m0"))
                                                            )(psym(pfx, "_h1"))
                                                    )(psym(pfx, "_h0"))
                                            )(psym(pfx, "_l1"))
                                    )(psym(pfx, "_l0"))
                            )(psym(pfx, "_v0"))
                    )(psym(pfx, "_v1"))
            )(psym(pfx, "_u0"))
    )(psym(pfx, "_u1")))
    init = [
        [
            sym("a3"),
            [sym("fxxor"), y3, [sym("bswap32"), [sym("bytes-u32-at"), data, [sym("fx+"), off, 12]]]]
        ],
        [sym("a2"), [sym("fxxor"), y2, [sym("bswap32"), [sym("bytes-u32-at"), data, [sym("fx+"), off, 8]]]]],
        [sym("a1"), [sym("fxxor"), y1, [sym("bswap32"), [sym("bytes-u32-at"), data, [sym("fx+"), off, 4]]]]],
        [sym("a0"), [sym("fxxor"), y0, [sym("bswap32"), [sym("bytes-u32-at"), data, off]]]]
    ]
    after_muls = clmul64("pm", [sym("fxxor"), sym("a0"), sym("a2")], [sym("fxxor"), sym("a1"), sym("a3")], [sym("fxxor"), h0, h2], [sym("fxxor"), h1, h3], clmul64("ph", sym("a0"), sym("a1"), h0, h1, clmul64("pl", sym("a2"), sym("a3"), h2, h3, init)))
    shr_mix = (lambda hi, lo: [
        sym("fxxor"),
        [sym("fxxor"), lo, [sym("shr128-word"), hi, lo, 1]],
        [sym("fxxor"), [sym("shr128-word"), hi, lo, 2], [sym("shr128-word"), hi, lo, 7]]
    ])
    reduce_bnds = [
        [
            sym("p2"),
            [sym("fxxor"), sym("pl2"), [sym("fxxor"), sym("pm0"), [sym("fxxor"), sym("pl0"), sym("ph0")]]]
        ],
        [
            sym("p3"),
            [sym("fxxor"), sym("pl3"), [sym("fxxor"), sym("pm1"), [sym("fxxor"), sym("pl1"), sym("ph1")]]]
        ],
        [
            sym("p4"),
            [sym("fxxor"), sym("ph0"), [sym("fxxor"), sym("pm2"), [sym("fxxor"), sym("pl2"), sym("ph2")]]]
        ],
        [
            sym("p5"),
            [sym("fxxor"), sym("ph1"), [sym("fxxor"), sym("pm3"), [sym("fxxor"), sym("pl3"), sym("ph3")]]]
        ],
        [sym("d0"), [sym("fxand"), [sym("fxshl"), sym("pl0"), 1], 4294967295]],
        [
            sym("d1"),
            [
                sym("fxand"),
                [sym("fxor"), [sym("fxshl"), sym("pl1"), 1], [sym("fxshr"), sym("pl0"), 31]],
                4294967295
            ]
        ],
        [
            sym("d2"),
            [
                sym("fxand"),
                [sym("fxor"), [sym("fxshl"), sym("p2"), 1], [sym("fxshr"), sym("pl1"), 31]],
                4294967295
            ]
        ],
        [
            sym("d3"),
            [
                sym("fxand"),
                [sym("fxor"), [sym("fxshl"), sym("p3"), 1], [sym("fxshr"), sym("p2"), 31]],
                4294967295
            ]
        ],
        [
            sym("e3"),
            [
                sym("fxand"),
                [
                    sym("fxxor"),
                    [sym("fxxor"), [sym("fxshl"), sym("d0"), 31], [sym("fxshl"), sym("d0"), 30]],
                    [sym("fxshl"), sym("d0"), 25]
                ],
                4294967295
            ]
        ],
        [
            sym("f0"),
            [
                sym("fxxor"),
                [sym("fxxor"), sym("e3"), [sym("fxshr"), sym("e3"), 1]],
                [sym("fxxor"), [sym("fxshr"), sym("e3"), 2], [sym("fxshr"), sym("e3"), 7]]
            ]
        ],
        [
            sym("z0"),
            [
                sym("fxxor"),
                [
                    sym("fxxor"),
                    [
                        sym("fxand"),
                        [sym("fxor"), [sym("fxshl"), sym("ph3"), 1], [sym("fxshr"), sym("ph2"), 31]],
                        4294967295
                    ],
                    sym("f0")
                ],
                [
                    sym("fxxor"),
                    [sym("fxxor"), sym("d3"), [sym("fxshr"), sym("d3"), 1]],
                    [sym("fxxor"), [sym("fxshr"), sym("d3"), 2], [sym("fxshr"), sym("d3"), 7]]
                ]
            ]
        ],
        [
            sym("z1"),
            [
                sym("fxxor"),
                [
                    sym("fxand"),
                    [sym("fxor"), [sym("fxshl"), sym("ph2"), 1], [sym("fxshr"), sym("p5"), 31]],
                    4294967295
                ],
                shr_mix(sym("d3"), sym("d2"))
            ]
        ],
        [
            sym("z2"),
            [
                sym("fxxor"),
                [
                    sym("fxand"),
                    [sym("fxor"), [sym("fxshl"), sym("p5"), 1], [sym("fxshr"), sym("p4"), 31]],
                    4294967295
                ],
                shr_mix(sym("d2"), sym("d1"))
            ]
        ],
        [
            sym("z3"),
            [
                sym("fxxor"),
                [
                    sym("fxand"),
                    [sym("fxor"), [sym("fxshl"), sym("p4"), 1], [sym("fxshr"), sym("p3"), 31]],
                    4294967295
                ],
                shr_mix(sym("d1"), sym("d0"))
            ]
        ]
    ]
    return [sym("let*"), append(reverse(after_muls), reduce_bnds), body]

# Absorb data[off..end), then each (bytes . end) segment, into the GHASH state y0..y3 with hash subkey
# h0..h3, using branch-free table-free Karatsuba carry-less multiplication unrolled at compile time.
# local
def acr_tls__ghash_loop(data: str, off: int, end: int, segs: list[tuple[str, int]], h0: int, h1: int, h2: int, h3: int, y0: int, y1: int, y2: int, y3: int) -> str:
    rem = al_wrap((end - off))
    if (rem >= 16):
        return acr_tls__ghash_karatsuba_step(data, off, y0, y1, y2, y3, h0, h1, h2, h3, acr_tls__ghash_loop(data, al_wrap((off + 16)), end, segs, h0, h1, h2, h3, z0, z1, z2, z3))
    elif (rem > 0):
        return acr_tls__ghash_loop((al_sub(data, off, end) + acr_tls__zero_bytes(al_wrap((16 - rem)))), 0, 16, segs, h0, h1, h2, h3, y0, y1, y2, y3)
    elif (segs is None):
        return (bytes_u32(acr_tls__bswap32(y0)) + bytes_u32(acr_tls__bswap32(y1)) + bytes_u32(acr_tls__bswap32(y2)) + bytes_u32(acr_tls__bswap32(y3)))
    else:
        seg = head(segs)
        return acr_tls__ghash_loop(head(seg), 0, tail(seg), tail(segs), h0, h1, h2, h3, y0, y1, y2, y3)

# Encode a byte length as the 64-bit big-endian bit count used by the GHASH length block.
# local
def acr_tls__ghash_bit_length(n: int) -> str:
    return (acr_tls__bytes_u32_be((n >> 29)) + acr_tls__bytes_u32_be((al_wrap((n << 3)) & 4294967295)))

# GHASH_H(A, C) over the AAD, the ciphertext prefix ct[0..ct-len) and their bit lengths.
# local
def acr_tls__ghash(h: str, aad: str, ct: str, ct_len: int) -> str:
    return acr_tls__ghash_loop(aad, 0, al_len(aad), [
        cons(ct, ct_len),
        cons((acr_tls__ghash_bit_length(al_len(aad)) + acr_tls__ghash_bit_length(ct_len)), 16)
    ], acr_tls__bswap32(bytes_u32_at(h, 0)), acr_tls__bswap32(bytes_u32_at(h, 4)), acr_tls__bswap32(bytes_u32_at(h, 8)), acr_tls__bswap32(bytes_u32_at(h, 12)), 0, 0, 0, 0)

# CTR keystream XOR over data[off..end) from counter block nonce||ctr (n0..n2 are the nonce words),
# incrementing only the low 32 bits (inc32). Only a final partial block slices its input.
# local
def acr_tls__aes_gcm_ctr(sbox: str, ks: AcrTls__AesKeys, n0: int, n1: int, n2: int, data: str, off: int, end: int, ctr: int, acc: list[str]) -> str:
    rem = al_wrap((end - off))
    if (rem <= 0):
        return bytes_concat(reverse(acc))
    elif (rem >= 16):
        return acr_tls__aes_gcm_ctr(sbox, ks, n0, n1, n2, data, al_wrap((off + 16)), end, (al_wrap((ctr + 1)) & 4294967295), cons(acr_tls__aes_xor_block(sbox, ks, n0, n1, n2, acr_tls__bswap32(ctr), data, off), acc))
    else:
        return bytes_concat(
            reverse(
                cons(
                    acr_tls__bytes_xor(al_sub(data, off, end), al_sub((acr_tls__aes_xor_block(sbox, ks, n0, n1, n2, acr_tls__bswap32(ctr), acr_tls__zero_bytes(16), 0)), 0, rem)),
                    acc
                )
            )
        )

# Tag for ciphertext ct[0..ct-len): GHASH xor E(K, J0) with J0 = nonce||1 for 96-bit nonces.
# local
def acr_tls__aes_gcm_tag(sbox: str, ks: AcrTls__AesKeys, nonce: str, aad: str, ct: str, ct_len: int) -> str:
    return acr_tls__block16_xor(acr_tls__ghash(acr_tls__aes128_block(sbox, ks, acr_tls__zero_bytes(16)), aad, ct, ct_len), acr_tls__aes128_block(sbox, ks, (al_sub(nonce, 0, 12) + acr_tls__bytes_u32_be(1))))

# Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
# local
def acr_tls__aes_gcm_inputs_ok(key: str, nonce: str, n: int) -> bool:
    return (
        al_bool(al_num_eq(al_len(key), 16)) and
        (al_bool(al_num_eq(al_len(nonce), 12)) and (al_bool((n >= 0)) and al_bool((n <= 68719476704))))
    )

# AES-128-GCM encrypt: returns ciphertext || 16-byte tag; errors on a bad key or nonce length.
def acr_tls__aes128_gcm_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    if (not al_truthy(acr_tls__aes_gcm_inputs_ok(key, nonce, al_len(plaintext)))):
        raise RuntimeError("AES-128-GCM requires a 16-byte key and a 12-byte nonce")
    else:
        sbox = acr_tls__aes_sbox()
        ks = acr_tls__aes128_key_schedule(sbox, key)
        ct = acr_tls__aes_gcm_ctr(sbox, ks, bytes_u32_at(nonce, 0), bytes_u32_at(nonce, 4), bytes_u32_at(nonce, 8), plaintext, 0, al_len(plaintext), 2, None)
        return (ct + acr_tls__aes_gcm_tag(sbox, ks, nonce, aad, ct, al_len(ct)))

# AES-128-GCM decrypt: returns plaintext, or nil on malformed input or a tag mismatch (checked in
# constant time over the ciphertext prefix in place, before any plaintext is produced).
def acr_tls__aes128_gcm_decrypt(key: str, nonce: str, aad: str, ciphertext_tag: str) -> str | None:
    total = al_len(ciphertext_tag)
    if ((total < 16) or (not al_truthy(acr_tls__aes_gcm_inputs_ok(key, nonce, al_wrap((total - 16)))))):
        return None
    else:
        ct_len = al_wrap((total - 16))
        sbox = acr_tls__aes_sbox()
        ks = acr_tls__aes128_key_schedule(sbox, key)
        if al_truthy(acr_tls__bytes_ct_eq(al_sub(ciphertext_tag, ct_len, total), acr_tls__aes_gcm_tag(sbox, ks, nonce, aad, ciphertext_tag, ct_len))):
            return acr_tls__aes_gcm_ctr(sbox, ks, bytes_u32_at(nonce, 0), bytes_u32_at(nonce, 4), bytes_u32_at(nonce, 8), ciphertext_tag, 0, ct_len, 2, None)
        else:
            return None

# Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305.
# local
def acr_tls__tls_aead_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    if al_num_eq(al_len(key), 16):
        return acr_tls__aes128_gcm_encrypt(key, nonce, aad, plaintext)
    else:
        return acr_tls__aead_encrypt(key, nonce, aad, plaintext)

# Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
# local
def acr_tls__tls_aead_decrypt(key: str, nonce: str, aad: str, ct: str) -> str | None:
    if al_num_eq(al_len(key), 16):
        return acr_tls__aes128_gcm_decrypt(key, nonce, aad, ct)
    else:
        return acr_tls__aead_decrypt(key, nonce, aad, ct)

# AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32.
# local
def acr_tls__tls_cipher_key_len(cipher: int) -> int:
    if al_num_eq(cipher, 4865):
        return 16
    else:
        return 32

# HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
def acr_tls__hkdf_extract(salt: str, ikm: str) -> str:
    return hmac_sha256(salt, ikm)

# Derive HKDF blocks with a one-byte counter that terminates before it can wrap.
# local
def acr_tls__hkdf_expand_loop(prk: str, info: str, n: int, i: int, prev: str, acc: str) -> str:
    if (al_len(acc) >= n):
        return al_sub(acc, 0, n)
    else:
        block = hmac_sha256(prk, (prev + info + bytes_byte(i)))
        return acr_tls__hkdf_expand_loop(prk, info, n, al_wrap((i + 1)), block, (acc + block))

# Expand up to 255 SHA-256 blocks as required by RFC 5869.
def acr_tls__hkdf_expand(prk: str, info: str, length: int) -> str:
    if ((length < 0) or (length > 8160)):
        raise RuntimeError("Invalid HKDF output length")
    else:
        return acr_tls__hkdf_expand_loop(prk, info, length, 1, "", "")

# Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
def acr_tls__hkdf_expand_label(secret: str, label: str, context: str, length: int) -> str:
    tls_label = ("tls13 " + label)
    if (al_equal(label, "") or
        (al_len(tls_label) > 255) or
        (al_len(context) > 255) or
        (length < 0) or
        (length > 8160)):
        raise RuntimeError("Invalid TLS HKDF label or length")
    else:
        return acr_tls__hkdf_expand(secret, (acr_tls__bytes_u16_be(length) + bytes_byte(al_len(tls_label)) + tls_label + bytes_byte(al_len(context)) + context), length)

# Derive-Secret for TLS 1.3 key schedule.
def acr_tls__derive_secret(secret: str, label: str, messages: str) -> str:
    return acr_tls__hkdf_expand_label(secret, label, sha256(messages), 32)

# 32 zero bytes for HKDF inputs.
# local
def acr_tls__zero_key() -> str:
    return acr_tls__zero_bytes(32)

# Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20).
# local
def acr_tls__tls13_derive_hs_secrets(shared_secret: str, hello_hash: str, key_len: int) -> dict[str, str]:
    early_secret = acr_tls__hkdf_extract(acr_tls__zero_key(), acr_tls__zero_key())
    derived = acr_tls__derive_secret(early_secret, "derived", "")
    hs_secret = acr_tls__hkdf_extract(derived, shared_secret)
    c_hs = acr_tls__hkdf_expand_label(hs_secret, "c hs traffic", hello_hash, 32)
    s_hs = acr_tls__hkdf_expand_label(hs_secret, "s hs traffic", hello_hash, 32)
    c_key = acr_tls__hkdf_expand_label(c_hs, "key", "", key_len)
    c_iv = acr_tls__hkdf_expand_label(c_hs, "iv", "", 12)
    s_key = acr_tls__hkdf_expand_label(s_hs, "key", "", key_len)
    s_iv = acr_tls__hkdf_expand_label(s_hs, "iv", "", 12)
    return {
        sym("hs-secret"): hs_secret,
        sym("c-hs"): c_hs,
        sym("s-hs"): s_hs,
        sym("c-key"): c_key,
        sym("c-iv"): c_iv,
        sym("s-key"): s_key,
        sym("s-iv"): s_iv
    }

# Derive TLS 1.3 application secrets from the hash through server Finished, with suite key-len.
# local
def acr_tls__tls13_derive_app_secrets(hs_secret: str, full_hash: str, key_len: int) -> dict[str, str]:
    derived = acr_tls__derive_secret(hs_secret, "derived", "")
    master = acr_tls__hkdf_extract(derived, acr_tls__zero_key())
    c_ap = acr_tls__hkdf_expand_label(master, "c ap traffic", full_hash, 32)
    s_ap = acr_tls__hkdf_expand_label(master, "s ap traffic", full_hash, 32)
    c_key = acr_tls__hkdf_expand_label(c_ap, "key", "", key_len)
    c_iv = acr_tls__hkdf_expand_label(c_ap, "iv", "", 12)
    s_key = acr_tls__hkdf_expand_label(s_ap, "key", "", key_len)
    s_iv = acr_tls__hkdf_expand_label(s_ap, "iv", "", 12)
    return {
        sym("c-key"): c_key,
        sym("c-iv"): c_iv,
        sym("s-key"): s_key,
        sym("s-iv"): s_iv,
        sym("c-ap"): c_ap,
        sym("s-ap"): s_ap
    }

# Compute finished verify data.
# local
def acr_tls__tls13_finished_verify(base_key: str, th: str) -> str:
    fk = acr_tls__hkdf_expand_label(base_key, "finished", "", 32)
    return hmac_sha256(fk, th)

# Add two SHA-512 words, propagating the low-lane carry before truncating.
# local
def acr_tls__word64_add(a: AcrTls__Word64, b: AcrTls__Word64) -> AcrTls__Word64:
    lo = al_wrap((acr_tls__word64_lo(a) + acr_tls__word64_lo(b)))
    return acr_tls__make_word64(
        acr_tls__u32(al_wrap((al_wrap((acr_tls__word64_hi(a) + acr_tls__word64_hi(b))) + (lo >> 32)))),
        acr_tls__u32(lo)
    )

# Rotate right across the two lanes; SHA-512 never requests a multiple of 32.
# local
def acr_tls__word64_rotr(v: AcrTls__Word64, n: int) -> AcrTls__Word64:
    lo = acr_tls__word64_lo(v)
    hi = acr_tls__word64_hi(v)
    a = (hi if (n < 32) else lo)
    b = (lo if (n < 32) else hi)
    k = (n & 31)
    return acr_tls__make_word64(
        acr_tls__u32(((a >> (k & 63)) | al_wrap((b << (al_wrap((32 - k)) & 63))))),
        acr_tls__u32(((b >> (k & 63)) | al_wrap((a << (al_wrap((32 - k)) & 63)))))
    )

# Shift by the public schedule count, which is always strictly between zero and 32.
# local
def acr_tls__word64_shr(v: AcrTls__Word64, n: int) -> AcrTls__Word64:
    return acr_tls__make_word64(
        (acr_tls__word64_hi(v) >> (n & 63)),
        acr_tls__u32(((acr_tls__word64_lo(v) >> (n & 63)) | al_wrap((acr_tls__word64_hi(v) << (al_wrap((32 - n)) & 63)))))
    )

# XOR the three outputs of a SHA-512 sigma function without extra intermediate words.
# local
def acr_tls__word64_xor3(a: AcrTls__Word64, b: AcrTls__Word64, c: AcrTls__Word64) -> AcrTls__Word64:
    return acr_tls__make_word64(
        ((acr_tls__word64_hi(a) ^ acr_tls__word64_hi(b)) ^ acr_tls__word64_hi(c)),
        ((acr_tls__word64_lo(a) ^ acr_tls__word64_lo(b)) ^ acr_tls__word64_lo(c))
    )

# Select y or z bitwise with x as the per-lane mask.
# local
def acr_tls__choose32(x: int, y: int, z: int) -> int:
    return (z ^ (x & (y ^ z)))

# Apply SHA-512's choose operation independently to the two lanes.
# local
def acr_tls__sha512_ch(x: AcrTls__Word64, y: AcrTls__Word64, z: AcrTls__Word64) -> AcrTls__Word64:
    return acr_tls__make_word64(
        acr_tls__choose32(acr_tls__word64_hi(x), acr_tls__word64_hi(y), acr_tls__word64_hi(z)),
        acr_tls__choose32(acr_tls__word64_lo(x), acr_tls__word64_lo(y), acr_tls__word64_lo(z))
    )

# Take the majority of three bits in parallel across a lane.
# local
def acr_tls__majority32(x: int, y: int, z: int) -> int:
    return ((x & y) | ((x | y) & z))

# Apply SHA-512's majority operation independently to the two lanes.
# local
def acr_tls__sha512_maj(x: AcrTls__Word64, y: AcrTls__Word64, z: AcrTls__Word64) -> AcrTls__Word64:
    return acr_tls__make_word64(
        acr_tls__majority32(acr_tls__word64_hi(x), acr_tls__word64_hi(y), acr_tls__word64_hi(z)),
        acr_tls__majority32(acr_tls__word64_lo(x), acr_tls__word64_lo(y), acr_tls__word64_lo(z))
    )

# SHA-512 lowercase sigma0 combines shifts used by the message schedule.
# local
def acr_tls__sha512_s0(x: AcrTls__Word64) -> AcrTls__Word64:
    return acr_tls__word64_xor3(acr_tls__word64_rotr(x, 1), acr_tls__word64_rotr(x, 8), acr_tls__word64_shr(x, 7))

# SHA-512 lowercase sigma1 combines shifts used by the message schedule.
# local
def acr_tls__sha512_s1(x: AcrTls__Word64) -> AcrTls__Word64:
    return acr_tls__word64_xor3(acr_tls__word64_rotr(x, 19), acr_tls__word64_rotr(x, 61), acr_tls__word64_shr(x, 6))

# SHA-512 uppercase Sigma0 mixes the a lane of the compressor.
# local
def acr_tls__sha512_cap_s0(x: AcrTls__Word64) -> AcrTls__Word64:
    return acr_tls__word64_xor3(acr_tls__word64_rotr(x, 28), acr_tls__word64_rotr(x, 34), acr_tls__word64_rotr(x, 39))

# SHA-512 uppercase Sigma1 mixes the e lane of the compressor.
# local
def acr_tls__sha512_cap_s1(x: AcrTls__Word64) -> AcrTls__Word64:
    return acr_tls__word64_xor3(acr_tls__word64_rotr(x, 14), acr_tls__word64_rotr(x, 18), acr_tls__word64_rotr(x, 41))

# Read a 32-bit word in SHA-512's big-endian wire order.
# local
def acr_tls__u32_be_at(s: str, i: int) -> int:
    return (al_wrap((acr_tls__u16_be_at(s, i) << 16)) | acr_tls__u16_be_at(s, al_wrap((i + 2))))

# Read a full packed word without needing an unsigned integer type.
# local
def acr_tls__get_u64_be(s: str, i: int) -> AcrTls__Word64:
    return acr_tls__make_word64(acr_tls__u32_be_at(s, i), acr_tls__u32_be_at(s, al_wrap((i + 4))))

# SHA-512 round constants.
# local
def acr_tls__sha512_k() -> Annotated[list[AcrTls__Word64], 80]:
    return [
        acr_tls__make_word64(1116352408, 3609767458),
        acr_tls__make_word64(1899447441, 602891725),
        acr_tls__make_word64(3049323471, 3964484399),
        acr_tls__make_word64(3921009573, 2173295548),
        acr_tls__make_word64(961987163, 4081628472),
        acr_tls__make_word64(1508970993, 3053834265),
        acr_tls__make_word64(2453635748, 2937671579),
        acr_tls__make_word64(2870763221, 3664609560),
        acr_tls__make_word64(3624381080, 2734883394),
        acr_tls__make_word64(310598401, 1164996542),
        acr_tls__make_word64(607225278, 1323610764),
        acr_tls__make_word64(1426881987, 3590304994),
        acr_tls__make_word64(1925078388, 4068182383),
        acr_tls__make_word64(2162078206, 991336113),
        acr_tls__make_word64(2614888103, 633803317),
        acr_tls__make_word64(3248222580, 3479774868),
        acr_tls__make_word64(3835390401, 2666613458),
        acr_tls__make_word64(4022224774, 944711139),
        acr_tls__make_word64(264347078, 2341262773),
        acr_tls__make_word64(604807628, 2007800933),
        acr_tls__make_word64(770255983, 1495990901),
        acr_tls__make_word64(1249150122, 1856431235),
        acr_tls__make_word64(1555081692, 3175218132),
        acr_tls__make_word64(1996064986, 2198950837),
        acr_tls__make_word64(2554220882, 3999719339),
        acr_tls__make_word64(2821834349, 766784016),
        acr_tls__make_word64(2952996808, 2566594879),
        acr_tls__make_word64(3210313671, 3203337956),
        acr_tls__make_word64(3336571891, 1034457026),
        acr_tls__make_word64(3584528711, 2466948901),
        acr_tls__make_word64(113926993, 3758326383),
        acr_tls__make_word64(338241895, 168717936),
        acr_tls__make_word64(666307205, 1188179964),
        acr_tls__make_word64(773529912, 1546045734),
        acr_tls__make_word64(1294757372, 1522805485),
        acr_tls__make_word64(1396182291, 2643833823),
        acr_tls__make_word64(1695183700, 2343527390),
        acr_tls__make_word64(1986661051, 1014477480),
        acr_tls__make_word64(2177026350, 1206759142),
        acr_tls__make_word64(2456956037, 344077627),
        acr_tls__make_word64(2730485921, 1290863460),
        acr_tls__make_word64(2820302411, 3158454273),
        acr_tls__make_word64(3259730800, 3505952657),
        acr_tls__make_word64(3345764771, 106217008),
        acr_tls__make_word64(3516065817, 3606008344),
        acr_tls__make_word64(3600352804, 1432725776),
        acr_tls__make_word64(4094571909, 1467031594),
        acr_tls__make_word64(275423344, 851169720),
        acr_tls__make_word64(430227734, 3100823752),
        acr_tls__make_word64(506948616, 1363258195),
        acr_tls__make_word64(659060556, 3750685593),
        acr_tls__make_word64(883997877, 3785050280),
        acr_tls__make_word64(958139571, 3318307427),
        acr_tls__make_word64(1322822218, 3812723403),
        acr_tls__make_word64(1537002063, 2003034995),
        acr_tls__make_word64(1747873779, 3602036899),
        acr_tls__make_word64(1955562222, 1575990012),
        acr_tls__make_word64(2024104815, 1125592928),
        acr_tls__make_word64(2227730452, 2716904306),
        acr_tls__make_word64(2361852424, 442776044),
        acr_tls__make_word64(2428436474, 593698344),
        acr_tls__make_word64(2756734187, 3733110249),
        acr_tls__make_word64(3204031479, 2999351573),
        acr_tls__make_word64(3329325298, 3815920427),
        acr_tls__make_word64(3391569614, 3928383900),
        acr_tls__make_word64(3515267271, 566280711),
        acr_tls__make_word64(3940187606, 3454069534),
        acr_tls__make_word64(4118630271, 4000239992),
        acr_tls__make_word64(116418474, 1914138554),
        acr_tls__make_word64(174292421, 2731055270),
        acr_tls__make_word64(289380356, 3203993006),
        acr_tls__make_word64(460393269, 320620315),
        acr_tls__make_word64(685471733, 587496836),
        acr_tls__make_word64(852142971, 1086792851),
        acr_tls__make_word64(1017036298, 365543100),
        acr_tls__make_word64(1126000580, 2618297676),
        acr_tls__make_word64(1288033470, 3409855158),
        acr_tls__make_word64(1501505948, 4234509866),
        acr_tls__make_word64(1607167915, 987167468),
        acr_tls__make_word64(1816402316, 1246189591)
    ]

# SHA-512 initial hash values.
# local
def acr_tls__sha512_h0() -> Annotated[list[AcrTls__Word64], 8]:
    return [
        acr_tls__make_word64(1779033703, 4089235720),
        acr_tls__make_word64(3144134277, 2227873595),
        acr_tls__make_word64(1013904242, 4271175723),
        acr_tls__make_word64(2773480762, 1595750129),
        acr_tls__make_word64(1359893119, 2917565137),
        acr_tls__make_word64(2600822924, 725511199),
        acr_tls__make_word64(528734635, 4215389547),
        acr_tls__make_word64(1541459225, 327033209)
    ]

# Pad message for SHA-512.
# local
def acr_tls__sha512_pad(msg: str) -> str:
    ml = al_len(msg)
    ml_bits = (ml * 8)
    padded = (msg + bytes_byte(128))
    pl = al_len(padded)
    rem = (pl % 128)
    zeros_needed = (al_wrap((240 - al_int(rem))) if (al_int(rem) > 112) else al_wrap((112 - al_int(rem))))
    padded_2 = (padded + acr_tls__zero_bytes(zeros_needed))
    padded_3 = (padded_2 + bytes_u64(0) + acr_tls__bytes_u32_be(al_div(ml_bits, 4294967296)) + acr_tls__bytes_u32_be((ml_bits % 4294967296)))
    return padded_3

# Fill the 80-word message schedule, with the first 16 words loaded from the block.
# local
def acr_tls__sha512_schedule(msg: str, off: int, i: int, w: Annotated[list[AcrTls__Word64], 80]) -> Annotated[list[AcrTls__Word64], 80]:
    if al_num_eq(i, 80):
        return w
    else:
        x = (
            acr_tls__get_u64_be(msg, al_wrap((off + al_wrap((i * 8)))))
            if (i < 16)
            else acr_tls__word64_add(acr_tls__word64_add(acr_tls__sha512_s1(al_at(w, al_wrap((i - 2)))), al_at(w, al_wrap((i - 7)))), acr_tls__word64_add(acr_tls__sha512_s0(al_at(w, al_wrap((i - 15)))), al_at(w, al_wrap((i - 16)))))
        )
        return acr_tls__sha512_schedule(msg, off, al_wrap((i + 1)), map_put(w, i, x))

# Compress 80 rounds, then add the chaining state modulo 2^64.
# local
def acr_tls__sha512_rounds(k: Annotated[list[AcrTls__Word64], 80], w: Annotated[list[AcrTls__Word64], 80], h: Annotated[list[AcrTls__Word64], 8], i: int, a: AcrTls__Word64, b: AcrTls__Word64, c: AcrTls__Word64, d: AcrTls__Word64, e: AcrTls__Word64, f: AcrTls__Word64, g: AcrTls__Word64, hh: AcrTls__Word64) -> Annotated[list[AcrTls__Word64], 8]:
    if al_num_eq(i, 80):
        return [
            acr_tls__word64_add(al_at(h, 0), a),
            acr_tls__word64_add(al_at(h, 1), b),
            acr_tls__word64_add(al_at(h, 2), c),
            acr_tls__word64_add(al_at(h, 3), d),
            acr_tls__word64_add(al_at(h, 4), e),
            acr_tls__word64_add(al_at(h, 5), f),
            acr_tls__word64_add(al_at(h, 6), g),
            acr_tls__word64_add(al_at(h, 7), hh)
        ]
    else:
        t1 = acr_tls__word64_add(acr_tls__word64_add(acr_tls__word64_add(hh, acr_tls__sha512_cap_s1(e)), acr_tls__sha512_ch(e, f, g)), acr_tls__word64_add(al_at(k, i), al_at(w, i)))
        t2 = acr_tls__word64_add(acr_tls__sha512_cap_s0(a), acr_tls__sha512_maj(a, b, c))
        return acr_tls__sha512_rounds(k, w, h, al_wrap((i + 1)), acr_tls__word64_add(t1, t2), a, b, c, acr_tls__word64_add(d, t1), e, f, g)

# Walk SHA-512 blocks without copying a block or rebuilding round constants.
# local
def acr_tls__sha512_loop(msg: str, off: int, k: Annotated[list[AcrTls__Word64], 80], h: Annotated[list[AcrTls__Word64], 8]) -> str:
    if (off >= al_len(msg)):
        return (acr_tls__word64_be(al_at(h, 0)) + acr_tls__word64_be(al_at(h, 1)) + acr_tls__word64_be(al_at(h, 2)) + acr_tls__word64_be(al_at(h, 3)) + acr_tls__word64_be(al_at(h, 4)) + acr_tls__word64_be(al_at(h, 5)) + acr_tls__word64_be(al_at(h, 6)) + acr_tls__word64_be(al_at(h, 7)))
    else:
        z = acr_tls__make_word64(0, 0)
        w = acr_tls__sha512_schedule(msg, off, 0, [
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z,
            z
        ])
        return acr_tls__sha512_loop(msg, al_wrap((off + 128)), k, acr_tls__sha512_rounds(k, w, h, 0, al_at(h, 0), al_at(h, 1), al_at(h, 2), al_at(h, 3), al_at(h, 4), al_at(h, 5), al_at(h, 6), al_at(h, 7)))

# Compute the raw, 64-byte SHA-512 digest.
def acr_tls__sha512(msg: str) -> str:
    return acr_tls__sha512_loop(acr_tls__sha512_pad(msg), 0, acr_tls__sha512_k(), acr_tls__sha512_h0())

# Twice the Edwards constant, used in the extended-coordinate addition formula.
# local
def acr_tls__ed_d2() -> AcrTls__Field:
    return list([
        61785,
        4953,
        108261,
        56698,
        15125,
        54292,
        98386,
        24577,
        62417,
        31095,
        25504,
        105699,
        93695,
        52962,
        36891
    ])

# Ed25519 curve constant d = -121665 / 121666 mod p.
# local
def acr_tls__ed_d() -> AcrTls__Field:
    return list([
        96419,
        68012,
        54130,
        93885,
        7562,
        27146,
        114729,
        77824,
        96744,
        15547,
        78288,
        118385,
        46847,
        92017,
        83981
    ])

# Ed25519 base point y coordinate (4/5 mod p).
# local
def acr_tls__ed_by() -> AcrTls__Field:
    return list([
        26200,
        78643,
        104857,
        52428,
        26214,
        78643,
        104857,
        52428,
        26214,
        78643,
        104857,
        52428,
        26214,
        78643,
        104857
    ])

# RFC 8032 square root of -1, used when the first root candidate has the opposite square.
# local
def acr_tls__ed_sqrt_minus_one() -> AcrTls__Field:
    return list([
        41136,
        107783,
        100041,
        71837,
        65095,
        13673,
        68704,
        85598,
        130007,
        19614,
        54080,
        123237,
        64541,
        74754,
        44556
    ])

# Compute v^((p-5)/8) using 251 squares and 11 general products.
# local
def acr_tls__ed_pow22523(v: AcrTls__Field) -> AcrTls__Field:
    return acr_tls__fp_mul(acr_tls__fp_squares(head(acr_tls__fp_chain250(v)), 2), v)

# Ed25519 base point x coordinate.
# local
def acr_tls__ed_bx() -> AcrTls__Field:
    return list([
        120090,
        18322,
        101208,
        22826,
        23163,
        66729,
        45853,
        47314,
        120540,
        71934,
        10552,
        32728,
        55013,
        112286,
        34212
    ])

# Ed25519 base point in extended coordinates (x, y, z, t).
# local
def acr_tls__ed_b() -> list[AcrTls__Field]:
    return [
        acr_tls__ed_bx(),
        acr_tls__ed_by(),
        acr_tls__fp_small(1),
        acr_tls__fp_mul(acr_tls__ed_bx(), acr_tls__ed_by())
    ]

# Ed25519 identity point.
# local
def acr_tls__ed_identity() -> list[AcrTls__Field]:
    return [acr_tls__fp_small(0), acr_tls__fp_small(1), acr_tls__fp_small(1), acr_tls__fp_small(0)]

# Ed25519 extended point addition.
# local
def acr_tls__ed_point_add(p1: list[AcrTls__Field], p2: list[AcrTls__Field]) -> list[AcrTls__Field]:
    x1 = nth(0, p1)
    y1 = nth(1, p1)
    z1 = nth(2, p1)
    t1 = nth(3, p1)
    x2 = nth(0, p2)
    y2 = nth(1, p2)
    z2 = nth(2, p2)
    t2 = nth(3, p2)
    a = acr_tls__fp_mul(acr_tls__fp_sub(y1, x1), acr_tls__fp_sub(y2, x2))
    b = acr_tls__fp_mul(acr_tls__fp_add(y1, x1), acr_tls__fp_add(y2, x2))
    c = acr_tls__fp_mul(acr_tls__ed_d2(), acr_tls__fp_mul(t1, t2))
    zz = acr_tls__fp_mul(z1, z2)
    dd = acr_tls__fp_add(zz, zz)
    e = acr_tls__fp_sub(b, a)
    f = acr_tls__fp_sub(dd, c)
    g = acr_tls__fp_add(dd, c)
    hv = acr_tls__fp_add(b, a)
    x3 = acr_tls__fp_mul(e, f)
    y3 = acr_tls__fp_mul(g, hv)
    t3 = acr_tls__fp_mul(e, hv)
    z3 = acr_tls__fp_mul(f, g)
    return [x3, y3, z3, t3]

# Double an extended Edwards point (a = -1) using four squares and four products.
# local
def acr_tls__ed_point_double(p: list[AcrTls__Field]) -> list[AcrTls__Field]:
    x = nth(0, p)
    y = nth(1, p)
    z = nth(2, p)
    a = acr_tls__fp_square(x)
    b = acr_tls__fp_square(y)
    z2 = acr_tls__fp_square(z)
    c = acr_tls__fp_add(z2, z2)
    d = acr_tls__fp_sub(acr_tls__fp_small(0), a)
    e = acr_tls__fp_sub(acr_tls__fp_sub(acr_tls__fp_square(acr_tls__fp_add(x, y)), a), b)
    g = acr_tls__fp_add(d, b)
    f = acr_tls__fp_sub(g, c)
    h = acr_tls__fp_sub(d, b)
    return [acr_tls__fp_mul(e, f), acr_tls__fp_mul(g, h), acr_tls__fp_mul(f, g), acr_tls__fp_mul(e, h)]

# Copy the four 15-limb coordinates of one point into its 60-limb slot of a flat table.
# local
def acr_tls__ed_table_store(tbl: Annotated[list[int], 960], pt: list[AcrTls__Field], base: int, i: int) -> Annotated[list[int], 960]:
    if al_num_eq(i, 60):
        return tbl
    else:
        tbl_2: Annotated[list[int], 960] = map_put(tbl, al_wrap((base + i)), al_vec_ref(nth(al_wrap((i // 15)), pt), (i % 15)))
        return acr_tls__ed_table_store(tbl_2, pt, base, al_wrap((i + 1)))

# Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry.
# local
def acr_tls__ed_table_fill(tbl: Annotated[list[int], 960], p: list[AcrTls__Field], prev: list[AcrTls__Field], j: int) -> Annotated[list[int], 960]:
    if al_num_eq(j, 16):
        return tbl
    else:
        cur = (acr_tls__ed_point_double(p) if al_num_eq(j, 2) else acr_tls__ed_point_add(prev, p))
        tbl_2: Annotated[list[int], 960] = acr_tls__ed_table_store(tbl, cur, al_wrap((j * 60)), 0)
        return acr_tls__ed_table_fill(tbl_2, p, cur, al_wrap((j + 1)))

# Precompute [0]P..[15]P as one 960-limb table for the radix-16 fixed-window multiplication.
# local
def acr_tls__ed_table(p: list[AcrTls__Field]) -> Annotated[list[int], 960]:
    tbl: Annotated[list[int], 960] = acr_tls__ed_table_store(([0] * 960), acr_tls__ed_identity(), 0, 0)
    tbl_2: Annotated[list[int], 960] = acr_tls__ed_table_store(tbl, p, 60, 0)
    return acr_tls__ed_table_fill(tbl_2, p, p, 2)

# Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches.
# local
def acr_tls__ed_digit_masks(digit: int, m: Annotated[list[int], 16], j: int) -> Annotated[list[int], 16]:
    if al_num_eq(j, 16):
        return m
    else:
        m_2: Annotated[list[int], 16] = map_put(m, j, al_wrap((0 - ((al_wrap(((j ^ digit) - 1)) >> 8) & 1))))
        return acr_tls__ed_digit_masks(digit, m_2, al_wrap((j + 1)))

# OR one limb of every table entry under its mask; all sixteen entries are read for every digit.
# local
def acr_tls__ed_table_limb(tbl: Annotated[list[int], 960], masks: Annotated[list[int], 16], off: int, j: int, acc: int) -> int:
    if al_num_eq(j, 16):
        return acc
    else:
        return acr_tls__ed_table_limb(tbl, masks, al_wrap((off + 60)), al_wrap((j + 1)), (acc | (al_vec_ref(masks, j) & al_vec_ref(tbl, off))))

# Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index.
# local
def acr_tls__ed_table_coord(tbl: Annotated[list[int], 960], masks: Annotated[list[int], 16] | None, digit: int, c: int, v: Annotated[list[int], 15], i: int) -> AcrTls__Field:
    if al_num_eq(i, 15):
        return v
    else:
        off = al_wrap((al_wrap((c * 15)) + i))
        x = (
            al_vec_ref(tbl, al_wrap((al_wrap((digit * 60)) + off)))
            if (masks is None)
            else acr_tls__ed_table_limb(tbl, masks, off, 0, 0)
        )
        v_2: Annotated[list[int], 15] = map_put(v, i, x)
        return acr_tls__ed_table_coord(tbl, masks, digit, c, v_2, al_wrap((i + 1)))

# Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index.
# local
def acr_tls__ed_table_entry(tbl: Annotated[list[int], 960], digit: int, secret: bool) -> list[AcrTls__Field]:
    masks = (acr_tls__ed_digit_masks(digit, ([0] * 16), 0) if al_truthy(secret) else None)
    return [
        acr_tls__ed_table_coord(tbl, masks, digit, 0, ([0] * 15), 0),
        acr_tls__ed_table_coord(tbl, masks, digit, 1, ([0] * 15), 0),
        acr_tls__ed_table_coord(tbl, masks, digit, 2, ([0] * 15), 0),
        acr_tls__ed_table_coord(tbl, masks, digit, 3, ([0] * 15), 0)
    ]

# Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar.
# local
def acr_tls__ed_window_loop(scalar: str, tbl: Annotated[list[int], 960], secret: bool, w: int, acc: list[AcrTls__Field]) -> list[AcrTls__Field]:
    if (w < 0):
        return acc
    else:
        d = ((al_at(scalar, (w >> 1)) >> (al_wrap(((w & 1) << 2)) & 63)) & 15)
        acc_2 = acr_tls__ed_point_double(acr_tls__ed_point_double(acr_tls__ed_point_double(acr_tls__ed_point_double(acc))))
        return acr_tls__ed_window_loop(scalar, tbl, secret, al_wrap((w - 1)), acr_tls__ed_point_add(acc_2, acr_tls__ed_table_entry(tbl, d, secret)))

# Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value.
# local
def acr_tls__ed_scalarmult(scalar: str, tbl: Annotated[list[int], 960], secret: bool) -> list[AcrTls__Field]:
    return acr_tls__ed_window_loop(scalar, tbl, secret, 63, acr_tls__ed_identity())

# The masked and direct table walks must agree, including the all-ones digit and [L]B = identity.
# local
def acr_tls__ed_window_self_check() -> bool:
    tbl = acr_tls__ed_table(acr_tls__ed_b())
    k = (bytes_u64(-1) + bytes_u64(81985529216486895) + acr_tls__zero_bytes(15) + bytes_byte(15))
    lb = acr_tls__decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989")
    return (
        al_equal(acr_tls__ed_encode_point(acr_tls__ed_scalarmult(k, tbl, True)), acr_tls__ed_encode_point(acr_tls__ed_scalarmult(k, tbl, None))) and
        al_equal(acr_tls__ed_encode_point(acr_tls__ed_scalarmult(lb, tbl, True)), acr_tls__ed_encode_point(acr_tls__ed_identity()))
    )

# ed-decode-point accepts only the canonical y < p: y = 3 decodes to a (mixed-order) curve point while its alias
# y = p + 3 is rejected. No signature can expose a decoder that reduces y mod p (every point with y < 19 is torsion
# or has no known discrete log), so this white-box check is what keeps the canonical-y rule mutation-tested.
# local
def acr_tls__ed_decode_self_check() -> bool:
    return (
        al_bool((not (acr_tls__ed_decode_point((bytes_byte(3) + acr_tls__zero_bytes(31))) is None))) and
        al_bool((acr_tls__ed_decode_point(acr_tls__decimal_to_le32("57896044618658097711785492504343953926634992332820282019728792003956564819952")) is None))
    )

# Encode Ed25519 point to 32 bytes.
# local
def acr_tls__ed_encode_point(pt: list[AcrTls__Field]) -> str:
    x = nth(0, pt)
    y = nth(1, pt)
    z = nth(2, pt)
    zi = acr_tls__fp_inv(z)
    xn = acr_tls__fp_to_bytes(acr_tls__fp_mul(x, zi))
    yn = acr_tls__fp_mul(y, zi)
    enc = acr_tls__fp_to_bytes(yn)
    if al_num_eq((al_at(xn, 0) & 1), 1):
        return (al_sub(enc, 0, 31) + bytes_byte((al_at(enc, 31) | 128)))
    else:
        return enc

# Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
# local
def acr_tls__ed_decode_point(s: str) -> list[AcrTls__Field] | None:
    raw_y = (al_sub(s, 0, 31) + bytes_byte((al_at(s, 31) & 127)))
    y = acr_tls__fp_load(raw_y, 0, ([0] * 15))
    x_sign = (al_at(s, 31) & 128)
    if (not al_equal(raw_y, acr_tls__fp_to_bytes(y))):
        return None
    else:
        y2 = acr_tls__fp_mul(y, y)
        num = acr_tls__fp_sub(y2, acr_tls__fp_small(1))
        den = acr_tls__fp_add(acr_tls__fp_mul(acr_tls__ed_d(), y2), acr_tls__fp_small(1))
        v2 = acr_tls__fp_mul(den, den)
        v3 = acr_tls__fp_mul(v2, den)
        v7 = acr_tls__fp_mul(acr_tls__fp_mul(v3, v3), den)
        x = acr_tls__fp_mul(acr_tls__fp_mul(num, v3), acr_tls__ed_pow22523(acr_tls__fp_mul(num, v7)))
        check = acr_tls__fp_mul(den, acr_tls__fp_mul(x, x))
        x_2 = (x if al_truthy(acr_tls__fp_eq(check, num)) else (acr_tls__fp_mul(x, acr_tls__ed_sqrt_minus_one()) if al_truthy(acr_tls__fp_eq(check, acr_tls__fp_sub(acr_tls__fp_small(0), num))) else None))
        if (x_2 is None):
            return None
        elif (al_truthy(acr_tls__fp_eq(x_2, acr_tls__fp_small(0))) and (not al_num_eq(x_sign, 0))):
            return None
        else:
            x_3 = (acr_tls__fp_sub(acr_tls__fp_small(0), x_2) if (al_num_eq((al_at(acr_tls__fp_to_bytes(x_2), 0) & 1), 0) and (not al_num_eq(x_sign, 0))) else (acr_tls__fp_sub(acr_tls__fp_small(0), x_2) if (al_num_eq((al_at(acr_tls__fp_to_bytes(x_2), 0) & 1), 1) and al_num_eq(x_sign, 0)) else x_2))
            return [x_3, y, acr_tls__fp_small(1), acr_tls__fp_mul(x_3, y)]

# Expand Ed25519 secret: returns (cons scalar prefix).
# local
def acr_tls__ed_expand_secret(seed: str) -> tuple[str, str]:
    h = acr_tls__sha512(seed)
    a_bytes = al_sub(h, 0, 32)
    b0 = (al_at(a_bytes, 0) & 248)
    b31 = ((al_at(a_bytes, 31) & 63) | 64)
    a = (bytes_byte(b0) + al_sub(a_bytes, 1, 31) + bytes_byte(b31))
    return cons(a, al_sub(h, 32, 64))

# Compute Ed25519 public key from seed with the constant-time base-point multiplication.
# local
def acr_tls__ed25519_pubkey(seed: str) -> str:
    expanded = acr_tls__ed_expand_secret(seed)
    a = head(expanded)
    return acr_tls__ed_encode_point(acr_tls__ed_scalarmult(a, acr_tls__ed_table(acr_tls__ed_b()), True))

# Reduce the 64-byte little-endian hash modulo the group order.
# local
def acr_tls__ed_hash_to_scalar(h: str) -> str:
    return acr_tls__decimal_to_le32(str(((al_int(acr_tls__le32_decimal(al_sub(h, 0, 32))) + (115792089237316195423570985008687907853269984665640564039457584007913129639936 * al_int(acr_tls__le32_decimal(al_sub(h, 32, 64))))) % 7237005577332262213973186563042994240857116359379907606001950938285454250989)))

# Sign a message with Ed25519 (returns 64-byte signature). Both secret scalar multiplications
# share one base-point table and use the masked fixed-window lookup, so no table read depends on a key bit.
def acr_tls__ed25519_sign(seed: str, msg: str) -> str:
    if (not al_num_eq(al_len(seed), 32)):
        raise RuntimeError("Ed25519 requires a 32-byte seed")
    else:
        expanded = acr_tls__ed_expand_secret(seed)
        a = head(expanded)
        prefix = tail(expanded)
        btbl = acr_tls__ed_table(acr_tls__ed_b())
        pub = acr_tls__ed_encode_point(acr_tls__ed_scalarmult(a, btbl, True))
        r_hash = acr_tls__sha512((prefix + msg))
        r_sc = acr_tls__ed_hash_to_scalar(r_hash)
        r_enc = acr_tls__ed_encode_point(acr_tls__ed_scalarmult(r_sc, btbl, True))
        k_hash = acr_tls__sha512((r_enc + pub + msg))
        k = acr_tls__ed_hash_to_scalar(k_hash)
        sv = acr_tls__decimal_to_le32(str(((al_int(acr_tls__le32_decimal(r_sc)) + (al_int(acr_tls__le32_decimal(k)) * al_int(acr_tls__le32_decimal(a)))) % 7237005577332262213973186563042994240857116359379907606001950938285454250989)))
        return (r_enc + sv)

# Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding.
# local
def acr_tls__ed_small_order(p: list[AcrTls__Field]) -> bool:
    q = acr_tls__ed_point_double(p)
    q_2 = acr_tls__ed_point_double(q)
    q_3 = acr_tls__ed_point_double(q_2)
    return (
        acr_tls__fp_eq(nth(1, q_3), nth(2, q_3))
        if al_truthy(acr_tls__fp_eq(nth(0, q_3), acr_tls__fp_small(0)))
        else None
    )

# Compare two extended points projectively without computing two field inverses.
# local
def acr_tls__ed_point_eq(a: list[AcrTls__Field], b: list[AcrTls__Field]) -> bool:
    az = nth(2, a)
    bz = nth(2, b)
    return (
        acr_tls__fp_eq(acr_tls__fp_mul(nth(1, a), bz), acr_tls__fp_mul(nth(1, b), az))
        if al_truthy(acr_tls__fp_eq(acr_tls__fp_mul(nth(0, a), bz), acr_tls__fp_mul(nth(0, b), az)))
        else None
    )

# Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
def acr_tls__ed25519_verify(pub: str, msg: str, sig: str) -> bool:
    if ((not al_num_eq(al_len(pub), 32)) or (not al_num_eq(al_len(sig), 64))):
        return None
    else:
        sv = al_sub(sig, 32, 64)
        if (al_int(acr_tls__le32_decimal(sv)) >= 7237005577332262213973186563042994240857116359379907606001950938285454250989):
            return None
        else:
            r_bytes = al_sub(sig, 0, 32)
            r = acr_tls__ed_decode_point(r_bytes)
            a = acr_tls__ed_decode_point(pub)
            if ((r is None) or
                (a is None) or
                al_truthy(acr_tls__ed_small_order(r)) or
                al_truthy(acr_tls__ed_small_order(a))):
                return None
            else:
                k = acr_tls__ed_hash_to_scalar(acr_tls__sha512((r_bytes + pub + msg)))
                sb = acr_tls__ed_scalarmult(sv, acr_tls__ed_table(acr_tls__ed_b()), None)
                ka = acr_tls__ed_scalarmult(k, acr_tls__ed_table(a), None)
                return acr_tls__ed_point_eq(sb, acr_tls__ed_point_add(r, ka))

# Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits.
# local
def acr_tls__decimal_mul_byte_loop(s: str, i: int, carry: int, acc: str) -> str:
    if (i < 0):
        if al_num_eq(carry, 0):
            return acc
        else:
            return (str(carry) + acc)
    else:
        v = al_wrap((al_wrap((al_wrap((al_at(s, i) - 48)) * 256)) + carry))
        digit = (v % 10)
        return acr_tls__decimal_mul_byte_loop(s, al_wrap((i - 1)), al_wrap((v // 10)), (bytes_byte(al_wrap((48 + digit))) + acc))

# Decode bytes to a decimal string so arbitrary integers never cross a typed boundary.
# local
def acr_tls__be_to_decimal_loop(s: str, i: int, v: str) -> str:
    if (i >= al_len(s)):
        return v
    else:
        return acr_tls__be_to_decimal_loop(s, al_wrap((i + 1)), acr_tls__decimal_mul_byte_loop(v, al_wrap((al_len(v) - 1)), al_at(s, i), ""))

# Emit fixed-width bytes while carrying the exact value as a decimal string.
# local
def acr_tls__int_string_to_be_loop(v: str, n: int, acc: list[str]) -> str:
    if al_num_eq(n, 0):
        return bytes_concat(acc)
    else:
        number = al_int(v)
        return acr_tls__int_string_to_be_loop(str(al_div(number, 256)), al_wrap((n - 1)), cons(bytes_byte(al_int((number % 256))), acc))

# Count significant bits while carrying the exact value as decimal text.
# local
def acr_tls__int_bit_length(v: str, n: int) -> int:
    number = al_int(v)
    if al_num_eq(number, 0):
        return n
    else:
        return acr_tls__int_bit_length(str(al_div(number, 2)), al_wrap((n + 1)))

# Binary modular exponentiation with exact state serialized across recursive calls.
# local
def acr_tls__mod_pow_loop(base_str: str, exp_str: str, m_str: str, acc_str: str) -> str:
    base = al_int(base_str)
    exp = al_int(exp_str)
    m = al_int(m_str)
    acc = al_int(acc_str)
    if al_num_eq(exp, 0):
        return acc_str
    else:
        return acr_tls__mod_pow_loop(str(((base * base) % m)), str(al_div(exp, 2)), m_str, str((((acc * base) % m) if al_num_eq((exp % 2), 1) else acc)))

# Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
# it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
@dataclass(frozen=True)
class AcrTls__P256Point:
    x: str
    y: str
    z: str

# Return the P-256 identity point.
# local
def acr_tls__p256_infinity() -> AcrTls__P256Point:
    return acr_tls__make_p256point("0", "1", "0")

# Double a Jacobian point using the a=-3 formulas from SEC 1.
# local
def acr_tls__p256_double(p: AcrTls__P256Point) -> AcrTls__P256Point:
    y = al_int(acr_tls__p256point_y(p))
    z = al_int(acr_tls__p256point_z(p))
    if (al_num_eq(z, 0) or al_num_eq(y, 0)):
        return acr_tls__p256_infinity()
    else:
        pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
        x = al_int(acr_tls__p256point_x(p))
        yy = ((y * y) % pp)
        yyyy = ((yy * yy) % pp)
        zz = ((z * z) % pp)
        s = ((4 * (x * yy)) % pp)
        m = ((3 * (((x - zz) % pp) * ((x + zz) % pp))) % pp)
        nx = (((m * m) - (2 * s)) % pp)
        ny = (((m * ((s - nx) % pp)) - (8 * yyyy)) % pp)
        nz = ((2 * (y * z)) % pp)
        return acr_tls__make_p256point(str(nx), str(ny), str(nz))

# Add two Jacobian points, handling identity, equality and opposite points explicitly.
# local
def acr_tls__p256_add(p: AcrTls__P256Point, q: AcrTls__P256Point) -> AcrTls__P256Point:
    pz = al_int(acr_tls__p256point_z(p))
    qz = al_int(acr_tls__p256point_z(q))
    if al_num_eq(pz, 0):
        return q
    elif al_num_eq(qz, 0):
        return p
    else:
        pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
        z1z1 = ((pz * pz) % pp)
        z2z2 = ((qz * qz) % pp)
        u1 = ((al_int(acr_tls__p256point_x(p)) * z2z2) % pp)
        u2 = ((al_int(acr_tls__p256point_x(q)) * z1z1) % pp)
        s1 = ((al_int(acr_tls__p256point_y(p)) * (qz * z2z2)) % pp)
        s2 = ((al_int(acr_tls__p256point_y(q)) * (pz * z1z1)) % pp)
        if al_num_eq(u1, u2):
            if al_num_eq(s1, s2):
                return acr_tls__p256_double(p)
            else:
                return acr_tls__p256_infinity()
        else:
            h = ((u2 - u1) % pp)
            r = ((s2 - s1) % pp)
            hh = ((h * h) % pp)
            hhh = ((h * hh) % pp)
            v = ((u1 * hh) % pp)
            nx = ((((r * r) - hhh) - (2 * v)) % pp)
            ny = (((r * ((v - nx) % pp)) - (s1 * hhh)) % pp)
            nz = ((h * (pz * qz)) % pp)
            return acr_tls__make_p256point(str(nx), str(ny), str(nz))

# Multiply a public P-256 point with double-and-add using a serialized scalar.
# local
def acr_tls__p256_mul_loop(k_str: str, p: AcrTls__P256Point, acc: AcrTls__P256Point) -> AcrTls__P256Point:
    k = al_int(k_str)
    if al_num_eq(k, 0):
        return acc
    else:
        return acr_tls__p256_mul_loop(str(al_div(k, 2)), acr_tls__p256_double(p), (acr_tls__p256_add(acc, p) if al_num_eq((k % 2), 1) else acc))

# Convert a non-infinity Jacobian x coordinate to serialized affine form.
# local
def acr_tls__p256_affine_x(p: AcrTls__P256Point) -> str:
    pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
    zi = al_int(acr_tls__mod_pow_loop(str((al_int(acr_tls__p256point_z(p)) % pp)), str((pp - 2)), str(pp), "1"))
    zi2 = ((zi * zi) % pp)
    return str(((al_int(acr_tls__p256point_x(p)) * zi2) % pp))

# Validate and decode an uncompressed SEC1 P-256 public point.
# local
def acr_tls__p256_decode_public(wire: str) -> AcrTls__P256Point | None:
    if ((not al_num_eq(al_len(wire), 65)) or (not al_num_eq(al_at(wire, 0), 4))):
        return None
    else:
        pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
        x = al_int(acr_tls__be_to_decimal_loop(al_sub(wire, 1, 33), 0, "0"))
        y = al_int(acr_tls__be_to_decimal_loop(al_sub(wire, 33, 65), 0, "0"))
        if ((x >= pp) or
            (y >= pp) or
            (not al_num_eq(((y * y) % pp), (((((x * x) * x) - (3 * x)) + 41058363725152142129326129780047268409114441015993725554835256314039467401291) % pp)))):
            return None
        else:
            return acr_tls__make_p256point(str(x), str(y), "1")

# Parse one canonical positive DER INTEGER and return its value and next offset.
# local
def acr_tls__der_positive_integer(s: str, off: int, end: int) -> tuple[str, int] | None:
    if ((al_wrap((off + 2)) > end) or (not al_num_eq(al_at(s, off), 2))):
        return None
    else:
        n = al_at(s, al_wrap((off + 1)))
        start = al_wrap((off + 2))
        next = al_wrap((start + n))
        if (al_num_eq(n, 0) or
            (n >= 128) or
            (next > end) or
            (not al_num_eq((al_at(s, start) & 128), 0)) or
            ((n > 1) and
                al_num_eq(al_at(s, start), 0) and
                al_num_eq((al_at(s, al_wrap((start + 1))) & 128), 0))):
            return None
        else:
            return cons(str(al_int(acr_tls__be_to_decimal_loop(al_sub(s, start, next), 0, "0"))), next)

# Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
# local
def acr_tls__ecdsa_der_rs(sig: str) -> tuple[str, str] | None:
    if ((al_len(sig) < 6) or
        (not al_num_eq(al_at(sig, 0), 48)) or
        (not al_num_eq(al_at(sig, 1), al_wrap((al_len(sig) - 2)))) or
        (al_len(sig) >= 128)):
        return None
    else:
        r = acr_tls__der_positive_integer(sig, 2, al_len(sig))
        if (r is None):
            return None
        else:
            s = acr_tls__der_positive_integer(sig, tail(r), al_len(sig))
            if ((s is None) or (not al_num_eq(tail(s), al_len(sig)))):
                return None
            else:
                return cons(head(r), head(s))

# Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
def acr_tls__ecdsa_p256_verify(public_key: str, msg: str, signature: str) -> bool:
    q = acr_tls__p256_decode_public(public_key)
    rs = acr_tls__ecdsa_der_rs(signature)
    if ((q is None) or (rs is None)):
        return None
    else:
        pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369
        r = al_int(head(rs))
        s = al_int(tail(rs))
        if ((r <= 0) or (r >= pn) or (s <= 0) or (s >= pn)):
            return None
        else:
            w = al_int(acr_tls__mod_pow_loop(str((s % pn)), str((pn - 2)), str(pn), "1"))
            z = al_int(acr_tls__be_to_decimal_loop(sha256(msg), 0, "0"))
            u1 = ((z * w) % pn)
            u2 = ((r * w) % pn)
            g = acr_tls__make_p256point(
                "48439561293906451759052585252797914202762949526041747995844080717082404635286",
                "36134250956749795798585127919587881956611106672985015071877198253568414405109",
                "1"
            )
            rpoint = acr_tls__p256_add(acr_tls__p256_mul_loop(str(u1), g, acr_tls__p256_infinity()), acr_tls__p256_mul_loop(str(u2), q, acr_tls__p256_infinity()))
            return (
                al_bool((not al_num_eq(al_int(acr_tls__p256point_z(rpoint)), 0))) and
                al_bool(al_num_eq((al_int(acr_tls__p256_affine_x(rpoint)) % pn), r))
            )

# The NIST P-256 base point G in Jacobian form.
# local
def acr_tls__p256_generator() -> AcrTls__P256Point:
    return acr_tls__make_p256point(
        "48439561293906451759052585252797914202762949526041747995844080717082404635286",
        "36134250956749795798585127919587881956611106672985015071877198253568414405109",
        "1"
    )

# Montgomery ladder over the 33-byte big-endian scalar kb from bit i down to 0, keeping r1 = r0 + G.
# Each step performs exactly one add and one double whatever the bit, so the step sequence is fixed.
# local
def acr_tls__p256_ladder(kb: str, i: int, r0: AcrTls__P256Point, r1: AcrTls__P256Point) -> AcrTls__P256Point:
    if (i < 0):
        return r0
    else:
        bit = ((al_at(kb, al_wrap((32 - (i >> 3)))) >> ((i & 7) & 63)) & 1)
        sum_2 = acr_tls__p256_add(r0, r1)
        dbl = acr_tls__p256_double((r1 if al_num_eq(bit, 1) else r0))
        if al_num_eq(bit, 1):
            return acr_tls__p256_ladder(kb, al_wrap((i - 1)), sum_2, dbl)
        else:
            return acr_tls__p256_ladder(kb, al_wrap((i - 1)), dbl, sum_2)

# Multiply G by a secret scalar 1 <= k < n given as 32 bytes. k + n (or k + 2n) lies in [2^256, 2^257) and is
# congruent to k, so every signature runs 257 ladder steps whatever the leading zero bits of k (n is the order).
# local
def acr_tls__p256_mul_base_secret(kb: str) -> AcrTls__P256Point:
    pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369
    k1 = (al_int(acr_tls__be_to_decimal_loop(kb, 0, "0")) + pn)
    k2 = (
        (k1 + pn)
        if (k1 < 115792089237316195423570985008687907853269984665640564039457584007913129639936)
        else k1
    )
    return acr_tls__p256_ladder(acr_tls__int_string_to_be_loop(str(k2), 33, None), 255, acr_tls__p256_generator(), acr_tls__p256_double(acr_tls__p256_generator()))

# Encode a non-infinity Jacobian point as an uncompressed 65-byte SEC1 point (p is the field prime).
# local
def acr_tls__p256_encode_affine(p: AcrTls__P256Point) -> str:
    pp = 115792089210356248762697446949407573530086143415290314195533631308867097853951
    zi = al_int(acr_tls__mod_pow_loop(str((al_int(acr_tls__p256point_z(p)) % pp)), str((pp - 2)), str(pp), "1"))
    zi2 = ((zi * zi) % pp)
    zi3 = ((zi2 * zi) % pp)
    return (bytes_byte(4) + acr_tls__int_string_to_be_loop(str(((al_int(acr_tls__p256point_x(p)) * zi2) % pp)), 32, None) + acr_tls__int_string_to_be_loop(str(((al_int(acr_tls__p256point_y(p)) * zi3) % pp)), 32, None))

# A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n.
# local
def acr_tls__p256_scalar_ok(d: str) -> bool:
    return (
        (
            lambda v:
                (
                    al_bool((v > 0)) and
                    al_bool((v < 115792089210356248762697446949407573529996955224135760342422259061068512044369))
                )
        )(al_int(acr_tls__be_to_decimal_loop(d, 0, "0")))
        if al_num_eq(al_len(d), 32)
        else None
    )

# Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
def acr_tls__ecdsa_p256_public_key(private_key: str) -> str | None:
    if (not al_truthy(acr_tls__p256_scalar_ok(private_key))):
        return None
    else:
        return acr_tls__p256_encode_affine(acr_tls__p256_mul_base_secret(private_key))

# Minimal positive DER INTEGER for a 32-byte unsigned big-endian value (zero bytes stripped from i).
# local
def acr_tls__der_uint32_bytes(v: str, i: int) -> str:
    if ((i < 31) and al_num_eq(al_at(v, i), 0)):
        return acr_tls__der_uint32_bytes(v, al_wrap((i + 1)))
    elif (al_at(v, i) >= 128):
        return acr_tls__der_wrap(2, (bytes_byte(0) + al_sub(v, i, 32)))
    else:
        return acr_tls__der_wrap(2, al_sub(v, i, 32))

# One ECDSA attempt with nonce bytes kb (1 <= k < n): DER ECDSA-Sig-Value, or nil if r or s is zero.
# local
def acr_tls__ecdsa_p256_sign_with(d_bytes: str, z_bytes: str, kb: str) -> str | None:
    pn = 115792089210356248762697446949407573529996955224135760342422259061068512044369
    d = al_int(acr_tls__be_to_decimal_loop(d_bytes, 0, "0"))
    z = al_int(acr_tls__be_to_decimal_loop(z_bytes, 0, "0"))
    k = al_int(acr_tls__be_to_decimal_loop(kb, 0, "0"))
    r = (al_int(acr_tls__p256_affine_x(acr_tls__p256_mul_base_secret(kb))) % pn)
    s = ((al_int(acr_tls__mod_pow_loop(str((k % pn)), str((pn - 2)), str(pn), "1")) * (z + (r * d))) % pn)
    if (al_num_eq(r, 0) or al_num_eq(s, 0)):
        return None
    else:
        return acr_tls__der_seq((acr_tls__der_uint32_bytes(acr_tls__int_string_to_be_loop(str(r), 32, None), 0) + acr_tls__der_uint32_bytes(acr_tls__int_string_to_be_loop(str(s), 32, None), 0)))

# RFC 6979 3.2 step h for qlen = hlen = 256: T = V = HMAC_K(V); sign when 1 <= T < n and r, s are
# nonzero, else K = HMAC_K(V || 0x00), V = HMAC_K(V) and retry (bounded; failure is astronomically rare).
# local
def acr_tls__ecdsa_rfc6979_loop(d: str, z: str, kk: str, v0: str, tries: int) -> str | None:
    if (tries <= 0):
        return None
    else:
        v = hmac_sha256(kk, v0)
        sig = (acr_tls__ecdsa_p256_sign_with(d, z, v) if al_truthy(acr_tls__p256_scalar_ok(v)) else None)
        if (not (sig is None)):
            return sig
        else:
            kk2 = hmac_sha256(kk, (v + bytes_byte(0)))
            return acr_tls__ecdsa_rfc6979_loop(d, z, kk2, hmac_sha256(kk2, v), al_wrap((tries - 1)))

# Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
# outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
def acr_tls__ecdsa_p256_sign(private_key: str, msg: str) -> str | None:
    if (not al_truthy(acr_tls__p256_scalar_ok(private_key))):
        return None
    else:
        h1 = acr_tls__int_string_to_be_loop(str((al_int(acr_tls__be_to_decimal_loop(sha256(msg), 0, "0")) % 115792089210356248762697446949407573529996955224135760342422259061068512044369)), 32, None)
        one = bytes_u64(72340172838076673)
        v0 = (one + one + one + one)
        k1 = hmac_sha256(acr_tls__zero_bytes(32), (v0 + bytes_byte(0) + private_key + h1))
        v1 = hmac_sha256(k1, v0)
        k2 = hmac_sha256(k1, (v1 + bytes_byte(1) + private_key + h1))
        return acr_tls__ecdsa_rfc6979_loop(private_key, h1, k2, hmac_sha256(k2, v1), 64)

# DER OID value octets for id-ecPublicKey (1.2.840.10045.2.1).
# local
def acr_tls__oid_ec_public_key() -> str:
    return (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(206) + bytes_byte(61) + bytes_byte(2) + bytes_byte(1))

# DER OID value octets for prime256v1 / secp256r1 (1.2.840.10045.3.1.7).
# local
def acr_tls__oid_prime256v1() -> str:
    return (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(206) + bytes_byte(61) + bytes_byte(3) + bytes_byte(1) + bytes_byte(7))

# True when tlv is an OID TLV whose value octets equal oid.
# local
def acr_tls__der_tlv_oid_is(der: str, tlv: list[int] | None, oid: str) -> bool:
    return (
        al_bool((not (tlv is None))) and
        (al_bool(al_num_eq(nth(0, tlv), 6)) and al_equal(al_sub(der, nth(1, tlv), nth(2, tlv)), oid))
    )

# Check optional ECPrivateKey [1] publicKey: absent, or a BIT STRING holding exactly d*G.
# local
def acr_tls__sec1_public_ok(der: str, tlv: list[int] | None, end: int, d: str) -> bool:
    if (tlv is None):
        return True
    elif ((not al_num_eq(nth(0, tlv), 161)) or (not al_num_eq(nth(3, tlv), end))):
        return None
    else:
        bits = acr_tls__der_read_tlv(der, nth(1, tlv), nth(2, tlv))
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
                            al_equal(al_sub(der, al_wrap((nth(1, bits) + 1)), nth(2, bits)), acr_tls__ecdsa_p256_public_key(d))
                        )
                    )
                )
            )
        )

# Parse a SEC 1 ECPrivateKey spanning der[start..end) on prime256v1: version 1, a 32-byte scalar in
# [1, n), optional [0] curve (required unless curve-known) and optional [1] matching public key.
# local
def acr_tls__parse_sec1_p256(der: str, start: int, end: int, curve_known: bool) -> str | None:
    seq = acr_tls__der_read_tlv(der, start, end)
    ok_seq = (
        al_bool((not (seq is None))) and
        (al_bool(al_num_eq(nth(0, seq), 48)) and al_bool(al_num_eq(nth(3, seq), end)))
    )
    ver = (acr_tls__der_read_tlv(der, nth(1, seq), nth(2, seq)) if al_truthy(ok_seq) else None)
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
    key = (acr_tls__der_read_tlv(der, nth(3, ver), nth(2, seq)) if al_truthy(ok_ver) else None)
    if ((key is None) or
        (not al_num_eq(nth(0, key), 4)) or
        (not al_num_eq(al_wrap((nth(2, key) - nth(1, key))), 32))):
        return None
    else:
        d = al_sub(der, nth(1, key), nth(2, key))
        stop = nth(2, seq)
        after_key = nth(3, key)
        t0 = (None if al_num_eq(after_key, stop) else acr_tls__der_read_tlv(der, after_key, stop))
        params = (t0 if ((not (t0 is None)) and al_num_eq(nth(0, t0), 160)) else None)
        after_params = (after_key if (params is None) else nth(3, params))
        t1 = (None if al_num_eq(after_params, stop) else acr_tls__der_read_tlv(der, after_params, stop))
        curve = (None if (params is None) else acr_tls__der_read_tlv(der, nth(1, params), nth(2, params)))
        curve_ok = (
            curve_known
            if (params is None)
            else (
                al_bool(al_num_eq(nth(3, curve), nth(2, params)))
                if al_truthy(acr_tls__der_tlv_oid_is(der, curve, acr_tls__oid_prime256v1()))
                else None
            )
        )
        if ((al_num_eq(after_params, stop) or (not (t1 is None))) and
            al_truthy(curve_ok) and
            al_truthy(acr_tls__p256_scalar_ok(d)) and
            al_truthy(acr_tls__sec1_public_ok(der, t1, stop, d))):
            return d
        else:
            return None

# Parse a PKCS #8 PrivateKeyInfo for Ed25519 (32-byte CurvePrivateKey) or id-ecPublicKey on prime256v1.
# local
def acr_tls__parse_pkcs8_key(der: str) -> tuple[str, str] | None:
    seq = acr_tls__der_read_tlv(der, 0, al_len(der))
    ok_seq = (
        al_bool((not (seq is None))) and
        (al_bool(al_num_eq(nth(0, seq), 48)) and al_bool(al_num_eq(nth(3, seq), al_len(der))))
    )
    ver = (acr_tls__der_read_tlv(der, nth(1, seq), nth(2, seq)) if al_truthy(ok_seq) else None)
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
    alg = (acr_tls__der_read_tlv(der, nth(3, ver), nth(2, seq)) if al_truthy(ok_ver) else None)
    oid = (
        None
        if ((alg is None) or (not al_num_eq(nth(0, alg), 48)))
        else acr_tls__der_read_tlv(der, nth(1, alg), nth(2, alg))
    )
    key = (None if (oid is None) else acr_tls__der_read_tlv(der, nth(3, alg), nth(2, seq)))
    if ((key is None) or (not al_num_eq(nth(0, key), 4))):
        return None
    elif (al_truthy(acr_tls__der_tlv_oid_is(der, oid, (bytes_byte(43) + bytes_byte(101) + bytes_byte(112)))) and
        al_num_eq(nth(3, oid), nth(2, alg))):
        inner = acr_tls__der_read_tlv(der, nth(1, key), nth(2, key))
        if ((not (inner is None)) and
            al_num_eq(nth(0, inner), 4) and
            al_num_eq(nth(3, inner), nth(2, key)) and
            al_num_eq(al_wrap((nth(2, inner) - nth(1, inner))), 32)):
            return cons(sym("ed25519"), al_sub(der, nth(1, inner), nth(2, inner)))
        else:
            return None
    elif al_truthy(acr_tls__der_tlv_oid_is(der, oid, acr_tls__oid_ec_public_key())):
        curve = (
            None
            if al_num_eq(nth(3, oid), nth(2, alg))
            else acr_tls__der_read_tlv(der, nth(3, oid), nth(2, alg))
        )
        if (al_truthy(acr_tls__der_tlv_oid_is(der, curve, acr_tls__oid_prime256v1())) and
            al_num_eq(nth(3, curve), nth(2, alg))):
            d = acr_tls__parse_sec1_p256(der, nth(1, key), nth(2, key), True)
            if (d is None):
                return None
            else:
                return cons(sym("p256"), d)
        else:
            return None
    else:
        return None

# Base64-decode the body of the first PEM block labelled label, or nil if absent, unterminated or malformed.
# local
def acr_tls__pem_block(pem: str, label: str) -> str | None:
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
            return acr_tls__base64_decode_loop(al_sub(pem, body, stop), 0, 0, 0, None, None)

# Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
# (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
def acr_tls__acr_tls_parse_ec_key(pem: str) -> tuple[str, str] | None:
    sec1 = acr_tls__pem_block(pem, "EC PRIVATE KEY")
    if (not (sec1 is None)):
        d = acr_tls__parse_sec1_p256(sec1, 0, al_len(sec1), None)
        if (d is None):
            return None
        else:
            return cons(sym("p256"), d)
    else:
        pk8 = acr_tls__pem_block(pem, "PRIVATE KEY")
        if (pk8 is None):
            return None
        else:
            return acr_tls__parse_pkcs8_key(pk8)

# Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced.
# local
def acr_tls__mgf1_loop(seed: str, mask_len: int, counter: int, acc: str) -> str:
    if (al_len(acc) >= mask_len):
        return al_sub(acc, 0, mask_len)
    else:
        return acr_tls__mgf1_loop(seed, mask_len, al_wrap((counter + 1)), (acc + sha256((seed + acr_tls__bytes_u32_be(counter)))))

# MGF1 with SHA-256.
# local
def acr_tls__mgf1_sha256(seed: str, mask_len: int) -> str:
    return acr_tls__mgf1_loop(seed, mask_len, 0, "")

# Require a run of zero bytes followed by the PSS 0x01 delimiter.
# local
def acr_tls__pss_db_prefix_ok(db: str, i: int, one: int) -> bool:
    if al_num_eq(i, one):
        return al_bool(al_num_eq(al_at(db, i), 1))
    elif (not al_num_eq(al_at(db, i), 0)):
        return None
    else:
        return acr_tls__pss_db_prefix_ok(db, al_wrap((i + 1)), one)

# Recover a fixed-width RSA encoded message after checking signature range.
# local
def acr_tls__rsa_recover(modulus: str, exponent: int, signature: str) -> str | None:
    n = al_int(acr_tls__be_to_decimal_loop(modulus, 0, "0"))
    s = al_int(acr_tls__be_to_decimal_loop(signature, 0, "0"))
    k = al_len(modulus)
    if ((k < 256) or
        (k > 512) or
        (not al_num_eq(al_len(signature), k)) or
        (exponent <= 1) or
        al_num_eq((exponent & 1), 0) or
        (s >= n) or
        al_num_eq(n, 0) or
        al_num_eq((n % 2), 0) or
        (not al_num_eq((al_at(modulus, 0) & 128), 128))):
        return None
    else:
        return acr_tls__int_string_to_be_loop(acr_tls__mod_pow_loop(str((s % n)), str(exponent), str(n), "1"), k, None)

# Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
def acr_tls__rsa_pss_sha256_verify(modulus: str, exponent: int, msg: str, signature: str) -> bool:
    em = acr_tls__rsa_recover(modulus, exponent, signature)
    if (em is None):
        return None
    else:
        em_len = al_len(em)
        em_bits = al_wrap((acr_tls__int_bit_length(acr_tls__be_to_decimal_loop(modulus, 0, "0"), 0) - 1))
        unused = al_wrap((al_wrap((em_len * 8)) - em_bits))
        db_len = al_wrap((em_len - 33))
        if ((db_len <= 32) or
            (unused < 1) or
            (unused > 8) or
            (not al_num_eq(al_at(em, al_wrap((em_len - 1))), 188))):
            return None
        else:
            masked = al_sub(em, 0, db_len)
            h = al_sub(em, db_len, al_wrap((em_len - 1)))
            mask = acr_tls__mgf1_sha256(h, db_len)
            db0 = acr_tls__bytes_xor(masked, mask)
            top_mask = (255 >> (unused & 63))
            db = (bytes_byte((al_at(db0, 0) & top_mask)) + al_sub(db0, 1, db_len))
            one = al_wrap((db_len - 33))
            salt = al_sub(db, al_wrap((db_len - 32)), db_len)
            hp = sha256((acr_tls__zero_bytes(8) + sha256(msg) + salt))
            return (
                (acr_tls__bytes_ct_eq(h, hp) if al_truthy(acr_tls__pss_db_prefix_ok(db, 0, one)) else None)
                if al_num_eq((al_at(masked, 0) & (top_mask ^ 255)), 0)
                else None
            )

# Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
def acr_tls__rsa_pkcs1_sha256_verify(modulus: str, exponent: int, msg: str, signature: str) -> bool:
    em = acr_tls__rsa_recover(modulus, exponent, signature)
    prefix = (bytes_byte(48) + bytes_byte(49) + bytes_byte(48) + bytes_byte(13) + bytes_byte(6) + bytes_byte(9) + bytes_byte(96) + bytes_byte(134) + bytes_byte(72) + bytes_byte(1) + bytes_byte(101) + bytes_byte(3) + bytes_byte(4) + bytes_byte(2) + bytes_byte(1) + bytes_byte(5) + bytes_byte(0) + bytes_byte(4) + bytes_byte(32))
    if (em is None):
        return None
    else:
        tail_2 = (prefix + sha256(msg))
        sep = al_wrap((al_len(em) - al_len(tail_2)))
        ps_end = al_wrap((sep - 1))
        return (
            (
                (
                    (
                        (
                            acr_tls__bytes_ct_eq(al_sub(em, sep, al_len(em)), tail_2)
                            if al_num_eq(al_at(em, ps_end), 0)
                            else None
                        )
                        if al_truthy(acr_tls__rsa_pkcs_padding_ok(em, 2, ps_end))
                        else None
                    )
                    if al_num_eq(al_at(em, 1), 1)
                    else None
                )
                if al_num_eq(al_at(em, 0), 0)
                else None
            )
            if (ps_end >= 10)
            else None
        )

# Check every PKCS1 v1.5 padding byte is 0xff.
# local
def acr_tls__rsa_pkcs_padding_ok(em: str, i: int, end: int) -> bool:
    return (
        True
        if (i >= end)
        else (
            acr_tls__rsa_pkcs_padding_ok(em, al_wrap((i + 1)), end)
            if al_num_eq(al_at(em, i), 255)
            else None
        )
    )

# DER encode length.
# local
def acr_tls__der_length(n: int) -> str:
    if (n < 128):
        return bytes_byte(n)
    elif (n < 256):
        return (bytes_byte(129) + bytes_byte(n))
    else:
        return (bytes_byte(130) + acr_tls__bytes_u16_be(n))

# DER wrap content with tag.
# local
def acr_tls__der_wrap(tag: int, content: str) -> str:
    return (bytes_byte(tag) + acr_tls__der_length(al_len(content)) + content)

# DER SEQUENCE.
# local
def acr_tls__der_seq(content: str) -> str:
    return acr_tls__der_wrap(48, content)

# DER BIT STRING with 0 unused bits.
# local
def acr_tls__der_bitstring(content: str) -> str:
    return acr_tls__der_wrap(3, (bytes_byte(0) + content))

# Ed25519 OID: 1.3.101.112.
# local
def acr_tls__ed25519_oid() -> str:
    return (bytes_byte(6) + bytes_byte(3) + bytes_byte(43) + bytes_byte(101) + bytes_byte(112))

# Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
# !caps: !fs-ro
def acr_tls__acr_tls_self_signed_cert() -> tuple[str, str]:
    seed = acr_tls__random32()
    pub = acr_tls__ed25519_pubkey(seed)
    version = acr_tls__der_wrap(160, acr_tls__der_wrap(2, bytes_byte(2)))
    serial = acr_tls__der_wrap(2, bytes_byte(1))
    sig_alg = acr_tls__der_seq(acr_tls__ed25519_oid())
    cn_oid = (bytes_byte(85) + bytes_byte(4) + bytes_byte(3))
    issuer = acr_tls__der_seq(acr_tls__der_wrap(49, acr_tls__der_seq((acr_tls__der_wrap(6, cn_oid) + acr_tls__der_wrap(12, "alien")))))
    validity = acr_tls__der_seq((acr_tls__der_wrap(23, "240101000000Z") + acr_tls__der_wrap(23, "340101000000Z")))
    spki = acr_tls__der_seq((acr_tls__der_seq(acr_tls__ed25519_oid()) + acr_tls__der_bitstring(pub)))
    tbs = acr_tls__der_seq((version + serial + sig_alg + issuer + validity + issuer + spki))
    sig = acr_tls__ed25519_sign(seed, tbs)
    cert = acr_tls__der_seq((tbs + sig_alg + acr_tls__der_bitstring(sig)))
    return cons(cert, seed)

# Record tuple preserves the exact transmitted header for AEAD additional data.
type AcrTls__TLSRecord = tuple[int, str, str]

# Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865 or
# 4867), the ALPN protocol ("" for none) and the authenticated peer leaf DER ("" when none was sent).
@dataclass(frozen=True)
class AcrTls__TLSMeta:
    update_owed: bool
    cipher: int
    alpn: str
    peer_cert: str

# Opaque application traffic state; use only the latest returned state for each socket. It keeps
# both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
# interface: lib/acr_http.aln and tests match all 11 positions to read fd.
@dataclass(frozen=True)
class AcrTls__TLSConnection:
    fd: int
    client: bool
    c_key: str
    c_iv: str
    s_key: str
    s_iv: str
    c_seq: AcrTls__Word64
    s_seq: AcrTls__Word64
    c_secret: str
    s_secret: str
    meta: AcrTls__TLSMeta

# Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
# suites in preference order, offered ALPN protocols, and the optional mTLS chain and signing key.
@dataclass(frozen=True)
class AcrTls__TLSClientCfg:
    sni: str
    pin: str
    ca_pem: str
    require_ca: bool
    ciphers: list[int]
    alpn: list[str]
    cert_chain: list[str]
    key: str
    key_kind: str

# Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
# server preference order, client trust anchors (non-empty requests a client certificate), whether a
# client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
@dataclass(frozen=True)
class AcrTls__TLSServerCfg:
    chain: list[str]
    key: str
    key_kind: str
    alpn: list[str]
    client_roots: list[AcrTls__X509Certificate]
    require_client: bool
    cipher_pref: int

# Parsed ClientHello: X25519 share ("" asks for a retry), legacy session ID, supported offered suites in
# client order, offered ALPN protocols, and the raw signature_algorithms extension.
type AcrTls__TLSHello = tuple[str, str, list[int], list[str], str]

# One reassembled handshake message, unconsumed data, and the next record sequence number.
type AcrTls__TLSHandshake = tuple[str, str, AcrTls__Word64]

# Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1.
type AcrTls__TLSPostHs = tuple[list[str], list[str], int, int]

# Build one record header, shared by framing and AEAD.
# local
def acr_tls__tls_header(ct: int, n: int) -> str:
    return (bytes_byte(ct) + bytes_byte(3) + bytes_byte(3) + acr_tls__bytes_u16_be(n))

# Write a bounded nonempty TLSPlaintext record.
# local
# !caps: !io
def acr_tls__tls_write_record(fd: int, ct: int, body: str) -> int | None:
    if (al_num_eq(al_len(body), 0) or (al_len(body) > 16384)):
        return None
    else:
        return acr_tcp_write(fd, (acr_tls__tls_header(ct, al_len(body)) + body), 10000)

# Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping.
# local
def acr_tls__tls_seq_ok(seq: AcrTls__Word64) -> bool:
    return al_bool((not (al_num_eq(acr_tls__word64_hi(seq), 4294967295) and
        al_num_eq(acr_tls__word64_lo(seq), 4294967295))))

# Advance one record after checking the sequence is not exhausted.
# local
def acr_tls__tls_seq_next(seq: AcrTls__Word64) -> AcrTls__Word64:
    return acr_tls__word64_add(seq, acr_tls__make_word64(0, 1))

# The first record at each encryption level uses the all-zero sequence number.
# local
def acr_tls__tls_seq_zero() -> AcrTls__Word64:
    return acr_tls__make_word64(0, 0)

# XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
# local
def acr_tls__tls_nonce(iv: str, seq: AcrTls__Word64) -> str:
    return acr_tls__bytes_xor(iv, (bytes_u32(0) + acr_tls__word64_be(seq)))

# Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header.
# local
# !caps: !io
def acr_tls__tls_write_enc(fd: int, key: str, iv: str, seq: AcrTls__Word64, ct: int, body: str) -> int | None:
    if ((not al_truthy(acr_tls__tls_seq_ok(seq))) or (al_len(body) > 16384)):
        return None
    else:
        inner = (body + bytes_byte(ct))
        aad = acr_tls__tls_header(23, al_wrap((al_len(inner) + 16)))
        encrypted = acr_tls__tls_aead_encrypt(key, acr_tls__tls_nonce(iv, seq), aad, inner)
        return acr_tcp_write(fd, (aad + encrypted), 10000)

# Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day).
# local
# !caps: !io
def acr_tls__tls_deadline(timeout_ms: int) -> int:
    if (timeout_ms < 0):
        return -1
    else:
        return al_wrap((sys_time_ns() + al_wrap(((86400000 if (timeout_ms > 86400000) else timeout_ms) * 1000000))))

# Milliseconds left before deadline for one socket wait: -1 forever, 0 once expired (a non-blocking
# attempt that only consumes bytes already received), otherwise at least 1.
# local
# !caps: !io
def acr_tls__tls_ms_left(deadline: int) -> int:
    if (deadline < 0):
        return -1
    else:
        left = al_wrap((deadline - sys_time_ns()))
        if (left <= 0):
            return 0
        else:
            return al_wrap((al_wrap((left // 1000000)) + 1))

# Collect exact bytes without repeatedly copying partial reads. Every wait shares one deadline, so a
# peer that trickles bytes cannot keep the read alive past it.
# local
# !caps: !io
def acr_tls__tcp_read_exact_loop(fd: int, remaining: int, deadline: int, acc: list[str]) -> str | None:
    if (remaining <= 0):
        return bytes_concat(reverse(acc))
    else:
        chunk = acr_tcp_read(fd, remaining, acr_tls__tls_ms_left(deadline))
        if ((chunk is None) or al_equal(chunk, "")):
            return None
        else:
            return acr_tls__tcp_read_exact_loop(fd, al_wrap((remaining - al_len(chunk))), deadline, cons(chunk, acc))

# Check the framing bounds before allocating or reading an untrusted record body.
# local
def acr_tls__tls_record_header_ok(hdr: str) -> bool:
    if (not al_num_eq(al_len(hdr), 5)):
        return None
    else:
        ct = al_at(hdr, 0)
        n = acr_tls__u16_be_at(hdr, 3)
        if al_num_eq(ct, 20):
            return al_bool(al_num_eq(n, 1))
        elif al_num_eq(ct, 21):
            return al_bool(al_num_eq(n, 2))
        elif al_num_eq(ct, 22):
            return (al_bool((n > 0)) and al_bool((n <= 16384)))
        elif al_num_eq(ct, 23):
            return (
                al_bool(al_num_eq(acr_tls__u16_be_at(hdr, 1), 771)) and
                (al_bool((n >= 17)) and al_bool((n <= 16640)))
            )
        else:
            return None

# Read exactly one bounded record before deadline, retaining the original five header bytes.
# local
# !caps: !io
def acr_tls__tls_read_record(fd: int, deadline: int) -> AcrTls__TLSRecord | None:
    hdr = acr_tls__tcp_read_exact_loop(fd, 5, deadline, None)
    if ((hdr is None) or (not al_truthy(acr_tls__tls_record_header_ok(hdr)))):
        return None
    else:
        body = acr_tls__tcp_read_exact_loop(fd, acr_tls__u16_be_at(hdr, 3), deadline, None)
        if (body is None):
            return None
        else:
            return [al_at(hdr, 0), hdr, body]

# Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid.
# local
def acr_tls__tls_strip_inner(inner: str, i: int) -> tuple[int, str] | None:
    if (i < 0):
        return None
    else:
        ct = al_at(inner, i)
        if al_num_eq(ct, 0):
            return acr_tls__tls_strip_inner(inner, al_wrap((i - 1)))
        elif ((i > 16384) or ((not al_num_eq(ct, 23)) and al_num_eq(i, 0))):
            return None
        elif (al_num_eq(ct, 21) or al_num_eq(ct, 22) or al_num_eq(ct, 23)):
            return cons(ct, al_sub(inner, 0, i))
        else:
            return None

# Authenticate and decode one encrypted record, including its exact wire header.
# Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
# tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
# local
def acr_tls__tls_decrypt_record(rec: AcrTls__TLSRecord, key: str, iv: str, seq: AcrTls__Word64) -> tuple[int, str] | None:
    if ((not al_num_eq(al_at(rec, 0), 23)) or (not al_truthy(acr_tls__tls_seq_ok(seq)))):
        return None
    else:
        inner = acr_tls__tls_aead_decrypt(key, acr_tls__tls_nonce(iv, seq), al_at(rec, 1), al_at(rec, 2))
        if ((inner is None) or (al_len(inner) > 16624)):
            return None
        else:
            return acr_tls__tls_strip_inner(inner, al_wrap((al_len(inner) - 1)))

# Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
# local
def acr_tls__tls_dummy_ccs(rec: AcrTls__TLSRecord) -> bool:
    return (al_bool(al_num_eq(al_at(rec, 0), 20)) and al_bool(al_num_eq(al_at(al_at(rec, 2), 0), 1)))

# Read one handshake fragment under the current traffic keys (empty key means plaintext).
# When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
# local
# !caps: !io
def acr_tls__tls_read_hs_fragment(fd: int, deadline: int, key: str, iv: str, seq: AcrTls__Word64, allow_ccs: bool) -> tuple[AcrTls__Word64, str] | None:
    rec = acr_tls__tls_read_record(fd, deadline)
    if (rec is None):
        return None
    elif (al_truthy(allow_ccs) and al_truthy(acr_tls__tls_dummy_ccs(rec))):
        return acr_tls__tls_read_hs_fragment(fd, deadline, key, iv, seq, None)
    elif al_equal(key, ""):
        if al_num_eq(al_at(rec, 0), 22):
            return cons(seq, al_at(rec, 2))
        else:
            return None
    else:
        dec = acr_tls__tls_decrypt_record(rec, key, iv, seq)
        if ((not (dec is None)) and al_num_eq(head(dec), 22)):
            return cons(acr_tls__tls_seq_next(seq), tail(dec))
        else:
            return None

# Gather a known-length handshake body, copying all fragments only once at completion.
# Disallows interleaved CCS records mid-message.
# local
# !caps: !io
def acr_tls__tls_gather_hs(fd: int, deadline: int, key: str, iv: str, seq: AcrTls__Word64, want: int, acc: list[str]) -> AcrTls__TLSHandshake | None:
    part = acr_tls__tls_read_hs_fragment(fd, deadline, key, iv, seq, None)
    if (part is None):
        return None
    else:
        seq_2 = head(part)
        body = tail(part)
        n = al_len(body)
        if (n < want):
            return acr_tls__tls_gather_hs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc))
        else:
            return [bytes_concat(reverse(cons(al_sub(body, 0, want), acc))), al_sub(body, want, n), seq_2]

# Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11).
# local
def acr_tls__tls_hs_type_ok(got: int, want: int) -> bool:
    return (
        al_bool(al_num_eq(got, want)) or
        (
            al_bool(al_num_eq(want, 1311)) and
            (al_bool(al_num_eq(got, 13)) or al_bool(al_num_eq(got, 11)))
        )
    )

# Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
# Only allows a single dummy CCS before the first byte of the expected message.
# local
# !caps: !io
def acr_tls__tls_read_hs(fd: int, deadline: int, key: str, iv: str, seq: AcrTls__Word64, buf: str, expected_type: int, allow_ccs: bool) -> AcrTls__TLSHandshake | None:
    n = al_len(buf)
    if ((n > 0) and (not al_truthy(acr_tls__tls_hs_type_ok(al_at(buf, 0), expected_type)))):
        return None
    elif (n < 4):
        part = acr_tls__tls_read_hs_fragment(fd, deadline, key, iv, seq, (al_bool(al_num_eq(n, 0)) if al_truthy(allow_ccs) else None))
        if (part is None):
            return None
        else:
            return acr_tls__tls_read_hs(fd, deadline, key, iv, head(part), (buf + tail(part)), expected_type, None)
    else:
        end = al_wrap((4 + acr_tls__u24_be_at(buf, 1)))
        if (end > 262144):
            return None
        elif (n >= end):
            return [al_sub(buf, 0, end), al_sub(buf, end, n), seq]
        else:
            return acr_tls__tls_gather_hs(fd, deadline, key, iv, seq, al_wrap((end - n)), [buf])

# Bound an outgoing record to at most 16 KiB of source bytes.
# local
def acr_tls__tls_chunk_end(data: str, off: int) -> int:
    end = al_wrap((off + 16384))
    if (end < al_len(data)):
        return end
    else:
        return al_len(data)

# Send a handshake message in one or more encrypted TLS records, returning the next sequence.
# local
# !caps: !io
def acr_tls__tls_write_hs(fd: int, key: str, iv: str, seq: AcrTls__Word64, msg: str, off: int) -> AcrTls__Word64 | None:
    if al_num_eq(off, al_len(msg)):
        return seq
    else:
        end = acr_tls__tls_chunk_end(msg, off)
        if (acr_tls__tls_write_enc(fd, key, iv, seq, 22, al_sub(msg, off, end)) is None):
            return None
        else:
            return acr_tls__tls_write_hs(fd, key, iv, acr_tls__tls_seq_next(seq), msg, end)

# Close an unsuccessful handshake exactly once and return failure to its owner.
# local
# !caps: !io
def acr_tls__tls_abort[R](fd: int) -> R | None:
    acr_tcp_close(fd)
    return None

# Encode u16 identifiers in order.
# local
def acr_tls__tls_u16_list(ids: list[int], acc: list[str]) -> str:
    if (ids is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls__tls_u16_list(tail(ids), cons(acr_tls__bytes_u16_be(head(ids)), acc))

# A comma-separated ALPN option is "" (no ALPN) or names of 1..255 bytes with no empty entries.
# local
def acr_tls__tls_alpn_csv_ok(s: str, off: int) -> bool:
    return (
        True
        if al_num_eq(al_len(s), 0)
        else (
            lambda comma:
                (
                    lambda stop:
                        (
                            lambda n:
                                (
                                    (
                                        (True if (comma < 0) else acr_tls__tls_alpn_csv_ok(s, al_wrap((comma + 1))))
                                        if (n <= 255)
                                        else None
                                    )
                                    if (n > 0)
                                    else None
                                )
                        )(al_wrap((stop - off)))
                )((al_len(s) if (comma < 0) else comma))
        )(bytes_find_byte(s, off, 44))
    )

# Split a validated comma-separated ALPN option into protocol names in order.
# local
def acr_tls__tls_alpn_csv(s: str, off: int, acc: list[str]) -> list[str]:
    if al_num_eq(al_len(s), 0):
        return None
    else:
        comma = bytes_find_byte(s, off, 44)
        if (comma < 0):
            return reverse(cons(al_sub(s, off, al_len(s)), acc))
        else:
            return acr_tls__tls_alpn_csv(s, al_wrap((comma + 1)), cons(al_sub(s, off, comma), acc))

# RFC 7301 ProtocolNameList body: each name as a u8 length and its bytes.
# local
def acr_tls__tls_alpn_wire(names: list[str], acc: list[str]) -> str:
    if (names is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls__tls_alpn_wire(tail(names), cons((bytes_byte(al_len(head(names))) + head(names)), acc))

# The application_layer_protocol_negotiation extension (type 16) for names, or "" when names is empty.
# local
def acr_tls__tls_alpn_ext(names: list[str]) -> str:
    if (names is None):
        return ""
    else:
        body = acr_tls__tls_alpn_wire(names, None)
        return (acr_tls__bytes_u16_be(16) + acr_tls__bytes_u16_be(al_wrap((2 + al_len(body)))) + acr_tls__bytes_u16_be(al_len(body)) + body)

# Decode ProtocolNameList entries in s[off..end); nil when a name is empty or overruns the vector.
# local
def acr_tls__tls_alpn_names(s: str, off: int, end: int, acc: list[str]) -> list[str] | None:
    if al_num_eq(off, end):
        return reverse(acc)
    else:
        n = al_at(s, off)
        next = al_wrap((al_wrap((off + 1)) + n))
        if (al_num_eq(n, 0) or (next > end)):
            return None
        else:
            return acr_tls__tls_alpn_names(s, next, end, cons(al_sub(s, al_wrap((off + 1)), next), acc))

# Decode an ALPN extension body: a u16-length vector covering the body with at least one name, else nil.
# local
def acr_tls__tls_alpn_parse(body: str) -> list[str] | None:
    n = al_len(body)
    if ((n < 3) or (not al_num_eq(acr_tls__u16_be_at(body, 0), al_wrap((n - 2))))):
        return None
    else:
        return acr_tls__tls_alpn_names(body, 2, n, None)

# Exact string membership.
# local
def acr_tls__str_member(x: str, xs: list[str]) -> bool:
    return (
        (True if al_equal(x, head(xs)) else acr_tls__str_member(x, tail(xs)))
        if (not (xs is None))
        else None
    )

# RFC 7301 server selection: the first server protocol the client also offered, else "".
# local
def acr_tls__tls_alpn_select(server: list[str], client: list[str]) -> str:
    if (server is None):
        return ""
    elif al_truthy(acr_tls__str_member(head(server), client)):
        return head(server)
    else:
        return acr_tls__tls_alpn_select(tail(server), client)

# Build ClientHello offering ciphers in preference order and ALPN names, omitting RFC 6066 SNI for
# empty or IP-literal hosts.
# local
def acr_tls__tls_build_client_hello(random: str, pub_key: str, sni_host: str, cipher_ids: list[int], alpn: list[str]) -> str:
    ciphers = (acr_tls__bytes_u16_be(al_wrap((2 * al_len(cipher_ids)))) + acr_tls__tls_u16_list(cipher_ids, None))
    comp = (bytes_byte(1) + bytes_byte(0))
    ext_ver = (acr_tls__bytes_u16_be(43) + acr_tls__bytes_u16_be(3) + bytes_byte(2) + bytes_byte(3) + bytes_byte(4))
    ext_grp = (acr_tls__bytes_u16_be(10) + acr_tls__bytes_u16_be(4) + acr_tls__bytes_u16_be(2) + acr_tls__bytes_u16_be(29))
    ext_sig = (acr_tls__bytes_u16_be(13) + acr_tls__bytes_u16_be(8) + acr_tls__bytes_u16_be(6) + bytes_byte(8) + bytes_byte(7) + bytes_byte(4) + bytes_byte(3) + bytes_byte(8) + bytes_byte(4))
    ke = (acr_tls__bytes_u16_be(29) + acr_tls__bytes_u16_be(32) + pub_key)
    ext_ks = (acr_tls__bytes_u16_be(51) + acr_tls__bytes_u16_be(al_wrap((2 + al_len(ke)))) + acr_tls__bytes_u16_be(al_len(ke)) + ke)
    ext_sni = (
        ""
        if (al_num_eq(al_len(sni_host), 0) or al_truthy(acr_tls__hostname_ip_literal(sni_host)))
        else (
            lambda sni_e:
                (acr_tls__bytes_u16_be(0) + acr_tls__bytes_u16_be(al_wrap((2 + al_len(sni_e)))) + acr_tls__bytes_u16_be(al_len(sni_e)) + sni_e)
        )((bytes_byte(0) + acr_tls__bytes_u16_be(al_len(sni_host)) + sni_host))
    )
    exts = (ext_sni + ext_ver + ext_grp + ext_sig + ext_ks + acr_tls__tls_alpn_ext(alpn))
    ch_body = (bytes_byte(3) + bytes_byte(3) + random + bytes_byte(0) + ciphers + comp + acr_tls__bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(1) + acr_tls__bytes_u24_be(al_len(ch_body)) + ch_body)

# Build ServerHello selecting cipher.
# local
def acr_tls__tls_build_server_hello(random: str, pub_key: str, session_id: str, cipher: int) -> str:
    ext_ver = (acr_tls__bytes_u16_be(43) + acr_tls__bytes_u16_be(2) + bytes_byte(3) + bytes_byte(4))
    ext_ks = (acr_tls__bytes_u16_be(51) + acr_tls__bytes_u16_be(36) + acr_tls__bytes_u16_be(29) + acr_tls__bytes_u16_be(32) + pub_key)
    exts = (ext_ver + ext_ks)
    sh_body = (bytes_byte(3) + bytes_byte(3) + random + bytes_byte(al_len(session_id)) + session_id + acr_tls__bytes_u16_be(cipher) + bytes_byte(0) + acr_tls__bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(2) + acr_tls__bytes_u24_be(al_len(sh_body)) + sh_body)

# Parse a vector of TLS extensions into a duplicate-free map of its raw contents.
# local
def acr_tls__tls_extensions(s: str, off: int, end: int, out: dict[int, str]) -> dict[int, str] | None:
    if al_num_eq(off, end):
        return out
    elif (al_wrap((off + 4)) > end):
        return None
    else:
        tag = acr_tls__u16_be_at(s, off)
        start = al_wrap((off + 4))
        next = al_wrap((start + acr_tls__u16_be_at(s, al_wrap((off + 2)))))
        if ((next > end) or (tag in out)):
            return None
        else:
            return acr_tls__tls_extensions(s, next, end, map_put(out, tag, al_sub(s, start, next)))

# Read the extension vector only when it consumes the remainder of the enclosing message.
# local
def acr_tls__tls_ext_at(s: str, off: int) -> dict[int, str] | None:
    start = al_wrap((off + 2))
    if ((start > al_len(s)) or
        (not al_num_eq(acr_tls__u16_be_at(s, off), al_wrap((al_len(s) - start))))):
        return None
    else:
        return acr_tls__tls_extensions(s, start, al_len(s), {})

# Scan aligned big-endian identifiers in a vector that has already been bounds checked.
# local
def acr_tls__tls_u16_member(s: str, off: int, end: int, code: int) -> bool:
    return (
        (
            True
            if al_num_eq(acr_tls__u16_be_at(s, off), code)
            else acr_tls__tls_u16_member(s, al_wrap((off + 2)), end, code)
        )
        if (off < end)
        else None
    )

# Validate a one- or two-byte length prefixed vector of identifiers and check membership.
# local
def acr_tls__tls_id_offered(wire: str, prefix: int, id: int) -> bool:
    n = al_len(wire)
    return (
        (
            (
                acr_tls__tls_u16_member(wire, prefix, n, id)
                if al_num_eq((al_at(wire, 0) if al_num_eq(prefix, 1) else acr_tls__u16_be_at(wire, 0)), al_wrap((n - prefix)))
                else None
            )
            if al_num_eq((al_wrap((n - prefix)) & 1), 0)
            else None
        )
        if (n >= al_wrap((prefix + 2)))
        else None
    )

# Select a correctly sized X25519 share only after validating the entire key_share vector.
# A well-formed vector without an X25519 entry yields "", which the server answers with HelloRetryRequest.
# local
def acr_tls__tls_ch_share(s: str, off: int, pub: str, seen: dict[int, bool]) -> str | None:
    end = al_len(s)
    start = al_wrap((off + 4))
    if al_num_eq(off, end):
        return pub
    elif (start > end):
        return None
    else:
        group = acr_tls__u16_be_at(s, off)
        n = acr_tls__u16_be_at(s, al_wrap((off + 2)))
        next = al_wrap((start + n))
        if ((next > end) or
            al_num_eq(n, 0) or
            (group in seen) or
            (al_num_eq(group, 29) and (not al_num_eq(n, 32)))):
            return None
        else:
            return acr_tls__tls_ch_share(s, next, (al_sub(s, start, next) if al_num_eq(group, 29) else pub), map_put(seen, group, True))

# Collect the supported suites (0x1301 AES-128-GCM, 0x1303 ChaCha20-Poly1305) in client order.
# local
def acr_tls__tls_supported_suites(s: str, off: int, end: int, acc: list[int]) -> list[int]:
    if (off >= end):
        return reverse(acc)
    else:
        id = acr_tls__u16_be_at(s, off)
        return acr_tls__tls_supported_suites(s, al_wrap((off + 2)), end, (
            cons(id, acc)
            if ((al_num_eq(id, 4865) or al_num_eq(id, 4867)) and (not al_truthy(acr_tls__i64_member(id, acc))))
            else acc
        ))

# Fixnum membership.
# local
def acr_tls__i64_member(x: int, xs: list[int]) -> bool:
    return (
        (True if al_num_eq(x, head(xs)) else acr_tls__i64_member(x, tail(xs)))
        if (not (xs is None))
        else None
    )

# Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID.
# The share is "" when X25519 is offered in supported_groups without a key share (retry needed).
# A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
# vector, rejects the hello; the caller checks the offered schemes against its key.
# local
def acr_tls__tls_parse_client_hello(ch: str) -> AcrTls__TLSHello | None:
    if ((al_len(ch) < 45) or (not al_num_eq(acr_tls__u16_be_at(ch, 4), 771))):
        return None
    else:
        sid_len = al_at(ch, 38)
        off = al_wrap((39 + sid_len))
        cs_start = al_wrap((off + 2))
        if ((sid_len > 32) or (cs_start > al_len(ch))):
            return None
        else:
            cs_len = acr_tls__u16_be_at(ch, off)
            cm = al_wrap((cs_start + cs_len))
            suites = (None if (cm > al_len(ch)) else acr_tls__tls_supported_suites(ch, cs_start, cm, None))
            if ((cs_len < 2) or
                al_num_eq((cs_len & 1), 1) or
                (al_wrap((cm + 4)) > al_len(ch)) or
                (suites is None) or
                (not al_num_eq(acr_tls__u16_be_at(ch, cm), 256))):
                return None
            else:
                ext = acr_tls__tls_ext_at(ch, al_wrap((cm + 2)))
                if ((ext is None) or
                    (not al_truthy(acr_tls__tls_id_offered(al_map_get_or(ext, 43, ""), 1, 772))) or
                    (not al_truthy(acr_tls__tls_id_offered(al_map_get_or(ext, 10, ""), 2, 29))) or
                    (not al_truthy(acr_tls__tls_sigalgs_ok(al_map_get_or(ext, 13, ""))))):
                    return None
                else:
                    shares = al_map_get_or(ext, 51, "")
                    pub = (
                        acr_tls__tls_ch_share(shares, 2, "", {})
                        if ((al_len(shares) >= 2) and
                            al_num_eq(acr_tls__u16_be_at(shares, 0), al_wrap((al_len(shares) - 2))))
                        else None
                    )
                    alpn = (acr_tls__tls_alpn_parse(ext.get(16)) if (16 in ext) else None)
                    if ((pub is None) or ((16 in ext) and (alpn is None))):
                        return None
                    else:
                        return [pub, al_sub(ch, 39, off), suites, alpn, ext.get(13)]

# A signature_algorithms body: a u16-length vector of at least one u16 scheme covering the body.
# local
def acr_tls__tls_sigalgs_ok(body: str) -> bool:
    n = al_len(body)
    return (
        al_bool((n >= 4)) and
        (
            al_bool(al_num_eq((n & 1), 0)) and
            al_bool(al_num_eq(acr_tls__u16_be_at(body, 0), al_wrap((n - 2))))
        )
    )

# The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256 or ed25519.
# local
def acr_tls__tls_key_scheme(kind: str) -> int:
    if al_eq(kind, sym("p256")):
        return 1027
    else:
        return 2055

# RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest").
# local
def acr_tls__tls_hrr_random() -> str:
    return bytes_concat(
        [
            bytes_byte(207),
            bytes_byte(33),
            bytes_byte(173),
            bytes_byte(116),
            bytes_byte(229),
            bytes_byte(154),
            bytes_byte(97),
            bytes_byte(17),
            bytes_byte(190),
            bytes_byte(29),
            bytes_byte(140),
            bytes_byte(2),
            bytes_byte(30),
            bytes_byte(101),
            bytes_byte(184),
            bytes_byte(145),
            bytes_byte(194),
            bytes_byte(162),
            bytes_byte(17),
            bytes_byte(22),
            bytes_byte(122),
            bytes_byte(187),
            bytes_byte(140),
            bytes_byte(94),
            bytes_byte(7),
            bytes_byte(158),
            bytes_byte(9),
            bytes_byte(226),
            bytes_byte(200),
            bytes_byte(168),
            bytes_byte(51),
            bytes_byte(156)
        ]
    )

# Build a HelloRetryRequest (RFC 8446 4.1.4) that selects X25519 and echoes the legacy session ID.
# Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
# The suite is the one the ServerHello will repeat.
# local
def acr_tls__tls_build_hrr(session_id: str, cipher: int) -> str:
    exts = (acr_tls__bytes_u16_be(43) + acr_tls__bytes_u16_be(2) + acr_tls__bytes_u16_be(772) + acr_tls__bytes_u16_be(51) + acr_tls__bytes_u16_be(2) + acr_tls__bytes_u16_be(29))
    body = (acr_tls__bytes_u16_be(771) + acr_tls__tls_hrr_random() + bytes_byte(al_len(session_id)) + session_id + acr_tls__bytes_u16_be(cipher) + bytes_byte(0) + acr_tls__bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(2) + acr_tls__bytes_u24_be(al_len(body)) + body)

# Reject ServerHello randoms carrying the HelloRetryRequest magic or TLS 1.2/1.1 downgrade sentinels.
# local
def acr_tls__tls_sh_random_ok(sh: str) -> bool:
    rand = al_sub(sh, 6, 38)
    tail8 = al_sub(sh, 30, 38)
    return (
        al_bool((not al_equal(rand, acr_tls__tls_hrr_random()))) and
        (
            al_bool((not al_equal(tail8, ("DOWNGRD" + bytes_byte(1))))) and
            al_bool((not al_equal(tail8, ("DOWNGRD" + bytes_byte(0)))))
        )
    )

# Require the offered TLS version, one of the offered suites, group, and valid random; this client sent
# an empty legacy session ID. Returns (cons suite server-share).
# local
def acr_tls__tls_parse_server_hello(sh: str, offered: list[int]) -> tuple[int, str] | None:
    if ((al_len(sh) < 44) or
        (not al_num_eq(acr_tls__u16_be_at(sh, 4), 771)) or
        (not al_num_eq(al_at(sh, 38), 0)) or
        (not al_truthy(acr_tls__i64_member(acr_tls__u16_be_at(sh, 39), offered))) or
        (not al_num_eq(al_at(sh, 41), 0)) or
        (not al_truthy(acr_tls__tls_sh_random_ok(sh)))):
        return None
    else:
        ext = acr_tls__tls_ext_at(sh, 42)
        if ((ext is None) or
            (not al_num_eq(al_len(ext), 2)) or
            (not al_equal(al_map_get_or(ext, 43, ""), acr_tls__bytes_u16_be(772)))):
            return None
        else:
            share = al_map_get_or(ext, 51, "")
            if (al_num_eq(al_len(share), 36) and
                al_num_eq(acr_tls__u16_be_at(share, 0), 29) and
                al_num_eq(acr_tls__u16_be_at(share, 2), 32)):
                return cons(acr_tls__u16_be_at(sh, 39), al_sub(share, 4, 36))
            else:
                return None

# Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
# local
def acr_tls__tls_shared_secret(priv: str, peer: str) -> str | None:
    shared = acr_tls__x25519_scalarmult(priv, peer)
    if al_truthy(acr_tls__bytes_ct_eq(shared, acr_tls__zero_key())):
        return None
    else:
        return shared

# Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
# Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
# post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
# X.509 extension DER, identity matching and the certificate validity window.
def acr_tls__acr_tls_self_check() -> bool:
    last = acr_tls__make_word64(4294967295, 4294967294)
    spent = acr_tls__tls_seq_next(last)
    carry = acr_tls__tls_seq_next(acr_tls__make_word64(0, 4294967295))
    pad = (bytes_byte(0) + "abc" + bytes_byte(23) + acr_tls__zero_bytes(5))
    inner = acr_tls__tls_strip_inner(pad, al_wrap((al_len(pad) - 1)))
    full = acr_tls__tls_strip_inner((acr_tls__zero_bytes(16384) + bytes_byte(23) + acr_tls__zero_bytes(239)), 16623)
    priv = ("abcd" + acr_tls__zero_bytes(28))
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
                                                                                                        (acr_tls__x509_self_check() if al_truthy(acr_tls__tls_aes_alpn_self_check()) else None)
                                                                                                        if al_truthy(acr_tls__tls_cert_msg_self_check())
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(acr_tls__https_self_check())
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(acr_tls__tls_post_hs_self_check())
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(acr_tls__ed_decode_self_check())
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(acr_tls__ed_window_self_check())
                                                                                        else None
                                                                                    )
                                                                                    if al_equal(acr_tls__tls_hrr_random(), sha256("HelloRetryRequest"))
                                                                                    else None
                                                                                )
                                                                                if (acr_tls__tls_shared_secret(priv, (bytes_byte(1) + acr_tls__zero_bytes(31))) is None)
                                                                                else None
                                                                            )
                                                                            if (acr_tls__tls_shared_secret(priv, acr_tls__zero_key()) is None)
                                                                            else None
                                                                        )
                                                                        if (acr_tls__tls_strip_inner((acr_tls__zero_bytes(16385) + bytes_byte(23)), 16385) is None)
                                                                        else None
                                                                    )
                                                                    if al_num_eq(al_len(tail(full)), 16384)
                                                                    else None
                                                                )
                                                                if al_num_eq(head(full), 23)
                                                                else None
                                                            )
                                                            if (not (full is None))
                                                            else None
                                                        )
                                                        if (acr_tls__tls_strip_inner(bytes_byte(20), 0) is None)
                                                        else None
                                                    )
                                                    if (acr_tls__tls_strip_inner(acr_tls__zero_bytes(16), 15) is None)
                                                    else None
                                                )
                                                if al_equal(tail(inner), (bytes_byte(0) + "abc"))
                                                else None
                                            )
                                            if al_num_eq(head(inner), 23)
                                            else None
                                        )
                                        if (not (inner is None))
                                        else None
                                    )
                                    if al_equal(acr_tls__word64_be(carry), (acr_tls__bytes_u32_be(1) + acr_tls__bytes_u32_be(0)))
                                    else None
                                )
                                if (not al_truthy(acr_tls__tls_seq_ok(spent)))
                                else None
                            )
                            if al_truthy(acr_tls__tls_seq_ok(last))
                            else None
                        )
                        if (not al_truthy(acr_tls__tls_record_header_ok(acr_tls__tls_header(23, 16))))
                        else None
                    )
                    if (not al_truthy(acr_tls__tls_record_header_ok(acr_tls__tls_header(23, 16641))))
                    else None
                )
                if al_truthy(acr_tls__tls_record_header_ok(acr_tls__tls_header(23, 16640)))
                else None
            )
            if (not al_truthy(acr_tls__tls_record_header_ok(acr_tls__tls_header(22, 16385))))
            else None
        )
        if al_truthy(acr_tls__tls_record_header_ok(acr_tls__tls_header(22, 16384)))
        else None
    )

# Pack four big-endian 32-bit words, for fixed test vectors.
# local
def acr_tls__be_words(a: int, b: int, c: int, d: int) -> str:
    return (acr_tls__bytes_u32_be(a) + acr_tls__bytes_u32_be(b) + acr_tls__bytes_u32_be(c) + acr_tls__bytes_u32_be(d))

# NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
# local
def acr_tls__tls_aes_alpn_self_check() -> bool:
    k = acr_tls__zero_bytes(16)
    iv = acr_tls__zero_bytes(12)
    tc1 = acr_tls__aes128_gcm_encrypt(k, iv, "", "")
    tc2 = acr_tls__aes128_gcm_encrypt(k, iv, "", acr_tls__zero_bytes(16))
    bad = (al_sub(tc2, 0, 31) + bytes_byte((al_at(tc2, 31) ^ 1)))
    wire = acr_tls__tls_alpn_wire(["h2", "http/1.1"], None)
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
                                                                        acr_tls__tls_negotiation_self_check()
                                                                        if al_equal(acr_tls__tls_alpn_select(["h2"], ["http/1.1"]), "")
                                                                        else None
                                                                    )
                                                                    if al_equal(acr_tls__tls_alpn_select(["h2", "http/1.1"], ["http/1.1", "h2"]), "h2")
                                                                    else None
                                                                )
                                                                if (acr_tls__tls_alpn_parse(acr_tls__bytes_u16_be(0)) is None)
                                                                else None
                                                            )
                                                            if (acr_tls__tls_alpn_parse((acr_tls__bytes_u16_be(3) + bytes_byte(3) + "h2")) is None)
                                                            else None
                                                        )
                                                        if (acr_tls__tls_alpn_parse((acr_tls__bytes_u16_be(3) + bytes_byte(0) + "h2")) is None)
                                                        else None
                                                    )
                                                    if al_equal(acr_tls__tls_alpn_parse((acr_tls__bytes_u16_be(al_len(wire)) + wire)), ["h2", "http/1.1"])
                                                    else None
                                                )
                                                if al_equal(acr_tls__tls_alpn_csv("h2,http/1.1", 0, None), ["h2", "http/1.1"])
                                                else None
                                            )
                                            if (not al_truthy(acr_tls__tls_alpn_csv_ok("a,,b", 0)))
                                            else None
                                        )
                                        if (not al_truthy(acr_tls__tls_alpn_csv_ok("h2,", 0)))
                                        else None
                                    )
                                    if (not al_truthy(acr_tls__tls_alpn_csv_ok(",h2", 0)))
                                    else None
                                )
                                if al_truthy(acr_tls__tls_alpn_csv_ok("h2,http/1.1", 0))
                                else None
                            )
                            if al_truthy(acr_tls__tls_alpn_csv_ok("", 0))
                            else None
                        )
                        if (acr_tls__aes128_gcm_decrypt(k, iv, "x", tc2) is None)
                        else None
                    )
                    if (acr_tls__aes128_gcm_decrypt(k, iv, "", bad) is None)
                    else None
                )
                if al_equal(acr_tls__aes128_gcm_decrypt(k, iv, "", tc2), acr_tls__zero_bytes(16))
                else None
            )
            if al_equal(tc2, (acr_tls__be_words(59300558, 1622582162, 4079534777, 1907555960) + acr_tls__be_words(2876131284, 753669053, 4114245554, 307740127)))
            else None
        )
        if al_equal(tc1, acr_tls__be_words(1491270862, 4202573921, 914300247, 2766619994))
        else None
    )

# Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
# ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
# local
def acr_tls__tls_negotiation_self_check() -> bool:
    h2 = acr_tls__tls_alpn_ext(["h2"])
    h2_body = al_sub(h2, 4, al_len(h2))
    two = acr_tls__tls_alpn_ext(["h2", "http/1.1"])
    two_body = al_sub(two, 4, al_len(two))
    sh = acr_tls__tls_build_server_hello(acr_tls__zero_bytes(32), acr_tls__zero_bytes(32), "", 4865)
    cr = acr_tls__tls_build_cert_request()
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
                                                        al_bool((not al_truthy(acr_tls__tls_empty_cert_msg(acr_tls__tls_build_cert(["x"])))))
                                                        if al_truthy(acr_tls__tls_empty_cert_msg(acr_tls__tls_build_cert(None)))
                                                        else None
                                                    )
                                                    if (acr_tls__tls_parse_cert_request((bytes_byte(13) + acr_tls__bytes_u24_be(3) + bytes_byte(0) + acr_tls__bytes_u16_be(0))) is None)
                                                    else None
                                                )
                                                if (acr_tls__tls_parse_cert_request((al_sub(cr, 0, 4) + bytes_byte(1) + al_sub(cr, 5, al_len(cr)))) is None)
                                                else None
                                            )
                                            if al_equal(acr_tls__tls_parse_cert_request(cr), al_sub(cr, 11, al_len(cr)))
                                            else None
                                        )
                                        if (acr_tls__tls_parse_server_hello(sh, [4867]) is None)
                                        else None
                                    )
                                    if (not (acr_tls__tls_parse_server_hello(sh, [4867, 4865]) is None))
                                    else None
                                )
                                if (acr_tls__tls_ee_alpn({5: ""}, None) is None)
                                else None
                            )
                            if (acr_tls__tls_ee_alpn({16: two_body}, ["h2", "http/1.1"]) is None)
                            else None
                        )
                        if (acr_tls__tls_ee_alpn({16: h2_body}, None) is None)
                        else None
                    )
                    if (acr_tls__tls_ee_alpn({16: h2_body}, ["http/1.1"]) is None)
                    else None
                )
                if al_equal(acr_tls__tls_ee_alpn({16: h2_body}, ["http/1.1", "h2"]), "h2")
                else None
            )
            if al_equal(acr_tls__tls_ee_alpn({}, ["h2"]), "")
            else None
        )
        if al_equal(acr_tls__tls_ee_alpn({}, None), "")
        else None
    )

# Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector.
# local
def acr_tls__tls_cert_msg_fixture(der: str, ext: str) -> str:
    entry = (acr_tls__bytes_u24_be(al_len(der)) + der + acr_tls__bytes_u16_be(al_len(ext)) + ext)
    body = (bytes_byte(0) + acr_tls__bytes_u24_be(al_len(entry)) + entry)
    return (bytes_byte(11) + acr_tls__bytes_u24_be(al_len(body)) + body)

# A Certificate entry may not carry extensions this client never requested; an empty vector is accepted.
# local
def acr_tls__tls_cert_msg_self_check() -> bool:
    der = (bytes_byte(48) + bytes_byte(1) + bytes_byte(0))
    return (
        al_equal(acr_tls__tls_extract_leaf_cert(acr_tls__tls_cert_msg_fixture(der, "")), der) and
        (
            al_bool((acr_tls__tls_extract_leaf_cert(acr_tls__tls_cert_msg_fixture(der, (acr_tls__bytes_u16_be(18) + acr_tls__bytes_u16_be(0)))) is None)) and
            al_bool((acr_tls__tls_extract_cert_chain(acr_tls__tls_cert_msg_fixture(der, (acr_tls__bytes_u16_be(5) + acr_tls__bytes_u16_be(0)))) is None))
        )
    )

# Decode a BasicConstraints extnValue given as a byte list, or nil when x509-parse-basic-constraints rejects it.
# local
def acr_tls__x509_bc_probe(bytes: list[int], acc: list[str]) -> AcrTls__X509Extensions | None:
    if (bytes is None):
        der = bytes_concat(reverse(acc))
        return acr_tls__x509_parse_basic_constraints(der, 0, al_len(der), acr_tls__x509_extension_defaults())
    else:
        return acr_tls__x509_bc_probe(tail(bytes), cons(bytes_byte(head(bytes)), acc))

# A CA certificate stub valid from nb through na, for validity-window checks.
# local
def acr_tls__x509_window_cert(nb: int, na: int) -> AcrTls__X509Certificate:
    return acr_tls__make_x509certificate(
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
        acr_tls__make_x509publickey(sym("none"), "", 0),
        True
    )

# Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
# certificate validity window under the trailing epoch clock.
# local
def acr_tls__x509_self_check() -> bool:
    empty = acr_tls__x509_bc_probe([48, 0], None)
    ca = acr_tls__x509_bc_probe([48, 3, 1, 1, 255], None)
    ca0 = acr_tls__x509_bc_probe([48, 6, 1, 1, 255, 2, 1, 0], None)
    v6 = acr_tls__parse_ipv6_bytes("::ffff:127.0.0.1")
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
                                                                                                                                            al_bool((not al_truthy(acr_tls__x509_issuer_valid(acr_tls__x509_window_cert(0, 999), 1000))))
                                                                                                                                            if al_truthy(acr_tls__x509_issuer_valid(acr_tls__x509_window_cert(0, 1000), 1000))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if (not al_truthy(acr_tls__x509_issuer_valid(acr_tls__x509_window_cert(1002, 2000), 1000)))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(acr_tls__x509_issuer_valid(acr_tls__x509_window_cert(1001, 2000), 1000))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if (acr_tls__parse_ipv6_bytes("1.2.3.4") is None)
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if (acr_tls__parse_ipv6_bytes("::ffff:1.2.3.4:5") is None)
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if (acr_tls__parse_ipv6_bytes("1:2:3:4:5:6:7:1.2.3.4") is None)
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if (acr_tls__parse_ipv6_bytes("::ffff:127.0.0.256") is None)
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_equal(acr_tls__parse_ipv6_bytes("[::1.2.3.4]"), acr_tls__parse_ipv6_bytes("::102:304"))
                                                                                                                else None
                                                                                                            )
                                                                                                            if (not (acr_tls__parse_ipv6_bytes("[::1.2.3.4]") is None))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_equal(v6, acr_tls__parse_ipv6_bytes("0:0:0:0:0:ffff:7f00:1"))
                                                                                                        else None
                                                                                                    )
                                                                                                    if (not (v6 is None))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(acr_tls__hostname_dns_pattern_match("a.example.com", "*.example.com."))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(acr_tls__hostname_dns_pattern_match("www.example.com.", "www.example.com"))
                                                                                            else None
                                                                                        )
                                                                                        if (not al_truthy(acr_tls__hostname_dns_pattern_match("www.example.com..", "www.example.com")))
                                                                                        else None
                                                                                    )
                                                                                    if (not al_truthy(acr_tls__hostname_dns_pattern_match("127.0.0.1.", "127.0.0.1.")))
                                                                                    else None
                                                                                )
                                                                                if (not al_truthy(acr_tls__hostname_dns_pattern_match("a.b.com", "*.*.com")))
                                                                                else None
                                                                            )
                                                                            if (not al_truthy(acr_tls__hostname_dns_pattern_match("a..com", "*..com")))
                                                                            else None
                                                                        )
                                                                        if (not al_truthy(acr_tls__hostname_dns_pattern_match("bank.com", "*.com")))
                                                                        else None
                                                                    )
                                                                    if (not al_truthy(acr_tls__hostname_dns_pattern_match("bank.com.", "*.com.")))
                                                                    else None
                                                                )
                                                                if (acr_tls__x509_bc_probe([48, 3, 4, 1, 0], None) is None)
                                                                else None
                                                            )
                                                            if (acr_tls__x509_bc_probe([48, 8, 1, 1, 255, 2, 1, 0, 5, 0], None) is None)
                                                            else None
                                                        )
                                                        if (acr_tls__x509_bc_probe([48, 5, 1, 1, 255, 255, 255], None) is None)
                                                        else None
                                                    )
                                                    if (acr_tls__x509_bc_probe([48, 4, 1, 2, 255, 255], None) is None)
                                                    else None
                                                )
                                                if (acr_tls__x509_bc_probe([48, 3, 1, 1, 1], None) is None)
                                                else None
                                            )
                                            if (acr_tls__x509_bc_probe([48, 2, 255, 255], None) is None)
                                            else None
                                        )
                                        if al_num_eq(acr_tls__x509extensions_path_len(ca0), 0)
                                        else None
                                    )
                                    if al_truthy(acr_tls__x509extensions_is_ca(ca0))
                                    else None
                                )
                                if (not (ca0 is None))
                                else None
                            )
                            if al_num_eq(acr_tls__x509extensions_path_len(ca), -1)
                            else None
                        )
                        if al_truthy(acr_tls__x509extensions_is_ca(ca))
                        else None
                    )
                    if (not (ca is None))
                    else None
                )
                if al_num_eq(acr_tls__x509extensions_path_len(empty), -1)
                else None
            )
            if (not al_truthy(acr_tls__x509extensions_is_ca(empty)))
            else None
        )
        if (not (empty is None))
        else None
    )

# Build EncryptedExtensions carrying only the selected ALPN protocol, if any.
# local
def acr_tls__tls_build_ee(alpn: str) -> str:
    exts = ("" if al_equal(alpn, "") else acr_tls__tls_alpn_ext([alpn]))
    body = (acr_tls__bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(8) + acr_tls__bytes_u24_be(al_len(body)) + body)

# CertificateEntry list for a leaf-first DER chain, each with an empty extension vector.
# local
def acr_tls__tls_cert_entries(ders: list[str], acc: list[str]) -> str:
    if (ders is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls__tls_cert_entries(tail(ders), cons((acr_tls__bytes_u24_be(al_len(head(ders))) + head(ders) + acr_tls__bytes_u16_be(0)), acc))

# Build a Certificate message with an empty request context; an empty chain is the mTLS "no certificate".
# local
def acr_tls__tls_build_cert(ders: list[str]) -> str:
    entries = acr_tls__tls_cert_entries(ders, None)
    clist = (bytes_byte(0) + acr_tls__bytes_u24_be(al_len(entries)) + entries)
    return (bytes_byte(11) + acr_tls__bytes_u24_be(al_len(clist)) + clist)

# Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519 or
# ECDSA-P256-SHA256; nil when the signing key is unusable.
# local
def acr_tls__tls_build_cv(key: str, kind: str, th: str, client: bool) -> str | None:
    ctx = acr_tls__tls_cv_context(th, client)
    sig = (acr_tls__ecdsa_p256_sign(key, ctx) if al_eq(kind, sym("p256")) else (acr_tls__ed25519_sign(key, ctx) if al_num_eq(al_len(key), 32) else None))
    if (sig is None):
        return None
    else:
        body = (acr_tls__bytes_u16_be(acr_tls__tls_key_scheme(kind)) + acr_tls__bytes_u16_be(al_len(sig)) + sig)
        return (bytes_byte(15) + acr_tls__bytes_u24_be(al_len(body)) + body)

# CertificateRequest with an empty context and the schemes this server verifies: ed25519,
# ecdsa_secp256r1_sha256 and rsa_pss_rsae_sha256.
# local
def acr_tls__tls_build_cert_request() -> str:
    algs = (acr_tls__bytes_u16_be(6) + acr_tls__bytes_u16_be(2055) + acr_tls__bytes_u16_be(1027) + acr_tls__bytes_u16_be(2052))
    exts = (acr_tls__bytes_u16_be(13) + acr_tls__bytes_u16_be(al_len(algs)) + algs)
    body = (bytes_byte(0) + acr_tls__bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(13) + acr_tls__bytes_u24_be(al_len(body)) + body)

# Build Finished message.
# local
def acr_tls__tls_build_finished(base_key: str, th: str) -> str:
    verify = acr_tls__tls13_finished_verify(base_key, th)
    return (bytes_byte(20) + acr_tls__bytes_u24_be(al_len(verify)) + verify)

# Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
# Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
# timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_connect_impl(host: str, port: int, cfg: AcrTls__TLSClientCfg, timeout_ms: int) -> AcrTls__TLSConnection | None:
    if (al_truthy(acr_tls__tlsclientcfg_require_ca(cfg)) and
        ((not al_truthy(acr_tls__https_wire_atom_p(acr_tls__tlsclientcfg_sni(cfg)))) or
            al_equal(acr_tls__tlsclientcfg_ca_pem(cfg), "") or
            (acr_tls__x509_parse_roots(acr_tls__acr_tls_parse_pem(acr_tls__tlsclientcfg_ca_pem(cfg)), None) is None))):
        return None
    else:
        deadline = acr_tls__tls_deadline(timeout_ms)
        fd = acr_tcp_connect(host, port, timeout_ms)
        if (fd is None):
            return None
        else:
            priv = acr_tls__random32()
            pub = acr_tls__x25519_base(priv)
            ch = acr_tls__tls_build_client_hello(acr_tls__random32(), pub, acr_tls__tlsclientcfg_sni(cfg), acr_tls__tlsclientcfg_ciphers(cfg), acr_tls__tlsclientcfg_alpn(cfg))
            wr = acr_tls__tls_write_record(fd, 22, ch)
            rec = (
                None
                if (wr is None)
                else acr_tls__tls_read_hs(fd, deadline, "", "", acr_tls__tls_seq_zero(), "", 2, None)
            )
            if ((rec is None) or (not al_equal(al_at(rec, 1), ""))):
                return acr_tls__tls_abort(fd)
            else:
                sh = al_at(rec, 0)
                parsed = acr_tls__tls_parse_server_hello(sh, acr_tls__tlsclientcfg_ciphers(cfg))
                if (parsed is None):
                    return acr_tls__tls_abort(fd)
                else:
                    shared = acr_tls__tls_shared_secret(priv, tail(parsed))
                    cipher = head(parsed)
                    if (shared is None):
                        return acr_tls__tls_abort(fd)
                    else:
                        tr = (ch + sh)
                        hk = acr_tls__tls13_derive_hs_secrets(shared, sha256(tr), acr_tls__tls_cipher_key_len(cipher))
                        return acr_tls__tls_client_process_hs(fd, hk, tr, cfg, deadline, cipher)

# Default client profile: both suites (ChaCha20-Poly1305 preferred), no ALPN and no client certificate.
# local
def acr_tls__tls_client_cfg(sni: str, pin: str, ca_pem: str, require_ca: bool) -> AcrTls__TLSClientCfg:
    return acr_tls__make_tlsclientcfg(sni, pin, ca_pem, require_ca, [4867, 4865], None, None, "", sym("none"))

# Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
# Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_pinned(host: str, port: int, expected_pub: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__tls_connect_impl(host, port, acr_tls__tls_client_cfg(host, expected_pub, "", None), timeout_ms)

# Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
# Use acr-tls-connect-pinned when authenticating a specific server identity.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect(host: str, port: int, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_connect_impl(host, port, acr_tls__tls_client_cfg(host, "", "", None), timeout_ms)

# Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
# Always fails closed when the CA bundle is empty or contains no usable trust anchors.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_ca(host: str, port: int, sni: str, ca_pem_or_path: str) -> AcrTls__TLSConnection | None:
    if (not al_truthy(acr_tls__https_wire_atom_p(sni))):
        return None
    else:
        pem = acr_tls__x509_load_ca_argument(ca_pem_or_path)
        return acr_tls__tls_connect_impl(host, port, acr_tls__tls_client_cfg(sni, "", pem, True), 15000)

# Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits.
# local
def acr_tls__tls_opt_ms(opts: dict[str, str], key: str, default: int) -> int:
    s = al_map_get_or(opts, key, "")
    if al_num_eq(al_len(s), 0):
        return default
    elif ((al_len(s) > 9) or (not al_truthy(acr_tls__http_digits_ok(s, 0)))):
        return -2
    else:
        return acr_tls__decimal_at(s, 0, 0)

# Read a PEM option that is inline text (contains "-----BEGIN ") or else a file path; "" stays "".
# local
# !caps: !fs-ro
def acr_tls__tls_load_pem_argument(pem_or_path: str) -> str:
    if al_num_eq(al_len(pem_or_path), 0):
        return ""
    elif (string_find(pem_or_path, "-----BEGIN ", 0) >= 0):
        return pem_or_path
    else:
        return read_file(pem_or_path)

# Client suite option: "" offers both (ChaCha20 first), "aes128gcm" or "chacha20" offer one; nil if unknown.
# local
def acr_tls__tls_client_suites(s: str) -> list[int] | None:
    if al_equal(s, ""):
        return [4867, 4865]
    elif al_equal(s, "aes128gcm"):
        return [4865]
    elif al_equal(s, "chacha20"):
        return [4867]
    else:
        return None

# Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown.
# local
def acr_tls__tls_server_suite(s: str) -> int:
    if al_equal(s, ""):
        return 0
    elif al_equal(s, "aes128gcm"):
        return 4865
    elif al_equal(s, "chacha20"):
        return 4867
    else:
        return -1

# Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
# (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
# identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
# local
# !caps: !fs-ro
def acr_tls__tls_client_identity(opts: dict[str, str]) -> tuple[tuple[str, str], list[str]] | None:
    cert_pem = acr_tls__tls_load_pem_argument(al_map_get_or(opts, sym("client-cert-pem"), ""))
    key_pem = acr_tls__tls_load_pem_argument(al_map_get_or(opts, sym("client-key-pem"), ""))
    cert_der = al_map_get_or(opts, sym("client-cert-der"), "")
    raw_key = al_map_get_or(opts, sym("client-key"), "")
    kind_s = al_map_get_or(opts, sym("client-key-kind"), "")
    chain = (
        (None if al_equal(cert_der, "") else [cert_der])
        if al_equal(cert_pem, "")
        else acr_tls__acr_tls_parse_pem(cert_pem)
    )
    key = (acr_tls__acr_tls_parse_ec_key(key_pem) if (not al_equal(key_pem, "")) else (None if al_equal(raw_key, "") else (cons(sym("p256"), raw_key) if al_equal(kind_s, "p256") else (cons(sym("ed25519"), raw_key) if (al_equal(kind_s, "") or al_equal(kind_s, "ed25519")) else None))))
    if ((chain is None) and al_equal(key_pem, "") and al_equal(raw_key, "")):
        return cons(cons(sym("none"), ""), None)
    elif ((chain is None) or (key is None) or (not al_num_eq(al_len(tail(key)), 32))):
        return None
    elif (al_eq(head(key), sym("p256")) and (not al_truthy(acr_tls__p256_scalar_ok(tail(key))))):
        return None
    else:
        return cons(key, chain)

# Connect with an options map (all values strings): 'ca-pem (PEM or path; when set the server chain and
# sni are verified, failing closed), 'pin (32-byte Ed25519 key), 'alpn ("h2,http/1.1"), 'cipher-pref
# ("aes128gcm" or "chacha20"), 'timeout-ms, and the client identity options of tls-client-identity.
# Invalid options return nil before connecting.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_opts(host: str, port: int, sni: str, opts: dict[str, str]) -> AcrTls__TLSConnection | None:
    ca_arg = al_map_get_or(opts, sym("ca-pem"), "")
    pin = al_map_get_or(opts, sym("pin"), "")
    alpn_s = al_map_get_or(opts, sym("alpn"), "")
    suites = acr_tls__tls_client_suites(al_map_get_or(opts, sym("cipher-pref"), ""))
    timeout = acr_tls__tls_opt_ms(opts, sym("timeout-ms"), 15000)
    ident = acr_tls__tls_client_identity(opts)
    if ((suites is None) or
        (ident is None) or
        (timeout < 0) or
        (not al_truthy(acr_tls__tls_alpn_csv_ok(alpn_s, 0))) or
        (not (al_equal(pin, "") or al_num_eq(al_len(pin), 32))) or
        ((not al_equal(ca_arg, "")) and (not al_truthy(acr_tls__https_wire_atom_p(sni))))):
        return None
    else:
        pem = ("" if al_equal(ca_arg, "") else acr_tls__x509_load_ca_argument(ca_arg))
        has_id = al_bool((not al_eq(head(head(ident)), sym("none"))))
        cfg = acr_tls__make_tlsclientcfg(
            sni,
            pin,
            pem,
            al_bool((not al_equal(ca_arg, ""))),
            suites,
            acr_tls__tls_alpn_csv(alpn_s, 0, None),
            (tail(ident) if al_truthy(has_id) else None),
            (tail(head(ident)) if al_truthy(has_id) else ""),
            (head(head(ident)) if al_truthy(has_id) else sym("none"))
        )
        return acr_tls__tls_connect_impl(host, port, cfg, timeout)

# Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
# local
def acr_tls__der_read_tlv(buf: str, off: int, end: int) -> list[int] | None:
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
def acr_tls__der_skip_n(buf: str, off: int, end: int, n: int) -> int:
    if (n <= 0):
        return off
    else:
        tlv = acr_tls__der_read_tlv(buf, off, end)
        if (tlv is None):
            return -1
        else:
            return acr_tls__der_skip_n(buf, nth(3, tlv), end, al_wrap((n - 1)))

# Public-key material decoded from SubjectPublicKeyInfo.
@dataclass(frozen=True)
class AcrTls__X509PublicKey:
    kind: str
    key: str
    exponent: int

# Parsed extension state accumulated while walking an Extensions sequence.
@dataclass(frozen=True)
class AcrTls__X509Extensions:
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
class AcrTls__X509Certificate:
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
    public_key: AcrTls__X509PublicKey
    eku_client_auth: bool

# Compare an OID value against its compact DER value octets.
# local
def acr_tls__der_oid_equal(buf: str, tlv: list[int], value: str) -> bool:
    return (al_bool(al_num_eq(nth(0, tlv), 6)) and al_equal(al_sub(buf, nth(1, tlv), nth(2, tlv)), value))

# Map supported X.509 signature OIDs to internal names.
# local
def acr_tls__x509_signature_kind(buf: str, alg: list[int]) -> str | None:
    oid = acr_tls__der_read_tlv(buf, nth(1, alg), nth(2, alg))
    if (oid is None):
        return None
    else:
        v = al_sub(buf, nth(1, oid), nth(2, oid))
        if al_equal(v, (bytes_byte(43) + bytes_byte(101) + bytes_byte(112))):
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
def acr_tls__der_small_uint_loop(buf: str, off: int, end: int, v: int) -> int | None:
    if al_num_eq(off, end):
        return v
    elif (v > 4503599627370495):
        return None
    else:
        return acr_tls__der_small_uint_loop(buf, al_wrap((off + 1)), end, al_wrap((al_wrap((v * 256)) + al_at(buf, off))))

# Decode one canonical DER INTEGER used for exponents and path lengths.
# local
def acr_tls__der_unsigned_value(buf: str, tlv: list[int]) -> int | None:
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
        return acr_tls__der_small_uint_loop(buf, start, end, 0)

# Decode Ed25519, P-256 or RSA SubjectPublicKeyInfo.
# local
def acr_tls__x509_parse_spki(buf: str, spki: list[int]) -> AcrTls__X509PublicKey | None:
    alg = acr_tls__der_read_tlv(buf, nth(1, spki), nth(2, spki))
    bits = (None if (alg is None) else acr_tls__der_read_tlv(buf, nth(3, alg), nth(2, spki)))
    if ((alg is None) or
        (bits is None) or
        (not al_num_eq(nth(0, alg), 48)) or
        (not al_num_eq(nth(0, bits), 3)) or
        (nth(2, bits) <= nth(1, bits)) or
        (not al_num_eq(al_at(buf, nth(1, bits)), 0)) or
        (not al_num_eq(nth(3, bits), nth(2, spki)))):
        return None
    else:
        oid = acr_tls__der_read_tlv(buf, nth(1, alg), nth(2, alg))
        key = al_sub(buf, al_wrap((nth(1, bits) + 1)), nth(2, bits))
        if (oid is None):
            return None
        else:
            ov = al_sub(buf, nth(1, oid), nth(2, oid))
            if al_equal(ov, (bytes_byte(43) + bytes_byte(101) + bytes_byte(112))):
                if (al_num_eq(al_len(key), 32) and al_num_eq(nth(3, oid), nth(2, alg))):
                    return acr_tls__make_x509publickey(sym("ed25519"), key, 0)
                else:
                    return None
            elif al_equal(ov, (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(206) + bytes_byte(61) + bytes_byte(2) + bytes_byte(1))):
                curve = acr_tls__der_read_tlv(buf, nth(3, oid), nth(2, alg))
                if ((not (curve is None)) and
                    al_truthy(acr_tls__der_oid_equal(buf, curve, (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(206) + bytes_byte(61) + bytes_byte(3) + bytes_byte(1) + bytes_byte(7)))) and
                    (not (acr_tls__p256_decode_public(key) is None))):
                    return acr_tls__make_x509publickey(sym("p256"), key, 0)
                else:
                    return None
            elif al_equal(ov, (bytes_byte(42) + bytes_byte(134) + bytes_byte(72) + bytes_byte(134) + bytes_byte(247) + bytes_byte(13) + bytes_byte(1) + bytes_byte(1) + bytes_byte(1))):
                return acr_tls__x509_parse_rsa_key(key)
            else:
                return None

# Decode the RSAPublicKey SEQUENCE nested in an RSA SPKI bit string.
# local
def acr_tls__x509_parse_rsa_key(wire: str) -> AcrTls__X509PublicKey | None:
    seq = acr_tls__der_read_tlv(wire, 0, al_len(wire))
    if ((seq is None) or
        (not al_num_eq(nth(0, seq), 48)) or
        (not al_num_eq(nth(3, seq), al_len(wire)))):
        return None
    else:
        nt = acr_tls__der_read_tlv(wire, nth(1, seq), nth(2, seq))
        et = (None if (nt is None) else acr_tls__der_read_tlv(wire, nth(3, nt), nth(2, seq)))
        if ((nt is None) or (et is None) or (not al_num_eq(nth(3, et), nth(2, seq)))):
            return None
        else:
            e = acr_tls__der_unsigned_value(wire, et)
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
                return acr_tls__make_x509publickey(sym("rsa"), al_sub(wire, n_start_2, nth(2, nt)), e)

# Parse two decimal digits at a fixed offset, returning -1 on malformed input.
# local
def acr_tls__decimal_2(s: str, off: int) -> int:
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
def acr_tls__leap_year(year: int) -> bool:
    return (
        al_bool(al_num_eq((year % 400), 0)) or
        (al_bool((not al_num_eq((year % 100), 0))) and al_bool(al_num_eq((year % 4), 0)))
    )

# Count complete days before a year from the Unix epoch.
# local
def acr_tls__days_before_year(year: int, cur: int, days: int) -> int:
    if (cur >= year):
        return days
    else:
        return acr_tls__days_before_year(year, al_wrap((cur + 1)), al_wrap((days + (366 if al_truthy(acr_tls__leap_year(cur)) else 365))))

# Days in one Gregorian month.
# local
def acr_tls__month_days(year: int, month: int) -> int:
    if (al_num_eq(month, 1) or
        al_num_eq(month, 3) or
        al_num_eq(month, 5) or
        al_num_eq(month, 7) or
        al_num_eq(month, 8) or
        al_num_eq(month, 10) or
        al_num_eq(month, 12)):
        return 31
    elif al_num_eq(month, 2):
        if al_truthy(acr_tls__leap_year(year)):
            return 29
        else:
            return 28
    else:
        return 30

# Count complete days before a month.
# local
def acr_tls__days_before_month(year: int, month: int, cur: int, days: int) -> int:
    if (cur >= month):
        return days
    else:
        return acr_tls__days_before_month(year, month, al_wrap((cur + 1)), al_wrap((days + acr_tls__month_days(year, cur))))

# Convert a validated UTC calendar tuple to Unix seconds.
# local
def acr_tls__calendar_to_epoch(year: int, month: int, day: int, hour: int, minute: int, second: int) -> int:
    if ((year < 1970) or
        (year > 9999) or
        (month < 1) or
        (month > 12) or
        (day < 1) or
        (day > acr_tls__month_days(year, month)) or
        (hour < 0) or
        (hour > 23) or
        (minute < 0) or
        (minute > 59) or
        (second < 0) or
        (second > 59)):
        return -1
    else:
        return al_wrap((al_wrap((al_wrap((acr_tls__days_before_year(year, 1970, 0) + al_wrap((acr_tls__days_before_month(year, month, 1, 0) + al_wrap((day - 1)))))) * 86400)) + al_wrap((al_wrap((hour * 3600)) + al_wrap((al_wrap((minute * 60)) + second))))))

# Decode canonical Zulu UTCTime or GeneralizedTime to Unix seconds, rejecting non-digit years.
# local
def acr_tls__x509_time(buf: str, tlv: list[int]) -> int:
    s = al_sub(buf, nth(1, tlv), nth(2, tlv))
    tag = nth(0, tlv)
    general = al_bool(al_num_eq(tag, 24))
    want = (15 if al_truthy(general) else 13)
    if ((not (al_truthy(general) or al_num_eq(tag, 23))) or
        (not al_num_eq(al_len(s), want)) or
        (not al_num_eq(al_at(s, al_wrap((want - 1))), 90))):
        return -1
    else:
        yy = acr_tls__decimal_2(s, 0)
        ylo = (acr_tls__decimal_2(s, 2) if al_truthy(general) else 0)
        if ((yy < 0) or (ylo < 0)):
            return -1
        else:
            year = (al_wrap((al_wrap((yy * 100)) + ylo)) if al_truthy(general) else (al_wrap((1900 + yy)) if (yy >= 50) else al_wrap((2000 + yy))))
            off = (4 if al_truthy(general) else 2)
            return acr_tls__calendar_to_epoch(year, acr_tls__decimal_2(s, off), acr_tls__decimal_2(s, al_wrap((off + 2))), acr_tls__decimal_2(s, al_wrap((off + 4))), acr_tls__decimal_2(s, al_wrap((off + 6))), acr_tls__decimal_2(s, al_wrap((off + 8))))

# Extract the first commonName value from a Name.
# local
def acr_tls__x509_name_cn(buf: str, name: list[int], off: int) -> str:
    if (off >= nth(2, name)):
        return ""
    else:
        setv = acr_tls__der_read_tlv(buf, off, nth(2, name))
        if ((setv is None) or (not al_num_eq(nth(0, setv), 49))):
            return ""
        else:
            seq = acr_tls__der_read_tlv(buf, nth(1, setv), nth(2, setv))
            if ((seq is None) or (not al_num_eq(nth(0, seq), 48))):
                return acr_tls__x509_name_cn(buf, name, nth(3, setv))
            else:
                oid = acr_tls__der_read_tlv(buf, nth(1, seq), nth(2, seq))
                val = (None if (oid is None) else acr_tls__der_read_tlv(buf, nth(3, oid), nth(2, seq)))
                if ((not (oid is None)) and
                    (not (val is None)) and
                    al_truthy(acr_tls__der_oid_equal(buf, oid, (bytes_byte(85) + bytes_byte(4) + bytes_byte(3))))):
                    return al_sub(buf, nth(1, val), nth(2, val))
                else:
                    return acr_tls__x509_name_cn(buf, name, nth(3, setv))

# Default extension state: DNS/IP SANs, SAN-presence, CA, pathLen, KU, keyCertSign, digitalSignature,
# EKU serverAuth and EKU clientAuth (an absent EKU permits every purpose).
# local
def acr_tls__x509_extension_defaults() -> AcrTls__X509Extensions:
    return acr_tls__make_x509extensions(None, None, None, None, -1, None, None, None, True, True)

# Decode dNSName and IPv4/IPv6 iPAddress GeneralNames into typed lists, or nil on malformed SAN DER.
# local
def acr_tls__x509_san_loop(buf: str, off: int, end: int, dns_acc: list[str], ip_acc: list[str]) -> tuple[list[str], list[str]] | None:
    if al_num_eq(off, end):
        return cons(reverse(dns_acc), reverse(ip_acc))
    else:
        name = acr_tls__der_read_tlv(buf, off, end)
        if (name is None):
            return None
        elif al_num_eq(nth(0, name), 130):
            return acr_tls__x509_san_loop(buf, nth(3, name), end, cons(al_sub(buf, nth(1, name), nth(2, name)), dns_acc), ip_acc)
        elif al_num_eq(nth(0, name), 135):
            n = al_wrap((nth(2, name) - nth(1, name)))
            if al_num_eq(n, 4):
                return acr_tls__x509_san_loop(buf, nth(3, name), end, dns_acc, cons(
                    (str(al_at(buf, nth(1, name))) + "." + str(al_at(buf, al_wrap((nth(1, name) + 1)))) + "." + str(al_at(buf, al_wrap((nth(1, name) + 2)))) + "." + str(al_at(buf, al_wrap((nth(1, name) + 3))))),
                    ip_acc
                ))
            elif al_num_eq(n, 16):
                return acr_tls__x509_san_loop(buf, nth(3, name), end, dns_acc, cons(acr_tls__format_ipv6_hex(al_sub(buf, nth(1, name), nth(2, name)), 0, None), ip_acc))
            else:
                return None
        else:
            return acr_tls__x509_san_loop(buf, nth(3, name), end, dns_acc, ip_acc)

# Validate X.690 DER OID value octets: non-empty, terminated, no leading 0x80 subidentifier padding.
# local
def acr_tls__der_oid_valid_loop(buf: str, off: int, end: int, at_start: bool) -> bool:
    if (off >= end):
        return at_start
    else:
        b = al_at(buf, off)
        if (al_truthy(at_start) and al_num_eq(b, 128)):
            return None
        elif (b >= 128):
            return acr_tls__der_oid_valid_loop(buf, al_wrap((off + 1)), end, None)
        else:
            return acr_tls__der_oid_valid_loop(buf, al_wrap((off + 1)), end, True)

# Validate all EKU OID TLVs in a SEQUENCE and return (cons has-server-auth has-client-auth), where
# anyExtendedKeyUsage grants both, or nil on malformed DER.
# local
def acr_tls__x509_eku_walk(buf: str, off: int, end: int, server: bool, client: bool) -> tuple[bool, bool] | None:
    if (off >= end):
        return cons(server, client)
    else:
        tlv = acr_tls__der_read_tlv(buf, off, end)
        if ((tlv is None) or
            (not al_num_eq(nth(0, tlv), 6)) or
            (nth(1, tlv) >= nth(2, tlv)) or
            (not al_truthy(acr_tls__der_oid_valid_loop(buf, nth(1, tlv), nth(2, tlv), True)))):
            return None
        else:
            ov = al_sub(buf, nth(1, tlv), nth(2, tlv))
            kp = (bytes_byte(43) + bytes_byte(6) + bytes_byte(1) + bytes_byte(5) + bytes_byte(5) + bytes_byte(7) + bytes_byte(3))
            any = al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(37) + bytes_byte(0)))
            return acr_tls__x509_eku_walk(buf, nth(3, tlv), end, (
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
def acr_tls__x509_apply_extension(buf: str, ext: list[int], state: AcrTls__X509Extensions) -> AcrTls__X509Extensions | None:
    oid = acr_tls__der_read_tlv(buf, nth(1, ext), nth(2, ext))
    next0 = (None if (oid is None) else acr_tls__der_read_tlv(buf, nth(3, oid), nth(2, ext)))
    critical = (al_bool((not (next0 is None))) and al_bool(al_num_eq(nth(0, next0), 1)))
    value = (acr_tls__der_read_tlv(buf, nth(3, next0), nth(2, ext)) if al_truthy(critical) else next0)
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
            seq = acr_tls__der_read_tlv(buf, inner_start, inner_end)
            if ((seq is None) or (not al_num_eq(nth(0, seq), 48)) or (not al_num_eq(nth(3, seq), inner_end))):
                return None
            else:
                parsed = acr_tls__x509_san_loop(buf, nth(1, seq), nth(2, seq), None, None)
                if (parsed is None):
                    return None
                else:
                    return acr_tls__make_x509extensions(
                        head(parsed),
                        tail(parsed),
                        True,
                        acr_tls__x509extensions_is_ca(state),
                        acr_tls__x509extensions_path_len(state),
                        acr_tls__x509extensions_key_usage_present(state),
                        acr_tls__x509extensions_key_cert_sign(state),
                        acr_tls__x509extensions_digital_signature(state),
                        acr_tls__x509extensions_eku_server_auth(state),
                        acr_tls__x509extensions_eku_client_auth(state)
                    )
        elif al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(19))):
            return acr_tls__x509_parse_basic_constraints(buf, inner_start, inner_end, state)
        elif al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(30))):
            return None
        elif al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(15))):
            bits = acr_tls__der_read_tlv(buf, inner_start, inner_end)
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
                    return acr_tls__make_x509extensions(
                        acr_tls__x509extensions_san_dns_names(state),
                        acr_tls__x509extensions_san_ip_names(state),
                        acr_tls__x509extensions_san_present(state),
                        acr_tls__x509extensions_is_ca(state),
                        acr_tls__x509extensions_path_len(state),
                        True,
                        al_bool((not al_num_eq((b0 & 4), 0))),
                        al_bool((not al_num_eq((b0 & 128), 0))),
                        acr_tls__x509extensions_eku_server_auth(state),
                        acr_tls__x509extensions_eku_client_auth(state)
                    )
        elif al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(37))):
            seq = acr_tls__der_read_tlv(buf, inner_start, inner_end)
            if ((seq is None) or
                (not al_num_eq(nth(0, seq), 48)) or
                (not al_num_eq(nth(3, seq), inner_end)) or
                (nth(1, seq) >= nth(2, seq))):
                return None
            else:
                ek = acr_tls__x509_eku_walk(buf, nth(1, seq), nth(2, seq), None, None)
                if (ek is None):
                    return None
                else:
                    return acr_tls__make_x509extensions(
                        acr_tls__x509extensions_san_dns_names(state),
                        acr_tls__x509extensions_san_ip_names(state),
                        acr_tls__x509extensions_san_present(state),
                        acr_tls__x509extensions_is_ca(state),
                        acr_tls__x509extensions_path_len(state),
                        acr_tls__x509extensions_key_usage_present(state),
                        acr_tls__x509extensions_key_cert_sign(state),
                        acr_tls__x509extensions_digital_signature(state),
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
def acr_tls__x509_parse_basic_constraints(buf: str, start: int, end: int, state: AcrTls__X509Extensions) -> AcrTls__X509Extensions | None:
    seq = acr_tls__der_read_tlv(buf, start, end)
    if ((seq is None) or (not al_num_eq(nth(0, seq), 48)) or (not al_num_eq(nth(3, seq), end))):
        return None
    else:
        cend = nth(2, seq)
        first = (None if al_num_eq(nth(1, seq), cend) else acr_tls__der_read_tlv(buf, nth(1, seq), cend))
        bool_p = (al_bool((not (first is None))) and al_bool(al_num_eq(nth(0, first), 1)))
        bval = (
            al_at(buf, nth(1, first))
            if (al_truthy(bool_p) and al_num_eq(al_wrap((nth(2, first) - nth(1, first))), 1))
            else -1
        )
        poff = (nth(3, first) if al_truthy(bool_p) else nth(1, seq))
        pt = (None if al_num_eq(poff, cend) else acr_tls__der_read_tlv(buf, poff, cend))
        pv = (-1 if (pt is None) else acr_tls__der_unsigned_value(buf, pt))
        if (((first is None) and (not al_num_eq(nth(1, seq), cend))) or
            (al_truthy(bool_p) and (not al_num_eq(bval, 0)) and (not al_num_eq(bval, 255))) or
            ((pt is None) and (not al_num_eq(poff, cend))) or
            ((not (pt is None)) and ((pv is None) or (not al_num_eq(nth(3, pt), cend))))):
            return None
        else:
            return acr_tls__make_x509extensions(
                acr_tls__x509extensions_san_dns_names(state),
                acr_tls__x509extensions_san_ip_names(state),
                acr_tls__x509extensions_san_present(state),
                al_bool(al_num_eq(bval, 255)),
                (-1 if (pt is None) else al_int(pv)),
                acr_tls__x509extensions_key_usage_present(state),
                acr_tls__x509extensions_key_cert_sign(state),
                acr_tls__x509extensions_digital_signature(state),
                acr_tls__x509extensions_eku_server_auth(state),
                acr_tls__x509extensions_eku_client_auth(state)
            )

# Walk the Extensions SEQUENCE and reject duplicates.
# local
def acr_tls__x509_extensions_loop(buf: str, off: int, end: int, seen: dict[str, bool], state: AcrTls__X509Extensions) -> AcrTls__X509Extensions | None:
    if al_num_eq(off, end):
        return state
    else:
        ext = acr_tls__der_read_tlv(buf, off, end)
        if ((ext is None) or (not al_num_eq(nth(0, ext), 48))):
            return None
        else:
            oid = acr_tls__der_read_tlv(buf, nth(1, ext), nth(2, ext))
            if (oid is None):
                return None
            else:
                ov = al_sub(buf, nth(1, oid), nth(2, oid))
                if (ov in seen):
                    return None
                else:
                    next = acr_tls__x509_apply_extension(buf, ext, state)
                    if (next is None):
                        return None
                    else:
                        return acr_tls__x509_extensions_loop(buf, nth(3, ext), end, map_put(seen, ov, True), next)

# Decode the optional v3 Extensions wrapper.
# local
def acr_tls__x509_parse_extensions(buf: str, off: int, end: int) -> AcrTls__X509Extensions | None:
    if al_num_eq(off, end):
        return acr_tls__x509_extension_defaults()
    else:
        wrap = acr_tls__der_read_tlv(buf, off, end)
        if ((wrap is None) or (not al_num_eq(nth(0, wrap), 163)) or (not al_num_eq(nth(3, wrap), end))):
            return None
        else:
            seq = acr_tls__der_read_tlv(buf, nth(1, wrap), nth(2, wrap))
            if ((seq is None) or
                (not al_num_eq(nth(0, seq), 48)) or
                (not al_num_eq(nth(3, seq), nth(2, wrap)))):
                return None
            else:
                return acr_tls__x509_extensions_loop(buf, nth(1, seq), nth(2, seq), {}, acr_tls__x509_extension_defaults())

# Parse the X.509 fields needed for TLS authentication and path validation.
# local
def acr_tls__x509_parse_certificate(der: str) -> AcrTls__X509Certificate | None:
    cert = acr_tls__der_read_tlv(der, 0, al_len(der))
    if ((cert is None) or
        (not al_num_eq(nth(0, cert), 48)) or
        (not al_num_eq(nth(3, cert), al_len(der)))):
        return None
    else:
        tbs = acr_tls__der_read_tlv(der, nth(1, cert), nth(2, cert))
        outer_alg = (None if (tbs is None) else acr_tls__der_read_tlv(der, nth(3, tbs), nth(2, cert)))
        sigbits = (None if (outer_alg is None) else acr_tls__der_read_tlv(der, nth(3, outer_alg), nth(2, cert)))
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
            first = acr_tls__der_read_tlv(der, nth(1, tbs), nth(2, tbs))
            base = (nth(3, first) if ((not (first is None)) and al_num_eq(nth(0, first), 160)) else nth(1, tbs))
            serial = acr_tls__der_read_tlv(der, base, nth(2, tbs))
            inner_alg = (None if (serial is None) else acr_tls__der_read_tlv(der, nth(3, serial), nth(2, tbs)))
            issuer = (None if (inner_alg is None) else acr_tls__der_read_tlv(der, nth(3, inner_alg), nth(2, tbs)))
            validity = (None if (issuer is None) else acr_tls__der_read_tlv(der, nth(3, issuer), nth(2, tbs)))
            subject = (None if (validity is None) else acr_tls__der_read_tlv(der, nth(3, validity), nth(2, tbs)))
            spki = (None if (subject is None) else acr_tls__der_read_tlv(der, nth(3, subject), nth(2, tbs)))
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
                nb = acr_tls__der_read_tlv(der, nth(1, validity), nth(2, validity))
                na = (None if (nb is None) else acr_tls__der_read_tlv(der, nth(3, nb), nth(2, validity)))
                key = acr_tls__x509_parse_spki(der, spki)
                ext = acr_tls__x509_parse_extensions(der, nth(3, spki), nth(2, tbs))
                kind = acr_tls__x509_signature_kind(der, outer_alg)
                nb_sec = (-1 if (nb is None) else acr_tls__x509_time(der, nb))
                na_sec = (-1 if (na is None) else acr_tls__x509_time(der, na))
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
                    return acr_tls__make_x509certificate(
                        der,
                        al_sub(der, nth(1, cert), nth(3, tbs)),
                        kind,
                        al_sub(der, al_wrap((nth(1, sigbits) + 1)), nth(2, sigbits)),
                        al_sub(der, nth(3, inner_alg), nth(3, issuer)),
                        al_sub(der, nth(3, validity), nth(3, subject)),
                        nb_sec,
                        na_sec,
                        acr_tls__x509_name_cn(der, subject, nth(1, subject)),
                        acr_tls__x509extensions_san_dns_names(ext),
                        acr_tls__x509extensions_san_ip_names(ext),
                        acr_tls__x509extensions_san_present(ext),
                        acr_tls__x509extensions_is_ca(ext),
                        acr_tls__x509extensions_path_len(ext),
                        acr_tls__x509extensions_key_usage_present(ext),
                        acr_tls__x509extensions_key_cert_sign(ext),
                        acr_tls__x509extensions_digital_signature(ext),
                        acr_tls__x509extensions_eku_server_auth(ext),
                        key,
                        acr_tls__x509extensions_eku_client_auth(ext)
                    )

# Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo.
# local
def acr_tls__tls_extract_cert_ed25519_pub(cert_der: str) -> str | None:
    n = al_len(cert_der)
    c_tlv = acr_tls__der_read_tlv(cert_der, 0, n)
    if ((c_tlv is None) or (not al_num_eq(nth(0, c_tlv), 48)) or (not al_num_eq(nth(3, c_tlv), n))):
        return None
    else:
        tbs = acr_tls__der_read_tlv(cert_der, nth(1, c_tlv), nth(2, c_tlv))
        if ((tbs is None) or (not al_num_eq(nth(0, tbs), 48))):
            return None
        else:
            tstart = nth(1, tbs)
            tend = nth(2, tbs)
            first = acr_tls__der_read_tlv(cert_der, tstart, tend)
            if (first is None):
                return None
            else:
                after_ver = (nth(3, first) if al_num_eq(nth(0, first), 160) else tstart)
                spki_off = acr_tls__der_skip_n(cert_der, after_ver, tend, 5)
                if (spki_off < 0):
                    return None
                else:
                    spki = acr_tls__der_read_tlv(cert_der, spki_off, tend)
                    if ((spki is None) or (not al_num_eq(nth(0, spki), 48))):
                        return None
                    else:
                        alg = acr_tls__der_read_tlv(cert_der, nth(1, spki), nth(2, spki))
                        bs = (None if (alg is None) else acr_tls__der_read_tlv(cert_der, nth(3, alg), nth(2, spki)))
                        if ((alg is None) or
                            (not al_num_eq(nth(0, alg), 48)) or
                            (bs is None) or
                            (not al_num_eq(nth(0, bs), 3))):
                            return None
                        else:
                            oid_tlv = acr_tls__der_read_tlv(cert_der, nth(1, alg), nth(2, alg))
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
def acr_tls__acr_tls_cert_pubkey(cert_der: str) -> str | None:
    return acr_tls__tls_extract_cert_ed25519_pub(cert_der)

# Parse a decimal integer beginning at off, stopping at the first nondigit.
# local
def acr_tls__decimal_at(s: str, off: int, v: int) -> int:
    if (off >= al_len(s)):
        return v
    else:
        c = al_at(s, off)
        if ((c >= 48) and (c <= 57)):
            return acr_tls__decimal_at(s, al_wrap((off + 1)), al_wrap((al_wrap((v * 10)) + al_wrap((c - 48)))))
        else:
            return v

# Obtain current Unix epoch seconds: combines /proc/stat btime + /proc/uptime and refines with
# /sys/class/rtc/rtc0/since_epoch when present and within 2s (eliminating floor(btime)+floor(uptime)
# 0..1.99s truncation lag without trusting an unsynced or local-time hardware RTC).
# local
# !caps: !fs-ro
def acr_tls__x509_now_seconds() -> int:
    stat = read_file("/proc/stat")
    at = string_find(stat, "btime ", 0)
    uptime = read_file("/proc/uptime")
    proc_now = (
        -1
        if (at < 0)
        else al_wrap((acr_tls__decimal_at(stat, al_wrap((at + 6)), 0) + acr_tls__decimal_at(uptime, 0, 0)))
    )
    if ((proc_now < 0) or (sys_stat("/sys/class/rtc/rtc0/since_epoch") is None)):
        return proc_now
    else:
        rtc_s = read_file("/sys/class/rtc/rtc0/since_epoch")
        if ((al_len(rtc_s) > 0) and (al_at(rtc_s, 0) >= 48) and (al_at(rtc_s, 0) <= 57)):
            rtc = acr_tls__decimal_at(rtc_s, 0, 0)
            if ((rtc >= proc_now) and (al_wrap((rtc - proc_now)) <= 2)):
                return rtc
            else:
                return proc_now
        else:
            return proc_now

# Verify one certificate signature with the issuer public key.
# local
def acr_tls__x509_verify_signature(cert: AcrTls__X509Certificate, issuer: AcrTls__X509Certificate) -> bool:
    key = acr_tls__x509certificate_public_key(issuer)
    kind = acr_tls__x509certificate_sig_alg(cert)
    msg = acr_tls__x509certificate_tbs(cert)
    sig = acr_tls__x509certificate_signature(cert)
    if (al_eq(kind, sym("ed25519")) and al_eq(acr_tls__x509publickey_kind(key), sym("ed25519"))):
        return acr_tls__ed25519_verify(acr_tls__x509publickey_key(key), msg, sig)
    elif (al_eq(kind, sym("ecdsa-sha256")) and al_eq(acr_tls__x509publickey_kind(key), sym("p256"))):
        return acr_tls__ecdsa_p256_verify(acr_tls__x509publickey_key(key), msg, sig)
    elif (al_eq(kind, sym("rsa-sha256")) and al_eq(acr_tls__x509publickey_kind(key), sym("rsa"))):
        return acr_tls__rsa_pkcs1_sha256_verify(acr_tls__x509publickey_key(key), acr_tls__x509publickey_exponent(key), msg, sig)
    elif (al_eq(kind, sym("rsa-pss-sha256")) and al_eq(acr_tls__x509publickey_kind(key), sym("rsa"))):
        return acr_tls__rsa_pss_sha256_verify(acr_tls__x509publickey_key(key), acr_tls__x509publickey_exponent(key), msg, sig)
    else:
        return None

# Whole seconds the true time may exceed x509-now-seconds: that clock is floor(btime) + floor(uptime), trailing
# true time by under 2 s, so a certificate whose notBefore is the next second may already be valid.
# local
def acr_tls__x509_clock_slack() -> int:
    return 1

# Return t if cert's validity period can contain the true time, which lies in [now, now + 2) seconds: a
# certificate issued within the last 2 s is never read as not yet valid (notAfter keeps the lower bound).
# local
def acr_tls__x509_time_valid(cert: AcrTls__X509Certificate, now: int) -> bool:
    return (
        al_bool((al_wrap((now + acr_tls__x509_clock_slack())) >= acr_tls__x509certificate_not_before(cert))) and
        al_bool((now <= acr_tls__x509certificate_not_after(cert)))
    )

# Require current validity and CA/keyCertSign constraints for an issuing certificate.
# local
def acr_tls__x509_issuer_valid(cert: AcrTls__X509Certificate, now: int) -> bool:
    return (
        (
            (
                True
                if (not al_truthy(acr_tls__x509certificate_key_usage_present(cert)))
                else acr_tls__x509certificate_key_cert_sign(cert)
            )
            if al_truthy(acr_tls__x509certificate_is_ca(cert))
            else None
        )
        if al_truthy(acr_tls__x509_time_valid(cert, now))
        else None
    )

# Outcome of one path search: ok when a trusted path was found, budget the signature-verification
# allowance left, so an exhaustive search can never cost more checks than it started with.
@dataclass(frozen=True)
class AcrTls__X509PathRes:
    ok: bool
    budget: int

# Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
# Colliding CA candidates would otherwise make path building factorial in the chain length.
# local
def acr_tls__x509_max_sig_checks() -> int:
    return 100

# Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
# local
def acr_tls__x509_issuer_eligible(cert: AcrTls__X509Certificate, issuer: AcrTls__X509Certificate, now: int, ca_below: int) -> bool:
    return (
        (
            (
                al_bool((acr_tls__x509certificate_path_len(issuer) < 0)) or
                al_bool((ca_below <= acr_tls__x509certificate_path_len(issuer)))
            )
            if al_truthy(acr_tls__x509_issuer_valid(issuer, now))
            else None
        )
        if al_equal(acr_tls__x509certificate_issuer(cert), acr_tls__x509certificate_subject(issuer))
        else None
    )

# EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
# local
def acr_tls__x509_eku_permits(cert: AcrTls__X509Certificate, client_auth: bool) -> bool:
    if al_truthy(client_auth):
        return acr_tls__x509certificate_eku_client_auth(cert)
    else:
        return acr_tls__x509certificate_eku_server_auth(cert)

# Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
# enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
# local
def acr_tls__x509_try_roots(cert: AcrTls__X509Certificate, roots: list[AcrTls__X509Certificate], now: int, ca_below: int, client_auth: bool, budget: int) -> AcrTls__X509PathRes:
    if (roots is None):
        return acr_tls__make_x509pathres(None, budget)
    elif (budget <= 0):
        return acr_tls__make_x509pathres(None, 0)
    elif ((not al_truthy(acr_tls__x509_eku_permits(head(roots), client_auth))) or
        (not al_truthy(acr_tls__x509_issuer_eligible(cert, head(roots), now, ca_below)))):
        return acr_tls__x509_try_roots(cert, tail(roots), now, ca_below, client_auth, budget)
    elif al_truthy(acr_tls__x509_verify_signature(cert, head(roots))):
        return acr_tls__make_x509pathres(True, al_wrap((budget - 1)))
    else:
        return acr_tls__x509_try_roots(cert, tail(roots), now, ca_below, client_auth, al_wrap((budget - 1)))

# Drop every intermediate whose DER equals used, so a path never revisits a certificate.
# local
def acr_tls__x509_without(certs: list[AcrTls__X509Certificate], used: AcrTls__X509Certificate, acc: list[AcrTls__X509Certificate]) -> list[AcrTls__X509Certificate]:
    if (certs is None):
        return reverse(acc)
    elif al_equal(acr_tls__x509certificate_der(head(certs)), acr_tls__x509certificate_der(used)):
        return acr_tls__x509_without(tail(certs), used, acc)
    else:
        return acr_tls__x509_without(tail(certs), used, cons(head(certs), acc))

# Try every matching intermediate candidate in cands and continue path building toward roots; each
# intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
# from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
# is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
# rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
# or renewed intermediate sharing a subject and key with a rejected one is still tried.
# local
def acr_tls__x509_try_intermediates(cert: AcrTls__X509Certificate, cands: list[AcrTls__X509Certificate], all_inter: list[AcrTls__X509Certificate], roots: list[AcrTls__X509Certificate], now: int, ca_below: int, depth: int, client_auth: bool, budget: int) -> AcrTls__X509PathRes:
    if (cands is None):
        return acr_tls__make_x509pathres(None, budget)
    elif (budget <= 0):
        return acr_tls__make_x509pathres(None, 0)
    else:
        cand = head(cands)
        if ((not al_truthy(acr_tls__x509_eku_permits(cand, client_auth))) or
            (not al_truthy(acr_tls__x509_issuer_eligible(cert, cand, now, ca_below)))):
            return acr_tls__x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, budget)
        elif (not al_truthy(acr_tls__x509_verify_signature(cert, cand))):
            return acr_tls__x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, al_wrap((budget - 1)))
        else:
            deeper = acr_tls__x509_validate_path_loop(cand, acr_tls__x509_without(all_inter, cand, None), roots, now, al_wrap((ca_below + 1)), al_wrap((depth + 1)), client_auth, al_wrap((budget - 1)))
            if al_truthy(acr_tls__x509pathres_ok(deeper)):
                return deeper
            else:
                return acr_tls__x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, acr_tls__x509pathres_budget(deeper))

# Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
# constraints, bounded by the depth limit and the shared signature-verification budget.
# local
def acr_tls__x509_validate_path_loop(cert: AcrTls__X509Certificate, intermediates: list[AcrTls__X509Certificate], roots: list[AcrTls__X509Certificate], now: int, ca_below: int, depth: int, client_auth: bool, budget: int) -> AcrTls__X509PathRes:
    if ((depth > 16) or (budget <= 0)):
        return acr_tls__make_x509pathres(None, (0 if (budget <= 0) else budget))
    else:
        r = acr_tls__x509_try_roots(cert, roots, now, ca_below, client_auth, budget)
        if al_truthy(acr_tls__x509pathres_ok(r)):
            return r
        else:
            return acr_tls__x509_try_intermediates(cert, intermediates, intermediates, roots, now, ca_below, depth, client_auth, acr_tls__x509pathres_budget(r))

# Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
# local
def acr_tls__x509_leaf_usage_ok(cert: AcrTls__X509Certificate, client_auth: bool) -> bool:
    return (
        acr_tls__x509_eku_permits(cert, client_auth)
        if al_truthy((
            True
            if (not al_truthy(acr_tls__x509certificate_key_usage_present(cert)))
            else acr_tls__x509certificate_digital_signature(cert)
        ))
        else None
    )

# Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
# spending at most x509-max-sig-checks signature verifications on the whole search.
# local
def acr_tls__x509_validate_chain(chain: list[AcrTls__X509Certificate], roots: list[AcrTls__X509Certificate], hostname: str, now: int) -> bool:
    return (
        (
            (
                (
                    (
                        lambda leaf:
                            (
                                (
                                    (
                                        acr_tls__x509pathres_ok(acr_tls__x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, None, acr_tls__x509_max_sig_checks()))
                                        if al_truthy(acr_tls__x509_endpoint_match(hostname, acr_tls__x509certificate_san_dns_names(leaf), acr_tls__x509certificate_san_ip_names(leaf), acr_tls__x509certificate_common_name(leaf), acr_tls__x509certificate_san_present(leaf)))
                                        else None
                                    )
                                    if al_truthy(acr_tls__x509_leaf_usage_ok(leaf, None))
                                    else None
                                )
                                if al_truthy(acr_tls__x509_time_valid(leaf, now))
                                else None
                            )
                    )(head(chain))
                    if (al_len(chain) <= acr_tls__tls_max_peer_chain())
                    else None
                )
                if (now >= 0)
                else None
            )
            if (not (roots is None))
            else None
        )
        if (not (chain is None))
        else None
    )

# Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
# and a path to one client trust anchor whose intermediates also permit clientAuth.
# local
def acr_tls__x509_validate_client_chain(chain: list[AcrTls__X509Certificate], roots: list[AcrTls__X509Certificate], now: int) -> bool:
    return (
        (
            (
                (
                    (
                        lambda leaf:
                            (
                                (
                                    acr_tls__x509pathres_ok(acr_tls__x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, True, acr_tls__x509_max_sig_checks()))
                                    if al_truthy(acr_tls__x509_leaf_usage_ok(leaf, True))
                                    else None
                                )
                                if al_truthy(acr_tls__x509_time_valid(leaf, now))
                                else None
                            )
                    )(head(chain))
                    if (al_len(chain) <= acr_tls__tls_max_peer_chain())
                    else None
                )
                if (now >= 0)
                else None
            )
            if (not (roots is None))
            else None
        )
        if (not (chain is None))
        else None
    )

# Parse all certificates in a DER list, failing closed if any is malformed.
# local
def acr_tls__x509_parse_list(ders: list[str], acc: list[AcrTls__X509Certificate]) -> list[AcrTls__X509Certificate] | None:
    if (ders is None):
        return reverse(acc)
    else:
        cert = acr_tls__x509_parse_certificate(head(ders))
        if (cert is None):
            return None
        else:
            return acr_tls__x509_parse_list(tail(ders), cons(cert, acc))

# Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms.
# local
def acr_tls__x509_parse_roots(ders: list[str], acc: list[AcrTls__X509Certificate]) -> list[AcrTls__X509Certificate]:
    if (ders is None):
        return reverse(acc)
    else:
        cert = acr_tls__x509_parse_certificate(head(ders))
        return acr_tls__x509_parse_roots(tail(ders), (acc if (cert is None) else cons(cert, acc)))

# Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path.
# local
# !caps: !fs-ro
def acr_tls__x509_load_ca_argument(pem_or_path: str) -> str:
    if al_num_eq(al_len(pem_or_path), 0):
        return ""
    elif (string_find(pem_or_path, "-----BEGIN CERTIFICATE-----", 0) >= 0):
        return pem_or_path
    else:
        return read_file(pem_or_path)

# Check each CertificateEntry length without treating the chain as PKI trust. This client requests
# no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
# local
def acr_tls__tls_cert_entries_ok(msg: str, i: int, end: int) -> bool:
    if al_num_eq(i, end):
        return True
    elif (al_wrap((i + 5)) > end):
        return None
    else:
        n = acr_tls__u24_be_at(msg, i)
        ext = al_wrap((al_wrap((i + 3)) + n))
        off = al_wrap((ext + 2))
        return (
            (
                (
                    acr_tls__tls_cert_entries_ok(msg, off, end)
                    if al_num_eq(acr_tls__u16_be_at(msg, ext), 0)
                    else None
                )
                if (off <= end)
                else None
            )
            if (n > 0)
            else None
        )

# Extract leaf DER only from a well-framed server Certificate with an empty request context.
# local
def acr_tls__tls_extract_leaf_cert(msg: str) -> str | None:
    n = al_len(msg)
    if ((n >= 14) and
        al_num_eq(al_at(msg, 4), 0) and
        al_num_eq(acr_tls__u24_be_at(msg, 5), al_wrap((n - 8))) and
        al_truthy(acr_tls__tls_cert_entries_ok(msg, 8, n))):
        return al_sub(msg, 11, al_wrap((11 + acr_tls__u24_be_at(msg, 8))))
    else:
        return None

# Collect every DER certificate from a validated TLS Certificate list.
# local
def acr_tls__tls_cert_list_loop(msg: str, i: int, end: int, acc: list[str]) -> list[str]:
    if al_num_eq(i, end):
        return reverse(acc)
    else:
        n = acr_tls__u24_be_at(msg, i)
        cert_end = al_wrap((al_wrap((i + 3)) + n))
        next = al_wrap((al_wrap((cert_end + 2)) + acr_tls__u16_be_at(msg, cert_end)))
        return acr_tls__tls_cert_list_loop(msg, next, end, cons(al_sub(msg, al_wrap((i + 3)), cert_end), acc))

# Extract a complete, nonempty DER chain from a framed TLS Certificate message.
# local
def acr_tls__tls_extract_cert_chain(msg: str) -> list[str] | None:
    n = al_len(msg)
    if ((n >= 14) and
        al_num_eq(al_at(msg, 4), 0) and
        al_num_eq(acr_tls__u24_be_at(msg, 5), al_wrap((n - 8))) and
        al_truthy(acr_tls__tls_cert_entries_ok(msg, 8, n))):
        out = acr_tls__tls_cert_list_loop(msg, 8, n, None)
        if (out is None):
            return None
        else:
            return out
    else:
        return None

# Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash.
# local
def acr_tls__tls_cv_context(th_hash: str, client: bool) -> str:
    return ("                                                                " + (
        "TLS 1.3, client CertificateVerify"
        if al_truthy(client)
        else "TLS 1.3, server CertificateVerify"
    ) + bytes_byte(0) + th_hash)

# Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
# context when client is true (mTLS) and the server context otherwise.
# local
def acr_tls__tls_verify_cv(msg: str, cert_pub: AcrTls__X509PublicKey, transcript: str, client: bool) -> bool:
    if (al_len(msg) < 8):
        return None
    else:
        scheme = acr_tls__u16_be_at(msg, 4)
        sig_len = acr_tls__u16_be_at(msg, 6)
        if (not al_num_eq(al_len(msg), al_wrap((8 + sig_len)))):
            return None
        else:
            sig = al_sub(msg, 8, al_wrap((8 + sig_len)))
            ctx = acr_tls__tls_cv_context(sha256(transcript), client)
            if (al_num_eq(scheme, 2055) and
                al_eq(acr_tls__x509publickey_kind(cert_pub), sym("ed25519")) and
                al_num_eq(sig_len, 64)):
                return acr_tls__ed25519_verify(acr_tls__x509publickey_key(cert_pub), ctx, sig)
            elif (al_num_eq(scheme, 1027) and al_eq(acr_tls__x509publickey_kind(cert_pub), sym("p256"))):
                return acr_tls__ecdsa_p256_verify(acr_tls__x509publickey_key(cert_pub), ctx, sig)
            elif (al_num_eq(scheme, 2052) and al_eq(acr_tls__x509publickey_kind(cert_pub), sym("rsa"))):
                return acr_tls__rsa_pss_sha256_verify(acr_tls__x509publickey_key(cert_pub), acr_tls__x509publickey_exponent(cert_pub), ctx, sig)
            else:
                return None

# Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
# in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
# Each complete message is hashed once, regardless of where records split or coalesce it.
# Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
# alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
# and peer the server leaf DER.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_client_flight(fd: int, hk: dict[str, str], tr: str, cfg: AcrTls__TLSClientCfg, deadline: int, expected: int, seq: AcrTls__Word64, buf: str, pub: AcrTls__X509PublicKey, cipher: int, alpn: str, creq: str, peer: str) -> AcrTls__TLSConnection | None:
    allow_ccs = (
        al_bool(al_num_eq(expected, 8)) and
        (
            al_bool(al_num_eq(acr_tls__word64_hi(seq), 0)) and
            (al_bool(al_num_eq(acr_tls__word64_lo(seq), 0)) and al_equal(buf, ""))
        )
    )
    part = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allow_ccs)
    if (part is None):
        return acr_tls__tls_abort(fd)
    else:
        msg = al_at(part, 0)
        rest = al_at(part, 1)
        next = al_at(part, 2)
        if al_num_eq(expected, 8):
            ext = acr_tls__tls_ext_at(msg, 4)
            sel = (None if (ext is None) else acr_tls__tls_ee_alpn(ext, acr_tls__tlsclientcfg_alpn(cfg)))
            if (sel is None):
                return acr_tls__tls_abort(fd)
            else:
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 1311, next, rest, pub, cipher, sel, creq, peer)
        elif al_num_eq(al_at(msg, 0), 13):
            algs = acr_tls__tls_parse_cert_request(msg)
            if (algs is None):
                return acr_tls__tls_abort(fd)
            else:
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 11, next, rest, pub, cipher, alpn, algs, peer)
        elif al_num_eq(al_at(msg, 0), 11):
            require_ca = acr_tls__tlsclientcfg_require_ca(cfg)
            pin = acr_tls__tlsclientcfg_pin(cfg)
            ders0 = acr_tls__tls_extract_cert_chain(msg)
            ders = (None if ((ders0 is None) or (al_len(ders0) > acr_tls__tls_max_peer_chain())) else ders0)
            ed_key = (None if (ders is None) else acr_tls__tls_extract_cert_ed25519_pub(head(ders)))
            fast_key = (None if (ed_key is None) else acr_tls__make_x509publickey(sym("ed25519"), ed_key, 0))
            chain = (
                (None if (ders is None) else acr_tls__x509_parse_list(ders, None))
                if (al_truthy(require_ca) or (fast_key is None))
                else None
            )
            leaf = (None if (chain is None) else head(chain))
            key = (
                (None if (leaf is None) else acr_tls__x509certificate_public_key(leaf))
                if (fast_key is None)
                else fast_key
            )
            roots = (
                None
                if (not al_truthy(require_ca))
                else acr_tls__x509_parse_roots(acr_tls__acr_tls_parse_pem(acr_tls__tlsclientcfg_ca_pem(cfg)), None)
            )
            trusted = (
                True
                if (not al_truthy(require_ca))
                else (
                    acr_tls__x509_validate_chain(chain, roots, acr_tls__tlsclientcfg_sni(cfg), acr_tls__x509_now_seconds())
                    if (not (roots is None))
                    else None
                )
            )
            pinned = (
                True
                if al_equal(pin, "")
                else (
                    (
                        acr_tls__bytes_ct_eq(acr_tls__x509publickey_key(key), pin)
                        if al_eq(acr_tls__x509publickey_kind(key), sym("ed25519"))
                        else None
                    )
                    if (not (key is None))
                    else None
                )
            )
            if ((key is None) or (not al_truthy(trusted)) or (not al_truthy(pinned))):
                return acr_tls__tls_abort(fd)
            else:
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 15, next, rest, key, cipher, alpn, creq, head(ders))
        elif al_num_eq(expected, 15):
            if al_truthy(acr_tls__tls_verify_cv(msg, pub, tr, None)):
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), cfg, deadline, 20, next, rest, pub, cipher, alpn, creq, peer)
            else:
                return acr_tls__tls_abort(fd)
        elif al_num_eq(expected, 20):
            if (al_equal(rest, "") and
                al_truthy(acr_tls__tls_finished_ok(msg, hk.get(sym("s-hs")), sha256(tr)))):
                return acr_tls__tls_client_send_finished(fd, hk, cfg, (tr + msg), cipher, alpn, creq, peer)
            else:
                return acr_tls__tls_abort(fd)
        else:
            return acr_tls__tls_abort(fd)

# Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
# supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
# protocol ("" when none) or nil to reject.
# local
def acr_tls__tls_ee_alpn(ext: dict[int, str], offered: list[str]) -> str | None:
    sni = al_bool((0 in ext))
    groups = al_bool((10 in ext))
    alpn = al_bool((16 in ext))
    if (al_num_eq(al_len(ext), al_wrap((al_wrap(((1 if al_truthy(sni) else 0) + (1 if al_truthy(groups) else 0))) + (1 if al_truthy(alpn) else 0)))) and
        ((not al_truthy(sni)) or al_equal(ext.get(0), "")) and
        ((not al_truthy(groups)) or
            al_truthy((
                lambda ids:
                    (
                        lambda n:
                            (
                                al_bool((n >= 4)) and
                                (
                                    al_bool(al_num_eq((n & 1), 0)) and
                                    al_bool(al_num_eq(acr_tls__u16_be_at(ids, 0), al_wrap((n - 2))))
                                )
                            )
                    )(al_len(ids))
            )(ext.get(10))))):
        if (not al_truthy(alpn)):
            return ""
        else:
            names = acr_tls__tls_alpn_parse(ext.get(16))
            if ((not (names is None)) and
                (tail(names) is None) and
                al_truthy(acr_tls__str_member(head(names), offered))):
                return head(names)
            else:
                return None
    else:
        return None

# Parse an in-handshake CertificateRequest: empty context and a well-formed extension vector holding
# signature_algorithms. Returns that extension body, or nil to reject.
# local
def acr_tls__tls_parse_cert_request(msg: str) -> str | None:
    if ((al_len(msg) < 7) or (not al_num_eq(al_at(msg, 4), 0))):
        return None
    else:
        ext = acr_tls__tls_ext_at(msg, 5)
        if ((not (ext is None)) and (13 in ext) and al_truthy(acr_tls__tls_sigalgs_ok(ext.get(13)))):
            return ext.get(13)
        else:
            return None

# Finished is exactly one SHA-256 HMAC. Comparison always scans all 32 verify bytes.
# local
def acr_tls__tls_finished_ok(msg: str, key: str, th: str) -> bool:
    return (
        acr_tls__bytes_ct_eq(al_sub(msg, 4, 36), acr_tls__tls13_finished_verify(key, th))
        if al_num_eq(al_len(msg), 36)
        else None
    )

# Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_client_process_hs(fd: int, hk: dict[str, str], tr: str, cfg: AcrTls__TLSClientCfg, deadline: int, cipher: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_client_flight(fd, hk, tr, cfg, deadline, 8, acr_tls__tls_seq_zero(), "", acr_tls__make_x509publickey(sym("none"), "", 0), cipher, "", "", "")

# Install application traffic keys and secrets only after the expected Finished is verified.
# local
def acr_tls__tls_app_connection(fd: int, ak: dict[str, str], client: bool, cipher: int, alpn: str, peer: str) -> AcrTls__TLSConnection:
    return acr_tls__make_tlsconnection(
        fd,
        client,
        ak.get(sym("c-key")),
        ak.get(sym("c-iv")),
        ak.get(sym("s-key")),
        ak.get(sym("s-iv")),
        acr_tls__tls_seq_zero(),
        acr_tls__tls_seq_zero(),
        ak.get(sym("c-ap")),
        ak.get(sym("s-ap")),
        acr_tls__make_tlsmeta(None, cipher, alpn, peer)
    )

# Send the client's second flight, then install application keys derived from the transcript through
# server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
# configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
# local
# !caps: !io
def acr_tls__tls_client_send_finished(fd: int, hk: dict[str, str], cfg: AcrTls__TLSClientCfg, tr: str, cipher: int, alpn: str, creq: str, peer: str) -> AcrTls__TLSConnection | None:
    kind = acr_tls__tlsclientcfg_key_kind(cfg)
    asked = al_bool((not al_equal(creq, "")))
    use_cert = (
        (
            acr_tls__tls_id_offered(creq, 2, acr_tls__tls_key_scheme(kind))
            if (not (acr_tls__tlsclientcfg_cert_chain(cfg) is None))
            else None
        )
        if al_truthy(asked)
        else None
    )
    cert_msg = ("" if (not al_truthy(asked)) else (acr_tls__tls_build_cert(acr_tls__tlsclientcfg_cert_chain(cfg)) if al_truthy(use_cert) else acr_tls__tls_build_cert(None)))
    tr2 = (tr + cert_msg)
    cv = (
        acr_tls__tls_build_cv(acr_tls__tlsclientcfg_key(cfg), kind, sha256(tr2), True)
        if al_truthy(use_cert)
        else ""
    )
    if (cv is None):
        return acr_tls__tls_abort(fd)
    else:
        ck = hk.get(sym("c-key"))
        civ = hk.get(sym("c-iv"))
        fin = acr_tls__tls_build_finished(hk.get(sym("c-hs")), sha256((tr2 + cv)))
        s1 = acr_tls__tls_write_hs(fd, ck, civ, acr_tls__tls_seq_zero(), cert_msg, 0)
        s2 = (None if (s1 is None) else acr_tls__tls_write_hs(fd, ck, civ, s1, cv, 0))
        s3 = (None if (s2 is None) else acr_tls__tls_write_hs(fd, ck, civ, s2, fin, 0))
        if (s3 is None):
            return acr_tls__tls_abort(fd)
        else:
            return acr_tls__tls_app_connection(fd, acr_tls__tls13_derive_app_secrets(hk.get(sym("hs-secret")), sha256(tr), acr_tls__tls_cipher_key_len(cipher)), True, cipher, alpn, peer)

# Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
# local
def acr_tls__tls_server_cfg(cert_der: str, seed: str) -> AcrTls__TLSServerCfg:
    return acr_tls__make_tlsservercfg([cert_der], seed, sym("ed25519"), None, None, None, 0)

# Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
# timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept(lfd: int, cert_der: str, priv_seed: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    fd = acr_tcp_accept(lfd, timeout_ms)
    if (fd is None):
        return None
    else:
        return acr_tls__tls_server_hs(fd, acr_tls__tls_server_cfg(cert_der, priv_seed), acr_tls__tls_deadline(timeout_ms))

# A boolean option is set unless absent, "0", "false" or "no".
# local
def acr_tls__tls_opt_flag(opts: dict[str, str], key: str) -> bool:
    s = al_map_get_or(opts, key, "")
    return al_bool((not (al_equal(s, "") or al_equal(s, "0") or al_equal(s, "false") or al_equal(s, "no"))))

# Accept with an options map (all values strings): 'key-kind ("ed25519" default, or "p256" with a
# 32-byte scalar from acr-tls-parse-ec-key), 'alpn (server preference, "h2,http/1.1"), 'cipher-pref
# ("aes128gcm" or "chacha20" to permit only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
# CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
# clients without a certificate; needs 'client-ca-pem). Invalid options return nil without accepting.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept_opts(lfd: int, cert_der: str, key: str, opts: dict[str, str]) -> AcrTls__TLSConnection | None:
    cfg = acr_tls__acr_tls_server_cfg_opts(cert_der, key, opts)
    timeout = acr_tls__tls_opt_ms(opts, sym("timeout-ms"), 10000)
    if ((cfg is None) or (timeout < 0)):
        return None
    else:
        fd = acr_tcp_accept(lfd, timeout)
        if (fd is None):
            return None
        else:
            return acr_tls__tls_server_hs(fd, cfg, acr_tls__tls_deadline(timeout))

# Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
# client CA roots, required client certificate, and a well-formed 'timeout-ms) for reuse across many
# acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_server_cfg_opts(cert_der: str, key: str, opts: dict[str, str]) -> AcrTls__TLSServerCfg | None:
    kind_s = al_map_get_or(opts, sym("key-kind"), "ed25519")
    kind = (sym("p256") if al_equal(kind_s, "p256") else (sym("ed25519") if al_equal(kind_s, "ed25519") else sym("none")))
    alpn_s = al_map_get_or(opts, sym("alpn"), "")
    ca_arg = al_map_get_or(opts, sym("client-ca-pem"), "")
    roots = (
        None
        if al_equal(ca_arg, "")
        else acr_tls__x509_parse_roots(acr_tls__acr_tls_parse_pem(acr_tls__x509_load_ca_argument(ca_arg)), None)
    )
    required = acr_tls__tls_opt_flag(opts, sym("require-client-cert"))
    pref = acr_tls__tls_server_suite(al_map_get_or(opts, sym("cipher-pref"), ""))
    timeout = acr_tls__tls_opt_ms(opts, sym("timeout-ms"), 10000)
    if (al_eq(kind, sym("none")) or
        (not al_num_eq(al_len(key), 32)) or
        (al_eq(kind, sym("p256")) and (not al_truthy(acr_tls__p256_scalar_ok(key)))) or
        al_equal(cert_der, "") or
        (not al_truthy(acr_tls__tls_alpn_csv_ok(alpn_s, 0))) or
        (pref < 0) or
        (timeout < 0) or
        ((not al_equal(ca_arg, "")) and (roots is None)) or
        (al_truthy(required) and (roots is None))):
        return None
    else:
        return acr_tls__make_tlsservercfg(
            [cert_der],
            key,
            kind,
            acr_tls__tls_alpn_csv(alpn_s, 0, None),
            roots,
            required,
            pref
        )

# Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
# accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
# timeout-ms bounds the whole handshake; on failure the socket is closed and nil returned.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept_fd_opts(fd: int, cfg: AcrTls__TLSServerCfg, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_server_hs(fd, cfg, acr_tls__tls_deadline(timeout_ms))

# Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
# configured one if offered), provided it offers this key's signature scheme and, when both sides list
# ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
# local
def acr_tls__tls_server_pick(hello: AcrTls__TLSHello, cfg: AcrTls__TLSServerCfg) -> int:
    suites = al_at(hello, 2)
    pref = acr_tls__tlsservercfg_cipher_pref(cfg)
    cipher = (head(suites) if al_num_eq(pref, 0) else (pref if al_truthy(acr_tls__i64_member(pref, suites)) else 0))
    salpn = acr_tls__tlsservercfg_alpn(cfg)
    calpn = al_at(hello, 3)
    if (al_num_eq(cipher, 0) or
        (not al_truthy(acr_tls__tls_id_offered(al_at(hello, 4), 2, acr_tls__tls_key_scheme(acr_tls__tlsservercfg_key_kind(cfg)))))):
        return 0
    elif ((not (salpn is None)) and
        (not (calpn is None)) and
        al_equal(acr_tls__tls_alpn_select(salpn, calpn), "")):
        return 0
    else:
        return cipher

# Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
# so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
# the socket is closed and nil returned.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept_fd(fd: int, cert_der: str, priv_seed: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_server_hs(fd, acr_tls__tls_server_cfg(cert_der, priv_seed), acr_tls__tls_deadline(timeout_ms))

# Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
# supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_hs(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int) -> AcrTls__TLSConnection | None:
    rec = acr_tls__tls_read_hs(fd, deadline, "", "", acr_tls__tls_seq_zero(), "", 1, None)
    if ((rec is None) or
        (not al_equal(al_at(rec, 1), "")) or
        (al_len(acr_tls__tls_build_cert(acr_tls__tlsservercfg_chain(cfg))) > 262144) or
        (not al_num_eq(al_len(acr_tls__tlsservercfg_key(cfg)), 32))):
        return acr_tls__tls_abort(fd)
    else:
        ch = al_at(rec, 0)
        hello = acr_tls__tls_parse_client_hello(ch)
        if (hello is None):
            return acr_tls__tls_abort(fd)
        else:
            cipher = acr_tls__tls_server_pick(hello, cfg)
            if al_num_eq(cipher, 0):
                return acr_tls__tls_abort(fd)
            elif al_equal(al_at(hello, 0), ""):
                return acr_tls__tls_server_retry(fd, cfg, deadline, ch, hello, cipher)
            else:
                return acr_tls__tls_server_hello(fd, cfg, deadline, ch, hello, cipher, None)

# Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
# X25519 share, the same session ID and the retry's suite. The transcript restarts with message_hash(ClientHello1).
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_retry(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int, ch1: str, hello1: AcrTls__TLSHello, cipher: int) -> AcrTls__TLSConnection | None:
    sid = al_at(hello1, 1)
    hrr = acr_tls__tls_build_hrr(sid, cipher)
    sent = (
        al_bool((not (acr_tls__tls_write_record(fd, 22, hrr) is None))) and
        (al_equal(sid, "") or al_bool((not (acr_tls__tls_write_record(fd, 20, bytes_byte(1)) is None))))
    )
    rec = (
        acr_tls__tls_read_hs(fd, deadline, "", "", acr_tls__tls_seq_zero(), "", 1, True)
        if al_truthy(sent)
        else None
    )
    if ((rec is None) or (not al_equal(al_at(rec, 1), ""))):
        return acr_tls__tls_abort(fd)
    else:
        ch2 = al_at(rec, 0)
        hello = acr_tls__tls_parse_client_hello(ch2)
        if (hello is None):
            return acr_tls__tls_abort(fd)
        elif (al_equal(al_at(hello, 0), "") or
            (not al_equal(al_at(hello, 1), sid)) or
            al_num_eq(acr_tls__tls_server_pick(hello, cfg), 0) or
            (not al_truthy(acr_tls__i64_member(cipher, al_at(hello, 2))))):
            return acr_tls__tls_abort(fd)
        else:
            return acr_tls__tls_server_hello(fd, cfg, deadline, (bytes_byte(254) + acr_tls__bytes_u24_be(32) + sha256(ch1) + hrr + ch2), hello, cipher, True)

# Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
# retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_hello(fd: int, cfg: AcrTls__TLSServerCfg, deadline: int, prefix: str, hello: AcrTls__TLSHello, cipher: int, ccs_sent: bool) -> AcrTls__TLSConnection | None:
    priv = acr_tls__random32()
    shared = acr_tls__tls_shared_secret(priv, al_at(hello, 0))
    sid = al_at(hello, 1)
    if (shared is None):
        return acr_tls__tls_abort(fd)
    else:
        sh = acr_tls__tls_build_server_hello(acr_tls__random32(), acr_tls__x25519_base(priv), sid, cipher)
        tr = (prefix + sh)
        hk = acr_tls__tls13_derive_hs_secrets(shared, sha256(tr), acr_tls__tls_cipher_key_len(cipher))
        if ((acr_tls__tls_write_record(fd, 22, sh) is None) or
            ((not al_truthy(ccs_sent)) and
                (not al_equal(sid, "")) and
                (acr_tls__tls_write_record(fd, 20, bytes_byte(1)) is None))):
            return acr_tls__tls_abort(fd)
        else:
            return acr_tls__tls_server_send_flight(fd, cfg, hk, tr, deadline, cipher, acr_tls__tls_alpn_select(acr_tls__tlsservercfg_alpn(cfg), al_at(hello, 3)))

# Write EncryptedExtensions, CertificateRequest (when client roots are configured), Certificate,
# CertificateVerify and Finished, splitting large messages without resetting their sequence number.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_send_flight(fd: int, cfg: AcrTls__TLSServerCfg, hk: dict[str, str], tr: str, deadline: int, cipher: int, alpn: str) -> AcrTls__TLSConnection | None:
    sk = hk.get(sym("s-key"))
    iv = hk.get(sym("s-iv"))
    ee = acr_tls__tls_build_ee(alpn)
    cr = ("" if (acr_tls__tlsservercfg_client_roots(cfg) is None) else acr_tls__tls_build_cert_request())
    cert = acr_tls__tls_build_cert(acr_tls__tlsservercfg_chain(cfg))
    tr_2 = (tr + ee + cr + cert)
    cv = acr_tls__tls_build_cv(acr_tls__tlsservercfg_key(cfg), acr_tls__tlsservercfg_key_kind(cfg), sha256(tr_2), None)
    if (cv is None):
        return acr_tls__tls_abort(fd)
    else:
        tr_3 = (tr_2 + cv)
        fin = acr_tls__tls_build_finished(hk.get(sym("s-hs")), sha256(tr_3))
        seq = acr_tls__tls_write_hs(fd, sk, iv, acr_tls__tls_seq_zero(), ee, 0)
        seq_2 = (None if (seq is None) else acr_tls__tls_write_hs(fd, sk, iv, seq, cr, 0))
        seq_3 = (None if (seq_2 is None) else acr_tls__tls_write_hs(fd, sk, iv, seq_2, cert, 0))
        seq_4 = (None if (seq_3 is None) else acr_tls__tls_write_hs(fd, sk, iv, seq_3, cv, 0))
        seq_5 = (None if (seq_4 is None) else acr_tls__tls_write_hs(fd, sk, iv, seq_4, fin, 0))
        if (seq_5 is None):
            return acr_tls__tls_abort(fd)
        else:
            return acr_tls__tls_server_read_fin(fd, cfg, hk, (tr_3 + fin), deadline, cipher, alpn)

# True for the mTLS "no certificate" Certificate: empty context and empty certificate_list.
# local
def acr_tls__tls_empty_cert_msg(msg: str) -> bool:
    return (
        al_bool(al_num_eq(al_len(msg), 8)) and
        (al_bool(al_num_eq(al_at(msg, 4), 0)) and al_bool(al_num_eq(acr_tls__u24_be_at(msg, 5), 0)))
    )

# Read the client's second flight. Without client authentication only Finished is expected; otherwise
# Certificate comes first, and an empty one is accepted only when a client certificate is optional.
# tr runs through server Finished and keys the application secrets.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_read_fin(fd: int, cfg: AcrTls__TLSServerCfg, hk: dict[str, str], tr: str, deadline: int, cipher: int, alpn: str) -> AcrTls__TLSConnection | None:
    if (acr_tls__tlsservercfg_client_roots(cfg) is None):
        return acr_tls__tls_server_client_fin(fd, hk, tr, tr, deadline, acr_tls__tls_seq_zero(), "", True, cipher, alpn, "")
    else:
        cm = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), acr_tls__tls_seq_zero(), "", 11, True)
        if (cm is None):
            return acr_tls__tls_abort(fd)
        elif al_truthy(acr_tls__tls_empty_cert_msg(al_at(cm, 0))):
            if al_truthy(acr_tls__tlsservercfg_require_client(cfg)):
                return acr_tls__tls_abort(fd)
            else:
                return acr_tls__tls_server_client_fin(fd, hk, tr, (tr + al_at(cm, 0)), deadline, al_at(cm, 2), al_at(cm, 1), None, cipher, alpn, "")
        else:
            return acr_tls__tls_server_client_cert(fd, cfg, hk, tr, deadline, cm, cipher, alpn)

# Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
# path-building work done before any client signature is checked.
# local
def acr_tls__tls_max_client_chain() -> int:
    return 5

# Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
# chain of colliding CA candidates cannot drive path building at all.
# local
def acr_tls__tls_max_peer_chain() -> int:
    return 16

# Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
# CertificateVerify must sign the transcript through that Certificate with the client context.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_client_cert(fd: int, cfg: AcrTls__TLSServerCfg, hk: dict[str, str], tr: str, deadline: int, cm: AcrTls__TLSHandshake, cipher: int, alpn: str) -> AcrTls__TLSConnection | None:
    msg = al_at(cm, 0)
    ders = acr_tls__tls_extract_cert_chain(msg)
    chain = (
        None
        if ((ders is None) or (al_len(ders) > acr_tls__tls_max_client_chain()))
        else acr_tls__x509_parse_list(ders, None)
    )
    trusted = (
        acr_tls__x509_validate_client_chain(chain, acr_tls__tlsservercfg_client_roots(cfg), acr_tls__x509_now_seconds())
        if (not (chain is None))
        else None
    )
    if (not al_truthy(trusted)):
        return acr_tls__tls_abort(fd)
    else:
        tr2 = (tr + msg)
        cv = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), al_at(cm, 2), al_at(cm, 1), 15, None)
        if ((cv is None) or
            (not al_truthy(acr_tls__tls_verify_cv(al_at(cv, 0), acr_tls__x509certificate_public_key(head(chain)), tr2, True)))):
            return acr_tls__tls_abort(fd)
        else:
            return acr_tls__tls_server_client_fin(fd, hk, tr, (tr2 + al_at(cv, 0)), deadline, al_at(cv, 2), al_at(cv, 1), None, cipher, alpn, head(ders))

# Verify the reassembled client Finished over ftr (the transcript through the client's last message),
# then derive application keys from tr (through server Finished).
# local
# !caps: !io
def acr_tls__tls_server_client_fin(fd: int, hk: dict[str, str], tr: str, ftr: str, deadline: int, seq: AcrTls__Word64, buf: str, allow_ccs: bool, cipher: int, alpn: str, peer: str) -> AcrTls__TLSConnection | None:
    fin = acr_tls__tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), seq, buf, 20, allow_ccs)
    if ((not (fin is None)) and
        al_equal(al_at(fin, 1), "") and
        al_truthy(acr_tls__tls_finished_ok(al_at(fin, 0), hk.get(sym("c-hs")), sha256(ftr)))):
        return acr_tls__tls_app_connection(fd, acr_tls__tls13_derive_app_secrets(hk.get(sym("hs-secret")), sha256(tr), acr_tls__tls_cipher_key_len(cipher)), None, cipher, alpn, peer)
    else:
        return acr_tls__tls_abort(fd)

# Whether this side still owes the peer its own KeyUpdate.
# local
def acr_tls__tls_update_owed(c: AcrTls__TLSConnection) -> bool:
    return acr_tls__tlsmeta_update_owed(acr_tls__tlsconnection_meta(c))

# Copy the state with one direction's traffic secret, key, IV and sequence replaced.
# local
def acr_tls__tls_set_dir(c: AcrTls__TLSConnection, client_dir: bool, secret: str, key: str, iv: str, seq: AcrTls__Word64, owed: bool) -> AcrTls__TLSConnection:
    return acr_tls__make_tlsconnection(
        acr_tls__tlsconnection_fd(c),
        acr_tls__tlsconnection_client(c),
        (key if al_truthy(client_dir) else acr_tls__tlsconnection_c_key(c)),
        (iv if al_truthy(client_dir) else acr_tls__tlsconnection_c_iv(c)),
        (acr_tls__tlsconnection_s_key(c) if al_truthy(client_dir) else key),
        (acr_tls__tlsconnection_s_iv(c) if al_truthy(client_dir) else iv),
        (seq if al_truthy(client_dir) else acr_tls__tlsconnection_c_seq(c)),
        (acr_tls__tlsconnection_s_seq(c) if al_truthy(client_dir) else seq),
        (secret if al_truthy(client_dir) else acr_tls__tlsconnection_c_secret(c)),
        (acr_tls__tlsconnection_s_secret(c) if al_truthy(client_dir) else secret),
        (
            lambda m:
                acr_tls__make_tlsmeta(
                    owed,
                    acr_tls__tlsmeta_cipher(m),
                    acr_tls__tlsmeta_alpn(m),
                    acr_tls__tlsmeta_peer_cert(m)
                )
        )(acr_tls__tlsconnection_meta(c))
    )

# Copy the state with one current direction's record sequence advanced.
# local
def acr_tls__tls_update_seq(c: AcrTls__TLSConnection, client_dir: bool, seq: AcrTls__Word64) -> AcrTls__TLSConnection:
    return acr_tls__tls_set_dir(c, client_dir, (
        acr_tls__tlsconnection_c_secret(c)
        if al_truthy(client_dir)
        else acr_tls__tlsconnection_s_secret(c)
    ), (acr_tls__tlsconnection_c_key(c) if al_truthy(client_dir) else acr_tls__tlsconnection_s_key(c)), (acr_tls__tlsconnection_c_iv(c) if al_truthy(client_dir) else acr_tls__tlsconnection_s_iv(c)), seq, acr_tls__tls_update_owed(c))

# RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
# sequence at zero, and record whether this side now owes the peer a KeyUpdate.
# local
def acr_tls__tls_rotate(c: AcrTls__TLSConnection, client_dir: bool, owed: bool) -> AcrTls__TLSConnection:
    next = acr_tls__hkdf_expand_label((
        acr_tls__tlsconnection_c_secret(c)
        if al_truthy(client_dir)
        else acr_tls__tlsconnection_s_secret(c)
    ), "traffic upd", "", 32)
    return acr_tls__tls_set_dir(c, client_dir, next, acr_tls__hkdf_expand_label(next, "key", "", acr_tls__tls_cipher_key_len(acr_tls__tlsmeta_cipher(acr_tls__tlsconnection_meta(c)))), acr_tls__hkdf_expand_label(next, "iv", "", 12), acr_tls__tls_seq_zero(), owed)

# This endpoint's write sequence (the client direction for a client).
# local
def acr_tls__tls_write_seq(c: AcrTls__TLSConnection) -> AcrTls__Word64:
    if al_truthy(acr_tls__tlsconnection_client(c)):
        return acr_tls__tlsconnection_c_seq(c)
    else:
        return acr_tls__tlsconnection_s_seq(c)

# Send KeyUpdate under the current write key, then switch this side's sending keys (RFC 8446 4.6.3).
# local
# !caps: !io
def acr_tls__tls_send_key_update(c: AcrTls__TLSConnection, request: bool) -> AcrTls__TLSConnection | None:
    client = acr_tls__tlsconnection_client(c)
    seq = acr_tls__tls_write_seq(c)
    if ((not al_truthy(acr_tls__tls_seq_ok(seq))) or
        (acr_tls__tls_write_enc(acr_tls__tlsconnection_fd(c), (acr_tls__tlsconnection_c_key(c) if al_truthy(client) else acr_tls__tlsconnection_s_key(c)), (acr_tls__tlsconnection_c_iv(c) if al_truthy(client) else acr_tls__tlsconnection_s_iv(c)), seq, 22, (bytes_byte(24) + acr_tls__bytes_u24_be(1) + bytes_byte((1 if al_truthy(request) else 0)))) is None)):
        return None
    else:
        return acr_tls__tls_rotate(c, client, None)

# Write application records without wrapping or resetting the current key's sequence.
# local
# !caps: !io
def acr_tls__tls_write_loop(conn: AcrTls__TLSConnection, key: str, iv: str, data: str, off: int, seq: AcrTls__Word64) -> AcrTls__TLSConnection | None:
    if (off >= al_len(data)):
        return acr_tls__tls_update_seq(conn, acr_tls__tlsconnection_client(conn), seq)
    else:
        fd = acr_tls__tlsconnection_fd(conn)
        end = acr_tls__tls_chunk_end(data, off)
        wr = acr_tls__tls_write_enc(fd, key, iv, seq, 23, al_sub(data, off, end))
        if (wr is None):
            return acr_tls__tls_abort(fd)
        else:
            return acr_tls__tls_write_loop(conn, key, iv, data, end, acr_tls__tls_seq_next(seq))

# Write application data, first sending any KeyUpdate the peer requested.
# Use only the returned state; nil is terminal and already closes the socket.
# !caps: !io
def acr_tls__acr_tls_write(conn: AcrTls__TLSConnection, data: str) -> AcrTls__TLSConnection | None:
    c = (
        acr_tls__tls_send_key_update(conn, None)
        if al_truthy(acr_tls__tls_update_owed(conn))
        else conn
    )
    if ((c is None) or (not al_truthy(acr_tls__tls_seq_ok(acr_tls__tls_write_seq(c))))):
        return acr_tls__tls_abort(acr_tls__tlsconnection_fd(conn))
    else:
        client = acr_tls__tlsconnection_client(c)
        return acr_tls__tls_write_loop(c, (acr_tls__tlsconnection_c_key(c) if al_truthy(client) else acr_tls__tlsconnection_s_key(c)), (acr_tls__tlsconnection_c_iv(c) if al_truthy(client) else acr_tls__tlsconnection_s_iv(c)), data, 0, acr_tls__tls_write_seq(c))

# Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
# Use only the returned state; nil is terminal and already closes the socket.
# !caps: !io
def acr_tls__acr_tls_key_update(conn: AcrTls__TLSConnection, request_peer: bool) -> AcrTls__TLSConnection | None:
    c = acr_tls__tls_send_key_update(conn, request_peer)
    if (c is None):
        return acr_tls__tls_abort(acr_tls__tlsconnection_fd(conn))
    else:
        return c

# Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
# local
def acr_tls__tls_ticket_ok(msg: str) -> bool:
    n = al_len(msg)
    return (
        (
            lambda ticket:
                (
                    (
                        lambda size:
                            (
                                al_bool((size > 0)) and
                                al_bool((not (acr_tls__tls_ext_at(msg, al_wrap((al_wrap((ticket + 2)) + size))) is None)))
                            )
                    )(acr_tls__u16_be_at(msg, ticket))
                    if (al_wrap((ticket + 2)) <= n)
                    else None
                )
        )(al_wrap((13 + al_at(msg, 12))))
        if (n >= 17)
        else None
    )

# Split one post-handshake record into complete messages, holding at most one partial message as
# fragments joined once, so reassembly stays linear. Only NewSessionTicket (clients) and 5-byte
# KeyUpdate types are accepted, checked as soon as the 4-byte header is known.
# local
def acr_tls__tls_ph_split(body: str, off: int, pend: list[str], have: int, want: int, msgs: list[str], client: bool) -> AcrTls__TLSPostHs | None:
    n = al_len(body)
    if al_num_eq(off, n):
        return [reverse(msgs), pend, have, want]
    elif (want < 0):
        take = (al_wrap((n - off)) if (al_wrap((n - off)) < al_wrap((4 - have))) else al_wrap((4 - have)))
        hdr = (bytes_concat(reverse(pend)) + al_sub(body, off, al_wrap((off + take))))
        if (al_len(hdr) < 4):
            return [reverse(msgs), [hdr], al_len(hdr), -1]
        else:
            typ = al_at(hdr, 0)
            total = al_wrap((4 + acr_tls__u24_be_at(hdr, 1)))
            if ((al_num_eq(typ, 4) and al_truthy(client) and (total <= 131850)) or
                (al_num_eq(typ, 24) and al_num_eq(total, 5))):
                return acr_tls__tls_ph_split(body, al_wrap((off + take)), [hdr], 4, total, msgs, client)
            else:
                return None
    else:
        take = (
            al_wrap((n - off))
            if (al_wrap((n - off)) < al_wrap((want - have)))
            else al_wrap((want - have))
        )
        pend_2 = cons(al_sub(body, off, al_wrap((off + take))), pend)
        have_2 = al_wrap((have + take))
        if (have_2 < want):
            return [reverse(msgs), pend_2, have_2, want]
        else:
            return acr_tls__tls_ph_split(body, al_wrap((off + take)), None, 0, -1, cons(bytes_concat(reverse(pend_2)), msgs), client)

# Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
# with nothing held (it changes keys); it installs the peer's next secret, and update_requested makes
# this side owe its own KeyUpdate before its next application data.
# local
def acr_tls__tls_ph_apply(c: AcrTls__TLSConnection, msgs: list[str], aligned: bool) -> AcrTls__TLSConnection | None:
    if (msgs is None):
        return c
    else:
        m = head(msgs)
        if al_num_eq(al_at(m, 0), 4):
            if al_truthy(acr_tls__tls_ticket_ok(m)):
                return acr_tls__tls_ph_apply(c, tail(msgs), aligned)
            else:
                return None
        elif (al_num_eq(al_at(m, 0), 24) and
            al_truthy(aligned) and
            (tail(msgs) is None) and
            (al_at(m, 4) <= 1)):
            return acr_tls__tls_rotate(c, al_bool((not al_truthy(acr_tls__tlsconnection_client(c)))), al_or(acr_tls__tls_update_owed(c), lambda: al_bool(al_num_eq(al_at(m, 4), 1))))
        else:
            return None

# Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
# reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
# budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
# local
# !caps: !io
def acr_tls__tls_read_loop[R](conn: AcrTls__TLSConnection, deadline: int, pend: list[str], have: int, want: int, budget: int) -> tuple[AcrTls__TLSConnection, R] | None:
    client = acr_tls__tlsconnection_client(conn)
    seq = (
        acr_tls__tlsconnection_s_seq(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_c_seq(conn)
    )
    if ((budget <= 0) or (not al_truthy(acr_tls__tls_seq_ok(seq)))):
        return None
    else:
        rec = acr_tls__tls_read_record(acr_tls__tlsconnection_fd(conn), deadline)
        dec = (
            None
            if (rec is None)
            else acr_tls__tls_decrypt_record(rec, (
                acr_tls__tlsconnection_s_key(conn)
                if al_truthy(client)
                else acr_tls__tlsconnection_c_key(conn)
            ), (acr_tls__tlsconnection_s_iv(conn) if al_truthy(client) else acr_tls__tlsconnection_c_iv(conn)), seq)
        )
        if (dec is None):
            return None
        else:
            ct = head(dec)
            body = tail(dec)
            next = acr_tls__tls_update_seq(conn, al_bool((not al_truthy(client))), acr_tls__tls_seq_next(seq))
            if al_num_eq(ct, 22):
                sp = acr_tls__tls_ph_split(body, 0, pend, have, want, None, client)
                if (sp is None):
                    return None
                else:
                    c2 = acr_tls__tls_ph_apply(next, al_at(sp, 0), al_bool(al_num_eq(al_at(sp, 2), 0)))
                    if (c2 is None):
                        return None
                    else:
                        return acr_tls__tls_read_loop(c2, deadline, al_at(sp, 1), al_at(sp, 2), al_at(sp, 3), al_wrap((budget - 1)))
            elif (not al_num_eq(have, 0)):
                return None
            elif (al_num_eq(ct, 23) or
                (al_num_eq(ct, 21) and
                    al_num_eq(al_len(body), 2) and
                    al_num_eq(al_at(body, 0), 1) and
                    al_num_eq(al_at(body, 1), 0))):
                return cons(next, (body if al_num_eq(ct, 23) else sym("eof")))
            else:
                return None

# Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
# its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
# local
def acr_tls__tls_post_hs_self_check() -> bool:
    sec = acr_tls__zero_bytes(32)
    iv = acr_tls__zero_bytes(12)
    conn = acr_tls__make_tlsconnection(
        -1,
        True,
        sec,
        iv,
        sec,
        iv,
        acr_tls__tls_seq_zero(),
        acr_tls__make_word64(0, 7),
        sec,
        sec,
        acr_tls__make_tlsmeta(None, 4867, "", "")
    )
    ku = (bytes_byte(24) + acr_tls__bytes_u24_be(1) + bytes_byte(1))
    nst = (bytes_byte(4) + acr_tls__bytes_u24_be(15) + acr_tls__bytes_u32_be(3600) + acr_tls__bytes_u32_be(0) + bytes_byte(1) + "a" + acr_tls__bytes_u16_be(1) + "b" + acr_tls__bytes_u16_be(0))
    both = acr_tls__tls_ph_split((nst + ku), 0, None, 0, -1, None, True)
    rot = (
        None
        if (both is None)
        else acr_tls__tls_ph_apply(conn, al_at(both, 0), al_bool(al_num_eq(al_at(both, 2), 0)))
    )
    half = acr_tls__tls_ph_split(al_sub(ku, 0, 2), 0, None, 0, -1, None, True)
    rest = (
        None
        if (half is None)
        else acr_tls__tls_ph_split(al_sub(ku, 2, 5), 0, al_at(half, 1), al_at(half, 2), al_at(half, 3), None, True)
    )
    late = acr_tls__tls_ph_split((ku + nst), 0, None, 0, -1, None, True)
    return (
        (
            (
                al_equal(acr_tls__tlsconnection_s_secret(rot), acr_tls__hkdf_expand_label(sec, "traffic upd", "", 32)) and
                (
                    al_equal(acr_tls__word64_be(acr_tls__tlsconnection_s_seq(rot)), acr_tls__word64_be(acr_tls__tls_seq_zero())) and
                    (
                        al_equal(acr_tls__tlsconnection_c_secret(rot), sec) and
                        (
                            al_bool((not (half is None))) and
                            (
                                al_bool((al_at(half, 0) is None)) and
                                (
                                    al_bool(al_num_eq(al_at(half, 2), 2)) and
                                    (
                                        al_bool((not (rest is None))) and
                                        (
                                            al_bool(al_num_eq(al_len(al_at(rest, 0)), 1)) and
                                            (
                                                al_bool(al_num_eq(al_at(rest, 2), 0)) and
                                                (
                                                    al_bool((not (late is None))) and
                                                    (
                                                        al_bool((acr_tls__tls_ph_apply(conn, al_at(late, 0), True) is None)) and
                                                        (
                                                            al_bool((acr_tls__tls_ph_apply(conn, [(bytes_byte(24) + acr_tls__bytes_u24_be(1) + bytes_byte(2))], True) is None)) and
                                                            (
                                                                al_bool((acr_tls__tls_ph_split(nst, 0, None, 0, -1, None, None) is None)) and
                                                                (
                                                                    al_bool((acr_tls__tls_ph_split((bytes_byte(13) + acr_tls__bytes_u24_be(1) + bytes_byte(0)), 0, None, 0, -1, None, True) is None)) and
                                                                    al_bool((acr_tls__tls_ph_split((bytes_byte(24) + acr_tls__bytes_u24_be(2) + acr_tls__bytes_u16_be(0)), 0, None, 0, -1, None, True) is None))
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
            if al_truthy(acr_tls__tls_update_owed(rot))
            else None
        )
        if (not (rot is None))
        else None
    )

# Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
# timeout-ms bounds the whole call. nil is terminal, including timeout; the caller must close the socket.
# !caps: !io
def acr_tls__acr_tls_read[R](conn: AcrTls__TLSConnection, timeout_ms: int) -> tuple[AcrTls__TLSConnection, R] | None:
    return acr_tls__tls_read_loop(conn, acr_tls__tls_deadline(timeout_ms), None, 0, -1, 32)

# Send close_notify when the write sequence is still usable but keep the socket open, so a server can drain
# pipelined input before closing (RFC 9112 9.6). Returns whether the alert was written; conn is spent either way.
# !caps: !io
def acr_tls__acr_tls_close_notify(conn: AcrTls__TLSConnection) -> bool:
    client = acr_tls__tlsconnection_client(conn)
    return al_bool((not (acr_tls__tls_write_enc(acr_tls__tlsconnection_fd(conn), (
        acr_tls__tlsconnection_c_key(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_s_key(conn)
    ), (acr_tls__tlsconnection_c_iv(conn) if al_truthy(client) else acr_tls__tlsconnection_s_iv(conn)), acr_tls__tls_write_seq(conn), 21, acr_tls__bytes_u16_be(256)) is None)))

# Send close_notify when the write sequence is still usable, then release the socket once.
# !caps: !io
def acr_tls__acr_tls_close(conn: AcrTls__TLSConnection) -> bool:
    fd = acr_tls__tlsconnection_fd(conn)
    acr_tls__acr_tls_close_notify(conn)
    return acr_tcp_close(fd)

# Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256).
def acr_tls__acr_tls_cipher(conn: AcrTls__TLSConnection) -> int:
    return acr_tls__tlsmeta_cipher(acr_tls__tlsconnection_meta(conn))

# Negotiated ALPN protocol, or "" when none was agreed.
def acr_tls__acr_tls_alpn(conn: AcrTls__TLSConnection) -> str:
    return acr_tls__tlsmeta_alpn(acr_tls__tlsconnection_meta(conn))

# Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
def acr_tls__acr_tls_update_owed(conn: AcrTls__TLSConnection) -> bool:
    return acr_tls__tlsmeta_update_owed(acr_tls__tlsconnection_meta(conn))

# DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
# verified client certificate on an mTLS server connection, or "" when the peer sent none.
def acr_tls__acr_tls_peer_cert(conn: AcrTls__TLSConnection) -> str:
    return acr_tls__tlsmeta_peer_cert(acr_tls__tlsconnection_meta(conn))

# Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default).
# local
def acr_tls__https_max_header() -> int:
    return 65536

# Empty mailbox marker for an HTTPS worker actor monitored by https-reaper.
@dataclass(frozen=True)
class AcrTls__HttpsWorkerUnused:
    pass

AcrTls__HttpsWorkerMsg = AcrTls__HttpsWorkerUnused

# Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid).
type AcrTls__TlsHttpsReaperMsg = str | list[str | int | Pid[AcrTls__HttpsWorkerMsg]]

# Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_tls__https_conn_actor[R](fd: int, cert_der: str, priv_seed: str, handler: Callable[[dict[str, str]], dict[str, R]], reaper: Pid[AcrTls__TlsHttpsReaperMsg]) -> bool:
    acr_tls__acr_https_handle_conn(fd, cert_der, priv_seed, handler)
    me: Pid[AcrTls__HttpsWorkerMsg] = self()
    send(reaper, cons(sym("closed"), cons(me, None)))
    return True

# Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
# killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
# After 'stop it exits once every worker has finished.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_tls__https_reaper[R](cert_der: str, priv_seed: str, handler: Callable[[dict[str, str]], dict[str, R]], active: dict[Pid[AcrTls__HttpsWorkerMsg], int], stopping: bool) -> bool:
    if (al_truthy(stopping) and al_num_eq(al_len(active), 0)):
        return True
    else:
        msg = recv()
        if (pairp(msg) and al_eq(head(msg), sym("accept"))):
            fd = nth(1, msg)
            me: Pid[AcrTls__TlsHttpsReaperMsg] = self()
            w: Pid[AcrTls__HttpsWorkerMsg] = spawn((lambda : acr_tls__https_conn_actor(fd, cert_der, priv_seed, handler, me)), None)
            monitor(w)
            return acr_tls__https_reaper(cert_der, priv_seed, handler, map_put(active, w, fd), stopping)
        elif (pairp(msg) and
            (al_eq(head(msg), sym("closed")) or al_eq(head(msg), sym("down"))) and
            (nth(1, msg) in active)):
            if al_eq(head(msg), sym("down")):
                acr_tcp_close(active.get(nth(1, msg)))
            return acr_tls__https_reaper(cert_der, priv_seed, handler, map_del(active, nth(1, msg)), stopping)
        elif al_eq(msg, sym("stop")):
            return acr_tls__https_reaper(cert_der, priv_seed, handler, active, True)
        else:
            return acr_tls__https_reaper(cert_der, priv_seed, handler, active, stopping)

# Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
# still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
# silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
# local
# !caps: (!io !actors)
def acr_tls__acr_https_accept_loop(lfd: int, reaper: Pid[AcrTls__TlsHttpsReaperMsg]) -> bool:
    fd = acr_tcp_accept(lfd, -1)
    if (not (fd is None)):
        send(reaper, cons(sym("accept"), cons(fd, None)))
        return acr_tls__acr_https_accept_loop(lfd, reaper)
    elif (acr_tcp_read(lfd, 0, 0) is None):
        send(reaper, sym("stop"))
        return True
    else:
        __xar_msg = recv_timeout(20)  # recv-match
        if __xar_msg is None:
            None
        else:
            pass
        return acr_tls__acr_https_accept_loop(lfd, reaper)

# Start HTTPS with a handler receiving :method, :path, :query and :body strings.
# The returned listener handle supplies the bound port and supports stop.
# !caps: (!io !fs-ro !actors !e)
def acr_tls__acr_https_start[R](port: int, handler: Callable[[dict[str, str]], dict[str, R]], cert_der: str, priv_seed: str) -> dict[str, int]:
    lr = acr_tcp_listen(port)
    if (lr is None):
        raise RuntimeError("acr-https-start: cannot listen")
    else:
        lfd = head(lr)
        actual_port = tail(lr)
        parent = self()
        reaper = spawn((lambda : acr_tls__https_reaper(cert_der, priv_seed, handler, {}, None)), None)
        srv_pid = spawn(
            (lambda : (send(parent, [sym("ready"), actual_port]), acr_tls__acr_https_accept_loop(lfd, reaper))[-1]),
            None
        )
        __xar_msg = recv_timeout(5000)  # recv-match
        if __xar_msg is None:
            raise RuntimeError("acr-https-start timeout")
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [_xa_m0, p] if _xa_m0 == sym("ready"):
                    return {sym("lfd"): lfd, sym("port"): p}

# Get HTTPS server port.
def acr_tls__acr_https_port(handle: dict[str, int]) -> int:
    return handle.get(sym("port"))

# Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
# !caps: (!io !actors)
def acr_tls__acr_https_stop(handle: dict[str, int]) -> bool:
    acr_tcp_close(handle.get(sym("lfd")))
    return True

# Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
# seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
@dataclass(frozen=True)
class AcrTls__HttpAcc:
    chunks: list[str]
    total: int
    tail: str
    body_start: int
    want: int

# An empty reader.
# local
def acr_tls__http_acc_new() -> AcrTls__HttpAcc:
    return acr_tls__make_httpacc(None, 0, "", -1, -1)

# Offset just past the first CRLFCRLF that ends in data appended at stream offset base, or -1.
# Only the three bytes before data need rescanning, so every byte is searched a bounded number of times.
# local
def acr_tls__http_acc_find_end(tail_2: str, data: str, base: int) -> int:
    j = string_find((tail_2 + al_sub(data, 0, (al_len(data) if (al_len(data) < 3) else 3))), "\r\n\r\n", 0)
    if (j >= 0):
        return al_wrap((al_wrap((base - al_len(tail_2))) + al_wrap((j + 4))))
    else:
        k = string_find(data, "\r\n\r\n", 0)
        if (k < 0):
            return -1
        else:
            return al_wrap((base + al_wrap((k + 4))))

# The last three stream bytes after appending data.
# local
def acr_tls__http_acc_tail(tail_2: str, data: str) -> str:
    if (al_len(data) >= 3):
        return al_sub(data, al_wrap((al_len(data) - 3)), al_len(data))
    else:
        j = (tail_2 + data)
        return al_sub(j, (al_wrap((al_len(j) - 3)) if (al_len(j) > 3) else 0), al_len(j))

# Join the received chunks once.
# local
def acr_tls__http_acc_bytes(a: AcrTls__HttpAcc) -> str:
    return bytes_concat(reverse(acr_tls__httpacc_chunks(a)))

# Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
# An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
# rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
# Transfer-Encoding.
# local
def acr_tls__http_acc_push(a: AcrTls__HttpAcc, data: str, max_len: int) -> AcrTls__HttpAcc | None:
    if al_num_eq(al_len(data), 0):
        return a
    else:
        base = acr_tls__httpacc_total(a)
        total = al_wrap((base + al_len(data)))
        chunks = cons(data, acr_tls__httpacc_chunks(a))
        if (total > max_len):
            return None
        elif (acr_tls__httpacc_body_start(a) >= 0):
            return acr_tls__make_httpacc(chunks, total, "", acr_tls__httpacc_body_start(a), acr_tls__httpacc_want(a))
        else:
            bs = acr_tls__http_acc_find_end(acr_tls__httpacc_tail(a), data, base)
            if (bs < 0):
                if (total > acr_tls__https_max_header()):
                    return None
                else:
                    return acr_tls__make_httpacc(chunks, total, acr_tls__http_acc_tail(acr_tls__httpacc_tail(a), data), -1, -1)
            elif (bs > acr_tls__https_max_header()):
                return None
            else:
                buf = bytes_concat(reverse(chunks))
                cl = acr_tls__parse_http_content_length(buf, 0, bs, -2)
                if al_num_eq(cl, -1):
                    return None
                elif al_num_eq(cl, -2):
                    return acr_tls__make_httpacc([buf], total, "", bs, -2)
                elif (al_wrap((bs + cl)) > max_len):
                    return None
                else:
                    return acr_tls__make_httpacc([buf], total, "", bs, al_wrap((bs + cl)))

# Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
# Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
# Application Data records are tolerated, so an empty-record peer fails fast.
# local
# !caps: !io
def acr_tls__acr_https_read_req_loop(conn: AcrTls__TLSConnection, deadline: int, acc: AcrTls__HttpAcc, max_len: int, rem_empty: int) -> tuple[AcrTls__TLSConnection, str] | None:
    if al_num_eq(acr_tls__httpacc_want(acc), -2):
        return cons(conn, acr_tls__http_acc_bytes(acc))
    elif ((acr_tls__httpacc_want(acc) >= 0) and
        (acr_tls__httpacc_total(acc) >= acr_tls__httpacc_want(acc))):
        return cons(conn, al_sub(acr_tls__http_acc_bytes(acc), 0, acr_tls__httpacc_want(acc)))
    else:
        rd = acr_tls__acr_tls_read(conn, acr_tls__tls_ms_left(deadline))
        if ((rd is None) or al_eq(tail(rd), sym("eof"))):
            return None
        elif al_num_eq(al_len(tail(rd)), 0):
            if (rem_empty <= 0):
                return None
            else:
                return acr_tls__acr_https_read_req_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
        else:
            next = acr_tls__http_acc_push(acc, tail(rd), max_len)
            if (next is None):
                return None
            else:
                return acr_tls__acr_https_read_req_loop(head(rd), deadline, next, max_len, 16)

# Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
# local
# !caps: (!io !fs-ro !actors !e)
def acr_tls__acr_https_handle_conn[R](fd: int, cert_der: str, priv_seed: str, handler: Callable[[dict[str, str]], dict[str, R]]) -> bool:
    conn = acr_tls__tls_server_hs(fd, acr_tls__tls_server_cfg(cert_der, priv_seed), acr_tls__tls_deadline(10000))
    if (conn is None):
        return None
    else:
        rd = acr_tls__acr_https_read_req_loop(conn, acr_tls__tls_deadline(30000), acr_tls__http_acc_new(), 4194304, 16)
        if (rd is None):
            return acr_tcp_close(acr_tls__tlsconnection_fd(conn))
        else:
            conn2 = head(rd)
            resp_wire = acr_tls__build_http_resp(acr_tls__call_http_handler(handler, tail(rd)))
            conn3 = acr_tls__acr_tls_write(conn2, resp_wire)
            if (conn3 is None):
                return None
            else:
                return acr_tls__acr_tls_close(conn3)

# Dispatch a simple HTTP/1.1 request as a string-valued map; headers are not exposed by this profile.
# local
# !caps: !e
def acr_tls__call_http_handler[R](handler: Callable[[dict[str, str]], dict[str, R]], data: str) -> dict[str, R]:
    nl = string_find(data, "\r\n", 0)
    line = ("" if (nl < 0) else al_sub(data, 0, nl))
    sp1 = bytes_find_byte(line, 0, 32)
    sp2 = (-1 if (sp1 < 0) else bytes_find_byte(line, al_wrap((sp1 + 1)), 32))
    method = ("" if (sp1 < 0) else al_sub(line, 0, sp1))
    fpath = ("" if (sp2 < 0) else al_sub(line, al_wrap((sp1 + 1)), sp2))
    qpos = bytes_find_byte(fpath, 0, 63)
    path = (fpath if (qpos < 0) else al_sub(fpath, 0, qpos))
    query = ("" if (qpos < 0) else al_sub(fpath, al_wrap((qpos + 1)), al_len(fpath)))
    start = acr_tls__find_http_body_start(data, 0)
    body = ("" if (start < 0) else al_sub(data, start, al_len(data)))
    return handler({sym(":method"): method, sym(":path"): path, sym(":query"): query, sym(":body"): body})

# Accept a header field value only if it is field-vchar, SP or HTAB throughout (RFC 9110 5.5): no CR or LF.
# local
def acr_tls__http_value_ok(s: str, i: int) -> bool:
    return (
        True
        if (i >= al_len(s))
        else (
            lambda c:
                (
                    acr_tls__http_value_ok(s, al_wrap((i + 1)))
                    if (al_num_eq(c, 9) or ((c >= 32) and (not al_num_eq(c, 127))))
                    else None
                )
        )(al_at(s, i))
    )

# True when s[i..) is all ASCII digits.
# local
def acr_tls__http_digits_ok(s: str, i: int) -> bool:
    return (
        True
        if (i >= al_len(s))
        else (
            (acr_tls__http_digits_ok(s, al_wrap((i + 1))) if (al_at(s, i) <= 57) else None)
            if (al_at(s, i) >= 48)
            else None
        )
    )

# Standard reason phrases for common codes; other valid codes get a neutral phrase.
# local
def acr_tls__http_reason(code: int) -> str:
    if al_num_eq(code, 200):
        return "OK"
    elif al_num_eq(code, 201):
        return "Created"
    elif al_num_eq(code, 204):
        return "No Content"
    elif al_num_eq(code, 301):
        return "Moved Permanently"
    elif al_num_eq(code, 302):
        return "Found"
    elif al_num_eq(code, 304):
        return "Not Modified"
    elif al_num_eq(code, 400):
        return "Bad Request"
    elif al_num_eq(code, 401):
        return "Unauthorized"
    elif al_num_eq(code, 403):
        return "Forbidden"
    elif al_num_eq(code, 404):
        return "Not Found"
    elif al_num_eq(code, 405):
        return "Method Not Allowed"
    elif al_num_eq(code, 413):
        return "Content Too Large"
    elif al_num_eq(code, 500):
        return "Internal Server Error"
    elif al_num_eq(code, 503):
        return "Service Unavailable"
    else:
        return "Status"

# Serialize a validated status line, Content-Type, exact Content-Length and body.
# local
def acr_tls__http_resp_wire(code: int, ct: str, body: str) -> str:
    return ("HTTP/1.1 " + acr_tls__number_to_string(code) + " " + acr_tls__http_reason(code) + "\r\n" + "Content-Type: " + ct + "\r\n" + "Content-Length: " + acr_tls__number_to_string(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body)

# Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string), a Content-Type
# that is not one header field value, or a non-string body becomes a 500, so handler output that echoes
# request data can never split the response or inject headers.
# local
def acr_tls__build_http_resp[V](resp: dict[str, V]) -> str:
    status = (resp.get(sym(":status")) if (sym(":status") in resp) else 200)
    body = (resp.get(sym(":body")) if (sym(":body") in resp) else "")
    ct = (resp.get(sym(":content-type")) if (sym(":content-type") in resp) else "text/plain")
    code = (al_int(status) if (numberp(status) and (status >= 100) and (status <= 999)) else (al_int(status) if (stringp(status) and
        al_num_eq(al_len(status), 3) and
        al_truthy(acr_tls__http_digits_ok(status, 0)) and
        (not al_num_eq(al_at(status, 0), 48))) else -1))
    if ((code > 0) and
        stringp(body) and
        stringp(ct) and
        (al_len(ct) > 0) and
        al_truthy(acr_tls__http_value_ok(ct, 0))):
        return acr_tls__http_resp_wire(code, ct, body)
    else:
        return acr_tls__http_resp_wire(500, "text/plain", "Internal Server Error")

# Make HTTPS GET request (unpinned).
# !caps: (!io !fs-ro)
def acr_tls__acr_https_get(host: str, port: int, path: str) -> str | None:
    return acr_tls__acr_https_request(host, port, "GET", path, "", 10000)

# Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
# !caps: (!io !fs-ro)
def acr_tls__acr_https_get_pinned(host: str, port: int, path: str, expected_pub: str) -> str | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__acr_https_request_impl(host, port, "GET", path, "", expected_pub, 10000)

# Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
# !caps: (!io !fs-ro)
def acr_tls__acr_https_get_ca(host: str, port: int, path: str, ca_pem_or_path: str) -> str | None:
    return acr_tls__acr_https_request_ca(host, port, host, "GET", path, "", ca_pem_or_path, 10000)

# Find the offset after the HTTP header terminator, or -1 when incomplete.
# local
def acr_tls__find_http_body_start(resp: str, i: int) -> int:
    end = string_find(resp, "\r\n\r\n", i)
    if (end < 0):
        return -1
    else:
        return al_wrap((end + 4))

# Accept only trailing spaces/tabs after the decimal header value.
# local
def acr_tls__http_ows_only(s: str, i: int, end: int) -> bool:
    return (
        True
        if al_num_eq(i, end)
        else (
            lambda c:
                (
                    acr_tls__http_ows_only(s, al_wrap((i + 1)), end)
                    if (al_num_eq(c, 32) or al_num_eq(c, 9))
                    else None
                )
        )(al_at(s, i))
    )

# Parse a bounded decimal Content-Length with optional whitespace on either side.
# local
def acr_tls__parse_cl_digits(s: str, i: int, end: int, acc: int, seen: bool) -> int:
    if (i >= end):
        if al_truthy(seen):
            return acc
        else:
            return -1
    else:
        c = al_at(s, i)
        if ((c >= 48) and (c <= 57)):
            if (acc > 419430):
                return -1
            else:
                v = al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48))))
                if (v > 4194304):
                    return -1
                else:
                    return acr_tls__parse_cl_digits(s, al_wrap((i + 1)), end, v, True)
        elif (al_num_eq(c, 32) or al_num_eq(c, 9)):
            if al_truthy(seen):
                if al_truthy(acr_tls__http_ows_only(s, al_wrap((i + 1)), end)):
                    return acc
                else:
                    return -1
            else:
                return acr_tls__parse_cl_digits(s, al_wrap((i + 1)), end, acc, None)
        else:
            return -1

# Case-insensitive prefix check for "content-length:" at s[i..end).
# local
def acr_tls__is_cl_header_at(s: str, i: int, end: int, pat: str, j: int) -> bool:
    if (j >= al_len(pat)):
        return True
    elif (al_wrap((i + j)) >= end):
        return None
    else:
        c = al_at(s, al_wrap((i + j)))
        lc = (al_wrap((c + 32)) if ((c >= 65) and (c <= 90)) else c)
        if al_num_eq(lc, al_at(pat, j)):
            return acr_tls__is_cl_header_at(s, i, end, pat, al_wrap((j + 1)))
        else:
            return None

# Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
# Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
# local
def acr_tls__parse_http_content_length(hdrs: str, i: int, end: int, found: int) -> int:
    if (i >= end):
        return found
    else:
        nl0 = bytes_find_byte(hdrs, i, 10)
        next_i = (end if ((nl0 < 0) or (nl0 >= end)) else al_wrap((nl0 + 1)))
        if al_truthy(acr_tls__is_cl_header_at(hdrs, i, end, "transfer-encoding:", 0)):
            return -1
        elif al_truthy(acr_tls__is_cl_header_at(hdrs, i, end, "content-length:", 0)):
            if (not al_num_eq(found, -2)):
                return -1
            else:
                v = (
                    -1
                    if ((nl0 < al_wrap((i + 16))) or (not al_num_eq(al_at(hdrs, al_wrap((nl0 - 1))), 13)))
                    else acr_tls__parse_cl_digits(hdrs, al_wrap((i + 15)), al_wrap((nl0 - 1)), 0, None)
                )
                if (v < 0):
                    return -1
                else:
                    return acr_tls__parse_http_content_length(hdrs, next_i, end, v)
        else:
            return acr_tls__parse_http_content_length(hdrs, next_i, end, found)

# Return t if every byte of s[i..n) is printable non-whitespace ASCII (safe for HTTP request line/Host).
# local
def acr_tls__https_wire_atom_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((lambda b: (al_bool((b <= 32)) or al_bool(al_num_eq(b, 127))))(al_at(s, i))):
        return None
    else:
        return acr_tls__https_wire_atom_loop(s, al_wrap((i + 1)), n)

# Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes.
# local
def acr_tls__https_wire_atom_p(s: str) -> bool:
    return (acr_tls__https_wire_atom_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None)

# Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
# linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
# local
# !caps: !io
def acr_tls__acr_https_read_loop(conn: AcrTls__TLSConnection, deadline: int, acc: AcrTls__HttpAcc, max_len: int, rem_empty: int) -> tuple[AcrTls__TLSConnection, str] | None:
    if ((acr_tls__httpacc_want(acc) >= 0) and
        (acr_tls__httpacc_total(acc) >= acr_tls__httpacc_want(acc))):
        return cons(conn, acr_tls__http_acc_bytes(acc))
    else:
        rd = acr_tls__acr_tls_read(conn, acr_tls__tls_ms_left(deadline))
        if (rd is None):
            return None
        elif al_eq(tail(rd), sym("eof")):
            return cons(head(rd), acr_tls__http_acc_bytes(acc))
        elif al_num_eq(al_len(tail(rd)), 0):
            if (rem_empty <= 0):
                return None
            else:
                return acr_tls__acr_https_read_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
        else:
            next = acr_tls__http_acc_push(acc, tail(rd), max_len)
            if (next is None):
                return None
            else:
                return acr_tls__acr_https_read_loop(head(rd), deadline, next, max_len, 16)

# A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
# empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
# request or response line.
# local
def acr_tls__https_self_check() -> bool:
    a1 = acr_tls__http_acc_push(acr_tls__http_acc_new(), "GET / HTTP/1.1\r\nContent-Length: 3\r", 4194304)
    a2 = (None if (a1 is None) else acr_tls__http_acc_push(a1, "\n\r", 4194304))
    a3 = (None if (a2 is None) else acr_tls__http_acc_push(a2, "\nab", 4194304))
    a4 = (None if (a3 is None) else acr_tls__http_acc_push(a3, "c", 4194304))
    a5 = (None if (a4 is None) else acr_tls__http_acc_push(a4, "", 4194304))
    bad_ct = acr_tls__build_http_resp({sym(":status"): "200", sym(":content-type"): "text/html\r\nSet-Cookie: a=b", sym(":body"): "x"})
    ok = acr_tls__build_http_resp({sym(":status"): "404", sym(":body"): "none"})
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
                                                                                    al_bool((not al_truthy(acr_tls__https_wire_atom_p("/a\r\nX: y")))) and
                                                                                    al_bool((not al_truthy(acr_tls__https_wire_atom_p("GE T"))))
                                                                                )
                                                                                if al_truthy(acr_tls__https_wire_atom_p("/ok?x=1"))
                                                                                else None
                                                                            )
                                                                            if al_num_eq(string_find(acr_tls__build_http_resp({sym(":status"): "2x0", sym(":body"): ""}), "HTTP/1.1 500 ", 0), 0)
                                                                            else None
                                                                        )
                                                                        if al_num_eq(string_find(ok, "HTTP/1.1 404 Not Found\r\n", 0), 0)
                                                                        else None
                                                                    )
                                                                    if (string_find(bad_ct, "Set-Cookie", 0) < 0)
                                                                    else None
                                                                )
                                                                if al_num_eq(string_find(bad_ct, "HTTP/1.1 500 ", 0), 0)
                                                                else None
                                                            )
                                                            if (acr_tls__http_acc_push(acr_tls__http_acc_new(), "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n", 4194304) is None)
                                                            else None
                                                        )
                                                        if (acr_tls__http_acc_push(acr_tls__http_acc_new(), "POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n", 4194304) is None)
                                                        else None
                                                    )
                                                    if (acr_tls__http_acc_push(acr_tls__http_acc_new(), acr_tls__zero_bytes(65537), 4194304) is None)
                                                    else None
                                                )
                                                if al_num_eq(al_len(acr_tls__httpacc_chunks(a5)), al_len(acr_tls__httpacc_chunks(a4)))
                                                else None
                                            )
                                            if al_num_eq(acr_tls__httpacc_total(a5), 40)
                                            else None
                                        )
                                        if (not (a5 is None))
                                        else None
                                    )
                                    if al_equal(al_sub(acr_tls__http_acc_bytes(a4), 0, 40), "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc")
                                    else None
                                )
                                if (not (a4 is None))
                                else None
                            )
                            if al_num_eq(acr_tls__httpacc_total(a3), 39)
                            else None
                        )
                        if al_num_eq(acr_tls__httpacc_want(a3), 40)
                        else None
                    )
                    if al_num_eq(acr_tls__httpacc_body_start(a3), 37)
                    else None
                )
                if (not (a3 is None))
                else None
            )
            if (acr_tls__httpacc_body_start(a2) < 0)
            else None
        )
        if (not (a2 is None))
        else None
    )

# Internal HTTPS request implementation with optional Ed25519 pubkey pinning. timeout-ms bounds the
# whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
# local
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request_impl(host: str, port: int, method: str, path: str, body: str, pin_pub: str, timeout_ms: int) -> str | None:
    req_path = (path if (al_len(path) > 0) else "/")
    if (not (al_truthy(acr_tls__https_wire_atom_p(host)) and
        al_truthy(acr_tls__https_wire_atom_p(method)) and
        al_truthy(acr_tls__https_wire_atom_p(req_path)))):
        return None
    else:
        deadline = acr_tls__tls_deadline(timeout_ms)
        conn = (
            acr_tls__acr_tls_connect_pinned(host, port, pin_pub, timeout_ms)
            if (al_len(pin_pub) > 0)
            else acr_tls__acr_tls_connect(host, port, timeout_ms)
        )
        return acr_tls__acr_https_request_connection(conn, host, method, req_path, body, deadline)

# Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
# local
# !caps: !io
def acr_tls__acr_https_request_connection(conn: AcrTls__TLSConnection | None, host: str, method: str, path: str, body: str, deadline: int) -> str | None:
    req_path = (path if (al_len(path) > 0) else "/")
    if ((conn is None) or
        (not (al_truthy(acr_tls__https_wire_atom_p(host)) and
            al_truthy(acr_tls__https_wire_atom_p(method)) and
            al_truthy(acr_tls__https_wire_atom_p(req_path))))):
        if (conn is None):
            return None
        else:
            _ = acr_tcp_close(acr_tls__tlsconnection_fd(conn))
            return None
    else:
        req = (method + " " + req_path + " HTTP/1.1\r\n" + "Host: " + host + "\r\n" + "Content-Length: " + acr_tls__number_to_string(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body)
        conn2 = acr_tls__acr_tls_write(conn, req)
        if (conn2 is None):
            return None
        else:
            rd_result = acr_tls__acr_https_read_loop(conn2, deadline, acr_tls__http_acc_new(), 4194304, 16)
            if (rd_result is None):
                _ = acr_tcp_close(acr_tls__tlsconnection_fd(conn2))
                return None
            else:
                conn3 = head(rd_result)
                resp = tail(rd_result)
                acr_tls__acr_tls_close(conn3)
                bs = acr_tls__find_http_body_start(resp, 0)
                if (bs < 0):
                    return None
                else:
                    cl = acr_tls__parse_http_content_length(resp, 0, bs, -2)
                    got_body = al_sub(resp, bs, al_len(resp))
                    if al_num_eq(cl, -1):
                        return None
                    elif ((cl >= 0) and (not al_num_eq(al_len(got_body), cl))):
                        return None
                    else:
                        return got_body

# Make HTTPS request (unpinned). Returns verified response body or nil.
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request(host: str, port: int, method: str, path: str, body: str, timeout_ms: int) -> str | None:
    return acr_tls__acr_https_request_impl(host, port, method, path, body, "", timeout_ms)

# Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request_pinned(host: str, port: int, method: str, path: str, body: str, expected_pub: str, timeout_ms: int) -> str | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__acr_https_request_impl(host, port, method, path, body, expected_pub, timeout_ms)

# Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110.
# local
def acr_tls__https_host_header(sni: str) -> str:
    if ((bytes_find_byte(sni, 0, 58) >= 0) and
        (not ((al_len(sni) >= 2) and
            al_num_eq(al_at(sni, 0), 91) and
            al_num_eq(al_at(sni, al_wrap((al_len(sni) - 1))), 93)))):
        return ("[" + sni + "]")
    else:
        return sni

# Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
# Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request_ca(host: str, port: int, sni: str, method: str, path: str, body: str, ca_pem_or_path: str, timeout_ms: int) -> str | None:
    req_path = (path if (al_len(path) > 0) else "/")
    if (not (al_truthy(acr_tls__https_wire_atom_p(host)) and
        al_truthy(acr_tls__https_wire_atom_p(sni)) and
        al_truthy(acr_tls__https_wire_atom_p(method)) and
        al_truthy(acr_tls__https_wire_atom_p(req_path)))):
        return None
    else:
        deadline = acr_tls__tls_deadline(timeout_ms)
        pem = acr_tls__x509_load_ca_argument(ca_pem_or_path)
        return acr_tls__acr_https_request_connection(acr_tls__tls_connect_impl(host, port, acr_tls__tls_client_cfg(sni, "", pem, True), timeout_ms), acr_tls__https_host_header(sni), method, req_path, body, deadline)

