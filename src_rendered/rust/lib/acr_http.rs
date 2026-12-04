// [Alien pure view (rust) | 91 fns, 0 structs | 30 effectful]
// effects: spawn=3
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_http {
    // export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-router, acr-http-request, acr-http-get, acr-http-post

    use acr_net as net;

    use acr_supervisor as sup;

    /// Reader result #(tag value rest): tag is 'ok or an error tag, value the bytes read (or the error
    /// detail), and rest the bytes already buffered past them.
    pub type RdRes = (Symbol, String, String);

    /// Parsed request line #(tag method path query version); an 'err result carries its detail as method.
    pub type ReqLine = (Symbol, String, String, String, String);

    /// Parsed status line #(tag version status reason); an 'err result carries its detail as version.
    pub type StatusLine = (Symbol, String, i64, String);

    /// Header serialization state #(reversed-chunks has-content-length has-connection has-te has-host).
    pub type HdrState = (Vec<String>, bool, bool, bool, bool);

    /// Request, response, stream and server records are heterogeneous maps keyed by symbols. Under
    /// --strict-types their value type is a type parameter: a record is built as a mixed literal, then
    /// widened here at zero cost (the constant-false join only steers the type checker).
    // local
    fn hrec<U, V>(m: HashMap<Symbol, U>) -> HashMap<Symbol, V> {
        let e = (if (0 == 1) { sym("hrec") } else { m });
        e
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
        } else if al_truthy({
            let b = al_at(s, i);
            ((b >= 65) && (b <= 90))
        }) {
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
        if ((i >= n) || (!(al_truthy(ows_byte_p(al_at(s, i)))))) {
            i
        } else {
            trim_left_idx(s, al_wrap((i + 1)), n)
        }
    }

    /// Retreats index hi past trailing HTTP optional whitespace.
    // local
    fn trim_right_idx(s: String, lo: i64, hi: i64) -> i64 {
        if ((hi <= lo) || (!(al_truthy(ows_byte_p(al_at(s, al_wrap((hi - 1)))))))) {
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
        } else if ((al_wrap((i + 4)) <= n) && al_truthy(visible_ascii_word_p(bytes_u32_at(s, i)))) {
            no_ctl_loop(s, al_wrap((i + 4)), n)
        } else if al_truthy(ctl_byte_p(al_at(s, i))) {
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
            (!al_truthy(saw_ws))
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
            } else if ((digits > 0) && al_truthy(chunk_ext_ok_p(s, i, n, None))) {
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
    // local
    fn int_to_hex(n: i64) -> String {
        if (n <= 0) {
            "0"
        } else {
            int_to_hex_loop(n, None)
        }
    }

    /// Returns t if lowercase needle appears inside haystack (case-insensitive).
    // local
    fn str_contains_ci(haystack: String, needle_lower: String) -> bool {
        (string_find(ascii_lower(haystack), needle_lower, 0) >= 0)
    }

    /// Returns t if string s begins with prefix.
    // local
    fn starts_with_p(s: String, prefix: String) -> bool {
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
    // local
    fn format_status_line(code: i64) -> String {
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

    /// Extracts an integer option from opts map or returns default-val (non-integer values fall back too).
    // local
    fn opt_i64<U>(opts: Option<HashMap<Symbol, U>>, key: Symbol, default_val: i64) -> i64 {
        if (mapp(opts) && opts.contains_key(key)) {
            let v = (if (0 == 1) { sym("opt") } else { opts.get(key) });
            if (numberp(v) && (!f64p(v))) {
                v
            } else {
                default_val
            }
        } else {
            default_val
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
            if al_truthy(eq_ci_slice_p(raw, lo, hi, "host")) {
                "host"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 6) {
            if al_truthy(eq_ci_slice_p(raw, lo, hi, "accept")) {
                "accept"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 10) {
            if al_truthy(eq_ci_slice_p(raw, lo, hi, "connection")) {
                "connection"
            } else if al_truthy(eq_ci_slice_p(raw, lo, hi, "user-agent")) {
                "user-agent"
            } else if al_truthy(eq_ci_slice_p(raw, lo, hi, "set-cookie")) {
                "set-cookie"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 12) {
            if al_truthy(eq_ci_slice_p(raw, lo, hi, "content-type")) {
                "content-type"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 14) {
            if al_truthy(eq_ci_slice_p(raw, lo, hi, "content-length")) {
                "content-length"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 15) {
            if al_truthy(eq_ci_slice_p(raw, lo, hi, "accept-encoding")) {
                "accept-encoding"
            } else {
                ascii_lower((&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            }
        } else if (n == 17) {
            if al_truthy(eq_ci_slice_p(raw, lo, hi, "transfer-encoding")) {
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
        } else if al_truthy(tchar_p(al_at(s, i))) {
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
        } else if al_truthy({
            let b = al_at(s, i);
            ((b <= 32) || (b == 127))
        }) {
            None
        } else {
            atom_loop(s, al_wrap((i + 1)), n)
        }
    }

    /// Returns t if s is non-empty and safe to place between spaces of an HTTP request line or in Host.
    // local
    fn wire_atom_p(s: String) -> bool {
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
            (if al_truthy(cr_paired_loop(blk, 0, blk.len())) { lf_paired_loop(blk, 0) } else { None })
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
    fn merge_dups_loop<V>(acc0: HashMap<String, V>, dups: HashMap<String, Vec<String>>, keys: Vec<String>) -> HashMap<String, V> {
        let acc = (if (0 == 1) { sym("acc") } else { acc0 });
        if keys.is_none() {
            acc
        } else {
            let k = head(keys);
            let nv = if (k == "set-cookie") {
                cons(acc.get(k), reverse(dups.get(k)))
            } else {
                bytes_concat(cons(acc.get(k), dup_chunks_loop(dups.get(k), None)))
            };
            merge_dups_loop(map_put(acc, k, nv), dups, tail(keys))
        }
    }

    /// Parses header lines from raw[pos..n) into a map keyed by interned lowercase names, joining repeated
    /// fields as merge-dups-loop does (repeats are buffered newest-first in dups so joining stays linear).
    /// Strict mode (requests) returns nil on obs-fold, a missing colon, a non-token name (including
    /// whitespace before the colon), or a control byte in a value; lenient mode (client responses)
    /// skips lines without a colon and trims whitespace around names.
    // local
    fn parse_headers_loop(raw: String, pos: i64, n: i64, acc: HashMap<String, String>, dups: HashMap<String, Vec<String>>, ndups: i64, strict: bool) -> Option<HashMap<String, String>> {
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
                parse_headers_loop(raw, next_pos, n, acc, dups, ndups, strict)
            } else {
                let colon = bytes_find_byte(raw, pos, 58);
                if (al_truthy(strict) &&
                    ((colon < 0) ||
                        (colon >= eol) ||
                        (!(al_truthy(token_range_p(raw, pos, colon)))) ||
                        (!(al_truthy(no_ctl_loop(raw, al_wrap((colon + 1)), eol)))))) {
                    None
                } else if ((colon < 0) || (colon >= eol)) {
                    parse_headers_loop(raw, next_pos, n, acc, dups, ndups, strict)
                } else {
                    let klo = (if al_truthy(strict) { pos } else { trim_left_idx(raw, pos, colon) });
                    let khi = (if al_truthy(strict) { colon } else { trim_right_idx(raw, klo, colon) });
                    if (khi <= klo) {
                        parse_headers_loop(raw, next_pos, n, acc, dups, ndups, strict)
                    } else {
                        let k = intern_header_name(raw, klo, khi);
                        let vlo = trim_left_idx(raw, al_wrap((colon + 1)), eol);
                        let vhi = trim_right_idx(raw, vlo, eol);
                        let v = if (vlo < vhi) {
                            (&raw[vlo..vhi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        } else {
                            ""
                        };
                        if acc.contains_key(k) {
                            parse_headers_loop(raw, next_pos, n, acc, map_put(dups, k, cons(v, (if dups.contains_key(k) { dups.get(k) } else { None }))), al_wrap((ndups + 1)), strict)
                        } else {
                            parse_headers_loop(raw, next_pos, n, map_put(acc, k, v), dups, ndups, strict)
                        }
                    }
                }
            }
        }
    }

    /// Returns a canonical static method string when raw[lo..hi) matches a common HTTP method.
    // local
    fn intern_method(raw: String, lo: i64, hi: i64) -> String {
        let n = al_wrap((hi - lo));
        if ((n == 3) && al_truthy(string_eq_at(raw, lo, "GET"))) {
            "GET"
        } else if ((n == 4) && al_truthy(string_eq_at(raw, lo, "POST"))) {
            "POST"
        } else if ((n == 4) && al_truthy(string_eq_at(raw, lo, "HEAD"))) {
            "HEAD"
        } else if ((n == 3) && al_truthy(string_eq_at(raw, lo, "PUT"))) {
            "PUT"
        } else if ((n == 6) && al_truthy(string_eq_at(raw, lo, "DELETE"))) {
            "DELETE"
        } else {
            (&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Returns a canonical static HTTP version string when raw[lo..hi) matches HTTP/1.1 or HTTP/1.0.
    // local
    fn intern_version(raw: String, lo: i64, hi: i64) -> String {
        let n = al_wrap((hi - lo));
        if ((n == 8) && al_truthy(string_eq_at(raw, lo, "HTTP/1.1"))) {
            "HTTP/1.1"
        } else if ((n == 8) && al_truthy(string_eq_at(raw, lo, "HTTP/1.0"))) {
            "HTTP/1.0"
        } else {
            (&raw[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Returns t if raw[lo..hi) is "HTTP/1." followed by a single minor-version digit.
    // local
    fn http1_version_range_p(raw: String, lo: i64, hi: i64) -> bool {
        if (al_wrap((hi - lo)) == 8) {
            if al_truthy(string_eq_at(raw, lo, "HTTP/1.")) {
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

    /// Parses an HTTP/1.1 request line from raw[0..n) into #('ok method path query version) or
    /// #('err detail "" "" ""), requiring a token method, a target without SP or control bytes, and HTTP/1.x.
    // local
    fn parse_request_line_range(raw: String, n: i64) -> ReqLine {
        let sp1 = bytes_find_byte(raw, 0, 32);
        if ((sp1 <= 0) || (sp1 >= n)) {
            vec![sym("err"), "bad request line", "", "", ""]
        } else {
            let sp2 = bytes_find_byte(raw, al_wrap((sp1 + 1)), 32);
            if ((sp2 <= al_wrap((sp1 + 1))) || (al_wrap((sp2 + 1)) >= n)) {
                vec![sym("err"), "bad request line", "", "", ""]
            } else {
                let tlo = al_wrap((sp1 + 1));
                if (!(al_truthy(token_range_p(raw, 0, sp1)) &&
                    al_truthy(atom_loop(raw, tlo, sp2)) &&
                    al_truthy(http1_version_range_p(raw, al_wrap((sp2 + 1)), n)))) {
                    vec![sym("err"), "bad request line", "", "", ""]
                } else {
                    let method = intern_method(raw, 0, sp1);
                    let qidx = bytes_find_byte(raw, tlo, 63);
                    let has_q = ((qidx >= tlo) && (qidx < sp2));
                    let path = if al_truthy(has_q) {
                        (&raw[tlo..qidx] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    } else {
                        (&raw[tlo..sp2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    };
                    let query = if al_truthy(has_q) {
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

    /// Parses an HTTP/1.1 status line into #('ok version status reason) or #('err detail 0 "").
    // local
    fn parse_status_line(line: String) -> StatusLine {
        let n = line.len();
        let sp1 = bytes_find_byte(line, 0, 32);
        if (sp1 <= 0) {
            vec![sym("err"), "bad status line", 0, ""]
        } else {
            let version = (&line[0..sp1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32);
            let code_str = if (sp2 >= 0) {
                (&line[al_wrap((sp1 + 1))..sp2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                (&line[al_wrap((sp1 + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            };
            let reason = if ((sp2 >= 0) && (al_wrap((sp2 + 1)) < n)) {
                (&line[al_wrap((sp2 + 1))..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                ""
            };
            let code = parse_nonneg_int(code_str);
            if ((code < 100) || (code > 999)) {
                vec![sym("err"), "invalid status code", 0, ""]
            } else {
                vec![sym("ok"), version, code, reason]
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
            if al_truthy(eq_ci_slice_p(val, lo, hi, target_lower)) {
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
    fn should_keep_alive_p(version: String, headers: HashMap<String, String>) -> bool {
        let conn = (if headers.contains_key("connection") { headers.get("connection") } else { "" });
        if (conn.len() == 0) {
            (!(version == "HTTP/1.0"))
        } else if ((conn == "keep-alive") || (conn == "Keep-Alive")) {
            true
        } else if ((conn == "close") || (conn == "Close")) {
            None
        } else if al_truthy(header_has_token_ci_p(conn, "close")) {
            None
        } else if (version == "HTTP/1.0") {
            header_has_token_ci_p(conn, "keep-alive")
        } else {
            true
        }
    }

    /// Reads bytes from fd until "\r\n\r\n" is found (bounded by max-bytes), returning
    /// #('ok header-block rest-buf) or #(err-tag detail "").
    // local
    // !caps: !io
    fn read_header_block(fd: i64, buf: String, max_bytes: i64, timeout_ms: i64, scan_from: i64) -> RdRes {
        let blen = buf.len();
        if (blen == 0) {
            let rem = al_wrap((max_bytes + 4));
            let want = (if (rem < 4096) { rem } else { 4096 });
            let chunk = net::acr_tcp_read_opt(fd, want, timeout_ms);
            if chunk.is_none() {
                vec![sym("timeout"), "header read timeout", ""]
            } else if (chunk.len() == 0) {
                vec![sym("eof"), "clean eof", ""]
            } else {
                read_header_block(fd, chunk, max_bytes, timeout_ms, 0)
            }
        } else {
            let idx = string_find(buf, "\r\n\r\n", scan_from);
            if (idx >= 0) {
                if (idx > max_bytes) {
                    vec![sym("too-large"), "header too large", ""]
                } else {
                    let after = al_wrap((idx + 4));
                    vec![
                        sym("ok"),
                        (&buf[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        if (after == blen) {
                            ""
                        } else {
                            (&buf[after..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        }
                    ]
                }
            } else if (blen >= al_wrap((max_bytes + 4))) {
                vec![sym("too-large"), "header too large", ""]
            } else {
                let rem = al_wrap((al_wrap((max_bytes + 4)) - blen));
                let want = (if (rem < 4096) { rem } else { 4096 });
                let chunk = net::acr_tcp_read_opt(fd, want, timeout_ms);
                if chunk.is_none() {
                    vec![sym("timeout"), "header read timeout", ""]
                } else if (chunk.len() == 0) {
                    vec![sym("eof-partial"), "unexpected eof in headers", ""]
                } else {
                    let next_buf = concat(buf, chunk);
                    let next_scan = (if (blen > 3) { al_wrap((blen - 3)) } else { 0 });
                    read_header_block(fd, next_buf, max_bytes, timeout_ms, next_scan)
                }
            }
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

    /// Consumes trailing chunked headers until an empty CRLF line, returning #('ok "" rest-buf) or #('err detail "").
    /// Trailer lines holding control bytes (a bare CR or LF line end) are rejected so the trailer section
    /// cannot end at a different offset for a recipient that honors bare LF.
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
                } else if (!(al_truthy(no_ctl_loop(line, 0, line.len())))) {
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

    /// Reads all remaining bytes from fd until clean EOF, bounded by max-body.
    // local
    // !caps: !io
    fn read_until_eof_loop(fd: i64, max_body: i64, timeout_ms: i64, total: i64, chunks: Vec<String>) -> RdRes {
        if (total >= max_body) {
            vec![sym("err"), "body too large", ""]
        } else {
            let rem = al_wrap((max_body - total));
            let ask = (if (rem < 16384) { rem } else { 16384 });
            let chunk = net::acr_tcp_read_opt(fd, ask, timeout_ms);
            if chunk.is_none() {
                vec![sym("err"), "timeout reading body", ""]
            } else if (chunk.len() == 0) {
                vec![sym("ok"), bytes_concat(reverse(chunks)), ""]
            } else {
                read_until_eof_loop(fd, max_body, timeout_ms, al_wrap((total + chunk.len())), cons(chunk, chunks))
            }
        }
    }

    /// Builds an HTTP response map with :status, :headers, and :body fields.
    pub fn acr_http_response<K, U, V>(status: i64, headers: Option<HashMap<K, U>>, body: String) -> HashMap<Symbol, V> {
        hrec(HashMap::from([
            (sym(":status"), status),
            (sym(":headers"), (if mapp(headers) { headers } else { HashMap::new() })),
            (sym(":body"), (if stringp(body) { body } else { "" }))
        ]))
    }

    /// Builds a JSON HTTP response with Content-Type: application/json; charset=utf-8.
    pub fn acr_http_json<V>(status: i64, body: String) -> HashMap<Symbol, V> {
        acr_http_response(status, HashMap::from([("content-type", "application/json; charset=utf-8")]), body)
    }

    /// Builds a plain-text HTTP response with Content-Type: text/plain; charset=utf-8.
    pub fn acr_http_text<V>(status: i64, body: String) -> HashMap<Symbol, V> {
        acr_http_response(status, HashMap::from([("content-type", "text/plain; charset=utf-8")]), body)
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
    // local
    fn sanitize_hdr_str(s: String) -> String {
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

    /// Serializes a headers map into reversed "Name: Value\r\n" chunks, one line per cookie for a Set-Cookie list,
    /// and returns #(chunks has-cl has-conn has-te has-host). drop-cl / drop-te omit Content-Length /
    /// Transfer-Encoding fields (names compared OWS-trimmed) of a message whose framing the caller writes itself.
    // local
    fn format_headers_tracked<K, U>(hdrs: HashMap<K, U>, keys: Vec<K>, acc: Vec<String>, has_cl: bool, has_conn: bool, has_te: bool, has_host: bool, drop_cl: bool, drop_te: bool) -> HdrState {
        if keys.is_none() {
            vec![acc, has_cl, has_conn, has_te, has_host]
        } else {
            let k0 = head(keys);
            let ks = sanitize_hdr_str(k0.to_string());
            let v = (if (0 == 1) { sym("v") } else { hdrs.get(k0) });
            let klen = ks.len();
            let kt = trim_ows(ks);
            let ktlen = kt.len();
            if ((al_truthy(drop_cl) && (ktlen == 14) && al_truthy(eq_ci_slice_p(kt, 0, 14, "content-length"))) ||
                (al_truthy(drop_te) &&
                    (ktlen == 17) &&
                    al_truthy(eq_ci_slice_p(kt, 0, 17, "transfer-encoding")))) {
                format_headers_tracked(hdrs, tail(keys), acc, has_cl, has_conn, has_te, has_host, drop_cl, drop_te)
            } else {
                let lines = if ((klen == 10) && al_truthy(eq_ci_slice_p(ks, 0, 10, "set-cookie")) && (v.is_none() || pairp(v))) {
                    format_cookies_loop(ks, v, acc)
                } else {
                    cons(concat(ks, ": ", sanitize_hdr_str(v.to_string()), "\r\n"), acc)
                };
                format_headers_tracked(hdrs, tail(keys), lines, if al_truthy(has_cl) {
                    has_cl
                } else {
                    (if (klen == 14) { eq_ci_slice_p(ks, 0, 14, "content-length") } else { None })
                }, if al_truthy(has_conn) {
                    has_conn
                } else {
                    (if (klen == 10) { eq_ci_slice_p(ks, 0, 10, "connection") } else { None })
                }, if al_truthy(has_te) {
                    has_te
                } else {
                    (if (klen == 17) { eq_ci_slice_p(ks, 0, 17, "transfer-encoding") } else { None })
                }, if al_truthy(has_host) {
                    has_host
                } else {
                    (if (klen == 4) { eq_ci_slice_p(ks, 0, 4, "host") } else { None })
                }, drop_cl, drop_te)
            }
        }
    }

    /// Returns t if status forbids a response body and an implied Content-Length (1xx, 204, 304).
    // local
    fn status_no_body_p<A>(status: A) -> bool {
        let s = (if (0 == 1) { sym("status") } else { status });
        (numberp(s) && ((!f64p(s)) && (((s >= 100) && (s < 200)) || ((s == 204) || (s == 304)))))
    }

    /// Returns t if status is informational (1xx), which a client never takes as the final response to a request.
    // local
    fn status_interim_p<A>(status: A) -> bool {
        let s = (if (0 == 1) { sym("status") } else { status });
        (numberp(s) && ((!f64p(s)) && ((s >= 100) && (s < 200))))
    }

    /// Returns t if any header entry in hdrs specifies Connection containing exact token "close".
    // local
    fn headers_close_loop<K, U>(hdrs: HashMap<K, U>, keys: Vec<K>) -> bool {
        if keys.is_none() {
            None
        } else {
            let k0 = head(keys);
            let ks = sanitize_hdr_str(k0.to_string());
            if ((ks.len() == 10) &&
                al_truthy(eq_ci_slice_p(ks, 0, 10, "connection")) &&
                al_truthy(header_has_token_ci_p(sanitize_hdr_str(hdrs.get(k0).to_string()), "close"))) {
                true
            } else {
                headers_close_loop(hdrs, tail(keys))
            }
        }
    }

    /// Returns t if headers map hdrs explicitly sets a Connection header with exact token "close".
    // local
    fn headers_closes_conn_p<K, U>(hdrs: HashMap<K, U>) -> bool {
        headers_close_loop(hdrs, map_keys(hdrs))
    }

    /// Returns t if response map resp explicitly sets a Connection header with exact token "close".
    // local
    fn resp_closes_conn_p<V>(resp0: HashMap<Symbol, V>) -> bool {
        let resp = (if (0 == 1) { sym("resp") } else { resp0 });
        if (resp.contains_key(sym(":headers")) && mapp(resp.get(sym(":headers")))) {
            headers_closes_conn_p(resp.get(sym(":headers")))
        } else {
            None
        }
    }

    /// Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write. For HEAD
    /// requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
    /// carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
    /// response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
    // local
    // !caps: !io
    fn write_http_response<V>(fd: i64, resp0: HashMap<Symbol, V>, keep_alive: bool, timeout_ms: i64, head_p: bool) -> bool {
        let resp = (if (0 == 1) { sym("resp") } else { resp0 });
        let status = (if resp.contains_key(sym(":status")) { resp.get(sym(":status")) } else { 200 });
        let hdrs = if (resp.contains_key(sym(":headers")) && mapp(resp.get(sym(":headers")))) {
            resp.get(sym(":headers"))
        } else {
            HashMap::new()
        };
        let body0 = if (resp.contains_key(sym(":body")) && stringp(resp.get(sym(":body")))) {
            resp.get(sym(":body"))
        } else {
            ""
        };
        let no_body = status_no_body_p(status);
        let body = (if (al_truthy(head_p) || al_truthy(no_body)) { "" } else { body0 });
        let cl_line = if al_truthy(no_body) {
            ""
        } else {
            concat("content-length: ", body0.len().to_string(), "\r\n")
        };
        let status_line = format_status_line(status);
        let hlen = hdrs.len();
        let conn_hdr = if al_truthy(keep_alive) {
            "connection: keep-alive\r\n\r\n"
        } else {
            "connection: close\r\n\r\n"
        };
        let wire = (if (hlen == 0) { concat(status_line, cl_line, conn_hdr, body) } else { (if ((hlen == 1) && hdrs.contains_key("content-type")) { concat(status_line, "content-type: ", sanitize_hdr_str(hdrs.get("content-type").to_string()), "\r\n", cl_line, conn_hdr, body) } else { {
            let keep_cl = if al_truthy(head_p) {
                head_p
            } else {
                (numberp(status) && ((!f64p(status)) && (status == 304)))
            };
            let ft = format_headers_tracked(hdrs, map_keys(hdrs), vec![status_line], None, None, None, None, (!al_truthy(keep_cl)), true);
            let h1 = al_at(ft, 0);
            let has_cl = al_at(ft, 1);
            let has_conn = al_at(ft, 2);
            let has_te = al_at(ft, 3);
            let h2 = if (al_truthy(no_body) || al_truthy(has_cl) || al_truthy(has_te)) {
                h1
            } else {
                cons(cl_line, h1)
            };
            let h3 = if al_truthy(has_conn) {
                h2
            } else {
                cons(
                    (if al_truthy(keep_alive) { "connection: keep-alive\r\n" } else { "connection: close\r\n" }),
                    h2
                )
            };
            let parts = (if (body.len() > 0) { cons(body, cons("\r\n", h3)) } else { cons("\r\n", h3) });
            bytes_concat(reverse(parts))
        } }) });
        let nw = net::acr_tcp_write_opt(fd, wire, timeout_ms);
        ((!nw.is_none()) && (nw == wire.len()))
    }

    /// Starts a chunked HTTP/1.1 or SSE response stream on req (or raw socket fd), writing headers immediately
    /// (handler Content-Length / Transfer-Encoding are replaced by chunked framing; a 1xx status never keeps the
    /// connection alive). Returns a stream handle map to pass to acr-http-stream-chunk and acr-http-stream-end.
    // !caps: !io
    pub fn acr_http_stream_start<A, K, U, V>(req_or_fd: A, status: i64, headers: Option<HashMap<K, U>>) -> HashMap<Symbol, V> {
        let rq = (if (0 == 1) { sym("req") } else { req_or_fd });
        let is_req = mapp(rq);
        let fd = (if al_truthy(is_req) { rq.get(sym(":fd")) } else { rq });
        let ka = if (al_truthy(is_req) &&
                rq.contains_key(sym(":keep-alive")) &&
                (!al_truthy(status_interim_p(status)))) {
            rq.get(sym(":keep-alive"))
        } else {
            None
        };
        let tmo = if (al_truthy(is_req) && rq.contains_key(sym(":write-timeout-ms"))) {
            rq.get(sym(":write-timeout-ms"))
        } else {
            15000
        };
        let hdrs = (if mapp(headers) { headers } else { HashMap::new() });
        let ka_eff = (if al_truthy(ka) { (!al_truthy(headers_closes_conn_p(hdrs))) } else { None });
        let status_line = format_status_line(status);
        let ft = format_headers_tracked(hdrs, map_keys(hdrs), vec![status_line], None, None, None, None, true, true);
        let h1 = al_at(ft, 0);
        let has_conn = al_at(ft, 2);
        let h2 = cons("transfer-encoding: chunked\r\n", h1);
        let h3 = if al_truthy(has_conn) {
            h2
        } else {
            cons((if al_truthy(ka_eff) { "connection: keep-alive\r\n" } else { "connection: close\r\n" }), h2)
        };
        let wire = bytes_concat(reverse(cons("\r\n", h3)));
        let nw = net::acr_tcp_write_opt(fd, wire, tmo);
        let ok = ((!nw.is_none()) && (nw == wire.len()));
        hrec(HashMap::from([
            (sym(":fd"), fd),
            (sym(":keep-alive"), ka_eff),
            (sym(":timeout-ms"), tmo),
            (sym(":ok"), ok)
        ]))
    }

    /// Writes one HTTP/1.1 chunked transfer-encoding frame to stream handle st, returning t on success or nil on error.
    // !caps: !io
    pub fn acr_http_stream_chunk<V>(st0: HashMap<Symbol, V>, data: String) -> bool {
        let st = (if (0 == 1) { sym("stream") } else { st0 });
        if (!al_truthy(st.get(sym(":ok")))) {
            None
        } else {
            let n = data.len();
            if (n == 0) {
                true
            } else {
                let fd = st.get(sym(":fd"));
                let tmo = st.get(sym(":timeout-ms"));
                let frame = concat(int_to_hex(n), "\r\n", data, "\r\n");
                let nw = net::acr_tcp_write_opt(fd, frame, tmo);
                ((!nw.is_none()) && (nw == frame.len()))
            }
        }
    }

    /// Finalizes a chunked HTTP/1.1 stream by writing the terminating "0\r\n\r\n" chunk.
    /// Returns a streamed completion marker map so handlers can return it directly.
    // !caps: !io
    pub fn acr_http_stream_end<U, V>(st0: HashMap<Symbol, U>) -> HashMap<Symbol, V> {
        let st = (if (0 == 1) { sym("stream") } else { st0 });
        if (!al_truthy(st.get(sym(":ok")))) {
            hrec(HashMap::from([(sym(":streamed"), true), (sym(":keep-alive"), None), (sym(":ok"), None)]))
        } else {
            let fd = st.get(sym(":fd"));
            let tmo = st.get(sym(":timeout-ms"));
            let nw = net::acr_tcp_write_opt(fd, "0\r\n\r\n", tmo);
            let ok = ((!nw.is_none()) && (nw == 5));
            hrec(HashMap::from([
                (sym(":streamed"), true),
                (sym(":keep-alive"), (if al_truthy(ok) { st.get(sym(":keep-alive")) } else { None })),
                (sym(":ok"), ok)
            ]))
        }
    }

    /// Checks whether route method matches request method ("*" matches any method).
    // local
    fn route_method_ok_p(route_method: String, req_method: String) -> bool {
        ((route_method == "*") || (route_method == req_method))
    }

    /// Dispatches req against routes list: supports (list 'prefix method prefix handler)
    /// and (list method pattern handler) where trailing "*" denotes a prefix route.
    // local
    // !caps: (!io !actors !dyn)
    fn router_dispatch_loop<R, V, W>(routes: Vec<R>, req: HashMap<Symbol, V>, method: String, path: String) -> HashMap<Symbol, W> {
        if routes.is_none() {
            acr_http_text(404, "Not Found")
        } else {
            let r0 = (if (0 == 1) { sym("route") } else { head(routes) });
            if (pairp(r0) && al_eq(head(r0), sym("prefix"))) {
                let rm = nth(1, r0);
                let rp = nth(2, r0);
                let rfn = nth(3, r0);
                if (al_truthy(route_method_ok_p(rm, method)) && al_truthy(starts_with_p(path, rp))) {
                    rfn(req)
                } else {
                    router_dispatch_loop(tail(routes), req, method, path)
                }
            } else if pairp(r0) {
                let rm = nth(0, r0);
                let rp = nth(1, r0);
                let rfn = nth(2, r0);
                let rplen = rp.len();
                let matched = (if (!(al_truthy(route_method_ok_p(rm, method)))) { None } else { (if ((rplen > 0) && (al_at(rp, al_wrap((rplen - 1))) == 42)) { starts_with_p(path, (&rp[0..al_wrap((rplen - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)) } else { (path == rp) }) });
                if al_truthy(matched) {
                    rfn(req)
                } else {
                    router_dispatch_loop(tail(routes), req, method, path)
                }
            } else {
                router_dispatch_loop(tail(routes), req, method, path)
            }
        }
    }

    /// Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback.
    // !caps: (!io !actors !dyn)
    pub fn acr_http_router<R, V, W>(routes: Vec<R>) -> impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W> {
        (|req: HashMap<Symbol, V>| -> HashMap<Symbol, W> {
            let rq = (if (0 == 1) { sym("req") } else { req });
            router_dispatch_loop(routes, req, rq.get(sym(":method")), rq.get(sym(":path")))
        })
    }

    /// Parses one complete HTTP/1.1 request from fd + leftover buf, returning #('ok "" req next-buf)
    /// or #(err-tag detail nil ""). The request head is validated strictly (CRLF-only framing, no NUL,
    /// token field names, no obs-fold) before any framing decision is taken from its fields.
    // local
    // !caps: !io
    fn read_http_request<V>(fd: i64, buf: String, cfg: HashMap<Symbol, i64>) -> (Symbol, String, Option<HashMap<Symbol, V>>, String) {
        let max_hdr = cfg.get(sym(":max-header-bytes"));
        let max_body = cfg.get(sym(":max-body-bytes"));
        let rd_tmo = cfg.get(sym(":read-timeout-ms"));
        let wr_tmo = cfg.get(sym(":write-timeout-ms"));
        let hr = read_header_block(fd, buf, max_hdr, rd_tmo, 0);
        if (!(al_eq(al_at(hr, 0), sym("ok")))) {
            vec![al_at(hr, 0), al_at(hr, 1), None, ""]
        } else {
            let hdr_block = al_at(hr, 1);
            let rest0 = al_at(hr, 2);
            let hblen = hdr_block.len();
            let first_crlf = string_find(hdr_block, "\r\n", 0);
            let rline_end = (if (first_crlf >= 0) { first_crlf } else { hblen });
            let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { hblen });
            let rl = if al_truthy(head_framing_ok_p(hdr_block)) {
                parse_request_line_range(hdr_block, rline_end)
            } else {
                vec![sym("err"), "invalid header framing", "", "", ""]
            };
            let headers = if al_eq(al_at(rl, 0), sym("ok")) {
                parse_headers_loop(hdr_block, hdr_start, hblen, HashMap::new(), HashMap::new(), 0, true)
            } else {
                None
            };
            if (!(al_eq(al_at(rl, 0), sym("ok")))) {
                vec![sym("bad-request"), al_at(rl, 1), None, ""]
            } else if headers.is_none() {
                vec![sym("bad-request"), "invalid header field", None, ""]
            } else {
                let method = al_at(rl, 1);
                let path = al_at(rl, 2);
                let query = al_at(rl, 3);
                let version = al_at(rl, 4);
                let ka = should_keep_alive_p(version, headers);
                let has_te = headers.contains_key("transfer-encoding");
                let te = (if al_truthy(has_te) { headers.get("transfer-encoding") } else { "" });
                let has_cl = headers.contains_key("content-length");
                if (al_truthy(has_te) && al_truthy(has_cl)) {
                    vec![sym("bad-request"), "conflicting transfer-encoding and content-length", None, ""]
                } else if al_truthy(has_te) {
                    if (!(ascii_lower(trim_ows(te)) == "chunked")) {
                        vec![sym("bad-request"), "unsupported transfer-encoding", None, ""]
                    } else {
                        let br = read_chunked_loop(fd, rest0, max_body, rd_tmo, 0, None);
                        if al_eq(al_at(br, 0), sym("body-too-large")) {
                            vec![sym("body-too-large"), al_at(br, 1), None, ""]
                        } else if (!(al_eq(al_at(br, 0), sym("ok")))) {
                            vec![sym("bad-request"), al_at(br, 1), None, ""]
                        } else {
                            vec![
                                sym("ok"),
                                "",
                                hrec(HashMap::from([
                                    (sym(":method"), method),
                                    (sym(":path"), path),
                                    (sym(":query"), query),
                                    (sym(":version"), version),
                                    (sym(":headers"), headers),
                                    (sym(":body"), al_at(br, 1)),
                                    (sym(":fd"), fd),
                                    (sym(":keep-alive"), ka),
                                    (sym(":write-timeout-ms"), wr_tmo)
                                ])),
                                al_at(br, 2)
                            ]
                        }
                    }
                } else if al_truthy(has_cl) {
                    let cl = parse_nonneg_int(headers.get("content-length"));
                    if (cl < 0) {
                        vec![sym("bad-request"), "invalid content-length", None, ""]
                    } else if (cl > max_body) {
                        vec![sym("body-too-large"), "body too large", None, ""]
                    } else {
                        let br = read_exact_body(fd, rest0, cl, rd_tmo);
                        if (!(al_eq(al_at(br, 0), sym("ok")))) {
                            vec![sym("bad-request"), al_at(br, 1), None, ""]
                        } else {
                            vec![
                                sym("ok"),
                                "",
                                hrec(HashMap::from([
                                    (sym(":method"), method),
                                    (sym(":path"), path),
                                    (sym(":query"), query),
                                    (sym(":version"), version),
                                    (sym(":headers"), headers),
                                    (sym(":body"), al_at(br, 1)),
                                    (sym(":fd"), fd),
                                    (sym(":keep-alive"), ka),
                                    (sym(":write-timeout-ms"), wr_tmo)
                                ])),
                                al_at(br, 2)
                            ]
                        }
                    }
                } else {
                    vec![
                        sym("ok"),
                        "",
                        hrec(HashMap::from([
                            (sym(":method"), method),
                            (sym(":path"), path),
                            (sym(":query"), query),
                            (sym(":version"), version),
                            (sym(":headers"), headers),
                            (sym(":body"), ""),
                            (sym(":fd"), fd),
                            (sym(":keep-alive"), ka),
                            (sym(":write-timeout-ms"), wr_tmo)
                        ])),
                        rest0
                    ]
                }
            }
        }
    }

    /// Serves sequential HTTP/1.1 keep-alive requests on one accepted TCP connection. A 1xx handler response
    /// ends it, or the peer would take the answer to its next pipelined request as this one's final response.
    // local
    // !caps: (!io !actors !dyn)
    fn conn_serve_loop<V, W>(fd: i64, buf: String, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, rem_reqs: i64) -> Symbol {
        if (rem_reqs <= 0) {
            sym("max-requests")
        } else {
            let rr = read_http_request(fd, buf, cfg);
            let req0 = al_at(rr, 2);
            if ((!(al_eq(al_at(rr, 0), sym("ok")))) || req0.is_none()) {
                let tag = al_at(rr, 0);
                let wr_tmo = cfg.get(sym(":write-timeout-ms"));
                if al_eq(tag, sym("too-large")) {
                    write_http_response(fd, acr_http_text(431, "Request Header Fields Too Large"), None, wr_tmo, None);
                } else if al_eq(tag, sym("body-too-large")) {
                    write_http_response(fd, acr_http_text(413, "Content Too Large"), None, wr_tmo, None);
                } else if al_eq(tag, sym("bad-request")) {
                    write_http_response(fd, acr_http_text(400, "Bad Request"), None, wr_tmo, None);
                } else {
                    None;
                }
                tag
            } else {
                let req1 = (if (0 == 1) { sym("req") } else { req0 });
                let next_buf = al_at(rr, 3);
                let ka = (if al_truthy(req1.get(sym(":keep-alive"))) { (rem_reqs > 1) } else { None });
                let req = if al_eq(req1.get(sym(":keep-alive")), ka) {
                    req1
                } else {
                    map_put(req1, sym(":keep-alive"), ka)
                };
                let wr_tmo = cfg.get(sym(":write-timeout-ms"));
                let head_p = (req.get(sym(":method")) == "HEAD");
                let resp = (if (0 == 1) { sym("resp") } else { handler(req) });
                if (mapp(resp) && al_truthy(resp.get(sym(":streamed")))) {
                    if (al_truthy(ka) && al_truthy(resp.get(sym(":keep-alive")))) {
                        conn_serve_loop(fd, next_buf, handler, cfg, al_wrap((rem_reqs - 1)))
                    } else {
                        sym("stream-done")
                    }
                } else if mapp(resp) {
                    let ka2 = if al_truthy(ka) {
                        (
                            (!al_truthy(status_interim_p(resp.get(sym(":status"))))) &&
                            (!al_truthy(resp_closes_conn_p(resp)))
                        )
                    } else {
                        None
                    };
                    let wok = write_http_response(fd, resp, ka2, wr_tmo, head_p);
                    if (al_truthy(wok) && al_truthy(ka2)) {
                        conn_serve_loop(fd, next_buf, handler, cfg, al_wrap((rem_reqs - 1)))
                    } else {
                        sym("done")
                    }
                } else {
                    write_http_response(fd, acr_http_text(500, "Invalid Handler Response"), None, wr_tmo, None);
                    sym("bad-resp")
                }
            }
        }
    }

    /// Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting.
    // local
    // !caps: (!io !actors !dyn)
    fn conn_actor<V, W>(fd: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, reaper: Pid) -> Symbol {
        conn_serve_loop(fd, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")));
        net::acr_tcp_close(fd);
        send(reaper, vec![sym("closed"), self_()]);
        sym("ok")
    }

    /// Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
    /// and immediately closes any client fd whose connection actor crashed before normal cleanup.
    // local
    // !caps: (!io !actors !dyn)
    fn conn_reaper_loop<V, W>(handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, reaper_self: Pid, active: HashMap<Pid, i64>) -> Symbol {
        let msg = recv();
        if (numberp(msg) && (!f64p(msg))) {
            let cfd = msg;
            let cpid = spawn(
                (|| {
                    conn_actor(cfd, handler, cfg, reaper_self)
                }),
                None
            );
            monitor(cpid);
            conn_reaper_loop(handler, cfg, reaper_self, map_put(active, cpid, cfd))
        } else if (pairp(msg) && al_eq(head(msg), sym("accept"))) {
            let cfd = nth(1, msg);
            let cpid = spawn(
                (|| {
                    conn_actor(cfd, handler, cfg, reaper_self)
                }),
                None
            );
            monitor(cpid);
            conn_reaper_loop(handler, cfg, reaper_self, map_put(active, cpid, cfd))
        } else if (pairp(msg) && al_eq(head(msg), sym("closed"))) {
            let cpid = nth(1, msg);
            let next_active = (if active.contains_key(cpid) { map_del(active, cpid) } else { active });
            conn_reaper_loop(handler, cfg, reaper_self, next_active)
        } else if (pairp(msg) && al_eq(head(msg), sym("down"))) {
            let cpid = nth(1, msg);
            let reason = nth(2, msg);
            if active.contains_key(cpid) {
                if (!(al_eq(reason, sym("normal")))) {
                    net::acr_tcp_close(active.get(cpid));
                }
                conn_reaper_loop(handler, cfg, reaper_self, map_del(active, cpid))
            } else {
                conn_reaper_loop(handler, cfg, reaper_self, active)
            }
        } else if (pairp(msg) && al_eq(head(msg), sym("stop"))) {
            send(nth(1, msg), vec![sym("reaper-stopped"), reaper_self]);
            sym("stopped")
        } else {
            conn_reaper_loop(handler, cfg, reaper_self, active)
        }
    }

    /// Supervised TCP accept loop forwarding each accepted client fd to the connection reaper.
    // local
    // !caps: (!io !actors)
    fn accept_loop_actor(lfd: i64, reaper: Pid, poll_ms: i64) -> Symbol {
        let cfd = net::acr_tcp_accept_opt(lfd, poll_ms);
        if (!cfd.is_none()) {
            send(reaper, cfd);
        }
        accept_loop_actor(lfd, reaper, poll_ms)
    }

    /// Binds, supervises and wires the server actors for acr-http-start, returning the handle map or nil.
    // local
    // !caps: (!io !actors !dyn)
    fn http_start_impl<U, V, W, X>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, opts: Option<HashMap<Symbol, U>>) -> Option<HashMap<Symbol, X>> {
        let lp = net::acr_tcp_listen_opt(port);
        if lp.is_none() {
            None
        } else {
            let lfd = head(lp);
            let bound_port = tail(lp);
            let cfg = HashMap::from([
                (sym(":read-timeout-ms"), opt_i64(opts, sym(":read-timeout-ms"), 15000)),
                (sym(":write-timeout-ms"), opt_i64(opts, sym(":write-timeout-ms"), 15000)),
                (sym(":max-header-bytes"), opt_i64(opts, sym(":max-header-bytes"), 65536)),
                (sym(":max-body-bytes"), opt_i64(opts, sym(":max-body-bytes"), 16777216)),
                (sym(":max-keep-alive-requests"), opt_i64(opts, sym(":max-keep-alive-requests"), 1000))
            ]);
            let poll_ms = opt_i64(opts, sym(":accept-poll-ms"), 200);
            let reaper = spawn(
                (|| {
                    conn_reaper_loop(handler, cfg, self_(), HashMap::new())
                }),
                None
            );
            let specs = vec![vec![sym("http-listener"), accept_loop_actor, vec![lfd, reaper, poll_ms]]];
            let sup_pid = sup::start_supervisor_opts(sym("one-for-one"), specs, 100, 60);
            let _ready = {
                let __xar_msg = recv_timeout(5000); // recv-match
                match __xar_msg {
                    None => {
                        sym("timeout")
                    }
                    Some(__xar_m) => {
                        if ((is_pair(__xar_m) && (head(__xar_m) == sym("sup-ready")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|p| (p == sup_pid))(head(tail(__xar_m)))) {
                            let p = head(tail(__xar_m));
                            sym("ok")
                        } else {
                            None
                        }
                    }
                }
            };
            hrec(HashMap::from([
                (sym(":lfd"), lfd),
                (sym(":port"), bound_port),
                (sym(":sup"), sup_pid),
                (sym(":reaper"), reaper)
            ]))
        }
    }

    /// Starts a supervised green-actor HTTP/1.1 server on port (0 for ephemeral 127.0.0.1 port) with opts map.
    /// Returns a server handle map on success, or nil if binding fails (gradual result, like acr_net's compat API).
    // !caps: (!io !actors !dyn)
    pub fn acr_http_start<U, V, W, R>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, opts: Option<HashMap<Symbol, U>>) -> R {
        let srv = (if (0 == 1) { sym("server") } else { http_start_impl(port, handler, opts) });
        srv
    }

    /// Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map.
    // !caps: (!io !actors !dyn)
    pub fn acr_http_listen<V, W, R>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>) -> R {
        acr_http_start(port, handler, HashMap::new())
    }

    /// Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options.
    // !caps: (!io !actors !dyn)
    pub fn acr_http_serve<V, W, R>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>) -> R {
        acr_http_start(port, handler, HashMap::new())
    }

    /// Returns the bound TCP port number of a running HTTP server handle.
    pub fn acr_http_port<V>(handle: HashMap<Symbol, V>) -> i64 {
        let h = (if (0 == 1) { sym("handle") } else { handle });
        h.get(sym(":port"))
    }

    /// Cleanly stops a running HTTP server: shuts down supervisor, closes listener socket, and stops reaper.
    // !caps: (!io !actors)
    pub fn acr_http_stop<V>(handle0: HashMap<Symbol, V>) -> bool {
        let handle = (if (0 == 1) { sym("handle") } else { handle0 });
        let sup_pid = handle.get(sym(":sup"));
        let lfd = handle.get(sym(":lfd"));
        let reaper = handle.get(sym(":reaper"));
        let me = self_();
        send(sup_pid, vec![sym("stop"), me]);
        net::acr_tcp_close(lfd);
        {
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    sym("timeout");
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("sup-stopped")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) &&
                        (|p| (p == sup_pid))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        sym("ok");
                    }
                }
            }
        }
        send(reaper, vec![sym("stop"), me]);
        {
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    sym("timeout");
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("reaper-stopped")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) &&
                        (|p| (p == reaper))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        sym("ok");
                    }
                }
            }
        }
        true
    }

    /// Reads a final response body from buf then fd: none for HEAD/101/204/304, else chunked, Content-Length,
    /// or until EOF. Returns #(ok body rest) or #(err msg "").
    // local
    // !caps: !io
    fn read_response_body(fd: i64, method: String, status: i64, headers: HashMap<String, String>, buf: String, timeout_ms: i64) -> (Symbol, String, String) {
        let te = (if headers.contains_key("transfer-encoding") { headers.get("transfer-encoding") } else { "" });
        if ((method == "HEAD") || (status == 101) || (status == 204) || (status == 304)) {
            vec![sym("ok"), "", buf]
        } else if ((te.len() > 0) && al_truthy(str_contains_ci(te, "chunked"))) {
            read_chunked_loop(fd, buf, 16777216, timeout_ms, 0, None)
        } else if headers.contains_key("content-length") {
            let cl = parse_nonneg_int(headers.get("content-length"));
            if ((cl < 0) || (cl > 16777216)) {
                vec![sym("err"), "invalid content-length", ""]
            } else {
                read_exact_body(fd, buf, cl, timeout_ms)
            }
        } else if (buf.len() > 0) {
            read_until_eof_loop(fd, 16777216, timeout_ms, buf.len(), vec![buf])
        } else {
            read_until_eof_loop(fd, 16777216, timeout_ms, 0, None)
        }
    }

    /// Reads the final HTTP/1.1 response from buf then fd, skipping up to remaining 1xx interim responses (100,
    /// 103, ...) and keeping the bytes after each; 101 is final with no body. Returns the response map or nil.
    // local
    // !caps: !io
    fn read_http_response<V>(fd: i64, method: String, timeout_ms: i64, buf: String, remaining: i64) -> Option<HashMap<Symbol, V>> {
        let hr = read_header_block(fd, buf, 65536, timeout_ms, 0);
        if (!(al_eq(al_at(hr, 0), sym("ok")))) {
            None
        } else {
            let hdr_block = al_at(hr, 1);
            let rest0 = al_at(hr, 2);
            let hblen = hdr_block.len();
            let first_crlf = string_find(hdr_block, "\r\n", 0);
            let sline = if (first_crlf >= 0) {
                (&hdr_block[0..first_crlf] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                hdr_block
            };
            let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { hblen });
            let sl = parse_status_line(sline);
            if (!(al_eq(al_at(sl, 0), sym("ok")))) {
                None
            } else if ((al_at(sl, 2) < 200) && (!(al_at(sl, 2) == 101))) {
                if (remaining > 0) {
                    read_http_response(fd, method, timeout_ms, rest0, al_wrap((remaining - 1)))
                } else {
                    None
                }
            } else {
                let status = al_at(sl, 2);
                let headers0 = parse_headers_loop(hdr_block, hdr_start, hblen, HashMap::new(), HashMap::new(), 0, None);
                let headers = (if headers0.is_none() { HashMap::new() } else { headers0 });
                let br = read_response_body(fd, method, status, headers, rest0, timeout_ms);
                if al_eq(al_at(br, 0), sym("ok")) {
                    hrec(HashMap::from([
                        (sym(":status"), status),
                        (sym(":reason"), al_at(sl, 3)),
                        (sym(":version"), al_at(sl, 1)),
                        (sym(":headers"), headers),
                        (sym(":body"), al_at(br, 1))
                    ]))
                } else {
                    None
                }
            }
        }
    }

    /// Validates the request target and performs the request for acr-http-request, returning the response or nil.
    // local
    // !caps: !io
    fn http_request_impl<K, U, V>(host: String, port: i64, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, timeout_ms: i64) -> Option<HashMap<Symbol, V>> {
        let req_path = (if (stringp(path) && (path.len() > 0)) { path } else { "/" });
        if (!(stringp(method) &&
            al_truthy(token_range_p(method, 0, method.len())) &&
            al_truthy(wire_atom_p(req_path)) &&
            al_truthy(wire_atom_p(host)))) {
            None
        } else {
            acr_http_send_request(host, port, method, req_path, headers, body, timeout_ms)
        }
    }

    /// Performs an HTTP/1.1 request to host:port with method, path, headers map, body, and timeout-ms.
    /// Supports Content-Length and Transfer-Encoding: chunked responses; returns response map or nil
    /// (a gradual result, like acr_net's compat API, so callers keep using it without a nil check).
    /// Returns nil without connecting when method is not a token or path/host hold SP, CTL, or DEL bytes,
    /// so caller-supplied strings can never inject extra header lines or a second pipelined request.
    // !caps: !io
    pub fn acr_http_request<K, U, R>(host: String, port: i64, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, timeout_ms: i64) -> R {
        let resp = if (0 == 1) {
            sym("resp")
        } else {
            http_request_impl(host, port, method, path, headers, body, timeout_ms)
        };
        resp
    }

    /// Connects, writes one validated HTTP/1.1 request, and reads the response for acr-http-request.
    // local
    // !caps: !io
    fn acr_http_send_request<K, U, V>(host: String, port: i64, method: String, req_path: String, headers: Option<HashMap<K, U>>, body: String, timeout_ms: i64) -> Option<HashMap<Symbol, V>> {
        let fd = net::acr_tcp_connect_opt(host, port, timeout_ms);
        if fd.is_none() {
            None
        } else {
            let hdrs = (if mapp(headers) { headers } else { HashMap::new() });
            let req_body = (if stringp(body) { body } else { "" });
            let req_line = concat(method, " ", req_path, " HTTP/1.1\r\n");
            let ft = format_headers_tracked(hdrs, map_keys(hdrs), vec![req_line], None, None, None, None, true, None);
            let h1 = al_at(ft, 0);
            let has_cl = al_at(ft, 1);
            let has_conn = al_at(ft, 2);
            let has_te = al_at(ft, 3);
            let has_host = al_at(ft, 4);
            let h2 = if al_truthy(has_host) {
                h1
            } else {
                cons(concat("Host: ", host, ":", port.to_string(), "\r\n"), h1)
            };
            let h3 = (if al_truthy(has_conn) { h2 } else { cons("Connection: close\r\n", h2) });
            let h4 = if (al_truthy(has_cl) ||
                    al_truthy(has_te) ||
                    ((req_body.len() == 0) && ((method == "GET") || (method == "HEAD")))) {
                h3
            } else {
                cons(concat("Content-Length: ", req_body.len().to_string(), "\r\n"), h3)
            };
            let parts = (if (req_body.len() > 0) { cons(req_body, cons("\r\n", h4)) } else { cons("\r\n", h4) });
            let wire = bytes_concat(reverse(parts));
            let nw = net::acr_tcp_write_opt(fd, wire, timeout_ms);
            if (nw.is_none() || (!(nw == wire.len()))) {
                net::acr_tcp_close(fd);
                None
            } else {
                let resp = read_http_response(fd, method, timeout_ms, "", 16);
                net::acr_tcp_close(fd);
                resp
            }
        }
    }

    /// Convenience HTTP/1.1 GET client returning response map or nil on error.
    // !caps: !io
    pub fn acr_http_get<R>(host: String, port: i64, path: String) -> R {
        acr_http_request(host, port, "GET", path, HashMap::new(), "", 10000)
    }

    /// Convenience HTTP/1.1 POST client returning response map or nil on error.
    // !caps: !io
    pub fn acr_http_post<K, U, R>(host: String, port: i64, path: String, headers: Option<HashMap<K, U>>, body: String) -> R {
        acr_http_request(host, port, "POST", path, headers, body, 10000)
    }

}

