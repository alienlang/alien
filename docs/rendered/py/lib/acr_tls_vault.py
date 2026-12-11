# [Alien pure view (python) | 11 fns, 0 structs | 11 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))

# module acr_tls_vault

import acr_tls

import crypto_secret as cs

# export: acr-tls-ticket-vault-new, acr-tls-ticket-vault-from, acr-tls-server-cfg-vault, acr-tls-ticket-vault-take, acr-tls-ticket-vault-opts, acr-tls-scrub-ticket!, acr-tls-ephemeral-vault-new, acr-tls-connect-vault, acr-tls-secrets-vault, acr-tls-scrub-conn!

# Fresh 32-byte server ticket encryption key drawn from the OS CSPRNG into a SecretBuf.
# !caps: (!ffi !fs-ro)
def acr_tls_vault__acr_tls_ticket_vault_new() -> cs.Secretbuf:
    return cs.secret_random(32)

# SecretBuf holding a copy of a caller-supplied ticket key or passphrase (the caller's str is not wiped).
# !caps: (!ffi !fs-ro)
def acr_tls_vault__acr_tls_ticket_vault_from(raw: str) -> cs.Secretbuf:
    if al_num_eq(al_len(raw), 0):
        raise RuntimeError("acr_tls_vault: ticket key must be nonempty")
    else:
        return cs.secret_from_bytes(raw)

# acr-tls-server-cfg-opts with 'ticket-key taken from the vault (session tickets enabled under that key).
# !caps: (!io !fs-ro !ffi)
def acr_tls_vault__acr_tls_server_cfg_vault(cert_der: str, key: str, opts: dict[str, str], vault: cs.Secretbuf) -> Tlsservercfg | None:
    return acr_tls_server_cfg_opts(cert_der, key, map_put(opts, sym("ticket-key"), cs.secret_to_bytes(vault)))

# Move the connection's latest serialized resumption ticket into a SecretBuf; nil when none was received.
# !caps: (!ffi !fs-ro)
def acr_tls_vault__acr_tls_ticket_vault_take(conn: Tlsconnection) -> cs.Secretbuf | None:
    t0 = acr_tls_take_ticket(conn)
    if al_num_eq(al_len(t0), 0):
        return None
    else:
        return cs.secret_from_bytes(t0)

# Client connect options with 'session-ticket set from a vaulted ticket (for acr-tls-connect-opts).
# !caps: !ffi
def acr_tls_vault__acr_tls_ticket_vault_opts(opts: dict[str, str], vault: cs.Secretbuf) -> dict[str, str]:
    return map_put(opts, sym("session-ticket"), cs.secret_to_bytes(vault))

# Wipe (DSE-immune ffi-zeroize!), audit and unmap a vaulted ticket key or ticket; returns t.
# !caps: !ffi
def acr_tls_vault__acr_tls_scrub_ticket_bang(vault: cs.Secretbuf) -> bool:
    return cs.secret_free_bang(vault)

# Fresh single-use 32-byte ephemeral handshake seed from the OS CSPRNG in a best-effort mlock'ed SecretBuf.
# !caps: (!ffi !fs-ro)
def acr_tls_vault__acr_tls_ephemeral_vault_new() -> cs.Secretbuf:
    return cs.secret_lock_bang(cs.secret_random(32))

# acr-tls-connect-opts with the ephemeral X25519 / ML-KEM-768 shares and hello random derived from the vaulted
# 32-byte seed; the vault is retired (wiped, still mapped, rejected by live accessors) before the connect.
# !caps: (!io !fs-ro !ffi)
def acr_tls_vault__acr_tls_connect_vault(host: str, port: int, sni: str, opts: dict[str, str], vault: cs.Secretbuf) -> Tlsconnection | None:
    seed = cs.secret_to_bytes(vault)
    if (not al_num_eq(al_len(seed), 32)):
        raise RuntimeError("acr_tls_vault: ephemeral seed vault must hold 32 bytes")
    else:
        _r = cs.secret_retire_bang(vault)
        return acr_tls_connect_opts(host, port, sni, map_put(opts, sym("ephemeral-seed"), seed))

# SecretBuf with the connection's client and server application traffic secrets and resumption secret
# (c-secret || s-secret || res-secret, each Hash.length bytes) for key exporters; the handle is unchanged.
# !caps: (!ffi !fs-ro)
def acr_tls_vault__acr_tls_secrets_vault(conn: Tlsconnection) -> cs.Secretbuf:
    return cs.secret_lock_bang(cs.secret_from_bytes(acr_tls_session_secrets(conn)))

# Wipe, audit and unmap every vault in vs (live or retired), each exactly once.
# local
# !caps: !ffi
def acr_tls_vault__scrub_vaults(vs: list[cs.Secretbuf]) -> bool:
    if (vs is None):
        return True
    elif al_truthy(cs.secret_retired_p(head(vs))):
        _u = cs.secret_unmap_bang(head(vs))
        return acr_tls_vault__scrub_vaults(tail(vs))
    else:
        _f = cs.secret_free_bang(head(vs))
        return acr_tls_vault__scrub_vaults(tail(vs))

# Handshake completion or close: scrub every vault in vs (ephemeral seeds, exported secrets, tickets), then
# return the acr-tls-scrub copy of conn for the caller to rebind.
# !caps: !ffi
def acr_tls_vault__acr_tls_scrub_conn_bang(conn: Tlsconnection, vs: list[cs.Secretbuf]) -> Tlsconnection:
    _v = acr_tls_vault__scrub_vaults(vs)
    return acr_tls_scrub(conn)

