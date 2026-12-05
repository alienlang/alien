# [Alien pure view (python) | 128 fns, 22 structs | 81 effectful]
# effects: spawn=5
from __future__ import annotations
from dataclasses import dataclass
from typing import Generic, TypeVar
K = TypeVar("K")
Q = TypeVar("Q")
R = TypeVar("R")
S = TypeVar("S")
X = TypeVar("X")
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
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_reload

# export: xaoinfo, xaoinfo-format, xaoinfo-obj-id, xaoinfo-arch, xaoinfo-flags, xaoinfo-text-len, xaoinfo-gdata-len, xaoinfo-cdata-len, xaoinfo-sha256-hex, xaoinfo-byte-len, reload-sha256-hex, reload-validate-xao-bytes, reload-validate-xao-file, reload-build-xao7-bytes, versionspece, versionspec, versionspec-version, versionspec-metadata, versionspec-xao-info, make-version-spec, regmodentry, regmodentry-version, regmodentry-metadata, regmodentry-xao-info, reloadauditentry, reloadauditentry-seq, reloadauditentry-timestamp-ns, reloadauditentry-action, reloadauditentry-from-vsn, reloadauditentry-to-vsn, reloadauditentry-outcome, reloadauditentry-detail, reloadstatus, reloadstatus-version, reloadstatus-suspended, reloadstatus-queued-count, reloadstatus-upgrade-count, reloadstatus-downgrade-count, reloadstatus-rollback-count, reloadstatus-canary-active, reloadstatus-last-error, reloadstatus-shadow-divergences, fleetupgradereport, fleetupgradereport-strategy, fleetupgradereport-target-vsn, fleetupgradereport-upgraded-count, fleetupgradereport-rolled-back-count, fleetupgradereport-completed, fleetupgradereport-committed, fleetupgradereport-error, fleetupgradereport-workers, fleetworkeroutcome, fleetworkeroutcome-version, fleetworkeroutcome-upgrade, fleetworkeroutcome-rollback, fleetworkeroutcome-resume, fleetworkeroutcome-error, modactormsg, modactorpid, reloadregreq, reloadregresp, reloadregpid, reload-registry-start, reload-register-version, reload-load-xao-version, reload-get-version, reload-current-version, reload-history, reload-registry-stop, reloadsrvmsg, reloadsrvreply, reloadsrvpid, srvcall, srvcallreply, srvcallfailed, srvupgrade, srvupgradereply, srvsuspend, srvresume, srvboolreply, srvgetstatus, srvstatusreply, srvstop, srvstopped, reload-server-start, reload-call, reload-call-result, reload-cast, reload-upgrade, reload-downgrade, reload-suspend, reload-suspend-lease, reload-resume, reload-status, reload-server-stop, reload-fleet-start, reload-fleet-upgrade, reload-fleet-stop

import result as res

import acr_supervisor as sup

import acr_otp as otp

# Verified metadata extracted from a real XAO7 (.xao2) or XAO1 (.xao) artifact.
@dataclass(frozen=True)
class AcrReload__XaoInfo:
    format: str
    obj_id: str
    arch: str
    flags: int
    text_len: int
    gdata_len: int
    cdata_len: int
    sha256_hex: str
    byte_len: int

# Convert a 0..15 nibble integer to its lowercase ASCII hex character code.
# local
def acr_reload__hex_nibble(n: int) -> int:
    if (n < 10):
        return al_wrap((48 + n))
    else:
        return al_wrap((87 + n))

# Tail-recursively encode a binary byte string into lowercase hexadecimal.
# local
def acr_reload__bytes_to_hex_loop(raw: str, pos: int, n: int, acc: list[str]) -> str:
    if (pos >= n):
        return bytes_concat(reverse(acc))
    else:
        b = al_at(raw, pos)
        hi = bytes_byte(acr_reload__hex_nibble((b >> 4)))
        lo = bytes_byte(acr_reload__hex_nibble((b & 15)))
        return acr_reload__bytes_to_hex_loop(raw, al_wrap((pos + 1)), n, cons(lo, cons(hi, acc)))

# Compute the lowercase 64-character SHA-256 hex digest of an arbitrary byte string.
def acr_reload__reload_sha256_hex(raw: str) -> str:
    digest = sha256(raw)
    return acr_reload__bytes_to_hex_loop(digest, 0, al_len(digest), None)

# Return true when section length v is non-negative and within the 256 MiB XAO cap.
# local
def acr_reload__xao_sec_len_ok(v: int) -> bool:
    return (al_bool((v >= 0)) and al_bool((v <= 268435456)))

# Advance across one packed BTBL field in an XAO7 binary, returning -1 on bounds error.
# local
def acr_reload__xao_btbl_field_end(bin: str, pos: int, n: int, clen: int, need: int) -> int:
    p1 = al_wrap((pos + 4))
    if (p1 > n):
        return -1
    else:
        off = bytes_u32_at(bin, pos)
        if al_num_eq(off, 4294967295):
            p2 = al_wrap((p1 + 4))
            if (p2 > n):
                return -1
            else:
                end = al_wrap((p2 + bytes_u32_at(bin, p1)))
                if (end <= n):
                    return end
                else:
                    return -1
        elif (al_wrap((off + need)) <= clen):
            return p1
        else:
            return -1

# Validate packed XAO7 BTBL framing and .cdata offset bounds without raising.
# local
def acr_reload__xao_validate_btbl(bin: str, pos: int, n: int, clen: int) -> bool:
    if al_num_eq(pos, n):
        return True
    elif (al_wrap((pos + 8)) > n):
        return None
    else:
        clo = bytes_u32_at(bin, pos)
        name = bytes_u32_at(bin, al_wrap((pos + 4)))
        if ((not al_num_eq(clo, 4294967295)) and (not al_num_eq(name, 4294967295))):
            return (
                (acr_reload__xao_validate_btbl(bin, al_wrap((pos + 8)), n, clen) if (name < clen) else None)
                if (al_wrap((clo + 16)) <= clen)
                else None
            )
        else:
            p1 = acr_reload__xao_btbl_field_end(bin, pos, n, clen, 16)
            if (p1 < 0):
                return None
            else:
                p2 = acr_reload__xao_btbl_field_end(bin, p1, n, clen, 1)
                return (acr_reload__xao_validate_btbl(bin, p2, n, clen) if (p2 >= 0) else None)

# Check that a CAP_CHECKED capability bitmask uses only defined capability bits.
# local
def acr_reload__xao_cchk_mask_ok(v: int) -> bool:
    return (
        al_bool((v >= 0)) and
        (
            al_bool((v <= 131071)) and
            (
                al_bool(al_num_eq((v & 66559), v)) and
                (al_bool(al_num_eq((v & 65536), 0)) or al_bool(((v & 1023) > 0)))
            )
        )
    )

# Walk a packed XAO7 CAP_CHECKED section and reject malformed framing or forged masks.
# local
def acr_reload__xao_validate_cchk(bin: str, pos: int, end: int) -> bool:
    if (pos >= end):
        return al_bool(al_num_eq(pos, end))
    elif (al_wrap((pos + 4)) > end):
        return None
    else:
        slen = bytes_u32_at(bin, pos)
        if ((slen > 268435456) or (slen > al_wrap((end - al_wrap((pos + 4)))))):
            return None
        else:
            vpos = al_wrap((al_wrap((pos + 4)) + slen))
            npos = al_wrap((vpos + 8))
            if (npos > end):
                return None
            else:
                return (
                    (
                        acr_reload__xao_validate_cchk(bin, npos, end)
                        if al_truthy(acr_reload__xao_cchk_mask_ok(bytes_u32_at(bin, vpos)))
                        else None
                    )
                    if al_num_eq(bytes_u32_at(bin, al_wrap((vpos + 4))), 0)
                    else None
                )

# Sum the 20 XAO7 u32 section lengths at offsets [8..88), returning -1 if any exceeds cap.
# local
def acr_reload__xao7_sum_sections(raw: str, idx: int, acc: int) -> int:
    if (idx >= 20):
        return acc
    else:
        v = bytes_u32_at(raw, al_wrap((8 + al_wrap((idx * 4)))))
        if (not al_truthy(acr_reload__xao_sec_len_ok(v))):
            return -1
        else:
            return acr_reload__xao7_sum_sections(raw, al_wrap((idx + 1)), al_wrap((acc + v)))

# Walk packed [u32 off, u32 len, name] definitions exactly to end. Every offset must lie in
# [0, sec-len] below the linker's 29-bit local-reloc limit, and a data section must be non-empty.
# local
def acr_reload__xao7_defs_ok(bin: str, pos: int, end: int, sec_len: int, data: bool) -> bool:
    if al_num_eq(pos, end):
        return True
    elif (al_wrap((pos + 8)) > end):
        return None
    else:
        off = bytes_u32_at(bin, pos)
        slen = bytes_u32_at(bin, al_wrap((pos + 4)))
        return (
            (
                (
                    (
                        acr_reload__xao7_defs_ok(bin, al_wrap((al_wrap((pos + 8)) + slen)), end, sec_len, data)
                        if (slen <= al_wrap((end - al_wrap((pos + 8)))))
                        else None
                    )
                    if (not (al_truthy(data) and al_num_eq(sec_len, 0)))
                    else None
                )
                if (off < 536870912)
                else None
            )
            if (off <= sec_len)
            else None
        )

# Count the packed [u32 len, bytes] relocation symbol names that exactly fill [pos, end), or -1.
# local
def acr_reload__xao7_syms_count(bin: str, pos: int, end: int, n: int) -> int:
    if al_num_eq(pos, end):
        return n
    elif (al_wrap((pos + 4)) > end):
        return -1
    else:
        slen = bytes_u32_at(bin, pos)
        if (slen > al_wrap((end - al_wrap((pos + 4))))):
            return -1
        else:
            return acr_reload__xao7_syms_count(bin, al_wrap((al_wrap((pos + 4)) + slen)), end, al_wrap((n + 1)))

# A relocation target is a symbol-table index or a local code 0x80000000 | sec << 29 | off whose
# offset stays inside that section (lens holds the text, gdata, mdata and cdata lengths).
# local
def acr_reload__xao7_target_ok(target: int, nsyms: int, lens: list[int]) -> bool:
    if al_num_eq((target & 2147483648), 0):
        return al_bool((target < nsyms))
    else:
        return al_bool(((target & 536870911) <= al_at(lens, ((target >> 29) & 3))))

# Walk 8-byte [u32 site, u32 target] records. The patched field must fit its section: cdata (mode 0)
# 8 bytes, x86-64 text (mode 1) 4, AArch64 text (mode 2) a word-aligned 4 except kind-3 ABS64 (8).
# local
def acr_reload__xao7_rels_ok(bin: str, pos: int, end: int, sec_len: int, mode: int, nsyms: int, lens: list[int]) -> bool:
    if (pos >= end):
        return al_bool(al_num_eq(pos, end))
    else:
        site = bytes_u32_at(bin, pos)
        a64 = al_bool(al_num_eq(mode, 2))
        kind = ((site >> 29) if al_truthy(a64) else 0)
        off = ((site & 536870911) if al_truthy(a64) else site)
        need = (8 if (al_num_eq(mode, 0) or al_num_eq(kind, 3)) else 4)
        return (
            (
                (
                    (
                        acr_reload__xao7_rels_ok(bin, al_wrap((pos + 8)), end, sec_len, mode, nsyms, lens)
                        if al_truthy(acr_reload__xao7_target_ok(bytes_u32_at(bin, al_wrap((pos + 4))), nsyms, lens))
                        else None
                    )
                    if (al_wrap((off + need)) <= sec_len)
                    else None
                )
                if ((not al_truthy(a64)) or al_num_eq(kind, 3) or al_num_eq((off & 3), 0))
                else None
            )
            if (kind <= 3)
            else None
        )

# Walk packed exports: a [u32 len, name] function, a 16-byte closure and an 8-byte cstring field
# (local .cdata offset or external name, as in BTBL), then a u32 arity, exactly filling [pos, end).
# local
def acr_reload__xao7_exports_ok(bin: str, pos: int, end: int, clen: int) -> bool:
    if al_num_eq(pos, end):
        return True
    elif (al_wrap((pos + 4)) > end):
        return None
    else:
        slen = bytes_u32_at(bin, pos)
        if (slen > al_wrap((end - al_wrap((pos + 4))))):
            return None
        else:
            p1 = acr_reload__xao_btbl_field_end(bin, al_wrap((al_wrap((pos + 4)) + slen)), end, clen, 16)
            p2 = (-1 if (p1 < 0) else acr_reload__xao_btbl_field_end(bin, p1, end, clen, 8))
            return (
                (
                    acr_reload__xao7_exports_ok(bin, al_wrap((p2 + 4)), end, clen)
                    if (al_wrap((p2 + 4)) <= end)
                    else None
                )
                if (p2 >= 0)
                else None
            )

# Walk packed [u32 len, name, u64 value] uniqueness or capability entries exactly filling [pos, end).
# local
def acr_reload__xao7_u64map_ok(bin: str, pos: int, end: int) -> bool:
    if al_num_eq(pos, end):
        return True
    elif (al_wrap((pos + 12)) > end):
        return None
    else:
        slen = bytes_u32_at(bin, pos)
        return (
            acr_reload__xao7_u64map_ok(bin, al_wrap((al_wrap((pos + 12)) + slen)), end)
            if (slen <= al_wrap((end - al_wrap((pos + 12)))))
            else None
        )

# Validate the internal framing the linker parses after decoding: definition tables, relocation
# tables (sites and targets), relocation symbols, exports, and the uniqueness/capability tables.
# local
def acr_reload__xao7_tables_ok(raw: str, pos: list[int], lens: list[int], is_a64: bool) -> bool:
    nsyms = acr_reload__xao7_syms_count(raw, al_at(pos, 12), al_at(pos, 13), 0)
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
                                                acr_reload__xao7_u64map_ok(raw, al_at(pos, 17), al_at(pos, 18))
                                                if al_truthy(acr_reload__xao7_u64map_ok(raw, al_at(pos, 16), al_at(pos, 17)))
                                                else None
                                            )
                                            if al_truthy(acr_reload__xao7_u64map_ok(raw, al_at(pos, 15), al_at(pos, 16)))
                                            else None
                                        )
                                        if al_truthy(acr_reload__xao7_exports_ok(raw, al_at(pos, 13), al_at(pos, 14), al_at(lens, 3)))
                                        else None
                                    )
                                    if al_truthy(acr_reload__xao7_rels_ok(raw, al_at(pos, 11), al_at(pos, 12), al_at(lens, 3), 0, nsyms, lens))
                                    else None
                                )
                                if al_truthy(acr_reload__xao7_rels_ok(raw, al_at(pos, 10), al_at(pos, 11), al_at(lens, 0), (2 if al_truthy(is_a64) else 1), nsyms, lens))
                                else None
                            )
                            if (nsyms >= 0)
                            else None
                        )
                        if al_truthy(acr_reload__xao7_defs_ok(raw, al_at(pos, 14), al_at(pos, 15), al_at(lens, 3), True))
                        else None
                    )
                    if al_truthy(acr_reload__xao7_defs_ok(raw, al_at(pos, 9), al_at(pos, 10), al_at(lens, 3), True))
                    else None
                )
                if al_truthy(acr_reload__xao7_defs_ok(raw, al_at(pos, 8), al_at(pos, 9), al_at(lens, 2), True))
                else None
            )
            if al_truthy(acr_reload__xao7_defs_ok(raw, al_at(pos, 7), al_at(pos, 8), al_at(lens, 1), True))
            else None
        )
        if al_truthy(acr_reload__xao7_defs_ok(raw, al_at(pos, 6), al_at(pos, 7), al_at(lens, 0), None))
        else None
    )

# Start offsets of the 20 XAO7 sections (plus the payload end), accumulated from the header lengths.
# local
def acr_reload__xao7_positions(raw: str, idx: int, p: int, acc: list[int]) -> list[int]:
    if (idx > 20):
        return list(reverse(acc))
    else:
        return acr_reload__xao7_positions(raw, al_wrap((idx + 1)), (al_wrap((p + bytes_u32_at(raw, al_wrap((8 + al_wrap((idx * 4))))))) if (idx < 20) else p), cons(p, acc))

