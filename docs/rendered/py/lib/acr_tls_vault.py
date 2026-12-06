# [Alien pure view (python) | 6 fns, 0 structs | 6 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)

# module acr_tls_vault

import acr_tls

import exp.crypto_secret as cs

# export: acr-tls-ticket-vault-new, acr-tls-ticket-vault-from, acr-tls-server-cfg-vault, acr-tls-ticket-vault-take, acr-tls-ticket-vault-opts, acr-tls-scrub-ticket!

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

