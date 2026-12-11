# [Alien pure view (python) | 28 fns, 3 structs | 0 effectful]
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

# module acr_tls_psk

# export: tlsclientticket, make-tlsclientticket, tlsclientticket-cipher, tlsclientticket-psk, tlsclientticket-peer-cert, tlsclientticket-alpn, tlsserverticket, make-tlsserverticket, tlsserverticket-psk, tlsserverticket-peer-cert, tlschpsk, tls-psk-max-lifetime, tls-psk-len, tls-psk-derive-hs-secrets, tls-psk-resumption-master, tls-psk-from-nonce, tls-psk-binder-key, tls-psk-compute-binder, tls-psk-kex-modes-ext, tls-psk-seal-server-ticket, tls-psk-open-server-ticket, tls-psk-build-nst, tls-psk-parse-nst, tls-psk-encode-client-ticket, tls-psk-decode-client-ticket, tls-psk-client-fresh-p, tls-psk-append-ch-ext, tls-psk-parse-ch-ext, tls-psk-check-last-ext, tls-psk-select-identity, tls-psk-ticket-key-32

import acr_tls_crypto

# RFC 8446 §4.6.1 maximum ticket_lifetime: 7 days (604800 seconds).
def acr_tls_psk__tls_psk_max_lifetime() -> int:
    return 604800

# Client-side stored resumption ticket parsed from NewSessionTicket + handshake state.
@dataclass(frozen=True)
class AcrTlsPsk__TLSClientTicket:
    cipher: int
    received_at: int
    lifetime: int
    age_add: int
    psk: str
    alpn: str
    ticket: str
    peer_cert: str

# Decrypted and authenticated server-side ticket payload.
@dataclass(frozen=True)
class AcrTlsPsk__TLSServerTicket:
    cipher: int
    issued_at: int
    lifetime: int
    age_add: int
    psk: str
    alpn: str
    peer_cert: str

# Parsed ClientHello pre_shared_key extension: identities (list of (identity . obfuscated-age)),
# binders (list of binder strings), and truncated ClientHello byte length for binder HMAC.
@dataclass(frozen=True)
class AcrTlsPsk__TLSChPsk:
    identities: list[tuple[str, int]]
    binders: list[str]
    trunc_len: int

# Encode an unsigned 64-bit non-negative integer as 8 big-endian bytes.
# local
def acr_tls_psk__u64_be(v: int) -> str:
    return (bytes_u32_be((v >> 32)) + bytes_u32_be((v & 4294967295)))

# Decode 8 big-endian bytes at offset off as a fixnum (valid for epoch timestamps).
# local
def acr_tls_psk__u64_be_at(s: str, off: int) -> int:
    return (al_wrap((bytes_u32be_at(s, off) << 32)) | bytes_u32be_at(s, al_wrap((off + 4))))

# Derive a 32-byte server ticket encryption key from a raw 32-byte key or arbitrary passphrase.
def acr_tls_psk__tls_psk_ticket_key_32(raw: str) -> str:
    if al_num_eq(al_len(raw), 32):
        return raw
    else:
        return sha256(("alien-tls13-ticket-key:" + raw))

# Resumption PSK length (the suite's Hash.length): 48 for TLS_AES_256_GCM_SHA384, else 32.
def acr_tls_psk__tls_psk_len(cipher: int) -> int:
    return tls_cipher_hash_len(cipher)

# Hash length of a secret: 48 for a SHA-384 secret, 32 for any other.
# local
def acr_tls_psk__secret_hl(secret: str) -> int:
    if al_num_eq(al_len(secret), 48):
        return 48
    else:
        return 32

