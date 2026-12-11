# [Alien pure view (python) | 117 fns, 8 structs | 0 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# module acr_tls_sansio_core

# export: sansio-cs-aes128-gcm, sansio-cs-aes256-gcm, sansio-cs-chacha20, sansio-suite-gcm, sansio-suite-chacha, sansio-limit-gcm, sansio-limit-chacha, sansio-stage-ch-sent, sansio-stage-sh-done, sansio-stage-ee-done, sansio-stage-cert-done, sansio-stage-cv-done, sansio-stage-ready, sansiocfg, make-sansiocfg, sansiocfg-p, sansiocfg-tls-mode, sansiocfg-kex-policy, sansiocfg-sni, sansiocfg-alpn, sansiocfg-ca-ders, sansiocfg-pins, sansiocfg-tx-record-limit, sansiopeerinfo, make-sansiopeerinfo, sansiopeerinfo-p, sansiopeerinfo-leaf-pubkey, sansiopeerinfo-cert-verify-pubkey, sansiopeerinfo-san-dns, sansiopeerinfo-san-ip, sansiopeerinfo-san-ok, sansiopeerinfo-chain-ok, sansiopeerinfo-pin-ok, sansiopeerinfo-kex-hybrid, sansiopeerinfo-alpn, sansiopeerinfo-not-before-ms, sansiopeerinfo-not-after-ms, sansiopeerinfo-cert-count, sansiopeerinfo-cert-chain-bytes, sansiopeerinfo-cert-bounds, sansiopeerinfo-aead-limit, sansiocorectx, make-sansiocorectx, sansiocorectx-p, sansiocorectx-ctx-id, sansiocorectx-epoch, sansiocorectx-tx-seq, sansiocorectx-rx-seq, sansiocorectx-aead-limit, sansiocorectx-suite-id, sansiocorectx-wiped, sansiocorectx-slot-handle, sansiocorectx-hs-state, sansioappev, sansevnone, sansevplaintext, sansevclosenotify, sansevkeyupdate, sansevfatalalert, sansiostep, sansstepok, sansstepdone, sansstepretry, sansstepfatal, sansio-wipe-ctx-slots!, sansio-ctx-slots-live-p, sansio-init-ch, sansio-on-hs-record, sansio-open-app, sansio-seal-app, sansio-seal-key-update, sansio-seal-close-notify, sansio-scrub-ctx!, sansio-x509-pubkey-pin, sansio-build-server-flight, sansio-self-test-fixture, sansio-build-record, sansio-tls-nonce, sansio-hkdf-label

import result as r

import acr_tls_crypto as tc

import acr_tls_pqc as pqc

import crypto as c

import crypto_mlkem as kem

import x509 as x509

import x509_ext as xext

import x509_verify as xver

import x509_crypto as xc

import x509_pqc as xpqc

# IANA TLS 1.3 cipher suite identifiers.
def acr_tls_sansio_core__sansio_cs_aes128_gcm() -> int:
    return 4865

# IANA TLS_AES_256_GCM_SHA384 (0x1302).
def acr_tls_sansio_core__sansio_cs_aes256_gcm() -> int:
    return 4866

# IANA TLS_CHACHA20_POLY1305_SHA256 (0x1303).
def acr_tls_sansio_core__sansio_cs_chacha20() -> int:
    return 4867

# OsNet cipher-suite-id constants (1 = AES-GCM, 2 = ChaCha20-Poly1305).
def acr_tls_sansio_core__sansio_suite_gcm() -> int:
    return 1

# OsNet cipher-suite-id for ChaCha20-Poly1305.
def acr_tls_sansio_core__sansio_suite_chacha() -> int:
    return 2

# Per-key AEAD sequence ceilings matching os_net_tls_access (2^23 GCM, 2^48 - 1 ChaCha20).
def acr_tls_sansio_core__sansio_limit_gcm() -> int:
    return 8388608

# Per-key AEAD sequence ceiling for ChaCha20-Poly1305 (2^48 - 1).
def acr_tls_sansio_core__sansio_limit_chacha() -> int:
    return 281474976710655

# Handshake progression stages encoded in hs-state.
def acr_tls_sansio_core__sansio_stage_ch_sent() -> int:
    return 1

# ServerHello verified; handshake secrets installed in SecretSlots.
def acr_tls_sansio_core__sansio_stage_sh_done() -> int:
    return 2

# EncryptedExtensions verified.
def acr_tls_sansio_core__sansio_stage_ee_done() -> int:
    return 3

# Server Certificate message parsed.
def acr_tls_sansio_core__sansio_stage_cert_done() -> int:
    return 4

# Server CertificateVerify signature verified against leaf key.
def acr_tls_sansio_core__sansio_stage_cv_done() -> int:
    return 5

# Handshake complete; application SecretSlots installed.
def acr_tls_sansio_core__sansio_stage_ready() -> int:
    return 6

# Hard resource caps aligned with RFC 8446 and os_net_tls_native.
# local
def acr_tls_sansio_core__max_plaintext() -> int:
    return 16384

# local
def acr_tls_sansio_core__max_ciphertext() -> int:
    return 16640

# local
def acr_tls_sansio_core__max_transcript() -> int:
    return 24576

# local
def acr_tls_sansio_core__max_hs_frag() -> int:
    return 16384

# local
def acr_tls_sansio_core__max_cert_chain_bytes() -> int:
    return 12288

# local
def acr_tls_sansio_core__max_classical_certs() -> int:
    return 4

# local
def acr_tls_sansio_core__max_pqc_certs() -> int:
    return 2

# TLS NamedGroup identifiers (RFC 8446 & draft-ietf-tls-ecdhe-mlkem).
# local
def acr_tls_sansio_core__grp_x25519() -> int:
    return 29

# local
def acr_tls_sansio_core__grp_x25519_mlkem768() -> int:
    return 4588

# Client configuration projected from TlsSansIoConfig.
@dataclass(frozen=True)
class AcrTlsSansioCore__SansIoCfg:
    tls_mode: int
    kex_policy: int
    sni: str
    alpn: str
    ca_ders: list[str]
    pins: list[str]
    tx_record_limit: int

# Authenticated server certificate and session facts produced on HANDSHAKE_DONE.
@dataclass(frozen=True)
class AcrTlsSansioCore__SansIoPeerInfo:
    leaf_pubkey: str
    cert_verify_pubkey: str
    san_dns: list[str]
    san_ip: list[str]
    san_ok: bool
    chain_ok: bool
    pin_ok: bool
    kex_hybrid: bool
    alpn: str
    not_before_ms: int
    not_after_ms: int
    cert_count: int
    cert_chain_bytes: int
    cert_bounds: list[tuple[int, int]]
    aead_limit: int

# Core affine session context mirroring TlsCryptoCtx + opaque non-secret hs-state.
@dataclass(frozen=True)
class AcrTlsSansioCore__SansIoCoreCtx:
    ctx_id: int
    epoch: int
    tx_seq: int
    rx_seq: int
    aead_limit: int
    suite_id: int
    wiped: bool
    slot_handle: int
    hs_state: str

# Decrypted post-handshake application/control event emitted ONLY post-AEAD.
@dataclass(frozen=True)
class AcrTlsSansioCore__SansEvNone:
    pass

@dataclass(frozen=True)
class AcrTlsSansioCore__SansEvPlaintext:
    data: str

@dataclass(frozen=True)
class AcrTlsSansioCore__SansEvCloseNotify:
    pass

@dataclass(frozen=True)
class AcrTlsSansioCore__SansEvKeyUpdate:
    update_req: bool

@dataclass(frozen=True)
class AcrTlsSansioCore__SansEvFatalAlert:
    desc: int

AcrTlsSansioCore__SansIoAppEv = AcrTlsSansioCore__SansEvNone | AcrTlsSansioCore__SansEvPlaintext | AcrTlsSansioCore__SansEvCloseNotify | AcrTlsSansioCore__SansEvKeyUpdate | AcrTlsSansioCore__SansEvFatalAlert

# Disjoint affine outcome for every core operation.
@dataclass(frozen=True)
class AcrTlsSansioCore__SansStepOk:
    ctx: AcrTlsSansioCore__SansIoCoreCtx
    out_bytes: str
    ev: AcrTlsSansioCore__SansIoAppEv

@dataclass(frozen=True)
class AcrTlsSansioCore__SansStepDone:
    ctx: AcrTlsSansioCore__SansIoCoreCtx
    out_bytes: str
    peer: AcrTlsSansioCore__SansIoPeerInfo

@dataclass(frozen=True)
class AcrTlsSansioCore__SansStepRetry:
    ctx: AcrTlsSansioCore__SansIoCoreCtx
    code: str

@dataclass(frozen=True)
class AcrTlsSansioCore__SansStepFatal:
    ctx_id: int
    code: str

AcrTlsSansioCore__SansIoStep = AcrTlsSansioCore__SansStepOk | AcrTlsSansioCore__SansStepDone | AcrTlsSansioCore__SansStepRetry | AcrTlsSansioCore__SansStepFatal

# Internal unpacked handshake progress blob (zero plaintext secret keys).
@dataclass(frozen=True)
class AcrTlsSansioCore__HsState:
    stage: int
    kex_hybrid: bool
    hs_rx_seq: int
    wrapped_sec: str
    transcript: str
    frag_buf: str
    alpn: str
    cert_ders: list[str]
    cv_pubkey: str

# Unpacked 4-slot SecretSlot handle bag + 2-bit cipher tag (zero secret bytes).
@dataclass(frozen=True)
class AcrTlsSansioCore__SlotBag:
    ctag: int
    s0: int
    s1: int
    s2: int
    s3: int

# Append a 16-bit big-endian unsigned integer to an affine strbuf.
# local
# !unique: sb: !strbuf, -> !strbuf
def acr_tls_sansio_core__push_u16_be(sb: Strbuf, v: int) -> Strbuf:
    s1: Strbuf = strbuf_push_byte_bang(sb, ((v >> 8) & 255))  # !unique
    return strbuf_push_byte_bang(s1, (v & 255))

# Append a 24-bit big-endian unsigned integer to an affine strbuf.
# local
# !unique: sb: !strbuf, -> !strbuf
def acr_tls_sansio_core__push_u24_be(sb: Strbuf, v: int) -> Strbuf:
    s1: Strbuf = strbuf_push_byte_bang(sb, ((v >> 16) & 255))  # !unique
    s2: Strbuf = strbuf_push_byte_bang(s1, ((v >> 8) & 255))  # !unique
    return strbuf_push_byte_bang(s2, (v & 255))

# Append a 32-bit big-endian unsigned integer to an affine strbuf.
# local
# !unique: sb: !strbuf, -> !strbuf
def acr_tls_sansio_core__push_u32_be(sb: Strbuf, v: int) -> Strbuf:
    s1: Strbuf = strbuf_push_byte_bang(sb, ((v >> 24) & 255))  # !unique
    s2: Strbuf = strbuf_push_byte_bang(s1, ((v >> 16) & 255))  # !unique
    s3: Strbuf = strbuf_push_byte_bang(s2, ((v >> 8) & 255))  # !unique
    return strbuf_push_byte_bang(s3, (v & 255))

# Append a 16-bit little-endian unsigned integer to an affine strbuf.
# local
# !unique: sb: !strbuf, -> !strbuf
def acr_tls_sansio_core__push_u16_le(sb: Strbuf, v: int) -> Strbuf:
    s1: Strbuf = strbuf_push_byte_bang(sb, (v & 255))  # !unique
    return strbuf_push_byte_bang(s1, ((v >> 8) & 255))

# Append a 64-bit little-endian unsigned integer to an affine strbuf.
# local
# !unique: sb: !strbuf, -> !strbuf
def acr_tls_sansio_core__push_u64_le(sb: Strbuf, v: int) -> Strbuf:
    s1: Strbuf = strbuf_push_byte_bang(sb, (v & 255))  # !unique
    s2: Strbuf = strbuf_push_byte_bang(s1, ((v >> 8) & 255))  # !unique
    s3: Strbuf = strbuf_push_byte_bang(s2, ((v >> 16) & 255))  # !unique
    s4: Strbuf = strbuf_push_byte_bang(s3, ((v >> 24) & 255))  # !unique
    s5: Strbuf = strbuf_push_byte_bang(s4, ((v >> 32) & 255))  # !unique
    s6: Strbuf = strbuf_push_byte_bang(s5, ((v >> 40) & 255))  # !unique
    s7: Strbuf = strbuf_push_byte_bang(s6, ((v >> 48) & 255))  # !unique
    return strbuf_push_byte_bang(s7, ((v >> 56) & 255))

# Decode an unsigned 32-bit big-endian integer from s at offset i.
# local
def acr_tls_sansio_core__u32_be_at(s: str, i: int) -> int:
    return (al_wrap((al_at(s, i) << 24)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 16)) | (al_wrap((al_at(s, al_wrap((i + 2))) << 8)) | al_at(s, al_wrap((i + 3))))))

# Append a 32-bit length-prefixed byte string to an affine strbuf.
# local
# !unique: sb: !strbuf, -> !strbuf
def acr_tls_sansio_core__push_lv32(sb: Strbuf, s: str) -> Strbuf:
    s1: Strbuf = acr_tls_sansio_core__push_u32_be(sb, al_len(s))  # !unique
    return strbuf_push_str_bang(s1, s)

# Read one 32-bit length-prefixed byte string from blob at off, returning (value . next-off).
# local
def acr_tls_sansio_core__read_lv32(blob: str, off: int) -> tuple[str, int] | None:
    n = al_len(blob)
    if (al_wrap((off + 4)) > n):
        return None
    else:
        l = acr_tls_sansio_core__u32_be_at(blob, off)
        st = al_wrap((off + 4))
        en = al_wrap((st + l))
        if ((l < 0) or (en > n)):
            return None
        else:
            return cons(al_sub(blob, st, en), en)

# Append a 64-bit big-endian integer (56-bit SecretSlot handle) to an affine strbuf.
# local
# !unique: sb: !strbuf, -> !strbuf
def acr_tls_sansio_core__push_u64_be(sb: Strbuf, v: int) -> Strbuf:
    s1: Strbuf = strbuf_push_byte_bang(sb, ((v >> 56) & 255))  # !unique
    s2: Strbuf = strbuf_push_byte_bang(s1, ((v >> 48) & 255))  # !unique
    s3: Strbuf = strbuf_push_byte_bang(s2, ((v >> 40) & 255))  # !unique
    s4: Strbuf = strbuf_push_byte_bang(s3, ((v >> 32) & 255))  # !unique
    s5: Strbuf = strbuf_push_byte_bang(s4, ((v >> 24) & 255))  # !unique
    s6: Strbuf = strbuf_push_byte_bang(s5, ((v >> 16) & 255))  # !unique
    s7: Strbuf = strbuf_push_byte_bang(s6, ((v >> 8) & 255))  # !unique
    return strbuf_push_byte_bang(s7, (v & 255))

# Decode an unsigned 64-bit big-endian integer (56-bit SecretSlot handle) from s at offset i.
# local
def acr_tls_sansio_core__u64_be_at(s: str, i: int) -> int:
    hi = acr_tls_sansio_core__u32_be_at(s, i)
    lo = acr_tls_sansio_core__u32_be_at(s, al_wrap((i + 4)))
    return (al_wrap((hi << 32)) | lo)

# Encode a 34-byte SlotBag header ('R' = READY or 'H' = handshake || ctag || 4 x u64_be handles).
# local
def acr_tls_sansio_core__encode_slot_bag(tag_byte: int, b: AcrTlsSansioCore__SlotBag) -> str:
    sb: Strbuf = strbuf_new(34)  # !unique
    sb_2: Strbuf = strbuf_push_byte_bang(sb, tag_byte)  # !unique
    sb_3: Strbuf = strbuf_push_byte_bang(sb_2, (acr_tls_sansio_core__slotbag_ctag(b) & 3))  # !unique
    sb_4: Strbuf = acr_tls_sansio_core__push_u64_be(sb_3, acr_tls_sansio_core__slotbag_s0(b))  # !unique
    sb_5: Strbuf = acr_tls_sansio_core__push_u64_be(sb_4, acr_tls_sansio_core__slotbag_s1(b))  # !unique
    sb_6: Strbuf = acr_tls_sansio_core__push_u64_be(sb_5, acr_tls_sansio_core__slotbag_s2(b))  # !unique
    sb_7: Strbuf = acr_tls_sansio_core__push_u64_be(sb_6, acr_tls_sansio_core__slotbag_s3(b))  # !unique
    return strbuf_to_str(sb_7)

# Decode the 34-byte SlotBag prefix from hs-state when matching expected tag-byte (0 = accept 'R' or 'H').
# local
def acr_tls_sansio_core__decode_slot_bag(s: str, want_tag: int) -> AcrTlsSansioCore__SlotBag | None:
    if (al_len(s) < 34):
        return None
    else:
        tb = al_at(s, 0)
        ct = al_at(s, 1)
        if ((ct > 3) or
            (al_num_eq(want_tag, 0) and (not (al_num_eq(tb, 82) or al_num_eq(tb, 72)))) or
            ((want_tag > 0) and (not al_num_eq(tb, want_tag)))):
            return None
        else:
            return acr_tls_sansio_core__make_slotbag(
                ct,
                acr_tls_sansio_core__u64_be_at(s, 2),
                acr_tls_sansio_core__u64_be_at(s, 10),
                acr_tls_sansio_core__u64_be_at(s, 18),
                acr_tls_sansio_core__u64_be_at(s, 26)
            )