# Validate a binary XAO7 (.xao2) payload against header, alignment, framing, and arch rules.
# local
def acr_reload__validate_xao7_bytes(raw: str, actual_sha: str, expected_arch: str | None) -> res.Result[AcrReload__XaoInfo, str]:
    n = al_len(raw)
    if (n < 92):
        return res.err("xao7: truncated header (< 92 bytes)")
    else:
        flags = bytes_u32_at(raw, 4)
        is_a64 = al_bool((not al_num_eq((flags & 16), 0)))
        arch = (sym("aarch64") if al_truthy(is_a64) else sym("x86-64"))
        sec_sum = acr_reload__xao7_sum_sections(raw, 0, 0)
        if (not al_num_eq((flags & -32), 0)):
            return res.err("xao7: reserved header flag bits set")
        elif (sec_sum < 0):
            return res.err("xao7: section length exceeds 256 MiB cap")
        elif (not al_num_eq(al_wrap((92 + sec_sum)), n)):
            return res.err("xao7: payload length mismatch or truncated")
        else:
            l_id = bytes_u32_at(raw, 8)
            l_in = bytes_u32_at(raw, 12)
            l_tb = bytes_u32_at(raw, 16)
            l_gb = bytes_u32_at(raw, 20)
            l_mb = bytes_u32_at(raw, 24)
            l_cb = bytes_u32_at(raw, 28)
            l_tr = bytes_u32_at(raw, 48)
            l_cr = bytes_u32_at(raw, 52)
            ute_raw = bytes_u32_at(raw, 88)
            has_ute = al_bool((not al_num_eq(ute_raw, 4294967295)))
            pos = acr_reload__xao7_positions(raw, 0, 92, None)
            p_cc = al_at(pos, 18)
            p_bt = al_at(pos, 19)
            if al_num_eq(l_id, 0):
                return res.err("xao7: empty obj_id")
            elif (not al_eq(al_bool(al_num_eq((flags & 2), 0)), al_bool(al_num_eq(l_in, 0)))):
                return res.err("xao7: init flag does not match init_sym length")
            elif (al_truthy(is_a64) and (not al_num_eq((l_tb & 3), 0))):
                return res.err("xao7: AArch64 .text length is not 4-byte aligned")
            elif ((not al_num_eq((l_tr & 7), 0)) or (not al_num_eq((l_cr & 7), 0))):
                return res.err("xao7: relocation table length not a multiple of 8")
            elif (al_truthy(has_ute) and
                ((ute_raw < 0) or (ute_raw > l_tb) or (al_truthy(is_a64) and (not al_num_eq((ute_raw & 3), 0))))):
                return res.err("xao7: invalid user_text_end")
            elif (not al_truthy(acr_reload__xao_validate_cchk(raw, p_cc, p_bt))):
                return res.err("xao7: malformed cchk capability section")
            elif (not al_truthy(acr_reload__xao_validate_btbl(raw, p_bt, n, l_cb))):
                return res.err("xao7: malformed btbl section")
            elif (not al_truthy(acr_reload__xao7_tables_ok(raw, pos, list([l_tb, l_gb, l_mb, l_cb]), is_a64))):
                return res.err("xao7: malformed definition, relocation, symbol, export or table section")
            elif ((not (expected_arch is None)) and (not al_eq(arch, expected_arch))):
                return res.err(("xao7: arch mismatch (got " + str(arch) + ", expected " + str(expected_arch) + ")"))
            else:
                return res.ok(
                    acr_reload__make_xaoinfo(
                        sym("xao7"),
                        al_sub(raw, 92, al_wrap((92 + l_id))),
                        arch,
                        flags,
                        l_tb,
                        l_gb,
                        l_cb,
                        actual_sha,
                        n
                    )
                )

# Return true when every character in s[pos..end) is an ASCII hexadecimal digit.
# local
def acr_reload__hex_chars_ok(s: str, pos: int, end: int) -> bool:
    if (pos >= end):
        return True
    else:
        c = al_at(s, pos)
        if (((c >= 48) and (c <= 57)) or ((c >= 97) and (c <= 102)) or ((c >= 65) and (c <= 70))):
            return acr_reload__hex_chars_ok(s, al_wrap((pos + 1)), end)
        else:
            return None

# Parse a decimal bounded by cap, checking each digit before multiplying.
# local
def acr_reload__parse_nonneg_dec(s: str, pos: int, acc: int, cap: int) -> int:
    if al_num_eq(pos, al_len(s)):
        return acc
    else:
        d = al_wrap((al_at(s, pos) - 48))
        if ((d < 0) or (d > 9) or (d > cap) or (acc > al_div(al_wrap((cap - d)), 10))):
            return -1
        else:
            return acr_reload__parse_nonneg_dec(s, al_wrap((pos + 1)), al_wrap((al_wrap((acc * 10)) + d)), cap)

# Match the linker's horizontal whitespace when tokenizing directives.
# local
def acr_reload__xao_space(c: int) -> bool:
    return (al_bool(al_num_eq(c, 32)) or (al_bool(al_num_eq(c, 9)) or al_bool(al_num_eq(c, 13))))

# Walk to the next whitespace/non-whitespace transition within a line.
# local
def acr_reload__xao_token_end(s: str, i: int, end: int, space: bool) -> int:
    if ((i >= end) or (not al_eq(acr_reload__xao_space(al_at(s, i)), space))):
        return i
    else:
        return acr_reload__xao_token_end(s, al_wrap((i + 1)), end, space)

# Read up to the largest legal directive arity, using an extra token to detect overflow.
# local
def acr_reload__xao_tokens(s: str, i: int, end: int, left: int, rev: list[str]) -> list[str]:
    start = acr_reload__xao_token_end(s, i, end, True)
    if (al_num_eq(start, end) or al_num_eq(left, 0)):
        return reverse(rev)
    else:
        stop = acr_reload__xao_token_end(s, start, end, None)
        return acr_reload__xao_tokens(s, stop, end, al_wrap((left - 1)), cons(al_sub(s, start, stop), rev))

# Keep section lengths and definition/relocation bounds for final cross-checks.
@dataclass(frozen=True)
class AcrReload__Xao1Bound:
    section: str
    offset: int
    width: int
    arch: str | None
    reference: str | None

# Accept the same name escapes as the linker without allocating a decoded name.
# local
def acr_reload__xao1_name_ok(s: str, pos: int) -> bool:
    if al_num_eq(pos, al_len(s)):
        return True
    elif (not al_num_eq(al_at(s, pos), 92)):
        return acr_reload__xao1_name_ok(s, al_wrap((pos + 1)))
    elif al_equal(s, "\\e"):
        return True
    elif (al_wrap((pos + 1)) >= al_len(s)):
        return None
    else:
        c = al_at(s, al_wrap((pos + 1)))
        return (
            acr_reload__xao1_name_ok(s, al_wrap((pos + 2)))
            if (al_num_eq(c, 92) or
                al_num_eq(c, 115) or
                al_num_eq(c, 116) or
                al_num_eq(c, 110) or
                al_num_eq(c, 114))
            else None
        )

# Classify section offsets so definitions and relocations are checked after scanning.
# local
def acr_reload__xao1_bound(tag: str, a: str, b: str) -> AcrReload__Xao1Bound | None:
    if (al_equal(tag, "TEXT_DEF") or
        al_equal(tag, "GDATA_DEF") or
        al_equal(tag, "CDATA_DEF") or
        al_equal(tag, "MDATA_DEF")):
        if al_truthy(acr_reload__xao1_name_ok(a, 0)):
            return acr_reload__make_xao1bound(
                (al_sub(tag, 0, al_wrap((al_len(tag) - 3))) + "HEX"),
                acr_reload__parse_nonneg_dec(b, 0, 0, 268435456),
                0,
                None,
                None
            )
        else:
            return None
    elif al_equal(tag, "CDATA_REL64"):
        if al_truthy(acr_reload__xao1_name_ok(b, 0)):
            return acr_reload__make_xao1bound(
                "CDATA_HEX",
                acr_reload__parse_nonneg_dec(a, 0, 0, 268435456),
                8,
                None,
                None
            )
        else:
            return None
    elif al_equal(tag, "TEXT_REL32"):
        if al_truthy(acr_reload__xao1_name_ok(b, 0)):
            return acr_reload__make_xao1bound(
                "TEXT_HEX",
                acr_reload__parse_nonneg_dec(a, 0, 0, 268435456),
                4,
                sym("x86-64"),
                None
            )
        else:
            return None
    elif (al_equal(tag, "TEXT_REL_A64_CALL26") or
        al_equal(tag, "TEXT_REL_A64_JUMP26") or
        al_equal(tag, "TEXT_REL_A64_ADR21") or
        al_equal(tag, "TEXT_REL_A64_ABS64")):
        off = acr_reload__parse_nonneg_dec(a, 0, 0, 268435456)
        abs64 = al_equal(tag, "TEXT_REL_A64_ABS64")
        if (al_truthy(acr_reload__xao1_name_ok(b, 0)) and (al_truthy(abs64) or al_num_eq((off & 3), 0))):
            return acr_reload__make_xao1bound("TEXT_HEX", off, (8 if al_truthy(abs64) else 4), sym("aarch64"), None)
        else:
            return None
    else:
        return None

# Reject unknown directives, bad arities, and invalid numeric metadata arguments.
# local
def acr_reload__xao1_metadata_ok(tag: str, n: int, a: str, b: str, args: list[str]) -> bool:
    if al_equal(tag, "INIT"):
        return al_bool((n <= 1))
    elif al_equal(tag, "BTBL"):
        return (
            (acr_reload__xao1_name_ok(b, 0) if al_truthy(acr_reload__xao1_name_ok(a, 0)) else None)
            if al_num_eq(n, 2)
            else None
        )
    elif al_equal(tag, "EXPORT"):
        return (
            (
                (
                    (
                        al_bool((acr_reload__parse_nonneg_dec(nth(3, args), 0, 0, 1000000000000000) >= 0))
                        if al_truthy(acr_reload__xao1_name_ok(nth(2, args), 0))
                        else None
                    )
                    if al_truthy(acr_reload__xao1_name_ok(b, 0))
                    else None
                )
                if al_truthy(acr_reload__xao1_name_ok(a, 0))
                else None
            )
            if al_num_eq(n, 4)
            else None
        )
    elif (al_equal(tag, "EFF_ESCAPE") or al_equal(tag, "PURE_IND_CALL")):
        return (al_bool(al_num_eq(n, 1)) and (al_equal(a, "0") or al_equal(a, "1")))
    elif (al_equal(tag, "UNIQ_EXPORT") or
        al_equal(tag, "UNIQ_CHECKED") or
        al_equal(tag, "CAP_EXPORT") or
        al_equal(tag, "CAP_CHECKED")):
        return (
            (
                (
                    lambda v:
                        (
                            (True if (not al_equal(tag, "CAP_CHECKED")) else acr_reload__xao_cchk_mask_ok(v))
                            if (v >= 0)
                            else None
                        )
                )(acr_reload__parse_nonneg_dec(b, 0, 0, 1152921504606846975))
                if al_truthy(acr_reload__xao1_name_ok(a, 0))
                else None
            )
            if al_num_eq(n, 2)
            else None
        )
    else:
        return None

# Resolve BTBL/EXPORT cdata fields, using -2 for symbols that will be linked externally.
# local
def acr_reload__xao1_ref_offset(name: str, sizes: dict[str, int]) -> int:
    if al_truthy(string_eq_at(name, 0, "@cdata+")):
        if al_num_eq(al_len(name), 7):
            return -1
        else:
            return acr_reload__parse_nonneg_dec(name, 7, 0, 268435456)
    else:
        return al_map_get_or(sizes, ("CDATA_DEF:" + name), -2)

# Key of a directive or definition name that may appear only once, since the linker silently keeps
# the last copy (INIT, flags, any *_DEF symbol, case-folded UNIQ/CAP names); nil when it may repeat.
# local
def acr_reload__xao1_once_key(tag: str, a: str) -> str | None:
    if (al_equal(tag, "INIT") or al_equal(tag, "EFF_ESCAPE") or al_equal(tag, "PURE_IND_CALL")):
        return tag
    elif (al_equal(tag, "TEXT_DEF") or
        al_equal(tag, "GDATA_DEF") or
        al_equal(tag, "CDATA_DEF") or
        al_equal(tag, "MDATA_DEF")):
        return ("DEF:" + a)
    elif (al_equal(tag, "UNIQ_EXPORT") or
        al_equal(tag, "UNIQ_CHECKED") or
        al_equal(tag, "CAP_EXPORT") or
        al_equal(tag, "CAP_CHECKED")):
        return (tag + ":" + string_downcase(a))
    else:
        return None

# Record a once-only key in the scan table.
# local
def acr_reload__xao1_mark(sizes: dict[str, int], key: str | None) -> dict[str, int]:
    if (key is None):
        return sizes
    else:
        return map_put(sizes, key, 1)

# Check deferred section offset bounds and relocation/architecture consistency.
# local
def acr_reload__xao1_bounds_ok(bounds: list[AcrReload__Xao1Bound], sizes: dict[str, int], arch: str) -> bool:
    if (bounds is None):
        return True
    else:
        b = head(bounds)
        sec = acr_reload__xao1bound_section(b)
        size = al_map_get_or(sizes, sec, 0)
        ref = acr_reload__xao1bound_reference(b)
        off = (acr_reload__xao1bound_offset(b) if (ref is None) else acr_reload__xao1_ref_offset(ref, sizes))
        kind = acr_reload__xao1bound_arch(b)
        return (
            (
                acr_reload__xao1_bounds_ok(tail(bounds), sizes, arch)
                if ((kind is None) or al_eq(kind, arch))
                else None
            )
            if (al_num_eq(off, -2) or
                ((off >= 0) and
                    (al_wrap((off + acr_reload__xao1bound_width(b))) <= size) and
                    ((size > 0) or al_equal(sec, "TEXT_HEX"))))
            else None
        )

# Compare decoded byte counts to declarations, allowing omitted empty data sections.
# local
def acr_reload__xao1_section_ok(sizes: dict[str, int], decl: str, hex: str) -> bool:
    return al_bool(al_num_eq(al_map_get_or(sizes, decl, al_map_get_or(sizes, hex, 0)), al_map_get_or(sizes, hex, 0)))

# Scan XAO1 directives through EOF, rejecting any non-whitespace after END.
# local
def acr_reload__scan_xao1_lines(raw: str, pos: int, id: str, arch: str | None, sizes: dict[str, int], bounds: list[AcrReload__Xao1Bound], done: bool, sha: str, expected: str | None) -> res.Result[AcrReload__XaoInfo, str]:
    n = al_len(raw)
    if (pos >= n):
        target = (sym("x86-64") if (arch is None) else arch)
        text = al_map_get_or(sizes, "TEXT_HEX", -1)
        ute = al_map_get_or(sizes, "USER_TEXT_END", 0)
        if (not al_truthy(done)):
            return res.err("xao1: missing END terminator")
        elif ((text < 0) or
            (not ("TEXT_LEN" in sizes)) or
            (not al_truthy(acr_reload__xao1_section_ok(sizes, "TEXT_LEN", "TEXT_HEX"))) or
            (not al_truthy(acr_reload__xao1_section_ok(sizes, "GDATA_LEN", "GDATA_HEX"))) or
            (not al_truthy(acr_reload__xao1_section_ok(sizes, "MDATA_LEN", "MDATA_HEX"))) or
            (not al_truthy(acr_reload__xao1_section_ok(sizes, "CDATA_LEN", "CDATA_HEX")))):
            return res.err("xao1: section length mismatch")
        elif ((ute > text) or
            (al_eq(target, sym("aarch64")) and
                ((not al_num_eq((text & 3), 0)) or (not al_num_eq((ute & 3), 0))))):
            return res.err("xao1: invalid text alignment or USER_TEXT_END")
        elif (not al_truthy(acr_reload__xao1_bounds_ok(bounds, sizes, target))):
            return res.err("xao1: invalid section offset")
        elif ((not (expected is None)) and (not al_eq(target, expected))):
            return res.err("xao1: arch mismatch")
        else:
            return res.ok(
                acr_reload__make_xaoinfo(
                    sym("xao1"),
                    id,
                    target,
                    0,
                    text,
                    al_map_get_or(sizes, "GDATA_HEX", 0),
                    al_map_get_or(sizes, "CDATA_HEX", 0),
                    sha,
                    n
                )
            )
    else:
        nl = string_find(raw, "\n", pos)
        end = (n if (nl < 0) else nl)
        next = (n if (nl < 0) else al_wrap((nl + 1)))
        tokens = acr_reload__xao_tokens(raw, pos, end, 6, None)
        if (tokens is None):
            return acr_reload__scan_xao1_lines(raw, next, id, arch, sizes, bounds, done, sha, expected)
        else:
            tag = head(tokens)
            args = tail(tokens)
            argc = al_len(args)
            a = ("" if (args is None) else head(args))
            b = ("" if (argc < 2) else nth(1, args))
            if al_truthy(done):
                return res.err("xao1: trailing tokens after END")
            elif (al_equal(tag, "END") and al_num_eq(argc, 0)):
                return acr_reload__scan_xao1_lines(raw, next, id, arch, sizes, bounds, True, sha, expected)
            elif al_equal(tag, "ARCH"):
                if (al_truthy(arch) or (not al_num_eq(argc, 1))):
                    return res.err("xao1: duplicate or malformed ARCH")
                elif al_equal(a, "aarch64"):
                    return acr_reload__scan_xao1_lines(raw, next, id, sym("aarch64"), sizes, bounds, None, sha, expected)
                elif al_equal(a, "x86_64"):
                    return acr_reload__scan_xao1_lines(raw, next, id, sym("x86-64"), sizes, bounds, None, sha, expected)
                else:
                    return res.err("xao1: unknown ARCH (the linker accepts aarch64 or x86_64)")
            elif (al_equal(tag, "TEXT_LEN") or
                al_equal(tag, "GDATA_LEN") or
                al_equal(tag, "CDATA_LEN") or
                al_equal(tag, "MDATA_LEN") or
                al_equal(tag, "USER_TEXT_END")):
                v = acr_reload__parse_nonneg_dec(a, 0, 0, 268435456)
                if ((tag in sizes) or (not al_num_eq(argc, 1)) or (v < 0)):
                    return res.err(("xao1: duplicate or invalid " + tag))
                else:
                    return acr_reload__scan_xao1_lines(raw, next, id, arch, map_put(sizes, tag, v), bounds, None, sha, expected)
            elif (al_equal(tag, "TEXT_HEX") or
                al_equal(tag, "GDATA_HEX") or
                al_equal(tag, "CDATA_HEX") or
                al_equal(tag, "MDATA_HEX")):
                h = al_len(a)
                if ((tag in sizes) or
                    (argc > 1) or
                    (h > 536870912) or
                    (not al_num_eq((h & 1), 0)) or
                    (not al_truthy(acr_reload__hex_chars_ok(a, 0, h)))):
                    return res.err(("xao1: duplicate or invalid " + tag))
                else:
                    return acr_reload__scan_xao1_lines(raw, next, id, arch, map_put(sizes, tag, (h >> 1)), bounds, None, sha, expected)
            else:
                bound = (acr_reload__xao1_bound(tag, a, b) if al_num_eq(argc, 2) else None)
                once = acr_reload__xao1_once_key(tag, a)
                if ((not (once is None)) and (once in sizes)):
                    return res.err(("xao1: duplicate " + tag + " " + a))
                elif al_truthy(bound):
                    table = (
                        map_put(sizes, ("CDATA_DEF:" + a), acr_reload__xao1bound_offset(bound))
                        if al_equal(tag, "CDATA_DEF")
                        else sizes
                    )
                    return acr_reload__scan_xao1_lines(raw, next, id, arch, acr_reload__xao1_mark(table, once), cons(bound, bounds), None, sha, expected)
                elif al_truthy(acr_reload__xao1_metadata_ok(tag, argc, a, b, args)):
                    export = al_equal(tag, "EXPORT")
                    checked = (
                        cons(
                            acr_reload__make_xao1bound("CDATA_HEX", 0, 16, None, (b if al_truthy(export) else a)),
                            cons(
                                acr_reload__make_xao1bound(
                                    "CDATA_HEX",
                                    0,
                                    (8 if al_truthy(export) else 1),
                                    None,
                                    (nth(2, args) if al_truthy(export) else b)
                                ),
                                bounds
                            )
                        )
                        if (al_truthy(export) or al_equal(tag, "BTBL"))
                        else bounds
                    )
                    return acr_reload__scan_xao1_lines(raw, next, id, arch, acr_reload__xao1_mark(sizes, once), checked, None, sha, expected)
                else:
                    return res.err(("xao1: unknown or malformed directive " + tag))