# Derive cipher's TLS 1.3 handshake secrets and record keys from a Hash.length PSK ("" for a full handshake,
# which uses the all-zero PSK) and the (EC)DHE shared secret (psk_dhe_ke forward secrecy).
def acr_tls_psk__tls_psk_derive_hs_secrets(psk: str, shared: str, ch_sh_hash: str, cipher: int) -> dict[str, str]:
    hl = tls_cipher_hash_len(cipher)
    early = hkdf_extract_h(hl, zero_bytes(hl), (zero_bytes(hl) if al_equal(psk, "") else psk))
    derived = derive_secret_h(hl, early, "derived", "")
    hs = hkdf_extract_h(hl, derived, shared)
    c_hs = hkdf_expand_label_h(hl, hs, "c hs traffic", ch_sh_hash, hl)
    s_hs = hkdf_expand_label_h(hl, hs, "s hs traffic", ch_sh_hash, hl)
    return {
        sym("hs-secret"): hs,
        sym("c-hs"): c_hs,
        sym("s-hs"): s_hs,
        sym("c-key"): tls_traffic_key(cipher, c_hs),
        sym("c-iv"): tls_traffic_iv(cipher, c_hs),
        sym("s-key"): tls_traffic_key(cipher, s_hs),
        sym("s-iv"): tls_traffic_iv(cipher, s_hs)
    }

# Derive resumption_master_secret from handshake_secret and transcript hash through client Finished.
def acr_tls_psk__tls_psk_resumption_master(hs_secret: str, full_th: str) -> str:
    hl = acr_tls_psk__secret_hl(hs_secret)
    derived = derive_secret_h(hl, hs_secret, "derived", "")
    master = hkdf_extract_h(hl, derived, zero_bytes(hl))
    return hkdf_expand_label_h(hl, master, "res master", full_th, hl)

# Derive per-ticket resumption PSK: HKDF-Expand-Label(resumption_master_secret, "resumption", nonce, Hash.length).
def acr_tls_psk__tls_psk_from_nonce(res_master: str, nonce: str) -> str:
    hl = acr_tls_psk__secret_hl(res_master)
    return hkdf_expand_label_h(hl, res_master, "resumption", nonce, hl)

# Derive the resumption PSK binder finished_key from a 32- or 48-byte PSK (RFC 8446 §4.2.11.2).
def acr_tls_psk__tls_psk_binder_key(psk: str) -> str:
    hl = acr_tls_psk__secret_hl(psk)
    early = hkdf_extract_h(hl, zero_bytes(hl), psk)
    bkey = derive_secret_h(hl, early, "res binder", "")
    return hkdf_expand_label_h(hl, bkey, "finished", "", hl)

# Compute the Hash.length PSK binder HMAC over the truncated ClientHello transcript hash.
def acr_tls_psk__tls_psk_compute_binder(psk: str, trunc_th: str) -> str:
    return tls_hmac(acr_tls_psk__secret_hl(psk), acr_tls_psk__tls_psk_binder_key(psk), trunc_th)

# Seal a server ticket blob with ChaCha20-Poly1305 under ticket-key and a 12-byte random nonce.
def acr_tls_psk__tls_psk_seal_server_ticket(ticket_key: str, nonce12: str, tkt: AcrTlsPsk__TLSServerTicket) -> str:
    alpn = acr_tls_psk__tlsserverticket_alpn(tkt)
    peer = acr_tls_psk__tlsserverticket_peer_cert(tkt)
    pt = ("ATK1" + bytes_u16_be(acr_tls_psk__tlsserverticket_cipher(tkt)) + acr_tls_psk__u64_be(acr_tls_psk__tlsserverticket_issued_at(tkt)) + bytes_u32_be(acr_tls_psk__tlsserverticket_lifetime(tkt)) + bytes_u32_be(acr_tls_psk__tlsserverticket_age_add(tkt)) + acr_tls_psk__tlsserverticket_psk(tkt) + bytes_u16_be(al_len(alpn)) + alpn + bytes_u32_be(al_len(peer)) + peer)
    return (nonce12 + bytes_chacha20_poly1305_seal(ticket_key, nonce12, "alien-tls13-ticket-v1", pt))

