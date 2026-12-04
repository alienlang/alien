# [Alien pure view (python) | 292 fns, 6 structs | 46 effectful]
# effects: spawn=2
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

# export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-accept, acr-tls-read, acr-tls-write, acr-tls-close, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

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

# Parse an RFC 4291 IPv6 literal (supporting :: compression and optional brackets) to 16 bytes, or nil.
# local
def acr_tls__parse_ipv6_bytes(s0: str) -> str | None:
    n0 = al_len(s0)
    s = (
        al_sub(s0, 1, al_wrap((n0 - 1)))
        if ((n0 >= 2) and al_num_eq(al_at(s0, 0), 91) and al_num_eq(al_at(s0, al_wrap((n0 - 1))), 93))
        else s0
    )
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

# Match one RFC 6125 DNS identity (exact or single left-most wildcard), rejecting IP literals and NULs.
# local
def acr_tls__hostname_dns_pattern_match(host: str, pattern: str) -> bool:
    if (al_num_eq(al_len(host), 0) or
        al_num_eq(al_len(pattern), 0) or
        (bytes_find_byte(host, 0, 0) >= 0) or
        (bytes_find_byte(pattern, 0, 0) >= 0) or
        al_truthy(acr_tls__hostname_ip_literal(host)) or
        al_truthy(acr_tls__hostname_ip_literal(pattern))):
        return None
    elif (not ((al_len(pattern) > 2) and
        al_num_eq(al_at(pattern, 0), 42) and
        al_num_eq(al_at(pattern, 1), 46))):
        return acr_tls__dns_equal(host, pattern)
    else:
        suffix = al_sub(pattern, 1, al_len(pattern))
        dot2 = bytes_find_byte(suffix, 1, 46)
        split = bytes_find_byte(host, 0, 46)
        return (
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

# Ed25519 scalar reduction uses exact local arithmetic and crosses function boundaries as bytes.
# Each macro evaluates its input once; field arithmetic itself uses bounded fixnums.
# macro
def acr_tls__exact_to_bytes32(value):
    return [sym("let*"), [[sym("number#"), value], [sym("radix#"), 18446744073709551616], [sym("hi#"), [sym("/"), sym("number#"), sym("radix#")]], [sym("hi2#"), [sym("/"), sym("hi#"), sym("radix#")]]], [sym("cat"), [sym("bytes-u64"), [sym("mod"), sym("number#"), sym("radix#")]], [sym("bytes-u64"), [sym("mod"), sym("hi#"), sym("radix#")]], [sym("bytes-u64"), [sym("mod"), sym("hi2#"), sym("radix#")]], [sym("bytes-u64"), [sym("/"), sym("hi2#"), sym("radix#")]]]]

# Load four exact little-endian words, without introducing a fixnum guard on the result.
# macro
def acr_tls__bytes32_to_exact(value):
    return [sym("let"), [[sym("input#"), value], [sym("radix#"), 18446744073709551616]], [sym("+"), [sym("bytes-u64-at"), sym("input#"), 0], [sym("*"), sym("radix#"), [sym("+"), [sym("bytes-u64-at"), sym("input#"), 8], [sym("*"), sym("radix#"), [sym("+"), [sym("bytes-u64-at"), sym("input#"), 16], [sym("*"), sym("radix#"), [sym("bytes-u64-at"), sym("input#"), 24]]]]]]]]

# Mask a fixnum to the low 32 bits.
# local
def acr_tls__u32(x: int) -> int:
    return (x & 4294967295)

# Add words modulo 2^32 while staying in the fixnum range.
# local
def acr_tls__u32_plus_(a: int, b: int) -> int:
    return acr_tls__u32(al_wrap((a + b)))

# Rotate the 32-bit ChaCha word within the fixnum range.
# local
def acr_tls__u32_rotl(v: int, n: int) -> int:
    return acr_tls__u32((al_wrap((v << (n & 63))) | (v >> (al_wrap((32 - n)) & 63))))

# Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
# local
def acr_tls__zero_bytes(n: int) -> str:
    if (n <= 8):
        return al_sub(bytes_u64(0), 0, n)
    else:
        return (bytes_u64(0) + acr_tls__zero_bytes(al_wrap((n - 8))))

# Fifteen radix-2^17 limbs span exactly 255 bits. 2^255 folds to 19 modulo p.
type AcrTls__Field = list[int]

# Carry base-2^17 digits toward the high limb, wrapping the final carry at coefficient 19.
# local
# !unique: v: !i64-vec, -> !i64-vec
def acr_tls__fp_carry(v: list[int], i: int, c: int) -> list[int]:
    if al_num_eq(i, 15):
        return map_put(v, 0, al_wrap((v[0] + al_wrap((c * 19)))))
    else:
        x = al_wrap((al_vec_ref(v, i) + c))
        v_2: list[int] = map_put(v, i, (x & 131071))  # !unique
        return acr_tls__fp_carry(v_2, al_wrap((i + 1)), (x >> 17))

# Normalize a convolution without any secret-dependent carry termination.
# local
# !unique: v: !i64-vec
def acr_tls__fp_normalize(v: list[int]) -> list[int]:
    v_2: list[int] = acr_tls__fp_carry(v, 0, 0)  # !unique
    v_3: list[int] = acr_tls__fp_carry(v_2, 0, 0)  # !unique
    return acr_tls__fp_carry(v_3, 0, 0)

# Add or subtract limbs, keeping the intermediate within the fixed carry-pass bounds.
# local
# !unique: v: !i64-vec
def acr_tls__fp_addsub(a: AcrTls__Field, b: AcrTls__Field, sign: int, v: list[int], i: int) -> AcrTls__Field:
    if al_num_eq(i, 15):
        return acr_tls__fp_normalize(v)
    else:
        x = al_wrap((al_vec_ref(a, i) + al_wrap((sign * al_vec_ref(b, i)))))
        v_2: list[int] = map_put(v, i, x)  # !unique
        return acr_tls__fp_addsub(a, b, sign, v_2, al_wrap((i + 1)))

# Add two field elements modulo p.
# local
def acr_tls__fp_add(a: AcrTls__Field, b: AcrTls__Field) -> AcrTls__Field:
    return acr_tls__fp_addsub(a, b, 1, ([0] * 15), 0)

# Subtract two field elements modulo p.
# local
def acr_tls__fp_sub(a: AcrTls__Field, b: AcrTls__Field) -> AcrTls__Field:
    return acr_tls__fp_addsub(a, b, -1, ([0] * 15), 0)

# Reduced schoolbook product. In coefficient k, terms with i+j=k+15 contribute 19*a[i]*b[j].
# Each coefficient is below 15*19*2^34 < 2^43, well within signed fixnums.
# local
def acr_tls__fp_mul(a: AcrTls__Field, b: AcrTls__Field) -> AcrTls__Field:
    a0 = a[0]
    a1 = a[1]
    a2 = a[2]
    a3 = a[3]
    a4 = a[4]
    a5 = a[5]
    a6 = a[6]
    a7 = a[7]
    a8 = a[8]
    a9 = a[9]
    a10 = a[10]
    a11 = a[11]
    a12 = a[12]
    a13 = a[13]
    a14 = a[14]
    b0 = b[0]
    b1 = b[1]
    b2 = b[2]
    b3 = b[3]
    b4 = b[4]
    b5 = b[5]
    b6 = b[6]
    b7 = b[7]
    b8 = b[8]
    b9 = b[9]
    b10 = b[10]
    b11 = b[11]
    b12 = b[12]
    b13 = b[13]
    b14 = b[14]
    v: list[int] = list([
        al_wrap((al_wrap((a0 * b0)) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a1 * b14)) + al_wrap((al_wrap((a2 * b13)) + al_wrap((a3 * b12)))))) + al_wrap((al_wrap((al_wrap((a4 * b11)) + al_wrap((a5 * b10)))) + al_wrap((al_wrap((a6 * b9)) + al_wrap((a7 * b8)))))))) + al_wrap((al_wrap((al_wrap((a8 * b7)) + al_wrap((al_wrap((a9 * b6)) + al_wrap((a10 * b5)))))) + al_wrap((al_wrap((al_wrap((a11 * b4)) + al_wrap((a12 * b3)))) + al_wrap((al_wrap((a13 * b2)) + al_wrap((a14 * b1)))))))))))))),
        al_wrap((al_wrap((al_wrap((a0 * b1)) + al_wrap((a1 * b0)))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a2 * b14)) + al_wrap((al_wrap((a3 * b13)) + al_wrap((a4 * b12)))))) + al_wrap((al_wrap((a5 * b11)) + al_wrap((al_wrap((a6 * b10)) + al_wrap((a7 * b9)))))))) + al_wrap((al_wrap((al_wrap((a8 * b8)) + al_wrap((al_wrap((a9 * b7)) + al_wrap((a10 * b6)))))) + al_wrap((al_wrap((al_wrap((a11 * b5)) + al_wrap((a12 * b4)))) + al_wrap((al_wrap((a13 * b3)) + al_wrap((a14 * b2)))))))))))))),
        al_wrap((al_wrap((al_wrap((a0 * b2)) + al_wrap((al_wrap((a1 * b1)) + al_wrap((a2 * b0)))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a3 * b14)) + al_wrap((al_wrap((a4 * b13)) + al_wrap((a5 * b12)))))) + al_wrap((al_wrap((a6 * b11)) + al_wrap((al_wrap((a7 * b10)) + al_wrap((a8 * b9)))))))) + al_wrap((al_wrap((al_wrap((a9 * b8)) + al_wrap((al_wrap((a10 * b7)) + al_wrap((a11 * b6)))))) + al_wrap((al_wrap((a12 * b5)) + al_wrap((al_wrap((a13 * b4)) + al_wrap((a14 * b3)))))))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((a0 * b3)) + al_wrap((a1 * b2)))) + al_wrap((al_wrap((a2 * b1)) + al_wrap((a3 * b0)))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a4 * b14)) + al_wrap((a5 * b13)))) + al_wrap((al_wrap((a6 * b12)) + al_wrap((al_wrap((a7 * b11)) + al_wrap((a8 * b10)))))))) + al_wrap((al_wrap((al_wrap((a9 * b9)) + al_wrap((al_wrap((a10 * b8)) + al_wrap((a11 * b7)))))) + al_wrap((al_wrap((a12 * b6)) + al_wrap((al_wrap((a13 * b5)) + al_wrap((a14 * b4)))))))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((a0 * b4)) + al_wrap((a1 * b3)))) + al_wrap((al_wrap((a2 * b2)) + al_wrap((al_wrap((a3 * b1)) + al_wrap((a4 * b0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a5 * b14)) + al_wrap((a6 * b13)))) + al_wrap((al_wrap((a7 * b12)) + al_wrap((al_wrap((a8 * b11)) + al_wrap((a9 * b10)))))))) + al_wrap((al_wrap((al_wrap((a10 * b9)) + al_wrap((a11 * b8)))) + al_wrap((al_wrap((a12 * b7)) + al_wrap((al_wrap((a13 * b6)) + al_wrap((a14 * b5)))))))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((a0 * b5)) + al_wrap((al_wrap((a1 * b4)) + al_wrap((a2 * b3)))))) + al_wrap((al_wrap((a3 * b2)) + al_wrap((al_wrap((a4 * b1)) + al_wrap((a5 * b0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a6 * b14)) + al_wrap((a7 * b13)))) + al_wrap((al_wrap((a8 * b12)) + al_wrap((a9 * b11)))))) + al_wrap((al_wrap((al_wrap((a10 * b10)) + al_wrap((a11 * b9)))) + al_wrap((al_wrap((a12 * b8)) + al_wrap((al_wrap((a13 * b7)) + al_wrap((a14 * b6)))))))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((a0 * b6)) + al_wrap((al_wrap((a1 * b5)) + al_wrap((a2 * b4)))))) + al_wrap((al_wrap((al_wrap((a3 * b3)) + al_wrap((a4 * b2)))) + al_wrap((al_wrap((a5 * b1)) + al_wrap((a6 * b0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a7 * b14)) + al_wrap((a8 * b13)))) + al_wrap((al_wrap((a9 * b12)) + al_wrap((a10 * b11)))))) + al_wrap((al_wrap((al_wrap((a11 * b10)) + al_wrap((a12 * b9)))) + al_wrap((al_wrap((a13 * b8)) + al_wrap((a14 * b7)))))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b7)) + al_wrap((a1 * b6)))) + al_wrap((al_wrap((a2 * b5)) + al_wrap((a3 * b4)))))) + al_wrap((al_wrap((al_wrap((a4 * b3)) + al_wrap((a5 * b2)))) + al_wrap((al_wrap((a6 * b1)) + al_wrap((a7 * b0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((a8 * b14)) + al_wrap((al_wrap((a9 * b13)) + al_wrap((a10 * b12)))))) + al_wrap((al_wrap((al_wrap((a11 * b11)) + al_wrap((a12 * b10)))) + al_wrap((al_wrap((a13 * b9)) + al_wrap((a14 * b8)))))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b8)) + al_wrap((a1 * b7)))) + al_wrap((al_wrap((a2 * b6)) + al_wrap((a3 * b5)))))) + al_wrap((al_wrap((al_wrap((a4 * b4)) + al_wrap((a5 * b3)))) + al_wrap((al_wrap((a6 * b2)) + al_wrap((al_wrap((a7 * b1)) + al_wrap((a8 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((a9 * b14)) + al_wrap((al_wrap((a10 * b13)) + al_wrap((a11 * b12)))))) + al_wrap((al_wrap((a12 * b11)) + al_wrap((al_wrap((a13 * b10)) + al_wrap((a14 * b9)))))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b9)) + al_wrap((a1 * b8)))) + al_wrap((al_wrap((a2 * b7)) + al_wrap((al_wrap((a3 * b6)) + al_wrap((a4 * b5)))))))) + al_wrap((al_wrap((al_wrap((a5 * b4)) + al_wrap((a6 * b3)))) + al_wrap((al_wrap((a7 * b2)) + al_wrap((al_wrap((a8 * b1)) + al_wrap((a9 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((a10 * b14)) + al_wrap((a11 * b13)))) + al_wrap((al_wrap((a12 * b12)) + al_wrap((al_wrap((a13 * b11)) + al_wrap((a14 * b10)))))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b10)) + al_wrap((a1 * b9)))) + al_wrap((al_wrap((a2 * b8)) + al_wrap((al_wrap((a3 * b7)) + al_wrap((a4 * b6)))))))) + al_wrap((al_wrap((al_wrap((a5 * b5)) + al_wrap((al_wrap((a6 * b4)) + al_wrap((a7 * b3)))))) + al_wrap((al_wrap((a8 * b2)) + al_wrap((al_wrap((a9 * b1)) + al_wrap((a10 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((a11 * b14)) + al_wrap((a12 * b13)))) + al_wrap((al_wrap((a13 * b12)) + al_wrap((a14 * b11)))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b11)) + al_wrap((al_wrap((a1 * b10)) + al_wrap((a2 * b9)))))) + al_wrap((al_wrap((a3 * b8)) + al_wrap((al_wrap((a4 * b7)) + al_wrap((a5 * b6)))))))) + al_wrap((al_wrap((al_wrap((a6 * b5)) + al_wrap((al_wrap((a7 * b4)) + al_wrap((a8 * b3)))))) + al_wrap((al_wrap((a9 * b2)) + al_wrap((al_wrap((a10 * b1)) + al_wrap((a11 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((a12 * b14)) + al_wrap((al_wrap((a13 * b13)) + al_wrap((a14 * b12)))))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b12)) + al_wrap((al_wrap((a1 * b11)) + al_wrap((a2 * b10)))))) + al_wrap((al_wrap((a3 * b9)) + al_wrap((al_wrap((a4 * b8)) + al_wrap((a5 * b7)))))))) + al_wrap((al_wrap((al_wrap((a6 * b6)) + al_wrap((al_wrap((a7 * b5)) + al_wrap((a8 * b4)))))) + al_wrap((al_wrap((al_wrap((a9 * b3)) + al_wrap((a10 * b2)))) + al_wrap((al_wrap((a11 * b1)) + al_wrap((a12 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((a13 * b14)) + al_wrap((a14 * b13)))))))),
        al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b13)) + al_wrap((al_wrap((a1 * b12)) + al_wrap((a2 * b11)))))) + al_wrap((al_wrap((al_wrap((a3 * b10)) + al_wrap((a4 * b9)))) + al_wrap((al_wrap((a5 * b8)) + al_wrap((a6 * b7)))))))) + al_wrap((al_wrap((al_wrap((a7 * b6)) + al_wrap((al_wrap((a8 * b5)) + al_wrap((a9 * b4)))))) + al_wrap((al_wrap((al_wrap((a10 * b3)) + al_wrap((a11 * b2)))) + al_wrap((al_wrap((a12 * b1)) + al_wrap((a13 * b0)))))))))) + al_wrap((19 * al_wrap((a14 * b14)))))),
        al_wrap((al_wrap((al_wrap((al_wrap((a0 * b14)) + al_wrap((al_wrap((a1 * b13)) + al_wrap((a2 * b12)))))) + al_wrap((al_wrap((al_wrap((a3 * b11)) + al_wrap((a4 * b10)))) + al_wrap((al_wrap((a5 * b9)) + al_wrap((a6 * b8)))))))) + al_wrap((al_wrap((al_wrap((al_wrap((a7 * b7)) + al_wrap((a8 * b6)))) + al_wrap((al_wrap((a9 * b5)) + al_wrap((a10 * b4)))))) + al_wrap((al_wrap((al_wrap((a11 * b3)) + al_wrap((a12 * b2)))) + al_wrap((al_wrap((a13 * b1)) + al_wrap((a14 * b0))))))))))
    ])  # !unique
    return acr_tls__fp_normalize(v)

