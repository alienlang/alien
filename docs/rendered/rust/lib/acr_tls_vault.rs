// [Alien pure view (rust) | 6 fns, 0 structs | 6 effectful]

pub mod acr_tls_vault {
    use acr_tls::*;

    use exp::crypto_secret as cs;

    // export: acr-tls-ticket-vault-new, acr-tls-ticket-vault-from, acr-tls-server-cfg-vault, acr-tls-ticket-vault-take, acr-tls-ticket-vault-opts, acr-tls-scrub-ticket!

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

}