# Map 2-bit cipher tag (1..3) to IANA TLS 1.3 cipher suite ID (4865..4867), else 0.
# local
def acr_tls_sansio_core__ctag_to_cipher(ctag: int) -> int:
    if al_num_eq(ctag, 1):
        return acr_tls_sansio_core__sansio_cs_aes128_gcm()
    elif al_num_eq(ctag, 2):
        return acr_tls_sansio_core__sansio_cs_aes256_gcm()
    elif al_num_eq(ctag, 3):
        return acr_tls_sansio_core__sansio_cs_chacha20()
    else:
        return 0

# Map IANA TLS 1.3 cipher suite ID (4865..4867) to 2-bit cipher tag (1..3), else 0.
# local
def acr_tls_sansio_core__cipher_to_ctag(cipher: int) -> int:
    if al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_aes128_gcm()):
        return 1
    elif al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_aes256_gcm()):
        return 2
    elif al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_chacha20()):
        return 3
    else:
        return 0

# Map IANA cipher suite ID to SecretSlot HKDF hash algorithm ID (1=SHA-256, 2=SHA-384).
# local
def acr_tls_sansio_core__cipher_to_halg(cipher: int) -> int:
    if al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_aes256_gcm()):
        return 2
    else:
        return 1

# Map IANA cipher suite ID to OsNet suite-id (1=GCM, 2=ChaCha20).
# local
def acr_tls_sansio_core__cipher_to_suite_id(cipher: int) -> int:
    if al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_chacha20()):
        return acr_tls_sansio_core__sansio_suite_chacha()
    else:
        return acr_tls_sansio_core__sansio_suite_gcm()

# Map IANA cipher suite ID to its per-key AEAD sequence ceiling.
# local
def acr_tls_sansio_core__cipher_to_aead_limit(cipher: int) -> int:
    if al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_chacha20()):
        return acr_tls_sansio_core__sansio_limit_chacha()
    else:
        return acr_tls_sansio_core__sansio_limit_gcm()

# Deterministically wipe all four SecretSlot handles in a SlotBag (idempotent on 0/already-wiped).
# local
def acr_tls_sansio_core__wipe_slot_bag_bang(b: AcrTlsSansioCore__SlotBag) -> bool:
    return pqc.tls_slot_wipe_all_bang(
        acr_tls_sansio_core__slotbag_s0(b),
        acr_tls_sansio_core__slotbag_s1(b),
        acr_tls_sansio_core__slotbag_s2(b),
        acr_tls_sansio_core__slotbag_s3(b)
    )

# Deterministically wipe every SecretSlot referenced by ctx (bag handles plus primary slot-handle).
def acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx: AcrTlsSansioCore__SansIoCoreCtx) -> bool:
    sh = acr_tls_sansio_core__sansiocorectx_slot_handle(ctx)
    bag = acr_tls_sansio_core__decode_slot_bag(acr_tls_sansio_core__sansiocorectx_hs_state(ctx), 0)
    _w1 = (acr_tls_sansio_core__wipe_slot_bag_bang(bag) if (not (bag is None)) else True)
    _w2 = (secret_slot_wipe_bang(sh) if (sh > 0) else None)
    return True

# Resolve IANA TLS 1.3 cipher suite ID from (suite-id, pair-slot-len) in READY mode (0 if invalid).
# local
def acr_tls_sansio_core__ready_slot_cipher(suite_id: int, pair_len: int) -> int:
    if (al_num_eq(suite_id, acr_tls_sansio_core__sansio_suite_gcm()) and al_num_eq(pair_len, 64)):
        return acr_tls_sansio_core__sansio_cs_aes128_gcm()
    elif (al_num_eq(suite_id, acr_tls_sansio_core__sansio_suite_gcm()) and al_num_eq(pair_len, 96)):
        return acr_tls_sansio_core__sansio_cs_aes256_gcm()
    elif (al_num_eq(suite_id, acr_tls_sansio_core__sansio_suite_chacha()) and al_num_eq(pair_len, 64)):
        return acr_tls_sansio_core__sansio_cs_chacha20()
    else:
        return 0

# True iff ctx is live, post-Ready (epoch >= 1), hs-state == "", and its paired SecretSlot is live.
def acr_tls_sansio_core__sansio_ctx_slots_live_p(ctx: AcrTlsSansioCore__SansIoCoreCtx) -> bool:
    sh = acr_tls_sansio_core__sansiocorectx_slot_handle(ctx)
    return (
        (
            (
                (
                    (
                        al_bool((acr_tls_sansio_core__ready_slot_cipher(acr_tls_sansio_core__sansiocorectx_suite_id(ctx), secret_slot_len(sh)) > 0))
                        if al_truthy(secret_slot_live_p(sh))
                        else None
                    )
                    if (sh > 0)
                    else None
                )
                if al_equal(acr_tls_sansio_core__sansiocorectx_hs_state(ctx), "")
                else None
            )
            if (acr_tls_sansio_core__sansiocorectx_epoch(ctx) >= 1)
            else None
        )
        if (not al_truthy(acr_tls_sansio_core__sansiocorectx_wiped(ctx)))
        else None
    )

# Build a 5-byte RFC 8446 record header + payload (legacy_record_version = 0x0303 or 0x0301 for CH).
def acr_tls_sansio_core__sansio_build_record(rec_type: int, ver_lo: int, payload: str) -> str:
    plen = al_len(payload)
    sb: Strbuf = strbuf_new(al_wrap((5 + plen)))  # !unique
    sb_2: Strbuf = strbuf_push_byte_bang(sb, (rec_type & 255))  # !unique
    sb_3: Strbuf = strbuf_push_byte_bang(sb_2, 3)  # !unique
    sb_4: Strbuf = strbuf_push_byte_bang(sb_3, (ver_lo & 255))  # !unique
    sb_5: Strbuf = acr_tls_sansio_core__push_u16_be(sb_4, plen)  # !unique
    sb_6: Strbuf = strbuf_push_str_bang(sb_5, payload)  # !unique
    return strbuf_to_str(sb_6)

# Build an RFC 8446 Section 7.1 HkdfLabel wire info string for secret-slot-hkdf-expand / -iv12.
def acr_tls_sansio_core__sansio_hkdf_label(out_len: int, label: str, context: str) -> str:
    full = ("tls13 " + label)
    sb: Strbuf = strbuf_new(al_wrap((4 + al_wrap((al_len(full) + al_len(context))))))  # !unique
    sb_2: Strbuf = acr_tls_sansio_core__push_u16_be(sb, out_len)  # !unique
    sb_3: Strbuf = strbuf_push_byte_bang(sb_2, al_len(full))  # !unique
    sb_4: Strbuf = strbuf_push_str_bang(sb_3, full)  # !unique
    sb_5: Strbuf = strbuf_push_byte_bang(sb_4, al_len(context))  # !unique
    sb_6: Strbuf = strbuf_push_str_bang(sb_5, context)  # !unique
    return strbuf_to_str(sb_6)

# Compute the 12-byte RFC 8446 Section 5.3 per-record AEAD nonce = iv XOR (0^4 || u64_be(seq)).
def acr_tls_sansio_core__sansio_tls_nonce(iv: str, seq: int) -> str:
    sb: Strbuf = strbuf_new(12)  # !unique
    sb_2: Strbuf = strbuf_push_byte_bang(sb, al_at(iv, 0))  # !unique
    sb_3: Strbuf = strbuf_push_byte_bang(sb_2, al_at(iv, 1))  # !unique
    sb_4: Strbuf = strbuf_push_byte_bang(sb_3, al_at(iv, 2))  # !unique
    sb_5: Strbuf = strbuf_push_byte_bang(sb_4, al_at(iv, 3))  # !unique
    sb_6: Strbuf = strbuf_push_byte_bang(sb_5, (al_at(iv, 4) ^ ((seq >> 56) & 255)))  # !unique
    sb_7: Strbuf = strbuf_push_byte_bang(sb_6, (al_at(iv, 5) ^ ((seq >> 48) & 255)))  # !unique
    sb_8: Strbuf = strbuf_push_byte_bang(sb_7, (al_at(iv, 6) ^ ((seq >> 40) & 255)))  # !unique
    sb_9: Strbuf = strbuf_push_byte_bang(sb_8, (al_at(iv, 7) ^ ((seq >> 32) & 255)))  # !unique
    sb_10: Strbuf = strbuf_push_byte_bang(sb_9, (al_at(iv, 8) ^ ((seq >> 24) & 255)))  # !unique
    sb_11: Strbuf = strbuf_push_byte_bang(sb_10, (al_at(iv, 9) ^ ((seq >> 16) & 255)))  # !unique
    sb_12: Strbuf = strbuf_push_byte_bang(sb_11, (al_at(iv, 10) ^ ((seq >> 8) & 255)))  # !unique
    sb_13: Strbuf = strbuf_push_byte_bang(sb_12, (al_at(iv, 11) ^ (seq & 255)))  # !unique
    return strbuf_to_str(sb_13)

# Strip RFC 8446 Section 5.4 trailing zero padding from decrypted TLSInnerPlaintext; returns (ct . body).
# local
def acr_tls_sansio_core__strip_inner_loop(inner: str, i: int) -> tuple[int, str] | None:
    if (i < 0):
        return None
    elif al_num_eq(al_at(inner, i), 0):
        return acr_tls_sansio_core__strip_inner_loop(inner, al_wrap((i - 1)))
    else:
        return cons(al_at(inner, i), al_sub(inner, 0, i))

# Parse decrypted TLSInnerPlaintext into (content-type . body) or nil if empty/all-zero.
# local
def acr_tls_sansio_core__strip_inner(inner: str) -> tuple[int, str] | None:
    if al_num_eq(al_len(inner), 0):
        return None
    else:
        return acr_tls_sansio_core__strip_inner_loop(inner, al_wrap((al_len(inner) - 1)))

# Derive a deterministic positive 52-bit session ctx-id from seed32 (zero secret exposure).
# local
def acr_tls_sansio_core__seed_to_ctx_id(seed32: str) -> int:
    d = sha256(("AOS-TLS13-CTXID-V1" + seed32))
    lo = acr_tls_sansio_core__u32_be_at(d, 0)
    hi = (acr_tls_sansio_core__u32_be_at(d, 4) & 1048575)
    v = (al_wrap((hi << 32)) | lo)
    if (v <= 0):
        return 1
    else:
        return v

# Serialize list of certificate DER blobs as u16_be(count) || lv32(der_0) || ...
# local
# !unique: sb: !strbuf
def acr_tls_sansio_core__encode_der_list_loop(ders: list[str], sb: Strbuf) -> str:
    if (ders is None):
        return strbuf_to_str(sb)
    else:
        return acr_tls_sansio_core__encode_der_list_loop(tail(ders), acr_tls_sansio_core__push_lv32(sb, head(ders)))

# Serialize list of certificate DER blobs into one length-prefixed binary blob.
# local
def acr_tls_sansio_core__encode_der_list(ders: list[str]) -> str:
    return acr_tls_sansio_core__encode_der_list_loop(ders, acr_tls_sansio_core__push_u16_be(strbuf_new(64), al_len(ders)))

# Decode count length-prefixed DER blobs from blob starting at off.
# local
def acr_tls_sansio_core__decode_der_list_loop(blob: str, off: int, rem: int, acc: list[str]) -> r.Result[list[str], str]:
    if (rem <= 0):
        if al_num_eq(off, al_len(blob)):
            return r.ok(reverse(acc))
        else:
            return r.err("ERR_STATE")
    else:
        pr = acr_tls_sansio_core__read_lv32(blob, off)
        if (pr is None):
            return r.err("ERR_STATE")
        else:
            return acr_tls_sansio_core__decode_der_list_loop(blob, tail(pr), al_wrap((rem - 1)), cons(head(pr), acc))

# Decode an encoded DER certificate list blob.
# local
def acr_tls_sansio_core__decode_der_list(blob: str) -> r.Result[list[str], str]:
    if (al_len(blob) < 2):
        return r.err("ERR_STATE")
    else:
        return acr_tls_sansio_core__decode_der_list_loop(blob, 2, tc.u16_be_at(blob, 0), None)

# Encode non-secret HsState into an opaque binary string stored on TlsCryptoCtx during handshake.
# local
def acr_tls_sansio_core__encode_hs_state(hs: AcrTlsSansioCore__HsState) -> str:
    cd_blob = acr_tls_sansio_core__encode_der_list(acr_tls_sansio_core__hsstate_cert_ders(hs))
    sb: Strbuf = strbuf_new(256)  # !unique
    sb_2: Strbuf = strbuf_push_byte_bang(sb, acr_tls_sansio_core__hsstate_stage(hs))  # !unique
    sb_3: Strbuf = strbuf_push_byte_bang(sb_2, (1 if al_truthy(acr_tls_sansio_core__hsstate_kex_hybrid(hs)) else 0))  # !unique
    sb_4: Strbuf = acr_tls_sansio_core__push_u32_be(sb_3, acr_tls_sansio_core__hsstate_hs_rx_seq(hs))  # !unique
    sb_5: Strbuf = acr_tls_sansio_core__push_lv32(sb_4, acr_tls_sansio_core__hsstate_wrapped_sec(hs))  # !unique
    sb_6: Strbuf = acr_tls_sansio_core__push_lv32(sb_5, acr_tls_sansio_core__hsstate_transcript(hs))  # !unique
    sb_7: Strbuf = acr_tls_sansio_core__push_lv32(sb_6, acr_tls_sansio_core__hsstate_frag_buf(hs))  # !unique
    sb_8: Strbuf = acr_tls_sansio_core__push_lv32(sb_7, acr_tls_sansio_core__hsstate_alpn(hs))  # !unique
    sb_9: Strbuf = acr_tls_sansio_core__push_lv32(sb_8, cd_blob)  # !unique
    sb_10: Strbuf = acr_tls_sansio_core__push_lv32(sb_9, acr_tls_sansio_core__hsstate_cv_pubkey(hs))  # !unique
    return strbuf_to_str(sb_10)

# Encode 34-byte 'H' SlotBag + non-secret HsState into opaque hs-state string.
# local
def acr_tls_sansio_core__encode_hs_blob(bag: AcrTlsSansioCore__SlotBag, hs: AcrTlsSansioCore__HsState) -> str:
    return (acr_tls_sansio_core__encode_slot_bag(72, bag) + acr_tls_sansio_core__encode_hs_state(hs))

# Decode opaque binary HsState string; returns nil on any truncation or framing error.
# local
def acr_tls_sansio_core__decode_hs_state(s: str) -> AcrTlsSansioCore__HsState | None:
    if (al_len(s) < 6):
        return None
    else:
        stage = al_at(s, 0)
        hyb = al_bool(al_num_eq(al_at(s, 1), 1))
        rx_seq = acr_tls_sansio_core__u32_be_at(s, 2)
        p1 = acr_tls_sansio_core__read_lv32(s, 6)
        if (p1 is None):
            return None
        else:
            p2 = acr_tls_sansio_core__read_lv32(s, tail(p1))
            if (p2 is None):
                return None
            else:
                p3 = acr_tls_sansio_core__read_lv32(s, tail(p2))
                if (p3 is None):
                    return None
                else:
                    p4 = acr_tls_sansio_core__read_lv32(s, tail(p3))
                    if (p4 is None):
                        return None
                    else:
                        p5 = acr_tls_sansio_core__read_lv32(s, tail(p4))
                        if (p5 is None):
                            return None
                        else:
                            p6 = acr_tls_sansio_core__read_lv32(s, tail(p5))
                            if ((p6 is None) or (not al_num_eq(tail(p6), al_len(s)))):
                                return None
                            else:
                                __xar_m = acr_tls_sansio_core__decode_der_list(head(p5))
                                if False:
                                    return None
                                elif False:
                                    return acr_tls_sansio_core__make_hsstate(
                                        stage,
                                        hyb,
                                        rx_seq,
                                        head(p1),
                                        head(p2),
                                        head(p3),
                                        head(p4),
                                        ders,
                                        head(p6)
                                    )
                                else:
                                    return None

# Decode 34-byte 'H' SlotBag + HsState from ctx.hs-state; returns nil on any error.
# local
def acr_tls_sansio_core__decode_hs_blob(s: str) -> tuple[AcrTlsSansioCore__SlotBag, AcrTlsSansioCore__HsState] | None:
    bag = acr_tls_sansio_core__decode_slot_bag(s, 72)
    if (bag is None):
        return None
    else:
        hs = acr_tls_sansio_core__decode_hs_state(al_sub(s, 34, al_len(s)))
        if (hs is None):
            return None
        else:
            return cons(bag, hs)

# Wrap a 4-byte RFC 8446 Handshake header (msg_type || u24_be(len)) around body.
# local
def acr_tls_sansio_core__hs_msg(typ: int, body: str) -> str:
    sb: Strbuf = strbuf_new(al_wrap((4 + al_len(body))))  # !unique
    sb_2: Strbuf = strbuf_push_byte_bang(sb, (typ & 255))  # !unique
    sb_3: Strbuf = acr_tls_sansio_core__push_u24_be(sb_2, al_len(body))  # !unique
    sb_4: Strbuf = strbuf_push_str_bang(sb_3, body)  # !unique
    return strbuf_to_str(sb_4)