# Multiply by the public Montgomery coefficient without a full convolution.
# local
# !unique: v: !i64-vec
def acr_tls__fp_scale_loop(a: AcrTls__Field, k: int, v: list[int], i: int) -> AcrTls__Field:
    if al_num_eq(i, 15):
        return acr_tls__fp_normalize(v)
    else:
        v_2: list[int] = map_put(v, i, al_wrap((k * al_vec_ref(a, i))))  # !unique
        return acr_tls__fp_scale_loop(a, k, v_2, al_wrap((i + 1)))

# Build the public field constants smaller than one limb.
# local
def acr_tls__fp_small(x: int) -> AcrTls__Field:
    return map_put(([0] * 15), 0, x)

# Load successive 17-bit little-endian digits, ignoring bit 255.
# local
# !unique: v: !i64-vec
def acr_tls__fp_load(s: str, i: int, v: list[int]) -> AcrTls__Field:
    if al_num_eq(i, 15):
        return v
    else:
        bit = al_wrap((i * 17))
        off = (bit >> 3)
        x = (al_at(s, off) | (al_wrap((al_at(s, al_wrap((off + 1))) << 8)) | al_wrap((al_at(s, al_wrap((off + 2))) << 16))))
        v_2: list[int] = map_put(v, i, ((x >> ((bit & 7) & 63)) & 131071))  # !unique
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

# Select complete field coordinates with a mask, not a branch on an X25519 scalar bit.
# local
# !unique: v: !i64-vec
def acr_tls__fp_select_loop(a: AcrTls__Field, b: AcrTls__Field, mask: int, v: list[int], i: int) -> AcrTls__Field:
    if al_num_eq(i, 15):
        return v
    else:
        x = al_vec_ref(a, i)
        y = al_vec_ref(b, i)
        v_2: list[int] = map_put(v, i, (x ^ (mask & (x ^ y))))  # !unique
        return acr_tls__fp_select_loop(a, b, mask, v_2, al_wrap((i + 1)))

# Keep the first coordinate for bit zero or the second for bit one.
# local
def acr_tls__fp_select(a: AcrTls__Field, b: AcrTls__Field, bit: int) -> AcrTls__Field:
    return acr_tls__fp_select_loop(a, b, al_wrap((-bit)), ([0] * 15), 0)

# Square in radix 2^17. Off-diagonal terms occur twice; terms beyond limb 14 fold by 19.
# The access pattern is fixed and the coefficient bound matches fp-mul.
# local
def acr_tls__fp_square(a: AcrTls__Field) -> AcrTls__Field:
    a0 = a[0]
    a1 = a[1]
    a2 = a[2]
    a3 = a[3]
    a4 = a[4]
    a5 = a[5]
    a6 = a[6]
    a7 = a[7]
    a8 = a[8]
    a9 = a[9]
    a10 = a[10]
    a11 = a[11]
    a12 = a[12]
    a13 = a[13]
    a14 = a[14]
    v: list[int] = list([
        al_wrap((al_wrap((a0 * a0)) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a1 * a14)) + al_wrap((al_wrap((a2 * a13)) + al_wrap((a3 * a12)))))) + al_wrap((al_wrap((al_wrap((a4 * a11)) + al_wrap((a5 * a10)))) + al_wrap((al_wrap((a6 * a9)) + al_wrap((a7 * a8)))))))))))),
        al_wrap((al_wrap((2 * al_wrap((a0 * a1)))) + al_wrap((al_wrap((19 * al_wrap((a8 * a8)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a2 * a14)) + al_wrap((al_wrap((a3 * a13)) + al_wrap((a4 * a12)))))) + al_wrap((al_wrap((a5 * a11)) + al_wrap((al_wrap((a6 * a10)) + al_wrap((a7 * a9)))))))))))))),
        al_wrap((al_wrap((a1 * a1)) + al_wrap((al_wrap((2 * al_wrap((a0 * a2)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a3 * a14)) + al_wrap((al_wrap((a4 * a13)) + al_wrap((a5 * a12)))))) + al_wrap((al_wrap((a6 * a11)) + al_wrap((al_wrap((a7 * a10)) + al_wrap((a8 * a9)))))))))))))),
        al_wrap((al_wrap((2 * al_wrap((al_wrap((a0 * a3)) + al_wrap((a1 * a2)))))) + al_wrap((al_wrap((19 * al_wrap((a9 * a9)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a4 * a14)) + al_wrap((a5 * a13)))) + al_wrap((al_wrap((a6 * a12)) + al_wrap((al_wrap((a7 * a11)) + al_wrap((a8 * a10)))))))))))))),
        al_wrap((al_wrap((a2 * a2)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((a0 * a4)) + al_wrap((a1 * a3)))))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a5 * a14)) + al_wrap((a6 * a13)))) + al_wrap((al_wrap((a7 * a12)) + al_wrap((al_wrap((a8 * a11)) + al_wrap((a9 * a10)))))))))))))),
        al_wrap((al_wrap((2 * al_wrap((al_wrap((a0 * a5)) + al_wrap((al_wrap((a1 * a4)) + al_wrap((a2 * a3)))))))) + al_wrap((al_wrap((19 * al_wrap((a10 * a10)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a6 * a14)) + al_wrap((a7 * a13)))) + al_wrap((al_wrap((a8 * a12)) + al_wrap((a9 * a11)))))))))))),
        al_wrap((al_wrap((a3 * a3)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((a0 * a6)) + al_wrap((al_wrap((a1 * a5)) + al_wrap((a2 * a4)))))))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a7 * a14)) + al_wrap((a8 * a13)))) + al_wrap((al_wrap((a9 * a12)) + al_wrap((a10 * a11)))))))))))),
        al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a7)) + al_wrap((a1 * a6)))) + al_wrap((al_wrap((a2 * a5)) + al_wrap((a3 * a4)))))))) + al_wrap((al_wrap((19 * al_wrap((a11 * a11)))) + al_wrap((38 * al_wrap((al_wrap((a8 * a14)) + al_wrap((al_wrap((a9 * a13)) + al_wrap((a10 * a12)))))))))))),
        al_wrap((al_wrap((a4 * a4)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a8)) + al_wrap((a1 * a7)))) + al_wrap((al_wrap((a2 * a6)) + al_wrap((a3 * a5)))))))) + al_wrap((38 * al_wrap((al_wrap((a9 * a14)) + al_wrap((al_wrap((a10 * a13)) + al_wrap((a11 * a12)))))))))))),
        al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a9)) + al_wrap((a1 * a8)))) + al_wrap((al_wrap((a2 * a7)) + al_wrap((al_wrap((a3 * a6)) + al_wrap((a4 * a5)))))))))) + al_wrap((al_wrap((19 * al_wrap((a12 * a12)))) + al_wrap((38 * al_wrap((al_wrap((a10 * a14)) + al_wrap((a11 * a13)))))))))),
        al_wrap((al_wrap((a5 * a5)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a10)) + al_wrap((a1 * a9)))) + al_wrap((al_wrap((a2 * a8)) + al_wrap((al_wrap((a3 * a7)) + al_wrap((a4 * a6)))))))))) + al_wrap((38 * al_wrap((al_wrap((a11 * a14)) + al_wrap((a12 * a13)))))))))),
        al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a11)) + al_wrap((al_wrap((a1 * a10)) + al_wrap((a2 * a9)))))) + al_wrap((al_wrap((a3 * a8)) + al_wrap((al_wrap((a4 * a7)) + al_wrap((a5 * a6)))))))))) + al_wrap((al_wrap((19 * al_wrap((a13 * a13)))) + al_wrap((38 * al_wrap((a12 * a14)))))))),
        al_wrap((al_wrap((a6 * a6)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a12)) + al_wrap((al_wrap((a1 * a11)) + al_wrap((a2 * a10)))))) + al_wrap((al_wrap((a3 * a9)) + al_wrap((al_wrap((a4 * a8)) + al_wrap((a5 * a7)))))))))) + al_wrap((38 * al_wrap((a13 * a14)))))))),
        al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a13)) + al_wrap((al_wrap((a1 * a12)) + al_wrap((a2 * a11)))))) + al_wrap((al_wrap((al_wrap((a3 * a10)) + al_wrap((a4 * a9)))) + al_wrap((al_wrap((a5 * a8)) + al_wrap((a6 * a7)))))))))) + al_wrap((19 * al_wrap((a14 * a14)))))),
        al_wrap((al_wrap((a7 * a7)) + al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a14)) + al_wrap((al_wrap((a1 * a13)) + al_wrap((a2 * a12)))))) + al_wrap((al_wrap((al_wrap((a3 * a11)) + al_wrap((a4 * a10)))) + al_wrap((al_wrap((a5 * a9)) + al_wrap((a6 * a8))))))))))))
    ])  # !unique
    return acr_tls__fp_normalize(v)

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
        return acr_tls__x25519_ladder(scalar, u, al_wrap((i - 1)), acr_tls__fp_mul(aa, bb), acr_tls__fp_mul(e, acr_tls__fp_add(aa, acr_tls__fp_scale_loop(e, 121665, ([0] * 15), 0))), acr_tls__fp_square(sum_2), acr_tls__fp_mul(u, acr_tls__fp_square(diff)), bit)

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

