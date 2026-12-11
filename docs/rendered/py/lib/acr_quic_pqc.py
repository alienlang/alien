# [Alien pure view (python) | 6 fns, 0 structs | 5 effectful]
from __future__ import annotations
# Alien semantics helpers used below
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))

# module acr_quic_pqc

import acr_quic as q

import acr_quic_crypto as qc

import crypto_secret as cs

# export: quic-mldsa-server-config, quic-new-mldsa-server-config, quic-secret-vault, quic-ku-vault-next!, quic-vault-packet-keys, quic-vault-scrub-all!

# Server QuicConfig for a FIPS 204 ML-DSA-level (44, 65, 87) identity from the 32-byte seed xi, with the
# quic-server-config defaults (30 s idle, 1 MiB / 256 KiB windows, 100 streams); nil for a bad level or seed.
# Its quicconfig-pub is the ML-DSA public key clients pin.
def acr_quic_pqc__quic_mldsa_server_config(level: int, xi: str, alpn: str) -> q.Quicconfig | None:
    c = (qc.quic_mldsa_cert(level, xi) if al_num_eq(al_len(xi), 32) else None)
    if (c is None):
        return None
    else:
        return q.make_quicconfig(
            qc.quic_mldsa_id_blob(level, xi, head(c)),
            tail(c),
            alpn,
            0,
            30000,
            1048576,
            262144,
            100
        )

# quic-mldsa-server-config with a fresh seed from the OS CSPRNG.
# !caps: !fs-ro
def acr_quic_pqc__quic_new_mldsa_server_config(level: int, alpn: str) -> q.Quicconfig | None:
    return acr_quic_pqc__quic_mldsa_server_config(level, cs.csprng_bytes(32), alpn)

# Best-effort mlock'ed SecretBuf holding a copy of a 32-byte (SHA-256) or 48-byte (SHA-384) 1-RTT traffic secret;
# the caller's str is not wiped.
# !caps: (!ffi !fs-ro)
def acr_quic_pqc__quic_secret_vault(secret: str) -> cs.Secretbuf:
    if al_truthy(qc.quic_secret_len_ok(secret)):
        return cs.secret_lock_bang(cs.secret_from_bytes(secret))
    else:
        raise RuntimeError("acr_quic_pqc: 1-RTT traffic secret must be 32 or 48 bytes")

# RFC 9001 Section 6.1 key update of a vaulted secret: the next-phase secret (same length and hash) in a new
# vault, after the previous phase is wiped, audited and unmapped; only the returned handle stays valid.
# !caps: (!ffi !fs-ro)
def acr_quic_pqc__quic_ku_vault_next_bang(v: cs.Secretbuf) -> cs.Secretbuf:
    nx = acr_quic_pqc__quic_secret_vault(cs.secret_with_bytes(v, (lambda b: qc.quic_ku_secret(b))))
    _f = cs.secret_free_bang(v)
    return nx

# RFC 9001 Section 5.1 packet protection material (key iv hp) of a vaulted secret for cipher.
# !caps: !ffi
def acr_quic_pqc__quic_vault_packet_keys(cipher: int, v: cs.Secretbuf) -> list[str]:
    return cs.secret_with_bytes(v, (lambda b: qc.quic_packet_keys(cipher, b)))

# Connection teardown: wipe, audit and unmap every vaulted secret; returns t.
# !caps: !ffi
def acr_quic_pqc__quic_vault_scrub_all_bang(vs: list[cs.Secretbuf]) -> bool:
    return cs.secret_free_all_bang(vs)

