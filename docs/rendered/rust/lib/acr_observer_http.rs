// [Alien pure view (rust) | 21 fns, 1 structs | 0 effectful]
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
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_observer_http {
    // export: queryparamres, qpmissing, qpfound, qpduplicate, parse-nonneg-i64, parse-pos-i64, const-time-eq-p, origin-loopback-syntax-p, allowed-origin-p, host-header-ok-p, parse-unique-query-param, json-escape-str, json-str, html-escape-str, bytes-to-hex

    /// Result of parsing a unique HTTP query parameter (distinguishing missing, found, and duplicate).
    #[derive(Debug, Clone, PartialEq)]
    pub enum QueryParamRes {
        QpMissing,
        QpFound(String),
        QpDuplicate,
    }

    /// Convert a 4-bit nibble 0..15 into its lowercase hexadecimal ASCII character.
    // local
    fn hex_digit(n: i64) -> String {
        bytes_byte((if (n < 10) { al_wrap((48 + n)) } else { al_wrap((87 + n)) }))
    }

    /// Escape a single byte according to RFC 8259 JSON string rules.
    // local
    fn json_escape_byte(b: i64) -> String {
        if (b == 34) {
            "\\\""
        } else if (b == 92) {
            "\\\\"
        } else if (b == 8) {
            "\\b"
        } else if (b == 12) {
            "\\f"
        } else if (b == 10) {
            "\\n"
        } else if (b == 13) {
            "\\r"
        } else if (b == 9) {
            "\\t"
        } else if (b < 32) {
            concat("\\u00", hex_digit((b >> 4)), hex_digit((b & 15)))
        } else {
            bytes_byte(b)
        }
    }

    /// Tail-recursively escape bytes of s for RFC 8259 JSON string output.
    // local
    fn json_escape_loop(s: String, i: i64, n: i64, acc: Vec<String>) -> String {
        if (i >= n) {
            bytes_concat(reverse(acc))
        } else {
            json_escape_loop(s, al_wrap((i + 1)), n, cons(json_escape_byte(al_at(s, i)), acc))
        }
    }

    /// Escape string s for safe embedding inside double-quoted RFC 8259 JSON strings.
    pub fn json_escape_str(s: String) -> String {
        json_escape_loop(s, 0, s.len(), None)
    }

    /// Wrap string s in double quotes with full RFC 8259 JSON escaping.
    pub fn json_str(s: String) -> String {
        concat("\"", json_escape_str(s), "\"")
    }

    /// Escape a single byte for safe HTML text and attribute rendering (XSS prevention).
    // local
    fn html_escape_byte(b: i64) -> String {
        if (b == 38) {
            "&amp;"
        } else if (b == 60) {
            "&lt;"
        } else if (b == 62) {
            "&gt;"
        } else if (b == 34) {
            "&quot;"
        } else if (b == 39) {
            "&#39;"
        } else {
            bytes_byte(b)
        }
    }

    /// Tail-recursively escape bytes of s for HTML XSS safety.
    // local
    fn html_escape_loop(s: String, i: i64, n: i64, acc: Vec<String>) -> String {
        if (i >= n) {
            bytes_concat(reverse(acc))
        } else {
            html_escape_loop(s, al_wrap((i + 1)), n, cons(html_escape_byte(al_at(s, i)), acc))
        }
    }

    /// Escape HTML metacharacters (&, <, >, ", ') to prevent XSS injection.
    pub fn html_escape_str(s: String) -> String {
        html_escape_loop(s, 0, s.len(), None)
    }

    /// Encode raw binary bytes as a lowercase hexadecimal string.
    // local
    fn bytes_to_hex_loop(b: String, i: i64, n: i64, acc: Vec<String>) -> String {
        if (i >= n) {
            bytes_concat(reverse(acc))
        } else {
            let v = al_at(b, i);
            bytes_to_hex_loop(b, al_wrap((i + 1)), n, cons(hex_digit((v & 15)), cons(hex_digit((v >> 4)), acc)))
        }
    }

    /// Encode raw bytes as lowercase hexadecimal (two characters per byte, high nibble first).
    pub fn bytes_to_hex(b: String) -> String {
        bytes_to_hex_loop(b, 0, b.len(), None)
    }

    /// Constant-time byte comparison loop accumulating XOR differences across all bytes.
    // local
    fn const_time_eq_loop(a: String, b: String, i: i64, n: i64, diff: i64) -> bool {
        if (i >= n) {
            (diff == 0)
        } else {
            const_time_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))
        }
    }

    /// Constant-time equality check for non-empty secret tokens; returns nil if empty or length differs.
    pub fn const_time_eq_p(a: String, b: String) -> bool {
        let na = a.len();
        let nb = b.len();
        if ((na <= 0) || (!(na == nb))) {
            None
        } else {
            const_time_eq_loop(a, b, 0, na, 0)
        }
    }

    /// Parse a non-negative base-10 ASCII integer strictly within signed 61-bit fixnum (<= 2^60 - 1).
    /// Returns -1 on non-digit bytes or overflow (never wraps 2^61 + 1 to 1).
    // local
    fn parse_nonneg_i64_loop(s: String, i: i64, n: i64, acc: i64) -> i64 {
        if (i >= n) {
            acc
        } else {
            let c = al_at(s, i);
            if ((c < 48) || (c > 57)) {
                -1
            } else {
                let d = al_wrap((c - 48));
                if ((acc > 115292150460684697) || ((acc == 115292150460684697) && (d > 5))) {
                    -1
                } else {
                    parse_nonneg_i64_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + d)))
                }
            }
        }
    }

    /// Parse s as a non-negative 61-bit fixnum, returning -1 on empty, non-decimal, or overflow.
    pub fn parse_nonneg_i64(s: String) -> i64 {
        if (s.len() <= 0) {
            -1
        } else {
            parse_nonneg_i64_loop(s, 0, s.len(), 0)
        }
    }

    /// Parse s as a strictly positive 61-bit fixnum (1 .. 2^60 - 1), returning -1 on invalid/overflow.
    pub fn parse_pos_i64(s: String) -> i64 {
        let v = parse_nonneg_i64(s);
        if (v <= 0) {
            -1
        } else {
            v
        }
    }

    /// Validate that an Origin header (if non-empty) has valid loopback http:// syntax with port 1..65535.
    pub fn origin_loopback_syntax_p(origin: String) -> bool {
        let n = origin.len();
        if (n == 0) {
            true
        } else {
            let port_str = (if ((n > 17) &&
                ((&origin[0..17] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "http://127.0.0.1:")) { (&origin[17..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { (if ((n > 17) &&
                ((&origin[0..17] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "http://localhost:")) { (&origin[17..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { (if ((n > 13) &&
                ((&origin[0..13] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "http://[::1]:")) { (&origin[13..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */) } else { (if ((origin == "http://127.0.0.1") || (origin == "http://localhost") || (origin == "http://[::1]")) { "80" } else { "" }) }) }) });
            let p = parse_pos_i64(port_str);
            ((p >= 1) && (p <= 65535))
        }
    }

    /// Validate that an Origin header (if non-empty) exactly matches our bound loopback HTTP origin.
    pub fn allowed_origin_p(origin: String, http_port: i64) -> bool {
        if (origin.len() == 0) {
            true
        } else if ((http_port <= 0) || (http_port > 65535)) {
            None
        } else {
            let pstr = http_port.to_string();
            (
                (origin == concat("http://127.0.0.1:", pstr)) ||
                (
                    (origin == concat("http://localhost:", pstr)) ||
                    (
                        (origin == concat("http://[::1]:", pstr)) ||
                        (
                            (http_port == 80) &&
                            (
                                (origin == "http://127.0.0.1") ||
                                ((origin == "http://localhost") || (origin == "http://[::1]"))
                            )
                        )
                    )
                )
            )
        }
    }

    /// Accept a non-empty loopback Host (127.0.0.1, localhost, [::1], optional port 1..65535) so a
    /// DNS-rebinding page (Host: attacker.example) cannot read the dashboard, its kill token, or the JSON APIs.
    // local
    fn loopback_host_p(host0: String) -> bool {
        let host = string_downcase(host0);
        let n = host.len();
        let c = (if al_truthy(&(string_eq_at(host, 0, "127.0.0.1"))) { 9 } else { (if al_truthy(&(string_eq_at(host, 0, "localhost"))) { 9 } else { (if al_truthy(&(string_eq_at(host, 0, "[::1]"))) { 5 } else { -1 }) }) });
        (
            (c >= 0) &&
            (
                (n == c) ||
                (
                    (al_at(host, c) == 58) &&
                    (
                        (parse_pos_i64((&host[al_wrap((c + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) <= 65535) &&
                        (parse_pos_i64((&host[al_wrap((c + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) > 0)
                    )
                )
            )
        )
    }

    /// Accept an absent Host field (HTTP/1.0, already gated by the HTTP parser) or a loopback one, and refuse
    /// an explicitly empty "Host:" value, which carries no authority the loopback check could vouch for.
    pub fn host_header_ok_p(present: bool, host: String) -> bool {
        if (!al_truthy(&(present))) {
            true
        } else {
            (if (host.len() > 0) { loopback_host_p(host) } else { None })
        }
    }

    /// Scan an entire HTTP query string for key, detecting missing, unique, or duplicate occurrences.
    // local
    fn find_unique_query_param_loop(q: String, pos: i64, qlen: i64, key: String, klen: i64, prefix: String, plen: i64, found: bool, val: String) -> QueryParamRes {
        if (pos >= qlen) {
            if al_truthy(&(found)) {
                acr_observer_http::QueryParamRes::QpFound(val)
            } else {
                acr_observer_http::QueryParamRes::QpMissing
            }
        } else {
            let amp = string_find(q, "&", pos);
            let seg_end = (if (amp >= 0) { amp } else { qlen });
            let seg_len = al_wrap((seg_end - pos));
            let next_pos = (if (amp >= 0) { al_wrap((amp + 1)) } else { qlen });
            let is_kv = (
                (seg_len >= plen) &&
                ((&q[pos..al_wrap((pos + plen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == prefix)
            );
            let is_bare = (
                (seg_len == klen) &&
                ((&q[pos..seg_end] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == key)
            );
            if (al_truthy(&(is_kv)) || al_truthy(&(is_bare))) {
                if al_truthy(&(found)) {
                    acr_observer_http::QueryParamRes::QpDuplicate
                } else {
                    find_unique_query_param_loop(q, next_pos, qlen, key, klen, prefix, plen, true, if al_truthy(&(is_kv)) {
                        (&q[al_wrap((pos + plen))..seg_end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    } else {
                        ""
                    })
                }
            } else {
                find_unique_query_param_loop(q, next_pos, qlen, key, klen, prefix, plen, found, val)
            }
        }
    }

    /// Extract a unique query parameter value for key, returning QpDuplicate if repeated.
    pub fn parse_unique_query_param(q: String, key: String) -> QueryParamRes {
        let prefix = concat(key, "=");
        find_unique_query_param_loop(q, 0, q.len(), key, key.len(), prefix, prefix.len(), None, "")
    }

}

