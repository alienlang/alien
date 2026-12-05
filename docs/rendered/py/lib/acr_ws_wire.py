# [Alien pure view (python) | 60 fns, 0 structs | 3 effectful]
from __future__ import annotations
from typing import Annotated
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_ws_wire

# export: u16-be-at, u32-be-at, acr-ws-sha1, acr-ws-base64-encode, acr-ws-accept-key, ws-valid-client-key-p, bytes-ct-eq, acr-ws-rand-bytes, trim-ows, wire-atom-p, header-has-token-ci, head-framing-ok-p, parse-headers-loop, ws-xor-mask-chunks, ws-unmask, encode-ws-frame, ws-valid-utf8-p, encode-close-payload, ws-valid-opcode-p, ws-valid-close-code-p, ws-fast-plen

# Mask a fixnum to unsigned 32 bits.
# local
def acr_ws_wire__u32(x: int) -> int:
    return (x & 4294967295)

# Add two 32-bit words modulo 2^32.
# local
def acr_ws_wire__u32_plus_(a: int, b: int) -> int:
    return (al_wrap((a + b)) & 4294967295)

# Overflow-safe 32-bit left rotation by n (1 <= n <= 31) within 61-bit signed fixnums.
# local
def acr_ws_wire__u32_rotl(v: int, n: int) -> int:
    v32 = (v & 4294967295)
    rshift = al_wrap((32 - n))
    lo_mask = al_wrap((al_wrap((1 << (rshift & 63))) - 1))
    return (al_wrap(((v32 & lo_mask) << (n & 63))) | (v32 >> (rshift & 63)))

# Encode an unsigned 32-bit word as 4 big-endian bytes.
# local
def acr_ws_wire__bytes_u32_be(v: int) -> str:
    return (bytes_byte(((v >> 24) & 255)) + bytes_byte(((v >> 16) & 255)) + bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Encode an unsigned 16-bit word as 2 big-endian bytes.
# local
def acr_ws_wire__bytes_u16_be(v: int) -> str:
    return (bytes_byte(((v >> 8) & 255)) + bytes_byte((v & 255)))

# Read an unsigned 16-bit big-endian integer from s at byte offset i.
def acr_ws_wire__u16_be_at(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))

# Read an unsigned 32-bit big-endian integer from s at byte offset i.
def acr_ws_wire__u32_be_at(s: str, i: int) -> int:
    return (al_wrap((acr_ws_wire__u16_be_at(s, i) << 16)) | acr_ws_wire__u16_be_at(s, al_wrap((i + 2))))

# Build n zero bytes tail-recursively.
# local
def acr_ws_wire__zero_bytes_loop(n: int, acc: list[str]) -> str:
    if (n <= 0):
        return bytes_concat(acc)
    elif (n >= 8):
        return acr_ws_wire__zero_bytes_loop(al_wrap((n - 8)), cons(bytes_u64(0), acc))
    else:
        return acr_ws_wire__zero_bytes_loop(0, cons(al_sub(bytes_u64(0), 0, n), acc))

# Return a string of n zero bytes.
# local
def acr_ws_wire__zero_bytes(n: int) -> str:
    return acr_ws_wire__zero_bytes_loop(n, None)

# Pad message according to RFC 3174 Section 4 (0x80, zero pad to 56 mod 64, 64-bit BE bit length).
# local
def acr_ws_wire__sha1_pad(msg: str) -> str:
    ml = al_len(msg)
    ml_bits = (ml * 8)
    rem = (al_wrap((ml + 1)) % 64)
    zeros_needed = (al_wrap((56 - rem)) if (rem <= 56) else al_wrap((120 - rem)))
    hi_bits = al_int(al_div(ml_bits, 4294967296))
    lo_bits = al_int((ml_bits % 4294967296))
    return (msg + bytes_byte(128) + acr_ws_wire__zero_bytes(zeros_needed) + acr_ws_wire__bytes_u32_be(hi_bits) + acr_ws_wire__bytes_u32_be(lo_bits))