# Update one ChaCha20 quarter-round in a uniquely owned, packed state.
# local
# !unique: s: !i64-vec, -> !i64-vec
def acr_tls__qr_state(s: list[int], a: int, b: int, c: int, d: int) -> list[int]:
    x = al_vec_ref(s, a)
    y = al_vec_ref(s, b)
    z = al_vec_ref(s, c)
    w = al_vec_ref(s, d)
    x_2 = acr_tls__u32_plus_(x, y)
    w_2 = acr_tls__u32_rotl((w ^ x_2), 16)
    z_2 = acr_tls__u32_plus_(z, w_2)
    y_2 = acr_tls__u32_rotl((y ^ z_2), 12)
    x_3 = acr_tls__u32_plus_(x_2, y_2)
    w_3 = acr_tls__u32_rotl((w_2 ^ x_3), 8)
    z_3 = acr_tls__u32_plus_(z_2, w_3)
    y_3 = acr_tls__u32_rotl((y_2 ^ z_3), 7)
    return i64_vec_set(i64_vec_set(i64_vec_set(i64_vec_set(s, a, x_3), b, y_3), c, z_3), d, w_3)

# Pack constants, key, counter and nonce into the RFC 8439 layout.
# local
# !unique: -> !i64-vec
def acr_tls__chacha20_init_state(key: str, counter: int, nonce: str) -> list[int]:
    return list([
        1634760805,
        857760878,
        2036477234,
        1797285236,
        bytes_u32_at(key, 0),
        bytes_u32_at(key, 4),
        bytes_u32_at(key, 8),
        bytes_u32_at(key, 12),
        bytes_u32_at(key, 16),
        bytes_u32_at(key, 20),
        bytes_u32_at(key, 24),
        bytes_u32_at(key, 28),
        counter,
        bytes_u32_at(nonce, 0),
        bytes_u32_at(nonce, 4),
        bytes_u32_at(nonce, 8)
    ])

# Apply ten column/diagonal double rounds without allocating intermediate states.
# local
# !unique: s: !i64-vec, -> !i64-vec
def acr_tls__chacha20_rounds(r: int, s: list[int]) -> list[int]:
    if al_num_eq(r, 10):
        return s
    else:
        s_2: list[int] = acr_tls__qr_state(s, 0, 4, 8, 12)  # !unique
        s_3: list[int] = acr_tls__qr_state(s_2, 1, 5, 9, 13)  # !unique
        s_4: list[int] = acr_tls__qr_state(s_3, 2, 6, 10, 14)  # !unique
        s_5: list[int] = acr_tls__qr_state(s_4, 3, 7, 11, 15)  # !unique
        s_6: list[int] = acr_tls__qr_state(s_5, 0, 5, 10, 15)  # !unique
        s_7: list[int] = acr_tls__qr_state(s_6, 1, 6, 11, 12)  # !unique
        s_8: list[int] = acr_tls__qr_state(s_7, 2, 7, 8, 13)  # !unique
        s_9: list[int] = acr_tls__qr_state(s_8, 3, 4, 9, 14)  # !unique
        return acr_tls__chacha20_rounds(al_wrap((r + 1)), s_9)

# Add the initial state back into the mixed state and serialize little-endian.
# local
def acr_tls__chacha20_serialize(init: list[int], mixed: list[int], i: int, acc: list[str]) -> str:
    if al_num_eq(i, 16):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls__chacha20_serialize(init, mixed, al_wrap((i + 1)), cons(bytes_u32(acr_tls__u32_plus_(al_vec_ref(init, i), al_vec_ref(mixed, i))), acc))

# Produce a block after the caller has checked key, nonce and counter bounds.
# local
def acr_tls__chacha20_block_core(key: str, counter: int, nonce: str) -> str:
    return acr_tls__chacha20_serialize(acr_tls__chacha20_init_state(key, counter, nonce), acr_tls__chacha20_rounds(0, acr_tls__chacha20_init_state(key, counter, nonce)), 0, None)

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

# XOR four stream bytes at a time, using byte-sized work only for the final short word.
# local
def acr_tls__chacha20_xor_block(data: str, block: str, off: int, i: int, n: int, acc: list[str]) -> list[str]:
    if (i >= n):
        return acc
    elif (al_wrap((i + 4)) <= n):
        return acr_tls__chacha20_xor_block(data, block, al_wrap((off + 4)), al_wrap((i + 4)), n, cons(bytes_u32((bytes_u32_at(data, off) ^ bytes_u32_at(block, i))), acc))
    else:
        return acr_tls__chacha20_xor_block(data, block, al_wrap((off + 1)), al_wrap((i + 1)), n, cons(bytes_byte((al_at(data, off) ^ al_at(block, i))), acc))

# Encrypt/decrypt without slicing or copying each input block.
# local
def acr_tls__chacha20_stream(key: str, ctr: int, nonce: str, data: str, off: int, acc: list[str]) -> str:
    rem = al_wrap((al_len(data) - off))
    if (rem <= 0):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls__chacha20_stream(key, al_wrap((ctr + 1)), nonce, data, al_wrap((off + 64)), acr_tls__chacha20_xor_block(data, acr_tls__chacha20_block_core(key, ctr, nonce), off, 0, (rem if (rem < 64) else 64), acc))

# Encrypt/decrypt a stream without ever reusing block counter zero on overflow.
def acr_tls__chacha20_encrypt(key: str, counter: int, nonce: str, plaintext: str) -> str:
    if al_truthy(acr_tls__chacha20_inputs_ok(key, counter, nonce, al_len(plaintext))):
        return acr_tls__chacha20_stream(key, counter, nonce, plaintext, 0, None)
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

# Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58.
# local
def acr_tls__poly1305_loop(key: str, msg: str, i: int, r0: int, r1: int, r2: int, r3: int, r4: int, h0: int, h1: int, h2: int, h3: int, h4: int) -> str:
    remaining = al_wrap((al_len(msg) - i))
    if (remaining <= 0):
        return acr_tls__poly1305_finish(key, h0, h1, h2, h3, h4)
    else:
        mask = 67108863
        full = al_bool((remaining >= 16))
        block = (msg if al_truthy(full) else (al_sub(msg, i, al_len(msg)) + bytes_u64(1) + bytes_u64(0)))
        off = (i if al_truthy(full) else 0)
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
        return acr_tls__poly1305_loop(key, msg, al_wrap((i + 16)), r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask))

# Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
def acr_tls__poly1305_mac(key: str, msg: str) -> str:
    if (not al_num_eq(al_len(key), 32)):
        raise RuntimeError("Poly1305 requires a 32-byte key")
    else:
        return acr_tls__poly1305_loop(key, msg, 0, (bytes_u32_at(key, 0) & 67108863), ((bytes_u32_at(key, 3) >> 2) & 67108611), ((bytes_u32_at(key, 6) >> 4) & 67092735), ((bytes_u32_at(key, 9) >> 6) & 66076671), ((bytes_u32_at(key, 12) >> 8) & 1048575), 0, 0, 0, 0, 0)

# Pad to 16-byte boundary.
# local
def acr_tls__aead_pad16(data: str) -> str:
    rem = (al_len(data) % 16)
    if al_num_eq(rem, 0):
        return ""
    else:
        return acr_tls__zero_bytes(al_wrap((16 - al_int(rem))))

# Build AEAD construction: pad(aad) || pad(ct) || len(aad) || len(ct).
# local
def acr_tls__aead_construct(aad: str, ct: str) -> str:
    return (aad + acr_tls__aead_pad16(aad) + ct + acr_tls__aead_pad16(ct) + bytes_u64(al_len(aad)) + bytes_u64(al_len(ct)))

# AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
def acr_tls__aead_encrypt(key: str, nonce: str, aad: str, plaintext: str) -> str:
    poly_key = al_sub((acr_tls__chacha20_block(key, 0, nonce)), 0, 32)
    ct = acr_tls__chacha20_encrypt(key, 1, nonce, plaintext)
    __th_1 = ct
    __th_2 = acr_tls__aead_construct(aad, __th_1)
    __th_3 = acr_tls__poly1305_mac(poly_key, __th_2)
    return (ct + __th_3)

# AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch.
def acr_tls__aead_decrypt(key: str, nonce: str, aad: str, ciphertext_tag: str) -> str | None:
    total = al_len(ciphertext_tag)
    if ((total < 16) or
        (not al_truthy(acr_tls__chacha20_inputs_ok(key, 1, nonce, al_wrap((total - 16)))))):
        return None
    else:
        ct_len = al_wrap((total - 16))
        ct = al_sub(ciphertext_tag, 0, ct_len)
        tag = al_sub(ciphertext_tag, ct_len, total)
        poly_key = al_sub((acr_tls__chacha20_block(key, 0, nonce)), 0, 32)
        mac_data = acr_tls__aead_construct(aad, ct)
        expected = acr_tls__poly1305_mac(poly_key, mac_data)
        if al_truthy(acr_tls__bytes_ct_eq(tag, expected)):
            return acr_tls__chacha20_encrypt(key, 1, nonce, ct)
        else:
            return None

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

# Derive TLS 1.3 handshake secrets from shared secret and hello transcript hash.
# local
def acr_tls__tls13_derive_hs_secrets(shared_secret: str, hello_hash: str) -> dict[str, str]:
    early_secret = acr_tls__hkdf_extract(acr_tls__zero_key(), acr_tls__zero_key())
    derived = acr_tls__derive_secret(early_secret, "derived", "")
    hs_secret = acr_tls__hkdf_extract(derived, shared_secret)
    c_hs = acr_tls__hkdf_expand_label(hs_secret, "c hs traffic", hello_hash, 32)
    s_hs = acr_tls__hkdf_expand_label(hs_secret, "s hs traffic", hello_hash, 32)
    c_key = acr_tls__hkdf_expand_label(c_hs, "key", "", 32)
    c_iv = acr_tls__hkdf_expand_label(c_hs, "iv", "", 12)
    s_key = acr_tls__hkdf_expand_label(s_hs, "key", "", 32)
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

