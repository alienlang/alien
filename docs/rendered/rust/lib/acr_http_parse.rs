// [Alien pure view (rust) | 92 fns, 2 structs | 21 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_http_parse {
    // export: httpheaders, httpcfg, httpparsereq, tcpreq, rdres, statusline, hdrstate, tlshdrres, tlshdrok, tlshdrerr, tlsbufres, tlsbufok, tlsbuftoolarge, tlsbuferr, format-status-line, int-to-hex, starts-with-p, wire-atom-p, sanitize-hdr-str, format-headers-tracked, parse-status-line, read-header-block, read-until-eof-loop, tls-read-header-block, tls-read-exact-body, tls-read-chunked-loop, tls-read-until-eof-loop, read-http-request, tls-read-http-request, http-ascii-lower, http-trim-ows, http-parse-nonneg-int, http-eq-ci-slice-p, http-token-range-p, http-header-has-token-ci-p, http-should-keep-alive-p, http-head-framing-ok-p, http-parse-headers, http-read-exact-body, http-read-chunked

    use acr_net as net;

    use acr_tls as tls;

    use acr_http_tls_buf::*;

    /// Parsed HTTP/1.1 header map: lowercase field names mapped to a string or (for repeated Set-Cookie) a list.
    pub type HttpHeaders = HashMap<String, AlienVal<(String, Vec<String>)>>;

    /// Per-server HTTP/1.1 connection and framing configuration.
    pub type HttpCfg = HashMap<Val, Val> /* record {:max-body-bytes: i64, :max-header-bytes: i64, :max-keep-alive-requests: i64, :read-timeout-ms: i64, :write-timeout-ms: i64} */;

    /// Parsed HTTP/1.1 server request produced by plain TCP and TLS 1.3 request readers.
    pub type HttpParseReq = HashMap<Val, Val> /* record {:body: String, :fd: i64, :headers: HttpHeaders, :keep-alive: bool, :method: String, :path: String, :query: String, :tls-conn?: tls::Tlsconnection, :version: String, :write-timeout-ms: i64} */;

    /// Reader result #(tag value rest): tag is 'ok or an error tag, value the bytes read (or the error
    /// detail), and rest the bytes already buffered past them.
    pub type RdRes = (Symbol, String, String);

    /// Parsed request line #(tag method path query version); an 'err result carries its detail as method.
    pub type ReqLine = (Symbol, String, String, String, String);

    /// Parsed status line #(tag version status reason); an 'err result carries its detail as version.
    pub type StatusLine = (Symbol, String, i64, String);

    /// Header serialization state #(reversed-chunks has-content-length has-connection has-te has-host).
    pub type HdrState = (Vec<String>, bool, bool, bool, bool);

    /// Result of reading an HTTP header block over TLS 1.3 (threading latest TLSConnection).
    #[derive(Debug, Clone, PartialEq)]
    pub enum TlsHdrRes {
        TlsHdrOk(tls::Tlsconnection, String, String),
        TlsHdrErr(tls::Tlsconnection, Symbol, String),
    }

    /// Result of reading a body/chunked body/line over TLS 1.3 (threading latest TLSConnection).
    #[derive(Debug, Clone, PartialEq)]
    pub enum TlsBufRes {
        TlsBufOk(tls::Tlsconnection, String, String),
        TlsBufTooLarge(tls::Tlsconnection, String),
        TlsBufErr(tls::Tlsconnection, String),
    }

    /// Returns t if ASCII byte b is HTTP optional whitespace (SP, HTAB, CR, LF).
    // local
    fn ows_byte_p(b: i64) -> bool {
        ((b == 32) || ((b == 9) || ((b == 13) || (b == 10))))
    }

    /// Scans forward from i to find the first uppercase ASCII letter 'A'..'Z', or returns n.
    // local
    fn find_upper_loop(s: String, i: i64, n: i64) -> i64 {
        if (i >= n) {
            n
        } else if al_truthy(&({
            let b = al_at(s, i);
            ((b >= 65) && (b <= 90))
        })) {
            i
        } else {
            find_upper_loop(s, al_wrap((i + 1)), n)
        }
    }

    /// Builds lowercased byte chunks for s[i..n), copying unchanged runs as slices.
    // local
    fn lower_chunks_loop(s: String, i: i64, n: i64, acc: Vec<String>) -> String {
        if (i >= n) {
            bytes_concat(reverse(acc))
        } else {
            let u = find_upper_loop(s, i, n);
            if (u >= n) {
                bytes_concat(
                    reverse(
                        if (n > i) {
                            cons((&s[i..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                        } else {
                            acc
                        }
                    )
                )
            } else {
                let acc1 = if (u > i) {
                    cons((&s[i..u] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
                } else {
                    acc
                };
                let lb = bytes_byte(al_wrap((al_at(s, u) + 32)));
                lower_chunks_loop(s, al_wrap((u + 1)), n, cons(lb, acc1))
            }
        }
    }

    /// Converts ASCII uppercase letters in s to lowercase, returning s zero-copy if already lowercase.
    // local
    fn ascii_lower(s: String) -> String {
        let n = s.len();
        let u = find_upper_loop(s, 0, n);
        if (u >= n) {
            s
        } else {
            lower_chunks_loop(s, 0, n, None)
        }
    }

    /// Advances index i past leading HTTP optional whitespace.
    // local
    fn trim_left_idx(s: String, i: i64, n: i64) -> i64 {
        if ((i >= n) || (!(al_truthy(&(ows_byte_p(al_at(s, i))))))) {
            i
        } else {
            trim_left_idx(s, al_wrap((i + 1)), n)
        }
    }

    /// Retreats index hi past trailing HTTP optional whitespace.
    // local
    fn trim_right_idx(s: String, lo: i64, hi: i64) -> i64 {
        if ((hi <= lo) || (!(al_truthy(&(ows_byte_p(al_at(s, al_wrap((hi - 1))))))))) {
            hi
        } else {
            trim_right_idx(s, lo, al_wrap((hi - 1)))
        }
    }

    /// Trims leading and trailing HTTP optional whitespace from s.
    // local
    fn trim_ows(s: String) -> String {
        let n = s.len();
        let lo = trim_left_idx(s, 0, n);
        let hi = trim_right_idx(s, lo, n);
        if ((lo == 0) && (hi == n)) {
            s
        } else {
            (&s[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Parses non-empty ASCII decimal digits into a non-negative i64, or returns -1 on error.
    /// Rejects any value above the 61-bit fixnum maximum 1152921504606846975 instead of wrapping.
    // local
    fn parse_uint_loop(s: String, i: i64, n: i64, acc: i64) -> i64 {
        if (i >= n) {
            acc
        } else {
            let b = al_at(s, i);
            if ((b < 48) || (b > 57)) {
                -1
            } else {
                let d = al_wrap((b - 48));
                if ((acc > 115292150460684697) || ((acc == 115292150460684697) && (d > 5))) {
                    -1
                } else {
                    parse_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + d)))
                }
            }
        }
    }

    /// Parses a trimmed non-negative decimal integer string, returning -1 on invalid input.
    // local
    fn parse_nonneg_int(raw: String) -> i64 {
        let s = trim_ows(raw);
        let n = s.len();
        if (n == 0) {
            -1
        } else {
            parse_uint_loop(s, 0, n, 0)
        }
    }

    /// Converts an ASCII hex digit byte to 0..15, or returns -1 if not a hex digit.
    // local
    fn hex_digit_val(b: i64) -> i64 {
        if ((b >= 48) && (b <= 57)) {
            al_wrap((b - 48))
        } else if ((b >= 97) && (b <= 102)) {
            al_wrap((b - 87))
        } else if ((b >= 65) && (b <= 70)) {
            al_wrap((b - 55))
        } else {
            -1
        }
    }

    /// Returns t if byte b is a control byte other than HTAB (never valid in field values or chunk extensions).
    // local
    fn ctl_byte_p(b: i64) -> bool {
        (((b < 32) && (!(b == 9))) || (b == 127))
    }

    /// Fast-path four visible ASCII bytes at once; anything else goes through the exact CTL check.
    /// With all input high bits clear, neither subtracting 0x20 after setting the high bits nor
    /// adding 1 can carry between byte lanes. The two tests require each lane to be in [32, 126].
    // local
    fn visible_ascii_word_p(w: i64) -> bool {
        let high = 2155905152;
        (
            ((w & high) == 0) &&
            (
                ((al_wrap(((w | high) - 538976288)) & high) == high) &&
                ((al_wrap((w + 16843009)) & high) == 0)
            )
        )
    }

    /// Returns t if s[i..n) holds no control bytes other than HTAB (obs-text remains valid).
    // local
    fn no_ctl_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if ((al_wrap((i + 4)) <= n) && al_truthy(&(visible_ascii_word_p(bytes_u32_at(s, i))))) {
            no_ctl_loop(s, al_wrap((i + 4)), n)
        } else if al_truthy(&(ctl_byte_p(al_at(s, i)))) {
            None
        } else {
            no_ctl_loop(s, al_wrap((i + 1)), n)
        }
    }

    /// Validates the text after chunk-size digits: end of line, or optional SP/HTAB then a ';' extension.
    /// Trailing whitespace without an extension and any junk byte are rejected (RFC 9112 7.1).
    // local
    fn chunk_ext_ok_p(s: String, i: i64, n: i64, saw_ws: bool) -> bool {
        if (i >= n) {
            (!al_truthy(&(saw_ws)))
        } else {
            let b = al_at(s, i);
            if ((b == 32) || (b == 9)) {
                chunk_ext_ok_p(s, al_wrap((i + 1)), n, true)
            } else if (b == 59) {
                no_ctl_loop(s, al_wrap((i + 1)), n)
            } else {
                None
            }
        }
    }

    /// Parses leading ASCII hex digits of a chunk-size line, returning -1 on invalid framing or a size
    /// above 2^60-1 so a lenient front end and this parser can never disagree on chunk boundaries.
    // local
    fn parse_hex_loop(s: String, i: i64, n: i64, acc: i64, digits: i64) -> i64 {
        if (i >= n) {
            if (digits > 0) {
                acc
            } else {
                -1
            }
        } else {
            let v = hex_digit_val(al_at(s, i));
            if (v >= 0) {
                if (acc > 72057594037927935) {
                    -1
                } else {
                    parse_hex_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 16)) + v)), al_wrap((digits + 1)))
                }
            } else if ((digits > 0) && al_truthy(&(chunk_ext_ok_p(s, i, n, None)))) {
                acc
            } else {
                -1
            }
        }
    }

    /// Parses an HTTP/1.1 chunk-size line strictly (1*HEXDIG with an optional ';ext'), returning -1 on error.
    // local
    fn parse_hex_int(s: String) -> i64 {
        let n = s.len();
        if (n == 0) {
            -1
        } else {
            parse_hex_loop(s, 0, n, 0, 0)
        }
    }

    /// Encodes a single 0..15 nibble into its lowercase ASCII hex byte string.
    // local
    fn nibble_to_hex(d: i64) -> String {
        bytes_byte((if (d < 10) { al_wrap((48 + d)) } else { al_wrap((87 + d)) }))
    }

    /// Builds reversed lowercase hex digit chunks for positive integer n.
    // local
    fn int_to_hex_loop(n: i64, acc: Vec<String>) -> String {
        if (n == 0) {
            bytes_concat(acc)
        } else {
            int_to_hex_loop(al_div(n, 16), cons(nibble_to_hex(al_mod(n, 16)), acc))
        }
    }

    /// Formats a non-negative integer as a lowercase hexadecimal string.
    pub fn int_to_hex(n: i64) -> String {
        if (n <= 0) {
            "0"
        } else {
            int_to_hex_loop(n, None)
        }
    }

    /// Returns t if string s begins with prefix.
    pub fn starts_with_p(s: String, prefix: String) -> bool {
        let ns = s.len();
        let np = prefix.len();
        (if (np <= ns) { string_eq_at(s, 0, prefix) } else { None })
    }

    /// Returns the standard HTTP/1.1 reason phrase for status code.
    // local
    fn status_reason(code: i64) -> String {
        match code {
            200 => {
                "OK"
            }
            201 => {
                "Created"
            }
            202 => {
                "Accepted"
            }
            204 => {
                "No Content"
            }
            301 => {
                "Moved Permanently"
            }
            302 => {
                "Found"
            }
            304 => {
                "Not Modified"
            }
            307 => {
                "Temporary Redirect"
            }
            308 => {
                "Permanent Redirect"
            }
            400 => {
                "Bad Request"
            }
            401 => {
                "Unauthorized"
            }
            403 => {
                "Forbidden"
            }
            404 => {
                "Not Found"
            }
            405 => {
                "Method Not Allowed"
            }
            408 => {
                "Request Timeout"
            }
            409 => {
                "Conflict"
            }
            413 => {
                "Content Too Large"
            }
            422 => {
                "Unprocessable Content"
            }
            429 => {
                "Too Many Requests"
            }
            431 => {
                "Request Header Fields Too Large"
            }
            500 => {
                "Internal Server Error"
            }
            501 => {
                "Not Implemented"
            }
            502 => {
                "Bad Gateway"
            }
            503 => {
                "Service Unavailable"
            }
            504 => {
                "Gateway Timeout"
            }
            _ => {
                "OK"
            }
        }
    }

    /// Returns a pre-formatted HTTP/1.1 status line for common status codes, or formats one on demand.
    pub fn format_status_line(code: i64) -> String {
        match code {
            200 => {
                "HTTP/1.1 200 OK\r\n"
            }
            201 => {
                "HTTP/1.1 201 Created\r\n"
            }
            202 => {
                "HTTP/1.1 202 Accepted\r\n"
            }
            204 => {
                "HTTP/1.1 204 No Content\r\n"
            }
            301 => {
                "HTTP/1.1 301 Moved Permanently\r\n"
            }
            302 => {
                "HTTP/1.1 302 Found\r\n"
            }
            304 => {
                "HTTP/1.1 304 Not Modified\r\n"
            }
            400 => {
                "HTTP/1.1 400 Bad Request\r\n"
            }
            401 => {
                "HTTP/1.1 401 Unauthorized\r\n"
            }
            403 => {
                "HTTP/1.1 403 Forbidden\r\n"
            }
            404 => {
                "HTTP/1.1 404 Not Found\r\n"
            }
            405 => {
                "HTTP/1.1 405 Method Not Allowed\r\n"
            }
            413 => {
                "HTTP/1.1 413 Content Too Large\r\n"
            }
            431 => {
                "HTTP/1.1 431 Request Header Fields Too Large\r\n"
            }
            500 => {
                "HTTP/1.1 500 Internal Server Error\r\n"
            }
            503 => {
                "HTTP/1.1 503 Service Unavailable\r\n"
            }
            _ => {
                concat("HTTP/1.1 ", code.to_string(), " ", status_reason(code), "\r\n")
            }
        }
    }

    /// Case-insensitive ASCII equality check of raw[lo..hi) against lowercase literal target.
    // local
    fn eq_ci_slice_loop(raw: String, lo: i64, target: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else {
            let b0 = al_at(raw, al_wrap((lo + i)));
            let b = (if ((b0 >= 65) && (b0 <= 90)) { al_wrap((b0 + 32)) } else { b0 });
            if (b == al_at(target, i)) {
                eq_ci_slice_loop(raw, lo, target, al_wrap((i + 1)), n)
            } else {
                None
            }
        }
    }

    /// Returns t if raw[lo..hi) equals lowercase ASCII string target case-insensitively.
    // local
    fn eq_ci_slice_p(raw: String, lo: i64, hi: i64, target: String) -> bool {
        let n = target.len();
        if (al_wrap((hi - lo)) == n) {
            al_or(string_eq_at(raw, lo, target), || eq_ci_slice_loop(raw, lo, target, 0, n))
        } else {
            None
        }
    }

    /// Canonicalizes common HTTP header names from raw[lo..hi) without allocating lowercase copies.
    // local
    fn intern_header_name(raw: String, lo: i64, hi: i64) -> String {
        let n = al_wrap((hi - lo));
        if (n == 4) {
            if al_truthy(&(eq_ci_slice_p(raw, lo, hi, "host"))) {
                "host"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 6) {
            if al_truthy(&(eq_ci_slice_p(raw, lo, hi, "accept"))) {
                "accept"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 10) {
            if al_truthy(&(eq_ci_slice_p(raw, lo, hi, "connection"))) {
                "connection"
            } else if al_truthy(&(eq_ci_slice_p(raw, lo, hi, "user-agent"))) {
                "user-agent"
            } else if al_truthy(&(eq_ci_slice_p(raw, lo, hi, "set-cookie"))) {
                "set-cookie"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 12) {
            if al_truthy(&(eq_ci_slice_p(raw, lo, hi, "content-type"))) {
                "content-type"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 14) {
            if al_truthy(&(eq_ci_slice_p(raw, lo, hi, "content-length"))) {
                "content-length"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 15) {
            if al_truthy(&(eq_ci_slice_p(raw, lo, hi, "accept-encoding"))) {
                "accept-encoding"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 17) {
            if al_truthy(&(eq_ci_slice_p(raw, lo, hi, "transfer-encoding"))) {
                "transfer-encoding"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else {
            ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        }
    }

    /// Returns t if byte b is an RFC 9110 tchar (field-name and method token constituent).
    // local
    fn tchar_p(b: i64) -> bool {
        (
            ((b >= 97) && (b <= 122)) ||
            (
                ((b >= 65) && (b <= 90)) ||
                (
                    ((b >= 48) && (b <= 57)) ||
                    (
                        (b == 45) ||
                        (
                            (b == 95) ||
                            (
                                (b == 46) ||
                                (
                                    (b == 33) ||
                                    (
                                        (b == 35) ||
                                        (
                                            (b == 36) ||
                                            (
                                                (b == 37) ||
                                                (
                                                    (b == 38) ||
                                                    (
                                                        (b == 39) ||
                                                        ((b == 42) || ((b == 43) || ((b == 94) || ((b == 96) || ((b == 124) || (b == 126))))))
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

    /// Returns t if every byte of s[i..n) is a tchar.
    // local
    fn token_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if al_truthy(&(tchar_p(al_at(s, i)))) {
            token_loop(s, al_wrap((i + 1)), n)
        } else {
            None
        }
    }

    /// Returns t if s[lo..hi) is a non-empty RFC 9110 token.
    // local
    fn token_range_p(s: String, lo: i64, hi: i64) -> bool {
        (if (lo < hi) { token_loop(s, lo, hi) } else { None })
    }

    /// Returns t if s[i..n) has no byte that could split a request line (SP, HTAB, CTL, or DEL).
    // local
    fn atom_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if al_truthy(&({
            let b = al_at(s, i);
            ((b <= 32) || (b == 127))
        })) {
            None
        } else {
            atom_loop(s, al_wrap((i + 1)), n)
        }
    }

    /// Returns t if s is non-empty and safe to place between spaces of an HTTP request line or in Host.
    pub fn wire_atom_p(s: String) -> bool {
        (if stringp(s) { (if (s.len() > 0) { atom_loop(s, 0, s.len()) } else { None }) } else { None })
    }

    /// Returns t if every LF found in s at or after pos is directly preceded by CR.
    // local
    fn lf_paired_loop(s: String, pos: i64) -> bool {
        let i = bytes_find_byte(s, pos, 10);
        if (i < 0) {
            true
        } else if ((i == 0) || (!(al_at(s, al_wrap((i - 1))) == 13))) {
            None
        } else {
            lf_paired_loop(s, al_wrap((i + 1)))
        }
    }

    /// Returns t if every CR found in s[pos..n) is directly followed by LF.
    // local
    fn cr_paired_loop(s: String, pos: i64, n: i64) -> bool {
        let i = bytes_find_byte(s, pos, 13);
        if (i < 0) {
            true
        } else if ((al_wrap((i + 1)) >= n) || (!(al_at(s, al_wrap((i + 1))) == 10))) {
            None
        } else {
            cr_paired_loop(s, al_wrap((i + 1)), n)
        }
    }

    /// Returns t if a request head has no NUL byte and no bare CR or bare LF, so every recipient that
    /// honors bare LF line ends or NUL truncation sees exactly the same field lines as this parser.
    // local
    fn head_framing_ok_p(blk: String) -> bool {
        if (bytes_find_byte(blk, 0, 0) < 0) {
            (if al_truthy(&(cr_paired_loop(blk, 0, blk.len()))) { lf_paired_loop(blk, 0) } else { None })
        } else {
            None
        }
    }

    /// Prefixes ", " separators onto duplicate field values given newest-first, yielding arrival order.
    // local
    fn dup_chunks_loop(rev_extras: Vec<String>, acc: Vec<String>) -> Vec<String> {
        if rev_extras.is_none() {
            acc
        } else {
            dup_chunks_loop(tail(rev_extras), cons(", ", cons(head(rev_extras), acc)))
        }
    }

    /// Rewrites each duplicated field in acc to its values joined by ", " in arrival order; Set-Cookie becomes
    /// a list instead, since a cookie's Expires attribute holds a comma (RFC 9110 5.3).
    // local
    fn merge_dups_loop(acc: HttpHeaders, dups: HashMap<String, Vec<String>>, keys: Vec<String>) -> HttpHeaders {
        if keys.is_none() {
            acc
        } else {
            let k = head(keys);
            let cur = acc.get(k);
            let first = (if stringp(cur) { cur } else { "" });
            let nv = if (k == "set-cookie") {
                cons(first, reverse(dups.get(k)))
            } else {
                bytes_concat(cons(first, dup_chunks_loop(dups.get(k), None)))
            };
            merge_dups_loop(map_put(acc, k, nv), dups, tail(keys))
        }
    }

    /// Parses header lines from raw[pos..n) into a map keyed by interned lowercase names, joining repeated
    /// fields as merge-dups-loop does (repeats are buffered newest-first in dups so joining stays linear).
    /// Enforces strict RFC 9112 5.1 syntax for both requests and responses (rejecting obs-fold, missing colons,
    /// non-token names including whitespace before ':', and CTL bytes in values); reject-dup-host additionally
    /// rejects duplicate Host fields on requests.
    // local
    fn parse_headers_loop(raw: String, pos: i64, n: i64, acc: HttpHeaders, dups: HashMap<String, Vec<String>>, ndups: i64, reject_dup_host: bool) -> Option<HttpHeaders> {
        if (pos >= n) {
            if (ndups == 0) {
                acc
            } else {
                merge_dups_loop(acc, dups, map_keys(dups))
            }
        } else {
            let crlf = string_find(raw, "\r\n", pos);
            let eol = (if (crlf >= 0) { crlf } else { n });
            let next_pos = (if (crlf >= 0) { al_wrap((crlf + 2)) } else { n });
            if (eol == pos) {
                parse_headers_loop(raw, next_pos, n, acc, dups, ndups, reject_dup_host)
            } else {
                let colon = bytes_find_byte(raw, pos, 58);
                if ((colon < 0) ||
                    (colon >= eol) ||
                    (!(al_truthy(&(token_range_p(raw, pos, colon))))) ||
                    (!(al_truthy(&(no_ctl_loop(raw, al_wrap((colon + 1)), eol)))))) {
                    None
                } else {
                    let k = intern_header_name(raw, pos, colon);
                    let vlo = trim_left_idx(raw, al_wrap((colon + 1)), eol);
                    let vhi = trim_right_idx(raw, vlo, eol);
                    let v = if (vlo < vhi) {
                        (&raw[vlo..vhi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    } else {
                        ""
                    };
                    if acc.contains_key(k) {
                        if (al_truthy(&(reject_dup_host)) && (k == "host")) {
                            None
                        } else {
                            parse_headers_loop(raw, next_pos, n, acc, map_put(dups, k, cons(v, (if dups.contains_key(k) { dups.get(k) } else { None }))), al_wrap((ndups + 1)), reject_dup_host)
                        }
                    } else {
                        parse_headers_loop(raw, next_pos, n, map_put(acc, k, v), dups, ndups, reject_dup_host)
                    }
                }
            }
        }
    }

    /// Returns a canonical static method string when raw[lo..hi) matches a common HTTP method.
    // local
    fn intern_method(raw: String, lo: i64, hi: i64) -> String {
        let n = al_wrap((hi - lo));
        if ((n == 3) && al_truthy(&(string_eq_at(raw, lo, "GET")))) {
            "GET"
        } else if ((n == 4) && al_truthy(&(string_eq_at(raw, lo, "POST")))) {
            "POST"
        } else if ((n == 4) && al_truthy(&(string_eq_at(raw, lo, "HEAD")))) {
            "HEAD"
        } else if ((n == 3) && al_truthy(&(string_eq_at(raw, lo, "PUT")))) {
            "PUT"
        } else if ((n == 6) && al_truthy(&(string_eq_at(raw, lo, "DELETE")))) {
            "DELETE"
        } else {
            (&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Returns a canonical static HTTP version string when raw[lo..hi) matches HTTP/1.1 or HTTP/1.0.
    // local
    fn intern_version(raw: String, lo: i64, hi: i64) -> String {
        let n = al_wrap((hi - lo));
        if ((n == 8) && al_truthy(&(string_eq_at(raw, lo, "HTTP/1.1")))) {
            "HTTP/1.1"
        } else if ((n == 8) && al_truthy(&(string_eq_at(raw, lo, "HTTP/1.0")))) {
            "HTTP/1.0"
        } else {
            (&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Returns t if raw[lo..hi) is "HTTP/1." followed by a single minor-version digit.
    // local
    fn http1_version_range_p(raw: String, lo: i64, hi: i64) -> bool {
        if (al_wrap((hi - lo)) == 8) {
            if al_truthy(&(string_eq_at(raw, lo, "HTTP/1."))) {
                {
                    let d = al_at(raw, al_wrap((lo + 7)));
                    ((d >= 48) && (d <= 57))
                }
            } else {
                None
            }
        } else {
            None
        }
    }

    /// Parses a request line in place, recognizing literal GET/HEAD without scanning their method token.
    /// Other methods still require a token, and all targets and versions receive the same checks.
    // local
    fn parse_request_line_range(raw: String, start: i64, n: i64) -> ReqLine {
        let known = (if al_truthy(&(string_eq_at(raw, start, "GET "))) { "GET" } else { (if al_truthy(&(string_eq_at(raw, start, "HEAD "))) { "HEAD" } else { None }) });
        let sp1 = (if known.is_none() { bytes_find_byte(raw, start, 32) } else { al_wrap((start + known.len())) });
        if ((sp1 <= start) || (sp1 >= n)) {
            vec![sym("err"), "bad request line", "", "", ""]
        } else {
            let sp2 = bytes_find_byte(raw, al_wrap((sp1 + 1)), 32);
            if ((sp2 <= al_wrap((sp1 + 1))) || (al_wrap((sp2 + 1)) >= n)) {
                vec![sym("err"), "bad request line", "", "", ""]
            } else {
                let tlo = al_wrap((sp1 + 1));
                if (!(((!known.is_none()) || al_truthy(&(token_range_p(raw, start, sp1)))) &&
                    al_truthy(&(atom_loop(raw, tlo, sp2))) &&
                    al_truthy(&(http1_version_range_p(raw, al_wrap((sp2 + 1)), n))))) {
                    vec![sym("err"), "bad request line", "", "", ""]
                } else {
                    let method = (if known.is_none() { intern_method(raw, start, sp1) } else { known });
                    let qidx = bytes_find_byte(raw, tlo, 63);
                    let has_q = ((qidx >= tlo) && (qidx < sp2));
                    let path = if al_truthy(&(has_q)) {
                        (&raw[tlo..qidx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    } else {
                        (&raw[tlo..sp2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    };
                    let query = if al_truthy(&(has_q)) {
                        (&raw[al_wrap((qidx + 1))..sp2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    } else {
                        ""
                    };
                    let version = intern_version(raw, al_wrap((sp2 + 1)), n);
                    vec![sym("ok"), method, path, query, version]
                }
            }
        }
    }

    /// Returns t if s[lo..hi) is an exact 3-digit HTTP status code in 100..999.
    // local
    fn status_code_digits_p(s: String, lo: i64, hi: i64) -> bool {
        if (al_wrap((hi - lo)) == 3) {
            {
                let d0 = al_at(s, lo);
                let d1 = al_at(s, al_wrap((lo + 1)));
                let d2 = al_at(s, al_wrap((lo + 2)));
                ((d0 >= 49) && ((d0 <= 57) && ((d1 >= 48) && ((d1 <= 57) && ((d2 >= 48) && (d2 <= 57))))))
            }
        } else {
            None
        }
    }

    /// Parses an HTTP/1.x status line strictly into #('ok version status reason) or #('err detail 0 "").
    pub fn parse_status_line(line: String) -> StatusLine {
        let n = line.len();
        let sp1 = bytes_find_byte(line, 0, 32);
        if ((sp1 <= 0) || (!(al_truthy(&(http1_version_range_p(line, 0, sp1)))))) {
            vec![sym("err"), "bad status line", 0, ""]
        } else {
            let sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32);
            let code_lo = al_wrap((sp1 + 1));
            let code_hi = (if (sp2 >= 0) { sp2 } else { n });
            let rlo = (if (sp2 >= 0) { al_wrap((sp2 + 1)) } else { n });
            if ((!(al_truthy(&(status_code_digits_p(line, code_lo, code_hi))))) ||
                (!(al_truthy(&(no_ctl_loop(line, rlo, n)))))) {
                vec![sym("err"), "invalid status code", 0, ""]
            } else {
                let code = al_wrap((al_wrap((al_wrap((al_at(line, code_lo) - 48)) * 100)) + al_wrap((al_wrap((al_wrap((al_at(line, al_wrap((code_lo + 1))) - 48)) * 10)) + al_wrap((al_at(line, al_wrap((code_lo + 2))) - 48))))));
                vec![
                    sym("ok"),
                    intern_version(line, 0, sp1),
                    code,
                    if (rlo < n) {
                        (&line[rlo..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    } else {
                        ""
                    }
                ]
            }
        }
    }

    /// Scans comma-separated HTTP header tokens in val[pos..n) for an exact case-insensitive match to target-lower.
    // local
    fn header_has_token_ci_loop(val: String, pos: i64, n: i64, target_lower: String) -> bool {
        if (pos >= n) {
            None
        } else {
            let comma = bytes_find_byte(val, pos, 44);
            let seg_end = (if (comma >= 0) { comma } else { n });
            let lo = trim_left_idx(val, pos, seg_end);
            let hi = trim_right_idx(val, lo, seg_end);
            if al_truthy(&(eq_ci_slice_p(val, lo, hi, target_lower))) {
                true
            } else if (comma < 0) {
                None
            } else {
                header_has_token_ci_loop(val, al_wrap((comma + 1)), n, target_lower)
            }
        }
    }

    /// Returns t if comma-separated HTTP header value val contains exact token target-lower (case-insensitive).
    // local
    fn header_has_token_ci_p(val: String, target_lower: String) -> bool {
        header_has_token_ci_loop(val, 0, val.len(), target_lower)
    }

    /// Determines whether an HTTP connection should be kept alive given version and lowercased headers.
    // local
    fn should_keep_alive_p(version: String, headers: HttpHeaders) -> bool {
        let conn0 = (if headers.contains_key("connection") { headers.get("connection") } else { "" });
        let conn = (if stringp(conn0) { conn0 } else { "" });
        if (conn.len() == 0) {
            (!(version == "HTTP/1.0"))
        } else if ((conn == "keep-alive") || (conn == "Keep-Alive")) {
            true
        } else if ((conn == "close") || (conn == "Close")) {
            None
        } else if al_truthy(&(header_has_token_ci_p(conn, "close"))) {
            None
        } else if (version == "HTTP/1.0") {
            header_has_token_ci_p(conn, "keep-alive")
        } else {
            true
        }
    }

    /// Accepts URI unreserved and sub-delimiter bytes; duplicate Host lines are rejected separately.
    // local
    fn host_name_byte_p(b: i64) -> bool {
        (
            ((b >= 65) && (b <= 90)) ||
            (
                ((b >= 97) && (b <= 122)) ||
                (
                    ((b >= 48) && (b <= 57)) ||
                    (
                        (b == 45) ||
                        (
                            (b == 46) ||
                            (
                                (b == 95) ||
                                (
                                    (b == 126) ||
                                    (
                                        (b == 33) ||
                                        (
                                            (b == 36) ||
                                            (
                                                (b == 38) ||
                                                (
                                                    (b == 39) ||
                                                    (
                                                        (b == 40) ||
                                                        ((b == 41) || ((b == 42) || ((b == 43) || ((b == 44) || ((b == 59) || (b == 61))))))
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

    /// Validates a URI registered name in place, including well-formed percent escapes.
    // local
    fn host_name_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else {
            let b = al_at(s, i);
            if al_truthy(&(host_name_byte_p(b))) {
                host_name_loop(s, al_wrap((i + 1)), n)
            } else if (b == 37) {
                if (al_wrap((i + 2)) < n) {
                    if (hex_digit_val(al_at(s, al_wrap((i + 1)))) >= 0) {
                        if (hex_digit_val(al_at(s, al_wrap((i + 2)))) >= 0) {
                            host_name_loop(s, al_wrap((i + 3)), n)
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

    /// Checks a URI port's decimal syntax without imposing a machine-integer limit on the grammar.
    // local
    fn host_port_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else {
            {
                let b = al_at(s, i);
                if (b >= 48) {
                    (if (b <= 57) { host_port_loop(s, al_wrap((i + 1)), n) } else { None })
                } else {
                    None
                }
            }
        }
    }

    /// Checks the nonempty address suffix of an IPvFuture literal.
    // local
    fn host_future_address_loop(s: String, i: i64, end: i64) -> bool {
        if (i >= end) {
            true
        } else {
            {
                let b = al_at(s, i);
                if al_truthy(&(al_or(host_name_byte_p(b), || (b == 58)))) {
                    host_future_address_loop(s, al_wrap((i + 1)), end)
                } else {
                    None
                }
            }
        }
    }

    /// Checks the hex version before the separating dot in a bracketed IPvFuture literal.
    // local
    fn host_future_version_loop(s: String, i: i64, end: i64) -> bool {
        if (i < end) {
            {
                let b = al_at(s, i);
                if (hex_digit_val(b) >= 0) {
                    host_future_version_loop(s, al_wrap((i + 1)), end)
                } else if (b == 46) {
                    if (i > 2) {
                        if (al_wrap((i + 1)) < end) {
                            host_future_address_loop(s, al_wrap((i + 1)), end)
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
    }

    /// Reuses TLS's IPv6 parser via exact IP identity matching rather than accepting malformed literals.
    // local
    fn host_ip_literal_p(s: String, end: i64) -> bool {
        let first = al_at(s, 1);
        if ((first == 86) || (first == 118)) {
            host_future_version_loop(s, 2, end)
        } else {
            let literal = (&s[0..al_wrap((end + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if (bytes_find_byte(literal, 1, 58) >= 0) {
                tls::acr_tls_hostname_match(literal, vec![literal], "", true)
            } else {
                None
            }
        }
    }

    /// Detects an explicit target authority, for which an empty Host field is not valid.
    // local
    fn target_authority_p(method: String, path: String) -> bool {
        if (method == "CONNECT") {
            true
        } else {
            if (!(al_truthy(&(starts_with_p(path, "/"))))) {
                {
                    let colon = bytes_find_byte(path, 0, 58);
                    let first = al_wrap((colon + 3));
                    if (colon > 0) {
                        if al_truthy(&(string_eq_at(path, colon, "://"))) {
                            ((first < path.len()) && (!(al_at(path, first) == 47)))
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
        }
    }

    /// Validates the single Host field. HTTP/1.0 may omit it, and a target with no authority
    /// may carry an explicitly empty value. The header parser has already removed outer OWS.
    // local
    fn request_host_ok_p(version: String, method: String, path: String, headers: HttpHeaders) -> bool {
        let host = headers.get("host");
        if (!stringp(host)) {
            if host.is_none() {
                (version == "HTTP/1.0")
            } else {
                None
            }
        } else {
            let n = host.len();
            if (n == 0) {
                (!(al_truthy(&(target_authority_p(method, path)))))
            } else if (al_at(host, 0) == 91) {
                let end = bytes_find_byte(host, 1, 93);
                let after = al_wrap((end + 1));
                if (end > 1) {
                    if al_truthy(&(host_ip_literal_p(host, end))) {
                        if (after == n) {
                            true
                        } else {
                            (if (al_at(host, after) == 58) { host_port_loop(host, al_wrap((after + 1)), n) } else { None })
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                let colon = bytes_find_byte(host, 0, 58);
                let end = (if (colon < 0) { n } else { colon });
                if (end > 0) {
                    if al_truthy(&(host_name_loop(host, 0, end))) {
                        (if (end == n) { true } else { host_port_loop(host, al_wrap((end + 1)), n) })
                    } else {
                        None
                    }
                } else {
                    None
                }
            }
        }
    }

    /// Finds the delimiter from a pipeline cursor without copying the head. The returned start belongs
    /// to the returned buffer: a split read compacts the unread suffix before appending new bytes.
    // local
    // !caps: !io
    fn read_header_range(fd: i64, buf: String, start: i64, max_bytes: i64, timeout_ms: i64, scan_from: i64) -> (Symbol, String, i64, i64) {
        let blen = buf.len();
        let pending = al_wrap((blen - start));
        let idx = (if (pending == 0) { -1 } else { string_find(buf, "\r\n\r\n", scan_from) });
        if (idx >= 0) {
            if (al_wrap((idx - start)) > max_bytes) {
                vec![sym("too-large"), "header too large", 0, 0]
            } else {
                vec![sym("ok"), buf, idx, start]
            }
        } else if (pending >= al_wrap((max_bytes + 4))) {
            vec![sym("too-large"), "header too large", 0, 0]
        } else {
            let rem = al_wrap((al_wrap((max_bytes + 4)) - pending));
            let want = (if (rem < 4096) { rem } else { 4096 });
            let chunk = net::acr_tcp_read_opt(fd, want, timeout_ms);
            if chunk.is_none() {
                vec![sym("timeout"), "header read timeout", 0, 0]
            } else if (chunk.len() == 0) {
                if (pending == 0) {
                    vec![sym("eof"), "clean eof", 0, 0]
                } else {
                    vec![sym("eof-partial"), "unexpected eof in headers", 0, 0]
                }
            } else if (pending == 0) {
                read_header_range(fd, chunk, 0, max_bytes, timeout_ms, 0)
            } else {
                let next_buf = concat(if (start == 0) {
                    buf
                } else {
                    (&buf[start..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                }, chunk);
                let next_scan = (if (pending > 3) { al_wrap((pending - 3)) } else { 0 });
                read_header_range(fd, next_buf, 0, max_bytes, timeout_ms, next_scan)
            }
        }
    }

    /// Extracts the body or pipeline bytes after the delimiter, sharing the empty string when possible.
    // local
    fn after_header(buf: String, idx: i64) -> String {
        let start = al_wrap((idx + 4));
        let n = buf.len();
        if (start == n) {
            ""
        } else {
            (&buf[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Materializes both parts for consumers that need an independent header string.
    // !caps: !io
    pub fn read_header_block(fd: i64, buf: String, max_bytes: i64, timeout_ms: i64, scan_from: i64) -> RdRes {
        let hr = read_header_range(fd, buf, 0, max_bytes, timeout_ms, scan_from);
        if al_eq(al_at(hr, 0), sym("ok")) {
            vec![
                sym("ok"),
                (&(al_at(hr, 1))[0..al_at(hr, 2)] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                after_header(al_at(hr, 1), al_at(hr, 2))
            ]
        } else {
            vec![al_at(hr, 0), al_at(hr, 1), ""]
        }
    }

    /// Reads remaining bytes into reversed chunk list until exactly want bytes are collected.
    // local
    // !caps: !io
    fn read_exact_loop(fd: i64, want: i64, got: i64, timeout_ms: i64, chunks: Vec<String>) -> RdRes {
        if (got >= want) {
            vec![sym("ok"), bytes_concat(reverse(chunks)), ""]
        } else {
            let rem = al_wrap((want - got));
            let ask = (if (rem < 16384) { rem } else { 16384 });
            let chunk = net::acr_tcp_read_opt(fd, ask, timeout_ms);
            if (chunk.is_none() || (chunk.len() == 0)) {
                vec![sym("err"), "unexpected eof or timeout reading body", ""]
            } else {
                read_exact_loop(fd, want, al_wrap((got + chunk.len())), timeout_ms, cons(chunk, chunks))
            }
        }
    }

    /// Reads exactly want bytes starting from buf then fd, returning #('ok body rest-buf) or #('err detail "").
    // local
    // !caps: !io
    fn read_exact_body(fd: i64, buf: String, want: i64, timeout_ms: i64) -> RdRes {
        let blen = buf.len();
        if (want <= 0) {
            vec![sym("ok"), "", buf]
        } else if (blen >= want) {
            vec![
                sym("ok"),
                (&buf[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&buf[want..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            ]
        } else if (blen == 0) {
            read_exact_loop(fd, want, 0, timeout_ms, None)
        } else {
            read_exact_loop(fd, want, blen, timeout_ms, vec![buf])
        }
    }

    /// Reads bytes until "\r\n" (bounded by max-line), returning #('ok line rest-buf) or #('err detail "").
    // local
    // !caps: !io
    fn read_line_crlf(fd: i64, buf: String, max_line: i64, timeout_ms: i64, scan_from: i64) -> RdRes {
        let idx = string_find(buf, "\r\n", scan_from);
        if (idx >= 0) {
            if (idx > max_line) {
                vec![sym("err"), "line too long", ""]
            } else {
                vec![
                    sym("ok"),
                    (&buf[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    (&buf[al_wrap((idx + 2))..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                ]
            }
        } else {
            let blen = buf.len();
            if (blen >= al_wrap((max_line + 2))) {
                vec![sym("err"), "line too long", ""]
            } else {
                let rem = al_wrap((al_wrap((max_line + 2)) - blen));
                let want = (if (rem < 1024) { rem } else { 1024 });
                let chunk = net::acr_tcp_read_opt(fd, want, timeout_ms);
                if (chunk.is_none() || (chunk.len() == 0)) {
                    vec![sym("err"), "unexpected eof or timeout reading line", ""]
                } else {
                    let next_buf = (if (blen == 0) { chunk } else { concat(buf, chunk) });
                    let next_scan = (if (blen > 1) { al_wrap((blen - 1)) } else { 0 });
                    read_line_crlf(fd, next_buf, max_line, timeout_ms, next_scan)
                }
            }
        }
    }

    /// Validates one non-empty chunked trailer line (RFC 9112 7.1.2): token name before ':',
    /// no CTL bytes in value, and no forbidden framing/routing fields (Content-Length, Transfer-Encoding, Host).
    // local
    fn trailer_line_ok_p(line: String) -> bool {
        let n = line.len();
        let colon = bytes_find_byte(line, 0, 58);
        if (colon > 0) {
            if al_truthy(&(token_range_p(line, 0, colon))) {
                if al_truthy(&(no_ctl_loop(line, al_wrap((colon + 1)), n))) {
                    (
                        (!(al_truthy(&(eq_ci_slice_p(line, 0, colon, "content-length"))))) &&
                        (
                            (!(al_truthy(&(eq_ci_slice_p(line, 0, colon, "transfer-encoding"))))) &&
                            (!(al_truthy(&(eq_ci_slice_p(line, 0, colon, "host")))))
                        )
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
    }

    /// Consumes trailing chunked headers until an empty CRLF line, returning #('ok "" rest-buf) or #('err detail "").
    /// Rejects non-header, obs-fold, CTL-bearing, or forbidden framing trailer lines.
    // local
    // !caps: !io
    fn consume_trailers(fd: i64, buf: String, timeout_ms: i64, max_lines: i64) -> RdRes {
        if (max_lines <= 0) {
            vec![sym("err"), "too many trailer lines", ""]
        } else {
            let lr = read_line_crlf(fd, buf, 8192, timeout_ms, 0);
            if (!(al_eq(al_at(lr, 0), sym("ok")))) {
                lr
            } else {
                let line = al_at(lr, 1);
                let rest = al_at(lr, 2);
                if (line.len() == 0) {
                    vec![sym("ok"), "", rest]
                } else if (!al_truthy(&(trailer_line_ok_p(line)))) {
                    vec![sym("err"), "invalid trailer line", ""]
                } else {
                    consume_trailers(fd, rest, timeout_ms, al_wrap((max_lines - 1)))
                }
            }
        }
    }

    /// Reads HTTP/1.1 chunked transfer-encoded body chunks, returning #('ok body rest-buf),
    /// #('body-too-large detail ""), or #('err detail ""). Checks 61-bit sum wrap before max-body - total.
    // local
    // !caps: !io
    fn read_chunked_loop(fd: i64, buf: String, max_body: i64, timeout_ms: i64, total: i64, parts: Vec<String>) -> RdRes {
        let lr = read_line_crlf(fd, buf, 1024, timeout_ms, 0);
        if (!(al_eq(al_at(lr, 0), sym("ok")))) {
            lr
        } else {
            let sz_line = al_at(lr, 1);
            let buf1 = al_at(lr, 2);
            let sz = parse_hex_int(sz_line);
            if (sz < 0) {
                vec![sym("err"), "invalid chunk size", ""]
            } else if (sz == 0) {
                let tr = consume_trailers(fd, buf1, timeout_ms, 64);
                if (!(al_eq(al_at(tr, 0), sym("ok")))) {
                    tr
                } else {
                    vec![sym("ok"), bytes_concat(reverse(parts)), al_at(tr, 2)]
                }
            } else if (sz > al_wrap((1152921504606846975 - total))) {
                vec![sym("err"), "chunk size overflow", ""]
            } else if (sz > al_wrap((max_body - total))) {
                vec![sym("body-too-large"), "chunked body too large", ""]
            } else {
                let br = read_exact_body(fd, buf1, sz, timeout_ms);
                if (!(al_eq(al_at(br, 0), sym("ok")))) {
                    br
                } else {
                    let chunk_data = al_at(br, 1);
                    let buf2 = al_at(br, 2);
                    let cr = read_exact_body(fd, buf2, 2, timeout_ms);
                    if (!(al_eq(al_at(cr, 0), sym("ok")))) {
                        cr
                    } else if (!(al_at(cr, 1) == "\r\n")) {
                        vec![sym("err"), "missing chunk CRLF", ""]
                    } else {
                        read_chunked_loop(fd, al_at(cr, 2), max_body, timeout_ms, al_wrap((total + sz)), cons(chunk_data, parts))
                    }
                }
            }
        }
    }

    /// Reads all remaining bytes from fd until clean EOF, allowing up to max-body bytes inclusively.
    // !caps: !io
    pub fn read_until_eof_loop(fd: i64, max_body: i64, timeout_ms: i64, total: i64, chunks: Vec<String>) -> RdRes {
        if (total > max_body) {
            vec![sym("err"), "body too large", ""]
        } else {
            let rem = al_wrap((max_body - total));
            let ask = (if (rem < 16383) { al_wrap((rem + 1)) } else { 16384 });
            let chunk = net::acr_tcp_read_opt(fd, ask, timeout_ms);
            if chunk.is_none() {
                vec![sym("err"), "timeout reading body", ""]
            } else if (chunk.len() == 0) {
                vec![sym("ok"), bytes_concat(reverse(chunks)), ""]
            } else if (chunk.len() > rem) {
                vec![sym("err"), "body too large", ""]
            } else {
                read_until_eof_loop(fd, max_body, timeout_ms, al_wrap((total + chunk.len())), cons(chunk, chunks))
            }
        }
    }

    /// Splits buf at the header delimiter offset idx, refusing a header block longer than max-bytes.
    // local
    fn tls_header_split(conn: tls::Tlsconnection, buf: String, idx: i64, max_bytes: i64) -> TlsHdrRes {
        if (idx > max_bytes) {
            acr_http_parse::TlsHdrRes::TlsHdrErr(conn, sym("too-large"), "header too large")
        } else {
            let after = al_wrap((idx + 4));
            let blen = buf.len();
            acr_http_parse::TlsHdrRes::TlsHdrOk(
                conn,
                (&buf[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                if (after == blen) {
                    ""
                } else {
                    (&buf[after..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                }
            )
        }
    }

    /// Reads bytes over TLS until "\r\n\r\n" is found (bounded by max-bytes), returning TlsHdrRes.
    // !caps: !io
    pub fn tls_read_header_block(conn: tls::Tlsconnection, buf: String, max_bytes: i64, timeout_ms: i64, scan_from: i64) -> TlsHdrRes {
        let blen = buf.len();
        let idx = (if (blen == 0) { -1 } else { string_find(buf, "\r\n\r\n", scan_from) });
        if (idx >= 0) {
            tls_header_split(conn, buf, idx, max_bytes)
        } else if (blen >= al_wrap((max_bytes + 4))) {
            acr_http_parse::TlsHdrRes::TlsHdrErr(conn, sym("too-large"), "header too large")
        } else {
            let g = tls_gather_delim(
                conn,
                (if (blen == 0) { None } else { vec![buf] }),
                blen,
                tls_tail(buf, 3),
                "\r\n\r\n",
                al_wrap((max_bytes + 4)),
                timeout_ms
            );
            let tag = al_at(g, 0);
            let c1 = al_at(g, 1);
            if al_eq(tag, sym("ok")) {
                tls_header_split(c1, al_at(g, 2), al_at(g, 3), max_bytes)
            } else if al_eq(tag, sym("cap")) {
                acr_http_parse::TlsHdrRes::TlsHdrErr(c1, sym("too-large"), "header too large")
            } else if al_eq(tag, sym("timeout")) {
                acr_http_parse::TlsHdrRes::TlsHdrErr(c1, sym("timeout"), "header read timeout")
            } else if (al_at(g, 3) == 0) {
                acr_http_parse::TlsHdrRes::TlsHdrErr(c1, sym("eof"), "clean eof")
            } else {
                acr_http_parse::TlsHdrRes::TlsHdrErr(c1, sym("eof-partial"), "unexpected eof in headers")
            }
        }
    }

    /// Reads remaining TLS bytes into reversed chunk list until at least want bytes are collected.
    // local
    // !caps: !io
    fn tls_read_exact_loop(conn: tls::Tlsconnection, want: i64, got: i64, timeout_ms: i64, chunks: Vec<String>) -> TlsBufRes {
        if (got >= want) {
            let joined = bytes_concat(reverse(chunks));
            let jlen = joined.len();
            acr_http_parse::TlsBufRes::TlsBufOk(
                conn,
                (&joined[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                if (jlen == want) {
                    ""
                } else {
                    (&joined[want..jlen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                }
            )
        } else {
            let rd = tls_read_chunk(conn, timeout_ms);
            if rd.is_none() {
                acr_http_parse::TlsBufRes::TlsBufErr(conn, "unexpected eof or timeout reading body")
            } else if (tail(rd).len() == 0) {
                acr_http_parse::TlsBufRes::TlsBufErr(head(rd), "unexpected eof reading body")
            } else {
                tls_read_exact_loop(head(rd), want, al_wrap((got + tail(rd).len())), timeout_ms, cons(tail(rd), chunks))
            }
        }
    }

    /// Reads exactly want bytes starting from buf then TLS connection conn, preserving excess bytes.
    // !caps: !io
    pub fn tls_read_exact_body(conn: tls::Tlsconnection, buf: String, want: i64, timeout_ms: i64) -> TlsBufRes {
        let blen = buf.len();
        if (want <= 0) {
            acr_http_parse::TlsBufRes::TlsBufOk(conn, "", buf)
        } else if (blen >= want) {
            acr_http_parse::TlsBufRes::TlsBufOk(
                conn,
                (&buf[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&buf[want..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else if (blen == 0) {
            tls_read_exact_loop(conn, want, 0, timeout_ms, None)
        } else {
            tls_read_exact_loop(conn, want, blen, timeout_ms, vec![buf])
        }
    }

    /// Splits buf at the CRLF offset idx, refusing a line longer than max-line.
    // local
    fn tls_line_split(conn: tls::Tlsconnection, buf: String, idx: i64, max_line: i64) -> TlsBufRes {
        if (idx > max_line) {
            acr_http_parse::TlsBufRes::TlsBufErr(conn, "line too long")
        } else {
            acr_http_parse::TlsBufRes::TlsBufOk(
                conn,
                (&buf[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&buf[al_wrap((idx + 2))..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        }
    }

    /// Reads bytes over TLS until "\r\n" (bounded by max-line), returning TlsBufRes.
    // local
    // !caps: !io
    fn tls_read_line_crlf(conn: tls::Tlsconnection, buf: String, max_line: i64, timeout_ms: i64, scan_from: i64) -> TlsBufRes {
        let idx = string_find(buf, "\r\n", scan_from);
        let blen = buf.len();
        if (idx >= 0) {
            tls_line_split(conn, buf, idx, max_line)
        } else if (blen >= al_wrap((max_line + 2))) {
            acr_http_parse::TlsBufRes::TlsBufErr(conn, "line too long")
        } else {
            let g = tls_gather_delim(
                conn,
                (if (blen == 0) { None } else { vec![buf] }),
                blen,
                tls_tail(buf, 1),
                "\r\n",
                al_wrap((max_line + 2)),
                timeout_ms
            );
            let tag = al_at(g, 0);
            let c1 = al_at(g, 1);
            if al_eq(tag, sym("ok")) {
                tls_line_split(c1, al_at(g, 2), al_at(g, 3), max_line)
            } else if al_eq(tag, sym("cap")) {
                acr_http_parse::TlsBufRes::TlsBufErr(c1, "line too long")
            } else if al_eq(tag, sym("timeout")) {
                acr_http_parse::TlsBufRes::TlsBufErr(c1, "unexpected eof or timeout reading line")
            } else {
                acr_http_parse::TlsBufRes::TlsBufErr(c1, "unexpected eof reading line")
            }
        }
    }

    /// Consumes trailing chunked headers over TLS until an empty CRLF line.
    // local
    // !caps: !io
    fn tls_consume_trailers(conn: tls::Tlsconnection, buf: String, timeout_ms: i64, max_lines: i64) -> TlsBufRes {
        if (max_lines <= 0) {
            acr_http_parse::TlsBufRes::TlsBufErr(conn, "too many trailer lines")
        } else {
            match tls_read_line_crlf(conn, buf, 8192, timeout_ms, 0) {
                acr_http_parse::TlsBufRes::TlsBufErr(c1, msg) => {
                    acr_http_parse::TlsBufRes::TlsBufErr(c1, msg)
                }
                acr_http_parse::TlsBufRes::TlsBufTooLarge(c1, msg) => {
                    acr_http_parse::TlsBufRes::TlsBufTooLarge(c1, msg)
                }
                acr_http_parse::TlsBufRes::TlsBufOk(c1, line, rest) => {
                    if (line.len() == 0) {
                        acr_http_parse::TlsBufRes::TlsBufOk(c1, "", rest)
                    } else if (!al_truthy(&(trailer_line_ok_p(line)))) {
                        acr_http_parse::TlsBufRes::TlsBufErr(c1, "invalid trailer line")
                    } else {
                        tls_consume_trailers(c1, rest, timeout_ms, al_wrap((max_lines - 1)))
                    }
                }
            }
        }
    }

    /// Reads HTTP/1.1 chunked transfer-encoded body chunks over TLS 1.3.
    /// Checks 61-bit sum wrap before max-body - total and distinguishes body-too-large (413) from parse errors.
    // !caps: !io
    pub fn tls_read_chunked_loop(conn: tls::Tlsconnection, buf: String, max_body: i64, timeout_ms: i64, total: i64, parts: Vec<String>) -> TlsBufRes {
        match tls_read_line_crlf(conn, buf, 1024, timeout_ms, 0) {
            acr_http_parse::TlsBufRes::TlsBufErr(c1, msg) => {
                acr_http_parse::TlsBufRes::TlsBufErr(c1, msg)
            }
            acr_http_parse::TlsBufRes::TlsBufTooLarge(c1, msg) => {
                acr_http_parse::TlsBufRes::TlsBufTooLarge(c1, msg)
            }
            acr_http_parse::TlsBufRes::TlsBufOk(c1, sz_line, buf1) => {
                let sz = parse_hex_int(sz_line);
                if (sz < 0) {
                    acr_http_parse::TlsBufRes::TlsBufErr(c1, "invalid chunk size")
                } else if (sz == 0) {
                    match tls_consume_trailers(c1, buf1, timeout_ms, 64) {
                        acr_http_parse::TlsBufRes::TlsBufErr(c2, msg) => {
                            acr_http_parse::TlsBufRes::TlsBufErr(c2, msg)
                        }
                        acr_http_parse::TlsBufRes::TlsBufTooLarge(c2, msg) => {
                            acr_http_parse::TlsBufRes::TlsBufTooLarge(c2, msg)
                        }
                        acr_http_parse::TlsBufRes::TlsBufOk(c2, _, rest) => {
                            acr_http_parse::TlsBufRes::TlsBufOk(c2, bytes_concat(reverse(parts)), rest)
                        }
                    }
                } else if (sz > al_wrap((1152921504606846975 - total))) {
                    acr_http_parse::TlsBufRes::TlsBufErr(c1, "chunk size overflow")
                } else if (sz > al_wrap((max_body - total))) {
                    acr_http_parse::TlsBufRes::TlsBufTooLarge(c1, "chunked body too large")
                } else {
                    match tls_read_exact_body(c1, buf1, sz, timeout_ms) {
                        acr_http_parse::TlsBufRes::TlsBufErr(c2, msg) => {
                            acr_http_parse::TlsBufRes::TlsBufErr(c2, msg)
                        }
                        acr_http_parse::TlsBufRes::TlsBufTooLarge(c2, msg) => {
                            acr_http_parse::TlsBufRes::TlsBufTooLarge(c2, msg)
                        }
                        acr_http_parse::TlsBufRes::TlsBufOk(c2, chunk_data, buf2) => {
                            match tls_read_exact_body(c2, buf2, 2, timeout_ms) {
                                acr_http_parse::TlsBufRes::TlsBufErr(c3, msg) => {
                                    acr_http_parse::TlsBufRes::TlsBufErr(c3, msg)
                                }
                                acr_http_parse::TlsBufRes::TlsBufTooLarge(c3, msg) => {
                                    acr_http_parse::TlsBufRes::TlsBufTooLarge(c3, msg)
                                }
                                acr_http_parse::TlsBufRes::TlsBufOk(c3, crlf, buf3) => {
                                    if (!(crlf == "\r\n")) {
                                        acr_http_parse::TlsBufRes::TlsBufErr(c3, "missing chunk CRLF")
                                    } else {
                                        tls_read_chunked_loop(c3, buf3, max_body, timeout_ms, al_wrap((total + sz)), cons(chunk_data, parts))
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    /// Reads all remaining TLS application data until authenticated close_notify EOF, allowing up to max-body bytes inclusively.
    // !caps: !io
    pub fn tls_read_until_eof_loop(conn: tls::Tlsconnection, max_body: i64, timeout_ms: i64, total: i64, chunks: Vec<String>) -> TlsBufRes {
        if (total > max_body) {
            acr_http_parse::TlsBufRes::TlsBufTooLarge(conn, "body too large")
        } else {
            let rd = tls_read_chunk(conn, timeout_ms);
            if rd.is_none() {
                acr_http_parse::TlsBufRes::TlsBufErr(conn, "timeout reading body")
            } else if (tail(rd).len() == 0) {
                acr_http_parse::TlsBufRes::TlsBufOk(head(rd), bytes_concat(reverse(chunks)), "")
            } else {
                let c1 = head(rd);
                let d1 = tail(rd);
                if (d1.len() > al_wrap((max_body - total))) {
                    acr_http_parse::TlsBufRes::TlsBufTooLarge(c1, "body too large")
                } else {
                    tls_read_until_eof_loop(c1, max_body, timeout_ms, al_wrap((total + d1.len())), cons(d1, chunks))
                }
            }
        }
    }

    /// Strip CR/LF/NUL bytes from header names/values to prevent HTTP response splitting / CRLF injection.
    // local
    fn strip_crlf_loop(s: String, i: i64, n: i64, acc: Vec<String>) -> String {
        if (i >= n) {
            bytes_concat(reverse(acc))
        } else {
            let c = al_at(s, i);
            if ((c == 13) || (c == 10) || (c == 0)) {
                strip_crlf_loop(s, al_wrap((i + 1)), n, acc)
            } else {
                strip_crlf_loop(s, al_wrap((i + 1)), n, cons(bytes_byte(c), acc))
            }
        }
    }

    /// Sanitize a header token or value string by removing any CR, LF, or NUL bytes (zero-copy when clean).
    /// bytes-find-byte takes (s start byte): each probe scans the whole string from index 0.
    pub fn sanitize_hdr_str(s: String) -> String {
        if ((bytes_find_byte(s, 0, 13) < 0) &&
            (bytes_find_byte(s, 0, 10) < 0) &&
            (bytes_find_byte(s, 0, 0) < 0)) {
            s
        } else {
            strip_crlf_loop(s, 0, s.len(), None)
        }
    }

    /// Serializes one reversed "Name: cookie" line per element of cookies (none for an empty list), because a
    /// cookie's Expires attribute holds a comma and repeated Set-Cookie fields cannot be joined.
    // local
    fn format_cookies_loop<C>(ks: String, cookies0: C, acc: Vec<String>) -> Vec<String> {
        let cookies = (if (0 == 1) { sym("cs") } else { cookies0 });
        if pairp(cookies) {
            format_cookies_loop(ks, tail(cookies), cons(concat(ks, ": ", sanitize_hdr_str(head(cookies).to_string()), "\r\n"), acc))
        } else {
            acc
        }
    }

    /// Emit only valid field names, and use the same OWS-trimmed spelling for wire output and framing.
    /// Return #(chunks has-cl has-conn has-te has-host), with at most one caller-supplied Content-Length.
    pub fn format_headers_tracked<K, U>(hdrs: HashMap<K, U>, keys: Vec<K>, acc: Vec<String>, has_cl: bool, has_conn: bool, has_te: bool, has_host: bool, drop_cl: bool, drop_te: bool) -> HdrState {
        if keys.is_none() {
            vec![acc, has_cl, has_conn, has_te, has_host]
        } else {
            let k0 = head(keys);
            let name = trim_ows(k0.to_string());
            let n = name.len();
            let cl = (if (n == 14) { eq_ci_slice_p(name, 0, 14, "content-length") } else { None });
            let te = (if (n == 17) { eq_ci_slice_p(name, 0, 17, "transfer-encoding") } else { None });
            if ((al_truthy(&(cl)) && (al_truthy(&(drop_cl)) || al_truthy(&(has_cl)))) ||
                (al_truthy(&(te)) && al_truthy(&(drop_te))) ||
                (!(al_truthy(&(token_range_p(name, 0, n)))))) {
                format_headers_tracked(hdrs, tail(keys), acc, has_cl, has_conn, has_te, has_host, drop_cl, drop_te)
            } else {
                let v = (if (0 == 1) { sym("v") } else { hdrs.get(k0) });
                let lines = if ((n == 10) &&
                        al_truthy(&(eq_ci_slice_p(name, 0, 10, "set-cookie"))) &&
                        (v.is_none() || pairp(v))) {
                    format_cookies_loop(name, v, acc)
                } else {
                    cons(concat(name, ": ", sanitize_hdr_str(v.to_string()), "\r\n"), acc)
                };
                format_headers_tracked(hdrs, tail(keys), lines, (if al_truthy(&(has_cl)) { has_cl } else { cl }), if al_truthy(&(has_conn)) {
                    has_conn
                } else {
                    (if (n == 10) { eq_ci_slice_p(name, 0, 10, "connection") } else { None })
                }, (if al_truthy(&(has_te)) { has_te } else { te }), if al_truthy(&(has_host)) {
                    has_host
                } else {
                    (if (n == 4) { eq_ci_slice_p(name, 0, 4, "host") } else { None })
                }, drop_cl, drop_te)
            }
        }
    }

    /// Lowercases ASCII letters of s (exported ascii-lower).
    pub fn http_ascii_lower(s: String) -> String {
        ascii_lower(s)
    }

    /// Trims HTTP optional whitespace from both ends of s (exported trim-ows).
    pub fn http_trim_ows(s: String) -> String {
        trim_ows(s)
    }

    /// Parses an OWS-trimmed non-negative decimal integer, returning -1 on invalid input (exported parse-nonneg-int).
    pub fn http_parse_nonneg_int(raw: String) -> i64 {
        parse_nonneg_int(raw)
    }

    /// Case-insensitive ASCII equality of raw[lo..hi) and lowercase target (exported eq-ci-slice-p).
    pub fn http_eq_ci_slice_p(raw: String, lo: i64, hi: i64, target: String) -> bool {
        eq_ci_slice_p(raw, lo, hi, target)
    }

    /// True when s[lo..hi) is a non-empty RFC 9110 token (exported token-range-p).
    pub fn http_token_range_p(s: String, lo: i64, hi: i64) -> bool {
        token_range_p(s, lo, hi)
    }

    /// True when comma-separated header value val lists target-lower case-insensitively (exported header-has-token-ci-p).
    pub fn http_header_has_token_ci_p(val: String, target_lower: String) -> bool {
        header_has_token_ci_p(val, target_lower)
    }

    /// Keep-alive decision for an HTTP version and parsed headers (exported should-keep-alive-p).
    pub fn http_should_keep_alive_p(version: String, headers: HttpHeaders) -> bool {
        should_keep_alive_p(version, headers)
    }

    /// True when an HTTP head block has no NUL byte and no bare CR or bare LF (exported head-framing-ok-p).
    pub fn http_head_framing_ok_p(blk: String) -> bool {
        head_framing_ok_p(blk)
    }

    /// Parses the response header fields of raw[pos..n) with strict RFC 9112 5.1 syntax, returning nil on malformed headers.
    pub fn http_parse_headers(raw: String, pos: i64, n: i64) -> Option<HttpHeaders> {
        parse_headers_loop(raw, pos, n, HashMap::new(), HashMap::new(), 0, None)
    }

    /// Reads exactly want body bytes starting from buf then fd (exported read-exact-body).
    // !caps: !io
    pub fn http_read_exact_body(fd: i64, buf: String, want: i64, timeout_ms: i64) -> RdRes {
        read_exact_body(fd, buf, want, timeout_ms)
    }

    /// Reads a chunked body of at most max-body bytes from buf then fd (exported read-chunked-loop from a fresh total).
    // !caps: !io
    pub fn http_read_chunked(fd: i64, buf: String, max_body: i64, timeout_ms: i64) -> RdRes {
        read_chunked_loop(fd, buf, max_body, timeout_ms, 0, None)
    }

    /// Request result carries a cursor into the unread buffer and whether the complete head can be reused.
    pub type TcpReq = (Symbol, String, Option<HttpParseReq>, String, i64, bool);

    /// Reports a framing failure without retaining the rejected input.
    // local
    fn tcp_req_error(tag: Symbol, detail: String) -> TcpReq {
        vec![tag, detail, None, "", 0, None]
    }

    /// Resolves framing before reading a request body. An empty field still counts as present.
    // local
    // !caps: !io
    fn read_tcp_request_body(fd: i64, rest: String, te: Option<String>, cl: Option<String>, max_body: i64, timeout_ms: i64) -> RdRes {
        if ((!te.is_none()) && (!cl.is_none())) {
            vec![sym("bad-request"), "conflicting transfer-encoding and content-length", ""]
        } else if (!te.is_none()) {
            if (ascii_lower(trim_ows(te)) == "chunked") {
                read_chunked_loop(fd, rest, max_body, timeout_ms, 0, None)
            } else {
                vec![sym("bad-request"), "unsupported transfer-encoding", ""]
            }
        } else if (!cl.is_none()) {
            let size = parse_nonneg_int(cl);
            if (size < 0) {
                vec![sym("bad-request"), "invalid content-length", ""]
            } else if (size > max_body) {
                vec![sym("body-too-large"), "body too large", ""]
            } else {
                read_exact_body(fd, rest, size, timeout_ms)
            }
        } else {
            vec![sym("ok"), "", rest]
        }
    }

    /// Validates a delimited head and copies the unread suffix only for a framed body.
    // local
    // !caps: !io
    fn parse_tcp_request(fd: i64, raw: String, base: i64, end: i64, rd_tmo: i64, cfg: HttpCfg) -> TcpReq {
        let rline_end = string_find(raw, "\r\n", base);
        let rl = parse_request_line_range(raw, base, rline_end);
        let headers = if al_eq(al_at(rl, 0), sym("ok")) {
            parse_headers_loop(raw, al_wrap((rline_end + 2)), end, HashMap::new(), HashMap::new(), 0, true)
        } else {
            None
        };
        if (!(al_eq(al_at(rl, 0), sym("ok")))) {
            tcp_req_error(sym("bad-request"), al_at(rl, 1))
        } else if headers.is_none() {
            tcp_req_error(sym("bad-request"), "invalid header field")
        } else if (!(al_truthy(&(request_host_ok_p(al_at(rl, 4), al_at(rl, 1), al_at(rl, 2), headers))))) {
            tcp_req_error(sym("bad-request"), "missing or invalid Host")
        } else {
            let method = al_at(rl, 1);
            let version = al_at(rl, 4);
            let te0 = headers.get("transfer-encoding");
            let te = (if stringp(te0) { te0 } else { None });
            let has_te = (!te.is_none());
            let ka = if (al_truthy(&(has_te)) && (version == "HTTP/1.0")) {
                None
            } else {
                should_keep_alive_p(version, headers)
            };
            let cl0 = headers.get("content-length");
            let cl = (if stringp(cl0) { cl0 } else { None });
            let framed = (if al_truthy(&(has_te)) { has_te } else { (!cl.is_none()) });
            let next = al_wrap((end + 4));
            let br = if al_truthy(&(framed)) {
                read_tcp_request_body(fd, after_header(raw, end), te, cl, cfg.get(sym(":max-body-bytes")), rd_tmo)
            } else {
                None
            };
            if ((!br.is_none()) && (!(al_eq(al_at(br, 0), sym("ok"))))) {
                tcp_req_error(if al_eq(al_at(br, 0), sym("body-too-large")) {
                    sym("body-too-large")
                } else {
                    sym("bad-request")
                }, al_at(br, 1))
            } else {
                vec![
                    sym("ok"),
                    "",
                    HashMap::from([
                        (sym(":method"), method),
                        (sym(":path"), al_at(rl, 2)),
                        (sym(":query"), al_at(rl, 3)),
                        (sym(":version"), version),
                        (sym(":headers"), headers),
                        (sym(":body"), (if br.is_none() { "" } else { al_at(br, 1) })),
                        (sym(":fd"), fd),
                        (sym(":keep-alive"), ka),
                        (sym(":write-timeout-ms"), cfg.get(sym(":write-timeout-ms")))
                    ]),
                    (if br.is_none() { raw } else { al_at(br, 2) }),
                    (if br.is_none() { next } else { 0 }),
                    if (!al_truthy(&(framed))) {
                        if al_truthy(&(ka)) {
                            (
                                (base == 0) &&
                                (
                                    (next <= 256) &&
                                    ((next == raw.len()) && ((version == "HTTP/1.1") && ((method == "GET") || (method == "HEAD"))))
                                )
                            )
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                ]
            }
        }
    }

    /// Delimits the current request and dispatches it to the strict parser without copying the head.
    // !caps: !io
    pub fn read_http_request(fd: i64, buf: String, start: i64, cfg: HttpCfg) -> TcpReq {
        let rd_tmo = cfg.get(sym(":read-timeout-ms"));
        let hr = read_header_range(fd, buf, start, cfg.get(sym(":max-header-bytes")), rd_tmo, start);
        if al_eq(al_at(hr, 0), sym("ok")) {
            parse_tcp_request(fd, al_at(hr, 1), al_at(hr, 3), al_at(hr, 2), rd_tmo, cfg)
        } else {
            tcp_req_error(al_at(hr, 0), al_at(hr, 1))
        }
    }

    /// Parses one complete HTTP/1.1 request over TLS 1.3, returning #('ok "" req next-buf conn1)
    /// or #(err-tag detail nil "" conn1). Enforces identical strict RFC 9112 validation as plain HTTP.
    // !caps: !io
    pub fn tls_read_http_request(conn: tls::Tlsconnection, buf: String, cfg: HttpCfg) -> (Symbol, String, Option<HttpParseReq>, String, tls::Tlsconnection) {
        let max_hdr = cfg.get(sym(":max-header-bytes"));
        let max_body = cfg.get(sym(":max-body-bytes"));
        let rd_tmo = cfg.get(sym(":read-timeout-ms"));
        let wr_tmo = cfg.get(sym(":write-timeout-ms"));
        match tls_read_header_block(conn, buf, max_hdr, rd_tmo, 0) {
            acr_http_parse::TlsHdrRes::TlsHdrErr(c1, tag, detail) => {
                vec![tag, detail, None, "", c1]
            }
            acr_http_parse::TlsHdrRes::TlsHdrOk(c1, hdr_block, rest0) => {
                let hblen = hdr_block.len();
                let first_crlf = string_find(hdr_block, "\r\n", 0);
                let rline_end = (if (first_crlf >= 0) { first_crlf } else { hblen });
                let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { hblen });
                let rl = if al_truthy(&(head_framing_ok_p(hdr_block))) {
                    parse_request_line_range(hdr_block, 0, rline_end)
                } else {
                    vec![sym("err"), "invalid header framing", "", "", ""]
                };
                let headers = if al_eq(al_at(rl, 0), sym("ok")) {
                    parse_headers_loop(hdr_block, hdr_start, hblen, HashMap::new(), HashMap::new(), 0, true)
                } else {
                    None
                };
                if (!(al_eq(al_at(rl, 0), sym("ok")))) {
                    vec![sym("bad-request"), al_at(rl, 1), None, "", c1]
                } else if headers.is_none() {
                    vec![sym("bad-request"), "invalid header field", None, "", c1]
                } else if (!(al_truthy(&(request_host_ok_p(al_at(rl, 4), al_at(rl, 1), al_at(rl, 2), headers))))) {
                    vec![sym("bad-request"), "missing or invalid Host", None, "", c1]
                } else {
                    let method = al_at(rl, 1);
                    let path = al_at(rl, 2);
                    let query = al_at(rl, 3);
                    let version = al_at(rl, 4);
                    let has_te = headers.contains_key("transfer-encoding");
                    let ka = if (al_truthy(&(has_te)) && (version == "HTTP/1.0")) {
                        None
                    } else {
                        should_keep_alive_p(version, headers)
                    };
                    let te0 = (if al_truthy(&(has_te)) { headers.get("transfer-encoding") } else { "" });
                    let te = (if stringp(te0) { te0 } else { "" });
                    let has_cl = headers.contains_key("content-length");
                    if (al_truthy(&(has_te)) && al_truthy(&(has_cl))) {
                        vec![sym("bad-request"), "conflicting transfer-encoding and content-length", None, "", c1]
                    } else if al_truthy(&(has_te)) {
                        if (!(ascii_lower(trim_ows(te)) == "chunked")) {
                            vec![sym("bad-request"), "unsupported transfer-encoding", None, "", c1]
                        } else {
                            match tls_read_chunked_loop(c1, rest0, max_body, rd_tmo, 0, None) {
                                acr_http_parse::TlsBufRes::TlsBufTooLarge(c2, msg) => {
                                    vec![sym("body-too-large"), msg, None, "", c2]
                                }
                                acr_http_parse::TlsBufRes::TlsBufErr(c2, msg) => {
                                    vec![sym("bad-request"), msg, None, "", c2]
                                }
                                acr_http_parse::TlsBufRes::TlsBufOk(c2, body, rest1) => {
                                    vec![
                                        sym("ok"),
                                        "",
                                        HashMap::from([
                                            (sym(":method"), method),
                                            (sym(":path"), path),
                                            (sym(":query"), query),
                                            (sym(":version"), version),
                                            (sym(":headers"), headers),
                                            (sym(":body"), body),
                                            (sym(":fd"), -1),
                                            (sym(":tls-conn"), c2),
                                            (sym(":keep-alive"), ka),
                                            (sym(":write-timeout-ms"), wr_tmo)
                                        ]),
                                        rest1,
                                        c2
                                    ]
                                }
                            }
                        }
                    } else if al_truthy(&(has_cl)) {
                        let cl0 = headers.get("content-length");
                        let cl = (if stringp(cl0) { parse_nonneg_int(cl0) } else { -1 });
                        if (cl < 0) {
                            vec![sym("bad-request"), "invalid content-length", None, "", c1]
                        } else if (cl > max_body) {
                            vec![sym("body-too-large"), "body too large", None, "", c1]
                        } else {
                            match tls_read_exact_body(c1, rest0, cl, rd_tmo) {
                                acr_http_parse::TlsBufRes::TlsBufTooLarge(c2, msg) => {
                                    vec![sym("body-too-large"), msg, None, "", c2]
                                }
                                acr_http_parse::TlsBufRes::TlsBufErr(c2, msg) => {
                                    vec![sym("bad-request"), msg, None, "", c2]
                                }
                                acr_http_parse::TlsBufRes::TlsBufOk(c2, body, rest1) => {
                                    vec![
                                        sym("ok"),
                                        "",
                                        HashMap::from([
                                            (sym(":method"), method),
                                            (sym(":path"), path),
                                            (sym(":query"), query),
                                            (sym(":version"), version),
                                            (sym(":headers"), headers),
                                            (sym(":body"), body),
                                            (sym(":fd"), -1),
                                            (sym(":tls-conn"), c2),
                                            (sym(":keep-alive"), ka),
                                            (sym(":write-timeout-ms"), wr_tmo)
                                        ]),
                                        rest1,
                                        c2
                                    ]
                                }
                            }
                        }
                    } else {
                        vec![
                            sym("ok"),
                            "",
                            HashMap::from([
                                (sym(":method"), method),
                                (sym(":path"), path),
                                (sym(":query"), query),
                                (sym(":version"), version),
                                (sym(":headers"), headers),
                                (sym(":body"), ""),
                                (sym(":fd"), -1),
                                (sym(":tls-conn"), c1),
                                (sym(":keep-alive"), ka),
                                (sym(":write-timeout-ms"), wr_tmo)
                            ]),
                            rest0,
                            c1
                        ]
                    }
                }
            }
        }
    }

}