# Fill the 80-word SHA-1 message schedule in-place on a uniquely owned 80-limb !i64-vec.
# local
def acr_ws_wire__sha1_schedule(msg: str, off: int, t_idx: int, w: Annotated[list[int], 80]) -> Annotated[list[int], 80]:
    if (t_idx >= 80):
        return w
    else:
        word = (
            acr_ws_wire__u32_be_at(msg, al_wrap((off + al_wrap((t_idx * 4)))))
            if (t_idx < 16)
            else acr_ws_wire__u32_rotl(((al_vec_ref(w, al_wrap((t_idx - 3))) ^ al_vec_ref(w, al_wrap((t_idx - 8)))) ^ (al_vec_ref(w, al_wrap((t_idx - 14))) ^ al_vec_ref(w, al_wrap((t_idx - 16))))), 1)
        )
        w1: Annotated[list[int], 80] = i64_vec_set(w, t_idx, word)
        return acr_ws_wire__sha1_schedule(msg, off, al_wrap((t_idx + 1)), w1)

# Run the 80 SHA-1 compression rounds on one 64-byte block and return updated (tuple h0..h4).
# local
def acr_ws_wire__sha1_rounds(w: Annotated[list[int], 80], t_idx: int, a: int, b: int, c: int, d: int, e: int, h0: int, h1: int, h2: int, h3: int, h4: int) -> tuple[int, int, int, int, int]:
    if (t_idx >= 80):
        return [
            acr_ws_wire__u32_plus_(h0, a),
            acr_ws_wire__u32_plus_(h1, b),
            acr_ws_wire__u32_plus_(h2, c),
            acr_ws_wire__u32_plus_(h3, d),
            acr_ws_wire__u32_plus_(h4, e)
        ]
    else:
        nb = (b ^ 4294967295)
        f = (((b & c) | (nb & d)) if (t_idx < 20) else (((b ^ c) ^ d) if (t_idx < 40) else ((((b & c) | (b & d)) | (c & d)) if (t_idx < 60) else ((b ^ c) ^ d))))
        k = (1518500249 if (t_idx < 20) else (1859775393 if (t_idx < 40) else (2400959708 if (t_idx < 60) else 3395469782)))
        temp = acr_ws_wire__u32_plus_(acr_ws_wire__u32_plus_(acr_ws_wire__u32_plus_(acr_ws_wire__u32_rotl(a, 5), f), acr_ws_wire__u32_plus_(e, k)), al_vec_ref(w, t_idx))
        return acr_ws_wire__sha1_rounds(w, al_wrap((t_idx + 1)), temp, a, acr_ws_wire__u32_rotl(b, 30), c, d, h0, h1, h2, h3, h4)

# Process all 64-byte blocks of padded message and emit the 20-byte big-endian digest.
# local
def acr_ws_wire__sha1_blocks(padded: str, off: int, n: int, h0: int, h1: int, h2: int, h3: int, h4: int) -> str:
    if (off >= n):
        return (acr_ws_wire__bytes_u32_be(h0) + acr_ws_wire__bytes_u32_be(h1) + acr_ws_wire__bytes_u32_be(h2) + acr_ws_wire__bytes_u32_be(h3) + acr_ws_wire__bytes_u32_be(h4))
    else:
        w = acr_ws_wire__sha1_schedule(padded, off, 0, ([0] * 80))
        nh = acr_ws_wire__sha1_rounds(w, 0, h0, h1, h2, h3, h4, h0, h1, h2, h3, h4)
        return acr_ws_wire__sha1_blocks(padded, al_wrap((off + 64)), n, al_at(nh, 0), al_at(nh, 1), al_at(nh, 2), al_at(nh, 3), al_at(nh, 4))

# Compute the raw 20-byte SHA-1 digest of msg (RFC 3174).
def acr_ws_wire__acr_ws_sha1(msg: str) -> str:
    padded = acr_ws_wire__sha1_pad(msg)
    return acr_ws_wire__sha1_blocks(padded, 0, al_len(padded), 1732584193, 4023233417, 2562383102, 271733878, 3285377520)

# Map a 6-bit index 0..63 to its RFC 4648 standard Base64 character byte.
# local
def acr_ws_wire__b64_char_byte(idx: int) -> str:
    return bytes_byte((al_wrap((65 + idx)) if (idx < 26) else (al_wrap((71 + idx)) if (idx < 52) else (al_wrap((idx - 4)) if (idx < 62) else (43 if al_num_eq(idx, 62) else 47)))))