# Derive TLS 1.3 application secrets.
# local
def acr_tls__tls13_derive_app_secrets(hs_secret: str, full_hash: str) -> dict[str, str]:
    derived = acr_tls__derive_secret(hs_secret, "derived", "")
    master = acr_tls__hkdf_extract(derived, acr_tls__zero_key())
    c_ap = acr_tls__hkdf_expand_label(master, "c ap traffic", full_hash, 32)
    s_ap = acr_tls__hkdf_expand_label(master, "s ap traffic", full_hash, 32)
    c_key = acr_tls__hkdf_expand_label(c_ap, "key", "", 32)
    c_iv = acr_tls__hkdf_expand_label(c_ap, "iv", "", 12)
    s_key = acr_tls__hkdf_expand_label(s_ap, "key", "", 32)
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
def acr_tls__sha512_k() -> list[AcrTls__Word64]:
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
def acr_tls__sha512_h0() -> list[AcrTls__Word64]:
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
def acr_tls__sha512_schedule(msg: str, off: int, i: int, w: list[AcrTls__Word64]) -> list[AcrTls__Word64]:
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
def acr_tls__sha512_rounds(k: list[AcrTls__Word64], w: list[AcrTls__Word64], h: list[AcrTls__Word64], i: int, a: AcrTls__Word64, b: AcrTls__Word64, c: AcrTls__Word64, d: AcrTls__Word64, e: AcrTls__Word64, f: AcrTls__Word64, g: AcrTls__Word64, hh: AcrTls__Word64) -> list[AcrTls__Word64]:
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
def acr_tls__sha512_loop(msg: str, off: int, k: list[AcrTls__Word64], h: list[AcrTls__Word64]) -> str:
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

# Ed25519 group order L.
# macro
def acr_tls__ed_l():
    return 7237005577332262213973186563042994240857116359379907606001950938285454250989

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

# Double and add using direct byte indexing; secret scalars are still variable-time.
# local
def acr_tls__ed_scalarmult_loop(scalar: str, point: list[AcrTls__Field], i: int, acc: list[AcrTls__Field]) -> list[AcrTls__Field]:
    if (i < 0):
        return acc
    else:
        acc2 = acr_tls__ed_point_double(acc)
        next = (acr_tls__ed_point_add(acc2, point) if al_num_eq(acr_tls__scalar_bit(scalar, i), 1) else acc2)
        return acr_tls__ed_scalarmult_loop(scalar, point, al_wrap((i - 1)), next)

# Multiply an extended point by an exact scalar without per-bit BigInt division.
# local
def acr_tls__ed_scalarmult(scalar: str, point: list[AcrTls__Field]) -> list[AcrTls__Field]:
    return acr_tls__ed_scalarmult_loop(scalar, point, 255, acr_tls__ed_identity())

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

# Compute Ed25519 public key from seed.
# local
def acr_tls__ed25519_pubkey(seed: str) -> str:
    expanded = acr_tls__ed_expand_secret(seed)
    a = head(expanded)
    return acr_tls__ed_encode_point(acr_tls__ed_scalarmult(a, acr_tls__ed_b()))

# Reduce the 64-byte little-endian hash modulo the group order.
# local
def acr_tls__ed_hash_to_scalar(h: str) -> str:
    return acr_tls__exact_to_bytes32(((acr_tls__bytes32_to_exact(al_sub(h, 0, 32)) + (115792089237316195423570985008687907853269984665640564039457584007913129639936 * acr_tls__bytes32_to_exact(al_sub(h, 32, 64)))) % acr_tls__ed_l()))

# Sign a message with Ed25519 (returns 64-byte signature).
def acr_tls__ed25519_sign(seed: str, msg: str) -> str:
    if (not al_num_eq(al_len(seed), 32)):
        raise RuntimeError("Ed25519 requires a 32-byte seed")
    else:
        expanded = acr_tls__ed_expand_secret(seed)
        a = head(expanded)
        prefix = tail(expanded)
        pub = acr_tls__ed_encode_point(acr_tls__ed_scalarmult(a, acr_tls__ed_b()))
        r_hash = acr_tls__sha512((prefix + msg))
        r_sc = acr_tls__ed_hash_to_scalar(r_hash)
        r_enc = acr_tls__ed_encode_point(acr_tls__ed_scalarmult(r_sc, acr_tls__ed_b()))
        k_hash = acr_tls__sha512((r_enc + pub + msg))
        k = acr_tls__ed_hash_to_scalar(k_hash)
        sv = acr_tls__exact_to_bytes32(((acr_tls__bytes32_to_exact(r_sc) + (acr_tls__bytes32_to_exact(k) * acr_tls__bytes32_to_exact(a))) % acr_tls__ed_l()))
        return (r_enc + sv)

# Three doublings detect pure torsion without a 256-step multiplication or affine encoding.
# local
def acr_tls__ed_small_order(p: list[AcrTls__Field]) -> bool:
    q = acr_tls__ed_point_add(p, p)
    q_2 = acr_tls__ed_point_add(q, q)
    q_3 = acr_tls__ed_point_add(q_2, q_2)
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
        if (acr_tls__bytes32_to_exact(sv) >= acr_tls__ed_l()):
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
                sb = acr_tls__ed_scalarmult(sv, acr_tls__ed_b())
                ka = acr_tls__ed_scalarmult(k, a)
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

# Decode an unsigned big-endian value inside its caller, preserving BigInt promotion.
# macro
def acr_tls__be_to_int(value):
    return [sym("int"), [sym("be-to-decimal-loop"), value, 0, "0"]]

# Emit fixed-width bytes while carrying the exact value as a decimal string.
# local
def acr_tls__int_string_to_be_loop(v: str, n: int, acc: list[str]) -> str:
    if al_num_eq(n, 0):
        return bytes_concat(acc)
    else:
        number = al_int(v)
        return acr_tls__int_string_to_be_loop(str(al_div(number, 256)), al_wrap((n - 1)), cons(bytes_byte(al_int((number % 256))), acc))

# Encode an unsigned local exact integer without imposing an i64 function guard.
# macro
def acr_tls__int_to_be(value, count):
    return [sym("int-string-to-be-loop"), [sym("str"), value], count, None]

# Count significant bits while carrying the exact value as decimal text.
# local
def acr_tls__int_bit_length(v: str, n: int) -> int:
    number = al_int(v)
    if al_num_eq(number, 0):
        return n
    else:
        return acr_tls__int_bit_length(str(al_div(number, 2)), al_wrap((n + 1)))

# NIST P-256 field prime.
# macro
def acr_tls__p256_p():
    return 115792089210356248762697446949407573530086143415290314195533631308867097853951

# NIST P-256 subgroup order.
# macro
def acr_tls__p256_n():
    return 115792089210356248762697446949407573529996955224135760342422259061068512044369

# Reduce a local exact integer to its canonical P-256 field representative.
# macro
def acr_tls__p256_mod(value):
    return [sym("mod"), value, [sym("p256-p")]]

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

# Raise a value modulo m without applying an i64 guard to exact operands.
# macro
def acr_tls__mod_pow(base, exp, modulus):
    return [sym("int"), [sym("mod-pow-loop"), [sym("str"), [sym("mod"), base, modulus]], [sym("str"), exp], [sym("str"), modulus], "1"]]

# Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields.
@dataclass(frozen=True)
class AcrTls__P256Point:
    x: str
    y: str
    z: str

# Read a serialized Jacobian x coordinate as a local exact integer.
# macro
def acr_tls__p256_x(point):
    return [sym("int"), [sym("p256point-x"), point]]

# Read a serialized Jacobian y coordinate as a local exact integer.
# macro
def acr_tls__p256_y(point):
    return [sym("int"), [sym("p256point-y"), point]]

# Read a serialized Jacobian z coordinate as a local exact integer.
# macro
def acr_tls__p256_z(point):
    return [sym("int"), [sym("p256point-z"), point]]

# Return the P-256 identity point.
# local
def acr_tls__p256_infinity() -> AcrTls__P256Point:
    return acr_tls__make_p256point("0", "1", "0")

# Double a Jacobian point using the a=-3 formulas from SEC 1.
# local
def acr_tls__p256_double(p: AcrTls__P256Point) -> AcrTls__P256Point:
    if (al_num_eq(acr_tls__p256_z(p), 0) or al_num_eq(acr_tls__p256_y(p), 0)):
        return acr_tls__p256_infinity()
    else:
        x = acr_tls__p256_x(p)
        y = acr_tls__p256_y(p)
        z = acr_tls__p256_z(p)
        yy = acr_tls__p256_mod((y * y))
        yyyy = acr_tls__p256_mod((yy * yy))
        zz = acr_tls__p256_mod((z * z))
        s = acr_tls__p256_mod((4 * (x * yy)))
        m = acr_tls__p256_mod((3 * (acr_tls__p256_mod((x - zz)) * acr_tls__p256_mod((x + zz)))))
        nx = acr_tls__p256_mod(((m * m) - (2 * s)))
        ny = acr_tls__p256_mod(((m * acr_tls__p256_mod((s - nx))) - (8 * yyyy)))
        nz = acr_tls__p256_mod((2 * (y * z)))
        return acr_tls__make_p256point(str(nx), str(ny), str(nz))

# Add two Jacobian points, handling identity, equality and opposite points explicitly.
# local
def acr_tls__p256_add(p: AcrTls__P256Point, q: AcrTls__P256Point) -> AcrTls__P256Point:
    if al_num_eq(acr_tls__p256_z(p), 0):
        return q
    elif al_num_eq(acr_tls__p256_z(q), 0):
        return p
    else:
        z1z1 = acr_tls__p256_mod((acr_tls__p256_z(p) * acr_tls__p256_z(p)))
        z2z2 = acr_tls__p256_mod((acr_tls__p256_z(q) * acr_tls__p256_z(q)))
        u1 = acr_tls__p256_mod((acr_tls__p256_x(p) * z2z2))
        u2 = acr_tls__p256_mod((acr_tls__p256_x(q) * z1z1))
        s1 = acr_tls__p256_mod((acr_tls__p256_y(p) * (acr_tls__p256_z(q) * z2z2)))
        s2 = acr_tls__p256_mod((acr_tls__p256_y(q) * (acr_tls__p256_z(p) * z1z1)))
        if al_num_eq(u1, u2):
            if al_num_eq(s1, s2):
                return acr_tls__p256_double(p)
            else:
                return acr_tls__p256_infinity()
        else:
            h = acr_tls__p256_mod((u2 - u1))
            r = acr_tls__p256_mod((s2 - s1))
            hh = acr_tls__p256_mod((h * h))
            hhh = acr_tls__p256_mod((h * hh))
            v = acr_tls__p256_mod((u1 * hh))
            nx = acr_tls__p256_mod((((r * r) - hhh) - (2 * v)))
            ny = acr_tls__p256_mod(((r * acr_tls__p256_mod((v - nx))) - (s1 * hhh)))
            nz = acr_tls__p256_mod((h * (acr_tls__p256_z(p) * acr_tls__p256_z(q))))
            return acr_tls__make_p256point(str(nx), str(ny), str(nz))

# Multiply a public P-256 point with double-and-add using a serialized scalar.
# local
def acr_tls__p256_mul_loop(k_str: str, p: AcrTls__P256Point, acc: AcrTls__P256Point) -> AcrTls__P256Point:
    k = al_int(k_str)
    if al_num_eq(k, 0):
        return acc
    else:
        return acr_tls__p256_mul_loop(str(al_div(k, 2)), acr_tls__p256_double(p), (acr_tls__p256_add(acc, p) if al_num_eq((k % 2), 1) else acc))

# Multiply a P-256 point by a local exact scalar.
# macro
def acr_tls__p256_mul(scalar, point):
    return [sym("p256-mul-loop"), [sym("str"), scalar], point, [sym("p256-infinity")]]