# Unseal and validate a server ticket blob; returns nil on tamper, wrong key, bad format, or expiry.
def acr_tls_psk__tls_psk_open_server_ticket(ticket_key: str, blob: str, now_sec: int) -> AcrTlsPsk__TLSServerTicket | None:
    if (al_len(blob) < 88):
        return None
    else:
        nonce = al_sub(blob, 0, 12)
        ct = al_sub(blob, 12, al_len(blob))
        pt = bytes_chacha20_poly1305_open(ticket_key, nonce, "alien-tls13-ticket-v1", ct)
        pl = (32 if ((pt is None) or (al_len(pt) < 6)) else acr_tls_psk__tls_psk_len(u16_be_at(pt, 4)))
        if ((pt is None) or (al_len(pt) < al_wrap((28 + pl))) or (not al_equal(al_sub(pt, 0, 4), "ATK1"))):
            return None
        else:
            cipher = u16_be_at(pt, 4)
            issued = acr_tls_psk__u64_be_at(pt, 6)
            life = bytes_u32be_at(pt, 14)
            age_add = bytes_u32be_at(pt, 18)
            psk = al_sub(pt, 22, al_wrap((22 + pl)))
            alen = u16_be_at(pt, al_wrap((22 + pl)))
            p_off = al_wrap((al_wrap((24 + pl)) + alen))
            if ((life > acr_tls_psk__tls_psk_max_lifetime()) or
                (life <= 0) or
                (issued < 0) or
                (now_sec < issued) or
                (al_wrap((now_sec - issued)) >= life) or
                (al_wrap((p_off + 4)) > al_len(pt))):
                return None
            else:
                alpn = al_sub(pt, al_wrap((24 + pl)), p_off)
                plen = bytes_u32be_at(pt, p_off)
                p_end = al_wrap((al_wrap((p_off + 4)) + plen))
                if (not al_num_eq(p_end, al_len(pt))):
                    return None
                else:
                    return acr_tls_psk__make_tlsserverticket(
                        cipher,
                        issued,
                        life,
                        age_add,
                        psk,
                        alpn,
                        al_sub(pt, al_wrap((p_off + 4)), p_end)
                    )

# Build a RFC 8446 §4.6.1 NewSessionTicket handshake message (type 4).
def acr_tls_psk__tls_psk_build_nst(lifetime: int, age_add: int, nonce: str, ticket: str) -> str:
    life = (
        acr_tls_psk__tls_psk_max_lifetime()
        if (lifetime > acr_tls_psk__tls_psk_max_lifetime())
        else lifetime
    )
    body = (bytes_u32_be(life) + bytes_u32_be(age_add) + bytes_byte(al_len(nonce)) + nonce + bytes_u16_be(al_len(ticket)) + ticket + bytes_u16_be(0))
    return (bytes_byte(4) + bytes_u24_be(al_len(body)) + body)

# Parse a validated NewSessionTicket handshake message (type 4) into a TLSClientTicket.
# Rejects lifetime == 0 or lifetime > 604800 (7 days, RFC 8446 §4.6.1).
def acr_tls_psk__tls_psk_parse_nst(msg: str, res_master: str, cipher: int, alpn: str, peer_cert: str, now_sec: int) -> AcrTlsPsk__TLSClientTicket | None:
    n = al_len(msg)
    if ((n < 17) or
        (not al_num_eq(al_at(msg, 0), 4)) or
        (not al_num_eq(al_len(res_master), acr_tls_psk__tls_psk_len(cipher)))):
        return None
    else:
        life = bytes_u32be_at(msg, 4)
        age_add = bytes_u32be_at(msg, 8)
        nlen = al_at(msg, 12)
        t_off = al_wrap((13 + nlen))
        if ((life <= 0) or (life > acr_tls_psk__tls_psk_max_lifetime()) or (al_wrap((t_off + 2)) > n)):
            return None
        else:
            nonce = al_sub(msg, 13, t_off)
            tlen = u16_be_at(msg, t_off)
            e_off = al_wrap((al_wrap((t_off + 2)) + tlen))
            if (al_num_eq(tlen, 0) or (al_wrap((e_off + 2)) > n)):
                return None
            else:
                psk = acr_tls_psk__tls_psk_from_nonce(res_master, nonce)
                tkt = al_sub(msg, al_wrap((t_off + 2)), e_off)
                return acr_tls_psk__make_tlsclientticket(cipher, now_sec, life, age_add, psk, alpn, tkt, peer_cert)