# Encode 3-byte triplets from data[i..n) into reversed 4-char chunks.
# local
def acr_ws_wire__b64_enc_loop(data: str, i: int, n: int, acc: list[str]) -> str:
    rem = al_wrap((n - i))
    if (rem <= 0):
        return bytes_concat(reverse(acc))
    elif (rem >= 3):
        b0 = al_at(data, i)
        b1 = al_at(data, al_wrap((i + 1)))
        b2 = al_at(data, al_wrap((i + 2)))
        c0 = acr_ws_wire__b64_char_byte((b0 >> 2))
        c1 = acr_ws_wire__b64_char_byte((al_wrap(((b0 & 3) << 4)) | (b1 >> 4)))
        c2 = acr_ws_wire__b64_char_byte((al_wrap(((b1 & 15) << 2)) | (b2 >> 6)))
        c3 = acr_ws_wire__b64_char_byte((b2 & 63))
        return acr_ws_wire__b64_enc_loop(data, al_wrap((i + 3)), n, cons((c0 + c1 + c2 + c3), acc))
    elif al_num_eq(rem, 2):
        b0 = al_at(data, i)
        b1 = al_at(data, al_wrap((i + 1)))
        c0 = acr_ws_wire__b64_char_byte((b0 >> 2))
        c1 = acr_ws_wire__b64_char_byte((al_wrap(((b0 & 3) << 4)) | (b1 >> 4)))
        c2 = acr_ws_wire__b64_char_byte(al_wrap(((b1 & 15) << 2)))
        return bytes_concat(reverse(cons((c0 + c1 + c2 + "="), acc)))
    else:
        b0 = al_at(data, i)
        c0 = acr_ws_wire__b64_char_byte((b0 >> 2))
        c1 = acr_ws_wire__b64_char_byte(al_wrap(((b0 & 3) << 4)))
        return bytes_concat(reverse(cons((c0 + c1 + "=="), acc)))

# Encode raw byte string data using standard RFC 4648 Base64 with '=' padding.
def acr_ws_wire__acr_ws_base64_encode(data: str) -> str:
    return acr_ws_wire__b64_enc_loop(data, 0, al_len(data), None)

# Compute RFC 6455 Sec-WebSocket-Accept = Base64(SHA-1(key + GUID)).
def acr_ws_wire__acr_ws_accept_key(client_key: str) -> str:
    return acr_ws_wire__acr_ws_base64_encode(acr_ws_wire__acr_ws_sha1((client_key + "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")))

# Return t if c is a valid RFC 4648 Base64 data character (A-Z, a-z, 0-9, +, /).
# local
def acr_ws_wire__b64_data_char_p(c: int) -> bool:
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        (
            (al_bool((c >= 97)) and al_bool((c <= 122))) or
            (
                (al_bool((c >= 48)) and al_bool((c <= 57))) or
                (al_bool(al_num_eq(c, 43)) or al_bool(al_num_eq(c, 47)))
            )
        )
    )

# Validate that s[i..end) contains only Base64 data characters.
# local
def acr_ws_wire__b64_chars_ok_loop(s: str, i: int, end: int) -> bool:
    if (i >= end):
        return True
    elif al_truthy(acr_ws_wire__b64_data_char_p(al_at(s, i))):
        return acr_ws_wire__b64_chars_ok_loop(s, al_wrap((i + 1)), end)
    else:
        return None

# Return t if c is a valid final Base64 character for 16 bytes (zero low 4 pad bits: A, Q, g, w).
# local
def acr_ws_wire__b64_pad4_char_p(c: int) -> bool:
    return (
        al_bool(al_num_eq(c, 65)) or
        (al_bool(al_num_eq(c, 81)) or (al_bool(al_num_eq(c, 103)) or al_bool(al_num_eq(c, 119))))
    )

# Validate an RFC 6455 Sec-WebSocket-Key: canonical Base64 of 16 bytes (24 chars ending in "[AQgw]==").
def acr_ws_wire__ws_valid_client_key_p(key: str) -> bool:
    return (
        (
            (
                (
                    acr_ws_wire__b64_chars_ok_loop(key, 0, 21)
                    if al_truthy(acr_ws_wire__b64_pad4_char_p(al_at(key, 21)))
                    else None
                )
                if al_num_eq(al_at(key, 23), 61)
                else None
            )
            if al_num_eq(al_at(key, 22), 61)
            else None
        )
        if al_num_eq(al_len(key), 24)
        else None
    )

