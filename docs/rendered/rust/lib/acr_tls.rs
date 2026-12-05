// [Alien pure view (rust) | 421 fns, 12 structs | 63 effectful]
// effects: spawn=3
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls {
    // export: tlsconnection, acr-tls-self-check, x25519-scalarmult, x25519-base, chacha20-block, chacha20-encrypt, poly1305-mac, aead-encrypt, aead-decrypt, aes128-gcm-encrypt, aes128-gcm-decrypt, hkdf-extract, hkdf-expand, hkdf-expand-label, derive-secret, ed25519-sign, ed25519-verify, sha512, ecdsa-p256-verify, ecdsa-p256-sign, ecdsa-p256-public-key, rsa-pss-sha256-verify, rsa-pkcs1-sha256-verify, acr-tls-hostname-match, acr-tls-parse-pem, acr-tls-load-system-ca, acr-tls-parse-ec-key, acr-tls-self-signed-cert, acr-tls-cert-pubkey, acr-tls-connect, acr-tls-connect-pinned, acr-tls-connect-ca, acr-tls-connect-opts, acr-tls-accept, acr-tls-accept-opts, acr-tls-accept-fd, acr-tls-read, acr-tls-write, acr-tls-close, tlsservercfg, acr-tls-server-cfg-opts, acr-tls-accept-fd-opts, acr-tls-key-update, acr-tls-update-owed, acr-tls-cipher, acr-tls-alpn, acr-tls-peer-cert, acr-https-start, acr-https-port, acr-https-stop, acr-https-get, acr-https-get-pinned, acr-https-get-ca, acr-https-request, acr-https-request-pinned, acr-https-request-ca

    use acr_net::*;

    /// Accumulate differences in four lanes where possible; the trip count depends only on length.
    // local
    fn bytes_ct_eq_loop(a: String, b: String, i: i64, n: i64, diff: i64) -> bool {
        if (i >= n) {
            (diff == 0)
        } else if (al_wrap((i + 4)) <= n) {
            bytes_ct_eq_loop(a, b, al_wrap((i + 4)), n, (diff | (bytes_u32_at(a, i) ^ bytes_u32_at(b, i))))
        } else {
            bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))
        }
    }

    /// Constant-time byte-string equality comparison for MAC/Finished verification.
    // local
    fn bytes_ct_eq(a: String, b: String) -> bool {
        let na = a.len();
        let nb = b.len();
        if (!(na == nb)) {
            None
        } else {
            bytes_ct_eq_loop(a, b, 0, na, 0)
        }
    }

    /// Format a decimal length or HTTP status on the wire.
    // local
    fn number_to_string(n: i64) -> String {
        n.to_string()
    }

    /// Lowercase one ASCII byte while leaving nonletters unchanged.
    // local
    fn ascii_lower_byte(c: i64) -> i64 {
        if ((c >= 65) && (c <= 90)) {
            al_wrap((c + 32))
        } else {
            c
        }
    }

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
            let left = (if al_truthy(left_ok) { None } else { parse_ipv6_groups(s, 0, dpos, None) });
            let right = (if al_truthy(right_ok) { None } else { parse_ipv6_groups(s, rstart, n, None) });
            if (((!al_truthy(left_ok)) && left.is_none()) || ((!al_truthy(right_ok)) && right.is_none())) {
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
    // local
    fn hostname_ip_literal(s: String) -> bool {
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
        if (al_truthy(dns_empty_label_p(host)) ||
            al_truthy(dns_empty_label_p(pattern)) ||
            (bytes_find_byte(host, 0, 0) >= 0) ||
            (bytes_find_byte(pattern, 0, 0) >= 0) ||
            (bytes_find_byte(host, 0, 42) >= 0) ||
            al_truthy(hostname_ip_literal(host)) ||
            al_truthy(hostname_ip_literal(pattern))) {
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
        if al_truthy(hostname_ip_literal(host)) {
            hostname_ip_pattern_match(host, pattern)
        } else {
            hostname_dns_pattern_match(host, pattern)
        }
    }

    /// Match an endpoint against typed SAN dNSName and iPAddress lists per RFC 6125 section 6.4.4.
    // local
    fn x509_endpoint_match(host: String, san_dns: Vec<String>, san_ips: Vec<String>, common_name: String, san_present: bool) -> bool {
        if al_truthy(hostname_ip_literal(host)) {
            hostname_ip_any_match(host, san_ips)
        } else if al_truthy(san_present) {
            hostname_dns_any_match(host, san_dns)
        } else {
            hostname_dns_pattern_match(host, common_name)
        }
    }

    /// Match a host against SAN identities, falling back to CN only when SAN is absent.
    pub fn acr_tls_hostname_match(host: String, san_names: Vec<String>, common_name: String, san_present: bool) -> bool {
        if al_truthy(hostname_ip_literal(host)) {
            (if al_truthy(san_present) { hostname_ip_any_match(host, san_names) } else { None })
        } else if al_truthy(san_present) {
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
                } else if ((v < 0) || al_truthy(padded)) {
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
    pub fn acr_tls_parse_pem(pem: String) -> Vec<String> {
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
    pub fn acr_tls_load_system_ca() -> String {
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

    /// Read a fresh Linux CSPRNG UUID; do not substitute a predictable fallback on failure.
    // local
    // !caps: !fs-ro
    fn random_uuid() -> String {
        let u = read_file("/proc/sys/kernel/random/uuid");
        if (u.len() == 37) {
            u
        } else {
            panic!("{}", "Could not read kernel random UUID");
        }
    }

    /// Hash independent kernel UUIDs so a 32-byte seed is not limited to one UUID's 122 random bits.
    // local
    // !caps: !fs-ro
    fn random32() -> String {
        sha256(concat(random_uuid(), random_uuid(), random_uuid()))
    }

    /// XOR equal-length byte strings from end to front to produce a forward byte list.
    // local
    fn bytes_xor_loop(a: String, b: String, i: i64, acc: Vec<String>) -> String {
        if (i < 0) {
            bytes_concat(acc)
        } else {
            bytes_xor_loop(a, b, al_wrap((i - 1)), cons(bytes_byte((al_at(a, i) ^ al_at(b, i))), acc))
        }
    }

    /// XOR equal-length byte strings for the per-record nonce.
    // local
    fn bytes_xor(a: String, b: String) -> String {
        bytes_xor_loop(a, b, al_wrap((a.len() - 1)), None)
    }

    /// Encode 16-bit big-endian.
    // local
    fn bytes_u16_be(v: i64) -> String {
        concat(bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255)))
    }

    /// Encode 24-bit big-endian.
    // local
    fn bytes_u24_be(v: i64) -> String {
        concat(bytes_byte(((v >> 16) & 255)), bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255)))
    }

    /// Serialize an unsigned 32-bit word without shifting BigInts.
    // local
    fn bytes_u32_be(v: i64) -> String {
        concat(bytes_byte((v >> 24)), bytes_byte((v >> 16)), bytes_byte((v >> 8)), bytes_byte(v))
    }

    /// Represent an unsigned 64-bit word as two independent fixnum lanes.
    pub struct Word64 {
        pub hi: i64,
        pub lo: i64,
    }

    pub fn make_word64(hi: i64, lo: i64) -> Word64 {
        Word64 { hi, lo }
    }

    /// Serialize the two lanes most-significant first, including values beyond the fixnum range.
    // local
    fn word64_be(v: Word64) -> String {
        concat(bytes_u32_be(word64_hi(v)), bytes_u32_be(word64_lo(v)))
    }

    /// Read 16-bit big-endian from string.
    // local
    fn u16_be_at(s: String, i: i64) -> i64 {
        (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))
    }

    /// Read 24-bit big-endian from string.
    // local
    fn u24_be_at(s: String, i: i64) -> i64 {
        (al_wrap((al_at(s, i) << 16)) | (al_wrap((al_at(s, al_wrap((i + 1))) << 8)) | al_at(s, al_wrap((i + 2)))))
    }

    /// Encode the exact integer written in decimal text as 32 little-endian bytes. Ed25519 scalar reduction uses exact
    /// local arithmetic and crosses function boundaries as decimal text or bytes (strict typing has no BigInt type).
    // local
    fn decimal_to_le32(dec: String) -> String {
        let number = (dec as i64);
        let radix = bigint("18446744073709551616");
        let hi = al_div(number, radix);
        let hi2 = al_div(hi, radix);
        concat(bytes_u64(al_mod(number, radix)), bytes_u64(al_mod(hi, radix)), bytes_u64(al_mod(hi2, radix)), bytes_u64(al_div(hi2, radix)))
    }

    /// Decode four exact little-endian words as decimal text, without introducing a fixnum guard on the value.
    // local
    fn le32_decimal(input: String) -> String {
        let radix = bigint("18446744073709551616");
        (bytes_u64_at(input, 0) + (radix * (bytes_u64_at(input, 8) + (radix * (bytes_u64_at(input, 16) + (radix * bytes_u64_at(input, 24))))))).to_string()
    }

    /// Mask a fixnum to the low 32 bits.
    // local
    fn u32(x: i64) -> i64 {
        (x & 4294967295)
    }

    /// Build the few zero padding bytes needed by HKDF, SHA-512 and AEAD.
    // local
    fn zero_bytes(n: i64) -> String {
        if (n <= 8) {
            (&bytes_u64(0)[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            concat(bytes_u64(0), zero_bytes(al_wrap((n - 8))))
        }
    }

    /// Fifteen radix-2^17 limbs span exactly 255 bits. 2^255 folds to 19 modulo p.
    pub type Field = [i64; 15];

    /// Reduce fifteen unreduced limb sums through three unrolled carry passes and materialize one Field vector.
    // local
    fn fp_reduce(v0: i64, v1: i64, v2: i64, v3: i64, v4: i64, v5: i64, v6: i64, v7: i64, v8: i64, v9: i64, v10: i64, v11: i64, v12: i64, v13: i64, v14: i64) -> Field {
        let c = (v0 >> 17);
        let v0_2 = (v0 & 131071);
        let v1_2 = al_wrap((v1 + c));
        let c_2 = (v1_2 >> 17);
        let v1_3 = (v1_2 & 131071);
        let v2_2 = al_wrap((v2 + c_2));
        let c_3 = (v2_2 >> 17);
        let v2_3 = (v2_2 & 131071);
        let v3_2 = al_wrap((v3 + c_3));
        let c_4 = (v3_2 >> 17);
        let v3_3 = (v3_2 & 131071);
        let v4_2 = al_wrap((v4 + c_4));
        let c_5 = (v4_2 >> 17);
        let v4_3 = (v4_2 & 131071);
        let v5_2 = al_wrap((v5 + c_5));
        let c_6 = (v5_2 >> 17);
        let v5_3 = (v5_2 & 131071);
        let v6_2 = al_wrap((v6 + c_6));
        let c_7 = (v6_2 >> 17);
        let v6_3 = (v6_2 & 131071);
        let v7_2 = al_wrap((v7 + c_7));
        let c_8 = (v7_2 >> 17);
        let v7_3 = (v7_2 & 131071);
        let v8_2 = al_wrap((v8 + c_8));
        let c_9 = (v8_2 >> 17);
        let v8_3 = (v8_2 & 131071);
        let v9_2 = al_wrap((v9 + c_9));
        let c_10 = (v9_2 >> 17);
        let v9_3 = (v9_2 & 131071);
        let v10_2 = al_wrap((v10 + c_10));
        let c_11 = (v10_2 >> 17);
        let v10_3 = (v10_2 & 131071);
        let v11_2 = al_wrap((v11 + c_11));
        let c_12 = (v11_2 >> 17);
        let v11_3 = (v11_2 & 131071);
        let v12_2 = al_wrap((v12 + c_12));
        let c_13 = (v12_2 >> 17);
        let v12_3 = (v12_2 & 131071);
        let v13_2 = al_wrap((v13 + c_13));
        let c_14 = (v13_2 >> 17);
        let v13_3 = (v13_2 & 131071);
        let v14_2 = al_wrap((v14 + c_14));
        let c_15 = (v14_2 >> 17);
        let v14_3 = (v14_2 & 131071);
        let v0_3 = al_wrap((v0_2 + al_wrap((c_15 * 19))));
        let c_16 = (v0_3 >> 17);
        let v0_4 = (v0_3 & 131071);
        let v1_4 = al_wrap((v1_3 + c_16));
        let c_17 = (v1_4 >> 17);
        let v1_5 = (v1_4 & 131071);
        let v2_4 = al_wrap((v2_3 + c_17));
        let c_18 = (v2_4 >> 17);
        let v2_5 = (v2_4 & 131071);
        let v3_4 = al_wrap((v3_3 + c_18));
        let c_19 = (v3_4 >> 17);
        let v3_5 = (v3_4 & 131071);
        let v4_4 = al_wrap((v4_3 + c_19));
        let c_20 = (v4_4 >> 17);
        let v4_5 = (v4_4 & 131071);
        let v5_4 = al_wrap((v5_3 + c_20));
        let c_21 = (v5_4 >> 17);
        let v5_5 = (v5_4 & 131071);
        let v6_4 = al_wrap((v6_3 + c_21));
        let c_22 = (v6_4 >> 17);
        let v6_5 = (v6_4 & 131071);
        let v7_4 = al_wrap((v7_3 + c_22));
        let c_23 = (v7_4 >> 17);
        let v7_5 = (v7_4 & 131071);
        let v8_4 = al_wrap((v8_3 + c_23));
        let c_24 = (v8_4 >> 17);
        let v8_5 = (v8_4 & 131071);
        let v9_4 = al_wrap((v9_3 + c_24));
        let c_25 = (v9_4 >> 17);
        let v9_5 = (v9_4 & 131071);
        let v10_4 = al_wrap((v10_3 + c_25));
        let c_26 = (v10_4 >> 17);
        let v10_5 = (v10_4 & 131071);
        let v11_4 = al_wrap((v11_3 + c_26));
        let c_27 = (v11_4 >> 17);
        let v11_5 = (v11_4 & 131071);
        let v12_4 = al_wrap((v12_3 + c_27));
        let c_28 = (v12_4 >> 17);
        let v12_5 = (v12_4 & 131071);
        let v13_4 = al_wrap((v13_3 + c_28));
        let c_29 = (v13_4 >> 17);
        let v13_5 = (v13_4 & 131071);
        let v14_4 = al_wrap((v14_3 + c_29));
        let c_30 = (v14_4 >> 17);
        let v14_5 = (v14_4 & 131071);
        let v0_5 = al_wrap((v0_4 + al_wrap((c_30 * 19))));
        let c_31 = (v0_5 >> 17);
        let v0_6 = (v0_5 & 131071);
        let v1_6 = al_wrap((v1_5 + c_31));
        let c_32 = (v1_6 >> 17);
        let v1_7 = (v1_6 & 131071);
        let v2_6 = al_wrap((v2_5 + c_32));
        let c_33 = (v2_6 >> 17);
        let v2_7 = (v2_6 & 131071);
        let v3_6 = al_wrap((v3_5 + c_33));
        let c_34 = (v3_6 >> 17);
        let v3_7 = (v3_6 & 131071);
        let v4_6 = al_wrap((v4_5 + c_34));
        let c_35 = (v4_6 >> 17);
        let v4_7 = (v4_6 & 131071);
        let v5_6 = al_wrap((v5_5 + c_35));
        let c_36 = (v5_6 >> 17);
        let v5_7 = (v5_6 & 131071);
        let v6_6 = al_wrap((v6_5 + c_36));
        let c_37 = (v6_6 >> 17);
        let v6_7 = (v6_6 & 131071);
        let v7_6 = al_wrap((v7_5 + c_37));
        let c_38 = (v7_6 >> 17);
        let v7_7 = (v7_6 & 131071);
        let v8_6 = al_wrap((v8_5 + c_38));
        let c_39 = (v8_6 >> 17);
        let v8_7 = (v8_6 & 131071);
        let v9_6 = al_wrap((v9_5 + c_39));
        let c_40 = (v9_6 >> 17);
        let v9_7 = (v9_6 & 131071);
        let v10_6 = al_wrap((v10_5 + c_40));
        let c_41 = (v10_6 >> 17);
        let v10_7 = (v10_6 & 131071);
        let v11_6 = al_wrap((v11_5 + c_41));
        let c_42 = (v11_6 >> 17);
        let v11_7 = (v11_6 & 131071);
        let v12_6 = al_wrap((v12_5 + c_42));
        let c_43 = (v12_6 >> 17);
        let v12_7 = (v12_6 & 131071);
        let v13_6 = al_wrap((v13_5 + c_43));
        let c_44 = (v13_6 >> 17);
        let v13_7 = (v13_6 & 131071);
        let v14_6 = al_wrap((v14_5 + c_44));
        let c_45 = (v14_6 >> 17);
        let v14_7 = (v14_6 & 131071);
        let v0_7 = al_wrap((v0_6 + al_wrap((c_45 * 19))));
        let r: [i64; 15] = (vec![v0_7, v1_7, v2_7, v3_7, v4_7, v5_7, v6_7, v7_7, v8_7, v9_7, v10_7, v11_7, v12_7, v13_7, v14_7]).clone();
        r
    }

    /// Add two field elements modulo p.
    // local
    fn fp_add(a: Field, b: Field) -> Field {
        fp_reduce(al_wrap((a[0] + b[0])), al_wrap((a[1] + b[1])), al_wrap((a[2] + b[2])), al_wrap((a[3] + b[3])), al_wrap((a[4] + b[4])), al_wrap((a[5] + b[5])), al_wrap((a[6] + b[6])), al_wrap((a[7] + b[7])), al_wrap((a[8] + b[8])), al_wrap((a[9] + b[9])), al_wrap((a[10] + b[10])), al_wrap((a[11] + b[11])), al_wrap((a[12] + b[12])), al_wrap((a[13] + b[13])), al_wrap((a[14] + b[14])))
    }

    /// Subtract two field elements modulo p; negative limbs are carried with arithmetic shifts.
    // local
    fn fp_sub(a: Field, b: Field) -> Field {
        fp_reduce(al_wrap((a[0] - b[0])), al_wrap((a[1] - b[1])), al_wrap((a[2] - b[2])), al_wrap((a[3] - b[3])), al_wrap((a[4] - b[4])), al_wrap((a[5] - b[5])), al_wrap((a[6] - b[6])), al_wrap((a[7] - b[7])), al_wrap((a[8] - b[8])), al_wrap((a[9] - b[9])), al_wrap((a[10] - b[10])), al_wrap((a[11] - b[11])), al_wrap((a[12] - b[12])), al_wrap((a[13] - b[13])), al_wrap((a[14] - b[14])))
    }

    /// Reduced schoolbook product. In coefficient k, terms with i+j=k+15 contribute 19*a[i]*b[j].
    /// Each coefficient is below 15*19*2^34 < 2^43, well within signed fixnums.
    // local
    fn fp_mul(a: Field, b: Field) -> Field {
        let a0 = a[0];
        let a1 = a[1];
        let a2 = a[2];
        let a3 = a[3];
        let a4 = a[4];
        let a5 = a[5];
        let a6 = a[6];
        let a7 = a[7];
        let a8 = a[8];
        let a9 = a[9];
        let a10 = a[10];
        let a11 = a[11];
        let a12 = a[12];
        let a13 = a[13];
        let a14 = a[14];
        let b0 = b[0];
        let b1 = b[1];
        let b2 = b[2];
        let b3 = b[3];
        let b4 = b[4];
        let b5 = b[5];
        let b6 = b[6];
        let b7 = b[7];
        let b8 = b[8];
        let b9 = b[9];
        let b10 = b[10];
        let b11 = b[11];
        let b12 = b[12];
        let b13 = b[13];
        let b14 = b[14];
        fp_reduce(al_wrap((al_wrap((a0 * b0)) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a1 * b14)) + al_wrap((al_wrap((a2 * b13)) + al_wrap((a3 * b12)))))) + al_wrap((al_wrap((al_wrap((a4 * b11)) + al_wrap((a5 * b10)))) + al_wrap((al_wrap((a6 * b9)) + al_wrap((a7 * b8)))))))) + al_wrap((al_wrap((al_wrap((a8 * b7)) + al_wrap((al_wrap((a9 * b6)) + al_wrap((a10 * b5)))))) + al_wrap((al_wrap((al_wrap((a11 * b4)) + al_wrap((a12 * b3)))) + al_wrap((al_wrap((a13 * b2)) + al_wrap((a14 * b1)))))))))))))), al_wrap((al_wrap((al_wrap((a0 * b1)) + al_wrap((a1 * b0)))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a2 * b14)) + al_wrap((al_wrap((a3 * b13)) + al_wrap((a4 * b12)))))) + al_wrap((al_wrap((a5 * b11)) + al_wrap((al_wrap((a6 * b10)) + al_wrap((a7 * b9)))))))) + al_wrap((al_wrap((al_wrap((a8 * b8)) + al_wrap((al_wrap((a9 * b7)) + al_wrap((a10 * b6)))))) + al_wrap((al_wrap((al_wrap((a11 * b5)) + al_wrap((a12 * b4)))) + al_wrap((al_wrap((a13 * b3)) + al_wrap((a14 * b2)))))))))))))), al_wrap((al_wrap((al_wrap((a0 * b2)) + al_wrap((al_wrap((a1 * b1)) + al_wrap((a2 * b0)))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a3 * b14)) + al_wrap((al_wrap((a4 * b13)) + al_wrap((a5 * b12)))))) + al_wrap((al_wrap((a6 * b11)) + al_wrap((al_wrap((a7 * b10)) + al_wrap((a8 * b9)))))))) + al_wrap((al_wrap((al_wrap((a9 * b8)) + al_wrap((al_wrap((a10 * b7)) + al_wrap((a11 * b6)))))) + al_wrap((al_wrap((a12 * b5)) + al_wrap((al_wrap((a13 * b4)) + al_wrap((a14 * b3)))))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b3)) + al_wrap((a1 * b2)))) + al_wrap((al_wrap((a2 * b1)) + al_wrap((a3 * b0)))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a4 * b14)) + al_wrap((a5 * b13)))) + al_wrap((al_wrap((a6 * b12)) + al_wrap((al_wrap((a7 * b11)) + al_wrap((a8 * b10)))))))) + al_wrap((al_wrap((al_wrap((a9 * b9)) + al_wrap((al_wrap((a10 * b8)) + al_wrap((a11 * b7)))))) + al_wrap((al_wrap((a12 * b6)) + al_wrap((al_wrap((a13 * b5)) + al_wrap((a14 * b4)))))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b4)) + al_wrap((a1 * b3)))) + al_wrap((al_wrap((a2 * b2)) + al_wrap((al_wrap((a3 * b1)) + al_wrap((a4 * b0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a5 * b14)) + al_wrap((a6 * b13)))) + al_wrap((al_wrap((a7 * b12)) + al_wrap((al_wrap((a8 * b11)) + al_wrap((a9 * b10)))))))) + al_wrap((al_wrap((al_wrap((a10 * b9)) + al_wrap((a11 * b8)))) + al_wrap((al_wrap((a12 * b7)) + al_wrap((al_wrap((a13 * b6)) + al_wrap((a14 * b5)))))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b5)) + al_wrap((al_wrap((a1 * b4)) + al_wrap((a2 * b3)))))) + al_wrap((al_wrap((a3 * b2)) + al_wrap((al_wrap((a4 * b1)) + al_wrap((a5 * b0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a6 * b14)) + al_wrap((a7 * b13)))) + al_wrap((al_wrap((a8 * b12)) + al_wrap((a9 * b11)))))) + al_wrap((al_wrap((al_wrap((a10 * b10)) + al_wrap((a11 * b9)))) + al_wrap((al_wrap((a12 * b8)) + al_wrap((al_wrap((a13 * b7)) + al_wrap((a14 * b6)))))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b6)) + al_wrap((al_wrap((a1 * b5)) + al_wrap((a2 * b4)))))) + al_wrap((al_wrap((al_wrap((a3 * b3)) + al_wrap((a4 * b2)))) + al_wrap((al_wrap((a5 * b1)) + al_wrap((a6 * b0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((al_wrap((a7 * b14)) + al_wrap((a8 * b13)))) + al_wrap((al_wrap((a9 * b12)) + al_wrap((a10 * b11)))))) + al_wrap((al_wrap((al_wrap((a11 * b10)) + al_wrap((a12 * b9)))) + al_wrap((al_wrap((a13 * b8)) + al_wrap((a14 * b7)))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b7)) + al_wrap((a1 * b6)))) + al_wrap((al_wrap((a2 * b5)) + al_wrap((a3 * b4)))))) + al_wrap((al_wrap((al_wrap((a4 * b3)) + al_wrap((a5 * b2)))) + al_wrap((al_wrap((a6 * b1)) + al_wrap((a7 * b0)))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((a8 * b14)) + al_wrap((al_wrap((a9 * b13)) + al_wrap((a10 * b12)))))) + al_wrap((al_wrap((al_wrap((a11 * b11)) + al_wrap((a12 * b10)))) + al_wrap((al_wrap((a13 * b9)) + al_wrap((a14 * b8)))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b8)) + al_wrap((a1 * b7)))) + al_wrap((al_wrap((a2 * b6)) + al_wrap((a3 * b5)))))) + al_wrap((al_wrap((al_wrap((a4 * b4)) + al_wrap((a5 * b3)))) + al_wrap((al_wrap((a6 * b2)) + al_wrap((al_wrap((a7 * b1)) + al_wrap((a8 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((a9 * b14)) + al_wrap((al_wrap((a10 * b13)) + al_wrap((a11 * b12)))))) + al_wrap((al_wrap((a12 * b11)) + al_wrap((al_wrap((a13 * b10)) + al_wrap((a14 * b9)))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b9)) + al_wrap((a1 * b8)))) + al_wrap((al_wrap((a2 * b7)) + al_wrap((al_wrap((a3 * b6)) + al_wrap((a4 * b5)))))))) + al_wrap((al_wrap((al_wrap((a5 * b4)) + al_wrap((a6 * b3)))) + al_wrap((al_wrap((a7 * b2)) + al_wrap((al_wrap((a8 * b1)) + al_wrap((a9 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((a10 * b14)) + al_wrap((a11 * b13)))) + al_wrap((al_wrap((a12 * b12)) + al_wrap((al_wrap((a13 * b11)) + al_wrap((a14 * b10)))))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b10)) + al_wrap((a1 * b9)))) + al_wrap((al_wrap((a2 * b8)) + al_wrap((al_wrap((a3 * b7)) + al_wrap((a4 * b6)))))))) + al_wrap((al_wrap((al_wrap((a5 * b5)) + al_wrap((al_wrap((a6 * b4)) + al_wrap((a7 * b3)))))) + al_wrap((al_wrap((a8 * b2)) + al_wrap((al_wrap((a9 * b1)) + al_wrap((a10 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((al_wrap((a11 * b14)) + al_wrap((a12 * b13)))) + al_wrap((al_wrap((a13 * b12)) + al_wrap((a14 * b11)))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b11)) + al_wrap((al_wrap((a1 * b10)) + al_wrap((a2 * b9)))))) + al_wrap((al_wrap((a3 * b8)) + al_wrap((al_wrap((a4 * b7)) + al_wrap((a5 * b6)))))))) + al_wrap((al_wrap((al_wrap((a6 * b5)) + al_wrap((al_wrap((a7 * b4)) + al_wrap((a8 * b3)))))) + al_wrap((al_wrap((a9 * b2)) + al_wrap((al_wrap((a10 * b1)) + al_wrap((a11 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((a12 * b14)) + al_wrap((al_wrap((a13 * b13)) + al_wrap((a14 * b12)))))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b12)) + al_wrap((al_wrap((a1 * b11)) + al_wrap((a2 * b10)))))) + al_wrap((al_wrap((a3 * b9)) + al_wrap((al_wrap((a4 * b8)) + al_wrap((a5 * b7)))))))) + al_wrap((al_wrap((al_wrap((a6 * b6)) + al_wrap((al_wrap((a7 * b5)) + al_wrap((a8 * b4)))))) + al_wrap((al_wrap((al_wrap((a9 * b3)) + al_wrap((a10 * b2)))) + al_wrap((al_wrap((a11 * b1)) + al_wrap((a12 * b0)))))))))) + al_wrap((19 * al_wrap((al_wrap((a13 * b14)) + al_wrap((a14 * b13)))))))), al_wrap((al_wrap((al_wrap((al_wrap((al_wrap((a0 * b13)) + al_wrap((al_wrap((a1 * b12)) + al_wrap((a2 * b11)))))) + al_wrap((al_wrap((al_wrap((a3 * b10)) + al_wrap((a4 * b9)))) + al_wrap((al_wrap((a5 * b8)) + al_wrap((a6 * b7)))))))) + al_wrap((al_wrap((al_wrap((a7 * b6)) + al_wrap((al_wrap((a8 * b5)) + al_wrap((a9 * b4)))))) + al_wrap((al_wrap((al_wrap((a10 * b3)) + al_wrap((a11 * b2)))) + al_wrap((al_wrap((a12 * b1)) + al_wrap((a13 * b0)))))))))) + al_wrap((19 * al_wrap((a14 * b14)))))), al_wrap((al_wrap((al_wrap((al_wrap((a0 * b14)) + al_wrap((al_wrap((a1 * b13)) + al_wrap((a2 * b12)))))) + al_wrap((al_wrap((al_wrap((a3 * b11)) + al_wrap((a4 * b10)))) + al_wrap((al_wrap((a5 * b9)) + al_wrap((a6 * b8)))))))) + al_wrap((al_wrap((al_wrap((al_wrap((a7 * b7)) + al_wrap((a8 * b6)))) + al_wrap((al_wrap((a9 * b5)) + al_wrap((a10 * b4)))))) + al_wrap((al_wrap((al_wrap((a11 * b3)) + al_wrap((a12 * b2)))) + al_wrap((al_wrap((a13 * b1)) + al_wrap((a14 * b0)))))))))))
    }

    /// Multiply by the public Montgomery coefficient without a full convolution.
    // local
    fn fp_scale(a: Field, k: i64) -> Field {
        fp_reduce(al_wrap((k * a[0])), al_wrap((k * a[1])), al_wrap((k * a[2])), al_wrap((k * a[3])), al_wrap((k * a[4])), al_wrap((k * a[5])), al_wrap((k * a[6])), al_wrap((k * a[7])), al_wrap((k * a[8])), al_wrap((k * a[9])), al_wrap((k * a[10])), al_wrap((k * a[11])), al_wrap((k * a[12])), al_wrap((k * a[13])), al_wrap((k * a[14])))
    }

    /// Build the public field constants smaller than one limb.
    // local
    fn fp_small(x: i64) -> Field {
        map_put(vec![0; (15) as usize], 0, x)
    }

    /// Load successive 17-bit little-endian digits, ignoring bit 255.
    // local
    fn fp_load(s: String, i: i64, v: [i64; 15]) -> Field {
        if (i == 15) {
            v
        } else {
            let bit = al_wrap((i * 17));
            let off = (bit >> 3);
            let x = (al_at(s, off) | (al_wrap((al_at(s, al_wrap((off + 1))) << 8)) | al_wrap((al_at(s, al_wrap((off + 2))) << 16))));
            let v_2: [i64; 15] = map_put(v, i, ((x >> ((bit & 7) & 63)) & 131071));
            fp_load(s, al_wrap((i + 1)), v_2)
        }
    }

    /// Evaluate whether every limb above limb zero is all ones, without early exits.
    // local
    fn fp_high_difference(v: Field, i: i64, d: i64) -> i64 {
        if (i == 15) {
            d
        } else {
            fp_high_difference(v, al_wrap((i + 1)), (d | (al_vec_ref(v, i) ^ 131071)))
        }
    }

    /// Serialize the field value one byte at a time; the subtraction mask selects v or v-p.
    // local
    fn fp_store(v: Field, low: i64, high_mask: i64, i: i64, acc: Vec<String>) -> String {
        if (i < 0) {
            bytes_concat(acc)
        } else {
            let bit = al_wrap((i * 8));
            let j = al_wrap(al_div(bit, 17));
            let shift = al_mod(bit, 17);
            let a = (if (j == 0) { low } else { (high_mask & al_vec_ref(v, j)) });
            let b = (if (j == 14) { 0 } else { (high_mask & al_vec_ref(v, al_wrap((j + 1)))) });
            let x = (a | al_wrap((b << 17)));
            fp_store(v, low, high_mask, al_wrap((i - 1)), cons(bytes_byte((x >> (shift & 63))), acc))
        }
    }

    /// Canonicalize [0, 2^255) by subtracting p precisely when all high limbs are full and low >= p mod 2^17.
    // local
    fn fp_to_bytes(v: Field) -> String {
        let lo = v[0];
        let sub_mask = ((al_wrap((fp_high_difference(v, 1, 0) - 1)) >> 17) & al_wrap((-(al_wrap((lo + 19)) >> 17))));
        let low = al_wrap((lo - (sub_mask & 131053)));
        fp_store(v, low, (sub_mask ^ -1), 31, None)
    }

    /// Public curve-point validation compares canonical field encodings.
    // local
    fn fp_eq(a: Field, b: Field) -> bool {
        (fp_to_bytes(a) == fp_to_bytes(b))
    }

    /// One limb of a masked coordinate selection.
    // local
    fn fp_select_limb(a: Field, b: Field, mask: i64, i: i64) -> i64 {
        let x = al_vec_ref(a, i);
        (x ^ (mask & (x ^ al_vec_ref(b, i))))
    }

    /// Keep the first coordinate for bit zero or the second for bit one, with a mask rather than a branch on
    /// an X25519 scalar bit.
    // local
    fn fp_select(a: Field, b: Field, bit: i64) -> Field {
        let mask = al_wrap((-bit));
        let r: [i64; 15] = (vec![
            fp_select_limb(a, b, mask, 0),
            fp_select_limb(a, b, mask, 1),
            fp_select_limb(a, b, mask, 2),
            fp_select_limb(a, b, mask, 3),
            fp_select_limb(a, b, mask, 4),
            fp_select_limb(a, b, mask, 5),
            fp_select_limb(a, b, mask, 6),
            fp_select_limb(a, b, mask, 7),
            fp_select_limb(a, b, mask, 8),
            fp_select_limb(a, b, mask, 9),
            fp_select_limb(a, b, mask, 10),
            fp_select_limb(a, b, mask, 11),
            fp_select_limb(a, b, mask, 12),
            fp_select_limb(a, b, mask, 13),
            fp_select_limb(a, b, mask, 14)
        ]).clone();
        r
    }

    /// Square in radix 2^17. Off-diagonal terms occur twice; terms beyond limb 14 fold by 19.
    /// The access pattern is fixed and the coefficient bound matches fp-mul.
    // local
    fn fp_square(a: Field) -> Field {
        let a0 = a[0];
        let a1 = a[1];
        let a2 = a[2];
        let a3 = a[3];
        let a4 = a[4];
        let a5 = a[5];
        let a6 = a[6];
        let a7 = a[7];
        let a8 = a[8];
        let a9 = a[9];
        let a10 = a[10];
        let a11 = a[11];
        let a12 = a[12];
        let a13 = a[13];
        let a14 = a[14];
        fp_reduce(al_wrap((al_wrap((a0 * a0)) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a1 * a14)) + al_wrap((al_wrap((a2 * a13)) + al_wrap((a3 * a12)))))) + al_wrap((al_wrap((al_wrap((a4 * a11)) + al_wrap((a5 * a10)))) + al_wrap((al_wrap((a6 * a9)) + al_wrap((a7 * a8)))))))))))), al_wrap((al_wrap((2 * al_wrap((a0 * a1)))) + al_wrap((al_wrap((19 * al_wrap((a8 * a8)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a2 * a14)) + al_wrap((al_wrap((a3 * a13)) + al_wrap((a4 * a12)))))) + al_wrap((al_wrap((a5 * a11)) + al_wrap((al_wrap((a6 * a10)) + al_wrap((a7 * a9)))))))))))))), al_wrap((al_wrap((a1 * a1)) + al_wrap((al_wrap((2 * al_wrap((a0 * a2)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a3 * a14)) + al_wrap((al_wrap((a4 * a13)) + al_wrap((a5 * a12)))))) + al_wrap((al_wrap((a6 * a11)) + al_wrap((al_wrap((a7 * a10)) + al_wrap((a8 * a9)))))))))))))), al_wrap((al_wrap((2 * al_wrap((al_wrap((a0 * a3)) + al_wrap((a1 * a2)))))) + al_wrap((al_wrap((19 * al_wrap((a9 * a9)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a4 * a14)) + al_wrap((a5 * a13)))) + al_wrap((al_wrap((a6 * a12)) + al_wrap((al_wrap((a7 * a11)) + al_wrap((a8 * a10)))))))))))))), al_wrap((al_wrap((a2 * a2)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((a0 * a4)) + al_wrap((a1 * a3)))))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a5 * a14)) + al_wrap((a6 * a13)))) + al_wrap((al_wrap((a7 * a12)) + al_wrap((al_wrap((a8 * a11)) + al_wrap((a9 * a10)))))))))))))), al_wrap((al_wrap((2 * al_wrap((al_wrap((a0 * a5)) + al_wrap((al_wrap((a1 * a4)) + al_wrap((a2 * a3)))))))) + al_wrap((al_wrap((19 * al_wrap((a10 * a10)))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a6 * a14)) + al_wrap((a7 * a13)))) + al_wrap((al_wrap((a8 * a12)) + al_wrap((a9 * a11)))))))))))), al_wrap((al_wrap((a3 * a3)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((a0 * a6)) + al_wrap((al_wrap((a1 * a5)) + al_wrap((a2 * a4)))))))) + al_wrap((38 * al_wrap((al_wrap((al_wrap((a7 * a14)) + al_wrap((a8 * a13)))) + al_wrap((al_wrap((a9 * a12)) + al_wrap((a10 * a11)))))))))))), al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a7)) + al_wrap((a1 * a6)))) + al_wrap((al_wrap((a2 * a5)) + al_wrap((a3 * a4)))))))) + al_wrap((al_wrap((19 * al_wrap((a11 * a11)))) + al_wrap((38 * al_wrap((al_wrap((a8 * a14)) + al_wrap((al_wrap((a9 * a13)) + al_wrap((a10 * a12)))))))))))), al_wrap((al_wrap((a4 * a4)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a8)) + al_wrap((a1 * a7)))) + al_wrap((al_wrap((a2 * a6)) + al_wrap((a3 * a5)))))))) + al_wrap((38 * al_wrap((al_wrap((a9 * a14)) + al_wrap((al_wrap((a10 * a13)) + al_wrap((a11 * a12)))))))))))), al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a9)) + al_wrap((a1 * a8)))) + al_wrap((al_wrap((a2 * a7)) + al_wrap((al_wrap((a3 * a6)) + al_wrap((a4 * a5)))))))))) + al_wrap((al_wrap((19 * al_wrap((a12 * a12)))) + al_wrap((38 * al_wrap((al_wrap((a10 * a14)) + al_wrap((a11 * a13)))))))))), al_wrap((al_wrap((a5 * a5)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a10)) + al_wrap((a1 * a9)))) + al_wrap((al_wrap((a2 * a8)) + al_wrap((al_wrap((a3 * a7)) + al_wrap((a4 * a6)))))))))) + al_wrap((38 * al_wrap((al_wrap((a11 * a14)) + al_wrap((a12 * a13)))))))))), al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a11)) + al_wrap((al_wrap((a1 * a10)) + al_wrap((a2 * a9)))))) + al_wrap((al_wrap((a3 * a8)) + al_wrap((al_wrap((a4 * a7)) + al_wrap((a5 * a6)))))))))) + al_wrap((al_wrap((19 * al_wrap((a13 * a13)))) + al_wrap((38 * al_wrap((a12 * a14)))))))), al_wrap((al_wrap((a6 * a6)) + al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a12)) + al_wrap((al_wrap((a1 * a11)) + al_wrap((a2 * a10)))))) + al_wrap((al_wrap((a3 * a9)) + al_wrap((al_wrap((a4 * a8)) + al_wrap((a5 * a7)))))))))) + al_wrap((38 * al_wrap((a13 * a14)))))))), al_wrap((al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a13)) + al_wrap((al_wrap((a1 * a12)) + al_wrap((a2 * a11)))))) + al_wrap((al_wrap((al_wrap((a3 * a10)) + al_wrap((a4 * a9)))) + al_wrap((al_wrap((a5 * a8)) + al_wrap((a6 * a7)))))))))) + al_wrap((19 * al_wrap((a14 * a14)))))), al_wrap((al_wrap((a7 * a7)) + al_wrap((2 * al_wrap((al_wrap((al_wrap((a0 * a14)) + al_wrap((al_wrap((a1 * a13)) + al_wrap((a2 * a12)))))) + al_wrap((al_wrap((al_wrap((a3 * a11)) + al_wrap((a4 * a10)))) + al_wrap((al_wrap((a5 * a9)) + al_wrap((a6 * a8)))))))))))))
    }

    /// Repeated squares over a fixed field exponent or addition-chain segment.
    // local
    fn fp_squares(a: Field, count: i64) -> Field {
        if (count == 0) {
            a
        } else {
            fp_squares(fp_square(a), al_wrap((count - 1)))
        }
    }

    /// Compute z^(2^250-1) and z^11, the common chain for inversion and the Ed25519 square root.
    // local
    fn fp_chain250(z: Field) -> (Field, Field) {
        let z2 = fp_square(z);
        let z8 = fp_squares(z2, 2);
        let z9 = fp_mul(z, z8);
        let z11 = fp_mul(z2, z9);
        let p5 = fp_mul(fp_square(z11), z9);
        let p10 = fp_mul(fp_squares(p5, 5), p5);
        let p20 = fp_mul(fp_squares(p10, 10), p10);
        let p40 = fp_mul(fp_squares(p20, 20), p20);
        let p50 = fp_mul(fp_squares(p40, 10), p10);
        let p100 = fp_mul(fp_squares(p50, 50), p50);
        let p200 = fp_mul(fp_squares(p100, 100), p100);
        let p250 = fp_mul(fp_squares(p200, 50), p50);
        cons(p250, z11)
    }

    /// Invert with the fixed exponent p-2. Zero maps to zero for the X25519 ladder.
    // local
    fn fp_inv(z: Field) -> Field {
        let chain = fp_chain250(z);
        fp_mul(fp_squares(head(chain), 5), tail(chain))
    }

    /// Read a scalar bit directly from a byte rather than repeatedly dividing a BigInt.
    // local
    fn scalar_bit(s: String, i: i64) -> i64 {
        ((al_at(s, (i >> 3)) >> ((i & 7) & 63)) & 1)
    }

    /// Clear the low three bits and top bit, then set bit 254 (RFC 7748).
    // local
    fn x25519_clamp_scalar(k: String) -> String {
        concat(bytes_byte((al_at(k, 0) & 248)), (&k[1..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(((al_at(k, 31) & 127) | 64)))
    }

    /// Advance the RFC 7748 Montgomery ladder in projective coordinates.
    /// The ladder uses fixed-width field operations and masked swaps on every scalar bit.
    // local
    fn x25519_ladder(scalar: String, u: Field, i: i64, x2: Field, z2: Field, x3: Field, z3: Field, swap: i64) -> String {
        if (i < 0) {
            let x = fp_select(x2, x3, swap);
            let z = fp_select(z2, z3, swap);
            fp_to_bytes(fp_mul(x, fp_inv(z)))
        } else {
            let bit = scalar_bit(scalar, i);
            let s = (swap ^ bit);
            let nx2 = fp_select(x2, x3, s);
            let nz2 = fp_select(z2, z3, s);
            let nx3 = fp_select(x3, x2, s);
            let nz3 = fp_select(z3, z2, s);
            let a = fp_add(nx2, nz2);
            let aa = fp_square(a);
            let b = fp_sub(nx2, nz2);
            let bb = fp_square(b);
            let e = fp_sub(aa, bb);
            let c = fp_add(nx3, nz3);
            let d = fp_sub(nx3, nz3);
            let da = fp_mul(d, a);
            let cb = fp_mul(c, b);
            let sum_2 = fp_add(da, cb);
            let diff = fp_sub(da, cb);
            x25519_ladder(scalar, u, al_wrap((i - 1)), fp_mul(aa, bb), fp_mul(e, fp_add(aa, fp_scale(e, 121665))), fp_square(sum_2), fp_mul(u, fp_square(diff)), bit)
        }
    }

    /// Return the RFC 7748 raw value, possibly zero. TLS must reject zero before deriving keys.
    pub fn x25519_scalarmult(k: String, u: String) -> String {
        if ((!(k.len() == 32)) || (!(u.len() == 32))) {
            panic!("{}", "X25519 requires 32-byte inputs");
        } else {
            let coord = fp_load(u, 0, vec![0; (15) as usize]);
            x25519_ladder(x25519_clamp_scalar(k), coord, 254, fp_small(1), fp_small(0), coord, fp_small(1), 0)
        }
    }

    /// X25519 base-point multiplication (u = 9).
    pub fn x25519_base(k: String) -> String {
        let base9 = concat(bytes_byte(9), zero_bytes(31));
        x25519_scalarmult(k, base9)
    }

    /// XOR the 64 bytes at data[off..off+64) with the keystream block for counter ctr. All twenty rounds
    /// are unrolled directly in locals (zero defmacro overhead) so the state stays in registers/frame.
    // local
    fn chacha20_xor64(key: String, ctr: i64, nonce: String, data: String, off: i64) -> String {
        let k0 = bytes_u32_at(key, 0);
        let k1 = bytes_u32_at(key, 4);
        let k2 = bytes_u32_at(key, 8);
        let k3 = bytes_u32_at(key, 12);
        let k4 = bytes_u32_at(key, 16);
        let k5 = bytes_u32_at(key, 20);
        let k6 = bytes_u32_at(key, 24);
        let k7 = bytes_u32_at(key, 28);
        let n0 = bytes_u32_at(nonce, 0);
        let n1 = bytes_u32_at(nonce, 4);
        let n2 = bytes_u32_at(nonce, 8);
        let x0 = 1634760805;
        let x1 = 857760878;
        let x2 = 2036477234;
        let x3 = 1797285236;
        let x4 = k0;
        let x5 = k1;
        let x6 = k2;
        let x7 = k3;
        let x8 = k4;
        let x9 = k5;
        let x10 = k6;
        let x11 = k7;
        let x12 = ctr;
        let x13 = n0;
        let x14 = n1;
        let x15 = n2;
        let x0_2 = (al_wrap((x0 + x4)) & 4294967295);
        let x12_2 = (x12 ^ x0_2);
        let x12_3 = ((al_wrap((x12_2 << 16)) | (x12_2 >> 16)) & 4294967295);
        let x8_2 = (al_wrap((x8 + x12_3)) & 4294967295);
        let x4_2 = (x4 ^ x8_2);
        let x4_3 = ((al_wrap((x4_2 << 12)) | (x4_2 >> 20)) & 4294967295);
        let x0_3 = (al_wrap((x0_2 + x4_3)) & 4294967295);
        let x12_4 = (x12_3 ^ x0_3);
        let x12_5 = ((al_wrap((x12_4 << 8)) | (x12_4 >> 24)) & 4294967295);
        let x8_3 = (al_wrap((x8_2 + x12_5)) & 4294967295);
        let x4_4 = (x4_3 ^ x8_3);
        let x4_5 = ((al_wrap((x4_4 << 7)) | (x4_4 >> 25)) & 4294967295);
        let x1_2 = (al_wrap((x1 + x5)) & 4294967295);
        let x13_2 = (x13 ^ x1_2);
        let x13_3 = ((al_wrap((x13_2 << 16)) | (x13_2 >> 16)) & 4294967295);
        let x9_2 = (al_wrap((x9 + x13_3)) & 4294967295);
        let x5_2 = (x5 ^ x9_2);
        let x5_3 = ((al_wrap((x5_2 << 12)) | (x5_2 >> 20)) & 4294967295);
        let x1_3 = (al_wrap((x1_2 + x5_3)) & 4294967295);
        let x13_4 = (x13_3 ^ x1_3);
        let x13_5 = ((al_wrap((x13_4 << 8)) | (x13_4 >> 24)) & 4294967295);
        let x9_3 = (al_wrap((x9_2 + x13_5)) & 4294967295);
        let x5_4 = (x5_3 ^ x9_3);
        let x5_5 = ((al_wrap((x5_4 << 7)) | (x5_4 >> 25)) & 4294967295);
        let x2_2 = (al_wrap((x2 + x6)) & 4294967295);
        let x14_2 = (x14 ^ x2_2);
        let x14_3 = ((al_wrap((x14_2 << 16)) | (x14_2 >> 16)) & 4294967295);
        let x10_2 = (al_wrap((x10 + x14_3)) & 4294967295);
        let x6_2 = (x6 ^ x10_2);
        let x6_3 = ((al_wrap((x6_2 << 12)) | (x6_2 >> 20)) & 4294967295);
        let x2_3 = (al_wrap((x2_2 + x6_3)) & 4294967295);
        let x14_4 = (x14_3 ^ x2_3);
        let x14_5 = ((al_wrap((x14_4 << 8)) | (x14_4 >> 24)) & 4294967295);
        let x10_3 = (al_wrap((x10_2 + x14_5)) & 4294967295);
        let x6_4 = (x6_3 ^ x10_3);
        let x6_5 = ((al_wrap((x6_4 << 7)) | (x6_4 >> 25)) & 4294967295);
        let x3_2 = (al_wrap((x3 + x7)) & 4294967295);
        let x15_2 = (x15 ^ x3_2);
        let x15_3 = ((al_wrap((x15_2 << 16)) | (x15_2 >> 16)) & 4294967295);
        let x11_2 = (al_wrap((x11 + x15_3)) & 4294967295);
        let x7_2 = (x7 ^ x11_2);
        let x7_3 = ((al_wrap((x7_2 << 12)) | (x7_2 >> 20)) & 4294967295);
        let x3_3 = (al_wrap((x3_2 + x7_3)) & 4294967295);
        let x15_4 = (x15_3 ^ x3_3);
        let x15_5 = ((al_wrap((x15_4 << 8)) | (x15_4 >> 24)) & 4294967295);
        let x11_3 = (al_wrap((x11_2 + x15_5)) & 4294967295);
        let x7_4 = (x7_3 ^ x11_3);
        let x7_5 = ((al_wrap((x7_4 << 7)) | (x7_4 >> 25)) & 4294967295);
        let x0_4 = (al_wrap((x0_3 + x5_5)) & 4294967295);
        let x15_6 = (x15_5 ^ x0_4);
        let x15_7 = ((al_wrap((x15_6 << 16)) | (x15_6 >> 16)) & 4294967295);
        let x10_4 = (al_wrap((x10_3 + x15_7)) & 4294967295);
        let x5_6 = (x5_5 ^ x10_4);
        let x5_7 = ((al_wrap((x5_6 << 12)) | (x5_6 >> 20)) & 4294967295);
        let x0_5 = (al_wrap((x0_4 + x5_7)) & 4294967295);
        let x15_8 = (x15_7 ^ x0_5);
        let x15_9 = ((al_wrap((x15_8 << 8)) | (x15_8 >> 24)) & 4294967295);
        let x10_5 = (al_wrap((x10_4 + x15_9)) & 4294967295);
        let x5_8 = (x5_7 ^ x10_5);
        let x5_9 = ((al_wrap((x5_8 << 7)) | (x5_8 >> 25)) & 4294967295);
        let x1_4 = (al_wrap((x1_3 + x6_5)) & 4294967295);
        let x12_6 = (x12_5 ^ x1_4);
        let x12_7 = ((al_wrap((x12_6 << 16)) | (x12_6 >> 16)) & 4294967295);
        let x11_4 = (al_wrap((x11_3 + x12_7)) & 4294967295);
        let x6_6 = (x6_5 ^ x11_4);
        let x6_7 = ((al_wrap((x6_6 << 12)) | (x6_6 >> 20)) & 4294967295);
        let x1_5 = (al_wrap((x1_4 + x6_7)) & 4294967295);
        let x12_8 = (x12_7 ^ x1_5);
        let x12_9 = ((al_wrap((x12_8 << 8)) | (x12_8 >> 24)) & 4294967295);
        let x11_5 = (al_wrap((x11_4 + x12_9)) & 4294967295);
        let x6_8 = (x6_7 ^ x11_5);
        let x6_9 = ((al_wrap((x6_8 << 7)) | (x6_8 >> 25)) & 4294967295);
        let x2_4 = (al_wrap((x2_3 + x7_5)) & 4294967295);
        let x13_6 = (x13_5 ^ x2_4);
        let x13_7 = ((al_wrap((x13_6 << 16)) | (x13_6 >> 16)) & 4294967295);
        let x8_4 = (al_wrap((x8_3 + x13_7)) & 4294967295);
        let x7_6 = (x7_5 ^ x8_4);
        let x7_7 = ((al_wrap((x7_6 << 12)) | (x7_6 >> 20)) & 4294967295);
        let x2_5 = (al_wrap((x2_4 + x7_7)) & 4294967295);
        let x13_8 = (x13_7 ^ x2_5);
        let x13_9 = ((al_wrap((x13_8 << 8)) | (x13_8 >> 24)) & 4294967295);
        let x8_5 = (al_wrap((x8_4 + x13_9)) & 4294967295);
        let x7_8 = (x7_7 ^ x8_5);
        let x7_9 = ((al_wrap((x7_8 << 7)) | (x7_8 >> 25)) & 4294967295);
        let x3_4 = (al_wrap((x3_3 + x4_5)) & 4294967295);
        let x14_6 = (x14_5 ^ x3_4);
        let x14_7 = ((al_wrap((x14_6 << 16)) | (x14_6 >> 16)) & 4294967295);
        let x9_4 = (al_wrap((x9_3 + x14_7)) & 4294967295);
        let x4_6 = (x4_5 ^ x9_4);
        let x4_7 = ((al_wrap((x4_6 << 12)) | (x4_6 >> 20)) & 4294967295);
        let x3_5 = (al_wrap((x3_4 + x4_7)) & 4294967295);
        let x14_8 = (x14_7 ^ x3_5);
        let x14_9 = ((al_wrap((x14_8 << 8)) | (x14_8 >> 24)) & 4294967295);
        let x9_5 = (al_wrap((x9_4 + x14_9)) & 4294967295);
        let x4_8 = (x4_7 ^ x9_5);
        let x4_9 = ((al_wrap((x4_8 << 7)) | (x4_8 >> 25)) & 4294967295);
        let x0_6 = (al_wrap((x0_5 + x4_9)) & 4294967295);
        let x12_10 = (x12_9 ^ x0_6);
        let x12_11 = ((al_wrap((x12_10 << 16)) | (x12_10 >> 16)) & 4294967295);
        let x8_6 = (al_wrap((x8_5 + x12_11)) & 4294967295);
        let x4_10 = (x4_9 ^ x8_6);
        let x4_11 = ((al_wrap((x4_10 << 12)) | (x4_10 >> 20)) & 4294967295);
        let x0_7 = (al_wrap((x0_6 + x4_11)) & 4294967295);
        let x12_12 = (x12_11 ^ x0_7);
        let x12_13 = ((al_wrap((x12_12 << 8)) | (x12_12 >> 24)) & 4294967295);
        let x8_7 = (al_wrap((x8_6 + x12_13)) & 4294967295);
        let x4_12 = (x4_11 ^ x8_7);
        let x4_13 = ((al_wrap((x4_12 << 7)) | (x4_12 >> 25)) & 4294967295);
        let x1_6 = (al_wrap((x1_5 + x5_9)) & 4294967295);
        let x13_10 = (x13_9 ^ x1_6);
        let x13_11 = ((al_wrap((x13_10 << 16)) | (x13_10 >> 16)) & 4294967295);
        let x9_6 = (al_wrap((x9_5 + x13_11)) & 4294967295);
        let x5_10 = (x5_9 ^ x9_6);
        let x5_11 = ((al_wrap((x5_10 << 12)) | (x5_10 >> 20)) & 4294967295);
        let x1_7 = (al_wrap((x1_6 + x5_11)) & 4294967295);
        let x13_12 = (x13_11 ^ x1_7);
        let x13_13 = ((al_wrap((x13_12 << 8)) | (x13_12 >> 24)) & 4294967295);
        let x9_7 = (al_wrap((x9_6 + x13_13)) & 4294967295);
        let x5_12 = (x5_11 ^ x9_7);
        let x5_13 = ((al_wrap((x5_12 << 7)) | (x5_12 >> 25)) & 4294967295);
        let x2_6 = (al_wrap((x2_5 + x6_9)) & 4294967295);
        let x14_10 = (x14_9 ^ x2_6);
        let x14_11 = ((al_wrap((x14_10 << 16)) | (x14_10 >> 16)) & 4294967295);
        let x10_6 = (al_wrap((x10_5 + x14_11)) & 4294967295);
        let x6_10 = (x6_9 ^ x10_6);
        let x6_11 = ((al_wrap((x6_10 << 12)) | (x6_10 >> 20)) & 4294967295);
        let x2_7 = (al_wrap((x2_6 + x6_11)) & 4294967295);
        let x14_12 = (x14_11 ^ x2_7);
        let x14_13 = ((al_wrap((x14_12 << 8)) | (x14_12 >> 24)) & 4294967295);
        let x10_7 = (al_wrap((x10_6 + x14_13)) & 4294967295);
        let x6_12 = (x6_11 ^ x10_7);
        let x6_13 = ((al_wrap((x6_12 << 7)) | (x6_12 >> 25)) & 4294967295);
        let x3_6 = (al_wrap((x3_5 + x7_9)) & 4294967295);
        let x15_10 = (x15_9 ^ x3_6);
        let x15_11 = ((al_wrap((x15_10 << 16)) | (x15_10 >> 16)) & 4294967295);
        let x11_6 = (al_wrap((x11_5 + x15_11)) & 4294967295);
        let x7_10 = (x7_9 ^ x11_6);
        let x7_11 = ((al_wrap((x7_10 << 12)) | (x7_10 >> 20)) & 4294967295);
        let x3_7 = (al_wrap((x3_6 + x7_11)) & 4294967295);
        let x15_12 = (x15_11 ^ x3_7);
        let x15_13 = ((al_wrap((x15_12 << 8)) | (x15_12 >> 24)) & 4294967295);
        let x11_7 = (al_wrap((x11_6 + x15_13)) & 4294967295);
        let x7_12 = (x7_11 ^ x11_7);
        let x7_13 = ((al_wrap((x7_12 << 7)) | (x7_12 >> 25)) & 4294967295);
        let x0_8 = (al_wrap((x0_7 + x5_13)) & 4294967295);
        let x15_14 = (x15_13 ^ x0_8);
        let x15_15 = ((al_wrap((x15_14 << 16)) | (x15_14 >> 16)) & 4294967295);
        let x10_8 = (al_wrap((x10_7 + x15_15)) & 4294967295);
        let x5_14 = (x5_13 ^ x10_8);
        let x5_15 = ((al_wrap((x5_14 << 12)) | (x5_14 >> 20)) & 4294967295);
        let x0_9 = (al_wrap((x0_8 + x5_15)) & 4294967295);
        let x15_16 = (x15_15 ^ x0_9);
        let x15_17 = ((al_wrap((x15_16 << 8)) | (x15_16 >> 24)) & 4294967295);
        let x10_9 = (al_wrap((x10_8 + x15_17)) & 4294967295);
        let x5_16 = (x5_15 ^ x10_9);
        let x5_17 = ((al_wrap((x5_16 << 7)) | (x5_16 >> 25)) & 4294967295);
        let x1_8 = (al_wrap((x1_7 + x6_13)) & 4294967295);
        let x12_14 = (x12_13 ^ x1_8);
        let x12_15 = ((al_wrap((x12_14 << 16)) | (x12_14 >> 16)) & 4294967295);
        let x11_8 = (al_wrap((x11_7 + x12_15)) & 4294967295);
        let x6_14 = (x6_13 ^ x11_8);
        let x6_15 = ((al_wrap((x6_14 << 12)) | (x6_14 >> 20)) & 4294967295);
        let x1_9 = (al_wrap((x1_8 + x6_15)) & 4294967295);
        let x12_16 = (x12_15 ^ x1_9);
        let x12_17 = ((al_wrap((x12_16 << 8)) | (x12_16 >> 24)) & 4294967295);
        let x11_9 = (al_wrap((x11_8 + x12_17)) & 4294967295);
        let x6_16 = (x6_15 ^ x11_9);
        let x6_17 = ((al_wrap((x6_16 << 7)) | (x6_16 >> 25)) & 4294967295);
        let x2_8 = (al_wrap((x2_7 + x7_13)) & 4294967295);
        let x13_14 = (x13_13 ^ x2_8);
        let x13_15 = ((al_wrap((x13_14 << 16)) | (x13_14 >> 16)) & 4294967295);
        let x8_8 = (al_wrap((x8_7 + x13_15)) & 4294967295);
        let x7_14 = (x7_13 ^ x8_8);
        let x7_15 = ((al_wrap((x7_14 << 12)) | (x7_14 >> 20)) & 4294967295);
        let x2_9 = (al_wrap((x2_8 + x7_15)) & 4294967295);
        let x13_16 = (x13_15 ^ x2_9);
        let x13_17 = ((al_wrap((x13_16 << 8)) | (x13_16 >> 24)) & 4294967295);
        let x8_9 = (al_wrap((x8_8 + x13_17)) & 4294967295);
        let x7_16 = (x7_15 ^ x8_9);
        let x7_17 = ((al_wrap((x7_16 << 7)) | (x7_16 >> 25)) & 4294967295);
        let x3_8 = (al_wrap((x3_7 + x4_13)) & 4294967295);
        let x14_14 = (x14_13 ^ x3_8);
        let x14_15 = ((al_wrap((x14_14 << 16)) | (x14_14 >> 16)) & 4294967295);
        let x9_8 = (al_wrap((x9_7 + x14_15)) & 4294967295);
        let x4_14 = (x4_13 ^ x9_8);
        let x4_15 = ((al_wrap((x4_14 << 12)) | (x4_14 >> 20)) & 4294967295);
        let x3_9 = (al_wrap((x3_8 + x4_15)) & 4294967295);
        let x14_16 = (x14_15 ^ x3_9);
        let x14_17 = ((al_wrap((x14_16 << 8)) | (x14_16 >> 24)) & 4294967295);
        let x9_9 = (al_wrap((x9_8 + x14_17)) & 4294967295);
        let x4_16 = (x4_15 ^ x9_9);
        let x4_17 = ((al_wrap((x4_16 << 7)) | (x4_16 >> 25)) & 4294967295);
        let x0_10 = (al_wrap((x0_9 + x4_17)) & 4294967295);
        let x12_18 = (x12_17 ^ x0_10);
        let x12_19 = ((al_wrap((x12_18 << 16)) | (x12_18 >> 16)) & 4294967295);
        let x8_10 = (al_wrap((x8_9 + x12_19)) & 4294967295);
        let x4_18 = (x4_17 ^ x8_10);
        let x4_19 = ((al_wrap((x4_18 << 12)) | (x4_18 >> 20)) & 4294967295);
        let x0_11 = (al_wrap((x0_10 + x4_19)) & 4294967295);
        let x12_20 = (x12_19 ^ x0_11);
        let x12_21 = ((al_wrap((x12_20 << 8)) | (x12_20 >> 24)) & 4294967295);
        let x8_11 = (al_wrap((x8_10 + x12_21)) & 4294967295);
        let x4_20 = (x4_19 ^ x8_11);
        let x4_21 = ((al_wrap((x4_20 << 7)) | (x4_20 >> 25)) & 4294967295);
        let x1_10 = (al_wrap((x1_9 + x5_17)) & 4294967295);
        let x13_18 = (x13_17 ^ x1_10);
        let x13_19 = ((al_wrap((x13_18 << 16)) | (x13_18 >> 16)) & 4294967295);
        let x9_10 = (al_wrap((x9_9 + x13_19)) & 4294967295);
        let x5_18 = (x5_17 ^ x9_10);
        let x5_19 = ((al_wrap((x5_18 << 12)) | (x5_18 >> 20)) & 4294967295);
        let x1_11 = (al_wrap((x1_10 + x5_19)) & 4294967295);
        let x13_20 = (x13_19 ^ x1_11);
        let x13_21 = ((al_wrap((x13_20 << 8)) | (x13_20 >> 24)) & 4294967295);
        let x9_11 = (al_wrap((x9_10 + x13_21)) & 4294967295);
        let x5_20 = (x5_19 ^ x9_11);
        let x5_21 = ((al_wrap((x5_20 << 7)) | (x5_20 >> 25)) & 4294967295);
        let x2_10 = (al_wrap((x2_9 + x6_17)) & 4294967295);
        let x14_18 = (x14_17 ^ x2_10);
        let x14_19 = ((al_wrap((x14_18 << 16)) | (x14_18 >> 16)) & 4294967295);
        let x10_10 = (al_wrap((x10_9 + x14_19)) & 4294967295);
        let x6_18 = (x6_17 ^ x10_10);
        let x6_19 = ((al_wrap((x6_18 << 12)) | (x6_18 >> 20)) & 4294967295);
        let x2_11 = (al_wrap((x2_10 + x6_19)) & 4294967295);
        let x14_20 = (x14_19 ^ x2_11);
        let x14_21 = ((al_wrap((x14_20 << 8)) | (x14_20 >> 24)) & 4294967295);
        let x10_11 = (al_wrap((x10_10 + x14_21)) & 4294967295);
        let x6_20 = (x6_19 ^ x10_11);
        let x6_21 = ((al_wrap((x6_20 << 7)) | (x6_20 >> 25)) & 4294967295);
        let x3_10 = (al_wrap((x3_9 + x7_17)) & 4294967295);
        let x15_18 = (x15_17 ^ x3_10);
        let x15_19 = ((al_wrap((x15_18 << 16)) | (x15_18 >> 16)) & 4294967295);
        let x11_10 = (al_wrap((x11_9 + x15_19)) & 4294967295);
        let x7_18 = (x7_17 ^ x11_10);
        let x7_19 = ((al_wrap((x7_18 << 12)) | (x7_18 >> 20)) & 4294967295);
        let x3_11 = (al_wrap((x3_10 + x7_19)) & 4294967295);
        let x15_20 = (x15_19 ^ x3_11);
        let x15_21 = ((al_wrap((x15_20 << 8)) | (x15_20 >> 24)) & 4294967295);
        let x11_11 = (al_wrap((x11_10 + x15_21)) & 4294967295);
        let x7_20 = (x7_19 ^ x11_11);
        let x7_21 = ((al_wrap((x7_20 << 7)) | (x7_20 >> 25)) & 4294967295);
        let x0_12 = (al_wrap((x0_11 + x5_21)) & 4294967295);
        let x15_22 = (x15_21 ^ x0_12);
        let x15_23 = ((al_wrap((x15_22 << 16)) | (x15_22 >> 16)) & 4294967295);
        let x10_12 = (al_wrap((x10_11 + x15_23)) & 4294967295);
        let x5_22 = (x5_21 ^ x10_12);
        let x5_23 = ((al_wrap((x5_22 << 12)) | (x5_22 >> 20)) & 4294967295);
        let x0_13 = (al_wrap((x0_12 + x5_23)) & 4294967295);
        let x15_24 = (x15_23 ^ x0_13);
        let x15_25 = ((al_wrap((x15_24 << 8)) | (x15_24 >> 24)) & 4294967295);
        let x10_13 = (al_wrap((x10_12 + x15_25)) & 4294967295);
        let x5_24 = (x5_23 ^ x10_13);
        let x5_25 = ((al_wrap((x5_24 << 7)) | (x5_24 >> 25)) & 4294967295);
        let x1_12 = (al_wrap((x1_11 + x6_21)) & 4294967295);
        let x12_22 = (x12_21 ^ x1_12);
        let x12_23 = ((al_wrap((x12_22 << 16)) | (x12_22 >> 16)) & 4294967295);
        let x11_12 = (al_wrap((x11_11 + x12_23)) & 4294967295);
        let x6_22 = (x6_21 ^ x11_12);
        let x6_23 = ((al_wrap((x6_22 << 12)) | (x6_22 >> 20)) & 4294967295);
        let x1_13 = (al_wrap((x1_12 + x6_23)) & 4294967295);
        let x12_24 = (x12_23 ^ x1_13);
        let x12_25 = ((al_wrap((x12_24 << 8)) | (x12_24 >> 24)) & 4294967295);
        let x11_13 = (al_wrap((x11_12 + x12_25)) & 4294967295);
        let x6_24 = (x6_23 ^ x11_13);
        let x6_25 = ((al_wrap((x6_24 << 7)) | (x6_24 >> 25)) & 4294967295);
        let x2_12 = (al_wrap((x2_11 + x7_21)) & 4294967295);
        let x13_22 = (x13_21 ^ x2_12);
        let x13_23 = ((al_wrap((x13_22 << 16)) | (x13_22 >> 16)) & 4294967295);
        let x8_12 = (al_wrap((x8_11 + x13_23)) & 4294967295);
        let x7_22 = (x7_21 ^ x8_12);
        let x7_23 = ((al_wrap((x7_22 << 12)) | (x7_22 >> 20)) & 4294967295);
        let x2_13 = (al_wrap((x2_12 + x7_23)) & 4294967295);
        let x13_24 = (x13_23 ^ x2_13);
        let x13_25 = ((al_wrap((x13_24 << 8)) | (x13_24 >> 24)) & 4294967295);
        let x8_13 = (al_wrap((x8_12 + x13_25)) & 4294967295);
        let x7_24 = (x7_23 ^ x8_13);
        let x7_25 = ((al_wrap((x7_24 << 7)) | (x7_24 >> 25)) & 4294967295);
        let x3_12 = (al_wrap((x3_11 + x4_21)) & 4294967295);
        let x14_22 = (x14_21 ^ x3_12);
        let x14_23 = ((al_wrap((x14_22 << 16)) | (x14_22 >> 16)) & 4294967295);
        let x9_12 = (al_wrap((x9_11 + x14_23)) & 4294967295);
        let x4_22 = (x4_21 ^ x9_12);
        let x4_23 = ((al_wrap((x4_22 << 12)) | (x4_22 >> 20)) & 4294967295);
        let x3_13 = (al_wrap((x3_12 + x4_23)) & 4294967295);
        let x14_24 = (x14_23 ^ x3_13);
        let x14_25 = ((al_wrap((x14_24 << 8)) | (x14_24 >> 24)) & 4294967295);
        let x9_13 = (al_wrap((x9_12 + x14_25)) & 4294967295);
        let x4_24 = (x4_23 ^ x9_13);
        let x4_25 = ((al_wrap((x4_24 << 7)) | (x4_24 >> 25)) & 4294967295);
        let x0_14 = (al_wrap((x0_13 + x4_25)) & 4294967295);
        let x12_26 = (x12_25 ^ x0_14);
        let x12_27 = ((al_wrap((x12_26 << 16)) | (x12_26 >> 16)) & 4294967295);
        let x8_14 = (al_wrap((x8_13 + x12_27)) & 4294967295);
        let x4_26 = (x4_25 ^ x8_14);
        let x4_27 = ((al_wrap((x4_26 << 12)) | (x4_26 >> 20)) & 4294967295);
        let x0_15 = (al_wrap((x0_14 + x4_27)) & 4294967295);
        let x12_28 = (x12_27 ^ x0_15);
        let x12_29 = ((al_wrap((x12_28 << 8)) | (x12_28 >> 24)) & 4294967295);
        let x8_15 = (al_wrap((x8_14 + x12_29)) & 4294967295);
        let x4_28 = (x4_27 ^ x8_15);
        let x4_29 = ((al_wrap((x4_28 << 7)) | (x4_28 >> 25)) & 4294967295);
        let x1_14 = (al_wrap((x1_13 + x5_25)) & 4294967295);
        let x13_26 = (x13_25 ^ x1_14);
        let x13_27 = ((al_wrap((x13_26 << 16)) | (x13_26 >> 16)) & 4294967295);
        let x9_14 = (al_wrap((x9_13 + x13_27)) & 4294967295);
        let x5_26 = (x5_25 ^ x9_14);
        let x5_27 = ((al_wrap((x5_26 << 12)) | (x5_26 >> 20)) & 4294967295);
        let x1_15 = (al_wrap((x1_14 + x5_27)) & 4294967295);
        let x13_28 = (x13_27 ^ x1_15);
        let x13_29 = ((al_wrap((x13_28 << 8)) | (x13_28 >> 24)) & 4294967295);
        let x9_15 = (al_wrap((x9_14 + x13_29)) & 4294967295);
        let x5_28 = (x5_27 ^ x9_15);
        let x5_29 = ((al_wrap((x5_28 << 7)) | (x5_28 >> 25)) & 4294967295);
        let x2_14 = (al_wrap((x2_13 + x6_25)) & 4294967295);
        let x14_26 = (x14_25 ^ x2_14);
        let x14_27 = ((al_wrap((x14_26 << 16)) | (x14_26 >> 16)) & 4294967295);
        let x10_14 = (al_wrap((x10_13 + x14_27)) & 4294967295);
        let x6_26 = (x6_25 ^ x10_14);
        let x6_27 = ((al_wrap((x6_26 << 12)) | (x6_26 >> 20)) & 4294967295);
        let x2_15 = (al_wrap((x2_14 + x6_27)) & 4294967295);
        let x14_28 = (x14_27 ^ x2_15);
        let x14_29 = ((al_wrap((x14_28 << 8)) | (x14_28 >> 24)) & 4294967295);
        let x10_15 = (al_wrap((x10_14 + x14_29)) & 4294967295);
        let x6_28 = (x6_27 ^ x10_15);
        let x6_29 = ((al_wrap((x6_28 << 7)) | (x6_28 >> 25)) & 4294967295);
        let x3_14 = (al_wrap((x3_13 + x7_25)) & 4294967295);
        let x15_26 = (x15_25 ^ x3_14);
        let x15_27 = ((al_wrap((x15_26 << 16)) | (x15_26 >> 16)) & 4294967295);
        let x11_14 = (al_wrap((x11_13 + x15_27)) & 4294967295);
        let x7_26 = (x7_25 ^ x11_14);
        let x7_27 = ((al_wrap((x7_26 << 12)) | (x7_26 >> 20)) & 4294967295);
        let x3_15 = (al_wrap((x3_14 + x7_27)) & 4294967295);
        let x15_28 = (x15_27 ^ x3_15);
        let x15_29 = ((al_wrap((x15_28 << 8)) | (x15_28 >> 24)) & 4294967295);
        let x11_15 = (al_wrap((x11_14 + x15_29)) & 4294967295);
        let x7_28 = (x7_27 ^ x11_15);
        let x7_29 = ((al_wrap((x7_28 << 7)) | (x7_28 >> 25)) & 4294967295);
        let x0_16 = (al_wrap((x0_15 + x5_29)) & 4294967295);
        let x15_30 = (x15_29 ^ x0_16);
        let x15_31 = ((al_wrap((x15_30 << 16)) | (x15_30 >> 16)) & 4294967295);
        let x10_16 = (al_wrap((x10_15 + x15_31)) & 4294967295);
        let x5_30 = (x5_29 ^ x10_16);
        let x5_31 = ((al_wrap((x5_30 << 12)) | (x5_30 >> 20)) & 4294967295);
        let x0_17 = (al_wrap((x0_16 + x5_31)) & 4294967295);
        let x15_32 = (x15_31 ^ x0_17);
        let x15_33 = ((al_wrap((x15_32 << 8)) | (x15_32 >> 24)) & 4294967295);
        let x10_17 = (al_wrap((x10_16 + x15_33)) & 4294967295);
        let x5_32 = (x5_31 ^ x10_17);
        let x5_33 = ((al_wrap((x5_32 << 7)) | (x5_32 >> 25)) & 4294967295);
        let x1_16 = (al_wrap((x1_15 + x6_29)) & 4294967295);
        let x12_30 = (x12_29 ^ x1_16);
        let x12_31 = ((al_wrap((x12_30 << 16)) | (x12_30 >> 16)) & 4294967295);
        let x11_16 = (al_wrap((x11_15 + x12_31)) & 4294967295);
        let x6_30 = (x6_29 ^ x11_16);
        let x6_31 = ((al_wrap((x6_30 << 12)) | (x6_30 >> 20)) & 4294967295);
        let x1_17 = (al_wrap((x1_16 + x6_31)) & 4294967295);
        let x12_32 = (x12_31 ^ x1_17);
        let x12_33 = ((al_wrap((x12_32 << 8)) | (x12_32 >> 24)) & 4294967295);
        let x11_17 = (al_wrap((x11_16 + x12_33)) & 4294967295);
        let x6_32 = (x6_31 ^ x11_17);
        let x6_33 = ((al_wrap((x6_32 << 7)) | (x6_32 >> 25)) & 4294967295);
        let x2_16 = (al_wrap((x2_15 + x7_29)) & 4294967295);
        let x13_30 = (x13_29 ^ x2_16);
        let x13_31 = ((al_wrap((x13_30 << 16)) | (x13_30 >> 16)) & 4294967295);
        let x8_16 = (al_wrap((x8_15 + x13_31)) & 4294967295);
        let x7_30 = (x7_29 ^ x8_16);
        let x7_31 = ((al_wrap((x7_30 << 12)) | (x7_30 >> 20)) & 4294967295);
        let x2_17 = (al_wrap((x2_16 + x7_31)) & 4294967295);
        let x13_32 = (x13_31 ^ x2_17);
        let x13_33 = ((al_wrap((x13_32 << 8)) | (x13_32 >> 24)) & 4294967295);
        let x8_17 = (al_wrap((x8_16 + x13_33)) & 4294967295);
        let x7_32 = (x7_31 ^ x8_17);
        let x7_33 = ((al_wrap((x7_32 << 7)) | (x7_32 >> 25)) & 4294967295);
        let x3_16 = (al_wrap((x3_15 + x4_29)) & 4294967295);
        let x14_30 = (x14_29 ^ x3_16);
        let x14_31 = ((al_wrap((x14_30 << 16)) | (x14_30 >> 16)) & 4294967295);
        let x9_16 = (al_wrap((x9_15 + x14_31)) & 4294967295);
        let x4_30 = (x4_29 ^ x9_16);
        let x4_31 = ((al_wrap((x4_30 << 12)) | (x4_30 >> 20)) & 4294967295);
        let x3_17 = (al_wrap((x3_16 + x4_31)) & 4294967295);
        let x14_32 = (x14_31 ^ x3_17);
        let x14_33 = ((al_wrap((x14_32 << 8)) | (x14_32 >> 24)) & 4294967295);
        let x9_17 = (al_wrap((x9_16 + x14_33)) & 4294967295);
        let x4_32 = (x4_31 ^ x9_17);
        let x4_33 = ((al_wrap((x4_32 << 7)) | (x4_32 >> 25)) & 4294967295);
        let x0_18 = (al_wrap((x0_17 + x4_33)) & 4294967295);
        let x12_34 = (x12_33 ^ x0_18);
        let x12_35 = ((al_wrap((x12_34 << 16)) | (x12_34 >> 16)) & 4294967295);
        let x8_18 = (al_wrap((x8_17 + x12_35)) & 4294967295);
        let x4_34 = (x4_33 ^ x8_18);
        let x4_35 = ((al_wrap((x4_34 << 12)) | (x4_34 >> 20)) & 4294967295);
        let x0_19 = (al_wrap((x0_18 + x4_35)) & 4294967295);
        let x12_36 = (x12_35 ^ x0_19);
        let x12_37 = ((al_wrap((x12_36 << 8)) | (x12_36 >> 24)) & 4294967295);
        let x8_19 = (al_wrap((x8_18 + x12_37)) & 4294967295);
        let x4_36 = (x4_35 ^ x8_19);
        let x4_37 = ((al_wrap((x4_36 << 7)) | (x4_36 >> 25)) & 4294967295);
        let x1_18 = (al_wrap((x1_17 + x5_33)) & 4294967295);
        let x13_34 = (x13_33 ^ x1_18);
        let x13_35 = ((al_wrap((x13_34 << 16)) | (x13_34 >> 16)) & 4294967295);
        let x9_18 = (al_wrap((x9_17 + x13_35)) & 4294967295);
        let x5_34 = (x5_33 ^ x9_18);
        let x5_35 = ((al_wrap((x5_34 << 12)) | (x5_34 >> 20)) & 4294967295);
        let x1_19 = (al_wrap((x1_18 + x5_35)) & 4294967295);
        let x13_36 = (x13_35 ^ x1_19);
        let x13_37 = ((al_wrap((x13_36 << 8)) | (x13_36 >> 24)) & 4294967295);
        let x9_19 = (al_wrap((x9_18 + x13_37)) & 4294967295);
        let x5_36 = (x5_35 ^ x9_19);
        let x5_37 = ((al_wrap((x5_36 << 7)) | (x5_36 >> 25)) & 4294967295);
        let x2_18 = (al_wrap((x2_17 + x6_33)) & 4294967295);
        let x14_34 = (x14_33 ^ x2_18);
        let x14_35 = ((al_wrap((x14_34 << 16)) | (x14_34 >> 16)) & 4294967295);
        let x10_18 = (al_wrap((x10_17 + x14_35)) & 4294967295);
        let x6_34 = (x6_33 ^ x10_18);
        let x6_35 = ((al_wrap((x6_34 << 12)) | (x6_34 >> 20)) & 4294967295);
        let x2_19 = (al_wrap((x2_18 + x6_35)) & 4294967295);
        let x14_36 = (x14_35 ^ x2_19);
        let x14_37 = ((al_wrap((x14_36 << 8)) | (x14_36 >> 24)) & 4294967295);
        let x10_19 = (al_wrap((x10_18 + x14_37)) & 4294967295);
        let x6_36 = (x6_35 ^ x10_19);
        let x6_37 = ((al_wrap((x6_36 << 7)) | (x6_36 >> 25)) & 4294967295);
        let x3_18 = (al_wrap((x3_17 + x7_33)) & 4294967295);
        let x15_34 = (x15_33 ^ x3_18);
        let x15_35 = ((al_wrap((x15_34 << 16)) | (x15_34 >> 16)) & 4294967295);
        let x11_18 = (al_wrap((x11_17 + x15_35)) & 4294967295);
        let x7_34 = (x7_33 ^ x11_18);
        let x7_35 = ((al_wrap((x7_34 << 12)) | (x7_34 >> 20)) & 4294967295);
        let x3_19 = (al_wrap((x3_18 + x7_35)) & 4294967295);
        let x15_36 = (x15_35 ^ x3_19);
        let x15_37 = ((al_wrap((x15_36 << 8)) | (x15_36 >> 24)) & 4294967295);
        let x11_19 = (al_wrap((x11_18 + x15_37)) & 4294967295);
        let x7_36 = (x7_35 ^ x11_19);
        let x7_37 = ((al_wrap((x7_36 << 7)) | (x7_36 >> 25)) & 4294967295);
        let x0_20 = (al_wrap((x0_19 + x5_37)) & 4294967295);
        let x15_38 = (x15_37 ^ x0_20);
        let x15_39 = ((al_wrap((x15_38 << 16)) | (x15_38 >> 16)) & 4294967295);
        let x10_20 = (al_wrap((x10_19 + x15_39)) & 4294967295);
        let x5_38 = (x5_37 ^ x10_20);
        let x5_39 = ((al_wrap((x5_38 << 12)) | (x5_38 >> 20)) & 4294967295);
        let x0_21 = (al_wrap((x0_20 + x5_39)) & 4294967295);
        let x15_40 = (x15_39 ^ x0_21);
        let x15_41 = ((al_wrap((x15_40 << 8)) | (x15_40 >> 24)) & 4294967295);
        let x10_21 = (al_wrap((x10_20 + x15_41)) & 4294967295);
        let x5_40 = (x5_39 ^ x10_21);
        let x5_41 = ((al_wrap((x5_40 << 7)) | (x5_40 >> 25)) & 4294967295);
        let x1_20 = (al_wrap((x1_19 + x6_37)) & 4294967295);
        let x12_38 = (x12_37 ^ x1_20);
        let x12_39 = ((al_wrap((x12_38 << 16)) | (x12_38 >> 16)) & 4294967295);
        let x11_20 = (al_wrap((x11_19 + x12_39)) & 4294967295);
        let x6_38 = (x6_37 ^ x11_20);
        let x6_39 = ((al_wrap((x6_38 << 12)) | (x6_38 >> 20)) & 4294967295);
        let x1_21 = (al_wrap((x1_20 + x6_39)) & 4294967295);
        let x12_40 = (x12_39 ^ x1_21);
        let x12_41 = ((al_wrap((x12_40 << 8)) | (x12_40 >> 24)) & 4294967295);
        let x11_21 = (al_wrap((x11_20 + x12_41)) & 4294967295);
        let x6_40 = (x6_39 ^ x11_21);
        let x6_41 = ((al_wrap((x6_40 << 7)) | (x6_40 >> 25)) & 4294967295);
        let x2_20 = (al_wrap((x2_19 + x7_37)) & 4294967295);
        let x13_38 = (x13_37 ^ x2_20);
        let x13_39 = ((al_wrap((x13_38 << 16)) | (x13_38 >> 16)) & 4294967295);
        let x8_20 = (al_wrap((x8_19 + x13_39)) & 4294967295);
        let x7_38 = (x7_37 ^ x8_20);
        let x7_39 = ((al_wrap((x7_38 << 12)) | (x7_38 >> 20)) & 4294967295);
        let x2_21 = (al_wrap((x2_20 + x7_39)) & 4294967295);
        let x13_40 = (x13_39 ^ x2_21);
        let x13_41 = ((al_wrap((x13_40 << 8)) | (x13_40 >> 24)) & 4294967295);
        let x8_21 = (al_wrap((x8_20 + x13_41)) & 4294967295);
        let x7_40 = (x7_39 ^ x8_21);
        let x7_41 = ((al_wrap((x7_40 << 7)) | (x7_40 >> 25)) & 4294967295);
        let x3_20 = (al_wrap((x3_19 + x4_37)) & 4294967295);
        let x14_38 = (x14_37 ^ x3_20);
        let x14_39 = ((al_wrap((x14_38 << 16)) | (x14_38 >> 16)) & 4294967295);
        let x9_20 = (al_wrap((x9_19 + x14_39)) & 4294967295);
        let x4_38 = (x4_37 ^ x9_20);
        let x4_39 = ((al_wrap((x4_38 << 12)) | (x4_38 >> 20)) & 4294967295);
        let x3_21 = (al_wrap((x3_20 + x4_39)) & 4294967295);
        let x14_40 = (x14_39 ^ x3_21);
        let x14_41 = ((al_wrap((x14_40 << 8)) | (x14_40 >> 24)) & 4294967295);
        let x9_21 = (al_wrap((x9_20 + x14_41)) & 4294967295);
        let x4_40 = (x4_39 ^ x9_21);
        let x4_41 = ((al_wrap((x4_40 << 7)) | (x4_40 >> 25)) & 4294967295);
        let x0_22 = (al_wrap((x0_21 + x4_41)) & 4294967295);
        let x12_42 = (x12_41 ^ x0_22);
        let x12_43 = ((al_wrap((x12_42 << 16)) | (x12_42 >> 16)) & 4294967295);
        let x8_22 = (al_wrap((x8_21 + x12_43)) & 4294967295);
        let x4_42 = (x4_41 ^ x8_22);
        let x4_43 = ((al_wrap((x4_42 << 12)) | (x4_42 >> 20)) & 4294967295);
        let x0_23 = (al_wrap((x0_22 + x4_43)) & 4294967295);
        let x12_44 = (x12_43 ^ x0_23);
        let x12_45 = ((al_wrap((x12_44 << 8)) | (x12_44 >> 24)) & 4294967295);
        let x8_23 = (al_wrap((x8_22 + x12_45)) & 4294967295);
        let x4_44 = (x4_43 ^ x8_23);
        let x4_45 = ((al_wrap((x4_44 << 7)) | (x4_44 >> 25)) & 4294967295);
        let x1_22 = (al_wrap((x1_21 + x5_41)) & 4294967295);
        let x13_42 = (x13_41 ^ x1_22);
        let x13_43 = ((al_wrap((x13_42 << 16)) | (x13_42 >> 16)) & 4294967295);
        let x9_22 = (al_wrap((x9_21 + x13_43)) & 4294967295);
        let x5_42 = (x5_41 ^ x9_22);
        let x5_43 = ((al_wrap((x5_42 << 12)) | (x5_42 >> 20)) & 4294967295);
        let x1_23 = (al_wrap((x1_22 + x5_43)) & 4294967295);
        let x13_44 = (x13_43 ^ x1_23);
        let x13_45 = ((al_wrap((x13_44 << 8)) | (x13_44 >> 24)) & 4294967295);
        let x9_23 = (al_wrap((x9_22 + x13_45)) & 4294967295);
        let x5_44 = (x5_43 ^ x9_23);
        let x5_45 = ((al_wrap((x5_44 << 7)) | (x5_44 >> 25)) & 4294967295);
        let x2_22 = (al_wrap((x2_21 + x6_41)) & 4294967295);
        let x14_42 = (x14_41 ^ x2_22);
        let x14_43 = ((al_wrap((x14_42 << 16)) | (x14_42 >> 16)) & 4294967295);
        let x10_22 = (al_wrap((x10_21 + x14_43)) & 4294967295);
        let x6_42 = (x6_41 ^ x10_22);
        let x6_43 = ((al_wrap((x6_42 << 12)) | (x6_42 >> 20)) & 4294967295);
        let x2_23 = (al_wrap((x2_22 + x6_43)) & 4294967295);
        let x14_44 = (x14_43 ^ x2_23);
        let x14_45 = ((al_wrap((x14_44 << 8)) | (x14_44 >> 24)) & 4294967295);
        let x10_23 = (al_wrap((x10_22 + x14_45)) & 4294967295);
        let x6_44 = (x6_43 ^ x10_23);
        let x6_45 = ((al_wrap((x6_44 << 7)) | (x6_44 >> 25)) & 4294967295);
        let x3_22 = (al_wrap((x3_21 + x7_41)) & 4294967295);
        let x15_42 = (x15_41 ^ x3_22);
        let x15_43 = ((al_wrap((x15_42 << 16)) | (x15_42 >> 16)) & 4294967295);
        let x11_22 = (al_wrap((x11_21 + x15_43)) & 4294967295);
        let x7_42 = (x7_41 ^ x11_22);
        let x7_43 = ((al_wrap((x7_42 << 12)) | (x7_42 >> 20)) & 4294967295);
        let x3_23 = (al_wrap((x3_22 + x7_43)) & 4294967295);
        let x15_44 = (x15_43 ^ x3_23);
        let x15_45 = ((al_wrap((x15_44 << 8)) | (x15_44 >> 24)) & 4294967295);
        let x11_23 = (al_wrap((x11_22 + x15_45)) & 4294967295);
        let x7_44 = (x7_43 ^ x11_23);
        let x7_45 = ((al_wrap((x7_44 << 7)) | (x7_44 >> 25)) & 4294967295);
        let x0_24 = (al_wrap((x0_23 + x5_45)) & 4294967295);
        let x15_46 = (x15_45 ^ x0_24);
        let x15_47 = ((al_wrap((x15_46 << 16)) | (x15_46 >> 16)) & 4294967295);
        let x10_24 = (al_wrap((x10_23 + x15_47)) & 4294967295);
        let x5_46 = (x5_45 ^ x10_24);
        let x5_47 = ((al_wrap((x5_46 << 12)) | (x5_46 >> 20)) & 4294967295);
        let x0_25 = (al_wrap((x0_24 + x5_47)) & 4294967295);
        let x15_48 = (x15_47 ^ x0_25);
        let x15_49 = ((al_wrap((x15_48 << 8)) | (x15_48 >> 24)) & 4294967295);
        let x10_25 = (al_wrap((x10_24 + x15_49)) & 4294967295);
        let x5_48 = (x5_47 ^ x10_25);
        let x5_49 = ((al_wrap((x5_48 << 7)) | (x5_48 >> 25)) & 4294967295);
        let x1_24 = (al_wrap((x1_23 + x6_45)) & 4294967295);
        let x12_46 = (x12_45 ^ x1_24);
        let x12_47 = ((al_wrap((x12_46 << 16)) | (x12_46 >> 16)) & 4294967295);
        let x11_24 = (al_wrap((x11_23 + x12_47)) & 4294967295);
        let x6_46 = (x6_45 ^ x11_24);
        let x6_47 = ((al_wrap((x6_46 << 12)) | (x6_46 >> 20)) & 4294967295);
        let x1_25 = (al_wrap((x1_24 + x6_47)) & 4294967295);
        let x12_48 = (x12_47 ^ x1_25);
        let x12_49 = ((al_wrap((x12_48 << 8)) | (x12_48 >> 24)) & 4294967295);
        let x11_25 = (al_wrap((x11_24 + x12_49)) & 4294967295);
        let x6_48 = (x6_47 ^ x11_25);
        let x6_49 = ((al_wrap((x6_48 << 7)) | (x6_48 >> 25)) & 4294967295);
        let x2_24 = (al_wrap((x2_23 + x7_45)) & 4294967295);
        let x13_46 = (x13_45 ^ x2_24);
        let x13_47 = ((al_wrap((x13_46 << 16)) | (x13_46 >> 16)) & 4294967295);
        let x8_24 = (al_wrap((x8_23 + x13_47)) & 4294967295);
        let x7_46 = (x7_45 ^ x8_24);
        let x7_47 = ((al_wrap((x7_46 << 12)) | (x7_46 >> 20)) & 4294967295);
        let x2_25 = (al_wrap((x2_24 + x7_47)) & 4294967295);
        let x13_48 = (x13_47 ^ x2_25);
        let x13_49 = ((al_wrap((x13_48 << 8)) | (x13_48 >> 24)) & 4294967295);
        let x8_25 = (al_wrap((x8_24 + x13_49)) & 4294967295);
        let x7_48 = (x7_47 ^ x8_25);
        let x7_49 = ((al_wrap((x7_48 << 7)) | (x7_48 >> 25)) & 4294967295);
        let x3_24 = (al_wrap((x3_23 + x4_45)) & 4294967295);
        let x14_46 = (x14_45 ^ x3_24);
        let x14_47 = ((al_wrap((x14_46 << 16)) | (x14_46 >> 16)) & 4294967295);
        let x9_24 = (al_wrap((x9_23 + x14_47)) & 4294967295);
        let x4_46 = (x4_45 ^ x9_24);
        let x4_47 = ((al_wrap((x4_46 << 12)) | (x4_46 >> 20)) & 4294967295);
        let x3_25 = (al_wrap((x3_24 + x4_47)) & 4294967295);
        let x14_48 = (x14_47 ^ x3_25);
        let x14_49 = ((al_wrap((x14_48 << 8)) | (x14_48 >> 24)) & 4294967295);
        let x9_25 = (al_wrap((x9_24 + x14_49)) & 4294967295);
        let x4_48 = (x4_47 ^ x9_25);
        let x4_49 = ((al_wrap((x4_48 << 7)) | (x4_48 >> 25)) & 4294967295);
        let x0_26 = (al_wrap((x0_25 + x4_49)) & 4294967295);
        let x12_50 = (x12_49 ^ x0_26);
        let x12_51 = ((al_wrap((x12_50 << 16)) | (x12_50 >> 16)) & 4294967295);
        let x8_26 = (al_wrap((x8_25 + x12_51)) & 4294967295);
        let x4_50 = (x4_49 ^ x8_26);
        let x4_51 = ((al_wrap((x4_50 << 12)) | (x4_50 >> 20)) & 4294967295);
        let x0_27 = (al_wrap((x0_26 + x4_51)) & 4294967295);
        let x12_52 = (x12_51 ^ x0_27);
        let x12_53 = ((al_wrap((x12_52 << 8)) | (x12_52 >> 24)) & 4294967295);
        let x8_27 = (al_wrap((x8_26 + x12_53)) & 4294967295);
        let x4_52 = (x4_51 ^ x8_27);
        let x4_53 = ((al_wrap((x4_52 << 7)) | (x4_52 >> 25)) & 4294967295);
        let x1_26 = (al_wrap((x1_25 + x5_49)) & 4294967295);
        let x13_50 = (x13_49 ^ x1_26);
        let x13_51 = ((al_wrap((x13_50 << 16)) | (x13_50 >> 16)) & 4294967295);
        let x9_26 = (al_wrap((x9_25 + x13_51)) & 4294967295);
        let x5_50 = (x5_49 ^ x9_26);
        let x5_51 = ((al_wrap((x5_50 << 12)) | (x5_50 >> 20)) & 4294967295);
        let x1_27 = (al_wrap((x1_26 + x5_51)) & 4294967295);
        let x13_52 = (x13_51 ^ x1_27);
        let x13_53 = ((al_wrap((x13_52 << 8)) | (x13_52 >> 24)) & 4294967295);
        let x9_27 = (al_wrap((x9_26 + x13_53)) & 4294967295);
        let x5_52 = (x5_51 ^ x9_27);
        let x5_53 = ((al_wrap((x5_52 << 7)) | (x5_52 >> 25)) & 4294967295);
        let x2_26 = (al_wrap((x2_25 + x6_49)) & 4294967295);
        let x14_50 = (x14_49 ^ x2_26);
        let x14_51 = ((al_wrap((x14_50 << 16)) | (x14_50 >> 16)) & 4294967295);
        let x10_26 = (al_wrap((x10_25 + x14_51)) & 4294967295);
        let x6_50 = (x6_49 ^ x10_26);
        let x6_51 = ((al_wrap((x6_50 << 12)) | (x6_50 >> 20)) & 4294967295);
        let x2_27 = (al_wrap((x2_26 + x6_51)) & 4294967295);
        let x14_52 = (x14_51 ^ x2_27);
        let x14_53 = ((al_wrap((x14_52 << 8)) | (x14_52 >> 24)) & 4294967295);
        let x10_27 = (al_wrap((x10_26 + x14_53)) & 4294967295);
        let x6_52 = (x6_51 ^ x10_27);
        let x6_53 = ((al_wrap((x6_52 << 7)) | (x6_52 >> 25)) & 4294967295);
        let x3_26 = (al_wrap((x3_25 + x7_49)) & 4294967295);
        let x15_50 = (x15_49 ^ x3_26);
        let x15_51 = ((al_wrap((x15_50 << 16)) | (x15_50 >> 16)) & 4294967295);
        let x11_26 = (al_wrap((x11_25 + x15_51)) & 4294967295);
        let x7_50 = (x7_49 ^ x11_26);
        let x7_51 = ((al_wrap((x7_50 << 12)) | (x7_50 >> 20)) & 4294967295);
        let x3_27 = (al_wrap((x3_26 + x7_51)) & 4294967295);
        let x15_52 = (x15_51 ^ x3_27);
        let x15_53 = ((al_wrap((x15_52 << 8)) | (x15_52 >> 24)) & 4294967295);
        let x11_27 = (al_wrap((x11_26 + x15_53)) & 4294967295);
        let x7_52 = (x7_51 ^ x11_27);
        let x7_53 = ((al_wrap((x7_52 << 7)) | (x7_52 >> 25)) & 4294967295);
        let x0_28 = (al_wrap((x0_27 + x5_53)) & 4294967295);
        let x15_54 = (x15_53 ^ x0_28);
        let x15_55 = ((al_wrap((x15_54 << 16)) | (x15_54 >> 16)) & 4294967295);
        let x10_28 = (al_wrap((x10_27 + x15_55)) & 4294967295);
        let x5_54 = (x5_53 ^ x10_28);
        let x5_55 = ((al_wrap((x5_54 << 12)) | (x5_54 >> 20)) & 4294967295);
        let x0_29 = (al_wrap((x0_28 + x5_55)) & 4294967295);
        let x15_56 = (x15_55 ^ x0_29);
        let x15_57 = ((al_wrap((x15_56 << 8)) | (x15_56 >> 24)) & 4294967295);
        let x10_29 = (al_wrap((x10_28 + x15_57)) & 4294967295);
        let x5_56 = (x5_55 ^ x10_29);
        let x5_57 = ((al_wrap((x5_56 << 7)) | (x5_56 >> 25)) & 4294967295);
        let x1_28 = (al_wrap((x1_27 + x6_53)) & 4294967295);
        let x12_54 = (x12_53 ^ x1_28);
        let x12_55 = ((al_wrap((x12_54 << 16)) | (x12_54 >> 16)) & 4294967295);
        let x11_28 = (al_wrap((x11_27 + x12_55)) & 4294967295);
        let x6_54 = (x6_53 ^ x11_28);
        let x6_55 = ((al_wrap((x6_54 << 12)) | (x6_54 >> 20)) & 4294967295);
        let x1_29 = (al_wrap((x1_28 + x6_55)) & 4294967295);
        let x12_56 = (x12_55 ^ x1_29);
        let x12_57 = ((al_wrap((x12_56 << 8)) | (x12_56 >> 24)) & 4294967295);
        let x11_29 = (al_wrap((x11_28 + x12_57)) & 4294967295);
        let x6_56 = (x6_55 ^ x11_29);
        let x6_57 = ((al_wrap((x6_56 << 7)) | (x6_56 >> 25)) & 4294967295);
        let x2_28 = (al_wrap((x2_27 + x7_53)) & 4294967295);
        let x13_54 = (x13_53 ^ x2_28);
        let x13_55 = ((al_wrap((x13_54 << 16)) | (x13_54 >> 16)) & 4294967295);
        let x8_28 = (al_wrap((x8_27 + x13_55)) & 4294967295);
        let x7_54 = (x7_53 ^ x8_28);
        let x7_55 = ((al_wrap((x7_54 << 12)) | (x7_54 >> 20)) & 4294967295);
        let x2_29 = (al_wrap((x2_28 + x7_55)) & 4294967295);
        let x13_56 = (x13_55 ^ x2_29);
        let x13_57 = ((al_wrap((x13_56 << 8)) | (x13_56 >> 24)) & 4294967295);
        let x8_29 = (al_wrap((x8_28 + x13_57)) & 4294967295);
        let x7_56 = (x7_55 ^ x8_29);
        let x7_57 = ((al_wrap((x7_56 << 7)) | (x7_56 >> 25)) & 4294967295);
        let x3_28 = (al_wrap((x3_27 + x4_53)) & 4294967295);
        let x14_54 = (x14_53 ^ x3_28);
        let x14_55 = ((al_wrap((x14_54 << 16)) | (x14_54 >> 16)) & 4294967295);
        let x9_28 = (al_wrap((x9_27 + x14_55)) & 4294967295);
        let x4_54 = (x4_53 ^ x9_28);
        let x4_55 = ((al_wrap((x4_54 << 12)) | (x4_54 >> 20)) & 4294967295);
        let x3_29 = (al_wrap((x3_28 + x4_55)) & 4294967295);
        let x14_56 = (x14_55 ^ x3_29);
        let x14_57 = ((al_wrap((x14_56 << 8)) | (x14_56 >> 24)) & 4294967295);
        let x9_29 = (al_wrap((x9_28 + x14_57)) & 4294967295);
        let x4_56 = (x4_55 ^ x9_29);
        let x4_57 = ((al_wrap((x4_56 << 7)) | (x4_56 >> 25)) & 4294967295);
        let x0_30 = (al_wrap((x0_29 + x4_57)) & 4294967295);
        let x12_58 = (x12_57 ^ x0_30);
        let x12_59 = ((al_wrap((x12_58 << 16)) | (x12_58 >> 16)) & 4294967295);
        let x8_30 = (al_wrap((x8_29 + x12_59)) & 4294967295);
        let x4_58 = (x4_57 ^ x8_30);
        let x4_59 = ((al_wrap((x4_58 << 12)) | (x4_58 >> 20)) & 4294967295);
        let x0_31 = (al_wrap((x0_30 + x4_59)) & 4294967295);
        let x12_60 = (x12_59 ^ x0_31);
        let x12_61 = ((al_wrap((x12_60 << 8)) | (x12_60 >> 24)) & 4294967295);
        let x8_31 = (al_wrap((x8_30 + x12_61)) & 4294967295);
        let x4_60 = (x4_59 ^ x8_31);
        let x4_61 = ((al_wrap((x4_60 << 7)) | (x4_60 >> 25)) & 4294967295);
        let x1_30 = (al_wrap((x1_29 + x5_57)) & 4294967295);
        let x13_58 = (x13_57 ^ x1_30);
        let x13_59 = ((al_wrap((x13_58 << 16)) | (x13_58 >> 16)) & 4294967295);
        let x9_30 = (al_wrap((x9_29 + x13_59)) & 4294967295);
        let x5_58 = (x5_57 ^ x9_30);
        let x5_59 = ((al_wrap((x5_58 << 12)) | (x5_58 >> 20)) & 4294967295);
        let x1_31 = (al_wrap((x1_30 + x5_59)) & 4294967295);
        let x13_60 = (x13_59 ^ x1_31);
        let x13_61 = ((al_wrap((x13_60 << 8)) | (x13_60 >> 24)) & 4294967295);
        let x9_31 = (al_wrap((x9_30 + x13_61)) & 4294967295);
        let x5_60 = (x5_59 ^ x9_31);
        let x5_61 = ((al_wrap((x5_60 << 7)) | (x5_60 >> 25)) & 4294967295);
        let x2_30 = (al_wrap((x2_29 + x6_57)) & 4294967295);
        let x14_58 = (x14_57 ^ x2_30);
        let x14_59 = ((al_wrap((x14_58 << 16)) | (x14_58 >> 16)) & 4294967295);
        let x10_30 = (al_wrap((x10_29 + x14_59)) & 4294967295);
        let x6_58 = (x6_57 ^ x10_30);
        let x6_59 = ((al_wrap((x6_58 << 12)) | (x6_58 >> 20)) & 4294967295);
        let x2_31 = (al_wrap((x2_30 + x6_59)) & 4294967295);
        let x14_60 = (x14_59 ^ x2_31);
        let x14_61 = ((al_wrap((x14_60 << 8)) | (x14_60 >> 24)) & 4294967295);
        let x10_31 = (al_wrap((x10_30 + x14_61)) & 4294967295);
        let x6_60 = (x6_59 ^ x10_31);
        let x6_61 = ((al_wrap((x6_60 << 7)) | (x6_60 >> 25)) & 4294967295);
        let x3_30 = (al_wrap((x3_29 + x7_57)) & 4294967295);
        let x15_58 = (x15_57 ^ x3_30);
        let x15_59 = ((al_wrap((x15_58 << 16)) | (x15_58 >> 16)) & 4294967295);
        let x11_30 = (al_wrap((x11_29 + x15_59)) & 4294967295);
        let x7_58 = (x7_57 ^ x11_30);
        let x7_59 = ((al_wrap((x7_58 << 12)) | (x7_58 >> 20)) & 4294967295);
        let x3_31 = (al_wrap((x3_30 + x7_59)) & 4294967295);
        let x15_60 = (x15_59 ^ x3_31);
        let x15_61 = ((al_wrap((x15_60 << 8)) | (x15_60 >> 24)) & 4294967295);
        let x11_31 = (al_wrap((x11_30 + x15_61)) & 4294967295);
        let x7_60 = (x7_59 ^ x11_31);
        let x7_61 = ((al_wrap((x7_60 << 7)) | (x7_60 >> 25)) & 4294967295);
        let x0_32 = (al_wrap((x0_31 + x5_61)) & 4294967295);
        let x15_62 = (x15_61 ^ x0_32);
        let x15_63 = ((al_wrap((x15_62 << 16)) | (x15_62 >> 16)) & 4294967295);
        let x10_32 = (al_wrap((x10_31 + x15_63)) & 4294967295);
        let x5_62 = (x5_61 ^ x10_32);
        let x5_63 = ((al_wrap((x5_62 << 12)) | (x5_62 >> 20)) & 4294967295);
        let x0_33 = (al_wrap((x0_32 + x5_63)) & 4294967295);
        let x15_64 = (x15_63 ^ x0_33);
        let x15_65 = ((al_wrap((x15_64 << 8)) | (x15_64 >> 24)) & 4294967295);
        let x10_33 = (al_wrap((x10_32 + x15_65)) & 4294967295);
        let x5_64 = (x5_63 ^ x10_33);
        let x5_65 = ((al_wrap((x5_64 << 7)) | (x5_64 >> 25)) & 4294967295);
        let x1_32 = (al_wrap((x1_31 + x6_61)) & 4294967295);
        let x12_62 = (x12_61 ^ x1_32);
        let x12_63 = ((al_wrap((x12_62 << 16)) | (x12_62 >> 16)) & 4294967295);
        let x11_32 = (al_wrap((x11_31 + x12_63)) & 4294967295);
        let x6_62 = (x6_61 ^ x11_32);
        let x6_63 = ((al_wrap((x6_62 << 12)) | (x6_62 >> 20)) & 4294967295);
        let x1_33 = (al_wrap((x1_32 + x6_63)) & 4294967295);
        let x12_64 = (x12_63 ^ x1_33);
        let x12_65 = ((al_wrap((x12_64 << 8)) | (x12_64 >> 24)) & 4294967295);
        let x11_33 = (al_wrap((x11_32 + x12_65)) & 4294967295);
        let x6_64 = (x6_63 ^ x11_33);
        let x6_65 = ((al_wrap((x6_64 << 7)) | (x6_64 >> 25)) & 4294967295);
        let x2_32 = (al_wrap((x2_31 + x7_61)) & 4294967295);
        let x13_62 = (x13_61 ^ x2_32);
        let x13_63 = ((al_wrap((x13_62 << 16)) | (x13_62 >> 16)) & 4294967295);
        let x8_32 = (al_wrap((x8_31 + x13_63)) & 4294967295);
        let x7_62 = (x7_61 ^ x8_32);
        let x7_63 = ((al_wrap((x7_62 << 12)) | (x7_62 >> 20)) & 4294967295);
        let x2_33 = (al_wrap((x2_32 + x7_63)) & 4294967295);
        let x13_64 = (x13_63 ^ x2_33);
        let x13_65 = ((al_wrap((x13_64 << 8)) | (x13_64 >> 24)) & 4294967295);
        let x8_33 = (al_wrap((x8_32 + x13_65)) & 4294967295);
        let x7_64 = (x7_63 ^ x8_33);
        let x7_65 = ((al_wrap((x7_64 << 7)) | (x7_64 >> 25)) & 4294967295);
        let x3_32 = (al_wrap((x3_31 + x4_61)) & 4294967295);
        let x14_62 = (x14_61 ^ x3_32);
        let x14_63 = ((al_wrap((x14_62 << 16)) | (x14_62 >> 16)) & 4294967295);
        let x9_32 = (al_wrap((x9_31 + x14_63)) & 4294967295);
        let x4_62 = (x4_61 ^ x9_32);
        let x4_63 = ((al_wrap((x4_62 << 12)) | (x4_62 >> 20)) & 4294967295);
        let x3_33 = (al_wrap((x3_32 + x4_63)) & 4294967295);
        let x14_64 = (x14_63 ^ x3_33);
        let x14_65 = ((al_wrap((x14_64 << 8)) | (x14_64 >> 24)) & 4294967295);
        let x9_33 = (al_wrap((x9_32 + x14_65)) & 4294967295);
        let x4_64 = (x4_63 ^ x9_33);
        let x4_65 = ((al_wrap((x4_64 << 7)) | (x4_64 >> 25)) & 4294967295);
        let x0_34 = (al_wrap((x0_33 + x4_65)) & 4294967295);
        let x12_66 = (x12_65 ^ x0_34);
        let x12_67 = ((al_wrap((x12_66 << 16)) | (x12_66 >> 16)) & 4294967295);
        let x8_34 = (al_wrap((x8_33 + x12_67)) & 4294967295);
        let x4_66 = (x4_65 ^ x8_34);
        let x4_67 = ((al_wrap((x4_66 << 12)) | (x4_66 >> 20)) & 4294967295);
        let x0_35 = (al_wrap((x0_34 + x4_67)) & 4294967295);
        let x12_68 = (x12_67 ^ x0_35);
        let x12_69 = ((al_wrap((x12_68 << 8)) | (x12_68 >> 24)) & 4294967295);
        let x8_35 = (al_wrap((x8_34 + x12_69)) & 4294967295);
        let x4_68 = (x4_67 ^ x8_35);
        let x4_69 = ((al_wrap((x4_68 << 7)) | (x4_68 >> 25)) & 4294967295);
        let x1_34 = (al_wrap((x1_33 + x5_65)) & 4294967295);
        let x13_66 = (x13_65 ^ x1_34);
        let x13_67 = ((al_wrap((x13_66 << 16)) | (x13_66 >> 16)) & 4294967295);
        let x9_34 = (al_wrap((x9_33 + x13_67)) & 4294967295);
        let x5_66 = (x5_65 ^ x9_34);
        let x5_67 = ((al_wrap((x5_66 << 12)) | (x5_66 >> 20)) & 4294967295);
        let x1_35 = (al_wrap((x1_34 + x5_67)) & 4294967295);
        let x13_68 = (x13_67 ^ x1_35);
        let x13_69 = ((al_wrap((x13_68 << 8)) | (x13_68 >> 24)) & 4294967295);
        let x9_35 = (al_wrap((x9_34 + x13_69)) & 4294967295);
        let x5_68 = (x5_67 ^ x9_35);
        let x5_69 = ((al_wrap((x5_68 << 7)) | (x5_68 >> 25)) & 4294967295);
        let x2_34 = (al_wrap((x2_33 + x6_65)) & 4294967295);
        let x14_66 = (x14_65 ^ x2_34);
        let x14_67 = ((al_wrap((x14_66 << 16)) | (x14_66 >> 16)) & 4294967295);
        let x10_34 = (al_wrap((x10_33 + x14_67)) & 4294967295);
        let x6_66 = (x6_65 ^ x10_34);
        let x6_67 = ((al_wrap((x6_66 << 12)) | (x6_66 >> 20)) & 4294967295);
        let x2_35 = (al_wrap((x2_34 + x6_67)) & 4294967295);
        let x14_68 = (x14_67 ^ x2_35);
        let x14_69 = ((al_wrap((x14_68 << 8)) | (x14_68 >> 24)) & 4294967295);
        let x10_35 = (al_wrap((x10_34 + x14_69)) & 4294967295);
        let x6_68 = (x6_67 ^ x10_35);
        let x6_69 = ((al_wrap((x6_68 << 7)) | (x6_68 >> 25)) & 4294967295);
        let x3_34 = (al_wrap((x3_33 + x7_65)) & 4294967295);
        let x15_66 = (x15_65 ^ x3_34);
        let x15_67 = ((al_wrap((x15_66 << 16)) | (x15_66 >> 16)) & 4294967295);
        let x11_34 = (al_wrap((x11_33 + x15_67)) & 4294967295);
        let x7_66 = (x7_65 ^ x11_34);
        let x7_67 = ((al_wrap((x7_66 << 12)) | (x7_66 >> 20)) & 4294967295);
        let x3_35 = (al_wrap((x3_34 + x7_67)) & 4294967295);
        let x15_68 = (x15_67 ^ x3_35);
        let x15_69 = ((al_wrap((x15_68 << 8)) | (x15_68 >> 24)) & 4294967295);
        let x11_35 = (al_wrap((x11_34 + x15_69)) & 4294967295);
        let x7_68 = (x7_67 ^ x11_35);
        let x7_69 = ((al_wrap((x7_68 << 7)) | (x7_68 >> 25)) & 4294967295);
        let x0_36 = (al_wrap((x0_35 + x5_69)) & 4294967295);
        let x15_70 = (x15_69 ^ x0_36);
        let x15_71 = ((al_wrap((x15_70 << 16)) | (x15_70 >> 16)) & 4294967295);
        let x10_36 = (al_wrap((x10_35 + x15_71)) & 4294967295);
        let x5_70 = (x5_69 ^ x10_36);
        let x5_71 = ((al_wrap((x5_70 << 12)) | (x5_70 >> 20)) & 4294967295);
        let x0_37 = (al_wrap((x0_36 + x5_71)) & 4294967295);
        let x15_72 = (x15_71 ^ x0_37);
        let x15_73 = ((al_wrap((x15_72 << 8)) | (x15_72 >> 24)) & 4294967295);
        let x10_37 = (al_wrap((x10_36 + x15_73)) & 4294967295);
        let x5_72 = (x5_71 ^ x10_37);
        let x5_73 = ((al_wrap((x5_72 << 7)) | (x5_72 >> 25)) & 4294967295);
        let x1_36 = (al_wrap((x1_35 + x6_69)) & 4294967295);
        let x12_70 = (x12_69 ^ x1_36);
        let x12_71 = ((al_wrap((x12_70 << 16)) | (x12_70 >> 16)) & 4294967295);
        let x11_36 = (al_wrap((x11_35 + x12_71)) & 4294967295);
        let x6_70 = (x6_69 ^ x11_36);
        let x6_71 = ((al_wrap((x6_70 << 12)) | (x6_70 >> 20)) & 4294967295);
        let x1_37 = (al_wrap((x1_36 + x6_71)) & 4294967295);
        let x12_72 = (x12_71 ^ x1_37);
        let x12_73 = ((al_wrap((x12_72 << 8)) | (x12_72 >> 24)) & 4294967295);
        let x11_37 = (al_wrap((x11_36 + x12_73)) & 4294967295);
        let x6_72 = (x6_71 ^ x11_37);
        let x6_73 = ((al_wrap((x6_72 << 7)) | (x6_72 >> 25)) & 4294967295);
        let x2_36 = (al_wrap((x2_35 + x7_69)) & 4294967295);
        let x13_70 = (x13_69 ^ x2_36);
        let x13_71 = ((al_wrap((x13_70 << 16)) | (x13_70 >> 16)) & 4294967295);
        let x8_36 = (al_wrap((x8_35 + x13_71)) & 4294967295);
        let x7_70 = (x7_69 ^ x8_36);
        let x7_71 = ((al_wrap((x7_70 << 12)) | (x7_70 >> 20)) & 4294967295);
        let x2_37 = (al_wrap((x2_36 + x7_71)) & 4294967295);
        let x13_72 = (x13_71 ^ x2_37);
        let x13_73 = ((al_wrap((x13_72 << 8)) | (x13_72 >> 24)) & 4294967295);
        let x8_37 = (al_wrap((x8_36 + x13_73)) & 4294967295);
        let x7_72 = (x7_71 ^ x8_37);
        let x7_73 = ((al_wrap((x7_72 << 7)) | (x7_72 >> 25)) & 4294967295);
        let x3_36 = (al_wrap((x3_35 + x4_69)) & 4294967295);
        let x14_70 = (x14_69 ^ x3_36);
        let x14_71 = ((al_wrap((x14_70 << 16)) | (x14_70 >> 16)) & 4294967295);
        let x9_36 = (al_wrap((x9_35 + x14_71)) & 4294967295);
        let x4_70 = (x4_69 ^ x9_36);
        let x4_71 = ((al_wrap((x4_70 << 12)) | (x4_70 >> 20)) & 4294967295);
        let x3_37 = (al_wrap((x3_36 + x4_71)) & 4294967295);
        let x14_72 = (x14_71 ^ x3_37);
        let x14_73 = ((al_wrap((x14_72 << 8)) | (x14_72 >> 24)) & 4294967295);
        let x9_37 = (al_wrap((x9_36 + x14_73)) & 4294967295);
        let x4_72 = (x4_71 ^ x9_37);
        let x4_73 = ((al_wrap((x4_72 << 7)) | (x4_72 >> 25)) & 4294967295);
        let x0_38 = (al_wrap((x0_37 + x4_73)) & 4294967295);
        let x12_74 = (x12_73 ^ x0_38);
        let x12_75 = ((al_wrap((x12_74 << 16)) | (x12_74 >> 16)) & 4294967295);
        let x8_38 = (al_wrap((x8_37 + x12_75)) & 4294967295);
        let x4_74 = (x4_73 ^ x8_38);
        let x4_75 = ((al_wrap((x4_74 << 12)) | (x4_74 >> 20)) & 4294967295);
        let x0_39 = (al_wrap((x0_38 + x4_75)) & 4294967295);
        let x12_76 = (x12_75 ^ x0_39);
        let x12_77 = ((al_wrap((x12_76 << 8)) | (x12_76 >> 24)) & 4294967295);
        let x8_39 = (al_wrap((x8_38 + x12_77)) & 4294967295);
        let x4_76 = (x4_75 ^ x8_39);
        let x4_77 = ((al_wrap((x4_76 << 7)) | (x4_76 >> 25)) & 4294967295);
        let x1_38 = (al_wrap((x1_37 + x5_73)) & 4294967295);
        let x13_74 = (x13_73 ^ x1_38);
        let x13_75 = ((al_wrap((x13_74 << 16)) | (x13_74 >> 16)) & 4294967295);
        let x9_38 = (al_wrap((x9_37 + x13_75)) & 4294967295);
        let x5_74 = (x5_73 ^ x9_38);
        let x5_75 = ((al_wrap((x5_74 << 12)) | (x5_74 >> 20)) & 4294967295);
        let x1_39 = (al_wrap((x1_38 + x5_75)) & 4294967295);
        let x13_76 = (x13_75 ^ x1_39);
        let x13_77 = ((al_wrap((x13_76 << 8)) | (x13_76 >> 24)) & 4294967295);
        let x9_39 = (al_wrap((x9_38 + x13_77)) & 4294967295);
        let x5_76 = (x5_75 ^ x9_39);
        let x5_77 = ((al_wrap((x5_76 << 7)) | (x5_76 >> 25)) & 4294967295);
        let x2_38 = (al_wrap((x2_37 + x6_73)) & 4294967295);
        let x14_74 = (x14_73 ^ x2_38);
        let x14_75 = ((al_wrap((x14_74 << 16)) | (x14_74 >> 16)) & 4294967295);
        let x10_38 = (al_wrap((x10_37 + x14_75)) & 4294967295);
        let x6_74 = (x6_73 ^ x10_38);
        let x6_75 = ((al_wrap((x6_74 << 12)) | (x6_74 >> 20)) & 4294967295);
        let x2_39 = (al_wrap((x2_38 + x6_75)) & 4294967295);
        let x14_76 = (x14_75 ^ x2_39);
        let x14_77 = ((al_wrap((x14_76 << 8)) | (x14_76 >> 24)) & 4294967295);
        let x10_39 = (al_wrap((x10_38 + x14_77)) & 4294967295);
        let x6_76 = (x6_75 ^ x10_39);
        let x6_77 = ((al_wrap((x6_76 << 7)) | (x6_76 >> 25)) & 4294967295);
        let x3_38 = (al_wrap((x3_37 + x7_73)) & 4294967295);
        let x15_74 = (x15_73 ^ x3_38);
        let x15_75 = ((al_wrap((x15_74 << 16)) | (x15_74 >> 16)) & 4294967295);
        let x11_38 = (al_wrap((x11_37 + x15_75)) & 4294967295);
        let x7_74 = (x7_73 ^ x11_38);
        let x7_75 = ((al_wrap((x7_74 << 12)) | (x7_74 >> 20)) & 4294967295);
        let x3_39 = (al_wrap((x3_38 + x7_75)) & 4294967295);
        let x15_76 = (x15_75 ^ x3_39);
        let x15_77 = ((al_wrap((x15_76 << 8)) | (x15_76 >> 24)) & 4294967295);
        let x11_39 = (al_wrap((x11_38 + x15_77)) & 4294967295);
        let x7_76 = (x7_75 ^ x11_39);
        let x7_77 = ((al_wrap((x7_76 << 7)) | (x7_76 >> 25)) & 4294967295);
        let x0_40 = (al_wrap((x0_39 + x5_77)) & 4294967295);
        let x15_78 = (x15_77 ^ x0_40);
        let x15_79 = ((al_wrap((x15_78 << 16)) | (x15_78 >> 16)) & 4294967295);
        let x10_40 = (al_wrap((x10_39 + x15_79)) & 4294967295);
        let x5_78 = (x5_77 ^ x10_40);
        let x5_79 = ((al_wrap((x5_78 << 12)) | (x5_78 >> 20)) & 4294967295);
        let x0_41 = (al_wrap((x0_40 + x5_79)) & 4294967295);
        let x15_80 = (x15_79 ^ x0_41);
        let x15_81 = ((al_wrap((x15_80 << 8)) | (x15_80 >> 24)) & 4294967295);
        let x10_41 = (al_wrap((x10_40 + x15_81)) & 4294967295);
        let x5_80 = (x5_79 ^ x10_41);
        let x5_81 = ((al_wrap((x5_80 << 7)) | (x5_80 >> 25)) & 4294967295);
        let x1_40 = (al_wrap((x1_39 + x6_77)) & 4294967295);
        let x12_78 = (x12_77 ^ x1_40);
        let x12_79 = ((al_wrap((x12_78 << 16)) | (x12_78 >> 16)) & 4294967295);
        let x11_40 = (al_wrap((x11_39 + x12_79)) & 4294967295);
        let x6_78 = (x6_77 ^ x11_40);
        let x6_79 = ((al_wrap((x6_78 << 12)) | (x6_78 >> 20)) & 4294967295);
        let x1_41 = (al_wrap((x1_40 + x6_79)) & 4294967295);
        let x12_80 = (x12_79 ^ x1_41);
        let x12_81 = ((al_wrap((x12_80 << 8)) | (x12_80 >> 24)) & 4294967295);
        let x11_41 = (al_wrap((x11_40 + x12_81)) & 4294967295);
        let x6_80 = (x6_79 ^ x11_41);
        let x6_81 = ((al_wrap((x6_80 << 7)) | (x6_80 >> 25)) & 4294967295);
        let x2_40 = (al_wrap((x2_39 + x7_77)) & 4294967295);
        let x13_78 = (x13_77 ^ x2_40);
        let x13_79 = ((al_wrap((x13_78 << 16)) | (x13_78 >> 16)) & 4294967295);
        let x8_40 = (al_wrap((x8_39 + x13_79)) & 4294967295);
        let x7_78 = (x7_77 ^ x8_40);
        let x7_79 = ((al_wrap((x7_78 << 12)) | (x7_78 >> 20)) & 4294967295);
        let x2_41 = (al_wrap((x2_40 + x7_79)) & 4294967295);
        let x13_80 = (x13_79 ^ x2_41);
        let x13_81 = ((al_wrap((x13_80 << 8)) | (x13_80 >> 24)) & 4294967295);
        let x8_41 = (al_wrap((x8_40 + x13_81)) & 4294967295);
        let x7_80 = (x7_79 ^ x8_41);
        let x7_81 = ((al_wrap((x7_80 << 7)) | (x7_80 >> 25)) & 4294967295);
        let x3_40 = (al_wrap((x3_39 + x4_77)) & 4294967295);
        let x14_78 = (x14_77 ^ x3_40);
        let x14_79 = ((al_wrap((x14_78 << 16)) | (x14_78 >> 16)) & 4294967295);
        let x9_40 = (al_wrap((x9_39 + x14_79)) & 4294967295);
        let x4_78 = (x4_77 ^ x9_40);
        let x4_79 = ((al_wrap((x4_78 << 12)) | (x4_78 >> 20)) & 4294967295);
        let x3_41 = (al_wrap((x3_40 + x4_79)) & 4294967295);
        let x14_80 = (x14_79 ^ x3_41);
        let x14_81 = ((al_wrap((x14_80 << 8)) | (x14_80 >> 24)) & 4294967295);
        let x9_41 = (al_wrap((x9_40 + x14_81)) & 4294967295);
        let x4_80 = (x4_79 ^ x9_41);
        let x4_81 = ((al_wrap((x4_80 << 7)) | (x4_80 >> 25)) & 4294967295);
        concat(bytes_u32((al_wrap((x0_41 + 1634760805)) ^ bytes_u32_at(data, off))), bytes_u32((al_wrap((x1_41 + 857760878)) ^ bytes_u32_at(data, al_wrap((off + 4))))), bytes_u32((al_wrap((x2_41 + 2036477234)) ^ bytes_u32_at(data, al_wrap((off + 8))))), bytes_u32((al_wrap((x3_41 + 1797285236)) ^ bytes_u32_at(data, al_wrap((off + 12))))), bytes_u32((al_wrap((x4_81 + k0)) ^ bytes_u32_at(data, al_wrap((off + 16))))), bytes_u32((al_wrap((x5_81 + k1)) ^ bytes_u32_at(data, al_wrap((off + 20))))), bytes_u32((al_wrap((x6_81 + k2)) ^ bytes_u32_at(data, al_wrap((off + 24))))), bytes_u32((al_wrap((x7_81 + k3)) ^ bytes_u32_at(data, al_wrap((off + 28))))), bytes_u32((al_wrap((x8_41 + k4)) ^ bytes_u32_at(data, al_wrap((off + 32))))), bytes_u32((al_wrap((x9_41 + k5)) ^ bytes_u32_at(data, al_wrap((off + 36))))), bytes_u32((al_wrap((x10_41 + k6)) ^ bytes_u32_at(data, al_wrap((off + 40))))), bytes_u32((al_wrap((x11_41 + k7)) ^ bytes_u32_at(data, al_wrap((off + 44))))), bytes_u32((al_wrap((x12_81 + ctr)) ^ bytes_u32_at(data, al_wrap((off + 48))))), bytes_u32((al_wrap((x13_81 + n0)) ^ bytes_u32_at(data, al_wrap((off + 52))))), bytes_u32((al_wrap((x14_81 + n1)) ^ bytes_u32_at(data, al_wrap((off + 56))))), bytes_u32((al_wrap((x15_81 + n2)) ^ bytes_u32_at(data, al_wrap((off + 60))))))
    }

    /// Produce a block after the caller has checked key, nonce and counter bounds.
    // local
    fn chacha20_block_core(key: String, counter: i64, nonce: String) -> String {
        chacha20_xor64(key, counter, nonce, zero_bytes(64), 0)
    }

    /// Check the IETF key and nonce sizes and that the last block cannot wrap the 32-bit counter.
    // local
    fn chacha20_inputs_ok(key: String, ctr: i64, nonce: String, n: i64) -> bool {
        (
            (key.len() == 32) &&
            (
                (nonce.len() == 12) &&
                ((ctr >= 0) && ((ctr <= 4294967295) && (n <= ((4294967296 - ctr) * 64))))
            )
        )
    }

    /// Produce one 64-byte ChaCha20 block; reject invalid inputs before doing word arithmetic.
    pub fn chacha20_block(key: String, counter: i64, nonce: String) -> String {
        if al_truthy(chacha20_inputs_ok(key, counter, nonce, 64)) {
            chacha20_block_core(key, counter, nonce)
        } else {
            panic!("{}", "Invalid ChaCha20 key, nonce or counter");
        }
    }

    /// Encrypt/decrypt data[off..end) in place-read 64-byte blocks, one output string per block, joined once.
    /// Only a final partial block slices its input and keystream.
    // local
    fn chacha20_stream(key: String, ctr: i64, nonce: String, data: String, off: i64, end: i64, acc: Vec<String>) -> String {
        let rem = al_wrap((end - off));
        if (rem <= 0) {
            bytes_concat(reverse(acc))
        } else if (rem >= 64) {
            chacha20_stream(key, al_wrap((ctr + 1)), nonce, data, al_wrap((off + 64)), end, cons(chacha20_xor64(key, ctr, nonce, data, off), acc))
        } else {
            bytes_concat(
                reverse(
                    cons(
                        bytes_xor((&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&(chacha20_block_core(key, ctr, nonce))[0..rem] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                        acc
                    )
                )
            )
        }
    }

    /// Encrypt/decrypt a stream without ever reusing block counter zero on overflow.
    pub fn chacha20_encrypt(key: String, counter: i64, nonce: String, plaintext: String) -> String {
        if al_truthy(chacha20_inputs_ok(key, counter, nonce, plaintext.len())) {
            chacha20_stream(key, counter, nonce, plaintext, 0, plaintext.len(), None)
        } else {
            panic!("{}", "Invalid ChaCha20 key, nonce or counter range");
        }
    }

    /// Finish Poly1305 by fully carrying, selecting h or h-p without a branch, and adding s.
    // local
    fn poly1305_finish(key: String, h0: i64, h1: i64, h2: i64, h3: i64, h4: i64) -> String {
        let mask = 67108863;
        let h2_2 = al_wrap((h2 + (h1 >> 26)));
        let h1_2 = (h1 & mask);
        let h3_2 = al_wrap((h3 + (h2_2 >> 26)));
        let h2_3 = (h2_2 & mask);
        let h4_2 = al_wrap((h4 + (h3_2 >> 26)));
        let h3_3 = (h3_2 & mask);
        let h0_2 = al_wrap((h0 + al_wrap(((h4_2 >> 26) * 5))));
        let h4_3 = (h4_2 & mask);
        let h1_3 = al_wrap((h1_2 + (h0_2 >> 26)));
        let h0_3 = (h0_2 & mask);
        let g0 = al_wrap((h0_3 + 5));
        let g1 = al_wrap((h1_3 + (g0 >> 26)));
        let g2 = al_wrap((h2_3 + (g1 >> 26)));
        let g3 = al_wrap((h3_3 + (g2 >> 26)));
        let g4 = al_wrap((al_wrap((h4_3 + (g3 >> 26))) - 67108864));
        let keep = (g4 >> 26);
        let reduce = (keep ^ -1);
        let h0_4 = ((h0_3 & keep) | ((g0 & mask) & reduce));
        let h1_4 = ((h1_3 & keep) | ((g1 & mask) & reduce));
        let h2_4 = ((h2_3 & keep) | ((g2 & mask) & reduce));
        let h3_4 = ((h3_3 & keep) | ((g3 & mask) & reduce));
        let h4_4 = ((h4_3 & keep) | (g4 & reduce));
        let f0 = al_wrap((u32((h0_4 | al_wrap((h1_4 << 26)))) + bytes_u32_at(key, 16)));
        let f1 = al_wrap((al_wrap((u32(((h1_4 >> 6) | al_wrap((h2_4 << 20)))) + bytes_u32_at(key, 20))) + (f0 >> 32)));
        let f2 = al_wrap((al_wrap((u32(((h2_4 >> 12) | al_wrap((h3_4 << 14)))) + bytes_u32_at(key, 24))) + (f1 >> 32)));
        let f3 = al_wrap((al_wrap((u32(((h3_4 >> 18) | al_wrap((h4_4 << 8)))) + bytes_u32_at(key, 28))) + (f2 >> 32)));
        concat(bytes_u32(f0), bytes_u32(f1), bytes_u32(f2), bytes_u32(f3))
    }

    /// Multiply and carry five 26-bit limbs; folding 2^130 to 5 bounds all sums below 2^58. Absorbs msg[i..n),
    /// then each (bytes . end) segment, reading full blocks in place. A short final block gets the 0x01
    /// terminator, or in padded mode (the RFC 8439 AEAD layout) zero fill as a full 16-byte block.
    // local
    fn poly1305_loop(key: String, msg: String, i: i64, n: i64, segs: Vec<(String, i64)>, padded: bool, r0: i64, r1: i64, r2: i64, r3: i64, r4: i64, h0: i64, h1: i64, h2: i64, h3: i64, h4: i64) -> String {
        let remaining = al_wrap((n - i));
        if (remaining > 0) {
            let mask = 67108863;
            let full = (if al_truthy(padded) { padded } else { (remaining >= 16) });
            let block = (if (remaining >= 16) { msg } else { (if al_truthy(padded) { concat((&msg[i..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), zero_bytes(16)) } else { concat((&msg[i..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_u64(1), bytes_u64(0)) }) });
            let off = (if (remaining >= 16) { i } else { 0 });
            let hibit = (if al_truthy(full) { 16777216 } else { 0 });
            let h0_2 = al_wrap((h0 + (bytes_u32_at(block, off) & mask)));
            let h1_2 = al_wrap((h1 + ((bytes_u32_at(block, al_wrap((off + 3))) >> 2) & mask)));
            let h2_2 = al_wrap((h2 + ((bytes_u32_at(block, al_wrap((off + 6))) >> 4) & mask)));
            let h3_2 = al_wrap((h3 + ((bytes_u32_at(block, al_wrap((off + 9))) >> 6) & mask)));
            let h4_2 = al_wrap((h4 + al_wrap(((bytes_u32_at(block, al_wrap((off + 12))) >> 8) + hibit))));
            let s1 = al_wrap((r1 * 5));
            let s2 = al_wrap((r2 * 5));
            let s3 = al_wrap((r3 * 5));
            let s4 = al_wrap((r4 * 5));
            let d0 = al_wrap((al_wrap((al_wrap((h0_2 * r0)) + al_wrap((h1_2 * s4)))) + al_wrap((al_wrap((h2_2 * s3)) + al_wrap((al_wrap((h3_2 * s2)) + al_wrap((h4_2 * s1))))))));
            let d1 = al_wrap((al_wrap((al_wrap((h0_2 * r1)) + al_wrap((h1_2 * r0)))) + al_wrap((al_wrap((h2_2 * s4)) + al_wrap((al_wrap((h3_2 * s3)) + al_wrap((h4_2 * s2))))))));
            let d2 = al_wrap((al_wrap((al_wrap((h0_2 * r2)) + al_wrap((h1_2 * r1)))) + al_wrap((al_wrap((h2_2 * r0)) + al_wrap((al_wrap((h3_2 * s4)) + al_wrap((h4_2 * s3))))))));
            let d3 = al_wrap((al_wrap((al_wrap((h0_2 * r3)) + al_wrap((h1_2 * r2)))) + al_wrap((al_wrap((h2_2 * r1)) + al_wrap((al_wrap((h3_2 * r0)) + al_wrap((h4_2 * s4))))))));
            let d4 = al_wrap((al_wrap((al_wrap((h0_2 * r4)) + al_wrap((h1_2 * r3)))) + al_wrap((al_wrap((h2_2 * r2)) + al_wrap((al_wrap((h3_2 * r1)) + al_wrap((h4_2 * r0))))))));
            let d1_2 = al_wrap((d1 + (d0 >> 26)));
            let d2_2 = al_wrap((d2 + (d1_2 >> 26)));
            let d3_2 = al_wrap((d3 + (d2_2 >> 26)));
            let d4_2 = al_wrap((d4 + (d3_2 >> 26)));
            let a0 = al_wrap(((d0 & mask) + al_wrap(((d4_2 >> 26) * 5))));
            poly1305_loop(key, msg, al_wrap((i + 16)), n, segs, padded, r0, r1, r2, r3, r4, (a0 & mask), al_wrap(((d1_2 & mask) + (a0 >> 26))), (d2_2 & mask), (d3_2 & mask), (d4_2 & mask))
        } else if segs.is_none() {
            poly1305_finish(key, h0, h1, h2, h3, h4)
        } else {
            let seg = head(segs);
            poly1305_loop(key, head(seg), 0, tail(seg), tail(segs), padded, r0, r1, r2, r3, r4, h0, h1, h2, h3, h4)
        }
    }

    /// Clamp r from a 32-byte one-time key and authenticate msg[0..n) followed by segs.
    // local
    fn poly1305_run(key: String, msg: String, n: i64, segs: Vec<(String, i64)>, padded: bool) -> String {
        poly1305_loop(key, msg, 0, n, segs, padded, (bytes_u32_at(key, 0) & 67108863), ((bytes_u32_at(key, 3) >> 2) & 67108611), ((bytes_u32_at(key, 6) >> 4) & 67092735), ((bytes_u32_at(key, 9) >> 6) & 66076671), ((bytes_u32_at(key, 12) >> 8) & 1048575), 0, 0, 0, 0, 0)
    }

    /// Clamp r as five limbs and authenticate msg with a 32-byte one-time key.
    pub fn poly1305_mac(key: String, msg: String) -> String {
        if (!(key.len() == 32)) {
            panic!("{}", "Poly1305 requires a 32-byte key");
        } else {
            poly1305_run(key, msg, msg.len(), None, None)
        }
    }

    /// RFC 8439 2.8 tag over pad16(aad) || pad16(ct[0..ct-len)) || len(aad) || len(ct), absorbing every part
    /// in place instead of first concatenating the whole construction.
    // local
    fn aead_tag(poly_key: String, aad: String, ct: String, ct_len: i64) -> String {
        poly1305_run(poly_key, aad, aad.len(), vec![cons(ct, ct_len), cons(concat(bytes_u64(aad.len()), bytes_u64(ct_len)), 16)], true)
    }

    /// AEAD ChaCha20-Poly1305 encrypt: returns ciphertext || 16-byte tag.
    pub fn aead_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> String {
        let poly_key = (&(chacha20_block(key, 0, nonce))[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let ct = chacha20_encrypt(key, 1, nonce, plaintext);
        concat(ct, aead_tag(poly_key, aad, ct, ct.len()))
    }

    /// AEAD ChaCha20-Poly1305 decrypt: returns plaintext or nil on tag mismatch. The tag is checked in constant
    /// time over the ciphertext prefix in place, before any plaintext is produced.
    pub fn aead_decrypt(key: String, nonce: String, aad: String, ciphertext_tag: String) -> Option<String> {
        let total = ciphertext_tag.len();
        if ((total < 16) || (!(al_truthy(chacha20_inputs_ok(key, 1, nonce, al_wrap((total - 16))))))) {
            None
        } else {
            let ct_len = al_wrap((total - 16));
            let poly_key = (&(chacha20_block(key, 0, nonce))[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let expected = aead_tag(poly_key, aad, ciphertext_tag, ct_len);
            if al_truthy(bytes_ct_eq((&ciphertext_tag[ct_len..total] /* approximate: byte-string sub, panics off a UTF-8 boundary */), expected)) {
                chacha20_stream(key, 1, nonce, ciphertext_tag, 0, ct_len, None)
            } else {
                None
            }
        }
    }

    /// Concatenate 16 byte values into one S-box row.
    // local
    fn bytes16(a: i64, b: i64, c: i64, d: i64, e: i64, f: i64, g: i64, h: i64, i: i64, j: i64, k: i64, l: i64, m: i64, n: i64, o: i64, p: i64) -> String {
        concat(bytes_byte(a), bytes_byte(b), bytes_byte(c), bytes_byte(d), bytes_byte(e), bytes_byte(f), bytes_byte(g), bytes_byte(h), bytes_byte(i), bytes_byte(j), bytes_byte(k), bytes_byte(l), bytes_byte(m), bytes_byte(n), bytes_byte(o), bytes_byte(p))
    }

    /// FIPS 197 forward S-box (SubBytes lookup table), indexed by the input byte.
    // local
    fn aes_sbox() -> String {
        bytes_concat(
            vec![
                bytes16(99, 124, 119, 123, 242, 107, 111, 197, 48, 1, 103, 43, 254, 215, 171, 118),
                bytes16(202, 130, 201, 125, 250, 89, 71, 240, 173, 212, 162, 175, 156, 164, 114, 192),
                bytes16(183, 253, 147, 38, 54, 63, 247, 204, 52, 165, 229, 241, 113, 216, 49, 21),
                bytes16(4, 199, 35, 195, 24, 150, 5, 154, 7, 18, 128, 226, 235, 39, 178, 117),
                bytes16(9, 131, 44, 26, 27, 110, 90, 160, 82, 59, 214, 179, 41, 227, 47, 132),
                bytes16(83, 209, 0, 237, 32, 252, 177, 91, 106, 203, 190, 57, 74, 76, 88, 207),
                bytes16(208, 239, 170, 251, 67, 77, 51, 133, 69, 249, 2, 127, 80, 60, 159, 168),
                bytes16(81, 163, 64, 143, 146, 157, 56, 245, 188, 182, 218, 33, 16, 255, 243, 210),
                bytes16(205, 12, 19, 236, 95, 151, 68, 23, 196, 167, 126, 61, 100, 93, 25, 115),
                bytes16(96, 129, 79, 220, 34, 42, 144, 136, 70, 238, 184, 20, 222, 94, 11, 219),
                bytes16(224, 50, 58, 10, 73, 6, 36, 92, 194, 211, 172, 98, 145, 149, 228, 121),
                bytes16(231, 200, 55, 109, 141, 213, 78, 169, 108, 86, 244, 234, 101, 122, 174, 8),
                bytes16(186, 120, 37, 46, 28, 166, 180, 198, 232, 221, 116, 31, 75, 189, 139, 138),
                bytes16(112, 62, 181, 102, 72, 3, 246, 14, 97, 53, 87, 185, 134, 193, 29, 158),
                bytes16(225, 248, 152, 17, 105, 217, 142, 148, 155, 30, 135, 233, 206, 85, 40, 223),
                bytes16(140, 161, 137, 13, 191, 230, 66, 104, 65, 153, 45, 15, 176, 84, 187, 22)
            ]
        )
    }

    /// GF(2^8) doubling modulo the AES polynomial x^8+x^4+x^3+x+1, branch-free in the input byte.
    // local
    fn aes_xtime(a: i64) -> i64 {
        ((al_wrap((a << 1)) & 255) ^ (27 & al_wrap((0 - (a >> 7)))))
    }

    /// Eleven AES-128 round keys as 44 little-endian 32-bit words.
    pub type AesKeys = Vec<i64>;

    /// S-box lookup of byte (w >> sh), placed back at bit sh. Bounds-checked byte indexing into the table.
    // local
    fn aes_sub_shift(sbox: String, a: i64, b: i64, c: i64, d: i64) -> i64 {
        ((al_at(sbox, (a & 255)) | al_wrap((al_at(sbox, ((b >> 8) & 255)) << 8))) | (al_wrap((al_at(sbox, ((c >> 16) & 255)) << 16)) | al_wrap((al_at(sbox, (d >> 24)) << 24))))
    }

    /// MixColumns of one little-endian packed column u, then AddRoundKey rk.
    // local
    fn aes_mix_column(u: i64, rk: i64) -> i64 {
        let r1 = (((u >> 8) | al_wrap((u << 24))) & 4294967295);
        let t0 = (u ^ r1);
        let xt = (al_wrap(((t0 & 2139062143) << 1)) ^ al_wrap((((t0 >> 7) & 16843009) * 27)));
        let r2 = (((t0 >> 16) | al_wrap((t0 << 16))) & 4294967295);
        ((xt ^ r1) ^ (r2 ^ rk))
    }

    /// FIPS 197 5.2 key expansion in little-endian words, carrying the previous four words: RotWord is a
    /// one-byte right rotation and Rcon lands in the low byte. Branches depend only on the public index.
    // local
    fn aes128_expand(sbox: String, i: i64, rcon: i64, w0: i64, w1: i64, w2: i64, w3: i64, acc: Vec<i64>) -> Vec<i64> {
        if (i == 44) {
            reverse(acc)
        } else {
            let word0 = ((i & 3) == 0);
            let rot = ((w3 >> 8) | al_wrap(((w3 & 255) << 24)));
            let w = if al_truthy(word0) {
                ((w0 ^ rcon) ^ aes_sub_shift(sbox, rot, rot, rot, rot))
            } else {
                (w0 ^ w3)
            };
            aes128_expand(sbox, al_wrap((i + 1)), (if al_truthy(word0) { aes_xtime(rcon) } else { rcon }), w1, w2, w3, w, cons(w, acc))
        }
    }

    /// Load the 16-byte key as round key 0 and expand the remaining ten round keys into one packed vector.
    // local
    fn aes128_key_schedule(sbox: String, key: String) -> AesKeys {
        let k0 = bytes_u32_at(key, 0);
        let k1 = bytes_u32_at(key, 4);
        let k2 = bytes_u32_at(key, 8);
        let k3 = bytes_u32_at(key, 12);
        let ks = (aes128_expand(sbox, 4, 1, k0, k1, k2, k3, vec![k3, k2, k1, k0])).clone();
        ks
    }

    /// Encrypt the little-endian input words w0..w3 under ks and XOR the result with data[off..off+16).
    /// All ten rounds are unrolled directly in locals (zero defmacro overhead).
    // local
    fn aes_xor_block(sbox: String, ks: AesKeys, w0: i64, w1: i64, w2: i64, w3: i64, data: String, off: i64) -> String {
        let s0 = (w0 ^ ks[0]);
        let s1 = (w1 ^ ks[1]);
        let s2 = (w2 ^ ks[2]);
        let s3 = (w3 ^ ks[3]);
        let t0 = aes_mix_column(aes_sub_shift(sbox, s0, s1, s2, s3), ks[4]);
        let t1 = aes_mix_column(aes_sub_shift(sbox, s1, s2, s3, s0), ks[5]);
        let t2 = aes_mix_column(aes_sub_shift(sbox, s2, s3, s0, s1), ks[6]);
        let t3 = aes_mix_column(aes_sub_shift(sbox, s3, s0, s1, s2), ks[7]);
        let s0_2 = t0;
        let s1_2 = t1;
        let s2_2 = t2;
        let s3_2 = t3;
        let t0_2 = aes_mix_column(aes_sub_shift(sbox, s0_2, s1_2, s2_2, s3_2), ks[8]);
        let t1_2 = aes_mix_column(aes_sub_shift(sbox, s1_2, s2_2, s3_2, s0_2), ks[9]);
        let t2_2 = aes_mix_column(aes_sub_shift(sbox, s2_2, s3_2, s0_2, s1_2), ks[10]);
        let t3_2 = aes_mix_column(aes_sub_shift(sbox, s3_2, s0_2, s1_2, s2_2), ks[11]);
        let s0_3 = t0_2;
        let s1_3 = t1_2;
        let s2_3 = t2_2;
        let s3_3 = t3_2;
        let t0_3 = aes_mix_column(aes_sub_shift(sbox, s0_3, s1_3, s2_3, s3_3), ks[12]);
        let t1_3 = aes_mix_column(aes_sub_shift(sbox, s1_3, s2_3, s3_3, s0_3), ks[13]);
        let t2_3 = aes_mix_column(aes_sub_shift(sbox, s2_3, s3_3, s0_3, s1_3), ks[14]);
        let t3_3 = aes_mix_column(aes_sub_shift(sbox, s3_3, s0_3, s1_3, s2_3), ks[15]);
        let s0_4 = t0_3;
        let s1_4 = t1_3;
        let s2_4 = t2_3;
        let s3_4 = t3_3;
        let t0_4 = aes_mix_column(aes_sub_shift(sbox, s0_4, s1_4, s2_4, s3_4), ks[16]);
        let t1_4 = aes_mix_column(aes_sub_shift(sbox, s1_4, s2_4, s3_4, s0_4), ks[17]);
        let t2_4 = aes_mix_column(aes_sub_shift(sbox, s2_4, s3_4, s0_4, s1_4), ks[18]);
        let t3_4 = aes_mix_column(aes_sub_shift(sbox, s3_4, s0_4, s1_4, s2_4), ks[19]);
        let s0_5 = t0_4;
        let s1_5 = t1_4;
        let s2_5 = t2_4;
        let s3_5 = t3_4;
        let t0_5 = aes_mix_column(aes_sub_shift(sbox, s0_5, s1_5, s2_5, s3_5), ks[20]);
        let t1_5 = aes_mix_column(aes_sub_shift(sbox, s1_5, s2_5, s3_5, s0_5), ks[21]);
        let t2_5 = aes_mix_column(aes_sub_shift(sbox, s2_5, s3_5, s0_5, s1_5), ks[22]);
        let t3_5 = aes_mix_column(aes_sub_shift(sbox, s3_5, s0_5, s1_5, s2_5), ks[23]);
        let s0_6 = t0_5;
        let s1_6 = t1_5;
        let s2_6 = t2_5;
        let s3_6 = t3_5;
        let t0_6 = aes_mix_column(aes_sub_shift(sbox, s0_6, s1_6, s2_6, s3_6), ks[24]);
        let t1_6 = aes_mix_column(aes_sub_shift(sbox, s1_6, s2_6, s3_6, s0_6), ks[25]);
        let t2_6 = aes_mix_column(aes_sub_shift(sbox, s2_6, s3_6, s0_6, s1_6), ks[26]);
        let t3_6 = aes_mix_column(aes_sub_shift(sbox, s3_6, s0_6, s1_6, s2_6), ks[27]);
        let s0_7 = t0_6;
        let s1_7 = t1_6;
        let s2_7 = t2_6;
        let s3_7 = t3_6;
        let t0_7 = aes_mix_column(aes_sub_shift(sbox, s0_7, s1_7, s2_7, s3_7), ks[28]);
        let t1_7 = aes_mix_column(aes_sub_shift(sbox, s1_7, s2_7, s3_7, s0_7), ks[29]);
        let t2_7 = aes_mix_column(aes_sub_shift(sbox, s2_7, s3_7, s0_7, s1_7), ks[30]);
        let t3_7 = aes_mix_column(aes_sub_shift(sbox, s3_7, s0_7, s1_7, s2_7), ks[31]);
        let s0_8 = t0_7;
        let s1_8 = t1_7;
        let s2_8 = t2_7;
        let s3_8 = t3_7;
        let t0_8 = aes_mix_column(aes_sub_shift(sbox, s0_8, s1_8, s2_8, s3_8), ks[32]);
        let t1_8 = aes_mix_column(aes_sub_shift(sbox, s1_8, s2_8, s3_8, s0_8), ks[33]);
        let t2_8 = aes_mix_column(aes_sub_shift(sbox, s2_8, s3_8, s0_8, s1_8), ks[34]);
        let t3_8 = aes_mix_column(aes_sub_shift(sbox, s3_8, s0_8, s1_8, s2_8), ks[35]);
        let s0_9 = t0_8;
        let s1_9 = t1_8;
        let s2_9 = t2_8;
        let s3_9 = t3_8;
        let t0_9 = aes_mix_column(aes_sub_shift(sbox, s0_9, s1_9, s2_9, s3_9), ks[36]);
        let t1_9 = aes_mix_column(aes_sub_shift(sbox, s1_9, s2_9, s3_9, s0_9), ks[37]);
        let t2_9 = aes_mix_column(aes_sub_shift(sbox, s2_9, s3_9, s0_9, s1_9), ks[38]);
        let t3_9 = aes_mix_column(aes_sub_shift(sbox, s3_9, s0_9, s1_9, s2_9), ks[39]);
        let s0_10 = t0_9;
        let s1_10 = t1_9;
        let s2_10 = t2_9;
        let s3_10 = t3_9;
        concat(bytes_u32(((aes_sub_shift(sbox, s0_10, s1_10, s2_10, s3_10) ^ ks[40]) ^ bytes_u32_at(data, off))), bytes_u32(((aes_sub_shift(sbox, s1_10, s2_10, s3_10, s0_10) ^ ks[41]) ^ bytes_u32_at(data, al_wrap((off + 4))))), bytes_u32(((aes_sub_shift(sbox, s2_10, s3_10, s0_10, s1_10) ^ ks[42]) ^ bytes_u32_at(data, al_wrap((off + 8))))), bytes_u32(((aes_sub_shift(sbox, s3_10, s0_10, s1_10, s2_10) ^ ks[43]) ^ bytes_u32_at(data, al_wrap((off + 12))))))
    }

    /// Encrypt one 16-byte block.
    // local
    fn aes128_block(sbox: String, ks: AesKeys, input: String) -> String {
        aes_xor_block(sbox, ks, bytes_u32_at(input, 0), bytes_u32_at(input, 4), bytes_u32_at(input, 8), bytes_u32_at(input, 12), zero_bytes(16), 0)
    }

    /// Reverse the byte order of a 32-bit word, converting between little-endian loads and GHASH lanes.
    // local
    fn bswap32(v: i64) -> i64 {
        ((al_wrap(((v & 255) << 24)) | al_wrap(((v & 65280) << 8))) | (((v >> 8) & 65280) | (v >> 24)))
    }

    /// XOR two 16-byte blocks in four 32-bit lanes.
    // local
    fn block16_xor(a: String, b: String) -> String {
        concat(bytes_u32((bytes_u32_at(a, 0) ^ bytes_u32_at(b, 0))), bytes_u32((bytes_u32_at(a, 4) ^ bytes_u32_at(b, 4))), bytes_u32((bytes_u32_at(a, 8) ^ bytes_u32_at(b, 8))), bytes_u32((bytes_u32_at(a, 12) ^ bytes_u32_at(b, 12))))
    }

    /// Carry-less 32x16-bit product (48 bits) of x (split into 3 bit classes mod 3) and y. Branch-free.
    // local
    fn clmul_32x16(xa: i64, xb: i64, xc: i64, y: i64) -> i64 {
        let ya = (y & 37449);
        let yb = (y & 9362);
        let yc = (y & 18724);
        (((((al_wrap((xa * ya)) ^ al_wrap((xb * yc))) ^ al_wrap((xc * yb))) & 40210710958665) | (((al_wrap((xa * yb)) ^ al_wrap((xb * ya))) ^ al_wrap((xc * yc))) & 80421421917330)) | (((al_wrap((xa * yc)) ^ al_wrap((xb * yb))) ^ al_wrap((xc * ya))) & 160842843834660))
    }

    /// Right shift of a 128-bit value by s, for the word whose next higher word is hi.
    // local
    fn shr128_word(hi: i64, lo: i64, s: i64) -> i64 {
        (((lo >> (s & 63)) | al_wrap((hi << (al_wrap((32 - s)) & 63)))) & 4294967295)
    }

    /// Absorb data[off..end), then each (bytes . end) segment, into the GHASH state y0..y3 with hash subkey
    /// h0..h3, using branch-free table-free Karatsuba carry-less multiplication (zero defmacro overhead).
    // local
    fn ghash_loop(data: String, off: i64, end: i64, segs: Vec<(String, i64)>, h0: i64, h1: i64, h2: i64, h3: i64, y0: i64, y1: i64, y2: i64, y3: i64) -> String {
        let rem = al_wrap((end - off));
        if (rem >= 16) {
            let a0 = (y0 ^ bswap32(bytes_u32_at(data, off)));
            let a1 = (y1 ^ bswap32(bytes_u32_at(data, al_wrap((off + 4)))));
            let a2 = (y2 ^ bswap32(bytes_u32_at(data, al_wrap((off + 8)))));
            let a3 = (y3 ^ bswap32(bytes_u32_at(data, al_wrap((off + 12)))));
            let pl_u1 = a2;
            let pl_u0 = a3;
            let pl_v1 = h2;
            let pl_v0 = h3;
            let pl_l_x = pl_u0;
            let pl_l_y = pl_v0;
            let pl_l_xa = (pl_l_x & 1227133513);
            let pl_l_xb = (pl_l_x & 2454267026);
            let pl_l_xc = (pl_l_x & 613566756);
            let pl_l_rl = clmul_32x16(pl_l_xa, pl_l_xb, pl_l_xc, (pl_l_y & 65535));
            let pl_l_rh = clmul_32x16(pl_l_xa, pl_l_xb, pl_l_xc, (pl_l_y >> 16));
            let pl_l0 = ((pl_l_rl ^ al_wrap((pl_l_rh << 16))) & 4294967295);
            let pl_l1 = ((pl_l_rh >> 16) ^ (pl_l_rl >> 32));
            let pl_h_x = pl_u1;
            let pl_h_y = pl_v1;
            let pl_h_xa = (pl_h_x & 1227133513);
            let pl_h_xb = (pl_h_x & 2454267026);
            let pl_h_xc = (pl_h_x & 613566756);
            let pl_h_rl = clmul_32x16(pl_h_xa, pl_h_xb, pl_h_xc, (pl_h_y & 65535));
            let pl_h_rh = clmul_32x16(pl_h_xa, pl_h_xb, pl_h_xc, (pl_h_y >> 16));
            let pl_h0 = ((pl_h_rl ^ al_wrap((pl_h_rh << 16))) & 4294967295);
            let pl_h1 = ((pl_h_rh >> 16) ^ (pl_h_rl >> 32));
            let pl_m_x = (pl_u0 ^ pl_u1);
            let pl_m_y = (pl_v0 ^ pl_v1);
            let pl_m_xa = (pl_m_x & 1227133513);
            let pl_m_xb = (pl_m_x & 2454267026);
            let pl_m_xc = (pl_m_x & 613566756);
            let pl_m_rl = clmul_32x16(pl_m_xa, pl_m_xb, pl_m_xc, (pl_m_y & 65535));
            let pl_m_rh = clmul_32x16(pl_m_xa, pl_m_xb, pl_m_xc, (pl_m_y >> 16));
            let pl_m0 = ((pl_m_rl ^ al_wrap((pl_m_rh << 16))) & 4294967295);
            let pl_m1 = ((pl_m_rh >> 16) ^ (pl_m_rl >> 32));
            let pl3 = pl_h1;
            let pl2 = (pl_h0 ^ (pl_m1 ^ (pl_l1 ^ pl_h1)));
            let pl1 = (pl_l1 ^ (pl_m0 ^ (pl_l0 ^ pl_h0)));
            let pl0 = pl_l0;
            let ph_u1 = a0;
            let ph_u0 = a1;
            let ph_v1 = h0;
            let ph_v0 = h1;
            let ph_l_x = ph_u0;
            let ph_l_y = ph_v0;
            let ph_l_xa = (ph_l_x & 1227133513);
            let ph_l_xb = (ph_l_x & 2454267026);
            let ph_l_xc = (ph_l_x & 613566756);
            let ph_l_rl = clmul_32x16(ph_l_xa, ph_l_xb, ph_l_xc, (ph_l_y & 65535));
            let ph_l_rh = clmul_32x16(ph_l_xa, ph_l_xb, ph_l_xc, (ph_l_y >> 16));
            let ph_l0 = ((ph_l_rl ^ al_wrap((ph_l_rh << 16))) & 4294967295);
            let ph_l1 = ((ph_l_rh >> 16) ^ (ph_l_rl >> 32));
            let ph_h_x = ph_u1;
            let ph_h_y = ph_v1;
            let ph_h_xa = (ph_h_x & 1227133513);
            let ph_h_xb = (ph_h_x & 2454267026);
            let ph_h_xc = (ph_h_x & 613566756);
            let ph_h_rl = clmul_32x16(ph_h_xa, ph_h_xb, ph_h_xc, (ph_h_y & 65535));
            let ph_h_rh = clmul_32x16(ph_h_xa, ph_h_xb, ph_h_xc, (ph_h_y >> 16));
            let ph_h0 = ((ph_h_rl ^ al_wrap((ph_h_rh << 16))) & 4294967295);
            let ph_h1 = ((ph_h_rh >> 16) ^ (ph_h_rl >> 32));
            let ph_m_x = (ph_u0 ^ ph_u1);
            let ph_m_y = (ph_v0 ^ ph_v1);
            let ph_m_xa = (ph_m_x & 1227133513);
            let ph_m_xb = (ph_m_x & 2454267026);
            let ph_m_xc = (ph_m_x & 613566756);
            let ph_m_rl = clmul_32x16(ph_m_xa, ph_m_xb, ph_m_xc, (ph_m_y & 65535));
            let ph_m_rh = clmul_32x16(ph_m_xa, ph_m_xb, ph_m_xc, (ph_m_y >> 16));
            let ph_m0 = ((ph_m_rl ^ al_wrap((ph_m_rh << 16))) & 4294967295);
            let ph_m1 = ((ph_m_rh >> 16) ^ (ph_m_rl >> 32));
            let ph3 = ph_h1;
            let ph2 = (ph_h0 ^ (ph_m1 ^ (ph_l1 ^ ph_h1)));
            let ph1 = (ph_l1 ^ (ph_m0 ^ (ph_l0 ^ ph_h0)));
            let ph0 = ph_l0;
            let pm_u1 = (a0 ^ a2);
            let pm_u0 = (a1 ^ a3);
            let pm_v1 = (h0 ^ h2);
            let pm_v0 = (h1 ^ h3);
            let pm_l_x = pm_u0;
            let pm_l_y = pm_v0;
            let pm_l_xa = (pm_l_x & 1227133513);
            let pm_l_xb = (pm_l_x & 2454267026);
            let pm_l_xc = (pm_l_x & 613566756);
            let pm_l_rl = clmul_32x16(pm_l_xa, pm_l_xb, pm_l_xc, (pm_l_y & 65535));
            let pm_l_rh = clmul_32x16(pm_l_xa, pm_l_xb, pm_l_xc, (pm_l_y >> 16));
            let pm_l0 = ((pm_l_rl ^ al_wrap((pm_l_rh << 16))) & 4294967295);
            let pm_l1 = ((pm_l_rh >> 16) ^ (pm_l_rl >> 32));
            let pm_h_x = pm_u1;
            let pm_h_y = pm_v1;
            let pm_h_xa = (pm_h_x & 1227133513);
            let pm_h_xb = (pm_h_x & 2454267026);
            let pm_h_xc = (pm_h_x & 613566756);
            let pm_h_rl = clmul_32x16(pm_h_xa, pm_h_xb, pm_h_xc, (pm_h_y & 65535));
            let pm_h_rh = clmul_32x16(pm_h_xa, pm_h_xb, pm_h_xc, (pm_h_y >> 16));
            let pm_h0 = ((pm_h_rl ^ al_wrap((pm_h_rh << 16))) & 4294967295);
            let pm_h1 = ((pm_h_rh >> 16) ^ (pm_h_rl >> 32));
            let pm_m_x = (pm_u0 ^ pm_u1);
            let pm_m_y = (pm_v0 ^ pm_v1);
            let pm_m_xa = (pm_m_x & 1227133513);
            let pm_m_xb = (pm_m_x & 2454267026);
            let pm_m_xc = (pm_m_x & 613566756);
            let pm_m_rl = clmul_32x16(pm_m_xa, pm_m_xb, pm_m_xc, (pm_m_y & 65535));
            let pm_m_rh = clmul_32x16(pm_m_xa, pm_m_xb, pm_m_xc, (pm_m_y >> 16));
            let pm_m0 = ((pm_m_rl ^ al_wrap((pm_m_rh << 16))) & 4294967295);
            let pm_m1 = ((pm_m_rh >> 16) ^ (pm_m_rl >> 32));
            let pm3 = pm_h1;
            let pm2 = (pm_h0 ^ (pm_m1 ^ (pm_l1 ^ pm_h1)));
            let pm1 = (pm_l1 ^ (pm_m0 ^ (pm_l0 ^ pm_h0)));
            let pm0 = pm_l0;
            let p2 = (pl2 ^ (pm0 ^ (pl0 ^ ph0)));
            let p3 = (pl3 ^ (pm1 ^ (pl1 ^ ph1)));
            let p4 = (ph0 ^ (pm2 ^ (pl2 ^ ph2)));
            let p5 = (ph1 ^ (pm3 ^ (pl3 ^ ph3)));
            let d0 = (al_wrap((pl0 << 1)) & 4294967295);
            let d1 = ((al_wrap((pl1 << 1)) | (pl0 >> 31)) & 4294967295);
            let d2 = ((al_wrap((p2 << 1)) | (pl1 >> 31)) & 4294967295);
            let d3 = ((al_wrap((p3 << 1)) | (p2 >> 31)) & 4294967295);
            let e3 = (((al_wrap((d0 << 31)) ^ al_wrap((d0 << 30))) ^ al_wrap((d0 << 25))) & 4294967295);
            let f0 = ((e3 ^ (e3 >> 1)) ^ ((e3 >> 2) ^ (e3 >> 7)));
            let z0 = ((((al_wrap((ph3 << 1)) | (ph2 >> 31)) & 4294967295) ^ f0) ^ ((d3 ^ (d3 >> 1)) ^ ((d3 >> 2) ^ (d3 >> 7))));
            let z1 = (((al_wrap((ph2 << 1)) | (p5 >> 31)) & 4294967295) ^ ((d2 ^ shr128_word(d3, d2, 1)) ^ (shr128_word(d3, d2, 2) ^ shr128_word(d3, d2, 7))));
            let z2 = (((al_wrap((p5 << 1)) | (p4 >> 31)) & 4294967295) ^ ((d1 ^ shr128_word(d2, d1, 1)) ^ (shr128_word(d2, d1, 2) ^ shr128_word(d2, d1, 7))));
            let z3 = (((al_wrap((p4 << 1)) | (p3 >> 31)) & 4294967295) ^ ((d0 ^ shr128_word(d1, d0, 1)) ^ (shr128_word(d1, d0, 2) ^ shr128_word(d1, d0, 7))));
            ghash_loop(data, al_wrap((off + 16)), end, segs, h0, h1, h2, h3, z0, z1, z2, z3)
        } else if (rem > 0) {
            ghash_loop(concat((&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), zero_bytes(al_wrap((16 - rem)))), 0, 16, segs, h0, h1, h2, h3, y0, y1, y2, y3)
        } else if segs.is_none() {
            concat(bytes_u32(bswap32(y0)), bytes_u32(bswap32(y1)), bytes_u32(bswap32(y2)), bytes_u32(bswap32(y3)))
        } else {
            let seg = head(segs);
            ghash_loop(head(seg), 0, tail(seg), tail(segs), h0, h1, h2, h3, y0, y1, y2, y3)
        }
    }

    /// Encode a byte length as the 64-bit big-endian bit count used by the GHASH length block.
    // local
    fn ghash_bit_length(n: i64) -> String {
        concat(bytes_u32_be((n >> 29)), bytes_u32_be((al_wrap((n << 3)) & 4294967295)))
    }

    /// GHASH_H(A, C) over the AAD, the ciphertext prefix ct[0..ct-len) and their bit lengths.
    // local
    fn ghash(h: String, aad: String, ct: String, ct_len: i64) -> String {
        ghash_loop(aad, 0, aad.len(), vec![cons(ct, ct_len), cons(concat(ghash_bit_length(aad.len()), ghash_bit_length(ct_len)), 16)], bswap32(bytes_u32_at(h, 0)), bswap32(bytes_u32_at(h, 4)), bswap32(bytes_u32_at(h, 8)), bswap32(bytes_u32_at(h, 12)), 0, 0, 0, 0)
    }

    /// CTR keystream XOR over data[off..end) from counter block nonce||ctr (n0..n2 are the nonce words),
    /// incrementing only the low 32 bits (inc32). Only a final partial block slices its input.
    // local
    fn aes_gcm_ctr(sbox: String, ks: AesKeys, n0: i64, n1: i64, n2: i64, data: String, off: i64, end: i64, ctr: i64, acc: Vec<String>) -> String {
        let rem = al_wrap((end - off));
        if (rem <= 0) {
            bytes_concat(reverse(acc))
        } else if (rem >= 16) {
            aes_gcm_ctr(sbox, ks, n0, n1, n2, data, al_wrap((off + 16)), end, (al_wrap((ctr + 1)) & 4294967295), cons(aes_xor_block(sbox, ks, n0, n1, n2, bswap32(ctr), data, off), acc))
        } else {
            bytes_concat(
                reverse(
                    cons(
                        bytes_xor((&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&(aes_xor_block(sbox, ks, n0, n1, n2, bswap32(ctr), zero_bytes(16), 0))[0..rem] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                        acc
                    )
                )
            )
        }
    }

    /// Tag for ciphertext ct[0..ct-len): GHASH xor E(K, J0) with J0 = nonce||1 for 96-bit nonces.
    // local
    fn aes_gcm_tag(sbox: String, ks: AesKeys, nonce: String, aad: String, ct: String, ct_len: i64) -> String {
        block16_xor(ghash(aes128_block(sbox, ks, zero_bytes(16)), aad, ct, ct_len), aes128_block(sbox, ks, concat((&nonce[0..12] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_u32_be(1))))
    }

    /// Inputs inside SP 800-38D limits: 16-byte key, 12-byte nonce, plaintext under 2^32-2 blocks.
    // local
    fn aes_gcm_inputs_ok(key: String, nonce: String, n: i64) -> bool {
        ((key.len() == 16) && ((nonce.len() == 12) && ((n >= 0) && (n <= 68719476704))))
    }

    /// AES-128-GCM encrypt: returns ciphertext || 16-byte tag; errors on a bad key or nonce length.
    pub fn aes128_gcm_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> String {
        if (!(al_truthy(aes_gcm_inputs_ok(key, nonce, plaintext.len())))) {
            panic!("{}", "AES-128-GCM requires a 16-byte key and a 12-byte nonce");
        } else {
            let sbox = aes_sbox();
            let ks = aes128_key_schedule(sbox, key);
            let ct = aes_gcm_ctr(sbox, ks, bytes_u32_at(nonce, 0), bytes_u32_at(nonce, 4), bytes_u32_at(nonce, 8), plaintext, 0, plaintext.len(), 2, None);
            concat(ct, aes_gcm_tag(sbox, ks, nonce, aad, ct, ct.len()))
        }
    }

    /// AES-128-GCM decrypt: returns plaintext, or nil on malformed input or a tag mismatch (checked in
    /// constant time over the ciphertext prefix in place, before any plaintext is produced).
    pub fn aes128_gcm_decrypt(key: String, nonce: String, aad: String, ciphertext_tag: String) -> Option<String> {
        let total = ciphertext_tag.len();
        if ((total < 16) || (!(al_truthy(aes_gcm_inputs_ok(key, nonce, al_wrap((total - 16))))))) {
            None
        } else {
            let ct_len = al_wrap((total - 16));
            let sbox = aes_sbox();
            let ks = aes128_key_schedule(sbox, key);
            if al_truthy(bytes_ct_eq((&ciphertext_tag[ct_len..total] /* approximate: byte-string sub, panics off a UTF-8 boundary */), aes_gcm_tag(sbox, ks, nonce, aad, ciphertext_tag, ct_len))) {
                aes_gcm_ctr(sbox, ks, bytes_u32_at(nonce, 0), bytes_u32_at(nonce, 4), bytes_u32_at(nonce, 8), ciphertext_tag, 0, ct_len, 2, None)
            } else {
                None
            }
        }
    }

    /// Record protection by negotiated suite: 16-byte keys are AES-128-GCM, 32-byte keys ChaCha20-Poly1305.
    // local
    fn tls_aead_encrypt(key: String, nonce: String, aad: String, plaintext: String) -> String {
        if (key.len() == 16) {
            aes128_gcm_encrypt(key, nonce, aad, plaintext)
        } else {
            aead_encrypt(key, nonce, aad, plaintext)
        }
    }

    /// Record deprotection by key length, mirroring tls-aead-encrypt; nil on any authentication failure.
    // local
    fn tls_aead_decrypt(key: String, nonce: String, aad: String, ct: String) -> Option<String> {
        if (key.len() == 16) {
            aes128_gcm_decrypt(key, nonce, aad, ct)
        } else {
            aead_decrypt(key, nonce, aad, ct)
        }
    }

    /// AEAD key length of a supported TLS 1.3 suite: 16 for TLS_AES_128_GCM_SHA256 (0x1301), else 32.
    // local
    fn tls_cipher_key_len(cipher: i64) -> i64 {
        if (cipher == 4865) {
            16
        } else {
            32
        }
    }

    /// HKDF-Extract(salt, ikm) = HMAC-SHA256(salt, ikm).
    pub fn hkdf_extract(salt: String, ikm: String) -> String {
        hmac_sha256(salt, ikm)
    }

    /// Derive HKDF blocks with a one-byte counter that terminates before it can wrap.
    // local
    fn hkdf_expand_loop(prk: String, info: String, n: i64, i: i64, prev: String, acc: String) -> String {
        if (acc.len() >= n) {
            (&acc[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            let block = hmac_sha256(prk, concat(prev, info, bytes_byte(i)));
            hkdf_expand_loop(prk, info, n, al_wrap((i + 1)), block, concat(acc, block))
        }
    }

    /// Expand up to 255 SHA-256 blocks as required by RFC 5869.
    pub fn hkdf_expand(prk: String, info: String, length: i64) -> String {
        if ((length < 0) || (length > 8160)) {
            panic!("{}", "Invalid HKDF output length");
        } else {
            hkdf_expand_loop(prk, info, length, 1, "", "")
        }
    }

    /// Apply the TLS 1.3 namespace using the bounded HkdfLabel encoding.
    pub fn hkdf_expand_label(secret: String, label: String, context: String, length: i64) -> String {
        let tls_label = concat("tls13 ", label);
        if ((label == "") ||
            (tls_label.len() > 255) ||
            (context.len() > 255) ||
            (length < 0) ||
            (length > 8160)) {
            panic!("{}", "Invalid TLS HKDF label or length");
        } else {
            hkdf_expand(secret, concat(bytes_u16_be(length), bytes_byte(tls_label.len()), tls_label, bytes_byte(context.len()), context), length)
        }
    }

    /// Derive-Secret for TLS 1.3 key schedule.
    pub fn derive_secret(secret: String, label: String, messages: String) -> String {
        hkdf_expand_label(secret, label, sha256(messages), 32)
    }

    /// 32 zero bytes for HKDF inputs.
    // local
    fn zero_key() -> String {
        zero_bytes(32)
    }

    /// Derive TLS 1.3 handshake secrets; key-len is the suite AEAD key size (16 AES-128-GCM, 32 ChaCha20).
    // local
    fn tls13_derive_hs_secrets(shared_secret: String, hello_hash: String, key_len: i64) -> HashMap<Symbol, String> {
        let early_secret = hkdf_extract(zero_key(), zero_key());
        let derived = derive_secret(early_secret, "derived", "");
        let hs_secret = hkdf_extract(derived, shared_secret);
        let c_hs = hkdf_expand_label(hs_secret, "c hs traffic", hello_hash, 32);
        let s_hs = hkdf_expand_label(hs_secret, "s hs traffic", hello_hash, 32);
        let c_key = hkdf_expand_label(c_hs, "key", "", key_len);
        let c_iv = hkdf_expand_label(c_hs, "iv", "", 12);
        let s_key = hkdf_expand_label(s_hs, "key", "", key_len);
        let s_iv = hkdf_expand_label(s_hs, "iv", "", 12);
        HashMap::from([
            (sym("hs-secret"), hs_secret),
            (sym("c-hs"), c_hs),
            (sym("s-hs"), s_hs),
            (sym("c-key"), c_key),
            (sym("c-iv"), c_iv),
            (sym("s-key"), s_key),
            (sym("s-iv"), s_iv)
        ])
    }

    /// Derive TLS 1.3 application secrets from the hash through server Finished, with suite key-len.
    // local
    fn tls13_derive_app_secrets(hs_secret: String, full_hash: String, key_len: i64) -> HashMap<Symbol, String> {
        let derived = derive_secret(hs_secret, "derived", "");
        let master = hkdf_extract(derived, zero_key());
        let c_ap = hkdf_expand_label(master, "c ap traffic", full_hash, 32);
        let s_ap = hkdf_expand_label(master, "s ap traffic", full_hash, 32);
        let c_key = hkdf_expand_label(c_ap, "key", "", key_len);
        let c_iv = hkdf_expand_label(c_ap, "iv", "", 12);
        let s_key = hkdf_expand_label(s_ap, "key", "", key_len);
        let s_iv = hkdf_expand_label(s_ap, "iv", "", 12);
        HashMap::from([
            (sym("c-key"), c_key),
            (sym("c-iv"), c_iv),
            (sym("s-key"), s_key),
            (sym("s-iv"), s_iv),
            (sym("c-ap"), c_ap),
            (sym("s-ap"), s_ap)
        ])
    }

    /// Compute finished verify data.
    // local
    fn tls13_finished_verify(base_key: String, th: String) -> String {
        let fk = hkdf_expand_label(base_key, "finished", "", 32);
        hmac_sha256(fk, th)
    }

    /// Add two SHA-512 words, propagating the low-lane carry before truncating.
    // local
    fn word64_add(a: Word64, b: Word64) -> Word64 {
        let lo = al_wrap((word64_lo(a) + word64_lo(b)));
        make_word64(u32(al_wrap((al_wrap((word64_hi(a) + word64_hi(b))) + (lo >> 32)))), u32(lo))
    }

    /// Rotate right across the two lanes; SHA-512 never requests a multiple of 32.
    // local
    fn word64_rotr(v: Word64, n: i64) -> Word64 {
        let lo = word64_lo(v);
        let hi = word64_hi(v);
        let a = (if (n < 32) { hi } else { lo });
        let b = (if (n < 32) { lo } else { hi });
        let k = (n & 31);
        make_word64(
            u32(((a >> (k & 63)) | al_wrap((b << (al_wrap((32 - k)) & 63))))),
            u32(((b >> (k & 63)) | al_wrap((a << (al_wrap((32 - k)) & 63)))))
        )
    }

    /// Shift by the public schedule count, which is always strictly between zero and 32.
    // local
    fn word64_shr(v: Word64, n: i64) -> Word64 {
        make_word64(
            (word64_hi(v) >> (n & 63)),
            u32(((word64_lo(v) >> (n & 63)) | al_wrap((word64_hi(v) << (al_wrap((32 - n)) & 63)))))
        )
    }

    /// XOR the three outputs of a SHA-512 sigma function without extra intermediate words.
    // local
    fn word64_xor3(a: Word64, b: Word64, c: Word64) -> Word64 {
        make_word64(
            ((word64_hi(a) ^ word64_hi(b)) ^ word64_hi(c)),
            ((word64_lo(a) ^ word64_lo(b)) ^ word64_lo(c))
        )
    }

    /// Select y or z bitwise with x as the per-lane mask.
    // local
    fn choose32(x: i64, y: i64, z: i64) -> i64 {
        (z ^ (x & (y ^ z)))
    }

    /// Apply SHA-512's choose operation independently to the two lanes.
    // local
    fn sha512_ch(x: Word64, y: Word64, z: Word64) -> Word64 {
        make_word64(
            choose32(word64_hi(x), word64_hi(y), word64_hi(z)),
            choose32(word64_lo(x), word64_lo(y), word64_lo(z))
        )
    }

    /// Take the majority of three bits in parallel across a lane.
    // local
    fn majority32(x: i64, y: i64, z: i64) -> i64 {
        ((x & y) | ((x | y) & z))
    }

    /// Apply SHA-512's majority operation independently to the two lanes.
    // local
    fn sha512_maj(x: Word64, y: Word64, z: Word64) -> Word64 {
        make_word64(
            majority32(word64_hi(x), word64_hi(y), word64_hi(z)),
            majority32(word64_lo(x), word64_lo(y), word64_lo(z))
        )
    }

    /// SHA-512 lowercase sigma0 combines shifts used by the message schedule.
    // local
    fn sha512_s0(x: Word64) -> Word64 {
        word64_xor3(word64_rotr(x, 1), word64_rotr(x, 8), word64_shr(x, 7))
    }

    /// SHA-512 lowercase sigma1 combines shifts used by the message schedule.
    // local
    fn sha512_s1(x: Word64) -> Word64 {
        word64_xor3(word64_rotr(x, 19), word64_rotr(x, 61), word64_shr(x, 6))
    }

    /// SHA-512 uppercase Sigma0 mixes the a lane of the compressor.
    // local
    fn sha512_cap_s0(x: Word64) -> Word64 {
        word64_xor3(word64_rotr(x, 28), word64_rotr(x, 34), word64_rotr(x, 39))
    }

    /// SHA-512 uppercase Sigma1 mixes the e lane of the compressor.
    // local
    fn sha512_cap_s1(x: Word64) -> Word64 {
        word64_xor3(word64_rotr(x, 14), word64_rotr(x, 18), word64_rotr(x, 41))
    }

    /// Read a 32-bit word in SHA-512's big-endian wire order.
    // local
    fn u32_be_at(s: String, i: i64) -> i64 {
        (al_wrap((u16_be_at(s, i) << 16)) | u16_be_at(s, al_wrap((i + 2))))
    }

    /// Read a full packed word without needing an unsigned integer type.
    // local
    fn get_u64_be(s: String, i: i64) -> Word64 {
        make_word64(u32_be_at(s, i), u32_be_at(s, al_wrap((i + 4))))
    }

    /// SHA-512 round constants.
    // local
    fn sha512_k() -> [Word64; 80] {
        vec![
            make_word64(1116352408, 3609767458),
            make_word64(1899447441, 602891725),
            make_word64(3049323471, 3964484399),
            make_word64(3921009573, 2173295548),
            make_word64(961987163, 4081628472),
            make_word64(1508970993, 3053834265),
            make_word64(2453635748, 2937671579),
            make_word64(2870763221, 3664609560),
            make_word64(3624381080, 2734883394),
            make_word64(310598401, 1164996542),
            make_word64(607225278, 1323610764),
            make_word64(1426881987, 3590304994),
            make_word64(1925078388, 4068182383),
            make_word64(2162078206, 991336113),
            make_word64(2614888103, 633803317),
            make_word64(3248222580, 3479774868),
            make_word64(3835390401, 2666613458),
            make_word64(4022224774, 944711139),
            make_word64(264347078, 2341262773),
            make_word64(604807628, 2007800933),
            make_word64(770255983, 1495990901),
            make_word64(1249150122, 1856431235),
            make_word64(1555081692, 3175218132),
            make_word64(1996064986, 2198950837),
            make_word64(2554220882, 3999719339),
            make_word64(2821834349, 766784016),
            make_word64(2952996808, 2566594879),
            make_word64(3210313671, 3203337956),
            make_word64(3336571891, 1034457026),
            make_word64(3584528711, 2466948901),
            make_word64(113926993, 3758326383),
            make_word64(338241895, 168717936),
            make_word64(666307205, 1188179964),
            make_word64(773529912, 1546045734),
            make_word64(1294757372, 1522805485),
            make_word64(1396182291, 2643833823),
            make_word64(1695183700, 2343527390),
            make_word64(1986661051, 1014477480),
            make_word64(2177026350, 1206759142),
            make_word64(2456956037, 344077627),
            make_word64(2730485921, 1290863460),
            make_word64(2820302411, 3158454273),
            make_word64(3259730800, 3505952657),
            make_word64(3345764771, 106217008),
            make_word64(3516065817, 3606008344),
            make_word64(3600352804, 1432725776),
            make_word64(4094571909, 1467031594),
            make_word64(275423344, 851169720),
            make_word64(430227734, 3100823752),
            make_word64(506948616, 1363258195),
            make_word64(659060556, 3750685593),
            make_word64(883997877, 3785050280),
            make_word64(958139571, 3318307427),
            make_word64(1322822218, 3812723403),
            make_word64(1537002063, 2003034995),
            make_word64(1747873779, 3602036899),
            make_word64(1955562222, 1575990012),
            make_word64(2024104815, 1125592928),
            make_word64(2227730452, 2716904306),
            make_word64(2361852424, 442776044),
            make_word64(2428436474, 593698344),
            make_word64(2756734187, 3733110249),
            make_word64(3204031479, 2999351573),
            make_word64(3329325298, 3815920427),
            make_word64(3391569614, 3928383900),
            make_word64(3515267271, 566280711),
            make_word64(3940187606, 3454069534),
            make_word64(4118630271, 4000239992),
            make_word64(116418474, 1914138554),
            make_word64(174292421, 2731055270),
            make_word64(289380356, 3203993006),
            make_word64(460393269, 320620315),
            make_word64(685471733, 587496836),
            make_word64(852142971, 1086792851),
            make_word64(1017036298, 365543100),
            make_word64(1126000580, 2618297676),
            make_word64(1288033470, 3409855158),
            make_word64(1501505948, 4234509866),
            make_word64(1607167915, 987167468),
            make_word64(1816402316, 1246189591)
        ]
    }

    /// SHA-512 initial hash values.
    // local
    fn sha512_h0() -> [Word64; 8] {
        vec![
            make_word64(1779033703, 4089235720),
            make_word64(3144134277, 2227873595),
            make_word64(1013904242, 4271175723),
            make_word64(2773480762, 1595750129),
            make_word64(1359893119, 2917565137),
            make_word64(2600822924, 725511199),
            make_word64(528734635, 4215389547),
            make_word64(1541459225, 327033209)
        ]
    }

    /// Pad message for SHA-512.
    // local
    fn sha512_pad(msg: String) -> String {
        let ml = msg.len();
        let ml_bits = (ml * 8);
        let padded = concat(msg, bytes_byte(128));
        let pl = padded.len();
        let rem = al_mod(pl, 128);
        let zeros_needed = if ((rem as i64) > 112) {
            al_wrap((240 - (rem as i64)))
        } else {
            al_wrap((112 - (rem as i64)))
        };
        let padded_2 = concat(padded, zero_bytes(zeros_needed));
        let padded_3 = concat(padded_2, bytes_u64(0), bytes_u32_be(al_div(ml_bits, 4294967296)), bytes_u32_be(al_mod(ml_bits, 4294967296)));
        padded_3
    }

    /// Fill the 80-word message schedule, with the first 16 words loaded from the block.
    // local
    fn sha512_schedule(msg: String, off: i64, i: i64, w: [Word64; 80]) -> [Word64; 80] {
        if (i == 80) {
            w
        } else {
            let x = if (i < 16) {
                get_u64_be(msg, al_wrap((off + al_wrap((i * 8)))))
            } else {
                word64_add(word64_add(sha512_s1(al_at(w, al_wrap((i - 2)))), al_at(w, al_wrap((i - 7)))), word64_add(sha512_s0(al_at(w, al_wrap((i - 15)))), al_at(w, al_wrap((i - 16)))))
            };
            sha512_schedule(msg, off, al_wrap((i + 1)), map_put(w, i, x))
        }
    }

    /// Compress 80 rounds, then add the chaining state modulo 2^64.
    // local
    fn sha512_rounds(k: [Word64; 80], w: [Word64; 80], h: [Word64; 8], i: i64, a: Word64, b: Word64, c: Word64, d: Word64, e: Word64, f: Word64, g: Word64, hh: Word64) -> [Word64; 8] {
        if (i == 80) {
            vec![
                word64_add(al_at(h, 0), a),
                word64_add(al_at(h, 1), b),
                word64_add(al_at(h, 2), c),
                word64_add(al_at(h, 3), d),
                word64_add(al_at(h, 4), e),
                word64_add(al_at(h, 5), f),
                word64_add(al_at(h, 6), g),
                word64_add(al_at(h, 7), hh)
            ]
        } else {
            let t1 = word64_add(word64_add(word64_add(hh, sha512_cap_s1(e)), sha512_ch(e, f, g)), word64_add(al_at(k, i), al_at(w, i)));
            let t2 = word64_add(sha512_cap_s0(a), sha512_maj(a, b, c));
            sha512_rounds(k, w, h, al_wrap((i + 1)), word64_add(t1, t2), a, b, c, word64_add(d, t1), e, f, g)
        }
    }

    /// Walk SHA-512 blocks without copying a block or rebuilding round constants.
    // local
    fn sha512_loop(msg: String, off: i64, k: [Word64; 80], h: [Word64; 8]) -> String {
        if (off >= msg.len()) {
            concat(word64_be(al_at(h, 0)), word64_be(al_at(h, 1)), word64_be(al_at(h, 2)), word64_be(al_at(h, 3)), word64_be(al_at(h, 4)), word64_be(al_at(h, 5)), word64_be(al_at(h, 6)), word64_be(al_at(h, 7)))
        } else {
            let z = make_word64(0, 0);
            let w = sha512_schedule(msg, off, 0, vec![
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z,
                z
            ]);
            sha512_loop(msg, al_wrap((off + 128)), k, sha512_rounds(k, w, h, 0, al_at(h, 0), al_at(h, 1), al_at(h, 2), al_at(h, 3), al_at(h, 4), al_at(h, 5), al_at(h, 6), al_at(h, 7)))
        }
    }

    /// Compute the raw, 64-byte SHA-512 digest.
    pub fn sha512(msg: String) -> String {
        sha512_loop(sha512_pad(msg), 0, sha512_k(), sha512_h0())
    }

    /// Twice the Edwards constant, used in the extended-coordinate addition formula.
    // local
    fn ed_d2() -> Field {
        (vec![
            61785,
            4953,
            108261,
            56698,
            15125,
            54292,
            98386,
            24577,
            62417,
            31095,
            25504,
            105699,
            93695,
            52962,
            36891
        ]).clone()
    }

    /// Ed25519 curve constant d = -121665 / 121666 mod p.
    // local
    fn ed_d() -> Field {
        (vec![
            96419,
            68012,
            54130,
            93885,
            7562,
            27146,
            114729,
            77824,
            96744,
            15547,
            78288,
            118385,
            46847,
            92017,
            83981
        ]).clone()
    }

    /// Ed25519 base point y coordinate (4/5 mod p).
    // local
    fn ed_by() -> Field {
        (vec![
            26200,
            78643,
            104857,
            52428,
            26214,
            78643,
            104857,
            52428,
            26214,
            78643,
            104857,
            52428,
            26214,
            78643,
            104857
        ]).clone()
    }

    /// RFC 8032 square root of -1, used when the first root candidate has the opposite square.
    // local
    fn ed_sqrt_minus_one() -> Field {
        (vec![
            41136,
            107783,
            100041,
            71837,
            65095,
            13673,
            68704,
            85598,
            130007,
            19614,
            54080,
            123237,
            64541,
            74754,
            44556
        ]).clone()
    }

    /// Compute v^((p-5)/8) using 251 squares and 11 general products.
    // local
    fn ed_pow22523(v: Field) -> Field {
        fp_mul(fp_squares(head(fp_chain250(v)), 2), v)
    }

    /// Ed25519 base point x coordinate.
    // local
    fn ed_bx() -> Field {
        (vec![
            120090,
            18322,
            101208,
            22826,
            23163,
            66729,
            45853,
            47314,
            120540,
            71934,
            10552,
            32728,
            55013,
            112286,
            34212
        ]).clone()
    }

    /// Ed25519 base point in extended coordinates (x, y, z, t).
    // local
    fn ed_b() -> Vec<Field> {
        vec![ed_bx(), ed_by(), fp_small(1), fp_mul(ed_bx(), ed_by())]
    }

    /// Ed25519 identity point.
    // local
    fn ed_identity() -> Vec<Field> {
        vec![fp_small(0), fp_small(1), fp_small(1), fp_small(0)]
    }

    /// Ed25519 extended point addition.
    // local
    fn ed_point_add(p1: Vec<Field>, p2: Vec<Field>) -> Vec<Field> {
        let x1 = nth(0, p1);
        let y1 = nth(1, p1);
        let z1 = nth(2, p1);
        let t1 = nth(3, p1);
        let x2 = nth(0, p2);
        let y2 = nth(1, p2);
        let z2 = nth(2, p2);
        let t2 = nth(3, p2);
        let a = fp_mul(fp_sub(y1, x1), fp_sub(y2, x2));
        let b = fp_mul(fp_add(y1, x1), fp_add(y2, x2));
        let c = fp_mul(ed_d2(), fp_mul(t1, t2));
        let zz = fp_mul(z1, z2);
        let dd = fp_add(zz, zz);
        let e = fp_sub(b, a);
        let f = fp_sub(dd, c);
        let g = fp_add(dd, c);
        let hv = fp_add(b, a);
        let x3 = fp_mul(e, f);
        let y3 = fp_mul(g, hv);
        let t3 = fp_mul(e, hv);
        let z3 = fp_mul(f, g);
        vec![x3, y3, z3, t3]
    }

    /// Double an extended Edwards point (a = -1) using four squares and four products.
    // local
    fn ed_point_double(p: Vec<Field>) -> Vec<Field> {
        let x = nth(0, p);
        let y = nth(1, p);
        let z = nth(2, p);
        let a = fp_square(x);
        let b = fp_square(y);
        let z2 = fp_square(z);
        let c = fp_add(z2, z2);
        let d = fp_sub(fp_small(0), a);
        let e = fp_sub(fp_sub(fp_square(fp_add(x, y)), a), b);
        let g = fp_add(d, b);
        let f = fp_sub(g, c);
        let h = fp_sub(d, b);
        vec![fp_mul(e, f), fp_mul(g, h), fp_mul(f, g), fp_mul(e, h)]
    }

    /// Copy the four 15-limb coordinates of one point into its 60-limb slot of a flat table.
    // local
    fn ed_table_store(tbl: [i64; 960], pt: Vec<Field>, base: i64, i: i64) -> [i64; 960] {
        if (i == 60) {
            tbl
        } else {
            let tbl_2: [i64; 960] = map_put(tbl, al_wrap((base + i)), al_vec_ref(nth(al_wrap(al_div(i, 15)), pt), al_mod(i, 15)));
            ed_table_store(tbl_2, pt, base, al_wrap((i + 1)))
        }
    }

    /// Append [j]P for j = 2..15, doubling once and then adding the base point to the previous entry.
    // local
    fn ed_table_fill(tbl: [i64; 960], p: Vec<Field>, prev: Vec<Field>, j: i64) -> [i64; 960] {
        if (j == 16) {
            tbl
        } else {
            let cur = (if (j == 2) { ed_point_double(p) } else { ed_point_add(prev, p) });
            let tbl_2: [i64; 960] = ed_table_store(tbl, cur, al_wrap((j * 60)), 0);
            ed_table_fill(tbl_2, p, cur, al_wrap((j + 1)))
        }
    }

    /// Precompute [0]P..[15]P as one 960-limb table for the radix-16 fixed-window multiplication.
    // local
    fn ed_table(p: Vec<Field>) -> [i64; 960] {
        let tbl: [i64; 960] = ed_table_store(vec![0; (960) as usize], ed_identity(), 0, 0);
        let tbl_2: [i64; 960] = ed_table_store(tbl, p, 60, 0);
        ed_table_fill(tbl_2, p, p, 2)
    }

    /// Build all-ones/all-zero masks for a secret digit with arithmetic only, so no entry choice branches.
    // local
    fn ed_digit_masks(digit: i64, m: [i64; 16], j: i64) -> [i64; 16] {
        if (j == 16) {
            m
        } else {
            let m_2: [i64; 16] = map_put(m, j, al_wrap((0 - ((al_wrap(((j ^ digit) - 1)) >> 8) & 1))));
            ed_digit_masks(digit, m_2, al_wrap((j + 1)))
        }
    }

    /// OR one limb of every table entry under its mask; all sixteen entries are read for every digit.
    // local
    fn ed_table_limb(tbl: [i64; 960], masks: [i64; 16], off: i64, j: i64, acc: i64) -> i64 {
        if (j == 16) {
            acc
        } else {
            ed_table_limb(tbl, masks, al_wrap((off + 60)), al_wrap((j + 1)), (acc | (al_vec_ref(masks, j) & al_vec_ref(tbl, off))))
        }
    }

    /// Materialize coordinate c of the selected entry, either under masks or (masks nil) by direct index.
    // local
    fn ed_table_coord(tbl: [i64; 960], masks: Option<[i64; 16]>, digit: i64, c: i64, v: [i64; 15], i: i64) -> Field {
        if (i == 15) {
            v
        } else {
            let off = al_wrap((al_wrap((c * 15)) + i));
            let x = if masks.is_none() {
                al_vec_ref(tbl, al_wrap((al_wrap((digit * 60)) + off)))
            } else {
                ed_table_limb(tbl, masks, off, 0, 0)
            };
            let v_2: [i64; 15] = map_put(v, i, x);
            ed_table_coord(tbl, masks, digit, c, v_2, al_wrap((i + 1)))
        }
    }

    /// Read [digit]P; secret digits use the constant-time masked scan, public ones a direct index.
    // local
    fn ed_table_entry(tbl: [i64; 960], digit: i64, secret: bool) -> Vec<Field> {
        let masks = (if al_truthy(secret) { ed_digit_masks(digit, vec![0; (16) as usize], 0) } else { None });
        vec![
            ed_table_coord(tbl, masks, digit, 0, vec![0; (15) as usize], 0),
            ed_table_coord(tbl, masks, digit, 1, vec![0; (15) as usize], 0),
            ed_table_coord(tbl, masks, digit, 2, vec![0; (15) as usize], 0),
            ed_table_coord(tbl, masks, digit, 3, vec![0; (15) as usize], 0)
        ]
    }

    /// Four dedicated doublings and one complete addition per nibble, from the top nibble down, for every scalar.
    // local
    fn ed_window_loop(scalar: String, tbl: [i64; 960], secret: bool, w: i64, acc: Vec<Field>) -> Vec<Field> {
        if (w < 0) {
            acc
        } else {
            let d = ((al_at(scalar, (w >> 1)) >> (al_wrap(((w & 1) << 2)) & 63)) & 15);
            let acc_2 = ed_point_double(ed_point_double(ed_point_double(ed_point_double(acc))));
            ed_window_loop(scalar, tbl, secret, al_wrap((w - 1)), ed_point_add(acc_2, ed_table_entry(tbl, d, secret)))
        }
    }

    /// Multiply by a 32-byte little-endian scalar; secret scalars run the same operations for every value.
    // local
    fn ed_scalarmult(scalar: String, tbl: [i64; 960], secret: bool) -> Vec<Field> {
        ed_window_loop(scalar, tbl, secret, 63, ed_identity())
    }

    /// The masked and direct table walks must agree, including the all-ones digit and [L]B = identity.
    // local
    fn ed_window_self_check() -> bool {
        let tbl = ed_table(ed_b());
        let k = concat(bytes_u64(-1), bytes_u64(81985529216486895), zero_bytes(15), bytes_byte(15));
        let lb = decimal_to_le32("7237005577332262213973186563042994240857116359379907606001950938285454250989");
        (
            (ed_encode_point(ed_scalarmult(k, tbl, true)) == ed_encode_point(ed_scalarmult(k, tbl, None))) &&
            (ed_encode_point(ed_scalarmult(lb, tbl, true)) == ed_encode_point(ed_identity()))
        )
    }

    /// Encode Ed25519 point to 32 bytes.
    // local
    fn ed_encode_point(pt: Vec<Field>) -> String {
        let x = nth(0, pt);
        let y = nth(1, pt);
        let z = nth(2, pt);
        let zi = fp_inv(z);
        let xn = fp_to_bytes(fp_mul(x, zi));
        let yn = fp_mul(y, zi);
        let enc = fp_to_bytes(yn);
        if ((al_at(xn, 0) & 1) == 1) {
            concat((&enc[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(enc, 31) | 128)))
        } else {
            enc
        }
    }

    /// Decode 32-byte compressed Ed25519 point; returns nil on invalid encoding.
    // local
    fn ed_decode_point(s: String) -> Option<Vec<Field>> {
        let raw_y = concat((&s[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(s, 31) & 127)));
        let y = fp_load(raw_y, 0, vec![0; (15) as usize]);
        let x_sign = (al_at(s, 31) & 128);
        if (!(raw_y == fp_to_bytes(y))) {
            None
        } else {
            let y2 = fp_mul(y, y);
            let num = fp_sub(y2, fp_small(1));
            let den = fp_add(fp_mul(ed_d(), y2), fp_small(1));
            let v2 = fp_mul(den, den);
            let v3 = fp_mul(v2, den);
            let v7 = fp_mul(fp_mul(v3, v3), den);
            let x = fp_mul(fp_mul(num, v3), ed_pow22523(fp_mul(num, v7)));
            let check = fp_mul(den, fp_mul(x, x));
            let x_2 = (if al_truthy(fp_eq(check, num)) { x } else { (if al_truthy(fp_eq(check, fp_sub(fp_small(0), num))) { fp_mul(x, ed_sqrt_minus_one()) } else { None }) });
            if x_2.is_none() {
                None
            } else if (al_truthy(fp_eq(x_2, fp_small(0))) && (!(x_sign == 0))) {
                None
            } else {
                let x_3 = (if (((al_at(fp_to_bytes(x_2), 0) & 1) == 0) && (!(x_sign == 0))) { fp_sub(fp_small(0), x_2) } else { (if (((al_at(fp_to_bytes(x_2), 0) & 1) == 1) && (x_sign == 0)) { fp_sub(fp_small(0), x_2) } else { x_2 }) });
                vec![x_3, y, fp_small(1), fp_mul(x_3, y)]
            }
        }
    }

    /// Expand Ed25519 secret: returns (cons scalar prefix).
    // local
    fn ed_expand_secret(seed: String) -> (String, String) {
        let h = sha512(seed);
        let a_bytes = (&h[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let b0 = (al_at(a_bytes, 0) & 248);
        let b31 = ((al_at(a_bytes, 31) & 63) | 64);
        let a = concat(bytes_byte(b0), (&a_bytes[1..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(b31));
        cons(a, (&h[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }

    /// Compute Ed25519 public key from seed with the constant-time base-point multiplication.
    // local
    fn ed25519_pubkey(seed: String) -> String {
        let expanded = ed_expand_secret(seed);
        let a = head(expanded);
        ed_encode_point(ed_scalarmult(a, ed_table(ed_b()), true))
    }

    /// Reduce the 64-byte little-endian hash modulo the group order.
    // local
    fn ed_hash_to_scalar(h: String) -> String {
        decimal_to_le32((al_mod((((le32_decimal((&h[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) as i64) + (bigint("115792089237316195423570985008687907853269984665640564039457584007913129639936") * ((le32_decimal((&h[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */))) as i64))), bigint("7237005577332262213973186563042994240857116359379907606001950938285454250989"))).to_string())
    }

    /// Sign a message with Ed25519 (returns 64-byte signature). Both secret scalar multiplications
    /// share one base-point table and use the masked fixed-window lookup, so no table read depends on a key bit.
    pub fn ed25519_sign(seed: String, msg: String) -> String {
        if (!(seed.len() == 32)) {
            panic!("{}", "Ed25519 requires a 32-byte seed");
        } else {
            let expanded = ed_expand_secret(seed);
            let a = head(expanded);
            let prefix = tail(expanded);
            let btbl = ed_table(ed_b());
            let pub_ = ed_encode_point(ed_scalarmult(a, btbl, true));
            let r_hash = sha512(concat(prefix, msg));
            let r_sc = ed_hash_to_scalar(r_hash);
            let r_enc = ed_encode_point(ed_scalarmult(r_sc, btbl, true));
            let k_hash = sha512(concat(r_enc, pub_, msg));
            let k = ed_hash_to_scalar(k_hash);
            let sv = decimal_to_le32((al_mod(((le32_decimal(r_sc) as i64) + ((le32_decimal(k) as i64) * (le32_decimal(a) as i64))), bigint("7237005577332262213973186563042994240857116359379907606001950938285454250989"))).to_string());
            concat(r_enc, sv)
        }
    }

    /// Three dedicated doublings detect pure torsion without a 256-step multiplication or affine encoding.
    // local
    fn ed_small_order(p: Vec<Field>) -> bool {
        let q = ed_point_double(p);
        let q_2 = ed_point_double(q);
        let q_3 = ed_point_double(q_2);
        if al_truthy(fp_eq(nth(0, q_3), fp_small(0))) {
            fp_eq(nth(1, q_3), nth(2, q_3))
        } else {
            None
        }
    }

    /// Compare two extended points projectively without computing two field inverses.
    // local
    fn ed_point_eq(a: Vec<Field>, b: Vec<Field>) -> bool {
        let az = nth(2, a);
        let bz = nth(2, b);
        if al_truthy(fp_eq(fp_mul(nth(0, a), bz), fp_mul(nth(0, b), az))) {
            fp_eq(fp_mul(nth(1, a), bz), fp_mul(nth(1, b), az))
        } else {
            None
        }
    }

    /// Verify the exact (uncofactored) RFC 8032 equation using canonical inputs and rejecting torsion-only points.
    pub fn ed25519_verify(pub_: String, msg: String, sig: String) -> bool {
        if ((!(pub_.len() == 32)) || (!(sig.len() == 64))) {
            None
        } else {
            let sv = (&sig[32..64] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if ((le32_decimal(sv) as i64) >= bigint("7237005577332262213973186563042994240857116359379907606001950938285454250989")) {
                None
            } else {
                let r_bytes = (&sig[0..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let r = ed_decode_point(r_bytes);
                let a = ed_decode_point(pub_);
                if (r.is_none() || a.is_none() || al_truthy(ed_small_order(r)) || al_truthy(ed_small_order(a))) {
                    None
                } else {
                    let k = ed_hash_to_scalar(sha512(concat(r_bytes, pub_, msg)));
                    let sb = ed_scalarmult(sv, ed_table(ed_b()), None);
                    let ka = ed_scalarmult(k, ed_table(a), None);
                    ed_point_eq(sb, ed_point_add(r, ka))
                }
            }
        }
    }

    /// Multiply a nonnegative decimal string by 256 and add one byte using fixnum digits.
    // local
    fn decimal_mul_byte_loop(s: String, i: i64, carry: i64, acc: String) -> String {
        if (i < 0) {
            if (carry == 0) {
                acc
            } else {
                concat(carry.to_string(), acc)
            }
        } else {
            let v = al_wrap((al_wrap((al_wrap((al_at(s, i) - 48)) * 256)) + carry));
            let digit = al_mod(v, 10);
            decimal_mul_byte_loop(s, al_wrap((i - 1)), al_wrap(al_div(v, 10)), concat(bytes_byte(al_wrap((48 + digit))), acc))
        }
    }

    /// Decode bytes to a decimal string so arbitrary integers never cross a typed boundary.
    // local
    fn be_to_decimal_loop(s: String, i: i64, v: String) -> String {
        if (i >= s.len()) {
            v
        } else {
            be_to_decimal_loop(s, al_wrap((i + 1)), decimal_mul_byte_loop(v, al_wrap((v.len() - 1)), al_at(s, i), ""))
        }
    }

    /// Emit fixed-width bytes while carrying the exact value as a decimal string.
    // local
    fn int_string_to_be_loop(v: String, n: i64, acc: Vec<String>) -> String {
        if (n == 0) {
            bytes_concat(acc)
        } else {
            let number = (v as i64);
            int_string_to_be_loop((al_div(number, 256)).to_string(), al_wrap((n - 1)), cons(bytes_byte(((al_mod(number, 256)) as i64)), acc))
        }
    }

    /// Count significant bits while carrying the exact value as decimal text.
    // local
    fn int_bit_length(v: String, n: i64) -> i64 {
        let number = (v as i64);
        if (number == 0) {
            n
        } else {
            int_bit_length((al_div(number, 2)).to_string(), al_wrap((n + 1)))
        }
    }

    /// Binary modular exponentiation with exact state serialized across recursive calls.
    // local
    fn mod_pow_loop(base_str: String, exp_str: String, m_str: String, acc_str: String) -> String {
        let base = (base_str as i64);
        let exp = (exp_str as i64);
        let m = (m_str as i64);
        let acc = (acc_str as i64);
        if (exp == 0) {
            acc_str
        } else {
            mod_pow_loop((al_mod((base * base), m)).to_string(), (al_div(exp, 2)).to_string(), m_str, (if (al_mod(exp, 2) == 1) { al_mod((acc * base), m) } else { acc }).to_string())
        }
    }

    /// Jacobian P-256 point. Decimal coordinates keep BigInts out of typed fields: each function parses the coordinates
    /// it needs into local exact integers and binds the field prime p (115792...) or the group order n locally.
    pub struct P256Point {
        pub x: String,
        pub y: String,
        pub z: String,
    }

    pub fn make_p256point(x: String, y: String, z: String) -> P256Point {
        P256Point { x, y, z }
    }

    /// Return the P-256 identity point.
    // local
    fn p256_infinity() -> P256Point {
        make_p256point("0", "1", "0")
    }

    /// Double a Jacobian point using the a=-3 formulas from SEC 1.
    // local
    fn p256_double(p: P256Point) -> P256Point {
        let y = (p256point_y(p) as i64);
        let z = (p256point_z(p) as i64);
        if ((z == 0) || (y == 0)) {
            p256_infinity()
        } else {
            let pp = bigint("115792089210356248762697446949407573530086143415290314195533631308867097853951");
            let x = (p256point_x(p) as i64);
            let yy = al_mod((y * y), pp);
            let yyyy = al_mod((yy * yy), pp);
            let zz = al_mod((z * z), pp);
            let s = al_mod((4 * (x * yy)), pp);
            let m = al_mod((3 * (al_mod((x - zz), pp) * al_mod((x + zz), pp))), pp);
            let nx = al_mod(((m * m) - (2 * s)), pp);
            let ny = al_mod(((m * al_mod((s - nx), pp)) - (8 * yyyy)), pp);
            let nz = al_mod((2 * (y * z)), pp);
            make_p256point(nx.to_string(), ny.to_string(), nz.to_string())
        }
    }

    /// Add two Jacobian points, handling identity, equality and opposite points explicitly.
    // local
    fn p256_add(p: P256Point, q: P256Point) -> P256Point {
        let pz = (p256point_z(p) as i64);
        let qz = (p256point_z(q) as i64);
        if (pz == 0) {
            q
        } else if (qz == 0) {
            p
        } else {
            let pp = bigint("115792089210356248762697446949407573530086143415290314195533631308867097853951");
            let z1z1 = al_mod((pz * pz), pp);
            let z2z2 = al_mod((qz * qz), pp);
            let u1 = al_mod(((p256point_x(p) as i64) * z2z2), pp);
            let u2 = al_mod(((p256point_x(q) as i64) * z1z1), pp);
            let s1 = al_mod(((p256point_y(p) as i64) * (qz * z2z2)), pp);
            let s2 = al_mod(((p256point_y(q) as i64) * (pz * z1z1)), pp);
            if (u1 == u2) {
                if (s1 == s2) {
                    p256_double(p)
                } else {
                    p256_infinity()
                }
            } else {
                let h = al_mod((u2 - u1), pp);
                let r = al_mod((s2 - s1), pp);
                let hh = al_mod((h * h), pp);
                let hhh = al_mod((h * hh), pp);
                let v = al_mod((u1 * hh), pp);
                let nx = al_mod((((r * r) - hhh) - (2 * v)), pp);
                let ny = al_mod(((r * al_mod((v - nx), pp)) - (s1 * hhh)), pp);
                let nz = al_mod((h * (pz * qz)), pp);
                make_p256point(nx.to_string(), ny.to_string(), nz.to_string())
            }
        }
    }

    /// Multiply a public P-256 point with double-and-add using a serialized scalar.
    // local
    fn p256_mul_loop(k_str: String, p: P256Point, acc: P256Point) -> P256Point {
        let k = (k_str as i64);
        if (k == 0) {
            acc
        } else {
            p256_mul_loop((al_div(k, 2)).to_string(), p256_double(p), (if (al_mod(k, 2) == 1) { p256_add(acc, p) } else { acc }))
        }
    }

    /// Convert a non-infinity Jacobian x coordinate to serialized affine form.
    // local
    fn p256_affine_x(p: P256Point) -> String {
        let pp = bigint("115792089210356248762697446949407573530086143415290314195533631308867097853951");
        let zi = ((mod_pow_loop((al_mod((p256point_z(p) as i64), pp)).to_string(), (pp - 2).to_string(), pp.to_string(), "1")) as i64);
        let zi2 = al_mod((zi * zi), pp);
        (al_mod(((p256point_x(p) as i64) * zi2), pp)).to_string()
    }

    /// Validate and decode an uncompressed SEC1 P-256 public point.
    // local
    fn p256_decode_public(wire: String) -> Option<P256Point> {
        if ((!(wire.len() == 65)) || (!(al_at(wire, 0) == 4))) {
            None
        } else {
            let pp = bigint("115792089210356248762697446949407573530086143415290314195533631308867097853951");
            let x = ((be_to_decimal_loop((&wire[1..33] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, "0")) as i64);
            let y = ((be_to_decimal_loop((&wire[33..65] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, "0")) as i64);
            if ((x >= pp) ||
                (y >= pp) ||
                (!(al_mod((y * y), pp) == al_mod(((((x * x) * x) - (3 * x)) + bigint("41058363725152142129326129780047268409114441015993725554835256314039467401291")), pp)))) {
                None
            } else {
                make_p256point(x.to_string(), y.to_string(), "1")
            }
        }
    }

    /// Parse one canonical positive DER INTEGER and return its value and next offset.
    // local
    fn der_positive_integer(s: String, off: i64, end: i64) -> Option<(String, i64)> {
        if ((al_wrap((off + 2)) > end) || (!(al_at(s, off) == 2))) {
            None
        } else {
            let n = al_at(s, al_wrap((off + 1)));
            let start = al_wrap((off + 2));
            let next = al_wrap((start + n));
            if ((n == 0) ||
                (n >= 128) ||
                (next > end) ||
                (!((al_at(s, start) & 128) == 0)) ||
                ((n > 1) && (al_at(s, start) == 0) && ((al_at(s, al_wrap((start + 1))) & 128) == 0))) {
                None
            } else {
                cons(
                    ((be_to_decimal_loop((&s[start..next] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, "0")) as i64).to_string(),
                    next
                )
            }
        }
    }

    /// Parse a strict ECDSA-Sig-Value SEQUENCE containing exactly canonical r and s.
    // local
    fn ecdsa_der_rs(sig: String) -> Option<(String, String)> {
        if ((sig.len() < 6) ||
            (!(al_at(sig, 0) == 48)) ||
            (!(al_at(sig, 1) == al_wrap((sig.len() - 2)))) ||
            (sig.len() >= 128)) {
            None
        } else {
            let r = der_positive_integer(sig, 2, sig.len());
            if r.is_none() {
                None
            } else {
                let s = der_positive_integer(sig, tail(r), sig.len());
                if (s.is_none() || (!(tail(s) == sig.len()))) {
                    None
                } else {
                    cons(head(r), head(s))
                }
            }
        }
    }

    /// Verify ASN.1 DER ECDSA-P256-SHA256 with strict point, scalar and integer validation (n is the group order).
    pub fn ecdsa_p256_verify(public_key: String, msg: String, signature: String) -> bool {
        let q = p256_decode_public(public_key);
        let rs = ecdsa_der_rs(signature);
        if (q.is_none() || rs.is_none()) {
            None
        } else {
            let pn = bigint("115792089210356248762697446949407573529996955224135760342422259061068512044369");
            let r = (head(rs) as i64);
            let s = (tail(rs) as i64);
            if ((r <= 0) || (r >= pn) || (s <= 0) || (s >= pn)) {
                None
            } else {
                let w = ((mod_pow_loop((al_mod(s, pn)).to_string(), (pn - 2).to_string(), pn.to_string(), "1")) as i64);
                let z = ((be_to_decimal_loop(sha256(msg), 0, "0")) as i64);
                let u1 = al_mod((z * w), pn);
                let u2 = al_mod((r * w), pn);
                let g = make_p256point(
                    "48439561293906451759052585252797914202762949526041747995844080717082404635286",
                    "36134250956749795798585127919587881956611106672985015071877198253568414405109",
                    "1"
                );
                let rpoint = p256_add(p256_mul_loop(u1.to_string(), g, p256_infinity()), p256_mul_loop(u2.to_string(), q, p256_infinity()));
                ((!((p256point_z(rpoint) as i64) == 0)) && (al_mod((p256_affine_x(rpoint) as i64), pn) == r))
            }
        }
    }

    /// The NIST P-256 base point G in Jacobian form.
    // local
    fn p256_generator() -> P256Point {
        make_p256point(
            "48439561293906451759052585252797914202762949526041747995844080717082404635286",
            "36134250956749795798585127919587881956611106672985015071877198253568414405109",
            "1"
        )
    }

    /// Montgomery ladder over the 33-byte big-endian scalar kb from bit i down to 0, keeping r1 = r0 + G.
    /// Each step performs exactly one add and one double whatever the bit, so the step sequence is fixed.
    // local
    fn p256_ladder(kb: String, i: i64, r0: P256Point, r1: P256Point) -> P256Point {
        if (i < 0) {
            r0
        } else {
            let bit = ((al_at(kb, al_wrap((32 - (i >> 3)))) >> ((i & 7) & 63)) & 1);
            let sum_2 = p256_add(r0, r1);
            let dbl = p256_double((if (bit == 1) { r1 } else { r0 }));
            if (bit == 1) {
                p256_ladder(kb, al_wrap((i - 1)), sum_2, dbl)
            } else {
                p256_ladder(kb, al_wrap((i - 1)), dbl, sum_2)
            }
        }
    }

    /// Multiply G by a secret scalar 1 <= k < n given as 32 bytes. k + n (or k + 2n) lies in [2^256, 2^257) and is
    /// congruent to k, so every signature runs 257 ladder steps whatever the leading zero bits of k (n is the order).
    // local
    fn p256_mul_base_secret(kb: String) -> P256Point {
        let pn = bigint("115792089210356248762697446949407573529996955224135760342422259061068512044369");
        let k1 = (((be_to_decimal_loop(kb, 0, "0")) as i64) + pn);
        let k2 = if (k1 < bigint("115792089237316195423570985008687907853269984665640564039457584007913129639936")) {
            (k1 + pn)
        } else {
            k1
        };
        p256_ladder(int_string_to_be_loop(k2.to_string(), 33, None), 255, p256_generator(), p256_double(p256_generator()))
    }

    /// Encode a non-infinity Jacobian point as an uncompressed 65-byte SEC1 point (p is the field prime).
    // local
    fn p256_encode_affine(p: P256Point) -> String {
        let pp = bigint("115792089210356248762697446949407573530086143415290314195533631308867097853951");
        let zi = ((mod_pow_loop((al_mod((p256point_z(p) as i64), pp)).to_string(), (pp - 2).to_string(), pp.to_string(), "1")) as i64);
        let zi2 = al_mod((zi * zi), pp);
        let zi3 = al_mod((zi2 * zi), pp);
        concat(bytes_byte(4), int_string_to_be_loop((al_mod(((p256point_x(p) as i64) * zi2), pp)).to_string(), 32, None), int_string_to_be_loop((al_mod(((p256point_y(p) as i64) * zi3), pp)).to_string(), 32, None))
    }

    /// A usable P-256 private scalar is exactly 32 big-endian bytes encoding 1 <= d < n.
    // local
    fn p256_scalar_ok(d: String) -> bool {
        if (d.len() == 32) {
            {
                let v = ((be_to_decimal_loop(d, 0, "0")) as i64);
                (
                    (v > 0) &&
                    (v < bigint("115792089210356248762697446949407573529996955224135760342422259061068512044369"))
                )
            }
        } else {
            None
        }
    }

    /// Derive the uncompressed SEC1 public point d*G for a 32-byte P-256 private key, or nil if d is out of range.
    pub fn ecdsa_p256_public_key(private_key: String) -> Option<String> {
        if (!al_truthy(p256_scalar_ok(private_key))) {
            None
        } else {
            p256_encode_affine(p256_mul_base_secret(private_key))
        }
    }

    /// Minimal positive DER INTEGER for a 32-byte unsigned big-endian value (zero bytes stripped from i).
    // local
    fn der_uint32_bytes(v: String, i: i64) -> String {
        if ((i < 31) && (al_at(v, i) == 0)) {
            der_uint32_bytes(v, al_wrap((i + 1)))
        } else if (al_at(v, i) >= 128) {
            der_wrap(2, concat(bytes_byte(0), (&v[i..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
        } else {
            der_wrap(2, (&v[i..32] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        }
    }

    /// One ECDSA attempt with nonce bytes kb (1 <= k < n): DER ECDSA-Sig-Value, or nil if r or s is zero.
    // local
    fn ecdsa_p256_sign_with(d_bytes: String, z_bytes: String, kb: String) -> Option<String> {
        let pn = bigint("115792089210356248762697446949407573529996955224135760342422259061068512044369");
        let d = ((be_to_decimal_loop(d_bytes, 0, "0")) as i64);
        let z = ((be_to_decimal_loop(z_bytes, 0, "0")) as i64);
        let k = ((be_to_decimal_loop(kb, 0, "0")) as i64);
        let r = al_mod((p256_affine_x(p256_mul_base_secret(kb)) as i64), pn);
        let s = al_mod((((mod_pow_loop((al_mod(k, pn)).to_string(), (pn - 2).to_string(), pn.to_string(), "1")) as i64) * (z + (r * d))), pn);
        if ((r == 0) || (s == 0)) {
            None
        } else {
            der_seq(concat(der_uint32_bytes(int_string_to_be_loop(r.to_string(), 32, None), 0), der_uint32_bytes(int_string_to_be_loop(s.to_string(), 32, None), 0)))
        }
    }

    /// RFC 6979 3.2 step h for qlen = hlen = 256: T = V = HMAC_K(V); sign when 1 <= T < n and r, s are
    /// nonzero, else K = HMAC_K(V || 0x00), V = HMAC_K(V) and retry (bounded; failure is astronomically rare).
    // local
    fn ecdsa_rfc6979_loop(d: String, z: String, kk: String, v0: String, tries: i64) -> Option<String> {
        if (tries <= 0) {
            None
        } else {
            let v = hmac_sha256(kk, v0);
            let sig = (if al_truthy(p256_scalar_ok(v)) { ecdsa_p256_sign_with(d, z, v) } else { None });
            if (!sig.is_none()) {
                sig
            } else {
                let kk2 = hmac_sha256(kk, concat(v, bytes_byte(0)));
                ecdsa_rfc6979_loop(d, z, kk2, hmac_sha256(kk2, v), al_wrap((tries - 1)))
            }
        }
    }

    /// Deterministic ECDSA-P256-SHA256 (RFC 6979) returning a DER signature, or nil for a private key
    /// outside 1 <= d < n. The hash is reduced mod n (bits2octets) before seeding HMAC-DRBG.
    pub fn ecdsa_p256_sign(private_key: String, msg: String) -> Option<String> {
        if (!al_truthy(p256_scalar_ok(private_key))) {
            None
        } else {
            let h1 = int_string_to_be_loop((al_mod(((be_to_decimal_loop(sha256(msg), 0, "0")) as i64), bigint("115792089210356248762697446949407573529996955224135760342422259061068512044369"))).to_string(), 32, None);
            let one = bytes_u64(72340172838076673);
            let v0 = concat(one, one, one, one);
            let k1 = hmac_sha256(zero_bytes(32), concat(v0, bytes_byte(0), private_key, h1));
            let v1 = hmac_sha256(k1, v0);
            let k2 = hmac_sha256(k1, concat(v1, bytes_byte(1), private_key, h1));
            ecdsa_rfc6979_loop(private_key, h1, k2, hmac_sha256(k2, v1), 64)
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
                                ((&der[al_wrap((nth(1, bits) + 1))..nth(2, bits)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == ecdsa_p256_public_key(d))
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
        let ver = (if al_truthy(ok_seq) { der_read_tlv(der, nth(1, seq), nth(2, seq)) } else { None });
        let ok_ver = (
            (!ver.is_none()) &&
            (
                (nth(0, ver) == 2) &&
                ((al_wrap((nth(2, ver) - nth(1, ver))) == 1) && (al_at(der, nth(1, ver)) == 1))
            )
        );
        let key = (if al_truthy(ok_ver) { der_read_tlv(der, nth(3, ver), nth(2, seq)) } else { None });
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
                if al_truthy(der_tlv_oid_is(der, curve, oid_prime256v1())) {
                    (nth(3, curve) == nth(2, params))
                } else {
                    None
                }
            };
            if (((after_params == stop) || (!t1.is_none())) &&
                al_truthy(curve_ok) &&
                al_truthy(p256_scalar_ok(d)) &&
                al_truthy(sec1_public_ok(der, t1, stop, d))) {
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
        let ver = (if al_truthy(ok_seq) { der_read_tlv(der, nth(1, seq), nth(2, seq)) } else { None });
        let ok_ver = (
            (!ver.is_none()) &&
            (
                (nth(0, ver) == 2) &&
                ((al_wrap((nth(2, ver) - nth(1, ver))) == 1) && (al_at(der, nth(1, ver)) <= 1))
            )
        );
        let alg = (if al_truthy(ok_ver) { der_read_tlv(der, nth(3, ver), nth(2, seq)) } else { None });
        let oid = if (alg.is_none() || (!(nth(0, alg) == 48))) {
            None
        } else {
            der_read_tlv(der, nth(1, alg), nth(2, alg))
        };
        let key = (if oid.is_none() { None } else { der_read_tlv(der, nth(3, alg), nth(2, seq)) });
        if (key.is_none() || (!(nth(0, key) == 4))) {
            None
        } else if (al_truthy(der_tlv_oid_is(der, oid, concat(bytes_byte(43), bytes_byte(101), bytes_byte(112)))) &&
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
        } else if al_truthy(der_tlv_oid_is(der, oid, oid_ec_public_key())) {
            let curve = (if (nth(3, oid) == nth(2, alg)) { None } else { der_read_tlv(der, nth(3, oid), nth(2, alg)) });
            if (al_truthy(der_tlv_oid_is(der, curve, oid_prime256v1())) && (nth(3, curve) == nth(2, alg))) {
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
    /// (P-256 or Ed25519). Returns (cons 'p256 d) or (cons 'ed25519 seed), or nil for anything else.
    pub fn acr_tls_parse_ec_key(pem: String) -> Option<(Symbol, String)> {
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

    /// Expand MGF1-SHA256 blocks until exactly mask-len bytes have been produced.
    // local
    fn mgf1_loop(seed: String, mask_len: i64, counter: i64, acc: String) -> String {
        if (acc.len() >= mask_len) {
            (&acc[0..mask_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            mgf1_loop(seed, mask_len, al_wrap((counter + 1)), concat(acc, sha256(concat(seed, bytes_u32_be(counter)))))
        }
    }

    /// MGF1 with SHA-256.
    // local
    fn mgf1_sha256(seed: String, mask_len: i64) -> String {
        mgf1_loop(seed, mask_len, 0, "")
    }

    /// Require a run of zero bytes followed by the PSS 0x01 delimiter.
    // local
    fn pss_db_prefix_ok(db: String, i: i64, one: i64) -> bool {
        if (i == one) {
            (al_at(db, i) == 1)
        } else if (!(al_at(db, i) == 0)) {
            None
        } else {
            pss_db_prefix_ok(db, al_wrap((i + 1)), one)
        }
    }

    /// Recover a fixed-width RSA encoded message after checking signature range.
    // local
    fn rsa_recover(modulus: String, exponent: i64, signature: String) -> Option<String> {
        let n = ((be_to_decimal_loop(modulus, 0, "0")) as i64);
        let s = ((be_to_decimal_loop(signature, 0, "0")) as i64);
        let k = modulus.len();
        if ((k < 256) ||
            (k > 512) ||
            (!(signature.len() == k)) ||
            (exponent <= 1) ||
            ((exponent & 1) == 0) ||
            (s >= n) ||
            (n == 0) ||
            (al_mod(n, 2) == 0) ||
            (!((al_at(modulus, 0) & 128) == 128))) {
            None
        } else {
            int_string_to_be_loop(mod_pow_loop((al_mod(s, n)).to_string(), exponent.to_string(), n.to_string(), "1"), k, None)
        }
    }

    /// Verify RSA-PSS-SHA256 with MGF1-SHA256 and the TLS-required 32-byte salt.
    pub fn rsa_pss_sha256_verify(modulus: String, exponent: i64, msg: String, signature: String) -> bool {
        let em = rsa_recover(modulus, exponent, signature);
        if em.is_none() {
            None
        } else {
            let em_len = em.len();
            let em_bits = al_wrap((int_bit_length(be_to_decimal_loop(modulus, 0, "0"), 0) - 1));
            let unused = al_wrap((al_wrap((em_len * 8)) - em_bits));
            let db_len = al_wrap((em_len - 33));
            if ((db_len <= 32) || (unused < 1) || (unused > 8) || (!(al_at(em, al_wrap((em_len - 1))) == 188))) {
                None
            } else {
                let masked = (&em[0..db_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let h = (&em[db_len..al_wrap((em_len - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let mask = mgf1_sha256(h, db_len);
                let db0 = bytes_xor(masked, mask);
                let top_mask = (255 >> (unused & 63));
                let db = concat(bytes_byte((al_at(db0, 0) & top_mask)), (&db0[1..db_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let one = al_wrap((db_len - 33));
                let salt = (&db[al_wrap((db_len - 32))..db_len] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let hp = sha256(concat(zero_bytes(8), sha256(msg), salt));
                if ((al_at(masked, 0) & (top_mask ^ 255)) == 0) {
                    (if al_truthy(pss_db_prefix_ok(db, 0, one)) { bytes_ct_eq(h, hp) } else { None })
                } else {
                    None
                }
            }
        }
    }

    /// Verify the exact SHA-256 DigestInfo tail of an EMSA-PKCS1-v1_5 block.
    pub fn rsa_pkcs1_sha256_verify(modulus: String, exponent: i64, msg: String, signature: String) -> bool {
        let em = rsa_recover(modulus, exponent, signature);
        let prefix = concat(bytes_byte(48), bytes_byte(49), bytes_byte(48), bytes_byte(13), bytes_byte(6), bytes_byte(9), bytes_byte(96), bytes_byte(134), bytes_byte(72), bytes_byte(1), bytes_byte(101), bytes_byte(3), bytes_byte(4), bytes_byte(2), bytes_byte(1), bytes_byte(5), bytes_byte(0), bytes_byte(4), bytes_byte(32));
        if em.is_none() {
            None
        } else {
            let tail_2 = concat(prefix, sha256(msg));
            let sep = al_wrap((em.len() - tail_2.len()));
            let ps_end = al_wrap((sep - 1));
            if (ps_end >= 10) {
                if (al_at(em, 0) == 0) {
                    if (al_at(em, 1) == 1) {
                        if al_truthy(rsa_pkcs_padding_ok(em, 2, ps_end)) {
                            if (al_at(em, ps_end) == 0) {
                                bytes_ct_eq((&em[sep..em.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), tail_2)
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
    }

    /// Check every PKCS1 v1.5 padding byte is 0xff.
    // local
    fn rsa_pkcs_padding_ok(em: String, i: i64, end: i64) -> bool {
        if (i >= end) {
            true
        } else {
            (if (al_at(em, i) == 255) { rsa_pkcs_padding_ok(em, al_wrap((i + 1)), end) } else { None })
        }
    }

    /// DER encode length.
    // local
    fn der_length(n: i64) -> String {
        if (n < 128) {
            bytes_byte(n)
        } else if (n < 256) {
            concat(bytes_byte(129), bytes_byte(n))
        } else {
            concat(bytes_byte(130), bytes_u16_be(n))
        }
    }

    /// DER wrap content with tag.
    // local
    fn der_wrap(tag: i64, content: String) -> String {
        concat(bytes_byte(tag), der_length(content.len()), content)
    }

    /// DER SEQUENCE.
    // local
    fn der_seq(content: String) -> String {
        der_wrap(48, content)
    }

    /// DER BIT STRING with 0 unused bits.
    // local
    fn der_bitstring(content: String) -> String {
        der_wrap(3, concat(bytes_byte(0), content))
    }

    /// Ed25519 OID: 1.3.101.112.
    // local
    fn ed25519_oid() -> String {
        concat(bytes_byte(6), bytes_byte(3), bytes_byte(43), bytes_byte(101), bytes_byte(112))
    }

    /// Build self-signed Ed25519 X.509v3 cert. Returns (cons cert-der priv-seed).
    // !caps: !fs-ro
    pub fn acr_tls_self_signed_cert() -> (String, String) {
        let seed = random32();
        let pub_ = ed25519_pubkey(seed);
        let version = der_wrap(160, der_wrap(2, bytes_byte(2)));
        let serial = der_wrap(2, bytes_byte(1));
        let sig_alg = der_seq(ed25519_oid());
        let cn_oid = concat(bytes_byte(85), bytes_byte(4), bytes_byte(3));
        let issuer = der_seq(der_wrap(49, der_seq(concat(der_wrap(6, cn_oid), der_wrap(12, "alien")))));
        let validity = der_seq(concat(der_wrap(23, "240101000000Z"), der_wrap(23, "340101000000Z")));
        let spki = der_seq(concat(der_seq(ed25519_oid()), der_bitstring(pub_)));
        let tbs = der_seq(concat(version, serial, sig_alg, issuer, validity, issuer, spki));
        let sig = ed25519_sign(seed, tbs);
        let cert = der_seq(concat(tbs, sig_alg, der_bitstring(sig)));
        cons(cert, seed)
    }

    /// Record tuple preserves the exact transmitted header for AEAD additional data.
    pub type TLSRecord = (i64, String, String);

    /// Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865 or
    /// 4867), the ALPN protocol ("" for none) and the authenticated peer leaf DER ("" when none was sent).
    pub struct TLSMeta {
        pub update_owed: bool,
        pub cipher: i64,
        pub alpn: String,
        pub peer_cert: String,
    }

    pub fn make_tlsmeta(update_owed: bool, cipher: i64, alpn: String, peer_cert: String) -> TLSMeta {
        TLSMeta { update_owed, cipher, alpn, peer_cert }
    }

    /// Opaque application traffic state; use only the latest returned state for each socket. It keeps
    /// both traffic secrets for KeyUpdate and per-connection metadata. The field count is a stable
    /// interface: lib/acr_http.aln and tests match all 11 positions to read fd.
    pub struct TLSConnection {
        pub fd: i64,
        pub client: bool,
        pub c_key: String,
        pub c_iv: String,
        pub s_key: String,
        pub s_iv: String,
        pub c_seq: Word64,
        pub s_seq: Word64,
        pub c_secret: String,
        pub s_secret: String,
        pub meta: TLSMeta,
    }

    pub fn make_tlsconnection(fd: i64, client: bool, c_key: String, c_iv: String, s_key: String, s_iv: String, c_seq: Word64, s_seq: Word64, c_secret: String, s_secret: String, meta: TLSMeta) -> TLSConnection {
        TLSConnection { fd, client, c_key, c_iv, s_key, s_iv, c_seq, s_seq, c_secret, s_secret, meta }
    }

    /// Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
    /// suites in preference order, offered ALPN protocols, and the optional mTLS chain and signing key.
    pub struct TLSClientCfg {
        pub sni: String,
        pub pin: String,
        pub ca_pem: String,
        pub require_ca: bool,
        pub ciphers: Vec<i64>,
        pub alpn: Vec<String>,
        pub cert_chain: Vec<String>,
        pub key: String,
        pub key_kind: Symbol,
    }

    pub fn make_tlsclientcfg(sni: String, pin: String, ca_pem: String, require_ca: bool, ciphers: Vec<i64>, alpn: Vec<String>, cert_chain: Vec<String>, key: String, key_kind: Symbol) -> TLSClientCfg {
        TLSClientCfg { sni, pin, ca_pem, require_ca, ciphers, alpn, cert_chain, key, key_kind }
    }

    /// Server handshake profile: certificate chain, signing key and kind ('ed25519 or 'p256), ALPN protocols in
    /// server preference order, client trust anchors (non-empty requests a client certificate), whether a
    /// client certificate is mandatory, and an optional single permitted suite (0 accepts the client's order).
    pub struct TLSServerCfg {
        pub chain: Vec<String>,
        pub key: String,
        pub key_kind: Symbol,
        pub alpn: Vec<String>,
        pub client_roots: Vec<X509Certificate>,
        pub require_client: bool,
        pub cipher_pref: i64,
    }

    pub fn make_tlsservercfg(chain: Vec<String>, key: String, key_kind: Symbol, alpn: Vec<String>, client_roots: Vec<X509Certificate>, require_client: bool, cipher_pref: i64) -> TLSServerCfg {
        TLSServerCfg { chain, key, key_kind, alpn, client_roots, require_client, cipher_pref }
    }

    /// Parsed ClientHello: X25519 share ("" asks for a retry), legacy session ID, supported offered suites in
    /// client order, offered ALPN protocols, and the raw signature_algorithms extension.
    pub type TLSHello = (String, String, Vec<i64>, Vec<String>, String);

    /// One reassembled handshake message, unconsumed data, and the next record sequence number.
    pub type TLSHandshake = (String, String, Word64);

    /// Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1.
    pub type TLSPostHs = (Vec<String>, Vec<String>, i64, i64);

    /// Build one record header, shared by framing and AEAD.
    // local
    fn tls_header(ct: i64, n: i64) -> String {
        concat(bytes_byte(ct), bytes_byte(3), bytes_byte(3), bytes_u16_be(n))
    }

    /// Write a bounded nonempty TLSPlaintext record.
    // local
    // !caps: !io
    fn tls_write_record(fd: i64, ct: i64, body: String) -> Option<i64> {
        if ((body.len() == 0) || (body.len() > 16384)) {
            None
        } else {
            acr_tcp_write(fd, concat(tls_header(ct, body.len()), body), 10000)
        }
    }

    /// Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping.
    // local
    fn tls_seq_ok(seq: Word64) -> bool {
        (!((word64_hi(seq) == 4294967295) && (word64_lo(seq) == 4294967295)))
    }

    /// Advance one record after checking the sequence is not exhausted.
    // local
    fn tls_seq_next(seq: Word64) -> Word64 {
        word64_add(seq, make_word64(0, 1))
    }

    /// The first record at each encryption level uses the all-zero sequence number.
    // local
    fn tls_seq_zero() -> Word64 {
        make_word64(0, 0)
    }

    /// XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
    // local
    fn tls_nonce(iv: String, seq: Word64) -> String {
        bytes_xor(iv, concat(bytes_u32(0), word64_be(seq)))
    }

    /// Encrypt a bounded TLSInnerPlaintext and authenticate the exact outer header.
    // local
    // !caps: !io
    fn tls_write_enc(fd: i64, key: String, iv: String, seq: Word64, ct: i64, body: String) -> Option<i64> {
        if ((!al_truthy(tls_seq_ok(seq))) || (body.len() > 16384)) {
            None
        } else {
            let inner = concat(body, bytes_byte(ct));
            let aad = tls_header(23, al_wrap((inner.len() + 16)));
            let encrypted = tls_aead_encrypt(key, tls_nonce(iv, seq), aad, inner);
            acr_tcp_write(fd, concat(aad, encrypted), 10000)
        }
    }

    /// Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day).
    // local
    // !caps: !io
    fn tls_deadline(timeout_ms: i64) -> i64 {
        if (timeout_ms < 0) {
            -1
        } else {
            al_wrap((sys_time_ns() + al_wrap(((if (timeout_ms > 86400000) { 86400000 } else { timeout_ms }) * 1000000))))
        }
    }

    /// Milliseconds left before deadline for one socket wait: -1 forever, 0 once expired (a non-blocking
    /// attempt that only consumes bytes already received), otherwise at least 1.
    // local
    // !caps: !io
    fn tls_ms_left(deadline: i64) -> i64 {
        if (deadline < 0) {
            -1
        } else {
            let left = al_wrap((deadline - sys_time_ns()));
            if (left <= 0) {
                0
            } else {
                al_wrap((al_wrap(al_div(left, 1000000)) + 1))
            }
        }
    }

    /// Collect exact bytes without repeatedly copying partial reads. Every wait shares one deadline, so a
    /// peer that trickles bytes cannot keep the read alive past it.
    // local
    // !caps: !io
    fn tcp_read_exact_loop(fd: i64, remaining: i64, deadline: i64, acc: Vec<String>) -> Option<String> {
        if (remaining <= 0) {
            bytes_concat(reverse(acc))
        } else {
            let chunk = acr_tcp_read(fd, remaining, tls_ms_left(deadline));
            if (chunk.is_none() || (chunk == "")) {
                None
            } else {
                tcp_read_exact_loop(fd, al_wrap((remaining - chunk.len())), deadline, cons(chunk, acc))
            }
        }
    }

    /// Check the framing bounds before allocating or reading an untrusted record body.
    // local
    fn tls_record_header_ok(hdr: String) -> bool {
        if (!(hdr.len() == 5)) {
            None
        } else {
            let ct = al_at(hdr, 0);
            let n = u16_be_at(hdr, 3);
            if (ct == 20) {
                (n == 1)
            } else if (ct == 21) {
                (n == 2)
            } else if (ct == 22) {
                ((n > 0) && (n <= 16384))
            } else if (ct == 23) {
                ((u16_be_at(hdr, 1) == 771) && ((n >= 17) && (n <= 16640)))
            } else {
                None
            }
        }
    }

    /// Read exactly one bounded record before deadline, retaining the original five header bytes.
    // local
    // !caps: !io
    fn tls_read_record(fd: i64, deadline: i64) -> Option<TLSRecord> {
        let hdr = tcp_read_exact_loop(fd, 5, deadline, None);
        if (hdr.is_none() || (!al_truthy(tls_record_header_ok(hdr)))) {
            None
        } else {
            let body = tcp_read_exact_loop(fd, u16_be_at(hdr, 3), deadline, None);
            if body.is_none() {
                None
            } else {
                vec![al_at(hdr, 0), hdr, body]
            }
        }
    }

    /// Search only the padding suffix for the nonzero inner type; all-zero inner records are invalid.
    // local
    fn tls_strip_inner(inner: String, i: i64) -> Option<(i64, String)> {
        if (i < 0) {
            None
        } else {
            let ct = al_at(inner, i);
            if (ct == 0) {
                tls_strip_inner(inner, al_wrap((i - 1)))
            } else if ((i > 16384) || ((!(ct == 23)) && (i == 0))) {
                None
            } else if ((ct == 21) || (ct == 22) || (ct == 23)) {
                cons(ct, (&inner[0..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                None
            }
        }
    }

    /// Authenticate and decode one encrypted record, including its exact wire header.
    /// Accepts RFC 8446 §5.2/§5.4 padded TLSInnerPlaintext up to 16624 bytes (16640 - 16-byte tag);
    /// tls-strip-inner enforces that unpadded content length is at most 16384 bytes.
    // local
    fn tls_decrypt_record(rec: TLSRecord, key: String, iv: String, seq: Word64) -> Option<(i64, String)> {
        if ((!(al_at(rec, 0) == 23)) || (!al_truthy(tls_seq_ok(seq)))) {
            None
        } else {
            let inner = tls_aead_decrypt(key, tls_nonce(iv, seq), al_at(rec, 1), al_at(rec, 2));
            if (inner.is_none() || (inner.len() > 16624)) {
                None
            } else {
                tls_strip_inner(inner, al_wrap((inner.len() - 1)))
            }
        }
    }

    /// Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
    // local
    fn tls_dummy_ccs(rec: TLSRecord) -> bool {
        ((al_at(rec, 0) == 20) && (al_at(al_at(rec, 2), 0) == 1))
    }

    /// Read one handshake fragment under the current traffic keys (empty key means plaintext).
    /// When allow-ccs is true, consumes at most one RFC 8446 middlebox compatibility CCS record.
    // local
    // !caps: !io
    fn tls_read_hs_fragment(fd: i64, deadline: i64, key: String, iv: String, seq: Word64, allow_ccs: bool) -> Option<(Word64, String)> {
        let rec = tls_read_record(fd, deadline);
        if rec.is_none() {
            None
        } else if (al_truthy(allow_ccs) && al_truthy(tls_dummy_ccs(rec))) {
            tls_read_hs_fragment(fd, deadline, key, iv, seq, None)
        } else if (key == "") {
            if (al_at(rec, 0) == 22) {
                cons(seq, al_at(rec, 2))
            } else {
                None
            }
        } else {
            let dec = tls_decrypt_record(rec, key, iv, seq);
            if ((!dec.is_none()) && (head(dec) == 22)) {
                cons(tls_seq_next(seq), tail(dec))
            } else {
                None
            }
        }
    }

    /// Gather a known-length handshake body, copying all fragments only once at completion.
    /// Disallows interleaved CCS records mid-message.
    // local
    // !caps: !io
    fn tls_gather_hs(fd: i64, deadline: i64, key: String, iv: String, seq: Word64, want: i64, acc: Vec<String>) -> Option<TLSHandshake> {
        let part = tls_read_hs_fragment(fd, deadline, key, iv, seq, None);
        if part.is_none() {
            None
        } else {
            let seq_2 = head(part);
            let body = tail(part);
            let n = body.len();
            if (n < want) {
                tls_gather_hs(fd, deadline, key, iv, seq_2, al_wrap((want - n)), cons(body, acc))
            } else {
                vec![
                    bytes_concat(reverse(cons((&body[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))),
                    (&body[want..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    seq_2
                ]
            }
        }
    }

    /// Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11).
    // local
    fn tls_hs_type_ok(got: i64, want: i64) -> bool {
        ((got == want) || ((want == 1311) && ((got == 13) || (got == 11))))
    }

    /// Reassemble one expected message across record boundaries before deadline, with a 256 KiB message cap.
    /// Only allows a single dummy CCS before the first byte of the expected message.
    // local
    // !caps: !io
    fn tls_read_hs(fd: i64, deadline: i64, key: String, iv: String, seq: Word64, buf: String, expected_type: i64, allow_ccs: bool) -> Option<TLSHandshake> {
        let n = buf.len();
        if ((n > 0) && (!(al_truthy(tls_hs_type_ok(al_at(buf, 0), expected_type))))) {
            None
        } else if (n < 4) {
            let part = tls_read_hs_fragment(fd, deadline, key, iv, seq, (if al_truthy(allow_ccs) { (n == 0) } else { None }));
            if part.is_none() {
                None
            } else {
                tls_read_hs(fd, deadline, key, iv, head(part), concat(buf, tail(part)), expected_type, None)
            }
        } else {
            let end = al_wrap((4 + u24_be_at(buf, 1)));
            if (end > 262144) {
                None
            } else if (n >= end) {
                vec![
                    (&buf[0..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    (&buf[end..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    seq
                ]
            } else {
                tls_gather_hs(fd, deadline, key, iv, seq, al_wrap((end - n)), vec![buf])
            }
        }
    }

    /// Bound an outgoing record to at most 16 KiB of source bytes.
    // local
    fn tls_chunk_end(data: String, off: i64) -> i64 {
        let end = al_wrap((off + 16384));
        if (end < data.len()) {
            end
        } else {
            data.len()
        }
    }

    /// Send a handshake message in one or more encrypted TLS records, returning the next sequence.
    // local
    // !caps: !io
    fn tls_write_hs(fd: i64, key: String, iv: String, seq: Word64, msg: String, off: i64) -> Option<Word64> {
        if (off == msg.len()) {
            seq
        } else {
            let end = tls_chunk_end(msg, off);
            if (tls_write_enc(fd, key, iv, seq, 22, (&msg[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */))).is_none() {
                None
            } else {
                tls_write_hs(fd, key, iv, tls_seq_next(seq), msg, end)
            }
        }
    }

    /// Close an unsuccessful handshake exactly once and return failure to its owner.
    // local
    // !caps: !io
    fn tls_abort<R>(fd: i64) -> Option<R> {
        acr_tcp_close(fd);
        None
    }

    /// Encode u16 identifiers in order.
    // local
    fn tls_u16_list(ids: Vec<i64>, acc: Vec<String>) -> String {
        if ids.is_none() {
            bytes_concat(reverse(acc))
        } else {
            tls_u16_list(tail(ids), cons(bytes_u16_be(head(ids)), acc))
        }
    }

    /// A comma-separated ALPN option is "" (no ALPN) or names of 1..255 bytes with no empty entries.
    // local
    fn tls_alpn_csv_ok(s: String, off: i64) -> bool {
        if (s.len() == 0) {
            true
        } else {
            {
                let comma = bytes_find_byte(s, off, 44);
                let stop = (if (comma < 0) { s.len() } else { comma });
                let n = al_wrap((stop - off));
                if (n > 0) {
                    if (n <= 255) {
                        (if (comma < 0) { true } else { tls_alpn_csv_ok(s, al_wrap((comma + 1))) })
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Split a validated comma-separated ALPN option into protocol names in order.
    // local
    fn tls_alpn_csv(s: String, off: i64, acc: Vec<String>) -> Vec<String> {
        if (s.len() == 0) {
            None
        } else {
            let comma = bytes_find_byte(s, off, 44);
            if (comma < 0) {
                reverse(cons((&s[off..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
            } else {
                tls_alpn_csv(s, al_wrap((comma + 1)), cons((&s[off..comma] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
            }
        }
    }

    /// RFC 7301 ProtocolNameList body: each name as a u8 length and its bytes.
    // local
    fn tls_alpn_wire(names: Vec<String>, acc: Vec<String>) -> String {
        if names.is_none() {
            bytes_concat(reverse(acc))
        } else {
            tls_alpn_wire(tail(names), cons(concat(bytes_byte(head(names).len()), head(names)), acc))
        }
    }

    /// The application_layer_protocol_negotiation extension (type 16) for names, or "" when names is empty.
    // local
    fn tls_alpn_ext(names: Vec<String>) -> String {
        if names.is_none() {
            ""
        } else {
            let body = tls_alpn_wire(names, None);
            concat(bytes_u16_be(16), bytes_u16_be(al_wrap((2 + body.len()))), bytes_u16_be(body.len()), body)
        }
    }

    /// Decode ProtocolNameList entries in s[off..end); nil when a name is empty or overruns the vector.
    // local
    fn tls_alpn_names(s: String, off: i64, end: i64, acc: Vec<String>) -> Option<Vec<String>> {
        if (off == end) {
            reverse(acc)
        } else {
            let n = al_at(s, off);
            let next = al_wrap((al_wrap((off + 1)) + n));
            if ((n == 0) || (next > end)) {
                None
            } else {
                tls_alpn_names(s, next, end, cons(
                    (&s[al_wrap((off + 1))..next] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    acc
                ))
            }
        }
    }

    /// Decode an ALPN extension body: a u16-length vector covering the body with at least one name, else nil.
    // local
    fn tls_alpn_parse(body: String) -> Option<Vec<String>> {
        let n = body.len();
        if ((n < 3) || (!(u16_be_at(body, 0) == al_wrap((n - 2))))) {
            None
        } else {
            tls_alpn_names(body, 2, n, None)
        }
    }

    /// Exact string membership.
    // local
    fn str_member(x: String, xs: Vec<String>) -> bool {
        if (!xs.is_none()) {
            (if (x == head(xs)) { true } else { str_member(x, tail(xs)) })
        } else {
            None
        }
    }

    /// RFC 7301 server selection: the first server protocol the client also offered, else "".
    // local
    fn tls_alpn_select(server: Vec<String>, client: Vec<String>) -> String {
        if server.is_none() {
            ""
        } else if al_truthy(str_member(head(server), client)) {
            head(server)
        } else {
            tls_alpn_select(tail(server), client)
        }
    }

    /// Build ClientHello offering ciphers in preference order and ALPN names, omitting RFC 6066 SNI for
    /// empty or IP-literal hosts.
    // local
    fn tls_build_client_hello(random: String, pub_key: String, sni_host: String, cipher_ids: Vec<i64>, alpn: Vec<String>) -> String {
        let ciphers = concat(bytes_u16_be(al_wrap((2 * cipher_ids.len()))), tls_u16_list(cipher_ids, None));
        let comp = concat(bytes_byte(1), bytes_byte(0));
        let ext_ver = concat(bytes_u16_be(43), bytes_u16_be(3), bytes_byte(2), bytes_byte(3), bytes_byte(4));
        let ext_grp = concat(bytes_u16_be(10), bytes_u16_be(4), bytes_u16_be(2), bytes_u16_be(29));
        let ext_sig = concat(bytes_u16_be(13), bytes_u16_be(8), bytes_u16_be(6), bytes_byte(8), bytes_byte(7), bytes_byte(4), bytes_byte(3), bytes_byte(8), bytes_byte(4));
        let ke = concat(bytes_u16_be(29), bytes_u16_be(32), pub_key);
        let ext_ks = concat(bytes_u16_be(51), bytes_u16_be(al_wrap((2 + ke.len()))), bytes_u16_be(ke.len()), ke);
        let ext_sni = if ((sni_host.len() == 0) || al_truthy(hostname_ip_literal(sni_host))) {
            ""
        } else {
            {
                let sni_e = concat(bytes_byte(0), bytes_u16_be(sni_host.len()), sni_host);
                concat(bytes_u16_be(0), bytes_u16_be(al_wrap((2 + sni_e.len()))), bytes_u16_be(sni_e.len()), sni_e)
            }
        };
        let exts = concat(ext_sni, ext_ver, ext_grp, ext_sig, ext_ks, tls_alpn_ext(alpn));
        let ch_body = concat(bytes_byte(3), bytes_byte(3), random, bytes_byte(0), ciphers, comp, bytes_u16_be(exts.len()), exts);
        concat(bytes_byte(1), bytes_u24_be(ch_body.len()), ch_body)
    }

    /// Build ServerHello selecting cipher.
    // local
    fn tls_build_server_hello(random: String, pub_key: String, session_id: String, cipher: i64) -> String {
        let ext_ver = concat(bytes_u16_be(43), bytes_u16_be(2), bytes_byte(3), bytes_byte(4));
        let ext_ks = concat(bytes_u16_be(51), bytes_u16_be(36), bytes_u16_be(29), bytes_u16_be(32), pub_key);
        let exts = concat(ext_ver, ext_ks);
        let sh_body = concat(bytes_byte(3), bytes_byte(3), random, bytes_byte(session_id.len()), session_id, bytes_u16_be(cipher), bytes_byte(0), bytes_u16_be(exts.len()), exts);
        concat(bytes_byte(2), bytes_u24_be(sh_body.len()), sh_body)
    }

    /// Parse a vector of TLS extensions into a duplicate-free map of its raw contents.
    // local
    fn tls_extensions(s: String, off: i64, end: i64, out: HashMap<i64, String>) -> Option<HashMap<i64, String>> {
        if (off == end) {
            out
        } else if (al_wrap((off + 4)) > end) {
            None
        } else {
            let tag = u16_be_at(s, off);
            let start = al_wrap((off + 4));
            let next = al_wrap((start + u16_be_at(s, al_wrap((off + 2)))));
            if ((next > end) || out.contains_key(tag)) {
                None
            } else {
                tls_extensions(s, next, end, map_put(out, tag, (&s[start..next] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))
            }
        }
    }

    /// Read the extension vector only when it consumes the remainder of the enclosing message.
    // local
    fn tls_ext_at(s: String, off: i64) -> Option<HashMap<i64, String>> {
        let start = al_wrap((off + 2));
        if ((start > s.len()) || (!(u16_be_at(s, off) == al_wrap((s.len() - start))))) {
            None
        } else {
            tls_extensions(s, start, s.len(), HashMap::new())
        }
    }

    /// Scan aligned big-endian identifiers in a vector that has already been bounds checked.
    // local
    fn tls_u16_member(s: String, off: i64, end: i64, code: i64) -> bool {
        if (off < end) {
            if (u16_be_at(s, off) == code) {
                true
            } else {
                tls_u16_member(s, al_wrap((off + 2)), end, code)
            }
        } else {
            None
        }
    }

    /// Validate a one- or two-byte length prefixed vector of identifiers and check membership.
    // local
    fn tls_id_offered(wire: String, prefix: i64, id: i64) -> bool {
        let n = wire.len();
        if (n >= al_wrap((prefix + 2))) {
            if ((al_wrap((n - prefix)) & 1) == 0) {
                if ((if (prefix == 1) { al_at(wire, 0) } else { u16_be_at(wire, 0) }) == al_wrap((n - prefix))) {
                    tls_u16_member(wire, prefix, n, id)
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

    /// Select a correctly sized X25519 share only after validating the entire key_share vector.
    /// A well-formed vector without an X25519 entry yields "", which the server answers with HelloRetryRequest.
    // local
    fn tls_ch_share(s: String, off: i64, pub_: String, seen: HashMap<i64, bool>) -> Option<String> {
        let end = s.len();
        let start = al_wrap((off + 4));
        if (off == end) {
            pub_
        } else if (start > end) {
            None
        } else {
            let group = u16_be_at(s, off);
            let n = u16_be_at(s, al_wrap((off + 2)));
            let next = al_wrap((start + n));
            if ((next > end) || (n == 0) || seen.contains_key(group) || ((group == 29) && (!(n == 32)))) {
                None
            } else {
                tls_ch_share(s, next, if (group == 29) {
                    (&s[start..next] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    pub_
                }, map_put(seen, group, true))
            }
        }
    }

    /// Collect the supported suites (0x1301 AES-128-GCM, 0x1303 ChaCha20-Poly1305) in client order.
    // local
    fn tls_supported_suites(s: String, off: i64, end: i64, acc: Vec<i64>) -> Vec<i64> {
        if (off >= end) {
            reverse(acc)
        } else {
            let id = u16_be_at(s, off);
            tls_supported_suites(s, al_wrap((off + 2)), end, if (((id == 4865) || (id == 4867)) && (!(al_truthy(i64_member(id, acc))))) {
                cons(id, acc)
            } else {
                acc
            })
        }
    }

    /// Fixnum membership.
    // local
    fn i64_member(x: i64, xs: Vec<i64>) -> bool {
        if (!xs.is_none()) {
            (if (x == head(xs)) { true } else { i64_member(x, tail(xs)) })
        } else {
            None
        }
    }

    /// Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID.
    /// The share is "" when X25519 is offered in supported_groups without a key share (retry needed).
    /// A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
    /// vector, rejects the hello; the caller checks the offered schemes against its key.
    // local
    fn tls_parse_client_hello(ch: String) -> Option<TLSHello> {
        if ((ch.len() < 45) || (!(u16_be_at(ch, 4) == 771))) {
            None
        } else {
            let sid_len = al_at(ch, 38);
            let off = al_wrap((39 + sid_len));
            let cs_start = al_wrap((off + 2));
            if ((sid_len > 32) || (cs_start > ch.len())) {
                None
            } else {
                let cs_len = u16_be_at(ch, off);
                let cm = al_wrap((cs_start + cs_len));
                let suites = (if (cm > ch.len()) { None } else { tls_supported_suites(ch, cs_start, cm, None) });
                if ((cs_len < 2) ||
                    ((cs_len & 1) == 1) ||
                    (al_wrap((cm + 4)) > ch.len()) ||
                    suites.is_none() ||
                    (!(u16_be_at(ch, cm) == 256))) {
                    None
                } else {
                    let ext = tls_ext_at(ch, al_wrap((cm + 2)));
                    if (ext.is_none() ||
                        (!(al_truthy(tls_id_offered(al_map_get_or(ext, 43, ""), 1, 772)))) ||
                        (!(al_truthy(tls_id_offered(al_map_get_or(ext, 10, ""), 2, 29)))) ||
                        (!(al_truthy(tls_sigalgs_ok(al_map_get_or(ext, 13, "")))))) {
                        None
                    } else {
                        let shares = al_map_get_or(ext, 51, "");
                        let pub_ = if ((shares.len() >= 2) && (u16_be_at(shares, 0) == al_wrap((shares.len() - 2)))) {
                            tls_ch_share(shares, 2, "", HashMap::new())
                        } else {
                            None
                        };
                        let alpn = (if ext.contains_key(16) { tls_alpn_parse(ext.get(16)) } else { None });
                        if (pub_.is_none() || (ext.contains_key(16) && alpn.is_none())) {
                            None
                        } else {
                            vec![
                                pub_,
                                (&ch[39..off] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                                suites,
                                alpn,
                                ext.get(13)
                            ]
                        }
                    }
                }
            }
        }
    }

    /// A signature_algorithms body: a u16-length vector of at least one u16 scheme covering the body.
    // local
    fn tls_sigalgs_ok(body: String) -> bool {
        let n = body.len();
        ((n >= 4) && (((n & 1) == 0) && (u16_be_at(body, 0) == al_wrap((n - 2)))))
    }

    /// The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256 or ed25519.
    // local
    fn tls_key_scheme(kind: Symbol) -> i64 {
        if al_eq(kind, sym("p256")) {
            1027
        } else {
            2055
        }
    }

    /// RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest").
    // local
    fn tls_hrr_random() -> String {
        bytes_concat(
            vec![
                bytes_byte(207),
                bytes_byte(33),
                bytes_byte(173),
                bytes_byte(116),
                bytes_byte(229),
                bytes_byte(154),
                bytes_byte(97),
                bytes_byte(17),
                bytes_byte(190),
                bytes_byte(29),
                bytes_byte(140),
                bytes_byte(2),
                bytes_byte(30),
                bytes_byte(101),
                bytes_byte(184),
                bytes_byte(145),
                bytes_byte(194),
                bytes_byte(162),
                bytes_byte(17),
                bytes_byte(22),
                bytes_byte(122),
                bytes_byte(187),
                bytes_byte(140),
                bytes_byte(94),
                bytes_byte(7),
                bytes_byte(158),
                bytes_byte(9),
                bytes_byte(226),
                bytes_byte(200),
                bytes_byte(168),
                bytes_byte(51),
                bytes_byte(156)
            ]
        )
    }

    /// Build a HelloRetryRequest (RFC 8446 4.1.4) that selects X25519 and echoes the legacy session ID.
    /// Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
    /// The suite is the one the ServerHello will repeat.
    // local
    fn tls_build_hrr(session_id: String, cipher: i64) -> String {
        let exts = concat(bytes_u16_be(43), bytes_u16_be(2), bytes_u16_be(772), bytes_u16_be(51), bytes_u16_be(2), bytes_u16_be(29));
        let body = concat(bytes_u16_be(771), tls_hrr_random(), bytes_byte(session_id.len()), session_id, bytes_u16_be(cipher), bytes_byte(0), bytes_u16_be(exts.len()), exts);
        concat(bytes_byte(2), bytes_u24_be(body.len()), body)
    }

    /// Reject ServerHello randoms carrying the HelloRetryRequest magic or TLS 1.2/1.1 downgrade sentinels.
    // local
    fn tls_sh_random_ok(sh: String) -> bool {
        let rand = (&sh[6..38] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let tail8 = (&sh[30..38] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        (
            (!(rand == tls_hrr_random())) &&
            (
                (!(tail8 == concat("DOWNGRD", bytes_byte(1)))) &&
                (!(tail8 == concat("DOWNGRD", bytes_byte(0))))
            )
        )
    }

    /// Require the offered TLS version, one of the offered suites, group, and valid random; this client sent
    /// an empty legacy session ID. Returns (cons suite server-share).
    // local
    fn tls_parse_server_hello(sh: String, offered: Vec<i64>) -> Option<(i64, String)> {
        if ((sh.len() < 44) ||
            (!(u16_be_at(sh, 4) == 771)) ||
            (!(al_at(sh, 38) == 0)) ||
            (!(al_truthy(i64_member(u16_be_at(sh, 39), offered)))) ||
            (!(al_at(sh, 41) == 0)) ||
            (!al_truthy(tls_sh_random_ok(sh)))) {
            None
        } else {
            let ext = tls_ext_at(sh, 42);
            if (ext.is_none() || (!(ext.len() == 2)) || (!(al_map_get_or(ext, 43, "") == bytes_u16_be(772)))) {
                None
            } else {
                let share = al_map_get_or(ext, 51, "");
                if ((share.len() == 36) && (u16_be_at(share, 0) == 29) && (u16_be_at(share, 2) == 32)) {
                    cons(
                        u16_be_at(sh, 39),
                        (&share[4..36] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    )
                } else {
                    None
                }
            }
        }
    }

    /// Derive the TLS shared secret only from a nonzero X25519 result, checked over all 32 bytes.
    // local
    fn tls_shared_secret(priv_: String, peer: String) -> Option<String> {
        let shared = x25519_scalarmult(priv_, peer);
        if al_truthy(bytes_ct_eq(shared, zero_key())) {
            None
        } else {
            shared
        }
    }

    /// Check profile invariants without sockets, random inputs, or unreproducible sequence counts.
    /// Also covers the HelloRetryRequest random, maximal padded records, the masked Ed25519 window,
    /// post-handshake reassembly, the HTTP reader and validators, CertificateEntry extensions, strict
    /// X.509 extension DER, identity matching and the certificate validity window.
    pub fn acr_tls_self_check() -> bool {
        let last = make_word64(4294967295, 4294967294);
        let spent = tls_seq_next(last);
        let carry = tls_seq_next(make_word64(0, 4294967295));
        let pad = concat(bytes_byte(0), "abc", bytes_byte(23), zero_bytes(5));
        let inner = tls_strip_inner(pad, al_wrap((pad.len() - 1)));
        let full = tls_strip_inner(concat(zero_bytes(16384), bytes_byte(23), zero_bytes(239)), 16623);
        let priv_ = concat("abcd", zero_bytes(28));
        if al_truthy(tls_record_header_ok(tls_header(22, 16384))) {
            if (!(al_truthy(tls_record_header_ok(tls_header(22, 16385))))) {
                if al_truthy(tls_record_header_ok(tls_header(23, 16640))) {
                    if (!(al_truthy(tls_record_header_ok(tls_header(23, 16641))))) {
                        if (!(al_truthy(tls_record_header_ok(tls_header(23, 16))))) {
                            if al_truthy(tls_seq_ok(last)) {
                                if (!al_truthy(tls_seq_ok(spent))) {
                                    if (word64_be(carry) == concat(bytes_u32_be(1), bytes_u32_be(0))) {
                                        if (!inner.is_none()) {
                                            if (head(inner) == 23) {
                                                if (tail(inner) == concat(bytes_byte(0), "abc")) {
                                                    if (tls_strip_inner(zero_bytes(16), 15)).is_none() {
                                                        if (tls_strip_inner(bytes_byte(20), 0)).is_none() {
                                                            if (!full.is_none()) {
                                                                if (head(full) == 23) {
                                                                    if (tail(full).len() == 16384) {
                                                                        if (tls_strip_inner(concat(zero_bytes(16385), bytes_byte(23)), 16385)).is_none() {
                                                                            if (tls_shared_secret(priv_, zero_key())).is_none() {
                                                                                if (tls_shared_secret(priv_, concat(bytes_byte(1), zero_bytes(31)))).is_none() {
                                                                                    if (tls_hrr_random() == sha256("HelloRetryRequest")) {
                                                                                        if al_truthy(ed_window_self_check()) {
                                                                                            if al_truthy(tls_post_hs_self_check()) {
                                                                                                if al_truthy(https_self_check()) {
                                                                                                    if al_truthy(tls_cert_msg_self_check()) {
                                                                                                        (if al_truthy(tls_aes_alpn_self_check()) { x509_self_check() } else { None })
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

    /// Pack four big-endian 32-bit words, for fixed test vectors.
    // local
    fn be_words(a: i64, b: i64, c: i64, d: i64) -> String {
        concat(bytes_u32_be(a), bytes_u32_be(b), bytes_u32_be(c), bytes_u32_be(d))
    }

    /// NIST GCM test cases 1 and 2 (all-zero key and IV), tag tamper rejection, and ALPN option and wire rules.
    // local
    fn tls_aes_alpn_self_check() -> bool {
        let k = zero_bytes(16);
        let iv = zero_bytes(12);
        let tc1 = aes128_gcm_encrypt(k, iv, "", "");
        let tc2 = aes128_gcm_encrypt(k, iv, "", zero_bytes(16));
        let bad = concat((&tc2[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte((al_at(tc2, 31) ^ 1)));
        let wire = tls_alpn_wire(vec!["h2", "http/1.1"], None);
        if (tc1 == be_words(1491270862, 4202573921, 914300247, 2766619994)) {
            if (tc2 == concat(be_words(59300558, 1622582162, 4079534777, 1907555960), be_words(2876131284, 753669053, 4114245554, 307740127))) {
                if (aes128_gcm_decrypt(k, iv, "", tc2) == zero_bytes(16)) {
                    if (aes128_gcm_decrypt(k, iv, "", bad)).is_none() {
                        if (aes128_gcm_decrypt(k, iv, "x", tc2)).is_none() {
                            if al_truthy(tls_alpn_csv_ok("", 0)) {
                                if al_truthy(tls_alpn_csv_ok("h2,http/1.1", 0)) {
                                    if (!(al_truthy(tls_alpn_csv_ok(",h2", 0)))) {
                                        if (!(al_truthy(tls_alpn_csv_ok("h2,", 0)))) {
                                            if (!(al_truthy(tls_alpn_csv_ok("a,,b", 0)))) {
                                                if (tls_alpn_csv("h2,http/1.1", 0, None) == vec!["h2", "http/1.1"]) {
                                                    if (tls_alpn_parse(concat(bytes_u16_be(wire.len()), wire)) == vec!["h2", "http/1.1"]) {
                                                        if (tls_alpn_parse(concat(bytes_u16_be(3), bytes_byte(0), "h2"))).is_none() {
                                                            if (tls_alpn_parse(concat(bytes_u16_be(3), bytes_byte(3), "h2"))).is_none() {
                                                                if tls_alpn_parse(bytes_u16_be(0)).is_none() {
                                                                    if (tls_alpn_select(vec!["h2", "http/1.1"], vec!["http/1.1", "h2"]) == "h2") {
                                                                        if (tls_alpn_select(vec!["h2"], vec!["http/1.1"]) == "") {
                                                                            tls_negotiation_self_check()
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

    /// Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
    /// ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
    // local
    fn tls_negotiation_self_check() -> bool {
        let h2 = tls_alpn_ext(vec!["h2"]);
        let h2_body = (&h2[4..h2.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let two = tls_alpn_ext(vec!["h2", "http/1.1"]);
        let two_body = (&two[4..two.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let sh = tls_build_server_hello(zero_bytes(32), zero_bytes(32), "", 4865);
        let cr = tls_build_cert_request();
        if (tls_ee_alpn(HashMap::new(), None) == "") {
            if (tls_ee_alpn(HashMap::new(), vec!["h2"]) == "") {
                if (tls_ee_alpn(HashMap::from([(16, h2_body)]), vec!["http/1.1", "h2"]) == "h2") {
                    if (tls_ee_alpn(HashMap::from([(16, h2_body)]), vec!["http/1.1"])).is_none() {
                        if (tls_ee_alpn(HashMap::from([(16, h2_body)]), None)).is_none() {
                            if (tls_ee_alpn(HashMap::from([(16, two_body)]), vec!["h2", "http/1.1"])).is_none() {
                                if (tls_ee_alpn(HashMap::from([(5, "")]), None)).is_none() {
                                    if (!(tls_parse_server_hello(sh, vec![4867, 4865])).is_none()) {
                                        if (tls_parse_server_hello(sh, vec![4867])).is_none() {
                                            if (tls_parse_cert_request(cr) == (&cr[11..cr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) {
                                                if (tls_parse_cert_request(concat((&cr[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(1), (&cr[5..cr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))).is_none() {
                                                    if (tls_parse_cert_request(concat(bytes_byte(13), bytes_u24_be(3), bytes_byte(0), bytes_u16_be(0)))).is_none() {
                                                        if al_truthy(tls_empty_cert_msg(tls_build_cert(None))) {
                                                            (!al_truthy(tls_empty_cert_msg(tls_build_cert(vec!["x"]))))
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

    /// Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector.
    // local
    fn tls_cert_msg_fixture(der: String, ext: String) -> String {
        let entry = concat(bytes_u24_be(der.len()), der, bytes_u16_be(ext.len()), ext);
        let body = concat(bytes_byte(0), bytes_u24_be(entry.len()), entry);
        concat(bytes_byte(11), bytes_u24_be(body.len()), body)
    }

    /// A Certificate entry may not carry extensions this client never requested; an empty vector is accepted.
    // local
    fn tls_cert_msg_self_check() -> bool {
        let der = concat(bytes_byte(48), bytes_byte(1), bytes_byte(0));
        (
            (tls_extract_leaf_cert(tls_cert_msg_fixture(der, "")) == der) &&
            (
                (tls_extract_leaf_cert(tls_cert_msg_fixture(der, concat(bytes_u16_be(18), bytes_u16_be(0))))).is_none() &&
                (tls_extract_cert_chain(tls_cert_msg_fixture(der, concat(bytes_u16_be(5), bytes_u16_be(0))))).is_none()
            )
        )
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
    // local
    fn x509_self_check() -> bool {
        let empty = x509_bc_probe(vec![48, 0], None);
        let ca = x509_bc_probe(vec![48, 3, 1, 1, 255], None);
        let ca0 = x509_bc_probe(vec![48, 6, 1, 1, 255, 2, 1, 0], None);
        let v6 = parse_ipv6_bytes("::ffff:127.0.0.1");
        if (!empty.is_none()) {
            if (!al_truthy(x509extensions_is_ca(empty))) {
                if (x509extensions_path_len(empty) == -1) {
                    if (!ca.is_none()) {
                        if al_truthy(x509extensions_is_ca(ca)) {
                            if (x509extensions_path_len(ca) == -1) {
                                if (!ca0.is_none()) {
                                    if al_truthy(x509extensions_is_ca(ca0)) {
                                        if (x509extensions_path_len(ca0) == 0) {
                                            if (x509_bc_probe(vec![48, 2, 255, 255], None)).is_none() {
                                                if (x509_bc_probe(vec![48, 3, 1, 1, 1], None)).is_none() {
                                                    if (x509_bc_probe(vec![48, 4, 1, 2, 255, 255], None)).is_none() {
                                                        if (x509_bc_probe(vec![48, 5, 1, 1, 255, 255, 255], None)).is_none() {
                                                            if (x509_bc_probe(vec![48, 8, 1, 1, 255, 2, 1, 0, 5, 0], None)).is_none() {
                                                                if (x509_bc_probe(vec![48, 3, 4, 1, 0], None)).is_none() {
                                                                    if (!(al_truthy(hostname_dns_pattern_match("bank.com.", "*.com.")))) {
                                                                        if (!(al_truthy(hostname_dns_pattern_match("bank.com", "*.com")))) {
                                                                            if (!(al_truthy(hostname_dns_pattern_match("a..com", "*..com")))) {
                                                                                if (!(al_truthy(hostname_dns_pattern_match("a.b.com", "*.*.com")))) {
                                                                                    if (!(al_truthy(hostname_dns_pattern_match("127.0.0.1.", "127.0.0.1.")))) {
                                                                                        if (!(al_truthy(hostname_dns_pattern_match("www.example.com..", "www.example.com")))) {
                                                                                            if al_truthy(hostname_dns_pattern_match("www.example.com.", "www.example.com")) {
                                                                                                if al_truthy(hostname_dns_pattern_match("a.example.com", "*.example.com.")) {
                                                                                                    if (!v6.is_none()) {
                                                                                                        if (v6 == parse_ipv6_bytes("0:0:0:0:0:ffff:7f00:1")) {
                                                                                                            if (!parse_ipv6_bytes("[::1.2.3.4]").is_none()) {
                                                                                                                if (parse_ipv6_bytes("[::1.2.3.4]") == parse_ipv6_bytes("::102:304")) {
                                                                                                                    if parse_ipv6_bytes("::ffff:127.0.0.256").is_none() {
                                                                                                                        if parse_ipv6_bytes("1:2:3:4:5:6:7:1.2.3.4").is_none() {
                                                                                                                            if parse_ipv6_bytes("::ffff:1.2.3.4:5").is_none() {
                                                                                                                                if parse_ipv6_bytes("1.2.3.4").is_none() {
                                                                                                                                    if al_truthy(x509_issuer_valid(x509_window_cert(1001, 2000), 1000)) {
                                                                                                                                        if (!(al_truthy(x509_issuer_valid(x509_window_cert(1002, 2000), 1000)))) {
                                                                                                                                            if al_truthy(x509_issuer_valid(x509_window_cert(0, 1000), 1000)) {
                                                                                                                                                (!(al_truthy(x509_issuer_valid(x509_window_cert(0, 999), 1000))))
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

    /// Build EncryptedExtensions carrying only the selected ALPN protocol, if any.
    // local
    fn tls_build_ee(alpn: String) -> String {
        let exts = (if (alpn == "") { "" } else { tls_alpn_ext(vec![alpn]) });
        let body = concat(bytes_u16_be(exts.len()), exts);
        concat(bytes_byte(8), bytes_u24_be(body.len()), body)
    }

    /// CertificateEntry list for a leaf-first DER chain, each with an empty extension vector.
    // local
    fn tls_cert_entries(ders: Vec<String>, acc: Vec<String>) -> String {
        if ders.is_none() {
            bytes_concat(reverse(acc))
        } else {
            tls_cert_entries(tail(ders), cons(concat(bytes_u24_be(head(ders).len()), head(ders), bytes_u16_be(0)), acc))
        }
    }

    /// Build a Certificate message with an empty request context; an empty chain is the mTLS "no certificate".
    // local
    fn tls_build_cert(ders: Vec<String>) -> String {
        let entries = tls_cert_entries(ders, None);
        let clist = concat(bytes_byte(0), bytes_u24_be(entries.len()), entries);
        concat(bytes_byte(11), bytes_u24_be(clist.len()), clist)
    }

    /// Build CertificateVerify with the server or client RFC 8446 context, signing with Ed25519 or
    /// ECDSA-P256-SHA256; nil when the signing key is unusable.
    // local
    fn tls_build_cv(key: String, kind: Symbol, th: String, client: bool) -> Option<String> {
        let ctx = tls_cv_context(th, client);
        let sig = (if al_eq(kind, sym("p256")) { ecdsa_p256_sign(key, ctx) } else { (if (key.len() == 32) { ed25519_sign(key, ctx) } else { None }) });
        if sig.is_none() {
            None
        } else {
            let body = concat(bytes_u16_be(tls_key_scheme(kind)), bytes_u16_be(sig.len()), sig);
            concat(bytes_byte(15), bytes_u24_be(body.len()), body)
        }
    }

    /// CertificateRequest with an empty context and the schemes this server verifies: ed25519,
    /// ecdsa_secp256r1_sha256 and rsa_pss_rsae_sha256.
    // local
    fn tls_build_cert_request() -> String {
        let algs = concat(bytes_u16_be(6), bytes_u16_be(2055), bytes_u16_be(1027), bytes_u16_be(2052));
        let exts = concat(bytes_u16_be(13), bytes_u16_be(algs.len()), algs);
        let body = concat(bytes_byte(0), bytes_u16_be(exts.len()), exts);
        concat(bytes_byte(13), bytes_u24_be(body.len()), body)
    }

    /// Build Finished message.
    // local
    fn tls_build_finished(base_key: String, th: String) -> String {
        let verify = tls13_finished_verify(base_key, th);
        concat(bytes_byte(20), bytes_u24_be(verify.len()), verify)
    }

    /// Connect, reassemble ServerHello without extra plaintext messages, then establish handshake keys.
    /// Fails closed before connecting when require-ca is true and sni or the CA trust store is invalid/empty.
    /// timeout-ms bounds the TCP connect and the whole handshake together, not each record read.
    // local
    // !caps: (!io !fs-ro)
    fn tls_connect_impl(host: String, port: i64, cfg: TLSClientCfg, timeout_ms: i64) -> Option<TLSConnection> {
        if (al_truthy(tlsclientcfg_require_ca(cfg)) &&
            ((!al_truthy(https_wire_atom_p(tlsclientcfg_sni(cfg)))) ||
                (tlsclientcfg_ca_pem(cfg) == "") ||
                (x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(cfg)), None)).is_none())) {
            None
        } else {
            let deadline = tls_deadline(timeout_ms);
            let fd = acr_tcp_connect(host, port, timeout_ms);
            if fd.is_none() {
                None
            } else {
                let priv_ = random32();
                let pub_ = x25519_base(priv_);
                let ch = tls_build_client_hello(random32(), pub_, tlsclientcfg_sni(cfg), tlsclientcfg_ciphers(cfg), tlsclientcfg_alpn(cfg));
                let wr = tls_write_record(fd, 22, ch);
                let rec = if wr.is_none() {
                    None
                } else {
                    tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 2, None)
                };
                if (rec.is_none() || (!(al_at(rec, 1) == ""))) {
                    tls_abort(fd)
                } else {
                    let sh = al_at(rec, 0);
                    let parsed = tls_parse_server_hello(sh, tlsclientcfg_ciphers(cfg));
                    if parsed.is_none() {
                        tls_abort(fd)
                    } else {
                        let shared = tls_shared_secret(priv_, tail(parsed));
                        let cipher = head(parsed);
                        if shared.is_none() {
                            tls_abort(fd)
                        } else {
                            let tr = concat(ch, sh);
                            let hk = tls13_derive_hs_secrets(shared, sha256(tr), tls_cipher_key_len(cipher));
                            tls_client_process_hs(fd, hk, tr, cfg, deadline, cipher)
                        }
                    }
                }
            }
        }
    }

    /// Default client profile: both suites (ChaCha20-Poly1305 preferred), no ALPN and no client certificate.
    // local
    fn tls_client_cfg(sni: String, pin: String, ca_pem: String, require_ca: bool) -> TLSClientCfg {
        make_tlsclientcfg(sni, pin, ca_pem, require_ca, vec![4867, 4865], None, None, "", sym("none"))
    }

    /// Establish TLS 1.3 connection pinning server identity to an expected 32-byte Ed25519 public key.
    /// Verifies X.509 SPKI key equality against expected-pub AND RFC 8446 CertificateVerify + Finished.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_pinned(host: String, port: i64, expected_pub: String, timeout_ms: i64) -> Option<TLSConnection> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            tls_connect_impl(host, port, tls_client_cfg(host, expected_pub, "", None), timeout_ms)
        }
    }

    /// Establish TLS 1.3 connection verifying CertificateVerify + Finished without a PKI root pin.
    /// Use acr-tls-connect-pinned when authenticating a specific server identity.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect(host: String, port: i64, timeout_ms: i64) -> Option<TLSConnection> {
        tls_connect_impl(host, port, tls_client_cfg(host, "", "", None), timeout_ms)
    }

    /// Establish TLS 1.3 with a PEM trust bundle and RFC 6125 SNI hostname validation.
    /// Always fails closed when the CA bundle is empty or contains no usable trust anchors.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_ca(host: String, port: i64, sni: String, ca_pem_or_path: String) -> Option<TLSConnection> {
        if (!al_truthy(https_wire_atom_p(sni))) {
            None
        } else {
            let pem = x509_load_ca_argument(ca_pem_or_path);
            tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, true), 15000)
        }
    }

    /// Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits.
    // local
    fn tls_opt_ms(opts: HashMap<Symbol, String>, key: Symbol, default: i64) -> i64 {
        let s = al_map_get_or(opts, key, "");
        if (s.len() == 0) {
            default
        } else if ((s.len() > 9) || (!(al_truthy(http_digits_ok(s, 0))))) {
            -2
        } else {
            decimal_at(s, 0, 0)
        }
    }

    /// Read a PEM option that is inline text (contains "-----BEGIN ") or else a file path; "" stays "".
    // local
    // !caps: !fs-ro
    fn tls_load_pem_argument(pem_or_path: String) -> String {
        if (pem_or_path.len() == 0) {
            ""
        } else if (string_find(pem_or_path, "-----BEGIN ", 0) >= 0) {
            pem_or_path
        } else {
            read_file(pem_or_path)
        }
    }

    /// Client suite option: "" offers both (ChaCha20 first), "aes128gcm" or "chacha20" offer one; nil if unknown.
    // local
    fn tls_client_suites(s: String) -> Option<Vec<i64>> {
        if (s == "") {
            vec![4867, 4865]
        } else if (s == "aes128gcm") {
            vec![4865]
        } else if (s == "chacha20") {
            vec![4867]
        } else {
            None
        }
    }

    /// Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown.
    // local
    fn tls_server_suite(s: String) -> i64 {
        if (s == "") {
            0
        } else if (s == "aes128gcm") {
            4865
        } else if (s == "chacha20") {
            4867
        } else {
            -1
        }
    }

    /// Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
    /// (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
    /// identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
    // local
    // !caps: !fs-ro
    fn tls_client_identity(opts: HashMap<Symbol, String>) -> Option<((Symbol, String), Vec<String>)> {
        let cert_pem = tls_load_pem_argument(al_map_get_or(opts, sym("client-cert-pem"), ""));
        let key_pem = tls_load_pem_argument(al_map_get_or(opts, sym("client-key-pem"), ""));
        let cert_der = al_map_get_or(opts, sym("client-cert-der"), "");
        let raw_key = al_map_get_or(opts, sym("client-key"), "");
        let kind_s = al_map_get_or(opts, sym("client-key-kind"), "");
        let chain = if (cert_pem == "") {
            (if (cert_der == "") { None } else { vec![cert_der] })
        } else {
            acr_tls_parse_pem(cert_pem)
        };
        let key = (if (!(key_pem == "")) { acr_tls_parse_ec_key(key_pem) } else { (if (raw_key == "") { None } else { (if (kind_s == "p256") { cons(sym("p256"), raw_key) } else { (if ((kind_s == "") || (kind_s == "ed25519")) { cons(sym("ed25519"), raw_key) } else { None }) }) }) });
        if (chain.is_none() && (key_pem == "") && (raw_key == "")) {
            cons(cons(sym("none"), ""), None)
        } else if (chain.is_none() || key.is_none() || (!(tail(key).len() == 32))) {
            None
        } else if (al_eq(head(key), sym("p256")) && (!al_truthy(p256_scalar_ok(tail(key))))) {
            None
        } else {
            cons(key, chain)
        }
    }

    /// Connect with an options map (all values strings): 'ca-pem (PEM or path; when set the server chain and
    /// sni are verified, failing closed), 'pin (32-byte Ed25519 key), 'alpn ("h2,http/1.1"), 'cipher-pref
    /// ("aes128gcm" or "chacha20"), 'timeout-ms, and the client identity options of tls-client-identity.
    /// Invalid options return nil before connecting.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_connect_opts(host: String, port: i64, sni: String, opts: HashMap<Symbol, String>) -> Option<TLSConnection> {
        let ca_arg = al_map_get_or(opts, sym("ca-pem"), "");
        let pin = al_map_get_or(opts, sym("pin"), "");
        let alpn_s = al_map_get_or(opts, sym("alpn"), "");
        let suites = tls_client_suites(al_map_get_or(opts, sym("cipher-pref"), ""));
        let timeout = tls_opt_ms(opts, sym("timeout-ms"), 15000);
        let ident = tls_client_identity(opts);
        if (suites.is_none() ||
            ident.is_none() ||
            (timeout < 0) ||
            (!(al_truthy(tls_alpn_csv_ok(alpn_s, 0)))) ||
            (!((pin == "") || (pin.len() == 32))) ||
            ((!(ca_arg == "")) && (!al_truthy(https_wire_atom_p(sni))))) {
            None
        } else {
            let pem = (if (ca_arg == "") { "" } else { x509_load_ca_argument(ca_arg) });
            let has_id = (!(al_eq(head(head(ident)), sym("none"))));
            let cfg = make_tlsclientcfg(
                sni,
                pin,
                pem,
                (!(ca_arg == "")),
                suites,
                tls_alpn_csv(alpn_s, 0, None),
                (if al_truthy(has_id) { tail(ident) } else { None }),
                (if al_truthy(has_id) { tail(head(ident)) } else { "" }),
                (if al_truthy(has_id) { head(head(ident)) } else { sym("none") })
            );
            tls_connect_impl(host, port, cfg, timeout)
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

    /// Map supported X.509 signature OIDs to internal names.
    // local
    fn x509_signature_kind(buf: String, alg: Vec<i64>) -> Option<Symbol> {
        let oid = der_read_tlv(buf, nth(1, alg), nth(2, alg));
        if oid.is_none() {
            None
        } else {
            let v = (&buf[nth(1, oid)..nth(2, oid)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if (v == concat(bytes_byte(43), bytes_byte(101), bytes_byte(112))) {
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

    /// Decode Ed25519, P-256 or RSA SubjectPublicKeyInfo.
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
            if oid.is_none() {
                None
            } else {
                let ov = (&buf[nth(1, oid)..nth(2, oid)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if (ov == concat(bytes_byte(43), bytes_byte(101), bytes_byte(112))) {
                    if ((key.len() == 32) && (nth(3, oid) == nth(2, alg))) {
                        make_x509publickey(sym("ed25519"), key, 0)
                    } else {
                        None
                    }
                } else if (ov == concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(206), bytes_byte(61), bytes_byte(2), bytes_byte(1))) {
                    let curve = der_read_tlv(buf, nth(3, oid), nth(2, alg));
                    if ((!curve.is_none()) &&
                        al_truthy(der_oid_equal(buf, curve, concat(bytes_byte(42), bytes_byte(134), bytes_byte(72), bytes_byte(206), bytes_byte(61), bytes_byte(3), bytes_byte(1), bytes_byte(7)))) &&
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
            days_before_year(year, al_wrap((cur + 1)), al_wrap((days + (if al_truthy(leap_year(cur)) { 366 } else { 365 }))))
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
            if al_truthy(leap_year(year)) {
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
        let want = (if al_truthy(general) { 15 } else { 13 });
        if ((!(al_truthy(general) || (tag == 23))) ||
            (!(s.len() == want)) ||
            (!(al_at(s, al_wrap((want - 1))) == 90))) {
            -1
        } else {
            let yy = decimal_2(s, 0);
            let ylo = (if al_truthy(general) { decimal_2(s, 2) } else { 0 });
            if ((yy < 0) || (ylo < 0)) {
                -1
            } else {
                let year = (if al_truthy(general) { al_wrap((al_wrap((yy * 100)) + ylo)) } else { (if (yy >= 50) { al_wrap((1900 + yy)) } else { al_wrap((2000 + yy)) }) });
                let off = (if al_truthy(general) { 4 } else { 2 });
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
                        al_truthy(der_oid_equal(buf, oid, concat(bytes_byte(85), bytes_byte(4), bytes_byte(3))))) {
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
            if (al_truthy(at_start) && (b == 128)) {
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
                (!(al_truthy(der_oid_valid_loop(buf, nth(1, tlv), nth(2, tlv), true))))) {
                None
            } else {
                let ov = (&buf[nth(1, tlv)..nth(2, tlv)] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let kp = concat(bytes_byte(43), bytes_byte(6), bytes_byte(1), bytes_byte(5), bytes_byte(5), bytes_byte(7), bytes_byte(3));
                let any = (ov == concat(bytes_byte(85), bytes_byte(29), bytes_byte(37), bytes_byte(0)));
                x509_eku_walk(buf, nth(3, tlv), end, if al_truthy(server) {
                    server
                } else {
                    (if al_truthy(any) { any } else { (ov == concat(kp, bytes_byte(1))) })
                }, if al_truthy(client) {
                    client
                } else {
                    (if al_truthy(any) { any } else { (ov == concat(kp, bytes_byte(2))) })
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
        let value = (if al_truthy(critical) { der_read_tlv(buf, nth(3, next0), nth(2, ext)) } else { next0 });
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
            } else if al_truthy(critical) {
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
            let bval = if (al_truthy(bool_p) && (al_wrap((nth(2, first) - nth(1, first))) == 1)) {
                al_at(buf, nth(1, first))
            } else {
                -1
            };
            let poff = (if al_truthy(bool_p) { nth(3, first) } else { nth(1, seq) });
            let pt = (if (poff == cend) { None } else { der_read_tlv(buf, poff, cend) });
            let pv = (if pt.is_none() { -1 } else { der_unsigned_value(buf, pt) });
            if ((first.is_none() && (!(nth(1, seq) == cend))) ||
                (al_truthy(bool_p) && (!(bval == 0)) && (!(bval == 255))) ||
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
    // local
    fn tls_extract_cert_ed25519_pub(cert_der: String) -> Option<String> {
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
    pub fn acr_tls_cert_pubkey(cert_der: String) -> Option<String> {
        tls_extract_cert_ed25519_pub(cert_der)
    }

    /// Parse a decimal integer beginning at off, stopping at the first nondigit.
    // local
    fn decimal_at(s: String, off: i64, v: i64) -> i64 {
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
    /// /sys/class/rtc/rtc0/since_epoch when present and within 2s (eliminating floor(btime)+floor(uptime)
    /// 0..1.99s truncation lag without trusting an unsynced or local-time hardware RTC).
    // local
    // !caps: !fs-ro
    fn x509_now_seconds() -> i64 {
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
                if ((rtc >= proc_now) && (al_wrap((rtc - proc_now)) <= 2)) {
                    rtc
                } else {
                    proc_now
                }
            } else {
                proc_now
            }
        }
    }

    /// Verify one certificate signature with the issuer public key.
    // local
    fn x509_verify_signature(cert: X509Certificate, issuer: X509Certificate) -> bool {
        let key = x509certificate_public_key(issuer);
        let kind = x509certificate_sig_alg(cert);
        let msg = x509certificate_tbs(cert);
        let sig = x509certificate_signature(cert);
        if (al_eq(kind, sym("ed25519")) && al_eq(x509publickey_kind(key), sym("ed25519"))) {
            ed25519_verify(x509publickey_key(key), msg, sig)
        } else if (al_eq(kind, sym("ecdsa-sha256")) && al_eq(x509publickey_kind(key), sym("p256"))) {
            ecdsa_p256_verify(x509publickey_key(key), msg, sig)
        } else if (al_eq(kind, sym("rsa-sha256")) && al_eq(x509publickey_kind(key), sym("rsa"))) {
            rsa_pkcs1_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig)
        } else if (al_eq(kind, sym("rsa-pss-sha256")) && al_eq(x509publickey_kind(key), sym("rsa"))) {
            rsa_pss_sha256_verify(x509publickey_key(key), x509publickey_exponent(key), msg, sig)
        } else {
            None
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
    // local
    fn x509_time_valid(cert: X509Certificate, now: i64) -> bool {
        (
            (al_wrap((now + x509_clock_slack())) >= x509certificate_not_before(cert)) &&
            (now <= x509certificate_not_after(cert))
        )
    }

    /// Require current validity and CA/keyCertSign constraints for an issuing certificate.
    // local
    fn x509_issuer_valid(cert: X509Certificate, now: i64) -> bool {
        if al_truthy(x509_time_valid(cert, now)) {
            if al_truthy(x509certificate_is_ca(cert)) {
                if (!al_truthy(x509certificate_key_usage_present(cert))) {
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
    // local
    fn x509_max_sig_checks() -> i64 {
        100
    }

    /// Signature-free issuer preconditions: name chaining, validity, CA role and pathLenConstraint.
    // local
    fn x509_issuer_eligible(cert: X509Certificate, issuer: X509Certificate, now: i64, ca_below: i64) -> bool {
        if (x509certificate_issuer(cert) == x509certificate_subject(issuer)) {
            if al_truthy(x509_issuer_valid(issuer, now)) {
                ((x509certificate_path_len(issuer) < 0) || (ca_below <= x509certificate_path_len(issuer)))
            } else {
                None
            }
        } else {
            None
        }
    }

    /// EKU permits purpose: clientAuth when client-auth, else serverAuth (both hold when EKU is absent).
    // local
    fn x509_eku_permits(cert: X509Certificate, client_auth: bool) -> bool {
        if al_truthy(client_auth) {
            x509certificate_eku_client_auth(cert)
        } else {
            x509certificate_eku_server_auth(cert)
        }
    }

    /// Try every matching trust anchor in roots so key-rotated bundles with duplicate Subject DNs succeed,
    /// enforcing purpose EKU (serverAuth or clientAuth) and charging each signature check against budget.
    // local
    fn x509_try_roots(cert: X509Certificate, roots: Vec<X509Certificate>, now: i64, ca_below: i64, client_auth: bool, budget: i64) -> X509PathRes {
        if roots.is_none() {
            make_x509pathres(None, budget)
        } else if (budget <= 0) {
            make_x509pathres(None, 0)
        } else if ((!(al_truthy(x509_eku_permits(head(roots), client_auth)))) ||
            (!(al_truthy(x509_issuer_eligible(cert, head(roots), now, ca_below))))) {
            x509_try_roots(cert, tail(roots), now, ca_below, client_auth, budget)
        } else if al_truthy(x509_verify_signature(cert, head(roots))) {
            make_x509pathres(true, al_wrap((budget - 1)))
        } else {
            x509_try_roots(cert, tail(roots), now, ca_below, client_auth, al_wrap((budget - 1)))
        }
    }

    /// Drop every intermediate whose DER equals used, so a path never revisits a certificate.
    // local
    fn x509_without(certs: Vec<X509Certificate>, used: X509Certificate, acc: Vec<X509Certificate>) -> Vec<X509Certificate> {
        if certs.is_none() {
            reverse(acc)
        } else if (x509certificate_der(head(certs)) == x509certificate_der(used)) {
            x509_without(tail(certs), used, acc)
        } else {
            x509_without(tail(certs), used, cons(head(certs), acc))
        }
    }

    /// Try every matching intermediate candidate in cands and continue path building toward roots; each
    /// intermediate's EKU, when present, must permit the leaf's purpose. A used intermediate is removed
    /// from the remaining pool, so cross-signing peer-supplied CAs cannot loop, and every signature check
    /// is charged against budget: a pool of interchangeable CAs costs at most budget checks in total
    /// rather than exploring its orderings. Candidates are never skipped on identity, so a cross-signed
    /// or renewed intermediate sharing a subject and key with a rejected one is still tried.
    // local
    fn x509_try_intermediates(cert: X509Certificate, cands: Vec<X509Certificate>, all_inter: Vec<X509Certificate>, roots: Vec<X509Certificate>, now: i64, ca_below: i64, depth: i64, client_auth: bool, budget: i64) -> X509PathRes {
        if cands.is_none() {
            make_x509pathres(None, budget)
        } else if (budget <= 0) {
            make_x509pathres(None, 0)
        } else {
            let cand = head(cands);
            if ((!(al_truthy(x509_eku_permits(cand, client_auth)))) ||
                (!(al_truthy(x509_issuer_eligible(cert, cand, now, ca_below))))) {
                x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, budget)
            } else if (!(al_truthy(x509_verify_signature(cert, cand)))) {
                x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, al_wrap((budget - 1)))
            } else {
                let deeper = x509_validate_path_loop(cand, x509_without(all_inter, cand, None), roots, now, al_wrap((ca_below + 1)), al_wrap((depth + 1)), client_auth, al_wrap((budget - 1)));
                if al_truthy(x509pathres_ok(deeper)) {
                    deeper
                } else {
                    x509_try_intermediates(cert, tail(cands), all_inter, roots, now, ca_below, depth, client_auth, x509pathres_budget(deeper))
                }
            }
        }
    }

    /// Validate a leaf-to-anchor path across all matching roots and intermediates with CA and pathLen
    /// constraints, bounded by the depth limit and the shared signature-verification budget.
    // local
    fn x509_validate_path_loop(cert: X509Certificate, intermediates: Vec<X509Certificate>, roots: Vec<X509Certificate>, now: i64, ca_below: i64, depth: i64, client_auth: bool, budget: i64) -> X509PathRes {
        if ((depth > 16) || (budget <= 0)) {
            make_x509pathres(None, (if (budget <= 0) { 0 } else { budget }))
        } else {
            let r = x509_try_roots(cert, roots, now, ca_below, client_auth, budget);
            if al_truthy(x509pathres_ok(r)) {
                r
            } else {
                x509_try_intermediates(cert, intermediates, intermediates, roots, now, ca_below, depth, client_auth, x509pathres_budget(r))
            }
        }
    }

    /// Require leaf digitalSignature when keyUsage is present and the purpose EKU when EKU is present.
    // local
    fn x509_leaf_usage_ok(cert: X509Certificate, client_auth: bool) -> bool {
        if al_truthy(if (!al_truthy(x509certificate_key_usage_present(cert))) {
                true
            } else {
                x509certificate_digital_signature(cert)
            }) {
            x509_eku_permits(cert, client_auth)
        } else {
            None
        }
    }

    /// Validate endpoint identity, validity, usage constraints and its path to one PEM trust anchor,
    /// spending at most x509-max-sig-checks signature verifications on the whole search.
    // local
    fn x509_validate_chain(chain: Vec<X509Certificate>, roots: Vec<X509Certificate>, hostname: String, now: i64) -> bool {
        if (!chain.is_none()) {
            if (!roots.is_none()) {
                if (now >= 0) {
                    if (chain.len() <= tls_max_peer_chain()) {
                        {
                            let leaf = head(chain);
                            if al_truthy(x509_time_valid(leaf, now)) {
                                if al_truthy(x509_leaf_usage_ok(leaf, None)) {
                                    if al_truthy(x509_endpoint_match(hostname, x509certificate_san_dns_names(leaf), x509certificate_san_ip_names(leaf), x509certificate_common_name(leaf), x509certificate_san_present(leaf))) {
                                        x509pathres_ok(x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, None, x509_max_sig_checks()))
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

    /// Validate an mTLS client chain (no endpoint name): leaf validity, digitalSignature and clientAuth usage,
    /// and a path to one client trust anchor whose intermediates also permit clientAuth.
    // local
    fn x509_validate_client_chain(chain: Vec<X509Certificate>, roots: Vec<X509Certificate>, now: i64) -> bool {
        if (!chain.is_none()) {
            if (!roots.is_none()) {
                if (now >= 0) {
                    if (chain.len() <= tls_max_peer_chain()) {
                        {
                            let leaf = head(chain);
                            if al_truthy(x509_time_valid(leaf, now)) {
                                if al_truthy(x509_leaf_usage_ok(leaf, true)) {
                                    x509pathres_ok(x509_validate_path_loop(leaf, tail(chain), roots, now, 0, 0, true, x509_max_sig_checks()))
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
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

    /// Parse all certificates in a DER list, failing closed if any is malformed.
    // local
    fn x509_parse_list(ders: Vec<String>, acc: Vec<X509Certificate>) -> Option<Vec<X509Certificate>> {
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
    // local
    fn x509_parse_roots(ders: Vec<String>, acc: Vec<X509Certificate>) -> Vec<X509Certificate> {
        if ders.is_none() {
            reverse(acc)
        } else {
            let cert = x509_parse_certificate(head(ders));
            x509_parse_roots(tail(ders), (if cert.is_none() { acc } else { cons(cert, acc) }))
        }
    }

    /// Read a CA argument as inline PEM when marked, empty string as empty, otherwise as a filesystem path.
    // local
    // !caps: !fs-ro
    fn x509_load_ca_argument(pem_or_path: String) -> String {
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
    // local
    fn tls_extract_leaf_cert(msg: String) -> Option<String> {
        let n = msg.len();
        if ((n >= 14) &&
            (al_at(msg, 4) == 0) &&
            (u24_be_at(msg, 5) == al_wrap((n - 8))) &&
            al_truthy(tls_cert_entries_ok(msg, 8, n))) {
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
    // local
    fn tls_extract_cert_chain(msg: String) -> Option<Vec<String>> {
        let n = msg.len();
        if ((n >= 14) &&
            (al_at(msg, 4) == 0) &&
            (u24_be_at(msg, 5) == al_wrap((n - 8))) &&
            al_truthy(tls_cert_entries_ok(msg, 8, n))) {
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

    /// Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash.
    // local
    fn tls_cv_context(th_hash: String, client: bool) -> String {
        concat("                                                                ", if al_truthy(client) {
            "TLS 1.3, client CertificateVerify"
        } else {
            "TLS 1.3, server CertificateVerify"
        }, bytes_byte(0), th_hash)
    }

    /// Parse and verify a supported TLS 1.3 CertificateVerify signature over the transcript, using the client
    /// context when client is true (mTLS) and the server context otherwise.
    // local
    fn tls_verify_cv(msg: String, cert_pub: X509PublicKey, transcript: String, client: bool) -> bool {
        if (msg.len() < 8) {
            None
        } else {
            let scheme = u16_be_at(msg, 4);
            let sig_len = u16_be_at(msg, 6);
            if (!(msg.len() == al_wrap((8 + sig_len)))) {
                None
            } else {
                let sig = (&msg[8..al_wrap((8 + sig_len))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let ctx = tls_cv_context(sha256(transcript), client);
                if ((scheme == 2055) && al_eq(x509publickey_kind(cert_pub), sym("ed25519")) && (sig_len == 64)) {
                    ed25519_verify(x509publickey_key(cert_pub), ctx, sig)
                } else if ((scheme == 1027) && al_eq(x509publickey_kind(cert_pub), sym("p256"))) {
                    ecdsa_p256_verify(x509publickey_key(cert_pub), ctx, sig)
                } else if ((scheme == 2052) && al_eq(x509publickey_kind(cert_pub), sym("rsa"))) {
                    rsa_pss_sha256_verify(x509publickey_key(cert_pub), x509publickey_exponent(cert_pub), ctx, sig)
                } else {
                    None
                }
            }
        }
    }

    /// Read EncryptedExtensions, an optional CertificateRequest, Certificate, CertificateVerify and Finished
    /// in exactly that order (1311 admits CertificateRequest or Certificate right after EncryptedExtensions).
    /// Each complete message is hashed once, regardless of where records split or coalesce it.
    /// Allows at most one RFC 8446 middlebox compatibility CCS strictly before EncryptedExtensions.
    /// alpn is the accepted ALPN protocol, creq the requested signature_algorithms ("" without a request)
    /// and peer the server leaf DER.
    // local
    // !caps: (!io !fs-ro)
    fn tls_client_flight(fd: i64, hk: HashMap<Symbol, String>, tr: String, cfg: TLSClientCfg, deadline: i64, expected: i64, seq: Word64, buf: String, pub_: X509PublicKey, cipher: i64, alpn: String, creq: String, peer: String) -> Option<TLSConnection> {
        let allow_ccs = ((expected == 8) && ((word64_hi(seq) == 0) && ((word64_lo(seq) == 0) && (buf == ""))));
        let part = tls_read_hs(fd, deadline, hk.get(sym("s-key")), hk.get(sym("s-iv")), seq, buf, expected, allow_ccs);
        if part.is_none() {
            tls_abort(fd)
        } else {
            let msg = al_at(part, 0);
            let rest = al_at(part, 1);
            let next = al_at(part, 2);
            if (expected == 8) {
                let ext = tls_ext_at(msg, 4);
                let sel = (if ext.is_none() { None } else { tls_ee_alpn(ext, tlsclientcfg_alpn(cfg)) });
                if sel.is_none() {
                    tls_abort(fd)
                } else {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 1311, next, rest, pub_, cipher, sel, creq, peer)
                }
            } else if (al_at(msg, 0) == 13) {
                let algs = tls_parse_cert_request(msg);
                if algs.is_none() {
                    tls_abort(fd)
                } else {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 11, next, rest, pub_, cipher, alpn, algs, peer)
                }
            } else if (al_at(msg, 0) == 11) {
                let require_ca = tlsclientcfg_require_ca(cfg);
                let pin = tlsclientcfg_pin(cfg);
                let ders0 = tls_extract_cert_chain(msg);
                let ders = (if (ders0.is_none() || (ders0.len() > tls_max_peer_chain())) { None } else { ders0 });
                let ed_key = (if ders.is_none() { None } else { tls_extract_cert_ed25519_pub(head(ders)) });
                let fast_key = (if ed_key.is_none() { None } else { make_x509publickey(sym("ed25519"), ed_key, 0) });
                let chain = if (al_truthy(require_ca) || fast_key.is_none()) {
                    (if ders.is_none() { None } else { x509_parse_list(ders, None) })
                } else {
                    None
                };
                let leaf = (if chain.is_none() { None } else { head(chain) });
                let key = if fast_key.is_none() {
                    (if leaf.is_none() { None } else { x509certificate_public_key(leaf) })
                } else {
                    fast_key
                };
                let roots = if (!al_truthy(require_ca)) {
                    None
                } else {
                    x509_parse_roots(acr_tls_parse_pem(tlsclientcfg_ca_pem(cfg)), None)
                };
                let trusted = if (!al_truthy(require_ca)) {
                    true
                } else {
                    if (!roots.is_none()) {
                        x509_validate_chain(chain, roots, tlsclientcfg_sni(cfg), x509_now_seconds())
                    } else {
                        None
                    }
                };
                let pinned = if (pin == "") {
                    true
                } else {
                    if (!key.is_none()) {
                        if al_eq(x509publickey_kind(key), sym("ed25519")) {
                            bytes_ct_eq(x509publickey_key(key), pin)
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                };
                if (key.is_none() || (!al_truthy(trusted)) || (!al_truthy(pinned))) {
                    tls_abort(fd)
                } else {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 15, next, rest, key, cipher, alpn, creq, head(ders))
                }
            } else if (expected == 15) {
                if al_truthy(tls_verify_cv(msg, pub_, tr, None)) {
                    tls_client_flight(fd, hk, concat(tr, msg), cfg, deadline, 20, next, rest, pub_, cipher, alpn, creq, peer)
                } else {
                    tls_abort(fd)
                }
            } else if (expected == 20) {
                if ((rest == "") && al_truthy(tls_finished_ok(msg, hk.get(sym("s-hs")), sha256(tr)))) {
                    tls_client_send_finished(fd, hk, cfg, concat(tr, msg), cipher, alpn, creq, peer)
                } else {
                    tls_abort(fd)
                }
            } else {
                tls_abort(fd)
            }
        }
    }

    /// Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
    /// supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
    /// protocol ("" when none) or nil to reject.
    // local
    fn tls_ee_alpn(ext: HashMap<i64, String>, offered: Vec<String>) -> Option<String> {
        let sni = ext.contains_key(0);
        let groups = ext.contains_key(10);
        let alpn = ext.contains_key(16);
        if ((ext.len() == al_wrap((al_wrap(((if al_truthy(sni) { 1 } else { 0 }) + (if al_truthy(groups) { 1 } else { 0 }))) + (if al_truthy(alpn) { 1 } else { 0 })))) &&
            ((!al_truthy(sni)) || (ext.get(0) == "")) &&
            ((!al_truthy(groups)) ||
                al_truthy({
                    let ids = ext.get(10);
                    let n = ids.len();
                    ((n >= 4) && (((n & 1) == 0) && (u16_be_at(ids, 0) == al_wrap((n - 2)))))
                }))) {
            if (!al_truthy(alpn)) {
                ""
            } else {
                let names = tls_alpn_parse(ext.get(16));
                if ((!names.is_none()) && tail(names).is_none() && al_truthy(str_member(head(names), offered))) {
                    head(names)
                } else {
                    None
                }
            }
        } else {
            None
        }
    }

    /// Parse an in-handshake CertificateRequest: empty context and a well-formed extension vector holding
    /// signature_algorithms. Returns that extension body, or nil to reject.
    // local
    fn tls_parse_cert_request(msg: String) -> Option<String> {
        if ((msg.len() < 7) || (!(al_at(msg, 4) == 0))) {
            None
        } else {
            let ext = tls_ext_at(msg, 5);
            if ((!ext.is_none()) && ext.contains_key(13) && al_truthy(tls_sigalgs_ok(ext.get(13)))) {
                ext.get(13)
            } else {
                None
            }
        }
    }

    /// Finished is exactly one SHA-256 HMAC. Comparison always scans all 32 verify bytes.
    // local
    fn tls_finished_ok(msg: String, key: String, th: String) -> bool {
        if (msg.len() == 36) {
            bytes_ct_eq((&msg[4..36] /* approximate: byte-string sub, panics off a UTF-8 boundary */), tls13_finished_verify(key, th))
        } else {
            None
        }
    }

    /// Start the authenticated server flight with EncryptedExtensions, before accepting any certificate.
    // local
    // !caps: (!io !fs-ro)
    fn tls_client_process_hs(fd: i64, hk: HashMap<Symbol, String>, tr: String, cfg: TLSClientCfg, deadline: i64, cipher: i64) -> Option<TLSConnection> {
        tls_client_flight(fd, hk, tr, cfg, deadline, 8, tls_seq_zero(), "", make_x509publickey(sym("none"), "", 0), cipher, "", "", "")
    }

    /// Install application traffic keys and secrets only after the expected Finished is verified.
    // local
    fn tls_app_connection(fd: i64, ak: HashMap<Symbol, String>, client: bool, cipher: i64, alpn: String, peer: String) -> TLSConnection {
        make_tlsconnection(
            fd,
            client,
            ak.get(sym("c-key")),
            ak.get(sym("c-iv")),
            ak.get(sym("s-key")),
            ak.get(sym("s-iv")),
            tls_seq_zero(),
            tls_seq_zero(),
            ak.get(sym("c-ap")),
            ak.get(sym("s-ap")),
            make_tlsmeta(None, cipher, alpn, peer)
        )
    }

    /// Send the client's second flight, then install application keys derived from the transcript through
    /// server Finished (tr). After a CertificateRequest it first sends Certificate (empty when no identity is
    /// configured or the server did not offer this key's scheme) and, with a certificate, CertificateVerify.
    // local
    // !caps: !io
    fn tls_client_send_finished(fd: i64, hk: HashMap<Symbol, String>, cfg: TLSClientCfg, tr: String, cipher: i64, alpn: String, creq: String, peer: String) -> Option<TLSConnection> {
        let kind = tlsclientcfg_key_kind(cfg);
        let asked = (!(creq == ""));
        let use_cert = if al_truthy(asked) {
            if (!tlsclientcfg_cert_chain(cfg).is_none()) {
                tls_id_offered(creq, 2, tls_key_scheme(kind))
            } else {
                None
            }
        } else {
            None
        };
        let cert_msg = (if (!al_truthy(asked)) { "" } else { (if al_truthy(use_cert) { tls_build_cert(tlsclientcfg_cert_chain(cfg)) } else { tls_build_cert(None) }) });
        let tr2 = concat(tr, cert_msg);
        let cv = if al_truthy(use_cert) {
            tls_build_cv(tlsclientcfg_key(cfg), kind, sha256(tr2), true)
        } else {
            ""
        };
        if cv.is_none() {
            tls_abort(fd)
        } else {
            let ck = hk.get(sym("c-key"));
            let civ = hk.get(sym("c-iv"));
            let fin = tls_build_finished(hk.get(sym("c-hs")), sha256(concat(tr2, cv)));
            let s1 = tls_write_hs(fd, ck, civ, tls_seq_zero(), cert_msg, 0);
            let s2 = (if s1.is_none() { None } else { tls_write_hs(fd, ck, civ, s1, cv, 0) });
            let s3 = (if s2.is_none() { None } else { tls_write_hs(fd, ck, civ, s2, fin, 0) });
            if s3.is_none() {
                tls_abort(fd)
            } else {
                tls_app_connection(fd, tls13_derive_app_secrets(hk.get(sym("hs-secret")), sha256(tr), tls_cipher_key_len(cipher)), true, cipher, alpn, peer)
            }
        }
    }

    /// Default server profile for an Ed25519 leaf: no ALPN, no client authentication, client suite order.
    // local
    fn tls_server_cfg(cert_der: String, seed: String) -> TLSServerCfg {
        make_tlsservercfg(vec![cert_der], seed, sym("ed25519"), None, None, None, 0)
    }

    /// Accept one TLS 1.3 connection as server; handshake failure closes the accepted socket.
    /// timeout-ms bounds the wait for a client and, separately, the whole handshake (not each record).
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept(lfd: i64, cert_der: String, priv_seed: String, timeout_ms: i64) -> Option<TLSConnection> {
        let fd = acr_tcp_accept(lfd, timeout_ms);
        if fd.is_none() {
            None
        } else {
            tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms))
        }
    }

    /// A boolean option is set unless absent, "0", "false" or "no".
    // local
    fn tls_opt_flag(opts: HashMap<Symbol, String>, key: Symbol) -> bool {
        let s = al_map_get_or(opts, key, "");
        (!((s == "") || (s == "0") || (s == "false") || (s == "no")))
    }

    /// Accept with an options map (all values strings): 'key-kind ("ed25519" default, or "p256" with a
    /// 32-byte scalar from acr-tls-parse-ec-key), 'alpn (server preference, "h2,http/1.1"), 'cipher-pref
    /// ("aes128gcm" or "chacha20" to permit only that suite), 'timeout-ms, 'client-ca-pem (PEM or path; sends
    /// CertificateRequest and verifies any client chain for clientAuth) and 'require-client-cert (reject
    /// clients without a certificate; needs 'client-ca-pem). Invalid options return nil without accepting.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept_opts(lfd: i64, cert_der: String, key: String, opts: HashMap<Symbol, String>) -> Option<TLSConnection> {
        let cfg = acr_tls_server_cfg_opts(cert_der, key, opts);
        let timeout = tls_opt_ms(opts, sym("timeout-ms"), 10000);
        if (cfg.is_none() || (timeout < 0)) {
            None
        } else {
            let fd = acr_tcp_accept(lfd, timeout);
            if fd.is_none() {
                None
            } else {
                tls_server_hs(fd, cfg, tls_deadline(timeout))
            }
        }
    }

    /// Validate and parse acr-tls-accept-opts server options once (key kind, ALPN, suite preference,
    /// client CA roots, required client certificate, and a well-formed 'timeout-ms) for reuse across many
    /// acr-tls-accept-fd-opts handshakes; nil when any option is invalid.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_server_cfg_opts(cert_der: String, key: String, opts: HashMap<Symbol, String>) -> Option<TLSServerCfg> {
        let kind_s = al_map_get_or(opts, sym("key-kind"), "ed25519");
        let kind = (if (kind_s == "p256") { sym("p256") } else { (if (kind_s == "ed25519") { sym("ed25519") } else { sym("none") }) });
        let alpn_s = al_map_get_or(opts, sym("alpn"), "");
        let ca_arg = al_map_get_or(opts, sym("client-ca-pem"), "");
        let roots = if (ca_arg == "") {
            None
        } else {
            x509_parse_roots(acr_tls_parse_pem(x509_load_ca_argument(ca_arg)), None)
        };
        let required = tls_opt_flag(opts, sym("require-client-cert"));
        let pref = tls_server_suite(al_map_get_or(opts, sym("cipher-pref"), ""));
        let timeout = tls_opt_ms(opts, sym("timeout-ms"), 10000);
        if (al_eq(kind, sym("none")) ||
            (!(key.len() == 32)) ||
            (al_eq(kind, sym("p256")) && (!al_truthy(p256_scalar_ok(key)))) ||
            (cert_der == "") ||
            (!(al_truthy(tls_alpn_csv_ok(alpn_s, 0)))) ||
            (pref < 0) ||
            (timeout < 0) ||
            ((!(ca_arg == "")) && roots.is_none()) ||
            (al_truthy(required) && roots.is_none())) {
            None
        } else {
            make_tlsservercfg(vec![cert_der], key, kind, tls_alpn_csv(alpn_s, 0, None), roots, required, pref)
        }
    }

    /// Run the TLS 1.3 server handshake with a parsed acr-tls-server-cfg-opts profile on an already
    /// accepted socket the caller owns, so the accept loop never waits on a slow or silent client.
    /// timeout-ms bounds the whole handshake; on failure the socket is closed and nil returned.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept_fd_opts(fd: i64, cfg: TLSServerCfg, timeout_ms: i64) -> Option<TLSConnection> {
        tls_server_hs(fd, cfg, tls_deadline(timeout_ms))
    }

    /// Choose the suite for a parsed ClientHello, or 0 to reject: the client's first supported suite (or the
    /// configured one if offered), provided it offers this key's signature scheme and, when both sides list
    /// ALPN protocols, at least one is shared (RFC 7301 no_application_protocol otherwise).
    // local
    fn tls_server_pick(hello: TLSHello, cfg: TLSServerCfg) -> i64 {
        let suites = al_at(hello, 2);
        let pref = tlsservercfg_cipher_pref(cfg);
        let cipher = (if (pref == 0) { head(suites) } else { (if al_truthy(i64_member(pref, suites)) { pref } else { 0 }) });
        let salpn = tlsservercfg_alpn(cfg);
        let calpn = al_at(hello, 3);
        if ((cipher == 0) ||
            (!(al_truthy(tls_id_offered(al_at(hello, 4), 2, tls_key_scheme(tlsservercfg_key_kind(cfg))))))) {
            0
        } else if ((!salpn.is_none()) && (!calpn.is_none()) && (tls_alpn_select(salpn, calpn) == "")) {
            0
        } else {
            cipher
        }
    }

    /// Run the TLS 1.3 server handshake on an already-accepted socket the caller owns until it returns,
    /// so the accept loop never blocks on a slow client. timeout-ms bounds the whole handshake; on failure
    /// the socket is closed and nil returned.
    // !caps: (!io !fs-ro)
    pub fn acr_tls_accept_fd(fd: i64, cert_der: String, priv_seed: String, timeout_ms: i64) -> Option<TLSConnection> {
        tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(timeout_ms))
    }

    /// Reassemble and validate ClientHello before deriving keys or writing the server flight. A hello that
    /// supports X25519 without sending its share gets exactly one HelloRetryRequest (RFC 8446 4.1.1).
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_hs(fd: i64, cfg: TLSServerCfg, deadline: i64) -> Option<TLSConnection> {
        let rec = tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, None);
        if (rec.is_none() ||
            (!(al_at(rec, 1) == "")) ||
            (tls_build_cert(tlsservercfg_chain(cfg)).len() > 262144) ||
            (!(tlsservercfg_key(cfg).len() == 32))) {
            tls_abort(fd)
        } else {
            let ch = al_at(rec, 0);
            let hello = tls_parse_client_hello(ch);
            if hello.is_none() {
                tls_abort(fd)
            } else {
                let cipher = tls_server_pick(hello, cfg);
                if (cipher == 0) {
                    tls_abort(fd)
                } else if (al_at(hello, 0) == "") {
                    tls_server_retry(fd, cfg, deadline, ch, hello, cipher)
                } else {
                    tls_server_hello(fd, cfg, deadline, ch, hello, cipher, None)
                }
            }
        }
    }

    /// Send HelloRetryRequest (plus the compatibility CCS), then require the second ClientHello to carry an
    /// X25519 share, the same session ID and the retry's suite. The transcript restarts with message_hash(ClientHello1).
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_retry(fd: i64, cfg: TLSServerCfg, deadline: i64, ch1: String, hello1: TLSHello, cipher: i64) -> Option<TLSConnection> {
        let sid = al_at(hello1, 1);
        let hrr = tls_build_hrr(sid, cipher);
        let sent = (
            (!(tls_write_record(fd, 22, hrr)).is_none()) &&
            ((sid == "") || (!(tls_write_record(fd, 20, bytes_byte(1))).is_none()))
        );
        let rec = if al_truthy(sent) {
            tls_read_hs(fd, deadline, "", "", tls_seq_zero(), "", 1, true)
        } else {
            None
        };
        if (rec.is_none() || (!(al_at(rec, 1) == ""))) {
            tls_abort(fd)
        } else {
            let ch2 = al_at(rec, 0);
            let hello = tls_parse_client_hello(ch2);
            if hello.is_none() {
                tls_abort(fd)
            } else if ((al_at(hello, 0) == "") ||
                (!(al_at(hello, 1) == sid)) ||
                (tls_server_pick(hello, cfg) == 0) ||
                (!(al_truthy(i64_member(cipher, al_at(hello, 2)))))) {
                tls_abort(fd)
            } else {
                tls_server_hello(fd, cfg, deadline, concat(bytes_byte(254), bytes_u24_be(32), sha256(ch1), hrr, ch2), hello, cipher, true)
            }
        }
    }

    /// Answer with ServerHello after the transcript prefix, sending the compatibility CCS once (unless a
    /// retry already did) for a nonempty legacy session ID, then write the encrypted server flight.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_hello(fd: i64, cfg: TLSServerCfg, deadline: i64, prefix: String, hello: TLSHello, cipher: i64, ccs_sent: bool) -> Option<TLSConnection> {
        let priv_ = random32();
        let shared = tls_shared_secret(priv_, al_at(hello, 0));
        let sid = al_at(hello, 1);
        if shared.is_none() {
            tls_abort(fd)
        } else {
            let sh = tls_build_server_hello(random32(), x25519_base(priv_), sid, cipher);
            let tr = concat(prefix, sh);
            let hk = tls13_derive_hs_secrets(shared, sha256(tr), tls_cipher_key_len(cipher));
            if ((tls_write_record(fd, 22, sh)).is_none() ||
                ((!al_truthy(ccs_sent)) &&
                    (!(sid == "")) &&
                    (tls_write_record(fd, 20, bytes_byte(1))).is_none())) {
                tls_abort(fd)
            } else {
                tls_server_send_flight(fd, cfg, hk, tr, deadline, cipher, tls_alpn_select(tlsservercfg_alpn(cfg), al_at(hello, 3)))
            }
        }
    }

    /// Write EncryptedExtensions, CertificateRequest (when client roots are configured), Certificate,
    /// CertificateVerify and Finished, splitting large messages without resetting their sequence number.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_send_flight(fd: i64, cfg: TLSServerCfg, hk: HashMap<Symbol, String>, tr: String, deadline: i64, cipher: i64, alpn: String) -> Option<TLSConnection> {
        let sk = hk.get(sym("s-key"));
        let iv = hk.get(sym("s-iv"));
        let ee = tls_build_ee(alpn);
        let cr = (if tlsservercfg_client_roots(cfg).is_none() { "" } else { tls_build_cert_request() });
        let cert = tls_build_cert(tlsservercfg_chain(cfg));
        let tr_2 = concat(tr, ee, cr, cert);
        let cv = tls_build_cv(tlsservercfg_key(cfg), tlsservercfg_key_kind(cfg), sha256(tr_2), None);
        if cv.is_none() {
            tls_abort(fd)
        } else {
            let tr_3 = concat(tr_2, cv);
            let fin = tls_build_finished(hk.get(sym("s-hs")), sha256(tr_3));
            let seq = tls_write_hs(fd, sk, iv, tls_seq_zero(), ee, 0);
            let seq_2 = (if seq.is_none() { None } else { tls_write_hs(fd, sk, iv, seq, cr, 0) });
            let seq_3 = (if seq_2.is_none() { None } else { tls_write_hs(fd, sk, iv, seq_2, cert, 0) });
            let seq_4 = (if seq_3.is_none() { None } else { tls_write_hs(fd, sk, iv, seq_3, cv, 0) });
            let seq_5 = (if seq_4.is_none() { None } else { tls_write_hs(fd, sk, iv, seq_4, fin, 0) });
            if seq_5.is_none() {
                tls_abort(fd)
            } else {
                tls_server_read_fin(fd, cfg, hk, concat(tr_3, fin), deadline, cipher, alpn)
            }
        }
    }

    /// True for the mTLS "no certificate" Certificate: empty context and empty certificate_list.
    // local
    fn tls_empty_cert_msg(msg: String) -> bool {
        ((msg.len() == 8) && ((al_at(msg, 4) == 0) && (u24_be_at(msg, 5) == 0)))
    }

    /// Read the client's second flight. Without client authentication only Finished is expected; otherwise
    /// Certificate comes first, and an empty one is accepted only when a client certificate is optional.
    /// tr runs through server Finished and keys the application secrets.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_read_fin(fd: i64, cfg: TLSServerCfg, hk: HashMap<Symbol, String>, tr: String, deadline: i64, cipher: i64, alpn: String) -> Option<TLSConnection> {
        if tlsservercfg_client_roots(cfg).is_none() {
            tls_server_client_fin(fd, hk, tr, tr, deadline, tls_seq_zero(), "", true, cipher, alpn, "")
        } else {
            let cm = tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), tls_seq_zero(), "", 11, true);
            if cm.is_none() {
                tls_abort(fd)
            } else if al_truthy(tls_empty_cert_msg(al_at(cm, 0))) {
                if al_truthy(tlsservercfg_require_client(cfg)) {
                    tls_abort(fd)
                } else {
                    tls_server_client_fin(fd, hk, tr, concat(tr, al_at(cm, 0)), deadline, al_at(cm, 2), al_at(cm, 1), None, cipher, alpn, "")
                }
            } else {
                tls_server_client_cert(fd, cfg, hk, tr, deadline, cm, cipher, alpn)
            }
        }
    }

    /// Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
    /// path-building work done before any client signature is checked.
    // local
    fn tls_max_client_chain() -> i64 {
        5
    }

    /// Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
    /// chain of colliding CA candidates cannot drive path building at all.
    // local
    fn tls_max_peer_chain() -> i64 {
        16
    }

    /// Authenticate a client Certificate: the chain must validate to a client root for clientAuth, then its
    /// CertificateVerify must sign the transcript through that Certificate with the client context.
    // local
    // !caps: (!io !fs-ro)
    fn tls_server_client_cert(fd: i64, cfg: TLSServerCfg, hk: HashMap<Symbol, String>, tr: String, deadline: i64, cm: TLSHandshake, cipher: i64, alpn: String) -> Option<TLSConnection> {
        let msg = al_at(cm, 0);
        let ders = tls_extract_cert_chain(msg);
        let chain = if (ders.is_none() || (ders.len() > tls_max_client_chain())) {
            None
        } else {
            x509_parse_list(ders, None)
        };
        let trusted = if (!chain.is_none()) {
            x509_validate_client_chain(chain, tlsservercfg_client_roots(cfg), x509_now_seconds())
        } else {
            None
        };
        if (!al_truthy(trusted)) {
            tls_abort(fd)
        } else {
            let tr2 = concat(tr, msg);
            let cv = tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), al_at(cm, 2), al_at(cm, 1), 15, None);
            if (cv.is_none() ||
                (!(al_truthy(tls_verify_cv(al_at(cv, 0), x509certificate_public_key(head(chain)), tr2, true))))) {
                tls_abort(fd)
            } else {
                tls_server_client_fin(fd, hk, tr, concat(tr2, al_at(cv, 0)), deadline, al_at(cv, 2), al_at(cv, 1), None, cipher, alpn, head(ders))
            }
        }
    }

    /// Verify the reassembled client Finished over ftr (the transcript through the client's last message),
    /// then derive application keys from tr (through server Finished).
    // local
    // !caps: !io
    fn tls_server_client_fin(fd: i64, hk: HashMap<Symbol, String>, tr: String, ftr: String, deadline: i64, seq: Word64, buf: String, allow_ccs: bool, cipher: i64, alpn: String, peer: String) -> Option<TLSConnection> {
        let fin = tls_read_hs(fd, deadline, hk.get(sym("c-key")), hk.get(sym("c-iv")), seq, buf, 20, allow_ccs);
        if ((!fin.is_none()) &&
            (al_at(fin, 1) == "") &&
            al_truthy(tls_finished_ok(al_at(fin, 0), hk.get(sym("c-hs")), sha256(ftr)))) {
            tls_app_connection(fd, tls13_derive_app_secrets(hk.get(sym("hs-secret")), sha256(tr), tls_cipher_key_len(cipher)), None, cipher, alpn, peer)
        } else {
            tls_abort(fd)
        }
    }

    /// Whether this side still owes the peer its own KeyUpdate.
    // local
    fn tls_update_owed(c: TLSConnection) -> bool {
        tlsmeta_update_owed(tlsconnection_meta(c))
    }

    /// Copy the state with one direction's traffic secret, key, IV and sequence replaced.
    // local
    fn tls_set_dir(c: TLSConnection, client_dir: bool, secret: String, key: String, iv: String, seq: Word64, owed: bool) -> TLSConnection {
        make_tlsconnection(
            tlsconnection_fd(c),
            tlsconnection_client(c),
            (if al_truthy(client_dir) { key } else { tlsconnection_c_key(c) }),
            (if al_truthy(client_dir) { iv } else { tlsconnection_c_iv(c) }),
            (if al_truthy(client_dir) { tlsconnection_s_key(c) } else { key }),
            (if al_truthy(client_dir) { tlsconnection_s_iv(c) } else { iv }),
            (if al_truthy(client_dir) { seq } else { tlsconnection_c_seq(c) }),
            (if al_truthy(client_dir) { tlsconnection_s_seq(c) } else { seq }),
            (if al_truthy(client_dir) { secret } else { tlsconnection_c_secret(c) }),
            (if al_truthy(client_dir) { tlsconnection_s_secret(c) } else { secret }),
            {
                let m = tlsconnection_meta(c);
                make_tlsmeta(owed, tlsmeta_cipher(m), tlsmeta_alpn(m), tlsmeta_peer_cert(m))
            }
        )
    }

    /// Copy the state with one current direction's record sequence advanced.
    // local
    fn tls_update_seq(c: TLSConnection, client_dir: bool, seq: Word64) -> TLSConnection {
        tls_set_dir(c, client_dir, (if al_truthy(client_dir) { tlsconnection_c_secret(c) } else { tlsconnection_s_secret(c) }), (if al_truthy(client_dir) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) }), (if al_truthy(client_dir) { tlsconnection_c_iv(c) } else { tlsconnection_s_iv(c) }), seq, tls_update_owed(c))
    }

    /// RFC 8446 7.2: replace one direction's traffic secret with its "traffic upd" successor, restart its
    /// sequence at zero, and record whether this side now owes the peer a KeyUpdate.
    // local
    fn tls_rotate(c: TLSConnection, client_dir: bool, owed: bool) -> TLSConnection {
        let next = hkdf_expand_label((if al_truthy(client_dir) { tlsconnection_c_secret(c) } else { tlsconnection_s_secret(c) }), "traffic upd", "", 32);
        tls_set_dir(c, client_dir, next, hkdf_expand_label(next, "key", "", tls_cipher_key_len(tlsmeta_cipher(tlsconnection_meta(c)))), hkdf_expand_label(next, "iv", "", 12), tls_seq_zero(), owed)
    }

    /// This endpoint's write sequence (the client direction for a client).
    // local
    fn tls_write_seq(c: TLSConnection) -> Word64 {
        if al_truthy(tlsconnection_client(c)) {
            tlsconnection_c_seq(c)
        } else {
            tlsconnection_s_seq(c)
        }
    }

    /// Send KeyUpdate under the current write key, then switch this side's sending keys (RFC 8446 4.6.3).
    // local
    // !caps: !io
    fn tls_send_key_update(c: TLSConnection, request: bool) -> Option<TLSConnection> {
        let client = tlsconnection_client(c);
        let seq = tls_write_seq(c);
        if ((!al_truthy(tls_seq_ok(seq))) ||
            (tls_write_enc(tlsconnection_fd(c), (if al_truthy(client) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) }), (if al_truthy(client) { tlsconnection_c_iv(c) } else { tlsconnection_s_iv(c) }), seq, 22, concat(bytes_byte(24), bytes_u24_be(1), bytes_byte((if al_truthy(request) { 1 } else { 0 }))))).is_none()) {
            None
        } else {
            tls_rotate(c, client, None)
        }
    }

    /// Write application records without wrapping or resetting the current key's sequence.
    // local
    // !caps: !io
    fn tls_write_loop(conn: TLSConnection, key: String, iv: String, data: String, off: i64, seq: Word64) -> Option<TLSConnection> {
        if (off >= data.len()) {
            tls_update_seq(conn, tlsconnection_client(conn), seq)
        } else {
            let fd = tlsconnection_fd(conn);
            let end = tls_chunk_end(data, off);
            let wr = tls_write_enc(fd, key, iv, seq, 23, (&data[off..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if wr.is_none() {
                tls_abort(fd)
            } else {
                tls_write_loop(conn, key, iv, data, end, tls_seq_next(seq))
            }
        }
    }

    /// Write application data, first sending any KeyUpdate the peer requested.
    /// Use only the returned state; nil is terminal and already closes the socket.
    // !caps: !io
    pub fn acr_tls_write(conn: TLSConnection, data: String) -> Option<TLSConnection> {
        let c = (if al_truthy(tls_update_owed(conn)) { tls_send_key_update(conn, None) } else { conn });
        if (c.is_none() || (!al_truthy(tls_seq_ok(tls_write_seq(c))))) {
            tls_abort(tlsconnection_fd(conn))
        } else {
            let client = tlsconnection_client(c);
            tls_write_loop(c, (if al_truthy(client) { tlsconnection_c_key(c) } else { tlsconnection_s_key(c) }), (if al_truthy(client) { tlsconnection_c_iv(c) } else { tlsconnection_s_iv(c) }), data, 0, tls_write_seq(c))
        }
    }

    /// Send a TLS 1.3 KeyUpdate and move to the next sending keys; request-peer asks the peer to update too.
    /// Use only the returned state; nil is terminal and already closes the socket.
    // !caps: !io
    pub fn acr_tls_key_update(conn: TLSConnection, request_peer: bool) -> Option<TLSConnection> {
        let c = tls_send_key_update(conn, request_peer);
        if c.is_none() {
            tls_abort(tlsconnection_fd(conn))
        } else {
            c
        }
    }

    /// Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
    // local
    fn tls_ticket_ok(msg: String) -> bool {
        let n = msg.len();
        if (n >= 17) {
            {
                let ticket = al_wrap((13 + al_at(msg, 12)));
                if (al_wrap((ticket + 2)) <= n) {
                    {
                        let size = u16_be_at(msg, ticket);
                        ((size > 0) && (!(tls_ext_at(msg, al_wrap((al_wrap((ticket + 2)) + size)))).is_none()))
                    }
                } else {
                    None
                }
            }
        } else {
            None
        }
    }

    /// Split one post-handshake record into complete messages, holding at most one partial message as
    /// fragments joined once, so reassembly stays linear. Only NewSessionTicket (clients) and 5-byte
    /// KeyUpdate types are accepted, checked as soon as the 4-byte header is known.
    // local
    fn tls_ph_split(body: String, off: i64, pend: Vec<String>, have: i64, want: i64, msgs: Vec<String>, client: bool) -> Option<TLSPostHs> {
        let n = body.len();
        if (off == n) {
            vec![reverse(msgs), pend, have, want]
        } else if (want < 0) {
            let take = if (al_wrap((n - off)) < al_wrap((4 - have))) {
                al_wrap((n - off))
            } else {
                al_wrap((4 - have))
            };
            let hdr = concat(bytes_concat(reverse(pend)), (&body[off..al_wrap((off + take))] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
            if (hdr.len() < 4) {
                vec![reverse(msgs), vec![hdr], hdr.len(), -1]
            } else {
                let typ = al_at(hdr, 0);
                let total = al_wrap((4 + u24_be_at(hdr, 1)));
                if (((typ == 4) && al_truthy(client) && (total <= 131850)) || ((typ == 24) && (total == 5))) {
                    tls_ph_split(body, al_wrap((off + take)), vec![hdr], 4, total, msgs, client)
                } else {
                    None
                }
            }
        } else {
            let take = if (al_wrap((n - off)) < al_wrap((want - have))) {
                al_wrap((n - off))
            } else {
                al_wrap((want - have))
            };
            let pend_2 = cons(
                (&body[off..al_wrap((off + take))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                pend
            );
            let have_2 = al_wrap((have + take));
            if (have_2 < want) {
                vec![reverse(msgs), pend_2, have_2, want]
            } else {
                tls_ph_split(body, al_wrap((off + take)), None, 0, -1, cons(bytes_concat(reverse(pend_2)), msgs), client)
            }
        }
    }

    /// Apply complete post-handshake messages in order. A KeyUpdate must be the last message of its record
    /// with nothing held (it changes keys); it installs the peer's next secret, and update_requested makes
    /// this side owe its own KeyUpdate before its next application data.
    // local
    fn tls_ph_apply(c: TLSConnection, msgs: Vec<String>, aligned: bool) -> Option<TLSConnection> {
        if msgs.is_none() {
            c
        } else {
            let m = head(msgs);
            if (al_at(m, 0) == 4) {
                if al_truthy(tls_ticket_ok(m)) {
                    tls_ph_apply(c, tail(msgs), aligned)
                } else {
                    None
                }
            } else if ((al_at(m, 0) == 24) && al_truthy(aligned) && tail(msgs).is_none() && (al_at(m, 4) <= 1)) {
                tls_rotate(c, (!al_truthy(tlsconnection_client(c))), al_or(tls_update_owed(c), || (al_at(m, 4) == 1)))
            } else {
                None
            }
        }
    }

    /// Consume application records, authenticated warning close_notify, NewSessionTicket and KeyUpdate;
    /// reject invalid alert levels and other alerts. One call shares a single deadline and accepts at most
    /// budget post-handshake records, so ticket or KeyUpdate floods cannot pin it.
    // local
    // !caps: !io
    fn tls_read_loop<R>(conn: TLSConnection, deadline: i64, pend: Vec<String>, have: i64, want: i64, budget: i64) -> Option<(TLSConnection, R)> {
        let client = tlsconnection_client(conn);
        let seq = (if al_truthy(client) { tlsconnection_s_seq(conn) } else { tlsconnection_c_seq(conn) });
        if ((budget <= 0) || (!al_truthy(tls_seq_ok(seq)))) {
            None
        } else {
            let rec = tls_read_record(tlsconnection_fd(conn), deadline);
            let dec = if rec.is_none() {
                None
            } else {
                tls_decrypt_record(rec, (if al_truthy(client) { tlsconnection_s_key(conn) } else { tlsconnection_c_key(conn) }), (if al_truthy(client) { tlsconnection_s_iv(conn) } else { tlsconnection_c_iv(conn) }), seq)
            };
            if dec.is_none() {
                None
            } else {
                let ct = head(dec);
                let body = tail(dec);
                let next = tls_update_seq(conn, (!al_truthy(client)), tls_seq_next(seq));
                if (ct == 22) {
                    let sp = tls_ph_split(body, 0, pend, have, want, None, client);
                    if sp.is_none() {
                        None
                    } else {
                        let c2 = tls_ph_apply(next, al_at(sp, 0), (al_at(sp, 2) == 0));
                        if c2.is_none() {
                            None
                        } else {
                            tls_read_loop(c2, deadline, al_at(sp, 1), al_at(sp, 2), al_at(sp, 3), al_wrap((budget - 1)))
                        }
                    }
                } else if (!(have == 0)) {
                    None
                } else if ((ct == 23) ||
                    ((ct == 21) && (body.len() == 2) && (al_at(body, 0) == 1) && (al_at(body, 1) == 0))) {
                    cons(next, (if (ct == 23) { body } else { sym("eof") }))
                } else {
                    None
                }
            }
        }
    }

    /// Coalesced and fragmented NewSessionTicket/KeyUpdate records reassemble; a KeyUpdate that is not last in
    /// its record, an unknown request value, a server-bound ticket or an unexpected type are all rejected.
    // local
    fn tls_post_hs_self_check() -> bool {
        let sec = zero_bytes(32);
        let iv = zero_bytes(12);
        let conn = make_tlsconnection(
            -1,
            true,
            sec,
            iv,
            sec,
            iv,
            tls_seq_zero(),
            make_word64(0, 7),
            sec,
            sec,
            make_tlsmeta(None, 4867, "", "")
        );
        let ku = concat(bytes_byte(24), bytes_u24_be(1), bytes_byte(1));
        let nst = concat(bytes_byte(4), bytes_u24_be(15), bytes_u32_be(3600), bytes_u32_be(0), bytes_byte(1), "a", bytes_u16_be(1), "b", bytes_u16_be(0));
        let both = tls_ph_split(concat(nst, ku), 0, None, 0, -1, None, true);
        let rot = (if both.is_none() { None } else { tls_ph_apply(conn, al_at(both, 0), (al_at(both, 2) == 0)) });
        let half = tls_ph_split((&ku[0..2] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, None, 0, -1, None, true);
        let rest = if half.is_none() {
            None
        } else {
            tls_ph_split((&ku[2..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, al_at(half, 1), al_at(half, 2), al_at(half, 3), None, true)
        };
        let late = tls_ph_split(concat(ku, nst), 0, None, 0, -1, None, true);
        if (!rot.is_none()) {
            if al_truthy(tls_update_owed(rot)) {
                (
                    (tlsconnection_s_secret(rot) == hkdf_expand_label(sec, "traffic upd", "", 32)) &&
                    (
                        (word64_be(tlsconnection_s_seq(rot)) == word64_be(tls_seq_zero())) &&
                        (
                            (tlsconnection_c_secret(rot) == sec) &&
                            (
                                (!half.is_none()) &&
                                (
                                    (al_at(half, 0)).is_none() &&
                                    (
                                        (al_at(half, 2) == 2) &&
                                        (
                                            (!rest.is_none()) &&
                                            (
                                                ((al_at(rest, 0)).len() == 1) &&
                                                (
                                                    (al_at(rest, 2) == 0) &&
                                                    (
                                                        (!late.is_none()) &&
                                                        (
                                                            (tls_ph_apply(conn, al_at(late, 0), true)).is_none() &&
                                                            (
                                                                (tls_ph_apply(conn, vec![concat(bytes_byte(24), bytes_u24_be(1), bytes_byte(2))], true)).is_none() &&
                                                                (
                                                                    (tls_ph_split(nst, 0, None, 0, -1, None, None)).is_none() &&
                                                                    (
                                                                        (tls_ph_split(concat(bytes_byte(13), bytes_u24_be(1), bytes_byte(0)), 0, None, 0, -1, None, true)).is_none() &&
                                                                        (tls_ph_split(concat(bytes_byte(24), bytes_u24_be(2), bytes_u16_be(0)), 0, None, 0, -1, None, true)).is_none()
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Read application data or authenticated close_notify ('eof), handling KeyUpdate and tickets.
    /// timeout-ms bounds the whole call. nil is terminal, including timeout; the caller must close the socket.
    // !caps: !io
    pub fn acr_tls_read<R>(conn: TLSConnection, timeout_ms: i64) -> Option<(TLSConnection, R)> {
        tls_read_loop(conn, tls_deadline(timeout_ms), None, 0, -1, 32)
    }

    /// Send close_notify when the write sequence is still usable, then release the socket once.
    // !caps: !io
    pub fn acr_tls_close(conn: TLSConnection) -> bool {
        let fd = tlsconnection_fd(conn);
        let client = tlsconnection_client(conn);
        tls_write_enc(fd, (if al_truthy(client) { tlsconnection_c_key(conn) } else { tlsconnection_s_key(conn) }), (if al_truthy(client) { tlsconnection_c_iv(conn) } else { tlsconnection_s_iv(conn) }), tls_write_seq(conn), 21, bytes_u16_be(256));
        acr_tcp_close(fd)
    }

    /// Negotiated cipher suite code: 4865 (TLS_AES_128_GCM_SHA256) or 4867 (TLS_CHACHA20_POLY1305_SHA256).
    pub fn acr_tls_cipher(conn: TLSConnection) -> i64 {
        tlsmeta_cipher(tlsconnection_meta(conn))
    }

    /// Negotiated ALPN protocol, or "" when none was agreed.
    pub fn acr_tls_alpn(conn: TLSConnection) -> String {
        tlsmeta_alpn(tlsconnection_meta(conn))
    }

    /// Whether this endpoint owes the peer a TLS 1.3 KeyUpdate response.
    pub fn acr_tls_update_owed(conn: TLSConnection) -> bool {
        tlsmeta_update_owed(tlsconnection_meta(conn))
    }

    /// DER leaf certificate the peer authenticated with: the server certificate on a client connection, the
    /// verified client certificate on an mTLS server connection, or "" when the peer sent none.
    pub fn acr_tls_peer_cert(conn: TLSConnection) -> String {
        tlsmeta_peer_cert(tlsconnection_meta(conn))
    }

    /// Bytes allowed before the blank line ending an HTTP header block (the lib/acr_http.aln default).
    // local
    fn https_max_header() -> i64 {
        65536
    }

    /// Empty mailbox marker for an HTTPS worker actor monitored by https-reaper.
    #[derive(Debug, Clone, PartialEq)]
    pub enum HttpsWorkerMsg {
        HttpsWorkerUnused,
    }

    /// Reaper commands for the legacy HTTPS accept loop: 'stop, (list 'accept fd), or (list 'closed worker-pid).
    pub type TlsHttpsReaperMsg = AlienVal<(Symbol, Vec<AlienVal<(Symbol, i64, Pid<HttpsWorkerMsg>)>>)>;

    /// Serve one accepted socket, then tell the reaper it finished normally; a crash leaves that to the reaper.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn https_conn_actor<R>(fd: i64, cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, reaper: Pid<TlsHttpsReaperMsg>) -> bool {
        acr_https_handle_conn(fd, cert_der, priv_seed, handler);
        {
            let me: Pid<HttpsWorkerMsg> = self_();
            send(reaper, cons(sym("closed"), cons(me, None)));
        }
        true
    }

    /// Spawn and monitor one worker per accepted socket, closing the socket of any worker that crashes or is
    /// killed (a stale handle close is a no-op), so handler failures never leak descriptors or hang clients.
    /// After 'stop it exits once every worker has finished.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn https_reaper<R>(cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, active: HashMap<Pid<HttpsWorkerMsg>, i64>, stopping: bool) -> bool {
        if (al_truthy(stopping) && (active.len() == 0)) {
            true
        } else {
            let msg = recv();
            if (pairp(msg) && al_eq(head(msg), sym("accept"))) {
                let fd = nth(1, msg);
                let me: Pid<TlsHttpsReaperMsg> = self_();
                let w: Pid<HttpsWorkerMsg> = spawn(
                    (|| {
                        https_conn_actor(fd, cert_der, priv_seed, handler, me)
                    }),
                    None
                );
                monitor(w);
                https_reaper(cert_der, priv_seed, handler, map_put(active, w, fd), stopping)
            } else if (pairp(msg) &&
                (al_eq(head(msg), sym("closed")) || al_eq(head(msg), sym("down"))) &&
                active.contains_key(nth(1, msg))) {
                if al_eq(head(msg), sym("down")) {
                    acr_tcp_close(active.get(nth(1, msg)));
                }
                https_reaper(cert_der, priv_seed, handler, map_del(active, nth(1, msg)), stopping)
            } else if al_eq(msg, sym("stop")) {
                https_reaper(cert_der, priv_seed, handler, active, true)
            } else {
                https_reaper(cert_der, priv_seed, handler, active, stopping)
            }
        }
    }

    /// Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
    /// still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
    /// silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
    // local
    // !caps: (!io !actors)
    fn acr_https_accept_loop(lfd: i64, reaper: Pid<TlsHttpsReaperMsg>) -> bool {
        let fd = acr_tcp_accept(lfd, -1);
        if (!fd.is_none()) {
            send(reaper, cons(sym("accept"), cons(fd, None)));
            acr_https_accept_loop(lfd, reaper)
        } else if (acr_tcp_read(lfd, 0, 0)).is_none() {
            send(reaper, sym("stop"));
            true
        } else {
            {
                let __xar_msg = recv_timeout(20); // recv-match
                match __xar_msg {
                    None => {
                        None;
                    }
                    Some(__xar_m) => {
                                        }
                }
            }
            acr_https_accept_loop(lfd, reaper)
        }
    }

    /// Start HTTPS with a handler receiving :method, :path, :query and :body strings.
    /// The returned listener handle supplies the bound port and supports stop.
    // !caps: (!io !fs-ro !actors !e)
    pub fn acr_https_start<R>(port: i64, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, cert_der: String, priv_seed: String) -> HashMap<Symbol, i64> {
        let lr = acr_tcp_listen(port);
        if lr.is_none() {
            panic!("{}", "acr-https-start: cannot listen");
        } else {
            let lfd = head(lr);
            let actual_port = tail(lr);
            let parent = self_();
            let reaper = spawn(
                (|| {
                    https_reaper(cert_der, priv_seed, handler, HashMap::new(), None)
                }),
                None
            );
            let srv_pid = spawn(
                (|| {
                    send(parent, vec![sym("ready"), actual_port]);
                    acr_https_accept_loop(lfd, reaper)
                }),
                None
            );
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    panic!("{}", "acr-https-start timeout");
                }
                Some(__xar_m) => {
                    if (is_pair(__xar_m) && (head(__xar_m) == sym("ready")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) {
                        let p = head(tail(__xar_m));
                        HashMap::from([(sym("lfd"), lfd), (sym("port"), p)])
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Get HTTPS server port.
    pub fn acr_https_port(handle: HashMap<Symbol, i64>) -> i64 {
        handle.get(sym("port"))
    }

    /// Stop HTTPS server: closing the listener wakes the accept loop, which then retires the reaper.
    // !caps: (!io !actors)
    pub fn acr_https_stop(handle: HashMap<Symbol, i64>) -> bool {
        acr_tcp_close(handle.get(sym("lfd")));
        true
    }

    /// Incremental HTTP message reader: reversed chunks, byte count, last three bytes, header end (-1 until
    /// seen) and message length (-1 unknown, -2 without Content-Length, else header end plus Content-Length).
    pub struct HttpAcc {
        pub chunks: Vec<String>,
        pub total: i64,
        pub tail: String,
        pub body_start: i64,
        pub want: i64,
    }

    pub fn make_httpacc(chunks: Vec<String>, total: i64, tail: String, body_start: i64, want: i64) -> HttpAcc {
        HttpAcc { chunks, total, tail, body_start, want }
    }

    /// An empty reader.
    // local
    fn http_acc_new() -> HttpAcc {
        make_httpacc(None, 0, "", -1, -1)
    }

    /// Offset just past the first CRLFCRLF that ends in data appended at stream offset base, or -1.
    /// Only the three bytes before data need rescanning, so every byte is searched a bounded number of times.
    // local
    fn http_acc_find_end(tail_2: String, data: String, base: i64) -> i64 {
        let j = string_find(
            concat(tail_2, (&data[0..(if (data.len() < 3) { data.len() } else { 3 })] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
            "\r\n\r\n",
            0
        );
        if (j >= 0) {
            al_wrap((al_wrap((base - tail_2.len())) + al_wrap((j + 4))))
        } else {
            let k = string_find(data, "\r\n\r\n", 0);
            if (k < 0) {
                -1
            } else {
                al_wrap((base + al_wrap((k + 4))))
            }
        }
    }

    /// The last three stream bytes after appending data.
    // local
    fn http_acc_tail(tail_2: String, data: String) -> String {
        if (data.len() >= 3) {
            (&data[al_wrap((data.len() - 3))..data.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            let j = concat(tail_2, data);
            (&j[(if (j.len() > 3) { al_wrap((j.len() - 3)) } else { 0 })..j.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Join the received chunks once.
    // local
    fn http_acc_bytes(a: HttpAcc) -> String {
        bytes_concat(reverse(httpacc_chunks(a)))
    }

    /// Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
    /// An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
    /// rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
    /// Transfer-Encoding.
    // local
    fn http_acc_push(a: HttpAcc, data: String, max_len: i64) -> Option<HttpAcc> {
        if (data.len() == 0) {
            a
        } else {
            let base = httpacc_total(a);
            let total = al_wrap((base + data.len()));
            let chunks = cons(data, httpacc_chunks(a));
            if (total > max_len) {
                None
            } else if (httpacc_body_start(a) >= 0) {
                make_httpacc(chunks, total, "", httpacc_body_start(a), httpacc_want(a))
            } else {
                let bs = http_acc_find_end(httpacc_tail(a), data, base);
                if (bs < 0) {
                    if (total > https_max_header()) {
                        None
                    } else {
                        make_httpacc(chunks, total, http_acc_tail(httpacc_tail(a), data), -1, -1)
                    }
                } else if (bs > https_max_header()) {
                    None
                } else {
                    let buf = bytes_concat(reverse(chunks));
                    let cl = parse_http_content_length(buf, 0, bs, -2);
                    if (cl == -1) {
                        None
                    } else if (cl == -2) {
                        make_httpacc(vec![buf], total, "", bs, -2)
                    } else if (al_wrap((bs + cl)) > max_len) {
                        None
                    } else {
                        make_httpacc(vec![buf], total, "", bs, al_wrap((bs + cl)))
                    }
                }
            }
        }
    }

    /// Read one complete HTTP request over TLS before dispatch, under one deadline for the whole request.
    /// Without Content-Length the request ends at its header block. At most rem-empty consecutive zero-length
    /// Application Data records are tolerated, so an empty-record peer fails fast.
    // local
    // !caps: !io
    fn acr_https_read_req_loop(conn: TLSConnection, deadline: i64, acc: HttpAcc, max_len: i64, rem_empty: i64) -> Option<(TLSConnection, String)> {
        if (httpacc_want(acc) == -2) {
            cons(conn, http_acc_bytes(acc))
        } else if ((httpacc_want(acc) >= 0) && (httpacc_total(acc) >= httpacc_want(acc))) {
            cons(
                conn,
                (&http_acc_bytes(acc)[0..httpacc_want(acc)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else {
            let rd = acr_tls_read(conn, tls_ms_left(deadline));
            if (rd.is_none() || al_eq(tail(rd), sym("eof"))) {
                None
            } else if (tail(rd).len() == 0) {
                if (rem_empty <= 0) {
                    None
                } else {
                    acr_https_read_req_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
                }
            } else {
                let next = http_acc_push(acc, tail(rd), max_len);
                if next.is_none() {
                    None
                } else {
                    acr_https_read_req_loop(head(rd), deadline, next, max_len, 16)
                }
            }
        }
    }

    /// Handle one HTTPS connection: a 10 s handshake and 30 s request budget, then one response.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn acr_https_handle_conn<R>(fd: i64, cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>) -> bool {
        let conn = tls_server_hs(fd, tls_server_cfg(cert_der, priv_seed), tls_deadline(10000));
        if conn.is_none() {
            None
        } else {
            let rd = acr_https_read_req_loop(conn, tls_deadline(30000), http_acc_new(), 4194304, 16);
            if rd.is_none() {
                acr_tcp_close(tlsconnection_fd(conn))
            } else {
                let conn2 = head(rd);
                let resp_wire = build_http_resp(call_http_handler(handler, tail(rd)));
                let conn3 = acr_tls_write(conn2, resp_wire);
                if conn3.is_none() {
                    None
                } else {
                    acr_tls_close(conn3)
                }
            }
        }
    }

    /// Dispatch a simple HTTP/1.1 request as a string-valued map; headers are not exposed by this profile.
    // local
    // !caps: !e
    fn call_http_handler<R>(handler: impl Fn(HashMap<Symbol, String>) -> HashMap<Symbol, R>, data: String) -> HashMap<Symbol, R> {
        let nl = string_find(data, "\r\n", 0);
        let line = if (nl < 0) {
            ""
        } else {
            (&data[0..nl] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        let sp1 = bytes_find_byte(line, 0, 32);
        let sp2 = (if (sp1 < 0) { -1 } else { bytes_find_byte(line, al_wrap((sp1 + 1)), 32) });
        let method = if (sp1 < 0) {
            ""
        } else {
            (&line[0..sp1] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        let fpath = if (sp2 < 0) {
            ""
        } else {
            (&line[al_wrap((sp1 + 1))..sp2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        let qpos = bytes_find_byte(fpath, 0, 63);
        let path = if (qpos < 0) {
            fpath
        } else {
            (&fpath[0..qpos] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        let query = if (qpos < 0) {
            ""
        } else {
            (&fpath[al_wrap((qpos + 1))..fpath.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        let start = find_http_body_start(data, 0);
        let body = if (start < 0) {
            ""
        } else {
            (&data[start..data.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        handler(HashMap::from([
            (sym(":method"), method),
            (sym(":path"), path),
            (sym(":query"), query),
            (sym(":body"), body)
        ]))
    }

    /// Accept a header field value only if it is field-vchar, SP or HTAB throughout (RFC 9110 5.5): no CR or LF.
    // local
    fn http_value_ok(s: String, i: i64) -> bool {
        if (i >= s.len()) {
            true
        } else {
            {
                let c = al_at(s, i);
                if ((c == 9) || ((c >= 32) && (!(c == 127)))) {
                    http_value_ok(s, al_wrap((i + 1)))
                } else {
                    None
                }
            }
        }
    }

    /// True when s[i..) is all ASCII digits.
    // local
    fn http_digits_ok(s: String, i: i64) -> bool {
        if (i >= s.len()) {
            true
        } else {
            if (al_at(s, i) >= 48) {
                (if (al_at(s, i) <= 57) { http_digits_ok(s, al_wrap((i + 1))) } else { None })
            } else {
                None
            }
        }
    }

    /// Standard reason phrases for common codes; other valid codes get a neutral phrase.
    // local
    fn http_reason(code: i64) -> String {
        if (code == 200) {
            "OK"
        } else if (code == 201) {
            "Created"
        } else if (code == 204) {
            "No Content"
        } else if (code == 301) {
            "Moved Permanently"
        } else if (code == 302) {
            "Found"
        } else if (code == 304) {
            "Not Modified"
        } else if (code == 400) {
            "Bad Request"
        } else if (code == 401) {
            "Unauthorized"
        } else if (code == 403) {
            "Forbidden"
        } else if (code == 404) {
            "Not Found"
        } else if (code == 405) {
            "Method Not Allowed"
        } else if (code == 413) {
            "Content Too Large"
        } else if (code == 500) {
            "Internal Server Error"
        } else if (code == 503) {
            "Service Unavailable"
        } else {
            "Status"
        }
    }

    /// Serialize a validated status line, Content-Type, exact Content-Length and body.
    // local
    fn http_resp_wire(code: i64, ct: String, body: String) -> String {
        concat("HTTP/1.1 ", number_to_string(code), " ", http_reason(code), "\r\n", "Content-Type: ", ct, "\r\n", "Content-Length: ", number_to_string(body.len()), "\r\n", "Connection: close\r\n\r\n", body)
    }

    /// Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string), a Content-Type
    /// that is not one header field value, or a non-string body becomes a 500, so handler output that echoes
    /// request data can never split the response or inject headers.
    // local
    fn build_http_resp<V>(resp: HashMap<Symbol, V>) -> String {
        let status = (if resp.contains_key(sym(":status")) { resp.get(sym(":status")) } else { 200 });
        let body = (if resp.contains_key(sym(":body")) { resp.get(sym(":body")) } else { "" });
        let ct = if resp.contains_key(sym(":content-type")) {
            resp.get(sym(":content-type"))
        } else {
            "text/plain"
        };
        let code = (if (numberp(status) && (status >= 100) && (status <= 999)) { (status as i64) } else { (if (stringp(status) &&
            (status.len() == 3) &&
            al_truthy(http_digits_ok(status, 0)) &&
            (!(al_at(status, 0) == 48))) { (status as i64) } else { -1 }) });
        if ((code > 0) &&
            stringp(body) &&
            stringp(ct) &&
            (ct.len() > 0) &&
            al_truthy(http_value_ok(ct, 0))) {
            http_resp_wire(code, ct, body)
        } else {
            http_resp_wire(500, "text/plain", "Internal Server Error")
        }
    }

    /// Make HTTPS GET request (unpinned).
    // !caps: (!io !fs-ro)
    pub fn acr_https_get(host: String, port: i64, path: String) -> Option<String> {
        acr_https_request(host, port, "GET", path, "", 10000)
    }

    /// Make HTTPS GET request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
    // !caps: (!io !fs-ro)
    pub fn acr_https_get_pinned(host: String, port: i64, path: String, expected_pub: String) -> Option<String> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            acr_https_request_impl(host, port, "GET", path, "", expected_pub, 10000)
        }
    }

    /// Make a CA-verified HTTPS GET request using host as both HTTP authority and SNI identity.
    // !caps: (!io !fs-ro)
    pub fn acr_https_get_ca(host: String, port: i64, path: String, ca_pem_or_path: String) -> Option<String> {
        acr_https_request_ca(host, port, host, "GET", path, "", ca_pem_or_path, 10000)
    }

    /// Find the offset after the HTTP header terminator, or -1 when incomplete.
    // local
    fn find_http_body_start(resp: String, i: i64) -> i64 {
        let end = string_find(resp, "\r\n\r\n", i);
        if (end < 0) {
            -1
        } else {
            al_wrap((end + 4))
        }
    }

    /// Accept only trailing spaces/tabs after the decimal header value.
    // local
    fn http_ows_only(s: String, i: i64, end: i64) -> bool {
        if (i == end) {
            true
        } else {
            {
                let c = al_at(s, i);
                (if ((c == 32) || (c == 9)) { http_ows_only(s, al_wrap((i + 1)), end) } else { None })
            }
        }
    }

    /// Parse a bounded decimal Content-Length with optional whitespace on either side.
    // local
    fn parse_cl_digits(s: String, i: i64, end: i64, acc: i64, seen: bool) -> i64 {
        if (i >= end) {
            if al_truthy(seen) {
                acc
            } else {
                -1
            }
        } else {
            let c = al_at(s, i);
            if ((c >= 48) && (c <= 57)) {
                if (acc > 419430) {
                    -1
                } else {
                    let v = al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48))));
                    if (v > 4194304) {
                        -1
                    } else {
                        parse_cl_digits(s, al_wrap((i + 1)), end, v, true)
                    }
                }
            } else if ((c == 32) || (c == 9)) {
                if al_truthy(seen) {
                    if al_truthy(http_ows_only(s, al_wrap((i + 1)), end)) {
                        acc
                    } else {
                        -1
                    }
                } else {
                    parse_cl_digits(s, al_wrap((i + 1)), end, acc, None)
                }
            } else {
                -1
            }
        }
    }

    /// Case-insensitive prefix check for "content-length:" at s[i..end).
    // local
    fn is_cl_header_at(s: String, i: i64, end: i64, pat: String, j: i64) -> bool {
        if (j >= pat.len()) {
            true
        } else if (al_wrap((i + j)) >= end) {
            None
        } else {
            let c = al_at(s, al_wrap((i + j)));
            let lc = (if ((c >= 65) && (c <= 90)) { al_wrap((c + 32)) } else { c });
            if (lc == al_at(pat, j)) {
                is_cl_header_at(s, i, end, pat, al_wrap((j + 1)))
            } else {
                None
            }
        }
    }

    /// Scan ALL HTTP headers for Content-Length / Transfer-Encoding conflicts.
    /// Returns -2 if absent, -1 if malformed/duplicate Content-Length/Transfer-Encoding present, >=0 exact value.
    // local
    fn parse_http_content_length(hdrs: String, i: i64, end: i64, found: i64) -> i64 {
        if (i >= end) {
            found
        } else {
            let nl0 = bytes_find_byte(hdrs, i, 10);
            let next_i = (if ((nl0 < 0) || (nl0 >= end)) { end } else { al_wrap((nl0 + 1)) });
            if al_truthy(is_cl_header_at(hdrs, i, end, "transfer-encoding:", 0)) {
                -1
            } else if al_truthy(is_cl_header_at(hdrs, i, end, "content-length:", 0)) {
                if (!(found == -2)) {
                    -1
                } else {
                    let v = if ((nl0 < al_wrap((i + 16))) || (!(al_at(hdrs, al_wrap((nl0 - 1))) == 13))) {
                        -1
                    } else {
                        parse_cl_digits(hdrs, al_wrap((i + 15)), al_wrap((nl0 - 1)), 0, None)
                    };
                    if (v < 0) {
                        -1
                    } else {
                        parse_http_content_length(hdrs, next_i, end, v)
                    }
                }
            } else {
                parse_http_content_length(hdrs, next_i, end, found)
            }
        }
    }

    /// Return t if every byte of s[i..n) is printable non-whitespace ASCII (safe for HTTP request line/Host).
    // local
    fn https_wire_atom_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if al_truthy({
            let b = al_at(s, i);
            ((b <= 32) || (b == 127))
        }) {
            None
        } else {
            https_wire_atom_loop(s, al_wrap((i + 1)), n)
        }
    }

    /// Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes.
    // local
    fn https_wire_atom_p(s: String) -> bool {
        (if (s.len() > 0) { https_wire_atom_loop(s, 0, s.len()) } else { None })
    }

    /// Read the HTTPS response until its Content-Length is satisfied or close_notify arrives, with the same
    /// linear-time reader, one deadline and the same consecutive zero-length record bound as the server.
    // local
    // !caps: !io
    fn acr_https_read_loop(conn: TLSConnection, deadline: i64, acc: HttpAcc, max_len: i64, rem_empty: i64) -> Option<(TLSConnection, String)> {
        if ((httpacc_want(acc) >= 0) && (httpacc_total(acc) >= httpacc_want(acc))) {
            cons(conn, http_acc_bytes(acc))
        } else {
            let rd = acr_tls_read(conn, tls_ms_left(deadline));
            if rd.is_none() {
                None
            } else if al_eq(tail(rd), sym("eof")) {
                cons(head(rd), http_acc_bytes(acc))
            } else if (tail(rd).len() == 0) {
                if (rem_empty <= 0) {
                    None
                } else {
                    acr_https_read_loop(head(rd), deadline, acc, max_len, al_wrap((rem_empty - 1)))
                }
            } else {
                let next = http_acc_push(acc, tail(rd), max_len);
                if next.is_none() {
                    None
                } else {
                    acr_https_read_loop(head(rd), deadline, next, max_len, 16)
                }
            }
        }
    }

    /// A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
    /// empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
    /// request or response line.
    // local
    fn https_self_check() -> bool {
        let a1 = http_acc_push(http_acc_new(), "GET / HTTP/1.1\r\nContent-Length: 3\r", 4194304);
        let a2 = (if a1.is_none() { None } else { http_acc_push(a1, "\n\r", 4194304) });
        let a3 = (if a2.is_none() { None } else { http_acc_push(a2, "\nab", 4194304) });
        let a4 = (if a3.is_none() { None } else { http_acc_push(a3, "c", 4194304) });
        let a5 = (if a4.is_none() { None } else { http_acc_push(a4, "", 4194304) });
        let bad_ct = build_http_resp(HashMap::from([
            (sym(":status"), "200"),
            (sym(":content-type"), "text/html\r\nSet-Cookie: a=b"),
            (sym(":body"), "x")
        ]));
        let ok = build_http_resp(HashMap::from([(sym(":status"), "404"), (sym(":body"), "none")]));
        if (!a2.is_none()) {
            if (httpacc_body_start(a2) < 0) {
                if (!a3.is_none()) {
                    if (httpacc_body_start(a3) == 37) {
                        if (httpacc_want(a3) == 40) {
                            if (httpacc_total(a3) == 39) {
                                if (!a4.is_none()) {
                                    if ((&http_acc_bytes(a4)[0..40] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "GET / HTTP/1.1\r\nContent-Length: 3\r\n\r\nabc") {
                                        if (!a5.is_none()) {
                                            if (httpacc_total(a5) == 40) {
                                                if (httpacc_chunks(a5).len() == httpacc_chunks(a4).len()) {
                                                    if (http_acc_push(http_acc_new(), zero_bytes(65537), 4194304)).is_none() {
                                                        if (http_acc_push(http_acc_new(), "POST / HTTP/1.1\r\nContent-Length: 2305843009213693957\r\n\r\n", 4194304)).is_none() {
                                                            if (http_acc_push(http_acc_new(), "POST / HTTP/1.1\r\nTransfer-Encoding: chunked\r\n\r\n", 4194304)).is_none() {
                                                                if (string_find(bad_ct, "HTTP/1.1 500 ", 0) == 0) {
                                                                    if (string_find(bad_ct, "Set-Cookie", 0) < 0) {
                                                                        if (string_find(ok, "HTTP/1.1 404 Not Found\r\n", 0) == 0) {
                                                                            if (string_find(
                                                                                    build_http_resp(HashMap::from([(sym(":status"), "2x0"), (sym(":body"), "")])),
                                                                                    "HTTP/1.1 500 ",
                                                                                    0
                                                                                ) == 0) {
                                                                                if al_truthy(https_wire_atom_p("/ok?x=1")) {
                                                                                    ((!(al_truthy(https_wire_atom_p("/a\r\nX: y")))) && (!(al_truthy(https_wire_atom_p("GE T")))))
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

    /// Internal HTTPS request implementation with optional Ed25519 pubkey pinning. timeout-ms bounds the
    /// whole exchange. Rejects CR/LF/whitespace/control bytes in method, path, or host before connecting.
    // local
    // !caps: (!io !fs-ro)
    fn acr_https_request_impl(host: String, port: i64, method: String, path: String, body: String, pin_pub: String, timeout_ms: i64) -> Option<String> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (!(al_truthy(https_wire_atom_p(host)) &&
            al_truthy(https_wire_atom_p(method)) &&
            al_truthy(https_wire_atom_p(req_path)))) {
            None
        } else {
            let deadline = tls_deadline(timeout_ms);
            let conn = if (pin_pub.len() > 0) {
                acr_tls_connect_pinned(host, port, pin_pub, timeout_ms)
            } else {
                acr_tls_connect(host, port, timeout_ms)
            };
            acr_https_request_connection(conn, host, method, req_path, body, deadline)
        }
    }

    /// Send one HTTP/1.1 request over an already authenticated TLS connection, reading the response before deadline.
    // local
    // !caps: !io
    fn acr_https_request_connection(conn: Option<TLSConnection>, host: String, method: String, path: String, body: String, deadline: i64) -> Option<String> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (conn.is_none() ||
            (!(al_truthy(https_wire_atom_p(host)) &&
                al_truthy(https_wire_atom_p(method)) &&
                al_truthy(https_wire_atom_p(req_path))))) {
            if conn.is_none() {
                None
            } else {
                let _ = acr_tcp_close(tlsconnection_fd(conn));
                None
            }
        } else {
            let req = concat(method, " ", req_path, " HTTP/1.1\r\n", "Host: ", host, "\r\n", "Content-Length: ", number_to_string(body.len()), "\r\n", "Connection: close\r\n\r\n", body);
            let conn2 = acr_tls_write(conn, req);
            if conn2.is_none() {
                None
            } else {
                let rd_result = acr_https_read_loop(conn2, deadline, http_acc_new(), 4194304, 16);
                if rd_result.is_none() {
                    let _ = acr_tcp_close(tlsconnection_fd(conn2));
                    None
                } else {
                    let conn3 = head(rd_result);
                    let resp = tail(rd_result);
                    acr_tls_close(conn3);
                    let bs = find_http_body_start(resp, 0);
                    if (bs < 0) {
                        None
                    } else {
                        let cl = parse_http_content_length(resp, 0, bs, -2);
                        let got_body = (&resp[bs..resp.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                        if (cl == -1) {
                            None
                        } else if ((cl >= 0) && (!(got_body.len() == cl))) {
                            None
                        } else {
                            got_body
                        }
                    }
                }
            }
        }
    }

    /// Make HTTPS request (unpinned). Returns verified response body or nil.
    // !caps: (!io !fs-ro)
    pub fn acr_https_request(host: String, port: i64, method: String, path: String, body: String, timeout_ms: i64) -> Option<String> {
        acr_https_request_impl(host, port, method, path, body, "", timeout_ms)
    }

    /// Make HTTPS request pinned to an expected 32-byte Ed25519 server public key (rejects non-32B pins).
    // !caps: (!io !fs-ro)
    pub fn acr_https_request_pinned(host: String, port: i64, method: String, path: String, body: String, expected_pub: String, timeout_ms: i64) -> Option<String> {
        if (!(expected_pub.len() == 32)) {
            None
        } else {
            acr_https_request_impl(host, port, method, path, body, expected_pub, timeout_ms)
        }
    }

    /// Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110.
    // local
    fn https_host_header(sni: String) -> String {
        if ((bytes_find_byte(sni, 0, 58) >= 0) &&
            (!((sni.len() >= 2) && (al_at(sni, 0) == 91) && (al_at(sni, al_wrap((sni.len() - 1))) == 93)))) {
            concat("[", sni, "]")
        } else {
            sni
        }
    }

    /// Make a CA-verified HTTPS request with an explicit SNI/hostname identity; timeout-ms bounds the whole exchange.
    /// Rejects control/whitespace/empty sni, host, method, or path and empty CA bundles before connecting.
    // !caps: (!io !fs-ro)
    pub fn acr_https_request_ca(host: String, port: i64, sni: String, method: String, path: String, body: String, ca_pem_or_path: String, timeout_ms: i64) -> Option<String> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (!(al_truthy(https_wire_atom_p(host)) &&
            al_truthy(https_wire_atom_p(sni)) &&
            al_truthy(https_wire_atom_p(method)) &&
            al_truthy(https_wire_atom_p(req_path)))) {
            None
        } else {
            let deadline = tls_deadline(timeout_ms);
            let pem = x509_load_ca_argument(ca_pem_or_path);
            acr_https_request_connection(tls_connect_impl(host, port, tls_client_cfg(sni, "", pem, true), timeout_ms), https_host_header(sni), method, req_path, body, deadline)
        }
    }

}