# Validate an XAO1 manifest without decoding or loading executable sections.
# local
def acr_reload__validate_xao1_bytes(raw: str, sha: str, expected_arch: str | None) -> res.Result[AcrReload__XaoInfo, str]:
    nl = string_find(raw, "\n", 0)
    header = (None if (nl < 0) else acr_reload__xao_tokens(raw, 0, nl, 3, None))
    sizes: dict[str, int] = {}
    if (al_num_eq(al_len(header), 2) and al_equal(head(header), "XAO1")):
        return acr_reload__scan_xao1_lines(raw, al_wrap((nl + 1)), nth(1, header), None, sizes, None, None, sha, expected_arch)
    else:
        return res.err("xao1: malformed header")

# Verify an XAO manifest against a required SHA-256 digest and optional target architecture.
def acr_reload__reload_validate_xao_bytes(raw: str, expected_sha256: str | None, expected_arch: str | None) -> res.Result[AcrReload__XaoInfo, str]:
    if ((expected_sha256 is None) or al_num_eq(al_len(expected_sha256), 0)):
        return res.err("xao: expected sha256 is required")
    else:
        actual_sha = acr_reload__reload_sha256_hex(raw)
        if (not al_equal(actual_sha, expected_sha256)):
            return res.err("xao: sha256 mismatch")
        elif al_truthy(string_eq_at(raw, 0, "XAO7")):
            return acr_reload__validate_xao7_bytes(raw, actual_sha, expected_arch)
        elif al_truthy(string_eq_at(raw, 0, "XAO1")):
            return acr_reload__validate_xao1_bytes(raw, actual_sha, expected_arch)
        else:
            return res.err("xao: unrecognized magic (expected XAO7 or XAO1)")

# Verify a regular file below the 64 MiB cap. Use a stable path in a trusted directory:
# the ACR filesystem API cannot atomically open, stat and bound a read on one descriptor.
# !caps: (!fs-ro !try)
def acr_reload__reload_validate_xao_file(path: str, expected_sha256: str | None, expected_arch: str | None) -> res.Result[AcrReload__XaoInfo, str]:
    if ((expected_sha256 is None) or al_num_eq(al_len(expected_sha256), 0)):
        return res.err("xao: expected sha256 is required")
    else:
        r = xa_try(
            (lambda : (
                lambda st:
                    (
                        read_file(path)
                        if ((not (st is None)) and
                            al_num_eq((nth(2, st) & 61440), 32768) and
                            (head(st) > 0) and
                            (head(st) <= 67108864))
                        else None
                    )
            )(sys_stat(path)))
        )
        if (vecp(r) and
            al_eq(al_at(r, 0), sym("ok")) and
            stringp(al_at(r, 1)) and
            (al_len(al_at(r, 1)) <= 67108864)):
            return acr_reload__reload_validate_xao_bytes(al_at(r, 1), expected_sha256, expected_arch)
        else:
            return res.err(("xao: expected a readable regular file of 1 to 67108864 bytes: " + path))

# Build a minimal valid XAO7 binary object with the given obj-id, arch, and section bytes.
def acr_reload__reload_build_xao7_bytes(obj_id: str, arch: str, text_bytes: str, gdata_bytes: str, cdata_bytes: str) -> str:
    flags = (16 if al_eq(arch, sym("aarch64")) else 0)
    return bytes_concat(
        [
            "XAO7",
            bytes_u32(flags),
            bytes_u32(al_len(obj_id)),
            bytes_u32(0),
            bytes_u32(al_len(text_bytes)),
            bytes_u32(al_len(gdata_bytes)),
            bytes_u32(0),
            bytes_u32(al_len(cdata_bytes)),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(0),
            bytes_u32(4294967295),
            obj_id,
            text_bytes,
            gdata_bytes,
            cdata_bytes
        ]
    )

# Descriptor for one versioned actor behavior module supporting hot upgrade and rollback.
# The !e parameter publishes the behavior callbacks' capabilities, so the whole reload path
# invokes them through statically checked calls instead of dynamic dispatch.
@dataclass(frozen=True)
class AcrReload__VersionSpecE(Generic[S, Q, R, K, X]):
    version: str
    handle_call: Callable[[S, Q], tuple[S, R]]
    handle_cast: Callable[[S, K], S]
    code_change: Callable[[str, S, X], res.Result[S, str]]
    rollback_fn: Callable[[str, str, S], S] | None
    health_check: Callable[[S], res.Result[bool, str]] | None
    metadata: dict[str, str]
    xao_info: AcrReload__XaoInfo | None

# Backwards-compatible 5-parameter spelling of a spec whose callbacks publish no effects:
# only this instantiation pays for dynamic invocation.
type AcrReload__VersionSpec[S, Q, R, K, X] = AcrReload__VersionSpecE[S, Q, R, K, X]

# Stable accessor name for the version symbol at any effect instantiation.
# !caps: !e
def acr_reload__versionspec_version[S, Q, R, K, X](spec: AcrReload__VersionSpecE[S, Q, R, K, X]) -> str:
    return acr_reload__versionspece_version(spec)

# Stable accessor name for the release metadata at any effect instantiation.
# !caps: !e
def acr_reload__versionspec_metadata[S, Q, R, K, X](spec: AcrReload__VersionSpecE[S, Q, R, K, X]) -> dict[str, str]:
    return acr_reload__versionspece_metadata(spec)

# Stable accessor name for the attached artifact record at any effect instantiation.
# !caps: !e
def acr_reload__versionspec_xao_info[S, Q, R, K, X](spec: AcrReload__VersionSpecE[S, Q, R, K, X]) -> AcrReload__XaoInfo | None:
    return acr_reload__versionspece_xao_info(spec)

# Convenience constructor for a VersionSpecE without an attached XAO artifact.
# !caps: !e
def acr_reload__make_version_spec[S, Q, R, K, X](version: str, handle_call: Callable[[S, Q], tuple[S, R]], handle_cast: Callable[[S, K], S], code_change: Callable[[str, S, X], res.Result[S, str]], rollback_fn: Callable[[str, str, S], S] | None, health_check: Callable[[S], res.Result[bool, str]] | None, metadata: dict[str, str]) -> AcrReload__VersionSpecE[S, Q, R, K, X]:
    return acr_reload__make_versionspece(
        version,
        handle_call,
        handle_cast,
        code_change,
        rollback_fn,
        health_check,
        metadata,
        None
    )

# Structured audit record capturing every registry and lifecycle reload transition.
@dataclass(frozen=True)
class AcrReload__ReloadAuditEntry:
    seq: int
    timestamp_ns: int
    action: str
    from_vsn: str | None
    to_vsn: str
    outcome: str
    detail: str

# Point-in-time status snapshot returned by reload-status.
@dataclass(frozen=True)
class AcrReload__ReloadStatus:
    version: str
    suspended: bool
    queued_count: int
    upgrade_count: int
    downgrade_count: int
    rollback_count: int
    canary_active: bool
    last_error: str
    shadow_divergences: int

# Per-worker result in input order, including unconfirmed status/restore/resume.
@dataclass(frozen=True)
class AcrReload__FleetWorkerOutcome:
    version: str | None
    upgrade: str
    rollback: str
    resume: str
    error: str

# Summary returned by reload-fleet-upgrade after a canary or atomic fleet rollout.
@dataclass(frozen=True)
class AcrReload__FleetUpgradeReport:
    strategy: str
    target_vsn: str
    upgraded_count: int
    rolled_back_count: int
    committed: bool
    completed: bool
    error: str
    workers: list[AcrReload__FleetWorkerOutcome]

# Format a caught xa-try error vector into a human-readable error string.
# local
def acr_reload__try_err_str[A](r: A) -> str:
    if (vecp(r) and (al_len(r) >= 2)):
        payload = r[1]
        if stringp(payload):
            return payload
        else:
            return format_sexp(payload)
    else:
        return "unknown exception"

# Correlated replies use a one-shot inbox for each public operation.
@dataclass(frozen=True)
class AcrReload__SrvCallReply(Generic[R]):
    ref: int
    val: R

@dataclass(frozen=True)
class AcrReload__SrvCallFailed(Generic[R]):
    ref: int
    reason: str

@dataclass(frozen=True)
class AcrReload__SrvUpgradeReply(Generic[R]):
    ref: int
    res: res.Result[str, str]

@dataclass(frozen=True)
class AcrReload__SrvBoolReply(Generic[R]):
    ref: int
    ok: bool

@dataclass(frozen=True)
class AcrReload__SrvStatusReply(Generic[R]):
    ref: int
    status: AcrReload__ReloadStatus

@dataclass(frozen=True)
class AcrReload__SrvRestored(Generic[R]):
    ref: int
    outcome: str

@dataclass(frozen=True)
class AcrReload__SrvStopped(Generic[R]):
    ref: int

@dataclass(frozen=True)
class AcrReload__SrvRpcDone(Generic[R]):
    proxy: Pid[str]
    reply: AcrReload__ReloadSrvReply[R] | None

AcrReload__ReloadSrvReply = AcrReload__SrvCallReply[R] | AcrReload__SrvCallFailed[R] | AcrReload__SrvUpgradeReply[R] | AcrReload__SrvBoolReply[R] | AcrReload__SrvStatusReply[R] | AcrReload__SrvRestored[R] | AcrReload__SrvStopped[R] | AcrReload__SrvRpcDone[R]

# A worker returns exactly one typed value or a failure before exiting. WorkRefused is produced
# only by the server itself, when an operation could not be forwarded and no user code ran.
@dataclass(frozen=True)
class AcrReload__WorkCall(Generic[S, R]):
    state: S
    reply: R

@dataclass(frozen=True)
class AcrReload__WorkState(Generic[S, R]):
    state: S

@dataclass(frozen=True)
class AcrReload__WorkHealth(Generic[S, R]):
    pass

@dataclass(frozen=True)
class AcrReload__WorkRefused(Generic[S, R]):
    reason: str

AcrReload__WorkValue = AcrReload__WorkCall[S, R] | AcrReload__WorkState[S, R] | AcrReload__WorkHealth[S, R] | AcrReload__WorkRefused[S, R]

# Mailbox commands carry absolute monotonic deadlines on mutations that can arrive late.
@dataclass(frozen=True)
class AcrReload__SrvCall(Generic[S, Q, R, K, X]):
    ref: int
    from_: Pid[AcrReload__ReloadSrvReply[R]]
    req: Q

@dataclass(frozen=True)
class AcrReload__SrvCast(Generic[S, Q, R, K, X]):
    msg: K

@dataclass(frozen=True)
class AcrReload__SrvUpgrade(Generic[S, Q, R, K, X]):
    ref: int
    from_: Pid[AcrReload__ReloadSrvReply[R]]
    target_vsn: str
    extra: X
    deadline: int
    canary_ms: int
    owner: Pid[str] | None
    downgrade: bool

@dataclass(frozen=True)
class AcrReload__SrvSuspend(Generic[S, Q, R, K, X]):
    ref: int
    from_: Pid[AcrReload__ReloadSrvReply[R]]
    deadline: int
    lease: int
    owner: Pid[str] | None
    hold: bool

@dataclass(frozen=True)
class AcrReload__SrvResume(Generic[S, Q, R, K, X]):
    ref: int
    from_: Pid[AcrReload__ReloadSrvReply[R]]
    owner: Pid[str] | None
    commit: bool

@dataclass(frozen=True)
class AcrReload__SrvRestoreSnapshot(Generic[S, Q, R, K, X]):
    ref: int
    from_: Pid[AcrReload__ReloadSrvReply[R]]
    owner: Pid[str]

@dataclass(frozen=True)
class AcrReload__SrvGetStatus(Generic[S, Q, R, K, X]):
    ref: int
    from_: Pid[AcrReload__ReloadSrvReply[R]]

@dataclass(frozen=True)
class AcrReload__SrvGetFleetStatus(Generic[S, Q, R, K, X]):
    ref: int
    from_: Pid[AcrReload__ReloadSrvReply[R]]
    owner: Pid[str]

@dataclass(frozen=True)
class AcrReload__SrvStop(Generic[S, Q, R, K, X]):
    ref: int
    from_: Pid[AcrReload__ReloadSrvReply[R]]

@dataclass(frozen=True)
class AcrReload__SrvDrain(Generic[S, Q, R, K, X]):
    pass

@dataclass(frozen=True)
class AcrReload__SrvWorkStarted(Generic[S, Q, R, K, X]):
    ref: int
    worker: Pid[str]

@dataclass(frozen=True)
class AcrReload__SrvWorkDone(Generic[S, Q, R, K, X]):
    ref: int
    outcome: res.Result[AcrReload__WorkValue[S, R], str]

AcrReload__ReloadSrvMsg = AcrReload__SrvCall[S, Q, R, K, X] | AcrReload__SrvCast[S, Q, R, K, X] | AcrReload__SrvUpgrade[S, Q, R, K, X] | AcrReload__SrvSuspend[S, Q, R, K, X] | AcrReload__SrvResume[S, Q, R, K, X] | AcrReload__SrvRestoreSnapshot[S, Q, R, K, X] | AcrReload__SrvGetStatus[S, Q, R, K, X] | AcrReload__SrvGetFleetStatus[S, Q, R, K, X] | AcrReload__SrvStop[S, Q, R, K, X] | AcrReload__SrvDrain[S, Q, R, K, X] | AcrReload__SrvWorkStarted[S, Q, R, K, X] | AcrReload__SrvWorkDone[S, Q, R, K, X]

# Typed address for servers carrying the same behavior schema.
type AcrReload__ReloadSrvPid[S, Q, R, K, X] = Pid[AcrReload__ReloadSrvMsg[S, Q, R, K, X]]

# Serializable behavior invocation, executed only inside an isolated worker.
@dataclass(frozen=True)
class AcrReload__DoCall(Generic[S, Q, K, X]):
    state: S
    req: Q

@dataclass(frozen=True)
class AcrReload__DoCast(Generic[S, Q, K, X]):
    state: S
    msg: K

@dataclass(frozen=True)
class AcrReload__DoChange(Generic[S, Q, K, X]):
    old_vsn: str
    state: S
    extra: X

@dataclass(frozen=True)
class AcrReload__DoHealth(Generic[S, Q, K, X]):
    state: S

@dataclass(frozen=True)
class AcrReload__DoRollback(Generic[S, Q, K, X]):
    failed_vsn: str
    old_vsn: str
    live_state: S

AcrReload__WorkOp = AcrReload__DoCall[S, Q, K, X] | AcrReload__DoCast[S, Q, K, X] | AcrReload__DoChange[S, Q, K, X] | AcrReload__DoHealth[S, Q, K, X] | AcrReload__DoRollback[S, Q, K, X]

# A module actor owns the closures but never executes application code itself.
@dataclass(frozen=True)
class AcrReload__ModWork(Generic[S, Q, R, K, X]):
    ref: int
    reply_to: AcrReload__ReloadSrvPid[S, Q, R, K, X]
    deadline: int
    op: AcrReload__WorkOp[S, Q, K, X]

@dataclass(frozen=True)
class AcrReload__ModStop(Generic[S, Q, R, K, X]):
    pass