# Serialize a TLSClientTicket to an opaque binary string for caller storage.
def acr_tls_psk__tls_psk_encode_client_ticket(tkt: AcrTlsPsk__TLSClientTicket) -> str:
    alpn = acr_tls_psk__tlsclientticket_alpn(tkt)
    blob = acr_tls_psk__tlsclientticket_ticket(tkt)
    peer = acr_tls_psk__tlsclientticket_peer_cert(tkt)
    return ("ACT1" + bytes_u16_be(acr_tls_psk__tlsclientticket_cipher(tkt)) + acr_tls_psk__u64_be(acr_tls_psk__tlsclientticket_received_at(tkt)) + bytes_u32_be(acr_tls_psk__tlsclientticket_lifetime(tkt)) + bytes_u32_be(acr_tls_psk__tlsclientticket_age_add(tkt)) + acr_tls_psk__tlsclientticket_psk(tkt) + bytes_u16_be(al_len(alpn)) + alpn + bytes_u16_be(al_len(blob)) + blob + bytes_u32_be(al_len(peer)) + peer)

# Keep cached tickets usable only inside their original wall-clock lifetime.
def acr_tls_psk__tls_psk_client_fresh_p(tkt: AcrTlsPsk__TLSClientTicket, now_sec: int) -> bool:
    received = acr_tls_psk__tlsclientticket_received_at(tkt)
    return (
        al_bool((received >= 0)) and
        (
            al_bool((now_sec >= received)) and
            al_bool((al_wrap((now_sec - received)) < acr_tls_psk__tlsclientticket_lifetime(tkt)))
        )
    )

# Deserialize a TLSClientTicket from a binary string; returns nil if malformed or expired.
def acr_tls_psk__tls_psk_decode_client_ticket(s: str, now_sec: int) -> AcrTlsPsk__TLSClientTicket | None:
    if ((al_len(s) < 62) or
        (not al_equal(al_sub(s, 0, 4), "ACT1")) or
        (al_len(s) < al_wrap((30 + acr_tls_psk__tls_psk_len(u16_be_at(s, 4)))))):
        return None
    else:
        cipher = u16_be_at(s, 4)
        pl = acr_tls_psk__tls_psk_len(cipher)
        recv_at = acr_tls_psk__u64_be_at(s, 6)
        life = bytes_u32be_at(s, 14)
        age_add = bytes_u32be_at(s, 18)
        psk = al_sub(s, 22, al_wrap((22 + pl)))
        alen = u16_be_at(s, al_wrap((22 + pl)))
        b_off = al_wrap((al_wrap((24 + pl)) + alen))
        if ((life <= 0) or
            (life > acr_tls_psk__tls_psk_max_lifetime()) or
            (recv_at < 0) or
            (now_sec < recv_at) or
            (al_wrap((now_sec - recv_at)) >= life) or
            (al_wrap((b_off + 2)) > al_len(s))):
            return None
        else:
            alpn = al_sub(s, al_wrap((24 + pl)), b_off)
            blen = u16_be_at(s, b_off)
            p_off = al_wrap((al_wrap((b_off + 2)) + blen))
            if (al_num_eq(blen, 0) or (al_wrap((p_off + 4)) > al_len(s))):
                return None
            else:
                blob = al_sub(s, al_wrap((b_off + 2)), p_off)
                plen = bytes_u32be_at(s, p_off)
                p_end = al_wrap((al_wrap((p_off + 4)) + plen))
                if (not al_num_eq(p_end, al_len(s))):
                    return None
                else:
                    return acr_tls_psk__make_tlsclientticket(
                        cipher,
                        recv_at,
                        life,
                        age_add,
                        psk,
                        alpn,
                        blob,
                        al_sub(s, al_wrap((p_off + 4)), p_end)
                    )