# Constant-time byte-string equality check for Sec-WebSocket-Accept verification.
def acr_ws_wire__bytes_ct_eq_loop(a: str, b: str, i: int, n: int, diff: int) -> bool:
    if (i >= n):
        return al_bool(al_num_eq(diff, 0))
    else:
        return acr_ws_wire__bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))

# Constant-time equality comparison for two byte strings.
def acr_ws_wire__bytes_ct_eq(a: str, b: str) -> bool:
    na = al_len(a)
    nb = al_len(b)
    if (not al_num_eq(na, nb)):
        return None
    else:
        return acr_ws_wire__bytes_ct_eq_loop(a, b, 0, na, 0)

# Read one fresh Linux kernel CSPRNG UUID via ACR dirty I/O pool (fails closed on error).
# local
# !caps: !fs-ro
def acr_ws_wire__kernel_random_uuid() -> str:
    u = read_file("/proc/sys/kernel/random/uuid")
    if al_num_eq(al_len(u), 37):
        return u
    else:
        raise RuntimeError("acr_ws: could not read kernel CSPRNG UUID")

# Accumulate n cryptographic random bytes in 32-byte SHA-256 blocks from fresh kernel UUIDs.
# local
# !caps: !fs-ro
def acr_ws_wire__rand_bytes_loop(rem: int, ctr: int, acc: list[str]) -> str:
    if (rem <= 0):
        return bytes_concat(reverse(acc))
    else:
        u0 = acr_ws_wire__kernel_random_uuid()
        u1 = (acr_ws_wire__kernel_random_uuid() if (rem > 16) else "")
        blk = sha256((u0 + ":" + u1 + ":" + str(ctr)))
        if (rem <= 32):
            return bytes_concat(reverse(cons(al_sub(blk, 0, rem), acc)))
        else:
            return acr_ws_wire__rand_bytes_loop(al_wrap((rem - 32)), al_wrap((ctr + 1)), cons(blk, acc))

# Generate n cryptographic random bytes using Linux kernel CSPRNG entropy (0 <= n <= 1048576).
# !caps: !fs-ro
def acr_ws_wire__acr_ws_rand_bytes(n: int) -> str:
    if (n <= 0):
        return ""
    elif (n > 1048576):
        raise RuntimeError("acr_ws: acr-ws-rand-bytes n exceeds maximum")
    else:
        return acr_ws_wire__rand_bytes_loop(n, 0, None)

# Return t if byte b is HTTP optional whitespace (SP or HTAB).
# local
def acr_ws_wire__ows_byte_p(b: int) -> bool:
    return (al_bool(al_num_eq(b, 32)) or al_bool(al_num_eq(b, 9)))

# Advance index past leading HTTP optional whitespace.
# local
def acr_ws_wire__trim_left(s: str, i: int, n: int) -> int:
    if ((i >= n) or (not al_truthy(acr_ws_wire__ows_byte_p(al_at(s, i))))):
        return i
    else:
        return acr_ws_wire__trim_left(s, al_wrap((i + 1)), n)

# Retreat index past trailing HTTP optional whitespace.
# local
def acr_ws_wire__trim_right(s: str, lo: int, hi: int) -> int:
    if ((hi <= lo) or (not al_truthy(acr_ws_wire__ows_byte_p(al_at(s, al_wrap((hi - 1))))))):
        return hi
    else:
        return acr_ws_wire__trim_right(s, lo, al_wrap((hi - 1)))

# Trim leading and trailing HTTP optional whitespace from s.
def acr_ws_wire__trim_ows(s: str) -> str:
    n = al_len(s)
    lo = acr_ws_wire__trim_left(s, 0, n)
    hi = acr_ws_wire__trim_right(s, lo, n)
    if (al_num_eq(lo, 0) and al_num_eq(hi, n)):
        return s
    else:
        return al_sub(s, lo, hi)

# Return t if byte b is an uppercase ASCII letter.
# local
def acr_ws_wire__ascii_upper_p(b: int) -> bool:
    return (al_bool((b >= 65)) and al_bool((b <= 90)))

# Convert ASCII uppercase letters in s[i..n) to lowercase.
# local
def acr_ws_wire__ascii_lower_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        b = al_at(s, i)
        return acr_ws_wire__ascii_lower_loop(s, al_wrap((i + 1)), n, cons(bytes_byte((al_wrap((b + 32)) if al_truthy(acr_ws_wire__ascii_upper_p(b)) else b)), acc))

