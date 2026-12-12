// [Alien pure view (rust) | 119 fns, 4 structs | 11 effectful]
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_tls_msg {
    // export: number-to-string, tlsrecord, tlsmeta, make-tlsmeta, tlsmeta-update-owed, tlsmeta-cipher, tlsmeta-alpn, tlsmeta-peer-cert, tlsclientcfg, make-tlsclientcfg, tlsclientcfg-sni, tlsclientcfg-pin, tlsclientcfg-ca-pem, tlsclientcfg-require-ca, tlsclientcfg-ciphers, tlsclientcfg-alpn, tlsclientcfg-cert-chain, tlsclientcfg-key, tlsclientcfg-key-kind, tlsclientcfg-groups, tlsclientcfg-insecure, tlsclientcfg-with-insecure, tlshello, tlshandshake, tls-header, tls-plain-record, tls-write-record, tls-seq-ok, tls-seq-next, tls-seq-zero, tls-nonce, tls-deadline, tls-ms-left, tls-record-header-ok, tls-read-record, tls-strip-inner, tls-dummy-ccs, tls-hs-type-ok, tls-chunk-end, tls-abort, tls-alpn-csv-ok, tls-alpn-csv, tls-alpn-wire, tls-alpn-parse, tls-alpn-select, tls-build-client-hello, tls-build-server-hello, tls-build-server-hello-psk, tls-ext-at, tls-id-offered, i64-member, tls-parse-client-hello, tls-ch-psk-info, tls-key-scheme, tls-hrr-random, tls-build-hrr, tls-parse-server-hello, tls-parse-server-hello-psk, be-words, tls-negotiation-self-check, tls-cert-msg-self-check, tls-build-ee, tls-build-cert, tls-build-cert-request, tls-build-finished, tls-ee-cache, tls-ee-cache-get, tls-client-cfg, tls-opt-ms, tls-client-suites, tls-server-suite, tls-client-identity, tls-cv-context, tls-ee-alpn, tls-parse-cert-request, tls-finished-ok, tls-opt-flag, tls-empty-cert-msg, tls-max-client-chain, tls-max-peer-chain, tls-ticket-ok, tls-ph-split, httpsworkermsg, tlshttpsreapermsg, acr-https-accept-loop, httpacc, httpacc-total, httpacc-want, http-acc-new, http-acc-bytes, tlshttpreq, tlshttpresp, http-acc-push, call-http-handler, build-http-resp, find-http-body-start, parse-http-content-length, https-wire-atom-p, https-self-check, https-host-header, tlsposths, tls-group-x25519, tls-group-hybrid, tls-groups-opt, tls-kem-client-share, tls-kem-server-encaps, tls-kem-client-decaps, tls-record-limit, tls-seq-count, tls-kex-self-check, tls-client-trust-ok, tls-system-ca-pem, tls-hello-share, tls-group-with-share, tls-group-supported, tls-client-groups-default, tls-sigalgs-wire, tls-key-kind-opt

    use acr_net::*;

    use acr_tls_crypto::*;

    use acr_tls_asn1::*;

    use acr_tls_psk::*;

    use result as res;

    use crypto_mlkem as kem;

    /// Format a decimal length or HTTP status on the wire.
    pub fn number_to_string(n: i64) -> String {
        n.to_string()
    }

    /// Record tuple preserves the exact transmitted header for AEAD additional data.
    pub type TLSRecord = (i64, String, String);

    /// Per-connection metadata: whether this side owes the peer a KeyUpdate, the negotiated suite (4865, 4866 or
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

    /// Client handshake profile: SNI, optional Ed25519 pin, CA bundle and whether it is enforced, offered
    /// suites in preference order, offered ALPN protocols, the optional mTLS chain and signing key, the key
    /// exchange groups to offer shares for (preference order), and the explicit unauthenticated opt-in.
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
        pub groups: Vec<i64>,
        pub insecure: bool,
    }

    pub fn make_tlsclientcfg(sni: String, pin: String, ca_pem: String, require_ca: bool, ciphers: Vec<i64>, alpn: Vec<String>, cert_chain: Vec<String>, key: String, key_kind: Symbol, groups: Vec<i64>, insecure: bool) -> TLSClientCfg {
        TLSClientCfg { sni, pin, ca_pem, require_ca, ciphers, alpn, cert_chain, key, key_kind, groups, insecure }
    }

    /// Parsed ClientHello: X25519 share ("" when absent), legacy session ID, supported offered suites in
    /// client order, offered ALPN protocols, the raw signature_algorithms extension, the X25519MLKEM768 share
    /// ("" when absent) and the supported_groups vector.
    pub type TLSHello = (String, String, Vec<i64>, Vec<String>, String, String, String);

    /// One reassembled handshake message, unconsumed data, and the next record sequence number.
    pub type TLSHandshake = (String, String, Word64);

    /// Post-handshake reassembly result: complete messages, held fragments, bytes held, full length or -1.
    pub type TLSPostHs = (Vec<String>, Vec<String>, i64, i64);

    /// Build one record header, shared by framing and AEAD.
    pub fn tls_header(ct: i64, n: i64) -> String {
        concat(bytes_byte(ct), bytes_byte(3), bytes_byte(3), bytes_u16_be(n))
    }

    /// Frame a nonempty TLSPlaintext record, or return nil if its length is out of range.
    pub fn tls_plain_record(ct: i64, body: String) -> Option<String> {
        let n = body.len();
        if ((n > 0) && (n <= 16384)) {
            concat(tls_header(ct, n), body)
        } else {
            None
        }
    }

    /// Write a bounded nonempty TLSPlaintext record.
    // !caps: !io
    pub fn tls_write_record(fd: i64, ct: i64, body: String) -> Option<i64> {
        let wire = tls_plain_record(ct, body);
        if wire.is_none() {
            None
        } else {
            acr_tcp_write(fd, wire, 10000)
        }
    }

    /// Leave the final sequence number unused, so a direction that reaches it fails closed instead of wrapping.
    pub fn tls_seq_ok(seq: Word64) -> bool {
        (!((word64_hi(seq) == 4294967295) && (word64_lo(seq) == 4294967295)))
    }

    /// Advance one record after checking the sequence is not exhausted.
    pub fn tls_seq_next(seq: Word64) -> Word64 {
        word64_add(seq, make_word64(0, 1))
    }

    /// The first record at each encryption level uses the all-zero sequence number.
    pub fn tls_seq_zero() -> Word64 {
        make_word64(0, 0)
    }

    /// XOR the 96-bit IV with four zero bytes followed by the network-order sequence number.
    pub fn tls_nonce(iv: String, seq: Word64) -> String {
        bytes_xor(iv, concat(bytes_u32(0), word64_be(seq)))
    }

    /// Convert a caller timeout into an absolute sys-time-ns deadline (-1 waits forever, capped at one day).
    // !caps: !io
    pub fn tls_deadline(timeout_ms: i64) -> i64 {
        if (timeout_ms < 0) {
            -1
        } else {
            al_wrap((sys_time_ns() + al_wrap(((if (timeout_ms > 86400000) { 86400000 } else { timeout_ms }) * 1000000))))
        }
    }

    /// Milliseconds left before deadline for one socket wait: -1 forever, 0 once expired (a non-blocking
    /// attempt that only consumes bytes already received), otherwise at least 1.
    // !caps: !io
    pub fn tls_ms_left(deadline: i64) -> i64 {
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
    pub fn tls_record_header_ok(hdr: String) -> bool {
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
    // !caps: !io
    pub fn tls_read_record(fd: i64, deadline: i64) -> Option<TLSRecord> {
        let hdr = tcp_read_exact_loop(fd, 5, deadline, None);
        if (hdr.is_none() || (!al_truthy(&(tls_record_header_ok(hdr))))) {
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
    pub fn tls_strip_inner(inner: String, i: i64) -> Option<(i64, String)> {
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

    /// Drop exactly the compatibility-mode CCS defined by RFC 8446, during the handshake only.
    pub fn tls_dummy_ccs(rec: TLSRecord) -> bool {
        ((al_at(rec, 0) == 20) && (al_at(al_at(rec, 2), 0) == 1))
    }

    /// Match a handshake type against an expectation; 1311 admits CertificateRequest (13) or Certificate (11).
    pub fn tls_hs_type_ok(got: i64, want: i64) -> bool {
        ((got == want) || ((want == 1311) && ((got == 13) || (got == 11))))
    }

    /// Bound an outgoing record to at most 16 KiB of source bytes.
    pub fn tls_chunk_end(data: String, off: i64) -> i64 {
        let end = al_wrap((off + 16384));
        if (end < data.len()) {
            end
        } else {
            data.len()
        }
    }

    /// Close an unsuccessful handshake exactly once and return failure to its owner.
    // !caps: !io
    pub fn tls_abort<R>(fd: i64) -> Option<R> {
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
    pub fn tls_alpn_csv_ok(s: String, off: i64) -> bool {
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
    pub fn tls_alpn_csv(s: String, off: i64, acc: Vec<String>) -> Vec<String> {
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
    pub fn tls_alpn_wire(names: Vec<String>, acc: Vec<String>) -> String {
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
    pub fn tls_alpn_parse(body: String) -> Option<Vec<String>> {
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
    pub fn tls_alpn_select(server: Vec<String>, client: Vec<String>) -> String {
        if server.is_none() {
            ""
        } else if al_truthy(&(str_member(head(server), client))) {
            head(server)
        } else {
            tls_alpn_select(tail(server), client)
        }
    }

    /// KeyShareEntry vector body for (group . key_exchange) shares in order.
    // local
    fn tls_share_entries(shares: Vec<(i64, String)>, acc: Vec<String>) -> String {
        if shares.is_none() {
            bytes_concat(reverse(acc))
        } else {
            let e = head(shares);
            tls_share_entries(tail(shares), cons(concat(bytes_u16_be(head(e)), bytes_u16_be(tail(e).len()), tail(e)), acc))
        }
    }

    /// Group identifiers of shares, in order.
    // local
    fn tls_share_groups(shares: Vec<(i64, String)>, acc: Vec<i64>) -> Vec<i64> {
        if shares.is_none() {
            reverse(acc)
        } else {
            tls_share_groups(tail(shares), cons(head(head(shares)), acc))
        }
    }

    /// Build ClientHello offering ciphers in preference order, one key share per offered group (supported_groups
    /// lists exactly those groups, so a server never needs a retry) and ALPN names, omitting RFC 6066 SNI for
    /// empty or IP-literal hosts.
    pub fn tls_build_client_hello(random: String, shares: Vec<(i64, String)>, sni_host: String, cipher_ids: Vec<i64>, alpn: Vec<String>) -> String {
        let ciphers = concat(bytes_u16_be(al_wrap((2 * cipher_ids.len()))), tls_u16_list(cipher_ids, None));
        let comp = concat(bytes_byte(1), bytes_byte(0));
        let ext_ver = concat(bytes_u16_be(43), bytes_u16_be(3), bytes_byte(2), bytes_byte(3), bytes_byte(4));
        let gids = tls_u16_list(tls_share_groups(shares, None), None);
        let ext_grp = concat(bytes_u16_be(10), bytes_u16_be(al_wrap((2 + gids.len()))), bytes_u16_be(gids.len()), gids);
        let ext_sig = concat(bytes_u16_be(13), bytes_u16_be(14), bytes_u16_be(12), tls_sigalgs_wire());
        let ke = tls_share_entries(shares, None);
        let ext_ks = concat(bytes_u16_be(51), bytes_u16_be(al_wrap((2 + ke.len()))), bytes_u16_be(ke.len()), ke);
        let ext_sni = if ((sni_host.len() == 0) || al_truthy(&(hostname_ip_literal(sni_host)))) {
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

    /// Build ServerHello selecting cipher, group/share and optional pre_shared_key index (psk-idx < 0 omits ext 41).
    pub fn tls_build_server_hello_psk(random: String, group: i64, share: String, session_id: String, cipher: i64, psk_idx: i64) -> String {
        let ext_ver = concat(bytes_u16_be(43), bytes_u16_be(2), bytes_byte(3), bytes_byte(4));
        let ext_ks = concat(bytes_u16_be(51), bytes_u16_be(al_wrap((4 + share.len()))), bytes_u16_be(group), bytes_u16_be(share.len()), share);
        let ext_psk = if (psk_idx < 0) {
            ""
        } else {
            concat(bytes_u16_be(41), bytes_u16_be(2), bytes_u16_be(psk_idx))
        };
        let exts = concat(ext_ver, ext_ks, ext_psk);
        let sh_body = concat(bytes_byte(3), bytes_byte(3), random, bytes_byte(session_id.len()), session_id, bytes_u16_be(cipher), bytes_byte(0), bytes_u16_be(exts.len()), exts);
        concat(bytes_byte(2), bytes_u24_be(sh_body.len()), sh_body)
    }

    /// Build ServerHello selecting cipher and answering with this server's share for group (no PSK).
    pub fn tls_build_server_hello(random: String, group: i64, share: String, session_id: String, cipher: i64) -> String {
        tls_build_server_hello_psk(random, group, share, session_id, cipher, -1)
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
    pub fn tls_ext_at(s: String, off: i64) -> Option<HashMap<i64, String>> {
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
    pub fn tls_id_offered(wire: String, prefix: i64, id: i64) -> bool {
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

    /// Select correctly sized X25519 (32 B) and X25519MLKEM768 (1216 B) shares, as (x25519 . hybrid) with ""
    /// for an absent one, only after validating the entire key_share vector; a duplicate group, an empty entry
    /// or a wrongly sized known share rejects the hello. Missing shares lead to HelloRetryRequest.
    // local
    fn tls_ch_share(s: String, off: i64, xs: String, hs: String, seen: HashMap<i64, bool>) -> Option<(String, String)> {
        let end = s.len();
        let start = al_wrap((off + 4));
        if (off == end) {
            cons(xs, hs)
        } else if (start > end) {
            None
        } else {
            let group = u16_be_at(s, off);
            let n = u16_be_at(s, al_wrap((off + 2)));
            let next = al_wrap((start + n));
            if ((next > end) ||
                (n == 0) ||
                seen.contains_key(group) ||
                ((group == 29) && (!(n == 32))) ||
                ((group == 4588) && (!(n == 1216)))) {
                None
            } else {
                tls_ch_share(s, next, if (group == 29) {
                    (&s[start..next] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    xs
                }, if (group == 4588) {
                    (&s[start..next] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    hs
                }, map_put(seen, group, true))
            }
        }
    }

    /// Collect the supported suites (0x1301 AES-128-GCM, 0x1302 AES-256-GCM, 0x1303 ChaCha20-Poly1305) in client order.
    // local
    fn tls_supported_suites(s: String, off: i64, end: i64, acc: Vec<i64>) -> Vec<i64> {
        if (off >= end) {
            reverse(acc)
        } else {
            let id = u16_be_at(s, off);
            tls_supported_suites(s, al_wrap((off + 2)), end, if ((id >= 4865) && (id <= 4867) && (!(al_truthy(&(i64_member(id, acc)))))) {
                cons(id, acc)
            } else {
                acc
            })
        }
    }

    /// Fixnum membership.
    pub fn i64_member(x: i64, xs: Vec<i64>) -> bool {
        if (!xs.is_none()) {
            (if (x == head(xs)) { true } else { i64_member(x, tail(xs)) })
        } else {
            None
        }
    }

    /// Parse the TLS 1.3 ClientHello profile and retain its compatibility-mode session ID. supported_groups must
    /// list X25519 or X25519MLKEM768; a share is "" when its group has no key share (the server may retry).
    /// A present but malformed ALPN extension, or a signature_algorithms list that is not a well-formed
    /// vector, rejects the hello; the caller checks the offered schemes against its key.
    pub fn tls_parse_client_hello(ch: String) -> Option<TLSHello> {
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
                        (!(al_truthy(&(tls_id_offered(al_map_get_or(ext, 43, ""), 1, 772))))) ||
                        (!(al_truthy(&(tls_id_offered(al_map_get_or(ext, 10, ""), 2, 29))) ||
                            al_truthy(&(tls_id_offered(al_map_get_or(ext, 10, ""), 2, 4588))))) ||
                        (!(al_truthy(&(tls_sigalgs_ok(al_map_get_or(ext, 13, "")))))) ||
                        (!(al_truthy(&(tls_ch_psk_valid(ch, ext)))))) {
                        None
                    } else {
                        let shares = al_map_get_or(ext, 51, "");
                        let pub_ = if ((shares.len() >= 2) && (u16_be_at(shares, 0) == al_wrap((shares.len() - 2)))) {
                            tls_ch_share(shares, 2, "", "", HashMap::new())
                        } else {
                            None
                        };
                        let alpn = (if ext.contains_key(16) { tls_alpn_parse(ext.get(16)) } else { None });
                        if (pub_.is_none() || (ext.contains_key(16) && alpn.is_none())) {
                            None
                        } else {
                            vec![
                                head(pub_),
                                (&ch[39..off] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                                suites,
                                alpn,
                                ext.get(13),
                                tail(pub_),
                                ext.get(10)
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

    /// The TLS 1.3 SignatureScheme this endpoint uses for a key kind: ecdsa_secp256r1_sha256, ed25519, or
    /// mldsa44 / mldsa65 / mldsa87 (0x0904 / 0x0905 / 0x0906, draft-ietf-tls-mldsa).
    pub fn tls_key_scheme(kind: Symbol) -> i64 {
        if al_eq(kind, sym("p256")) {
            1027
        } else if al_eq(kind, sym("mldsa44")) {
            2308
        } else if al_eq(kind, sym("mldsa65")) {
            2309
        } else if al_eq(kind, sym("mldsa87")) {
            2310
        } else {
            2055
        }
    }

    /// Verified SignatureSchemes in preference order: ed25519, ecdsa_secp256r1_sha256, rsa_pss_rsae_sha256 and
    /// ML-DSA-44/65/87 (12 bytes), offered in ClientHello and CertificateRequest signature_algorithms.
    pub fn tls_sigalgs_wire() -> String {
        concat(bytes_u16_be(2055), bytes_u16_be(1027), bytes_u16_be(2052), bytes_u16_be(2308), bytes_u16_be(2309), bytes_u16_be(2310))
    }

    /// Key kind named by a 'key-kind / 'client-key-kind option: ed25519, p256 or mldsa44/65/87; 'none otherwise.
    pub fn tls_key_kind_opt(s: String) -> Symbol {
        if (s == "ed25519") {
            sym("ed25519")
        } else if (s == "p256") {
            sym("p256")
        } else if (s == "mldsa44") {
            sym("mldsa44")
        } else if (s == "mldsa65") {
            sym("mldsa65")
        } else if (s == "mldsa87") {
            sym("mldsa87")
        } else {
            sym("none")
        }
    }

    /// RFC 8446 §4.1.3 HelloRetryRequest magic random value (SHA-256 of "HelloRetryRequest").
    pub fn tls_hrr_random() -> String {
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

    /// Build a HelloRetryRequest (RFC 8446 4.1.4) that selects group and echoes the legacy session ID.
    /// Its random is the fixed SHA-256("HelloRetryRequest") value that marks a retry.
    /// The suite is the one the ServerHello will repeat.
    pub fn tls_build_hrr(session_id: String, cipher: i64, group: i64) -> String {
        let exts = concat(bytes_u16_be(43), bytes_u16_be(2), bytes_u16_be(772), bytes_u16_be(51), bytes_u16_be(2), bytes_u16_be(group));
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

    /// Reject malformed PSK offers even when resumption is disabled. A well-framed modes
    /// extension need not offer DHE; that only makes its PSKs ineligible for selection.
    // local
    fn tls_ch_psk_valid(ch: String, ext: HashMap<i64, String>) -> bool {
        if (!ext.contains_key(41)) {
            true
        } else {
            {
                let modes = al_map_get_or(ext, 45, "");
                let n = modes.len();
                if (n >= 2) {
                    if (al_at(modes, 0) == al_wrap((n - 1))) {
                        if al_truthy(&(tls_psk_check_last_ext(ch))) {
                            (!((tls_psk_parse_ch_ext(ch, ext.get(41))).is_none()))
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
    }

    /// Check whether a psk_key_exchange_modes (45) extension body offers mode 1 (psk_dhe_ke).
    // local
    fn tls_kex_mode_dhe_loop(s: String, i: i64, end: i64) -> bool {
        if (i < end) {
            (if (al_at(s, i) == 1) { true } else { tls_kex_mode_dhe_loop(s, al_wrap((i + 1)), end) })
        } else {
            None
        }
    }

    /// Extract (has-psk-dhe-ke . pre_shared_key-body) from a validated ClientHello; "" body means no PSK offered.
    pub fn tls_ch_psk_info(ch: String) -> (bool, String) {
        let sid_len = al_at(ch, 38);
        let cs_off = al_wrap((39 + sid_len));
        let comp_off = al_wrap((al_wrap((cs_off + 2)) + u16_be_at(ch, cs_off)));
        let ext_off = al_wrap((al_wrap((comp_off + 1)) + al_at(ch, comp_off)));
        let ext = tls_ext_at(ch, ext_off);
        if (ext.is_none() || (!ext.contains_key(41))) {
            cons(None, "")
        } else {
            let modes = al_map_get_or(ext, 45, "");
            let mn = modes.len();
            let dhe_ok = if (mn >= 2) {
                if (al_at(modes, 0) == al_wrap((mn - 1))) {
                    tls_kex_mode_dhe_loop(modes, 1, mn)
                } else {
                    None
                }
            } else {
                None
            };
            cons(dhe_ok, ext.get(41))
        }
    }

    /// Require the offered TLS version, one of the offered suites and groups, and valid random; when psk-offered is
    /// true, also accept pre_shared_key (41) selecting identity 0. Returns #(suite group server-share psk-selected).
    pub fn tls_parse_server_hello_psk(sh: String, offered: Vec<i64>, groups: Vec<i64>, psk_offered: bool) -> Option<(i64, i64, String, bool)> {
        if ((sh.len() < 44) ||
            (!(u16_be_at(sh, 4) == 771)) ||
            (!(al_at(sh, 38) == 0)) ||
            (!(al_truthy(&(i64_member(u16_be_at(sh, 39), offered))))) ||
            (!(al_at(sh, 41) == 0)) ||
            (!al_truthy(&(tls_sh_random_ok(sh))))) {
            None
        } else {
            let ext = tls_ext_at(sh, 42);
            if (ext.is_none() || (!(al_map_get_or(ext, 43, "") == bytes_u16_be(772)))) {
                None
            } else {
                let n = ext.len();
                let has_psk = ext.contains_key(41);
                let psk_ok = if al_truthy(&(psk_offered)) {
                    (if al_truthy(&(has_psk)) { ((n == 3) && (ext.get(41) == bytes_u16_be(0))) } else { None })
                } else {
                    None
                };
                let full_ok = ((!al_truthy(&(has_psk))) && (n == 2));
                let share = al_map_get_or(ext, 51, "");
                let sn = share.len();
                let group = (if (sn >= 4) { u16_be_at(share, 0) } else { 0 });
                let want = (if (group == 29) { 32 } else { 1120 });
                if ((al_truthy(&(psk_ok)) || al_truthy(&(full_ok))) &&
                    (sn >= 4) &&
                    al_truthy(&(i64_member(group, groups))) &&
                    ((group == 29) || (group == 4588)) &&
                    (u16_be_at(share, 2) == want) &&
                    (sn == al_wrap((4 + want)))) {
                    vec![
                        u16_be_at(sh, 39),
                        group,
                        (&share[4..sn] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        psk_ok
                    ]
                } else {
                    None
                }
            }
        }
    }

    /// Require the offered TLS version, one of the offered suites and groups, and valid random (no PSK).
    pub fn tls_parse_server_hello(sh: String, offered: Vec<i64>, groups: Vec<i64>) -> Option<(i64, i64, String)> {
        let r = tls_parse_server_hello_psk(sh, offered, groups, None);
        if r.is_none() {
            None
        } else {
            vec![al_at(r, 0), al_at(r, 1), al_at(r, 2)]
        }
    }

    /// Pack four big-endian 32-bit words, for fixed test vectors.
    pub fn be_words(a: i64, b: i64, c: i64, d: i64) -> String {
        concat(bytes_u32_be(a), bytes_u32_be(b), bytes_u32_be(c), bytes_u32_be(d))
    }

    /// Client-side negotiation guards: EncryptedExtensions may only select one offered ALPN protocol, the
    /// ServerHello suite must be one this client offered, and CertificateRequest/empty Certificate framing.
    pub fn tls_negotiation_self_check() -> bool {
        let h2 = tls_alpn_ext(vec!["h2"]);
        let h2_body = (&h2[4..h2.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let two = tls_alpn_ext(vec!["h2", "http/1.1"]);
        let two_body = (&two[4..two.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let sh = tls_build_server_hello(zero_bytes(32), 29, zero_bytes(32), "", 4865);
        let cr = tls_build_cert_request();
        if (tls_ee_alpn(HashMap::new(), None) == "") {
            if (tls_ee_alpn(HashMap::new(), vec!["h2"]) == "") {
                if (tls_ee_alpn(HashMap::from([(16, h2_body)]), vec!["http/1.1", "h2"]) == "h2") {
                    if (tls_ee_alpn(HashMap::from([(16, h2_body)]), vec!["http/1.1"])).is_none() {
                        if (tls_ee_alpn(HashMap::from([(16, h2_body)]), None)).is_none() {
                            if (tls_ee_alpn(HashMap::from([(16, two_body)]), vec!["h2", "http/1.1"])).is_none() {
                                if (tls_ee_alpn(HashMap::from([(5, "")]), None)).is_none() {
                                    if (!((tls_parse_server_hello(sh, vec![4867, 4865], vec![29])).is_none())) {
                                        if (tls_parse_server_hello(sh, vec![4867], vec![29])).is_none() {
                                            if (tls_parse_server_hello(sh, vec![4867, 4865], vec![4588])).is_none() {
                                                if (tls_parse_cert_request(cr) == (&cr[11..cr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) {
                                                    if (tls_parse_cert_request(concat((&cr[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */), bytes_byte(1), (&cr[5..cr.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)))).is_none() {
                                                        if (tls_parse_cert_request(concat(bytes_byte(13), bytes_u24_be(3), bytes_byte(0), bytes_u16_be(0)))).is_none() {
                                                            if al_truthy(&(tls_empty_cert_msg(tls_build_cert(None)))) {
                                                                (!al_truthy(&(tls_empty_cert_msg(tls_build_cert(vec!["x"])))))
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

    /// Frame one Certificate message around a fixed leaf DER and the given CertificateEntry extension vector.
    // local
    fn tls_cert_msg_fixture(der: String, ext: String) -> String {
        let entry = concat(bytes_u24_be(der.len()), der, bytes_u16_be(ext.len()), ext);
        let body = concat(bytes_byte(0), bytes_u24_be(entry.len()), entry);
        concat(bytes_byte(11), bytes_u24_be(body.len()), body)
    }

    /// A Certificate entry may not carry extensions this client never requested; an empty vector is accepted.
    pub fn tls_cert_msg_self_check() -> bool {
        let der = concat(bytes_byte(48), bytes_byte(1), bytes_byte(0));
        (
            (tls_extract_leaf_cert(tls_cert_msg_fixture(der, "")) == der) &&
            (
                (tls_extract_leaf_cert(tls_cert_msg_fixture(der, concat(bytes_u16_be(18), bytes_u16_be(0))))).is_none() &&
                (tls_extract_cert_chain(tls_cert_msg_fixture(der, concat(bytes_u16_be(5), bytes_u16_be(0))))).is_none()
            )
        )
    }

    /// Prebuild the EncryptedExtensions message for every ALPN the server may select ("" included),
    /// so a handshake reuses the cached bytes instead of rebuilding the same extension per connection.
    // local
    fn tls_ee_cache_loop(names: Vec<String>, acc: Vec<(String, String)>) -> Vec<(String, String)> {
        if names.is_none() {
            reverse(acc)
        } else {
            tls_ee_cache_loop(tail(names), cons(cons(head(names), tls_build_ee(head(names))), acc))
        }
    }

    /// Cache the no-ALPN message as well as the server's configured ALPN choices.
    pub fn tls_ee_cache(names: Vec<String>) -> Vec<(String, String)> {
        cons(cons("", tls_build_ee("")), tls_ee_cache_loop(names, None))
    }

    /// Cached EncryptedExtensions for alpn, falling back to building it when the cache predates the
    /// selection (never happens for configs built through acr-tls-server-cfg-opts, kept defensive).
    pub fn tls_ee_cache_get(cache: Vec<(String, String)>, alpn: String) -> String {
        if cache.is_none() {
            tls_build_ee(alpn)
        } else if (head(head(cache)) == alpn) {
            tail(head(cache))
        } else {
            tls_ee_cache_get(tail(cache), alpn)
        }
    }

    /// Build EncryptedExtensions carrying only the selected ALPN protocol, if any.
    pub fn tls_build_ee(alpn: String) -> String {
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
    pub fn tls_build_cert(ders: Vec<String>) -> String {
        let entries = tls_cert_entries(ders, None);
        let clist = concat(bytes_byte(0), bytes_u24_be(entries.len()), entries);
        concat(bytes_byte(11), bytes_u24_be(clist.len()), clist)
    }

    /// CertificateRequest with an empty context and the schemes this server verifies (tls-sigalgs-wire).
    pub fn tls_build_cert_request() -> String {
        let algs = concat(bytes_u16_be(12), tls_sigalgs_wire());
        let exts = concat(bytes_u16_be(13), bytes_u16_be(algs.len()), algs);
        let body = concat(bytes_byte(0), bytes_u16_be(exts.len()), exts);
        concat(bytes_byte(13), bytes_u24_be(body.len()), body)
    }

    /// Build Finished message.
    pub fn tls_build_finished(base_key: String, th: String) -> String {
        let verify = tls13_finished_verify(base_key, th);
        concat(bytes_byte(20), bytes_u24_be(verify.len()), verify)
    }

    /// Default client profile: all three suites (ChaCha20-Poly1305, then AES-128-GCM, then AES-256-GCM), no ALPN,
    /// no client certificate, and X25519MLKEM768 + X25519 key shares (tls-client-groups-default).
    pub fn tls_client_cfg(sni: String, pin: String, ca_pem: String, require_ca: bool) -> TLSClientCfg {
        make_tlsclientcfg(
            sni,
            pin,
            ca_pem,
            require_ca,
            vec![4867, 4865, 4866],
            None,
            None,
            "",
            sym("none"),
            tls_client_groups_default(),
            None
        )
    }

    /// Default client key exchange: post-quantum X25519MLKEM768 first, then X25519, one share each, so PQ servers
    /// negotiate the hybrid and X25519-only servers select the X25519 share with no HelloRetryRequest.
    pub fn tls_client_groups_default() -> Vec<i64> {
        vec![4588, 29]
    }

    /// Parse a millisecond option: default when absent, -2 when it is not a plain decimal of at most 9 digits.
    pub fn tls_opt_ms(opts: HashMap<Symbol, String>, key: Symbol, default: i64) -> i64 {
        let s = al_map_get_or(opts, key, "");
        if (s.len() == 0) {
            default
        } else if ((s.len() > 9) || (!(al_truthy(&(http_digits_ok(s, 0)))))) {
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

    /// Client suite option: "" offers all three (ChaCha20, AES-128-GCM, AES-256-GCM), "aes128gcm", "aes256gcm" or
    /// "chacha20" offer one; nil if unknown.
    pub fn tls_client_suites(s: String) -> Option<Vec<i64>> {
        if (s == "") {
            vec![4867, 4865, 4866]
        } else if (s == "aes128gcm") {
            vec![4865]
        } else if (s == "aes256gcm") {
            vec![4866]
        } else if (s == "chacha20") {
            vec![4867]
        } else {
            None
        }
    }

    /// Server suite option: 0 follows the client's order, else the only permitted suite; -1 if unknown.
    pub fn tls_server_suite(s: String) -> i64 {
        if (s == "") {
            0
        } else if (s == "aes128gcm") {
            4865
        } else if (s == "aes256gcm") {
            4866
        } else if (s == "chacha20") {
            4867
        } else {
            -1
        }
    }

    /// TLS 1.3 NamedGroup x25519 (RFC 8446 4.2.7).
    pub fn tls_group_x25519() -> i64 {
        29
    }

    /// TLS 1.3 NamedGroup X25519MLKEM768 (0x11EC, draft-ietf-tls-ecdhe-mlkem): ML-KEM-768 then X25519.
    pub fn tls_group_hybrid() -> i64 {
        4588
    }

    /// Parse one comma-separated group name list from off ("x25519", "x25519mlkem768", case-insensitive) into ids.
    // local
    fn tls_groups_csv(s: String, off: i64, acc: Vec<i64>) -> Option<Vec<i64>> {
        let comma = bytes_find_byte(s, off, 44);
        let stop = (if (comma < 0) { s.len() } else { comma });
        let name = bytes_ascii_downcase((&s[off..stop] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let id = (if (name == "x25519") { 29 } else { (if (name == "x25519mlkem768") { 4588 } else { 0 }) });
        if ((id == 0) || al_truthy(&(i64_member(id, acc)))) {
            None
        } else if (comma < 0) {
            reverse(cons(id, acc))
        } else {
            tls_groups_csv(s, al_wrap((comma + 1)), cons(id, acc))
        }
    }

    /// Key exchange groups option in preference order: "" keeps default; nil for an unknown, empty or repeated name.
    pub fn tls_groups_opt(s: String, default: Vec<i64>) -> Option<Vec<i64>> {
        if (s == "") {
            default
        } else {
            tls_groups_csv(s, 0, None)
        }
    }

    /// X25519MLKEM768 client share ek (1184 B) || X25519 public key (32 B) from a 64-byte ML-KEM seed and the X25519
    /// scalar; nil when either input is malformed.
    pub fn tls_kem_client_share(seed: String, x_sk: String) -> Option<String> {
        let __xar_m = kem::x25519_mlkem768_client_share(seed, x_sk);
        if false {
            share
        } else if false {
            None
        } else {
            None
        }
    }

    /// Server side of X25519MLKEM768: (ct (1088 B) || X25519 public key . ss_mlkem768 || ss_x25519), or nil for a
    /// malformed or non-canonical client ek or an all-zero X25519 secret.
    pub fn tls_kem_server_encaps(share: String, m: String, x_sk: String) -> Option<(String, String)> {
        let __xar_m = kem::x25519_mlkem768_server_encaps(share, m, x_sk);
        if false {
            cons(kem::kemenc_ct(enc), kem::kemenc_ss(enc))
        } else if false {
            None
        } else {
            None
        }
    }

    /// Client side of X25519MLKEM768: the 64-byte combined secret from the 1120-byte server share, or nil for a
    /// wrongly sized share or an all-zero X25519 secret (a bad ciphertext yields FO implicit rejection instead).
    pub fn tls_kem_client_decaps(seed: String, x_sk: String, share: String) -> Option<String> {
        let __xar_m = kem::x25519_mlkem768_client_decaps(seed, x_sk, share);
        if false {
            ss
        } else if false {
            None
        } else {
            None
        }
    }

    /// Saturate the 64-bit record count at the largest supported budget, avoiding fixnum overflow.
    pub fn tls_seq_count(seq: Word64) -> i64 {
        if (word64_hi(seq) >= 16) {
            68719476736
        } else {
            al_wrap((al_wrap((word64_hi(seq) * 4294967296)) + word64_lo(seq)))
        }
    }

    /// Conservative local RFC 8446 5.5 record budget, enforced in both sending and receiving directions: 2^23 records
    /// for AES-GCM keys (16-byte AES-128, 33-byte tagged AES-256), 2^36 for ChaCha20-Poly1305.
    pub fn tls_record_limit(key_len: i64, _rx: bool) -> i64 {
        if ((key_len == 16) || (key_len == 33)) {
            8388608
        } else {
            68719476736
        }
    }

    /// Group option parsing, record budgets and one X25519MLKEM768 handshake share round trip with fixed seeds.
    pub fn tls_kex_self_check() -> bool {
        let seed = concat("alien-kex-seed", zero_bytes(50));
        let cx = concat(bytes_byte(7), zero_bytes(31));
        let sx = concat(bytes_byte(9), zero_bytes(31));
        let m = concat(bytes_byte(3), zero_bytes(31));
        let share = tls_kem_client_share(seed, cx);
        let enc = (if share.is_none() { None } else { tls_kem_server_encaps(share, m, sx) });
        let ss = (if enc.is_none() { None } else { tls_kem_client_decaps(seed, cx, head(enc)) });
        (
            (tls_groups_opt("", vec![29]) == vec![29]) &&
            (
                (tls_groups_opt("X25519MLKEM768,x25519", None) == vec![4588, 29]) &&
                (
                    (tls_groups_opt("x25519,x25519", None)).is_none() &&
                    (
                        (tls_groups_opt("x25519,", None)).is_none() &&
                        (
                            (tls_groups_opt("secp256r1", None)).is_none() &&
                            (
                                (tls_record_limit(16, None) == 8388608) &&
                                (
                                    (tls_record_limit(32, None) == 68719476736) &&
                                    (
                                        (tls_record_limit(16, true) == 8388608) &&
                                        (
                                            (tls_record_limit(32, true) == 68719476736) &&
                                            (
                                                (tls_record_limit(33, None) == 8388608) &&
                                                (
                                                    (tls_record_limit(33, true) == 8388608) &&
                                                    (
                                                        (tls_seq_count(make_word64(4294967295, 4294967295)) == 68719476736) &&
                                                        (
                                                            (tls_seq_count(make_word64(1, 5)) == 4294967301) &&
                                                            (
                                                                (!share.is_none()) &&
                                                                (
                                                                    (share.len() == 1216) &&
                                                                    (
                                                                        (!enc.is_none()) &&
                                                                        (
                                                                            (head(enc).len() == 1120) &&
                                                                            (
                                                                                (tail(enc).len() == 64) &&
                                                                                (
                                                                                    (ss == tail(enc)) &&
                                                                                    (
                                                                                        (tls_kem_server_encaps((&share[0..1215] /* approximate: byte-string sub, panics off a UTF-8 boundary */), m, sx)).is_none() &&
                                                                                        (tls_kem_client_decaps(seed, cx, (&head(enc)[0..1119] /* approximate: byte-string sub, panics off a UTF-8 boundary */))).is_none()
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
                            )
                        )
                    )
                )
            )
        )
    }

    /// Fail closed before connecting unless the server will be authenticated: a usable CA trust store with a valid
    /// identity (require-ca; the chain must then match it by RFC 6125 SAN DNS/IP rules), a 32-byte Ed25519 pin, or
    /// the explicit insecure opt-in of acr-tls-connect-insecure or 'insecure-skip-verify.
    pub fn tls_client_trust_ok(cfg: TLSClientCfg) -> bool {
        if al_truthy(&(tlsclientcfg_require_ca(cfg))) {
            if al_truthy(&(https_wire_atom_p(tlsclientcfg_sni(cfg)))) {
                (
                    (!(tlsclientcfg_ca_pem(cfg) == "")) &&
                    (!((x509_parse_roots(pem_parse_certs(tlsclientcfg_ca_pem(cfg)), None)).is_none()))
                )
            } else {
                None
            }
        } else {
            (if (tlsclientcfg_pin(cfg).len() == 32) { true } else { tlsclientcfg_insecure(cfg) })
        }
    }

    /// System CA bundle text from the conventional Debian-style or Red Hat-style path, or "" when neither is readable.
    // !caps: !fs-ro
    pub fn tls_system_ca_pem() -> String {
        if (!sys_stat("/etc/ssl/certs/ca-certificates.crt").is_none()) {
            read_file("/etc/ssl/certs/ca-certificates.crt")
        } else if (!sys_stat("/etc/pki/tls/certs/ca-bundle.crt").is_none()) {
            read_file("/etc/pki/tls/certs/ca-bundle.crt")
        } else {
            ""
        }
    }

    /// The client's key share for group ("" when it sent none).
    pub fn tls_hello_share(hello: TLSHello, group: i64) -> String {
        if (group == tls_group_hybrid()) {
            al_at(hello, 5)
        } else {
            al_at(hello, 0)
        }
    }

    /// First enabled group (server preference order) the client both lists in supported_groups and sent a share for,
    /// as (group . share); a share for an unlisted group is never used (RFC 8446 4.2.8).
    pub fn tls_group_with_share(hello: TLSHello, groups: Vec<i64>) -> Option<(i64, String)> {
        if groups.is_none() {
            None
        } else if ((!(tls_hello_share(hello, head(groups)) == "")) &&
            al_truthy(&(tls_id_offered(al_at(hello, 6), 2, head(groups))))) {
            cons(head(groups), tls_hello_share(hello, head(groups)))
        } else {
            tls_group_with_share(hello, tail(groups))
        }
    }

    /// First enabled group listed in the client's supported_groups, as (group . "") asking for HelloRetryRequest.
    pub fn tls_group_supported(hello: TLSHello, groups: Vec<i64>) -> Option<(i64, String)> {
        if groups.is_none() {
            None
        } else if al_truthy(&(tls_id_offered(al_at(hello, 6), 2, head(groups)))) {
            cons(head(groups), "")
        } else {
            tls_group_supported(hello, tail(groups))
        }
    }

    /// Client mTLS identity from options as (cons (cons kind key) chain): 'client-cert-pem / 'client-key-pem
    /// (PEM text or paths), or raw 'client-cert-der / 'client-key / 'client-key-kind. Kind 'none means no
    /// identity is configured; nil means it is incomplete, unparsable or holds an out-of-range key.
    // !caps: !fs-ro
    pub fn tls_client_identity(opts: HashMap<Symbol, String>) -> Option<((Symbol, String), Vec<String>)> {
        let cert_pem = tls_load_pem_argument(al_map_get_or(opts, sym("client-cert-pem"), ""));
        let key_pem = tls_load_pem_argument(al_map_get_or(opts, sym("client-key-pem"), ""));
        let cert_der = al_map_get_or(opts, sym("client-cert-der"), "");
        let raw_key = al_map_get_or(opts, sym("client-key"), "");
        let kind_s = al_map_get_or(opts, sym("client-key-kind"), "");
        let raw_kind = tls_key_kind_opt((if (kind_s == "") { "ed25519" } else { kind_s }));
        let chain = if (cert_pem == "") {
            (if (cert_der == "") { None } else { vec![cert_der] })
        } else {
            pem_parse_certs(cert_pem)
        };
        let key = (if (!(key_pem == "")) { pem_parse_ec_key(key_pem) } else { (if (raw_key == "") { None } else { (if al_eq(raw_kind, sym("none")) { None } else { cons(raw_kind, raw_key) }) }) });
        if (chain.is_none() && (key_pem == "") && (raw_key == "")) {
            cons(cons(sym("none"), ""), None)
        } else if (chain.is_none() || key.is_none() || (!(tail(key).len() == 32))) {
            None
        } else if (al_eq(head(key), sym("p256")) && (!al_truthy(&(p256_scalar_ok(tail(key)))))) {
            None
        } else {
            cons(key, chain)
        }
    }

    /// Bind the signature to the RFC 8446 server or client CertificateVerify context and handshake hash.
    pub fn tls_cv_context(th_hash: String, client: bool) -> String {
        concat("                                                                ", if al_truthy(&(client)) {
            "TLS 1.3, client CertificateVerify"
        } else {
            "TLS 1.3, server CertificateVerify"
        }, bytes_byte(0), th_hash)
    }

    /// Validate EncryptedExtensions for this ClientHello: only the empty SNI acknowledgement, a well-formed
    /// supported_groups hint and, when ALPN was offered, exactly one offered protocol. Returns the selected
    /// protocol ("" when none) or nil to reject.
    pub fn tls_ee_alpn(ext: HashMap<i64, String>, offered: Vec<String>) -> Option<String> {
        let sni = ext.contains_key(0);
        let groups = ext.contains_key(10);
        let alpn = ext.contains_key(16);
        if ((ext.len() == al_wrap((al_wrap(((if al_truthy(&(sni)) { 1 } else { 0 }) + (if al_truthy(&(groups)) { 1 } else { 0 }))) + (if al_truthy(&(alpn)) { 1 } else { 0 })))) &&
            ((!al_truthy(&(sni))) || (ext.get(0) == "")) &&
            ((!al_truthy(&(groups))) ||
                al_truthy(&({
                    let ids = ext.get(10);
                    let n = ids.len();
                    ((n >= 4) && (((n & 1) == 0) && (u16_be_at(ids, 0) == al_wrap((n - 2)))))
                })))) {
            if (!al_truthy(&(alpn))) {
                ""
            } else {
                let names = tls_alpn_parse(ext.get(16));
                if ((!names.is_none()) && tail(names).is_none() && al_truthy(&(str_member(head(names), offered)))) {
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
    pub fn tls_parse_cert_request(msg: String) -> Option<String> {
        if ((msg.len() < 7) || (!(al_at(msg, 4) == 0))) {
            None
        } else {
            let ext = tls_ext_at(msg, 5);
            if ((!ext.is_none()) && ext.contains_key(13) && al_truthy(&(tls_sigalgs_ok(ext.get(13))))) {
                ext.get(13)
            } else {
                None
            }
        }
    }

    /// Finished is exactly one HMAC of the suite hash (Hash.length = the traffic secret length, 32 or 48).
    /// Comparison always scans every verify byte.
    pub fn tls_finished_ok(msg: String, key: String, th: String) -> bool {
        let n = al_wrap((4 + key.len()));
        if (msg.len() == n) {
            bytes_ct_eq(
                (&msg[4..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                tls13_finished_verify(key, th)
            )
        } else {
            None
        }
    }

    /// A boolean option is set unless absent, "0", "false" or "no".
    pub fn tls_opt_flag(opts: HashMap<Symbol, String>, key: Symbol) -> bool {
        let s = al_map_get_or(opts, key, "");
        (!((s == "") || (s == "0") || (s == "false") || (s == "no")))
    }

    /// True for the mTLS "no certificate" Certificate: empty context and empty certificate_list.
    pub fn tls_empty_cert_msg(msg: String) -> bool {
        ((msg.len() == 8) && ((al_at(msg, 4) == 0) && (u24_be_at(msg, 5) == 0)))
    }

    /// Most certificates (leaf plus intermediates) an unauthenticated mTLS client may present; this bounds
    /// path-building work done before any client signature is checked.
    pub fn tls_max_client_chain() -> i64 {
        5
    }

    /// Most certificates any peer chain (server or client) may carry before it is rejected unparsed, so a
    /// chain of colliding CA candidates cannot drive path building at all.
    pub fn tls_max_peer_chain() -> i64 {
        16
    }

    /// Validate one NewSessionTicket's vectors. This profile intentionally discards tickets.
    pub fn tls_ticket_ok(msg: String) -> bool {
        let n = msg.len();
        if (n >= 17) {
            {
                let ticket = al_wrap((13 + al_at(msg, 12)));
                if (al_wrap((ticket + 2)) <= n) {
                    {
                        let size = u16_be_at(msg, ticket);
                        ((size > 0) && (!((tls_ext_at(msg, al_wrap((al_wrap((ticket + 2)) + size)))).is_none())))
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
    pub fn tls_ph_split(body: String, off: i64, pend: Vec<String>, have: i64, want: i64, msgs: Vec<String>, client: bool) -> Option<TLSPostHs> {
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
                if (((typ == 4) && al_truthy(&(client)) && (total <= 131850)) || ((typ == 24) && (total == 5))) {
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

    /// Accept until acr-https-stop closes the listener. A zero-byte read reports whether the listener handle is
    /// still open, so transient accept failures (EMFILE, a full handle table) back off and retry instead of
    /// silently ending the server; accept itself waits indefinitely, so idle periods are harmless.
    // !caps: (!io !actors)
    pub fn acr_https_accept_loop(lfd: i64, reaper: Pid<TlsHttpsReaperMsg>) -> bool {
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
    pub fn http_acc_new() -> HttpAcc {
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
    pub fn http_acc_bytes(a: HttpAcc) -> String {
        bytes_concat(reverse(httpacc_chunks(a)))
    }

    /// Append one decrypted chunk in linear time, parsing Content-Length once when the header block ends.
    /// An empty chunk (a zero-length RFC 8446 Application Data record) leaves the reader unchanged. nil
    /// rejects an oversized header block or message, or a malformed/duplicate Content-Length or any
    /// Transfer-Encoding.
    pub fn http_acc_push(a: HttpAcc, data: String, max_len: i64) -> Option<HttpAcc> {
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

    /// Request record passed to legacy HTTPS handlers (headers are not exposed by this profile).
    pub type TlsHttpReq = HashMap<Val, Val> /* record {:body: String, :method: String, :path: String, :query: String} */;

    /// Response record accepted by build-http-resp; invalid status or header values still fail closed to 500.
    pub type TlsHttpResp = HashMap<Val, Val> /* record {:body?: String, :content-type?: String, :status?: AlienVal<(i64, String)>} open */;

    /// Narrow a legacy handler response map into TlsHttpResp, failing closed via :status -1 on wrong field types.
    // local
    fn to_tls_resp<R>(m: HashMap<Symbol, R>) -> TlsHttpResp {
        let st_ok = if (!m.contains_key(sym(":status"))) {
            true
        } else {
            {
                let s = m.get(sym(":status"));
                ((numberp(s) && (!f64p(s))) || stringp(s))
            }
        };
        let b_ok = ((!m.contains_key(sym(":body"))) || stringp(m.get(sym(":body"))));
        let ct_ok = ((!m.contains_key(sym(":content-type"))) || stringp(m.get(sym(":content-type"))));
        if (!(al_truthy(&(st_ok)) && al_truthy(&(b_ok)) && al_truthy(&(ct_ok)))) {
            HashMap::from([(sym(":status"), -1)])
        } else {
            let r0 = if m.contains_key(sym(":status")) {
                {
                    let s = m.get(sym(":status"));
                    if stringp(s) {
                        HashMap::from([(sym(":status"), s)])
                    } else if (numberp(s) && (!f64p(s)) && (s >= 100) && (s <= 999)) {
                        HashMap::from([(sym(":status"), (s as i64))])
                    } else {
                        HashMap::from([(sym(":status"), -1)])
                    }
                }
            } else {
                HashMap::from([(sym(":status"), 200)])
            };
            let r1 = if m.contains_key(sym(":body")) {
                {
                    let b = m.get(sym(":body"));
                    if stringp(b) {
                        map_put(r0, sym(":body"), b)
                    } else {
                        r0
                    }
                }
            } else {
                r0
            };
            let r2 = if m.contains_key(sym(":content-type")) {
                {
                    let c = m.get(sym(":content-type"));
                    if stringp(c) {
                        map_put(r1, sym(":content-type"), c)
                    } else {
                        r1
                    }
                }
            } else {
                r1
            };
            r2
        }
    }

    /// Dispatch a simple HTTP/1.1 request as a structural record; headers are not exposed by this profile.
    // !caps: !e
    pub fn call_http_handler<R>(handler: impl Fn(TlsHttpReq) -> HashMap<Symbol, R>, data: String) -> TlsHttpResp {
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
        to_tls_resp(handler(HashMap::from([
            (sym(":method"), method),
            (sym(":path"), path),
            (sym(":query"), query),
            (sym(":body"), body)
        ])))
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

    /// Build the HTTP/1.1 response. A status outside 100..999 (integer or three-digit string) or a Content-Type
    /// that is not one header field value becomes a 500, so handler output that echoes request data can never
    /// split the response or inject headers.
    pub fn build_http_resp(resp: TlsHttpResp) -> String {
        let status = (if resp.contains_key(sym(":status")) { resp.get(sym(":status")) } else { 200 });
        let body = (if resp.contains_key(sym(":body")) { resp.get(sym(":body")) } else { "" });
        let ct = if resp.contains_key(sym(":content-type")) {
            resp.get(sym(":content-type"))
        } else {
            "text/plain"
        };
        let code = (if (numberp(status) && (status >= 100) && (status <= 999)) { status } else { (if (stringp(status) &&
            (status.len() == 3) &&
            al_truthy(&(http_digits_ok(status, 0))) &&
            (!(al_at(status, 0) == 48))) { decimal_at(status, 0, 0) } else { -1 }) });
        if ((code > 0) && (ct.len() > 0) && al_truthy(&(http_value_ok(ct, 0)))) {
            http_resp_wire(code, ct, body)
        } else {
            http_resp_wire(500, "text/plain", "Internal Server Error")
        }
    }

    /// Find the offset after the HTTP header terminator, or -1 when incomplete.
    pub fn find_http_body_start(resp: String, i: i64) -> i64 {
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
            if al_truthy(&(seen)) {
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
                if al_truthy(&(seen)) {
                    if al_truthy(&(http_ows_only(s, al_wrap((i + 1)), end))) {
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
    pub fn parse_http_content_length(hdrs: String, i: i64, end: i64, found: i64) -> i64 {
        if (i >= end) {
            found
        } else {
            let nl0 = bytes_find_byte(hdrs, i, 10);
            let next_i = (if ((nl0 < 0) || (nl0 >= end)) { end } else { al_wrap((nl0 + 1)) });
            if al_truthy(&(is_cl_header_at(hdrs, i, end, "transfer-encoding:", 0))) {
                -1
            } else if al_truthy(&(is_cl_header_at(hdrs, i, end, "content-length:", 0))) {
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
        } else if al_truthy(&({
            let b = al_at(s, i);
            ((b <= 32) || (b == 127))
        })) {
            None
        } else {
            https_wire_atom_loop(s, al_wrap((i + 1)), n)
        }
    }

    /// Validate that s is non-empty and free of spaces, CR, LF, NUL, and control bytes.
    pub fn https_wire_atom_p(s: String) -> bool {
        (if (s.len() > 0) { https_wire_atom_loop(s, 0, s.len()) } else { None })
    }

    /// A header terminator split across byte-sized chunks is found once, Content-Length completes the request,
    /// empty chunks change nothing, oversized or smuggling-shaped headers fail, and CR/LF never reaches a
    /// request or response line.
    pub fn https_self_check() -> bool {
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
                                                                                if al_truthy(&(https_wire_atom_p("/ok?x=1"))) {
                                                                                    (
                                                                                        (!(al_truthy(&(https_wire_atom_p("/a\r\nX: y"))))) &&
                                                                                        (!(al_truthy(&(https_wire_atom_p("GE T")))))
                                                                                    )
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

    /// Format an HTTP Host header value from sni, wrapping bare IPv6 literals in brackets per RFC 9110.
    pub fn https_host_header(sni: String) -> String {
        if ((bytes_find_byte(sni, 0, 58) >= 0) &&
            (!((sni.len() >= 2) && (al_at(sni, 0) == 91) && (al_at(sni, al_wrap((sni.len() - 1))) == 93)))) {
            concat("[", sni, "]")
        } else {
            sni
        }
    }

}