# Encode one TLS extension (u16_be(ext_type) || u16_be(len(body)) || body).
# local
def acr_tls_sansio_core__tls_ext(typ: int, body: str) -> str:
    sb: Strbuf = strbuf_new(al_wrap((4 + al_len(body))))  # !unique
    sb_2: Strbuf = acr_tls_sansio_core__push_u16_be(sb, typ)  # !unique
    sb_3: Strbuf = acr_tls_sansio_core__push_u16_be(sb_2, al_len(body))  # !unique
    sb_4: Strbuf = strbuf_push_str_bang(sb_3, body)  # !unique
    return strbuf_to_str(sb_4)

# True iff sni is non-empty and is a DNS hostname (not an IPv4/IPv6 literal, RFC 6066 §3).
# local
def acr_tls_sansio_core__sni_is_dns_p(sni: str) -> bool:
    if al_num_eq(al_len(sni), 0):
        return None
    else:
        __xar_m = xext.x509_parse_ip_bytes(sni)
        if False:
            return None
        elif False:
            return True
        else:
            return None

# Build server_name (0x0000) extension for DNS hostname sni, or "" for empty/IP literal.
# local
def acr_tls_sansio_core__build_sni_ext(sni: str) -> str:
    if (not al_truthy(acr_tls_sansio_core__sni_is_dns_p(sni))):
        return ""
    else:
        hl = al_len(sni)
        sb: Strbuf = strbuf_new(al_wrap((5 + hl)))  # !unique
        sb_2: Strbuf = acr_tls_sansio_core__push_u16_be(sb, al_wrap((3 + hl)))  # !unique
        sb_3: Strbuf = strbuf_push_byte_bang(sb_2, 0)  # !unique
        sb_4: Strbuf = acr_tls_sansio_core__push_u16_be(sb_3, hl)  # !unique
        sb_5: Strbuf = strbuf_push_str_bang(sb_4, sni)  # !unique
        return acr_tls_sansio_core__tls_ext(0, strbuf_to_str(sb_5))

# Build ALPN (0x0010) extension offering one protocol name, or "" when alpn is empty.
# local
def acr_tls_sansio_core__build_alpn_ext(alpn: str) -> str:
    al = al_len(alpn)
    if ((al <= 0) or (al > 255)):
        return ""
    else:
        sb: Strbuf = strbuf_new(al_wrap((3 + al)))  # !unique
        sb_2: Strbuf = acr_tls_sansio_core__push_u16_be(sb, al_wrap((1 + al)))  # !unique
        sb_3: Strbuf = strbuf_push_byte_bang(sb_2, al)  # !unique
        sb_4: Strbuf = strbuf_push_str_bang(sb_3, alpn)  # !unique
        return acr_tls_sansio_core__tls_ext(16, strbuf_to_str(sb_4))

# Build signature_algorithms (0x000d) extension covering Ed25519, ECDSA, RSA-PSS, and ML-DSA.
# local
def acr_tls_sansio_core__build_sigalgs_ext() -> str:
    sb: Strbuf = strbuf_new(22)  # !unique
    sb_2: Strbuf = acr_tls_sansio_core__push_u16_be(sb, 20)  # !unique
    sb_3: Strbuf = acr_tls_sansio_core__push_u16_be(sb_2, 2055)  # !unique
    sb_4: Strbuf = acr_tls_sansio_core__push_u16_be(sb_3, 1027)  # !unique
    sb_5: Strbuf = acr_tls_sansio_core__push_u16_be(sb_4, 1283)  # !unique
    sb_6: Strbuf = acr_tls_sansio_core__push_u16_be(sb_5, 1539)  # !unique
    sb_7: Strbuf = acr_tls_sansio_core__push_u16_be(sb_6, 2052)  # !unique
    sb_8: Strbuf = acr_tls_sansio_core__push_u16_be(sb_7, 2053)  # !unique
    sb_9: Strbuf = acr_tls_sansio_core__push_u16_be(sb_8, 2054)  # !unique
    sb_10: Strbuf = acr_tls_sansio_core__push_u16_be(sb_9, 2308)  # !unique
    sb_11: Strbuf = acr_tls_sansio_core__push_u16_be(sb_10, 2309)  # !unique
    sb_12: Strbuf = acr_tls_sansio_core__push_u16_be(sb_11, 2310)  # !unique
    return acr_tls_sansio_core__tls_ext(13, strbuf_to_str(sb_12))

# Encode one KeyShareEntry (u16_be(group) || u16_be(len) || key_exchange).
# local
def acr_tls_sansio_core__encode_key_share_entry(grp: int, share: str) -> str:
    sb: Strbuf = strbuf_new(al_wrap((4 + al_len(share))))  # !unique
    sb_2: Strbuf = acr_tls_sansio_core__push_u16_be(sb, grp)  # !unique
    sb_3: Strbuf = acr_tls_sansio_core__push_u16_be(sb_2, al_len(share))  # !unique
    sb_4: Strbuf = strbuf_push_str_bang(sb_3, share)  # !unique
    return strbuf_to_str(sb_4)

# Build an RFC 8446 ClientHello handshake message offering TLS 1.3 only, X25519MLKEM768 (+ X25519 if classic allowed).
# local
def acr_tls_sansio_core__build_client_hello(ch_rand: str, hyb_share: str, x_share: str, kex_policy: int, sni: str, alpn: str) -> str:
    groups_body = (
        (
            lambda sb:
                (
                    lambda sb_2:
                        (
                            lambda sb_3:
                                strbuf_to_str(sb_3)
                        )(acr_tls_sansio_core__push_u16_be(sb_2, acr_tls_sansio_core__grp_x25519_mlkem768()))
                )(acr_tls_sansio_core__push_u16_be(sb, 2))
        )(strbuf_new(4))
        if al_num_eq(kex_policy, 1)
        else (
            lambda sb:
                (
                    lambda sb_2:
                        (
                            lambda sb_3:
                                (
                                    lambda sb_4:
                                        strbuf_to_str(sb_4)
                                )(acr_tls_sansio_core__push_u16_be(sb_3, acr_tls_sansio_core__grp_x25519()))
                        )(acr_tls_sansio_core__push_u16_be(sb_2, acr_tls_sansio_core__grp_x25519_mlkem768()))
                )(acr_tls_sansio_core__push_u16_be(sb, 4))
        )(strbuf_new(6))
    )
    ks_entries = (
        acr_tls_sansio_core__encode_key_share_entry(acr_tls_sansio_core__grp_x25519_mlkem768(), hyb_share)
        if al_num_eq(kex_policy, 1)
        else (acr_tls_sansio_core__encode_key_share_entry(acr_tls_sansio_core__grp_x25519_mlkem768(), hyb_share) + acr_tls_sansio_core__encode_key_share_entry(acr_tls_sansio_core__grp_x25519(), x_share))
    )
    ks_body = (
        lambda sb:
            (
                lambda sb_2:
                    (lambda sb_3: strbuf_to_str(sb_3))(strbuf_push_str_bang(sb_2, ks_entries))
            )(acr_tls_sansio_core__push_u16_be(sb, al_len(ks_entries)))
    )(strbuf_new(al_wrap((2 + al_len(ks_entries)))))
    sv_body = (
        lambda sb:
            (
                lambda sb_2:
                    (
                        lambda sb_3:
                            (lambda sb_4: strbuf_to_str(sb_4))(strbuf_push_byte_bang(sb_3, 4))
                    )(strbuf_push_byte_bang(sb_2, 3))
            )(strbuf_push_byte_bang(sb, 2))
    )(strbuf_new(3))
    exts = (acr_tls_sansio_core__build_sni_ext(sni) + (acr_tls_sansio_core__tls_ext(43, sv_body) + (acr_tls_sansio_core__tls_ext(10, groups_body) + (acr_tls_sansio_core__tls_ext(51, ks_body) + (acr_tls_sansio_core__build_sigalgs_ext() + acr_tls_sansio_core__build_alpn_ext(alpn))))))
    sb: Strbuf = strbuf_new(al_wrap((64 + al_len(exts))))  # !unique
    sb_2: Strbuf = strbuf_push_byte_bang(sb, 3)  # !unique
    sb_3: Strbuf = strbuf_push_byte_bang(sb_2, 3)  # !unique
    sb_4: Strbuf = strbuf_push_str_bang(sb_3, ch_rand)  # !unique
    sb_5: Strbuf = strbuf_push_byte_bang(sb_4, 0)  # !unique
    sb_6: Strbuf = acr_tls_sansio_core__push_u16_be(sb_5, 6)  # !unique
    sb_7: Strbuf = acr_tls_sansio_core__push_u16_be(sb_6, acr_tls_sansio_core__sansio_cs_aes128_gcm())  # !unique
    sb_8: Strbuf = acr_tls_sansio_core__push_u16_be(sb_7, acr_tls_sansio_core__sansio_cs_aes256_gcm())  # !unique
    sb_9: Strbuf = acr_tls_sansio_core__push_u16_be(sb_8, acr_tls_sansio_core__sansio_cs_chacha20())  # !unique
    sb_10: Strbuf = strbuf_push_byte_bang(sb_9, 1)  # !unique
    sb_11: Strbuf = strbuf_push_byte_bang(sb_10, 0)  # !unique
    sb_12: Strbuf = acr_tls_sansio_core__push_u16_be(sb_11, al_len(exts))  # !unique
    sb_13: Strbuf = strbuf_push_str_bang(sb_12, exts)  # !unique
    return acr_tls_sansio_core__hs_msg(1, strbuf_to_str(sb_13))

# Parse a length-prefixed TLS extension block starting at off into a map (rejects duplicates/truncation).
# local
def acr_tls_sansio_core__parse_exts_loop(s: str, pos: int, end: int, acc: dict[int, str]) -> dict[int, str] | None:
    if al_num_eq(pos, end):
        return acc
    elif (al_wrap((pos + 4)) > end):
        return None
    else:
        et = tc.u16_be_at(s, pos)
        el = tc.u16_be_at(s, al_wrap((pos + 2)))
        vs = al_wrap((pos + 4))
        ve = al_wrap((vs + el))
        if ((ve > end) or (et in acc)):
            return None
        else:
            return acr_tls_sansio_core__parse_exts_loop(s, ve, end, map_put(acc, et, al_sub(s, vs, ve)))

# Parse u16_be(ext_len) || extensions filling exact remainder of s from off to len(s).
# local
def acr_tls_sansio_core__parse_exts_exact(s: str, off: int) -> dict[int, str] | None:
    n = al_len(s)
    if (al_wrap((off + 2)) > n):
        return None
    else:
        el = tc.u16_be_at(s, off)
        st = al_wrap((off + 2))
        en = al_wrap((st + el))
        if (not al_num_eq(en, n)):
            return None
        else:
            return acr_tls_sansio_core__parse_exts_loop(s, st, en, {})

# RFC 8446 Section 4.1.3 HelloRetryRequest special server_random sentinel (32 bytes).
# local
def acr_tls_sansio_core__hrr_magic_random() -> str:
    sb: Strbuf = strbuf_new(32)  # !unique
    sb_2: Strbuf = acr_tls_sansio_core__push_u32_be(sb, 3475090804)  # !unique
    sb_3: Strbuf = acr_tls_sansio_core__push_u32_be(sb_2, 3852067089)  # !unique
    sb_4: Strbuf = acr_tls_sansio_core__push_u32_be(sb_3, 3189574658)  # !unique
    sb_5: Strbuf = acr_tls_sansio_core__push_u32_be(sb_4, 510048401)  # !unique
    sb_6: Strbuf = acr_tls_sansio_core__push_u32_be(sb_5, 3265368342)  # !unique
    sb_7: Strbuf = acr_tls_sansio_core__push_u32_be(sb_6, 2060159582)  # !unique
    sb_8: Strbuf = acr_tls_sansio_core__push_u32_be(sb_7, 127797730)  # !unique
    sb_9: Strbuf = acr_tls_sansio_core__push_u32_be(sb_8, 3366466460)  # !unique
    return strbuf_to_str(sb_9)

# True iff server_random carries RFC 8446 Section 4.1.3 HRR magic or TLS 1.1/1.2 downgrade sentinel.
# local
def acr_tls_sansio_core__server_random_bad_p(rnd: str) -> bool:
    return (
        al_bool((not al_num_eq(al_len(rnd), 32))) or
        (
            al_equal(rnd, acr_tls_sansio_core__hrr_magic_random()) or
            (
                al_equal(al_sub(rnd, 24, 31), "DOWNGRD") and
                (al_bool(al_num_eq(al_at(rnd, 31), 0)) or al_bool(al_num_eq(al_at(rnd, 31), 1)))
            )
        )
    )

# Parsed ServerHello fields (cipher, named-group, peer key_exchange bytes).
@dataclass(frozen=True)
class AcrTlsSansioCore__ParsedSH:
    cipher: int
    group: int
    share: str

# Parse and strictly validate an RFC 8446 ServerHello handshake message against kex-policy.
# local
def acr_tls_sansio_core__parse_server_hello(msg: str, kex_policy: int) -> AcrTlsSansioCore__ParsedSH | None:
    n = al_len(msg)
    if ((n < 42) or
        (not al_num_eq(al_at(msg, 0), 2)) or
        (not al_num_eq(al_wrap((4 + tc.u24_be_at(msg, 1))), n)) or
        (not al_num_eq(al_at(msg, 4), 3)) or
        (not al_num_eq(al_at(msg, 5), 3))):
        return None
    else:
        rnd = al_sub(msg, 6, 38)
        sid_len = al_at(msg, 38)
        cs_off = al_wrap((39 + sid_len))
        if (al_truthy(acr_tls_sansio_core__server_random_bad_p(rnd)) or
            (not al_num_eq(sid_len, 0)) or
            (al_wrap((cs_off + 3)) > n)):
            return None
        else:
            cipher = tc.u16_be_at(msg, cs_off)
            comp = al_at(msg, al_wrap((cs_off + 2)))
            exts = acr_tls_sansio_core__parse_exts_exact(msg, al_wrap((cs_off + 3)))
            if ((not al_num_eq(comp, 0)) or
                al_num_eq(acr_tls_sansio_core__cipher_to_ctag(cipher), 0) or
                (exts is None) or
                (not al_num_eq(al_len(exts), 2)) or
                (not (43 in exts)) or
                (not (51 in exts))):
                return None
            else:
                sv = exts.get(43)
                ks = exts.get(51)
                if ((not al_num_eq(al_len(sv), 2)) or
                    (not al_num_eq(al_at(sv, 0), 3)) or
                    (not al_num_eq(al_at(sv, 1), 4)) or
                    (al_len(ks) < 4)):
                    return None
                else:
                    grp = tc.u16_be_at(ks, 0)
                    klen = tc.u16_be_at(ks, 2)
                    share = (al_sub(ks, 4, al_len(ks)) if al_num_eq(al_wrap((4 + klen)), al_len(ks)) else "")
                    if (al_num_eq(grp, acr_tls_sansio_core__grp_x25519_mlkem768()) and
                        al_num_eq(klen, 1120) and
                        al_num_eq(al_len(share), 1120)):
                        return acr_tls_sansio_core__make_parsedsh(cipher, grp, share)
                    elif (al_num_eq(kex_policy, 0) and
                        al_num_eq(grp, acr_tls_sansio_core__grp_x25519()) and
                        al_num_eq(klen, 32) and
                        al_num_eq(al_len(share), 32)):
                        return acr_tls_sansio_core__make_parsedsh(cipher, grp, share)
                    else:
                        return None

# Parse EncryptedExtensions (msg_type = 8), returning selected ALPN ("" when absent) or nil on violation.
# local
def acr_tls_sansio_core__parse_encrypted_exts(msg: str, offered_alpn: str) -> str | None:
    n = al_len(msg)
    if ((n < 6) or
        (not al_num_eq(al_at(msg, 0), 8)) or
        (not al_num_eq(al_wrap((4 + tc.u24_be_at(msg, 1))), n))):
        return None
    else:
        exts = acr_tls_sansio_core__parse_exts_exact(msg, 4)
        if (exts is None):
            return None
        else:
            has_sni = al_bool((0 in exts))
            has_grp = al_bool((10 in exts))
            has_alpn = al_bool((16 in exts))
            expected_n = al_wrap(((1 if al_truthy(has_sni) else 0) + al_wrap(((1 if al_truthy(has_grp) else 0) + (1 if al_truthy(has_alpn) else 0)))))
            sni_ok = (al_bool((not al_truthy(has_sni))) or al_equal(exts.get(0), ""))
            grp_ok = (
                True
                if (not al_truthy(has_grp))
                else (
                    lambda g:
                        (
                            lambda gl:
                                (
                                    al_bool((gl >= 4)) and
                                    (al_bool(al_num_eq((gl & 1), 0)) and al_bool(al_num_eq(tc.u16_be_at(g, 0), al_wrap((gl - 2)))))
                                )
                        )(al_len(g))
                )(exts.get(10))
            )
            if ((not al_num_eq(al_len(exts), expected_n)) or
                (not al_truthy(sni_ok)) or
                (not al_truthy(grp_ok))):
                return None
            elif (not al_truthy(has_alpn)):
                return ""
            else:
                ab = exts.get(16)
                an = al_len(ab)
                if ((an < 4) or (not al_num_eq(tc.u16_be_at(ab, 0), al_wrap((an - 2))))):
                    return None
                else:
                    nl = al_at(ab, 2)
                    if ((nl <= 0) or (not al_num_eq(al_wrap((3 + nl)), an))):
                        return None
                    else:
                        sel = al_sub(ab, 3, an)
                        if ((al_len(offered_alpn) > 0) and al_equal(sel, offered_alpn)):
                            return sel
                        else:
                            return None