# Build psk_key_exchange_modes extension (45) offering only psk_dhe_ke (1).
def acr_tls_psk__tls_psk_kex_modes_ext() -> str:
    return (bytes_u16_be(45) + bytes_u16_be(2) + bytes_byte(1) + bytes_byte(1))

# Append psk_key_exchange_modes (45) + pre_shared_key (41, LAST extension!) to an existing ClientHello
# message and fill the exact binder HMAC over the truncated transcript (prefix || truncated ClientHello),
# hashed with the ticket suite's hash (binder length bl = Hash.length).
def acr_tls_psk__tls_psk_append_ch_ext(ch_base: str, tkt: AcrTlsPsk__TLSClientTicket, now_sec: int, transcript_pfx: str) -> str:
    bl = acr_tls_psk__tls_psk_len(acr_tls_psk__tlsclientticket_cipher(tkt))
    age_s = al_wrap((now_sec - acr_tls_psk__tlsclientticket_received_at(tkt)))
    age_ms = (0 if (age_s < 0) else al_wrap((age_s * 1000)))
    obf_age = (al_wrap((age_ms + acr_tls_psk__tlsclientticket_age_add(tkt))) & 4294967295)
    ident = acr_tls_psk__tlsclientticket_ticket(tkt)
    id_entry = (bytes_u16_be(al_len(ident)) + ident + bytes_u32_be(obf_age))
    psk_ext_len = al_wrap((al_wrap((2 + al_len(id_entry))) + al_wrap((3 + bl))))
    psk_prefix = (acr_tls_psk__tls_psk_kex_modes_ext() + bytes_u16_be(41) + bytes_u16_be(psk_ext_len) + bytes_u16_be(al_len(id_entry)) + id_entry)
    add_total = al_wrap((al_len(psk_prefix) + al_wrap((3 + bl))))
    sid_len = al_at(ch_base, 38)
    cs_off = al_wrap((39 + sid_len))
    cs_len = u16_be_at(ch_base, cs_off)
    comp_off = al_wrap((al_wrap((cs_off + 2)) + cs_len))
    comp_len = al_at(ch_base, comp_off)
    ext_len_off = al_wrap((al_wrap((comp_off + 1)) + comp_len))
    old_ext_len = u16_be_at(ch_base, ext_len_off)
    new_ext_len = al_wrap((old_ext_len + add_total))
    old_body_len = u24_be_at(ch_base, 1)
    new_body_len = al_wrap((old_body_len + add_total))
    if (new_ext_len > 65535):
        return ch_base
    else:
        trunc_ch = (bytes_byte(1) + bytes_u24_be(new_body_len) + al_sub(ch_base, 4, ext_len_off) + bytes_u16_be(new_ext_len) + al_sub(ch_base, al_wrap((ext_len_off + 2)), al_len(ch_base)) + psk_prefix)
        binder = acr_tls_psk__tls_psk_compute_binder(acr_tls_psk__tlsclientticket_psk(tkt), tls_hash(bl, (transcript_pfx + trunc_ch)))
        return (trunc_ch + bytes_u16_be(al_wrap((1 + bl))) + bytes_byte(bl) + binder)

