// [Alien pure view (rust) | 189 fns, 9 structs | 105 effectful]
// effects: spawn=10
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_http {
    // export: acr-http-start, acr-http-listen, acr-http-serve, acr-http-serve-multi, acr-http-stop, acr-http-port, acr-http-response, acr-http-json, acr-http-text, acr-http-stream-start, acr-http-stream-chunk, acr-http-stream-end, acr-http-send-file, acr-http-router, acr-http-router-typed, acr-http-route, acr-http-route-prefix, route, acr-http-request, acr-http-get, acr-http-post, acr-http-pool-start, acr-http-pool-request, acr-http-pool-stats, acr-http-pool-stop, httppoolcmd, httpssession, acr-https-serve, acr-https-serve-opts, acr-https-serve-routes, acr-https-serve-routes-opts, acr-https-fetch-pinned, acr-https-connect-pinned, acr-https-session-request, acr-https-session-close

    use acr_net as net;

    use acr_supervisor as sup;

    use acr_tls as tls;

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

    /// Messages sent to the per-stream TLS writer actor backing chunked/SSE responses over HTTPS.
    #[derive(Debug, Clone, PartialEq)]
    pub enum TlsStreamCmd {
        TlsStreamWrite(Pid<TlsStreamAns>, String),
        TlsStreamFinish(Pid<TlsStreamAns>, String),
        TlsStreamFinishAck,
        TlsStreamCancel,
    }

    /// Replies from the per-stream TLS writer actor, plus the marker acr-http-stream-start leaves in its
    /// caller's mailbox the moment it hands that connection's TLSConnection to a stream writer actor.
    /// From then on the caller's own copy of the TLS state is stale: encrypting with it would reuse an
    /// AEAD sequence number, so https-conn-serve-loop checks for this marker before writing a response.
    /// TlsStreamGone is the self-addressed stand-in for the stream writer's one down notice (the writer is monitored
    /// once, at stream start), left by whichever stream wait consumed that notice. TlsStreamProxyWrite and
    /// TlsStreamProxyFinish carry replies from the one-shot linked proxy used by non-starter callers.
    #[derive(Debug, Clone, PartialEq)]
    pub enum TlsStreamAns {
        TlsStreamWriteRes(Pid<TlsStreamCmd>, bool),
        TlsStreamFinishRes(Pid<TlsStreamCmd>, bool, Option<tls::Tlsconnection>),
        TlsStreamTaken(Pid<TlsStreamCmd>),
        TlsStreamGone(Pid<TlsStreamCmd>),
        TlsStreamProxyWrite(Pid<TlsStreamAns>, bool),
        TlsStreamProxyFinish(Pid<TlsStreamAns>, bool, Option<tls::Tlsconnection>),
    }

    /// Mailbox protocol of a per-connection HTTP/HTTPS actor: the reaper only monitors and kills it, so no
    /// module message is ever sent to the handle. The marker names that empty protocol and closes the reaper
    /// alias chain; no value of it is built or sent.
    #[derive(Debug, Clone, PartialEq)]
    pub enum HttpConnMsg {
        HttpConnUnmodelled,
    }

    /// Handles the HTTPS reaper tracks in its active map: per-connection actors and the per-stream TLS
    /// writers registered by 'track-writer, which it likewise only monitors and kills.
    pub type HttpsTracked = AlienVal<(HttpConnMsg, TlsStreamCmd)>;

    /// Messages accepted by the HTTPS reaper: (list 'accept-fd client-fd), (list 'track-writer wpid),
    /// (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to) and (list 'stop reply-to).
    /// The accept loop hands over a raw accepted socket; its TLS handshake runs inside the per-connection actor
    /// the reaper spawns.
    pub type HttpsReaperMsg = Vec<AlienVal<(Symbol, i64, Pid<HttpsTracked>, Pid<TlsStreamCmd>, Pid<sup::Supnotice>, sup::Suppid)>>;

    /// Messages accepted by the plain-HTTP connection reaper: a bare accepted client fd, or one of the
    /// list commands (list 'accept fd), (list 'closed conn-pid), (list 'drained acceptor), (list 'drain n reply-to)
    /// and (list 'stop reply-to). Typed senders build those commands with cons so the wire list keeps one
    /// closed-union element type.
    pub type HttpReaperMsg = AlienVal<(i64, Vec<AlienVal<(Symbol, i64, Pid<HttpConnMsg>, Pid<sup::Supnotice>, sup::Suppid)>>)>;

    /// The manager transfers idle sockets; callers perform all connect/write/read operations.
    #[derive(Debug, Clone, PartialEq)]
    pub enum HttpPoolCmd {
        HttpPoolCheckout(Pid<HttpPoolReply>, i64, String, i64),
        HttpPoolClaim(Pid<HttpPoolReply>, i64),
        HttpPoolRelease(Pid<HttpPoolReply>, i64),
        HttpPoolCheckin(Pid<HttpPoolReply>, i64, String, Option<i64>, bool, bool),
        HttpPoolStats(Pid<HttpPoolReply>, i64),
        HttpPoolStop(Pid<HttpPoolReply>, i64),
    }

    /// A client response has textual fields, a numeric status, and normalized response headers.
    pub type HttpResponseValue = AlienVal<(String, i64, HashMap<String, AlienVal<(String, Vec<String>)>>)>;

    /// Replies are correlated with the pool PID so independent pools can share a caller mailbox.
    #[derive(Debug, Clone, PartialEq)]
    pub enum HttpPoolReply {
        HttpPoolSocket(Pid<HttpPoolCmd>, i64, i64, Option<i64>),
        HttpPoolReturned(Pid<HttpPoolCmd>, i64),
        HttpPoolCounts(Pid<HttpPoolCmd>, i64, HashMap<Symbol, i64>),
        HttpPoolStopped(Pid<HttpPoolCmd>, i64),
    }

    /// Persistent keep-alive pinned HTTPS client session (thread latest returned value per request).
    pub struct HttpsSession {
        pub conn: tls::Tlsconnection,
        pub host: String,
        pub port: i64,
        pub buf: String,
    }

    pub fn make_httpssession(conn: tls::Tlsconnection, host: String, port: i64, buf: String) -> HttpsSession {
        HttpsSession { conn, host, port, buf }
    }

    /// Extract the underlying raw TCP file descriptor from an opaque TLSConnection without touching acr_tls.
    /// The pattern lists every TLSConnection field (fd first, then keys, sequences, traffic secrets, KeyUpdate flag).
    // local
    fn tls_conn_fd(conn: tls::Tlsconnection) -> i64 {
        let __xar_m = conn;
        if false {
            fd
        } else {
            None
        }
    }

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
    /// whitespace before the colon), a control byte in a value, or duplicate Host; lenient mode
    /// (client responses) skips lines without a colon and trims whitespace around names.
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
                            if (al_truthy(strict) && (k == "host")) {
                                None
                            } else {
                                parse_headers_loop(raw, next_pos, n, acc, map_put(dups, k, cons(v, (if dups.contains_key(k) { dups.get(k) } else { None }))), al_wrap((ndups + 1)), strict)
                            }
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

    /// Parses a request line in place, recognizing literal GET/HEAD without scanning their method token.
    /// Other methods still require a token, and all targets and versions receive the same checks.
    // local
    fn parse_request_line_range(raw: String, start: i64, n: i64) -> ReqLine {
        let known = (if al_truthy(string_eq_at(raw, start, "GET ")) { "GET" } else { (if al_truthy(string_eq_at(raw, start, "HEAD ")) { "HEAD" } else { None }) });
        let sp1 = (if known.is_none() { bytes_find_byte(raw, start, 32) } else { al_wrap((start + known.len())) });
        if ((sp1 <= start) || (sp1 >= n)) {
            vec![sym("err"), "bad request line", "", "", ""]
        } else {
            let sp2 = bytes_find_byte(raw, al_wrap((sp1 + 1)), 32);
            if ((sp2 <= al_wrap((sp1 + 1))) || (al_wrap((sp2 + 1)) >= n)) {
                vec![sym("err"), "bad request line", "", "", ""]
            } else {
                let tlo = al_wrap((sp1 + 1));
                if (!(((!known.is_none()) || al_truthy(token_range_p(raw, start, sp1))) &&
                    al_truthy(atom_loop(raw, tlo, sp2)) &&
                    al_truthy(http1_version_range_p(raw, al_wrap((sp2 + 1)), n)))) {
                    vec![sym("err"), "bad request line", "", "", ""]
                } else {
                    let method = (if known.is_none() { intern_method(raw, start, sp1) } else { known });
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
            if al_truthy(host_name_byte_p(b)) {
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
                if al_truthy(al_or(host_name_byte_p(b), || (b == 58))) {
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
            if (!(al_truthy(starts_with_p(path, "/")))) {
                {
                    let colon = bytes_find_byte(path, 0, 58);
                    let first = al_wrap((colon + 3));
                    if (colon > 0) {
                        if al_truthy(string_eq_at(path, colon, "://")) {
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
    fn request_host_ok_p(version: String, method: String, path: String, headers: HashMap<String, String>) -> bool {
        let host = headers.get("host");
        if host.is_none() {
            (version == "HTTP/1.0")
        } else {
            let n = host.len();
            if (n == 0) {
                (!(al_truthy(target_authority_p(method, path))))
            } else if (al_at(host, 0) == 91) {
                let end = bytes_find_byte(host, 1, 93);
                let after = al_wrap((end + 1));
                if (end > 1) {
                    if al_truthy(host_ip_literal_p(host, end)) {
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
                    if al_truthy(host_name_loop(host, 0, end)) {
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
    // local
    // !caps: !io
    fn read_header_block(fd: i64, buf: String, max_bytes: i64, timeout_ms: i64, scan_from: i64) -> RdRes {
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

    /// Absolute monotonic deadline for a timeout in milliseconds (a negative timeout waits indefinitely).
    // local
    // !caps: !io
    fn tls_chunk_deadline(timeout_ms: i64) -> i64 {
        if (timeout_ms < 0) {
            -1
        } else {
            al_wrap((sys_time_ns() + al_wrap(((if (timeout_ms > 86400000) { 86400000 } else { timeout_ms }) * 1000000))))
        }
    }

    /// Milliseconds left before deadline-ns: -1 waits forever, 0 once it has expired.
    // local
    // !caps: !io
    fn tls_chunk_ms_left(deadline_ns: i64) -> i64 {
        if (deadline_ns < 0) {
            -1
        } else {
            let left = al_wrap((deadline_ns - sys_time_ns()));
            if (left <= 0) {
                0
            } else {
                al_wrap((al_wrap(al_div(left, 1000000)) + 1))
            }
        }
    }

    /// Reads decrypted TLS application data, skipping up to rem-empty zero-length application-data records
    /// inside one deadline. RFC 8446 5.1 permits an empty fragment: it carries no data and is NOT end of
    /// stream, so it must keep the reader going rather than close the request like an authenticated
    /// close_notify would.
    // local
    // !caps: !io
    fn tls_read_chunk_loop(conn: tls::Tlsconnection, deadline_ns: i64, rem_empty: i64) -> P {
        let result = {
            let rd = tls::acr_tls_read(conn, tls_chunk_ms_left(deadline_ns));
            if rd.is_none() {
                None
            } else if al_eq(tail(rd), sym("eof")) {
                cons(head(rd), "")
            } else if (!stringp(tail(rd))) {
                None
            } else if (tail(rd).len() == 0) {
                if (rem_empty <= 0) {
                    None
                } else {
                    tls_read_chunk_loop(head(rd), deadline_ns, al_wrap((rem_empty - 1)))
                }
            } else {
                cons(head(rd), tail(rd))
            }
        };
        debug_assert!(al_truthy(pair(tls::tlsconnection, str)));
        result
    }

    /// Reads one decrypted TLS application data chunk, returning (? (pair TLSConnection str)) where ""
    /// means authenticated close_notify EOF (never an empty record).
    // local
    // !caps: !io
    fn tls_read_chunk(conn: tls::Tlsconnection, timeout_ms: i64) -> P {
        let result = tls_read_chunk_loop(conn, tls_chunk_deadline(timeout_ms), 16);
        debug_assert!(al_truthy(pair(tls::tlsconnection, str)));
        result
    }

    /// Reads bytes over TLS until "\r\n\r\n" is found (bounded by max-bytes), returning TlsHdrRes.
    // local
    // !caps: !io
    fn tls_read_header_block(conn: tls::Tlsconnection, buf: String, max_bytes: i64, timeout_ms: i64, scan_from: i64) -> TlsHdrRes {
        let blen = buf.len();
        if (blen == 0) {
            let rd = tls_read_chunk(conn, timeout_ms);
            if rd.is_none() {
                acr_http::TlsHdrRes::TlsHdrErr(conn, sym("timeout"), "header read timeout")
            } else if (tail(rd).len() == 0) {
                acr_http::TlsHdrRes::TlsHdrErr(head(rd), sym("eof"), "clean eof")
            } else {
                tls_read_header_block(head(rd), tail(rd), max_bytes, timeout_ms, 0)
            }
        } else {
            let idx = string_find(buf, "\r\n\r\n", scan_from);
            if (idx >= 0) {
                if (idx > max_bytes) {
                    acr_http::TlsHdrRes::TlsHdrErr(conn, sym("too-large"), "header too large")
                } else {
                    let after = al_wrap((idx + 4));
                    acr_http::TlsHdrRes::TlsHdrOk(
                        conn,
                        (&buf[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        if (after == blen) {
                            ""
                        } else {
                            (&buf[after..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        }
                    )
                }
            } else if (blen >= al_wrap((max_bytes + 4))) {
                acr_http::TlsHdrRes::TlsHdrErr(conn, sym("too-large"), "header too large")
            } else {
                let rd = tls_read_chunk(conn, timeout_ms);
                if rd.is_none() {
                    acr_http::TlsHdrRes::TlsHdrErr(conn, sym("timeout"), "header read timeout")
                } else if (tail(rd).len() == 0) {
                    acr_http::TlsHdrRes::TlsHdrErr(head(rd), sym("eof-partial"), "unexpected eof in headers")
                } else {
                    let next_buf = concat(buf, tail(rd));
                    let next_scan = (if (blen > 3) { al_wrap((blen - 3)) } else { 0 });
                    tls_read_header_block(head(rd), next_buf, max_bytes, timeout_ms, next_scan)
                }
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
            acr_http::TlsBufRes::TlsBufOk(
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
                acr_http::TlsBufRes::TlsBufErr(conn, "unexpected eof or timeout reading body")
            } else if (tail(rd).len() == 0) {
                acr_http::TlsBufRes::TlsBufErr(head(rd), "unexpected eof reading body")
            } else {
                tls_read_exact_loop(head(rd), want, al_wrap((got + tail(rd).len())), timeout_ms, cons(tail(rd), chunks))
            }
        }
    }

    /// Reads exactly want bytes starting from buf then TLS connection conn, preserving excess bytes.
    // local
    // !caps: !io
    fn tls_read_exact_body(conn: tls::Tlsconnection, buf: String, want: i64, timeout_ms: i64) -> TlsBufRes {
        let blen = buf.len();
        if (want <= 0) {
            acr_http::TlsBufRes::TlsBufOk(conn, "", buf)
        } else if (blen >= want) {
            acr_http::TlsBufRes::TlsBufOk(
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

    /// Reads bytes over TLS until "\r\n" (bounded by max-line), returning TlsBufRes.
    // local
    // !caps: !io
    fn tls_read_line_crlf(conn: tls::Tlsconnection, buf: String, max_line: i64, timeout_ms: i64, scan_from: i64) -> TlsBufRes {
        let idx = string_find(buf, "\r\n", scan_from);
        if (idx >= 0) {
            if (idx > max_line) {
                acr_http::TlsBufRes::TlsBufErr(conn, "line too long")
            } else {
                acr_http::TlsBufRes::TlsBufOk(
                    conn,
                    (&buf[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    (&buf[al_wrap((idx + 2))..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                )
            }
        } else {
            let blen = buf.len();
            if (blen >= al_wrap((max_line + 2))) {
                acr_http::TlsBufRes::TlsBufErr(conn, "line too long")
            } else {
                let rd = tls_read_chunk(conn, timeout_ms);
                if rd.is_none() {
                    acr_http::TlsBufRes::TlsBufErr(conn, "unexpected eof or timeout reading line")
                } else if (tail(rd).len() == 0) {
                    acr_http::TlsBufRes::TlsBufErr(head(rd), "unexpected eof reading line")
                } else {
                    let next_buf = (if (blen == 0) { tail(rd) } else { concat(buf, tail(rd)) });
                    let next_scan = (if (blen > 1) { al_wrap((blen - 1)) } else { 0 });
                    tls_read_line_crlf(head(rd), next_buf, max_line, timeout_ms, next_scan)
                }
            }
        }
    }

    /// Consumes trailing chunked headers over TLS until an empty CRLF line.
    // local
    // !caps: !io
    fn tls_consume_trailers(conn: tls::Tlsconnection, buf: String, timeout_ms: i64, max_lines: i64) -> TlsBufRes {
        if (max_lines <= 0) {
            acr_http::TlsBufRes::TlsBufErr(conn, "too many trailer lines")
        } else {
            match tls_read_line_crlf(conn, buf, 8192, timeout_ms, 0) {
                acr_http::TlsBufRes::TlsBufErr(c1, msg) => {
                    acr_http::TlsBufRes::TlsBufErr(c1, msg)
                }
                acr_http::TlsBufRes::TlsBufTooLarge(c1, msg) => {
                    acr_http::TlsBufRes::TlsBufTooLarge(c1, msg)
                }
                acr_http::TlsBufRes::TlsBufOk(c1, line, rest) => {
                    if (line.len() == 0) {
                        acr_http::TlsBufRes::TlsBufOk(c1, "", rest)
                    } else if (!(al_truthy(no_ctl_loop(line, 0, line.len())))) {
                        acr_http::TlsBufRes::TlsBufErr(c1, "invalid trailer line")
                    } else {
                        tls_consume_trailers(c1, rest, timeout_ms, al_wrap((max_lines - 1)))
                    }
                }
            }
        }
    }

    /// Reads HTTP/1.1 chunked transfer-encoded body chunks over TLS 1.3.
    /// Checks 61-bit sum wrap before max-body - total and distinguishes body-too-large (413) from parse errors.
    // local
    // !caps: !io
    fn tls_read_chunked_loop(conn: tls::Tlsconnection, buf: String, max_body: i64, timeout_ms: i64, total: i64, parts: Vec<String>) -> TlsBufRes {
        match tls_read_line_crlf(conn, buf, 1024, timeout_ms, 0) {
            acr_http::TlsBufRes::TlsBufErr(c1, msg) => {
                acr_http::TlsBufRes::TlsBufErr(c1, msg)
            }
            acr_http::TlsBufRes::TlsBufTooLarge(c1, msg) => {
                acr_http::TlsBufRes::TlsBufTooLarge(c1, msg)
            }
            acr_http::TlsBufRes::TlsBufOk(c1, sz_line, buf1) => {
                let sz = parse_hex_int(sz_line);
                if (sz < 0) {
                    acr_http::TlsBufRes::TlsBufErr(c1, "invalid chunk size")
                } else if (sz == 0) {
                    match tls_consume_trailers(c1, buf1, timeout_ms, 64) {
                        acr_http::TlsBufRes::TlsBufErr(c2, msg) => {
                            acr_http::TlsBufRes::TlsBufErr(c2, msg)
                        }
                        acr_http::TlsBufRes::TlsBufTooLarge(c2, msg) => {
                            acr_http::TlsBufRes::TlsBufTooLarge(c2, msg)
                        }
                        acr_http::TlsBufRes::TlsBufOk(c2, _, rest) => {
                            acr_http::TlsBufRes::TlsBufOk(c2, bytes_concat(reverse(parts)), rest)
                        }
                    }
                } else if (sz > al_wrap((1152921504606846975 - total))) {
                    acr_http::TlsBufRes::TlsBufErr(c1, "chunk size overflow")
                } else if (sz > al_wrap((max_body - total))) {
                    acr_http::TlsBufRes::TlsBufTooLarge(c1, "chunked body too large")
                } else {
                    match tls_read_exact_body(c1, buf1, sz, timeout_ms) {
                        acr_http::TlsBufRes::TlsBufErr(c2, msg) => {
                            acr_http::TlsBufRes::TlsBufErr(c2, msg)
                        }
                        acr_http::TlsBufRes::TlsBufTooLarge(c2, msg) => {
                            acr_http::TlsBufRes::TlsBufTooLarge(c2, msg)
                        }
                        acr_http::TlsBufRes::TlsBufOk(c2, chunk_data, buf2) => {
                            match tls_read_exact_body(c2, buf2, 2, timeout_ms) {
                                acr_http::TlsBufRes::TlsBufErr(c3, msg) => {
                                    acr_http::TlsBufRes::TlsBufErr(c3, msg)
                                }
                                acr_http::TlsBufRes::TlsBufTooLarge(c3, msg) => {
                                    acr_http::TlsBufRes::TlsBufTooLarge(c3, msg)
                                }
                                acr_http::TlsBufRes::TlsBufOk(c3, crlf, buf3) => {
                                    if (!(crlf == "\r\n")) {
                                        acr_http::TlsBufRes::TlsBufErr(c3, "missing chunk CRLF")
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

    /// Reads all remaining TLS application data until authenticated close_notify EOF, bounded by max-body.
    // local
    // !caps: !io
    fn tls_read_until_eof_loop(conn: tls::Tlsconnection, max_body: i64, timeout_ms: i64, total: i64, chunks: Vec<String>) -> TlsBufRes {
        if (total >= max_body) {
            acr_http::TlsBufRes::TlsBufTooLarge(conn, "body too large")
        } else {
            let rd = tls_read_chunk(conn, timeout_ms);
            if rd.is_none() {
                acr_http::TlsBufRes::TlsBufErr(conn, "timeout reading body")
            } else if (tail(rd).len() == 0) {
                acr_http::TlsBufRes::TlsBufOk(head(rd), bytes_concat(reverse(chunks)), "")
            } else {
                let c1 = head(rd);
                let d1 = tail(rd);
                if (al_wrap((total + d1.len())) > max_body) {
                    acr_http::TlsBufRes::TlsBufTooLarge(c1, "body too large")
                } else {
                    tls_read_until_eof_loop(c1, max_body, timeout_ms, al_wrap((total + d1.len())), cons(d1, chunks))
                }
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

    /// Emit only valid field names, and use the same OWS-trimmed spelling for wire output and framing.
    /// Return #(chunks has-cl has-conn has-te has-host), with at most one caller-supplied Content-Length.
    // local
    fn format_headers_tracked<K, U>(hdrs: HashMap<K, U>, keys: Vec<K>, acc: Vec<String>, has_cl: bool, has_conn: bool, has_te: bool, has_host: bool, drop_cl: bool, drop_te: bool) -> HdrState {
        if keys.is_none() {
            vec![acc, has_cl, has_conn, has_te, has_host]
        } else {
            let k0 = head(keys);
            let name = trim_ows(k0.to_string());
            let n = name.len();
            let cl = (if (n == 14) { eq_ci_slice_p(name, 0, 14, "content-length") } else { None });
            let te = (if (n == 17) { eq_ci_slice_p(name, 0, 17, "transfer-encoding") } else { None });
            if ((al_truthy(cl) && (al_truthy(drop_cl) || al_truthy(has_cl))) ||
                (al_truthy(te) && al_truthy(drop_te)) ||
                (!(al_truthy(token_range_p(name, 0, n))))) {
                format_headers_tracked(hdrs, tail(keys), acc, has_cl, has_conn, has_te, has_host, drop_cl, drop_te)
            } else {
                let v = (if (0 == 1) { sym("v") } else { hdrs.get(k0) });
                let lines = if ((n == 10) && al_truthy(eq_ci_slice_p(name, 0, 10, "set-cookie")) && (v.is_none() || pairp(v))) {
                    format_cookies_loop(name, v, acc)
                } else {
                    cons(concat(name, ": ", sanitize_hdr_str(v.to_string()), "\r\n"), acc)
                };
                format_headers_tracked(hdrs, tail(keys), lines, (if al_truthy(has_cl) { has_cl } else { cl }), if al_truthy(has_conn) {
                    has_conn
                } else {
                    (if (n == 10) { eq_ci_slice_p(name, 0, 10, "connection") } else { None })
                }, (if al_truthy(has_te) { has_te } else { te }), if al_truthy(has_host) {
                    has_host
                } else {
                    (if (n == 4) { eq_ci_slice_p(name, 0, 4, "host") } else { None })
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
            let name = trim_ows(k0.to_string());
            if ((name.len() == 10) &&
                al_truthy(eq_ci_slice_p(name, 0, 10, "connection")) &&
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
        let hdrs = resp.get(sym(":headers"));
        if mapp(hdrs) {
            if (hdrs.len() > 0) {
                if (!((hdrs.len() == 1) && hdrs.contains_key("content-type"))) {
                    headers_closes_conn_p(hdrs)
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

    /// Returns a complete wire line for either built-in media type without converting or sanitizing it.
    // local
    fn canonical_content_type_line<U>(ct: U) -> Option<String> {
        if (ct == "application/json; charset=utf-8") {
            "content-type: application/json; charset=utf-8\r\n"
        } else if (ct == "text/plain; charset=utf-8") {
            "content-type: text/plain; charset=utf-8\r\n"
        } else {
            None
        }
    }

    /// Small responses can reuse decimal length strings instead of allocating a conversion per write.
    // local
    fn body_length_text(size: i64) -> String {
        if (size < 100) {
            al_at(vec!["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11", "12", "13", "14", "15", "16", "17", "18", "19", "20", "21", "22", "23", "24", "25", "26", "27", "28", "29", "30", "31", "32", "33", "34", "35", "36", "37", "38", "39", "40", "41", "42", "43", "44", "45", "46", "47", "48", "49", "50", "51", "52", "53", "54", "55", "56", "57", "58", "59", "60", "61", "62", "63", "64", "65", "66", "67", "68", "69", "70", "71", "72", "73", "74", "75", "76", "77", "78", "79", "80", "81", "82", "83", "84", "85", "86", "87", "88", "89", "90", "91", "92", "93", "94", "95", "96", "97", "98", "99"], size)
        } else {
            size.to_string()
        }
    }

    /// Emits default framing and a canonical Content-Type (or no type) directly into one buffer.
    // local
    fn format_simple_response(status_line: String, type_line: String, conn_line: String, body: String, body_size: i64, no_body: bool) -> String {
        if al_truthy(no_body) {
            concat(status_line, type_line, conn_line)
        } else {
            concat(status_line, type_line, "content-length: ", body_length_text(body_size), "\r\n", conn_line, body)
        }
    }

    /// Serializes a complete non-chunked HTTP/1.1 response map into a single wire string. For HEAD
    /// requests (head-p) the body is omitted while Content-Length still reports its size; 1xx/204/304 never
    /// carry a body or an implied Content-Length, so a keep-alive peer cannot read body bytes as the next
    /// response; a handler's Transfer-Encoding (and Content-Length, except on HEAD and 304) is dropped.
    // local
    fn format_http_response_wire<V>(resp0: HashMap<Symbol, V>, keep_alive: bool, head_p: bool) -> String {
        let resp = (if (0 == 1) { sym("resp") } else { resp0 });
        let status0 = resp.get(sym(":status"));
        let status = (if (status0.is_none() && (!resp.contains_key(sym(":status")))) { 200 } else { status0 });
        let hdrs = resp.get(sym(":headers"));
        let raw_body = resp.get(sym(":body"));
        let body0 = (if stringp(raw_body) { raw_body } else { "" });
        let no_body = status_no_body_p(status);
        let body = (if (al_truthy(head_p) || al_truthy(no_body)) { "" } else { body0 });
        let status_line = format_status_line(status);
        let hlen = (if mapp(hdrs) { hdrs.len() } else { 0 });
        let conn_hdr = if al_truthy(keep_alive) {
            "connection: keep-alive\r\n\r\n"
        } else {
            "connection: close\r\n\r\n"
        };
        if (hlen == 0) {
            format_simple_response(status_line, "", conn_hdr, body, body0.len(), no_body)
        } else if ((hlen == 1) && hdrs.contains_key("content-type")) {
            let ct = hdrs.get("content-type");
            let line = canonical_content_type_line(ct);
            format_simple_response(status_line, if line.is_none() {
                concat("content-type: ", sanitize_hdr_str(ct.to_string()), "\r\n")
            } else {
                line
            }, conn_hdr, body, body0.len(), no_body)
        } else {
            let keep_cl = al_or(
                (if al_truthy(head_p) { (!al_truthy(no_body)) } else { None }),
                || (numberp(status) && ((!f64p(status)) && (status == 304)))
            );
            let ft = format_headers_tracked(hdrs, map_keys(hdrs), vec![status_line], None, None, None, None, (!al_truthy(keep_cl)), true);
            let h1 = al_at(ft, 0);
            let has_cl = al_at(ft, 1);
            let has_conn = al_at(ft, 2);
            let has_te = al_at(ft, 3);
            let h2 = if (al_truthy(no_body) || al_truthy(has_cl) || al_truthy(has_te)) {
                h1
            } else {
                cons(concat("content-length: ", body0.len().to_string(), "\r\n"), h1)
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
        }
    }

    /// Writes an already framed response, checking that no partial write is reported as success.
    // local
    // !caps: !io
    fn write_http_wire(fd: i64, wire: String, timeout_ms: i64) -> bool {
        let nw = net::acr_tcp_write_opt(fd, wire, timeout_ms);
        ((!nw.is_none()) && (nw == wire.len()))
    }

    /// Serializes and writes a complete non-chunked HTTP/1.1 response to fd in a single write.
    // local
    // !caps: !io
    fn write_http_response<V>(fd: i64, resp0: HashMap<Symbol, V>, keep_alive: bool, timeout_ms: i64, head_p: bool) -> bool {
        write_http_wire(fd, format_http_response_wire(resp0, keep_alive, head_p), timeout_ms)
    }

    /// Serializes and writes a complete non-chunked HTTP/1.1 response over TLS 1.3, returning updated TLSConnection or nil.
    // local
    // !caps: !io
    fn tls_write_http_response<V>(conn: tls::Tlsconnection, resp0: HashMap<Symbol, V>, keep_alive: bool, head_p: bool) -> Option<tls::Tlsconnection> {
        let wire = format_http_response_wire(resp0, keep_alive, head_p);
        tls::acr_tls_write(conn, wire)
    }

    /// Close a TLSConnection's underlying TCP fd directly without emitting a TLS record.
    // local
    // !caps: !io
    fn tls_close_raw_fd(conn: Option<tls::Tlsconnection>) -> bool {
        if (!conn.is_none()) {
            net::acr_tcp_close(tls_conn_fd(conn))
        } else {
            true
        }
    }

    /// Per-stream TLS writer actor advancing TLSConnection sequence numbers across chunked/SSE writes.
    /// Monitors owner and honors TlsStreamCancel so timeouts or orphaned streams never leak an open TLS socket.
    /// When reaper-owned is nil, closes the raw fd on any owner exit (normal or crash); when reaper-owned is t,
    /// closes on normal exit while the HTTPS reaper owns crash cleanup so the fd is closed exactly once.
    // local
    // !caps: (!io !actors)
    fn tls_stream_writer_loop(conn: Option<tls::Tlsconnection>, owner: Pid<TlsStreamAns>, reaper_owned: bool) -> Symbol {
        let wself = self_();
        let __xar_msg = recv(); // recv-match
        if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|p, reason| (p == owner))(head(tail(__xar_msg)), head(tail(tail(__xar_msg))))) {
            let p = head(tail(__xar_msg));
            let reason = head(tail(tail(__xar_msg)));
            if ((!al_truthy(reaper_owned)) || al_eq(reason, sym("normal"))) {
                tls_close_raw_fd(conn);
            }
            sym("owner-down")
        } else if matches!(__xar_msg, acr_http::TlsStreamCmd::TlsStreamCancel) {
            tls_close_raw_fd(conn);
            sym("cancelled")
        } else if matches!(__xar_msg, acr_http::TlsStreamCmd::TlsStreamWrite(..)) {
            let reply_to = __xar_msg.reply_to;
            let wire = __xar_msg.wire;
            if conn.is_none() {
                send(reply_to, acr_http::TlsStreamAns::TlsStreamWriteRes(wself, None));
                tls_stream_writer_loop(None, owner, reaper_owned)
            } else {
                let c2 = tls::acr_tls_write(conn, wire);
                send(reply_to, acr_http::TlsStreamAns::TlsStreamWriteRes(wself, (!c2.is_none())));
                tls_stream_writer_loop(c2, owner, reaper_owned)
            }
        } else if matches!(__xar_msg, acr_http::TlsStreamCmd::TlsStreamFinish(..)) {
            let reply_to = __xar_msg.reply_to;
            let wire = __xar_msg.wire;
            let c2 = (if conn.is_none() { None } else { (if (wire.len() == 0) { conn } else { tls::acr_tls_write(conn, wire) }) });
            if c2.is_none() {
                send(reply_to, acr_http::TlsStreamAns::TlsStreamFinishRes(wself, None, None));
                sym("done")
            } else {
                send(reply_to, acr_http::TlsStreamAns::TlsStreamFinishRes(wself, true, c2));
                let __xar_msg_2 = recv(); // recv-match
                if matches!(__xar_msg_2, acr_http::TlsStreamCmd::TlsStreamFinishAck) {
                    sym("done")
                } else if matches!(__xar_msg_2, acr_http::TlsStreamCmd::TlsStreamCancel) {
                    tls_close_raw_fd(c2);
                    sym("cancelled")
                } else if ((is_pair(__xar_msg_2) && (head(__xar_msg_2) == sym("down")) && (is_pair(tail(__xar_msg_2)) && (is_pair(tail(tail(__xar_msg_2))) && tail(tail(tail(__xar_msg_2))).is_none()))) &&
                    (|p, reason| (p == owner))(head(tail(__xar_msg_2)), head(tail(tail(__xar_msg_2))))) {
                    let p = head(tail(__xar_msg_2));
                    let reason = head(tail(tail(__xar_msg_2)));
                    if ((!al_truthy(reaper_owned)) || al_eq(reason, sym("normal"))) {
                        tls_close_raw_fd(c2);
                    }
                    sym("owner-down")
                } else {
                    None
                }
            }
        } else {
            tls_stream_writer_loop(conn, owner, reaper_owned)
        }
    }

    /// A stream wait consumed writer wpid's one down notice: leave a TlsStreamGone marker in its place so every later
    /// wait on this stream fails at once instead of timing out, and fail this one (nil).
    // local
    // !caps: !actors
    fn tls_writer_gone(me: Pid<TlsStreamAns>, wpid: Pid<TlsStreamCmd>) -> bool {
        send(me, acr_http::TlsStreamAns::TlsStreamGone(wpid));
        None
    }

    /// Consume writer wpid's down notice (or the TlsStreamGone marker standing in for it) once the writer is exiting,
    /// so a finished or cancelled stream leaves nothing behind in the connection actor's mailbox.
    // local
    // !caps: !actors
    fn tls_writer_reap(wpid: Pid<TlsStreamCmd>) -> bool {
        let __xar_msg = recv_timeout(2000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == wpid))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    true
                } else if (matches!(__xar_m, acr_http::TlsStreamAns::TlsStreamGone(..)) &&
                    (|w| (w == wpid))(__xar_m.writer)) {
                    let w = __xar_m.writer;
                    true
                } else {
                    None
                }
            }
        }
    }

    /// Consume a one-shot non-starter stream proxy's single down notice once it has replied.
    // local
    // !caps: !actors
    fn tls_proxy_reap(proxy: Pid<TlsStreamAns>) -> bool {
        let __xar_msg = recv_timeout(2000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == proxy))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    true
                } else {
                    None
                }
            }
        }
    }

    /// Wait for a linked stream writer's exit signal once it has been finished or cancelled.
    // local
    // !caps: !actors
    fn tls_proxy_await_exit(wpid: Pid<TlsStreamCmd>) -> bool {
        let __xar_msg = recv_timeout(2000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == wpid))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    true
                } else {
                    None
                }
            }
        }
    }

    /// One-shot proxy for a non-starter actor's HTTPS stream chunk write: links wpid while trapping exits
    /// so writer death wakes immediately, then unlinks before exiting so neither wpid's link/monitor list
    /// nor the caller's mailbox accumulates state across chunks.
    // local
    // !caps: !actors
    fn tls_stream_proxy_write(wpid: Pid<TlsStreamCmd>, caller: Pid<TlsStreamAns>, wait_ms: i64) -> Symbol {
        sup::trap_exit(true);
        sup::link(wpid);
        let pself: Pid<TlsStreamAns> = self_();
        let ok = {
            let __xar_msg = recv_timeout(wait_ms); // recv-match
            match __xar_msg {
                None => {
                    send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
                    None
                }
                Some(__xar_m) => {
                    if (matches!(__xar_m, acr_http::TlsStreamAns::TlsStreamWriteRes(..)) &&
                        (|from, wok| (from == wpid))(__xar_m.from, __xar_m.ok)) {
                        let from = __xar_m.from;
                        let wok = __xar_m.ok;
                        if al_truthy(wok) {
                            true
                        } else {
                            send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
                            None
                        }
                    } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == wpid))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        None
                    } else {
                        None
                    }
                }
            }
        };
        sup::unlink(wpid);
        send(caller, acr_http::TlsStreamAns::TlsStreamProxyWrite(pself, ok));
        sym("done")
    }

    /// One-shot proxy for a non-starter actor's HTTPS stream finish (or cancel when cancel-only is set),
    /// waiting for wpid to exit before unlinking and replying so FD cleanup and keep-alive handoff stay prompt.
    // local
    // !caps: !actors
    fn tls_stream_proxy_finish(wpid: Pid<TlsStreamCmd>, caller: Pid<TlsStreamAns>, wait_ms: i64, cancel_only: bool) -> Symbol {
        sup::trap_exit(true);
        sup::link(wpid);
        let pself: Pid<TlsStreamAns> = self_();
        if al_truthy(cancel_only) {
            send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
            tls_proxy_await_exit(wpid);
            sup::unlink(wpid);
            send(caller, acr_http::TlsStreamAns::TlsStreamProxyFinish(pself, None, None));
            sym("done")
        } else {
            let __xar_msg = recv_timeout(wait_ms); // recv-match
            match __xar_msg {
                None => {
                    send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
                    tls_proxy_await_exit(wpid);
                    sup::unlink(wpid);
                    send(caller, acr_http::TlsStreamAns::TlsStreamProxyFinish(pself, None, None));
                    sym("done")
                }
                Some(__xar_m) => {
                    if (matches!(__xar_m, acr_http::TlsStreamAns::TlsStreamFinishRes(..)) &&
                        (|from, ok, final_conn| (from == wpid))(__xar_m.from, __xar_m.ok, __xar_m.conn)) {
                        let from = __xar_m.from;
                        let ok = __xar_m.ok;
                        let final_conn = __xar_m.conn;
                        if (!final_conn.is_none()) {
                            send(wpid, acr_http::TlsStreamCmd::TlsStreamFinishAck);
                        }
                        tls_proxy_await_exit(wpid);
                        sup::unlink(wpid);
                        send(caller, acr_http::TlsStreamAns::TlsStreamProxyFinish(pself, ok, final_conn));
                        sym("done")
                    } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("exit")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == wpid))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        sup::unlink(wpid);
                        send(caller, acr_http::TlsStreamAns::TlsStreamProxyFinish(pself, None, None));
                        sym("done")
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Start a chunked/SSE response, or a header-only response when the method or status forbids a body.
    /// Handler framing fields are replaced; an informational status never keeps the connection alive.
    /// For HTTPS requests, only the connection actor may call acr-http-stream-start, passing the unmodified
    /// map of the current request (missing or mismatched :tls-owner is refused fail-closed without writing);
    /// the returned stream handle may then be written and ended from another actor.
    /// RFC 9112 Section 6.1: an HTTP/1.0 request never gets Transfer-Encoding, so its body streams raw and the
    /// connection closes to delimit it (:raw), while HTTP/1.1 (and any bare fd) keeps chunked framing.
    // !caps: (!io !actors)
    pub fn acr_http_stream_start<A, K, U, V>(req_or_fd: A, status: i64, headers: Option<HashMap<K, U>>) -> HashMap<Symbol, V> {
        let rq = (if (0 == 1) { sym("req") } else { req_or_fd });
        let is_req = mapp(rq);
        let fd = (if al_truthy(is_req) { rq.get(sym(":fd")) } else { rq });
        let no_body = al_or(
            status_no_body_p(status),
            || (if al_truthy(is_req) { (rq.get(sym(":method")) == "HEAD") } else { None })
        );
        let raw = if al_truthy(is_req) {
            ((!al_truthy(no_body)) && (rq.get(sym(":version")) == "HTTP/1.0"))
        } else {
            None
        };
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
        let ka_eff = if al_truthy(ka) {
            ((!al_truthy(raw)) && (!al_truthy(headers_closes_conn_p(hdrs))))
        } else {
            None
        };
        let status_line = format_status_line(status);
        let hdrs_out = (if al_truthy(raw) { strip_framing_loop(hdrs, map_keys(hdrs)) } else { hdrs });
        let ft = format_headers_tracked(hdrs_out, map_keys(hdrs_out), vec![status_line], None, None, None, None, true, true);
        let h1 = al_at(ft, 0);
        let has_conn = al_at(ft, 2);
        let h2 = if (al_truthy(no_body) || al_truthy(raw)) {
            h1
        } else {
            cons("transfer-encoding: chunked\r\n", h1)
        };
        let h3 = if al_truthy(has_conn) {
            h2
        } else {
            cons((if al_truthy(ka_eff) { "connection: keep-alive\r\n" } else { "connection: close\r\n" }), h2)
        };
        let wire = bytes_concat(reverse(cons("\r\n", h3)));
        if (al_truthy(is_req) && rq.contains_key(sym(":tls-conn"))) {
            let me: Pid<TlsStreamAns> = self_();
            if ((!rq.contains_key(sym(":tls-owner"))) || (!(me == rq.get(sym(":tls-owner"))))) {
                hrec(HashMap::from([
                    (sym(":fd"), fd),
                    (sym(":keep-alive"), None),
                    (sym(":timeout-ms"), tmo),
                    (sym(":ok"), None),
                    (sym(":no-body"), no_body)
                ]))
            } else {
                let prior = {
                    let __xar_msg = recv_timeout(0); // recv-match
                    match __xar_msg {
                        None => {
                            None
                        }
                        Some(__xar_m) => {
                            match __xar_m {
                                acr_http::TlsStreamAns::TlsStreamTaken(w) => {
                                    w
                                }
                            }
                        }
                    }
                };
                if (!prior.is_none()) {
                    send(me, acr_http::TlsStreamAns::TlsStreamTaken(prior));
                    hrec(HashMap::from([
                        (sym(":fd"), fd),
                        (sym(":keep-alive"), None),
                        (sym(":timeout-ms"), tmo),
                        (sym(":ok"), None),
                        (sym(":no-body"), no_body)
                    ]))
                } else {
                    let tls_conn = rq.get(sym(":tls-conn"));
                    let reaper_opt = if (rq.contains_key(sym(":tls-reaper")) && al_truthy(pidp(rq.get(sym(":tls-reaper"))))) {
                        rq.get(sym(":tls-reaper"))
                    } else {
                        None
                    };
                    let reaper_owned = (!reaper_opt.is_none());
                    let wait_ms = (if (tmo > 0) { tmo } else { 15000 });
                    let wpid = spawn(
                        (|| {
                            monitor(me);
                            tls_stream_writer_loop(tls_conn, me, reaper_owned)
                        }),
                        None
                    );
                    let _reg = (if al_truthy(reaper_owned) { send(reaper_opt, vec![sym("track-writer"), wpid]) } else { None });
                    let _m = monitor(wpid);
                    let _taken = send(me, acr_http::TlsStreamAns::TlsStreamTaken(wpid));
                    let _s = send(wpid, acr_http::TlsStreamCmd::TlsStreamWrite(me, wire));
                    let ok = {
                        let __xar_msg = recv_timeout(wait_ms); // recv-match
                        match __xar_msg {
                            None => {
                                send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
                                None
                            }
                            Some(__xar_m) => {
                                if (matches!(__xar_m, acr_http::TlsStreamAns::TlsStreamWriteRes(..)) &&
                                    (|from, wok| (from == wpid))(__xar_m.from, __xar_m.ok)) {
                                    let from = __xar_m.from;
                                    let wok = __xar_m.ok;
                                    if al_truthy(wok) {
                                        true
                                    } else {
                                        send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
                                        None
                                    }
                                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                    (|p| (p == wpid))(head(tail(__xar_m)))) {
                                    let p = head(tail(__xar_m));
                                    tls_writer_gone(me, wpid)
                                } else {
                                    None
                                }
                            }
                        }
                    };
                    hrec(HashMap::from([
                        (sym(":fd"), fd),
                        (sym(":keep-alive"), ka_eff),
                        (sym(":timeout-ms"), tmo),
                        (sym(":ok"), ok),
                        (sym(":no-body"), no_body),
                        (sym(":raw"), raw),
                        (sym(":tls-writer"), wpid),
                        (sym(":tls-starter"), me)
                    ]))
                }
            }
        } else {
            let nw = net::acr_tcp_write_opt(fd, wire, tmo);
            let ok = ((!nw.is_none()) && (nw == wire.len()));
            hrec(HashMap::from([
                (sym(":fd"), fd),
                (sym(":keep-alive"), ka_eff),
                (sym(":timeout-ms"), tmo),
                (sym(":ok"), ok),
                (sym(":no-body"), no_body),
                (sym(":raw"), raw)
            ]))
        }
    }

    /// Writes one HTTP/1.1 chunked transfer-encoding frame (raw bytes for an HTTP/1.0 :raw stream) to stream
    /// handle st (HTTP or HTTPS), returning t on success.
    // !caps: (!io !actors)
    pub fn acr_http_stream_chunk<V>(st0: HashMap<Symbol, V>, data: String) -> bool {
        let st = (if (0 == 1) { sym("stream") } else { st0 });
        if (!al_truthy(st.get(sym(":ok")))) {
            None
        } else {
            let n = data.len();
            if (al_truthy(st.get(sym(":no-body"))) || (n == 0)) {
                true
            } else {
                let tmo = st.get(sym(":timeout-ms"));
                let frame = if al_truthy(st.get(sym(":raw"))) {
                    data
                } else {
                    concat(int_to_hex(n), "\r\n", data, "\r\n")
                };
                if st.contains_key(sym(":tls-writer")) {
                    let me: Pid<TlsStreamAns> = self_();
                    let wpid = st.get(sym(":tls-writer"));
                    let own = (st.contains_key(sym(":tls-starter")) && (me == st.get(sym(":tls-starter"))));
                    let wait_ms = (if (tmo > 0) { tmo } else { 15000 });
                    if al_truthy(own) {
                        send(wpid, acr_http::TlsStreamCmd::TlsStreamWrite(me, frame));
                        let __xar_msg = recv_timeout(wait_ms); // recv-match
                        match __xar_msg {
                            None => {
                                send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
                                None
                            }
                            Some(__xar_m) => {
                                if (matches!(__xar_m, acr_http::TlsStreamAns::TlsStreamWriteRes(..)) &&
                                    (|from, wok| (from == wpid))(__xar_m.from, __xar_m.ok)) {
                                    let from = __xar_m.from;
                                    let wok = __xar_m.ok;
                                    if al_truthy(wok) {
                                        true
                                    } else {
                                        send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
                                        None
                                    }
                                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                    (|p| (p == wpid))(head(tail(__xar_m)))) {
                                    let p = head(tail(__xar_m));
                                    tls_writer_gone(me, wpid)
                                } else if (matches!(__xar_m, acr_http::TlsStreamAns::TlsStreamGone(..)) &&
                                    (|w| (w == wpid))(__xar_m.writer)) {
                                    let w = __xar_m.writer;
                                    tls_writer_gone(me, wpid)
                                } else {
                                    None
                                }
                            }
                        }
                    } else {
                        let proxy: Pid<TlsStreamAns> = spawn(
                            (|| {
                                tls_stream_proxy_write(wpid, me, wait_ms)
                            }),
                            None
                        );
                        let _m = monitor(proxy);
                        send(wpid, acr_http::TlsStreamCmd::TlsStreamWrite(proxy, frame));
                        let __xar_msg = recv(); // recv-match
                        if (matches!(__xar_msg, acr_http::TlsStreamAns::TlsStreamProxyWrite(..)) &&
                            (|from, wok| (from == proxy))(__xar_msg.from, __xar_msg.ok)) {
                            let from = __xar_msg.from;
                            let wok = __xar_msg.ok;
                            tls_proxy_reap(proxy);
                            wok
                        } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                            (|p| (p == proxy))(head(tail(__xar_msg)))) {
                            let p = head(tail(__xar_msg));
                            None
                        } else {
                            None
                        }
                    }
                } else {
                    let fd = st.get(sym(":fd"));
                    let nw = net::acr_tcp_write_opt(fd, frame, tmo);
                    ((!nw.is_none()) && (nw == frame.len()))
                }
            }
        }
    }

    /// Finish a chunked stream (no terminator on header-only or HTTP/1.0 :raw responses, whose close ends the
    /// body) and hand back any TLS state. Returns a streamed completion marker map so handlers can return it directly.
    // !caps: (!io !actors)
    pub fn acr_http_stream_end<U, V>(st0: HashMap<Symbol, U>) -> HashMap<Symbol, V> {
        let st = (if (0 == 1) { sym("stream") } else { st0 });
        if st.contains_key(sym(":tls-writer")) {
            let me: Pid<TlsStreamAns> = self_();
            let wpid = st.get(sym(":tls-writer"));
            let own = (st.contains_key(sym(":tls-starter")) && (me == st.get(sym(":tls-starter"))));
            let tmo = st.get(sym(":timeout-ms"));
            if (al_truthy(own) && (!al_truthy(st.get(sym(":ok"))))) {
                send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
                tls_writer_reap(wpid);
                hrec(HashMap::from([
                    (sym(":streamed"), true),
                    (sym(":keep-alive"), None),
                    (sym(":ok"), None),
                    (sym(":tls-conn"), None)
                ]))
            } else if al_truthy(own) {
                let wait_ms = (if (tmo > 0) { tmo } else { 15000 });
                send(
                    wpid,
                    acr_http::TlsStreamCmd::TlsStreamFinish(
                        me,
                        if (al_truthy(st.get(sym(":no-body"))) || al_truthy(st.get(sym(":raw")))) {
                            ""
                        } else {
                            "0\r\n\r\n"
                        }
                    )
                );
                let __xar_msg = recv_timeout(wait_ms); // recv-match
                match __xar_msg {
                    None => {
                        send(wpid, acr_http::TlsStreamCmd::TlsStreamCancel);
                        tls_writer_reap(wpid);
                        hrec(HashMap::from([
                            (sym(":streamed"), true),
                            (sym(":keep-alive"), None),
                            (sym(":ok"), None),
                            (sym(":tls-conn"), None)
                        ]))
                    }
                    Some(__xar_m) => {
                        if (matches!(__xar_m, acr_http::TlsStreamAns::TlsStreamFinishRes(..)) &&
                            (|from, ok, final_conn| (from == wpid))(__xar_m.from, __xar_m.ok, __xar_m.conn)) {
                            let from = __xar_m.from;
                            let ok = __xar_m.ok;
                            let final_conn = __xar_m.conn;
                            if (!final_conn.is_none()) {
                                send(wpid, acr_http::TlsStreamCmd::TlsStreamFinishAck);
                            }
                            tls_writer_reap(wpid);
                            hrec(HashMap::from([
                                (sym(":streamed"), true),
                                (sym(":keep-alive"), (if al_truthy(ok) { st.get(sym(":keep-alive")) } else { None })),
                                (sym(":ok"), ok),
                                (sym(":tls-conn"), final_conn),
                                (sym(":tls-reaped"), true)
                            ]))
                        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|p| (p == wpid))(head(tail(__xar_m)))) {
                            let p = head(tail(__xar_m));
                            hrec(HashMap::from([
                                (sym(":streamed"), true),
                                (sym(":keep-alive"), None),
                                (sym(":ok"), None),
                                (sym(":tls-conn"), None)
                            ]))
                        } else if (matches!(__xar_m, acr_http::TlsStreamAns::TlsStreamGone(..)) &&
                            (|w| (w == wpid))(__xar_m.writer)) {
                            let w = __xar_m.writer;
                            hrec(HashMap::from([
                                (sym(":streamed"), true),
                                (sym(":keep-alive"), None),
                                (sym(":ok"), None),
                                (sym(":tls-conn"), None)
                            ]))
                        } else {
                            None
                        }
                    }
                }
            } else if (!al_truthy(st.get(sym(":ok")))) {
                let proxy: Pid<TlsStreamAns> = spawn(
                    (|| {
                        tls_stream_proxy_finish(wpid, me, 0, true)
                    }),
                    None
                );
                let _m = monitor(proxy);
                let __xar_msg = recv(); // recv-match
                if (matches!(__xar_msg, acr_http::TlsStreamAns::TlsStreamProxyFinish(..)) &&
                    (|from, _ok_2, _fc| (from == proxy))(__xar_msg.from, __xar_msg.ok, __xar_msg.conn)) {
                    let from = __xar_msg.from;
                    let _ok_2 = __xar_msg.ok;
                    let _fc = __xar_msg.conn;
                    tls_proxy_reap(proxy);
                    hrec(HashMap::from([
                        (sym(":streamed"), true),
                        (sym(":keep-alive"), None),
                        (sym(":ok"), None),
                        (sym(":tls-conn"), None)
                    ]))
                } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                    (|p| (p == proxy))(head(tail(__xar_msg)))) {
                    let p = head(tail(__xar_msg));
                    hrec(HashMap::from([
                        (sym(":streamed"), true),
                        (sym(":keep-alive"), None),
                        (sym(":ok"), None),
                        (sym(":tls-conn"), None)
                    ]))
                } else {
                    None
                }
            } else {
                let wait_ms = (if (tmo > 0) { tmo } else { 15000 });
                let proxy: Pid<TlsStreamAns> = spawn(
                    (|| {
                        tls_stream_proxy_finish(wpid, me, wait_ms, None)
                    }),
                    None
                );
                let _m = monitor(proxy);
                send(
                    wpid,
                    acr_http::TlsStreamCmd::TlsStreamFinish(
                        proxy,
                        if (al_truthy(st.get(sym(":no-body"))) || al_truthy(st.get(sym(":raw")))) {
                            ""
                        } else {
                            "0\r\n\r\n"
                        }
                    )
                );
                let __xar_msg = recv(); // recv-match
                if (matches!(__xar_msg, acr_http::TlsStreamAns::TlsStreamProxyFinish(..)) &&
                    (|from, ok, final_conn| (from == proxy))(__xar_msg.from, __xar_msg.ok, __xar_msg.conn)) {
                    let from = __xar_msg.from;
                    let ok = __xar_msg.ok;
                    let final_conn = __xar_msg.conn;
                    tls_proxy_reap(proxy);
                    hrec(HashMap::from([
                        (sym(":streamed"), true),
                        (sym(":keep-alive"), (if al_truthy(ok) { st.get(sym(":keep-alive")) } else { None })),
                        (sym(":ok"), ok),
                        (sym(":tls-conn"), final_conn),
                        (sym(":tls-reaped"), None)
                    ]))
                } else if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
                    (|p| (p == proxy))(head(tail(__xar_msg)))) {
                    let p = head(tail(__xar_msg));
                    hrec(HashMap::from([
                        (sym(":streamed"), true),
                        (sym(":keep-alive"), None),
                        (sym(":ok"), None),
                        (sym(":tls-conn"), None)
                    ]))
                } else {
                    None
                }
            }
        } else if (!al_truthy(st.get(sym(":ok")))) {
            hrec(HashMap::from([(sym(":streamed"), true), (sym(":keep-alive"), None), (sym(":ok"), None)]))
        } else if (al_truthy(st.get(sym(":no-body"))) || al_truthy(st.get(sym(":raw")))) {
            hrec(HashMap::from([
                (sym(":streamed"), true),
                (sym(":keep-alive"), st.get(sym(":keep-alive"))),
                (sym(":ok"), true)
            ]))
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

    /// Drops Content-Length, Transfer-Encoding and every Connection header variant from handler headers
    /// hdrs, so a send-file response emits one canonical Connection value across plain TCP and HTTPS.
    // local
    fn strip_framing_loop<K, U>(hdrs: HashMap<K, U>, keys: Vec<K>) -> HashMap<K, U> {
        if keys.is_none() {
            hdrs
        } else {
            let k0 = head(keys);
            let name = trim_ows(k0.to_string());
            let n = name.len();
            let drop = al_or(
                (if (n == 14) { eq_ci_slice_p(name, 0, 14, "content-length") } else { None }),
                || al_or(
                    (if (n == 17) { eq_ci_slice_p(name, 0, 17, "transfer-encoding") } else { None }),
                    || (if (n == 10) { eq_ci_slice_p(name, 0, 10, "connection") } else { None })
                )
            );
            strip_framing_loop((if al_truthy(drop) { map_del(hdrs, k0) } else { hdrs }), tail(keys))
        }
    }

    /// Copy headers into a canonical (map str str) so HTTPS fallback can attach canonical framing headers.
    // local
    fn copy_str_headers<K, U>(hdrs: HashMap<K, U>, keys: Vec<K>, acc: HashMap<String, String>) -> HashMap<String, String> {
        if keys.is_none() {
            acc
        } else {
            let k0 = head(keys);
            copy_str_headers(hdrs, tail(keys), map_put(acc, k0.to_string(), hdrs.get(k0).to_string()))
        }
    }

    /// Serves regular file path as a complete response from inside a handler. Handler Content-Length,
    /// Transfer-Encoding and Connection entries are normalized (one canonical Connection: close is emitted
    /// if closing), on both transports. Over plain TCP (including HEAD/304) the runtime reopens path
    /// non-blocking and validates regular-file mode & size before writing headers + zero-copy body; over
    /// HTTPS the fallback catches open/read failures cleanly as 404. A missing, unreadable, or non-regular
    /// path (directory, FIFO, socket, device) yields a 404 map; a size beyond the fixnum range yields 500.
    // !caps: (!io !actors !fs-ro !try)
    pub fn acr_http_send_file<K, U, V>(req: HashMap<Symbol, V>, status: i64, headers: Option<HashMap<K, U>>, path: String) -> HashMap<Symbol, V> {
        let rq = (if (0 == 1) { sym("req") } else { req });
        let st = sys_stat(path);
        let hdrs0 = (if mapp(headers) { headers } else { HashMap::new() });
        let closes = headers_closes_conn_p(hdrs0);
        let hdrs = strip_framing_loop(hdrs0, map_keys(hdrs0));
        if (st.is_none() || (!((nth(2, st) & 61440) == 32768))) {
            acr_http_text(404, "Not Found")
        } else if (head(st) > 1152921504606846975) {
            acr_http_text(500, "Internal Server Error")
        } else if (rq.contains_key(sym(":tls-conn")) || (!rq.contains_key(sym(":fd")))) {
            let rd = xa_try(
                (|| -> String {
                    read_file(path)
                })
            );
            let hdrs_tls = copy_str_headers(hdrs, map_keys(hdrs), (if al_truthy(closes) { HashMap::from([("connection", "close")]) } else { HashMap::new() }));
            if (vecp(rd) && al_eq(al_at(rd, 0), sym("ok")) && stringp(al_at(rd, 1))) {
                acr_http_response(status, hdrs_tls, al_at(rd, 1))
            } else {
                acr_http_text(404, "Not Found")
            }
        } else {
            let size = head(st);
            let fd = rq.get(sym(":fd"));
            let bodyless = al_or(status_no_body_p(status), || (rq.get(sym(":method")) == "HEAD"));
            let ka = if (rq.contains_key(sym(":keep-alive")) && (!al_truthy(status_interim_p(status)))) {
                rq.get(sym(":keep-alive"))
            } else {
                None
            };
            let tmo = if rq.contains_key(sym(":write-timeout-ms")) {
                rq.get(sym(":write-timeout-ms"))
            } else {
                15000
            };
            let ka_eff = (if al_truthy(ka) { (!al_truthy(closes)) } else { None });
            let ft = format_headers_tracked(hdrs, map_keys(hdrs), vec![format_status_line(status)], None, None, None, None, true, true);
            let h1 = al_at(ft, 0);
            let h2 = if al_truthy(status_no_body_p(status)) {
                h1
            } else {
                cons(concat("content-length: ", size.to_string(), "\r\n"), h1)
            };
            let h3 = cons((if al_truthy(ka_eff) { "connection: keep-alive\r\n" } else { "connection: close\r\n" }), h2);
            let wire = bytes_concat(reverse(cons("\r\n", h3)));
            let body_cnt = (if al_truthy(bodyless) { 0 } else { size });
            if ((body_cnt + wire.len()) > 1152921504606846975) {
                acr_http_text(500, "Internal Server Error")
            } else {
                let nw = net::acr_net_sendfile_status(fd, wire, path, 0, body_cnt, tmo);
                if ((!nw.is_none()) && (nw < 0)) {
                    acr_http_text(404, "Not Found")
                } else {
                    let ok = ((!nw.is_none()) && (nw == al_wrap((wire.len() + body_cnt))));
                    hrec(HashMap::from([
                        (sym(":streamed"), true),
                        (sym(":keep-alive"), (if al_truthy(ok) { ka_eff } else { None })),
                        (sym(":ok"), ok)
                    ]))
                }
            }
        }
    }

    /// Checks whether route method matches request method ("*" matches any method).
    // local
    fn route_method_ok_p(route_method: String, req_method: String) -> bool {
        ((route_method == "*") || (route_method == req_method))
    }

    /// One dispatch entry: its method ("*" matches any), match path, prefix flag and request handler.
    /// The !e parameter publishes the handler's capabilities, so dispatch needs no dynamic call.
    pub struct Route<V, W> {
        pub method: String,
        pub path: String,
        pub prefix: bool,
        pub handler: Box<dyn Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>>,
    }

    pub fn make_route<V, W>(method: String, path: String, prefix: bool, handler: Box<dyn Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>>) -> Route<V, W> {
        Route { method, path, prefix, handler }
    }

    /// Builds an exact-path route for acr-http-router-typed ("*" as the method matches every method).
    // !caps: !e
    pub fn acr_http_route<V, W>(method: String, path: String, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>) -> Route<V, W> {
        make_route(method, path, None, handler)
    }

    /// Builds a prefix route matching every request path that starts with path.
    // !caps: !e
    pub fn acr_http_route_prefix<V, W>(method: String, path: String, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>) -> Route<V, W> {
        make_route(method, path, true, handler)
    }

    /// The rank lets earlier prefix and wildcard routes retain precedence over an exact hit.
    pub type ExactRoutes = HashMap<String, HashMap<String, i64>>;

    /// Index exact routes once, retaining the first declaration for each method/path pair.
    /// Two map levels avoid allocating a composite string at dispatch or conflating keys with spaces.
    // local
    // !caps: !e
    fn index_routes<V, W>(routes: Vec<Route<V, W>>, rank: i64, exact: ExactRoutes, dynamic: Vec<i64>) -> (ExactRoutes, Vec<i64>) {
        if routes.is_none() {
            cons(exact, reverse(dynamic))
        } else {
            let r = head(routes);
            let method = route_method(r);
            let path = route_path(r);
            if (al_truthy(route_prefix(r)) || (method == "*")) {
                index_routes(tail(routes), al_wrap((rank + 1)), exact, cons(rank, dynamic))
            } else {
                let old = exact.get(method);
                let paths = (if old.is_none() { HashMap::new() } else { old });
                index_routes(tail(routes), al_wrap((rank + 1)), if paths.contains_key(path) {
                    exact
                } else {
                    map_put(exact, method, map_put(paths, path, rank))
                }, dynamic)
            }
        }
    }

    /// Only prefix or wildcard routes declared before an exact match can override it.
    // local
    // !caps: (!io !actors !e)
    fn route_dispatch_loop<V, W>(routes: Vec<Route<V, W>>, dynamic: Vec<i64>, req: HashMap<Symbol, V>, method: String, path: String, exact: Option<i64>) -> HashMap<Symbol, W> {
        if (dynamic.is_none() || ((!exact.is_none()) && (head(dynamic) >= exact))) {
            if exact.is_none() {
                acr_http_text(404, "Not Found")
            } else {
                (route_handler(al_at(routes, exact)))(req)
            }
        } else {
            let r = al_at(routes, head(dynamic));
            if (al_truthy(route_method_ok_p(route_method(r), method)) &&
                al_truthy(if al_truthy(route_prefix(r)) {
                    starts_with_p(path, route_path(r))
                } else {
                    (path == route_path(r))
                })) {
                route_handler(r)(req)
            } else {
                route_dispatch_loop(routes, tail(dynamic), req, method, path, exact)
            }
        }
    }

    /// Builds a typed handler with constant-time exact lookup and declaration-order fallback.
    // !caps: (!io !actors !e)
    pub fn acr_http_router_typed<V, W>(routes: Vec<Route<V, W>>) -> impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W> {
        if ((!routes.is_none()) && tail(routes).is_none() && (!al_truthy(route_prefix(head(routes))))) {
            let r = head(routes);
            let method = route_method(r);
            let path = route_path(r);
            let action = route_handler(r);
            let any_method = (method == "*");
            (|req: HashMap<Symbol, V>| -> HashMap<Symbol, W> {
                let rq = (if (0 == 1) { sym("req") } else { req });
                if ((al_truthy(any_method) || (method == rq.get(sym(":method")))) &&
                    (path == rq.get(sym(":path")))) {
                    action(req)
                } else {
                    acr_http_text(404, "Not Found")
                }
            })
        } else {
            let table = index_routes(routes, 0, HashMap::new(), None);
            let exact = head(table);
            let dynamic = tail(table);
            let entries: Vec<Route<V, W>> = apply(vec, routes);
            (|req: HashMap<Symbol, V>| -> HashMap<Symbol, W> {
                let rq = (if (0 == 1) { sym("req") } else { req });
                let method = rq.get(sym(":method"));
                let path = rq.get(sym(":path"));
                let by_path = exact.get(method);
                let hit = (if by_path.is_none() { None } else { by_path.get(path) });
                route_dispatch_loop(entries, dynamic, req, method, path, hit)
            })
        }
    }

    /// Route table built from a legacy untyped route list: its handlers publish no effects, so the
    /// table is instantiated at !dyn and only the legacy adapter below pays for dynamic dispatch.
    pub type LegacyRoute<V, W> = Route<V, W>;

    /// Keeps a legacy route's method/path typed: a non-string field can never match a request.
    // local
    fn route_field_str<A>(field0: A) -> String {
        let field = (if (0 == 1) { sym("field") } else { field0 });
        if stringp(field) {
            field
        } else {
            ""
        }
    }

    /// Converts one legacy (method path handler) or ('prefix method path handler) list into a Route,
    /// normalizing a trailing-star pattern to a prefix match; nil for a malformed entry.
    // local
    // !caps: !dyn
    fn legacy_route<R, V, W>(route0: R) -> Option<LegacyRoute<V, W>> {
        let route = (if (0 == 1) { sym("route") } else { route0 });
        if (!pairp(route)) {
            None
        } else if al_eq(head(route), sym("prefix")) {
            make_route(route_field_str(nth(1, route)), route_field_str(nth(2, route)), true, nth(3, route))
        } else {
            let pattern = route_field_str(nth(1, route));
            let n = pattern.len();
            if ((n > 0) && (al_at(pattern, al_wrap((n - 1))) == 42)) {
                make_route(
                    route_field_str(nth(0, route)),
                    (&pattern[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    true,
                    nth(2, route)
                )
            } else {
                make_route(route_field_str(nth(0, route)), pattern, None, nth(2, route))
            }
        }
    }

    /// Builds the typed route table of a legacy route list, preserving declaration order and
    /// skipping malformed entries exactly as the untyped dispatcher used to skip them.
    // local
    // !caps: !dyn
    fn legacy_routes<R, V, W>(routes: Vec<R>, acc: Vec<LegacyRoute<V, W>>) -> Vec<LegacyRoute<V, W>> {
        if routes.is_none() {
            reverse(acc)
        } else {
            let rt = legacy_route(head(routes));
            legacy_routes(tail(routes), (if rt.is_none() { acc } else { cons(rt, acc) }))
        }
    }

    /// Builds an HTTP request handler closure dispatching exact and prefix routes with 404 fallback.
    /// Legacy route lists carry untyped handlers, so their effects stay dynamic; acr-http-router-typed
    /// takes the same tables statically.
    // !caps: (!io !actors !dyn)
    pub fn acr_http_router<R, V, W>(routes: Vec<R>) -> impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W> {
        acr_http_router_typed(legacy_routes(routes, None))
    }

    /// Request result carries a cursor into the unread buffer and whether the complete head can be reused.
    pub type TcpReq<V> = (Symbol, String, Option<HashMap<Symbol, V>>, String, i64, bool);

    /// Reports a framing failure without retaining the rejected input.
    // local
    fn tcp_req_error<V>(tag: Symbol, detail: String) -> TcpReq<V> {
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
    fn parse_tcp_request<V>(fd: i64, raw: String, base: i64, end: i64, rd_tmo: i64, cfg: HashMap<Symbol, i64>) -> TcpReq<V> {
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
        } else if (!(al_truthy(request_host_ok_p(al_at(rl, 4), al_at(rl, 1), al_at(rl, 2), headers)))) {
            tcp_req_error(sym("bad-request"), "missing or invalid Host")
        } else {
            let method = al_at(rl, 1);
            let version = al_at(rl, 4);
            let te = headers.get("transfer-encoding");
            let has_te = (!te.is_none());
            let ka = if (al_truthy(has_te) && (version == "HTTP/1.0")) {
                None
            } else {
                should_keep_alive_p(version, headers)
            };
            let cl = headers.get("content-length");
            let framed = (if al_truthy(has_te) { has_te } else { (!cl.is_none()) });
            let next = al_wrap((end + 4));
            let br = if al_truthy(framed) {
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
                    hrec(HashMap::from([
                        (sym(":method"), method),
                        (sym(":path"), al_at(rl, 2)),
                        (sym(":query"), al_at(rl, 3)),
                        (sym(":version"), version),
                        (sym(":headers"), headers),
                        (sym(":body"), (if br.is_none() { "" } else { al_at(br, 1) })),
                        (sym(":fd"), fd),
                        (sym(":keep-alive"), ka),
                        (sym(":write-timeout-ms"), cfg.get(sym(":write-timeout-ms")))
                    ])),
                    (if br.is_none() { raw } else { al_at(br, 2) }),
                    (if br.is_none() { next } else { 0 }),
                    if (!al_truthy(framed)) {
                        if al_truthy(ka) {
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
    // local
    // !caps: !io
    fn read_http_request<V>(fd: i64, buf: String, start: i64, cfg: HashMap<Symbol, i64>) -> TcpReq<V> {
        let rd_tmo = cfg.get(sym(":read-timeout-ms"));
        let hr = read_header_range(fd, buf, start, cfg.get(sym(":max-header-bytes")), rd_tmo, start);
        if al_eq(al_at(hr, 0), sym("ok")) {
            parse_tcp_request(fd, al_at(hr, 1), al_at(hr, 3), al_at(hr, 2), rd_tmo, cfg)
        } else {
            tcp_req_error(al_at(hr, 0), al_at(hr, 1))
        }
    }

    /// Invokes the handler on every request, including cache hits, and reports whether to read again.
    // local
    // !caps: (!io !actors !e)
    fn serve_tcp_request<V, W>(fd: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, req: HashMap<Symbol, V>, ka: bool, head_p: bool, wr_tmo: i64) -> bool {
        serve_response(fd, (if (0 == 1) { sym("resp") } else { handler(req) }), ka, head_p, wr_tmo)
    }

    /// Writes one handler response and reports whether to read again.
    /// An informational response ends the connection: it cannot be followed by another final response.
    // local
    // !caps: !io
    fn serve_response<W>(fd: i64, resp0: HashMap<Symbol, W>, ka: bool, head_p: bool, wr_tmo: i64) -> bool {
        let resp = (if (0 == 1) { sym("resp") } else { resp0 });
        if (!mapp(resp)) {
            write_http_response(fd, acr_http_text(500, "Invalid Handler Response"), None, wr_tmo, None);
            None
        } else if al_truthy(resp.get(sym(":streamed"))) {
            if (al_truthy(ka) && al_truthy(resp.get(sym(":keep-alive")))) {
                true
            } else {
                None
            }
        } else {
            let status = resp.get(sym(":status"));
            let line = (if al_eq(status, 200) { "HTTP/1.1 200 OK\r\n" } else { (if al_eq(status, 404) { "HTTP/1.1 404 Not Found\r\n" } else { None }) });
            let hdrs = resp.get(sym(":headers"));
            let type_line = if ((!line.is_none()) && mapp(hdrs) && (hdrs.len() == 1)) {
                canonical_content_type_line(hdrs.get("content-type"))
            } else {
                None
            };
            if ((!type_line.is_none()) && (!line.is_none())) {
                let body0 = resp.get(sym(":body"));
                let body = (if stringp(body0) { body0 } else { "" });
                let conn = (if al_truthy(ka) { "connection: keep-alive\r\n\r\n" } else { "connection: close\r\n\r\n" });
                let wire = format_simple_response(line, type_line, conn, (if al_truthy(head_p) { "" } else { body }), body.len(), None);
                (if al_truthy(write_http_wire(fd, wire, wr_tmo)) { ka } else { None })
            } else {
                let keep = if al_truthy(ka) {
                    ((!al_truthy(status_interim_p(status))) && (!al_truthy(resp_closes_conn_p(resp))))
                } else {
                    None
                };
                (if al_truthy(write_http_response(fd, resp, keep, wr_tmo, head_p)) { keep } else { None })
            }
        }
    }

    /// Last canonical keep-alive response of a repeated request: #(status body content-type wire), where body and
    /// content-type are the exact string objects the handler returned and wire their framed bytes ("" = none).
    pub type WireCache = (i64, String, String, String);

    /// Placeholder cache that never matches: an empty wire marks it unused.
    // local
    fn empty_wire_cache() -> WireCache {
        vec![0, "", "", ""]
    }

    /// Runs the handler for a repeated keep-alive request (every request still reaches it) and writes the response.
    /// A response with the identical status, body string and content-type objects as the cached one reuses its wire
    /// bytes: strings are immutable, so the framing is byte-identical. Returns the next cache, or nil to stop.
    // local
    // !caps: (!io !actors !e)
    fn serve_repeat_request<V, W>(fd: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, req: HashMap<Symbol, V>, head_p: bool, wr_tmo: i64, cache: WireCache) -> Option<WireCache> {
        let resp = (if (0 == 1) { sym("resp") } else { handler(req) });
        if ((!mapp(resp)) || al_truthy(resp.get(sym(":streamed")))) {
            if al_truthy(serve_response(fd, resp, true, head_p, wr_tmo)) {
                cache
            } else {
                None
            }
        } else {
            let status = resp.get(sym(":status"));
            let hdrs = resp.get(sym(":headers"));
            let body0 = resp.get(sym(":body"));
            let ct = (if (mapp(hdrs) && (hdrs.len() == 1)) { hdrs.get("content-type") } else { None });
            if (((al_at(cache, 3)).len() > 0) &&
                al_eq(status, al_at(cache, 0)) &&
                al_eq(body0, al_at(cache, 1)) &&
                al_eq(ct, al_at(cache, 2))) {
                if al_truthy(write_http_wire(fd, al_at(cache, 3), wr_tmo)) {
                    cache
                } else {
                    None
                }
            } else {
                let line = (if al_eq(status, 200) { "HTTP/1.1 200 OK\r\n" } else { (if al_eq(status, 404) { "HTTP/1.1 404 Not Found\r\n" } else { None }) });
                let type_line = (if ((!line.is_none()) && (!ct.is_none())) { canonical_content_type_line(ct) } else { None });
                if ((!line.is_none()) && (!type_line.is_none()) && stringp(body0) && stringp(ct)) {
                    let wire = format_simple_response(line, type_line, "connection: keep-alive\r\n\r\n", (if al_truthy(head_p) { "" } else { body0 }), body0.len(), None);
                    if al_truthy(write_http_wire(fd, wire, wr_tmo)) {
                        vec![(if al_eq(status, 200) { 200 } else { 404 }), body0, ct, wire]
                    } else {
                        None
                    }
                } else if al_truthy(serve_response(fd, resp, true, head_p, wr_tmo)) {
                    cache
                } else {
                    None
                }
            }
        }
    }

    /// Byte-identical, standalone GET/HEAD heads need no reparsing. On a miss the entire read falls
    /// back to the cursor loop, including pipelined requests and partial headers, without discarding bytes.
    // local
    // !caps: (!io !actors !e)
    fn conn_serve_repeated<V, W>(fd: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, rem_reqs: i64, wire: String, req: HashMap<Symbol, V>, head_p: bool, want: i64, rd_tmo: i64, wr_tmo: i64, cache: WireCache) -> Symbol {
        let chunk = net::acr_tcp_read_opt(fd, want, rd_tmo);
        if chunk.is_none() {
            sym("timeout")
        } else if (chunk.len() == 0) {
            sym("eof")
        } else if ((rem_reqs > 1) && (chunk == wire)) {
            let next = serve_repeat_request(fd, handler, req, head_p, wr_tmo, cache);
            if next.is_none() {
                sym("done")
            } else {
                conn_serve_repeated(fd, handler, cfg, al_wrap((rem_reqs - 1)), wire, req, head_p, want, rd_tmo, wr_tmo, next)
            }
        } else {
            conn_serve_loop(fd, chunk, 0, handler, cfg, rem_reqs)
        }
    }

    /// Serves sequential requests, retaining an unread pipeline suffix via its cursor.
    // local
    // !caps: (!io !actors !e)
    fn conn_serve_loop<V, W>(fd: i64, buf: String, start: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, rem_reqs: i64) -> Symbol {
        if (rem_reqs <= 0) {
            sym("max-requests")
        } else {
            let rr = read_http_request(fd, buf, start, cfg);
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
                let next_start = al_at(rr, 4);
                let req_ka = req1.get(sym(":keep-alive"));
                let ka = (if al_truthy(req_ka) { (rem_reqs > 1) } else { None });
                let req = (if al_eq(req_ka, ka) { req1 } else { map_put(req1, sym(":keep-alive"), ka) });
                let wr_tmo = cfg.get(sym(":write-timeout-ms"));
                let head_p = (req.get(sym(":method")) == "HEAD");
                if (!(al_truthy(serve_tcp_request(fd, handler, req, ka, head_p, wr_tmo)))) {
                    sym("done")
                } else if al_truthy(al_at(rr, 5)) {
                    let lim = al_wrap((cfg.get(sym(":max-header-bytes")) + 4));
                    conn_serve_repeated(fd, handler, cfg, al_wrap((rem_reqs - 1)), next_buf, req, head_p, (if (lim < 4096) { lim } else { 4096 }), cfg.get(sym(":read-timeout-ms")), wr_tmo, empty_wire_cache())
                } else {
                    conn_serve_loop(fd, next_buf, next_start, handler, cfg, al_wrap((rem_reqs - 1)))
                }
            }
        }
    }

    /// Per-connection green actor: serves requests, closes fd cleanly, and notifies reaper before exiting.
    // local
    // !caps: (!io !actors !e)
    fn conn_actor<V, W>(fd: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, reaper: Pid<HttpReaperMsg>) -> Symbol {
        conn_serve_loop(fd, "", 0, handler, cfg, cfg.get(sym(":max-keep-alive-requests")));
        net::acr_tcp_close(fd);
        send(reaper, cons(sym("closed"), cons(self_(), None)));
        sym("ok")
    }

    /// Close every active connection socket (when fd >= 0) and forcefully kill its actor during server shutdown.
    // local
    // !caps: (!io !actors)
    fn reaper_kill_all<M>(active: HashMap<Pid<M>, i64>, pids: Vec<Pid<M>>) -> bool {
        if pids.is_none() {
            true
        } else {
            let cpid = head(pids);
            let cfd = active.get(cpid);
            if (cfd >= 0) {
                net::acr_tcp_close(cfd);
            }
            sup::exit_actor(cpid, sym("kill"));
            reaper_kill_all(active, tail(pids))
        }
    }

    /// Wait for 'down from every killed plain-HTTP connection actor (or deadline), closing any late accepted sockets.
    // local
    // !caps: (!io !actors)
    fn reaper_await_downs(active: HashMap<Pid<HttpConnMsg>, i64>, deadline_ns: i64) -> bool {
        if (active.len() == 0) {
            true
        } else {
            let rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000);
            if (rem_ms <= 0) {
                None
            } else {
                let got = recv_timeout(rem_ms);
                if got.is_none() {
                    None
                } else {
                    let msg = tail(got);
                    if (pairp(msg) && al_eq(head(msg), sym("down"))) {
                        let cpid = nth(1, msg);
                        reaper_await_downs(if (al_truthy(pidp(cpid)) && active.contains_key(cpid)) {
                            map_del(active, cpid)
                        } else {
                            active
                        }, deadline_ns)
                    } else if (numberp(msg) && (!f64p(msg))) {
                        net::acr_tcp_close(msg);
                        reaper_await_downs(active, deadline_ns)
                    } else if (pairp(msg) && al_eq(head(msg), sym("accept"))) {
                        net::acr_tcp_close(nth(1, msg));
                        reaper_await_downs(active, deadline_ns)
                    } else {
                        reaper_await_downs(active, deadline_ns)
                    }
                }
            }
        }
    }

    /// Ends a reaper drain: in their original order, every request set aside while draining is re-queued, except
    /// that a concurrent stop's own drain request is answered at once (this drain has just covered it).
    // local
    // !caps: !actors
    fn reaper_drain_finish<H>(held: Vec<H>) -> bool {
        if held.is_none() {
            true
        } else {
            let msg = (if (0 == 1) { sym("held") } else { head(held) });
            if (pairp(msg) && al_eq(head(msg), sym("drain"))) {
                send(nth(2, msg), vec![sym("reaper-drained"), self_()]);
            } else {
                send(self_(), msg);
            }
            reaper_drain_finish(tail(held))
        }
    }

    /// Stop-time drain of a plain or HTTPS reaper (acr-http-stop): until pending distinct acceptors have reported
    /// 'drained (each after handing over its last accepted fd; acked lists them, so a repeated report never counts
    /// twice) or deadline-ns passes, every accepted socket still arriving is closed instead of served, and connection
    /// exits and stream writers are tracked as usual. Other requests are set aside for reaper-drain-finish.
    /// Returns the updated active map.
    // local
    // !caps: (!io !actors)
    fn reaper_drain<M, A, H>(active: HashMap<Pid<M>, i64>, pending: i64, acked: Vec<A>, deadline_ns: i64, held: Vec<H>) -> HashMap<Pid<M>, i64> {
        let rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000);
        if ((pending <= 0) || (rem_ms <= 0)) {
            reaper_drain_finish(reverse(held));
            active
        } else {
            let got = recv_timeout(rem_ms);
            if got.is_none() {
                reaper_drain_finish(reverse(held));
                active
            } else {
                let msg = tail(got);
                if (numberp(msg) && (!f64p(msg))) {
                    net::acr_tcp_close(msg);
                    reaper_drain(active, pending, acked, deadline_ns, held)
                } else if (pairp(msg) && (al_eq(head(msg), sym("accept")) || al_eq(head(msg), sym("accept-fd")))) {
                    net::acr_tcp_close(nth(1, msg));
                    reaper_drain(active, pending, acked, deadline_ns, held)
                } else if (pairp(msg) && al_eq(head(msg), sym("drained"))) {
                    let from = nth(1, msg);
                    if al_truthy(member(from, acked)) {
                        reaper_drain(active, pending, acked, deadline_ns, held)
                    } else {
                        reaper_drain(active, al_wrap((pending - 1)), cons(from, acked), deadline_ns, held)
                    }
                } else if (pairp(msg) && al_eq(head(msg), sym("closed"))) {
                    let cpid = nth(1, msg);
                    reaper_drain((if active.contains_key(cpid) { map_del(active, cpid) } else { active }), pending, acked, deadline_ns, held)
                } else if (pairp(msg) && al_eq(head(msg), sym("down"))) {
                    let cpid = nth(1, msg);
                    if active.contains_key(cpid) {
                        let cfd = active.get(cpid);
                        if ((!(al_eq(nth(2, msg), sym("normal")))) && (cfd >= 0)) {
                            net::acr_tcp_close(cfd);
                        }
                        reaper_drain(map_del(active, cpid), pending, acked, deadline_ns, held)
                    } else {
                        reaper_drain(active, pending, acked, deadline_ns, held)
                    }
                } else if (pairp(msg) && al_eq(head(msg), sym("track-writer"))) {
                    let wpid = nth(1, msg);
                    monitor(wpid);
                    reaper_drain(map_put(active, wpid, -1), pending, acked, deadline_ns, held)
                } else {
                    reaper_drain(active, pending, acked, deadline_ns, cons(msg, held))
                }
            }
        }
    }

    /// Connection spawner & crash-cleanup reaper: spawns unlinked connection actors, monitors them,
    /// and immediately closes any client fd whose connection actor crashed before normal cleanup.
    // local
    // !caps: (!io !actors !e)
    fn conn_reaper_loop<V, W>(handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, reaper_self: Pid<HttpReaperMsg>, active: HashMap<Pid<HttpConnMsg>, i64>) -> Symbol {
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
        } else if (pairp(msg) && al_eq(head(msg), sym("drain"))) {
            let next_active = reaper_drain(active, nth(1, msg), None, (sys_time_ns() + 3000000000), None);
            send(nth(2, msg), vec![sym("reaper-drained"), reaper_self]);
            conn_reaper_loop(handler, cfg, reaper_self, next_active)
        } else if (pairp(msg) && al_eq(head(msg), sym("stop"))) {
            reaper_kill_all(active, map_keys(active));
            reaper_await_downs(active, (sys_time_ns() + 2000000000));
            send(nth(1, msg), vec![sym("reaper-stopped"), reaper_self]);
            sym("stopped")
        } else {
            conn_reaper_loop(handler, cfg, reaper_self, active)
        }
    }

    /// True once listener handle lfd has been closed (acr-http-stop closes every listener before its acceptors drain).
    /// A zero-byte read only borrows the handle, never touching the socket: "" while it is open, nil once closed.
    // local
    // !caps: !io
    fn listener_closed_p(lfd: i64) -> bool {
        (net::acr_tcp_read_opt(lfd, 0, 0)).is_none()
    }

    /// A drained acceptor holds no socket and only waits for the supervisor to terminate it.
    // local
    // !caps: !actors
    fn acceptor_park() -> Symbol {
        let _m = recv();
        acceptor_park()
    }

    /// Supervised TCP accept loop forwarding each accepted client fd to the connection reaper. It drains on its own
    /// once its listener is closed: every fd it accepted has then been handed over, so it reports (drained self) to
    /// the reaper behind its last fd and parks, and the supervisor's stop never kills it while it holds a socket.
    // local
    // !caps: (!io !actors)
    fn accept_loop_actor(lfd: i64, reaper: Pid<HttpReaperMsg>, poll_ms: i64) -> Symbol {
        let cfd = net::acr_tcp_accept_opt(lfd, poll_ms);
        if (!cfd.is_none()) {
            send(reaper, cfd);
            accept_loop_actor(lfd, reaper, poll_ms)
        } else if al_truthy(listener_closed_p(lfd)) {
            send(reaper, cons(sym("drained"), cons(self_(), None)));
            acceptor_park()
        } else {
            accept_loop_actor(lfd, reaper, poll_ms)
        }
    }

    /// Closes every listener acquired by this server, including partial groups on bind failure.
    // local
    // !caps: !io
    fn close_http_listeners(listeners: Vec<i64>) -> bool {
        if listeners.is_none() {
            true
        } else {
            net::acr_tcp_close(head(listeners));
            close_http_listeners(tail(listeners))
        }
    }

    /// Binds the rest of a reuseport group to the first socket's address and actual port.
    // local
    // !caps: !io
    fn bind_http_listeners(port: i64, remaining: i64, listeners: Vec<i64>) -> Vec<i64> {
        if (remaining <= 0) {
            reverse(listeners)
        } else {
            let lp = net::acr_tcp_listen_reuseport_opt(port);
            if lp.is_none() {
                close_http_listeners(listeners);
                None
            } else {
                bind_http_listeners(port, al_wrap((remaining - 1)), cons(head(lp), listeners))
            }
        }
    }

    /// Repeats a shared listener for concurrent accept actors without binding the port again.
    // local
    fn http_shared_listeners(fd: i64, n: i64) -> Vec<i64> {
        if (n <= 0) {
            None
        } else {
            cons(fd, http_shared_listeners(fd, al_wrap((n - 1))))
        }
    }

    /// Builds supervisor specs for all listeners so shutdown covers the entire group; each listener child gets a
    /// distinct id (http-listener-<i>) because the supervisor rejects duplicate child ids.
    /// Each spec carries the listener's accept-actor thunk, so the supervisor starts it statically.
    // local
    // !caps: (!io !actors !e)
    fn http_listener_specs(listeners: Vec<i64>, reaper: Pid<HttpReaperMsg>, poll_ms: i64, idx: i64) -> Vec<Val> {
        let result = if listeners.is_none() {
            None
        } else {
            cons(
                sup::acr_child_spec(
                    string_to_symbol(concat("http-listener-", idx.to_string())),
                    (|| {
                        accept_loop_actor(head(listeners), reaper, poll_ms)
                    })
                ),
                http_listener_specs(tail(listeners), reaper, poll_ms, al_wrap((idx + 1)))
            )
        };
        debug_assert!(al_truthy(sup::childspec(sym, sym, _bange)));
        result
    }

    /// Acquires all listeners before starting actors, returning nil if any bind fails.
    // local
    // !caps: (!io !actors !e)
    fn http_start_impl<U, V, W, X>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, opts: Option<HashMap<Symbol, U>>, n: i64, reuseport: bool) -> Option<HashMap<Symbol, X>> {
        let lp = if al_truthy(reuseport) {
            net::acr_tcp_listen_reuseport_opt(port)
        } else {
            net::acr_tcp_listen_opt(port)
        };
        if lp.is_none() {
            None
        } else {
            let lfd = head(lp);
            let bound_port = tail(lp);
            let listeners = if al_truthy(reuseport) {
                bind_http_listeners((if (port < 0) { al_wrap((0 - bound_port)) } else { bound_port }), al_wrap((n - 1)), vec![lfd])
            } else {
                vec![lfd]
            };
            let accept_listeners = (if al_truthy(reuseport) { listeners } else { http_shared_listeners(lfd, n) });
            if listeners.is_none() {
                None
            } else {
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
                let specs = http_listener_specs(accept_listeners, reaper, poll_ms, 0);
                let sup_pid = sup::start_supervisor_typed_opts(sym("one-for-one"), specs, 100, 60);
                let handle = hrec(HashMap::from([
                    (sym(":lfd"), lfd),
                    (sym(":listeners"), listeners),
                    (sym(":port"), bound_port),
                    (sym(":sup"), sup_pid),
                    (sym(":reaper"), reaper),
                    (sym(":acceptors"), accept_listeners.len())
                ]));
                let __xar_msg = recv_timeout(5000); // recv-match
                match __xar_msg {
                    None => {
                        acr_http_stop(handle);
                        None
                    }
                    Some(__xar_m) => {
                        if ((is_pair(__xar_m) && (head(__xar_m) == sym("sup-ready")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|p| (p == sup_pid))(head(tail(__xar_m)))) {
                            let p = head(tail(__xar_m));
                            handle
                        } else {
                            None
                        }
                    }
                }
            }
        }
    }

    /// Starts an exclusive HTTP server with concurrent acceptors sharing one listener by default.
    /// :reuseport t explicitly permits kernel port sharing; :acceptors sets the count (1..16).
    // !caps: (!io !actors !e)
    pub fn acr_http_start<U, V, W, R>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, opts: Option<HashMap<Symbol, U>>) -> R {
        let n = opt_i64(opts, sym(":acceptors"), (if (port < 0) { 1 } else { 4 }));
        let reuseport = (
            mapp(opts) &&
            (opts.contains_key(sym(":reuseport")) && (!opts.get(sym(":reuseport")).is_none()))
        );
        let srv = if (0 == 1) {
            sym("server")
        } else {
            http_start_impl(port, handler, opts, (if (n < 1) { 1 } else { (if (n > 16) { 16 } else { n }) }), reuseport)
        };
        srv
    }

    /// Starts a green-actor HTTP/1.1 server on port with default options, returning a server handle map.
    // !caps: (!io !actors !e)
    pub fn acr_http_listen<V, W, R>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>) -> R {
        acr_http_start(port, handler, HashMap::new())
    }

    /// Alias for acr-http-listen starting a green-actor HTTP/1.1 server on port with default options.
    // !caps: (!io !actors !e)
    pub fn acr_http_serve<V, W, R>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>) -> R {
        acr_http_start(port, handler, HashMap::new())
    }

    /// Returns the bound TCP port number of a running HTTP server handle.
    pub fn acr_http_port<V>(handle: HashMap<Symbol, V>) -> i64 {
        let h = (if (0 == 1) { sym("handle") } else { handle });
        h.get(sym(":port"))
    }

    /// Drains the acceptors, then requests supervisor/reaper shutdown, returning t after bounded acknowledgement waits.
    /// Every accepted socket reaches the reaper (which closes the late ones) before any acceptor is killed: the reaper
    /// learns how many 'drained reports to await before the listeners close, closing them wakes acceptors parked in
    /// accept and makes each drain (accept-loop-actor), and the supervisor's kill follows the reaper's acknowledgement.
    // !caps: (!io !actors)
    pub fn acr_http_stop<V>(handle0: HashMap<Symbol, V>) -> bool {
        let handle = (if (0 == 1) { sym("handle") } else { handle0 });
        let sup_pid = handle.get(sym(":sup"));
        let lfd = handle.get(sym(":lfd"));
        let reaper = handle.get(sym(":reaper"));
        let me = self_();
        send(
            reaper,
            vec![
                sym("drain"),
                (if handle.contains_key(sym(":acceptors")) { handle.get(sym(":acceptors")) } else { 1 }),
                me
            ]
        );
        if handle.contains_key(sym(":listeners")) {
            close_http_listeners(handle.get(sym(":listeners")));
        } else {
            net::acr_tcp_close(lfd);
        }
        {
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    None;
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("reaper-drained")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) &&
                        (|p| (p == reaper))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        true;
                    }
                }
            }
        }
        send(sup_pid, vec![sym("stop"), me]);
        let acceptors_stopped = {
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("sup-stopped")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) &&
                        (|p| (p == sup_pid))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        true
                    } else {
                        None
                    }
                }
            }
        };
        send(reaper, vec![sym("stop"), me]);
        let reaper_stopped = {
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("reaper-stopped")) && (is_pair(tail(__xar_m)) && tail(tail(__xar_m)).is_none())) &&
                        (|p| (p == reaper))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        true
                    } else {
                        None
                    }
                }
            }
        };
        true
    }

    /// Parses one complete HTTP/1.1 request over TLS 1.3, returning #('ok "" req next-buf conn1)
    /// or #(err-tag detail nil "" conn1). Enforces identical strict RFC 9112 validation as plain HTTP.
    // local
    // !caps: !io
    fn tls_read_http_request<V>(conn: tls::Tlsconnection, buf: String, cfg: HashMap<Symbol, i64>) -> (Symbol, String, Option<HashMap<Symbol, V>>, String, tls::Tlsconnection) {
        let max_hdr = cfg.get(sym(":max-header-bytes"));
        let max_body = cfg.get(sym(":max-body-bytes"));
        let rd_tmo = cfg.get(sym(":read-timeout-ms"));
        let wr_tmo = cfg.get(sym(":write-timeout-ms"));
        match tls_read_header_block(conn, buf, max_hdr, rd_tmo, 0) {
            acr_http::TlsHdrRes::TlsHdrErr(c1, tag, detail) => {
                vec![tag, detail, None, "", c1]
            }
            acr_http::TlsHdrRes::TlsHdrOk(c1, hdr_block, rest0) => {
                let hblen = hdr_block.len();
                let first_crlf = string_find(hdr_block, "\r\n", 0);
                let rline_end = (if (first_crlf >= 0) { first_crlf } else { hblen });
                let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { hblen });
                let rl = if al_truthy(head_framing_ok_p(hdr_block)) {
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
                } else if (!(al_truthy(request_host_ok_p(al_at(rl, 4), al_at(rl, 1), al_at(rl, 2), headers)))) {
                    vec![sym("bad-request"), "missing or invalid Host", None, "", c1]
                } else {
                    let method = al_at(rl, 1);
                    let path = al_at(rl, 2);
                    let query = al_at(rl, 3);
                    let version = al_at(rl, 4);
                    let has_te = headers.contains_key("transfer-encoding");
                    let ka = if (al_truthy(has_te) && (version == "HTTP/1.0")) {
                        None
                    } else {
                        should_keep_alive_p(version, headers)
                    };
                    let te = (if al_truthy(has_te) { headers.get("transfer-encoding") } else { "" });
                    let has_cl = headers.contains_key("content-length");
                    if (al_truthy(has_te) && al_truthy(has_cl)) {
                        vec![sym("bad-request"), "conflicting transfer-encoding and content-length", None, "", c1]
                    } else if al_truthy(has_te) {
                        if (!(ascii_lower(trim_ows(te)) == "chunked")) {
                            vec![sym("bad-request"), "unsupported transfer-encoding", None, "", c1]
                        } else {
                            match tls_read_chunked_loop(c1, rest0, max_body, rd_tmo, 0, None) {
                                acr_http::TlsBufRes::TlsBufTooLarge(c2, msg) => {
                                    vec![sym("body-too-large"), msg, None, "", c2]
                                }
                                acr_http::TlsBufRes::TlsBufErr(c2, msg) => {
                                    vec![sym("bad-request"), msg, None, "", c2]
                                }
                                acr_http::TlsBufRes::TlsBufOk(c2, body, rest1) => {
                                    vec![
                                        sym("ok"),
                                        "",
                                        hrec(HashMap::from([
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
                                        ])),
                                        rest1,
                                        c2
                                    ]
                                }
                            }
                        }
                    } else if al_truthy(has_cl) {
                        let cl = parse_nonneg_int(headers.get("content-length"));
                        if (cl < 0) {
                            vec![sym("bad-request"), "invalid content-length", None, "", c1]
                        } else if (cl > max_body) {
                            vec![sym("body-too-large"), "body too large", None, "", c1]
                        } else {
                            match tls_read_exact_body(c1, rest0, cl, rd_tmo) {
                                acr_http::TlsBufRes::TlsBufTooLarge(c2, msg) => {
                                    vec![sym("body-too-large"), msg, None, "", c2]
                                }
                                acr_http::TlsBufRes::TlsBufErr(c2, msg) => {
                                    vec![sym("bad-request"), msg, None, "", c2]
                                }
                                acr_http::TlsBufRes::TlsBufOk(c2, body, rest1) => {
                                    vec![
                                        sym("ok"),
                                        "",
                                        hrec(HashMap::from([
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
                                        ])),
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
                            hrec(HashMap::from([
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
                            ])),
                            rest0,
                            c1
                        ]
                    }
                }
            }
        }
    }

    /// Drain every TlsStreamTaken marker acr-http-stream-start left in this actor's mailbox, returning the
    /// most recent stream writer that took over the connection's TLS state (nil when none did). The serve
    /// loop's own TLSConnection is stale from that moment on: reusing it would repeat an AES-GCM nonce.
    // local
    // !caps: !actors
    fn tls_drain_taken(last: Option<Pid<TlsStreamCmd>>) -> Option<Pid<TlsStreamCmd>> {
        let w = {
            let __xar_msg = recv_timeout(0); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_http::TlsStreamAns::TlsStreamTaken(wpid) => {
                            wpid
                        }
                    }
                }
            }
        };
        if w.is_none() {
            last
        } else {
            tls_drain_taken(w)
        }
    }

    /// Serves sequential HTTP/1.1 keep-alive requests over one accepted TLS 1.3 connection.
    /// Returns the latest usable TLSConnection for authenticated close_notify, or nil if already closed.
    // local
    // !caps: (!io !actors !e)
    fn https_conn_serve_loop<V, W>(conn: tls::Tlsconnection, buf: String, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, rem_reqs: i64, reaper: Pid<HttpsReaperMsg>) -> Option<tls::Tlsconnection> {
        if (rem_reqs <= 0) {
            conn
        } else {
            let rr = tls_read_http_request(conn, buf, cfg);
            let req0 = al_at(rr, 2);
            let c1 = al_at(rr, 4);
            if ((!(al_eq(al_at(rr, 0), sym("ok")))) || req0.is_none()) {
                let tag = al_at(rr, 0);
                if al_eq(tag, sym("too-large")) {
                    tls_write_http_response(c1, acr_http_text(431, "Request Header Fields Too Large"), None, None)
                } else if al_eq(tag, sym("body-too-large")) {
                    tls_write_http_response(c1, acr_http_text(413, "Content Too Large"), None, None)
                } else if al_eq(tag, sym("bad-request")) {
                    tls_write_http_response(c1, acr_http_text(400, "Bad Request"), None, None)
                } else {
                    c1
                }
            } else {
                let req1 = (if (0 == 1) { sym("req") } else { req0 });
                let next_buf = al_at(rr, 3);
                let ka = (if al_truthy(req1.get(sym(":keep-alive"))) { (rem_reqs > 1) } else { None });
                let req2 = if al_eq(req1.get(sym(":keep-alive")), ka) {
                    req1
                } else {
                    map_put(req1, sym(":keep-alive"), ka)
                };
                let req = map_put(map_put(req2, sym(":tls-reaper"), reaper), sym(":tls-owner"), self_());
                let head_p = (req.get(sym(":method")) == "HEAD");
                let resp = (if (0 == 1) { sym("resp") } else { handler(req) });
                let taken = tls_drain_taken(None);
                if (mapp(resp) && al_truthy(resp.get(sym(":streamed")))) {
                    let c2 = (if resp.contains_key(sym(":tls-conn")) { resp.get(sym(":tls-conn")) } else { None });
                    if (al_truthy(ka) && al_truthy(resp.get(sym(":keep-alive"))) && (!c2.is_none())) {
                        if ((!taken.is_none()) &&
                            (!(resp.contains_key(sym(":tls-reaped")) && al_truthy(resp.get(sym(":tls-reaped")))))) {
                            tls_writer_reap(taken);
                        }
                        https_conn_serve_loop(c2, next_buf, handler, cfg, al_wrap((rem_reqs - 1)), reaper)
                    } else if (!c2.is_none()) {
                        c2
                    } else {
                        if (!taken.is_none()) {
                            send(taken, acr_http::TlsStreamCmd::TlsStreamCancel);
                        }
                        None
                    }
                } else if (!taken.is_none()) {
                    send(taken, acr_http::TlsStreamCmd::TlsStreamCancel);
                    None
                } else if mapp(resp) {
                    let ka2 = if al_truthy(ka) {
                        (
                            (!al_truthy(status_interim_p(resp.get(sym(":status"))))) &&
                            (!al_truthy(resp_closes_conn_p(resp)))
                        )
                    } else {
                        None
                    };
                    let c2 = tls_write_http_response(c1, resp, ka2, head_p);
                    if c2.is_none() {
                        None
                    } else if al_truthy(ka2) {
                        https_conn_serve_loop(c2, next_buf, handler, cfg, al_wrap((rem_reqs - 1)), reaper)
                    } else {
                        c2
                    }
                } else {
                    tls_write_http_response(c1, acr_http_text(500, "Invalid Handler Response"), None, None)
                }
            }
        }
    }

    /// Per-connection green actor for HTTPS: runs the TLS 1.3 handshake on the raw socket the reaper
    /// already tracks (so one slow or idle client blocks only itself, never the accept loop), then serves
    /// keep-alive requests, sends close_notify, and notifies the reaper.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn https_conn_actor<V, W>(cfd: i64, cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, reaper: Pid<HttpsReaperMsg>) -> Symbol {
        let conn = tls::acr_tls_accept_fd(cfd, cert_der, priv_seed, cfg.get(sym(":handshake-timeout-ms")));
        if conn.is_none() {
            net::acr_tcp_close(cfd);
            send(reaper, cons(sym("closed"), cons(self_(), None)));
            sym("bad-handshake")
        } else {
            let final_conn = https_conn_serve_loop(conn, "", handler, cfg, cfg.get(sym(":max-keep-alive-requests")), reaper);
            if (!final_conn.is_none()) {
                tls::acr_tls_close(final_conn);
            } else {
                net::acr_tcp_close(cfd);
            }
            send(reaper, cons(sym("closed"), cons(self_(), None)));
            sym("ok")
        }
    }

    /// Wait for 'down from every killed HTTPS connection actor (or deadline), closing any late accepted sockets.
    // local
    // !caps: (!io !actors)
    fn https_reaper_await_downs(active: HashMap<Pid<HttpsTracked>, i64>, deadline_ns: i64) -> bool {
        if (active.len() == 0) {
            true
        } else {
            let rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000);
            if (rem_ms <= 0) {
                None
            } else {
                let got = recv_timeout(rem_ms);
                if got.is_none() {
                    None
                } else {
                    let msg = tail(got);
                    if (pairp(msg) && al_eq(head(msg), sym("down"))) {
                        let cpid = nth(1, msg);
                        https_reaper_await_downs(if (al_truthy(pidp(cpid)) && active.contains_key(cpid)) {
                            map_del(active, cpid)
                        } else {
                            active
                        }, deadline_ns)
                    } else if (pairp(msg) && al_eq(head(msg), sym("accept-fd"))) {
                        net::acr_tcp_close(nth(1, msg));
                        https_reaper_await_downs(active, deadline_ns)
                    } else {
                        https_reaper_await_downs(active, deadline_ns)
                    }
                }
            }
        }
    }

    /// Connection spawner & crash-cleanup reaper for HTTPS connections.
    /// Tracks only raw TCP fds (never stale TLSConnection seq state) so crash/stop cleanup cannot reuse an AEAD nonce.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn https_reaper_loop<V, W>(cert_der: String, priv_seed: String, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cfg: HashMap<Symbol, i64>, reaper_self: Pid<HttpsReaperMsg>, active: HashMap<Pid<HttpsTracked>, i64>) -> Symbol {
        let msg = recv();
        if (pairp(msg) && al_eq(head(msg), sym("accept-fd"))) {
            let cfd = nth(1, msg);
            let cpid = spawn(
                (|| {
                    https_conn_actor(cfd, cert_der, priv_seed, handler, cfg, reaper_self)
                }),
                None
            );
            monitor(cpid);
            https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, map_put(active, cpid, cfd))
        } else if (pairp(msg) && al_eq(head(msg), sym("track-writer"))) {
            let wpid = nth(1, msg);
            monitor(wpid);
            https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, map_put(active, wpid, -1))
        } else if (pairp(msg) && al_eq(head(msg), sym("closed"))) {
            let cpid = nth(1, msg);
            let next_active = (if active.contains_key(cpid) { map_del(active, cpid) } else { active });
            https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, next_active)
        } else if (pairp(msg) && al_eq(head(msg), sym("down"))) {
            let cpid = nth(1, msg);
            let reason = nth(2, msg);
            if active.contains_key(cpid) {
                let cfd = active.get(cpid);
                if ((!(al_eq(reason, sym("normal")))) && (cfd >= 0)) {
                    net::acr_tcp_close(cfd);
                }
                https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, map_del(active, cpid))
            } else {
                https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, active)
            }
        } else if (pairp(msg) && al_eq(head(msg), sym("drain"))) {
            let next_active = reaper_drain(active, nth(1, msg), None, (sys_time_ns() + 3000000000), None);
            send(nth(2, msg), vec![sym("reaper-drained"), reaper_self]);
            https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, next_active)
        } else if (pairp(msg) && al_eq(head(msg), sym("stop"))) {
            reaper_kill_all(active, map_keys(active));
            https_reaper_await_downs(active, (sys_time_ns() + 2000000000));
            send(nth(1, msg), vec![sym("reaper-stopped"), reaper_self]);
            sym("stopped")
        } else {
            https_reaper_loop(cert_der, priv_seed, handler, cfg, reaper_self, active)
        }
    }

    /// Supervised TCP accept loop handing each accepted socket to the HTTPS reaper. Only the raw accept
    /// happens here: the TLS handshake runs in the per-connection actor, so an idle or stalled client
    /// cannot hold up every other connection for the handshake timeout. Drains like accept-loop-actor.
    // local
    // !caps: (!io !actors)
    fn https_accept_loop_actor(lfd: i64, reaper: Pid<HttpsReaperMsg>, poll_ms: i64) -> Symbol {
        let cfd = net::acr_tcp_accept_opt(lfd, poll_ms);
        if (!cfd.is_none()) {
            send(reaper, cons(sym("accept-fd"), cons(cfd, None)));
            https_accept_loop_actor(lfd, reaper, poll_ms)
        } else if al_truthy(listener_closed_p(lfd)) {
            send(reaper, cons(sym("drained"), cons(self_(), None)));
            acceptor_park()
        } else {
            https_accept_loop_actor(lfd, reaper, poll_ms)
        }
    }

    /// Binds, supervises and wires the server actors for acr-https-serve-opts, returning handle map or nil.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn https_start_impl<U, V, W, X>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cert_der: String, priv_seed: String, opts: Option<HashMap<Symbol, U>>) -> Option<HashMap<Symbol, X>> {
        let lp = net::acr_tcp_listen_opt(port);
        if lp.is_none() {
            None
        } else {
            let lfd = head(lp);
            let bound_port = tail(lp);
            let rd_tmo = opt_i64(opts, sym(":read-timeout-ms"), 15000);
            let cfg = HashMap::from([
                (sym(":read-timeout-ms"), rd_tmo),
                (sym(":write-timeout-ms"), opt_i64(opts, sym(":write-timeout-ms"), 15000)),
                (sym(":max-header-bytes"), opt_i64(opts, sym(":max-header-bytes"), 65536)),
                (sym(":max-body-bytes"), opt_i64(opts, sym(":max-body-bytes"), 16777216)),
                (sym(":max-keep-alive-requests"), opt_i64(opts, sym(":max-keep-alive-requests"), 1000)),
                (sym(":handshake-timeout-ms"), opt_i64(opts, sym(":handshake-timeout-ms"), rd_tmo))
            ]);
            let poll_ms = opt_i64(opts, sym(":accept-poll-ms"), 200);
            let reaper = spawn(
                (|| {
                    https_reaper_loop(cert_der, priv_seed, handler, cfg, self_(), HashMap::new())
                }),
                None
            );
            let specs = vec![
                sup::acr_child_spec(
                    sym("https-listener"),
                    (|| {
                        https_accept_loop_actor(lfd, reaper, poll_ms)
                    })
                )
            ];
            let sup_pid = sup::start_supervisor_typed_opts(sym("one-for-one"), specs, 100, 60);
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
                (sym(":reaper"), reaper),
                (sym(":acceptors"), 1)
            ]))
        }
    }

    /// Starts a supervised green-actor HTTPS (TLS 1.3) server on port with handler, Ed25519 cert/seed, and opts.
    /// Returned server handle works with acr-http-port and acr-http-stop.
    // !caps: (!io !fs-ro !actors !e)
    pub fn acr_https_serve_opts<U, V, W, R>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cert_der: String, priv_seed: String, opts: Option<HashMap<Symbol, U>>) -> R {
        let srv = if (0 == 1) {
            sym("server")
        } else {
            https_start_impl(port, handler, cert_der, priv_seed, opts)
        };
        srv
    }

    /// Starts a supervised green-actor HTTPS (TLS 1.3) server on port with default options.
    // !caps: (!io !fs-ro !actors !e)
    pub fn acr_https_serve<V, W, R>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, cert_der: String, priv_seed: String) -> R {
        acr_https_serve_opts(port, handler, cert_der, priv_seed, HashMap::new())
    }

    /// Starts a supervised HTTPS server dispatching routes via acr-http-router with custom options.
    // !caps: (!io !fs-ro !actors !dyn)
    pub fn acr_https_serve_routes_opts<E, U, R>(port: i64, routes: Vec<E>, cert_der: String, priv_seed: String, opts: Option<HashMap<Symbol, U>>) -> R {
        acr_https_serve_opts(port, acr_http_router(routes), cert_der, priv_seed, opts)
    }

    /// Starts a supervised HTTPS server dispatching routes via acr-http-router with default options.
    // !caps: (!io !fs-ro !actors !dyn)
    pub fn acr_https_serve_routes<E, R>(port: i64, routes: Vec<E>, cert_der: String, priv_seed: String) -> R {
        acr_https_serve_opts(port, acr_http_router(routes), cert_der, priv_seed, HashMap::new())
    }

    /// Formats a validated HTTP/1.1 request wire message with sanitized headers, Host, Connection, and Content-Length.
    /// Suppresses Content-Length when Transfer-Encoding is already supplied.
    // local
    fn format_http_request_wire<K, U>(host: String, port: i64, method: String, req_path: String, headers: Option<HashMap<K, U>>, body: String, keep_alive: bool) -> String {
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
        let h3 = if al_truthy(has_conn) {
            h2
        } else {
            cons(
                (if al_truthy(keep_alive) { "Connection: keep-alive\r\n" } else { "Connection: close\r\n" }),
                h2
            )
        };
        let h4 = if (al_truthy(has_cl) ||
                al_truthy(has_te) ||
                ((req_body.len() == 0) && ((method == "GET") || (method == "HEAD")))) {
            h3
        } else {
            cons(concat("Content-Length: ", req_body.len().to_string(), "\r\n"), h3)
        };
        let parts = (if (req_body.len() > 0) { cons(req_body, cons("\r\n", h4)) } else { cons("\r\n", h4) });
        bytes_concat(reverse(parts))
    }

    /// Reads and parses an HTTP/1.1 response from connected socket fd, skipping bounded 1xx interim
    /// responses (other than 101 Switching Protocols) per RFC 9110/9112 before parsing the final response.
    // local
    // !caps: !io
    fn read_http_response_loop<V>(fd: i64, buf: String, method: String, timeout_ms: i64, rem_1xx: i64) -> (Option<HashMap<Symbol, V>>, bool) {
        let hr = read_header_block(fd, buf, 65536, timeout_ms, 0);
        if (!(al_eq(al_at(hr, 0), sym("ok")))) {
            cons(None, None)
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
                cons(None, None)
            } else {
                let version = al_at(sl, 1);
                let status = al_at(sl, 2);
                let reason = al_at(sl, 3);
                let headers0 = parse_headers_loop(hdr_block, hdr_start, hblen, HashMap::new(), HashMap::new(), 0, None);
                let headers = (if headers0.is_none() { HashMap::new() } else { headers0 });
                let has_te = headers.contains_key("transfer-encoding");
                let te = (if al_truthy(has_te) { headers.get("transfer-encoding") } else { "" });
                let has_cl = headers.contains_key("content-length");
                let is_interim = ((status >= 100) && ((status < 200) && (!(status == 101))));
                let upgrade = ((status == 101) || ((method == "CONNECT") && ((status >= 200) && (status < 300))));
                let no_body = if al_truthy(upgrade) {
                    upgrade
                } else {
                    ((method == "HEAD") || ((status == 204) || (status == 304)))
                };
                if al_truthy(is_interim) {
                    if (rem_1xx <= 0) {
                        cons(None, None)
                    } else {
                        read_http_response_loop(fd, rest0, method, timeout_ms, al_wrap((rem_1xx - 1)))
                    }
                } else if headers0.is_none() {
                    cons(None, None)
                } else if al_truthy(no_body) {
                    cons(
                        hrec(HashMap::from([
                            (sym(":status"), status),
                            (sym(":reason"), reason),
                            (sym(":version"), version),
                            (sym(":headers"), headers),
                            (sym(":body"), "")
                        ])),
                        None
                    )
                } else if (al_truthy(has_te) && al_truthy(has_cl)) {
                    cons(None, None)
                } else {
                    let cl = (if al_truthy(has_cl) { parse_nonneg_int(headers.get("content-length")) } else { -1 });
                    let br = (if al_truthy(has_te) { if (ascii_lower(trim_ows(te)) == "chunked") {
                        read_chunked_loop(fd, rest0, 16777216, timeout_ms, 0, None)
                    } else {
                        vec![sym("err"), "unsupported transfer encoding", ""]
                    } } else { (if al_truthy(has_cl) { if ((cl >= 0) && (cl <= 16777216)) {
                        read_exact_body(fd, rest0, cl, timeout_ms)
                    } else {
                        vec![sym("err"), "invalid content length", ""]
                    } } else { (if (rest0.len() > 0) { read_until_eof_loop(fd, 16777216, timeout_ms, rest0.len(), vec![rest0]) } else { read_until_eof_loop(fd, 16777216, timeout_ms, 0, None) }) }) });
                    if (!(al_eq(al_at(br, 0), sym("ok")))) {
                        cons(None, None)
                    } else {
                        cons(
                            hrec(HashMap::from([
                                (sym(":status"), status),
                                (sym(":reason"), reason),
                                (sym(":version"), version),
                                (sym(":headers"), headers),
                                (sym(":body"), al_at(br, 1))
                            ])),
                            if al_truthy((if al_truthy(has_te) { has_te } else { has_cl })) {
                                if ((al_at(br, 2)).len() == 0) {
                                    if (!(al_truthy(has_te) && (version == "HTTP/1.0"))) {
                                        should_keep_alive_p(version, headers)
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        )
                    }
                }
            }
        }
    }

    /// Reads and parses an HTTP/1.1 response from connected socket fd, returning response map or nil.
    // local
    // !caps: !io
    fn read_http_response<V>(fd: i64, method: String, timeout_ms: i64) -> Option<HashMap<Symbol, V>> {
        head(read_http_response_loop(fd, "", method, timeout_ms, 16))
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
            let wire = format_http_request_wire(host, port, method, req_path, headers, body, None);
            let nw = net::acr_tcp_write_opt(fd, wire, timeout_ms);
            if (nw.is_none() || (!(nw == wire.len()))) {
                net::acr_tcp_close(fd);
                None
            } else {
                let resp = read_http_response(fd, method, timeout_ms);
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

    /// Reads and parses an HTTP/1.1 response over TLS 1.3, skipping bounded 1xx interim responses
    /// (other than 101 Switching Protocols) per RFC 9110/9112. Returns #('ok resp-map next-buf conn1)
    /// or #('err nil "" conn1).
    // local
    // !caps: !io
    fn tls_read_http_response_loop<V>(conn: tls::Tlsconnection, buf: String, method: String, timeout_ms: i64, rem_1xx: i64) -> (Symbol, Option<HashMap<Symbol, V>>, String, tls::Tlsconnection) {
        match tls_read_header_block(conn, buf, 65536, timeout_ms, 0) {
            acr_http::TlsHdrRes::TlsHdrErr(c1, _, _) => {
                vec![sym("err"), None, "", c1]
            }
            acr_http::TlsHdrRes::TlsHdrOk(c1, hdr_block, rest0) => {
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
                    vec![sym("err"), None, "", c1]
                } else {
                    let version = al_at(sl, 1);
                    let status = al_at(sl, 2);
                    let reason = al_at(sl, 3);
                    let headers0 = parse_headers_loop(hdr_block, hdr_start, hblen, HashMap::new(), HashMap::new(), 0, None);
                    let headers = (if headers0.is_none() { HashMap::new() } else { headers0 });
                    let has_te = headers.contains_key("transfer-encoding");
                    let te = (if al_truthy(has_te) { headers.get("transfer-encoding") } else { "" });
                    let has_cl = headers.contains_key("content-length");
                    let is_interim = ((status >= 100) && ((status < 200) && (!(status == 101))));
                    let no_body = ((method == "HEAD") || ((status == 101) || ((status == 204) || (status == 304))));
                    if al_truthy(is_interim) {
                        if (rem_1xx <= 0) {
                            vec![sym("err"), None, "", c1]
                        } else {
                            tls_read_http_response_loop(c1, rest0, method, timeout_ms, al_wrap((rem_1xx - 1)))
                        }
                    } else if al_truthy(no_body) {
                        vec![
                            sym("ok"),
                            hrec(HashMap::from([
                                (sym(":status"), status),
                                (sym(":reason"), reason),
                                (sym(":version"), version),
                                (sym(":headers"), headers),
                                (sym(":body"), "")
                            ])),
                            rest0,
                            c1
                        ]
                    } else if (al_truthy(has_te) && al_truthy(has_cl)) {
                        vec![sym("err"), None, "", c1]
                    } else if al_truthy(has_te) {
                        if (!(ascii_lower(trim_ows(te)) == "chunked")) {
                            vec![sym("err"), None, "", c1]
                        } else {
                            match tls_read_chunked_loop(c1, rest0, 16777216, timeout_ms, 0, None) {
                                acr_http::TlsBufRes::TlsBufErr(c2, _) => {
                                    vec![sym("err"), None, "", c2]
                                }
                                acr_http::TlsBufRes::TlsBufTooLarge(c2, _) => {
                                    vec![sym("err"), None, "", c2]
                                }
                                acr_http::TlsBufRes::TlsBufOk(c2, body, rest1) => {
                                    vec![
                                        sym("ok"),
                                        hrec(HashMap::from([
                                            (sym(":status"), status),
                                            (sym(":reason"), reason),
                                            (sym(":version"), version),
                                            (sym(":headers"), headers),
                                            (sym(":body"), body)
                                        ])),
                                        rest1,
                                        c2
                                    ]
                                }
                            }
                        }
                    } else if al_truthy(has_cl) {
                        let cl = parse_nonneg_int(headers.get("content-length"));
                        if ((cl < 0) || (cl > 16777216)) {
                            vec![sym("err"), None, "", c1]
                        } else {
                            match tls_read_exact_body(c1, rest0, cl, timeout_ms) {
                                acr_http::TlsBufRes::TlsBufErr(c2, _) => {
                                    vec![sym("err"), None, "", c2]
                                }
                                acr_http::TlsBufRes::TlsBufTooLarge(c2, _) => {
                                    vec![sym("err"), None, "", c2]
                                }
                                acr_http::TlsBufRes::TlsBufOk(c2, body, rest1) => {
                                    vec![
                                        sym("ok"),
                                        hrec(HashMap::from([
                                            (sym(":status"), status),
                                            (sym(":reason"), reason),
                                            (sym(":version"), version),
                                            (sym(":headers"), headers),
                                            (sym(":body"), body)
                                        ])),
                                        rest1,
                                        c2
                                    ]
                                }
                            }
                        }
                    } else {
                        let br = if (rest0.len() > 0) {
                            tls_read_until_eof_loop(c1, 16777216, timeout_ms, rest0.len(), vec![rest0])
                        } else {
                            tls_read_until_eof_loop(c1, 16777216, timeout_ms, 0, None)
                        };
                        match br {
                            acr_http::TlsBufRes::TlsBufErr(c2, _) => {
                                vec![sym("err"), None, "", c2]
                            }
                            acr_http::TlsBufRes::TlsBufTooLarge(c2, _) => {
                                vec![sym("err"), None, "", c2]
                            }
                            acr_http::TlsBufRes::TlsBufOk(c2, body, rest1) => {
                                vec![
                                    sym("ok"),
                                    hrec(HashMap::from([
                                        (sym(":status"), status),
                                        (sym(":reason"), reason),
                                        (sym(":version"), version),
                                        (sym(":headers"), headers),
                                        (sym(":body"), body)
                                    ])),
                                    rest1,
                                    c2
                                ]
                            }
                        }
                    }
                }
            }
        }
    }

    /// Internal implementation of acr-https-fetch-pinned returning (? (map sym v)).
    // local
    // !caps: (!io !fs-ro)
    fn https_fetch_pinned_impl<K, U, V>(host: String, port: i64, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, expected_pub: String, timeout_ms: i64) -> Option<HashMap<Symbol, V>> {
        let req_path = (if (stringp(path) && (path.len() > 0)) { path } else { "/" });
        if (!(stringp(method) &&
            al_truthy(token_range_p(method, 0, method.len())) &&
            al_truthy(wire_atom_p(req_path)) &&
            al_truthy(wire_atom_p(host)) &&
            (expected_pub.len() == 32))) {
            None
        } else {
            let conn = tls::acr_tls_connect_pinned(host, port, expected_pub, timeout_ms);
            if conn.is_none() {
                None
            } else {
                let wire = format_http_request_wire(host, port, method, req_path, headers, body, None);
                let c2 = tls::acr_tls_write(conn, wire);
                if c2.is_none() {
                    None
                } else {
                    let rr = tls_read_http_response_loop(c2, "", method, timeout_ms, 16);
                    tls::acr_tls_close(al_at(rr, 3));
                    if al_eq(al_at(rr, 0), sym("ok")) {
                        al_at(rr, 1)
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Performs a one-shot pinned HTTPS/1.1 request returning the full HTTP response map or nil.
    /// Pins server identity to the 32-byte Ed25519 public key expected-pub and validates request inputs.
    // !caps: (!io !fs-ro)
    pub fn acr_https_fetch_pinned<K, U, R>(host: String, port: i64, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, expected_pub: String, timeout_ms: i64) -> R {
        let resp = if (0 == 1) {
            sym("resp")
        } else {
            https_fetch_pinned_impl(host, port, method, path, headers, body, expected_pub, timeout_ms)
        };
        resp
    }

    /// Opens a persistent pinned TLS 1.3 HTTPS keep-alive session to host:port.
    // !caps: (!io !fs-ro)
    pub fn acr_https_connect_pinned(host: String, port: i64, expected_pub: String, timeout_ms: i64) -> Option<HttpsSession> {
        if (!(al_truthy(wire_atom_p(host)) && (expected_pub.len() == 32))) {
            None
        } else {
            let conn = tls::acr_tls_connect_pinned(host, port, expected_pub, timeout_ms);
            if conn.is_none() {
                None
            } else {
                make_httpssession(conn, host, port, "")
            }
        }
    }

    /// Internal implementation of acr-https-session-request returning (? (pair HttpsSession (map sym v))).
    /// Always closes the session TLS connection on invalid inputs or framing/read error before returning nil.
    // local
    // !caps: !io
    fn https_session_request_impl<K, U, V>(sess: HttpsSession, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, timeout_ms: i64) -> Option<(HttpsSession, HashMap<Symbol, V>)> {
        let req_path = (if (stringp(path) && (path.len() > 0)) { path } else { "/" });
        if (!(stringp(method) &&
            al_truthy(token_range_p(method, 0, method.len())) &&
            al_truthy(wire_atom_p(req_path)))) {
            tls::acr_tls_close(httpssession_conn(sess));
            None
        } else {
            let conn = httpssession_conn(sess);
            let host = httpssession_host(sess);
            let port = httpssession_port(sess);
            let buf = httpssession_buf(sess);
            let wire = format_http_request_wire(host, port, method, req_path, headers, body, true);
            let c2 = tls::acr_tls_write(conn, wire);
            if c2.is_none() {
                None
            } else {
                let rr = tls_read_http_response_loop(c2, buf, method, timeout_ms, 16);
                let resp = al_at(rr, 1);
                if (al_eq(al_at(rr, 0), sym("ok")) && (!resp.is_none())) {
                    cons(make_httpssession(al_at(rr, 3), host, port, al_at(rr, 2)), resp)
                } else {
                    tls::acr_tls_close(al_at(rr, 3));
                    None
                }
            }
        }
    }

    /// Sends one HTTP/1.1 keep-alive request on an open pinned HttpsSession.
    /// Returns (cons updated-session response-map) on success, or nil on error (closing the session socket).
    // !caps: !io
    pub fn acr_https_session_request<K, U, R>(sess: HttpsSession, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, timeout_ms: i64) -> R {
        let res = if (0 == 1) {
            sym("res")
        } else {
            https_session_request_impl(sess, method, path, headers, body, timeout_ms)
        };
        res
    }

    /// Cleanly closes a persistent pinned HttpsSession with authenticated TLS 1.3 close_notify.
    // !caps: !io
    pub fn acr_https_session_close(sess: HttpsSession) -> bool {
        tls::acr_tls_close(httpssession_conn(sess))
    }

    /// Starts a supervised HTTP/1.1 server with 1..16 listeners on the same bind address.
    // !caps: (!io !actors !e)
    pub fn acr_http_serve_multi<U, V, W, R>(port: i64, handler: impl Fn(HashMap<Symbol, V>) -> HashMap<Symbol, W>, n_acceptors: i64, opts: Option<HashMap<Symbol, U>>) -> R {
        let srv = if (0 == 1) {
            sym("server")
        } else {
            http_start_impl(port, handler, opts, (if (n_acceptors < 1) { 1 } else { (if (n_acceptors > 16) { 16 } else { n_acceptors }) }), true)
        };
        srv
    }

    /// Each origin has a bounded list of truly idle sockets with monotonic expiries.
    pub type HttpPoolIdle = HashMap<String, Vec<(i64, i64)>>;

    /// Closes expired entries without probing TCP or waiting for network activity.
    // local
    // !caps: !io
    fn pool_expire_entries(entries: Vec<(i64, i64)>, now: i64, stop: bool) -> Vec<(i64, i64)> {
        if entries.is_none() {
            None
        } else if (al_truthy(stop) || (tail(head(entries)) <= now)) {
            net::acr_tcp_close(head(head(entries)));
            pool_expire_entries(tail(entries), now, stop)
        } else {
            cons(head(entries), pool_expire_entries(tail(entries), now, stop))
        }
    }

    /// Unclaimed checkouts are retained until reconciliation, release, or sweep expiry.
    /// Each pending entry stores #(fd deadline claim-nonce) keyed by caller PID.
    pub type HttpPoolPending = HashMap<Pid<HttpPoolReply>, (i64, i64, i64)>;

    /// Sweeps unclaimed checkouts 30 s after their deadline so queued claims have time to land.
    /// Checkout reconciliation, explicit release and graceful stop still close immediately.
    // local
    // !caps: !io
    fn pool_expire_pending(pending: HttpPoolPending, keys: Vec<Pid<HttpPoolReply>>, now: i64, stop: bool) -> HttpPoolPending {
        if keys.is_none() {
            pending
        } else {
            let entry = pending.get(head(keys));
            if (al_truthy(stop) || (al_wrap((al_at(entry, 1) + 30000000000)) <= now)) {
                net::acr_tcp_close(al_at(entry, 0));
                pool_expire_pending(map_del(pending, head(keys)), tail(keys), now, stop)
            } else {
                pool_expire_pending(pending, tail(keys), now, stop)
            }
        }
    }

    /// Counts sockets rather than origins for the public idle statistic.
    // local
    fn pool_idle_count(idle: HttpPoolIdle, keys: Vec<String>) -> i64 {
        if keys.is_none() {
            0
        } else {
            al_wrap((idle.get(head(keys)).len() + pool_idle_count(idle, tail(keys))))
        }
    }

    /// Releases expired sockets during a sweep, or all sockets on graceful stop.
    // local
    // !caps: !io
    fn pool_expire_idle(idle: HttpPoolIdle, keys: Vec<String>, now_ns: i64, stop: bool) -> HttpPoolIdle {
        if keys.is_none() {
            idle
        } else {
            let key = head(keys);
            let entries = pool_expire_entries(idle.get(key), now_ns, stop);
            pool_expire_idle((if entries.is_none() { map_del(idle, key) } else { map_put(idle, key, entries) }), tail(keys), now_ns, stop)
        }
    }

    /// Reports write completion separately so stale-cache failures are not counted as hits.
    // local
    // !caps: !io
    fn pool_exchange(fd: i64, wire: String, method: String, timeout_ms: i64) -> (Option<HashMap<Symbol, HttpResponseValue>>, bool, bool) {
        let nw = net::acr_tcp_write_opt(fd, wire, timeout_ms);
        if ((!nw.is_none()) && (nw == wire.len())) {
            let result = if (0 == 1) {
                sym("response")
            } else {
                read_http_response_loop(fd, "", method, timeout_ms, 16)
            };
            vec![head(result), tail(result), true]
        } else {
            vec![None, None, None]
        }
    }

    /// Pops the first non-expired idle socket for an origin, closing any expired entries found.
    // local
    // !caps: !io
    fn pool_pop_live(entries: Vec<(i64, i64)>, now: i64) -> (Option<i64>, Vec<(i64, i64)>) {
        if entries.is_none() {
            cons(None, None)
        } else if (tail(head(entries)) <= now) {
            net::acr_tcp_close(head(head(entries)));
            pool_pop_live(tail(entries), now)
        } else {
            cons(head(head(entries)), tail(entries))
        }
    }

    /// Only manages idle ownership and statistics; no connect/read/write can stall other callers.
    /// Full map sweeps run on idle timeout, every 64 messages, or on stats/stop; checkout and
    /// full-origin checkin still enforce exact per-entry expiry and pending reconciliation immediately.
    // local
    // !caps: (!io !actors)
    fn pool_actor_loop(limit: i64, idle_ns: i64, old_idle: HttpPoolIdle, old_pending: HttpPoolPending, hits: i64, misses: i64, sweep_cnt: i64, seq: i64) -> Symbol {
        let got = recv_timeout(1000);
        let now = net::acr_monotonic_ns();
        let sweep_due = (got.is_none() || (sweep_cnt >= 63));
        let next_sweep = (if al_truthy(sweep_due) { 0 } else { al_wrap((sweep_cnt + 1)) });
        let idle = if (al_truthy(sweep_due) && (old_idle.len() > 0)) {
            pool_expire_idle(old_idle, map_keys(old_idle), now, None)
        } else {
            old_idle
        };
        let pending = if (al_truthy(sweep_due) && (old_pending.len() > 0)) {
            pool_expire_pending(old_pending, map_keys(old_pending), now, None)
        } else {
            old_pending
        };
        match (if got.is_none() { None } else { tail(got) }) {
            acr_http::HttpPoolCmd::HttpPoolCheckout(reply_to, nonce, key, deadline) => {
                let entries = al_map_get_or(idle, key, None);
                let popped = if (entries.is_none() || (now >= deadline)) {
                    cons(None, entries)
                } else {
                    pool_pop_live(entries, now)
                };
                let cached = head(popped);
                let rem_entries = tail(popped);
                let rest = (if entries.is_none() { idle } else { (if rem_entries.is_none() { map_del(idle, key) } else { (if (cached.is_none() && (now >= deadline)) { idle } else { map_put(idle, key, rem_entries) }) }) });
                let prev_pend = al_map_get_or(pending, reply_to, None);
                let pending1 = if prev_pend.is_none() {
                    pending
                } else {
                    {
                        net::acr_tcp_close(al_at(prev_pend, 0));
                        map_del(pending, reply_to)
                    }
                };
                let next_seq = (if cached.is_none() { seq } else { al_wrap((seq + 1)) });
                let next_pending = if cached.is_none() {
                    pending1
                } else {
                    map_put(pending1, reply_to, vec![cached, deadline, next_seq])
                };
                send(
                    reply_to,
                    acr_http::HttpPoolReply::HttpPoolSocket(
                        self_(),
                        nonce,
                        (if cached.is_none() { 0 } else { next_seq }),
                        cached
                    )
                );
                pool_actor_loop(limit, idle_ns, rest, next_pending, hits, misses, next_sweep, next_seq)
            }
            acr_http::HttpPoolCmd::HttpPoolClaim(reply_to, claim_nonce) => {
                let cur = al_map_get_or(pending, reply_to, None);
                pool_actor_loop(limit, idle_ns, idle, if ((!cur.is_none()) && (al_at(cur, 2) == claim_nonce)) {
                    map_del(pending, reply_to)
                } else {
                    pending
                }, hits, misses, next_sweep, seq)
            }
            acr_http::HttpPoolCmd::HttpPoolRelease(reply_to, claim_nonce) => {
                let cur = al_map_get_or(pending, reply_to, None);
                if ((!cur.is_none()) && (al_at(cur, 2) == claim_nonce)) {
                    net::acr_tcp_close(al_at(cur, 0));
                    pool_actor_loop(limit, idle_ns, idle, map_del(pending, reply_to), hits, misses, next_sweep, seq)
                } else {
                    pool_actor_loop(limit, idle_ns, idle, pending, hits, misses, next_sweep, seq)
                }
            }
            acr_http::HttpPoolCmd::HttpPoolCheckin(reply_to, nonce, key, fd, hit, miss) => {
                let entries = al_map_get_or(idle, key, None);
                let live = if ((!fd.is_none()) && (idle_ns > 0) && (entries.len() >= limit)) {
                    pool_expire_entries(entries, now, None)
                } else {
                    entries
                };
                let retain = ((!fd.is_none()) && ((idle_ns > 0) && (live.len() < limit)));
                let next_idle = (if al_truthy(retain) { map_put(idle, key, cons(cons(fd, al_wrap((now + idle_ns))), live)) } else { (if ((!entries.is_none()) && live.is_none()) { map_del(idle, key) } else { (if ((!entries.is_none()) && (live.len() < entries.len())) { map_put(idle, key, live) } else { idle }) }) });
                if ((!fd.is_none()) && (!al_truthy(retain))) {
                    net::acr_tcp_close(fd);
                }
                send(reply_to, acr_http::HttpPoolReply::HttpPoolReturned(self_(), nonce));
                pool_actor_loop(limit, idle_ns, next_idle, pending, (if al_truthy(hit) { al_wrap((hits + 1)) } else { hits }), (if al_truthy(miss) { al_wrap((misses + 1)) } else { misses }), next_sweep, seq)
            }
            acr_http::HttpPoolCmd::HttpPoolStats(reply_to, nonce) => {
                let s_idle = if ((!al_truthy(sweep_due)) && (idle.len() > 0)) {
                    pool_expire_idle(idle, map_keys(idle), now, None)
                } else {
                    idle
                };
                let s_pending = if ((!al_truthy(sweep_due)) && (pending.len() > 0)) {
                    pool_expire_pending(pending, map_keys(pending), now, None)
                } else {
                    pending
                };
                send(
                    reply_to,
                    acr_http::HttpPoolReply::HttpPoolCounts(
                        self_(),
                        nonce,
                        HashMap::from([
                            (sym("hits"), hits),
                            (sym("misses"), misses),
                            (sym("idle"), pool_idle_count(s_idle, map_keys(s_idle)))
                        ])
                    )
                );
                pool_actor_loop(limit, idle_ns, s_idle, s_pending, hits, misses, 0, seq)
            }
            acr_http::HttpPoolCmd::HttpPoolStop(reply_to, nonce) => {
                pool_expire_idle(idle, map_keys(idle), now, true);
                pool_expire_pending(pending, map_keys(pending), now, true);
                send(reply_to, acr_http::HttpPoolReply::HttpPoolStopped(self_(), nonce));
                sym("stopped")
            }
            _ => {
                pool_actor_loop(limit, idle_ns, idle, pending, hits, misses, next_sweep, seq)
            }
        }
    }

    /// Rejects caller-controlled framing and connection headers, including case aliases and lists.
    // local
    fn pool_headers_safe_p<K, U>(headers: HashMap<K, U>, keys: Vec<K>) -> bool {
        if keys.is_none() {
            true
        } else {
            let name = ascii_lower(trim_ows(head(keys).to_string()));
            if (!((name == "transfer-encoding") || (name == "content-length") || (name == "connection"))) {
                pool_headers_safe_p(headers, tail(keys))
            } else {
                None
            }
        }
    }

    /// Runs caller-owned I/O and retries a failed cached exchange once, only for GET/HEAD/OPTIONS.
    // local
    // !caps: (!io !actors)
    fn pool_caller_exchange(pool: Pid<HttpPoolCmd>, key: String, cached: Option<i64>, host: String, port: i64, method: String, wire: String, timeout_ms: i64) -> Option<HashMap<Symbol, HttpResponseValue>> {
        let clean = ((!cached.is_none()) && (net::acr_tcp_read_opt(cached, 1, 0)).is_none());
        let fd = if al_truthy(clean) {
            cached
        } else {
            {
                if (!cached.is_none()) {
                    net::acr_tcp_close(cached);
                }
                net::acr_tcp_connect_opt(host, port, timeout_ms)
            }
        };
        let first = if fd.is_none() {
            vec![None, None, None]
        } else {
            pool_exchange(fd, wire, method, timeout_ms)
        };
        let retry = if al_truthy(clean) {
            (
                ((!(al_truthy(al_at(first, 2)))) || (al_at(first, 0)).is_none()) &&
                ((method == "GET") || ((method == "HEAD") || (method == "OPTIONS")))
            )
        } else {
            None
        };
        let fresh = if al_truthy(retry) {
            {
                if (!fd.is_none()) {
                    net::acr_tcp_close(fd);
                }
                net::acr_tcp_connect_opt(host, port, timeout_ms)
            }
        } else {
            fd
        };
        let result = if al_truthy(retry) {
            if fresh.is_none() {
                vec![None, None, None]
            } else {
                pool_exchange(fresh, wire, method, timeout_ms)
            }
        } else {
            first
        };
        let retain = (if (!fresh.is_none()) { al_at(result, 1) } else { None });
        let hit = if al_truthy(clean) {
            (if al_truthy(al_at(first, 2)) { (!(al_at(first, 0)).is_none()) } else { None })
        } else {
            None
        };
        if ((!fresh.is_none()) && (!al_truthy(retain))) {
            net::acr_tcp_close(fresh);
        }
        {
            let nonce = net::acr_monotonic_ns();
            send(
                pool,
                acr_http::HttpPoolCmd::HttpPoolCheckin(
                    self_(),
                    nonce,
                    key,
                    (if al_truthy(retain) { fresh } else { None }),
                    hit,
                    (if (!al_truthy(clean)) { true } else { retry })
                )
            );
            let __xar_msg = recv_timeout(2000); // recv-match
            match __xar_msg {
                None => {
                    if (al_truthy(retain) && (!fresh.is_none())) {
                        net::acr_tcp_close(fresh);
                    }
                    None;
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_http::HttpPoolReply::HttpPoolReturned(from, tag) if ((from == pool) && (tag == nonce)) => {
                            true;
                        }
                        _ => {}
                    }
                }
            }
        }
        al_at(result, 0)
    }

    /// Starts a bounded per-origin idle pool; caller actors perform exchanges concurrently.
    // !caps: (!io !actors)
    pub fn acr_http_pool_start(max_idle_per_host: i64, idle_timeout_ms: i64) -> Pid<HttpPoolCmd> {
        let idle_ms = (if ((max_idle_per_host <= 0) || (idle_timeout_ms < 0)) { 0 } else { (if (idle_timeout_ms > 86400000) { 86400000 } else { idle_timeout_ms }) });
        spawn(
            (|| {
                pool_actor_loop(max_idle_per_host, al_wrap((idle_ms * 1000000)), HashMap::new(), HashMap::new(), 0, 0, 0, 0)
            }),
            None
        )
    }

    /// Validates framing, checks out an idle socket, then performs TCP I/O in the caller.
    // local
    // !caps: (!io !actors)
    fn pool_request_impl<K, U>(pool: Pid<HttpPoolCmd>, host: String, port: i64, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, timeout_ms: i64) -> Option<HashMap<Symbol, HttpResponseValue>> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (!(al_truthy(token_range_p(method, 0, method.len())) &&
            al_truthy(wire_atom_p(req_path)) &&
            al_truthy(wire_atom_p(host)) &&
            (headers.is_none() || al_truthy(pool_headers_safe_p(headers, map_keys(headers)))))) {
            None
        } else {
            let wire = format_http_request_wire(host, port, method, req_path, headers, body, true);
            let nonce = net::acr_monotonic_ns();
            let key = concat(host, ":", port.to_string());
            let io_ms = (if (timeout_ms < 0) { 15000 } else { (if (timeout_ms > 86400000) { 86400000 } else { timeout_ms }) });
            let deadline = al_wrap((nonce + 2000000000));
            send(pool, acr_http::HttpPoolCmd::HttpPoolCheckout(self_(), nonce, key, deadline));
            let __xar_msg = recv_timeout(2000); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_http::HttpPoolReply::HttpPoolSocket(from, tag, claim_nonce, fd) if ((from == pool) && (tag == nonce)) => {
                            if (net::acr_monotonic_ns() >= al_wrap((deadline - 50000000))) {
                                if (!fd.is_none()) {
                                    send(pool, acr_http::HttpPoolCmd::HttpPoolRelease(self_(), claim_nonce));
                                }
                                None
                            } else {
                                if (!fd.is_none()) {
                                    send(pool, acr_http::HttpPoolCmd::HttpPoolClaim(self_(), claim_nonce));
                                }
                                pool_caller_exchange(pool, key, fd, host, port, method, wire, io_ms)
                            }
                        }
                        _ => None
                    }
                }
            }
        }
    }

    /// Returns the response or nil; rejects caller Transfer-Encoding, Content-Length and Connection headers.
    // !caps: (!io !actors)
    pub fn acr_http_pool_request<K, U, R>(pool: Pid<HttpPoolCmd>, host: String, port: i64, method: String, path: String, headers: Option<HashMap<K, U>>, body: String, timeout_ms: i64) -> R {
        let response = if (0 == 1) {
            sym("response")
        } else {
            pool_request_impl(pool, host, port, method, path, headers, body, timeout_ms)
        };
        response
    }

    /// Returns counts of reused, newly opened, and currently cached sockets.
    // !caps: (!io !actors)
    pub fn acr_http_pool_stats(pool: Pid<HttpPoolCmd>) -> HashMap<Symbol, i64> {
        let nonce = sys_time_ns();
        send(pool, acr_http::HttpPoolCmd::HttpPoolStats(self_(), nonce));
        let __xar_msg = recv_timeout(2000); // recv-match
        match __xar_msg {
            None => {
                HashMap::from([(sym("hits"), 0), (sym("misses"), 0), (sym("idle"), 0)])
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_http::HttpPoolReply::HttpPoolCounts(from, tag, counts) if ((from == pool) && (tag == nonce)) => {
                        counts
                    }
                    _ => None
                }
            }
        }
    }

    /// Stops the pool, releasing idle sockets before acknowledging completion.
    // !caps: (!io !actors)
    pub fn acr_http_pool_stop(pool: Pid<HttpPoolCmd>) -> bool {
        let nonce = sys_time_ns();
        send(pool, acr_http::HttpPoolCmd::HttpPoolStop(self_(), nonce));
        let __xar_msg = recv_timeout(2000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_http::HttpPoolReply::HttpPoolStopped(from, tag) if ((from == pool) && (tag == nonce)) => {
                        true
                    }
                    _ => None
                }
            }
        }
    }

}