# Parse RFC 8446 Section 4.4.2 certificate_list entries, enforcing count, byte cap, and empty cert exts.
# local
def acr_tls_sansio_core__parse_cert_entries(s: str, pos: int, end: int, cnt: int, tot: int, acc: list[str]) -> list[str] | None:
    if al_num_eq(pos, end):
        if (acc is None):
            return None
        else:
            return reverse(acc)
    elif ((cnt >= acr_tls_sansio_core__max_classical_certs()) or (al_wrap((pos + 3)) > end)):
        return None
    else:
        clen = tc.u24_be_at(s, pos)
        cs = al_wrap((pos + 3))
        ce = al_wrap((cs + clen))
        if ((clen <= 0) or
            (al_wrap((ce + 2)) > end) or
            (al_wrap((tot + clen)) > acr_tls_sansio_core__max_cert_chain_bytes())):
            return None
        else:
            ext_len = tc.u16_be_at(s, ce)
            if (not al_num_eq(ext_len, 0)):
                return None
            else:
                return acr_tls_sansio_core__parse_cert_entries(s, al_wrap((ce + 2)), end, al_wrap((cnt + 1)), al_wrap((tot + clen)), cons(al_sub(s, cs, ce), acc))

# Parse an RFC 8446 Certificate message (msg_type = 11), returning non-empty DER list or nil.
# local
def acr_tls_sansio_core__parse_cert_msg(msg: str) -> list[str] | None:
    n = al_len(msg)
    if ((n < 8) or
        (not al_num_eq(al_at(msg, 0), 11)) or
        (not al_num_eq(al_wrap((4 + tc.u24_be_at(msg, 1))), n)) or
        (not al_num_eq(al_at(msg, 4), 0))):
        return None
    else:
        list_len = tc.u24_be_at(msg, 5)
        if ((list_len <= 0) or (not al_num_eq(al_wrap((8 + list_len)), n))):
            return None
        else:
            return acr_tls_sansio_core__parse_cert_entries(msg, 8, n, 0, 0, None)

# Parse an RFC 8446 CertificateVerify message (msg_type = 15), returning (scheme . sig) or nil.
# local
def acr_tls_sansio_core__parse_cert_verify_msg(msg: str) -> tuple[int, str] | None:
    n = al_len(msg)
    if ((n < 8) or
        (not al_num_eq(al_at(msg, 0), 15)) or
        (not al_num_eq(al_wrap((4 + tc.u24_be_at(msg, 1))), n))):
        return None
    else:
        scheme = tc.u16_be_at(msg, 4)
        slen = tc.u16_be_at(msg, 6)
        if ((slen <= 0) or (not al_num_eq(al_wrap((8 + slen)), n))):
            return None
        else:
            return cons(scheme, al_sub(msg, 8, n))

# Convert a positive BigInt RSA modulus to canonical big-endian bytes of exact width ceil(bits/8).
# local
def acr_tls_sansio_core__rsa_modulus_bytes(n: int, bits: int) -> str | None:
    w = (al_wrap((bits + 7)) >> 3)
    if (w <= 0):
        return None
    else:
        __xar_m = xc.uint_to_bytes_be(n, w)
        if False:
            return b
        elif False:
            return None
        else:
            return None

# Extract canonical AOSN1-PK-V1 (kind-str, raw-key-bytes, exponent) from an X509PublicKey.
# local
def acr_tls_sansio_core__spki_pin_tuple(pub: xext.X509publickey) -> tuple[str, str, int] | None:
    __xar_m = pub
    if False:
        if al_num_eq(al_len(k), 32):
            return ["ed25519", k, 0]
        else:
            return None
    elif False:
        if (al_eq(curve, sym("p256")) and al_num_eq(al_len(pt), 65)):
            return ["p256", pt, 0]
        else:
            return None
    elif False:
        if ((e < 3) or (e > 4294967295)):
            return None
        else:
            ei = f64_to_int(f64(e))
            nb = acr_tls_sansio_core__rsa_modulus_bytes(n, bits)
            if ((nb is None) or al_num_eq((ei & 1), 0)):
                return None
            else:
                return ["rsa", nb, ei]
    elif False:
        if ((e < 3) or (e > 4294967295)):
            return None
        else:
            ei = f64_to_int(f64(e))
            nb = acr_tls_sansio_core__rsa_modulus_bytes(n, bits)
            if ((nb is None) or al_num_eq((ei & 1), 0)):
                return None
            else:
                return ["rsa", nb, ei]
    elif False:
        ks = ("mldsa44" if al_num_eq(lvl, 44) else ("mldsa65" if al_num_eq(lvl, 65) else ("mldsa87" if al_num_eq(lvl, 87) else "")))
        if ((al_len(ks) > 0) and al_num_eq(al_len(k), xpqc.mldsa_pk_len(lvl))):
            return [ks, k, 0]
        else:
            return None
    elif False:
        return None
    else:
        return None

# Compute exact AOSN1-PK-V1 32-byte key pin matching os_net_tls_host:
# SHA-256("AOSN1-PK-V1" || u16_le(len(kind)) || kind || u16_le(len(key)) || key || u64_le(exp)).
def acr_tls_sansio_core__sansio_x509_pubkey_pin(pub: xext.X509publickey) -> r.Result[str, str]:
    tup = acr_tls_sansio_core__spki_pin_tuple(pub)
    if (tup is None):
        return r.err("ERR_ARG")
    else:
        ks = al_at(tup, 0)
        kb = al_at(tup, 1)
        exp = al_at(tup, 2)
        sb: Strbuf = strbuf_new(al_wrap((23 + al_wrap((al_len(ks) + al_len(kb))))))  # !unique
        sb_2: Strbuf = strbuf_push_str_bang(sb, "AOSN1-PK-V1")  # !unique
        sb_3: Strbuf = acr_tls_sansio_core__push_u16_le(sb_2, al_len(ks))  # !unique
        sb_4: Strbuf = strbuf_push_str_bang(sb_3, ks)  # !unique
        sb_5: Strbuf = acr_tls_sansio_core__push_u16_le(sb_4, al_len(kb))  # !unique
        sb_6: Strbuf = strbuf_push_str_bang(sb_5, kb)  # !unique
        sb_7: Strbuf = acr_tls_sansio_core__push_u64_le(sb_6, exp)  # !unique
        return r.ok(sha256(strbuf_to_str(sb_7)))

# Return non-empty canonical leaf public key bytes for K15 consistency checks.
# local
def acr_tls_sansio_core__spki_canonical_bytes(pub: xext.X509publickey) -> str:
    __xar_m = pub
    if False:
        return k
    elif False:
        return pt
    elif False:
        nb = acr_tls_sansio_core__rsa_modulus_bytes(n, bits)
        if (nb is None):
            return ""
        else:
            return nb
    elif False:
        nb = acr_tls_sansio_core__rsa_modulus_bytes(n, bits)
        if (nb is None):
            return ""
        else:
            return nb
    elif False:
        return k
    elif False:
        return ""
    else:
        return None

# Check whether 32-byte pin matches any 32-byte entry in pins using constant-time equality.
# local
def acr_tls_sansio_core__pin_matches_any_p(pin: str, pins: list[str]) -> bool:
    if (pins is None):
        return None
    elif (al_num_eq(al_len(pin), 32) and
        al_num_eq(al_len(head(pins)), 32) and
        al_truthy(tc.bytes_ct_eq(pin, head(pins)))):
        return True
    else:
        return acr_tls_sansio_core__pin_matches_any_p(pin, tail(pins))

# Verify RFC 8446 Section 4.4.3 server CertificateVerify signature with strict key-type & curve binding.
# local
def acr_tls_sansio_core__verify_server_cv(scheme: int, sig: str, pub: xext.X509publickey, th_cert: str) -> bool:
    cv_msg = ("                                                                " + ("TLS 1.3, server CertificateVerify" + (bytes_byte(0) + th_cert)))
    salg = (xext.make_sigalg("", sym("ed25519"), None) if al_num_eq(scheme, 2055) else (xext.make_sigalg("", sym("ecdsa-sha256"), None) if al_num_eq(scheme, 1027) else (xext.make_sigalg("", sym("ecdsa-sha384"), None) if al_num_eq(scheme, 1283) else (xext.make_sigalg("", sym("ecdsa-sha512"), None) if al_num_eq(scheme, 1539) else (xext.make_sigalg("", sym("rsa-pss"), xext.make_pssparams(sym("sha256"), sym("sha256"), 32)) if al_num_eq(scheme, 2052) else (xext.make_sigalg("", sym("rsa-pss"), xext.make_pssparams(sym("sha384"), sym("sha384"), 48)) if al_num_eq(scheme, 2053) else (xext.make_sigalg("", sym("rsa-pss"), xext.make_pssparams(sym("sha512"), sym("sha512"), 64)) if al_num_eq(scheme, 2054) else (xext.make_sigalg("", sym("mldsa44"), None) if al_num_eq(scheme, 2308) else (xext.make_sigalg("", sym("mldsa65"), None) if al_num_eq(scheme, 2309) else (xext.make_sigalg("", sym("mldsa87"), None) if al_num_eq(scheme, 2310) else None))))))))))
    curve_ok = (lambda __xar_m: (
        (al_eq(curve, sym("p256")) if al_num_eq(scheme, 1027) else (al_eq(curve, sym("p384")) if al_num_eq(scheme, 1283) else (al_eq(curve, sym("p521")) if al_num_eq(scheme, 1539) else None)))
        if False
        else True
    ))(pub)
    if ((salg is None) or (not al_truthy(curve_ok))):
        return None
    else:
        __xar_m = xver.x509_verify_signature(cv_msg, salg, sig, pub, 2048, None)
        if False:
            return ok
        elif False:
            return None
        else:
            return None

# Parse a list of raw DER certificates strictly via lib/x509.aln, capping Unix timestamps at RFC 5280 year 9999.
# local
def acr_tls_sansio_core__parse_der_certs_loop(ders: list[str], acc: list[xext.X509cert]) -> P:
    if (ders is None):
        result = reverse(acc)
    else:
        __xar_m = x509.x509_parse_der(head(ders))
        if False:
            result = None
        elif False:
            nb = xext.x509cert_not_before_unix(cert)
            na = xext.x509cert_not_after_unix(cert)
            if ((nb < 0) or (na < 0) or (nb > na) or (nb > 253402300799) or (na > 253402300799)):
                result = None
            else:
                result = acr_tls_sansio_core__parse_der_certs_loop(tail(ders), cons(cert, acc))
        else:
            result = None
    assert al_truthy([xext.x509cert]), "ensures"
    return result

# True iff any certificate in cs uses an ML-DSA public key (triggers 2-cert PQC chain cap).
# local
def acr_tls_sansio_core__any_mldsa_cert_p(cs: list[xext.X509cert]) -> bool:
    if (cs is None):
        return None
    else:
        is_pq = (lambda __xar_m: (True if False else None))(xext.x509cert_spki(head(cs)))
        if al_truthy(is_pq):
            return True
        else:
            return acr_tls_sansio_core__any_mldsa_cert_p(tail(cs))

# Sum raw DER byte lengths across a list of DER strings.
# local
def acr_tls_sansio_core__sum_der_bytes(ders: list[str], acc: int) -> int:
    if (ders is None):
        return acc
    else:
        return acr_tls_sansio_core__sum_der_bytes(tail(ders), al_wrap((acc + al_len(head(ders)))))

# Project (not-before-ms . not-after-ms) bounds for every certificate in a list.
# local
def acr_tls_sansio_core__certs_to_bounds_ms(cs: list[xext.X509cert], acc: list[tuple[int, int]]) -> list[tuple[int, int]]:
    if (cs is None):
        return reverse(acc)
    else:
        c0 = head(cs)
        nb = al_wrap((xext.x509cert_not_before_unix(c0) * 1000))
        na = al_wrap((xext.x509cert_not_after_unix(c0) * 1000))
        return acr_tls_sansio_core__certs_to_bounds_ms(tail(cs), cons(cons(nb, na), acc))

# Verify that whole interval [lo-ms, hi-ms] lies inside [nb-ms, na-ms] for every pair in bounds.
# local
def acr_tls_sansio_core__bounds_cover_interval_p(bounds: list[tuple[int, int]], lo_ms: int, hi_ms: int) -> bool:
    if (bounds is None):
        return True
    elif ((lo_ms < head(head(bounds))) or (hi_ms > tail(head(bounds)))):
        return None
    else:
        return acr_tls_sansio_core__bounds_cover_interval_p(tail(bounds), lo_ms, hi_ms)