AcrReload__ModActorMsg = AcrReload__ModWork[S, Q, R, K, X] | AcrReload__ModStop[S, Q, R, K, X]

# Typed address for the dispatch-only module actor.
type AcrReload__ModActorPid[S, Q, R, K, X] = Pid[AcrReload__ModActorMsg[S, Q, R, K, X]]

# Serializable registry entry referencing a stable behavior module actor.
@dataclass(frozen=True)
class AcrReload__RegModEntry(Generic[S, Q, R, K, X]):
    version: str
    mod_pid: AcrReload__ModActorPid[S, Q, R, K, X]
    metadata: dict[str, str]
    xao_info: AcrReload__XaoInfo | None

# Round up the remaining budget so a positive sub-millisecond budget is not lost.
# local
# !caps: !io
def acr_reload__remaining_ms(deadline: int) -> int:
    left = al_wrap((deadline - acr_reload__acr_monotonic_ns()))
    if (left <= 0):
        return 0
    else:
        return al_wrap((1 + al_div(al_wrap((left - 1)), 1000000)))

# Clamp public budgets before converting to nanoseconds to avoid integer wraparound.
# local
def acr_reload__bounded_ms(ms: int, fallback: int) -> int:
    if (ms < 0):
        return fallback
    elif (ms > 86400000):
        return 86400000
    else:
        return ms

# Convert a bounded millisecond budget into an absolute monotonic deadline.
# local
# !caps: !io
def acr_reload__deadline_in(ms: int) -> int:
    return al_wrap((acr_reload__acr_monotonic_ns() + al_wrap((ms * 1000000))))

# Runtime hook for CLOCK_MONOTONIC; the ACR pass replaces this non-inlined stub.
# local
# !caps: !io
def acr_reload____acr_rt_monotonic_ns(unused: int) -> int:
    return al_wrap((sys_time_ns() + unused))

# Use the same monotonic clock as ACR timers, not the audit timestamp clock.
# local
# !caps: !io
def acr_reload__acr_monotonic_ns() -> int:
    return acr_reload____acr_rt_monotonic_ns(0)

# Interpret an invocation inside the worker's exception boundary. The spec's !e instantiation
# publishes exactly what the behavior callbacks may do, so every call here is statically checked
# and the module composes with programs holding escaping effectful closures.
# local
# !caps: !e
def acr_reload__run_work[S, Q, R, K, X](spec: AcrReload__VersionSpecE[S, Q, R, K, X], op: AcrReload__WorkOp[S, Q, K, X]) -> res.Result[AcrReload__WorkValue[S, R], str]:
    match op:
        case AcrReload__DoCall(st, req):
            p = acr_reload__versionspece_handle_call(spec)(st, req)
            return res.ok(AcrReload__WorkCall(head(p), tail(p)))
        case AcrReload__DoCast(st, msg):
            return res.ok(AcrReload__WorkState(acr_reload__versionspece_handle_cast(spec)(st, msg)))
        case AcrReload__DoChange(vsn, st, extra):
            __xar_m = acr_reload__versionspece_code_change(spec)(vsn, st, extra)
            if False:
                return res.ok(AcrReload__WorkState(migrated))
            elif False:
                return res.err(e)
            else:
                return None
        case AcrReload__DoHealth(st):
            check = acr_reload__versionspece_health_check(spec)
            if (check is None):
                return res.ok(AcrReload__WorkHealth())
            else:
                __xar_m = check(st)
                if False:
                    if al_truthy(ok):
                        return res.ok(AcrReload__WorkHealth())
                    else:
                        return res.err("health-check returned false")
                elif False:
                    return res.err(e)
                else:
                    return None
        case AcrReload__DoRollback(failed, old, live):
            hook = acr_reload__versionspece_rollback_fn(spec)
            if (hook is None):
                return res.err("no rollback hook")
            else:
                return res.ok(AcrReload__WorkState(hook(failed, old, live)))

# Run the operation once the server sent 'run, unless its exit was already queued, and report back.
# local
# !caps: (!io !actors !try !e)
def acr_reload__work_run[S, Q, R, K, X](spec: AcrReload__VersionSpecE[S, Q, R, K, X], op: AcrReload__WorkOp[S, Q, K, X], to: AcrReload__ReloadSrvPid[S, Q, R, K, X], ref: int, deadline: int) -> str:
    __xar_msg = recv_timeout(0)  # recv-match
    if __xar_msg is None:
        if (acr_reload__remaining_ms(deadline) > 0):
            tr = xa_try((lambda : acr_reload__run_work(spec, op)))
            send(
                to,
                AcrReload__SrvWorkDone(
                    ref,
                    (al_at(tr, 1) if al_eq(al_at(tr, 0), sym("ok")) else res.err(acr_reload__try_err_str(tr)))
                )
            )
        return sym("done")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case [_xa_m0, p, _] if (_xa_m0 == sym("exit") and al_equal(p, to)):
                return sym("dead")

# Park until the server has the pid and monitors it; late workers never enter user code. The worker
# links the server before parking, trapping exits only while parked, so a server that is already dead
# (noproc) or dies before sending 'run ends it at once instead of leaving it parked until the deadline;
# once running, the untrapped link kills it with its server.
# local
# !caps: (!io !actors !try !e)
def acr_reload__work_loop[S, Q, R, K, X](spec: AcrReload__VersionSpecE[S, Q, R, K, X], op: AcrReload__WorkOp[S, Q, K, X], to: AcrReload__ReloadSrvPid[S, Q, R, K, X], ref: int, deadline: int) -> str:
    sup.trap_exit(True)
    sup.link(to)
    __xar_msg = recv_timeout(acr_reload__remaining_ms(deadline))  # recv-match
    if __xar_msg is None:
        return sym("expired")
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case _xa_m0 if _xa_m0 == sym("run"):
                sup.trap_exit(None)
                return acr_reload__work_run(spec, op, to, ref, deadline)
            case [_xa_m0, p, _] if (_xa_m0 == sym("exit") and al_equal(p, to)):
                return sym("dead")

# Spawn one parked worker and announce it, killing it when the announcement raises (a dead server is
# caught by the worker's own link); a failed spawn or send never escapes, since every server of this
# version shares the dispatcher.
# local
# !caps: (!io !actors !try !e)
def acr_reload__mod_dispatch[S, Q, R, K, X](spec: AcrReload__VersionSpecE[S, Q, R, K, X], op: AcrReload__WorkOp[S, Q, K, X], to: AcrReload__ReloadSrvPid[S, Q, R, K, X], ref: int, deadline: int) -> bool:
    r = xa_try(
        (lambda : (
            lambda worker:
                (
                    True
                    if al_truthy(acr_reload__srv_send(to, AcrReload__SrvWorkStarted(ref, worker)))
                    else sup.exit_actor(worker, sym("kill"))
                )
        )(spawn((lambda : acr_reload__work_loop(spec, op, to, ref, deadline)), None)))
    )
    return (vecp(r) and al_eq(al_at(r, 0), sym("ok")))

# Dispatch without invoking user code or waiting for another server's worker.
# local
# !caps: (!io !actors !try !e)
def acr_reload__mod_actor_loop[S, Q, R, K, X](spec: AcrReload__VersionSpecE[S, Q, R, K, X]) -> str:
    __xar_msg = recv()  # recv-match
    match __xar_msg:
        case AcrReload__ModWork(ref, to, deadline, op):
            if (acr_reload__remaining_ms(deadline) > 0):
                acr_reload__mod_dispatch(spec, op, to, ref, deadline)
            return acr_reload__mod_actor_loop(spec)
        case AcrReload__ModStop():
            return sym("stopped")
        case _:
            return acr_reload__mod_actor_loop(spec)

# Spawn a dispatch-only actor encapsulating a registered version's compiled functions. It traps exits:
# servers link it while they dispatch, and a server killed mid-dispatch must not take the shared
# dispatcher (and with it every other server on the version) down; the exit notices are discarded.
# local
# !caps: (!io !actors !try !e)
def acr_reload__spawn_mod_actor[S, Q, R, K, X](spec: AcrReload__VersionSpecE[S, Q, R, K, X]) -> AcrReload__ModActorPid[S, Q, R, K, X]:
    return spawn((lambda : (sup.trap_exit(True), acr_reload__mod_actor_loop(spec))[-1]), None)

# Synchronous request protocol for the versioned code registry GenServer.
@dataclass(frozen=True)
class AcrReload__RegRegister(Generic[S, Q, R, K, X]):
    entry: AcrReload__RegModEntry[S, Q, R, K, X]
    action: str
    detail: str

@dataclass(frozen=True)
class AcrReload__RegGetEntry(Generic[S, Q, R, K, X]):
    vsn: str

@dataclass(frozen=True)
class AcrReload__RegSetCurrent(Generic[S, Q, R, K, X]):
    vsn: str
    deadline: int

@dataclass(frozen=True)
class AcrReload__RegCommitFleet(Generic[S, Q, R, K, X]):
    owner: Pid[str]
    vsn: str
    deadline: int

@dataclass(frozen=True)
class AcrReload__RegFleetCommitted(Generic[S, Q, R, K, X]):
    owner: Pid[str]

@dataclass(frozen=True)
class AcrReload__RegForgetFleet(Generic[S, Q, R, K, X]):
    owner: Pid[str]

@dataclass(frozen=True)
class AcrReload__RegGetCurrent(Generic[S, Q, R, K, X]):
    pass

@dataclass(frozen=True)
class AcrReload__RegRecordAudit(Generic[S, Q, R, K, X]):
    action: str
    from_vsn: str | None
    to_vsn: str
    outcome: str
    detail: str

@dataclass(frozen=True)
class AcrReload__RegGetHistory(Generic[S, Q, R, K, X]):
    pass

@dataclass(frozen=True)
class AcrReload__RegShutdownMods(Generic[S, Q, R, K, X]):
    pass

AcrReload__ReloadRegReq = AcrReload__RegRegister[S, Q, R, K, X] | AcrReload__RegGetEntry[S, Q, R, K, X] | AcrReload__RegSetCurrent[S, Q, R, K, X] | AcrReload__RegCommitFleet[S, Q, R, K, X] | AcrReload__RegFleetCommitted[S, Q, R, K, X] | AcrReload__RegForgetFleet[S, Q, R, K, X] | AcrReload__RegGetCurrent[S, Q, R, K, X] | AcrReload__RegRecordAudit[S, Q, R, K, X] | AcrReload__RegGetHistory[S, Q, R, K, X] | AcrReload__RegShutdownMods[S, Q, R, K, X]

# Synchronous reply protocol returned by the versioned code registry GenServer.
@dataclass(frozen=True)
class AcrReload__RegOk(Generic[S, Q, R, K, X]):
    vsn: str

@dataclass(frozen=True)
class AcrReload__RegErr(Generic[S, Q, R, K, X]):
    reason: str

@dataclass(frozen=True)
class AcrReload__RegEntry(Generic[S, Q, R, K, X]):
    entry: AcrReload__RegModEntry[S, Q, R, K, X] | None

@dataclass(frozen=True)
class AcrReload__RegCurrent(Generic[S, Q, R, K, X]):
    vsn: str | None

@dataclass(frozen=True)
class AcrReload__RegHistory(Generic[S, Q, R, K, X]):
    entries: list[AcrReload__ReloadAuditEntry]

AcrReload__ReloadRegResp = AcrReload__RegOk[S, Q, R, K, X] | AcrReload__RegErr[S, Q, R, K, X] | AcrReload__RegEntry[S, Q, R, K, X] | AcrReload__RegCurrent[S, Q, R, K, X] | AcrReload__RegHistory[S, Q, R, K, X]

# Typed pid alias for a versioned code registry actor.
type AcrReload__ReloadRegPid[S, Q, R, K, X] = Pid[otp.Genmsg[AcrReload__ReloadRegReq[S, Q, R, K, X], AcrReload__ReloadRegResp[S, Q, R, K, X], AcrReload__ReloadRegReq[S, Q, R, K, X]]]

# Internal state maintained by the versioned code registry GenServer.
@dataclass(frozen=True)
class AcrReload__RegState(Generic[S, Q, R, K, X]):
    entries: dict[str, AcrReload__RegModEntry[S, Q, R, K, X]]
    current: str | None
    history_rev: list[AcrReload__ReloadAuditEntry]
    next_seq: int
    committed: list[Pid[str]]

# Append a timestamped audit entry to the registry state.
# local
# !caps: !io
def acr_reload__reg_append_audit[S, Q, R, K, X](st: AcrReload__RegState[S, Q, R, K, X], action: str, from_vsn: str | None, to_vsn: str, outcome: str, detail: str) -> AcrReload__RegState[S, Q, R, K, X]:
    seq = acr_reload__regstate_next_seq(st)
    entry = acr_reload__make_reloadauditentry(seq, sys_time_ns(), action, from_vsn, to_vsn, outcome, detail)
    return acr_reload__make_regstate(
        acr_reload__regstate_entries(st),
        acr_reload__regstate_current(st),
        cons(entry, acr_reload__regstate_history_rev(st)),
        al_wrap((seq + 1)),
        acr_reload__regstate_committed(st)
    )

# Stop all behavior module actors registered in entries.
# local
# !caps: !actors
def acr_reload__reg_stop_mods_loop[S, Q, R, K, X](ks: list[str], entries: dict[str, AcrReload__RegModEntry[S, Q, R, K, X]]) -> bool:
    if (ks is None):
        return True
    else:
        ent = al_map_get_or(entries, head(ks), None)
        if (not (ent is None)):
            send(acr_reload__regmodentry_mod_pid(ent), AcrReload__ModStop())
        return acr_reload__reg_stop_mods_loop(tail(ks), entries)

# Handle synchronous registry requests inside the acr_otp GenServer loop.
# local
# !caps: (!io !actors)
def acr_reload__reg_handle_call[S, Q, R, K, X](st: AcrReload__RegState[S, Q, R, K, X], req: AcrReload__ReloadRegReq[S, Q, R, K, X]) -> tuple[AcrReload__RegState[S, Q, R, K, X], AcrReload__ReloadRegResp[S, Q, R, K, X]]:
    match req:
        case AcrReload__RegRegister(entry, action, detail):
            vsn = acr_reload__regmodentry_version(entry)
            if (vsn in acr_reload__regstate_entries(st)):
                return cons(st, AcrReload__RegErr("reload: version already registered"))
            else:
                entries = map_put(acr_reload__regstate_entries(st), vsn, entry)
                cur = (vsn if (acr_reload__regstate_current(st) is None) else acr_reload__regstate_current(st))
                next = acr_reload__make_regstate(
                    entries,
                    cur,
                    acr_reload__regstate_history_rev(st),
                    acr_reload__regstate_next_seq(st),
                    acr_reload__regstate_committed(st)
                )
                return cons(
                    acr_reload__reg_append_audit(next, action, acr_reload__regstate_current(st), vsn, sym("ok"), detail),
                    AcrReload__RegOk(vsn)
                )
        case AcrReload__RegGetEntry(vsn):
            return cons(st, AcrReload__RegEntry(al_map_get_or(acr_reload__regstate_entries(st), vsn, None)))
        case AcrReload__RegSetCurrent(vsn, deadline):
            return acr_reload__reg_publish(st, vsn, deadline, acr_reload__regstate_committed(st))
        case AcrReload__RegCommitFleet(owner, vsn, deadline):
            return acr_reload__reg_publish(st, vsn, deadline, cons(owner, acr_reload__regstate_committed(st)))
        case AcrReload__RegFleetCommitted(owner):
            return cons(
                st,
                (
                    AcrReload__RegOk(sym("committed"))
                    if al_truthy(member(owner, acr_reload__regstate_committed(st)))
                    else AcrReload__RegErr("not committed")
                )
            )
        case AcrReload__RegForgetFleet(owner):
            return cons(
                acr_reload__make_regstate(
                    acr_reload__regstate_entries(st),
                    acr_reload__regstate_current(st),
                    acr_reload__regstate_history_rev(st),
                    acr_reload__regstate_next_seq(st),
                    acr_reload__forget_fleet(acr_reload__regstate_committed(st), owner, None)
                ),
                AcrReload__RegOk(sym("forgotten"))
            )
        case AcrReload__RegGetCurrent():
            return cons(st, AcrReload__RegCurrent(acr_reload__regstate_current(st)))
        case AcrReload__RegRecordAudit(action, from_vsn, to_vsn, outcome, detail):
            st2 = acr_reload__reg_append_audit(st, action, from_vsn, to_vsn, outcome, detail)
            return cons(st2, AcrReload__RegOk(to_vsn))
        case AcrReload__RegGetHistory():
            return cons(st, AcrReload__RegHistory(reverse(acr_reload__regstate_history_rev(st))))
        case AcrReload__RegShutdownMods():
            acr_reload__reg_stop_mods_loop(map_keys(acr_reload__regstate_entries(st)), acr_reload__regstate_entries(st))
            return cons(st, AcrReload__RegOk(sym("stopped")))

# Remove a resolved fleet decision after all of its workers acknowledged release.
# local
def acr_reload__forget_fleet(xs: list[Pid[str]], owner: Pid[str], rev: list[Pid[str]]) -> list[Pid[str]]:
    if (xs is None):
        return reverse(rev)
    elif al_equal(head(xs), owner):
        return append(reverse(rev), tail(xs))
    else:
        return acr_reload__forget_fleet(tail(xs), owner, cons(head(xs), rev))