# Convert a non-infinity Jacobian x coordinate to serialized affine form.
# local
def acr_tls__p256_affine_x(p: AcrTls__P256Point) -> str:
    zi = acr_tls__mod_pow(acr_tls__p256_z(p), (acr_tls__p256_p() - 2), acr_tls__p256_p())
    zi2 = acr_tls__p256_mod((zi * zi))
    return str(acr_tls__p256_mod((acr_tls__p256_x(p) * zi2)))

# Validate and decode an uncompressed SEC1 P-256 public point.
# local
def acr_tls__p256_decode_public(wire: str) -> AcrTls__P256Point | None:
    if ((not al_num_eq(al_len(wire), 65)) or (not al_num_eq(al_at(wire, 0), 4))):
        return None
    else:
        x = acr_tls__be_to_int(al_sub(wire, 1, 33))
        y = acr_tls__be_to_int(al_sub(wire, 33, 65))
        if ((x >= acr_tls__p256_p()) or
            (y >= acr_tls__p256_p()) or
            (not al_num_eq(acr_tls__p256_mod((y * y)), acr_tls__p256_mod(((((x * x) * x) - (3 * x)) + 41058363725152142129326129780047268409114441015993725554835256314039467401291))))):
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
            return cons(str(acr_tls__be_to_int(al_sub(s, start, next))), next)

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

# Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation.
def acr_tls__ecdsa_p256_verify(public_key: str, msg: str, signature: str) -> bool:
    q = acr_tls__p256_decode_public(public_key)
    rs = acr_tls__ecdsa_der_rs(signature)
    if ((q is None) or (rs is None)):
        return None
    else:
        r = al_int(head(rs))
        s = al_int(tail(rs))
        if ((r <= 0) or (r >= acr_tls__p256_n()) or (s <= 0) or (s >= acr_tls__p256_n())):
            return None
        else:
            w = acr_tls__mod_pow(s, (acr_tls__p256_n() - 2), acr_tls__p256_n())
            z = acr_tls__be_to_int(sha256(msg))
            u1 = ((z * w) % acr_tls__p256_n())
            u2 = ((r * w) % acr_tls__p256_n())
            g = acr_tls__make_p256point(
                "48439561293906451759052585252797914202762949526041747995844080717082404635286",
                "36134250956749795798585127919587881956611106672985015071877198253568414405109",
                "1"
            )
            rpoint = acr_tls__p256_add(acr_tls__p256_mul(u1, g), acr_tls__p256_mul(u2, q))
            return (
                al_bool((not al_num_eq(acr_tls__p256_z(rpoint), 0))) and
                al_bool(al_num_eq((al_int(acr_tls__p256_affine_x(rpoint)) % acr_tls__p256_n()), r))
            )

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
    n = acr_tls__be_to_int(modulus)
    s = acr_tls__be_to_int(signature)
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
        return acr_tls__int_to_be(acr_tls__mod_pow(s, exponent, n), k)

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

# Opaque application traffic state; use only the latest returned state for each socket.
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

# One reassembled handshake message, unconsumed data, and the next record sequence number.
type AcrTls__TLSHandshake = tuple[str, str, AcrTls__Word64]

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

# Leave the final sequence number unused; this implementation does not negotiate a key update.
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
        encrypted = acr_tls__aead_encrypt(key, acr_tls__tls_nonce(iv, seq), aad, inner)
        return acr_tcp_write(fd, (aad + encrypted), 10000)

# Collect exact bytes without repeatedly copying partial reads.
# local
# !caps: !io
def acr_tls__tcp_read_exact_loop(fd: int, remaining: int, timeout_ms: int, acc: list[str]) -> str | None:
    if (remaining <= 0):
        return bytes_concat(reverse(acc))
    else:
        chunk = acr_tcp_read(fd, remaining, timeout_ms)
        if ((chunk is None) or al_equal(chunk, "")):
            return None
        else:
            return acr_tls__tcp_read_exact_loop(fd, al_wrap((remaining - al_len(chunk))), timeout_ms, cons(chunk, acc))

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

# Read exactly one bounded record, retaining the original five header bytes.
# local
# !caps: !io
def acr_tls__tls_read_record(fd: int, timeout_ms: int) -> AcrTls__TLSRecord | None:
    hdr = acr_tls__tcp_read_exact_loop(fd, 5, timeout_ms, None)
    if ((hdr is None) or (not al_truthy(acr_tls__tls_record_header_ok(hdr)))):
        return None
    else:
        body = acr_tls__tcp_read_exact_loop(fd, acr_tls__u16_be_at(hdr, 3), timeout_ms, None)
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
        inner = acr_tls__aead_decrypt(key, acr_tls__tls_nonce(iv, seq), al_at(rec, 1), al_at(rec, 2))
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
def acr_tls__tls_read_hs_fragment(fd: int, timeout_ms: int, key: str, iv: str, seq: AcrTls__Word64, allow_ccs: bool) -> tuple[AcrTls__Word64, str] | None:
    rec = acr_tls__tls_read_record(fd, timeout_ms)
    if (rec is None):
        return None
    elif (al_truthy(allow_ccs) and al_truthy(acr_tls__tls_dummy_ccs(rec))):
        return acr_tls__tls_read_hs_fragment(fd, timeout_ms, key, iv, seq, None)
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
def acr_tls__tls_gather_hs(fd: int, timeout_ms: int, key: str, iv: str, seq: AcrTls__Word64, want: int, acc: list[str]) -> AcrTls__TLSHandshake | None:
    part = acr_tls__tls_read_hs_fragment(fd, timeout_ms, key, iv, seq, None)
    if (part is None):
        return None
    else:
        seq_2 = head(part)
        body = tail(part)
        n = al_len(body)
        if (n < want):
            return acr_tls__tls_gather_hs(fd, timeout_ms, key, iv, seq_2, al_wrap((want - n)), cons(body, acc))
        else:
            return [bytes_concat(reverse(cons(al_sub(body, 0, want), acc))), al_sub(body, want, n), seq_2]

# Reassemble one expected message across record boundaries, with a 256 KiB message cap.
# Only allows a single dummy CCS before the first byte of the expected message.
# local
# !caps: !io
def acr_tls__tls_read_hs(fd: int, timeout_ms: int, key: str, iv: str, seq: AcrTls__Word64, buf: str, expected_type: int, allow_ccs: bool) -> AcrTls__TLSHandshake | None:
    n = al_len(buf)
    if ((n > 0) and (not al_num_eq(al_at(buf, 0), expected_type))):
        return None
    elif (n < 4):
        part = acr_tls__tls_read_hs_fragment(fd, timeout_ms, key, iv, seq, (al_bool(al_num_eq(n, 0)) if al_truthy(allow_ccs) else None))
        if (part is None):
            return None
        else:
            return acr_tls__tls_read_hs(fd, timeout_ms, key, iv, head(part), (buf + tail(part)), expected_type, None)
    else:
        end = al_wrap((4 + acr_tls__u24_be_at(buf, 1)))
        if (end > 262144):
            return None
        elif (n >= end):
            return [al_sub(buf, 0, end), al_sub(buf, end, n), seq]
        else:
            return acr_tls__tls_gather_hs(fd, timeout_ms, key, iv, seq, al_wrap((end - n)), [buf])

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

# Build ClientHello handshake message, omitting RFC 6066 SNI for empty or IP-literal hosts.
# local
def acr_tls__tls_build_client_hello(random: str, pub_key: str, sni_host: str) -> str:
    ciphers = (acr_tls__bytes_u16_be(2) + bytes_byte(19) + bytes_byte(3))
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
    exts = (ext_sni + ext_ver + ext_grp + ext_sig + ext_ks)
    ch_body = (bytes_byte(3) + bytes_byte(3) + random + bytes_byte(0) + ciphers + comp + acr_tls__bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(1) + acr_tls__bytes_u24_be(al_len(ch_body)) + ch_body)

# Build ServerHello handshake message.
# local
def acr_tls__tls_build_server_hello(random: str, pub_key: str, session_id: str) -> str:
    ext_ver = (acr_tls__bytes_u16_be(43) + acr_tls__bytes_u16_be(2) + bytes_byte(3) + bytes_byte(4))
    ext_ks = (acr_tls__bytes_u16_be(51) + acr_tls__bytes_u16_be(36) + acr_tls__bytes_u16_be(29) + acr_tls__bytes_u16_be(32) + pub_key)
    exts = (ext_ver + ext_ks)
    sh_body = (bytes_byte(3) + bytes_byte(3) + random + bytes_byte(al_len(session_id)) + session_id + bytes_byte(19) + bytes_byte(3) + bytes_byte(0) + acr_tls__bytes_u16_be(al_len(exts)) + exts)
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
# local
def acr_tls__tls_ch_share(s: str, off: int, pub: str, seen: dict[int, bool]) -> str | None:
    end = al_len(s)
    start = al_wrap((off + 4))
    if al_num_eq(off, end):
        if al_equal(pub, ""):
            return None
        else:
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

# Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID.
# local
def acr_tls__tls_parse_client_hello(ch: str) -> tuple[str, str] | None:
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
            if ((cs_len < 2) or
                al_num_eq((cs_len & 1), 1) or
                (al_wrap((cm + 4)) > al_len(ch)) or
                (not al_truthy(acr_tls__tls_u16_member(ch, cs_start, cm, 4867))) or
                (not al_num_eq(acr_tls__u16_be_at(ch, cm), 256))):
                return None
            else:
                ext = acr_tls__tls_ext_at(ch, al_wrap((cm + 2)))
                if ((ext is None) or
                    (not al_truthy(acr_tls__tls_id_offered(al_map_get_or(ext, 43, ""), 1, 772))) or
                    (not al_truthy(acr_tls__tls_id_offered(al_map_get_or(ext, 10, ""), 2, 29))) or
                    (not al_truthy(acr_tls__tls_id_offered(al_map_get_or(ext, 13, ""), 2, 2055)))):
                    return None
                else:
                    shares = al_map_get_or(ext, 51, "")
                    pub = (
                        acr_tls__tls_ch_share(shares, 2, "", {})
                        if ((al_len(shares) >= 2) and
                            al_num_eq(acr_tls__u16_be_at(shares, 0), al_wrap((al_len(shares) - 2))))
                        else None
                    )
                    if (pub is None):
                        return None
                    else:
                        return cons(pub, al_sub(ch, 39, off))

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