# Evaluate full peer certificate, SAN, PIN, and whole-interval [lo-ms, hi-ms] CA chain verification.
# local
def acr_tls_sansio_core__evaluate_peer_info(cfg: AcrTlsSansioCore__SansIoCfg, hs: AcrTlsSansioCore__HsState, cipher: int, tq: int, lo_ms: int, hi_ms: int) -> r.Result[AcrTlsSansioCore__SansIoPeerInfo, str]:
    ders = acr_tls_sansio_core__hsstate_cert_ders(hs)
    certs = acr_tls_sansio_core__parse_der_certs_loop(ders, None)
    if ((certs is None) or
        (al_truthy(acr_tls_sansio_core__any_mldsa_cert_p(certs)) and
            (al_len(certs) > acr_tls_sansio_core__max_pqc_certs()))):
        return r.err("ERR_NET_PROTO")
    else:
        leaf = head(certs)
        inters = tail(certs)
        pub = xext.x509cert_spki(leaf)
        leaf_pk = acr_tls_sansio_core__spki_canonical_bytes(pub)
        cv_pk = acr_tls_sansio_core__hsstate_cv_pubkey(hs)
        san = xext.x509extensions_san(xext.x509cert_extensions(leaf))
        sni = acr_tls_sansio_core__sansiocfg_sni(cfg)
        san_ok = (
            (lambda __xar_m: (b if False else (None if False else None)))(xext.x509_verify_host(leaf, sni, True))
            if (al_len(sni) > 0)
            else None
        )
        pin_ok = (lambda __xar_m: (
            acr_tls_sansio_core__pin_matches_any_p(lpin, acr_tls_sansio_core__sansiocfg_pins(cfg))
            if False
            else (None if False else None)
        ))(acr_tls_sansio_core__sansio_x509_pubkey_pin(pub))
        mode = acr_tls_sansio_core__sansiocfg_tls_mode(cfg)
        tot_bytes = acr_tls_sansio_core__sum_der_bytes(ders, 0)
        aead_lim = acr_tls_sansio_core__cipher_to_aead_limit(cipher)
        if (al_num_eq(al_len(leaf_pk), 0) or (not al_equal(leaf_pk, cv_pk))):
            return r.err("ERR_NET_PROTO")
        elif al_num_eq(mode, 3):
            if (not al_truthy(pin_ok)):
                return r.err("ERR_NET_PROTO")
            else:
                cbounds = acr_tls_sansio_core__certs_to_bounds_ms(certs, None)
                return r.ok(
                    acr_tls_sansio_core__make_sansiopeerinfo(
                        leaf_pk,
                        cv_pk,
                        xext.subjectaltname_dns_names(san),
                        xext.subjectaltname_ip_strings(san),
                        san_ok,
                        None,
                        True,
                        acr_tls_sansio_core__hsstate_kex_hybrid(hs),
                        acr_tls_sansio_core__hsstate_alpn(hs),
                        al_wrap((xext.x509cert_not_before_unix(leaf) * 1000)),
                        al_wrap((xext.x509cert_not_after_unix(leaf) * 1000)),
                        al_len(certs),
                        tot_bytes,
                        cbounds,
                        aead_lim
                    )
                )
        elif (al_num_eq(mode, 1) or al_num_eq(mode, 2)):
            if ((not al_num_eq(tq, 3)) or (lo_ms < 0) or (lo_ms > hi_ms)):
                return r.err("ERR_STATE")
            else:
                roots = acr_tls_sansio_core__parse_der_certs_loop(acr_tls_sansio_core__sansiocfg_ca_ders(cfg), None)
                if (roots is None):
                    return r.err("ERR_ARG")
                else:
                    lo_s = al_wrap((lo_ms // 1000))
                    hi_s = al_wrap((al_wrap((hi_ms + 999)) // 1000))
                    h_opt = (sni if (al_len(sni) > 0) else None)
                    opts_lo = xver.verifyopts_with_min_rsa_bits(
                        xver.verifyopts_with_strict_san(
                            xver.verifyopts_with_eku(
                                xver.verifyopts_with_hostname(xver.x509_verify_opts(lo_s), h_opt),
                                xext.oid_eku_server_auth()
                            ),
                            True
                        ),
                        2048
                    )
                    opts_hi = xver.verifyopts_with_min_rsa_bits(
                        xver.verifyopts_with_strict_san(
                            xver.verifyopts_with_eku(
                                xver.verifyopts_with_hostname(xver.x509_verify_opts(hi_s), h_opt),
                                xext.oid_eku_server_auth()
                            ),
                            True
                        ),
                        2048
                    )
                    r_lo = xver.x509_verify_chain(leaf, inters, roots, opts_lo)
                    r_hi = xver.x509_verify_chain(leaf, inters, roots, opts_hi)
                    __xar_m = r_lo
                    if False:
                        return r.err("ERR_NET_PROTO")
                    elif False:
                        __xar_m_2 = r_hi
                        if False:
                            return r.err("ERR_NET_PROTO")
                        elif False:
                            vchain = xver.verifyresult_chain(vr_lo)
                            vbounds = acr_tls_sansio_core__certs_to_bounds_ms(vchain, None)
                            if (not al_truthy(acr_tls_sansio_core__bounds_cover_interval_p(vbounds, lo_ms, hi_ms))):
                                return r.err("ERR_STATE")
                            elif (al_num_eq(mode, 2) and (not al_truthy(pin_ok))):
                                return r.err("ERR_NET_PROTO")
                            elif (not al_truthy(san_ok)):
                                return r.err("ERR_NET_PROTO")
                            else:
                                return r.ok(
                                    acr_tls_sansio_core__make_sansiopeerinfo(
                                        leaf_pk,
                                        cv_pk,
                                        xext.subjectaltname_dns_names(san),
                                        xext.subjectaltname_ip_strings(san),
                                        True,
                                        True,
                                        pin_ok,
                                        acr_tls_sansio_core__hsstate_kex_hybrid(hs),
                                        acr_tls_sansio_core__hsstate_alpn(hs),
                                        al_wrap((xext.x509cert_not_before_unix(leaf) * 1000)),
                                        al_wrap((xext.x509cert_not_after_unix(leaf) * 1000)),
                                        al_len(vchain),
                                        tot_bytes,
                                        vbounds,
                                        aead_lim
                                    )
                                )
                        else:
                            return None
                    else:
                        return None
        else:
            return r.err("ERR_ARG")

# Constant domain-separated 12-byte nonce for single-use ephemeral seed wrapping in SecretSlot.
# local
def acr_tls_sansio_core__eph_wrap_nonce() -> str:
    return "AOS-EPH-N12!"

# Constant domain-separated AAD for single-use ephemeral seed wrapping in SecretSlot.
# local
def acr_tls_sansio_core__eph_wrap_aad() -> str:
    return "AOS-TLS13-EPH-SEED-V1"

# Constant domain-separated 12-byte nonce for single-use c_hs_traffic wrapping in SecretSlot.
# local
def acr_tls_sansio_core__cf_wrap_nonce() -> str:
    return "AOS-CFW-N12!"

# Constant domain-separated AAD for single-use c_hs_traffic wrapping in SecretSlot.
# local
def acr_tls_sansio_core__cf_wrap_aad() -> str:
    return "AOS-TLS13-CF-WRAP-V1"

# Derive ephemeral X25519 scalar (32 B), ML-KEM-768 seed (64 B), and CH random (32 B) from seed32.
# local
def acr_tls_sansio_core__derive_eph_materials(seed32: str) -> tuple[str, str, str]:
    return [
        tc.hkdf_expand_label_h(32, seed32, "alien x25519 sk", "", 32),
        tc.hkdf_expand_label_h(32, seed32, "alien mlkem seed", "", 64),
        tc.hkdf_expand_label_h(32, seed32, "alien ch random", "", 32)
    ]

# Initialize a new sans-I/O client context from cfg and 32 B seed32, returning (ctx . ch-wire-record).
# Wraps seed32 under a fresh locked SecretSlot key so zero plaintext secrets reside in hs-state.
def acr_tls_sansio_core__sansio_init_ch(cfg: AcrTlsSansioCore__SansIoCfg, seed32: str, out_cap: int) -> r.Result[tuple[AcrTlsSansioCore__SansIoCoreCtx, str], str]:
    if (not al_num_eq(al_len(seed32), 32)):
        return r.err("ERR_ENTROPY")
    else:
        mats = acr_tls_sansio_core__derive_eph_materials(seed32)
        x_sk = al_at(mats, 0)
        ml_seed = al_at(mats, 1)
        ch_rand = al_at(mats, 2)
        kex_pol = acr_tls_sansio_core__sansiocfg_kex_policy(cfg)
        hyb_r = kem.x25519_mlkem768_client_share(ml_seed, x_sk)
        x_r = c.x25519_base(x_sk)
        __xar_m = hyb_r
        if False:
            return r.err("ERR_STATE")
        elif False:
            __xar_m_2 = x_r
            if False:
                return r.err("ERR_STATE")
            elif False:
                ch_msg = acr_tls_sansio_core__build_client_hello(ch_rand, hyb_share, x_pub, kex_pol, acr_tls_sansio_core__sansiocfg_sni(cfg), acr_tls_sansio_core__sansiocfg_alpn(cfg))
                ch_rec = acr_tls_sansio_core__sansio_build_record(22, 1, ch_msg)
                if (out_cap < al_len(ch_rec)):
                    return r.err("ERR_SIZE")
                else:
                    wrap_key = sha256(("AOS-TLS13-SANSIO-EPH-WRAP-V1" + seed32))
                    eph_slot = secret_slot_from_bytes(wrap_key)
                    wrapped = (
                        secret_slot_aead_seal(
                            3,
                            eph_slot,
                            acr_tls_sansio_core__eph_wrap_nonce(),
                            acr_tls_sansio_core__eph_wrap_aad(),
                            seed32
                        )
                        if (eph_slot > 0)
                        else ""
                    )
                    if ((eph_slot <= 0) or (not al_num_eq(al_len(wrapped), 48))):
                        if (eph_slot > 0):
                            secret_slot_wipe_bang(eph_slot)
                        return r.err("ERR_STATE")
                    else:
                        cid = acr_tls_sansio_core__seed_to_ctx_id(seed32)
                        bag0 = acr_tls_sansio_core__make_slotbag(0, eph_slot, 0, 0, 0)
                        hs0 = acr_tls_sansio_core__make_hsstate(
                            acr_tls_sansio_core__sansio_stage_ch_sent(),
                            None,
                            0,
                            wrapped,
                            ch_msg,
                            "",
                            "",
                            None,
                            ""
                        )
                        ctx0 = acr_tls_sansio_core__make_sansiocorectx(
                            cid,
                            0,
                            0,
                            0,
                            acr_tls_sansio_core__sansio_limit_gcm(),
                            acr_tls_sansio_core__sansio_suite_gcm(),
                            None,
                            eph_slot,
                            acr_tls_sansio_core__encode_hs_blob(bag0, hs0)
                        )
                        return r.ok(cons(ctx0, ch_rec))
            else:
                return None
        else:
            return None

# Compute KEX shared secret (X25519MLKEM768 or X25519) from unwrapped seed32 and ServerHello share.
# local
def acr_tls_sansio_core__compute_kex_shared(seed32: str, grp: int, peer_share: str) -> r.Result[str, str]:
    # with-arena
    mats = acr_tls_sansio_core__derive_eph_materials(seed32)
    x_sk = al_at(mats, 0)
    ml_seed = al_at(mats, 1)
    if al_num_eq(grp, acr_tls_sansio_core__grp_x25519_mlkem768()):
        return kem.x25519_mlkem768_client_decaps(ml_seed, x_sk, peer_share)
    else:
        return c.x25519(x_sk, peer_share)

# Process a plaintext ServerHello record (type 22) in stage CH_SENT, installing handshake SecretSlots.
# local
def acr_tls_sansio_core__step_server_hello(ctx: AcrTlsSansioCore__SansIoCoreCtx, cfg: AcrTlsSansioCore__SansIoCfg, bag0: AcrTlsSansioCore__SlotBag, hs: AcrTlsSansioCore__HsState, rec: str) -> AcrTlsSansioCore__SansIoStep:
    cid = acr_tls_sansio_core__sansiocorectx_ctx_id(ctx)
    eph_slot = acr_tls_sansio_core__slotbag_s0(bag0)
    fail_bang = (lambda code: (acr_tls_sansio_core__wipe_slot_bag_bang(bag0), AcrTlsSansioCore__SansStepFatal(cid, code))[-1])
    if ((al_len(rec) < 5) or
        (not al_num_eq(al_at(rec, 0), 22)) or
        (not al_num_eq(al_at(rec, 1), 3)) or
        (not al_num_eq(al_at(rec, 2), 3)) or
        (not al_num_eq(al_wrap((5 + tc.u16_be_at(rec, 3))), al_len(rec))) or
        (eph_slot <= 0) or
        (not al_truthy(secret_slot_live_p(eph_slot))) or
        (not al_num_eq(al_len(acr_tls_sansio_core__hsstate_wrapped_sec(hs)), 48))):
        return fail_bang("ERR_NET_PROTO")
    else:
        sh_msg = al_sub(rec, 5, al_len(rec))
        psh = acr_tls_sansio_core__parse_server_hello(sh_msg, acr_tls_sansio_core__sansiocfg_kex_policy(cfg))
        if (psh is None):
            return fail_bang("ERR_NET_PROTO")
        else:
            seed_opt = secret_slot_aead_open(
                3,
                eph_slot,
                acr_tls_sansio_core__eph_wrap_nonce(),
                acr_tls_sansio_core__eph_wrap_aad(),
                acr_tls_sansio_core__hsstate_wrapped_sec(hs)
            )
            secret_slot_wipe_bang(eph_slot)
            if ((seed_opt is None) or (not al_num_eq(al_len(seed_opt), 32))):
                return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
            else:
                __xar_m = acr_tls_sansio_core__compute_kex_shared(seed_opt, acr_tls_sansio_core__parsedsh_group(psh), acr_tls_sansio_core__parsedsh_share(psh))
                if False:
                    return AcrTlsSansioCore__SansStepFatal(cid, "ERR_NET_PROTO")
                elif False:
                    cipher = acr_tls_sansio_core__parsedsh_cipher(psh)
                    ctag = acr_tls_sansio_core__cipher_to_ctag(cipher)
                    hl = tc.tls_cipher_hash_len(cipher)
                    halg = acr_tls_sansio_core__cipher_to_halg(cipher)
                    kl = (16 if al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_aes128_gcm()) else 32)
                    tr1 = (acr_tls_sansio_core__hsstate_transcript(hs) + sh_msg)
                    slots_and_wrap = (
                        lambda th_sh:
                            (
                                lambda empty_h:
                                    (
                                        lambda z:
                                            (
                                                lambda early:
                                                    (
                                                        lambda d_early:
                                                            (
                                                                lambda hs_sec:
                                                                    (
                                                                        lambda c_hs:
                                                                            (
                                                                                lambda s_hs:
                                                                                    (
                                                                                        lambda d_hs:
                                                                                            (
                                                                                                lambda master:
                                                                                                    (
                                                                                                        lambda cf_wrap_k:
                                                                                                            (
                                                                                                                lambda s_master:
                                                                                                                    (
                                                                                                                        lambda s_cfw:
                                                                                                                            (
                                                                                                                                lambda s_shs:
                                                                                                                                    (
                                                                                                                                        lambda s_shk:
                                                                                                                                            (
                                                                                                                                                lambda wchs:
                                                                                                                                                    cons(acr_tls_sansio_core__make_slotbag(ctag, s_master, s_cfw, s_shs, s_shk), wchs)
                                                                                                                                            )((
                                                                                                                                                    secret_slot_aead_seal(
                                                                                                                                                        3,
                                                                                                                                                        s_cfw,
                                                                                                                                                        acr_tls_sansio_core__cf_wrap_nonce(),
                                                                                                                                                        acr_tls_sansio_core__cf_wrap_aad(),
                                                                                                                                                        c_hs
                                                                                                                                                    )
                                                                                                                                                    if (s_cfw > 0)
                                                                                                                                                    else ""
                                                                                                                                                ))
                                                                                                                                    )((
                                                                                                                                            secret_slot_hkdf_expand(halg, s_shs, acr_tls_sansio_core__sansio_hkdf_label(kl, "key", ""), kl)
                                                                                                                                            if (s_shs > 0)
                                                                                                                                            else 0
                                                                                                                                        ))
                                                                                                                            )(secret_slot_from_bytes(s_hs))
                                                                                                                    )(secret_slot_from_bytes(cf_wrap_k))
                                                                                                            )(secret_slot_from_bytes(master))
                                                                                                    )(tc.hkdf_expand_label_h(hl, c_hs, "alien cf wrap", "", 32))
                                                                                            )(tc.hkdf_extract_h(hl, d_hs, z))
                                                                                    )(tc.hkdf_expand_label_h(hl, hs_sec, "derived", empty_h, hl))
                                                                            )(tc.hkdf_expand_label_h(hl, hs_sec, "s hs traffic", th_sh, hl))
                                                                    )(tc.hkdf_expand_label_h(hl, hs_sec, "c hs traffic", th_sh, hl))
                                                            )(tc.hkdf_extract_h(hl, d_early, shared))
                                                    )(tc.hkdf_expand_label_h(hl, early, "derived", empty_h, hl))
                                            )(tc.hkdf_extract_h(hl, z, z))
                                    )(tc.zero_bytes(hl))
                            )(tc.tls_hash(hl, ""))
                    )(tc.tls_hash(hl, tr1))
                    bag1 = head(slots_and_wrap)
                    wrapped_chs = tail(slots_and_wrap)
                    if ((acr_tls_sansio_core__slotbag_s0(bag1) <= 0) or
                        (acr_tls_sansio_core__slotbag_s1(bag1) <= 0) or
                        (acr_tls_sansio_core__slotbag_s2(bag1) <= 0) or
                        (acr_tls_sansio_core__slotbag_s3(bag1) <= 0) or
                        (not al_num_eq(al_len(wrapped_chs), al_wrap((hl + 16))))):
                        acr_tls_sansio_core__wipe_slot_bag_bang(bag1)
                        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
                    else:
                        hs1 = acr_tls_sansio_core__make_hsstate(
                            acr_tls_sansio_core__sansio_stage_sh_done(),
                            al_bool(al_num_eq(acr_tls_sansio_core__parsedsh_group(psh), acr_tls_sansio_core__grp_x25519_mlkem768())),
                            0,
                            wrapped_chs,
                            tr1,
                            "",
                            "",
                            None,
                            ""
                        )
                        ctx1 = acr_tls_sansio_core__make_sansiocorectx(
                            cid,
                            0,
                            0,
                            0,
                            acr_tls_sansio_core__cipher_to_aead_limit(cipher),
                            acr_tls_sansio_core__cipher_to_suite_id(cipher),
                            None,
                            acr_tls_sansio_core__slotbag_s3(bag1),
                            acr_tls_sansio_core__encode_hs_blob(bag1, hs1)
                        )
                        return AcrTlsSansioCore__SansStepOk(ctx1, "", AcrTlsSansioCore__SansEvNone())
                else:
                    return None

# Verify server Finished verify_data in constant time directly inside SecretSlots.
# local
def acr_tls_sansio_core__verify_server_finished_slot(cipher: int, s_shs: int, th_cv: str, verify_data: str) -> bool:
    hl = tc.tls_cipher_hash_len(cipher)
    halg = acr_tls_sansio_core__cipher_to_halg(cipher)
    if ((not al_num_eq(al_len(verify_data), hl)) or
        (s_shs <= 0) or
        (not al_truthy(secret_slot_live_p(s_shs)))):
        return None
    else:
        fk_sl = secret_slot_hkdf_expand(halg, s_shs, acr_tls_sansio_core__sansio_hkdf_label(hl, "finished", ""), hl)
        mac_sl = (secret_slot_hmac_into(halg, fk_sl, th_cv) if (fk_sl > 0) else 0)
        got_sl = (secret_slot_from_bytes(verify_data) if (mac_sl > 0) else 0)
        ok = (secret_slot_ct_eq(mac_sl, got_sl) if (got_sl > 0) else None)
        _w = pqc.tls_slot_wipe_all_bang(fk_sl, mac_sl, got_sl, 0)
        return ok

# Build encrypted Client Finished record (type 23) from unwrapped c_hs_traffic and th_sf.
# local
def acr_tls_sansio_core__build_client_finished_rec(cipher: int, c_hs: str, th_sf: str) -> str | None:
    hl = tc.tls_cipher_hash_len(cipher)
    fk = tc.hkdf_expand_label_h(hl, c_hs, "finished", "", hl)
    vd = tc.tls_hmac(hl, fk, th_sf)
    fin_msg = acr_tls_sansio_core__hs_msg(20, vd)
    inner = (fin_msg + bytes_byte(22))
    ckey_sl = pqc.tls_slot_from_key(tc.tls_traffic_key(cipher, c_hs))
    civ = tc.tls_traffic_iv(cipher, c_hs)
    hdr = acr_tls_sansio_core__sansio_build_record(23, 3, tc.zero_bytes(0))
    aad = (al_sub(hdr, 0, 3) + tc.bytes_u16_be(al_wrap((al_len(inner) + 16))))
    if ((ckey_sl <= 0) or (not al_num_eq(al_len(civ), 12))):
        if (ckey_sl > 0):
            secret_slot_wipe_bang(ckey_sl)
        return None
    else:
        ct = pqc.tls_slot_seal(cipher, ckey_sl, acr_tls_sansio_core__sansio_tls_nonce(civ, 0), aad, inner)
        _w = secret_slot_wipe_bang(ckey_sl)
        if (not al_num_eq(al_len(ct), al_wrap((al_len(inner) + 16)))):
            return None
        else:
            return (aad + ct)

# Complete handshake at Server Finished: verify MAC & identity, derive app SecretSlots, build Client Finished.
# local
def acr_tls_sansio_core__finish_handshake(ctx: AcrTlsSansioCore__SansIoCoreCtx, cfg: AcrTlsSansioCore__SansIoCfg, bag0: AcrTlsSansioCore__SlotBag, hs: AcrTlsSansioCore__HsState, fin_msg: str, tq: int, lo_ms: int, hi_ms: int, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    cid = acr_tls_sansio_core__sansiocorectx_ctx_id(ctx)
    s_master = acr_tls_sansio_core__slotbag_s0(bag0)
    s_cfw = acr_tls_sansio_core__slotbag_s1(bag0)
    s_shs = acr_tls_sansio_core__slotbag_s2(bag0)
    ctag = acr_tls_sansio_core__slotbag_ctag(bag0)
    cipher = acr_tls_sansio_core__ctag_to_cipher(ctag)
    hl = tc.tls_cipher_hash_len(cipher)
    halg = acr_tls_sansio_core__cipher_to_halg(cipher)
    kl = (16 if al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_aes128_gcm()) else 32)
    fail_bang = (lambda code: (acr_tls_sansio_core__wipe_slot_bag_bang(bag0), AcrTlsSansioCore__SansStepFatal(cid, code))[-1])
    if ((not al_num_eq(al_len(fin_msg), al_wrap((4 + hl)))) or
        (not al_num_eq(al_at(fin_msg, 0), 20)) or
        (not al_num_eq(tc.u24_be_at(fin_msg, 1), hl))):
        return fail_bang("ERR_NET_PROTO")
    else:
        th_cv = tc.tls_hash(hl, acr_tls_sansio_core__hsstate_transcript(hs))
        vd = al_sub(fin_msg, 4, al_wrap((4 + hl)))
        if (not al_truthy(acr_tls_sansio_core__verify_server_finished_slot(cipher, s_shs, th_cv, vd))):
            return fail_bang("ERR_TLS_BAD_RECORD_MAC")
        else:
            __xar_m = acr_tls_sansio_core__evaluate_peer_info(cfg, hs, cipher, tq, lo_ms, hi_ms)
            if False:
                return fail_bang(e)
            elif False:
                need_out = al_wrap((26 + hl))
                if (out_cap < need_out):
                    return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE")
                else:
                    tr_sf = (acr_tls_sansio_core__hsstate_transcript(hs) + fin_msg)
                    th_sf = tc.tls_hash(hl, tr_sf)
                    chs_opt = secret_slot_aead_open(
                        3,
                        s_cfw,
                        acr_tls_sansio_core__cf_wrap_nonce(),
                        acr_tls_sansio_core__cf_wrap_aad(),
                        acr_tls_sansio_core__hsstate_wrapped_sec(hs)
                    )
                    cfin_rec = (
                        acr_tls_sansio_core__build_client_finished_rec(cipher, chs_opt, th_sf)
                        if ((not (chs_opt is None)) and al_num_eq(al_len(chs_opt), hl))
                        else None
                    )
                    if (cfin_rec is None):
                        return fail_bang("ERR_STATE")
                    else:
                        c_ap_sec = secret_slot_hkdf_expand(
                            halg,
                            s_master,
                            acr_tls_sansio_core__sansio_hkdf_label(hl, "c ap traffic", th_sf),
                            hl
                        )
                        s_ap_sec = (
                            secret_slot_hkdf_expand(
                                halg,
                                s_master,
                                acr_tls_sansio_core__sansio_hkdf_label(hl, "s ap traffic", th_sf),
                                hl
                            )
                            if (c_ap_sec > 0)
                            else 0
                        )
                        pair_sl = (secret_slot_concat(c_ap_sec, s_ap_sec) if ((c_ap_sec > 0) and (s_ap_sec > 0)) else 0)
                        _wt = pqc.tls_slot_wipe_all_bang(c_ap_sec, s_ap_sec, 0, 0)
                        acr_tls_sansio_core__wipe_slot_bag_bang(bag0)
                        if (pair_sl <= 0):
                            return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
                        else:
                            ctx_rdy = acr_tls_sansio_core__make_sansiocorectx(
                                cid,
                                1,
                                0,
                                0,
                                acr_tls_sansio_core__cipher_to_aead_limit(cipher),
                                acr_tls_sansio_core__cipher_to_suite_id(cipher),
                                None,
                                pair_sl,
                                ""
                            )
                            return AcrTlsSansioCore__SansStepDone(ctx_rdy, cfin_rec, pinfo)
            else:
                return None

# Consume one complete 4-byte-framed encrypted handshake message in strict RFC 8446 order.
# local
def acr_tls_sansio_core__apply_enc_hs_msg(ctx: AcrTlsSansioCore__SansIoCoreCtx, cfg: AcrTlsSansioCore__SansIoCfg, bag0: AcrTlsSansioCore__SlotBag, hs: AcrTlsSansioCore__HsState, msg: str, rest_frag: str, tq: int, lo_ms: int, hi_ms: int, out_cap: int) -> r.Result[tuple[AcrTlsSansioCore__HsState, r.Option[AcrTlsSansioCore__SansIoStep]], str]:
    stage = acr_tls_sansio_core__hsstate_stage(hs)
    typ = al_at(msg, 0)
    tr0 = acr_tls_sansio_core__hsstate_transcript(hs)
    tr1 = (tr0 + msg)
    if (al_len(tr1) > acr_tls_sansio_core__max_transcript()):
        return r.err("ERR_SIZE")
    elif (al_num_eq(stage, acr_tls_sansio_core__sansio_stage_sh_done()) and al_num_eq(typ, 8)):
        alpn = acr_tls_sansio_core__parse_encrypted_exts(msg, acr_tls_sansio_core__sansiocfg_alpn(cfg))
        if (alpn is None):
            return r.err("ERR_NET_PROTO")
        else:
            return r.ok(
                cons(
                    acr_tls_sansio_core__make_hsstate(
                        acr_tls_sansio_core__sansio_stage_ee_done(),
                        acr_tls_sansio_core__hsstate_kex_hybrid(hs),
                        acr_tls_sansio_core__hsstate_hs_rx_seq(hs),
                        acr_tls_sansio_core__hsstate_wrapped_sec(hs),
                        tr1,
                        rest_frag,
                        alpn,
                        None,
                        ""
                    ),
                    r.none()
                )
            )
    elif (al_num_eq(stage, acr_tls_sansio_core__sansio_stage_ee_done()) and al_num_eq(typ, 11)):
        ders = acr_tls_sansio_core__parse_cert_msg(msg)
        if (ders is None):
            return r.err("ERR_NET_PROTO")
        else:
            return r.ok(
                cons(
                    acr_tls_sansio_core__make_hsstate(
                        acr_tls_sansio_core__sansio_stage_cert_done(),
                        acr_tls_sansio_core__hsstate_kex_hybrid(hs),
                        acr_tls_sansio_core__hsstate_hs_rx_seq(hs),
                        acr_tls_sansio_core__hsstate_wrapped_sec(hs),
                        tr1,
                        rest_frag,
                        acr_tls_sansio_core__hsstate_alpn(hs),
                        ders,
                        ""
                    ),
                    r.none()
                )
            )
    elif (al_num_eq(stage, acr_tls_sansio_core__sansio_stage_cert_done()) and al_num_eq(typ, 15)):
        cv = acr_tls_sansio_core__parse_cert_verify_msg(msg)
        ders = acr_tls_sansio_core__hsstate_cert_ders(hs)
        hl = tc.tls_cipher_hash_len(acr_tls_sansio_core__ctag_to_cipher(acr_tls_sansio_core__slotbag_ctag(bag0)))
        if ((cv is None) or (ders is None)):
            return r.err("ERR_NET_PROTO")
        else:
            __xar_m = x509.x509_parse_der(head(ders))
            if False:
                return r.err("ERR_NET_PROTO")
            elif False:
                pub = xext.x509cert_spki(leaf)
                th_cert = tc.tls_hash(hl, tr0)
                if (not al_truthy(acr_tls_sansio_core__verify_server_cv(head(cv), tail(cv), pub, th_cert))):
                    return r.err("ERR_NET_PROTO")
                else:
                    return r.ok(
                        cons(
                            acr_tls_sansio_core__make_hsstate(
                                acr_tls_sansio_core__sansio_stage_cv_done(),
                                acr_tls_sansio_core__hsstate_kex_hybrid(hs),
                                acr_tls_sansio_core__hsstate_hs_rx_seq(hs),
                                acr_tls_sansio_core__hsstate_wrapped_sec(hs),
                                tr1,
                                rest_frag,
                                acr_tls_sansio_core__hsstate_alpn(hs),
                                ders,
                                acr_tls_sansio_core__spki_canonical_bytes(pub)
                            ),
                            r.none()
                        )
                    )
            else:
                return None
    elif (al_num_eq(stage, acr_tls_sansio_core__sansio_stage_cv_done()) and al_num_eq(typ, 20)):
        if (al_len(rest_frag) > 0):
            return r.err("ERR_NET_PROTO")
        else:
            return r.ok(
                cons(
                    hs,
                    r.some(acr_tls_sansio_core__finish_handshake(ctx, cfg, bag0, hs, msg, tq, lo_ms, hi_ms, out_cap))
                )
            )
    else:
        return r.err("ERR_NET_PROTO")

# Drain all complete 4-byte-framed handshake messages currently buffered in hs.frag-buf.
# local
def acr_tls_sansio_core__drain_enc_hs_msgs(ctx: AcrTlsSansioCore__SansIoCoreCtx, cfg: AcrTlsSansioCore__SansIoCfg, bag0: AcrTlsSansioCore__SlotBag, hs: AcrTlsSansioCore__HsState, tq: int, lo_ms: int, hi_ms: int, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    fb = acr_tls_sansio_core__hsstate_frag_buf(hs)
    fl = al_len(fb)
    cid = acr_tls_sansio_core__sansiocorectx_ctx_id(ctx)
    sh = acr_tls_sansio_core__sansiocorectx_slot_handle(ctx)
    if (fl < 4):
        ctx1 = acr_tls_sansio_core__make_sansiocorectx(
            cid,
            0,
            0,
            0,
            acr_tls_sansio_core__sansiocorectx_aead_limit(ctx),
            acr_tls_sansio_core__sansiocorectx_suite_id(ctx),
            None,
            sh,
            acr_tls_sansio_core__encode_hs_blob(bag0, hs)
        )
        return AcrTlsSansioCore__SansStepOk(ctx1, "", AcrTlsSansioCore__SansEvNone())
    else:
        mlen = al_wrap((4 + tc.u24_be_at(fb, 1)))
        if (mlen > acr_tls_sansio_core__max_hs_frag()):
            acr_tls_sansio_core__wipe_slot_bag_bang(bag0)
            return AcrTlsSansioCore__SansStepFatal(cid, "ERR_SIZE")
        elif (fl < mlen):
            ctx1 = acr_tls_sansio_core__make_sansiocorectx(
                cid,
                0,
                0,
                0,
                acr_tls_sansio_core__sansiocorectx_aead_limit(ctx),
                acr_tls_sansio_core__sansiocorectx_suite_id(ctx),
                None,
                sh,
                acr_tls_sansio_core__encode_hs_blob(bag0, hs)
            )
            return AcrTlsSansioCore__SansStepOk(ctx1, "", AcrTlsSansioCore__SansEvNone())
        else:
            msg = al_sub(fb, 0, mlen)
            rest = al_sub(fb, mlen, fl)
            __xar_m = acr_tls_sansio_core__apply_enc_hs_msg(ctx, cfg, bag0, hs, msg, rest, tq, lo_ms, hi_ms, out_cap)
            if False:
                acr_tls_sansio_core__wipe_slot_bag_bang(bag0)
                return AcrTlsSansioCore__SansStepFatal(cid, e)
            elif False:
                __xar_m_2 = tail(pr)
                if False:
                    return done
                elif False:
                    return acr_tls_sansio_core__drain_enc_hs_msgs(ctx, cfg, bag0, head(pr), tq, lo_ms, hi_ms, out_cap)
                else:
                    return None
            else:
                return None

# Decrypt one encrypted server handshake record (type 23) and feed its inner HS bytes to the reassembler.
# local
def acr_tls_sansio_core__step_enc_hs_record(ctx: AcrTlsSansioCore__SansIoCoreCtx, cfg: AcrTlsSansioCore__SansIoCfg, bag0: AcrTlsSansioCore__SlotBag, hs: AcrTlsSansioCore__HsState, rec: str, tq: int, lo_ms: int, hi_ms: int, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    cid = acr_tls_sansio_core__sansiocorectx_ctx_id(ctx)
    ctag = acr_tls_sansio_core__slotbag_ctag(bag0)
    cipher = acr_tls_sansio_core__ctag_to_cipher(ctag)
    halg = acr_tls_sansio_core__cipher_to_halg(cipher)
    s_shs = acr_tls_sansio_core__slotbag_s2(bag0)
    s_shk = acr_tls_sansio_core__slotbag_s3(bag0)
    fail_bang = (lambda code: (acr_tls_sansio_core__wipe_slot_bag_bang(bag0), AcrTlsSansioCore__SansStepFatal(cid, code))[-1])
    if ((al_len(rec) < 22) or
        (not al_num_eq(al_at(rec, 0), 23)) or
        (not al_num_eq(al_at(rec, 1), 3)) or
        (not al_num_eq(al_at(rec, 2), 3)) or
        (not al_num_eq(al_wrap((5 + tc.u16_be_at(rec, 3))), al_len(rec))) or
        (tc.u16_be_at(rec, 3) > acr_tls_sansio_core__max_ciphertext()) or
        (cipher <= 0) or
        (s_shs <= 0) or
        (s_shk <= 0) or
        (not al_truthy(secret_slot_live_p(s_shs))) or
        (not al_truthy(secret_slot_live_p(s_shk)))):
        return fail_bang("ERR_NET_PROTO")
    elif (acr_tls_sansio_core__hsstate_hs_rx_seq(hs) >= 64):
        return fail_bang("ERR_LIMIT")
    else:
        hdr = al_sub(rec, 0, 5)
        ct = al_sub(rec, 5, al_len(rec))
        iv = secret_slot_hkdf_iv12(halg, s_shs, acr_tls_sansio_core__sansio_hkdf_label(12, "iv", ""))
        seq = acr_tls_sansio_core__hsstate_hs_rx_seq(hs)
        inner = (
            pqc.tls_slot_open(cipher, s_shk, acr_tls_sansio_core__sansio_tls_nonce(iv, seq), hdr, ct)
            if al_num_eq(al_len(iv), 12)
            else None
        )
        if (inner is None):
            return fail_bang("ERR_TLS_BAD_RECORD_MAC")
        else:
            sp = acr_tls_sansio_core__strip_inner(inner)
            if (sp is None):
                return fail_bang("ERR_NET_PROTO")
            elif (not al_num_eq(head(sp), 22)):
                return fail_bang("ERR_NET_PROTO")
            elif (al_num_eq(al_len(tail(sp)), 0) or (al_len(tail(sp)) > acr_tls_sansio_core__max_plaintext())):
                return fail_bang("ERR_NET_PROTO")
            elif (al_wrap((al_len(acr_tls_sansio_core__hsstate_frag_buf(hs)) + al_len(tail(sp)))) > acr_tls_sansio_core__max_hs_frag()):
                return fail_bang("ERR_SIZE")
            else:
                hs1 = acr_tls_sansio_core__make_hsstate(
                    acr_tls_sansio_core__hsstate_stage(hs),
                    acr_tls_sansio_core__hsstate_kex_hybrid(hs),
                    al_wrap((seq + 1)),
                    acr_tls_sansio_core__hsstate_wrapped_sec(hs),
                    acr_tls_sansio_core__hsstate_transcript(hs),
                    (acr_tls_sansio_core__hsstate_frag_buf(hs) + tail(sp)),
                    acr_tls_sansio_core__hsstate_alpn(hs),
                    acr_tls_sansio_core__hsstate_cert_ders(hs),
                    acr_tls_sansio_core__hsstate_cv_pubkey(hs)
                )
                return acr_tls_sansio_core__drain_enc_hs_msgs(ctx, cfg, bag0, hs1, tq, lo_ms, hi_ms, out_cap)

# Process one 5-byte-framed wire record during handshake (ignoring middlebox CCS type 20).
# local
def acr_tls_sansio_core__step_single_hs_rec(ctx: AcrTlsSansioCore__SansIoCoreCtx, cfg: AcrTlsSansioCore__SansIoCfg, rec: str, tq: int, lo_ms: int, hi_ms: int, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    cid = acr_tls_sansio_core__sansiocorectx_ctx_id(ctx)
    if (al_truthy(acr_tls_sansio_core__sansiocorectx_wiped(ctx)) or
        (acr_tls_sansio_core__sansiocorectx_epoch(ctx) > 0) or
        (acr_tls_sansio_core__sansiocorectx_slot_handle(ctx) <= 0)):
        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
    elif (al_num_eq(al_len(rec), 6) and
        al_num_eq(al_at(rec, 0), 20) and
        al_num_eq(al_at(rec, 1), 3) and
        al_num_eq(al_at(rec, 2), 3) and
        al_num_eq(al_at(rec, 3), 0) and
        al_num_eq(al_at(rec, 4), 1) and
        al_num_eq(al_at(rec, 5), 1)):
        return AcrTlsSansioCore__SansStepOk(ctx, "", AcrTlsSansioCore__SansEvNone())
    else:
        dec = acr_tls_sansio_core__decode_hs_blob(acr_tls_sansio_core__sansiocorectx_hs_state(ctx))
        if (dec is None):
            acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
            return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
        else:
            bag0 = head(dec)
            hs = tail(dec)
            if al_num_eq(acr_tls_sansio_core__hsstate_stage(hs), acr_tls_sansio_core__sansio_stage_ch_sent()):
                return acr_tls_sansio_core__step_server_hello(ctx, cfg, bag0, hs, rec)
            else:
                return acr_tls_sansio_core__step_enc_hs_record(ctx, cfg, bag0, hs, rec, tq, lo_ms, hi_ms, out_cap)

# Loop over one or more concatenated 5-byte-framed handshake records (supports single-record wire
# feeding AND concatenated multi-record flights such as tls-sans-io-port-self-test-p).
# local
def acr_tls_sansio_core__on_hs_records_loop(ctx: AcrTlsSansioCore__SansIoCoreCtx, cfg: AcrTlsSansioCore__SansIoCfg, buf: str, off: int, tq: int, lo_ms: int, hi_ms: int, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    n = al_len(buf)
    cid = acr_tls_sansio_core__sansiocorectx_ctx_id(ctx)
    if al_num_eq(off, n):
        return AcrTlsSansioCore__SansStepOk(ctx, "", AcrTlsSansioCore__SansEvNone())
    elif (al_wrap((off + 5)) > n):
        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_NET_PROTO")
    else:
        plen = tc.u16_be_at(buf, al_wrap((off + 3)))
        end = al_wrap((al_wrap((off + 5)) + plen))
        if ((plen > acr_tls_sansio_core__max_ciphertext()) or (end > n)):
            acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
            return AcrTlsSansioCore__SansStepFatal(cid, "ERR_NET_PROTO")
        else:
            rec = al_sub(buf, off, end)
            match acr_tls_sansio_core__step_single_hs_rec(ctx, cfg, rec, tq, lo_ms, hi_ms, out_cap):
                case AcrTlsSansioCore__SansStepOk(ctx1, _, _):
                    if al_num_eq(end, n):
                        return AcrTlsSansioCore__SansStepOk(ctx1, "", AcrTlsSansioCore__SansEvNone())
                    else:
                        return acr_tls_sansio_core__on_hs_records_loop(ctx1, cfg, buf, end, tq, lo_ms, hi_ms, out_cap)
                case AcrTlsSansioCore__SansStepDone(ctx_rdy, cfin, pinfo):
                    if al_num_eq(end, n):
                        return AcrTlsSansioCore__SansStepDone(ctx_rdy, cfin, pinfo)
                    else:
                        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx_rdy)
                        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_NET_PROTO")
                case AcrTlsSansioCore__SansStepRetry(ctx_r, code):
                    return AcrTlsSansioCore__SansStepRetry(ctx_r, code)
                case AcrTlsSansioCore__SansStepFatal(fid, code):
                    return AcrTlsSansioCore__SansStepFatal(fid, code)

# Advance the sans-I/O TLS 1.3 handshake by one record (or a concatenated multi-record flight).
def acr_tls_sansio_core__sansio_on_hs_record(ctx: AcrTlsSansioCore__SansIoCoreCtx, cfg: AcrTlsSansioCore__SansIoCfg, rec_bytes: str, tq: int, lo_ms: int, hi_ms: int, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    if (al_len(rec_bytes) <= 0):
        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
        return AcrTlsSansioCore__SansStepFatal(acr_tls_sansio_core__sansiocorectx_ctx_id(ctx), "ERR_NET_PROTO")
    else:
        multi = (
            al_bool((al_len(rec_bytes) >= 5)) and
            al_bool((al_wrap((5 + tc.u16_be_at(rec_bytes, 3))) < al_len(rec_bytes)))
        )
        if (al_truthy(multi) and (out_cap < 80)):
            return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE")
        else:
            return acr_tls_sansio_core__on_hs_records_loop(ctx, cfg, rec_bytes, 0, tq, lo_ms, hi_ms, out_cap)

# Validate one or more coalesced RFC 8446 Section 4.6.1 NewSessionTicket messages in body.
# local
def acr_tls_sansio_core__valid_nst_loop(body: str, off: int, n: int, cnt: int) -> bool:
    if al_num_eq(off, n):
        return al_bool((cnt > 0))
    elif ((cnt >= 8) or (al_wrap((off + 17)) > n) or (not al_num_eq(al_at(body, off), 4))):
        return None
    else:
        mlen = al_wrap((4 + tc.u24_be_at(body, al_wrap((off + 1)))))
        end = al_wrap((off + mlen))
        if ((mlen < 17) or (end > n)):
            return None
        else:
            msg = al_sub(body, off, end)
            t_off = al_wrap((13 + al_at(msg, 12)))
            if (al_wrap((t_off + 2)) > mlen):
                return None
            else:
                tlen = tc.u16_be_at(msg, t_off)
                if ((tlen <= 0) or
                    (acr_tls_sansio_core__parse_exts_exact(msg, al_wrap((al_wrap((t_off + 2)) + tlen))) is None)):
                    return None
                else:
                    return acr_tls_sansio_core__valid_nst_loop(body, end, n, al_wrap((cnt + 1)))

# True iff body consists of 1..8 valid RFC 8446 NewSessionTicket handshake messages (discarded cleanly).
# local
def acr_tls_sansio_core__valid_nst_p(body: str) -> bool:
    return acr_tls_sansio_core__valid_nst_loop(body, 0, al_len(body), 0)

# Decrypt and authenticate one post-handshake ApplicationData record (type 23) via SecretSlot.
# Advances rx-seq (or rotates RX half of pair-slot on authenticated KeyUpdate); wipes slot on fatal error/alert.
def acr_tls_sansio_core__sansio_open_app(ctx: AcrTlsSansioCore__SansIoCoreCtx, rec_bytes: str, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    cid = acr_tls_sansio_core__sansiocorectx_ctx_id(ctx)
    pair_sl = acr_tls_sansio_core__sansiocorectx_slot_handle(ctx)
    fail_bang = (lambda code: (acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx), AcrTlsSansioCore__SansStepFatal(cid, code))[-1])
    if (not al_truthy(acr_tls_sansio_core__sansio_ctx_slots_live_p(ctx))):
        return fail_bang("ERR_STATE")
    elif ((acr_tls_sansio_core__sansiocorectx_rx_seq(ctx) < 0) or
        (acr_tls_sansio_core__sansiocorectx_rx_seq(ctx) >= acr_tls_sansio_core__sansiocorectx_aead_limit(ctx))):
        return fail_bang("ERR_LIMIT")
    elif ((al_len(rec_bytes) < 22) or
        (not al_num_eq(al_at(rec_bytes, 0), 23)) or
        (not al_num_eq(al_at(rec_bytes, 1), 3)) or
        (not al_num_eq(al_at(rec_bytes, 2), 3)) or
        (not al_num_eq(al_wrap((5 + tc.u16_be_at(rec_bytes, 3))), al_len(rec_bytes))) or
        (tc.u16_be_at(rec_bytes, 3) > acr_tls_sansio_core__max_ciphertext())):
        return fail_bang("ERR_NET_PROTO")
    else:
        plen = secret_slot_len(pair_sl)
        cipher = acr_tls_sansio_core__ready_slot_cipher(acr_tls_sansio_core__sansiocorectx_suite_id(ctx), plen)
        hl = tc.tls_cipher_hash_len(cipher)
        halg = acr_tls_sansio_core__cipher_to_halg(cipher)
        kl = (16 if al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_aes128_gcm()) else 32)
        rx_sec = secret_slot_slice(pair_sl, hl, hl)
        rx_key = (
            secret_slot_hkdf_expand(halg, rx_sec, acr_tls_sansio_core__sansio_hkdf_label(kl, "key", ""), kl)
            if (rx_sec > 0)
            else 0
        )
        iv = (
            secret_slot_hkdf_iv12(halg, rx_sec, acr_tls_sansio_core__sansio_hkdf_label(12, "iv", ""))
            if (rx_sec > 0)
            else ""
        )
        hdr = al_sub(rec_bytes, 0, 5)
        ct = al_sub(rec_bytes, 5, al_len(rec_bytes))
        if ((rx_sec <= 0) or (rx_key <= 0) or (not al_num_eq(al_len(iv), 12))):
            pqc.tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0)
            return fail_bang("ERR_STATE")
        else:
            inner = pqc.tls_slot_open(
                cipher,
                rx_key,
                acr_tls_sansio_core__sansio_tls_nonce(iv, acr_tls_sansio_core__sansiocorectx_rx_seq(ctx)),
                hdr,
                ct
            )
            if (inner is None):
                pqc.tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0)
                return fail_bang("ERR_TLS_BAD_RECORD_MAC")
            else:
                sp = acr_tls_sansio_core__strip_inner(inner)
                if (sp is None):
                    pqc.tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0)
                    return fail_bang("ERR_NET_PROTO")
                else:
                    ict = head(sp)
                    body = tail(sp)
                    ctx_next = acr_tls_sansio_core__make_sansiocorectx(
                        cid,
                        acr_tls_sansio_core__sansiocorectx_epoch(ctx),
                        acr_tls_sansio_core__sansiocorectx_tx_seq(ctx),
                        al_wrap((acr_tls_sansio_core__sansiocorectx_rx_seq(ctx) + 1)),
                        acr_tls_sansio_core__sansiocorectx_aead_limit(ctx),
                        acr_tls_sansio_core__sansiocorectx_suite_id(ctx),
                        None,
                        pair_sl,
                        ""
                    )
                    if al_num_eq(ict, 23):
                        pqc.tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0)
                        if (al_len(body) > acr_tls_sansio_core__max_plaintext()):
                            return fail_bang("ERR_NET_PROTO")
                        elif (al_len(body) > out_cap):
                            return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE")
                        else:
                            return AcrTlsSansioCore__SansStepOk(ctx_next, body, AcrTlsSansioCore__SansEvPlaintext(body))
                    elif al_num_eq(ict, 21):
                        pqc.tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0)
                        if (not al_num_eq(al_len(body), 2)):
                            return fail_bang("ERR_NET_PROTO")
                        else:
                            lvl = al_at(body, 0)
                            desc = al_at(body, 1)
                            if (not (al_num_eq(lvl, 1) or al_num_eq(lvl, 2))):
                                return fail_bang("ERR_NET_PROTO")
                            elif al_num_eq(desc, 0):
                                return AcrTlsSansioCore__SansStepOk(ctx_next, "", AcrTlsSansioCore__SansEvCloseNotify())
                            elif (al_num_eq(lvl, 1) and al_num_eq(desc, 90)):
                                return AcrTlsSansioCore__SansStepOk(ctx_next, "", AcrTlsSansioCore__SansEvNone())
                            else:
                                ctx_w = acr_tls_sansio_core__sansio_scrub_ctx_bang(ctx_next)
                                return AcrTlsSansioCore__SansStepOk(ctx_w, "", AcrTlsSansioCore__SansEvFatalAlert(desc))
                    elif al_num_eq(ict, 22):
                        if (al_num_eq(al_len(body), 5) and
                            al_num_eq(al_at(body, 0), 24) and
                            al_num_eq(tc.u24_be_at(body, 1), 1) and
                            (al_at(body, 4) <= 1)):
                            req = al_bool(al_num_eq(al_at(body, 4), 1))
                            tx_sec = secret_slot_slice(pair_sl, 0, hl)
                            nrx_sec = secret_slot_hkdf_expand(
                                halg,
                                rx_sec,
                                acr_tls_sansio_core__sansio_hkdf_label(hl, "traffic upd", ""),
                                hl
                            )
                            new_pair = (secret_slot_concat(tx_sec, nrx_sec) if ((tx_sec > 0) and (nrx_sec > 0)) else 0)
                            _w = pqc.tls_slot_wipe_all_bang(rx_sec, rx_key, tx_sec, nrx_sec)
                            if (new_pair <= 0):
                                return fail_bang("ERR_STATE")
                            else:
                                secret_slot_wipe_bang(pair_sl)
                                ctx_ku = acr_tls_sansio_core__make_sansiocorectx(
                                    cid,
                                    al_wrap((acr_tls_sansio_core__sansiocorectx_epoch(ctx) + 1)),
                                    acr_tls_sansio_core__sansiocorectx_tx_seq(ctx),
                                    0,
                                    acr_tls_sansio_core__sansiocorectx_aead_limit(ctx),
                                    acr_tls_sansio_core__sansiocorectx_suite_id(ctx),
                                    None,
                                    new_pair,
                                    ""
                                )
                                return AcrTlsSansioCore__SansStepOk(ctx_ku, "", AcrTlsSansioCore__SansEvKeyUpdate(req))
                        elif al_truthy(acr_tls_sansio_core__valid_nst_p(body)):
                            pqc.tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0)
                            return AcrTlsSansioCore__SansStepOk(ctx_next, "", AcrTlsSansioCore__SansEvNone())
                        else:
                            pqc.tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0)
                            return fail_bang("ERR_NET_PROTO")
                    else:
                        pqc.tls_slot_wipe_all_bang(rx_sec, rx_key, 0, 0)
                        return fail_bang("ERR_NET_PROTO")