# Walk ClientHello extensions to verify extension 41 (if present) is strictly the LAST extension.
# local
def acr_tls_psk__tls_psk_last_ext_loop(ch: str, off: int, end: int, seen_psk: bool) -> bool:
    if al_num_eq(off, end):
        return True
    elif al_truthy(seen_psk):
        return None
    elif (al_wrap((off + 4)) > end):
        return None
    else:
        etype = u16_be_at(ch, off)
        elen = u16_be_at(ch, al_wrap((off + 2)))
        nxt = al_wrap((al_wrap((off + 4)) + elen))
        if (nxt > end):
            return None
        else:
            return acr_tls_psk__tls_psk_last_ext_loop(ch, nxt, end, al_bool(al_num_eq(etype, 41)))

# Return true iff ClientHello extensions are well-formed and pre_shared_key (41), if present, is last.
def acr_tls_psk__tls_psk_check_last_ext(ch: str) -> bool:
    if (al_len(ch) < 44):
        return None
    else:
        sid_len = al_at(ch, 38)
        cs_off = al_wrap((39 + sid_len))
        if (al_wrap((cs_off + 2)) > al_len(ch)):
            return None
        else:
            cs_len = u16_be_at(ch, cs_off)
            comp_off = al_wrap((al_wrap((cs_off + 2)) + cs_len))
            if (al_wrap((comp_off + 1)) > al_len(ch)):
                return None
            else:
                ext_off = al_wrap((al_wrap((comp_off + 1)) + al_at(ch, comp_off)))
                if (al_wrap((ext_off + 2)) > al_len(ch)):
                    return None
                else:
                    ext_end = al_wrap((al_wrap((ext_off + 2)) + u16_be_at(ch, ext_off)))
                    if (not al_num_eq(ext_end, al_len(ch))):
                        return None
                    else:
                        return acr_tls_psk__tls_psk_last_ext_loop(ch, al_wrap((ext_off + 2)), ext_end, None)

# Parse PskIdentity list inside pre_shared_key extension body.
# local
def acr_tls_psk__tls_psk_parse_ids(body: str, off: int, end: int, acc: list[tuple[str, int]]) -> list[tuple[str, int]] | None:
    if al_num_eq(off, end):
        return reverse(acc)
    elif (al_wrap((off + 6)) > end):
        return None
    else:
        ilen = u16_be_at(body, off)
        a_off = al_wrap((al_wrap((off + 2)) + ilen))
        nxt = al_wrap((a_off + 4))
        if (al_num_eq(ilen, 0) or (nxt > end)):
            return None
        else:
            return acr_tls_psk__tls_psk_parse_ids(body, nxt, end, cons(cons(al_sub(body, al_wrap((off + 2)), a_off), bytes_u32be_at(body, a_off)), acc))

# Parse PskBinderEntry list inside pre_shared_key extension body.
# local
def acr_tls_psk__tls_psk_parse_binders(body: str, off: int, end: int, acc: list[str]) -> list[str] | None:
    if al_num_eq(off, end):
        return reverse(acc)
    elif (off >= end):
        return None
    else:
        blen = al_at(body, off)
        nxt = al_wrap((al_wrap((off + 1)) + blen))
        if ((blen < 32) or (nxt > end)):
            return None
        else:
            return acr_tls_psk__tls_psk_parse_binders(body, nxt, end, cons(al_sub(body, al_wrap((off + 1)), nxt), acc))

# Parse ClientHello pre_shared_key extension body (verified to be the last extension in ch).
def acr_tls_psk__tls_psk_parse_ch_ext(ch: str, body: str) -> AcrTlsPsk__TLSChPsk | None:
    n = al_len(body)
    if (n < 6):
        return None
    else:
        ids_len = u16_be_at(body, 0)
        b_off = al_wrap((2 + ids_len))
        if (al_wrap((b_off + 2)) > n):
            return None
        else:
            b_len = u16_be_at(body, b_off)
            b_end = al_wrap((al_wrap((b_off + 2)) + b_len))
            if (not al_num_eq(b_end, n)):
                return None
            else:
                ids = acr_tls_psk__tls_psk_parse_ids(body, 2, b_off, None)
                binders = acr_tls_psk__tls_psk_parse_binders(body, al_wrap((b_off + 2)), b_end, None)
                if ((ids is None) or (binders is None) or (not al_num_eq(al_len(ids), al_len(binders)))):
                    return None
                else:
                    return acr_tls_psk__make_tlschpsk(ids, binders, al_wrap((al_len(ch) - al_wrap((2 + b_len)))))

