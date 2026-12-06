// [Alien pure view (rust) | 88 fns, 4 structs | 3 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls_asn1 {
    // export: hostname-ip-literal, x509-endpoint-match, x509-hostname-match, pem-parse-certs, pem-load-system-ca, pem-parse-ec-key, x509-self-check, x509publickey, make-x509publickey, x509publickey-kind, x509publickey-key, x509publickey-exponent, x509certificate, x509certificate-tbs, x509certificate-sig-alg, x509certificate-signature, x509certificate-common-name, x509certificate-san-dns-names, x509certificate-san-ip-names, x509certificate-san-present, x509certificate-public-key, tls-extract-cert-ed25519-pub, x509-cert-pubkey, decimal-at, x509-now-seconds, x509-time-valid, x509pathres, make-x509pathres, x509pathres-ok, x509pathres-budget, x509-max-sig-checks, x509-issuer-eligible, x509-eku-permits, x509-without, x509-leaf-usage-ok, x509-parse-list, x509-parse-roots, x509-load-ca-argument, tls-extract-leaf-cert, tls-extract-cert-chain, x509extensions

    use acr_net::*;

    use acr_tls_crypto::*;

    use result as r;

    use exp::x509_pqc as pqc;

    /// Compare ASCII DNS names case-insensitively without allocating normalized copies.
    // local
    fn dns_equal_loop(a: String, b: String, i: i64) -> bool {
        if (i == a.len()) {
            true
        } else {
            if (ascii_lower_byte(al_at(a, i)) == ascii_lower_byte(al_at(b, i))) {
                dns_equal_loop(a, b, al_wrap((i + 1)))
            } else {
                None
            }
        }
    }

    /// Compare complete ASCII DNS names case-insensitively and reject embedded NUL bytes.
    // local
    fn dns_equal(a: String, b: String) -> bool {
        if (a.len() == b.len()) {
            if (bytes_find_byte(a, 0, 0) < 0) {
                (if (bytes_find_byte(b, 0, 0) < 0) { dns_equal_loop(a, b, 0) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Parse one canonical IPv4 decimal octet (0..255, no leading zeros) at s[off..end).
    // local
    fn parse_ipv4_octet(s: String, off: i64, end: i64, val: i64, digits: i64) -> Option<(i64, i64)> {
        if (off >= end) {
            if (digits > 0) {
                cons(val, off)
            } else {
                None
            }
        } else {
            let c = al_at(s, off);
            if (c == 46) {
                if (digits > 0) {
                    cons(val, off)
                } else {
                    None
                }
            } else if ((c >= 48) && (c <= 57)) {
                if ((digits >= 3) || ((digits > 0) && (val == 0))) {
                    None
                } else {
                    let next = al_wrap((al_wrap((val * 10)) + al_wrap((c - 48))));
                    if (next > 255) {
                        None
                    } else {
                        parse_ipv4_octet(s, al_wrap((off + 1)), end, next, al_wrap((digits + 1)))
                    }
                }
            } else {
                None
            }
        }
    }

    /// Parse dotted-quad IPv4 literal into its 4-byte binary representation, or nil if not IPv4.
    // local
    fn parse_ipv4_bytes(s: String) -> Option<String> {
        let n = s.len();
        let o1 = parse_ipv4_octet(s, 0, n, 0, 0);
        if (o1.is_none() || (tail(o1) >= n) || (!(al_at(s, tail(o1)) == 46))) {
            None
        } else {
            let o2 = parse_ipv4_octet(s, al_wrap((tail(o1) + 1)), n, 0, 0);
            if (o2.is_none() || (tail(o2) >= n) || (!(al_at(s, tail(o2)) == 46))) {
                None
            } else {
                let o3 = parse_ipv4_octet(s, al_wrap((tail(o2) + 1)), n, 0, 0);
                if (o3.is_none() || (tail(o3) >= n) || (!(al_at(s, tail(o3)) == 46))) {
                    None
                } else {
                    let o4 = parse_ipv4_octet(s, al_wrap((tail(o3) + 1)), n, 0, 0);
                    if (o4.is_none() || (!(tail(o4) == n))) {
                        None
                    } else {
                        concat(bytes_byte(head(o1)), bytes_byte(head(o2)), bytes_byte(head(o3)), bytes_byte(head(o4)))
                    }
                }
            }
        }
    }

    /// Decode one ASCII hexadecimal digit to 0..15, or -1 on invalid input.
    // local
    fn ipv6_hex_nibble(c: i64) -> i64 {
        if ((c >= 48) && (c <= 57)) {
            al_wrap((c - 48))
        } else if ((c >= 65) && (c <= 70)) {
            al_wrap((c - 55))
        } else if ((c >= 97) && (c <= 102)) {
            al_wrap((c - 87))
        } else {
            -1
        }
    }

    /// Format one nibble 0..15 as a lowercase ASCII hex byte.
    // local
    fn ipv6_nibble_char(n: i64) -> String {
        bytes_byte((if (n < 10) { al_wrap((48 + n)) } else { al_wrap((87 + n)) }))
    }

    /// Format a 16-byte binary IPv6 address as eight colon-separated 4-hex-digit groups.
    // local
    fn format_ipv6_hex(raw: String, i: i64, acc: Vec<String>) -> String {
        if (i >= 16) {
            bytes_concat(reverse(acc))
        } else {
            let hi = al_at(raw, i);
            let lo = al_at(raw, al_wrap((i + 1)));
            let grp = concat(ipv6_nibble_char((hi >> 4)), ipv6_nibble_char((hi & 15)), ipv6_nibble_char((lo >> 4)), ipv6_nibble_char((lo & 15)));
            let acc2 = (if (i == 0) { cons(grp, acc) } else { cons(grp, cons(":", acc)) });
            format_ipv6_hex(raw, al_wrap((i + 2)), acc2)
        }
    }

    /// Parse one 1..4 hex-digit IPv6 group at s[off..end), returning (cons val next-off) or nil.
    // local
    fn parse_ipv6_group(s: String, off: i64, end: i64, val: i64, digits: i64) -> Option<(i64, i64)> {
        if (off >= end) {
            if (digits > 0) {
                cons(val, off)
            } else {
                None
            }
        } else {
            let c = al_at(s, off);
            if (c == 58) {
                if (digits > 0) {
                    cons(val, off)
                } else {
                    None
                }
            } else {
                let d = ipv6_hex_nibble(c);
                if ((d < 0) || (digits >= 4)) {
                    None
                } else {
                    parse_ipv6_group(s, al_wrap((off + 1)), end, (al_wrap((val << 4)) | d), al_wrap((digits + 1)))
                }
            }
        }
    }

    /// Parse colon-separated 16-bit IPv6 groups in non-empty slice s[off..end), returning nil on syntax error.
    // local
    fn parse_ipv6_groups(s: String, off: i64, end: i64, acc: Vec<i64>) -> Option<Vec<i64>> {
        let g = parse_ipv6_group(s, off, end, 0, 0);
        if g.is_none() {
            None
        } else {
            let next = tail(g);
            let acc2 = cons(head(g), acc);
            if (next == end) {
                reverse(acc2)
            } else if ((al_at(s, next) == 58) && (al_wrap((next + 1)) < end)) {
                parse_ipv6_groups(s, al_wrap((next + 1)), end, acc2)
            } else {
                None
            }
        }
    }

    /// Prepend count zero 16-bit groups onto acc.
    // local
    fn prepend_zeros(count: i64, acc: Vec<i64>) -> Vec<i64> {
        if (count <= 0) {
            acc
        } else {
            prepend_zeros(al_wrap((count - 1)), cons(0, acc))
        }
    }

    /// Serialize a list of 16-bit big-endian IPv6 groups into a binary string.
    // local
    fn encode_ipv6_groups(gs: Vec<i64>, acc: Vec<String>) -> String {
        if gs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            encode_ipv6_groups(tail(gs), cons(bytes_u16_be(head(gs)), acc))
        }
    }

    /// Format a 16-bit value as four lowercase hex digits (one IPv6 group).
    // local
    fn ipv6_hex16(v: i64) -> String {
        concat(ipv6_nibble_char(((v >> 12) & 15)), ipv6_nibble_char(((v >> 8) & 15)), ipv6_nibble_char(((v >> 4) & 15)), ipv6_nibble_char((v & 15)))
    }

    /// Index of the last ":" in s at or before byte i, or -1.
    // local
    fn ipv6_last_colon(s: String, i: i64) -> i64 {
        if (i < 0) {
            -1
        } else if (al_at(s, i) == 58) {
            i
        } else {
            ipv6_last_colon(s, al_wrap((i - 1)))
        }
    }

    /// Rewrite the RFC 4291 section 2.2 trailing dotted quad (x:x:x:x:x:x:d.d.d.d, e.g. ::ffff:127.0.0.1) as its two
    /// 16-bit groups. Returns s unchanged when it has no dot, and "" (never a valid literal) when the text after the
    /// last colon is not a canonical IPv4 literal.
    // local
    fn ipv6_expand_dotted_tail(s: String) -> String {
        if (bytes_find_byte(s, 0, 46) < 0) {
            s
        } else {
            let c = ipv6_last_colon(s, al_wrap((s.len() - 1)));
            let v4 = if (c < 0) {
                None
            } else {
                parse_ipv4_bytes((&s[al_wrap((c + 1))..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            };
            if v4.is_none() {
                ""
            } else {
                concat((&s[0..al_wrap((c + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), ipv6_hex16((al_wrap((al_at(v4, 0) << 8)) | al_at(v4, 1))), ":", ipv6_hex16((al_wrap((al_at(v4, 2) << 8)) | al_at(v4, 3))))
            }
        }
    }

    /// Parse an RFC 4291 IPv6 literal (supporting :: compression, a trailing dotted-quad IPv4 part and optional
    /// brackets) to 16 bytes, or nil.
    // local
    fn parse_ipv6_bytes(s0: String) -> Option<String> {
        let n0 = s0.len();
        let s = ipv6_expand_dotted_tail(if ((n0 >= 2) && (al_at(s0, 0) == 91) && (al_at(s0, al_wrap((n0 - 1))) == 93)) {
            (&s0[1..al_wrap((n0 - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            s0
        });
        let n = s.len();
        let dpos = string_find(s, "::", 0);
        if (dpos < 0) {
            let gs = (if (n == 0) { None } else { parse_ipv6_groups(s, 0, n, None) });
            if (gs.is_none() || (!(gs.len() == 8))) {
                None
            } else {
                encode_ipv6_groups(gs, None)
            }
        } else if (string_find(s, "::", al_wrap((dpos + 2))) >= 0) {
            None
        } else {
            let rstart = al_wrap((dpos + 2));
            let left_ok = (dpos == 0);
            let right_ok = (rstart == n);
            let left = (if al_truthy(&(left_ok)) { None } else { parse_ipv6_groups(s, 0, dpos, None) });
            let right = (if al_truthy(&(right_ok)) { None } else { parse_ipv6_groups(s, rstart, n, None) });
            if (((!al_truthy(&(left_ok))) && left.is_none()) || ((!al_truthy(&(right_ok))) && right.is_none())) {
                None
            } else {
                let missing = al_wrap((8 - al_wrap((left.len() + right.len()))));
                if (missing <= 0) {
                    None
                } else {
                    encode_ipv6_groups(append(left, prepend_zeros(missing, right)), None)
                }
            }
        }
    }

    /// Return t if s is a valid IPv4 or IPv6 literal (or contains a colon), never misclassifying digit-leading DNS names.
    pub fn hostname_ip_literal(s: String) -> bool {
        (
            (bytes_find_byte(s, 0, 58) >= 0) ||
            ((!parse_ipv4_bytes(s).is_none()) || (!parse_ipv6_bytes(s).is_none()))
        )
    }

    /// Drop one trailing root dot from an absolute DNS name; RFC 6125 compares names without it.
    // local
    fn dns_strip_root_dot(s: String) -> String {
        if ((s.len() > 0) && (al_at(s, al_wrap((s.len() - 1))) == 46)) {
            (&s[0..al_wrap((s.len() - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            s
        }
    }

    /// Return t if DNS name s is empty or has an empty label (a leading or trailing dot, or two adjacent dots).
    // local
    fn dns_empty_label_p(s: String) -> bool {
        (
            (s.len() == 0) ||
            (
                (al_at(s, 0) == 46) ||
                ((al_at(s, al_wrap((s.len() - 1))) == 46) || (string_find(s, "..", 0) >= 0))
            )
        )
    }

    /// Match one RFC 6125 DNS identity after dropping one trailing root dot from each side: an exact name, or a
    /// single left-most "*" label standing for one non-empty host label over a suffix of at least two labels.
    /// Empty labels, NULs, IP literals (as host or pattern), a "*" in the host and any other "*" never match.
    // local
    fn hostname_dns_pattern_match(host0: String, pattern0: String) -> bool {
        let host = dns_strip_root_dot(host0);
        let pattern = dns_strip_root_dot(pattern0);
        if (al_truthy(&(dns_empty_label_p(host))) ||
            al_truthy(&(dns_empty_label_p(pattern))) ||
            (bytes_find_byte(host, 0, 0) >= 0) ||
            (bytes_find_byte(pattern, 0, 0) >= 0) ||
            (bytes_find_byte(host, 0, 42) >= 0) ||
            al_truthy(&(hostname_ip_literal(host))) ||
            al_truthy(&(hostname_ip_literal(pattern)))) {
            None
        } else if (!((pattern.len() > 2) && (al_at(pattern, 0) == 42) && (al_at(pattern, 1) == 46))) {
            (if (bytes_find_byte(pattern, 0, 42) < 0) { dns_equal(host, pattern) } else { None })
        } else {
            let suffix = (&pattern[1..pattern.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let dot2 = bytes_find_byte(suffix, 1, 46);
            let split = bytes_find_byte(host, 0, 46);
            if (bytes_find_byte(suffix, 0, 42) < 0) {
                if (dot2 >= 0) {
                    if (split > 0) {
                        if (al_wrap((host.len() - split)) == suffix.len()) {
                            dns_equal((&host[split..host.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), suffix)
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
    }

    /// Match one IPv4 or IPv6 literal against a presented iPAddress SAN string.
    // local
    fn hostname_ip_pattern_match(host: String, pattern: String) -> bool {
        if ((host.len() == 0) ||
            (pattern.len() == 0) ||
            (bytes_find_byte(host, 0, 0) >= 0) ||
            (bytes_find_byte(pattern, 0, 0) >= 0)) {
            None
        } else if (!parse_ipv6_bytes(host).is_none()) {
            let hb = parse_ipv6_bytes(host);
            let pb = parse_ipv6_bytes(pattern);
            ((!hb.is_none()) && ((!pb.is_none()) && (hb == pb)))
        } else if (!parse_ipv4_bytes(host).is_none()) {
            let hb = parse_ipv4_bytes(host);
            let pb = parse_ipv4_bytes(pattern);
            ((!hb.is_none()) && ((!pb.is_none()) && (hb == pb)))
        } else {
            None
        }
    }

    /// Match one RFC 6125 DNS or IP identity, allowing wildcards only on non-IP DNS names.
    // local
    fn hostname_pattern_match(host: String, pattern: String) -> bool {
        if al_truthy(&(hostname_ip_literal(host))) {
            hostname_ip_pattern_match(host, pattern)
        } else {
            hostname_dns_pattern_match(host, pattern)
        }
    }

    /// Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
    pub fn x509_endpoint_match(host: String, san_dns: Vec<String>, san_ips: Vec<String>, common_name: String, san_present: bool) -> bool {
        if al_truthy(&(hostname_ip_literal(host))) {
            hostname_ip_any_match(host, san_ips)
        } else if al_truthy(&(san_present)) {
            hostname_dns_any_match(host, san_dns)
        } else {
            hostname_dns_pattern_match(host, common_name)
        }
    }

    /// Match a host against SAN identities, falling back to CN only when SAN is absent.
    pub fn x509_hostname_match(host: String, san_names: Vec<String>, common_name: String, san_present: bool) -> bool {
        if al_truthy(&(hostname_ip_literal(host))) {
            (if al_truthy(&(san_present)) { hostname_ip_any_match(host, san_names) } else { None })
        } else if al_truthy(&(san_present)) {
            hostname_dns_any_match(host, san_names)
        } else {
            hostname_dns_pattern_match(host, common_name)
        }
    }

    /// Match a DNS host against any presented dNSName SAN identity.
    // local
    fn hostname_dns_any_match(host: String, names: Vec<String>) -> bool {
        if (!names.is_none()) {
            al_or(
                hostname_dns_pattern_match(host, head(names)),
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

    /// Decode one Base64 character, returning -1 for whitespace and -2 for invalid input.
    // local
    fn base64_value(c: i64) -> i64 {
        if ((c >= 65) && (c <= 90)) {
            al_wrap((c - 65))
        } else if ((c >= 97) && (c <= 122)) {
            al_wrap((c - 71))
        } else if ((c >= 48) && (c <= 57)) {
            al_wrap((al_wrap((c - 48)) + 52))
        } else if (c == 43) {
            62
        } else if (c == 47) {
            63
        } else if ((c == 9) || (c == 10) || (c == 13) || (c == 32)) {
            -1
        } else {
            -2
        }
    }

    /// Decode strict padded Base64 while ignoring ASCII whitespace.
    // local
    fn base64_decode_loop(s: String, i: i64, bits: i64, nbits: i64, padded: bool, acc: Vec<String>) -> Option<String> {
        if (i >= s.len()) {
            if ((nbits >= 6) ||
                ((nbits > 0) && (!((bits & al_wrap((al_wrap((1 << (nbits & 63))) - 1))) == 0)))) {
                None
            } else {
                bytes_concat(reverse(acc))
            }
        } else {
            let c = al_at(s, i);
            if (c == 61) {
                base64_padding_only(s, al_wrap((i + 1)), bits, nbits, acc)
            } else {
                let v = base64_value(c);
                if (v == -1) {
                    base64_decode_loop(s, al_wrap((i + 1)), bits, nbits, padded, acc)
                } else if ((v < 0) || al_truthy(&(padded))) {
                    None
                } else {
                    let next = (al_wrap((bits << 6)) | v);
                    let count = al_wrap((nbits + 6));
                    if (count >= 8) {
                        base64_decode_loop(s, al_wrap((i + 1)), next, al_wrap((count - 8)), None, cons(bytes_byte(((next >> (al_wrap((count - 8)) & 63)) & 255)), acc))
                    } else {
                        base64_decode_loop(s, al_wrap((i + 1)), next, count, None, acc)
                    }
                }
            }
        }
    }

    /// Accept only padding and whitespace after the first Base64 equals sign.
    // local
    fn base64_padding_only(s: String, i: i64, bits: i64, nbits: i64, acc: Vec<String>) -> Option<String> {
        if (i >= s.len()) {
            if ((nbits == 0) || (nbits >= 6) || (!((bits & al_wrap((al_wrap((1 << (nbits & 63))) - 1))) == 0))) {
                None
            } else {
                bytes_concat(reverse(acc))
            }
        } else {
            let c = al_at(s, i);
            if ((c == 61) || (base64_value(c) == -1)) {
                base64_padding_only(s, al_wrap((i + 1)), bits, nbits, acc)
            } else {
                None
            }
        }
    }

    /// Extract every CERTIFICATE block from a PEM bundle and Base64-decode its DER body.
    pub fn pem_parse_certs(pem: String) -> Vec<String> {
        pem_cert_loop(pem, 0, None)
    }

    /// Scan a PEM bundle without accepting unterminated or mislabeled blocks.
    // local
    fn pem_cert_loop(pem: String, off: i64, acc: Vec<String>) -> Vec<String> {
        let begin = "-----BEGIN CERTIFICATE-----";
        let finish = "-----END CERTIFICATE-----";
        let start = string_find(pem, begin, off);
        if (start < 0) {
            reverse(acc)
        } else {
            let body = al_wrap((start + begin.len()));
            let end = string_find(pem, finish, body);
            if (end < 0) {
                reverse(acc)
            } else {
                let der = base64_decode_loop((&pem[body..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 0, 0, None, None);
                pem_cert_loop(pem, al_wrap((end + finish.len())), (if der.is_none() { acc } else { cons(der, acc) }))
            }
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

    /// DER OID value octets for id-ecPublicKey (1.2.840.10045.2.1).
    // local
    fn oid_ec_public_key() -> String {
        concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(206), bytes_byte(61), bytes_byte(2), bytes_byte(1))
    }

    /// DER OID value octets for prime256v1 / secp256r1 (1.2.840.10045.3.1.7).
    // local
    fn oid_prime256v1() -> String {
        concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(206), bytes_byte(61), bytes_byte(3), bytes_byte(1), bytes_byte(7))
    }

    /// True when tlv is an OID TLV whose value octets equal oid.
    // local
    fn der_tlv_oid_is(der: String, tlv: Option<Vec<i64>>, oid: String) -> bool {
        (
            (!tlv.is_none()) &&
            (
                (nth(0, tlv) == 6) &&
                ((&der[nth(1, tlv)..nth(2, tlv)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == oid)
            )
        )
    }

    /// Check optional ECPrivateKey [1] publicKey: absent, or a BIT STRING holding exactly d*G.
    // local
    fn sec1_public_ok(der: String, tlv: Option<Vec<i64>>, end: i64, d: String) -> bool {
        if tlv.is_none() {
            true
        } else if ((!(nth(0, tlv) == 161)) || (!(nth(3, tlv) == end))) {
            None
        } else {
            let bits = der_read_tlv(der, nth(1, tlv), nth(2, tlv));
            (
                (!bits.is_none()) &&
                (
                    (nth(0, bits) == 3) &&
                    (
                        (nth(3, bits) == nth(2, tlv)) &&
                        (
                            (al_wrap((nth(2, bits) - nth(1, bits))) == 66) &&
                            (
                                (al_at(der, nth(1, bits)) == 0) &&
                                ((&der[al_wrap((nth(1, bits) + 1))..nth(2, bits)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == ecdsa_p256_public_key_impl(d))
                            )
                        )
                    )
                )
            )
        }
    }

    /// Parse a SEC 1 ECPrivateKey spanning der[start..end) on prime256v1: version 1, a 32-byte scalar in
    /// [1, n), optional [0] curve (required unless curve-known) and optional [1] matching public key.
    // local
    fn parse_sec1_p256(der: String, start: i64, end: i64, curve_known: bool) -> Option<String> {
        let seq = der_read_tlv(der, start, end);
        let ok_seq = ((!seq.is_none()) && ((nth(0, seq) == 48) && (nth(3, seq) == end)));
        let ver = (if al_truthy(&(ok_seq)) { der_read_tlv(der, nth(1, seq), nth(2, seq)) } else { None });
        let ok_ver = (
            (!ver.is_none()) &&
            (
                (nth(0, ver) == 2) &&
                ((al_wrap((nth(2, ver) - nth(1, ver))) == 1) && (al_at(der, nth(1, ver)) == 1))
            )
        );
        let key = (if al_truthy(&(ok_ver)) { der_read_tlv(der, nth(3, ver), nth(2, seq)) } else { None });
        if (key.is_none() || (!(nth(0, key) == 4)) || (!(al_wrap((nth(2, key) - nth(1, key))) == 32))) {
            None
        } else {
            let d = (&der[nth(1, key)..nth(2, key)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let stop = nth(2, seq);
            let after_key = nth(3, key);
            let t0 = (if (after_key == stop) { None } else { der_read_tlv(der, after_key, stop) });
            let params = (if ((!t0.is_none()) && (nth(0, t0) == 160)) { t0 } else { None });
            let after_params = (if params.is_none() { after_key } else { nth(3, params) });
            let t1 = (if (after_params == stop) { None } else { der_read_tlv(der, after_params, stop) });
            let curve = (if params.is_none() { None } else { der_read_tlv(der, nth(1, params), nth(2, params)) });
            let curve_ok = if params.is_none() {
                curve_known
            } else {
                if al_truthy(&(der_tlv_oid_is(der, curve, oid_prime256v1()))) {
                    (nth(3, curve) == nth(2, params))
                } else {
                    None
                }
            };
            if (((after_params == stop) || (!t1.is_none())) &&
                al_truthy(&(curve_ok)) &&
                al_truthy(&(p256_scalar_ok(d))) &&
                al_truthy(&(sec1_public_ok(der, t1, stop, d)))) {
                d
            } else {
                None
            }
        }
    }

    /// Parse a PKCS #8 PrivateKeyInfo for Ed25519 (32-byte CurvePrivateKey) or id-ecPublicKey on prime256v1.
    // local
    fn parse_pkcs8_key(der: String) -> Option<(Symbol, String)> {
        let seq = der_read_tlv(der, 0, der.len());
        let ok_seq = ((!seq.is_none()) && ((nth(0, seq) == 48) && (nth(3, seq) == der.len())));
        let ver = (if al_truthy(&(ok_seq)) { der_read_tlv(der, nth(1, seq), nth(2, seq)) } else { None });
        let ok_ver = (
            (!ver.is_none()) &&
            (
                (nth(0, ver) == 2) &&
                ((al_wrap((nth(2, ver) - nth(1, ver))) == 1) && (al_at(der, nth(1, ver)) <= 1))
            )
        );
        let alg = (if al_truthy(&(ok_ver)) { der_read_tlv(der, nth(3, ver), nth(2, seq)) } else { None });
        let oid = if (alg.is_none() || (!(nth(0, alg) == 48))) {
            None
        } else {
            der_read_tlv(der, nth(1, alg), nth(2, alg))
        };
        let key = (if oid.is_none() { None } else { der_read_tlv(der, nth(3, alg), nth(2, seq)) });
        if (key.is_none() || (!(nth(0, key) == 4))) {
            None
        } else if (x509_mldsa_alg_level(der, alg) > 0) {
            parse_pkcs8_mldsa(der)
        } else if (al_truthy(&(der_tlv_oid_is(der, oid, concat(bytes_byte(43), bytes_byte(101), bytes_byte(112))))) &&
            (nth(3, oid) == nth(2, alg))) {
            let inner = der_read_tlv(der, nth(1, key), nth(2, key));
            if ((!inner.is_none()) &&
                (nth(0, inner) == 4) &&
                (nth(3, inner) == nth(2, key)) &&
                (al_wrap((nth(2, inner) - nth(1, inner))) == 32)) {
                cons(
                    sym("ed25519"),
                    (&der[nth(1, inner)..nth(2, inner)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                )
            } else {
                None
            }
        } else if al_truthy(&(der_tlv_oid_is(der, oid, oid_ec_public_key()))) {
            let curve = (if (nth(3, oid) == nth(2, alg)) { None } else { der_read_tlv(der, nth(3, oid), nth(2, alg)) });
            if (al_truthy(&(der_tlv_oid_is(der, curve, oid_prime256v1()))) && (nth(3, curve) == nth(2, alg))) {
                let d = parse_sec1_p256(der, nth(1, key), nth(2, key), true);
                if d.is_none() {
                    None
                } else {
                    cons(sym("p256"), d)
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Decode an ML-DSA PKCS #8 key (seed, expandedKey or both, checked by exp.x509_pqc) to (cons 'mldsaNN seed);
    /// nil for an expanded-only key, since TLS signing needs the 32-byte seed.
    // local
    fn parse_pkcs8_mldsa(der: String) -> Option<(Symbol, String)> {
        let __xar_m = pqc::mldsa_pkcs8_decode(der);
        if false {
            if (pqc::mldsaprivkey_seed(k).len() == 32) {
                cons(pqc::mldsa_kind(pqc::mldsaprivkey_level(k)), pqc::mldsaprivkey_seed(k))
            } else {
                None
            }
        } else if false {
            None
        } else {
            None
        }
    }

    /// Base64-decode the body of the first PEM block labelled label, or nil if absent, unterminated or malformed.
    // local
    fn pem_block(pem: String, label: String) -> Option<String> {
        let begin = concat("-----BEGIN ", label, "-----");
        let finish = concat("-----END ", label, "-----");
        let at = string_find(pem, begin, 0);
        if (at < 0) {
            None
        } else {
            let body = al_wrap((at + begin.len()));
            let stop = string_find(pem, finish, body);
            if (stop < 0) {
                None
            } else {
                base64_decode_loop((&pem[body..stop] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 0, 0, None, None)
            }
        }
    }

    /// Parse an unencrypted PEM private key: SEC 1 "EC PRIVATE KEY" (P-256) or PKCS #8 "PRIVATE KEY"
    /// (P-256, Ed25519 or seed-bearing ML-DSA). Returns (cons 'p256 d), (cons 'ed25519 seed) or
    /// (cons 'mldsa44/'mldsa65/'mldsa87 seed), or nil for anything else.
    pub fn pem_parse_ec_key(pem: String) -> Option<(Symbol, String)> {
        let sec1 = pem_block(pem, "EC PRIVATE KEY");
        if (!sec1.is_none()) {
            let d = parse_sec1_p256(sec1, 0, sec1.len(), None);
            if d.is_none() {
                None
            } else {
                cons(sym("p256"), d)
            }
        } else {
            let pk8 = pem_block(pem, "PRIVATE KEY");
            if pk8.is_none() {
                None
            } else {
                parse_pkcs8_key(pk8)
            }
        }
    }

    /// Decode a BasicConstraints extnValue given as a byte list, or nil when x509-parse-basic-constraints rejects it.
    // local
    fn x509_bc_probe(bytes: Vec<i64>, acc: Vec<String>) -> Option<X509Extensions> {
        if bytes.is_none() {
            let der = bytes_concat(reverse(acc));
            x509_parse_basic_constraints(der, 0, der.len(), x509_extension_defaults())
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
        let v6 = parse_ipv6_bytes("::ffff:127.0.0.1");
        if (!empty.is_none()) {
            if (!al_truthy(&(x509extensions_is_ca(empty)))) {
                if (x509extensions_path_len(empty) == -1) {
                    if (!ca.is_none()) {
                        if al_truthy(&(x509extensions_is_ca(ca))) {
                            if (x509extensions_path_len(ca) == -1) {
                                if (!ca0.is_none()) {
                                    if al_truthy(&(x509extensions_is_ca(ca0))) {
                                        if (x509extensions_path_len(ca0) == 0) {
                                            if (x509_bc_probe(vec![48, 2, 255, 255], None)).is_none() {
                                                if (x509_bc_probe(vec![48, 3, 1, 1, 1], None)).is_none() {
                                                    if (x509_bc_probe(vec![48, 4, 1, 2, 255, 255], None)).is_none() {
                                                        if (x509_bc_probe(vec![48, 5, 1, 1, 255, 255, 255], None)).is_none() {
                                                            if (x509_bc_probe(vec![48, 8, 1, 1, 255, 2, 1, 0, 5, 0], None)).is_none() {
                                                                if (x509_bc_probe(vec![48, 3, 4, 1, 0], None)).is_none() {
                                                                    if (!(al_truthy(&(hostname_dns_pattern_match("bank.com.", "*.com."))))) {
                                                                        if (!(al_truthy(&(hostname_dns_pattern_match("bank.com", "*.com"))))) {
                                                                            if (!(al_truthy(&(hostname_dns_pattern_match("a..com", "*..com"))))) {
                                                                                if (!(al_truthy(&(hostname_dns_pattern_match("a.b.com", "*.*.com"))))) {
                                                                                    if (!(al_truthy(&(hostname_dns_pattern_match("127.0.0.1.", "127.0.0.1."))))) {
                                                                                        if (!(al_truthy(&(hostname_dns_pattern_match("www.example.com..", "www.example.com"))))) {
                                                                                            if al_truthy(&(hostname_dns_pattern_match("www.example.com.", "www.example.com"))) {
                                                                                                if al_truthy(&(hostname_dns_pattern_match("a.example.com", "*.example.com."))) {
                                                                                                    if (!v6.is_none()) {
                                                                                                        if (v6 == parse_ipv6_bytes("0:0:0:0:0:ffff:7f00:1")) {
                                                                                                            if (!parse_ipv6_bytes("[::1.2.3.4]").is_none()) {
                                                                                                                if (parse_ipv6_bytes("[::1.2.3.4]") == parse_ipv6_bytes("::102:304")) {
                                                                                                                    if parse_ipv6_bytes("::ffff:127.0.0.256").is_none() {
                                                                                                                        if parse_ipv6_bytes("1:2:3:4:5:6:7:1.2.3.4").is_none() {
                                                                                                                            if parse_ipv6_bytes("::ffff:1.2.3.4:5").is_none() {
                                                                                                                                if parse_ipv6_bytes("1.2.3.4").is_none() {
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
    }

    /// Parse one ASN.1 DER TLV at buf[off..end), returning (list tag val-start val-end next-off) or nil.
    // local
    fn der_read_tlv(buf: String, off: i64, end: i64) -> Option<Vec<i64>> {
        if (al_wrap((off + 2)) > end) {
            None
        } else {
            let tag = al_at(buf, off);
            let l0 = al_at(buf, al_wrap((off + 1)));
            if (l0 < 128) {
                let vstart = al_wrap((off + 2));
                let vend = al_wrap((al_wrap((off + 2)) + l0));
                if (vend > end) {
                    None
                } else {
                    vec![tag, vstart, vend, vend]
                }
            } else if (l0 == 129) {
                if (al_wrap((off + 3)) > end) {
                    None
                } else {
                    let vlen = al_at(buf, al_wrap((off + 2)));
                    let vstart = al_wrap((off + 3));
                    let vend = al_wrap((vstart + vlen));
                    if ((vlen < 128) || (vend > end)) {
                        None
                    } else {
                        vec![tag, vstart, vend, vend]
                    }
                }
            } else if (l0 == 130) {
                if (al_wrap((off + 4)) > end) {
                    None
                } else {
                    let vlen = (al_wrap((al_at(buf, al_wrap((off + 2))) << 8)) | al_at(buf, al_wrap((off + 3))));
                    let vstart = al_wrap((off + 4));
                    let vend = al_wrap((vstart + vlen));
                    if ((vlen < 256) || (vend > end)) {
                        None
                    } else {
                        vec![tag, vstart, vend, vend]
                    }
                }
            } else {
                None
            }
        }
    }

    /// Skip n ASN.1 DER TLVs in buf[off..end), returning the next offset or -1 on malformed DER.
    // local
    fn der_skip_n(buf: String, off: i64, end: i64, n: i64) -> i64 {
        if (n <= 0) {
            off
        } else {
            let tlv = der_read_tlv(buf, off, end);
            if tlv.is_none() {
                -1
            } else {
                der_skip_n(buf, nth(3, tlv), end, al_wrap((n - 1)))
            }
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

    /// Parsed extension state accumulated while walking an Extensions sequence.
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

    /// Parsed certificate fields required by path and endpoint validation.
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

    /// Compare an OID value against its compact DER value octets.
    // local
    fn der_oid_equal(buf: String, tlv: Vec<i64>, value: String) -> bool {
        (
            (nth(0, tlv) == 6) &&
            ((&buf[nth(1, tlv)..nth(2, tlv)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == value)
        )
    }

    /// ML-DSA level (44, 65 or 87) of an AlgorithmIdentifier TLV holding exactly an id-ml-dsa-* OID with absent
    /// parameters, else 0.
    // local
    fn x509_mldsa_alg_level(buf: String, alg: Vec<i64>) -> i64 {
        let v = (&buf[nth(1, alg)..nth(2, alg)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (!(v.len() == 11)) {
            0
        } else if (v == (&pqc::mldsa_alg_id_der(44)[2..13] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) {
            44
        } else if (v == (&pqc::mldsa_alg_id_der(65)[2..13] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) {
            65
        } else if (v == (&pqc::mldsa_alg_id_der(87)[2..13] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) {
            87
        } else {
            0
        }
    }

    /// Map supported X.509 signature OIDs to internal names ('mldsa44/'mldsa65/'mldsa87 for pure ML-DSA).
    // local
    fn x509_signature_kind(buf: String, alg: Vec<i64>) -> Option<Symbol> {
        let oid = der_read_tlv(buf, nth(1, alg), nth(2, alg));
        let lvl = x509_mldsa_alg_level(buf, alg);
        if oid.is_none() {
            None
        } else {
            let v = (&buf[nth(1, oid)..nth(2, oid)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if (lvl > 0) {
                pqc::mldsa_kind(lvl)
            } else if (v == concat(bytes_byte(43), bytes_byte(101), bytes_byte(112))) {
                sym("ed25519")
            } else if (v == concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(206), bytes_byte(61), bytes_byte(4), bytes_byte(3), bytes_byte(2))) {
                sym("ecdsa-sha256")
            } else if (v == concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(134), bytes_byte(247), bytes_byte(13), bytes_byte(1), bytes_byte(1), bytes_byte(11))) {
                sym("rsa-sha256")
            } else if (v == concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(134), bytes_byte(247), bytes_byte(13), bytes_byte(1), bytes_byte(1), bytes_byte(10))) {
                sym("rsa-pss-sha256")
            } else {
                None
            }
        }
    }

    /// Read a small nonnegative DER INTEGER, rejecting values outside fixnum range.
    // local
    fn der_small_uint_loop(buf: String, off: i64, end: i64, v: i64) -> Option<i64> {
        if (off == end) {
            v
        } else if (v > 4503599627370495) {
            None
        } else {
            der_small_uint_loop(buf, al_wrap((off + 1)), end, al_wrap((al_wrap((v * 256)) + al_at(buf, off))))
        }
    }

    /// Decode one canonical DER INTEGER used for exponents and path lengths.
    // local
    fn der_unsigned_value(buf: String, tlv: Vec<i64>) -> Option<i64> {
        let start = nth(1, tlv);
        let end = nth(2, tlv);
        let n = al_wrap((end - start));
        if ((!(nth(0, tlv) == 2)) ||
            (n == 0) ||
            (!((al_at(buf, start) & 128) == 0)) ||
            ((n > 1) && (al_at(buf, start) == 0) && ((al_at(buf, al_wrap((start + 1))) & 128) == 0))) {
            None
        } else {
            der_small_uint_loop(buf, start, end, 0)
        }
    }

    /// Decode Ed25519, P-256, RSA or exact-length ML-DSA-44/65/87 SubjectPublicKeyInfo.
    // local
    fn x509_parse_spki(buf: String, spki: Vec<i64>) -> Option<X509PublicKey> {
        let alg = der_read_tlv(buf, nth(1, spki), nth(2, spki));
        let bits = (if alg.is_none() { None } else { der_read_tlv(buf, nth(3, alg), nth(2, spki)) });
        if (alg.is_none() ||
            bits.is_none() ||
            (!(nth(0, alg) == 48)) ||
            (!(nth(0, bits) == 3)) ||
            (nth(2, bits) <= nth(1, bits)) ||
            (!(al_at(buf, nth(1, bits)) == 0)) ||
            (!(nth(3, bits) == nth(2, spki)))) {
            None
        } else {
            let oid = der_read_tlv(buf, nth(1, alg), nth(2, alg));
            let key = (&buf[al_wrap((nth(1, bits) + 1))..nth(2, bits)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let lvl = x509_mldsa_alg_level(buf, alg);
            if oid.is_none() {
                None
            } else {
                let ov = (&buf[nth(1, oid)..nth(2, oid)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if (lvl > 0) {
                    if (key.len() == pqc::mldsa_pk_len(lvl)) {
                        make_x509publickey(pqc::mldsa_kind(lvl), key, 0)
                    } else {
                        None
                    }
                } else if (ov == concat(bytes_byte(43), bytes_byte(101), bytes_byte(112))) {
                    if ((key.len() == 32) && (nth(3, oid) == nth(2, alg))) {
                        make_x509publickey(sym("ed25519"), key, 0)
                    } else {
                        None
                    }
                } else if (ov == concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(206), bytes_byte(61), bytes_byte(2), bytes_byte(1))) {
                    let curve = der_read_tlv(buf, nth(3, oid), nth(2, alg));
                    if ((!curve.is_none()) &&
                        al_truthy(&(der_oid_equal(buf, curve, concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(206), bytes_byte(61), bytes_byte(3), bytes_byte(1), bytes_byte(7))))) &&
                        (!p256_decode_public(key).is_none())) {
                        make_x509publickey(sym("p256"), key, 0)
                    } else {
                        None
                    }
                } else if (ov == concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(134), bytes_byte(247), bytes_byte(13), bytes_byte(1), bytes_byte(1), bytes_byte(1))) {
                    x509_parse_rsa_key(key)
                } else {
                    None
                }
            }
        }
    }

    /// Decode the RSAPublicKey SEQUENCE nested in an RSA SPKI bit string.
    // local
    fn x509_parse_rsa_key(wire: String) -> Option<X509PublicKey> {
        let seq = der_read_tlv(wire, 0, wire.len());
        if (seq.is_none() || (!(nth(0, seq) == 48)) || (!(nth(3, seq) == wire.len()))) {
            None
        } else {
            let nt = der_read_tlv(wire, nth(1, seq), nth(2, seq));
            let et = (if nt.is_none() { None } else { der_read_tlv(wire, nth(3, nt), nth(2, seq)) });
            if (nt.is_none() || et.is_none() || (!(nth(3, et) == nth(2, seq)))) {
                None
            } else {
                let e = der_unsigned_value(wire, et);
                let n_start = nth(1, nt);
                let n_start_2 = if ((nth(2, nt) > n_start) && (al_at(wire, n_start) == 0)) {
                    al_wrap((n_start + 1))
                } else {
                    n_start
                };
                let n_len = al_wrap((nth(2, nt) - n_start_2));
                if (e.is_none() ||
                    (!(nth(0, nt) == 2)) ||
                    (n_len < 256) ||
                    (n_len > 512) ||
                    (al_wrap((nth(2, nt) - nth(1, nt))) <= 1) ||
                    (!(al_at(wire, nth(1, nt)) == 0)) ||
                    (!((al_at(wire, n_start_2) & 128) == 128)) ||
                    ((al_at(wire, al_wrap((nth(1, nt) + 1))) & 128) == 0) ||
                    (e <= 1) ||
                    ((e & 1) == 0)) {
                    None
                } else {
                    make_x509publickey(
                        sym("rsa"),
                        (&wire[n_start_2..nth(2, nt)] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        e
                    )
                }
            }
        }
    }

    /// Parse two decimal digits at a fixed offset, returning -1 on malformed input.
    // local
    fn decimal_2(s: String, off: i64) -> i64 {
        if ((al_wrap((off + 2)) > s.len()) ||
            (al_at(s, off) < 48) ||
            (al_at(s, off) > 57) ||
            (al_at(s, al_wrap((off + 1))) < 48) ||
            (al_at(s, al_wrap((off + 1))) > 57)) {
            -1
        } else {
            al_wrap((al_wrap((al_wrap((al_at(s, off) - 48)) * 10)) + al_wrap((al_at(s, al_wrap((off + 1))) - 48))))
        }
    }

    /// Gregorian leap-year predicate.
    // local
    fn leap_year(year: i64) -> bool {
        ((al_mod(year, 400) == 0) || ((!(al_mod(year, 100) == 0)) && (al_mod(year, 4) == 0)))
    }

    /// Count complete days before a year from the Unix epoch.
    // local
    fn days_before_year(year: i64, cur: i64, days: i64) -> i64 {
        if (cur >= year) {
            days
        } else {
            days_before_year(year, al_wrap((cur + 1)), al_wrap((days + (if al_truthy(&(leap_year(cur))) { 366 } else { 365 }))))
        }
    }

    /// Days in one Gregorian month.
    // local
    fn month_days(year: i64, month: i64) -> i64 {
        if ((month == 1) ||
            (month == 3) ||
            (month == 5) ||
            (month == 7) ||
            (month == 8) ||
            (month == 10) ||
            (month == 12)) {
            31
        } else if (month == 2) {
            if al_truthy(&(leap_year(year))) {
                29
            } else {
                28
            }
        } else {
            30
        }
    }

    /// Count complete days before a month.
    // local
    fn days_before_month(year: i64, month: i64, cur: i64, days: i64) -> i64 {
        if (cur >= month) {
            days
        } else {
            days_before_month(year, month, al_wrap((cur + 1)), al_wrap((days + month_days(year, cur))))
        }
    }

    /// Convert a validated UTC calendar tuple to Unix seconds.
    // local
    fn calendar_to_epoch(year: i64, month: i64, day: i64, hour: i64, minute: i64, second: i64) -> i64 {
        if ((year < 1970) ||
            (year > 9999) ||
            (month < 1) ||
            (month > 12) ||
            (day < 1) ||
            (day > month_days(year, month)) ||
            (hour < 0) ||
            (hour > 23) ||
            (minute < 0) ||
            (minute > 59) ||
            (second < 0) ||
            (second > 59)) {
            -1
        } else {
            al_wrap((al_wrap((al_wrap((days_before_year(year, 1970, 0) + al_wrap((days_before_month(year, month, 1, 0) + al_wrap((day - 1)))))) * 86400)) + al_wrap((al_wrap((hour * 3600)) + al_wrap((al_wrap((minute * 60)) + second))))))
        }
    }

    /// Decode canonical Zulu UTCTime or GeneralizedTime to Unix seconds, rejecting non-digit years.
    // local
    fn x509_time(buf: String, tlv: Vec<i64>) -> i64 {
        let s = (&buf[nth(1, tlv)..nth(2, tlv)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let tag = nth(0, tlv);
        let general = (tag == 24);
        let want = (if al_truthy(&(general)) { 15 } else { 13 });
        if ((!(al_truthy(&(general)) || (tag == 23))) ||
            (!(s.len() == want)) ||
            (!(al_at(s, al_wrap((want - 1))) == 90))) {
            -1
        } else {
            let yy = decimal_2(s, 0);
            let ylo = (if al_truthy(&(general)) { decimal_2(s, 2) } else { 0 });
            if ((yy < 0) || (ylo < 0)) {
                -1
            } else {
                let year = (if al_truthy(&(general)) { al_wrap((al_wrap((yy * 100)) + ylo)) } else { (if (yy >= 50) { al_wrap((1900 + yy)) } else { al_wrap((2000 + yy)) }) });
                let off = (if al_truthy(&(general)) { 4 } else { 2 });
                calendar_to_epoch(year, decimal_2(s, off), decimal_2(s, al_wrap((off + 2))), decimal_2(s, al_wrap((off + 4))), decimal_2(s, al_wrap((off + 6))), decimal_2(s, al_wrap((off + 8))))
            }
        }
    }

    /// Extract the first commonName value from a Name.
    // local
    fn x509_name_cn(buf: String, name: Vec<i64>, off: i64) -> String {
        if (off >= nth(2, name)) {
            ""
        } else {
            let setv = der_read_tlv(buf, off, nth(2, name));
            if (setv.is_none() || (!(nth(0, setv) == 49))) {
                ""
            } else {
                let seq = der_read_tlv(buf, nth(1, setv), nth(2, setv));
                if (seq.is_none() || (!(nth(0, seq) == 48))) {
                    x509_name_cn(buf, name, nth(3, setv))
                } else {
                    let oid = der_read_tlv(buf, nth(1, seq), nth(2, seq));
                    let val = (if oid.is_none() { None } else { der_read_tlv(buf, nth(3, oid), nth(2, seq)) });
                    if ((!oid.is_none()) &&
                        (!val.is_none()) &&
                        al_truthy(&(der_oid_equal(buf, oid, concat(bytes_byte(85), bytes_byte(4), bytes_byte(3)))))) {
                        (&buf[nth(1, val)..nth(2, val)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    } else {
                        x509_name_cn(buf, name, nth(3, setv))
                    }
                }
            }
        }
    }

    /// Default extension state: DNS/IP SANs, SAN-presence, CA, pathLen, KU, keyCertSign, digitalSignature,
    /// EKU serverAuth and EKU clientAuth (an absent EKU permits every purpose).
    // local
    fn x509_extension_defaults() -> X509Extensions {
        make_x509extensions(None, None, None, None, -1, None, None, None, true, true)
    }

    /// Decode dNSName and IPv4/IPv6 iPAddress GeneralNames into typed lists, or nil on malformed SAN DER.
    // local
    fn x509_san_loop(buf: String, off: i64, end: i64, dns_acc: Vec<String>, ip_acc: Vec<String>) -> Option<(Vec<String>, Vec<String>)> {
        if (off == end) {
            cons(reverse(dns_acc), reverse(ip_acc))
        } else {
            let name = der_read_tlv(buf, off, end);
            if name.is_none() {
                None
            } else if (nth(0, name) == 130) {
                x509_san_loop(buf, nth(3, name), end, cons(
                    (&buf[nth(1, name)..nth(2, name)] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    dns_acc
                ), ip_acc)
            } else if (nth(0, name) == 135) {
                let n = al_wrap((nth(2, name) - nth(1, name)));
                if (n == 4) {
                    x509_san_loop(buf, nth(3, name), end, dns_acc, cons(
                        concat((al_at(buf, nth(1, name))).to_string(), ".", (al_at(buf, al_wrap((nth(1, name) + 1)))).to_string(), ".", (al_at(buf, al_wrap((nth(1, name) + 2)))).to_string(), ".", (al_at(buf, al_wrap((nth(1, name) + 3)))).to_string()),
                        ip_acc
                    ))
                } else if (n == 16) {
                    x509_san_loop(buf, nth(3, name), end, dns_acc, cons(
                        format_ipv6_hex((&buf[nth(1, name)..nth(2, name)] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, None),
                        ip_acc
                    ))
                } else {
                    None
                }
            } else {
                x509_san_loop(buf, nth(3, name), end, dns_acc, ip_acc)
            }
        }
    }

    /// Validate X.690 DER OID value octets: non-empty, terminated, no leading 0x80 subidentifier padding.
    // local
    fn der_oid_valid_loop(buf: String, off: i64, end: i64, at_start: bool) -> bool {
        if (off >= end) {
            at_start
        } else {
            let b = al_at(buf, off);
            if (al_truthy(&(at_start)) && (b == 128)) {
                None
            } else if (b >= 128) {
                der_oid_valid_loop(buf, al_wrap((off + 1)), end, None)
            } else {
                der_oid_valid_loop(buf, al_wrap((off + 1)), end, true)
            }
        }
    }

    /// Validate all EKU OID TLVs in a SEQUENCE and return (cons has-server-auth has-client-auth), where
    /// anyExtendedKeyUsage grants both, or nil on malformed DER.
    // local
    fn x509_eku_walk(buf: String, off: i64, end: i64, server: bool, client: bool) -> Option<(bool, bool)> {
        if (off >= end) {
            cons(server, client)
        } else {
            let tlv = der_read_tlv(buf, off, end);
            if (tlv.is_none() ||
                (!(nth(0, tlv) == 6)) ||
                (nth(1, tlv) >= nth(2, tlv)) ||
                (!(al_truthy(&(der_oid_valid_loop(buf, nth(1, tlv), nth(2, tlv), true)))))) {
                None
            } else {
                let ov = (&buf[nth(1, tlv)..nth(2, tlv)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let kp = concat(bytes_byte(43), bytes_byte(6), bytes_byte(1), bytes_byte(5), bytes_byte(5), bytes_byte(7), bytes_byte(3));
                let any = (ov == concat(bytes_byte(85), bytes_byte(29), bytes_byte(37), bytes_byte(0)));
                x509_eku_walk(buf, nth(3, tlv), end, if al_truthy(&(server)) {
                    server
                } else {
                    (if al_truthy(&(any)) { any } else { (ov == concat(kp, bytes_byte(1))) })
                }, if al_truthy(&(client)) {
                    client
                } else {
                    (if al_truthy(&(any)) { any } else { (ov == concat(kp, bytes_byte(2))) })
                })
            }
        }
    }

    /// Apply one recognized X.509 extension to the path-validation state.
    // local
    fn x509_apply_extension(buf: String, ext: Vec<i64>, state: X509Extensions) -> Option<X509Extensions> {
        let oid = der_read_tlv(buf, nth(1, ext), nth(2, ext));
        let next0 = (if oid.is_none() { None } else { der_read_tlv(buf, nth(3, oid), nth(2, ext)) });
        let critical = ((!next0.is_none()) && (nth(0, next0) == 1));
        let value = (if al_truthy(&(critical)) { der_read_tlv(buf, nth(3, next0), nth(2, ext)) } else { next0 });
        if (oid.is_none() ||
            value.is_none() ||
            (!(nth(0, value) == 4)) ||
            (!(nth(3, value) == nth(2, ext)))) {
            None
        } else {
            let ov = (&buf[nth(1, oid)..nth(2, oid)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let inner_start = nth(1, value);
            let inner_end = nth(2, value);
            if (ov == concat(bytes_byte(85), bytes_byte(29), bytes_byte(17))) {
                let seq = der_read_tlv(buf, inner_start, inner_end);
                if (seq.is_none() || (!(nth(0, seq) == 48)) || (!(nth(3, seq) == inner_end))) {
                    None
                } else {
                    let parsed = x509_san_loop(buf, nth(1, seq), nth(2, seq), None, None);
                    if parsed.is_none() {
                        None
                    } else {
                        make_x509extensions(
                            head(parsed),
                            tail(parsed),
                            true,
                            x509extensions_is_ca(state),
                            x509extensions_path_len(state),
                            x509extensions_key_usage_present(state),
                            x509extensions_key_cert_sign(state),
                            x509extensions_digital_signature(state),
                            x509extensions_eku_server_auth(state),
                            x509extensions_eku_client_auth(state)
                        )
                    }
                }
            } else if (ov == concat(bytes_byte(85), bytes_byte(29), bytes_byte(19))) {
                x509_parse_basic_constraints(buf, inner_start, inner_end, state)
            } else if (ov == concat(bytes_byte(85), bytes_byte(29), bytes_byte(30))) {
                None
            } else if (ov == concat(bytes_byte(85), bytes_byte(29), bytes_byte(15))) {
                let bits = der_read_tlv(buf, inner_start, inner_end);
                if (bits.is_none() ||
                    (!(nth(0, bits) == 3)) ||
                    (!(nth(3, bits) == inner_end)) ||
                    (al_wrap((nth(2, bits) - nth(1, bits))) < 2)) {
                    None
                } else {
                    let unused = al_at(buf, nth(1, bits));
                    let last = al_at(buf, al_wrap((nth(2, bits) - 1)));
                    let b0 = al_at(buf, al_wrap((nth(1, bits) + 1)));
                    if ((unused > 7) ||
                        (!((last & al_wrap((al_wrap((1 << (unused & 63))) - 1))) == 0)) ||
                        ((last & al_wrap((1 << (unused & 63)))) == 0)) {
                        None
                    } else {
                        make_x509extensions(
                            x509extensions_san_dns_names(state),
                            x509extensions_san_ip_names(state),
                            x509extensions_san_present(state),
                            x509extensions_is_ca(state),
                            x509extensions_path_len(state),
                            true,
                            (!((b0 & 4) == 0)),
                            (!((b0 & 128) == 0)),
                            x509extensions_eku_server_auth(state),
                            x509extensions_eku_client_auth(state)
                        )
                    }
                }
            } else if (ov == concat(bytes_byte(85), bytes_byte(29), bytes_byte(37))) {
                let seq = der_read_tlv(buf, inner_start, inner_end);
                if (seq.is_none() ||
                    (!(nth(0, seq) == 48)) ||
                    (!(nth(3, seq) == inner_end)) ||
                    (nth(1, seq) >= nth(2, seq))) {
                    None
                } else {
                    let ek = x509_eku_walk(buf, nth(1, seq), nth(2, seq), None, None);
                    if ek.is_none() {
                        None
                    } else {
                        make_x509extensions(
                            x509extensions_san_dns_names(state),
                            x509extensions_san_ip_names(state),
                            x509extensions_san_present(state),
                            x509extensions_is_ca(state),
                            x509extensions_path_len(state),
                            x509extensions_key_usage_present(state),
                            x509extensions_key_cert_sign(state),
                            x509extensions_digital_signature(state),
                            head(ek),
                            tail(ek)
                        )
                    }
                }
            } else if al_truthy(&(critical)) {
                None
            } else {
                state
            }
        }
    }

    /// Decode BasicConstraints strictly: the SEQUENCE holds an optional cA BOOLEAN (exactly one 0x00 or 0xFF octet)
    /// and then an optional canonical pathLenConstraint INTEGER, nothing else; any other or trailing content is nil.
    // local
    fn x509_parse_basic_constraints(buf: String, start: i64, end: i64, state: X509Extensions) -> Option<X509Extensions> {
        let seq = der_read_tlv(buf, start, end);
        if (seq.is_none() || (!(nth(0, seq) == 48)) || (!(nth(3, seq) == end))) {
            None
        } else {
            let cend = nth(2, seq);
            let first = (if (nth(1, seq) == cend) { None } else { der_read_tlv(buf, nth(1, seq), cend) });
            let bool_p = ((!first.is_none()) && (nth(0, first) == 1));
            let bval = if (al_truthy(&(bool_p)) && (al_wrap((nth(2, first) - nth(1, first))) == 1)) {
                al_at(buf, nth(1, first))
            } else {
                -1
            };
            let poff = (if al_truthy(&(bool_p)) { nth(3, first) } else { nth(1, seq) });
            let pt = (if (poff == cend) { None } else { der_read_tlv(buf, poff, cend) });
            let pv = (if pt.is_none() { -1 } else { der_unsigned_value(buf, pt) });
            if ((first.is_none() && (!(nth(1, seq) == cend))) ||
                (al_truthy(&(bool_p)) && (!(bval == 0)) && (!(bval == 255))) ||
                (pt.is_none() && (!(poff == cend))) ||
                ((!pt.is_none()) && (pv.is_none() || (!(nth(3, pt) == cend))))) {
                None
            } else {
                make_x509extensions(
                    x509extensions_san_dns_names(state),
                    x509extensions_san_ip_names(state),
                    x509extensions_san_present(state),
                    (bval == 255),
                    (if pt.is_none() { -1 } else { (pv as i64) }),
                    x509extensions_key_usage_present(state),
                    x509extensions_key_cert_sign(state),
                    x509extensions_digital_signature(state),
                    x509extensions_eku_server_auth(state),
                    x509extensions_eku_client_auth(state)
                )
            }
        }
    }

    /// Walk the Extensions SEQUENCE and reject duplicates.
    // local
    fn x509_extensions_loop(buf: String, off: i64, end: i64, seen: HashMap<String, bool>, state: X509Extensions) -> Option<X509Extensions> {
        if (off == end) {
            state
        } else {
            let ext = der_read_tlv(buf, off, end);
            if (ext.is_none() || (!(nth(0, ext) == 48))) {
                None
            } else {
                let oid = der_read_tlv(buf, nth(1, ext), nth(2, ext));
                if oid.is_none() {
                    None
                } else {
                    let ov = (&buf[nth(1, oid)..nth(2, oid)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                    if seen.contains_key(ov) {
                        None
                    } else {
                        let next = x509_apply_extension(buf, ext, state);
                        if next.is_none() {
                            None
                        } else {
                            x509_extensions_loop(buf, nth(3, ext), end, map_put(seen, ov, true), next)
                        }
                    }
                }
            }
        }
    }

    /// Decode the optional v3 Extensions wrapper.
    // local
    fn x509_parse_extensions(buf: String, off: i64, end: i64) -> Option<X509Extensions> {
        if (off == end) {
            x509_extension_defaults()
        } else {
            let wrap = der_read_tlv(buf, off, end);
            if (wrap.is_none() || (!(nth(0, wrap) == 163)) || (!(nth(3, wrap) == end))) {
                None
            } else {
                let seq = der_read_tlv(buf, nth(1, wrap), nth(2, wrap));
                if (seq.is_none() || (!(nth(0, seq) == 48)) || (!(nth(3, seq) == nth(2, wrap)))) {
                    None
                } else {
                    x509_extensions_loop(buf, nth(1, seq), nth(2, seq), HashMap::new(), x509_extension_defaults())
                }
            }
        }
    }

    /// Parse the X.509 fields needed for TLS authentication and path validation.
    // local
    fn x509_parse_certificate(der: String) -> Option<X509Certificate> {
        let cert = der_read_tlv(der, 0, der.len());
        if (cert.is_none() || (!(nth(0, cert) == 48)) || (!(nth(3, cert) == der.len()))) {
            None
        } else {
            let tbs = der_read_tlv(der, nth(1, cert), nth(2, cert));
            let outer_alg = (if tbs.is_none() { None } else { der_read_tlv(der, nth(3, tbs), nth(2, cert)) });
            let sigbits = (if outer_alg.is_none() { None } else { der_read_tlv(der, nth(3, outer_alg), nth(2, cert)) });
            if (tbs.is_none() ||
                outer_alg.is_none() ||
                sigbits.is_none() ||
                (!(nth(0, tbs) == 48)) ||
                (!(nth(0, outer_alg) == 48)) ||
                (!(nth(0, sigbits) == 3)) ||
                (nth(2, sigbits) <= nth(1, sigbits)) ||
                (!(nth(3, sigbits) == nth(2, cert))) ||
                (!(al_at(der, nth(1, sigbits)) == 0))) {
                None
            } else {
                let first = der_read_tlv(der, nth(1, tbs), nth(2, tbs));
                let base = (if ((!first.is_none()) && (nth(0, first) == 160)) { nth(3, first) } else { nth(1, tbs) });
                let serial = der_read_tlv(der, base, nth(2, tbs));
                let inner_alg = (if serial.is_none() { None } else { der_read_tlv(der, nth(3, serial), nth(2, tbs)) });
                let issuer = (if inner_alg.is_none() { None } else { der_read_tlv(der, nth(3, inner_alg), nth(2, tbs)) });
                let validity = (if issuer.is_none() { None } else { der_read_tlv(der, nth(3, issuer), nth(2, tbs)) });
                let subject = (if validity.is_none() { None } else { der_read_tlv(der, nth(3, validity), nth(2, tbs)) });
                let spki = (if subject.is_none() { None } else { der_read_tlv(der, nth(3, subject), nth(2, tbs)) });
                if (serial.is_none() ||
                    inner_alg.is_none() ||
                    issuer.is_none() ||
                    validity.is_none() ||
                    subject.is_none() ||
                    spki.is_none() ||
                    (!(nth(0, issuer) == 48)) ||
                    (!(nth(0, validity) == 48)) ||
                    (!(nth(0, subject) == 48)) ||
                    (!(nth(0, spki) == 48)) ||
                    (!((&der[nth(3, serial)..nth(3, inner_alg)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == (&der[nth(3, tbs)..nth(3, outer_alg)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))) {
                    None
                } else {
                    let nb = der_read_tlv(der, nth(1, validity), nth(2, validity));
                    let na = (if nb.is_none() { None } else { der_read_tlv(der, nth(3, nb), nth(2, validity)) });
                    let key = x509_parse_spki(der, spki);
                    let ext = x509_parse_extensions(der, nth(3, spki), nth(2, tbs));
                    let kind = x509_signature_kind(der, outer_alg);
                    let nb_sec = (if nb.is_none() { -1 } else { x509_time(der, nb) });
                    let na_sec = (if na.is_none() { -1 } else { x509_time(der, na) });
                    if (nb.is_none() ||
                        na.is_none() ||
                        key.is_none() ||
                        ext.is_none() ||
                        kind.is_none() ||
                        (nb_sec < 0) ||
                        (na_sec < 0) ||
                        (nb_sec > na_sec) ||
                        (!(nth(3, na) == nth(2, validity)))) {
                        None
                    } else {
                        make_x509certificate(
                            der,
                            (&der[nth(1, cert)..nth(3, tbs)] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            kind,
                            (&der[al_wrap((nth(1, sigbits) + 1))..nth(2, sigbits)] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            (&der[nth(3, inner_alg)..nth(3, issuer)] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            (&der[nth(3, validity)..nth(3, subject)] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                            nb_sec,
                            na_sec,
                            x509_name_cn(der, subject, nth(1, subject)),
                            x509extensions_san_dns_names(ext),
                            x509extensions_san_ip_names(ext),
                            x509extensions_san_present(ext),
                            x509extensions_is_ca(ext),
                            x509extensions_path_len(ext),
                            x509extensions_key_usage_present(ext),
                            x509extensions_key_cert_sign(ext),
                            x509extensions_digital_signature(ext),
                            x509extensions_eku_server_auth(ext),
                            key,
                            x509extensions_eku_client_auth(ext)
                        )
                    }
                }
            }
        }
    }

    /// Extract Ed25519 32-byte public key structurally from X.509 Certificate -> TBSCertificate -> SubjectPublicKeyInfo.
    pub fn tls_extract_cert_ed25519_pub(cert_der: String) -> Option<String> {
        let n = cert_der.len();
        let c_tlv = der_read_tlv(cert_der, 0, n);
        if (c_tlv.is_none() || (!(nth(0, c_tlv) == 48)) || (!(nth(3, c_tlv) == n))) {
            None
        } else {
            let tbs = der_read_tlv(cert_der, nth(1, c_tlv), nth(2, c_tlv));
            if (tbs.is_none() || (!(nth(0, tbs) == 48))) {
                None
            } else {
                let tstart = nth(1, tbs);
                let tend = nth(2, tbs);
                let first = der_read_tlv(cert_der, tstart, tend);
                if first.is_none() {
                    None
                } else {
                    let after_ver = (if (nth(0, first) == 160) { nth(3, first) } else { tstart });
                    let spki_off = der_skip_n(cert_der, after_ver, tend, 5);
                    if (spki_off < 0) {
                        None
                    } else {
                        let spki = der_read_tlv(cert_der, spki_off, tend);
                        if (spki.is_none() || (!(nth(0, spki) == 48))) {
                            None
                        } else {
                            let alg = der_read_tlv(cert_der, nth(1, spki), nth(2, spki));
                            let bs = (if alg.is_none() { None } else { der_read_tlv(cert_der, nth(3, alg), nth(2, spki)) });
                            if (alg.is_none() || (!(nth(0, alg) == 48)) || bs.is_none() || (!(nth(0, bs) == 3))) {
                                None
                            } else {
                                let oid_tlv = der_read_tlv(cert_der, nth(1, alg), nth(2, alg));
                                let bs_start = nth(1, bs);
                                let bs_end = nth(2, bs);
                                if (oid_tlv.is_none() ||
                                    (!(nth(0, oid_tlv) == 6)) ||
                                    (!(nth(3, oid_tlv) == nth(2, alg))) ||
                                    (!(nth(3, bs) == nth(2, spki))) ||
                                    (!((&cert_der[nth(1, oid_tlv)..nth(2, oid_tlv)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == bytes_concat(vec![bytes_byte(43), bytes_byte(101), bytes_byte(112)]))) ||
                                    (!(al_wrap((bs_end - bs_start)) == 33)) ||
                                    (!(al_at(cert_der, bs_start) == 0))) {
                                    None
                                } else {
                                    (&cert_der[al_wrap((bs_start + 1))..bs_end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Public helper returning the 32-byte Ed25519 SPKI public key from an X.509 DER certificate (or nil).
    pub fn x509_cert_pubkey(cert_der: String) -> Option<String> {
        tls_extract_cert_ed25519_pub(cert_der)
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

    /// Obtain current Unix epoch seconds: combines /proc/stat btime + /proc/uptime and refines with
    /// /sys/class/rtc/rtc0/since_epoch when present and within [-1, +3]s (eliminating floor(btime)+floor(uptime)
    /// 0..1.99s truncation lag and preventing a +2s->+3s boundary flap back to proc-now, while still rejecting
    /// unsynced or local-time hardware RTCs).
    // !caps: !fs-ro
    pub fn x509_now_seconds() -> i64 {
        let stat = read_file("/proc/stat");
        let at = string_find(stat, "btime ", 0);
        let uptime = read_file("/proc/uptime");
        let proc_now = if (at < 0) {
            -1
        } else {
            al_wrap((decimal_at(stat, al_wrap((at + 6)), 0) + decimal_at(uptime, 0, 0)))
        };
        if ((proc_now < 0) || sys_stat("/sys/class/rtc/rtc0/since_epoch").is_none()) {
            proc_now
        } else {
            let rtc_s = read_file("/sys/class/rtc/rtc0/since_epoch");
            if ((rtc_s.len() > 0) && (al_at(rtc_s, 0) >= 48) && (al_at(rtc_s, 0) <= 57)) {
                let rtc = decimal_at(rtc_s, 0, 0);
                let diff = al_wrap((rtc - proc_now));
                if ((diff >= -1) && (diff <= 3)) {
                    rtc
                } else {
                    proc_now
                }
            } else {
                proc_now
            }
        }
    }

    /// Whole seconds the true time may exceed x509-now-seconds: that clock is floor(btime) + floor(uptime), trailing
    /// true time by under 2 s, so a certificate whose notBefore is the next second may already be valid.
    // local
    fn x509_clock_slack() -> i64 {
        1
    }

    /// Return t if cert's validity period can contain the true time, which lies in [now, now + 2) seconds: a
    /// certificate issued within the last 2 s is never read as not yet valid (notAfter keeps the lower bound).
    pub fn x509_time_valid(cert: X509Certificate, now: i64) -> bool {
        (
            (al_wrap((now + x509_clock_slack())) >= x509certificate_not_before(cert)) &&
            (now <= x509certificate_not_after(cert))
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