# Publish only a registered version before the request deadline.
# local
# !caps: !io
def acr_reload__reg_publish[S, Q, R, K, X](st: AcrReload__RegState[S, Q, R, K, X], vsn: str, deadline: int, owners: list[Pid[str]]) -> tuple[AcrReload__RegState[S, Q, R, K, X], AcrReload__ReloadRegResp[S, Q, R, K, X]]:
    if ((deadline > 0) and al_num_eq(acr_reload__remaining_ms(deadline), 0)):
        return cons(st, AcrReload__RegErr("registry deadline expired"))
    elif (not (vsn in acr_reload__regstate_entries(st))):
        return cons(st, AcrReload__RegErr("unknown version"))
    else:
        return cons(
            acr_reload__make_regstate(
                acr_reload__regstate_entries(st),
                vsn,
                acr_reload__regstate_history_rev(st),
                acr_reload__regstate_next_seq(st),
                owners
            ),
            AcrReload__RegOk(vsn)
        )

# Send local audit events without waiting on the registry from inside the server loop.
# local
# !caps: (!actors !try)
def acr_reload__reg_audit_async[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], action: str, from_: str | None, to: str, outcome: str, detail: str) -> bool:
    r = xa_try((lambda : otp.gen_cast(reg, AcrReload__RegRecordAudit(action, from_, to, outcome, detail))))
    return (vecp(r) and al_eq(al_at(r, 0), sym("ok")))

# Apply fire-and-forget registry messages through the same state transition as calls.
# local
# !caps: (!io !actors)
def acr_reload__reg_handle_cast[S, Q, R, K, X](st: AcrReload__RegState[S, Q, R, K, X], msg: AcrReload__ReloadRegReq[S, Q, R, K, X]) -> AcrReload__RegState[S, Q, R, K, X]:
    return head(acr_reload__reg_handle_call(st, msg))

# Start a new versioned code registry actor backed by acr_otp GenServer.
# !caps: (!io !actors)
def acr_reload__reload_registry_start[S, Q, R, K, X]() -> AcrReload__ReloadRegPid[S, Q, R, K, X]:
    empty_entries: dict[str, AcrReload__RegModEntry[S, Q, R, K, X]] = {}
    empty_hist: list[AcrReload__ReloadAuditEntry] = None
    init = acr_reload__make_regstate(empty_entries, None, empty_hist, 1, None)
    return otp.gen_start(init, acr_reload__reg_handle_call, acr_reload__reg_handle_cast)

# Append a lifecycle audit event to the registry.
# local
# !caps: (!io !actors)
def acr_reload__reg_record_audit[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], action: str, from_vsn: str | None, to_vsn: str, outcome: str, detail: str) -> bool:
    resp = otp.gen_call(reg, AcrReload__RegRecordAudit(action, from_vsn, to_vsn, outcome, detail), 5000)
    return al_bool((not (resp is None)))

# Register an immutable version identity. Reusing a version name would invalidate saved entries.
# The spec's !e instantiation carries the callbacks' capabilities to this caller, so installing them
# needs no dynamic dispatch.
# !caps: (!io !actors !try !e)
def acr_reload__reload_register_version[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], spec: AcrReload__VersionSpecE[S, Q, R, K, X]) -> res.Result[str, str]:
    vsn = acr_reload__versionspece_version(spec)
    mpid = acr_reload__spawn_mod_actor(spec)
    ent = acr_reload__make_regmodentry(
        vsn,
        mpid,
        acr_reload__versionspece_metadata(spec),
        acr_reload__versionspece_xao_info(spec)
    )
    resp = otp.gen_call(reg, AcrReload__RegRegister(ent, sym("register"), "registered"), 5000)
    if (resp is None):
        send(mpid, AcrReload__ModStop())
        return res.err("registry call failed")
    else:
        match resp:
            case AcrReload__RegOk(v):
                return res.ok(v)
            case AcrReload__RegErr(reason):
                send(mpid, AcrReload__ModStop())
                return res.err(reason)
            case _:
                send(mpid, AcrReload__ModStop())
                return res.err("unexpected registry reply")

# Verify the compiled artifact manifest/checksum alongside the registered in-process behavior.
# This neither loads the XAO's code nor proves that the behavior was built from the artifact.
# !caps: (!io !fs-ro !actors !try !e)
def acr_reload__reload_load_xao_version[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], spec: AcrReload__VersionSpecE[S, Q, R, K, X], xao_path: str, expected_sha256: str | None, expected_arch: str | None) -> res.Result[AcrReload__XaoInfo, str]:
    vsn = acr_reload__versionspece_version(spec)
    __xar_m = acr_reload__reload_validate_xao_file(xao_path, expected_sha256, expected_arch)
    if False:
        acr_reload__reg_record_audit(reg, sym("load-xao"), acr_reload__reload_current_version(reg), vsn, sym("rejected"), reason)
        return res.err(reason)
    elif False:
        mpid = acr_reload__spawn_mod_actor(spec)
        ent = acr_reload__make_regmodentry(vsn, mpid, acr_reload__versionspece_metadata(spec), info)
        detail = ("manifest-only (behavior registered separately): xao=" + acr_reload__xaoinfo_obj_id(info) + " sha256=" + acr_reload__xaoinfo_sha256_hex(info))
        resp = otp.gen_call(reg, AcrReload__RegRegister(ent, sym("load-xao"), detail), 5000)
        if (resp is None):
            send(mpid, AcrReload__ModStop())
            return res.err("registry call failed")
        else:
            match resp:
                case AcrReload__RegOk(_):
                    return res.ok(info)
                case AcrReload__RegErr(reason):
                    send(mpid, AcrReload__ModStop())
                    return res.err(reason)
                case _:
                    send(mpid, AcrReload__ModStop())
                    return res.err("unexpected registry reply")
    else:
        return None

# Look up a registered module entry by version symbol, returning nil if absent.
# !caps: (!io !actors)
def acr_reload__reload_get_version[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], vsn: str) -> AcrReload__RegModEntry[S, Q, R, K, X] | None:
    resp = otp.gen_call(reg, AcrReload__RegGetEntry(vsn), 5000)
    if (resp is None):
        return None
    else:
        match resp:
            case AcrReload__RegEntry(ent):
                return ent
            case _:
                return None

# Query the registry's current active version symbol.
# !caps: (!io !actors)
def acr_reload__reload_current_version[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X]) -> str | None:
    resp = otp.gen_call(reg, AcrReload__RegGetCurrent(), 5000)
    if (resp is None):
        return None
    else:
        match resp:
            case AcrReload__RegCurrent(vsn):
                return vsn
            case _:
                return None

# Return the chronological audit history of all registry and reload events.
# !caps: (!io !actors)
def acr_reload__reload_history[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X]) -> list[AcrReload__ReloadAuditEntry]:
    resp = otp.gen_call(reg, AcrReload__RegGetHistory(), 5000)
    if (resp is None):
        return None
    else:
        match resp:
            case AcrReload__RegHistory(entries):
                return entries
            case _:
                return None

# Read the entry using only the remaining shared transition budget.
# local
# !caps: (!io !actors)
def acr_reload__reg_get_before[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], vsn: str, deadline: int) -> AcrReload__RegModEntry[S, Q, R, K, X] | None:
    answer = otp.gen_call(reg, AcrReload__RegGetEntry(vsn), acr_reload__remaining_ms(deadline))
    if (answer is None):
        return None
    else:
        match answer:
            case AcrReload__RegEntry(ent):
                return ent
            case _:
                return None

# Recover the fleet decision, keeping absence distinct from a failed registry query.
# local
# !caps: (!io !actors)
def acr_reload__reg_fleet_decision[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], owner: Pid[str]) -> str:
    answer = otp.gen_call(reg, AcrReload__RegFleetCommitted(owner), 500)
    if (answer is None):
        return sym("unknown")
    else:
        match answer:
            case AcrReload__RegOk(_):
                return sym("committed")
            case _:
                return sym("aborted")

# Record the commit decision atomically with publication. On missing reply, re-read it.
# local
# !caps: (!io !actors)
def acr_reload__reg_commit_fleet[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], owner: Pid[str], vsn: str, timeout: int) -> str:
    answer = otp.gen_call(reg, AcrReload__RegCommitFleet(owner, vsn, acr_reload__deadline_in(timeout)), timeout)
    if (answer is None):
        return acr_reload__reg_fleet_decision(reg, owner)
    else:
        match answer:
            case AcrReload__RegOk(_):
                return sym("committed")
            case _:
                return sym("aborted")

# Stop all registered behavior module actors and cleanly stop the registry GenServer.
# !caps: (!io !actors)
def acr_reload__reload_registry_stop[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X]) -> bool:
    otp.gen_call(reg, AcrReload__RegShutdownMods(), 5000)
    return otp.gen_stop(reg, 5000)

# Buffered business traffic is separate from control messages, with a fixed capacity.
@dataclass(frozen=True)
class AcrReload__PendCall(Generic[Q, R, K]):
    ref: int
    from_: Pid[AcrReload__ReloadSrvReply[R]]
    req: Q

@dataclass(frozen=True)
class AcrReload__PendCast(Generic[Q, R, K]):
    msg: K

AcrReload__ReloadPending = AcrReload__PendCall[Q, R, K] | AcrReload__PendCast[Q, R, K]

# Two-list FIFO keeps takes and pushes amortized constant time.
@dataclass(frozen=True)
class AcrReload__ReloadQueue(Generic[Q, R, K]):
    front: list[AcrReload__ReloadPending[Q, R, K]]
    back: list[AcrReload__ReloadPending[Q, R, K]]
    count: int

# Keep the exact old behavior and state plus a continuously replayed old-schema state.
@dataclass(frozen=True)
class AcrReload__RollbackSnap(Generic[S, Q, R, K, X]):
    old_entry: AcrReload__RegModEntry[S, Q, R, K, X]
    old_state: S
    replayed_state: S
    canary_deadline: int
    restored: bool

# Reserve a server for a coordinator and release it automatically when its lease expires.
@dataclass(frozen=True)
class AcrReload__Lease:
    owner: Pid[str] | None
    deadline: int
    hold: bool

# Complete server state; the receive loop serializes all changes to these fields.
@dataclass(frozen=True)
class AcrReload__SrvState(Generic[S, Q, R, K, X]):
    reg: AcrReload__ReloadRegPid[S, Q, R, K, X]
    entry: AcrReload__RegModEntry[S, Q, R, K, X]
    app: S
    lease: AcrReload__Lease | None
    queue: AcrReload__ReloadQueue[Q, R, K]
    snap: AcrReload__RollbackSnap[S, Q, R, K, X] | None
    ups: int
    downs: int
    rollbacks: int
    last_error: str
    divergences: int

# Check whether this lease currently holds business traffic.
# local
def acr_reload__srv_held[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X]) -> bool:
    lease = acr_reload__srvstate_lease(st)
    return (acr_reload__lease_hold(lease) if (not (lease is None)) else None)

# Identify a fleet reservation without treating a manual lease as a transaction.
# local
def acr_reload__srv_owner[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X]) -> Pid[str] | None:
    lease = acr_reload__srvstate_lease(st)
    if (lease is None):
        return None
    else:
        return acr_reload__lease_owner(lease)

# A local canary can expire; a fleet canary protects writes until the transaction decides.
# local
# !caps: !io
def acr_reload__srv_canary_active[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X]) -> bool:
    snap = acr_reload__srvstate_snap(st)
    return (
        al_bool((not (snap is None))) and
        (
            al_bool((not al_truthy(acr_reload__rollbacksnap_restored(snap)))) and
            (
                al_bool((not (acr_reload__srv_owner(st) is None))) or
                al_bool((acr_reload__remaining_ms(acr_reload__rollbacksnap_canary_deadline(snap)) > 0))
            )
        )
    )

# Report committed state, including while an isolated rollback hook is still running.
# local
# !caps: !io
def acr_reload__srv_make_status[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X]) -> AcrReload__ReloadStatus:
    return acr_reload__make_reloadstatus(
        acr_reload__regmodentry_version(acr_reload__srvstate_entry(st)),
        acr_reload__srv_held(st),
        acr_reload__reloadqueue_count(acr_reload__srvstate_queue(st)),
        acr_reload__srvstate_ups(st),
        acr_reload__srvstate_downs(st),
        acr_reload__srvstate_rollbacks(st),
        acr_reload__srv_canary_active(st),
        acr_reload__srvstate_last_error(st),
        acr_reload__srvstate_divergences(st)
    )

# Change only the lease and queue, preserving the exact committed application state.
# local
def acr_reload__srv_flow[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], lease: AcrReload__Lease | None, qu: AcrReload__ReloadQueue[Q, R, K]) -> AcrReload__SrvState[S, Q, R, K, X]:
    return acr_reload__make_srvstate(
        acr_reload__srvstate_reg(st),
        acr_reload__srvstate_entry(st),
        acr_reload__srvstate_app(st),
        lease,
        qu,
        acr_reload__srvstate_snap(st),
        acr_reload__srvstate_ups(st),
        acr_reload__srvstate_downs(st),
        acr_reload__srvstate_rollbacks(st),
        acr_reload__srvstate_last_error(st),
        acr_reload__srvstate_divergences(st)
    )

# Commit application state or update the rollback shadow without changing queue order.
# local
def acr_reload__srv_app[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], app: S, snap: AcrReload__RollbackSnap[S, Q, R, K, X] | None, err: str) -> AcrReload__SrvState[S, Q, R, K, X]:
    return acr_reload__make_srvstate(
        acr_reload__srvstate_reg(st),
        acr_reload__srvstate_entry(st),
        app,
        acr_reload__srvstate_lease(st),
        acr_reload__srvstate_queue(st),
        snap,
        acr_reload__srvstate_ups(st),
        acr_reload__srvstate_downs(st),
        acr_reload__srvstate_rollbacks(st),
        err,
        acr_reload__srvstate_divergences(st)
    )

# Count one canary request the old version could not replay and record why as the last error.
# local
def acr_reload__srv_diverged[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], why: str) -> AcrReload__SrvState[S, Q, R, K, X]:
    return acr_reload__make_srvstate(
        acr_reload__srvstate_reg(st),
        acr_reload__srvstate_entry(st),
        acr_reload__srvstate_app(st),
        acr_reload__srvstate_lease(st),
        acr_reload__srvstate_queue(st),
        acr_reload__srvstate_snap(st),
        acr_reload__srvstate_ups(st),
        acr_reload__srvstate_downs(st),
        acr_reload__srvstate_rollbacks(st),
        ("canary shadow diverged: " + why),
        al_wrap((acr_reload__srvstate_divergences(st) + 1))
    )

# Send from a long-lived server without letting a failed send (a message nested past the wire
# encoder's depth limit, a full mailbox) raise and kill it: t when the runtime took the message, nil
# when the send raised. A send to a dead pid is taken and dropped; links detect dead peers instead.
# local
# !caps: (!actors !try)
def acr_reload__srv_send[M](p: Pid[M], msg: M) -> bool:
    r = xa_try((lambda : send(p, msg)))
    return (vecp(r) and al_eq(al_at(r, 0), sym("ok")))

# Fire-and-forget registry update that can never raise inside the server loop.
# local
# !caps: (!actors !try)
def acr_reload__srv_reg_cast[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], msg: AcrReload__ReloadRegReq[S, Q, R, K, X]) -> bool:
    r = xa_try((lambda : otp.gen_cast(reg, msg)))
    return (vecp(r) and al_eq(al_at(r, 0), sym("ok")))

# Reject overflow explicitly for calls; fire-and-forget casts may be dropped and leave a status error.
# local
# !caps: (!actors !try)
def acr_reload__srv_enqueue[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], item: AcrReload__ReloadPending[Q, R, K]) -> AcrReload__SrvState[S, Q, R, K, X]:
    qu = acr_reload__srvstate_queue(st)
    if (acr_reload__reloadqueue_count(qu) >= 4096):
        err = "reload: suspended queue full"
        match item:
            case AcrReload__PendCall(ref, from_, _):
                acr_reload__srv_send(from_, AcrReload__SrvCallFailed(ref, err))
            case _:
                None
        return acr_reload__srv_app(st, acr_reload__srvstate_app(st), acr_reload__srvstate_snap(st), err)
    else:
        return acr_reload__srv_flow(st, acr_reload__srvstate_lease(st), acr_reload__make_reloadqueue(
            acr_reload__reloadqueue_front(qu),
            cons(item, acr_reload__reloadqueue_back(qu)),
            al_wrap((acr_reload__reloadqueue_count(qu) + 1))
        ))

# The worker is monitored only once and is always killed on timeout.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_await_work[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], ref: int, worker: Pid[str], deadline: int, phase: str, status_ok: bool) -> res.Result[AcrReload__WorkValue[S, R], str]:
    ms = acr_reload__remaining_ms(deadline)
    timeout = (phase + " timed out")
    if al_num_eq(ms, 0):
        return res.err(timeout)
    else:
        __xar_msg = recv_timeout(ms)  # recv-match
        if __xar_msg is None:
            return res.err(timeout)
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrReload__SrvWorkDone(got, outcome) if al_num_eq(got, ref):
                    return outcome
                case [_xa_m0, p, _] if (_xa_m0 == sym("down") and al_equal(p, worker)):
                    __xar_msg_2 = recv_timeout(0)  # recv-match
                    if __xar_msg_2 is None:
                        return res.err((phase + " worker exited"))
                    else:
                        __xar_m_2 = __xar_msg_2[1]
                        match __xar_m_2:
                            case AcrReload__SrvWorkDone(got, outcome) if al_num_eq(got, ref):
                                return outcome
                case AcrReload__SrvGetStatus(ticket, from_) if al_truthy(status_ok):
                    acr_reload__srv_send(from_, AcrReload__SrvStatusReply(ticket, acr_reload__srv_make_status(st)))
                    return acr_reload__srv_await_work(st, ref, worker, deadline, phase, status_ok)