# Seal an inner plaintext with content type ict using TX half of pair-slot at tx-seq.
# local
def acr_tls_sansio_core__seal_inner_record(ctx: AcrTlsSansioCore__SansIoCoreCtx, ict: int, body: str, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    cid = acr_tls_sansio_core__sansiocorectx_ctx_id(ctx)
    pair_sl = acr_tls_sansio_core__sansiocorectx_slot_handle(ctx)
    need = al_wrap((22 + al_len(body)))
    if (al_truthy(acr_tls_sansio_core__sansiocorectx_wiped(ctx)) or (pair_sl <= 0)):
        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
    elif (acr_tls_sansio_core__sansiocorectx_epoch(ctx) < 1):
        return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_STATE")
    elif (not al_truthy(acr_tls_sansio_core__sansio_ctx_slots_live_p(ctx))):
        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
    elif ((acr_tls_sansio_core__sansiocorectx_tx_seq(ctx) < 0) or
        (acr_tls_sansio_core__sansiocorectx_tx_seq(ctx) >= acr_tls_sansio_core__sansiocorectx_aead_limit(ctx))):
        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_LIMIT")
    elif (al_len(body) > acr_tls_sansio_core__max_plaintext()):
        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_SIZE")
    elif (out_cap < need):
        return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE")
    else:
        plen = secret_slot_len(pair_sl)
        cipher = acr_tls_sansio_core__ready_slot_cipher(acr_tls_sansio_core__sansiocorectx_suite_id(ctx), plen)
        hl = tc.tls_cipher_hash_len(cipher)
        halg = acr_tls_sansio_core__cipher_to_halg(cipher)
        kl = (16 if al_num_eq(cipher, acr_tls_sansio_core__sansio_cs_aes128_gcm()) else 32)
        tx_sec = secret_slot_slice(pair_sl, 0, hl)
        tx_key = (
            secret_slot_hkdf_expand(halg, tx_sec, acr_tls_sansio_core__sansio_hkdf_label(kl, "key", ""), kl)
            if (tx_sec > 0)
            else 0
        )
        iv = (
            secret_slot_hkdf_iv12(halg, tx_sec, acr_tls_sansio_core__sansio_hkdf_label(12, "iv", ""))
            if (tx_sec > 0)
            else ""
        )
        if ((tx_sec <= 0) or (tx_key <= 0) or (not al_num_eq(al_len(iv), 12))):
            pqc.tls_slot_wipe_all_bang(tx_sec, tx_key, 0, 0)
            acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
            return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
        else:
            inner = (body + bytes_byte(ict))
            aad = (bytes_byte(23) + (bytes_byte(3) + (bytes_byte(3) + tc.bytes_u16_be(al_wrap((al_len(inner) + 16))))))
            ct = pqc.tls_slot_seal(
                cipher,
                tx_key,
                acr_tls_sansio_core__sansio_tls_nonce(iv, acr_tls_sansio_core__sansiocorectx_tx_seq(ctx)),
                aad,
                inner
            )
            _w = pqc.tls_slot_wipe_all_bang(tx_sec, tx_key, 0, 0)
            if (not al_num_eq(al_len(ct), al_wrap((al_len(inner) + 16)))):
                acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
                return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
            else:
                wire = (aad + ct)
                ctx1 = acr_tls_sansio_core__make_sansiocorectx(
                    cid,
                    acr_tls_sansio_core__sansiocorectx_epoch(ctx),
                    al_wrap((acr_tls_sansio_core__sansiocorectx_tx_seq(ctx) + 1)),
                    acr_tls_sansio_core__sansiocorectx_rx_seq(ctx),
                    acr_tls_sansio_core__sansiocorectx_aead_limit(ctx),
                    acr_tls_sansio_core__sansiocorectx_suite_id(ctx),
                    None,
                    pair_sl,
                    ""
                )
                return AcrTlsSansioCore__SansStepOk(ctx1, wire, AcrTlsSansioCore__SansEvNone())

# Seal one application plaintext record (type 23) enforcing pre-Ready refusal, AEAD limits, and out-cap.
def acr_tls_sansio_core__sansio_seal_app(ctx: AcrTlsSansioCore__SansIoCoreCtx, pt: str, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    return acr_tls_sansio_core__seal_inner_record(ctx, 23, pt, out_cap)

# Seal a TLS 1.3 KeyUpdate record under the current TX key, then advance TX half of pair-slot strictly after sealing.
def acr_tls_sansio_core__sansio_seal_key_update(ctx: AcrTlsSansioCore__SansIoCoreCtx, update_req: bool, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    cid = acr_tls_sansio_core__sansiocorectx_ctx_id(ctx)
    pair_sl = acr_tls_sansio_core__sansiocorectx_slot_handle(ctx)
    ku_body = acr_tls_sansio_core__hs_msg(24, bytes_byte((1 if al_truthy(update_req) else 0)))
    if (not al_truthy(acr_tls_sansio_core__sansio_ctx_slots_live_p(ctx))):
        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
        return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
    elif (out_cap < 27):
        return AcrTlsSansioCore__SansStepRetry(ctx, "ERR_SIZE")
    else:
        match acr_tls_sansio_core__seal_inner_record(ctx, 22, ku_body, out_cap):
            case AcrTlsSansioCore__SansStepOk(_, wire, _):
                plen = secret_slot_len(pair_sl)
                cipher = acr_tls_sansio_core__ready_slot_cipher(acr_tls_sansio_core__sansiocorectx_suite_id(ctx), plen)
                hl = tc.tls_cipher_hash_len(cipher)
                halg = acr_tls_sansio_core__cipher_to_halg(cipher)
                tx_sec = secret_slot_slice(pair_sl, 0, hl)
                rx_sec = secret_slot_slice(pair_sl, hl, hl)
                ntx_sec = (
                    secret_slot_hkdf_expand(
                        halg,
                        tx_sec,
                        acr_tls_sansio_core__sansio_hkdf_label(hl, "traffic upd", ""),
                        hl
                    )
                    if (tx_sec > 0)
                    else 0
                )
                new_pair = (secret_slot_concat(ntx_sec, rx_sec) if ((ntx_sec > 0) and (rx_sec > 0)) else 0)
                _w = pqc.tls_slot_wipe_all_bang(tx_sec, rx_sec, ntx_sec, 0)
                if (new_pair <= 0):
                    acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
                    return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")
                else:
                    secret_slot_wipe_bang(pair_sl)
                    ctx1 = acr_tls_sansio_core__make_sansiocorectx(
                        cid,
                        al_wrap((acr_tls_sansio_core__sansiocorectx_epoch(ctx) + 1)),
                        0,
                        acr_tls_sansio_core__sansiocorectx_rx_seq(ctx),
                        acr_tls_sansio_core__sansiocorectx_aead_limit(ctx),
                        acr_tls_sansio_core__sansiocorectx_suite_id(ctx),
                        None,
                        new_pair,
                        ""
                    )
                    return AcrTlsSansioCore__SansStepOk(ctx1, wire, AcrTlsSansioCore__SansEvNone())
            case AcrTlsSansioCore__SansStepRetry(ctx_r, code):
                return AcrTlsSansioCore__SansStepRetry(ctx_r, code)
            case AcrTlsSansioCore__SansStepFatal(fid, code):
                return AcrTlsSansioCore__SansStepFatal(fid, code)
            case AcrTlsSansioCore__SansStepDone(_, _, _):
                acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
                return AcrTlsSansioCore__SansStepFatal(cid, "ERR_STATE")

# Seal a TLS 1.3 authenticated close_notify alert (level=1 warning, desc=0) under the current TX key.
def acr_tls_sansio_core__sansio_seal_close_notify(ctx: AcrTlsSansioCore__SansIoCoreCtx, out_cap: int) -> AcrTlsSansioCore__SansIoStep:
    if (not al_truthy(acr_tls_sansio_core__sansio_ctx_slots_live_p(ctx))):
        acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
        return AcrTlsSansioCore__SansStepFatal(acr_tls_sansio_core__sansiocorectx_ctx_id(ctx), "ERR_STATE")
    else:
        return acr_tls_sansio_core__seal_inner_record(ctx, 21, (bytes_byte(1) + bytes_byte(0)), out_cap)

# Unconditionally wipe every SecretSlot referenced by ctx and return an idempotently scrubbed ctx.
def acr_tls_sansio_core__sansio_scrub_ctx_bang(ctx: AcrTlsSansioCore__SansIoCoreCtx) -> AcrTlsSansioCore__SansIoCoreCtx:
    _w = acr_tls_sansio_core__sansio_wipe_ctx_slots_bang(ctx)
    return acr_tls_sansio_core__make_sansiocorectx(
        acr_tls_sansio_core__sansiocorectx_ctx_id(ctx),
        acr_tls_sansio_core__sansiocorectx_epoch(ctx),
        acr_tls_sansio_core__sansiocorectx_tx_seq(ctx),
        acr_tls_sansio_core__sansiocorectx_rx_seq(ctx),
        acr_tls_sansio_core__sansiocorectx_aead_limit(ctx),
        acr_tls_sansio_core__sansiocorectx_suite_id(ctx),
        True,
        0,
        ""
    )

# Build an RFC 8446 ServerHello handshake message for (sh-rand, cipher, group, server-share).
# local
def acr_tls_sansio_core__build_server_hello_msg(sh_rand: str, cipher: int, grp: int, share: str) -> str:
    sv_ext = acr_tls_sansio_core__tls_ext(43, (bytes_byte(3) + bytes_byte(4)))
    ks_ext = acr_tls_sansio_core__tls_ext(51, acr_tls_sansio_core__encode_key_share_entry(grp, share))
    exts = (sv_ext + ks_ext)
    sb: Strbuf = strbuf_new(al_wrap((48 + al_len(exts))))  # !unique
    sb_2: Strbuf = strbuf_push_byte_bang(sb, 3)  # !unique
    sb_3: Strbuf = strbuf_push_byte_bang(sb_2, 3)  # !unique
    sb_4: Strbuf = strbuf_push_str_bang(sb_3, sh_rand)  # !unique
    sb_5: Strbuf = strbuf_push_byte_bang(sb_4, 0)  # !unique
    sb_6: Strbuf = acr_tls_sansio_core__push_u16_be(sb_5, cipher)  # !unique
    sb_7: Strbuf = strbuf_push_byte_bang(sb_6, 0)  # !unique
    sb_8: Strbuf = acr_tls_sansio_core__push_u16_be(sb_7, al_len(exts))  # !unique
    sb_9: Strbuf = strbuf_push_str_bang(sb_8, exts)  # !unique
    return acr_tls_sansio_core__hs_msg(2, strbuf_to_str(sb_9))

# Build an RFC 8446 Certificate handshake message from DER cert list.
# local
# !unique: sb: !strbuf
def acr_tls_sansio_core__build_cert_entries_loop(ders: list[str], sb: Strbuf) -> str:
    if (ders is None):
        return strbuf_to_str(sb)
    else:
        d = head(ders)
        s1: Strbuf = acr_tls_sansio_core__push_u24_be(sb, al_len(d))  # !unique
        s2: Strbuf = strbuf_push_str_bang(s1, d)  # !unique
        s3: Strbuf = acr_tls_sansio_core__push_u16_be(s2, 0)  # !unique
        return acr_tls_sansio_core__build_cert_entries_loop(tail(ders), s3)

# Encode an RFC 8446 Certificate handshake message with empty context.
# local
def acr_tls_sansio_core__build_cert_msg(ders: list[str]) -> str:
    entries = acr_tls_sansio_core__build_cert_entries_loop(ders, strbuf_new(256))
    sb: Strbuf = strbuf_new(al_wrap((4 + al_len(entries))))  # !unique
    sb_2: Strbuf = strbuf_push_byte_bang(sb, 0)  # !unique
    sb_3: Strbuf = acr_tls_sansio_core__push_u24_be(sb_2, al_len(entries))  # !unique
    sb_4: Strbuf = strbuf_push_str_bang(sb_3, entries)  # !unique
    return acr_tls_sansio_core__hs_msg(11, strbuf_to_str(sb_4))

# Parse ClientHello record header & first key_share entry with full bounds checks.
# local
def acr_tls_sansio_core__extract_ch_first_kex(ch_rec: str) -> r.Result[tuple[str, int, str], str]:
    if ((al_len(ch_rec) < 50) or
        (not al_num_eq(al_at(ch_rec, 0), 22)) or
        (not al_num_eq(al_wrap((5 + tc.u16_be_at(ch_rec, 3))), al_len(ch_rec)))):
        return r.err("ERR_NET_PROTO")
    else:
        ch_msg = al_sub(ch_rec, 5, al_len(ch_rec))
        clen = al_len(ch_msg)
        if ((clen < 42) or
            (not al_num_eq(al_at(ch_msg, 0), 1)) or
            (not al_num_eq(al_wrap((4 + tc.u24_be_at(ch_msg, 1))), clen))):
            return r.err("ERR_NET_PROTO")
        else:
            sid_len = al_at(ch_msg, 38)
            cs_off = al_wrap((39 + sid_len))
            if (al_wrap((cs_off + 2)) > clen):
                return r.err("ERR_NET_PROTO")
            else:
                cs_len = tc.u16_be_at(ch_msg, cs_off)
                comp_off = al_wrap((al_wrap((cs_off + 2)) + cs_len))
                if (al_wrap((comp_off + 1)) > clen):
                    return r.err("ERR_NET_PROTO")
                else:
                    comp_len = al_at(ch_msg, comp_off)
                    ext_off = al_wrap((al_wrap((comp_off + 1)) + comp_len))
                    if (ext_off > clen):
                        return r.err("ERR_NET_PROTO")
                    else:
                        exts = acr_tls_sansio_core__parse_exts_exact(ch_msg, ext_off)
                        if ((exts is None) or (not (51 in exts))):
                            return r.err("ERR_NET_PROTO")
                        else:
                            ks = exts.get(51)
                            if (al_len(ks) < 6):
                                return r.err("ERR_NET_PROTO")
                            else:
                                grp = tc.u16_be_at(ks, 2)
                                klen = tc.u16_be_at(ks, 4)
                                if ((klen <= 0) or (al_wrap((6 + klen)) > al_len(ks))):
                                    return r.err("ERR_NET_PROTO")
                                else:
                                    return r.ok([ch_msg, grp, al_sub(ks, 6, al_wrap((6 + klen)))])

# Build a complete RFC 8446 + X25519MLKEM768 server flight (ServerHello rec || Encrypted EE+Cert+CV+Fin rec)
# answering a ClientHello record, returning (flight-wire . (s-ap-sec . c-ap-sec)) for self-tests and peer tests.
def acr_tls_sansio_core__sansio_build_server_flight(ch_rec: str, cipher: int, alpn: str, cert_ders: list[str], ed25519_seed32: str, srv_seed32: str) -> r.Result[tuple[str, tuple[str, str]], str]:
    if ((not al_num_eq(al_len(ed25519_seed32), 32)) or
        (not al_num_eq(al_len(srv_seed32), 32)) or
        (cert_ders is None)):
        return r.err("ERR_ARG")
    else:
        __xar_m = acr_tls_sansio_core__extract_ch_first_kex(ch_rec)
        if False:
            return r.err(e)
        elif False:
            ch_msg = al_at(parsed, 0)
            grp = al_at(parsed, 1)
            c_share = al_at(parsed, 2)
            sh_rand = tc.hkdf_expand_label_h(32, srv_seed32, "srv sh rand", "", 32)
            sx_sk = tc.hkdf_expand_label_h(32, srv_seed32, "srv x25519 sk", "", 32)
            ml_m = tc.hkdf_expand_label_h(32, srv_seed32, "srv mlkem m", "", 32)
            kex_r = (
                (lambda __xar_m_2: (r.err(e) if False else (r.ok(cons(kem.kemenc_ct(enc), kem.kemenc_ss(enc))) if False else None)))(kem.x25519_mlkem768_server_encaps(c_share, ml_m, sx_sk))
                if al_num_eq(grp, acr_tls_sansio_core__grp_x25519_mlkem768())
                else (lambda __xar_m_2: (
                    r.err(e)
                    if False
                    else (
                        (lambda __xar_m_3: (r.err(e) if False else (r.ok(cons(spub, sh)) if False else None)))(c.x25519(sx_sk, c_share))
                        if False
                        else None
                    )
                ))(c.x25519_base(sx_sk))
            )
            __xar_m_2 = kex_r
            if False:
                return r.err("ERR_STATE")
            elif False:
                s_share = head(kpr)
                shared = tail(kpr)
                sh_msg = acr_tls_sansio_core__build_server_hello_msg(sh_rand, cipher, grp, s_share)
                hl = tc.tls_cipher_hash_len(cipher)
                z = tc.zero_bytes(hl)
                empty_h = tc.tls_hash(hl, "")
                early = tc.hkdf_extract_h(hl, z, z)
                d_early = tc.hkdf_expand_label_h(hl, early, "derived", empty_h, hl)
                hs_sec = tc.hkdf_extract_h(hl, d_early, shared)
                tr_sh = (ch_msg + sh_msg)
                th_sh = tc.tls_hash(hl, tr_sh)
                s_hs = tc.hkdf_expand_label_h(hl, hs_sec, "s hs traffic", th_sh, hl)
                d_hs = tc.hkdf_expand_label_h(hl, hs_sec, "derived", empty_h, hl)
                master = tc.hkdf_extract_h(hl, d_hs, z)
                ee_exts = acr_tls_sansio_core__build_alpn_ext(alpn)
                ee_msg = acr_tls_sansio_core__hs_msg(8, (tc.bytes_u16_be(al_len(ee_exts)) + ee_exts))
                cert_msg = acr_tls_sansio_core__build_cert_msg(cert_ders)
                tr_cert = (tr_sh + (ee_msg + cert_msg))
                th_cert = tc.tls_hash(hl, tr_cert)
                cv_input = ("                                                                " + ("TLS 1.3, server CertificateVerify" + (bytes_byte(0) + th_cert)))
                __xar_m_3 = c.ed25519_sign(ed25519_seed32, cv_input)
                if False:
                    return r.err("ERR_STATE")
                elif False:
                    cv_msg = acr_tls_sansio_core__hs_msg(15, (tc.bytes_u16_be(2055) + (tc.bytes_u16_be(al_len(cv_sig)) + cv_sig)))
                    tr_cv = (tr_cert + cv_msg)
                    th_cv = tc.tls_hash(hl, tr_cv)
                    sfk = tc.hkdf_expand_label_h(hl, s_hs, "finished", "", hl)
                    sfin_msg = acr_tls_sansio_core__hs_msg(20, tc.tls_hmac(hl, sfk, th_cv))
                    tr_sf = (tr_cv + sfin_msg)
                    th_sf = tc.tls_hash(hl, tr_sf)
                    s_ap = tc.hkdf_expand_label_h(hl, master, "s ap traffic", th_sf, hl)
                    c_ap = tc.hkdf_expand_label_h(hl, master, "c ap traffic", th_sf, hl)
                    inner = (ee_msg + (cert_msg + (cv_msg + (sfin_msg + bytes_byte(22)))))
                    skey_sl = pqc.tls_slot_from_key(tc.tls_traffic_key(cipher, s_hs))
                    siv = tc.tls_traffic_iv(cipher, s_hs)
                    aad = (bytes_byte(23) + (bytes_byte(3) + (bytes_byte(3) + tc.bytes_u16_be(al_wrap((al_len(inner) + 16))))))
                    if ((skey_sl <= 0) or (not al_num_eq(al_len(siv), 12))):
                        if (skey_sl > 0):
                            secret_slot_wipe_bang(skey_sl)
                        return r.err("ERR_STATE")
                    else:
                        ct = pqc.tls_slot_seal(cipher, skey_sl, acr_tls_sansio_core__sansio_tls_nonce(siv, 0), aad, inner)
                        _w = secret_slot_wipe_bang(skey_sl)
                        if (not al_num_eq(al_len(ct), al_wrap((al_len(inner) + 16)))):
                            return r.err("ERR_STATE")
                        else:
                            sh_rec = acr_tls_sansio_core__sansio_build_record(22, 3, sh_msg)
                            flight = (sh_rec + (aad + ct))
                            return r.ok(cons(flight, cons(s_ap, c_ap)))
                else:
                    return None
            else:
                return None
        else:
            return None

# Build the deterministic RFC 8446 + X25519MLKEM768 boot self-test fixture matching
# os_net_tls_native/tls-sans-io-port-self-test-p (sni="selftest.lan", alpn="http/1.1", seed32).
# Returns (self-test-pin32 . self-test-flight-wire).
def acr_tls_sansio_core__sansio_self_test_fixture() -> tuple[str, str]:
    srv_ed_seed = ("SelftestEd25519K" + "eySeed0123456789")
    srv_kex_seed = ("SelftestKexSeed!" + "9876543210fedcba")
    cli_seed32 = ("0123456789abcdef" + "fedcba9876543210")
    ed_pub = (lambda __xar_m: (p if False else ("" if False else None)))(c.ed25519_public_key(srv_ed_seed))
    spec = x509.make_certbuildspec(
        1,
        [cons("CN", "selftest.lan")],
        [cons("CN", "selftest.lan")],
        1700000000,
        1700000500,
        None,
        None,
        0,
        xext.ku_digital_signature(),
        [xext.oid_eku_server_auth()],
        ["selftest.lan"],
        None,
        None,
        None,
        None,
        None,
        None,
        None
    )
    cert_der = (lambda __xar_m: (d if False else ("" if False else None)))(x509.x509_build_self_signed(spec, x509.prived25519(srv_ed_seed, ed_pub)))
    pin32 = (lambda __xar_m: (p if False else ("" if False else None)))(acr_tls_sansio_core__sansio_x509_pubkey_pin(xext.pked25519(ed_pub)))
    cfg = acr_tls_sansio_core__make_sansiocfg(3, 1, "selftest.lan", "http/1.1", None, [pin32], 100)
    __xar_m = acr_tls_sansio_core__sansio_init_ch(cfg, cli_seed32, 4096)
    if False:
        return cons("", "")
    elif False:
        ctx0 = head(init_pr)
        ch_rec = tail(init_pr)
        _w = acr_tls_sansio_core__sansio_scrub_ctx_bang(ctx0)
        __xar_m_2 = acr_tls_sansio_core__sansio_build_server_flight(ch_rec, acr_tls_sansio_core__sansio_cs_aes128_gcm(), "http/1.1", [cert_der], srv_ed_seed, srv_kex_seed)
        if False:
            return cons("", "")
        elif False:
            return cons(pin32, head(tup))
        else:
            return None
    else:
        return None

