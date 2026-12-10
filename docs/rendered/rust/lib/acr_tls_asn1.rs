// [Alien pure view (rust) | 42 fns, 4 structs | 3 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;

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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls_asn1 {
    // export: hostname-ip-literal, x509-endpoint-match, x509-hostname-match, pem-parse-certs, pem-load-system-ca, pem-parse-ec-key, x509-self-check, x509publickey, make-x509publickey, x509publickey-kind, x509publickey-key, x509publickey-exponent, x509certificate, x509certificate-tbs, x509certificate-sig-alg, x509certificate-signature, x509certificate-common-name, x509certificate-san-dns-names, x509certificate-san-ip-names, x509certificate-san-present, x509certificate-public-key, tls-extract-cert-ed25519-pub, x509-cert-pubkey, decimal-at, x509-now-seconds, x509-time-valid, x509pathres, make-x509pathres, x509pathres-ok, x509pathres-budget, x509-max-sig-checks, x509-issuer-eligible, x509-eku-permits, x509-without, x509-leaf-usage-ok, x509-parse-list, x509-parse-roots, x509-load-ca-argument, tls-extract-leaf-cert, tls-extract-cert-chain, x509extensions

    use acr_net::*;

    use acr_tls_crypto::*;

    use result as r;

    use pem as pem;

    use x509 as x509;

    use x509_crypto as xcrypto;

    use x509_ext as xext;

    use x509_pqc as pqc;

    /// Parse an IPv4 or IPv6 literal (allowing RFC 3986 brackets around IPv6) into 4 or 16 raw bytes, or nil.
    // local
    fn parse_ip_literal(s: String) -> Option<String> {
        let n = s.len();
        if ((n >= 2) && (al_at(s, 0) == 91) && (al_at(s, al_wrap((n - 1))) == 93)) {
            let __xar_m = xext::x509_parse_ip_bytes((&s[1..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if false {
                if (raw.len() == 16) {
                    raw
                } else {
                    None
                }
            } else if false {
                None
            } else {
                None
            }
        } else {
            let __xar_m = xext::x509_parse_ip_bytes(s);
            if false {
                raw
            } else if false {
                None
            } else {
                None
            }
        }
    }

    /// Return true when s is an IPv4 or IPv6 literal (including bracketed IPv6).
    pub fn hostname_ip_literal(s: String) -> bool {
        (!parse_ip_literal(s).is_none())
    }

    /// Match one RFC 6125 IP identity by canonical 4- or 16-byte equality.
    // local
    fn hostname_ip_pattern_match(host: String, pattern: String) -> bool {
        let hb = parse_ip_literal(host);
        let pb = parse_ip_literal(pattern);
        ((!hb.is_none()) && ((!pb.is_none()) && (hb == pb)))
    }

    /// Match a DNS host against any presented dNSName SAN identity via x509_ext.
    // local
    fn hostname_dns_any_match(host: String, names: Vec<String>) -> bool {
        if (!names.is_none()) {
            al_or(
                xext::x509_match_hostname(head(names), host),
                || hostname_dns_any_match(host, tail(names))
            )
        } else {
            None
        }
    }

    /// Match an IP literal against any presented iPAddress SAN identity.
    // local
    fn hostname_ip_any_match(host: String, names: Vec<String>) -> bool {
        if (!names.is_none()) {
            al_or(hostname_ip_pattern_match(host, head(names)), || hostname_ip_any_match(host, tail(names)))
        } else {
            None
        }
    }

    /// Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
    pub fn x509_endpoint_match(host: String, san_dns: Vec<String>, san_ips: Vec<String>, common_name: String, san_present: bool) -> bool {
        if al_truthy(&(hostname_ip_literal(host))) {
            hostname_ip_any_match(host, san_ips)
        } else if al_truthy(&(san_present)) {
            hostname_dns_any_match(host, san_dns)
        } else {
            xext::x509_match_hostname(common_name, host)
        }
    }

    /// Match a host against SAN identities, falling back to CN only when SAN is absent.
    pub fn x509_hostname_match(host: String, san_names: Vec<String>, common_name: String, san_present: bool) -> bool {
        if al_truthy(&(hostname_ip_literal(host))) {
            (if al_truthy(&(san_present)) { hostname_ip_any_match(host, san_names) } else { None })
        } else if al_truthy(&(san_present)) {
            hostname_dns_any_match(host, san_names)
        } else {
            xext::x509_match_hostname(common_name, host)
        }
    }

    /// Collect DER bytes of all CERTIFICATE blocks from decoded PEM blocks in order.
    // local
    fn collect_cert_blocks(blks: Vec<pem::Pemblock>, acc: Vec<String>) -> Vec<String> {
        if blks.is_none() {
            reverse(acc)
        } else if (pem::pemblock_label(head(blks)) == "CERTIFICATE") {
            collect_cert_blocks(tail(blks), cons(pem::pemblock_bytes(head(blks)), acc))
        } else {
            collect_cert_blocks(tail(blks), acc)
        }
    }

    /// Extract every CERTIFICATE PEM block into raw DER byte strings (empty list on malformed PEM).
    pub fn pem_parse_certs(pem_text: String) -> Vec<String> {
        let __xar_m = pem::pem_decode_all(pem_text);
        if false {
            collect_cert_blocks(blks, None)
        } else if false {
            None
        } else {
            None
        }
    }

    /// Load the conventional system CA bundle, preferring Debian-style then Red Hat-style paths.
    // !caps: (!fs-ro !try)
    pub fn pem_load_system_ca() -> String {
        let first = xa_try(
            (|| {
                read_file("/etc/ssl/certs/ca-certificates.crt")
            })
        );
        if al_eq(al_at(first, 0), sym("ok")) {
            al_at(first, 1)
        } else {
            let second = xa_try(
                (|| {
                    read_file("/etc/pki/tls/certs/ca-bundle.crt")
                })
            );
            if al_eq(al_at(second, 0), sym("ok")) {
                al_at(second, 1)
            } else {
                ""
            }
        }
    }

    /// Convert a parsed x509/X509PrivateKey into the TLS key pair ('p256/'ed25519/'mldsaNN . raw-secret).
    // local
    fn map_private_key(k: x509::X509privatekey) -> Option<(Symbol, String)> {
        let __xar_m = k;
        if false {
            cons(sym("p256"), d)
        } else if false {
            cons(sym("ed25519"), seed)
        } else if false {
            if (pqc::mldsaprivkey_seed(mk).len() == 32) {
                cons(pqc::mldsa_kind(pqc::mldsaprivkey_level(mk)), pqc::mldsaprivkey_seed(mk))
            } else {
                None
            }
        } else if false {
            None
        } else {
            None
        }
    }

    /// Find the first PEM block matching label (for multi-block bundles containing certs + key).
    // local
    fn find_pem_block(blks: Vec<pem::Pemblock>, label: String) -> Option<pem::Pemblock> {
        if blks.is_none() {
            None
        } else if (pem::pemblock_label(head(blks)) == label) {
            head(blks)
        } else {
            find_pem_block(tail(blks), label)
        }
    }

    /// Parse a single PEM block through x509/pkcs8-parse-pem, rejecting encrypted/legacy headers.
    // local
    fn parse_key_block(blk: Option<pem::Pemblock>) -> Option<(Symbol, String)> {
        if (blk.is_none() || (!pem::pemblock_headers(blk).is_none())) {
            None
        } else {
            let __xar_m = pem::pem_encode(pem::pemblock_label(blk), pem::pemblock_bytes(blk));
            if false {
                None
            } else if false {
                let __xar_m_2 = x509::pkcs8_parse_pem(one_pem);
                if false {
                    map_private_key(k)
                } else if false {
                    None
                } else {
                    None
                }
            } else {
                None
            }
        }
    }

    /// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
    /// (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
    /// (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
    pub fn pem_parse_ec_key(pem_text: String) -> Option<(Symbol, String)> {
        let __xar_m = pem::pem_decode_all(pem_text);
        if false {
            None
        } else if false {
            let ec = find_pem_block(blks, "EC PRIVATE KEY");
            if (!ec.is_none()) {
                parse_key_block(ec)
            } else {
                parse_key_block(find_pem_block(blks, "PRIVATE KEY"))
            }
        } else {
            None
        }
    }

    /// Public-key material decoded from SubjectPublicKeyInfo.
    pub struct X509PublicKey {
        pub kind: Symbol,
        pub key: String,
        pub exponent: i64,
    }

    pub fn make_x509publickey(kind: Symbol, key: String, exponent: i64) -> X509PublicKey {
        X509PublicKey { kind, key, exponent }
    }

    /// Parsed extension summary exposed for TLS self-checks and adapter compatibility.
    pub struct X509Extensions {
        pub san_dns_names: Vec<String>,
        pub san_ip_names: Vec<String>,
        pub san_present: bool,
        pub is_ca: bool,
        pub path_len: i64,
        pub key_usage_present: bool,
        pub key_cert_sign: bool,
        pub digital_signature: bool,
        pub eku_server_auth: bool,
        pub eku_client_auth: bool,
    }

    pub fn make_x509extensions(san_dns_names: Vec<String>, san_ip_names: Vec<String>, san_present: bool, is_ca: bool, path_len: i64, key_usage_present: bool, key_cert_sign: bool, digital_signature: bool, eku_server_auth: bool, eku_client_auth: bool) -> X509Extensions {
        X509Extensions { san_dns_names, san_ip_names, san_present, is_ca, path_len, key_usage_present, key_cert_sign, digital_signature, eku_server_auth, eku_client_auth }
    }

    /// Parsed certificate fields required by TLS path and endpoint validation.
    pub struct X509Certificate {
        pub der: String,
        pub tbs: String,
        pub sig_alg: Symbol,
        pub signature: String,
        pub issuer: String,
        pub subject: String,
        pub not_before: i64,
        pub not_after: i64,
        pub common_name: String,
        pub san_dns_names: Vec<String>,
        pub san_ip_names: Vec<String>,
        pub san_present: bool,
        pub is_ca: bool,
        pub path_len: i64,
        pub key_usage_present: bool,
        pub key_cert_sign: bool,
        pub digital_signature: bool,
        pub eku_server_auth: bool,
        pub public_key: X509PublicKey,
        pub eku_client_auth: bool,
    }

    pub fn make_x509certificate(der: String, tbs: String, sig_alg: Symbol, signature: String, issuer: String, subject: String, not_before: i64, not_after: i64, common_name: String, san_dns_names: Vec<String>, san_ip_names: Vec<String>, san_present: bool, is_ca: bool, path_len: i64, key_usage_present: bool, key_cert_sign: bool, digital_signature: bool, eku_server_auth: bool, public_key: X509PublicKey, eku_client_auth: bool) -> X509Certificate {
        X509Certificate { der, tbs, sig_alg, signature, issuer, subject, not_before, not_after, common_name, san_dns_names, san_ip_names, san_present, is_ca, path_len, key_usage_present, key_cert_sign, digital_signature, eku_server_auth, public_key, eku_client_auth }
    }

    /// Map x509_ext SigAlg into the TLS certificate signature algorithm symbol (requiring SHA-256 PSS params).
    // local
    fn map_sig_alg(sa: xext::Sigalg) -> Option<Symbol> {
        let k = xext::sigalg_kind(sa);
        if (al_eq(k, sym("ed25519")) ||
            al_eq(k, sym("ecdsa-sha256")) ||
            al_eq(k, sym("rsa-sha256")) ||
            al_eq(k, sym("mldsa44")) ||
            al_eq(k, sym("mldsa65")) ||
            al_eq(k, sym("mldsa87"))) {
            k
        } else if al_eq(k, sym("rsa-pss")) {
            let pp = xext::sigalg_pss(sa);
            if ((!pp.is_none()) &&
                al_eq(xext::pssparams_hash_alg(pp), sym("sha256")) &&
                al_eq(xext::pssparams_mgf_hash(pp), sym("sha256")) &&
                (xext::pssparams_salt_len(pp) == 32)) {
                sym("rsa-pss-sha256")
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Convert a positive BigInt modulus into big-endian bytes of exact byte width nlen.
    // local
    fn rsa_mod_bytes(n: AlienInt, bits: i64) -> Option<String> {
        let nb = al_wrap(al_div(al_wrap((bits + 7)), 8));
        if ((nb < 256) || (nb > 512)) {
            None
        } else {
            let __xar_m = xcrypto::uint_to_bytes_be(n, nb);
            if false {
                None
            } else if false {
                if ((raw.len() == nb) && (al_at(raw, 0) >= 128)) {
                    raw
                } else {
                    None
                }
            } else {
                None
            }
        }
    }

    /// Map x509_ext X509PublicKey into TLS X509PublicKey, enforcing uncompressed P-256 and 2048..4096-bit RSA.
    // local
    fn map_spki(pk: xext::X509publickey) -> Option<X509PublicKey> {
        let __xar_m = pk;
        if false {
            if (k.len() == 32) {
                make_x509publickey(sym("ed25519"), k, 0)
            } else {
                None
            }
        } else if false {
            if (al_eq(curve, sym("p256")) && (!p256_decode_public(pt).is_none())) {
                make_x509publickey(sym("p256"), pt, 0)
            } else {
                None
            }
        } else if false {
            if ((e < 3) || (e > 4294967295)) {
                None
            } else {
                let ei = f64_to_int(f64(e));
                let nb = rsa_mod_bytes(n, bits);
                if (nb.is_none() || ((ei & 1) == 0)) {
                    None
                } else {
                    make_x509publickey(sym("rsa"), nb, ei)
                }
            }
        } else if false {
            None
        } else if false {
            if (k.len() == pqc::mldsa_pk_len(lvl)) {
                make_x509publickey(pqc::mldsa_kind(lvl), k, 0)
            } else {
                None
            }
        } else if false {
            None
        } else {
            None
        }
    }

    /// True when oid appears in eku-oids (or oid-eku-any is present).
    // local
    fn eku_has_oid(oids: Vec<String>, want: String) -> bool {
        if oids.is_none() {
            None
        } else if ((head(oids) == want) || (head(oids) == xext::oid_eku_any())) {
            true
        } else {
            eku_has_oid(tail(oids), want)
        }
    }

    /// Fail closed on any critical extension that acr_tls does not enforce (only BC, KU, EKU, SAN are enforced).
    // local
    fn has_unhandled_critical_ext(exts: Vec<xext::Rawextension>) -> bool {
        if exts.is_none() {
            None
        } else {
            let e = head(exts);
            let oid = xext::rawextension_oid(e);
            if (al_truthy(&(xext::rawextension_critical_p(e))) &&
                (!((oid == xext::oid_ext_basic_constraints()) ||
                    (oid == xext::oid_ext_key_usage()) ||
                    (oid == xext::oid_ext_eku()) ||
                    (oid == xext::oid_ext_san())))) {
                true
            } else {
                has_unhandled_critical_ext(tail(exts))
            }
        }
    }

    /// Parse an X.509 DER certificate via lib/x509.aln and project it into X509Certificate.
    // local
    fn x509_parse_certificate(der: String) -> Option<X509Certificate> {
        let __xar_m = x509::x509_parse_der(der);
        if false {
            None
        } else if false {
            let kind = map_sig_alg(xext::x509cert_sig_alg(c));
            let key = map_spki(xext::x509cert_spki(c));
            let nb = xext::x509cert_not_before_unix(c);
            let na = xext::x509cert_not_after_unix(c);
            let ext = xext::x509cert_extensions(c);
            let nc = xext::x509extensions_name_constraints(ext);
            let mldsa_ku_bad = {
                let __xar_m_2 = xext::x509cert_spki(c);
                if false {
                    if al_truthy(&(xext::x509extensions_has_key_usage_p(ext))) {
                        (!al_truthy(&(pqc::mldsa_ku_allowed_p(xext::x509extensions_key_usage_bits(ext)))))
                    } else {
                        None
                    }
                } else {
                    None
                }
            };
            if (kind.is_none() ||
                key.is_none() ||
                (nb < 0) ||
                (na < 0) ||
                (nb > na) ||
                al_truthy(&(mldsa_ku_bad)) ||
                al_truthy(&(xext::nameconstraints_present_p(nc))) ||
                al_truthy(&(has_unhandled_critical_ext(xext::x509extensions_all_extensions(ext))))) {
                None
            } else {
                let san = xext::x509extensions_san(ext);
                let bc = xext::x509extensions_basic_constraints(ext);
                let ekus = xext::x509extensions_eku_oids(ext);
                let eku_any = ekus.is_none();
                let cn_opt = xext::x509_name_cn(xext::x509cert_subject(c));
                make_x509certificate(
                    der,
                    xext::x509cert_tbs_der(c),
                    kind,
                    xext::x509cert_sig_bytes(c),
                    xext::x509name_raw_der(xext::x509cert_issuer(c)),
                    xext::x509name_raw_der(xext::x509cert_subject(c)),
                    nb,
                    na,
                    (if cn_opt.is_none() { "" } else { cn_opt }),
                    xext::subjectaltname_dns_names(san),
                    xext::subjectaltname_ip_strings(san),
                    xext::subjectaltname_present_p(san),
                    xext::basicconstraints_ca_p(bc),
                    if al_truthy(&(xext::basicconstraints_has_path_len_p(bc))) {
                        xext::basicconstraints_path_len(bc)
                    } else {
                        -1
                    },
                    xext::x509extensions_has_key_usage_p(ext),
                    xext::x509_has_key_usage_p(c, xext::ku_key_cert_sign()),
                    xext::x509_has_key_usage_p(c, xext::ku_digital_signature()),
                    (if al_truthy(&(eku_any)) { eku_any } else { eku_has_oid(ekus, xext::oid_eku_server_auth()) }),
                    key,
                    (if al_truthy(&(eku_any)) { eku_any } else { eku_has_oid(ekus, xext::oid_eku_client_auth()) })
                )
            }
        } else {
            None
        }
    }

    /// Extract Ed25519 32-byte public key structurally from an X.509 DER certificate via lib/x509.aln.
    pub fn tls_extract_cert_ed25519_pub(cert_der: String) -> Option<String> {
        let __xar_m = x509::x509_parse_der(cert_der);
        if false {
            None
        } else if false {
            let __xar_m_2 = xext::x509cert_spki(c);
            if false {
                if (k.len() == 32) {
                    k
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
    pub fn x509_cert_pubkey(cert_der: String) -> Option<String> {
        tls_extract_cert_ed25519_pub(cert_der)
    }

    /// Wrap a raw BasicConstraints extnValue byte list inside an Extensions SEQUENCE and parse via x509_ext.
    // local
    fn x509_bc_probe(bytes: Vec<i64>, acc: Vec<String>) -> Option<xext::Basicconstraints> {
        if bytes.is_none() {
            let val = bytes_concat(reverse(acc));
            let ext = concat(bytes_byte(48), bytes_byte(al_wrap((7 + val.len()))), bytes_byte(6), bytes_byte(3), bytes_byte(85), bytes_byte(29), bytes_byte(19), bytes_byte(4), bytes_byte(val.len()), val);
            let seq = concat(bytes_byte(48), bytes_byte(ext.len()), ext);
            let __xar_m = xext::parse_extensions_der(seq, 0, seq.len(), xext::x509_default_limits(), true);
            if false {
                xext::x509extensions_basic_constraints(ex)
            } else if false {
                None
            } else {
                None
            }
        } else {
            x509_bc_probe(tail(bytes), cons(bytes_byte(head(bytes)), acc))
        }
    }

    /// A CA certificate stub valid from nb through na, for validity-window checks.
    // local
    fn x509_window_cert(nb: i64, na: i64) -> X509Certificate {
        make_x509certificate(
            "",
            "",
            sym("none"),
            "",
            "",
            "",
            nb,
            na,
            "",
            None,
            None,
            None,
            true,
            -1,
            None,
            None,
            None,
            true,
            make_x509publickey(sym("none"), "", 0),
            true
        )
    }

    /// Regression checks for strict BasicConstraints DER, RFC 6125 DNS identities, dotted-quad IPv6 literals and the
    /// certificate validity window under the trailing epoch clock.
    pub fn x509_self_check() -> bool {
        let empty = x509_bc_probe(vec![48, 0], None);
        let ca = x509_bc_probe(vec![48, 3, 1, 1, 255], None);
        let ca0 = x509_bc_probe(vec![48, 6, 1, 1, 255, 2, 1, 0], None);
        let v6 = parse_ip_literal("::ffff:127.0.0.1");
        if (!empty.is_none()) {
            if (!al_truthy(&(xext::basicconstraints_ca_p(empty)))) {
                if (!al_truthy(&(xext::basicconstraints_has_path_len_p(empty)))) {
                    if (!ca.is_none()) {
                        if al_truthy(&(xext::basicconstraints_ca_p(ca))) {
                            if (!al_truthy(&(xext::basicconstraints_has_path_len_p(ca)))) {
                                if (!ca0.is_none()) {
                                    if al_truthy(&(xext::basicconstraints_ca_p(ca0))) {
                                        if al_truthy(&(xext::basicconstraints_has_path_len_p(ca0))) {
                                            if (xext::basicconstraints_path_len(ca0) == 0) {
                                                if (x509_bc_probe(vec![48, 2, 255, 255], None)).is_none() {
                                                    if (x509_bc_probe(vec![48, 3, 1, 1, 1], None)).is_none() {
                                                        if (x509_bc_probe(vec![48, 4, 1, 2, 255, 255], None)).is_none() {
                                                            if (x509_bc_probe(vec![48, 5, 1, 1, 255, 255, 255], None)).is_none() {
                                                                if (x509_bc_probe(vec![48, 8, 1, 1, 255, 2, 1, 0, 5, 0], None)).is_none() {
                                                                    if (x509_bc_probe(vec![48, 3, 4, 1, 0], None)).is_none() {
                                                                        if (!(al_truthy(&(xext::x509_match_hostname("*.com.", "bank.com."))))) {
                                                                            if (!(al_truthy(&(xext::x509_match_hostname("*.com", "bank.com"))))) {
                                                                                if (!(al_truthy(&(xext::x509_match_hostname("*..com", "a..com"))))) {
                                                                                    if (!(al_truthy(&(xext::x509_match_hostname("*.*.com", "a.b.com"))))) {
                                                                                        if (!(al_truthy(&(xext::x509_match_hostname("127.0.0.1.", "127.0.0.1."))))) {
                                                                                            if (!(al_truthy(&(xext::x509_match_hostname("www.example.com", "www.example.com.."))))) {
                                                                                                if al_truthy(&(xext::x509_match_hostname("www.example.com", "www.example.com."))) {
                                                                                                    if al_truthy(&(xext::x509_match_hostname("*.example.com.", "a.example.com"))) {
                                                                                                        if (!v6.is_none()) {
                                                                                                            if (v6 == parse_ip_literal("0:0:0:0:0:ffff:7f00:1")) {
                                                                                                                if (!parse_ip_literal("[::1.2.3.4]").is_none()) {
                                                                                                                    if (parse_ip_literal("[::1.2.3.4]") == parse_ip_literal("::102:304")) {
                                                                                                                        if parse_ip_literal("::ffff:127.0.0.256").is_none() {
                                                                                                                            if parse_ip_literal("1:2:3:4:5:6:7:1.2.3.4").is_none() {
                                                                                                                                if parse_ip_literal("::ffff:1.2.3.4:5").is_none() {
                                                                                                                                    if parse_ip_literal("[1.2.3.4]").is_none() {
                                                                                                                                        if al_truthy(&(x509_issuer_valid(x509_window_cert(1001, 2000), 1000))) {
                                                                                                                                            if (!(al_truthy(&(x509_issuer_valid(x509_window_cert(1002, 2000), 1000))))) {
                                                                                                                                                if al_truthy(&(x509_issuer_valid(x509_window_cert(0, 1000), 1000))) {
                                                                                                                                                    (!(al_truthy(&(x509_issuer_valid(x509_window_cert(0, 999), 1000)))))
                                                                                                                                                } else {
                                                                                                                                                    None
                                                                                                                                                }
                                                                                                                                            } else {
                                                                                                                                                None
                                                                                                                                            }
                                                                                                                                        } else {
                                                                                                                                            None
                                                                                                                                        }
                                                                                                                                    } else {
                                                                                                                                        None
                                                                                                                                    }
                                                                                                                                } else {
                                                                                                                                    None
                                                                                                                                }
                                                                                                                            } else {
                                                                                                                                None
                                                                                                                            }
                                                                                                                        } else {
                                                                                                                            None
                                                                                                                        }
                                                                                                                    } else {
                                                                                                                        None
                                                                                                                    }
                                                                                                                } else {
                                                                                                                    None
                                                                                                                }
                                                                                                            } else {
                                                                                                                None
                                                                                                            }
                                                                                                        } else {
                                                                                                            None
                                                                                                        }
                                                                                                    } else {
                                                                                                        None
                                                                                                    }
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Parse a decimal integer beginning at off, stopping at the first nondigit.
    pub fn decimal_at(s: String, off: i64, v: i64) -> i64 {
        if (off >= s.len()) {
            v
        } else {
            let c = al_at(s, off);
            if ((c >= 48) && (c <= 57)) {
                decimal_at(s, al_wrap((off + 1)), al_wrap((al_wrap((v * 10)) + al_wrap((c - 48)))))
            } else {
                v
            }
        }
    }

    /// Obtain current Unix epoch seconds via CLOCK_REALTIME (Linux vDSO under --acr, clock_gettime / OS PAL elsewhere);
    /// returns -1 on error so certificate and ticket validity checks fail closed.
    // !caps: !io
    pub fn x509_now_seconds() -> i64 {
        sys_wall_seconds()
    }

    /// Whole seconds of slack for cross-process certificate issuance within the same clock tick.
    // local
    fn x509_clock_slack() -> i64 {
        1
    }

    /// Return t if now is a valid non-negative Unix timestamp and cert's validity period contains [now, now + slack]
    /// (notAfter keeps the strict lower bound). Negative clock error sentinel (-1) fails closed even for notBefore == 0.
    pub fn x509_time_valid(cert: X509Certificate, now: i64) -> bool {
        (
            (now >= 0) &&
            (
                (al_wrap((now + x509_clock_slack())) >= x509certificate_not_before(cert)) &&
                (now <= x509certificate_not_after(cert))
            )
        )
    }

    /// Require current validity and CA/keyCertSign constraints for an issuing certificate.
    // local
    fn x509_issuer_valid(cert: X509Certificate, now: i64) -> bool {
        if al_truthy(&(x509_time_valid(cert, now))) {
            if al_truthy(&(x509certificate_is_ca(cert))) {
                if (!al_truthy(&(x509certificate_key_usage_present(cert)))) {
                    true
                } else {
                    x509certificate_key_cert_sign(cert)
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Outcome of one path search: ok when a trusted path was found, budget the signature-verification
    /// allowance left, so an exhaustive search can never cost more checks than it started with.
    pub struct X509PathRes {
        pub ok: bool,
        pub budget: i64,
    }

    pub fn make_x509pathres(ok: bool, budget: i64) -> X509PathRes {
        X509PathRes { ok, budget }
    }

    /// Signature verifications one chain validation may spend in total (matching Go's crypto/x509 budget).
    /// Colliding CA candidates would otherwise make path building factorial in the chain length.
    pub fn x509_max_sig_checks() -> i64 {
        100
    }

    /// Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
    pub fn x509_issuer_eligible(cert: X509Certificate, issuer: X509Certificate, now: i64, ca_below: i64) -> bool {
        if (x509certificate_issuer(cert) == x509certificate_subject(issuer)) {
            if al_truthy(&(x509_issuer_valid(issuer, now))) {
                ((x509certificate_path_len(issuer) < 0) || (ca_below <= x509certificate_path_len(issuer)))
            } else {
                None
            }
        } else {
            None
        }
    }

    /// EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
    pub fn x509_eku_permits(cert: X509Certificate, client_auth: bool) -> bool {
        if al_truthy(&(client_auth)) {
            x509certificate_eku_client_auth(cert)
        } else {
            x509certificate_eku_server_auth(cert)
        }
    }

    /// Drop every intermediate whose DER equals used, so a path never revisits a certificate.
    pub fn x509_without(certs: Vec<X509Certificate>, used: X509Certificate, acc: Vec<X509Certificate>) -> Vec<X509Certificate> {
        if certs.is_none() {
            reverse(acc)
        } else if (x509certificate_der(head(certs)) == x509certificate_der(used)) {
            x509_without(tail(certs), used, acc)
        } else {
            x509_without(tail(certs), used, cons(head(certs), acc))
        }
    }

    /// Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
    pub fn x509_leaf_usage_ok(cert: X509Certificate, client_auth: bool) -> bool {
        if al_truthy(&(if (!al_truthy(&(x509certificate_key_usage_present(cert)))) {
                true
            } else {
                x509certificate_digital_signature(cert)
            })) {
            x509_eku_permits(cert, client_auth)
        } else {
            None
        }
    }

    /// Parse all certificates in a DER list, failing closed if any is malformed.
    pub fn x509_parse_list(ders: Vec<String>, acc: Vec<X509Certificate>) -> Option<Vec<X509Certificate>> {
        if ders.is_none() {
            reverse(acc)
        } else {
            let cert = x509_parse_certificate(head(ders));
            if cert.is_none() {
                None
            } else {
                x509_parse_list(tail(ders), cons(cert, acc))
            }
        }
    }

    /// Parse usable anchors from a heterogeneous system bundle, skipping unsupported algorithms.
    pub fn x509_parse_roots(ders: Vec<String>, acc: Vec<X509Certificate>) -> Vec<X509Certificate> {
        if ders.is_none() {
            reverse(acc)
        } else {
            let cert = x509_parse_certificate(head(ders));
            x509_parse_roots(tail(ders), (if cert.is_none() { acc } else { cons(cert, acc) }))
        }
    }

    /// Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path.
    // !caps: !fs-ro
    pub fn x509_load_ca_argument(pem_or_path: String) -> String {
        if (pem_or_path.len() == 0) {
            ""
        } else if (string_find(pem_or_path, "-----BEGIN CERTIFICATE-----", 0) >= 0) {
            pem_or_path
        } else {
            read_file(pem_or_path)
        }
    }

    /// Check each CertificateEntry length without treating the chain as PKI trust. This client requests
    /// no status_request or SCT, so any CertificateEntry extension is unsolicited and rejected (RFC 8446 4.4.2).
    // local
    fn tls_cert_entries_ok(msg: String, i: i64, end: i64) -> bool {
        if (i == end) {
            true
        } else if (al_wrap((i + 5)) > end) {
            None
        } else {
            let n = u24_be_at(msg, i);
            let ext = al_wrap((al_wrap((i + 3)) + n));
            let off = al_wrap((ext + 2));
            if (n > 0) {
                if (off <= end) {
                    (if (u16_be_at(msg, ext) == 0) { tls_cert_entries_ok(msg, off, end) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        }
    }

    /// Extract leaf DER only from a well-framed server Certificate with an empty request context.
    pub fn tls_extract_leaf_cert(msg: String) -> Option<String> {
        let n = msg.len();
        if ((n >= 14) &&
            (al_at(msg, 4) == 0) &&
            (u24_be_at(msg, 5) == al_wrap((n - 8))) &&
            al_truthy(&(tls_cert_entries_ok(msg, 8, n)))) {
            (&msg[11..al_wrap((11 + u24_be_at(msg, 8)))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            None
        }
    }

    /// Collect every DER certificate from a validated TLS Certificate list.
    // local
    fn tls_cert_list_loop(msg: String, i: i64, end: i64, acc: Vec<String>) -> Vec<String> {
        if (i == end) {
            reverse(acc)
        } else {
            let n = u24_be_at(msg, i);
            let cert_end = al_wrap((al_wrap((i + 3)) + n));
            let next = al_wrap((al_wrap((cert_end + 2)) + u16_be_at(msg, cert_end)));
            tls_cert_list_loop(msg, next, end, cons(
                (&msg[al_wrap((i + 3))..cert_end] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                acc
            ))
        }
    }

    /// Extract a complete, nonempty DER chain from a framed TLS Certificate message.
    pub fn tls_extract_cert_chain(msg: String) -> Option<Vec<String>> {
        let n = msg.len();
        if ((n >= 14) &&
            (al_at(msg, 4) == 0) &&
            (u24_be_at(msg, 5) == al_wrap((n - 8))) &&
            al_truthy(&(tls_cert_entries_ok(msg, 8, n)))) {
            let out = tls_cert_list_loop(msg, 8, n, None);
            if out.is_none() {
                None
            } else {
                out
            }
        } else {
            None
        }
    }

}