# Watch the dispatcher through a removable link until its parked worker has been announced.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_await_worker[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], ref: int, mp: AcrReload__ModActorPid[S, Q, R, K, X], deadline: int, status_ok: bool) -> Pid[str] | None:
    ms = acr_reload__remaining_ms(deadline)
    if al_num_eq(ms, 0):
        return None
    else:
        __xar_msg = recv_timeout(ms)  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case AcrReload__SrvWorkStarted(got, worker) if al_num_eq(got, ref):
                    return worker
                case [_xa_m0, p, _] if (_xa_m0 == sym("exit") and al_equal(p, mp)):
                    return None
                case AcrReload__SrvGetStatus(ticket, from_) if al_truthy(status_ok):
                    acr_reload__srv_send(from_, AcrReload__SrvStatusReply(ticket, acr_reload__srv_make_status(st)))
                    return acr_reload__srv_await_worker(st, ref, mp, deadline, status_ok)

# Leave all business and mutating control traffic in the native FIFO mailbox during work. An operation
# the runtime cannot forward (its payload nested past the wire depth limit) is WorkRefused: no user code ran.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_work[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], ent: AcrReload__RegModEntry[S, Q, R, K, X], ref: int, op: AcrReload__WorkOp[S, Q, K, X], deadline: int, phase: str, status_ok: bool) -> res.Result[AcrReload__WorkValue[S, R], str]:
    if al_num_eq(acr_reload__remaining_ms(deadline), 0):
        return res.err((phase + " timed out"))
    else:
        me: AcrReload__ReloadSrvPid[S, Q, R, K, X] = self()
        mp = acr_reload__regmodentry_mod_pid(ent)
        _watch = sup.link(mp)
        sent = xa_try((lambda : send(mp, AcrReload__ModWork(ref, me, deadline, op))))
        refused = al_bool((not (vecp(sent) and al_eq(al_at(sent, 0), sym("ok")))))
        worker = (None if al_truthy(refused) else acr_reload__srv_await_worker(st, ref, mp, deadline, status_ok))
        sup.unlink(mp)
        if al_truthy(refused):
            return res.ok(AcrReload__WorkRefused((phase + " request not deliverable: " + acr_reload__try_err_str(sent))))
        elif (worker is None):
            return res.err((phase + (" timed out" if al_num_eq(acr_reload__remaining_ms(deadline), 0) else " module unavailable")))
        elif al_num_eq(acr_reload__remaining_ms(deadline), 0):
            sup.exit_actor(worker, sym("kill"))
            return res.err((phase + " timed out"))
        else:
            monitor(worker)
            send(worker, sym("run"))
            outcome = acr_reload__srv_await_work(st, ref, worker, deadline, phase, status_ok)
            sup.exit_actor(worker, sym("kill"))
            if al_num_eq(acr_reload__remaining_ms(deadline), 0):
                return res.err((phase + " timed out"))
            else:
                return outcome

# Snapshot restoration never runs code-change. The failed version's rollback hook, when it has one,
# sees the CURRENT live state and must preserve its writes (local and fleet restores alike); without
# a successful hook the pre-ack replay shadow is restored.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_restore[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], snap: AcrReload__RollbackSnap[S, Q, R, K, X], ref: int, reason: str) -> AcrReload__SrvState[S, Q, R, K, X]:
    ent = acr_reload__srvstate_entry(st)
    old = acr_reload__rollbacksnap_old_entry(snap)
    failed = acr_reload__regmodentry_version(ent)
    vsn = acr_reload__regmodentry_version(old)
    fallback = acr_reload__rollbacksnap_replayed_state(snap)
    app = (lambda __xar_m: (v if False else fallback))(acr_reload__srv_work(st, ent, ref, AcrReload__DoRollback(failed, vsn, acr_reload__srvstate_app(st)), acr_reload__deadline_in(2000), "rollback hook", True))
    reg = acr_reload__srvstate_reg(st)
    owner = acr_reload__srv_owner(st)
    saved = (
        None
        if (owner is None)
        else acr_reload__make_rollbacksnap(
            old,
            acr_reload__rollbacksnap_old_state(snap),
            app,
            acr_reload__rollbacksnap_canary_deadline(snap),
            True
        )
    )
    if (owner is None):
        acr_reload__srv_reg_cast(reg, AcrReload__RegSetCurrent(vsn, 0))
    acr_reload__reg_audit_async(reg, sym("rollback"), failed, vsn, sym("rolled-back"), reason)
    return acr_reload__make_srvstate(
        reg,
        old,
        app,
        acr_reload__srvstate_lease(st),
        acr_reload__srvstate_queue(st),
        saved,
        acr_reload__srvstate_ups(st),
        acr_reload__srvstate_downs(st),
        al_wrap((acr_reload__srvstate_rollbacks(st) + 1)),
        reason,
        acr_reload__srvstate_divergences(st)
    )

# Replay an operation the new version already served on the old version, advancing the rollback
# shadow. The replay is diagnostic only: when the old version cannot handle it, the divergence is
# reported (second) and the shadow keeps its last replayed state.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_shadow[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], snap: AcrReload__RollbackSnap[S, Q, R, K, X], item: AcrReload__ReloadPending[Q, R, K], ref: int, deadline: int) -> tuple[AcrReload__RollbackSnap[S, Q, R, K, X], str | None]:
    old_app = acr_reload__rollbacksnap_replayed_state(snap)
    old_op = (lambda __xar_m: (
        (lambda req: AcrReload__DoCall(old_app, req))(__xar_m.req)
        if isinstance(__xar_m, AcrReload__PendCall)
        else (
            (lambda msg: AcrReload__DoCast(old_app, msg))(__xar_m.msg)
            if isinstance(__xar_m, AcrReload__PendCast)
            else None
        )
    ))(item)
    shadow = acr_reload__srv_work(st, acr_reload__rollbacksnap_old_entry(snap), ref, old_op, deadline, "canary replay", None)
    __xar_m = shadow
    if False:
        return cons(acr_reload__srv_replayed(snap, v), None)
    elif False:
        return cons(acr_reload__srv_replayed(snap, v), None)
    elif False:
        return cons(snap, why)
    elif False:
        return cons(snap, "unexpected replay reply")
    elif False:
        return cons(snap, why)
    else:
        return None

# Advance the old-schema shadow state, keeping the snapshot's entry, base state and canary window.
# local
def acr_reload__srv_replayed[S, Q, R, K, X](snap: AcrReload__RollbackSnap[S, Q, R, K, X], replayed: S) -> AcrReload__RollbackSnap[S, Q, R, K, X]:
    return acr_reload__make_rollbacksnap(
        acr_reload__rollbacksnap_old_entry(snap),
        acr_reload__rollbacksnap_old_state(snap),
        replayed,
        acr_reload__rollbacksnap_canary_deadline(snap),
        None
    )

# Run on the new behavior, then replay each successful operation on the old behavior before
# acknowledging it, so a throwing or timed-out rollback hook cannot discard acknowledged writes.
# A handler failure during the canary rolls back and retries on the old version; an operation that
# could not be forwarded is rejected without a rollback (the new version never saw it).
# local
# !caps: (!io !actors !try)
def acr_reload__srv_business[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], item: AcrReload__ReloadPending[Q, R, K], ref: int, retry: bool) -> AcrReload__SrvState[S, Q, R, K, X]:
    ent = acr_reload__srvstate_entry(st)
    app = acr_reload__srvstate_app(st)
    snap = acr_reload__srvstate_snap(st)
    canary = (acr_reload__srv_canary_active(st) if (not (snap is None)) else None)
    deadline = acr_reload__deadline_in(5000)
    op = (lambda __xar_m: (
        (lambda req: AcrReload__DoCall(app, req))(__xar_m.req)
        if isinstance(__xar_m, AcrReload__PendCall)
        else (
            (lambda msg: AcrReload__DoCast(app, msg))(__xar_m.msg)
            if isinstance(__xar_m, AcrReload__PendCast)
            else None
        )
    ))(item)
    result = acr_reload__srv_work(st, ent, ref, op, deadline, "handler", None)
    __xar_m = result
    if False:
        return acr_reload__srv_reject(st, item, why)
    elif False:
        if (al_truthy(retry) and al_truthy(canary) and (not (snap is None))):
            return acr_reload__srv_business(acr_reload__srv_restore(st, snap, al_wrap((ref + 1)), ("canary-crash: " + reason)), item, al_wrap((ref + 2)), None)
        else:
            return acr_reload__srv_reject(st, item, reason)
    elif False:
        if (al_truthy(canary) and (not (snap is None))):
            sh = acr_reload__srv_shadow(st, snap, item, al_wrap((ref + 1)), deadline)
            why = tail(sh)
            return acr_reload__srv_accept((st if (why is None) else acr_reload__srv_diverged(st, why)), item, value, head(sh))
        else:
            return acr_reload__srv_accept(st, item, value, snap)
    else:
        return None

# Report a rejected operation without changing either application state.
# local
# !caps: (!actors !try)
def acr_reload__srv_reject[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], item: AcrReload__ReloadPending[Q, R, K], reason: str) -> AcrReload__SrvState[S, Q, R, K, X]:
    match item:
        case AcrReload__PendCall(ref, from_, _):
            acr_reload__srv_send(from_, AcrReload__SrvCallFailed(ref, reason))
        case _:
            None
    return acr_reload__srv_app(st, acr_reload__srvstate_app(st), acr_reload__srvstate_snap(st), reason)

# Publish the result only after both new and rollback states have been computed.
# local
# !caps: (!actors !try)
def acr_reload__srv_accept[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], item: AcrReload__ReloadPending[Q, R, K], value: AcrReload__WorkValue[S, R], snap: AcrReload__RollbackSnap[S, Q, R, K, X] | None) -> AcrReload__SrvState[S, Q, R, K, X]:
    match value:
        case AcrReload__WorkCall(app, answer):
            match item:
                case AcrReload__PendCall(ref, from_, _):
                    acr_reload__srv_send(from_, AcrReload__SrvCallReply(ref, answer))
                case _:
                    None
            return acr_reload__srv_app(st, app, snap, acr_reload__srvstate_last_error(st))
        case AcrReload__WorkState(app):
            return acr_reload__srv_app(st, app, snap, acr_reload__srvstate_last_error(st))
        case _:
            return acr_reload__srv_reject(st, item, "reload: unexpected handler reply")

# Keep the original state on failed validation and record the reason without blocking the server.
# local
# !caps: (!actors !try)
def acr_reload__srv_transition_error[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], vsn: str, reason: str) -> tuple[AcrReload__SrvState[S, Q, R, K, X], res.Result[str, str]]:
    acr_reload__reg_audit_async(acr_reload__srvstate_reg(st), sym("rollback"), acr_reload__regmodentry_version(acr_reload__srvstate_entry(st)), vsn, sym("rolled-back"), reason)
    return cons(
        acr_reload__make_srvstate(
            acr_reload__srvstate_reg(st),
            acr_reload__srvstate_entry(st),
            acr_reload__srvstate_app(st),
            acr_reload__srvstate_lease(st),
            acr_reload__srvstate_queue(st),
            acr_reload__srvstate_snap(st),
            acr_reload__srvstate_ups(st),
            acr_reload__srvstate_downs(st),
            al_wrap((acr_reload__srvstate_rollbacks(st) + 1)),
            reason,
            acr_reload__srvstate_divergences(st)
        ),
        res.err(reason)
    )

# Registry lookup, migration and health check all share the caller's absolute deadline.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_run_transition[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], target: str, extra: X, deadline: int, canary_ms: int, owner: Pid[str] | None, down: bool, ref: int) -> tuple[AcrReload__SrvState[S, Q, R, K, X], res.Result[str, str]]:
    lease = acr_reload__srvstate_lease(st)
    limit = (
        acr_reload__lease_deadline(lease)
        if (al_truthy(owner) and al_truthy(lease) and (acr_reload__lease_deadline(lease) < deadline))
        else deadline
    )
    old = acr_reload__srvstate_entry(st)
    old_vsn = acr_reload__regmodentry_version(old)
    app = acr_reload__srvstate_app(st)
    reg = acr_reload__srvstate_reg(st)
    if (not al_equal(owner, acr_reload__srv_owner(st))):
        return cons(st, res.err("reload: another fleet owns the server"))
    elif al_num_eq(acr_reload__remaining_ms(limit), 0):
        return cons(st, res.err("reload: upgrade deadline expired"))
    elif (al_truthy(owner) and al_truthy(acr_reload__srvstate_snap(st))):
        return cons(st, res.err("reload: fleet already upgraded this server"))
    else:
        ent = acr_reload__reg_get_before(reg, target, limit)
        if (ent is None):
            return cons(st, res.err(("reload: target version unavailable: " + str(target))))
        else:
            __xar_m = acr_reload__srv_work(st, ent, ref, AcrReload__DoChange(old_vsn, app, extra), limit, "code-change", None)
            if False:
                return cons(st, res.err(why))
            elif False:
                return acr_reload__srv_transition_error(st, target, err)
            elif False:
                __xar_m_2 = acr_reload__srv_work(st, ent, al_wrap((ref + 1)), AcrReload__DoHealth(migrated), limit, "health-check", None)
                if False:
                    return acr_reload__srv_transition_error(st, target, err)
                elif False:
                    return acr_reload__srv_transition_error(st, target, why)
                elif False:
                    snap = acr_reload__make_rollbacksnap(old, app, app, acr_reload__deadline_in(canary_ms), None)
                    next = acr_reload__make_srvstate(
                        reg,
                        ent,
                        migrated,
                        lease,
                        acr_reload__srvstate_queue(st),
                        snap,
                        al_wrap((acr_reload__srvstate_ups(st) + (0 if al_truthy(down) else 1))),
                        al_wrap((acr_reload__srvstate_downs(st) + (1 if al_truthy(down) else 0))),
                        acr_reload__srvstate_rollbacks(st),
                        "",
                        acr_reload__srvstate_divergences(st)
                    )
                    if al_num_eq(acr_reload__remaining_ms(limit), 0):
                        return acr_reload__srv_transition_error(st, target, "reload: upgrade deadline expired")
                    else:
                        if (owner is None):
                            acr_reload__srv_reg_cast(reg, AcrReload__RegSetCurrent(target, 0))
                        acr_reload__reg_audit_async(reg, (sym("downgrade") if al_truthy(down) else sym("upgrade")), old_vsn, target, sym("ok"), "transition committed")
                        return cons(next, res.ok(target))
                else:
                    return acr_reload__srv_transition_error(st, target, "invalid health reply")
            else:
                return acr_reload__srv_transition_error(st, target, "invalid migration reply")

# A single self-tick drains one pending item, then yields to FIFO mailbox controls.
# local
# !caps: (!actors !try)
def acr_reload__srv_kick[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X]) -> bool:
    if (al_truthy(acr_reload__srv_held(st)) or
        al_num_eq(acr_reload__reloadqueue_count(acr_reload__srvstate_queue(st)), 0)):
        return None
    else:
        me: AcrReload__ReloadSrvPid[S, Q, R, K, X] = self()
        return acr_reload__srv_send(me, AcrReload__SrvDrain())

# With the fleet decision unconfirmed (registry unreachable), keep holding the staged version and its
# snapshot and re-check after a short re-lease: guessing either way could split the fleet's versions.
# local
# !caps: !io
def acr_reload__srv_hold_unconfirmed[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], lease: AcrReload__Lease) -> AcrReload__SrvState[S, Q, R, K, X]:
    return acr_reload__srv_app(acr_reload__srv_flow(st, acr_reload__make_lease(
        acr_reload__lease_owner(lease),
        acr_reload__deadline_in(1000),
        acr_reload__lease_hold(lease)
    ), acr_reload__srvstate_queue(st)), acr_reload__srvstate_app(st), acr_reload__srvstate_snap(st), "reload: fleet decision unconfirmed; holding staged version")

# An expired fleet lease restores the old snapshot only on a definitive 'aborted decision, keeps the
# staged version on 'committed, and keeps holding while the registry answer is 'unknown.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_expire[S, Q, R, K, X](st: AcrReload__SrvState[S, Q, R, K, X], ref: int) -> AcrReload__SrvState[S, Q, R, K, X]:
    lease = acr_reload__srvstate_lease(st)
    snap = acr_reload__srvstate_snap(st)
    if (al_truthy(lease) and al_num_eq(acr_reload__remaining_ms(acr_reload__lease_deadline(lease)), 0)):
        owner = acr_reload__lease_owner(lease)
        decision = (
            acr_reload__reg_fleet_decision(acr_reload__srvstate_reg(st), owner)
            if (al_truthy(owner) and
                al_truthy(snap) and
                (not al_truthy(acr_reload__rollbacksnap_restored(snap))))
            else sym("released")
        )
        if al_eq(decision, sym("unknown")):
            return acr_reload__srv_hold_unconfirmed(st, lease)
        else:
            old = (
                acr_reload__srv_restore(st, snap, ref, "fleet lease expired")
                if (al_truthy(snap) and al_eq(decision, sym("aborted")))
                else st
            )
            released = acr_reload__srv_flow(old, None, acr_reload__srvstate_queue(old))
            next = (
                acr_reload__srv_app(released, acr_reload__srvstate_app(old), None, acr_reload__srvstate_last_error(old))
                if al_truthy(owner)
                else released
            )
            acr_reload__srv_kick(next)
            return next
    elif (al_truthy(snap) and
        (acr_reload__srv_owner(st) is None) and
        (not al_truthy(acr_reload__srv_canary_active(st)))):
        return acr_reload__srv_app(st, acr_reload__srvstate_app(st), None, acr_reload__srvstate_last_error(st))
    else:
        return st