# Convert s to ASCII lowercase.
# local
def acr_ws_wire__ascii_lower(s: str) -> str:
    return acr_ws_wire__ascii_lower_loop(s, 0, al_len(s), None)

# Return t if s contains no SP, HTAB, CTL, or DEL bytes (safe in request-target / Host).
# local
def acr_ws_wire__wire_atom_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((lambda b: (al_bool((b <= 32)) or al_bool(al_num_eq(b, 127))))(al_at(s, i))):
        return None
    else:
        return acr_ws_wire__wire_atom_loop(s, al_wrap((i + 1)), n)

# Validate that s is non-empty and contains no whitespace or control bytes.
def acr_ws_wire__wire_atom_p(s: str) -> bool:
    return (acr_ws_wire__wire_atom_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None)

# Check whether comma-separated token list val contains token needle-lc (case-insensitive).
# local
def acr_ws_wire__has_token_ci_loop(s: str, pos: int, n: int, needle_lc: str) -> bool:
    if (pos >= n):
        return None
    else:
        comma = bytes_find_byte(s, pos, 44)
        end = (n if (comma < 0) else comma)
        tok = acr_ws_wire__ascii_lower(acr_ws_wire__trim_ows(al_sub(s, pos, end)))
        if al_equal(tok, needle_lc):
            return True
        elif (comma < 0):
            return None
        else:
            return acr_ws_wire__has_token_ci_loop(s, al_wrap((comma + 1)), n, needle_lc)

# Return t if comma-separated header value val contains token needle-lc.
def acr_ws_wire__header_has_token_ci(val: str, needle_lc: str) -> bool:
    return acr_ws_wire__has_token_ci_loop(val, 0, al_len(val), needle_lc)

# Return t if byte b is a control byte other than HTAB.
# local
def acr_ws_wire__ctl_byte_p(b: int) -> bool:
    return ((al_bool((b < 32)) and al_bool((not al_num_eq(b, 9)))) or al_bool(al_num_eq(b, 127)))

# Return t if s[i..n) contains no control bytes other than HTAB.
# local
def acr_ws_wire__no_ctl_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy(acr_ws_wire__ctl_byte_p(al_at(s, i))):
        return None
    else:
        return acr_ws_wire__no_ctl_loop(s, al_wrap((i + 1)), n)

# Return t if every LF in s from pos onward is preceded by CR.
# local
def acr_ws_wire__lf_paired_loop(s: str, pos: int) -> bool:
    i = bytes_find_byte(s, pos, 10)
    if (i < 0):
        return True
    elif (al_num_eq(i, 0) or (not al_num_eq(al_at(s, al_wrap((i - 1))), 13))):
        return None
    else:
        return acr_ws_wire__lf_paired_loop(s, al_wrap((i + 1)))

# Return t if every CR in s[pos..n) is followed by LF.
# local
def acr_ws_wire__cr_paired_loop(s: str, pos: int, n: int) -> bool:
    i = bytes_find_byte(s, pos, 13)
    if (i < 0):
        return True
    elif ((al_wrap((i + 1)) >= n) or (not al_num_eq(al_at(s, al_wrap((i + 1))), 10))):
        return None
    else:
        return acr_ws_wire__cr_paired_loop(s, al_wrap((i + 1)), n)

# Return t if an HTTP Upgrade header block has no NUL byte and no bare CR or bare LF.
def acr_ws_wire__head_framing_ok_p(blk: str) -> bool:
    return (
        (
            acr_ws_wire__lf_paired_loop(blk, 0)
            if al_truthy(acr_ws_wire__cr_paired_loop(blk, 0, al_len(blk)))
            else None
        )
        if (bytes_find_byte(blk, 0, 0) < 0)
        else None
    )

