// [Alien pure view (rust) | 6 fns, 0 structs | 5 effectful]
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

pub mod acr_quic_pqc {
    use acr_quic as q;

    use acr_quic_crypto as qc;

    use exp::crypto_secret as cs;

    // export: quic-mldsa-server-config, quic-new-mldsa-server-config, quic-secret-vault, quic-ku-vault-next!, quic-vault-packet-keys, quic-vault-scrub-all!

    /// Server QuicConfig for a FIPS 204 ML-DSA-level (44, 65, 87) identity from the 32-byte seed xi, with the
    /// quic-server-config defaults (30 s idle, 1 MiB / 256 KiB windows, 100 streams); nil for a bad level or seed.
    /// Its quicconfig-pub is the ML-DSA public key clients pin.
    pub fn quic_mldsa_server_config(level: i64, xi: String, alpn: String) -> Option<q::Quicconfig> {
        let c = (if (xi.len() == 32) { qc::quic_mldsa_cert(level, xi) } else { None });
        if c.is_none() {
            None
        } else {
            q::make_quicconfig(
                qc::quic_mldsa_id_blob(level, xi, head(c)),
                tail(c),
                alpn,
                0,
                30000,
                1048576,
                262144,
                100
            )
        }
    }

    /// quic-mldsa-server-config with a fresh seed from the OS CSPRNG.
    // !caps: !fs-ro
    pub fn quic_new_mldsa_server_config(level: i64, alpn: String) -> Option<q::Quicconfig> {
        quic_mldsa_server_config(level, cs::csprng_bytes(32), alpn)
    }

    /// Best-effort mlock'ed SecretBuf holding a copy of a 32-byte (SHA-256) or 48-byte (SHA-384) 1-RTT traffic secret;
    /// the caller's str is not wiped.
    // !caps: (!ffi !fs-ro)
    pub fn quic_secret_vault(secret: String) -> cs::Secretbuf {
        if al_truthy(&(qc::quic_secret_len_ok(secret))) {
            cs::secret_lock_bang(cs::secret_from_bytes(secret))
        } else {
            panic!("{}", "acr_quic_pqc: 1-RTT traffic secret must be 32 or 48 bytes");
        }
    }

    /// RFC 9001 Section 6.1 key update of a vaulted secret: the next-phase secret (same length and hash) in a new
    /// vault, after the previous phase is wiped, audited and unmapped; only the returned handle stays valid.
    // !caps: (!ffi !fs-ro)
    pub fn quic_ku_vault_next_bang(v: cs::Secretbuf) -> cs::Secretbuf {
        let nx = quic_secret_vault(cs::secret_with_bytes(
            v,
            (|b: String| {
                qc::quic_ku_secret(b)
            })
        ));
        let _f = cs::secret_free_bang(v);
        nx
    }

    /// RFC 9001 Section 5.1 packet protection material (key iv hp) of a vaulted secret for cipher.
    // !caps: !ffi
    pub fn quic_vault_packet_keys(cipher: i64, v: cs::Secretbuf) -> Vec<String> {
        cs::secret_with_bytes(
            v,
            (|b: String| {
                qc::quic_packet_keys(cipher, b)
            })
        )
    }

    /// Connection teardown: wipe, audit and unmap every vaulted secret; returns t.
    // !caps: !ffi
    pub fn quic_vault_scrub_all_bang(vs: Vec<cs::Secretbuf>) -> bool {
        cs::secret_free_all_bang(vs)
    }

}

