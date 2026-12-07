// [Alien pure view (rust) | 11 fns, 0 structs | 11 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }

pub mod acr_tls_vault {
    use acr_tls::*;

    use exp::crypto_secret as cs;

    // export: acr-tls-ticket-vault-new, acr-tls-ticket-vault-from, acr-tls-server-cfg-vault, acr-tls-ticket-vault-take, acr-tls-ticket-vault-opts, acr-tls-scrub-ticket!, acr-tls-ephemeral-vault-new, acr-tls-connect-vault, acr-tls-secrets-vault, acr-tls-scrub-conn!

    /// Fresh 32-byte server ticket encryption key drawn from the OS CSPRNG into a SecretBuf.
    // !caps: (!ffi !fs-ro)
    pub fn acr_tls_ticket_vault_new() -> cs::Secretbuf {
        cs::secret_random(32)
    }

    /// SecretBuf holding a copy of a caller-supplied ticket key or passphrase (the caller's str is not wiped).
    // !caps: (!ffi !fs-ro)
    pub fn acr_tls_ticket_vault_from(raw: String) -> cs::Secretbuf {
        if (raw.len() == 0) {
            panic!("{}", "acr_tls_vault: ticket key must be nonempty");
        } else {
            cs::secret_from_bytes(raw)
        }
    }

    /// acr-tls-server-cfg-opts with 'ticket-key taken from the vault (session tickets enabled under that key).
    // !caps: (!io !fs-ro !ffi)
    pub fn acr_tls_server_cfg_vault(cert_der: String, key: String, opts: HashMap<Symbol, String>, vault: cs::Secretbuf) -> Option<Tlsservercfg> {
        acr_tls_server_cfg_opts(cert_der, key, map_put(opts, sym("ticket-key"), cs::secret_to_bytes(vault)))
    }

    /// Move the connection's latest serialized resumption ticket into a SecretBuf; nil when none was received.
    // !caps: (!ffi !fs-ro)
    pub fn acr_tls_ticket_vault_take(conn: Tlsconnection) -> Option<cs::Secretbuf> {
        let t0 = acr_tls_take_ticket(conn);
        if (t0.len() == 0) {
            None
        } else {
            cs::secret_from_bytes(t0)
        }
    }

    /// Client connect options with 'session-ticket set from a vaulted ticket (for acr-tls-connect-opts).
    // !caps: !ffi
    pub fn acr_tls_ticket_vault_opts(opts: HashMap<Symbol, String>, vault: cs::Secretbuf) -> HashMap<Symbol, String> {
        map_put(opts, sym("session-ticket"), cs::secret_to_bytes(vault))
    }

    /// Wipe (DSE-immune ffi-zeroize!), audit and unmap a vaulted ticket key or ticket; returns t.
    // !caps: !ffi
    pub fn acr_tls_scrub_ticket_bang(vault: cs::Secretbuf) -> bool {
        cs::secret_free_bang(vault)
    }

    /// Fresh single-use 32-byte ephemeral handshake seed from the OS CSPRNG in a best-effort mlock'ed SecretBuf.
    // !caps: (!ffi !fs-ro)
    pub fn acr_tls_ephemeral_vault_new() -> cs::Secretbuf {
        cs::secret_lock_bang(cs::secret_random(32))
    }

    /// acr-tls-connect-opts with the ephemeral X25519 / ML-KEM-768 shares and hello random derived from the vaulted
    /// 32-byte seed; the vault is retired (wiped, still mapped, rejected by live accessors) before the connect.
    // !caps: (!io !fs-ro !ffi)
    pub fn acr_tls_connect_vault(host: String, port: i64, sni: String, opts: HashMap<Symbol, String>, vault: cs::Secretbuf) -> Option<Tlsconnection> {
        let seed = cs::secret_to_bytes(vault);
        if (!(seed.len() == 32)) {
            panic!("{}", "acr_tls_vault: ephemeral seed vault must hold 32 bytes");
        } else {
            let _r = cs::secret_retire_bang(vault);
            acr_tls_connect_opts(host, port, sni, map_put(opts, sym("ephemeral-seed"), seed))
        }
    }

    /// SecretBuf with the connection's client and server application traffic secrets and resumption secret
    /// (c-secret || s-secret || res-secret, each Hash.length bytes) for key exporters; the handle is unchanged.
    // !caps: (!ffi !fs-ro)
    pub fn acr_tls_secrets_vault(conn: Tlsconnection) -> cs::Secretbuf {
        cs::secret_lock_bang(cs::secret_from_bytes(acr_tls_session_secrets(conn)))
    }

    /// Wipe, audit and unmap every vault in vs (live or retired), each exactly once.
    // local
    // !caps: !ffi
    fn scrub_vaults(vs: Vec<cs::Secretbuf>) -> bool {
        if vs.is_none() {
            true
        } else if al_truthy(&(cs::secret_retired_p(head(vs)))) {
            let _u = cs::secret_unmap_bang(head(vs));
            scrub_vaults(tail(vs))
        } else {
            let _f = cs::secret_free_bang(head(vs));
            scrub_vaults(tail(vs))
        }
    }

    /// Handshake completion or close: scrub every vault in vs (ephemeral seeds, exported secrets, tickets), then
    /// return the acr-tls-scrub copy of conn for the caller to rebind.
    // !caps: !ffi
    pub fn acr_tls_scrub_conn_bang(conn: Tlsconnection, vs: Vec<cs::Secretbuf>) -> Tlsconnection {
        let _v = scrub_vaults(vs);
        acr_tls_scrub(conn)
    }

}