# Wait for the next server message: block indefinitely when no lease is active (0% idle CPU),
# or bound the wait by the active lease deadline. Discard trapped exit/down notices cleanly.
# local
# !caps: (!io !actors)
def acr_reload__srv_next_msg[S, Q, R, K, X](lease: AcrReload__Lease | None) -> AcrReload__ReloadSrvMsg[S, Q, R, K, X] | None:
    if (lease is None):
        __xar_msg = recv()  # recv-match
        match __xar_msg:
            case [_xa_m0, _, _] if _xa_m0 == sym("exit"):
                return None
            case [_xa_m0, _, _] if _xa_m0 == sym("down"):
                return None
            case m:
                return m
    else:
        __xar_msg = recv_timeout(acr_reload__remaining_ms(acr_reload__lease_deadline(lease)))  # recv-match
        if __xar_msg is None:
            return None
        else:
            __xar_m = __xar_msg[1]
            match __xar_m:
                case [_xa_m0, _, _] if _xa_m0 == sym("exit"):
                    return None
                case [_xa_m0, _, _] if _xa_m0 == sym("down"):
                    return None
                case m:
                    return m

# Receive all public messages in order; only isolated worker completions use selective receive.
# Each turn reserves eight monotonic correlation ids, including for shadow and retry workers.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_loop[S, Q, R, K, X](st0: AcrReload__SrvState[S, Q, R, K, X], ref: int) -> str:
    st = acr_reload__srv_expire(st0, ref)
    next = al_wrap((ref + 8))
    lease = acr_reload__srvstate_lease(st)
    qu = acr_reload__srvstate_queue(st)
    hold = acr_reload__srv_held(st)
    msg = acr_reload__srv_next_msg(lease)
    if (msg is None):
        return acr_reload__srv_loop(st, next)
    else:
        match msg:
            case AcrReload__SrvCall(ticket, from_, req):
                item = AcrReload__PendCall(ticket, from_, req)
                return acr_reload__srv_loop((
                    acr_reload__srv_enqueue(st, item)
                    if (al_truthy(hold) or (acr_reload__reloadqueue_count(qu) > 0))
                    else acr_reload__srv_business(st, item, al_wrap((ref + 1)), True)
                ), next)
            case AcrReload__SrvCast(msg_2):
                item = AcrReload__PendCast(msg_2)
                return acr_reload__srv_loop((
                    acr_reload__srv_enqueue(st, item)
                    if (al_truthy(hold) or (acr_reload__reloadqueue_count(qu) > 0))
                    else acr_reload__srv_business(st, item, al_wrap((ref + 1)), True)
                ), next)
            case AcrReload__SrvDrain():
                if (al_truthy(hold) or al_num_eq(acr_reload__reloadqueue_count(qu), 0)):
                    return acr_reload__srv_loop(st, next)
                else:
                    front = (
                        reverse(acr_reload__reloadqueue_back(qu))
                        if (acr_reload__reloadqueue_front(qu) is None)
                        else acr_reload__reloadqueue_front(qu)
                    )
                    back = (None if (acr_reload__reloadqueue_front(qu) is None) else acr_reload__reloadqueue_back(qu))
                    rest = acr_reload__make_reloadqueue(tail(front), back, al_wrap((acr_reload__reloadqueue_count(qu) - 1)))
                    after = acr_reload__srv_business(acr_reload__srv_flow(st, lease, rest), head(front), al_wrap((ref + 1)), True)
                    acr_reload__srv_kick(after)
                    return acr_reload__srv_loop(after, next)
            case AcrReload__SrvUpgrade(ticket, from_, target, extra, deadline, canary, owner, down):
                tr = acr_reload__srv_run_transition(st, target, extra, deadline, canary, owner, down, al_wrap((ref + 1)))
                acr_reload__srv_send(from_, AcrReload__SrvUpgradeReply(ticket, tail(tr)))
                return acr_reload__srv_loop(head(tr), next)
            case AcrReload__SrvSuspend(ticket, from_, deadline, expires, owner, new_hold):
                ok = (
                    al_bool((acr_reload__remaining_ms(deadline) > 0)) and
                    (
                        al_bool((acr_reload__remaining_ms(expires) > 0)) and
                        (al_bool((lease is None)) or al_equal(owner, acr_reload__lease_owner(lease)))
                    )
                )
                base = (
                    acr_reload__srv_app(st, acr_reload__srvstate_app(st), None, acr_reload__srvstate_last_error(st))
                    if (al_truthy(ok) and al_truthy(owner) and (lease is None))
                    else st
                )
                after = (
                    acr_reload__srv_flow(base, acr_reload__make_lease(owner, expires, new_hold), qu)
                    if al_truthy(ok)
                    else st
                )
                acr_reload__srv_send(from_, AcrReload__SrvBoolReply(ticket, ok))
                if (al_truthy(ok) and al_truthy(hold) and (not al_truthy(new_hold))):
                    acr_reload__srv_kick(after)
                return acr_reload__srv_loop(after, next)
            case AcrReload__SrvRestoreSnapshot(ticket, from_, owner):
                snap = acr_reload__srvstate_snap(st)
                belongs = al_equal(owner, acr_reload__srv_owner(st))
                outcome = (sym("restore-failed") if (not al_truthy(belongs)) else (sym("unchanged") if (snap is None) else (sym("already-restored") if al_truthy(acr_reload__rollbacksnap_restored(snap)) else sym("restored"))))
                after = (
                    acr_reload__srv_restore(st, snap, al_wrap((ref + 1)), "fleet aborted")
                    if (al_truthy(snap) and al_eq(outcome, sym("restored")))
                    else st
                )
                acr_reload__srv_send(from_, AcrReload__SrvRestored(ticket, outcome))
                return acr_reload__srv_loop(after, next)
            case AcrReload__SrvResume(ticket, from_, owner, commit):
                snap = acr_reload__srvstate_snap(st)
                ok = (
                    (
                        True
                        if (owner is None)
                        else (
                            commit
                            if al_truthy(commit)
                            else (True if (snap is None) else acr_reload__rollbacksnap_restored(snap))
                        )
                    )
                    if al_equal(owner, acr_reload__srv_owner(st))
                    else None
                )
                base = (
                    acr_reload__srv_app(st, acr_reload__srvstate_app(st), None, acr_reload__srvstate_last_error(st))
                    if (al_truthy(ok) and al_truthy(owner))
                    else st
                )
                after = (acr_reload__srv_flow(base, None, qu) if al_truthy(ok) else st)
                acr_reload__srv_send(from_, AcrReload__SrvBoolReply(ticket, ok))
                if (al_truthy(ok) and al_truthy(hold)):
                    acr_reload__srv_kick(after)
                return acr_reload__srv_loop(after, next)
            case AcrReload__SrvGetStatus(ticket, from_):
                acr_reload__srv_send(from_, AcrReload__SrvStatusReply(ticket, acr_reload__srv_make_status(st)))
                return acr_reload__srv_loop(st, next)
            case AcrReload__SrvGetFleetStatus(ticket, from_, owner):
                if al_equal(owner, acr_reload__srv_owner(st)):
                    acr_reload__srv_send(from_, AcrReload__SrvStatusReply(ticket, acr_reload__srv_make_status(st)))
                else:
                    acr_reload__srv_send(from_, AcrReload__SrvBoolReply(ticket, None))
                return acr_reload__srv_loop(st, next)
            case AcrReload__SrvStop(ticket, from_):
                acr_reload__srv_send(from_, AcrReload__SrvStopped(ticket))
                return sym("stopped")
            case AcrReload__SrvWorkStarted(_, worker):
                sup.exit_actor(worker, sym("kill"))
                return acr_reload__srv_loop(st, next)
            case _:
                return acr_reload__srv_loop(st, next)

# Start a server using the registered version and an empty bounded queue.
# !caps: (!io !actors !try)
def acr_reload__reload_server_start[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], init_vsn: str, app: S) -> res.Result[AcrReload__ReloadSrvPid[S, Q, R, K, X], str]:
    ent = acr_reload__reload_get_version(reg, init_vsn)
    if (ent is None):
        return res.err(("reload-server-start: unknown version " + str(init_vsn)))
    else:
        qu: AcrReload__ReloadQueue[Q, R, K] = acr_reload__make_reloadqueue(None, None, 0)
        st = acr_reload__make_srvstate(reg, ent, app, None, qu, None, 0, 0, 0, "", 0)
        srv: AcrReload__ReloadSrvPid[S, Q, R, K, X] = spawn((lambda : (sup.trap_exit(True), acr_reload__srv_loop(st, 1))[-1]), None)
        return res.ok(srv)

# A one-shot proxy watches the server through a removable link, absorbs late replies and
# identifies itself to the caller by pid, so concurrent actors never share a clock-based ref. A request
# the runtime cannot send (nested past the wire depth limit) is answered at once with SrvCallFailed.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_rpc_proxy[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], request: Callable[[Pid[AcrReload__ReloadSrvReply[R]]], bool], caller: Pid[AcrReload__ReloadSrvReply[R]], deadline: int) -> str:
    sup.trap_exit(True)
    sup.link(srv)
    me: Pid[AcrReload__ReloadSrvReply[R]] = self()
    tag: Pid[str] = self()
    sent = xa_try((lambda : request(me)))
    answer = (
        (
            lambda __xar_msg:
                (
                    None
                    if (__xar_msg is None)
                    else (
                        lambda __xar_m:
                            (
                                (lambda p: None)(head(tail(__xar_m)))
                                if ((is_pair(__xar_m) and al_equal(head(__xar_m), sym("exit")) and (is_pair(tail(__xar_m)) and True and (is_pair(tail(tail(__xar_m))) and True and (tail(tail(tail(__xar_m))) is None)))) and (lambda p: al_equal(p, srv))(head(tail(__xar_m))))
                                else (lambda message: message)(__xar_m)
                            )
                    )(__xar_msg[1])
                )
        )(recv_timeout(acr_reload__remaining_ms(deadline)))
        if (vecp(sent) and al_eq(al_at(sent, 0), sym("ok")))
        else AcrReload__SrvCallFailed(0, ("reload: request not deliverable: " + acr_reload__try_err_str(sent)))
    )
    sup.unlink(srv)
    send(caller, AcrReload__SrvRpcDone(tag, answer))
    return sym("done")

# Drain stale proxy completions without mistaking one for this operation or resetting its timer.
# local
# !caps: (!io !actors)
def acr_reload__srv_await_rpc[R](proxy: Pid[str], deadline: int) -> AcrReload__ReloadSrvReply[R] | None:
    __xar_msg = recv_timeout(acr_reload__remaining_ms(deadline))  # recv-match
    if __xar_msg is None:
        return None
    else:
        __xar_m = __xar_msg[1]
        match __xar_m:
            case AcrReload__SrvRpcDone(p, answer):
                if al_equal(p, proxy):
                    return answer
                elif al_num_eq(acr_reload__remaining_ms(deadline), 0):
                    return None
                else:
                    return acr_reload__srv_await_rpc(proxy, deadline)

# Use a small bounded grace for scheduling the proxy's final reply.
# local
# !caps: (!io !actors !try)
def acr_reload__srv_rpc[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], request: Callable[[Pid[AcrReload__ReloadSrvReply[R]]], bool], deadline: int) -> AcrReload__ReloadSrvReply[R] | None:
    me: Pid[AcrReload__ReloadSrvReply[R]] = self()
    proxy: Pid[str] = spawn((lambda : acr_reload__srv_rpc_proxy(srv, request, me, deadline)), None)
    return acr_reload__srv_await_rpc(proxy, al_wrap((deadline + 100000000)))

# Return the failure reason (including queue overflow) rather than conflating errors with nil. A zero
# timeout can never observe a reply, so it fails at once without sending (no unobserved state change).
# !caps: (!io !actors !try)
def acr_reload__reload_call_result[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], req: Q, timeout_ms: int) -> res.Result[R, str]:
    if (timeout_ms < 0):
        return res.err("reload: call timeout must be non-negative")
    elif al_num_eq(timeout_ms, 0):
        return res.err("reload: call timed out (zero timeout; request not sent)")
    else:
        reply = acr_reload__srv_rpc(srv, (lambda from_: send(srv, AcrReload__SrvCall(0, from_, req))), acr_reload__deadline_in(acr_reload__bounded_ms(timeout_ms, 0)))
        err = "reload: call timed out or server unavailable"
        if (reply is None):
            return res.err(err)
        else:
            match reply:
                case AcrReload__SrvCallReply(_, val):
                    return res.ok(val)
                case AcrReload__SrvCallFailed(_, reason):
                    return res.err(reason)
                case _:
                    return res.err(err)

# Preserve the optional-value call API, rejecting negative timeouts without sending anything.
# !caps: (!io !actors !try)
def acr_reload__reload_call[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], req: Q, timeout_ms: int) -> R | None:
    __xar_m = acr_reload__reload_call_result(srv, req, timeout_ms)
    if False:
        return val
    else:
        return None

# Fire-and-forget casts acknowledge mailbox delivery, not successful application or buffering.
# !caps: !actors
def acr_reload__reload_cast[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], msg: K) -> bool:
    return send(srv, AcrReload__SrvCast(msg))

# Use the deadline computed before enqueue for both the server and its caller.
# local
# !caps: (!io !actors !try)
def acr_reload__request_upgrade[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], vsn: str, extra: X, timeout_ms: int, canary: int, owner: Pid[str] | None, down: bool) -> res.Result[str, str]:
    deadline = acr_reload__deadline_in(acr_reload__bounded_ms(timeout_ms, 5000))
    window = acr_reload__bounded_ms(canary, 0)
    reply = acr_reload__srv_rpc(srv, (lambda from_: send(srv, AcrReload__SrvUpgrade(0, from_, vsn, extra, deadline, window, owner, down))), al_wrap((deadline + 100000000)))
    err = "reload: upgrade reply timed out or server unavailable"
    if (reply is None):
        return res.err(err)
    else:
        match reply:
            case AcrReload__SrvUpgradeReply(_, outcome):
                return outcome
            case _:
                return res.err(err)

# Migrate and health-check under one caller deadline, optionally protecting canary writes.
# !caps: (!io !actors !try)
def acr_reload__reload_upgrade[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], vsn: str, extra: X, timeout_ms: int, canary_ms: int) -> res.Result[str, str]:
    return acr_reload__request_upgrade(srv, vsn, extra, timeout_ms, canary_ms, None, None)

# Explicit downgrade deliberately runs the target code-change, unlike snapshot restoration.
# !caps: (!io !actors !try)
def acr_reload__reload_downgrade[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], vsn: str, extra: X, timeout_ms: int) -> res.Result[str, str]:
    return acr_reload__request_upgrade(srv, vsn, extra, timeout_ms, 0, None, True)

# Reserve or suspend only while this request's deadline and requested lease are still live.
# local
# !caps: (!io !actors !try)
def acr_reload__request_suspend[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], timeout_ms: int, lease_ms: int, owner: Pid[str] | None, hold: bool) -> bool:
    deadline = acr_reload__deadline_in(acr_reload__bounded_ms(timeout_ms, 5000))
    lease = acr_reload__deadline_in(lease_ms)
    reply = acr_reload__srv_rpc(srv, (lambda from_: send(srv, AcrReload__SrvSuspend(0, from_, deadline, lease, owner, hold))), deadline)
    if (reply is None):
        return None
    else:
        match reply:
            case AcrReload__SrvBoolReply(_, ok):
                return ok
            case _:
                return None

# Buffer business traffic until explicitly resumed or the positive suspend lease elapses.
# !caps: (!io !actors !try)
def acr_reload__reload_suspend_lease[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], timeout_ms: int, lease_ms: int) -> bool:
    return (
        acr_reload__request_suspend(srv, timeout_ms, acr_reload__bounded_ms(lease_ms, 30000), None, True)
        if (lease_ms > 0)
        else None
    )

# Default suspension leases expire after 30 seconds; an abandoned controller cannot wedge the server.
# !caps: (!io !actors !try)
def acr_reload__reload_suspend[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], timeout_ms: int) -> bool:
    return acr_reload__reload_suspend_lease(srv, timeout_ms, 30000)

# End a reservation only for its owner and never release an unrestored abort snapshot.
# local
# !caps: (!io !actors !try)
def acr_reload__request_resume[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], timeout_ms: int, owner: Pid[str] | None, commit: bool) -> bool:
    reply = acr_reload__srv_rpc(srv, (lambda from_: send(srv, AcrReload__SrvResume(0, from_, owner, commit))), acr_reload__deadline_in(acr_reload__bounded_ms(timeout_ms, 5000)))
    if (reply is None):
        return None
    else:
        match reply:
            case AcrReload__SrvBoolReply(_, ok):
                return ok
            case _:
                return None