# Validate the field-name token directly in the source. No whitespace is allowed before the colon.
# local
def acr_ws_wire__header_name_loop(s: str, i: int, end: int) -> bool:
    if al_num_eq(i, end):
        return True
    else:
        b = al_at(s, i)
        return (
            acr_ws_wire__header_name_loop(s, al_wrap((i + 1)), end)
            if al_truthy((
                True
                if ((b >= 48) and (b <= 57))
                else al_or(
                    acr_ws_wire__ascii_upper_p(b),
                    lambda: (
                        (al_bool((b >= 97)) and al_bool((b <= 122))) or
                        (
                            al_bool(al_num_eq(b, 33)) or
                            (
                                (al_bool((b >= 35)) and al_bool((b <= 39))) or
                                (
                                    al_bool(al_num_eq(b, 42)) or
                                    (
                                        al_bool(al_num_eq(b, 43)) or
                                        (
                                            al_bool(al_num_eq(b, 45)) or
                                            (
                                                al_bool(al_num_eq(b, 46)) or
                                                (
                                                    al_bool(al_num_eq(b, 94)) or
                                                    (
                                                        al_bool(al_num_eq(b, 95)) or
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
            ))
            else None
        )

# Parse HTTP header lines from raw[pos..n) into a lowercase-keyed map (joining duplicates with ", ").
# Reject obs-fold, invalid field names, and control bytes in values.
def acr_ws_wire__parse_headers_loop(raw: str, pos: int, n: int, acc: dict[str, str]) -> dict[str, str] | None:
    if (pos >= n):
        return acc
    else:
        crlf = string_find(raw, "\r\n", pos)
        eol = (crlf if (crlf >= 0) else n)
        next_pos = (al_wrap((crlf + 2)) if (crlf >= 0) else n)
        colon = bytes_find_byte(raw, pos, 58)
        if ((colon <= pos) or
            (colon >= eol) or
            (not al_truthy(acr_ws_wire__header_name_loop(raw, pos, colon))) or
            (not al_truthy(acr_ws_wire__no_ctl_loop(raw, al_wrap((colon + 1)), eol)))):
            return None
        else:
            k = acr_ws_wire__ascii_lower(al_sub(raw, pos, colon))
            v = acr_ws_wire__trim_ows(al_sub(raw, al_wrap((colon + 1)), eol))
            v1 = ((acc.get(k) + ", " + v) if (k in acc) else v)
            return acr_ws_wire__parse_headers_loop(raw, next_pos, n, map_put(acc, k, v1))

# Prepend the last few non-word-aligned payload bytes (payload byte i at data[base + i]) in wire order.
# local
def acr_ws_wire__xor_mask_tail(data: str, base: int, end: int, stop: int, mask_u32: int, acc: list[str]) -> list[str]:
    if al_num_eq(end, stop):
        return acc
    else:
        i = al_wrap((end - 1))
        k = ((mask_u32 >> (al_wrap(((i & 3) << 3)) & 63)) & 255)
        return acr_ws_wire__xor_mask_tail(data, base, i, stop, mask_u32, cons(bytes_byte((al_at(data, al_wrap((base + i))) ^ k)), acc))

# XOR eight payload bytes per iteration using two fixnum-safe words, prepending the chunks in wire order
# without a reversal; returns the chunk list.
# local
def acr_ws_wire__xor_mask_words(data: str, base: int, end: int, mask_u32: int, acc: list[str]) -> list[str]:
    if al_num_eq(end, 0):
        return acc
    else:
        i = al_wrap((end - 8))
        lo = bytes_u32((bytes_u32_at(data, al_wrap((base + i))) ^ mask_u32))
        hi = bytes_u32((bytes_u32_at(data, al_wrap((base + al_wrap((i + 4))))) ^ mask_u32))
        return acr_ws_wire__xor_mask_words(data, base, i, mask_u32, cons(lo, cons(hi, acc)))

# RFC 6455 XOR masking/unmasking of the n bytes data[base..base+n) with a 4-byte key, as a wire-order chunk
# list (masking is relative to the payload start, so base only selects where the payload lies).
def acr_ws_wire__ws_xor_mask_chunks(data: str, base: int, n: int, mask_u32: int) -> list[str]:
    aligned = (n & -8)
    return acr_ws_wire__xor_mask_words(data, base, aligned, mask_u32, acr_ws_wire__xor_mask_tail(data, base, n, aligned, mask_u32, None))

# Unmask the payload directly from its enclosing buffer, with the key at mask-off.
def acr_ws_wire__ws_unmask(buf: str, base: int, n: int, mask_off: int) -> str:
    if al_num_eq(n, 0):
        return ""
    else:
        return bytes_concat(acr_ws_wire__ws_xor_mask_chunks(buf, base, n, bytes_u32_at(buf, mask_off)))

# Encode the RFC 6455 payload-length field (7-bit, 16-bit or 64-bit form) with the mask bit mbit.
# local
def acr_ws_wire__ws_len_hdr(plen: int, mbit: int) -> str:
    if (plen <= 125):
        return bytes_byte((mbit | plen))
    elif (plen <= 65535):
        return (bytes_byte((mbit | 126)) + acr_ws_wire__bytes_u16_be(plen))
    else:
        return (bytes_byte((mbit | 127)) + acr_ws_wire__bytes_u32_be((plen >> 32)) + acr_ws_wire__bytes_u32_be((plen & 4294967295)))

# Encode one complete RFC 6455 frame (masked with 4-byte mask4 iff masked-p is true); a masked frame is
# assembled in one concatenation of the header and the masked payload chunks.
def acr_ws_wire__encode_ws_frame(opcode: int, fin: bool, masked_p: bool, mask4: str, payload: str) -> str:
    b0 = ((128 if al_truthy(fin) else 0) | (opcode & 15))
    plen = al_len(payload)
    if al_truthy(masked_p):
        return bytes_concat(
            cons(
                bytes_byte(b0),
                cons(
                    acr_ws_wire__ws_len_hdr(plen, 128),
                    cons(mask4, acr_ws_wire__ws_xor_mask_chunks(payload, 0, plen, bytes_u32_at(mask4, 0)))
                )
            )
        )
    else:
        return (bytes_byte(b0) + acr_ws_wire__ws_len_hdr(plen, 0) + payload)

# Return t if byte b is a valid RFC 3629 UTF-8 continuation byte (0x80..0xBF).
# local
def acr_ws_wire__utf8_cont_p(b: int) -> bool:
    return (al_bool((b >= 128)) and al_bool((b <= 191)))

# Strictly validate s[i..n) as RFC 3629 UTF-8 (rejects invalid leads, truncations, overlongs, surrogates, >U+10FFFF).
# local
def acr_ws_wire__ws_valid_utf8_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif ((al_wrap((n - i)) >= 4) and al_num_eq((bytes_u32_at(s, i) & 2155905152), 0)):
        return acr_ws_wire__ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
    else:
        b0 = al_at(s, i)
        if (b0 <= 127):
            return acr_ws_wire__ws_valid_utf8_loop(s, al_wrap((i + 1)), n)
        elif ((b0 >= 194) and (b0 <= 223)):
            if ((al_wrap((i + 1)) < n) and al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 1)))))):
                return acr_ws_wire__ws_valid_utf8_loop(s, al_wrap((i + 2)), n)
            else:
                return None
        elif al_num_eq(b0, 224):
            if ((al_wrap((i + 2)) < n) and
                al_truthy((lambda b1: (al_bool((b1 >= 160)) and al_bool((b1 <= 191))))(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 2)))))):
                return acr_ws_wire__ws_valid_utf8_loop(s, al_wrap((i + 3)), n)
            else:
                return None
        elif (((b0 >= 225) and (b0 <= 236)) or ((b0 >= 238) and (b0 <= 239))):
            if ((al_wrap((i + 2)) < n) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 2)))))):
                return acr_ws_wire__ws_valid_utf8_loop(s, al_wrap((i + 3)), n)
            else:
                return None
        elif al_num_eq(b0, 237):
            if ((al_wrap((i + 2)) < n) and
                al_truthy((lambda b1: (al_bool((b1 >= 128)) and al_bool((b1 <= 159))))(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 2)))))):
                return acr_ws_wire__ws_valid_utf8_loop(s, al_wrap((i + 3)), n)
            else:
                return None
        elif al_num_eq(b0, 240):
            if ((al_wrap((i + 3)) < n) and
                al_truthy((lambda b1: (al_bool((b1 >= 144)) and al_bool((b1 <= 191))))(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 2))))) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 3)))))):
                return acr_ws_wire__ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
            else:
                return None
        elif ((b0 >= 241) and (b0 <= 243)):
            if ((al_wrap((i + 3)) < n) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 2))))) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 3)))))):
                return acr_ws_wire__ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
            else:
                return None
        elif al_num_eq(b0, 244):
            if ((al_wrap((i + 3)) < n) and
                al_truthy((lambda b1: (al_bool((b1 >= 128)) and al_bool((b1 <= 143))))(al_at(s, al_wrap((i + 1))))) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 2))))) and
                al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, al_wrap((i + 3)))))):
                return acr_ws_wire__ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
            else:
                return None
        else:
            return None

