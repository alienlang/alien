# [Alien pure view (python) | 8 fns, 0 structs | 0 effectful]
from __future__ import annotations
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

# Fold the XOR of every byte pair into diff, so the loop never exits early on a mismatch; the trip count
# depends only on the public length.
# ct-declassify
# local
def bytes_ct_eq_loop(a: str, b: str, i: int, n: int, diff: int) -> bool:
    if (i >= n):
        return al_bool(al_num_eq(diff, 0))
    else:
        return bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))

# Constant-time byte-string equality: lengths are public, contents are compared without early exit.
# ct-check: 0s,1s
def bytes_ct_eq(a: str, b: str) -> bool:
    return (bytes_ct_eq_loop(a, b, 0, al_len(a), 0) if al_num_eq(al_len(a), al_len(b)) else None)

# Check a request tag against HMAC-SHA256(key, body) in constant time; key, body and tag may all be secret.
# ct-check: 0s,1s,2s
def verify_api_hmac(key: str, body: str, tag: str) -> bool:
    return bytes_ct_eq(hmac_sha256(key, body), tag)

# Append b ^ (mask & (a ^ b)) for bytes i..n: every byte of both keys is read whatever the mask.
# local
# !unique: sb: !strbuf, -> !strbuf
def select_loop(mask: int, a: str, b: str, i: int, n: int, sb: Strbuf) -> Strbuf:
    if (i >= n):
        return sb
    else:
        xb = al_at(b, i)
        return select_loop(mask, a, b, al_wrap((i + 1)), n, strbuf_push_byte_bang(sb, (xb ^ (mask & (al_at(a, i) ^ xb)))))

# Pick the primary key when use-primary is 1 and the fallback key when it is 0, with no secret branch or index:
# the bit becomes an all-ones or all-zero mask. Both keys have the same public length.
# ct-check: 0x,1s,2s
def select_fallback_key(use_primary: int, primary: str, fallback: str) -> str:
    n = al_len(fallback)
    if al_num_eq(al_len(primary), n):
        return strbuf_to_str(select_loop(al_wrap((0 - (use_primary & 1))), primary, fallback, 0, n, strbuf_new(n)))
    else:
        raise RuntimeError("select-fallback-key: key length mismatch")

# INSECURE, kept as a counterexample. It returns the same answers as bytes-ct-eq but stops at the first differing
# byte, so its running time tells an attacker how many leading tag bytes are right. alien-ir-verify --ct-check
# insecure-early-exit-eq:0s,1s rejects it at Level A (br on the byte compare) and Level B (jcc / b.cond on secret
# flags) on both targets. Do not annotate it with `ct-check:`.
def insecure_early_exit_eq(a: str, b: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif (not al_num_eq(al_at(a, i), al_at(b, i))):
        return None
    else:
        return insecure_early_exit_eq(a, b, al_wrap((i + 1)), n)

# One "name=ok" line, or "name=FAIL" when a self-check does not hold.
# local
def check(name: str, ok: bool) -> str:
    return (name + ("=ok" if al_truthy(ok) else "=FAIL"))

# Pure demo driver: RFC 4231 test case 2 MAC verification, a forged tag, key selection and the leaky compare.
def main() -> str:
    key = "Jefe"
    body = "what do ya want for nothing?"
    tag = hmac_sha256(key, body)
    forged = (al_sub(tag, 0, 31) + al_sub(tag, 0, 1))
    k1 = "primary-key-0123456789abcdef0123"
    k2 = "fallback-key-0123456789abcdef012"
    return string_join(
        [
            check("rfc4231-tc2", (al_bool(al_num_eq(al_len(tag), 32)) and al_bool(al_num_eq(bytes_u32be_at(tag, 0), 1541194054)))),
            check("verify-good", verify_api_hmac(key, body, tag)),
            check("reject-forged", al_bool((not al_truthy(verify_api_hmac(key, body, forged))))),
            check("select-primary", al_equal(select_fallback_key(1, k1, k2), k1)),
            check("select-fallback", al_equal(select_fallback_key(0, k1, k2), k2)),
            check("leaky-same-answer", al_equal(insecure_early_exit_eq(tag, forged, 0, 32), bytes_ct_eq(tag, forged)))
        ],
        " "
    )