# Resume pending work in FIFO order without waiting for handlers to finish.
# !caps: (!io !actors !try)
def acr_reload__reload_resume[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], timeout_ms: int) -> bool:
    return acr_reload__request_resume(srv, timeout_ms, None, None)

# Query committed live status, or return nil if the server does not respond.
# !caps: (!io !actors !try)
def acr_reload__reload_status[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], timeout_ms: int) -> AcrReload__ReloadStatus | None:
    reply = acr_reload__srv_rpc(srv, (lambda from_: send(srv, AcrReload__SrvGetStatus(0, from_))), acr_reload__deadline_in(acr_reload__bounded_ms(timeout_ms, 5000)))
    if (reply is None):
        return None
    else:
        match reply:
            case AcrReload__SrvStatusReply(_, st):
                return st
            case _:
                return None

# Stop at the next FIFO control opportunity, even when business traffic is suspended.
# !caps: (!io !actors !try)
def acr_reload__reload_server_stop[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], timeout_ms: int) -> bool:
    reply = acr_reload__srv_rpc(srv, (lambda from_: send(srv, AcrReload__SrvStop(0, from_))), acr_reload__deadline_in(acr_reload__bounded_ms(timeout_ms, 5000)))
    if (reply is None):
        return None
    else:
        match reply:
            case AcrReload__SrvStopped(_):
                return True
            case _:
                return None

# Kill servers started by a fleet start that failed part-way, so no orphan keeps running.
# local
# !caps: !actors
def acr_reload__fleet_kill_all[S, Q, R, K, X](srvs: list[AcrReload__ReloadSrvPid[S, Q, R, K, X]]) -> bool:
    if (srvs is None):
        return True
    else:
        sup.exit_actor(head(srvs), sym("kill"))
        return acr_reload__fleet_kill_all(tail(srvs))

# Spawn n hot-upgradeable worker actors initialized at init-vsn; on a failure, the servers already
# started are killed before the error is returned.
# local
# !caps: (!io !actors !try)
def acr_reload__fleet_start_loop[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], init_vsn: str, init_state: S, rem: int, acc: list[AcrReload__ReloadSrvPid[S, Q, R, K, X]]) -> res.Result[list[AcrReload__ReloadSrvPid[S, Q, R, K, X]], str]:
    if (rem <= 0):
        return res.ok(reverse(acc))
    else:
        __xar_m = acr_reload__reload_server_start(reg, init_vsn, init_state)
        if False:
            acr_reload__fleet_kill_all(acc)
            return res.err(e)
        elif False:
            return acr_reload__fleet_start_loop(reg, init_vsn, init_state, al_wrap((rem - 1)), cons(srv, acc))
        else:
            return None

# Start a managed fleet of count hot-upgradeable worker actors on init-vsn (all or none).
# !caps: (!io !actors !try)
def acr_reload__reload_fleet_start[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], init_vsn: str, init_state: S, count: int) -> res.Result[list[AcrReload__ReloadSrvPid[S, Q, R, K, X]], str]:
    if (count <= 0):
        return res.err("reload-fleet-start: count must be positive")
    else:
        return acr_reload__fleet_start_loop(reg, init_vsn, init_state, count, None)

# Stop all worker actors in a fleet.
# !caps: (!io !actors !try)
def acr_reload__reload_fleet_stop[S, Q, R, K, X](workers: list[AcrReload__ReloadSrvPid[S, Q, R, K, X]], timeout_ms: int) -> bool:
    if (workers is None):
        return True
    else:
        acr_reload__reload_server_stop(head(workers), timeout_ms)
        return acr_reload__reload_fleet_stop(tail(workers), timeout_ms)

# Pair each worker with its rollout state, preserving input order in the final report.
@dataclass(frozen=True)
class AcrReload__FleetItem(Generic[S, Q, R, K, X]):
    worker: AcrReload__ReloadSrvPid[S, Q, R, K, X]
    reserved: bool
    upgrade: str
    error: str

# True when some pid occurs twice in the worker list.
# local
def acr_reload__fleet_dup_p[S, Q, R, K, X](workers: list[AcrReload__ReloadSrvPid[S, Q, R, K, X]]) -> bool:
    if (workers is None):
        return None
    elif al_truthy(member(head(workers), tail(workers))):
        return True
    else:
        return acr_reload__fleet_dup_p(tail(workers))

# Reserve and query every worker before starting migration; nil status is a failure, not a skip.
# local
# !caps: (!io !actors !try)
def acr_reload__fleet_reserve[S, Q, R, K, X](workers: list[AcrReload__ReloadSrvPid[S, Q, R, K, X]], owner: Pid[str], timeout: int, lease_ms: int, probe_first: bool, blocked: bool, rev: list[AcrReload__FleetItem[S, Q, R, K, X]]) -> list[AcrReload__FleetItem[S, Q, R, K, X]]:
    if (workers is None):
        return reverse(rev)
    else:
        w = head(workers)
        status = (None if al_truthy(blocked) else acr_reload__reload_status(w, timeout))
        reserved = (
            acr_reload__request_suspend(w, timeout, lease_ms, owner, al_bool((not al_truthy(probe_first))))
            if (not (status is None))
            else None
        )
        err = ("" if al_truthy(blocked) else ("worker status unavailable" if (status is None) else ("worker reservation failed" if (not al_truthy(reserved)) else "")))
        row = acr_reload__make_fleetitem(w, reserved, sym("not-attempted"), err)
        return acr_reload__fleet_reserve(tail(workers), owner, timeout, lease_ms, None, (blocked if al_truthy(blocked) else al_bool((not al_truthy(reserved)))), cons(row, rev))

# Find the first failed phase, retaining other workers' independent outcomes in the report.
# local
def acr_reload__fleet_first_error[S, Q, R, K, X](items: list[AcrReload__FleetItem[S, Q, R, K, X]]) -> str:
    if (items is None):
        return ""
    elif (not al_equal(acr_reload__fleetitem_error(head(items)), "")):
        return acr_reload__fleetitem_error(head(items))
    else:
        return acr_reload__fleet_first_error(tail(items))

# Catch probe exceptions and verify the canary still serves the new version after the probe.
# local
# !caps: (!io !actors !try)
def acr_reload__fleet_probe[S, Q, R, K, X](w: AcrReload__ReloadSrvPid[S, Q, R, K, X], target: str, timeout: int, probe: Callable[[AcrReload__ReloadSrvPid[S, Q, R, K, X]], res.Result[bool, str]] | None) -> str:
    err = (
        ""
        if (probe is None)
        else (
            lambda tr:
                (
                    (lambda __xar_m: (("" if al_truthy(ok) else "canary probe returned false") if False else (e if False else None)))(al_at(tr, 1))
                    if al_eq(al_at(tr, 0), sym("ok"))
                    else acr_reload__try_err_str(tr)
                )
        )(xa_try((lambda : probe(w))))
    )
    if (not al_equal(err, "")):
        return err
    else:
        status = acr_reload__reload_status(w, timeout)
        if (status is None):
            return "canary status unavailable"
        elif (not al_eq(target, acr_reload__reloadstatus_version(status))):
            return "canary rolled back"
        else:
            return ""

# Upgrade held workers; only the first canary is allowed to serve traffic before the decision.
# local
# !caps: (!io !actors !try)
def acr_reload__fleet_migrate[S, Q, R, K, X](items: list[AcrReload__FleetItem[S, Q, R, K, X]], owner: Pid[str], target: str, extra: X, timeout: int, lease_ms: int, canary_ms: int, probe_first: bool, probe: Callable[[AcrReload__ReloadSrvPid[S, Q, R, K, X]], res.Result[bool, str]] | None, rev: list[AcrReload__FleetItem[S, Q, R, K, X]]) -> list[AcrReload__FleetItem[S, Q, R, K, X]]:
    if (items is None):
        return reverse(rev)
    else:
        row = head(items)
        w = acr_reload__fleetitem_worker(row)
        __xar_m = acr_reload__request_upgrade(w, target, extra, timeout, canary_ms, owner, None)
        if False:
            return append(reverse(cons(acr_reload__make_fleetitem(w, True, sym("failed"), e), rev)), tail(items))
        elif False:
            probe_err = (acr_reload__fleet_probe(w, target, timeout, probe) if al_truthy(probe_first) else "")
            err = (
                "canary could not be held"
                if (al_truthy(probe_first) and
                    (not al_truthy(acr_reload__request_suspend(w, timeout, lease_ms, owner, True))) and
                    al_equal(probe_err, ""))
                else probe_err
            )
            next = acr_reload__make_fleetitem(w, True, sym("upgraded"), err)
            if al_equal(err, ""):
                return acr_reload__fleet_migrate(tail(items), owner, target, extra, timeout, lease_ms, canary_ms, None, probe, cons(next, rev))
            else:
                return append(reverse(cons(next, rev)), tail(items))
        else:
            return None

# Ensure the held worker still belongs to this transaction when checking its version.
# local
# !caps: (!io !actors !try)
def acr_reload__request_fleet_status[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], owner: Pid[str], timeout: int) -> AcrReload__ReloadStatus | None:
    reply = acr_reload__srv_rpc(srv, (lambda from_: send(srv, AcrReload__SrvGetFleetStatus(0, from_, owner))), acr_reload__deadline_in(timeout))
    if (reply is None):
        return None
    else:
        match reply:
            case AcrReload__SrvStatusReply(_, st):
                return st
            case _:
                return None

# Check every held worker and reject missing status or uncommitted versions before publication.
# local
# !caps: (!io !actors !try)
def acr_reload__fleet_ready[S, Q, R, K, X](items: list[AcrReload__FleetItem[S, Q, R, K, X]], owner: Pid[str], target: str, timeout: int, rev: list[AcrReload__FleetItem[S, Q, R, K, X]]) -> list[AcrReload__FleetItem[S, Q, R, K, X]]:
    if (items is None):
        return reverse(rev)
    else:
        row = head(items)
        w = acr_reload__fleetitem_worker(row)
        st = acr_reload__request_fleet_status(w, owner, timeout)
        err = ("worker status unavailable before commit" if (st is None) else ("worker lost its suspension before commit" if (not al_truthy(acr_reload__reloadstatus_suspended(st))) else ("worker did not retain staged target version" if ((not al_eq(acr_reload__reloadstatus_version(st), target)) or
            (not al_truthy(acr_reload__reloadstatus_canary_active(st)))) else "")))
        return acr_reload__fleet_ready(tail(items), owner, target, timeout, cons(acr_reload__make_fleetitem(w, True, acr_reload__fleetitem_upgrade(row), err), rev))

# Ask the worker to restore its own saved entry and state, and distinguish failure from no-op.
# local
# !caps: (!io !actors !try)
def acr_reload__request_restore[S, Q, R, K, X](srv: AcrReload__ReloadSrvPid[S, Q, R, K, X], owner: Pid[str], timeout: int) -> str:
    reply = acr_reload__srv_rpc(srv, (lambda from_: send(srv, AcrReload__SrvRestoreSnapshot(0, from_, owner))), acr_reload__deadline_in(timeout))
    if (reply is None):
        return sym("restore-failed")
    else:
        match reply:
            case AcrReload__SrvRestored(_, outcome):
                return outcome
            case _:
                return sym("restore-failed")

# Verify restore and resume independently, and report unavailable versions explicitly as nil.
# local
# !caps: (!io !actors !try)
def acr_reload__fleet_finish[S, Q, R, K, X](items: list[AcrReload__FleetItem[S, Q, R, K, X]], owner: Pid[str], timeout: int, decision: str, rev: list[AcrReload__FleetWorkerOutcome]) -> list[AcrReload__FleetWorkerOutcome]:
    if (items is None):
        return reverse(rev)
    else:
        row = head(items)
        w = acr_reload__fleetitem_worker(row)
        reserved = acr_reload__fleetitem_reserved(row)
        rollback = (
            acr_reload__request_restore(w, owner, timeout)
            if (al_truthy(reserved) and al_eq(decision, sym("aborted")))
            else sym("not-requested")
        )
        status = acr_reload__reload_status(w, timeout)
        version = (None if (status is None) else acr_reload__reloadstatus_version(status))
        resumed = (sym("not-requested") if (not al_truthy(reserved)) else (sym("deferred-to-lease") if al_eq(decision, sym("unknown")) else (sym("resumed") if al_truthy(acr_reload__request_resume(w, timeout, owner, al_eq(decision, sym("committed")))) else sym("resume-failed"))))
        outcome = acr_reload__make_fleetworkeroutcome(
            version,
            acr_reload__fleetitem_upgrade(row),
            rollback,
            resumed,
            acr_reload__fleetitem_error(row)
        )
        return acr_reload__fleet_finish(tail(items), owner, timeout, decision, cons(outcome, rev))

# Count only explicit phase acknowledgements and mark unconfirmed cleanup in the report.
# local
def acr_reload__fleet_summary(rows: list[AcrReload__FleetWorkerOutcome], ups: int, backs: int, clean: bool) -> tuple[int, int, bool]:
    if (rows is None):
        return (ups, backs, clean)
    else:
        row = head(rows)
        rb = acr_reload__fleetworkeroutcome_rollback(row)
        resume = acr_reload__fleetworkeroutcome_resume(row)
        return acr_reload__fleet_summary(tail(rows), al_wrap((ups + (1 if al_eq(acr_reload__fleetworkeroutcome_upgrade(row), sym("upgraded")) else 0))), al_wrap((backs + (1 if (al_eq(rb, sym("restored")) or al_eq(rb, sym("already-restored"))) else 0))), (
            (
                al_bool((not al_eq(rb, sym("restore-failed")))) and
                (
                    al_bool((not al_eq(resume, sym("resume-failed")))) and
                    al_bool((not (acr_reload__fleetworkeroutcome_version(row) is None)))
                )
            )
            if al_truthy(clean)
            else None
        ))

# Roll out atomically or canary-first. The fleet canary protects writes through the decision;
# once committed, individual workers do not roll back independently. Invalid requests return Err.
# Attempted rollouts return a report in input order. Committed and completed differ if registry
# publication succeeded but a worker's resume could not be confirmed.
# !caps: (!io !actors !try)
def acr_reload__reload_fleet_upgrade[S, Q, R, K, X](reg: AcrReload__ReloadRegPid[S, Q, R, K, X], workers: list[AcrReload__ReloadSrvPid[S, Q, R, K, X]], target: str, extra: X, strategy: str, timeout_ms: int, canary_ms: int, probe: Callable[[AcrReload__ReloadSrvPid[S, Q, R, K, X]], res.Result[bool, str]] | None) -> res.Result[AcrReload__FleetUpgradeReport, str]:
    if (workers is None):
        return res.err("reload-fleet-upgrade: empty worker fleet")
    elif (not (al_eq(strategy, sym("atomic")) or al_eq(strategy, sym("canary")))):
        return res.err("reload-fleet-upgrade: unknown strategy")
    elif al_truthy(acr_reload__fleet_dup_p(workers)):
        return res.err("reload-fleet-upgrade: duplicate worker pid")
    else:
        owner: Pid[str] = spawn((lambda : sym("fleet-token")), None)
        timeout = (5000 if (timeout_ms <= 0) else acr_reload__bounded_ms(timeout_ms, 5000))
        lease_ms = acr_reload__bounded_ms((30000 + ((8 + (10 * al_len(workers))) * timeout)), 86400000)
        canary = al_eq(strategy, sym("canary"))
        old = acr_reload__reload_current_version(reg)
        reserved = acr_reload__fleet_reserve(workers, owner, timeout, lease_ms, canary, None, None)
        migrated = (
            acr_reload__fleet_migrate(reserved, owner, target, extra, timeout, lease_ms, canary_ms, canary, probe, None)
            if al_equal(acr_reload__fleet_first_error(reserved), "")
            else reserved
        )
        ready = (
            acr_reload__fleet_ready(migrated, owner, target, timeout, None)
            if al_equal(acr_reload__fleet_first_error(migrated), "")
            else migrated
        )
        reason = acr_reload__fleet_first_error(ready)
        decision = (
            acr_reload__reg_commit_fleet(reg, owner, target, timeout)
            if al_equal(reason, "")
            else sym("aborted")
        )
        committed = al_eq(decision, sym("committed"))
        rows = acr_reload__fleet_finish(ready, owner, timeout, decision, None)
        up, back, clean = acr_reload__fleet_summary(rows, 0, 0, True)
        err = (reason if (not al_equal(reason, "")) else ("registry decision unconfirmed; cleanup deferred to lease" if al_eq(decision, sym("unknown")) else ("registry rejected commit" if (not al_truthy(committed)) else ("worker cleanup unconfirmed" if (not al_truthy(clean)) else ""))))
        if (al_truthy(committed) and al_truthy(clean)):
            otp.gen_cast(reg, AcrReload__RegForgetFleet(owner))
        acr_reload__reg_record_audit(reg, (sym("fleet-upgrade") if al_truthy(committed) else sym("fleet-abort")), old, target, (sym("ok") if al_truthy(committed) else sym("aborted")), (err + "; restored=" + str(back)))
        return res.ok(
            acr_reload__make_fleetupgradereport(
                strategy,
                target,
                up,
                back,
                committed,
                (clean if al_truthy(committed) else None),
                err,
                rows
            )
        )