# Return t iff byte string s is valid RFC 3629 UTF-8.
def acr_ws_wire__ws_valid_utf8_p(s: str) -> bool:
    return acr_ws_wire__ws_valid_utf8_loop(s, 0, al_len(s))

# Retreat cut index past any trailing UTF-8 continuation bytes so s[0..cut) stays valid UTF-8.
# local
def acr_ws_wire__utf8_truncate_loop(s: str, cut: int) -> int:
    if (cut <= 0):
        return 0
    elif al_truthy(acr_ws_wire__utf8_cont_p(al_at(s, cut))):
        return acr_ws_wire__utf8_truncate_loop(s, al_wrap((cut - 1)))
    else:
        return cut

# Truncate valid UTF-8 string s to at most max-bytes on a UTF-8 code-point boundary.
# local
def acr_ws_wire__utf8_truncate(s: str, max_bytes: int) -> str:
    if (al_len(s) <= max_bytes):
        return s
    else:
        return al_sub(s, 0, acr_ws_wire__utf8_truncate_loop(s, max_bytes))

# Encode a Close frame payload (2-byte big-endian code + UTF-8 reason truncated safely to <= 123 bytes).
def acr_ws_wire__encode_close_payload(code: int, reason: str) -> str:
    if (code <= 0):
        return ""
    else:
        return (acr_ws_wire__bytes_u16_be(code) + acr_ws_wire__utf8_truncate(reason, 123))

