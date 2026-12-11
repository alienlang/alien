# [Alien pure view (python) | 119 fns, 4 structs | 11 effectful]
from __future__ import annotations
from dataclasses import dataclass
from typing import Annotated, Any
def map_put(m, k, v): return {**m, k: v}
def cons(a, b): return (a, b)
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
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls_msg

# export: number-to-string, tlsrecord, tlsmeta, make-tlsmeta, tlsmeta-update-owed, tlsmeta-cipher, tlsmeta-alpn, tlsmeta-peer-cert, tlsclientcfg, make-tlsclientcfg, tlsclientcfg-sni, tlsclientcfg-pin, tlsclientcfg-ca-pem, tlsclientcfg-require-ca, tlsclientcfg-ciphers, tlsclientcfg-alpn, tlsclientcfg-cert-chain, tlsclientcfg-key, tlsclientcfg-key-kind, tlsclientcfg-groups, tlsclientcfg-insecure, tlsclientcfg-with-insecure, tlshello, tlshandshake, tls-header, tls-plain-record, tls-write-record, tls-seq-ok, tls-seq-next, tls-seq-zero, tls-nonce, tls-deadline, tls-ms-left, tls-record-header-ok, tls-read-record, tls-strip-inner, tls-dummy-ccs, tls-hs-type-ok, tls-chunk-end, tls-abort, tls-alpn-csv-ok, tls-alpn-csv, tls-alpn-wire, tls-alpn-parse, tls-alpn-select, tls-build-client-hello, tls-build-server-hello, tls-build-server-hello-psk, tls-ext-at, tls-id-offered, i64-member, tls-parse-client-hello, tls-ch-psk-info, tls-key-scheme, tls-hrr-random, tls-build-hrr, tls-parse-server-hello, tls-parse-server-hello-psk, be-words, tls-negotiation-self-check, tls-cert-msg-self-check, tls-build-ee, tls-build-cert, tls-build-cert-request, tls-build-finished, tls-ee-cache, tls-ee-cache-get, tls-client-cfg, tls-opt-ms, tls-client-suites, tls-server-suite, tls-client-identity, tls-cv-context, tls-ee-alpn, tls-parse-cert-request, tls-finished-ok, tls-opt-flag, tls-empty-cert-msg, tls-max-client-chain, tls-max-peer-chain, tls-ticket-ok, tls-ph-split, httpsworkermsg, tlshttpsreapermsg, acr-https-accept-loop, httpacc, httpacc-total, httpacc-want, http-acc-new, http-acc-bytes, tlshttpreq, tlshttpresp, http-acc-push, call-http-handler, build-http-resp, find-http-body-start, parse-http-content-length, https-wire-atom-p, https-self-check, https-host-header, tlsposths, tls-group-x25519, tls-group-hybrid, tls-groups-opt, tls-kem-client-share, tls-kem-server-encaps, tls-kem-client-decaps, tls-record-limit, tls-seq-count, tls-kex-self-check, tls-client-trust-ok, tls-system-ca-pem, tls-hello-share, tls-group-with-share, tls-group-supported, tls-client-groups-default, tls-sigalgs-wire, tls-key-kind-opt

import acr_net

import acr_tls_crypto

import acr_tls_asn1

import acr_tls_psk

import result as res

import crypto_mlkem as kem

# Format a decimal length or HTTP status on the wire.
def acr_tls_msg__number_to_string(n: int) -> str:
    return str(n)

# Record tuple preserves the exact transmitted header for AEAD additional data.
type AcrTlsMsg__TLSRecord = tuple[int, str, str]

# Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865, 4866 or
# 4867), the ALPN protocol ("" for none) and the authenticated peer leaf DER ("" when none was sent).
@dataclass(frozen=True)
class AcrTlsMsg__TLSMeta:
    update_owed: bool
    cipher: int
    alpn: str
    peer_cert: str

# Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
# suites in preference order, offered ALPN protocols, the optional mTLS chain and signing key, the key
# exchange groups to offer shares for (preference order), and the explicit unauthenticated opt-in.
@dataclass(frozen=True)
class AcrTlsMsg__TLSClientCfg:
    sni: str
    pin: str
    ca_pem: str
    require_ca: bool
    ciphers: list[int]
    alpn: list[str]
    cert_chain: list[str]
    key: str
    key_kind: str
    groups: list[int]
    insecure: bool

# Parsed ClientHello: X25519 share ("" when absent), legacy session ID, supported offered suites in
# client order, offered ALPN protocols, the raw signature_algorithms extension, the X25519MLKEM768 share
# ("" when absent) and the supported_groups vector.
type AcrTlsMsg__TLSHello = tuple[str, str, list[int], list[str], str, str, str]

# One reassembled handshake message, unconsumed data, and the next record sequence number.
type AcrTlsMsg__TLSHandshake = tuple[str, str, Word64]

# Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1.
type AcrTlsMsg__TLSPostHs = tuple[list[str], list[str], int, int]

# Build one record header, shared by framing and AEAD.
def acr_tls_msg__tls_header(ct: int, n: int) -> str:
    return (bytes_byte(ct) + bytes_byte(3) + bytes_byte(3) + bytes_u16_be(n))

# Frame a nonempty TLSPlaintext record, or return nil if its length is out of range.
def acr_tls_msg__tls_plain_record(ct: int, body: str) -> str | None:
    n = al_len(body)
    if ((n > 0) and (n <= 16384)):
        return (acr_tls_msg__tls_header(ct, n) + body)
    else:
        return None

# Write a bounded nonempty TLSPlaintext record.
# !caps: !io
def acr_tls_msg__tls_write_record(fd: int, ct: int, body: str) -> int | None:
    wire = acr_tls_msg__tls_plain_record(ct, body)
    if (wire is None):
        return None
    else:
        return acr_tcp_write(fd, wire, 10000)

# Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping.
def acr_tls_msg__tls_seq_ok(seq: Word64) -> bool:
    return al_bool((not (al_num_eq(word64_hi(seq), 4294967295) and al_num_eq(word64_lo(seq), 4294967295))))

# Advance one record after checking the sequence is not exhausted.
def acr_tls_msg__tls_seq_next(seq: Word64) -> Word64:
    return word64_add(seq, make_word64(0, 1))

# The first record at each encryption level uses the all-zero sequence number.
def acr_tls_msg__tls_seq_zero() -> Word64:
    return make_word64(0, 0)

# XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
def acr_tls_msg__tls_nonce(iv: str, seq: Word64) -> str:
    return bytes_xor(iv, (bytes_u32(0) + word64_be(seq)))

# Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day).
# !caps: !io
def acr_tls_msg__tls_deadline(timeout_ms: int) -> int:
    if (timeout_ms < 0):
        return -1
    else:
        return al_wrap((sys_time_ns() + al_wrap(((86400000 if (timeout_ms > 86400000) else timeout_ms) * 1000000))))

# Milliseconds left before deadline for one socket wait: -1 forever, 0 once expired (a non-blocking
# attempt that only consumes bytes already received), otherwise at least 1.
# !caps: !io
def acr_tls_msg__tls_ms_left(deadline: int) -> int:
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
def acr_tls_msg__tcp_read_exact_loop(fd: int, remaining: int, deadline: int, acc: list[str]) -> str | None:
    if (remaining <= 0):
        return bytes_concat(reverse(acc))
    else:
        chunk = acr_tcp_read(fd, remaining, acr_tls_msg__tls_ms_left(deadline))
        if ((chunk is None) or al_equal(chunk, "")):
            return None
        else:
            return acr_tls_msg__tcp_read_exact_loop(fd, al_wrap((remaining - al_len(chunk))), deadline, cons(chunk, acc))

# Check the framing bounds before allocating or reading an untrusted record body.
def acr_tls_msg__tls_record_header_ok(hdr: str) -> bool:
    if (not al_num_eq(al_len(hdr), 5)):
        return None
    else:
        ct = al_at(hdr, 0)
        n = u16_be_at(hdr, 3)
        if al_num_eq(ct, 20):
            return al_bool(al_num_eq(n, 1))
        elif al_num_eq(ct, 21):
            return al_bool(al_num_eq(n, 2))
        elif al_num_eq(ct, 22):
            return (al_bool((n > 0)) and al_bool((n <= 16384)))
        elif al_num_eq(ct, 23):
            return (al_bool(al_num_eq(u16_be_at(hdr, 1), 771)) and (al_bool((n >= 17)) and al_bool((n <= 16640))))
        else:
            return None

# Read exactly one bounded record before deadline, retaining the original five header bytes.
# !caps: !io
def acr_tls_msg__tls_read_record(fd: int, deadline: int) -> AcrTlsMsg__TLSRecord | None:
    hdr = acr_tls_msg__tcp_read_exact_loop(fd, 5, deadline, None)
    if ((hdr is None) or (not al_truthy(acr_tls_msg__tls_record_header_ok(hdr)))):
        return None
    else:
        body = acr_tls_msg__tcp_read_exact_loop(fd, u16_be_at(hdr, 3), deadline, None)
        if (body is None):
            return None
        else:
            return [al_at(hdr, 0), hdr, body]

# Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid.
def acr_tls_msg__tls_strip_inner(inner: str, i: int) -> tuple[int, str] | None:
    if (i < 0):
        return None
    else:
        ct = al_at(inner, i)
        if al_num_eq(ct, 0):
            return acr_tls_msg__tls_strip_inner(inner, al_wrap((i - 1)))
        elif ((i > 16384) or ((not al_num_eq(ct, 23)) and al_num_eq(i, 0))):
            return None
        elif (al_num_eq(ct, 21) or al_num_eq(ct, 22) or al_num_eq(ct, 23)):
            return cons(ct, al_sub(inner, 0, i))
        else:
            return None

# Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
def acr_tls_msg__tls_dummy_ccs(rec: AcrTlsMsg__TLSRecord) -> bool:
    return (al_bool(al_num_eq(al_at(rec, 0), 20)) and al_bool(al_num_eq(al_at(al_at(rec, 2), 0), 1)))

# Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11).
def acr_tls_msg__tls_hs_type_ok(got: int, want: int) -> bool:
    return (
        al_bool(al_num_eq(got, want)) or
        (
            al_bool(al_num_eq(want, 1311)) and
            (al_bool(al_num_eq(got, 13)) or al_bool(al_num_eq(got, 11)))
        )
    )

# Bound an outgoing record to at most 16 KiB of source bytes.
def acr_tls_msg__tls_chunk_end(data: str, off: int) -> int:
    end = al_wrap((off + 16384))
    if (end < al_len(data)):
        return end
    else:
        return al_len(data)

# Close an unsuccessful handshake exactly once and return failure to its owner.
# !caps: !io
def acr_tls_msg__tls_abort[R](fd: int) -> R | None:
    acr_tcp_close(fd)
    return None

# Encode u16 identifiers in order.
# local
def acr_tls_msg__tls_u16_list(ids: list[int], acc: list[str]) -> str:
    if (ids is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls_msg__tls_u16_list(tail(ids), cons(bytes_u16_be(head(ids)), acc))

# A comma-separated ALPN option is "" (no ALPN) or names of 1..255 bytes with no empty entries.
def acr_tls_msg__tls_alpn_csv_ok(s: str, off: int) -> bool:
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
                                        (True if (comma < 0) else acr_tls_msg__tls_alpn_csv_ok(s, al_wrap((comma + 1))))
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
def acr_tls_msg__tls_alpn_csv(s: str, off: int, acc: list[str]) -> list[str]:
    if al_num_eq(al_len(s), 0):
        return None
    else:
        comma = bytes_find_byte(s, off, 44)
        if (comma < 0):
            return reverse(cons(al_sub(s, off, al_len(s)), acc))
        else:
            return acr_tls_msg__tls_alpn_csv(s, al_wrap((comma + 1)), cons(al_sub(s, off, comma), acc))

# RFC 7301 ProtocolNameList body: each name as a u8 length and its bytes.
def acr_tls_msg__tls_alpn_wire(names: list[str], acc: list[str]) -> str:
    if (names is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls_msg__tls_alpn_wire(tail(names), cons((bytes_byte(al_len(head(names))) + head(names)), acc))

# The application_layer_protocol_negotiation extension (type 16) for names, or "" when names is empty.
# local
def acr_tls_msg__tls_alpn_ext(names: list[str]) -> str:
    if (names is None):
        return ""
    else:
        body = acr_tls_msg__tls_alpn_wire(names, None)
        return (bytes_u16_be(16) + bytes_u16_be(al_wrap((2 + al_len(body)))) + bytes_u16_be(al_len(body)) + body)

# Decode ProtocolNameList entries in s[off..end); nil when a name is empty or overruns the vector.
# local
def acr_tls_msg__tls_alpn_names(s: str, off: int, end: int, acc: list[str]) -> list[str] | None:
    if al_num_eq(off, end):
        return reverse(acc)
    else:
        n = al_at(s, off)
        next = al_wrap((al_wrap((off + 1)) + n))
        if (al_num_eq(n, 0) or (next > end)):
            return None
        else:
            return acr_tls_msg__tls_alpn_names(s, next, end, cons(al_sub(s, al_wrap((off + 1)), next), acc))

# Decode an ALPN extension body: a u16-length vector covering the body with at least one name, else nil.
def acr_tls_msg__tls_alpn_parse(body: str) -> list[str] | None:
    n = al_len(body)
    if ((n < 3) or (not al_num_eq(u16_be_at(body, 0), al_wrap((n - 2))))):
        return None
    else:
        return acr_tls_msg__tls_alpn_names(body, 2, n, None)

# Exact string membership.
# local
def acr_tls_msg__str_member(x: str, xs: list[str]) -> bool:
    return (
        (True if al_equal(x, head(xs)) else acr_tls_msg__str_member(x, tail(xs)))
        if (not (xs is None))
        else None
    )

# RFC 7301 server selection: the first server protocol the client also offered, else "".
def acr_tls_msg__tls_alpn_select(server: list[str], client: list[str]) -> str:
    if (server is None):
        return ""
    elif al_truthy(acr_tls_msg__str_member(head(server), client)):
        return head(server)
    else:
        return acr_tls_msg__tls_alpn_select(tail(server), client)

# KeyShareEntry vector body for (group . key_exchange) shares in order.
# local
def acr_tls_msg__tls_share_entries(shares: list[tuple[int, str]], acc: list[str]) -> str:
    if (shares is None):
        return bytes_concat(reverse(acc))
    else:
        e = head(shares)
        return acr_tls_msg__tls_share_entries(tail(shares), cons((bytes_u16_be(head(e)) + bytes_u16_be(al_len(tail(e))) + tail(e)), acc))

# Group identifiers of shares, in order.
# local
def acr_tls_msg__tls_share_groups(shares: list[tuple[int, str]], acc: list[int]) -> list[int]:
    if (shares is None):
        return reverse(acc)
    else:
        return acr_tls_msg__tls_share_groups(tail(shares), cons(head(head(shares)), acc))

# Build ClientHello offering ciphers in preference order, one key share per offered group (supported_groups
# lists exactly those groups, so a server never needs a retry) and ALPN names, omitting RFC 6066 SNI for
# empty or IP-literal hosts.
def acr_tls_msg__tls_build_client_hello(random: str, shares: list[tuple[int, str]], sni_host: str, cipher_ids: list[int], alpn: list[str]) -> str:
    ciphers = (bytes_u16_be(al_wrap((2 * al_len(cipher_ids)))) + acr_tls_msg__tls_u16_list(cipher_ids, None))
    comp = (bytes_byte(1) + bytes_byte(0))
    ext_ver = (bytes_u16_be(43) + bytes_u16_be(3) + bytes_byte(2) + bytes_byte(3) + bytes_byte(4))
    gids = acr_tls_msg__tls_u16_list(acr_tls_msg__tls_share_groups(shares, None), None)
    ext_grp = (bytes_u16_be(10) + bytes_u16_be(al_wrap((2 + al_len(gids)))) + bytes_u16_be(al_len(gids)) + gids)
    ext_sig = (bytes_u16_be(13) + bytes_u16_be(14) + bytes_u16_be(12) + acr_tls_msg__tls_sigalgs_wire())
    ke = acr_tls_msg__tls_share_entries(shares, None)
    ext_ks = (bytes_u16_be(51) + bytes_u16_be(al_wrap((2 + al_len(ke)))) + bytes_u16_be(al_len(ke)) + ke)
    ext_sni = (
        ""
        if (al_num_eq(al_len(sni_host), 0) or al_truthy(hostname_ip_literal(sni_host)))
        else (
            lambda sni_e:
                (bytes_u16_be(0) + bytes_u16_be(al_wrap((2 + al_len(sni_e)))) + bytes_u16_be(al_len(sni_e)) + sni_e)
        )((bytes_byte(0) + bytes_u16_be(al_len(sni_host)) + sni_host))
    )
    exts = (ext_sni + ext_ver + ext_grp + ext_sig + ext_ks + acr_tls_msg__tls_alpn_ext(alpn))
    ch_body = (bytes_byte(3) + bytes_byte(3) + random + bytes_byte(0) + ciphers + comp + bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(1) + bytes_u24_be(al_len(ch_body)) + ch_body)

# Build ServerHello selecting cipher, group/share and optional pre_shared_key index (psk-idx < 0 omits ext 41).
def acr_tls_msg__tls_build_server_hello_psk(random: str, group: int, share: str, session_id: str, cipher: int, psk_idx: int) -> str:
    ext_ver = (bytes_u16_be(43) + bytes_u16_be(2) + bytes_byte(3) + bytes_byte(4))
    ext_ks = (bytes_u16_be(51) + bytes_u16_be(al_wrap((4 + al_len(share)))) + bytes_u16_be(group) + bytes_u16_be(al_len(share)) + share)
    ext_psk = ("" if (psk_idx < 0) else (bytes_u16_be(41) + bytes_u16_be(2) + bytes_u16_be(psk_idx)))
    exts = (ext_ver + ext_ks + ext_psk)
    sh_body = (bytes_byte(3) + bytes_byte(3) + random + bytes_byte(al_len(session_id)) + session_id + bytes_u16_be(cipher) + bytes_byte(0) + bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(2) + bytes_u24_be(al_len(sh_body)) + sh_body)

# Build ServerHello selecting cipher and answering with this server's share for group (no PSK).
def acr_tls_msg__tls_build_server_hello(random: str, group: int, share: str, session_id: str, cipher: int) -> str:
    return acr_tls_msg__tls_build_server_hello_psk(random, group, share, session_id, cipher, -1)

# Parse a vector of TLS extensions into a duplicate-free map of its raw contents.
# local
def acr_tls_msg__tls_extensions(s: str, off: int, end: int, out: dict[int, str]) -> dict[int, str] | None:
    if al_num_eq(off, end):
        return out
    elif (al_wrap((off + 4)) > end):
        return None
    else:
        tag = u16_be_at(s, off)
        start = al_wrap((off + 4))
        next = al_wrap((start + u16_be_at(s, al_wrap((off + 2)))))
        if ((next > end) or (tag in out)):
            return None
        else:
            return acr_tls_msg__tls_extensions(s, next, end, map_put(out, tag, al_sub(s, start, next)))

# Read the extension vector only when it consumes the remainder of the enclosing message.
def acr_tls_msg__tls_ext_at(s: str, off: int) -> dict[int, str] | None:
    start = al_wrap((off + 2))
    if ((start > al_len(s)) or (not al_num_eq(u16_be_at(s, off), al_wrap((al_len(s) - start))))):
        return None
    else:
        return acr_tls_msg__tls_extensions(s, start, al_len(s), {})

# Scan aligned big-endian identifiers in a vector that has already been bounds checked.
# local
def acr_tls_msg__tls_u16_member(s: str, off: int, end: int, code: int) -> bool:
    return (
        (
            True
            if al_num_eq(u16_be_at(s, off), code)
            else acr_tls_msg__tls_u16_member(s, al_wrap((off + 2)), end, code)
        )
        if (off < end)
        else None
    )

# Validate a one- or two-byte length prefixed vector of identifiers and check membership.
def acr_tls_msg__tls_id_offered(wire: str, prefix: int, id: int) -> bool:
    n = al_len(wire)
    return (
        (
            (
                acr_tls_msg__tls_u16_member(wire, prefix, n, id)
                if al_num_eq((al_at(wire, 0) if al_num_eq(prefix, 1) else u16_be_at(wire, 0)), al_wrap((n - prefix)))
                else None
            )
            if al_num_eq((al_wrap((n - prefix)) & 1), 0)
            else None
        )
        if (n >= al_wrap((prefix + 2)))
        else None
    )

# Select correctly sized X25519 (32 B) and X25519MLKEM768 (1216 B) shares, as (x25519 . hybrid) with ""
# for an absent one, only after validating the entire key_share vector; a duplicate group, an empty entry
# or a wrongly sized known share rejects the hello. Missing shares lead to HelloRetryRequest.
# local
def acr_tls_msg__tls_ch_share(s: str, off: int, xs: str, hs: str, seen: dict[int, bool]) -> tuple[str, str] | None:
    end = al_len(s)
    start = al_wrap((off + 4))
    if al_num_eq(off, end):
        return cons(xs, hs)
    elif (start > end):
        return None
    else:
        group = u16_be_at(s, off)
        n = u16_be_at(s, al_wrap((off + 2)))
        next = al_wrap((start + n))
        if ((next > end) or
            al_num_eq(n, 0) or
            (group in seen) or
            (al_num_eq(group, 29) and (not al_num_eq(n, 32))) or
            (al_num_eq(group, 4588) and (not al_num_eq(n, 1216)))):
            return None
        else:
            return acr_tls_msg__tls_ch_share(s, next, (al_sub(s, start, next) if al_num_eq(group, 29) else xs), (al_sub(s, start, next) if al_num_eq(group, 4588) else hs), map_put(seen, group, True))

# Collect the supported suites (0x1301 AES-128-GCM, 0x1302 AES-256-GCM, 0x1303 ChaCha20-Poly1305) in client order.
# local
def acr_tls_msg__tls_supported_suites(s: str, off: int, end: int, acc: list[int]) -> list[int]:
    if (off >= end):
        return reverse(acc)
    else:
        id = u16_be_at(s, off)
        return acr_tls_msg__tls_supported_suites(s, al_wrap((off + 2)), end, (
            cons(id, acc)
            if ((id >= 4865) and (id <= 4867) and (not al_truthy(acr_tls_msg__i64_member(id, acc))))
            else acc
        ))

# Fixnum membership.
def acr_tls_msg__i64_member(x: int, xs: list[int]) -> bool:
    return (
        (True if al_num_eq(x, head(xs)) else acr_tls_msg__i64_member(x, tail(xs)))
        if (not (xs is None))
        else None
    )

# Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID. supported_groups must
# list X25519 or X25519MLKEM768; a share is "" when its group has no key share (the server may retry).
# A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
# vector, rejects the hello; the caller checks the offered schemes against its key.
def acr_tls_msg__tls_parse_client_hello(ch: str) -> AcrTlsMsg__TLSHello | None:
    if ((al_len(ch) < 45) or (not al_num_eq(u16_be_at(ch, 4), 771))):
        return None
    else:
        sid_len = al_at(ch, 38)
        off = al_wrap((39 + sid_len))
        cs_start = al_wrap((off + 2))
        if ((sid_len > 32) or (cs_start > al_len(ch))):
            return None
        else:
            cs_len = u16_be_at(ch, off)
            cm = al_wrap((cs_start + cs_len))
            suites = (None if (cm > al_len(ch)) else acr_tls_msg__tls_supported_suites(ch, cs_start, cm, None))
            if ((cs_len < 2) or
                al_num_eq((cs_len & 1), 1) or
                (al_wrap((cm + 4)) > al_len(ch)) or
                (suites is None) or
                (not al_num_eq(u16_be_at(ch, cm), 256))):
                return None
            else:
                ext = acr_tls_msg__tls_ext_at(ch, al_wrap((cm + 2)))
                if ((ext is None) or
                    (not al_truthy(acr_tls_msg__tls_id_offered(al_map_get_or(ext, 43, ""), 1, 772))) or
                    (not (al_truthy(acr_tls_msg__tls_id_offered(al_map_get_or(ext, 10, ""), 2, 29)) or
                        al_truthy(acr_tls_msg__tls_id_offered(al_map_get_or(ext, 10, ""), 2, 4588)))) or
                    (not al_truthy(acr_tls_msg__tls_sigalgs_ok(al_map_get_or(ext, 13, "")))) or
                    (not al_truthy(acr_tls_msg__tls_ch_psk_valid(ch, ext)))):
                    return None
                else:
                    shares = al_map_get_or(ext, 51, "")
                    pub = (
                        acr_tls_msg__tls_ch_share(shares, 2, "", "", {})
                        if ((al_len(shares) >= 2) and al_num_eq(u16_be_at(shares, 0), al_wrap((al_len(shares) - 2))))
                        else None
                    )
                    alpn = (acr_tls_msg__tls_alpn_parse(ext.get(16)) if (16 in ext) else None)
                    if ((pub is None) or ((16 in ext) and (alpn is None))):
                        return None
                    else:
                        return [head(pub), al_sub(ch, 39, off), suites, alpn, ext.get(13), tail(pub), ext.get(10)]

# A signature_algorithms body: a u16-length vector of at least one u16 scheme covering the body.
# local
def acr_tls_msg__tls_sigalgs_ok(body: str) -> bool:
    n = al_len(body)
    return (
        al_bool((n >= 4)) and
        (al_bool(al_num_eq((n & 1), 0)) and al_bool(al_num_eq(u16_be_at(body, 0), al_wrap((n - 2)))))
    )

# The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256, ed25519, or
# mldsa44 / mldsa65 / mldsa87 (0x0904 / 0x0905 / 0x0906, draft-ietf-tls-mldsa).
def acr_tls_msg__tls_key_scheme(kind: str) -> int:
    if al_eq(kind, sym("p256")):
        return 1027
    elif al_eq(kind, sym("mldsa44")):
        return 2308
    elif al_eq(kind, sym("mldsa65")):
        return 2309
    elif al_eq(kind, sym("mldsa87")):
        return 2310
    else:
        return 2055

# Verified SignatureSchemes in preference order: ed25519, ecdsa_secp256r1_sha256, rsa_pss_rsae_sha256 and
# ML-DSA-44/65/87 (12 bytes), offered in ClientHello and CertificateRequest signature_algorithms.
def acr_tls_msg__tls_sigalgs_wire() -> str:
    return (bytes_u16_be(2055) + bytes_u16_be(1027) + bytes_u16_be(2052) + bytes_u16_be(2308) + bytes_u16_be(2309) + bytes_u16_be(2310))

# Key kind named by a 'key-kind / 'client-key-kind option: ed25519, p256 or mldsa44/65/87; 'none otherwise.
def acr_tls_msg__tls_key_kind_opt(s: str) -> str:
    if al_equal(s, "ed25519"):
        return sym("ed25519")
    elif al_equal(s, "p256"):
        return sym("p256")
    elif al_equal(s, "mldsa44"):
        return sym("mldsa44")
    elif al_equal(s, "mldsa65"):
        return sym("mldsa65")
    elif al_equal(s, "mldsa87"):
        return sym("mldsa87")
    else:
        return sym("none")

# RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest").
def acr_tls_msg__tls_hrr_random() -> str:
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

# Build a HelloRetryRequest (RFC 8446 4.1.4) that selects group and echoes the legacy session ID.
# Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
# The suite is the one the ServerHello will repeat.
def acr_tls_msg__tls_build_hrr(session_id: str, cipher: int, group: int) -> str:
    exts = (bytes_u16_be(43) + bytes_u16_be(2) + bytes_u16_be(772) + bytes_u16_be(51) + bytes_u16_be(2) + bytes_u16_be(group))
    body = (bytes_u16_be(771) + acr_tls_msg__tls_hrr_random() + bytes_byte(al_len(session_id)) + session_id + bytes_u16_be(cipher) + bytes_byte(0) + bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(2) + bytes_u24_be(al_len(body)) + body)

# Reject ServerHello randoms carrying the HelloRetryRequest magic or TLS 1.2/1.1 downgrade sentinels.
# local
def acr_tls_msg__tls_sh_random_ok(sh: str) -> bool:
    rand = al_sub(sh, 6, 38)
    tail8 = al_sub(sh, 30, 38)
    return (
        al_bool((not al_equal(rand, acr_tls_msg__tls_hrr_random()))) and
        (
            al_bool((not al_equal(tail8, ("DOWNGRD" + bytes_byte(1))))) and
            al_bool((not al_equal(tail8, ("DOWNGRD" + bytes_byte(0)))))
        )
    )

# Reject malformed PSK offers even when resumption is disabled. A well-framed modes
# extension need not offer DHE; that only makes its PSKs ineligible for selection.
# local
def acr_tls_msg__tls_ch_psk_valid(ch: str, ext: dict[int, str]) -> bool:
    return (
        True
        if (not (41 in ext))
        else (
            lambda modes:
                (
                    lambda n:
                        (
                            (
                                (
                                    al_bool((not (tls_psk_parse_ch_ext(ch, ext.get(41)) is None)))
                                    if al_truthy(tls_psk_check_last_ext(ch))
                                    else None
                                )
                                if al_num_eq(al_at(modes, 0), al_wrap((n - 1)))
                                else None
                            )
                            if (n >= 2)
                            else None
                        )
                )(al_len(modes))
        )(al_map_get_or(ext, 45, ""))
    )

# Check whether a psk_key_exchange_modes (45) extension body offers mode 1 (psk_dhe_ke).
# local
def acr_tls_msg__tls_kex_mode_dhe_loop(s: str, i: int, end: int) -> bool:
    return (
        (
            True
            if al_num_eq(al_at(s, i), 1)
            else acr_tls_msg__tls_kex_mode_dhe_loop(s, al_wrap((i + 1)), end)
        )
        if (i < end)
        else None
    )

# Extract (has-psk-dhe-ke . pre_shared_key-body) from a validated ClientHello; "" body means no PSK offered.
def acr_tls_msg__tls_ch_psk_info(ch: str) -> tuple[bool, str]:
    sid_len = al_at(ch, 38)
    cs_off = al_wrap((39 + sid_len))
    comp_off = al_wrap((al_wrap((cs_off + 2)) + u16_be_at(ch, cs_off)))
    ext_off = al_wrap((al_wrap((comp_off + 1)) + al_at(ch, comp_off)))
    ext = acr_tls_msg__tls_ext_at(ch, ext_off)
    if ((ext is None) or (not (41 in ext))):
        return cons(None, "")
    else:
        modes = al_map_get_or(ext, 45, "")
        mn = al_len(modes)
        dhe_ok = (
            (
                acr_tls_msg__tls_kex_mode_dhe_loop(modes, 1, mn)
                if al_num_eq(al_at(modes, 0), al_wrap((mn - 1)))
                else None
            )
            if (mn >= 2)
            else None
        )
        return cons(dhe_ok, ext.get(41))

# Require the offered TLS version, one of the offered suites and groups, and valid random; when psk-offered is
# true, also accept pre_shared_key (41) selecting identity 0. Returns #(suite group server-share psk-selected).
def acr_tls_msg__tls_parse_server_hello_psk(sh: str, offered: list[int], groups: list[int], psk_offered: bool) -> tuple[int, int, str, bool] | None:
    if ((al_len(sh) < 44) or
        (not al_num_eq(u16_be_at(sh, 4), 771)) or
        (not al_num_eq(al_at(sh, 38), 0)) or
        (not al_truthy(acr_tls_msg__i64_member(u16_be_at(sh, 39), offered))) or
        (not al_num_eq(al_at(sh, 41), 0)) or
        (not al_truthy(acr_tls_msg__tls_sh_random_ok(sh)))):
        return None
    else:
        ext = acr_tls_msg__tls_ext_at(sh, 42)
        if ((ext is None) or (not al_equal(al_map_get_or(ext, 43, ""), bytes_u16_be(772)))):
            return None
        else:
            n = al_len(ext)
            has_psk = al_bool((41 in ext))
            psk_ok = (
                (
                    (al_bool(al_num_eq(n, 3)) and al_equal(ext.get(41), bytes_u16_be(0)))
                    if al_truthy(has_psk)
                    else None
                )
                if al_truthy(psk_offered)
                else None
            )
            full_ok = (al_bool((not al_truthy(has_psk))) and al_bool(al_num_eq(n, 2)))
            share = al_map_get_or(ext, 51, "")
            sn = al_len(share)
            group = (u16_be_at(share, 0) if (sn >= 4) else 0)
            want = (32 if al_num_eq(group, 29) else 1120)
            if ((al_truthy(psk_ok) or al_truthy(full_ok)) and
                (sn >= 4) and
                al_truthy(acr_tls_msg__i64_member(group, groups)) and
                (al_num_eq(group, 29) or al_num_eq(group, 4588)) and
                al_num_eq(u16_be_at(share, 2), want) and
                al_num_eq(sn, al_wrap((4 + want)))):
                return [u16_be_at(sh, 39), group, al_sub(share, 4, sn), psk_ok]
            else:
                return None

# Require the offered TLS version, one of the offered suites and groups, and valid random (no PSK).
def acr_tls_msg__tls_parse_server_hello(sh: str, offered: list[int], groups: list[int]) -> tuple[int, int, str] | None:
    r = acr_tls_msg__tls_parse_server_hello_psk(sh, offered, groups, None)
    if (r is None):
        return None
    else:
        return [al_at(r, 0), al_at(r, 1), al_at(r, 2)]

# Pack four big-endian 32-bit words, for fixed test vectors.
def acr_tls_msg__be_words(a: int, b: int, c: int, d: int) -> str:
    return (bytes_u32_be(a) + bytes_u32_be(b) + bytes_u32_be(c) + bytes_u32_be(d))

# Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
# ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
def acr_tls_msg__tls_negotiation_self_check() -> bool:
    h2 = acr_tls_msg__tls_alpn_ext(["h2"])
    h2_body = al_sub(h2, 4, al_len(h2))
    two = acr_tls_msg__tls_alpn_ext(["h2", "http/1.1"])
    two_body = al_sub(two, 4, al_len(two))
    sh = acr_tls_msg__tls_build_server_hello(zero_bytes(32), 29, zero_bytes(32), "", 4865)
    cr = acr_tls_msg__tls_build_cert_request()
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
                                                            al_bool((not al_truthy(acr_tls_msg__tls_empty_cert_msg(acr_tls_msg__tls_build_cert(["x"])))))
                                                            if al_truthy(acr_tls_msg__tls_empty_cert_msg(acr_tls_msg__tls_build_cert(None)))
                                                            else None
                                                        )
                                                        if (acr_tls_msg__tls_parse_cert_request((bytes_byte(13) + bytes_u24_be(3) + bytes_byte(0) + bytes_u16_be(0))) is None)
                                                        else None
                                                    )
                                                    if (acr_tls_msg__tls_parse_cert_request((al_sub(cr, 0, 4) + bytes_byte(1) + al_sub(cr, 5, al_len(cr)))) is None)
                                                    else None
                                                )
                                                if al_equal(acr_tls_msg__tls_parse_cert_request(cr), al_sub(cr, 11, al_len(cr)))
                                                else None
                                            )
                                            if (acr_tls_msg__tls_parse_server_hello(sh, [4867, 4865], [4588]) is None)
                                            else None
                                        )
                                        if (acr_tls_msg__tls_parse_server_hello(sh, [4867], [29]) is None)
                                        else None
                                    )
                                    if (not (acr_tls_msg__tls_parse_server_hello(sh, [4867, 4865], [29]) is None))
                                    else None
                                )
                                if (acr_tls_msg__tls_ee_alpn({5: ""}, None) is None)
                                else None
                            )
                            if (acr_tls_msg__tls_ee_alpn({16: two_body}, ["h2", "http/1.1"]) is None)
                            else None
                        )
                        if (acr_tls_msg__tls_ee_alpn({16: h2_body}, None) is None)
                        else None
                    )
                    if (acr_tls_msg__tls_ee_alpn({16: h2_body}, ["http/1.1"]) is None)
                    else None
                )
                if al_equal(acr_tls_msg__tls_ee_alpn({16: h2_body}, ["http/1.1", "h2"]), "h2")
                else None
            )
            if al_equal(acr_tls_msg__tls_ee_alpn({}, ["h2"]), "")
            else None
        )
        if al_equal(acr_tls_msg__tls_ee_alpn({}, None), "")
        else None
    )

# Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector.
# local
def acr_tls_msg__tls_cert_msg_fixture(der: str, ext: str) -> str:
    entry = (bytes_u24_be(al_len(der)) + der + bytes_u16_be(al_len(ext)) + ext)
    body = (bytes_byte(0) + bytes_u24_be(al_len(entry)) + entry)
    return (bytes_byte(11) + bytes_u24_be(al_len(body)) + body)

# A Certificate entry may not carry extensions this client never requested; an empty vector is accepted.
def acr_tls_msg__tls_cert_msg_self_check() -> bool:
    der = (bytes_byte(48) + bytes_byte(1) + bytes_byte(0))
    return (
        al_equal(tls_extract_leaf_cert(acr_tls_msg__tls_cert_msg_fixture(der, "")), der) and
        (
            al_bool((tls_extract_leaf_cert(acr_tls_msg__tls_cert_msg_fixture(der, (bytes_u16_be(18) + bytes_u16_be(0)))) is None)) and
            al_bool((tls_extract_cert_chain(acr_tls_msg__tls_cert_msg_fixture(der, (bytes_u16_be(5) + bytes_u16_be(0)))) is None))
        )
    )

# Prebuild the EncryptedExtensions message for every ALPN the server may select ("" included),
# so a handshake reuses the cached bytes instead of rebuilding the same extension per connection.
# local
def acr_tls_msg__tls_ee_cache_loop(names: list[str], acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (names is None):
        return reverse(acc)
    else:
        return acr_tls_msg__tls_ee_cache_loop(tail(names), cons(cons(head(names), acr_tls_msg__tls_build_ee(head(names))), acc))

# Cache the no-ALPN message as well as the server's configured ALPN choices.
def acr_tls_msg__tls_ee_cache(names: list[str]) -> list[tuple[str, str]]:
    return cons(cons("", acr_tls_msg__tls_build_ee("")), acr_tls_msg__tls_ee_cache_loop(names, None))

# Cached EncryptedExtensions for alpn, falling back to building it when the cache predates the
# selection (never happens for configs built through acr-tls-server-cfg-opts, kept defensive).
def acr_tls_msg__tls_ee_cache_get(cache: list[tuple[str, str]], alpn: str) -> str:
    if (cache is None):
        return acr_tls_msg__tls_build_ee(alpn)
    elif al_equal(head(head(cache)), alpn):
        return tail(head(cache))
    else:
        return acr_tls_msg__tls_ee_cache_get(tail(cache), alpn)

# Build EncryptedExtensions carrying only the selected ALPN protocol, if any.
def acr_tls_msg__tls_build_ee(alpn: str) -> str:
    exts = ("" if al_equal(alpn, "") else acr_tls_msg__tls_alpn_ext([alpn]))
    body = (bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(8) + bytes_u24_be(al_len(body)) + body)

# CertificateEntry list for a leaf-first DER chain, each with an empty extension vector.
# local
def acr_tls_msg__tls_cert_entries(ders: list[str], acc: list[str]) -> str:
    if (ders is None):
        return bytes_concat(reverse(acc))
    else:
        return acr_tls_msg__tls_cert_entries(tail(ders), cons((bytes_u24_be(al_len(head(ders))) + head(ders) + bytes_u16_be(0)), acc))

# Build a Certificate message with an empty request context; an empty chain is the mTLS "no certificate".
def acr_tls_msg__tls_build_cert(ders: list[str]) -> str:
    entries = acr_tls_msg__tls_cert_entries(ders, None)
    clist = (bytes_byte(0) + bytes_u24_be(al_len(entries)) + entries)
    return (bytes_byte(11) + bytes_u24_be(al_len(clist)) + clist)

# CertificateRequest with an empty context and the schemes this server verifies (tls-sigalgs-wire).
def acr_tls_msg__tls_build_cert_request() -> str:
    algs = (bytes_u16_be(12) + acr_tls_msg__tls_sigalgs_wire())
    exts = (bytes_u16_be(13) + bytes_u16_be(al_len(algs)) + algs)
    body = (bytes_byte(0) + bytes_u16_be(al_len(exts)) + exts)
    return (bytes_byte(13) + bytes_u24_be(al_len(body)) + body)

# Build Finished message.
def acr_tls_msg__tls_build_finished(base_key: str, th: str) -> str:
    verify = tls13_finished_verify(base_key, th)
    return (bytes_byte(20) + bytes_u24_be(al_len(verify)) + verify)

# Default client profile: all three suites (ChaCha20-Poly1305, then AES-128-GCM, then AES-256-GCM), no ALPN,
# no client certificate, and X25519MLKEM768 + X25519 key shares (tls-client-groups-default).
def acr_tls_msg__tls_client_cfg(sni: str, pin: str, ca_pem: str, require_ca: bool) -> AcrTlsMsg__TLSClientCfg:
    return acr_tls_msg__make_tlsclientcfg(
        sni,
        pin,
        ca_pem,
        require_ca,
        [4867, 4865, 4866],
        None,
        None,
        "",
        sym("none"),
        acr_tls_msg__tls_client_groups_default(),
        None
    )

# Default client key exchange: post-quantum X25519MLKEM768 first, then X25519, one share each, so PQ servers
# negotiate the hybrid and X25519-only servers select the X25519 share with no HelloRetryRequest.
def acr_tls_msg__tls_client_groups_default() -> list[int]:
    return [4588, 29]

# Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits.
def acr_tls_msg__tls_opt_ms(opts: dict[str, str], key: str, default: int) -> int:
    s = al_map_get_or(opts, key, "")
    if al_num_eq(al_len(s), 0):
        return default
    elif ((al_len(s) > 9) or (not al_truthy(acr_tls_msg__http_digits_ok(s, 0)))):
        return -2
    else:
        return decimal_at(s, 0, 0)

# Read a PEM option that is inline text (contains "-----BEGIN ") or else a file path; "" stays "".
# local
# !caps: !fs-ro
def acr_tls_msg__tls_load_pem_argument(pem_or_path: str) -> str:
    if al_num_eq(al_len(pem_or_path), 0):
        return ""
    elif (string_find(pem_or_path, "-----BEGIN ", 0) >= 0):
        return pem_or_path
    else:
        return read_file(pem_or_path)

# Client suite option: "" offers all three (ChaCha20, AES-128-GCM, AES-256-GCM), "aes128gcm", "aes256gcm" or
# "chacha20" offer one; nil if unknown.
def acr_tls_msg__tls_client_suites(s: str) -> list[int] | None:
    if al_equal(s, ""):
        return [4867, 4865, 4866]
    elif al_equal(s, "aes128gcm"):
        return [4865]
    elif al_equal(s, "aes256gcm"):
        return [4866]
    elif al_equal(s, "chacha20"):
        return [4867]
    else:
        return None

# Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown.
def acr_tls_msg__tls_server_suite(s: str) -> int:
    if al_equal(s, ""):
        return 0
    elif al_equal(s, "aes128gcm"):
        return 4865
    elif al_equal(s, "aes256gcm"):
        return 4866
    elif al_equal(s, "chacha20"):
        return 4867
    else:
        return -1

# TLS 1.3 NamedGroup x25519 (RFC 8446 4.2.7).
def acr_tls_msg__tls_group_x25519() -> int:
    return 29

# TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC, draft-ietf-tls-ecdhe-mlkem): ML-KEM-768 then X25519.
def acr_tls_msg__tls_group_hybrid() -> int:
    return 4588

# Parse one comma-separated group name list from off ("x25519", "x25519mlkem768", case-insensitive) into ids.
# local
def acr_tls_msg__tls_groups_csv(s: str, off: int, acc: list[int]) -> list[int] | None:
    comma = bytes_find_byte(s, off, 44)
    stop = (al_len(s) if (comma < 0) else comma)
    name = bytes_ascii_downcase(al_sub(s, off, stop))
    id = (29 if al_equal(name, "x25519") else (4588 if al_equal(name, "x25519mlkem768") else 0))
    if (al_num_eq(id, 0) or al_truthy(acr_tls_msg__i64_member(id, acc))):
        return None
    elif (comma < 0):
        return reverse(cons(id, acc))
    else:
        return acr_tls_msg__tls_groups_csv(s, al_wrap((comma + 1)), cons(id, acc))

# Key exchange groups option in preference order: "" keeps default; nil for an unknown, empty or repeated name.
def acr_tls_msg__tls_groups_opt(s: str, default: list[int]) -> list[int] | None:
    if al_equal(s, ""):
        return default
    else:
        return acr_tls_msg__tls_groups_csv(s, 0, None)

# X25519MLKEM768 client share ek (1184 B) || X25519 public key (32 B) from a 64-byte ML-KEM seed and the X25519
# scalar; nil when either input is malformed.
def acr_tls_msg__tls_kem_client_share(seed: str, x_sk: str) -> str | None:
    __xar_m = kem.x25519_mlkem768_client_share(seed, x_sk)
    if False:
        return share
    elif False:
        return None
    else:
        return None

# Server side of X25519MLKEM768: (ct (1088 B) || X25519 public key . ss_mlkem768 || ss_x25519), or nil for a
# malformed or non-canonical client ek or an all-zero X25519 secret.
def acr_tls_msg__tls_kem_server_encaps(share: str, m: str, x_sk: str) -> tuple[str, str] | None:
    __xar_m = kem.x25519_mlkem768_server_encaps(share, m, x_sk)
    if False:
        return cons(kem.kemenc_ct(enc), kem.kemenc_ss(enc))
    elif False:
        return None
    else:
        return None

# Client side of X25519MLKEM768: the 64-byte combined secret from the 1120-byte server share, or nil for a
# wrongly sized share or an all-zero X25519 secret (a bad ciphertext yields FO implicit rejection instead).
def acr_tls_msg__tls_kem_client_decaps(seed: str, x_sk: str, share: str) -> str | None:
    __xar_m = kem.x25519_mlkem768_client_decaps(seed, x_sk, share)
    if False:
        return ss
    elif False:
        return None
    else:
        return None

# Saturate the 64-bit record count at the largest supported budget, avoiding fixnum overflow.
def acr_tls_msg__tls_seq_count(seq: Word64) -> int:
    if (word64_hi(seq) >= 16):
        return 68719476736
    else:
        return al_wrap((al_wrap((word64_hi(seq) * 4294967296)) + word64_lo(seq)))

# Conservative local RFC 8446 5.5 record budget, enforced in both sending and receiving directions: 2^23 records
# for AES-GCM keys (16-byte AES-128, 33-byte tagged AES-256), 2^36 for ChaCha20-Poly1305.
def acr_tls_msg__tls_record_limit(key_len: int, _rx: bool) -> int:
    if (al_num_eq(key_len, 16) or al_num_eq(key_len, 33)):
        return 8388608
    else:
        return 68719476736

# Group option parsing, record budgets and one X25519MLKEM768 handshake share round trip with fixed seeds.
def acr_tls_msg__tls_kex_self_check() -> bool:
    seed = ("alien-kex-seed" + zero_bytes(50))
    cx = (bytes_byte(7) + zero_bytes(31))
    sx = (bytes_byte(9) + zero_bytes(31))
    m = (bytes_byte(3) + zero_bytes(31))
    share = acr_tls_msg__tls_kem_client_share(seed, cx)
    enc = (None if (share is None) else acr_tls_msg__tls_kem_server_encaps(share, m, sx))
    ss = (None if (enc is None) else acr_tls_msg__tls_kem_client_decaps(seed, cx, head(enc)))
    return (
        al_equal(acr_tls_msg__tls_groups_opt("", [29]), [29]) and
        (
            al_equal(acr_tls_msg__tls_groups_opt("X25519MLKEM768,x25519", None), [4588, 29]) and
            (
                al_bool((acr_tls_msg__tls_groups_opt("x25519,x25519", None) is None)) and
                (
                    al_bool((acr_tls_msg__tls_groups_opt("x25519,", None) is None)) and
                    (
                        al_bool((acr_tls_msg__tls_groups_opt("secp256r1", None) is None)) and
                        (
                            al_bool(al_num_eq(acr_tls_msg__tls_record_limit(16, None), 8388608)) and
                            (
                                al_bool(al_num_eq(acr_tls_msg__tls_record_limit(32, None), 68719476736)) and
                                (
                                    al_bool(al_num_eq(acr_tls_msg__tls_record_limit(16, True), 8388608)) and
                                    (
                                        al_bool(al_num_eq(acr_tls_msg__tls_record_limit(32, True), 68719476736)) and
                                        (
                                            al_bool(al_num_eq(acr_tls_msg__tls_record_limit(33, None), 8388608)) and
                                            (
                                                al_bool(al_num_eq(acr_tls_msg__tls_record_limit(33, True), 8388608)) and
                                                (
                                                    al_bool(al_num_eq(acr_tls_msg__tls_seq_count(make_word64(4294967295, 4294967295)), 68719476736)) and
                                                    (
                                                        al_bool(al_num_eq(acr_tls_msg__tls_seq_count(make_word64(1, 5)), 4294967301)) and
                                                        (
                                                            al_bool((not (share is None))) and
                                                            (
                                                                al_bool(al_num_eq(al_len(share), 1216)) and
                                                                (
                                                                    al_bool((not (enc is None))) and
                                                                    (
                                                                        al_bool(al_num_eq(al_len(head(enc)), 1120)) and
                                                                        (
                                                                            al_bool(al_num_eq(al_len(tail(enc)), 64)) and
                                                                            (
                                                                                al_equal(ss, tail(enc)) and
                                                                                (
                                                                                    al_bool((acr_tls_msg__tls_kem_server_encaps(al_sub(share, 0, 1215), m, sx) is None)) and
                                                                                    al_bool((acr_tls_msg__tls_kem_client_decaps(seed, cx, al_sub(head(enc), 0, 1119)) is None))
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
                    )
                )
            )
        )
    )

# Fail closed before connecting unless the server will be authenticated: a usable CA trust store with a valid
# identity (require-ca; the chain must then match it by RFC 6125 SAN DNS/IP rules), a 32-byte Ed25519 pin, or
# the explicit insecure opt-in of acr-tls-connect-insecure or 'insecure-skip-verify.
def acr_tls_msg__tls_client_trust_ok(cfg: AcrTlsMsg__TLSClientCfg) -> bool:
    if al_truthy(acr_tls_msg__tlsclientcfg_require_ca(cfg)):
        return (
            (
                al_bool((not al_equal(acr_tls_msg__tlsclientcfg_ca_pem(cfg), ""))) and
                al_bool((not (x509_parse_roots(pem_parse_certs(acr_tls_msg__tlsclientcfg_ca_pem(cfg)), None) is None)))
            )
            if al_truthy(acr_tls_msg__https_wire_atom_p(acr_tls_msg__tlsclientcfg_sni(cfg)))
            else None
        )
    else:
        return (
            True
            if al_num_eq(al_len(acr_tls_msg__tlsclientcfg_pin(cfg)), 32)
            else acr_tls_msg__tlsclientcfg_insecure(cfg)
        )

# System CA bundle text from the conventional Debian-style or Red Hat-style path, or "" when neither is readable.
# !caps: !fs-ro
def acr_tls_msg__tls_system_ca_pem() -> str:
    if (not (sys_stat("/etc/ssl/certs/ca-certificates.crt") is None)):
        return read_file("/etc/ssl/certs/ca-certificates.crt")
    elif (not (sys_stat("/etc/pki/tls/certs/ca-bundle.crt") is None)):
        return read_file("/etc/pki/tls/certs/ca-bundle.crt")
    else:
        return ""

# The client's key share for group ("" when it sent none).
def acr_tls_msg__tls_hello_share(hello: AcrTlsMsg__TLSHello, group: int) -> str:
    if al_num_eq(group, acr_tls_msg__tls_group_hybrid()):
        return al_at(hello, 5)
    else:
        return al_at(hello, 0)

# First enabled group (server preference order) the client both lists in supported_groups and sent a share for,
# as (group . share); a share for an unlisted group is never used (RFC 8446 4.2.8).
def acr_tls_msg__tls_group_with_share(hello: AcrTlsMsg__TLSHello, groups: list[int]) -> tuple[int, str] | None:
    if (groups is None):
        return None
    elif ((not al_equal(acr_tls_msg__tls_hello_share(hello, head(groups)), "")) and
        al_truthy(acr_tls_msg__tls_id_offered(al_at(hello, 6), 2, head(groups)))):
        return cons(head(groups), acr_tls_msg__tls_hello_share(hello, head(groups)))
    else:
        return acr_tls_msg__tls_group_with_share(hello, tail(groups))

# First enabled group listed in the client's supported_groups, as (group . "") asking for HelloRetryRequest.
def acr_tls_msg__tls_group_supported(hello: AcrTlsMsg__TLSHello, groups: list[int]) -> tuple[int, str] | None:
    if (groups is None):
        return None
    elif al_truthy(acr_tls_msg__tls_id_offered(al_at(hello, 6), 2, head(groups))):
        return cons(head(groups), "")
    else:
        return acr_tls_msg__tls_group_supported(hello, tail(groups))

# Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
# (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
# identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
# !caps: !fs-ro
def acr_tls_msg__tls_client_identity(opts: dict[str, str]) -> tuple[tuple[str, str], list[str]] | None:
    cert_pem = acr_tls_msg__tls_load_pem_argument(al_map_get_or(opts, sym("client-cert-pem"), ""))
    key_pem = acr_tls_msg__tls_load_pem_argument(al_map_get_or(opts, sym("client-key-pem"), ""))
    cert_der = al_map_get_or(opts, sym("client-cert-der"), "")
    raw_key = al_map_get_or(opts, sym("client-key"), "")
    kind_s = al_map_get_or(opts, sym("client-key-kind"), "")
    raw_kind = acr_tls_msg__tls_key_kind_opt(("ed25519" if al_equal(kind_s, "") else kind_s))
    chain = (
        (None if al_equal(cert_der, "") else [cert_der])
        if al_equal(cert_pem, "")
        else pem_parse_certs(cert_pem)
    )
    key = (pem_parse_ec_key(key_pem) if (not al_equal(key_pem, "")) else (None if al_equal(raw_key, "") else (None if al_eq(raw_kind, sym("none")) else cons(raw_kind, raw_key))))
    if ((chain is None) and al_equal(key_pem, "") and al_equal(raw_key, "")):
        return cons(cons(sym("none"), ""), None)
    elif ((chain is None) or (key is None) or (not al_num_eq(al_len(tail(key)), 32))):
        return None
    elif (al_eq(head(key), sym("p256")) and (not al_truthy(p256_scalar_ok(tail(key))))):
        return None
    else:
        return cons(key, chain)

# Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash.
def acr_tls_msg__tls_cv_context(th_hash: str, client: bool) -> str:
    return ("                                                                " + (
        "TLS 1.3, client CertificateVerify"
        if al_truthy(client)
        else "TLS 1.3, server CertificateVerify"
    ) + bytes_byte(0) + th_hash)

# Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
# supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
# protocol ("" when none) or nil to reject.
def acr_tls_msg__tls_ee_alpn(ext: dict[int, str], offered: list[str]) -> str | None:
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
                                (al_bool(al_num_eq((n & 1), 0)) and al_bool(al_num_eq(u16_be_at(ids, 0), al_wrap((n - 2)))))
                            )
                    )(al_len(ids))
            )(ext.get(10))))):
        if (not al_truthy(alpn)):
            return ""
        else:
            names = acr_tls_msg__tls_alpn_parse(ext.get(16))
            if ((not (names is None)) and
                (tail(names) is None) and
                al_truthy(acr_tls_msg__str_member(head(names), offered))):
                return head(names)
            else:
                return None
    else:
        return None

# Parse an in-handshake CertificateRequest: empty context and a well-formed extension vector holding
# signature_algorithms. Returns that extension body, or nil to reject.
def acr_tls_msg__tls_parse_cert_request(msg: str) -> str | None:
    if ((al_len(msg) < 7) or (not al_num_eq(al_at(msg, 4), 0))):
        return None
    else:
        ext = acr_tls_msg__tls_ext_at(msg, 5)
        if ((not (ext is None)) and (13 in ext) and al_truthy(acr_tls_msg__tls_sigalgs_ok(ext.get(13)))):
            return ext.get(13)
        else:
            return None

# Finished is exactly one HMAC of the suite hash (Hash.length = the traffic secret length, 32 or 48).
# Comparison always scans every verify byte.
def acr_tls_msg__tls_finished_ok(msg: str, key: str, th: str) -> bool:
    n = al_wrap((4 + al_len(key)))
    return (
        bytes_ct_eq(al_sub(msg, 4, n), tls13_finished_verify(key, th))
        if al_num_eq(al_len(msg), n)
        else None
    )

# A boolean option is set unless absent, "0", "false" or "no".
def acr_tls_msg__tls_opt_flag(opts: dict[str, str], key: str) -> bool:
    s = al_map_get_or(opts, key, "")
    return al_bool((not (al_equal(s, "") or al_equal(s, "0") or al_equal(s, "false") or al_equal(s, "no"))))

# True for the mTLS "no certificate" Certificate: empty context and empty certificate_list.
def acr_tls_msg__tls_empty_cert_msg(msg: str) -> bool:
    return (
        al_bool(al_num_eq(al_len(msg), 8)) and
        (al_bool(al_num_eq(al_at(msg, 4), 0)) and al_bool(al_num_eq(u24_be_at(msg, 5), 0)))
    )

# Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
# path-building work done before any client signature is checked.
def acr_tls_msg__tls_max_client_chain() -> int:
    return 5

# Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
# chain of colliding CA candidates cannot drive path building at all.
def acr_tls_msg__tls_max_peer_chain() -> int:
    return 16

# Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
def acr_tls_msg__tls_ticket_ok(msg: str) -> bool:
    n = al_len(msg)
    return (
        (
            lambda ticket:
                (
                    (
                        lambda size:
                            (
                                al_bool((size > 0)) and
                                al_bool((not (acr_tls_msg__tls_ext_at(msg, al_wrap((al_wrap((ticket + 2)) + size))) is None)))
                            )
                    )(u16_be_at(msg, ticket))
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
def acr_tls_msg__tls_ph_split(body: str, off: int, pend: list[str], have: int, want: int, msgs: list[str], client: bool) -> AcrTlsMsg__TLSPostHs | None:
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
            total = al_wrap((4 + u24_be_at(hdr, 1)))
            if ((al_num_eq(typ, 4) and al_truthy(client) and (total <= 131850)) or
                (al_num_eq(typ, 24) and al_num_eq(total, 5))):
                return acr_tls_msg__tls_ph_split(body, al_wrap((off + take)), [hdr], 4, total, msgs, client)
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
            return acr_tls_msg__tls_ph_split(body, al_wrap((off + take)), None, 0, -1, cons(bytes_concat(reverse(pend_2)), msgs), client)

# Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default).
# local
def acr_tls_msg__https_max_header() -> int:
    return 65536

# Empty mailbox marker for an HTTPS worker actor monitored by https-reaper.
@dataclass(frozen=True)
class AcrTlsMsg__HttpsWorkerUnused:
    pass

AcrTlsMsg__HttpsWorkerMsg = AcrTlsMsg__HttpsWorkerUnused

# Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid).
type AcrTlsMsg__TlsHttpsReaperMsg = str | list[str | int | Pid[AcrTlsMsg__HttpsWorkerMsg]]

# Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
# still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
# silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
# !caps: (!io !actors)
def acr_tls_msg__acr_https_accept_loop(lfd: int, reaper: Pid[AcrTlsMsg__TlsHttpsReaperMsg]) -> bool:
    fd = acr_tcp_accept(lfd, -1)
    if (not (fd is None)):
        send(reaper, cons(sym("accept"), cons(fd, None)))
        return acr_tls_msg__acr_https_accept_loop(lfd, reaper)
    elif (acr_tcp_read(lfd, 0, 0) is None):
        send(reaper, sym("stop"))
        return True
    else:
        __xar_msg = recv_timeout(20)  # recv-match
        if __xar_msg is None:
            None
        else:
            pass
        return acr_tls_msg__acr_https_accept_loop(lfd, reaper)

# Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
# seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
@dataclass(frozen=True)
class AcrTlsMsg__HttpAcc:
    chunks: list[str]
    total: int
    tail: str
    body_start: int
    want: int

# An empty reader.
def acr_tls_msg__http_acc_new() -> AcrTlsMsg__HttpAcc:
    return acr_tls_msg__make_httpacc(None, 0, "", -1, -1)

# Offset just past the first CRLFCRLF that ends in data appended at stream offset base, or -1.
# Only the three bytes before data need rescanning, so every byte is searched a bounded number of times.
# local
def acr_tls_msg__http_acc_find_end(tail_2: str, data: str, base: int) -> int:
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
def acr_tls_msg__http_acc_tail(tail_2: str, data: str) -> str:
    if (al_len(data) >= 3):
        return al_sub(data, al_wrap((al_len(data) - 3)), al_len(data))
    else:
        j = (tail_2 + data)
        return al_sub(j, (al_wrap((al_len(j) - 3)) if (al_len(j) > 3) else 0), al_len(j))

# Join the received chunks once.
def acr_tls_msg__http_acc_bytes(a: AcrTlsMsg__HttpAcc) -> str:
    return bytes_concat(reverse(acr_tls_msg__httpacc_chunks(a)))

# Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
# An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
# rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
# Transfer-Encoding.
def acr_tls_msg__http_acc_push(a: AcrTlsMsg__HttpAcc, data: str, max_len: int) -> AcrTlsMsg__HttpAcc | None:
    if al_num_eq(al_len(data), 0):
        return a
    else:
        base = acr_tls_msg__httpacc_total(a)
        total = al_wrap((base + al_len(data)))
        chunks = cons(data, acr_tls_msg__httpacc_chunks(a))
        if (total > max_len):
            return None
        elif (acr_tls_msg__httpacc_body_start(a) >= 0):
            return acr_tls_msg__make_httpacc(
                chunks,
                total,
                "",
                acr_tls_msg__httpacc_body_start(a),
                acr_tls_msg__httpacc_want(a)
            )
        else:
            bs = acr_tls_msg__http_acc_find_end(acr_tls_msg__httpacc_tail(a), data, base)
            if (bs < 0):
                if (total > acr_tls_msg__https_max_header()):
                    return None
                else:
                    return acr_tls_msg__make_httpacc(
                        chunks,
                        total,
                        acr_tls_msg__http_acc_tail(acr_tls_msg__httpacc_tail(a), data),
                        -1,
                        -1
                    )
            elif (bs > acr_tls_msg__https_max_header()):
                return None
            else:
                buf = bytes_concat(reverse(chunks))
                cl = acr_tls_msg__parse_http_content_length(buf, 0, bs, -2)
                if al_num_eq(cl, -1):
                    return None
                elif al_num_eq(cl, -2):
                    return acr_tls_msg__make_httpacc([buf], total, "", bs, -2)
                elif (al_wrap((bs + cl)) > max_len):
                    return None
                else:
                    return acr_tls_msg__make_httpacc([buf], total, "", bs, al_wrap((bs + cl)))

# Request record passed to legacy HTTPS handlers (headers are not exposed by this profile).
type AcrTlsMsg__TlsHttpReq = Annotated[dict[_AlSym, Any], "record :body str, :method str, :path str, :query str"]

# Response record accepted by build-http-resp; invalid status or header values still fail closed to 500.
type AcrTlsMsg__TlsHttpResp = Annotated[dict[Any, Any], "record \":body\"?: str, \":content-type\"?: str, \":status\"?: int | str open"]

# Narrow a legacy handler response map into TlsHttpResp, failing closed via :status -1 on wrong field types.
# local
def acr_tls_msg__to_tls_resp[R](m: dict[str, R]) -> AcrTlsMsg__TlsHttpResp:
    st_ok = (
        True
        if (not (sym(":status") in m))
        else (lambda s: ((numberp(s) and al_bool((not f64p(s)))) or stringp(s)))(m.get(sym(":status")))
    )
    b_ok = (al_bool((not (sym(":body") in m))) or stringp(m.get(sym(":body"))))
    ct_ok = (al_bool((not (sym(":content-type") in m))) or stringp(m.get(sym(":content-type"))))
    if (not (al_truthy(st_ok) and al_truthy(b_ok) and al_truthy(ct_ok))):
        return {sym(":status"): -1}
    else:
        r0 = (
            (
                lambda s:
                    ({sym(":status"): s} if stringp(s) else ({sym(":status"): al_int(s)} if (numberp(s) and (not f64p(s)) and (s >= 100) and (s <= 999)) else {sym(":status"): -1}))
            )(m.get(sym(":status")))
            if (sym(":status") in m)
            else {sym(":status"): 200}
        )
        r1 = (
            (lambda b: (map_put(r0, sym(":body"), b) if stringp(b) else r0))(m.get(sym(":body")))
            if (sym(":body") in m)
            else r0
        )
        r2 = (
            (
                lambda c:
                    (map_put(r1, sym(":content-type"), c) if stringp(c) else r1)
            )(m.get(sym(":content-type")))
            if (sym(":content-type") in m)
            else r1
        )
        return r2

# Dispatch a simple HTTP/1.1 request as a structural record; headers are not exposed by this profile.
# !caps: !e
def acr_tls_msg__call_http_handler[R](handler: Callable[[AcrTlsMsg__TlsHttpReq], dict[str, R]], data: str) -> AcrTlsMsg__TlsHttpResp:
    nl = string_find(data, "\r\n", 0)
    line = ("" if (nl < 0) else al_sub(data, 0, nl))
    sp1 = bytes_find_byte(line, 0, 32)
    sp2 = (-1 if (sp1 < 0) else bytes_find_byte(line, al_wrap((sp1 + 1)), 32))
    method = ("" if (sp1 < 0) else al_sub(line, 0, sp1))
    fpath = ("" if (sp2 < 0) else al_sub(line, al_wrap((sp1 + 1)), sp2))
    qpos = bytes_find_byte(fpath, 0, 63)
    path = (fpath if (qpos < 0) else al_sub(fpath, 0, qpos))
    query = ("" if (qpos < 0) else al_sub(fpath, al_wrap((qpos + 1)), al_len(fpath)))
    start = acr_tls_msg__find_http_body_start(data, 0)
    body = ("" if (start < 0) else al_sub(data, start, al_len(data)))
    return acr_tls_msg__to_tls_resp(handler({sym(":method"): method, sym(":path"): path, sym(":query"): query, sym(":body"): body}))

# Accept a header field value only if it is field-vchar, SP or HTAB throughout (RFC 9110 5.5): no CR or LF.
# local
def acr_tls_msg__http_value_ok(s: str, i: int) -> bool:
    return (
        True
        if (i >= al_len(s))
        else (
            lambda c:
                (
                    acr_tls_msg__http_value_ok(s, al_wrap((i + 1)))
                    if (al_num_eq(c, 9) or ((c >= 32) and (not al_num_eq(c, 127))))
                    else None
                )
        )(al_at(s, i))
    )

# True when s[i..) is all ASCII digits.
# local
def acr_tls_msg__http_digits_ok(s: str, i: int) -> bool:
    return (
        True
        if (i >= al_len(s))
        else (
            (acr_tls_msg__http_digits_ok(s, al_wrap((i + 1))) if (al_at(s, i) <= 57) else None)
            if (al_at(s, i) >= 48)
            else None
        )
    )

# Standard reason phrases for common codes; other valid codes get a neutral phrase.
# local
def acr_tls_msg__http_reason(code: int) -> str:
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
def acr_tls_msg__http_resp_wire(code: int, ct: str, body: str) -> str:
    return ("HTTP/1.1 " + acr_tls_msg__number_to_string(code) + " " + acr_tls_msg__http_reason(code) + "\r\n" + "Content-Type: " + ct + "\r\n" + "Content-Length: " + acr_tls_msg__number_to_string(al_len(body)) + "\r\n" + "Connection: close\r\n\r\n" + body)

# Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string) or a Content-Type
# that is not one header field value becomes a 500, so handler output that echoes request data can never
# split the response or inject headers.
def acr_tls_msg__build_http_resp(resp: AcrTlsMsg__TlsHttpResp) -> str:
    status = (resp.get(sym(":status")) if (sym(":status") in resp) else 200)
    body = (resp.get(sym(":body")) if (sym(":body") in resp) else "")
    ct = (resp.get(sym(":content-type")) if (sym(":content-type") in resp) else "text/plain")
    code = (status if (numberp(status) and (status >= 100) and (status <= 999)) else (decimal_at(status, 0, 0) if (stringp(status) and
        al_num_eq(al_len(status), 3) and
        al_truthy(acr_tls_msg__http_digits_ok(status, 0)) and
        (not al_num_eq(al_at(status, 0), 48))) else -1))
    if ((code > 0) and (al_len(ct) > 0) and al_truthy(acr_tls_msg__http_value_ok(ct, 0))):
        return acr_tls_msg__http_resp_wire(code, ct, body)
    else:
        return acr_tls_msg__http_resp_wire(500, "text/plain", "Internal Server Error")

# Find the offset after the HTTP header terminator, or -1 when incomplete.
def acr_tls_msg__find_http_body_start(resp: str, i: int) -> int:
    end = string_find(resp, "\r\n\r\n", i)
    if (end < 0):
        return -1
    else:
        return al_wrap((end + 4))

# Accept only trailing spaces/tabs after the decimal header value.
# local
def acr_tls_msg__http_ows_only(s: str, i: int, end: int) -> bool:
    return (
        True
        if al_num_eq(i, end)
        else (
            lambda c:
                (
                    acr_tls_msg__http_ows_only(s, al_wrap((i + 1)), end)
                    if (al_num_eq(c, 32) or al_num_eq(c, 9))
                    else None
                )
        )(al_at(s, i))
    )

# Parse a bounded decimal Content-Length with optional whitespace on either side.
# local
def acr_tls_msg__parse_cl_digits(s: str, i: int, end: int, acc: int, seen: bool) -> int:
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
                    return acr_tls_msg__parse_cl_digits(s, al_wrap((i + 1)), end, v, True)
        elif (al_num_eq(c, 32) or al_num_eq(c, 9)):
            if al_truthy(seen):
                if al_truthy(acr_tls_msg__http_ows_only(s, al_wrap((i + 1)), end)):
                    return acc
                else:
                    return -1
            else:
                return acr_tls_msg__parse_cl_digits(s, al_wrap((i + 1)), end, acc, None)
        else:
            return -1

# Case-insensitive prefix check for "content-length:" at s[i..end).
# local
def acr_tls_msg__is_cl_header_at(s: str, i: int, end: int, pat: str, j: int) -> bool:
    if (j >= al_len(pat)):
        return True
    elif (al_wrap((i + j)) >= end):
        return None
    else:
        c = al_at(s, al_wrap((i + j)))
        lc = (al_wrap((c + 32)) if ((c >= 65) and (c <= 90)) else c)
        if al_num_eq(lc, al_at(pat, j)):
            return acr_tls_msg__is_cl_header_at(s, i, end, pat, al_wrap((j + 1)))
        else:
            return None

# Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
# Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
def acr_tls_msg__parse_http_content_length(hdrs: str, i: int, end: int, found: int) -> int:
    if (i >= end):
        return found
    else:
        nl0 = bytes_find_byte(hdrs, i, 10)
        next_i = (end if ((nl0 < 0) or (nl0 >= end)) else al_wrap((nl0 + 1)))
        if al_truthy(acr_tls_msg__is_cl_header_at(hdrs, i, end, "transfer-encoding:", 0)):
            return -1
        elif al_truthy(acr_tls_msg__is_cl_header_at(hdrs, i, end, "content-length:", 0)):
            if (not al_num_eq(found, -2)):
                return -1
            else:
                v = (
                    -1
                    if ((nl0 < al_wrap((i + 16))) or (not al_num_eq(al_at(hdrs, al_wrap((nl0 - 1))), 13)))
                    else acr_tls_msg__parse_cl_digits(hdrs, al_wrap((i + 15)), al_wrap((nl0 - 1)), 0, None)
                )
                if (v < 0):
                    return -1
                else:
                    return acr_tls_msg__parse_http_content_length(hdrs, next_i, end, v)
        else:
            return acr_tls_msg__parse_http_content_length(hdrs, next_i, end, found)

# Return t if every byte of s[i..n) is printable non-whitespace ASCII (safe for HTTP request line/Host).
# local
def acr_tls_msg__https_wire_atom_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy((lambda b: (al_bool((b <= 32)) or al_bool(al_num_eq(b, 127))))(al_at(s, i))):
        return None
    else:
        return acr_tls_msg__https_wire_atom_loop(s, al_wrap((i + 1)), n)

# Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes.
def acr_tls_msg__https_wire_atom_p(s: str) -> bool:
    return (acr_tls_msg__https_wire_atom_loop(s, 0, al_len(s)) if (al_len(s) > 0) else None)

# A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
# empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
# request or response line.
def acr_tls_msg__https_self_check() -> bool:
    a1 = acr_tls_msg__http_acc_push(acr_tls_msg__http_acc_new(), "GET / HTTP/1.1\r\nContent-Length: 3\r", 4194304)
    a2 = (None if (a1 is None) else acr_tls_msg__http_acc_push(a1, "\n\r", 4194304))
    a3 = (None if (a2 is None) else acr_tls_msg__http_acc_push(a2, "\nab", 4194304))
    a4 = (None if (a3 is None) else acr_tls_msg__http_acc_push(a3, "c", 4194304))
    a5 = (None if (a4 is None) else acr_tls_msg__http_acc_push(a4, "", 4194304))
    bad_ct = acr_tls_msg__build_http_resp({sym(":status"): "200", sym(":content-type"): "text/html\r\nSet-Cookie: a=b", sym(":body"): "x"})
    ok = acr_tls_msg__build_http_resp({sym(":status"): "404", sym(":body"): "none"})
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
                                                                                    al_bool((not al_truthy(acr_tls_msg__https_wire_atom_p("/a\r\nX: y")))) and
                                                                                    al_bool((not al_truthy(acr_tls_msg__https_wire_atom_p("GE T"))))
                                                                                )
                                                                                if al_truthy(acr_tls_msg__https_wire_atom_p("/ok?x=1"))
                                                                                else None
                                                                            )
                                                                            if al_num_eq(string_find(
                                                                                acr_tls_msg__build_http_resp({sym(":status"): "2x0", sym(":body"): ""}),
                                                                                "HTTP/1.1 500 ",
                                                                                0
                                                                            ), 0)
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
                                                            if (acr_tls_msg__http_acc_push(acr_tls_msg__http_acc_new(), "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n", 4194304) is None)
                                                            else None
                                                        )
                                                        if (acr_tls_msg__http_acc_push(acr_tls_msg__http_acc_new(), "POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n", 4194304) is None)
                                                        else None
                                                    )
                                                    if (acr_tls_msg__http_acc_push(acr_tls_msg__http_acc_new(), zero_bytes(65537), 4194304) is None)
                                                    else None
                                                )
                                                if al_num_eq(al_len(acr_tls_msg__httpacc_chunks(a5)), al_len(acr_tls_msg__httpacc_chunks(a4)))
                                                else None
                                            )
                                            if al_num_eq(acr_tls_msg__httpacc_total(a5), 40)
                                            else None
                                        )
                                        if (not (a5 is None))
                                        else None
                                    )
                                    if al_equal(al_sub(acr_tls_msg__http_acc_bytes(a4), 0, 40), "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc")
                                    else None
                                )
                                if (not (a4 is None))
                                else None
                            )
                            if al_num_eq(acr_tls_msg__httpacc_total(a3), 39)
                            else None
                        )
                        if al_num_eq(acr_tls_msg__httpacc_want(a3), 40)
                        else None
                    )
                    if al_num_eq(acr_tls_msg__httpacc_body_start(a3), 37)
                    else None
                )
                if (not (a3 is None))
                else None
            )
            if (acr_tls_msg__httpacc_body_start(a2) < 0)
            else None
        )
        if (not (a2 is None))
        else None
    )

# Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110.
def acr_tls_msg__https_host_header(sni: str) -> str:
    if ((bytes_find_byte(sni, 0, 58) >= 0) and
        (not ((al_len(sni) >= 2) and
            al_num_eq(al_at(sni, 0), 91) and
            al_num_eq(al_at(sni, al_wrap((al_len(sni) - 1))), 93)))):
        return ("[" + sni + "]")
    else:
        return sni