# Unmask the uint32 wire age and compare with elapsed server time. Allow 10 seconds
# for ticket delivery, client/server clock granularity, and handshake transit.
# local
def acr_tls_psk__tls_psk_age_ok(tkt: AcrTlsPsk__TLSServerTicket, wire_age: int, now_sec: int) -> bool:
    age_ms = (al_wrap((wire_age - acr_tls_psk__tlsserverticket_age_add(tkt))) & 4294967295)
    elapsed_ms = al_wrap((al_wrap((now_sec - acr_tls_psk__tlsserverticket_issued_at(tkt))) * 1000))
    delta = al_wrap((age_ms - elapsed_ms))
    return (al_bool((delta >= -10000)) and al_bool((delta <= 10000)))

# Walk offered PSK identities/binders to select the first valid, unexpired, suite/ALPN-matching ticket and
# verify its binder in constant time. Returns (cons index TLSServerTicket), (cons -1 ticket) when the selected
# ticket's binder fails (RFC 8446 4.2.11: the server MUST abort), or nil when no ticket is usable.
# local
def acr_tls_psk__tls_psk_select_loop(ids: list[tuple[str, int]], binders: list[str], idx: int, ticket_key: str, trunc_th: str, cipher: int, alpn: str, require_client: bool, now_sec: int) -> tuple[int, AcrTlsPsk__TLSServerTicket] | None:
    if ((ids is None) or (binders is None)):
        return None
    else:
        blob = head(head(ids))
        binder = head(binders)
        tkt = acr_tls_psk__tls_psk_open_server_ticket(ticket_key, blob, now_sec)
        if ((not (tkt is None)) and
            al_truthy(acr_tls_psk__tls_psk_age_ok(tkt, tail(head(ids)), now_sec)) and
            al_num_eq(acr_tls_psk__tlsserverticket_cipher(tkt), cipher) and
            al_equal(acr_tls_psk__tlsserverticket_alpn(tkt), alpn) and
            ((not al_truthy(require_client)) or
                (not al_equal(acr_tls_psk__tlsserverticket_peer_cert(tkt), "")))):
            if al_truthy(bytes_ct_eq(
                binder,
                acr_tls_psk__tls_psk_compute_binder(acr_tls_psk__tlsserverticket_psk(tkt), trunc_th)
            )):
                return cons(idx, tkt)
            else:
                return cons(-1, tkt)
        else:
            return acr_tls_psk__tls_psk_select_loop(tail(ids), tail(binders), al_wrap((idx + 1)), ticket_key, trunc_th, cipher, alpn, require_client, now_sec)

# Select a matching PSK identity from ClientHello pre_shared_key extension; nil falls back to full handshake
# and a negative index means the selected ticket's binder failed (abort the handshake).
def acr_tls_psk__tls_psk_select_identity(ch_psk: AcrTlsPsk__TLSChPsk, ch: str, transcript_pfx: str, ticket_key: str, cipher: int, alpn: str, require_client: bool, now_sec: int) -> tuple[int, AcrTlsPsk__TLSServerTicket] | None:
    trunc_th = tls_th(cipher, (transcript_pfx + al_sub(ch, 0, acr_tls_psk__tlschpsk_trunc_len(ch_psk))))
    return acr_tls_psk__tls_psk_select_loop(acr_tls_psk__tlschpsk_identities(ch_psk), acr_tls_psk__tlschpsk_binders(ch_psk), 0, ticket_key, trunc_th, cipher, alpn, require_client, now_sec)