# Require the offered TLS version, cipher, group, and valid random; this client sent an empty legacy session ID.
# local
def acr_tls__tls_parse_server_hello(sh: str) -> str | None:
    if ((al_len(sh) < 44) or
        (not al_num_eq(acr_tls__u16_be_at(sh, 4), 771)) or
        (not al_num_eq(al_at(sh, 38), 0)) or
        (not al_num_eq(acr_tls__u16_be_at(sh, 39), 4867)) or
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
                return al_sub(share, 4, 36)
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
def acr_tls__acr_tls_self_check() -> bool:
    last = acr_tls__make_word64(4294967295, 4294967294)
    spent = acr_tls__tls_seq_next(last)
    carry = acr_tls__tls_seq_next(acr_tls__make_word64(0, 4294967295))
    pad = (bytes_byte(0) + "abc" + bytes_byte(23) + acr_tls__zero_bytes(5))
    inner = acr_tls__tls_strip_inner(pad, al_wrap((al_len(pad) - 1)))
    priv = ("abcd" + acr_tls__zero_bytes(28))
    return (
        (
            (
                (
                    (
                        (
                            (
                                al_bool((not al_truthy(acr_tls__tls_seq_ok(spent)))) and
                                (
                                    al_equal(acr_tls__word64_be(carry), (acr_tls__bytes_u32_be(1) + acr_tls__bytes_u32_be(0))) and
                                    (
                                        al_bool((not (inner is None))) and
                                        (
                                            al_bool(al_num_eq(head(inner), 23)) and
                                            (
                                                al_equal(tail(inner), (bytes_byte(0) + "abc")) and
                                                (
                                                    al_bool((acr_tls__tls_strip_inner(acr_tls__zero_bytes(16), 15) is None)) and
                                                    (
                                                        al_bool((acr_tls__tls_strip_inner(bytes_byte(20), 0) is None)) and
                                                        (
                                                            al_bool((acr_tls__tls_shared_secret(priv, acr_tls__zero_key()) is None)) and
                                                            al_bool((acr_tls__tls_shared_secret(priv, (bytes_byte(1) + acr_tls__zero_bytes(31))) is None))
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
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

# Build EncryptedExtensions (empty).
# local
def acr_tls__tls_build_ee() -> str:
    body = acr_tls__bytes_u16_be(0)
    return (bytes_byte(8) + acr_tls__bytes_u24_be(al_len(body)) + body)

# Build Certificate message.
# local
def acr_tls__tls_build_cert(cert_der: str) -> str:
    entry = (acr_tls__bytes_u24_be(al_len(cert_der)) + cert_der + acr_tls__bytes_u16_be(0))
    clist = (bytes_byte(0) + acr_tls__bytes_u24_be(al_len(entry)) + entry)
    return (bytes_byte(11) + acr_tls__bytes_u24_be(al_len(clist)) + clist)

# Build CertificateVerify message.
# local
def acr_tls__tls_build_cv(seed: str, th: str) -> str:
    ctx = acr_tls__tls_cv_context(th)
    sig = acr_tls__ed25519_sign(seed, ctx)
    body = (bytes_byte(8) + bytes_byte(7) + acr_tls__bytes_u16_be(al_len(sig)) + sig)
    return (bytes_byte(15) + acr_tls__bytes_u24_be(al_len(body)) + body)

# Build Finished message.
# local
def acr_tls__tls_build_finished(base_key: str, th: str) -> str:
    verify = acr_tls__tls13_finished_verify(base_key, th)
    return (bytes_byte(20) + acr_tls__bytes_u24_be(al_len(verify)) + verify)

# Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
# Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_connect_impl(host: str, port: int, sni: str, pin_pub: str, ca_pem: str, require_ca: bool, timeout_ms: int) -> AcrTls__TLSConnection | None:
    if (al_truthy(require_ca) and
        ((not al_truthy(acr_tls__https_wire_atom_p(sni))) or
            al_equal(ca_pem, "") or
            (acr_tls__x509_parse_roots(acr_tls__acr_tls_parse_pem(ca_pem), None) is None))):
        return None
    else:
        fd = acr_tcp_connect(host, port, timeout_ms)
        if (fd is None):
            return None
        else:
            priv = acr_tls__random32()
            pub = acr_tls__x25519_base(priv)
            ch = acr_tls__tls_build_client_hello(acr_tls__random32(), pub, sni)
            wr = acr_tls__tls_write_record(fd, 22, ch)
            rec = (
                None
                if (wr is None)
                else acr_tls__tls_read_hs(fd, timeout_ms, "", "", acr_tls__tls_seq_zero(), "", 2, None)
            )
            if ((rec is None) or (not al_equal(al_at(rec, 1), ""))):
                return acr_tls__tls_abort(fd)
            else:
                sh = al_at(rec, 0)
                spub = acr_tls__tls_parse_server_hello(sh)
                shared = (None if (spub is None) else acr_tls__tls_shared_secret(priv, spub))
                if (shared is None):
                    return acr_tls__tls_abort(fd)
                else:
                    tr = (ch + sh)
                    hk = acr_tls__tls13_derive_hs_secrets(shared, sha256(tr))
                    return acr_tls__tls_client_process_hs(fd, hk, tr, pin_pub, ca_pem, require_ca, sni, timeout_ms)

# Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
# Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_pinned(host: str, port: int, expected_pub: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    if (not al_num_eq(al_len(expected_pub), 32)):
        return None
    else:
        return acr_tls__tls_connect_impl(host, port, host, expected_pub, "", None, timeout_ms)

# Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
# Use acr-tls-connect-pinned when authenticating a specific server identity.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect(host: str, port: int, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_connect_impl(host, port, host, "", "", None, timeout_ms)

# Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
# Always fails closed when the CA bundle is empty or contains no usable trust anchors.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_connect_ca(host: str, port: int, sni: str, ca_pem_or_path: str) -> AcrTls__TLSConnection | None:
    if (not al_truthy(acr_tls__https_wire_atom_p(sni))):
        return None
    else:
        pem = acr_tls__x509_load_ca_argument(ca_pem_or_path)
        return acr_tls__tls_connect_impl(host, port, sni, "", pem, True, 15000)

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

# Default extension state: DNS/IP SANs, SAN-presence, CA, pathLen, KU, keyCertSign, digitalSignature, EKU.
# local
def acr_tls__x509_extension_defaults() -> AcrTls__X509Extensions:
    return acr_tls__make_x509extensions(None, None, None, None, -1, None, None, None, True)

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

# Validate all EKU OID TLVs in a SEQUENCE and return (cons t has-server-auth), or nil on malformed DER.
# local
def acr_tls__x509_eku_walk(buf: str, off: int, end: int, found: bool) -> tuple[bool, bool] | None:
    if (off >= end):
        return cons(True, found)
    else:
        tlv = acr_tls__der_read_tlv(buf, off, end)
        if ((tlv is None) or
            (not al_num_eq(nth(0, tlv), 6)) or
            (nth(1, tlv) >= nth(2, tlv)) or
            (not al_truthy(acr_tls__der_oid_valid_loop(buf, nth(1, tlv), nth(2, tlv), True)))):
            return None
        else:
            ov = al_sub(buf, nth(1, tlv), nth(2, tlv))
            hit = (
                found
                if al_truthy(found)
                else (
                    al_equal(ov, (bytes_byte(43) + bytes_byte(6) + bytes_byte(1) + bytes_byte(5) + bytes_byte(5) + bytes_byte(7) + bytes_byte(3) + bytes_byte(1))) or
                    al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(37) + bytes_byte(0)))
                )
            )
            return acr_tls__x509_eku_walk(buf, nth(3, tlv), end, hit)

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
                        acr_tls__x509extensions_eku_server_auth(state)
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
                        acr_tls__x509extensions_eku_server_auth(state)
                    )
        elif al_equal(ov, (bytes_byte(85) + bytes_byte(29) + bytes_byte(37))):
            seq = acr_tls__der_read_tlv(buf, inner_start, inner_end)
            if ((seq is None) or
                (not al_num_eq(nth(0, seq), 48)) or
                (not al_num_eq(nth(3, seq), inner_end)) or
                (nth(1, seq) >= nth(2, seq))):
                return None
            else:
                ek = acr_tls__x509_eku_walk(buf, nth(1, seq), nth(2, seq), None)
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
                        tail(ek)
                    )
        elif al_truthy(critical):
            return None
        else:
            return state

# Decode BasicConstraints cA and optional pathLenConstraint.
# local
def acr_tls__x509_parse_basic_constraints(buf: str, start: int, end: int, state: AcrTls__X509Extensions) -> AcrTls__X509Extensions | None:
    seq = acr_tls__der_read_tlv(buf, start, end)
    if ((seq is None) or (not al_num_eq(nth(0, seq), 48)) or (not al_num_eq(nth(3, seq), end))):
        return None
    else:
        first = (
            None
            if al_num_eq(nth(1, seq), nth(2, seq))
            else acr_tls__der_read_tlv(buf, nth(1, seq), nth(2, seq))
        )
        ca = (
            al_bool((not (first is None))) and
            (
                al_bool(al_num_eq(nth(0, first), 1)) and
                (
                    al_bool(al_num_eq(al_wrap((nth(2, first) - nth(1, first))), 1)) and
                    al_bool((not al_num_eq(al_at(buf, nth(1, first)), 0)))
                )
            )
        )
        poff = (nth(3, first) if ((not (first is None)) and al_num_eq(nth(0, first), 1)) else nth(1, seq))
        pt = (None if al_num_eq(poff, nth(2, seq)) else acr_tls__der_read_tlv(buf, poff, nth(2, seq)))
        pv = (-1 if (pt is None) else acr_tls__der_unsigned_value(buf, pt))
        if (((not (pt is None)) and (pv is None)) or
            ((not (pt is None)) and (not al_num_eq(nth(3, pt), nth(2, seq))))):
            return None
        else:
            return acr_tls__make_x509extensions(
                acr_tls__x509extensions_san_dns_names(state),
                acr_tls__x509extensions_san_ip_names(state),
                acr_tls__x509extensions_san_present(state),
                ca,
                (-1 if (pt is None) else al_int(pv)),
                acr_tls__x509extensions_key_usage_present(state),
                acr_tls__x509extensions_key_cert_sign(state),
                acr_tls__x509extensions_digital_signature(state),
                acr_tls__x509extensions_eku_server_auth(state)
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
                        key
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

# Require current validity and CA/keyCertSign constraints for an issuing certificate.
# local
def acr_tls__x509_issuer_valid(cert: AcrTls__X509Certificate, now: int) -> bool:
    return (
        (
            (
                (
                    True
                    if (not al_truthy(acr_tls__x509certificate_key_usage_present(cert)))
                    else acr_tls__x509certificate_key_cert_sign(cert)
                )
                if al_truthy(acr_tls__x509certificate_is_ca(cert))
                else None
            )
            if (now <= acr_tls__x509certificate_not_after(cert))
            else None
        )
        if (now >= acr_tls__x509certificate_not_before(cert))
        else None
    )

# Return t if issuer is a valid CA within pathLenConstraint that verifies cert's signature.
# local
def acr_tls__x509_issuer_signs_cert(cert: AcrTls__X509Certificate, issuer: AcrTls__X509Certificate, now: int, ca_below: int) -> bool:
    return (
        (
            (
                acr_tls__x509_verify_signature(cert, issuer)
                if ((acr_tls__x509certificate_path_len(issuer) < 0) or
                    (ca_below <= acr_tls__x509certificate_path_len(issuer)))
                else None
            )
            if al_truthy(acr_tls__x509_issuer_valid(issuer, now))
            else None
        )
        if al_equal(acr_tls__x509certificate_issuer(cert), acr_tls__x509certificate_subject(issuer))
        else None
    )

# Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed.
# local
def acr_tls__x509_try_roots(cert: AcrTls__X509Certificate, roots: list[AcrTls__X509Certificate], now: int, ca_below: int) -> bool:
    if (roots is None):
        return None
    elif al_truthy(acr_tls__x509_issuer_signs_cert(cert, head(roots), now, ca_below)):
        return True
    else:
        return acr_tls__x509_try_roots(cert, tail(roots), now, ca_below)

# Try every matching intermediate candidate in cands and continue path building toward roots.
# local
def acr_tls__x509_try_intermediates(cert: AcrTls__X509Certificate, cands: list[AcrTls__X509Certificate], all_inter: list[AcrTls__X509Certificate], roots: list[AcrTls__X509Certificate], now: int, ca_below: int, depth: int) -> bool:
    if (cands is None):
        return None
    elif (al_truthy(acr_tls__x509certificate_eku_server_auth(head(cands))) and
        al_truthy(acr_tls__x509_issuer_signs_cert(cert, head(cands), now, ca_below)) and
        al_truthy(acr_tls__x509_validate_path_loop(head(cands), all_inter, roots, now, al_wrap((ca_below + 1)), al_wrap((depth + 1))))):
        return True
    else:
        return acr_tls__x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth)

# Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen constraints.
# local
def acr_tls__x509_validate_path_loop(cert: AcrTls__X509Certificate, intermediates: list[AcrTls__X509Certificate], roots: list[AcrTls__X509Certificate], now: int, ca_below: int, depth: int) -> bool:
    if (depth > 16):
        return None
    else:
        return al_or(
            acr_tls__x509_try_roots(cert, roots, now, ca_below),
            lambda: acr_tls__x509_try_intermediates(cert, intermediates, intermediates, roots, now, ca_below, depth)
        )

# Require leaf digitalSignature when keyUsage is present and EKU serverAuth when EKU is present.
# local
def acr_tls__x509_leaf_usage_ok(cert: AcrTls__X509Certificate) -> bool:
    return (
        acr_tls__x509certificate_eku_server_auth(cert)
        if al_truthy((
            True
            if (not al_truthy(acr_tls__x509certificate_key_usage_present(cert)))
            else acr_tls__x509certificate_digital_signature(cert)
        ))
        else None
    )

# Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor.
# local
def acr_tls__x509_validate_chain(chain: list[AcrTls__X509Certificate], roots: list[AcrTls__X509Certificate], hostname: str, now: int) -> bool:
    return (
        (
            (
                (
                    lambda leaf:
                        (
                            (
                                (
                                    (
                                        acr_tls__x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0)
                                        if al_truthy(acr_tls__x509_endpoint_match(hostname, acr_tls__x509certificate_san_dns_names(leaf), acr_tls__x509certificate_san_ip_names(leaf), acr_tls__x509certificate_common_name(leaf), acr_tls__x509certificate_san_present(leaf)))
                                        else None
                                    )
                                    if al_truthy(acr_tls__x509_leaf_usage_ok(leaf))
                                    else None
                                )
                                if (now <= acr_tls__x509certificate_not_after(leaf))
                                else None
                            )
                            if (now >= acr_tls__x509certificate_not_before(leaf))
                            else None
                        )
                )(head(chain))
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

# Check each CertificateEntry length and extension vector without treating the chain as PKI trust.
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
                    lambda next:
                        (
                            (
                                acr_tls__tls_cert_entries_ok(msg, next, end)
                                if (not (acr_tls__tls_extensions(msg, off, next, {}) is None))
                                else None
                            )
                            if (next <= end)
                            else None
                        )
                )(al_wrap((off + acr_tls__u16_be_at(msg, ext))))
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

# Bind the signature to the RFC 8446 server context and handshake hash.
# local
def acr_tls__tls_cv_context(th_hash: str) -> str:
    return ("                                                                " + "TLS 1.3, server CertificateVerify" + bytes_byte(0) + th_hash)

# Parse and verify a supported TLS 1.3 CertificateVerify signature.
# local
def acr_tls__tls_verify_cv(msg: str, cert_pub: AcrTls__X509PublicKey, transcript: str) -> bool:
    if (al_len(msg) < 8):
        return None
    else:
        scheme = acr_tls__u16_be_at(msg, 4)
        sig_len = acr_tls__u16_be_at(msg, 6)
        if (not al_num_eq(al_len(msg), al_wrap((8 + sig_len)))):
            return None
        else:
            sig = al_sub(msg, 8, al_wrap((8 + sig_len)))
            ctx = acr_tls__tls_cv_context(sha256(transcript))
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

# Read EncryptedExtensions, Certificate, CertificateVerify and Finished in exactly that order.
# Each complete message is hashed once, regardless of where records split or coalesce it.
# Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_client_flight(fd: int, hk: dict[str, str], tr: str, pin: str, ca_pem: str, require_ca: bool, sni: str, timeout_ms: int, expected: int, seq: AcrTls__Word64, buf: str, pub: AcrTls__X509PublicKey) -> AcrTls__TLSConnection | None:
    allow_ccs = (
        al_bool(al_num_eq(expected, 8)) and
        (
            al_bool(al_num_eq(acr_tls__word64_hi(seq), 0)) and
            (al_bool(al_num_eq(acr_tls__word64_lo(seq), 0)) and al_equal(buf, ""))
        )
    )
    part = acr_tls__tls_read_hs(fd, timeout_ms, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allow_ccs)
    if (part is None):
        return acr_tls__tls_abort(fd)
    else:
        msg = al_at(part, 0)
        rest = al_at(part, 1)
        next = al_at(part, 2)
        if al_num_eq(expected, 8):
            ext = acr_tls__tls_ext_at(msg, 4)
            if ((ext is None) or (not al_truthy(acr_tls__tls_ee_valid(ext)))):
                return acr_tls__tls_abort(fd)
            else:
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), pin, ca_pem, require_ca, sni, timeout_ms, 11, next, rest, pub)
        elif al_num_eq(expected, 11):
            ders = acr_tls__tls_extract_cert_chain(msg)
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
                else acr_tls__x509_parse_roots(acr_tls__acr_tls_parse_pem(ca_pem), None)
            )
            trusted = (
                True
                if (not al_truthy(require_ca))
                else (
                    acr_tls__x509_validate_chain(chain, roots, sni, acr_tls__x509_now_seconds())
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
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), pin, ca_pem, require_ca, sni, timeout_ms, 15, next, rest, key)
        elif al_num_eq(expected, 15):
            if al_truthy(acr_tls__tls_verify_cv(msg, pub, tr)):
                return acr_tls__tls_client_flight(fd, hk, (tr + msg), pin, ca_pem, require_ca, sni, timeout_ms, 20, next, rest, pub)
            else:
                return acr_tls__tls_abort(fd)
        elif al_num_eq(expected, 20):
            if (al_equal(rest, "") and
                al_truthy(acr_tls__tls_finished_ok(msg, hk.get(sym("s-hs")), sha256(tr)))):
                return acr_tls__tls_client_send_finished(fd, hk, sha256((tr + msg)))
            else:
                return acr_tls__tls_abort(fd)
        else:
            return acr_tls__tls_abort(fd)

# This ClientHello requests only the optional SNI acknowledgement or supported group hint in EE.
# local
def acr_tls__tls_ee_valid(ext: dict[int, str]) -> bool:
    sni = al_bool((0 in ext))
    groups = al_bool((10 in ext))
    return (
        (
            (
                True
                if (not al_truthy(groups))
                else (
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
                )(ext.get(10))
            )
            if ((not al_truthy(sni)) or al_equal(ext.get(0), ""))
            else None
        )
        if al_num_eq(al_len(ext), al_wrap(((1 if al_truthy(sni) else 0) + (1 if al_truthy(groups) else 0))))
        else None
    )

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
def acr_tls__tls_client_process_hs(fd: int, hk: dict[str, str], tr: str, pin: str, ca_pem: str, require_ca: bool, sni: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    return acr_tls__tls_client_flight(fd, hk, tr, pin, ca_pem, require_ca, sni, timeout_ms, 8, acr_tls__tls_seq_zero(), "", acr_tls__make_x509publickey(sym("none"), "", 0))

# Install application traffic keys only after the expected Finished is verified.
# local
def acr_tls__tls_app_connection(fd: int, ak: dict[str, str], client: bool) -> AcrTls__TLSConnection:
    return acr_tls__make_tlsconnection(
        fd,
        client,
        ak.get(sym("c-key")),
        ak.get(sym("c-iv")),
        ak.get(sym("s-key")),
        ak.get(sym("s-iv")),
        acr_tls__tls_seq_zero(),
        acr_tls__tls_seq_zero()
    )

# Send the client Finished before installing application keys.
# local
# !caps: !io
def acr_tls__tls_client_send_finished(fd: int, hk: dict[str, str], fh: str) -> AcrTls__TLSConnection | None:
    msg = acr_tls__tls_build_finished(hk.get(sym("c-hs")), fh)
    if (acr_tls__tls_write_enc(fd, hk.get(sym("c-key")), hk.get(sym("c-iv")), acr_tls__tls_seq_zero(), 22, msg) is None):
        return acr_tls__tls_abort(fd)
    else:
        return acr_tls__tls_app_connection(fd, acr_tls__tls13_derive_app_secrets(hk.get(sym("hs-secret")), fh), True)

# Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
# !caps: (!io !fs-ro)
def acr_tls__acr_tls_accept(lfd: int, cert_der: str, priv_seed: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    fd = acr_tcp_accept(lfd, timeout_ms)
    if (fd is None):
        return None
    else:
        return acr_tls__tls_server_hs(fd, cert_der, priv_seed, timeout_ms)

# Reassemble and validate ClientHello before deriving keys or writing the server flight.
# local
# !caps: (!io !fs-ro)
def acr_tls__tls_server_hs(fd: int, cert_der: str, seed: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    rec = acr_tls__tls_read_hs(fd, timeout_ms, "", "", acr_tls__tls_seq_zero(), "", 1, None)
    if ((rec is None) or
        (not al_equal(al_at(rec, 1), "")) or
        (al_len(cert_der) > 262131) or
        (not al_num_eq(al_len(seed), 32))):
        return acr_tls__tls_abort(fd)
    else:
        ch = al_at(rec, 0)
        hello = acr_tls__tls_parse_client_hello(ch)
        if (hello is None):
            return acr_tls__tls_abort(fd)
        else:
            priv = acr_tls__random32()
            shared = acr_tls__tls_shared_secret(priv, head(hello))
            if (shared is None):
                return acr_tls__tls_abort(fd)
            else:
                sh = acr_tls__tls_build_server_hello(acr_tls__random32(), acr_tls__x25519_base(priv), tail(hello))
                tr = (ch + sh)
                hk = acr_tls__tls13_derive_hs_secrets(shared, sha256(tr))
                if ((acr_tls__tls_write_record(fd, 22, sh) is None) or
                    ((not al_equal(tail(hello), "")) and (acr_tls__tls_write_record(fd, 20, bytes_byte(1)) is None))):
                    return acr_tls__tls_abort(fd)
                else:
                    return acr_tls__tls_server_send_flight(fd, hk, tr, cert_der, seed, timeout_ms)

# Write server flight messages, splitting large messages without resetting their sequence number.
# local
# !caps: !io
def acr_tls__tls_server_send_flight(fd: int, hk: dict[str, str], tr: str, der: str, seed: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    sk = hk.get(sym("s-key"))
    iv = hk.get(sym("s-iv"))
    ee = acr_tls__tls_build_ee()
    cert = acr_tls__tls_build_cert(der)
    tr_2 = (tr + ee + cert)
    cv = acr_tls__tls_build_cv(seed, sha256(tr_2))
    tr_3 = (tr_2 + cv)
    fin = acr_tls__tls_build_finished(hk.get(sym("s-hs")), sha256(tr_3))
    seq = acr_tls__tls_write_hs(fd, sk, iv, acr_tls__tls_seq_zero(), ee, 0)
    seq_2 = (None if (seq is None) else acr_tls__tls_write_hs(fd, sk, iv, seq, cert, 0))
    seq_3 = (None if (seq_2 is None) else acr_tls__tls_write_hs(fd, sk, iv, seq_2, cv, 0))
    seq_4 = (None if (seq_3 is None) else acr_tls__tls_write_hs(fd, sk, iv, seq_3, fin, 0))
    if (seq_4 is None):
        return acr_tls__tls_abort(fd)
    else:
        return acr_tls__tls_server_read_fin(fd, hk, sha256((tr_3 + fin)), timeout_ms)

# Verify the reassembled client Finished, then derive application keys up to server Finished.
# local
# !caps: !io
def acr_tls__tls_server_read_fin(fd: int, hk: dict[str, str], fh: str, timeout_ms: int) -> AcrTls__TLSConnection | None:
    fin = acr_tls__tls_read_hs(fd, timeout_ms, hk.get(sym("c-key")), hk.get(sym("c-iv")), acr_tls__tls_seq_zero(), "", 20, True)
    if ((not (fin is None)) and
        al_equal(al_at(fin, 1), "") and
        al_truthy(acr_tls__tls_finished_ok(al_at(fin, 0), hk.get(sym("c-hs")), fh))):
        return acr_tls__tls_app_connection(fd, acr_tls__tls13_derive_app_secrets(hk.get(sym("hs-secret")), fh), None)
    else:
        return acr_tls__tls_abort(fd)

# Copy the state with one current direction's record sequence advanced.
# local
def acr_tls__tls_update_seq(conn: AcrTls__TLSConnection, client_direction: bool, seq: AcrTls__Word64) -> AcrTls__TLSConnection:
    return acr_tls__make_tlsconnection(
        acr_tls__tlsconnection_fd(conn),
        acr_tls__tlsconnection_client(conn),
        acr_tls__tlsconnection_c_key(conn),
        acr_tls__tlsconnection_c_iv(conn),
        acr_tls__tlsconnection_s_key(conn),
        acr_tls__tlsconnection_s_iv(conn),
        (seq if al_truthy(client_direction) else acr_tls__tlsconnection_c_seq(conn)),
        (acr_tls__tlsconnection_s_seq(conn) if al_truthy(client_direction) else seq)
    )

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

# Write application data. Use only the returned state; nil is terminal and already closes the socket.
# !caps: !io
def acr_tls__acr_tls_write(conn: AcrTls__TLSConnection, data: str) -> AcrTls__TLSConnection | None:
    client = acr_tls__tlsconnection_client(conn)
    seq = (
        acr_tls__tlsconnection_c_seq(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_s_seq(conn)
    )
    if (not al_truthy(acr_tls__tls_seq_ok(seq))):
        return acr_tls__tls_abort(acr_tls__tlsconnection_fd(conn))
    else:
        return acr_tls__tls_write_loop(conn, (
            acr_tls__tlsconnection_c_key(conn)
            if al_truthy(client)
            else acr_tls__tlsconnection_s_key(conn)
        ), (acr_tls__tlsconnection_c_iv(conn) if al_truthy(client) else acr_tls__tlsconnection_s_iv(conn)), data, 0, seq)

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

# Consume complete tickets and retain at most one partial ticket for the next record.
# local
def acr_tls__tls_consume_tickets(buf: str, off: int) -> str | None:
    n = al_len(buf)
    if al_num_eq(off, n):
        return ""
    elif (not al_num_eq(al_at(buf, off), 4)):
        return None
    elif (al_wrap((off + 4)) > n):
        return al_sub(buf, off, n)
    else:
        end = al_wrap((al_wrap((off + 4)) + acr_tls__u24_be_at(buf, al_wrap((off + 1)))))
        if (al_wrap((end - off)) > 131850):
            return None
        elif (end > n):
            return al_sub(buf, off, n)
        elif (not al_truthy(acr_tls__tls_ticket_ok(al_sub(buf, off, end)))):
            return None
        else:
            return acr_tls__tls_consume_tickets(buf, end)

# Consume application records or authenticated warning close_notify; reject invalid alert levels,
# other alerts, key transitions, and unbounded post-handshake ticket floods.
# local
# !caps: !io
def acr_tls__tls_read_loop[R](conn: AcrTls__TLSConnection, key: str, iv: str, timeout_ms: int, seq: AcrTls__Word64, pending: str, rem_tickets: int) -> tuple[AcrTls__TLSConnection, R] | None:
    if (not al_truthy(acr_tls__tls_seq_ok(seq))):
        return None
    else:
        rec = acr_tls__tls_read_record(acr_tls__tlsconnection_fd(conn), timeout_ms)
        dec = (None if (rec is None) else acr_tls__tls_decrypt_record(rec, key, iv, seq))
        if (dec is None):
            return None
        else:
            ct = head(dec)
            body = tail(dec)
            next = acr_tls__tls_seq_next(seq)
            client = acr_tls__tlsconnection_client(conn)
            if (al_num_eq(ct, 22) and al_truthy(client)):
                if (rem_tickets <= 0):
                    return None
                else:
                    rest = acr_tls__tls_consume_tickets((pending + body), 0)
                    if (rest is None):
                        return None
                    else:
                        return acr_tls__tls_read_loop(conn, key, iv, timeout_ms, next, rest, al_wrap((rem_tickets - 1)))
            elif (not al_equal(pending, "")):
                return None
            elif (al_num_eq(ct, 23) or
                (al_num_eq(ct, 21) and
                    al_num_eq(al_len(body), 2) and
                    al_num_eq(al_at(body, 0), 1) and
                    al_num_eq(al_at(body, 1), 0))):
                return cons(
                    acr_tls__tls_update_seq(conn, al_bool((not al_truthy(client))), next),
                    (body if al_num_eq(ct, 23) else sym("eof"))
                )
            else:
                return None

# Read application data or authenticated close_notify ('eof).
# nil is terminal, including timeout. The caller still owns and must close the socket.
# !caps: !io
def acr_tls__acr_tls_read[R](conn: AcrTls__TLSConnection, timeout_ms: int) -> tuple[AcrTls__TLSConnection, R] | None:
    client = acr_tls__tlsconnection_client(conn)
    return acr_tls__tls_read_loop(conn, (
        acr_tls__tlsconnection_s_key(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_c_key(conn)
    ), (acr_tls__tlsconnection_s_iv(conn) if al_truthy(client) else acr_tls__tlsconnection_c_iv(conn)), timeout_ms, (
        acr_tls__tlsconnection_s_seq(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_c_seq(conn)
    ), "", 16)

# Send close_notify when the write sequence is still usable, then release the socket once.
# !caps: !io
def acr_tls__acr_tls_close(conn: AcrTls__TLSConnection) -> bool:
    fd = acr_tls__tlsconnection_fd(conn)
    client = acr_tls__tlsconnection_client(conn)
    acr_tls__tls_write_enc(fd, (
        acr_tls__tlsconnection_c_key(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_s_key(conn)
    ), (acr_tls__tlsconnection_c_iv(conn) if al_truthy(client) else acr_tls__tlsconnection_s_iv(conn)), (
        acr_tls__tlsconnection_c_seq(conn)
        if al_truthy(client)
        else acr_tls__tlsconnection_s_seq(conn)
    ), 21, acr_tls__bytes_u16_be(256))
    return acr_tcp_close(fd)

# Tail-recursive HTTPS accept loop; waits indefinitely until acr-https-stop closes lfd.
# local
# !caps: (!io !fs-ro !actors !dyn)
def acr_tls__acr_https_accept_loop[R](lfd: int, cert_der: str, priv_seed: str, handler: Callable[[dict[str, str]], dict[str, R]]) -> bool:
    fd = acr_tcp_accept(lfd, -1)
    if (not (fd is None)):
        spawn((lambda : acr_tls__acr_https_handle_conn(fd, cert_der, priv_seed, handler)), None)
        return acr_tls__acr_https_accept_loop(lfd, cert_der, priv_seed, handler)
    else:
        return None

# Start HTTPS with a handler receiving :method, :path, :query and :body strings.
# The returned listener handle supplies the bound port and supports stop.
# !caps: (!io !fs-ro !actors !dyn)
def acr_tls__acr_https_start[R](port: int, handler: Callable[[dict[str, str]], dict[str, R]], cert_der: str, priv_seed: str) -> dict[str, int]:
    lr = acr_tcp_listen(port)
    lfd = head(lr)
    actual_port = tail(lr)
    parent = self()
    srv_pid = spawn(
        (lambda : (send(parent, [sym("ready"), actual_port]), acr_tls__acr_https_accept_loop(lfd, cert_der, priv_seed, handler))[-1]),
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

# Stop HTTPS server.
# !caps: (!io !actors)
def acr_tls__acr_https_stop(handle: dict[str, int]) -> bool:
    acr_tcp_close(handle.get(sym("lfd")))
    return True

# Read complete HTTP request (headers + declared Content-Length body) over TLS before dispatch.
# Bounds consecutive zero-length Application Data records so an idle/empty-record peer cannot stall forever.
# local
# !caps: !io
def acr_tls__acr_https_read_req_loop(conn: AcrTls__TLSConnection, timeout_ms: int, acc: str, max_len: int, rem_empty: int) -> tuple[AcrTls__TLSConnection, str] | None:
    if (al_len(acc) >= max_len):
        return None
    else:
        bs = acr_tls__find_http_body_start(acc, 0)
        if (bs >= 0):
            cl = acr_tls__parse_http_content_length(acc, 0, bs, -2)
            if al_num_eq(cl, -1):
                return None
            elif al_num_eq(cl, -2):
                return cons(conn, acc)
            elif (al_wrap((al_len(acc) - bs)) >= cl):
                return cons(conn, al_sub(acc, 0, al_wrap((bs + cl))))
            else:
                rd = acr_tls__acr_tls_read(conn, timeout_ms)
                if ((rd is None) or al_eq(tail(rd), sym("eof"))):
                    return None
                else:
                    chunk = tail(rd)
                    ne = (al_wrap((rem_empty - 1)) if al_num_eq(al_len(chunk), 0) else 16)
                    if (ne < 0):
                        return None
                    else:
                        return acr_tls__acr_https_read_req_loop(head(rd), timeout_ms, (acc + chunk), max_len, ne)
        else:
            rd = acr_tls__acr_tls_read(conn, timeout_ms)
            if ((rd is None) or al_eq(tail(rd), sym("eof"))):
                return None
            else:
                chunk = tail(rd)
                ne = (al_wrap((rem_empty - 1)) if al_num_eq(al_len(chunk), 0) else 16)
                if (ne < 0):
                    return None
                else:
                    return acr_tls__acr_https_read_req_loop(head(rd), timeout_ms, (acc + chunk), max_len, ne)

# Handle one HTTPS connection (reads complete HTTP request before dispatch; never reuses AEAD nonces).
# local
# !caps: (!io !fs-ro !actors !dyn)
def acr_tls__acr_https_handle_conn[R](fd: int, cert_der: str, priv_seed: str, handler: Callable[[dict[str, str]], dict[str, R]]) -> bool:
    conn = acr_tls__tls_server_hs(fd, cert_der, priv_seed, 10000)
    if (conn is None):
        return None
    else:
        rd = acr_tls__acr_https_read_req_loop(conn, 10000, "", 4194304, 16)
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
# !caps: !dyn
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

# Build simple HTTP response.
# local
def acr_tls__build_http_resp[V](resp: dict[str, V]) -> str:
    status = (resp.get(sym(":status")) if (sym(":status") in resp) else 200)
    body = (resp.get(sym(":body")) if (sym(":body") in resp) else "")
    ct = (resp.get(sym(":content-type")) if (sym(":content-type") in resp) else "text/plain")
    return ("HTTP/1.1 " + str(status) + " OK\r\n" + "Content-Type: " + ct + "\r\n" + "Content-Length: " + acr_tls__number_to_string(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body)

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

# Read HTTPS response records until authenticated close_notify ('eof), rejecting truncated/error reads
# and bounding consecutive zero-length Application Data records.
# local
# !caps: !io
def acr_tls__acr_https_read_loop(conn: AcrTls__TLSConnection, timeout_ms: int, acc: str, max_len: int, rem_empty: int) -> tuple[AcrTls__TLSConnection, str] | None:
    if (al_len(acc) >= max_len):
        return None
    else:
        rd = acr_tls__acr_tls_read(conn, timeout_ms)
        if (rd is None):
            return None
        elif al_eq(tail(rd), sym("eof")):
            return cons(head(rd), acc)
        else:
            conn2 = head(rd)
            data = tail(rd)
            ne = (al_wrap((rem_empty - 1)) if al_num_eq(al_len(data), 0) else 16)
            if (ne < 0):
                return None
            else:
                acc2 = (acc + data)
                bs = acr_tls__find_http_body_start(acc2, 0)
                if (bs >= 0):
                    cl = acr_tls__parse_http_content_length(acc2, 0, bs, -2)
                    if al_num_eq(cl, -1):
                        return None
                    elif ((cl >= 0) and (al_wrap((al_len(acc2) - bs)) >= cl)):
                        return cons(conn2, acc2)
                    else:
                        return acr_tls__acr_https_read_loop(conn2, timeout_ms, acc2, max_len, ne)
                else:
                    return acr_tls__acr_https_read_loop(conn2, timeout_ms, acc2, max_len, ne)

# Internal HTTPS request implementation with optional Ed25519 pubkey pinning.
# Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
# local
# !caps: (!io !fs-ro)
def acr_tls__acr_https_request_impl(host: str, port: int, method: str, path: str, body: str, pin_pub: str, timeout_ms: int) -> str | None:
    req_path = (path if (al_len(path) > 0) else "/")
    if (not (al_truthy(acr_tls__https_wire_atom_p(host)) and
        al_truthy(acr_tls__https_wire_atom_p(method)) and
        al_truthy(acr_tls__https_wire_atom_p(req_path)))):
        return None
    else:
        conn = (
            acr_tls__acr_tls_connect_pinned(host, port, pin_pub, timeout_ms)
            if (al_len(pin_pub) > 0)
            else acr_tls__acr_tls_connect(host, port, timeout_ms)
        )
        return acr_tls__acr_https_request_connection(conn, host, method, req_path, body, timeout_ms)

# Send one HTTP/1.1 request over an already authenticated TLS connection.
# local
# !caps: !io
def acr_tls__acr_https_request_connection(conn: AcrTls__TLSConnection | None, host: str, method: str, path: str, body: str, timeout_ms: int) -> str | None:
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
            rd_result = acr_tls__acr_https_read_loop(conn2, timeout_ms, "", 4194304, 16)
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

# Make a CA-verified HTTPS request with an explicit SNI/hostname identity.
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
        pem = acr_tls__x509_load_ca_argument(ca_pem_or_path)
        return acr_tls__acr_https_request_connection(acr_tls__tls_connect_impl(host, port, sni, "", pem, True, timeout_ms), acr_tls__https_host_header(sni), method, req_path, body, timeout_ms)