# Return t iff opcode is a valid RFC 6455 opcode (0, 1, 2, 8, 9, 10).
def acr_ws_wire__ws_valid_opcode_p(op: int) -> bool:
    return (
        al_bool(al_num_eq(op, 0)) or
        (
            al_bool(al_num_eq(op, 1)) or
            (
                al_bool(al_num_eq(op, 2)) or
                (al_bool(al_num_eq(op, 8)) or (al_bool(al_num_eq(op, 9)) or al_bool(al_num_eq(op, 10))))
            )
        )
    )

# Return t iff code is a legal RFC 6455 Section 7.4.1/7.4.2 on-the-wire close status code under the IANA
# WebSocket Close Code registry: 1000-1003, 1007-1014 (assigned), and 3000-4999 (registered/private use).
# Rejects 0-999, 1004-1006 and 1015 (reserved, MUST NOT appear on the wire), unassigned 1016-2999, and 5000+.
def acr_ws_wire__ws_valid_close_code_p(code: int) -> bool:
    return (
        (al_bool((code >= 1000)) and al_bool((code <= 1003))) or
        (
            (al_bool((code >= 1007)) and al_bool((code <= 1014))) or
            (al_bool((code >= 3000)) and al_bool((code <= 4999)))
        )
    )

# Payload length of a frame whose header starts buf when it passes every check read-one-frame applies (the
# 7/16/64-bit forms, minimal encoding, 64-bit MSB clear, max-frame-bytes), else -1; ext is the extended-length
# byte count (0, 2 or 8) and buf holds at least 2 + ext bytes.
def acr_ws_wire__ws_fast_plen(buf: str, len7: int, ext: int, max_frame_bytes: int) -> int:
    if al_num_eq(ext, 0):
        if (len7 > max_frame_bytes):
            return -1
        else:
            return len7
    elif al_num_eq(ext, 2):
        plen = acr_ws_wire__u16_be_at(buf, 2)
        if ((plen < 126) or (plen > max_frame_bytes)):
            return -1
        else:
            return plen
    else:
        hi = acr_ws_wire__u32_be_at(buf, 2)
        lo = acr_ws_wire__u32_be_at(buf, 6)
        max_hi = (max_frame_bytes >> 32)
        max_lo = (max_frame_bytes & 4294967295)
        if ((not al_num_eq((hi & 2147483648), 0)) or
            (al_num_eq(hi, 0) and (lo < 65536)) or
            (hi > max_hi) or
            (al_num_eq(hi, max_hi) and (lo > max_lo))):
            return -1
        else:
            return (al_wrap((hi << 32)) | lo)

