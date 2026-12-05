// [Alien pure view (rust) | 151 fns, 21 structs | 73 effectful]
// effects: spawn=9
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_ws {
    // export: wsconn, wsmessage, wsserver, wsopts, make-wsopts, wsopts-max-frame-bytes, wsopts-read-timeout-ms, wsopts-write-timeout-ms, wsopts-accept-poll-ms, wsmessage-kind, wsmessage-data, wsmessage-code, wsconn-path, wsconn-headers, wsconn-is-client, wsconn-max-frame-bytes, acr-ws-sha1, acr-ws-base64-encode, acr-ws-accept-key, acr-ws-rand-bytes, acr-ws-default-opts, acr-ws-upgrade, acr-ws-serve-opts, acr-ws-serve, acr-ws-port, acr-ws-stop, acr-ws-connect-opts, acr-ws-connect, acr-ws-send-text, acr-ws-send-binary, acr-ws-send-fragment, acr-ws-ping, acr-ws-recv, acr-ws-recv-timeout, acr-ws-close, acr-wss-serve, acr-wss-serve-opts, acr-wss-connect-pinned, acr-wss-connect-ca

    use acr_net as net;

    use acr_supervisor as sup;

    use acr_tls as tls;

    /// Configuration options for WebSocket servers, upgrades, and clients.
    /// max-frame-bytes caps both single frames and reassembled fragmented messages (default 4 MiB).
    pub struct WsOpts {
        pub max_frame_bytes: i64,
        pub read_timeout_ms: i64,
        pub write_timeout_ms: i64,
        pub accept_poll_ms: i64,
    }

    pub fn make_wsopts(max_frame_bytes: i64, read_timeout_ms: i64, write_timeout_ms: i64, accept_poll_ms: i64) -> WsOpts {
        WsOpts { max_frame_bytes, read_timeout_ms, write_timeout_ms, accept_poll_ms }
    }

    /// Full-duplex-safe actor-native WebSocket connection handle.
    /// Dedicated writer and reader actors serialize concurrent sends and buffered reads across green actors.
    pub struct WsConn {
        pub fd: i64,
        pub is_client: bool,
        pub max_frame_bytes: i64,
        pub timeout_ms: i64,
        pub writer: Pid<WsWriterCmd>,
        pub reader: Pid<WsReaderCmd>,
        pub path: String,
        pub headers: HashMap<String, String>,
    }

    pub fn make_wsconn(fd: i64, is_client: bool, max_frame_bytes: i64, timeout_ms: i64, writer: Pid<WsWriterCmd>, reader: Pid<WsReaderCmd>, path: String, headers: HashMap<String, String>) -> WsConn {
        WsConn { fd, is_client, max_frame_bytes, timeout_ms, writer, reader, path, headers }
    }

    /// Decoded WebSocket message returned by acr-ws-recv / acr-ws-recv-timeout.
    /// kind is one of 'text, 'binary, 'pong, 'close, or 'error; code is status code (0 for data/pong).
    pub struct WsMessage {
        pub kind: Symbol,
        pub data: String,
        pub code: i64,
    }

    pub fn make_wsmessage(kind: Symbol, data: String, code: i64) -> WsMessage {
        WsMessage { kind, data, code }
    }

    /// Running supervised WebSocket server handle.
    pub struct WsServer {
        pub lfd: i64,
        pub port: i64,
        pub sup: Pid<WsSupCmd>,
        pub reaper: Pid<WsReaperMsg>,
    }

    pub fn make_wsserver(lfd: i64, port: i64, sup: Pid<WsSupCmd>, reaper: Pid<WsReaperMsg>) -> WsServer {
        WsServer { lfd, port, sup, reaper }
    }

    /// Control messages accepted by a lib/acr_supervisor.aln supervisor handle.
    pub type WsSupCmd = sup::Supctl;

    /// Notices a supervisor sends back to a reply-to handle, for example (list 'sup-stopped supervisor).
    pub type WsSupNotice = sup::Supnotice;

    /// Replies an actor owning a WsConn receives from the connection's dedicated writer and reader actors.
    pub type WsConnReply = AlienVal<(WsWriterReply, WsReaderReply)>;

    /// Messages sent to a connection's dedicated writer actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WsWriterCmd {
        WsWriteFrame(Pid<WsWriterReply>, i64, bool, String),
        WsWriteClose(Pid<WsWriterReply>, i64, String, bool),
        WsWriterStop(Pid<WsWriterReply>),
        WsWriteKeyUpdate,
    }

    /// Reply from writer actor confirming whether the frame/close completed, tagged with writer pid.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WsWriterReply {
        WsWriteAck(Pid<WsWriterCmd>, bool, bool),
    }

    /// Messages sent to a connection's dedicated reader actor.
    /// WsReaderPumpData / WsReaderPumpEof carry decrypted plaintext from a WSS connection's TLS pump.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WsReaderCmd {
        WsReadMsg(Pid<WsReaderReply>, i64),
        WsReaderDrainClose(Pid<WsReaderReply>, i64),
        WsReaderStop(Pid<WsReaderReply>),
        WsReaderPumpData(String),
        WsReaderPumpEof,
    }

    /// Reply from reader actor carrying decoded message or nil on timeout/EOF, tagged with reader pid.
    /// Callers drain stale answers and kill a reader that misses its deadline, so tags never go stale.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WsReaderReply {
        WsReadAns(Pid<WsReaderCmd>, Option<WsMessage>),
    }

    /// Internal messages handled by the WebSocket server connection reaper actor.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WsReaperMsg {
        WsReaperAccept(i64),
        WsReaperTrack(Pid<WsConnReply>, Pid<WsWriterCmd>, Pid<WsReaderCmd>),
        WsReaperClosed(Pid<WsConnReply>),
        WsReaperStop(Pid<WsReaperReply>),
    }

    /// Reply from the reaper actor confirming shutdown, tagged with the reaper pid.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WsReaperReply {
        WsReaperStopped(Pid<WsReaperMsg>),
    }

    /// Tracked resource record for one active server connection actor.
    pub struct WsConnTrack {
        pub cfd: i64,
        pub writer: Option<Pid<WsWriterCmd>>,
        pub reader: Option<Pid<WsReaderCmd>>,
    }

    pub fn make_wsconntrack(cfd: i64, writer: Option<Pid<WsWriterCmd>>, reader: Option<Pid<WsReaderCmd>>) -> WsConnTrack {
        WsConnTrack { cfd, writer, reader }
    }

    /// Actors the reaper killed and still owes a 'down notice, kept one map per protocol so every
    /// tracked handle keeps its own invariant message type.
    pub struct WsPendingDowns {
        pub conns: HashMap<Pid<WsConnReply>, bool>,
        pub writers: HashMap<Pid<WsWriterCmd>, bool>,
        pub readers: HashMap<Pid<WsReaderCmd>, bool>,
    }

    pub fn make_wspendingdowns(conns: HashMap<Pid<WsConnReply>, bool>, writers: HashMap<Pid<WsWriterCmd>, bool>, readers: HashMap<Pid<WsReaderCmd>, bool>) -> WsPendingDowns {
        WsPendingDowns { conns, writers, readers }
    }

    /// Result of reading one raw WebSocket frame from the buffered TCP stream.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WsFrameRes {
        WsFrameOk(bool, i64, i64, bool, String, String),
        WsFrameProtoErr(i64, String, String),
        WsFrameTimeout,
        WsFrameEof,
    }

    /// Result of reading an HTTP Upgrade header block from a socket.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WsHdrReadRes {
        WsHdrOk(String, String),
        WsHdrErr(Symbol, String),
    }

    /// Result of reading exact byte count from buffered TCP stream.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WsExactRes {
        WsExactOk(String, String),
        WsExactTimeout,
        WsExactErr,
    }

    /// Outcome of one ws-read-message-loop invocation: decoded message, leftover buf, and terminal flag.
    pub struct WsReadStep {
        pub msg: Option<WsMessage>,
        pub next_buf: String,
        pub terminal: bool,
    }

    pub fn make_wsreadstep(msg: Option<WsMessage>, next_buf: String, terminal: bool) -> WsReadStep {
        WsReadStep { msg, next_buf, terminal }
    }

    /// Mask a fixnum to unsigned 32 bits.
    // local
    fn u32(x: i64) -> i64 {
        (x & 4294967295)
    }

    /// Add two 32-bit words modulo 2^32.
    // local
    fn u32_plus_(a: i64, b: i64) -> i64 {
        (al_wrap((a + b)) & 4294967295)
    }

    /// Overflow-safe 32-bit left rotation by n (1 <= n <= 31) within 61-bit signed fixnums.
    // local
    fn u32_rotl(v: i64, n: i64) -> i64 {
        let v32 = (v & 4294967295);
        let rshift = al_wrap((32 - n));
        let lo_mask = al_wrap((al_wrap((1 << (rshift & 63))) - 1));
        (al_wrap(((v32 & lo_mask) << (n & 63))) | (v32 >> (rshift & 63)))
    }

    /// Encode an unsigned 32-bit word as 4 big-endian bytes.
    // local
    fn bytes_u32_be(v: i64) -> String {
        concat(bytes_byte(((v >> 24) & 255)), bytes_byte(((v >> 16) & 255)), bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255)))
    }

    /// Encode an unsigned 16-bit word as 2 big-endian bytes.
    // local
    fn bytes_u16_be(v: i64) -> String {
        concat(bytes_byte(((v >> 8) & 255)), bytes_byte((v & 255)))
    }

    /// Read an unsigned 16-bit big-endian integer from s at byte offset i.
    // local
    fn u16_be_at(s: String, i: i64) -> i64 {
        (al_wrap((al_at(s, i) << 8)) | al_at(s, al_wrap((i + 1))))
    }

    /// Read an unsigned 32-bit big-endian integer from s at byte offset i.
    // local
    fn u32_be_at(s: String, i: i64) -> i64 {
        (al_wrap((u16_be_at(s, i) << 16)) | u16_be_at(s, al_wrap((i + 2))))
    }

    /// Build n zero bytes tail-recursively.
    // local
    fn zero_bytes_loop(n: i64, acc: Vec<String>) -> String {
        if (n <= 0) {
            bytes_concat(acc)
        } else if (n >= 8) {
            zero_bytes_loop(al_wrap((n - 8)), cons(bytes_u64(0), acc))
        } else {
            zero_bytes_loop(0, cons((&bytes_u64(0)[0..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
        }
    }

    /// Return a string of n zero bytes.
    // local
    fn zero_bytes(n: i64) -> String {
        zero_bytes_loop(n, None)
    }

    /// Pad message according to RFC 3174 Section 4 (0x80, zero pad to 56 mod 64, 64-bit BE bit length).
    // local
    fn sha1_pad(msg: String) -> String {
        let ml = msg.len();
        let ml_bits = (ml * 8);
        let rem = al_mod(al_wrap((ml + 1)), 64);
        let zeros_needed = (if (rem <= 56) { al_wrap((56 - rem)) } else { al_wrap((120 - rem)) });
        let hi_bits = ((al_div(ml_bits, 4294967296)) as i64);
        let lo_bits = ((al_mod(ml_bits, 4294967296)) as i64);
        concat(msg, bytes_byte(128), zero_bytes(zeros_needed), bytes_u32_be(hi_bits), bytes_u32_be(lo_bits))
    }

    /// Fill the 80-word SHA-1 message schedule in-place on a uniquely owned 80-limb !i64-vec.
    // local
    fn sha1_schedule(msg: String, off: i64, t_idx: i64, w: [i64; 80]) -> [i64; 80] {
        if (t_idx >= 80) {
            w
        } else {
            let word = if (t_idx < 16) {
                u32_be_at(msg, al_wrap((off + al_wrap((t_idx * 4)))))
            } else {
                u32_rotl(((al_vec_ref(w, al_wrap((t_idx - 3))) ^ al_vec_ref(w, al_wrap((t_idx - 8)))) ^ (al_vec_ref(w, al_wrap((t_idx - 14))) ^ al_vec_ref(w, al_wrap((t_idx - 16))))), 1)
            };
            let w1: [i64; 80] = i64_vec_set(w, t_idx, word);
            sha1_schedule(msg, off, al_wrap((t_idx + 1)), w1)
        }
    }

    /// Run the 80 SHA-1 compression rounds on one 64-byte block and return updated (tuple h0..h4).
    // local
    fn sha1_rounds(w: [i64; 80], t_idx: i64, a: i64, b: i64, c: i64, d: i64, e: i64, h0: i64, h1: i64, h2: i64, h3: i64, h4: i64) -> (i64, i64, i64, i64, i64) {
        if (t_idx >= 80) {
            vec![u32_plus_(h0, a), u32_plus_(h1, b), u32_plus_(h2, c), u32_plus_(h3, d), u32_plus_(h4, e)]
        } else {
            let nb = (b ^ 4294967295);
            let f = (if (t_idx < 20) { ((b & c) | (nb & d)) } else { (if (t_idx < 40) { ((b ^ c) ^ d) } else { (if (t_idx < 60) { (((b & c) | (b & d)) | (c & d)) } else { ((b ^ c) ^ d) }) }) });
            let k = (if (t_idx < 20) { 1518500249 } else { (if (t_idx < 40) { 1859775393 } else { (if (t_idx < 60) { 2400959708 } else { 3395469782 }) }) });
            let temp = u32_plus_(u32_plus_(u32_plus_(u32_rotl(a, 5), f), u32_plus_(e, k)), al_vec_ref(w, t_idx));
            sha1_rounds(w, al_wrap((t_idx + 1)), temp, a, u32_rotl(b, 30), c, d, h0, h1, h2, h3, h4)
        }
    }

    /// Process all 64-byte blocks of padded message and emit the 20-byte big-endian digest.
    // local
    fn sha1_blocks(padded: String, off: i64, n: i64, h0: i64, h1: i64, h2: i64, h3: i64, h4: i64) -> String {
        if (off >= n) {
            concat(bytes_u32_be(h0), bytes_u32_be(h1), bytes_u32_be(h2), bytes_u32_be(h3), bytes_u32_be(h4))
        } else {
            let w = sha1_schedule(padded, off, 0, vec![0; (80) as usize]);
            let nh = sha1_rounds(w, 0, h0, h1, h2, h3, h4, h0, h1, h2, h3, h4);
            sha1_blocks(padded, al_wrap((off + 64)), n, al_at(nh, 0), al_at(nh, 1), al_at(nh, 2), al_at(nh, 3), al_at(nh, 4))
        }
    }

    /// Compute the raw 20-byte SHA-1 digest of msg (RFC 3174).
    pub fn acr_ws_sha1(msg: String) -> String {
        let padded = sha1_pad(msg);
        sha1_blocks(padded, 0, padded.len(), 1732584193, 4023233417, 2562383102, 271733878, 3285377520)
    }

    /// Map a 6-bit index 0..63 to its RFC 4648 standard Base64 character byte.
    // local
    fn b64_char_byte(idx: i64) -> String {
        bytes_byte((if (idx < 26) { al_wrap((65 + idx)) } else { (if (idx < 52) { al_wrap((71 + idx)) } else { (if (idx < 62) { al_wrap((idx - 4)) } else { (if (idx == 62) { 43 } else { 47 }) }) }) }))
    }

    /// Encode 3-byte triplets from data[i..n) into reversed 4-char chunks.
    // local
    fn b64_enc_loop(data: String, i: i64, n: i64, acc: Vec<String>) -> String {
        let rem = al_wrap((n - i));
        if (rem <= 0) {
            bytes_concat(reverse(acc))
        } else if (rem >= 3) {
            let b0 = al_at(data, i);
            let b1 = al_at(data, al_wrap((i + 1)));
            let b2 = al_at(data, al_wrap((i + 2)));
            let c0 = b64_char_byte((b0 >> 2));
            let c1 = b64_char_byte((al_wrap(((b0 & 3) << 4)) | (b1 >> 4)));
            let c2 = b64_char_byte((al_wrap(((b1 & 15) << 2)) | (b2 >> 6)));
            let c3 = b64_char_byte((b2 & 63));
            b64_enc_loop(data, al_wrap((i + 3)), n, cons(concat(c0, c1, c2, c3), acc))
        } else if (rem == 2) {
            let b0 = al_at(data, i);
            let b1 = al_at(data, al_wrap((i + 1)));
            let c0 = b64_char_byte((b0 >> 2));
            let c1 = b64_char_byte((al_wrap(((b0 & 3) << 4)) | (b1 >> 4)));
            let c2 = b64_char_byte(al_wrap(((b1 & 15) << 2)));
            bytes_concat(reverse(cons(concat(c0, c1, c2, "="), acc)))
        } else {
            let b0 = al_at(data, i);
            let c0 = b64_char_byte((b0 >> 2));
            let c1 = b64_char_byte(al_wrap(((b0 & 3) << 4)));
            bytes_concat(reverse(cons(concat(c0, c1, "=="), acc)))
        }
    }

    /// Encode raw byte string data using standard RFC 4648 Base64 with '=' padding.
    pub fn acr_ws_base64_encode(data: String) -> String {
        b64_enc_loop(data, 0, data.len(), None)
    }

    /// Compute RFC 6455 Sec-WebSocket-Accept = Base64(SHA-1(key + GUID)).
    pub fn acr_ws_accept_key(client_key: String) -> String {
        acr_ws_base64_encode(acr_ws_sha1(concat(client_key, "258EAFA5-E914-47DA-95CA-C5AB0DC85B11")))
    }

    /// Return t if c is a valid RFC 4648 Base64 data character (A-Z, a-z, 0-9, +, /).
    // local
    fn b64_data_char_p(c: i64) -> bool {
        (
            ((c >= 65) && (c <= 90)) ||
            (((c >= 97) && (c <= 122)) || (((c >= 48) && (c <= 57)) || ((c == 43) || (c == 47))))
        )
    }

    /// Validate that s[i..end) contains only Base64 data characters.
    // local
    fn b64_chars_ok_loop(s: String, i: i64, end: i64) -> bool {
        if (i >= end) {
            true
        } else if al_truthy(b64_data_char_p(al_at(s, i))) {
            b64_chars_ok_loop(s, al_wrap((i + 1)), end)
        } else {
            None
        }
    }

    /// Return t if c is a valid final Base64 character for 16 bytes (zero low 4 pad bits: A, Q, g, w).
    // local
    fn b64_pad4_char_p(c: i64) -> bool {
        ((c == 65) || ((c == 81) || ((c == 103) || (c == 119))))
    }

    /// Validate an RFC 6455 Sec-WebSocket-Key: canonical Base64 of 16 bytes (24 chars ending in "[AQgw]==").
    // local
    fn ws_valid_client_key_p(key: String) -> bool {
        if (key.len() == 24) {
            if (al_at(key, 22) == 61) {
                if (al_at(key, 23) == 61) {
                    (if al_truthy(b64_pad4_char_p(al_at(key, 21))) { b64_chars_ok_loop(key, 0, 21) } else { None })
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

    /// Constant-time byte-string equality check for Sec-WebSocket-Accept verification.
    // local
    fn bytes_ct_eq_loop(a: String, b: String, i: i64, n: i64, diff: i64) -> bool {
        if (i >= n) {
            (diff == 0)
        } else {
            bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))
        }
    }

    /// Constant-time equality comparison for two byte strings.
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

    /// Read one fresh Linux kernel CSPRNG UUID via ACR dirty I/O pool (fails closed on error).
    // local
    // !caps: !fs-ro
    fn kernel_random_uuid() -> String {
        let u = read_file("/proc/sys/kernel/random/uuid");
        if (u.len() == 37) {
            u
        } else {
            panic!("{}", "acr_ws: could not read kernel CSPRNG UUID");
        }
    }

    /// Accumulate n cryptographic random bytes in 32-byte SHA-256 blocks from fresh kernel UUIDs.
    // local
    // !caps: !fs-ro
    fn rand_bytes_loop(rem: i64, ctr: i64, acc: Vec<String>) -> String {
        if (rem <= 0) {
            bytes_concat(reverse(acc))
        } else {
            let u0 = kernel_random_uuid();
            let u1 = (if (rem > 16) { kernel_random_uuid() } else { "" });
            let blk = sha256(concat(u0, ":", u1, ":", ctr.to_string()));
            if (rem <= 32) {
                bytes_concat(reverse(cons((&blk[0..rem] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
            } else {
                rand_bytes_loop(al_wrap((rem - 32)), al_wrap((ctr + 1)), cons(blk, acc))
            }
        }
    }

    /// Generate n cryptographic random bytes using Linux kernel CSPRNG entropy (0 <= n <= 1048576).
    // !caps: !fs-ro
    pub fn acr_ws_rand_bytes(n: i64) -> String {
        if (n <= 0) {
            ""
        } else if (n > 1048576) {
            panic!("{}", "acr_ws: acr-ws-rand-bytes n exceeds maximum");
        } else {
            rand_bytes_loop(n, 0, None)
        }
    }

    /// Return t if byte b is HTTP optional whitespace (SP or HTAB).
    // local
    fn ows_byte_p(b: i64) -> bool {
        ((b == 32) || (b == 9))
    }

    /// Advance index past leading HTTP optional whitespace.
    // local
    fn trim_left(s: String, i: i64, n: i64) -> i64 {
        if ((i >= n) || (!(al_truthy(ows_byte_p(al_at(s, i)))))) {
            i
        } else {
            trim_left(s, al_wrap((i + 1)), n)
        }
    }

    /// Retreat index past trailing HTTP optional whitespace.
    // local
    fn trim_right(s: String, lo: i64, hi: i64) -> i64 {
        if ((hi <= lo) || (!(al_truthy(ows_byte_p(al_at(s, al_wrap((hi - 1)))))))) {
            hi
        } else {
            trim_right(s, lo, al_wrap((hi - 1)))
        }
    }

    /// Trim leading and trailing HTTP optional whitespace from s.
    // local
    fn trim_ows(s: String) -> String {
        let n = s.len();
        let lo = trim_left(s, 0, n);
        let hi = trim_right(s, lo, n);
        if ((lo == 0) && (hi == n)) {
            s
        } else {
            (&s[lo..hi] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Return t if byte b is an uppercase ASCII letter.
    // local
    fn ascii_upper_p(b: i64) -> bool {
        ((b >= 65) && (b <= 90))
    }

    /// Convert ASCII uppercase letters in s[i..n) to lowercase.
    // local
    fn ascii_lower_loop(s: String, i: i64, n: i64, acc: Vec<String>) -> String {
        if (i >= n) {
            bytes_concat(reverse(acc))
        } else {
            let b = al_at(s, i);
            ascii_lower_loop(s, al_wrap((i + 1)), n, cons(bytes_byte((if al_truthy(ascii_upper_p(b)) { al_wrap((b + 32)) } else { b })), acc))
        }
    }

    /// Convert s to ASCII lowercase.
    // local
    fn ascii_lower(s: String) -> String {
        ascii_lower_loop(s, 0, s.len(), None)
    }

    /// Return t if s contains no SP, HTAB, CTL, or DEL bytes (safe in request-target / Host).
    // local
    fn wire_atom_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if al_truthy({
            let b = al_at(s, i);
            ((b <= 32) || (b == 127))
        }) {
            None
        } else {
            wire_atom_loop(s, al_wrap((i + 1)), n)
        }
    }

    /// Validate that s is non-empty and contains no whitespace or control bytes.
    // local
    fn wire_atom_p(s: String) -> bool {
        (if (s.len() > 0) { wire_atom_loop(s, 0, s.len()) } else { None })
    }

    /// Check whether comma-separated token list val contains token needle-lc (case-insensitive).
    // local
    fn has_token_ci_loop(s: String, pos: i64, n: i64, needle_lc: String) -> bool {
        if (pos >= n) {
            None
        } else {
            let comma = bytes_find_byte(s, pos, 44);
            let end = (if (comma < 0) { n } else { comma });
            let tok = ascii_lower(trim_ows((&s[pos..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)));
            if (tok == needle_lc) {
                true
            } else if (comma < 0) {
                None
            } else {
                has_token_ci_loop(s, al_wrap((comma + 1)), n, needle_lc)
            }
        }
    }

    /// Return t if comma-separated header value val contains token needle-lc.
    // local
    fn header_has_token_ci(val: String, needle_lc: String) -> bool {
        has_token_ci_loop(val, 0, val.len(), needle_lc)
    }

    /// Return t if byte b is a control byte other than HTAB.
    // local
    fn ctl_byte_p(b: i64) -> bool {
        (((b < 32) && (!(b == 9))) || (b == 127))
    }

    /// Return t if s[i..n) contains no control bytes other than HTAB.
    // local
    fn no_ctl_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if al_truthy(ctl_byte_p(al_at(s, i))) {
            None
        } else {
            no_ctl_loop(s, al_wrap((i + 1)), n)
        }
    }

    /// Return t if every LF in s from pos onward is preceded by CR.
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

    /// Return t if every CR in s[pos..n) is followed by LF.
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

    /// Return t if an HTTP Upgrade header block has no NUL byte and no bare CR or bare LF.
    // local
    fn head_framing_ok_p(blk: String) -> bool {
        if (bytes_find_byte(blk, 0, 0) < 0) {
            (if al_truthy(cr_paired_loop(blk, 0, blk.len())) { lf_paired_loop(blk, 0) } else { None })
        } else {
            None
        }
    }

    /// Validate the field-name token directly in the source. No whitespace is allowed before the colon.
    // local
    fn header_name_loop(s: String, i: i64, end: i64) -> bool {
        if (i == end) {
            true
        } else {
            let b = al_at(s, i);
            if al_truthy(if ((b >= 48) && (b <= 57)) {
                    true
                } else {
                    al_or(
                        ascii_upper_p(b),
                        || (
                            ((b >= 97) && (b <= 122)) ||
                            (
                                (b == 33) ||
                                (
                                    ((b >= 35) && (b <= 39)) ||
                                    (
                                        (b == 42) ||
                                        (
                                            (b == 43) ||
                                            (
                                                (b == 45) ||
                                                ((b == 46) || ((b == 94) || ((b == 95) || ((b == 96) || ((b == 124) || (b == 126))))))
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                }) {
                header_name_loop(s, al_wrap((i + 1)), end)
            } else {
                None
            }
        }
    }

    /// Parse HTTP header lines from raw[pos..n) into a lowercase-keyed map (joining duplicates with ", ").
    /// Reject obs-fold, invalid field names, and control bytes in values.
    // local
    fn parse_headers_loop(raw: String, pos: i64, n: i64, acc: HashMap<String, String>) -> Option<HashMap<String, String>> {
        if (pos >= n) {
            acc
        } else {
            let crlf = string_find(raw, "\r\n", pos);
            let eol = (if (crlf >= 0) { crlf } else { n });
            let next_pos = (if (crlf >= 0) { al_wrap((crlf + 2)) } else { n });
            let colon = bytes_find_byte(raw, pos, 58);
            if ((colon <= pos) ||
                (colon >= eol) ||
                (!(al_truthy(header_name_loop(raw, pos, colon)))) ||
                (!(al_truthy(no_ctl_loop(raw, al_wrap((colon + 1)), eol))))) {
                None
            } else {
                let k = ascii_lower((&raw[pos..colon] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let v = trim_ows((&raw[al_wrap((colon + 1))..eol] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                let v1 = (if acc.contains_key(k) { concat(acc.get(k), ", ", v) } else { v });
                parse_headers_loop(raw, next_pos, n, map_put(acc, k, v1))
            }
        }
    }

    /// Read HTTP headers until "\r\n\r\n" (bounded by max-bytes), returning WsHdrReadRes.
    // local
    // !caps: !io
    fn read_http_hdr_block(fd: i64, buf: String, max_bytes: i64, timeout_ms: i64, scan_from: i64) -> WsHdrReadRes {
        let blen = buf.len();
        if (blen == 0) {
            let want = (if (max_bytes < 4096) { al_wrap((max_bytes + 4)) } else { 4096 });
            let chunk = net::acr_tcp_read_opt(fd, want, timeout_ms);
            if chunk.is_none() {
                acr_ws::WsHdrReadRes::WsHdrErr(sym("timeout"), "header read timeout")
            } else if (chunk.len() == 0) {
                acr_ws::WsHdrReadRes::WsHdrErr(sym("eof"), "unexpected eof")
            } else {
                read_http_hdr_block(fd, chunk, max_bytes, timeout_ms, 0)
            }
        } else {
            let idx = string_find(buf, "\r\n\r\n", scan_from);
            if (idx >= 0) {
                if (idx > max_bytes) {
                    acr_ws::WsHdrReadRes::WsHdrErr(sym("too-large"), "header too large")
                } else {
                    let after = al_wrap((idx + 4));
                    acr_ws::WsHdrReadRes::WsHdrOk(
                        (&buf[0..idx] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                        if (after == blen) {
                            ""
                        } else {
                            (&buf[after..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        }
                    )
                }
            } else if (blen >= al_wrap((max_bytes + 4))) {
                acr_ws::WsHdrReadRes::WsHdrErr(sym("too-large"), "header too large")
            } else {
                let rem = al_wrap((al_wrap((max_bytes + 4)) - blen));
                let want = (if (rem < 4096) { rem } else { 4096 });
                let chunk = net::acr_tcp_read_opt(fd, want, timeout_ms);
                if chunk.is_none() {
                    acr_ws::WsHdrReadRes::WsHdrErr(sym("timeout"), "header read timeout")
                } else if (chunk.len() == 0) {
                    acr_ws::WsHdrReadRes::WsHdrErr(sym("eof"), "unexpected eof in headers")
                } else {
                    let next_buf = concat(buf, chunk);
                    let next_scan = (if (blen > 3) { al_wrap((blen - 3)) } else { 0 });
                    read_http_hdr_block(fd, next_buf, max_bytes, timeout_ms, next_scan)
                }
            }
        }
    }

    /// Read remaining bytes into reversed chunk list until at least want bytes have been gathered.
    // local
    // !caps: !io
    fn read_exact_more(fd: i64, want: i64, got: i64, timeout_ms: i64, chunks: Vec<String>) -> WsExactRes {
        if (got >= want) {
            let joined = bytes_concat(reverse(chunks));
            let jlen = joined.len();
            if (jlen == want) {
                acr_ws::WsExactRes::WsExactOk(joined, "")
            } else {
                acr_ws::WsExactRes::WsExactOk(
                    (&joined[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    (&joined[want..jlen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                )
            }
        } else {
            let rem = al_wrap((want - got));
            let ask = (if (rem < 4096) { 4096 } else { (if (rem > 65536) { 65536 } else { rem }) });
            let chunk = net::acr_tcp_read_opt(fd, ask, timeout_ms);
            if chunk.is_none() {
                if (got == 0) {
                    acr_ws::WsExactRes::WsExactTimeout
                } else {
                    acr_ws::WsExactRes::WsExactErr
                }
            } else if (chunk.len() == 0) {
                acr_ws::WsExactRes::WsExactErr
            } else {
                read_exact_more(fd, want, al_wrap((got + chunk.len())), timeout_ms, cons(chunk, chunks))
            }
        }
    }

    /// Read exact want bytes from buffered TCP stream (fd + buf), preserving excess bytes in rest.
    // local
    // !caps: !io
    fn read_exact_buf(fd: i64, buf: String, want: i64, timeout_ms: i64) -> WsExactRes {
        let blen = buf.len();
        if (want <= 0) {
            acr_ws::WsExactRes::WsExactOk("", buf)
        } else if (blen == want) {
            acr_ws::WsExactRes::WsExactOk(buf, "")
        } else if (blen > want) {
            acr_ws::WsExactRes::WsExactOk(
                (&buf[0..want] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                (&buf[want..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            )
        } else if (blen == 0) {
            read_exact_more(fd, want, 0, timeout_ms, None)
        } else {
            read_exact_more(fd, want, blen, timeout_ms, vec![buf])
        }
    }

    /// Write complete string data to fd within timeout-ms, returning t iff every byte was sent.
    // local
    // !caps: !io
    fn tcp_write_all(fd: i64, data: String, timeout_ms: i64) -> bool {
        let nw = net::acr_tcp_write_opt(fd, data, timeout_ms);
        ((!nw.is_none()) && (nw == data.len()))
    }

    /// Prepend the last few non-word-aligned payload bytes (payload byte i at data[base + i]) in wire order.
    // local
    fn xor_mask_tail(data: String, base: i64, end: i64, stop: i64, mask_u32: i64, acc: Vec<String>) -> Vec<String> {
        if (end == stop) {
            acc
        } else {
            let i = al_wrap((end - 1));
            let k = ((mask_u32 >> (al_wrap(((i & 3) << 3)) & 63)) & 255);
            xor_mask_tail(data, base, i, stop, mask_u32, cons(bytes_byte((al_at(data, al_wrap((base + i))) ^ k)), acc))
        }
    }

    /// XOR eight payload bytes per iteration using two fixnum-safe words, prepending the chunks in wire order
    /// without a reversal; returns the chunk list.
    // local
    fn xor_mask_words(data: String, base: i64, end: i64, mask_u32: i64, acc: Vec<String>) -> Vec<String> {
        if (end == 0) {
            acc
        } else {
            let i = al_wrap((end - 8));
            let lo = bytes_u32((bytes_u32_at(data, al_wrap((base + i))) ^ mask_u32));
            let hi = bytes_u32((bytes_u32_at(data, al_wrap((base + al_wrap((i + 4))))) ^ mask_u32));
            xor_mask_words(data, base, i, mask_u32, cons(lo, cons(hi, acc)))
        }
    }

    /// RFC 6455 XOR masking/unmasking of the n bytes data[base..base+n) with a 4-byte key, as a wire-order chunk
    /// list (masking is relative to the payload start, so base only selects where the payload lies).
    // local
    fn ws_xor_mask_chunks(data: String, base: i64, n: i64, mask_u32: i64) -> Vec<String> {
        let aligned = (n & -8);
        xor_mask_words(data, base, aligned, mask_u32, xor_mask_tail(data, base, n, aligned, mask_u32, None))
    }

    /// Unmask the payload directly from its enclosing buffer, with the key at mask-off.
    // local
    fn ws_unmask(buf: String, base: i64, n: i64, mask_off: i64) -> String {
        if (n == 0) {
            ""
        } else {
            bytes_concat(ws_xor_mask_chunks(buf, base, n, bytes_u32_at(buf, mask_off)))
        }
    }

    /// Encode the RFC 6455 payload-length field (7-bit, 16-bit or 64-bit form) with the mask bit mbit.
    // local
    fn ws_len_hdr(plen: i64, mbit: i64) -> String {
        if (plen <= 125) {
            bytes_byte((mbit | plen))
        } else if (plen <= 65535) {
            concat(bytes_byte((mbit | 126)), bytes_u16_be(plen))
        } else {
            concat(bytes_byte((mbit | 127)), bytes_u32_be((plen >> 32)), bytes_u32_be((plen & 4294967295)))
        }
    }

    /// Encode one complete RFC 6455 frame (masked with 4-byte mask4 iff masked-p is true); a masked frame is
    /// assembled in one concatenation of the header and the masked payload chunks.
    // local
    fn encode_ws_frame(opcode: i64, fin: bool, masked_p: bool, mask4: String, payload: String) -> String {
        let b0 = ((if al_truthy(fin) { 128 } else { 0 }) | (opcode & 15));
        let plen = payload.len();
        if al_truthy(masked_p) {
            bytes_concat(
                cons(
                    bytes_byte(b0),
                    cons(
                        ws_len_hdr(plen, 128),
                        cons(mask4, ws_xor_mask_chunks(payload, 0, plen, bytes_u32_at(mask4, 0)))
                    )
                )
            )
        } else {
            concat(bytes_byte(b0), ws_len_hdr(plen, 0), payload)
        }
    }

    /// Return t if byte b is a valid RFC 3629 UTF-8 continuation byte (0x80..0xBF).
    // local
    fn utf8_cont_p(b: i64) -> bool {
        ((b >= 128) && (b <= 191))
    }

    /// Strictly validate s[i..n) as RFC 3629 UTF-8 (rejects invalid leads, truncations, overlongs, surrogates, >U+10FFFF).
    // local
    fn ws_valid_utf8_loop(s: String, i: i64, n: i64) -> bool {
        if (i >= n) {
            true
        } else if ((al_wrap((n - i)) >= 4) && ((bytes_u32_at(s, i) & 2155905152) == 0)) {
            ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
        } else {
            let b0 = al_at(s, i);
            if (b0 <= 127) {
                ws_valid_utf8_loop(s, al_wrap((i + 1)), n)
            } else if ((b0 >= 194) && (b0 <= 223)) {
                if ((al_wrap((i + 1)) < n) && al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 1)))))) {
                    ws_valid_utf8_loop(s, al_wrap((i + 2)), n)
                } else {
                    None
                }
            } else if (b0 == 224) {
                if ((al_wrap((i + 2)) < n) &&
                    al_truthy({
                        let b1 = al_at(s, al_wrap((i + 1)));
                        ((b1 >= 160) && (b1 <= 191))
                    }) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 2)))))) {
                    ws_valid_utf8_loop(s, al_wrap((i + 3)), n)
                } else {
                    None
                }
            } else if (((b0 >= 225) && (b0 <= 236)) || ((b0 >= 238) && (b0 <= 239))) {
                if ((al_wrap((i + 2)) < n) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 1))))) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 2)))))) {
                    ws_valid_utf8_loop(s, al_wrap((i + 3)), n)
                } else {
                    None
                }
            } else if (b0 == 237) {
                if ((al_wrap((i + 2)) < n) &&
                    al_truthy({
                        let b1 = al_at(s, al_wrap((i + 1)));
                        ((b1 >= 128) && (b1 <= 159))
                    }) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 2)))))) {
                    ws_valid_utf8_loop(s, al_wrap((i + 3)), n)
                } else {
                    None
                }
            } else if (b0 == 240) {
                if ((al_wrap((i + 3)) < n) &&
                    al_truthy({
                        let b1 = al_at(s, al_wrap((i + 1)));
                        ((b1 >= 144) && (b1 <= 191))
                    }) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 2))))) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 3)))))) {
                    ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
                } else {
                    None
                }
            } else if ((b0 >= 241) && (b0 <= 243)) {
                if ((al_wrap((i + 3)) < n) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 1))))) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 2))))) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 3)))))) {
                    ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
                } else {
                    None
                }
            } else if (b0 == 244) {
                if ((al_wrap((i + 3)) < n) &&
                    al_truthy({
                        let b1 = al_at(s, al_wrap((i + 1)));
                        ((b1 >= 128) && (b1 <= 143))
                    }) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 2))))) &&
                    al_truthy(utf8_cont_p(al_at(s, al_wrap((i + 3)))))) {
                    ws_valid_utf8_loop(s, al_wrap((i + 4)), n)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }

    /// Return t iff byte string s is valid RFC 3629 UTF-8.
    // local
    fn ws_valid_utf8_p(s: String) -> bool {
        ws_valid_utf8_loop(s, 0, s.len())
    }

    /// Retreat cut index past any trailing UTF-8 continuation bytes so s[0..cut) stays valid UTF-8.
    // local
    fn utf8_truncate_loop(s: String, cut: i64) -> i64 {
        if (cut <= 0) {
            0
        } else if al_truthy(utf8_cont_p(al_at(s, cut))) {
            utf8_truncate_loop(s, al_wrap((cut - 1)))
        } else {
            cut
        }
    }

    /// Truncate valid UTF-8 string s to at most max-bytes on a UTF-8 code-point boundary.
    // local
    fn utf8_truncate(s: String, max_bytes: i64) -> String {
        if (s.len() <= max_bytes) {
            s
        } else {
            (&s[0..utf8_truncate_loop(s, max_bytes)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Encode a Close frame payload (2-byte big-endian code + UTF-8 reason truncated safely to <= 123 bytes).
    // local
    fn encode_close_payload(code: i64, reason: String) -> String {
        if (code <= 0) {
            ""
        } else {
            concat(bytes_u16_be(code), utf8_truncate(reason, 123))
        }
    }

    /// Return t iff opcode is a valid RFC 6455 opcode (0, 1, 2, 8, 9, 10).
    // local
    fn ws_valid_opcode_p(op: i64) -> bool {
        ((op == 0) || ((op == 1) || ((op == 2) || ((op == 8) || ((op == 9) || (op == 10))))))
    }

    /// Return t iff code is a legal RFC 6455 Section 7.4.1/7.4.2 on-the-wire close status code under the IANA
    /// WebSocket Close Code registry: 1000-1003, 1007-1014 (assigned), and 3000-4999 (registered/private use).
    /// Rejects 0-999, 1004-1006 and 1015 (reserved, MUST NOT appear on the wire), unassigned 1016-2999, and 5000+.
    // local
    fn ws_valid_close_code_p(code: i64) -> bool {
        (
            ((code >= 1000) && (code <= 1003)) ||
            (((code >= 1007) && (code <= 1014)) || ((code >= 3000) && (code <= 4999)))
        )
    }

    /// Read the payload (and optional 4-byte mask) of a validated frame header, returning WsFrameRes.
    // local
    // !caps: !io
    fn read_frame_payload(fd: i64, buf: String, fin: bool, rsv: i64, opcode: i64, masked: bool, plen: i64, timeout_ms: i64) -> WsFrameRes {
        if al_truthy(masked) {
            if (plen <= 1152921504606846971) {
                match read_exact_buf(fd, buf, al_wrap((4 + plen)), timeout_ms) {
                    acr_ws::WsExactRes::WsExactOk(wire, rest) => {
                        acr_ws::WsFrameRes::WsFrameOk(fin, rsv, opcode, true, ws_unmask(wire, 4, plen, 0), rest)
                    }
                    _ => {
                        acr_ws::WsFrameRes::WsFrameEof
                    }
                }
            } else {
                match read_exact_buf(fd, buf, 4, timeout_ms) {
                    acr_ws::WsExactRes::WsExactOk(key, rest) => {
                        match read_exact_buf(fd, rest, plen, timeout_ms) {
                            acr_ws::WsExactRes::WsExactOk(wire, rest1) => {
                                acr_ws::WsFrameRes::WsFrameOk(
                                    fin,
                                    rsv,
                                    opcode,
                                    true,
                                    bytes_concat(ws_xor_mask_chunks(wire, 0, plen, bytes_u32_at(key, 0))),
                                    rest1
                                )
                            }
                            _ => {
                                acr_ws::WsFrameRes::WsFrameEof
                            }
                        }
                    }
                    _ => {
                        acr_ws::WsFrameRes::WsFrameEof
                    }
                }
            }
        } else {
            match read_exact_buf(fd, buf, plen, timeout_ms) {
                acr_ws::WsExactRes::WsExactOk(raw, buf1) => {
                    acr_ws::WsFrameRes::WsFrameOk(fin, rsv, opcode, None, raw, buf1)
                }
                _ => {
                    acr_ws::WsFrameRes::WsFrameEof
                }
            }
        }
    }

    /// Payload length of a frame whose header starts buf when it passes every check read-one-frame applies (the
    /// 7/16/64-bit forms, minimal encoding, 64-bit MSB clear, max-frame-bytes), else -1; ext is the extended-length
    /// byte count (0, 2 or 8) and buf holds at least 2 + ext bytes.
    // local
    fn ws_fast_plen(buf: String, len7: i64, ext: i64, max_frame_bytes: i64) -> i64 {
        if (ext == 0) {
            if (len7 > max_frame_bytes) {
                -1
            } else {
                len7
            }
        } else if (ext == 2) {
            let plen = u16_be_at(buf, 2);
            if ((plen < 126) || (plen > max_frame_bytes)) {
                -1
            } else {
                plen
            }
        } else {
            let hi = u32_be_at(buf, 2);
            let lo = u32_be_at(buf, 6);
            let max_hi = (max_frame_bytes >> 32);
            let max_lo = (max_frame_bytes & 4294967295);
            if ((!((hi & 2147483648) == 0)) ||
                ((hi == 0) && (lo < 65536)) ||
                (hi > max_hi) ||
                ((hi == max_hi) && (lo > max_lo))) {
                -1
            } else {
                (al_wrap((hi << 32)) | lo)
            }
        }
    }

    /// Decode a valid frame lying entirely in buf in place: the header fields, mask and payload are read at their
    /// offsets, so only the payload and the leftover bytes are copied (the incremental path copies the remaining
    /// buffer once per header field). Returns nil when a check fails or bytes are missing; read-one-frame then runs
    /// the incremental path, which yields the canonical result (the same WsFrameOk for every frame accepted here).
    // local
    fn read_frame_fast(buf: String, is_client: bool, max_frame_bytes: i64) -> Option<WsFrameRes> {
        let blen = buf.len();
        if (blen < 2) {
            None
        } else {
            let b0 = al_at(buf, 0);
            let b1 = al_at(buf, 1);
            let fin = (!((b0 & 128) == 0));
            let opcode = (b0 & 15);
            let masked = (!((b1 & 128) == 0));
            let len7 = (b1 & 127);
            let is_ctrl = (opcode >= 8);
            let ext = (if (len7 <= 125) { 0 } else { (if (len7 == 126) { 2 } else { 8 }) });
            let hdr = al_wrap((2 + ext));
            if ((!((b0 & 112) == 0)) ||
                (!al_truthy(ws_valid_opcode_p(opcode))) ||
                (al_truthy(is_ctrl) && (!al_truthy(fin))) ||
                (al_truthy(is_ctrl) && (len7 > 125)) ||
                (!(al_eq(masked, (!al_truthy(is_client))))) ||
                (blen < hdr)) {
                None
            } else {
                let plen = ws_fast_plen(buf, len7, ext, max_frame_bytes);
                let start = (if al_truthy(masked) { al_wrap((hdr + 4)) } else { hdr });
                if ((plen < 0) || (blen < start) || (plen > al_wrap((blen - start)))) {
                    None
                } else {
                    let end = al_wrap((start + plen));
                    acr_ws::WsFrameRes::WsFrameOk(
                        fin,
                        0,
                        opcode,
                        masked,
                        (if (plen == 0) { "" } else { (if al_truthy(masked) { ws_unmask(buf, start, plen, hdr) } else { (&buf[start..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }) }),
                        if (end == blen) {
                            ""
                        } else {
                            (&buf[end..blen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        }
                    )
                }
            }
        }
    }

    /// Read and strictly validate one RFC 6455 frame from buffered TCP stream (fd + buf).
    /// Enforces RSV==0, valid opcodes, control frame <=125 & FIN==1, client/server masking rules,
    /// minimal length encoding, 64-bit MSB==0, and max-frame-bytes fail-closed before reading payload bytes.
    /// A complete valid frame already buffered is decoded in place by read-frame-fast.
    // local
    // !caps: !io
    fn read_one_frame(fd: i64, buf: String, is_client: bool, max_frame_bytes: i64, timeout_ms: i64) -> WsFrameRes {
        let fast = read_frame_fast(buf, is_client, max_frame_bytes);
        if (!fast.is_none()) {
            fast
        } else {
            read_one_frame_slow(fd, buf, is_client, max_frame_bytes, timeout_ms)
        }
    }

    /// Incremental frame reader behind read-one-frame: consumes the header fields one read-exact-buf at a time,
    /// reading more bytes from fd as needed, and reports every protocol violation with its leftover buffer.
    // local
    // !caps: !io
    fn read_one_frame_slow(fd: i64, buf: String, is_client: bool, max_frame_bytes: i64, timeout_ms: i64) -> WsFrameRes {
        match read_exact_buf(fd, buf, 2, timeout_ms) {
            acr_ws::WsExactRes::WsExactTimeout => {
                acr_ws::WsFrameRes::WsFrameTimeout
            }
            acr_ws::WsExactRes::WsExactErr => {
                acr_ws::WsFrameRes::WsFrameEof
            }
            acr_ws::WsExactRes::WsExactOk(hdr2, buf1) => {
                let b0 = al_at(hdr2, 0);
                let b1 = al_at(hdr2, 1);
                let fin = (!((b0 & 128) == 0));
                let rsv = (b0 & 112);
                let opcode = (b0 & 15);
                let masked = (!((b1 & 128) == 0));
                let len7 = (b1 & 127);
                let is_ctrl = (opcode >= 8);
                if (!(rsv == 0)) {
                    acr_ws::WsFrameRes::WsFrameProtoErr(1002, "non-zero RSV bits", buf1)
                } else if (!al_truthy(ws_valid_opcode_p(opcode))) {
                    acr_ws::WsFrameRes::WsFrameProtoErr(1002, "unsupported opcode", buf1)
                } else if (al_truthy(is_ctrl) && (!al_truthy(fin))) {
                    acr_ws::WsFrameRes::WsFrameProtoErr(1002, "fragmented control frame", buf1)
                } else if (al_truthy(is_ctrl) && (len7 > 125)) {
                    acr_ws::WsFrameRes::WsFrameProtoErr(1002, "control frame payload > 125", buf1)
                } else if ((!al_truthy(is_client)) && (!al_truthy(masked))) {
                    acr_ws::WsFrameRes::WsFrameProtoErr(1002, "unmasked client frame", buf1)
                } else if (al_truthy(is_client) && al_truthy(masked)) {
                    acr_ws::WsFrameRes::WsFrameProtoErr(1002, "masked server frame", buf1)
                } else if (len7 <= 125) {
                    if (len7 > max_frame_bytes) {
                        acr_ws::WsFrameRes::WsFrameProtoErr(1009, "frame exceeds max-frame-bytes", buf1)
                    } else {
                        read_frame_payload(fd, buf1, fin, rsv, opcode, masked, len7, timeout_ms)
                    }
                } else if (len7 == 126) {
                    match read_exact_buf(fd, buf1, 2, timeout_ms) {
                        acr_ws::WsExactRes::WsExactOk(ext2, buf2) => {
                            let plen = u16_be_at(ext2, 0);
                            if (plen < 126) {
                                acr_ws::WsFrameRes::WsFrameProtoErr(1002, "non-minimal 16-bit payload length", buf2)
                            } else if (plen > max_frame_bytes) {
                                acr_ws::WsFrameRes::WsFrameProtoErr(1009, "frame exceeds max-frame-bytes", buf2)
                            } else {
                                read_frame_payload(fd, buf2, fin, rsv, opcode, masked, plen, timeout_ms)
                            }
                        }
                        _ => {
                            acr_ws::WsFrameRes::WsFrameEof
                        }
                    }
                } else {
                    match read_exact_buf(fd, buf1, 8, timeout_ms) {
                        acr_ws::WsExactRes::WsExactOk(ext8, buf2) => {
                            let hi = u32_be_at(ext8, 0);
                            let lo = u32_be_at(ext8, 4);
                            let max_hi = (max_frame_bytes >> 32);
                            let max_lo = (max_frame_bytes & 4294967295);
                            if (!((hi & 2147483648) == 0)) {
                                acr_ws::WsFrameRes::WsFrameProtoErr(1002, "64-bit payload length has MSB set", buf2)
                            } else if ((hi == 0) && (lo < 65536)) {
                                acr_ws::WsFrameRes::WsFrameProtoErr(1002, "non-minimal 64-bit payload length", buf2)
                            } else if ((hi > max_hi) || ((hi == max_hi) && (lo > max_lo))) {
                                acr_ws::WsFrameRes::WsFrameProtoErr(1009, "frame exceeds max-frame-bytes", buf2)
                            } else {
                                let plen = (al_wrap((hi << 32)) | lo);
                                read_frame_payload(fd, buf2, fin, rsv, opcode, masked, plen, timeout_ms)
                            }
                        }
                        _ => {
                            acr_ws::WsFrameRes::WsFrameEof
                        }
                    }
                }
            }
        }
    }

    /// Discard writer acknowledgements left over from an earlier timed-out request (requests are synchronous).
    // local
    // !caps: !actors
    fn ws_flush_write_acks() -> bool {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ws::WsWriterReply::WsWriteAck(_, _, _) => {
                        ws_flush_write_acks()
                    }
                }
            }
        }
    }

    /// Synchronously request writer actor to transmit one frame, returning t on success.
    // local
    // !caps: !actors
    fn writer_send_frame(writer: Pid<WsWriterCmd>, opcode: i64, fin: bool, payload: String) -> bool {
        ws_flush_write_acks();
        let me = self_();
        send(writer, acr_ws::WsWriterCmd::WsWriteFrame(me, opcode, fin, payload));
        let __xar_msg = recv_timeout(30000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ws::WsWriterReply::WsWriteAck(from, ok, _) if (from == writer) => {
                        ok
                    }
                    _ => None
                }
            }
        }
    }

    /// Synchronously request writer actor to send a Close frame (at most once), returning WsWriterReply.
    // local
    // !caps: !actors
    fn writer_send_close_ack(writer: Pid<WsWriterCmd>, code: i64, reason: String, shutdown_fd: bool) -> WsWriterReply {
        ws_flush_write_acks();
        let me = self_();
        send(writer, acr_ws::WsWriterCmd::WsWriteClose(me, code, reason, shutdown_fd));
        let __xar_msg = recv_timeout(15000); // recv-match
        match __xar_msg {
            None => {
                acr_ws::WsWriterReply::WsWriteAck(writer, None, true)
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ws::WsWriterReply::WsWriteAck(from, ok, already) if (from == writer) => {
                        acr_ws::WsWriterReply::WsWriteAck(from, ok, already)
                    }
                    _ => None
                }
            }
        }
    }

    /// Synchronously request writer actor to send a Close frame (at most once), returning t on success.
    // local
    // !caps: !actors
    fn writer_send_close(writer: Pid<WsWriterCmd>, code: i64, reason: String, shutdown_fd: bool) -> bool {
        match writer_send_close_ack(writer, code, reason, shutdown_fd) {
            acr_ws::WsWriterReply::WsWriteAck(_, ok, _) => {
                ok
            }
        }
    }

    /// Dedicated per-connection writer actor serializing all outgoing frames and close handshake on fd.
    // local
    // !caps: (!io !fs-ro !actors)
    fn ws_writer_loop(fd: i64, is_client: bool, write_tmo: i64, close_sent: bool, fd_closed: bool, owner: Option<Pid<WsConnReply>>) -> Symbol {
        let wself = self_();
        let __xar_msg = recv(); // recv-match
        if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|p, reason| ((!owner.is_none()) && (p == owner)))(head(tail(__xar_msg)), head(tail(tail(__xar_msg))))) {
            let p = head(tail(__xar_msg));
            let reason = head(tail(tail(__xar_msg)));
            if (al_eq(reason, sym("normal")) && (!al_truthy(fd_closed))) {
                net::acr_tcp_close(fd);
            }
            sym("owner-down")
        } else if matches!(__xar_msg, acr_ws::WsWriterCmd::WsWriteFrame(..)) {
            let reply_to = __xar_msg.reply_to;
            let opcode = __xar_msg.opcode;
            let fin = __xar_msg.fin;
            let payload = __xar_msg.payload;
            if (al_truthy(close_sent) || al_truthy(fd_closed)) {
                send(reply_to, acr_ws::WsWriterReply::WsWriteAck(wself, None, true));
                ws_writer_loop(fd, is_client, write_tmo, close_sent, fd_closed, owner)
            } else {
                let mask4 = (if al_truthy(is_client) { acr_ws_rand_bytes(4) } else { "" });
                let wire = encode_ws_frame(opcode, fin, is_client, mask4, payload);
                let ok = tcp_write_all(fd, wire, write_tmo);
                send(reply_to, acr_ws::WsWriterReply::WsWriteAck(wself, ok, None));
                ws_writer_loop(fd, is_client, write_tmo, close_sent, fd_closed, owner)
            }
        } else if matches!(__xar_msg, acr_ws::WsWriterCmd::WsWriteClose(..)) {
            let reply_to = __xar_msg.reply_to;
            let code = __xar_msg.code;
            let reason = __xar_msg.reason;
            let shutdown_fd = __xar_msg.shutdown_fd;
            let already = close_sent;
            let ok = if (al_truthy(close_sent) || al_truthy(fd_closed)) {
                true
            } else {
                {
                    let payload = encode_close_payload(code, reason);
                    let mask4 = (if al_truthy(is_client) { acr_ws_rand_bytes(4) } else { "" });
                    let wire = encode_ws_frame(8, true, is_client, mask4, payload);
                    tcp_write_all(fd, wire, write_tmo)
                }
            };
            let _cl = if (al_truthy(shutdown_fd) && (!al_truthy(fd_closed))) {
                net::acr_tcp_close(fd)
            } else {
                None
            };
            let next_closed = (if al_truthy(fd_closed) { fd_closed } else { shutdown_fd });
            send(reply_to, acr_ws::WsWriterReply::WsWriteAck(wself, ok, already));
            ws_writer_loop(fd, is_client, write_tmo, true, next_closed, owner)
        } else if matches!(__xar_msg, acr_ws::WsWriterCmd::WsWriterStop(..)) {
            let reply_to = __xar_msg.reply_to;
            if (!al_truthy(fd_closed)) {
                net::acr_tcp_close(fd);
            }
            send(reply_to, acr_ws::WsWriterReply::WsWriteAck(wself, true, true));
            sym("stopped")
        } else {
            ws_writer_loop(fd, is_client, write_tmo, close_sent, fd_closed, owner)
        }
    }

    /// Read one complete WebSocket message (handling fragmentation, auto-Pong on Ping, and Close reply).
    // local
    // !caps: (!io !actors)
    fn ws_read_message_loop(fd: i64, buf: String, is_client: bool, max_frame_bytes: i64, timeout_ms: i64, writer: Pid<WsWriterCmd>, frag_op: i64, frag_len: i64, frag_parts: Vec<String>) -> WsReadStep {
        match read_one_frame(fd, buf, is_client, max_frame_bytes, timeout_ms) {
            acr_ws::WsFrameRes::WsFrameTimeout => {
                if (frag_op == 0) {
                    make_wsreadstep(None, buf, None)
                } else {
                    make_wsreadstep(None, "", true)
                }
            }
            acr_ws::WsFrameRes::WsFrameEof => {
                make_wsreadstep(None, "", true)
            }
            acr_ws::WsFrameRes::WsFrameProtoErr(code, detail, buf1) => {
                writer_send_close(writer, code, detail, None);
                make_wsreadstep(make_wsmessage(sym("error"), detail, code), buf1, true)
            }
            acr_ws::WsFrameRes::WsFrameOk(fin, _rsv, opcode, _masked, payload, buf1) => {
                if (opcode == 9) {
                    writer_send_frame(writer, 10, true, payload);
                    ws_read_message_loop(fd, buf1, is_client, max_frame_bytes, timeout_ms, writer, frag_op, frag_len, frag_parts)
                } else if (opcode == 10) {
                    if (frag_op > 0) {
                        ws_read_message_loop(fd, buf1, is_client, max_frame_bytes, timeout_ms, writer, frag_op, frag_len, frag_parts)
                    } else {
                        make_wsreadstep(make_wsmessage(sym("pong"), payload, 0), buf1, None)
                    }
                } else if (opcode == 8) {
                    let plen = payload.len();
                    if (plen == 0) {
                        writer_send_close(writer, 0, "", None);
                        make_wsreadstep(make_wsmessage(sym("close"), "", 1005), buf1, true)
                    } else if (plen == 1) {
                        writer_send_close(writer, 1002, "invalid close payload length", None);
                        make_wsreadstep(make_wsmessage(sym("error"), "invalid close payload length", 1002), buf1, true)
                    } else {
                        let code = u16_be_at(payload, 0);
                        let reason = if (plen > 2) {
                            (&payload[2..plen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                        } else {
                            ""
                        };
                        if (!al_truthy(ws_valid_close_code_p(code))) {
                            writer_send_close(writer, 1002, "invalid close status code", None);
                            make_wsreadstep(make_wsmessage(sym("error"), "invalid close status code", 1002), buf1, true)
                        } else if (!al_truthy(ws_valid_utf8_p(reason))) {
                            writer_send_close(writer, 1007, "invalid UTF-8 in close reason", None);
                            make_wsreadstep(make_wsmessage(sym("error"), "invalid UTF-8 in close reason", 1007), buf1, true)
                        } else {
                            writer_send_close(writer, code, reason, None);
                            make_wsreadstep(make_wsmessage(sym("close"), reason, code), buf1, true)
                        }
                    }
                } else if (opcode == 0) {
                    if (frag_op == 0) {
                        writer_send_close(writer, 1002, "unexpected continuation frame", None);
                        make_wsreadstep(make_wsmessage(sym("error"), "unexpected continuation frame", 1002), buf1, true)
                    } else if (payload.len() > al_wrap((max_frame_bytes - frag_len))) {
                        writer_send_close(writer, 1009, "fragmented message exceeds max-frame-bytes", None);
                        make_wsreadstep(
                            make_wsmessage(sym("error"), "fragmented message exceeds max-frame-bytes", 1009),
                            buf1,
                            true
                        )
                    } else {
                        let parts1 = (if (payload.len() == 0) { frag_parts } else { cons(payload, frag_parts) });
                        if al_truthy(fin) {
                            let full = bytes_concat(reverse(parts1));
                            if ((frag_op == 1) && (!al_truthy(ws_valid_utf8_p(full)))) {
                                writer_send_close(writer, 1007, "invalid UTF-8 in text message", None);
                                make_wsreadstep(make_wsmessage(sym("error"), "invalid UTF-8 in text message", 1007), buf1, true)
                            } else {
                                let kind = (if (frag_op == 1) { sym("text") } else { sym("binary") });
                                make_wsreadstep(make_wsmessage(kind, full, 0), buf1, None)
                            }
                        } else {
                            ws_read_message_loop(fd, buf1, is_client, max_frame_bytes, timeout_ms, writer, frag_op, al_wrap((frag_len + payload.len())), parts1)
                        }
                    }
                } else {
                    if (frag_op > 0) {
                        writer_send_close(writer, 1002, "data frame interleaved in fragmented message", None);
                        make_wsreadstep(
                            make_wsmessage(sym("error"), "data frame interleaved in fragmented message", 1002),
                            buf1,
                            true
                        )
                    } else if al_truthy(fin) {
                        if ((opcode == 1) && (!al_truthy(ws_valid_utf8_p(payload)))) {
                            writer_send_close(writer, 1007, "invalid UTF-8 in text frame", None);
                            make_wsreadstep(make_wsmessage(sym("error"), "invalid UTF-8 in text frame", 1007), buf1, true)
                        } else {
                            let kind = (if (opcode == 1) { sym("text") } else { sym("binary") });
                            make_wsreadstep(make_wsmessage(kind, payload, 0), buf1, None)
                        }
                    } else {
                        ws_read_message_loop(fd, buf1, is_client, max_frame_bytes, timeout_ms, writer, opcode, payload.len(), (if (payload.len() == 0) { None } else { vec![payload] }))
                    }
                }
            }
        }
    }

    /// After this side sent Close, keep reading (discarding in-flight data and Pong messages) until the
    /// peer's Close, a protocol error, EOF, or the shared deadline; returns the terminating message or nil.
    // local
    // !caps: (!io !actors)
    fn ws_drain_close_loop(fd: i64, buf: String, is_client: bool, max_frame_bytes: i64, writer: Pid<WsWriterCmd>, deadline_ns: i64) -> Option<WsMessage> {
        let rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000);
        if (rem_ms <= 0) {
            None
        } else {
            let step = ws_read_message_loop(fd, buf, is_client, max_frame_bytes, rem_ms, writer, 0, 0, None);
            let msg = wsreadstep_msg(step);
            if (msg.is_none() || al_truthy(wsreadstep_terminal(step))) {
                msg
            } else if (al_eq(wsmessage_kind(msg), sym("close")) || al_eq(wsmessage_kind(msg), sym("error"))) {
                msg
            } else {
                ws_drain_close_loop(fd, wsreadstep_next_buf(step), is_client, max_frame_bytes, writer, deadline_ns)
            }
        }
    }

    /// Dedicated per-connection reader actor owning the leftover byte buffer and reassembly state.
    /// Also collects the writer acknowledgements for the auto-Pong and Close frames it drives.
    // local
    // !caps: (!io !actors)
    fn ws_reader_loop(fd: i64, buf: String, is_client: bool, max_frame_bytes: i64, writer: Pid<WsWriterCmd>, closed: bool, owner: Option<Pid<WsConnReply>>) -> Symbol {
        let rself = self_();
        let __xar_msg = recv(); // recv-match
        if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|p| ((!owner.is_none()) && (p == owner)))(head(tail(__xar_msg)))) {
            let p = head(tail(__xar_msg));
            sym("owner-down")
        } else if matches!(__xar_msg, acr_ws::WsReaderCmd::WsReadMsg(..)) {
            let reply_to = __xar_msg.reply_to;
            let timeout_ms = __xar_msg.timeout_ms;
            if al_truthy(closed) {
                send(reply_to, acr_ws::WsReaderReply::WsReadAns(rself, None));
                ws_reader_loop(fd, "", is_client, max_frame_bytes, writer, true, owner)
            } else {
                let step = ws_read_message_loop(fd, buf, is_client, max_frame_bytes, timeout_ms, writer, 0, 0, None);
                let msg = wsreadstep_msg(step);
                let buf1 = wsreadstep_next_buf(step);
                let is_term = wsreadstep_terminal(step);
                send(reply_to, acr_ws::WsReaderReply::WsReadAns(rself, msg));
                ws_reader_loop(fd, (if al_truthy(is_term) { "" } else { buf1 }), is_client, max_frame_bytes, writer, is_term, owner)
            }
        } else if matches!(__xar_msg, acr_ws::WsReaderCmd::WsReaderDrainClose(..)) {
            let reply_to = __xar_msg.reply_to;
            let timeout_ms = __xar_msg.timeout_ms;
            if al_truthy(closed) {
                send(reply_to, acr_ws::WsReaderReply::WsReadAns(rself, None));
                sym("stopped")
            } else {
                let msg = ws_drain_close_loop(fd, buf, is_client, max_frame_bytes, writer, (sys_time_ns() + (timeout_ms * 1000000)));
                send(reply_to, acr_ws::WsReaderReply::WsReadAns(rself, msg));
                sym("stopped")
            }
        } else if matches!(__xar_msg, acr_ws::WsReaderCmd::WsReaderStop(..)) {
            let reply_to = __xar_msg.reply_to;
            send(reply_to, acr_ws::WsReaderReply::WsReadAns(rself, None));
            sym("stopped")
        } else {
            ws_reader_loop(fd, buf, is_client, max_frame_bytes, writer, closed, owner)
        }
    }

    /// Construct a WsConn spawning its dedicated writer and reader green actors (monitoring owner when set).
    // local
    // !caps: (!io !fs-ro !actors)
    fn ws_make_conn(fd: i64, is_client: bool, opts: WsOpts, leftover: String, path: String, headers: HashMap<String, String>, owner: Option<Pid<WsConnReply>>) -> WsConn {
        let max_fb = wsopts_max_frame_bytes(opts);
        let rd_tmo = wsopts_read_timeout_ms(opts);
        let wr_tmo = wsopts_write_timeout_ms(opts);
        let writer = spawn(
            (|| {
                if (!owner.is_none()) {
                    monitor(owner);
                }
                ws_writer_loop(fd, is_client, wr_tmo, None, None, owner)
            }),
            None
        );
        let reader = spawn(
            (|| {
                if (!owner.is_none()) {
                    monitor(owner);
                }
                ws_reader_loop(fd, leftover, is_client, max_fb, writer, None, owner)
            }),
            None
        );
        make_wsconn(fd, is_client, max_fb, rd_tmo, writer, reader, path, headers)
    }

    /// Return default WebSocket options (4 MiB max frame/message size, 30s read, 15s write, 200ms accept poll).
    pub fn acr_ws_default_opts() -> WsOpts {
        make_wsopts(4194304, 30000, 15000, 200)
    }

    /// Send an HTTP error response on a failed WebSocket Upgrade handshake.
    // local
    // !caps: !io
    fn send_upgrade_reject(fd: i64, status_line: String, body: String, tmo: i64) -> bool {
        let wire = concat(status_line, "Content-Type: text/plain\r\n", "Content-Length: ", body.len().to_string(), "\r\n", "Connection: close\r\n\r\n", body);
        tcp_write_all(fd, wire, tmo)
    }

    /// Validate an HTTP/1.1 Upgrade request line "GET <path> HTTP/1.1", returning (? path).
    // local
    fn parse_ws_req_line(line: String) -> Option<String> {
        let sp1 = bytes_find_byte(line, 0, 32);
        if (sp1 <= 0) {
            None
        } else {
            let sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32);
            if ((sp2 <= al_wrap((sp1 + 1))) || (al_wrap((sp2 + 1)) >= line.len())) {
                None
            } else {
                let method = (&line[0..sp1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let target = (&line[al_wrap((sp1 + 1))..sp2] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                let ver = (&line[al_wrap((sp2 + 1))..line.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                if ((method == "GET") && (ver == "HTTP/1.1") && al_truthy(wire_atom_p(target))) {
                    target
                } else {
                    None
                }
            }
        }
    }

    /// Return t if Host header value is non-empty, trimmed, and free of whitespace, CR, LF, or control bytes.
    // local
    fn ws_valid_host_p(host: String) -> bool {
        let trimmed = trim_ows(host);
        if (trimmed.len() > 0) {
            (if (trimmed == host) { wire_atom_p(trimmed) } else { None })
        } else {
            None
        }
    }

    /// Internal HTTP/1.1 Upgrade handshake allowing server connections to bind reader/writer lifetime to owner.
    // local
    // !caps: (!io !fs-ro !actors)
    fn ws_upgrade_impl(fd: i64, opts: WsOpts, owner: Option<Pid<WsConnReply>>) -> Option<WsConn> {
        let rd_tmo = wsopts_read_timeout_ms(opts);
        let wr_tmo = wsopts_write_timeout_ms(opts);
        match read_http_hdr_block(fd, "", 16384, rd_tmo, 0) {
            acr_ws::WsHdrReadRes::WsHdrErr(_, _) => {
                None
            }
            acr_ws::WsHdrReadRes::WsHdrOk(block, rest) => {
                let blen = block.len();
                let first_crlf = string_find(block, "\r\n", 0);
                let rline = if (first_crlf >= 0) {
                    (&block[0..first_crlf] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    block
                };
                let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { blen });
                let path = (if al_truthy(head_framing_ok_p(block)) { parse_ws_req_line(rline) } else { None });
                let hdrs = (if path.is_none() { None } else { parse_headers_loop(block, hdr_start, blen, HashMap::new()) });
                if (path.is_none() || hdrs.is_none()) {
                    send_upgrade_reject(fd, "HTTP/1.1 400 Bad Request\r\n", "Bad WebSocket Upgrade Request", wr_tmo);
                    None
                } else if (!(al_map_get_or(hdrs, "sec-websocket-version", "") == "13")) {
                    send_upgrade_reject(fd, "HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n", "Unsupported WebSocket Version", wr_tmo);
                    None
                } else if (!(al_truthy(ws_valid_host_p(al_map_get_or(hdrs, "host", ""))) &&
                    al_truthy(header_has_token_ci(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
                    al_truthy(header_has_token_ci(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
                    al_truthy(ws_valid_client_key_p(al_map_get_or(hdrs, "sec-websocket-key", ""))))) {
                    send_upgrade_reject(fd, "HTTP/1.1 400 Bad Request\r\n", "Missing or Invalid WebSocket Headers", wr_tmo);
                    None
                } else {
                    let accept = acr_ws_accept_key(hdrs.get("sec-websocket-key"));
                    let resp = concat("HTTP/1.1 101 Switching Protocols\r\n", "Upgrade: websocket\r\n", "Connection: Upgrade\r\n", "Sec-WebSocket-Accept: ", accept, "\r\n\r\n");
                    if (!(al_truthy(tcp_write_all(fd, resp, wr_tmo)))) {
                        None
                    } else {
                        ws_make_conn(fd, None, opts, rest, path, hdrs, owner)
                    }
                }
            }
        }
    }

    /// Upgrade an already-accepted TCP socket fd via RFC 6455 HTTP/1.1 Upgrade handshake.
    /// Returns WsConn on success, or sends 400/426 and returns nil on invalid handshake.
    // !caps: (!io !fs-ro !actors)
    pub fn acr_ws_upgrade(fd: i64, opts: WsOpts) -> Option<WsConn> {
        ws_upgrade_impl(fd, opts, None)
    }

    /// Validate HTTP/1.1 101 Switching Protocols response status line.
    // local
    fn ws_status_101_p(line: String) -> bool {
        let sp1 = bytes_find_byte(line, 0, 32);
        if (sp1 <= 0) {
            None
        } else {
            let ver = (&line[0..sp1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let sp2 = bytes_find_byte(line, al_wrap((sp1 + 1)), 32);
            let code = if (sp2 >= 0) {
                (&line[al_wrap((sp1 + 1))..sp2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                (&line[al_wrap((sp1 + 1))..line.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            };
            ((ver == "HTTP/1.1") && (code == "101"))
        }
    }

    /// Connect as a WebSocket client to host:port at path with custom WsOpts.
    /// Generates a cryptographic 16-byte Sec-WebSocket-Key and verifies 101 + Sec-WebSocket-Accept exact match.
    // !caps: (!io !fs-ro !actors)
    pub fn acr_ws_connect_opts(host: String, port: i64, path: String, opts: WsOpts) -> Option<WsConn> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        let rd_tmo = wsopts_read_timeout_ms(opts);
        let wr_tmo = wsopts_write_timeout_ms(opts);
        if (!(al_truthy(wire_atom_p(host)) && al_truthy(wire_atom_p(req_path)))) {
            None
        } else {
            let fd = net::acr_tcp_connect_opt(host, port, rd_tmo);
            if fd.is_none() {
                None
            } else {
                let nonce16 = acr_ws_rand_bytes(16);
                let ws_key = acr_ws_base64_encode(nonce16);
                let expected_accept = acr_ws_accept_key(ws_key);
                let req = concat("GET ", req_path, " HTTP/1.1\r\n", "Host: ", host, ":", port.to_string(), "\r\n", "Upgrade: websocket\r\n", "Connection: Upgrade\r\n", "Sec-WebSocket-Key: ", ws_key, "\r\n", "Sec-WebSocket-Version: 13\r\n\r\n");
                if (!(al_truthy(tcp_write_all(fd, req, wr_tmo)))) {
                    net::acr_tcp_close(fd);
                    None
                } else {
                    match read_http_hdr_block(fd, "", 16384, rd_tmo, 0) {
                        acr_ws::WsHdrReadRes::WsHdrErr(_, _) => {
                            net::acr_tcp_close(fd);
                            None
                        }
                        acr_ws::WsHdrReadRes::WsHdrOk(block, rest) => {
                            let blen = block.len();
                            let first_crlf = string_find(block, "\r\n", 0);
                            let sline = if (first_crlf >= 0) {
                                (&block[0..first_crlf] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                            } else {
                                block
                            };
                            let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { blen });
                            let hdrs = if (al_truthy(head_framing_ok_p(block)) && al_truthy(ws_status_101_p(sline))) {
                                parse_headers_loop(block, hdr_start, blen, HashMap::new())
                            } else {
                                None
                            };
                            if ((!hdrs.is_none()) &&
                                al_truthy(header_has_token_ci(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
                                al_truthy(header_has_token_ci(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
                                (!hdrs.contains_key("sec-websocket-protocol")) &&
                                (!hdrs.contains_key("sec-websocket-extensions")) &&
                                al_truthy(bytes_ct_eq(al_map_get_or(hdrs, "sec-websocket-accept", ""), expected_accept))) {
                                ws_make_conn(fd, true, opts, rest, req_path, hdrs, None)
                            } else {
                                net::acr_tcp_close(fd);
                                None
                            }
                        }
                    }
                }
            }
        }
    }

    /// Connect as a WebSocket client to host:port at path using default WsOpts.
    // !caps: (!io !fs-ro !actors)
    pub fn acr_ws_connect(host: String, port: i64, path: String) -> Option<WsConn> {
        acr_ws_connect_opts(host, port, path, acr_ws_default_opts())
    }

    /// Send a complete RFC 6455 text frame (opcode 0x1, FIN=1), rejecting invalid UTF-8 and returning t on success.
    // !caps: !actors
    pub fn acr_ws_send_text(conn: WsConn, text: String) -> bool {
        if (!al_truthy(ws_valid_utf8_p(text))) {
            None
        } else {
            writer_send_frame(wsconn_writer(conn), 1, true, text)
        }
    }

    /// Send a complete RFC 6455 binary frame (opcode 0x2, FIN=1), returning t on success.
    // !caps: !actors
    pub fn acr_ws_send_binary(conn: WsConn, data: String) -> bool {
        writer_send_frame(wsconn_writer(conn), 2, true, data)
    }

    /// Send an individual data or continuation frame (opcode 0x0/0x1/0x2, explicit fin flag).
    // !caps: !actors
    pub fn acr_ws_send_fragment(conn: WsConn, opcode: i64, fin: bool, payload: String) -> bool {
        if (!((opcode == 0) || (opcode == 1) || (opcode == 2))) {
            None
        } else if ((opcode == 1) && al_truthy(fin) && (!al_truthy(ws_valid_utf8_p(payload)))) {
            None
        } else {
            writer_send_frame(wsconn_writer(conn), opcode, fin, payload)
        }
    }

    /// Send an RFC 6455 Ping control frame (opcode 0x9, payload <= 125 bytes), returning t on success.
    // !caps: !actors
    pub fn acr_ws_ping(conn: WsConn, payload: String) -> bool {
        if (payload.len() > 125) {
            None
        } else {
            writer_send_frame(wsconn_writer(conn), 9, true, payload)
        }
    }

    /// Discard reader answers left over from an earlier call; receives are synchronous, so none are current.
    // local
    // !caps: !actors
    fn ws_flush_read_answers() -> bool {
        let __xar_msg = recv_timeout(0); // recv-match
        match __xar_msg {
            None => {
                true
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_ws::WsReaderReply::WsReadAns(_, _) => {
                        ws_flush_read_answers()
                    }
                }
            }
        }
    }

    /// Retire a reader that missed its answer deadline: kill it, wait for its 'down so it can send nothing
    /// more, then drop any answer it sent meanwhile, so a late answer can never satisfy a later receive.
    // local
    // !caps: !actors
    fn ws_abandon_reader(reader: Pid<WsReaderCmd>) -> bool {
        monitor(reader);
        sup::exit_actor(reader, sym("kill"));
        {
            let __xar_msg = recv_timeout(1000); // recv-match
            match __xar_msg {
                None => {
                    None;
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == reader))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        true;
                    }
                }
            }
        }
        ws_flush_read_answers()
    }

    /// Receive the next WebSocket message with explicit timeout-ms (handling fragmentation and Ping->Pong).
    /// Returns WsMessage on data/pong/close/protocol-error, or nil on EOF/timeout. A reader that does not
    /// answer within timeout-ms + 5 s is killed, so the connection then reads as closed.
    // !caps: !actors
    pub fn acr_ws_recv_timeout(conn: WsConn, timeout_ms: i64) -> Option<WsMessage> {
        let me = self_();
        let reader = wsconn_reader(conn);
        ws_flush_read_answers();
        send(reader, acr_ws::WsReaderCmd::WsReadMsg(me, timeout_ms));
        if (timeout_ms < 0) {
            let __xar_msg = recv(); // recv-match
            match __xar_msg {
                acr_ws::WsReaderReply::WsReadAns(from, msg) if (from == reader) => {
                    msg
                }
                _ => None
            }
        } else {
            let __xar_msg = recv_timeout(al_wrap((timeout_ms + 5000))); // recv-match
            match __xar_msg {
                None => {
                    ws_abandon_reader(reader);
                    None
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_ws::WsReaderReply::WsReadAns(from, msg) if (from == reader) => {
                            msg
                        }
                        _ => None
                    }
                }
            }
        }
    }

    /// Receive the next WebSocket message using the connection's configured read timeout.
    // !caps: !actors
    pub fn acr_ws_recv(conn: WsConn) -> Option<WsMessage> {
        acr_ws_recv_timeout(conn, wsconn_timeout_ms(conn))
    }

    /// Abandon a wedged Close handshake: kill the reader (and with it any TLS pump) and queue WsWriterStop,
    /// which the writer runs as soon as its bounded in-progress write returns, closing the socket exactly once.
    // local
    // !caps: !actors
    fn ws_force_teardown(conn: WsConn) -> bool {
        let me = self_();
        let writer = wsconn_writer(conn);
        let reader = wsconn_reader(conn);
        sup::exit_actor(reader, sym("kill"));
        send(writer, acr_ws::WsWriterCmd::WsWriterStop(me));
        {
            let __xar_msg = recv_timeout(1000); // recv-match
            match __xar_msg {
                None => {
                    None;
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == reader))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        true;
                    }
                }
            }
        }
        ws_flush_read_answers()
    }

    /// Perform a clean, idempotent RFC 6455 Close handshake (validating UTF-8 reason and wire close code),
    /// stop helper actors, drain monitor notices, and close fd. Returns nil for an invalid code/reason or
    /// when the writer could not finish within 5 s (the connection is then torn down forcibly).
    // !caps: !actors
    pub fn acr_ws_close(conn: WsConn, code: i64, reason: String) -> bool {
        if ((!al_truthy(ws_valid_utf8_p(reason))) ||
            ((code <= 0) && (reason.len() > 0)) ||
            ((code > 0) && (!al_truthy(ws_valid_close_code_p(code))))) {
            None
        } else {
            let me = self_();
            let writer = wsconn_writer(conn);
            let reader = wsconn_reader(conn);
            ws_flush_read_answers();
            ws_flush_write_acks();
            monitor(writer);
            monitor(reader);
            send(writer, acr_ws::WsWriterCmd::WsWriteClose(me, code, reason, None));
            let w_state = {
                let __xar_msg = recv_timeout(5000); // recv-match
                match __xar_msg {
                    None => {
                        sym("timeout")
                    }
                    Some(__xar_m) => {
                        if (matches!(__xar_m, acr_ws::WsWriterReply::WsWriteAck(..)) &&
                            (|from, already| (from == writer))(__xar_m.from, __xar_m.already_closed)) {
                            let from = __xar_m.from;
                            let already = __xar_m.already_closed;
                            if al_truthy(already) {
                                sym("already")
                            } else {
                                sym("sent")
                            }
                        } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                            (|p| (p == writer))(head(tail(__xar_m)))) {
                            let p = head(tail(__xar_m));
                            sym("dead")
                        } else {
                            None
                        }
                    }
                }
            };
            if al_eq(w_state, sym("dead")) {
                {
                    let __xar_msg = recv_timeout(50); // recv-match
                    match __xar_msg {
                        None => {
                            true;
                        }
                        Some(__xar_m) => {
                            if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                (|p| (p == reader))(head(tail(__xar_m)))) {
                                let p = head(tail(__xar_m));
                                true;
                            }
                        }
                    }
                }
                true
            } else if al_eq(w_state, sym("timeout")) {
                ws_force_teardown(conn);
                None
            } else {
                if al_eq(w_state, sym("sent")) {
                    send(reader, acr_ws::WsReaderCmd::WsReaderDrainClose(me, 500));
                } else {
                    send(reader, acr_ws::WsReaderCmd::WsReaderStop(me));
                }
                {
                    let answered = {
                        let __xar_msg = recv_timeout(1500); // recv-match
                        match __xar_msg {
                            None => {
                                None
                            }
                            Some(__xar_m) => {
                                if (matches!(__xar_m, acr_ws::WsReaderReply::WsReadAns(..)) &&
                                    (|from| (from == reader))(__xar_m.from)) {
                                    let from = __xar_m.from;
                                    true
                                } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                    (|p| (p == reader))(head(tail(__xar_m)))) {
                                    let p = head(tail(__xar_m));
                                    true
                                } else {
                                    None
                                }
                            }
                        }
                    };
                    if al_truthy(answered) {
                        None;
                    } else {
                        sup::exit_actor(reader, sym("kill"));
                    }
                }
                send(writer, acr_ws::WsWriterCmd::WsWriterStop(me));
                {
                    let __xar_msg = recv_timeout(2000); // recv-match
                    match __xar_msg {
                        None => {
                            None;
                        }
                        Some(__xar_m) => {
                            if (matches!(__xar_m, acr_ws::WsWriterReply::WsWriteAck(..)) &&
                                (|from| (from == writer))(__xar_m.from)) {
                                let from = __xar_m.from;
                                true;
                            } else if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                (|p| (p == writer))(head(tail(__xar_m)))) {
                                let p = head(tail(__xar_m));
                                true;
                            }
                        }
                    }
                }
                {
                    let __xar_msg = recv_timeout(200); // recv-match
                    match __xar_msg {
                        None => {
                            None;
                        }
                        Some(__xar_m) => {
                            if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                (|p| (p == writer))(head(tail(__xar_m)))) {
                                let p = head(tail(__xar_m));
                                true;
                            }
                        }
                    }
                }
                {
                    let __xar_msg = recv_timeout(200); // recv-match
                    match __xar_msg {
                        None => {
                            None;
                        }
                        Some(__xar_m) => {
                            if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                                (|p| (p == reader))(head(tail(__xar_m)))) {
                                let p = head(tail(__xar_m));
                                true;
                            }
                        }
                    }
                }
                ws_flush_read_answers();
                true
            }
        }
    }

    /// Per-connection green actor: performs Upgrade handshake, invokes user handler, and cleans up.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn ws_conn_actor<R>(cfd: i64, handler: impl Fn(WsConn) -> R, opts: WsOpts, reaper: Pid<WsReaperMsg>) -> Symbol {
        let conn = ws_upgrade_impl(cfd, opts, self_());
        if conn.is_none() {
            net::acr_tcp_close(cfd);
            send(reaper, acr_ws::WsReaperMsg::WsReaperClosed(self_()));
            sym("bad-upgrade")
        } else {
            send(reaper, acr_ws::WsReaperMsg::WsReaperTrack(self_(), wsconn_writer(conn), wsconn_reader(conn)));
            handler(conn);
            acr_ws_close(conn, 1000, "");
            send(reaper, acr_ws::WsReaperMsg::WsReaperClosed(self_()));
            sym("ok")
        }
    }

    /// Cleanly close socket fd and terminate helper actors when a WebSocket connection actor crashes.
    // local
    // !caps: (!io !actors)
    fn ws_reaper_cleanup(tr: WsConnTrack) -> bool {
        let w = wsconntrack_writer(tr);
        let r = wsconntrack_reader(tr);
        net::acr_tcp_close(wsconntrack_cfd(tr));
        if (!r.is_none()) {
            sup::exit_actor(r, sym("kill"));
        }
        if (!w.is_none()) {
            sup::exit_actor(w, sym("kill"));
        }
        true
    }

    /// Close every active connection socket, monitor helper actors, kill all active actors, and return the
    /// grouped set of handles still owing a 'down notice.
    // local
    // !caps: (!io !actors)
    fn ws_reaper_kill_all(active: HashMap<Pid<WsConnReply>, WsConnTrack>, pids: Vec<Pid<WsConnReply>>, pending: WsPendingDowns) -> WsPendingDowns {
        if pids.is_none() {
            pending
        } else {
            let cpid = head(pids);
            let tr = active.get(cpid);
            let w = wsconntrack_writer(tr);
            let r = wsconntrack_reader(tr);
            let p1 = make_wspendingdowns(
                map_put(wspendingdowns_conns(pending), cpid, true),
                wspendingdowns_writers(pending),
                wspendingdowns_readers(pending)
            );
            let p2 = if (!r.is_none()) {
                {
                    monitor(r);
                    make_wspendingdowns(
                        wspendingdowns_conns(p1),
                        wspendingdowns_writers(p1),
                        map_put(wspendingdowns_readers(p1), r, true)
                    )
                }
            } else {
                p1
            };
            let p3 = if (!w.is_none()) {
                {
                    monitor(w);
                    make_wspendingdowns(
                        wspendingdowns_conns(p2),
                        map_put(wspendingdowns_writers(p2), w, true),
                        wspendingdowns_readers(p2)
                    )
                }
            } else {
                p2
            };
            net::acr_tcp_close(wsconntrack_cfd(tr));
            sup::exit_actor(cpid, sym("kill"));
            if (!r.is_none()) {
                sup::exit_actor(r, sym("kill"));
            }
            if (!w.is_none()) {
                sup::exit_actor(w, sym("kill"));
            }
            ws_reaper_kill_all(active, tail(pids), p3)
        }
    }

    /// Count of killed actors still owing a 'down notice across all three protocol maps.
    // local
    fn ws_pending_downs_count(pending: WsPendingDowns) -> i64 {
        al_wrap((wspendingdowns_conns(pending).len() + al_wrap((wspendingdowns_writers(pending).len() + wspendingdowns_readers(pending).len()))))
    }

    /// Wait for 'down from every killed connection/reader/writer actor (or deadline), cleaning up late arrivals.
    // local
    // !caps: (!io !actors)
    fn ws_reaper_await_downs(pending: WsPendingDowns, deadline_ns: i64) -> bool {
        if (ws_pending_downs_count(pending) == 0) {
            true
        } else {
            let rem_ms = al_div((deadline_ns - sys_time_ns()), 1000000);
            if (rem_ms <= 0) {
                None
            } else {
                let __xar_msg = recv_timeout(rem_ms); // recv-match
                match __xar_msg {
                    None => {
                        None
                    }
                    Some(__xar_m) => {
                        if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                            let p = head(tail(__xar_m));
                            ws_reaper_await_downs(if al_truthy(pidp(p)) {
                                {
                                    let cm = wspendingdowns_conns(pending);
                                    let wm = wspendingdowns_writers(pending);
                                    let rm = wspendingdowns_readers(pending);
                                    make_wspendingdowns(
                                        (if cm.contains_key(p) { map_del(cm, p) } else { cm }),
                                        (if wm.contains_key(p) { map_del(wm, p) } else { wm }),
                                        (if rm.contains_key(p) { map_del(rm, p) } else { rm })
                                    )
                                }
                            } else {
                                pending
                            }, deadline_ns)
                        } else if matches!(__xar_m, acr_ws::WsReaperMsg::WsReaperTrack(..)) {
                            let writer = __xar_m.writer;
                            let reader = __xar_m.reader;
                            monitor(reader);
                            monitor(writer);
                            sup::exit_actor(reader, sym("kill"));
                            sup::exit_actor(writer, sym("kill"));
                            ws_reaper_await_downs(make_wspendingdowns(
                                wspendingdowns_conns(pending),
                                map_put(wspendingdowns_writers(pending), writer, true),
                                map_put(wspendingdowns_readers(pending), reader, true)
                            ), deadline_ns)
                        } else if matches!(__xar_m, acr_ws::WsReaperMsg::WsReaperAccept(..)) {
                            let cfd = __xar_m.cfd;
                            net::acr_tcp_close(cfd);
                            ws_reaper_await_downs(pending, deadline_ns)
                        } else {
                            None
                        }
                    }
                }
            }
        }
    }

    /// Connection spawner & crash-cleanup reaper for supervised WebSocket servers.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn ws_reaper_loop<R>(handler: impl Fn(WsConn) -> R, opts: WsOpts, reaper_self: Pid<WsReaperMsg>, active: HashMap<Pid<WsConnReply>, WsConnTrack>) -> Symbol {
        let __xar_msg = recv(); // recv-match
        if (is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
            let cpid = head(tail(__xar_msg));
            let reason = head(tail(tail(__xar_msg)));
            if (al_truthy(pidp(cpid)) && active.contains_key(cpid)) {
                if (!(al_eq(reason, sym("normal")))) {
                    ws_reaper_cleanup(active.get(cpid));
                }
                ws_reaper_loop(handler, opts, reaper_self, map_del(active, cpid))
            } else {
                ws_reaper_loop(handler, opts, reaper_self, active)
            }
        } else if matches!(__xar_msg, acr_ws::WsReaperMsg::WsReaperAccept(..)) {
            let cfd = __xar_msg.cfd;
            let cpid = spawn(
                (|| {
                    ws_conn_actor(cfd, handler, opts, reaper_self)
                }),
                None
            );
            monitor(cpid);
            ws_reaper_loop(handler, opts, reaper_self, map_put(active, cpid, make_wsconntrack(cfd, None, None)))
        } else if matches!(__xar_msg, acr_ws::WsReaperMsg::WsReaperTrack(..)) {
            let cpid = __xar_msg.cpid;
            let writer = __xar_msg.writer;
            let reader = __xar_msg.reader;
            if active.contains_key(cpid) {
                let tr = active.get(cpid);
                ws_reaper_loop(handler, opts, reaper_self, map_put(active, cpid, make_wsconntrack(wsconntrack_cfd(tr), writer, reader)))
            } else {
                ws_reaper_loop(handler, opts, reaper_self, active)
            }
        } else if matches!(__xar_msg, acr_ws::WsReaperMsg::WsReaperClosed(..)) {
            let cpid = __xar_msg.cpid;
            ws_reaper_loop(handler, opts, reaper_self, (if active.contains_key(cpid) { map_del(active, cpid) } else { active }))
        } else if matches!(__xar_msg, acr_ws::WsReaperMsg::WsReaperStop(..)) {
            let reply_to = __xar_msg.reply_to;
            {
                let pending = ws_reaper_kill_all(active, map_keys(active), make_wspendingdowns(HashMap::new(), HashMap::new(), HashMap::new()));
                ws_reaper_await_downs(pending, (sys_time_ns() + 2000000000));
            }
            send(reply_to, acr_ws::WsReaperReply::WsReaperStopped(reaper_self));
            sym("stopped")
        } else {
            ws_reaper_loop(handler, opts, reaper_self, active)
        }
    }

    /// Supervised TCP accept loop forwarding each accepted socket to the WebSocket reaper.
    // local
    // !caps: (!io !actors)
    fn ws_accept_loop(lfd: i64, reaper: Pid<WsReaperMsg>, poll_ms: i64) -> Symbol {
        let cfd = net::acr_tcp_accept_opt(lfd, poll_ms);
        if (!cfd.is_none()) {
            send(reaper, acr_ws::WsReaperMsg::WsReaperAccept(cfd));
        }
        ws_accept_loop(lfd, reaper, poll_ms)
    }

    /// Start a supervised green-actor WebSocket server on port (0 = ephemeral) with custom WsOpts.
    // !caps: (!io !fs-ro !actors !e)
    pub fn acr_ws_serve_opts<R>(port: i64, handler: impl Fn(WsConn) -> R, opts: WsOpts) -> Option<WsServer> {
        let lp = net::acr_tcp_listen_opt(port);
        if lp.is_none() {
            None
        } else {
            let lfd = head(lp);
            let bound_port = tail(lp);
            let poll_ms = wsopts_accept_poll_ms(opts);
            let reaper = spawn(
                (|| {
                    ws_reaper_loop(handler, opts, self_(), HashMap::new())
                }),
                None
            );
            let specs = vec![
                sup::acr_child_spec(
                    sym("ws-listener"),
                    (|| {
                        ws_accept_loop(lfd, reaper, poll_ms)
                    })
                )
            ];
            let sup_pid: Pid<WsSupCmd> = sup::start_supervisor_typed_opts(sym("one-for-one"), specs, 100, 60);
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
            make_wsserver(lfd, bound_port, sup_pid, reaper)
        }
    }

    /// Start a supervised green-actor WebSocket server on port (0 = ephemeral) with default WsOpts.
    // !caps: (!io !fs-ro !actors !e)
    pub fn acr_ws_serve<R>(port: i64, handler: impl Fn(WsConn) -> R) -> Option<WsServer> {
        acr_ws_serve_opts(port, handler, acr_ws_default_opts())
    }

    /// Return the bound TCP port number of a running WebSocket server.
    pub fn acr_ws_port(srv: WsServer) -> i64 {
        wsserver_port(srv)
    }

    /// Cleanly stop a running WebSocket server: stop supervisor, close listener socket, stop reaper.
    // !caps: (!io !actors)
    pub fn acr_ws_stop(srv: WsServer) -> bool {
        let sup_pid = wsserver_sup(srv);
        let lfd = wsserver_lfd(srv);
        let reaper = wsserver_reaper(srv);
        let me = self_();
        send(sup_pid, cons(sym("stop"), cons(me, None)));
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
        send(reaper, acr_ws::WsReaperMsg::WsReaperStop(me));
        {
            let __xar_msg = recv_timeout(5000); // recv-match
            match __xar_msg {
                None => {
                    sym("timeout");
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_ws::WsReaperReply::WsReaperStopped(p) if (p == reaper) => {
                            sym("ok");
                        }
                        _ => {}
                    }
                }
            }
        }
        true
    }

    /// Result of reading an HTTP Upgrade header block from a TLS stream; both carry the latest TLS state.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WssTlsHdr {
        WssTlsHdrOk(tls::Tlsconnection, String, String),
        WssTlsHdrErr(tls::Tlsconnection, Symbol, String),
    }

    /// Result of parsing one WebSocket frame from buffered plaintext: bytes still needed past the offset,
    /// a complete frame and the bytes it used, or a protocol error with its close code.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WssParse {
        WssParseNeed(i64),
        WssParseFrame(bool, i64, String, i64),
        WssParseErr(i64, String),
    }

    /// Messages accepted by a WSS TLS pump actor: credits returned by the reader as it consumes chunks.
    #[derive(Debug, Clone, PartialEq)]
    pub enum WssPumpCmd {
        WssPumpCredit(i64),
    }

    /// WSS reader buffering state: plaintext buf from off, unjoined chunks (newest first) with their byte
    /// count, bytes needed for progress, fragmented-message reassembly, pump EOF / terminal flags, and the
    /// auto-Pong window: whether a Pong awaits the writer's acknowledgement, and the latest unanswered Ping.
    pub struct WssRd {
        pub buf: String,
        pub off: i64,
        pub pend: Vec<String>,
        pub pend_len: i64,
        pub need: i64,
        pub frag_op: i64,
        pub frag_len: i64,
        pub frag_parts: Vec<String>,
        pub frag_count: i64,
        pub eof: bool,
        pub closed: bool,
        pub pong_out: bool,
        pub pong_pend: Option<String>,
    }

    pub fn make_wssrd(buf: String, off: i64, pend: Vec<String>, pend_len: i64, need: i64, frag_op: i64, frag_len: i64, frag_parts: Vec<String>, frag_count: i64, eof: bool, closed: bool, pong_out: bool, pong_pend: Option<String>) -> WssRd {
        WssRd { buf, off, pend, pend_len, need, frag_op, frag_len, frag_parts, frag_count, eof, closed, pong_out, pong_pend }
    }

    /// One reader step: the updated buffering state and the message to deliver (nil on timeout or EOF).
    pub struct WssRdOut {
        pub st: WssRd,
        pub msg: Option<WsMessage>,
    }

    pub fn make_wssrdout(st: WssRd, msg: Option<WsMessage>) -> WssRdOut {
        WssRdOut { st, msg }
    }

    /// Extract the underlying TCP socket descriptor from a TLSConnection.
    // local
    fn wss_tls_fd(conn: tls::Tlsconnection) -> i64 {
        let __xar_m = conn;
        if false {
            f
        } else {
            None
        }
    }

    /// Traffic secret protecting records this endpoint receives; it changes whenever the peer's KeyUpdate
    /// is applied, which lets the pump notice an update the writer may owe.
    // local
    fn wss_peer_secret(conn: tls::Tlsconnection) -> String {
        let __xar_m = conn;
        if false {
            if al_truthy(client) {
                s_secret
            } else {
                c_secret
            }
        } else {
            None
        }
    }

    /// True when the TLS state records that this endpoint owes the peer a KeyUpdate.
    // local
    fn wss_update_owed_p(conn: tls::Tlsconnection) -> bool {
        tls::acr_tls_update_owed(conn)
    }

    /// Write complete plaintext data through TLS, returning the updated connection or nil (socket closed).
    // local
    // !caps: !io
    fn wss_tls_write_all(conn: tls::Tlsconnection, data: String) -> Option<tls::Tlsconnection> {
        tls::acr_tls_write(conn, data)
    }

    /// Milliseconds left before an absolute deadline (at least 1 while time remains, 0 once expired).
    // local
    // !caps: !io
    fn wss_ms_left(deadline_ns: i64) -> i64 {
        let left = (deadline_ns - sys_time_ns());
        if (left <= 0) {
            0
        } else {
            (al_div(left, 1000000) + 1)
        }
    }

    /// Absolute deadline for a relative timeout, or -1 for an infinite (negative) timeout.
    // local
    // !caps: !io
    fn wss_deadline(timeout_ms: i64) -> i64 {
        if (timeout_ms < 0) {
            -1
        } else {
            (sys_time_ns() + (timeout_ms * 1000000))
        }
    }

    /// Read HTTP headers from TLS until "\r\n\r\n" (bounded by max-bytes and one absolute deadline). A nil
    /// TLS read is terminal, so every error returns the latest state for the caller to close.
    // local
    // !caps: !io
    fn wss_tls_read_http_hdr(conn: tls::Tlsconnection, buf: String, max_bytes: i64, deadline_ns: i64, scan_from: i64, empty_budget: i64) -> WssTlsHdr {
        let blen = buf.len();
        let idx = (if (blen == 0) { -1 } else { string_find(buf, "\r\n\r\n", scan_from) });
        if (idx >= 0) {
            if (idx > max_bytes) {
                acr_ws::WssTlsHdr::WssTlsHdrErr(conn, sym("too-large"), "header too large")
            } else {
                let after = al_wrap((idx + 4));
                acr_ws::WssTlsHdr::WssTlsHdrOk(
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
            acr_ws::WssTlsHdr::WssTlsHdrErr(conn, sym("too-large"), "header too large")
        } else {
            let ms = wss_ms_left(deadline_ns);
            if (ms <= 0) {
                acr_ws::WssTlsHdr::WssTlsHdrErr(conn, sym("timeout"), "header read timeout")
            } else {
                let rd = tls::acr_tls_read(conn, ms);
                if rd.is_none() {
                    acr_ws::WssTlsHdr::WssTlsHdrErr(conn, sym("eof"), "tls read failed")
                } else if (!stringp(tail(rd))) {
                    acr_ws::WssTlsHdr::WssTlsHdrErr(head(rd), sym("eof"), "unexpected eof in headers")
                } else if (tail(rd).len() == 0) {
                    if (empty_budget <= 0) {
                        acr_ws::WssTlsHdr::WssTlsHdrErr(head(rd), sym("eof"), "empty record flood")
                    } else {
                        wss_tls_read_http_hdr(head(rd), buf, max_bytes, deadline_ns, scan_from, al_wrap((empty_budget - 1)))
                    }
                } else {
                    wss_tls_read_http_hdr(head(rd), concat(buf, tail(rd)), max_bytes, deadline_ns, (if (blen > 3) { al_wrap((blen - 3)) } else { 0 }), 32)
                }
            }
        }
    }

    /// Finish parsing once header and payload length are known: wait for the whole frame, then unmask it.
    // local
    fn wss_parse_body(buf: String, off: i64, n: i64, fin: bool, opcode: i64, masked: bool, hlen: i64, plen: i64) -> WssParse {
        let mlen = (if al_truthy(masked) { 4 } else { 0 });
        let total = al_wrap((al_wrap((hlen + mlen)) + plen));
        if (n < total) {
            acr_ws::WssParse::WssParseNeed(total)
        } else {
            let pstart = al_wrap((off + al_wrap((hlen + mlen))));
            acr_ws::WssParse::WssParseFrame(
                fin,
                opcode,
                if al_truthy(masked) {
                    ws_unmask(buf, pstart, plen, al_wrap((off + hlen)))
                } else {
                    (&buf[pstart..al_wrap((pstart + plen))] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                },
                total
            )
        }
    }

    /// Parse and validate one RFC 6455 frame at buf[off..]: RSV, opcode, control-frame FIN and length,
    /// mask direction, minimal length encoding, and max-frame-bytes, reporting errors as soon as known.
    // local
    fn wss_parse_frame(buf: String, off: i64, is_client: bool, max_frame_bytes: i64) -> WssParse {
        let n = al_wrap((buf.len() - off));
        if (n < 2) {
            acr_ws::WssParse::WssParseNeed(2)
        } else {
            let b0 = al_at(buf, off);
            let b1 = al_at(buf, al_wrap((off + 1)));
            let fin = (!((b0 & 128) == 0));
            let rsv = (b0 & 112);
            let opcode = (b0 & 15);
            let masked = (!((b1 & 128) == 0));
            let len7 = (b1 & 127);
            let is_ctrl = (opcode >= 8);
            let hlen = (if (len7 == 126) { 4 } else { (if (len7 == 127) { 10 } else { 2 }) });
            if (!(rsv == 0)) {
                acr_ws::WssParse::WssParseErr(1002, "non-zero RSV bits")
            } else if (!al_truthy(ws_valid_opcode_p(opcode))) {
                acr_ws::WssParse::WssParseErr(1002, "unsupported opcode")
            } else if (al_truthy(is_ctrl) && (!al_truthy(fin))) {
                acr_ws::WssParse::WssParseErr(1002, "fragmented control frame")
            } else if (al_truthy(is_ctrl) && (len7 > 125)) {
                acr_ws::WssParse::WssParseErr(1002, "control frame payload > 125")
            } else if ((!al_truthy(is_client)) && (!al_truthy(masked))) {
                acr_ws::WssParse::WssParseErr(1002, "unmasked client frame")
            } else if (al_truthy(is_client) && al_truthy(masked)) {
                acr_ws::WssParse::WssParseErr(1002, "masked server frame")
            } else if (len7 <= 125) {
                if (len7 > max_frame_bytes) {
                    acr_ws::WssParse::WssParseErr(1009, "frame exceeds max-frame-bytes")
                } else {
                    wss_parse_body(buf, off, n, fin, opcode, masked, 2, len7)
                }
            } else if (n < hlen) {
                acr_ws::WssParse::WssParseNeed(hlen)
            } else if (len7 == 126) {
                let plen = u16_be_at(buf, al_wrap((off + 2)));
                if (plen < 126) {
                    acr_ws::WssParse::WssParseErr(1002, "non-minimal 16-bit payload length")
                } else if (plen > max_frame_bytes) {
                    acr_ws::WssParse::WssParseErr(1009, "frame exceeds max-frame-bytes")
                } else {
                    wss_parse_body(buf, off, n, fin, opcode, masked, 4, plen)
                }
            } else {
                let hi = u32_be_at(buf, al_wrap((off + 2)));
                let lo = u32_be_at(buf, al_wrap((off + 6)));
                let max_hi = (max_frame_bytes >> 32);
                let max_lo = (max_frame_bytes & 4294967295);
                if (!((hi & 2147483648) == 0)) {
                    acr_ws::WssParse::WssParseErr(1002, "64-bit payload length has MSB set")
                } else if ((hi == 0) && (lo < 65536)) {
                    acr_ws::WssParse::WssParseErr(1002, "non-minimal 64-bit payload length")
                } else if ((hi > max_hi) || ((hi == max_hi) && (lo > max_lo))) {
                    acr_ws::WssParse::WssParseErr(1009, "frame exceeds max-frame-bytes")
                } else {
                    wss_parse_body(buf, off, n, fin, opcode, masked, 10, (al_wrap((hi << 32)) | lo))
                }
            }
        }
    }

    /// Maximum frames (including empty continuations) in one fragmented message.
    // local
    fn wss_max_fragments() -> i64 {
        65536
    }

    /// Plaintext chunks the pump may forward before it must wait for reader credit.
    // local
    fn wss_pump_window() -> i64 {
        16
    }

    /// Fresh reader state holding the plaintext left over from the HTTP upgrade.
    // local
    fn wss_rd_init(leftover: String) -> WssRd {
        make_wssrd(leftover, 0, None, 0, 2, 0, 0, None, 0, None, None, None, None)
    }

    /// Copy a reader state with new buffer position, need, and fragment state.
    // local
    fn wss_rd_with(st: WssRd, buf: String, off: i64, need: i64, frag_op: i64, frag_len: i64, frag_parts: Vec<String>, frag_count: i64) -> WssRd {
        make_wssrd(
            buf,
            off,
            wssrd_pend(st),
            wssrd_pend_len(st),
            need,
            frag_op,
            frag_len,
            frag_parts,
            frag_count,
            wssrd_eof(st),
            wssrd_closed(st),
            wssrd_pong_out(st),
            wssrd_pong_pend(st)
        )
    }

    /// Terminal reader state: every buffer released and further reads answered with nil.
    // local
    fn wss_rd_closed(st: WssRd) -> WssRd {
        make_wssrd("", 0, None, 0, 2, 0, 0, None, 0, true, true, None, None)
    }

    /// Join pending chunks onto the unread tail of buf in one copy.
    // local
    fn wss_rd_compact(st: WssRd) -> WssRd {
        let buf = wssrd_buf(st);
        let tail_2 = (&buf[wssrd_off(st)..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        make_wssrd(
            bytes_concat(cons(tail_2, reverse(wssrd_pend(st)))),
            0,
            None,
            0,
            wssrd_need(st),
            wssrd_frag_op(st),
            wssrd_frag_len(st),
            wssrd_frag_parts(st),
            wssrd_frag_count(st),
            wssrd_eof(st),
            wssrd_closed(st),
            wssrd_pong_out(st),
            wssrd_pong_pend(st)
        )
    }

    /// Queue one plaintext chunk from the pump without copying the buffer.
    // local
    fn wss_rd_add_chunk(st: WssRd, chunk: String) -> WssRd {
        make_wssrd(
            wssrd_buf(st),
            wssrd_off(st),
            cons(chunk, wssrd_pend(st)),
            al_wrap((wssrd_pend_len(st) + chunk.len())),
            wssrd_need(st),
            wssrd_frag_op(st),
            wssrd_frag_len(st),
            wssrd_frag_parts(st),
            wssrd_frag_count(st),
            wssrd_eof(st),
            wssrd_closed(st),
            wssrd_pong_out(st),
            wssrd_pong_pend(st)
        )
    }

    /// Record that the pump finished (TLS EOF, close_notify, or a terminal TLS error).
    // local
    fn wss_rd_set_eof(st: WssRd) -> WssRd {
        make_wssrd(
            wssrd_buf(st),
            wssrd_off(st),
            wssrd_pend(st),
            wssrd_pend_len(st),
            wssrd_need(st),
            wssrd_frag_op(st),
            wssrd_frag_len(st),
            wssrd_frag_parts(st),
            wssrd_frag_count(st),
            true,
            wssrd_closed(st),
            wssrd_pong_out(st),
            wssrd_pong_pend(st)
        )
    }

    /// Copy a reader state with a new auto-Pong window (in-flight flag and pending Ping payload).
    // local
    fn wss_rd_pong(st: WssRd, out: bool, pending: Option<String>) -> WssRd {
        make_wssrd(
            wssrd_buf(st),
            wssrd_off(st),
            wssrd_pend(st),
            wssrd_pend_len(st),
            wssrd_need(st),
            wssrd_frag_op(st),
            wssrd_frag_len(st),
            wssrd_frag_parts(st),
            wssrd_frag_count(st),
            wssrd_eof(st),
            wssrd_closed(st),
            out,
            pending
        )
    }

    /// Queue a frame on the writer without waiting for its acknowledgement, so a backpressured writer cannot
    /// stretch a receive past its deadline; the acknowledgement comes back to this reader.
    // local
    // !caps: !actors
    fn wss_post_frame(writer: Pid<WsWriterCmd>, opcode: i64, payload: String) -> bool {
        let me: Pid<WsWriterReply> = self_();
        send(writer, acr_ws::WsWriterCmd::WsWriteFrame(me, opcode, true, payload))
    }

    /// Answer a Ping. At most one Pong is in flight: while the writer has not acknowledged it, only the
    /// latest Ping payload is remembered (RFC 6455 5.5.3), so a Ping flood cannot queue unbounded Pong
    /// records on the writer or acknowledgements on this reader.
    // local
    // !caps: !actors
    fn wss_rd_queue_pong(st: WssRd, writer: Pid<WsWriterCmd>, payload: String) -> WssRd {
        if al_truthy(wssrd_pong_out(st)) {
            wss_rd_pong(st, true, payload)
        } else {
            wss_post_frame(writer, 10, payload);
            wss_rd_pong(st, true, None)
        }
    }

    /// A writer acknowledgement retires the in-flight Pong: send the latest pending Ping's Pong, if any,
    /// or leave the window empty. Terminal states ignore it (only the Close acknowledgement remains).
    // local
    // !caps: !actors
    fn wss_rd_pong_acked(st: WssRd, writer: Pid<WsWriterCmd>) -> WssRd {
        let pending = wssrd_pong_pend(st);
        if al_truthy(wssrd_closed(st)) {
            st
        } else if pending.is_none() {
            wss_rd_pong(st, None, None)
        } else {
            wss_post_frame(writer, 10, pending);
            wss_rd_pong(st, true, None)
        }
    }

    /// Queue a Close frame (at most once per connection) on the writer, optionally closing the transport.
    // local
    // !caps: !actors
    fn wss_post_close(writer: Pid<WsWriterCmd>, code: i64, reason: String, shutdown: bool) -> bool {
        let me: Pid<WsWriterReply> = self_();
        send(writer, acr_ws::WsWriterCmd::WsWriteClose(me, code, reason, shutdown))
    }

    /// Fail the connection with a protocol error: queue the Close and deliver a terminal 'error message.
    // local
    // !caps: !actors
    fn wss_rd_fail(writer: Pid<WsWriterCmd>, code: i64, detail: String) -> WssRdOut {
        wss_post_close(writer, code, detail, None);
        make_wssrdout(wss_rd_closed(wss_rd_init("")), make_wsmessage(sym("error"), detail, code))
    }

    /// Handle a validated peer Close frame: check status code and UTF-8 reason, echo Close, and finish.
    // local
    // !caps: !actors
    fn wss_rd_close_frame(writer: Pid<WsWriterCmd>, payload: String) -> WssRdOut {
        let plen = payload.len();
        let done = wss_rd_closed(wss_rd_init(""));
        if (plen == 0) {
            wss_post_close(writer, 0, "", None);
            make_wssrdout(done, make_wsmessage(sym("close"), "", 1005))
        } else if (plen == 1) {
            wss_rd_fail(writer, 1002, "invalid close payload length")
        } else {
            let code = u16_be_at(payload, 0);
            let reason = if (plen > 2) {
                (&payload[2..plen] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
            } else {
                ""
            };
            if (!al_truthy(ws_valid_close_code_p(code))) {
                wss_rd_fail(writer, 1002, "invalid close status code")
            } else if (!al_truthy(ws_valid_utf8_p(reason))) {
                wss_rd_fail(writer, 1007, "invalid UTF-8 in close reason")
            } else {
                wss_post_close(writer, code, reason, None);
                make_wssrdout(done, make_wsmessage(sym("close"), reason, code))
            }
        }
    }

    /// Wait (until the deadline, -1 = forever) for the pump's next chunk or EOF, returning credit for each
    /// chunk consumed and retiring the in-flight Pong on each writer acknowledgement; on timeout the state is
    /// returned with a nil message.
    // local
    // !caps: (!io !actors)
    fn wss_rd_wait(st: WssRd, is_client: bool, max_frame_bytes: i64, writer: Pid<WsWriterCmd>, pump: Option<Pid<WssPumpCmd>>, deadline_ns: i64) -> WssRdOut {
        let ms = (if (deadline_ns < 0) { -1 } else { wss_ms_left(deadline_ns) });
        if (ms == 0) {
            make_wssrdout(st, None)
        } else if (ms < 0) {
            let __xar_msg = recv(); // recv-match
            match __xar_msg {
                acr_ws::WsReaderCmd::WsReaderPumpData(chunk) => {
                    if pump.is_none() {
                        None;
                    } else {
                        send(pump, acr_ws::WssPumpCmd::WssPumpCredit(1));
                    }
                    wss_rd_next(wss_rd_add_chunk(st, chunk), is_client, max_frame_bytes, writer, pump, deadline_ns)
                }
                acr_ws::WsReaderCmd::WsReaderPumpEof => {
                    wss_rd_next(wss_rd_set_eof(st), is_client, max_frame_bytes, writer, pump, deadline_ns)
                }
                acr_ws::WsWriterReply::WsWriteAck(_, _, _) => {
                    wss_rd_wait(wss_rd_pong_acked(st, writer), is_client, max_frame_bytes, writer, pump, deadline_ns)
                }
            }
        } else {
            let __xar_msg = recv_timeout(ms); // recv-match
            match __xar_msg {
                None => {
                    make_wssrdout(st, None)
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_ws::WsReaderCmd::WsReaderPumpData(chunk) => {
                            if pump.is_none() {
                                None;
                            } else {
                                send(pump, acr_ws::WssPumpCmd::WssPumpCredit(1));
                            }
                            wss_rd_next(wss_rd_add_chunk(st, chunk), is_client, max_frame_bytes, writer, pump, deadline_ns)
                        }
                        acr_ws::WsReaderCmd::WsReaderPumpEof => {
                            wss_rd_next(wss_rd_set_eof(st), is_client, max_frame_bytes, writer, pump, deadline_ns)
                        }
                        acr_ws::WsWriterReply::WsWriteAck(_, _, _) => {
                            wss_rd_wait(wss_rd_pong_acked(st, writer), is_client, max_frame_bytes, writer, pump, deadline_ns)
                        }
                    }
                }
            }
        }
    }

    /// Apply one parsed frame: answer Pings through the one-Pong window, deliver Pongs outside fragmentation,
    /// finish on Close, and reassemble data/continuation frames with size, fragment-count, and UTF-8 checks.
    // local
    // !caps: (!io !actors)
    fn wss_rd_frame(st: WssRd, fin: bool, opcode: i64, payload: String, used: i64, is_client: bool, max_frame_bytes: i64, writer: Pid<WsWriterCmd>, pump: Option<Pid<WssPumpCmd>>, deadline_ns: i64) -> WssRdOut {
        let frag_op = wssrd_frag_op(st);
        let frag_len = wssrd_frag_len(st);
        let parts = wssrd_frag_parts(st);
        let fcount = wssrd_frag_count(st);
        let buf = wssrd_buf(st);
        let off1 = al_wrap((wssrd_off(st) + used));
        let plen = payload.len();
        if (opcode == 9) {
            wss_rd_next(wss_rd_queue_pong(wss_rd_with(st, buf, off1, 2, frag_op, frag_len, parts, fcount), writer, payload), is_client, max_frame_bytes, writer, pump, deadline_ns)
        } else if (opcode == 10) {
            let st1 = wss_rd_with(st, buf, off1, 2, frag_op, frag_len, parts, fcount);
            if (frag_op > 0) {
                wss_rd_next(st1, is_client, max_frame_bytes, writer, pump, deadline_ns)
            } else {
                make_wssrdout(st1, make_wsmessage(sym("pong"), payload, 0))
            }
        } else if (opcode == 8) {
            wss_rd_close_frame(writer, payload)
        } else if (opcode == 0) {
            if (frag_op == 0) {
                wss_rd_fail(writer, 1002, "unexpected continuation frame")
            } else if (plen > al_wrap((max_frame_bytes - frag_len))) {
                wss_rd_fail(writer, 1009, "fragmented message exceeds max-frame-bytes")
            } else if (fcount >= wss_max_fragments()) {
                wss_rd_fail(writer, 1009, "fragmented message has too many frames")
            } else if al_truthy(fin) {
                let full = bytes_concat(reverse((if (plen == 0) { parts } else { cons(payload, parts) })));
                if ((frag_op == 1) && (!al_truthy(ws_valid_utf8_p(full)))) {
                    wss_rd_fail(writer, 1007, "invalid UTF-8 in text message")
                } else {
                    make_wssrdout(
                        wss_rd_with(st, buf, off1, 2, 0, 0, None, 0),
                        make_wsmessage((if (frag_op == 1) { sym("text") } else { sym("binary") }), full, 0)
                    )
                }
            } else {
                wss_rd_next(wss_rd_with(st, buf, off1, 2, frag_op, al_wrap((frag_len + plen)), (if (plen == 0) { parts } else { cons(payload, parts) }), al_wrap((fcount + 1))), is_client, max_frame_bytes, writer, pump, deadline_ns)
            }
        } else if (frag_op > 0) {
            wss_rd_fail(writer, 1002, "data frame interleaved in fragmented message")
        } else if al_truthy(fin) {
            if ((opcode == 1) && (!al_truthy(ws_valid_utf8_p(payload)))) {
                wss_rd_fail(writer, 1007, "invalid UTF-8 in text frame")
            } else {
                make_wssrdout(
                    wss_rd_with(st, buf, off1, 2, 0, 0, None, 0),
                    make_wsmessage((if (opcode == 1) { sym("text") } else { sym("binary") }), payload, 0)
                )
            }
        } else {
            wss_rd_next(wss_rd_with(st, buf, off1, 2, opcode, plen, (if (plen == 0) { None } else { vec![payload] }), 1), is_client, max_frame_bytes, writer, pump, deadline_ns)
        }
    }

    /// Produce the next complete message from buffered plaintext, pulling pump chunks until the deadline.
    /// Pending chunks are joined only once enough bytes for the next parse step have arrived.
    // local
    // !caps: (!io !actors)
    fn wss_rd_next(st: WssRd, is_client: bool, max_frame_bytes: i64, writer: Pid<WsWriterCmd>, pump: Option<Pid<WssPumpCmd>>, deadline_ns: i64) -> WssRdOut {
        let avail = al_wrap((al_wrap((wssrd_buf(st).len() - wssrd_off(st))) + wssrd_pend_len(st)));
        if al_truthy(wssrd_closed(st)) {
            make_wssrdout(st, None)
        } else if ((!wssrd_pend(st).is_none()) && (avail >= wssrd_need(st))) {
            wss_rd_next(wss_rd_compact(st), is_client, max_frame_bytes, writer, pump, deadline_ns)
        } else {
            match wss_parse_frame(wssrd_buf(st), wssrd_off(st), is_client, max_frame_bytes) {
                acr_ws::WssParse::WssParseErr(code, detail) => {
                    wss_rd_fail(writer, code, detail)
                }
                acr_ws::WssParse::WssParseFrame(fin, opcode, payload, used) => {
                    wss_rd_frame(st, fin, opcode, payload, used, is_client, max_frame_bytes, writer, pump, deadline_ns)
                }
                acr_ws::WssParse::WssParseNeed(k) => {
                    let st1 = wss_rd_with(st, wssrd_buf(st), wssrd_off(st), k, wssrd_frag_op(st), wssrd_frag_len(st), wssrd_frag_parts(st), wssrd_frag_count(st));
                    if ((!wssrd_pend(st).is_none()) && (avail >= k)) {
                        wss_rd_next(wss_rd_compact(st1), is_client, max_frame_bytes, writer, pump, deadline_ns)
                    } else if al_truthy(wssrd_eof(st)) {
                        make_wssrdout(wss_rd_closed(st), None)
                    } else {
                        wss_rd_wait(st1, is_client, max_frame_bytes, writer, pump, deadline_ns)
                    }
                }
            }
        }
    }

    /// After the peer's Close was requested, keep reading (discarding in-flight data and Pongs) until the
    /// peer's Close, a protocol error, EOF, or the shared deadline.
    // local
    // !caps: (!io !actors)
    fn wss_rd_drain(st: WssRd, is_client: bool, max_frame_bytes: i64, writer: Pid<WsWriterCmd>, pump: Option<Pid<WssPumpCmd>>, deadline_ns: i64) -> Option<WsMessage> {
        let out = wss_rd_next(st, is_client, max_frame_bytes, writer, pump, deadline_ns);
        let msg = wssrdout_msg(out);
        let st1 = wssrdout_st(out);
        if (msg.is_none() || al_truthy(wssrd_closed(st1))) {
            msg
        } else if (al_eq(wsmessage_kind(msg), sym("close")) || al_eq(wsmessage_kind(msg), sym("error"))) {
            msg
        } else {
            wss_rd_drain(st1, is_client, max_frame_bytes, writer, pump, deadline_ns)
        }
    }

    /// Collect returned credits without blocking, then block for credit while the window is full; a dead
    /// reader never returns credit, but its link then kills the pump.
    // local
    // !caps: !actors
    fn wss_pump_credits(inflight: i64) -> i64 {
        if (inflight >= wss_pump_window()) {
            let __xar_msg = recv(); // recv-match
            match __xar_msg {
                acr_ws::WssPumpCmd::WssPumpCredit(n) => {
                    wss_pump_credits(al_wrap((inflight - n)))
                }
            }
        } else {
            let __xar_msg = recv_timeout(0); // recv-match
            match __xar_msg {
                None => {
                    inflight
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_ws::WssPumpCmd::WssPumpCredit(n) => {
                            wss_pump_credits(al_wrap((inflight - n)))
                        }
                    }
                }
            }
        }
    }

    /// TLS receive pump: reads with no timeout and forwards plaintext to the reader. It never retries a nil
    /// read (terminal), and when a peer KeyUpdate leaves this side owing one it tells the writer before
    /// forwarding the data that followed, so replies to that data go out under the updated keys.
    // local
    // !caps: (!io !actors)
    fn wss_pump_loop(conn: tls::Tlsconnection, reader: Pid<WsReaderCmd>, writer: Pid<WsWriterCmd>, peer_secret: String, inflight: i64) -> Symbol {
        let credit = wss_pump_credits(inflight);
        let rd = tls::acr_tls_read(conn, -1);
        if rd.is_none() {
            send(reader, acr_ws::WsReaderCmd::WsReaderPumpEof);
            sym("tls-error")
        } else if (!stringp(tail(rd))) {
            send(reader, acr_ws::WsReaderCmd::WsReaderPumpEof);
            sym("close-notify")
        } else {
            let c1 = head(rd);
            let chunk = tail(rd);
            let sec1 = wss_peer_secret(c1);
            if (al_truthy(wss_update_owed_p(c1)) && (!(sec1 == peer_secret))) {
                send(writer, acr_ws::WsWriterCmd::WsWriteKeyUpdate);
            }
            if (chunk.len() == 0) {
                wss_pump_loop(c1, reader, writer, sec1, credit)
            } else {
                send(reader, acr_ws::WsReaderCmd::WsReaderPumpData(chunk));
                wss_pump_loop(c1, reader, writer, sec1, al_wrap((credit + 1)))
            }
        }
    }

    /// Dedicated WSS writer actor serializing outgoing frames through TLS (never reuses AEAD nonces). It
    /// also answers a KeyUpdate the peer requested and sends close_notify with its latest state.
    // local
    // !caps: (!io !fs-ro !actors)
    fn wss_writer_loop(conn: Option<tls::Tlsconnection>, is_client: bool, close_sent: bool, conn_closed: bool, owner: Option<Pid<WsConnReply>>) -> Symbol {
        let wself = self_();
        let __xar_msg = recv(); // recv-match
        if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|p, reason| ((!owner.is_none()) && (p == owner)))(head(tail(__xar_msg)), head(tail(tail(__xar_msg))))) {
            let p = head(tail(__xar_msg));
            let reason = head(tail(tail(__xar_msg)));
            if (al_eq(reason, sym("normal")) && (!al_truthy(conn_closed)) && (!conn.is_none())) {
                tls::acr_tls_close(conn);
            }
            sym("owner-down")
        } else if matches!(__xar_msg, acr_ws::WsWriterCmd::WsWriteFrame(..)) {
            let reply_to = __xar_msg.reply_to;
            let opcode = __xar_msg.opcode;
            let fin = __xar_msg.fin;
            let payload = __xar_msg.payload;
            if (al_truthy(close_sent) || al_truthy(conn_closed) || conn.is_none()) {
                send(reply_to, acr_ws::WsWriterReply::WsWriteAck(wself, None, true));
                wss_writer_loop(conn, is_client, close_sent, conn_closed, owner)
            } else {
                let mask4 = (if al_truthy(is_client) { acr_ws_rand_bytes(4) } else { "" });
                let wire = encode_ws_frame(opcode, fin, is_client, mask4, payload);
                let c1 = wss_tls_write_all(conn, wire);
                let ok = (!c1.is_none());
                send(reply_to, acr_ws::WsWriterReply::WsWriteAck(wself, ok, None));
                wss_writer_loop((if al_truthy(ok) { c1 } else { conn }), is_client, close_sent, (!al_truthy(ok)), owner)
            }
        } else if matches!(__xar_msg, acr_ws::WsWriterCmd::WsWriteKeyUpdate) {
            if (al_truthy(conn_closed) || conn.is_none()) {
                wss_writer_loop(conn, is_client, close_sent, conn_closed, owner)
            } else {
                let c1 = tls::acr_tls_key_update(conn, None);
                wss_writer_loop((if c1.is_none() { conn } else { c1 }), is_client, close_sent, c1.is_none(), owner)
            }
        } else if matches!(__xar_msg, acr_ws::WsWriterCmd::WsWriteClose(..)) {
            let reply_to = __xar_msg.reply_to;
            let code = __xar_msg.code;
            let reason = __xar_msg.reason;
            let shutdown_fd = __xar_msg.shutdown_fd;
            let already = close_sent;
            let c1 = if (al_truthy(close_sent) || al_truthy(conn_closed) || conn.is_none()) {
                conn
            } else {
                {
                    let payload = encode_close_payload(code, reason);
                    let mask4 = (if al_truthy(is_client) { acr_ws_rand_bytes(4) } else { "" });
                    let wire = encode_ws_frame(8, true, is_client, mask4, payload);
                    wss_tls_write_all(conn, wire)
                }
            };
            let ok = if al_truthy(close_sent) {
                close_sent
            } else {
                (if al_truthy(conn_closed) { conn_closed } else { (conn.is_none() || (!c1.is_none())) })
            };
            let write_failed = ((!al_truthy(close_sent)) && ((!al_truthy(conn_closed)) && ((!conn.is_none()) && c1.is_none())));
            let already_closed = (if al_truthy(conn_closed) { conn_closed } else { write_failed });
            let _cl = if (al_truthy(shutdown_fd) && (!al_truthy(already_closed)) && (!c1.is_none())) {
                tls::acr_tls_close(c1)
            } else {
                None
            };
            let next_closed = (if al_truthy(already_closed) { already_closed } else { shutdown_fd });
            send(reply_to, acr_ws::WsWriterReply::WsWriteAck(wself, ok, already));
            wss_writer_loop((if c1.is_none() { conn } else { c1 }), is_client, true, next_closed, owner)
        } else if matches!(__xar_msg, acr_ws::WsWriterCmd::WsWriterStop(..)) {
            let reply_to = __xar_msg.reply_to;
            if ((!al_truthy(conn_closed)) && (!conn.is_none())) {
                tls::acr_tls_close(conn);
            }
            send(reply_to, acr_ws::WsWriterReply::WsWriteAck(wself, true, true));
            sym("stopped")
        } else {
            wss_writer_loop(conn, is_client, close_sent, conn_closed, owner)
        }
    }

    /// Unlink (so its death cannot propagate back to the reader), kill the pump if still running, and wait
    /// briefly for its 'down so it is gone before the writer closes the socket.
    // local
    // !caps: !actors
    fn wss_stop_pump(pump: Option<Pid<WssPumpCmd>>) -> bool {
        if pump.is_none() {
            true
        } else {
            sup::unlink(pump);
            monitor(pump);
            sup::exit_actor(pump, sym("kill"));
            let __xar_msg = recv_timeout(1000); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                        (|p| (p == pump))(head(tail(__xar_m)))) {
                        let p = head(tail(__xar_m));
                        true
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// React to the reader reaching a terminal state: stop the pump, and on a client (which has no owning
    /// connection actor) ask the writer to close the transport so a dropped handle leaks nothing.
    // local
    // !caps: !actors
    fn wss_rd_terminal(is_client: bool, writer: Pid<WsWriterCmd>, pump: Option<Pid<WssPumpCmd>>, owner: Option<Pid<WsConnReply>>) -> bool {
        wss_stop_pump(pump);
        if (al_truthy(is_client) && owner.is_none()) {
            wss_post_close(writer, 0, "", true)
        } else {
            None
        }
    }

    /// Dedicated WSS reader actor: owns buffered plaintext and reassembly state, answers each request by its
    /// deadline, and leaves pump chunks in its mailbox between requests (preserving TLS backpressure).
    // local
    // !caps: (!io !actors)
    fn wss_reader_loop(st: WssRd, is_client: bool, max_frame_bytes: i64, writer: Pid<WsWriterCmd>, pump: Option<Pid<WssPumpCmd>>, owner: Option<Pid<WsConnReply>>) -> Symbol {
        let rself = self_();
        let __xar_msg = recv(); // recv-match
        if ((is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) &&
            (|p| ((!owner.is_none()) && (p == owner)))(head(tail(__xar_msg)))) {
            let p = head(tail(__xar_msg));
            wss_stop_pump(pump);
            sym("owner-down")
        } else if matches!(__xar_msg, acr_ws::WsReaderCmd::WsReadMsg(..)) {
            let reply_to = __xar_msg.reply_to;
            let timeout_ms = __xar_msg.timeout_ms;
            let out = wss_rd_next(st, is_client, max_frame_bytes, writer, pump, wss_deadline(timeout_ms));
            let st1 = wssrdout_st(out);
            let now_closed = (if al_truthy(wssrd_closed(st1)) { (!al_truthy(wssrd_closed(st))) } else { None });
            if al_truthy(now_closed) {
                wss_rd_terminal(is_client, writer, pump, owner);
            }
            send(reply_to, acr_ws::WsReaderReply::WsReadAns(rself, wssrdout_msg(out)));
            wss_reader_loop(st1, is_client, max_frame_bytes, writer, (if al_truthy(wssrd_closed(st1)) { None } else { pump }), owner)
        } else if matches!(__xar_msg, acr_ws::WsReaderCmd::WsReaderDrainClose(..)) {
            let reply_to = __xar_msg.reply_to;
            let timeout_ms = __xar_msg.timeout_ms;
            let msg = if al_truthy(wssrd_closed(st)) {
                None
            } else {
                wss_rd_drain(st, is_client, max_frame_bytes, writer, pump, wss_deadline(timeout_ms))
            };
            wss_stop_pump(pump);
            send(reply_to, acr_ws::WsReaderReply::WsReadAns(rself, msg));
            sym("stopped")
        } else if matches!(__xar_msg, acr_ws::WsReaderCmd::WsReaderStop(..)) {
            let reply_to = __xar_msg.reply_to;
            wss_stop_pump(pump);
            send(reply_to, acr_ws::WsReaderReply::WsReadAns(rself, None));
            sym("stopped")
        } else if matches!(__xar_msg, acr_ws::WsWriterReply::WsWriteAck(..)) {
            wss_reader_loop(wss_rd_pong_acked(st, writer), is_client, max_frame_bytes, writer, pump, owner)
        } else if (is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
            wss_reader_loop(st, is_client, max_frame_bytes, writer, pump, owner)
        } else {
            None
        }
    }

    /// Construct a WsConn for WSS: the writer gets the sending half of the TLS state and the reader spawns a
    /// linked pump with the receiving half (so killing the reader also stops the pump).
    // local
    // !caps: (!io !fs-ro !actors)
    fn wss_make_conn(conn: tls::Tlsconnection, is_client: bool, opts: WsOpts, leftover: String, path: String, headers: HashMap<String, String>, owner: Option<Pid<WsConnReply>>) -> WsConn {
        let max_fb = wsopts_max_frame_bytes(opts);
        let rd_tmo = wsopts_read_timeout_ms(opts);
        let fd = wss_tls_fd(conn);
        let writer: Pid<WsWriterCmd> = spawn(
            (|| {
                if (!owner.is_none()) {
                    monitor(owner);
                }
                wss_writer_loop(conn, is_client, None, None, owner)
            }),
            None
        );
        let reader: Pid<WsReaderCmd> = spawn(
            (|| {
                if (!owner.is_none()) {
                    monitor(owner);
                }
                let rself: Pid<WsReaderCmd> = self_();
                let pump: Pid<WssPumpCmd> = spawn(
                    (|| {
                        sup::link(rself);
                        wss_pump_loop(conn, rself, writer, wss_peer_secret(conn), 0)
                    }),
                    None
                );
                wss_reader_loop(wss_rd_init(leftover), is_client, max_fb, writer, pump, owner)
            }),
            None
        );
        make_wsconn(fd, is_client, max_fb, rd_tmo, writer, reader, path, headers)
    }

    /// Send an HTTP rejection over TLS, then close with the state returned by that write (never an older
    /// one, so close_notify cannot reuse the response's AEAD nonce); a nil write already closed the socket.
    // local
    // !caps: !io
    fn wss_reject(conn: tls::Tlsconnection, wire: String) -> bool {
        let c1 = wss_tls_write_all(conn, wire);
        if c1.is_none() {
            None
        } else {
            tls::acr_tls_close(c1)
        }
    }

    /// Perform HTTP/1.1 WebSocket Upgrade over an accepted TLS 1.3 connection. On any failure the TLS
    /// connection is closed here with its latest state and nil returned; the caller must not close it again.
    // local
    // !caps: (!io !fs-ro !actors)
    fn wss_upgrade_impl(tls_conn: tls::Tlsconnection, opts: WsOpts, owner: Option<Pid<WsConnReply>>) -> Option<WsConn> {
        let rd_tmo = wsopts_read_timeout_ms(opts);
        match wss_tls_read_http_hdr(tls_conn, "", 16384, wss_deadline((if (rd_tmo > 0) { rd_tmo } else { 15000 })), 0, 32) {
            acr_ws::WssTlsHdr::WssTlsHdrErr(c1, _, _) => {
                tls::acr_tls_close(c1);
                None
            }
            acr_ws::WssTlsHdr::WssTlsHdrOk(c1, block, rest) => {
                let blen = block.len();
                let first_crlf = string_find(block, "\r\n", 0);
                let rline = if (first_crlf >= 0) {
                    (&block[0..first_crlf] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                } else {
                    block
                };
                let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { blen });
                let path = (if al_truthy(head_framing_ok_p(block)) { parse_ws_req_line(rline) } else { None });
                let hdrs = (if path.is_none() { None } else { parse_headers_loop(block, hdr_start, blen, HashMap::new()) });
                if (path.is_none() || hdrs.is_none()) {
                    wss_reject(c1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
                    None
                } else if (!(al_map_get_or(hdrs, "sec-websocket-version", "") == "13")) {
                    wss_reject(c1, concat("HTTP/1.1 426 Upgrade Required\r\nSec-WebSocket-Version: 13\r\n", "Content-Length: 0\r\nConnection: close\r\n\r\n"));
                    None
                } else if (!(al_truthy(ws_valid_host_p(al_map_get_or(hdrs, "host", ""))) &&
                    al_truthy(header_has_token_ci(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
                    al_truthy(header_has_token_ci(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
                    al_truthy(ws_valid_client_key_p(al_map_get_or(hdrs, "sec-websocket-key", ""))))) {
                    wss_reject(c1, "HTTP/1.1 400 Bad Request\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
                    None
                } else {
                    let accept = acr_ws_accept_key(hdrs.get("sec-websocket-key"));
                    let resp = concat("HTTP/1.1 101 Switching Protocols\r\n", "Upgrade: websocket\r\n", "Connection: Upgrade\r\n", "Sec-WebSocket-Accept: ", accept, "\r\n\r\n");
                    let c2 = wss_tls_write_all(c1, resp);
                    if c2.is_none() {
                        None
                    } else {
                        wss_make_conn(c2, None, opts, rest, path, hdrs, owner)
                    }
                }
            }
        }
    }

    /// Complete client-side HTTP/1.1 WebSocket Upgrade over an established TLS 1.3 connection, closing the
    /// TLS connection with its latest state on any failure.
    // local
    // !caps: (!io !fs-ro !actors)
    fn wss_client_upgrade(tls_conn: tls::Tlsconnection, host: String, port: i64, req_path: String, opts: WsOpts) -> Option<WsConn> {
        let rd_tmo = wsopts_read_timeout_ms(opts);
        let nonce16 = acr_ws_rand_bytes(16);
        let ws_key = acr_ws_base64_encode(nonce16);
        let expected_accept = acr_ws_accept_key(ws_key);
        let req = concat("GET ", req_path, " HTTP/1.1\r\n", "Host: ", host, ":", port.to_string(), "\r\n", "Upgrade: websocket\r\n", "Connection: Upgrade\r\n", "Sec-WebSocket-Key: ", ws_key, "\r\n", "Sec-WebSocket-Version: 13\r\n\r\n");
        let c1 = wss_tls_write_all(tls_conn, req);
        if c1.is_none() {
            None
        } else {
            match wss_tls_read_http_hdr(c1, "", 16384, wss_deadline((if (rd_tmo > 0) { rd_tmo } else { 15000 })), 0, 32) {
                acr_ws::WssTlsHdr::WssTlsHdrErr(c2, _, _) => {
                    tls::acr_tls_close(c2);
                    None
                }
                acr_ws::WssTlsHdr::WssTlsHdrOk(c2, block, rest) => {
                    let blen = block.len();
                    let first_crlf = string_find(block, "\r\n", 0);
                    let sline = if (first_crlf >= 0) {
                        (&block[0..first_crlf] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    } else {
                        block
                    };
                    let hdr_start = (if (first_crlf >= 0) { al_wrap((first_crlf + 2)) } else { blen });
                    let hdrs = if (al_truthy(head_framing_ok_p(block)) && al_truthy(ws_status_101_p(sline))) {
                        parse_headers_loop(block, hdr_start, blen, HashMap::new())
                    } else {
                        None
                    };
                    if ((!hdrs.is_none()) &&
                        al_truthy(header_has_token_ci(al_map_get_or(hdrs, "upgrade", ""), "websocket")) &&
                        al_truthy(header_has_token_ci(al_map_get_or(hdrs, "connection", ""), "upgrade")) &&
                        (!hdrs.contains_key("sec-websocket-protocol")) &&
                        (!hdrs.contains_key("sec-websocket-extensions")) &&
                        al_truthy(bytes_ct_eq(al_map_get_or(hdrs, "sec-websocket-accept", ""), expected_accept))) {
                        wss_make_conn(c2, true, opts, rest, req_path, hdrs, None)
                    } else {
                        tls::acr_tls_close(c2);
                        None
                    }
                }
            }
        }
    }

    /// Connect as a WSS client with Ed25519 public key pinning.
    // !caps: (!io !fs-ro !actors)
    pub fn acr_wss_connect_pinned(host: String, port: i64, path: String, expected_pub: String, opts: WsOpts) -> Option<WsConn> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        let rd_tmo = wsopts_read_timeout_ms(opts);
        if (!(al_truthy(wire_atom_p(host)) && al_truthy(wire_atom_p(req_path)))) {
            None
        } else {
            let tls_conn = tls::acr_tls_connect_pinned(host, port, expected_pub, rd_tmo);
            if tls_conn.is_none() {
                None
            } else {
                wss_client_upgrade(tls_conn, host, port, req_path, opts)
            }
        }
    }

    /// Connect as a WSS client with CA-based certificate validation.
    // !caps: (!io !fs-ro !actors)
    pub fn acr_wss_connect_ca(host: String, port: i64, sni: String, path: String, ca_pem_or_path: String, opts: WsOpts) -> Option<WsConn> {
        let req_path = (if (path.len() > 0) { path } else { "/" });
        if (!(al_truthy(wire_atom_p(host)) && al_truthy(wire_atom_p(req_path)))) {
            None
        } else {
            let tls_conn = tls::acr_tls_connect_ca(host, port, sni, ca_pem_or_path);
            if tls_conn.is_none() {
                None
            } else {
                wss_client_upgrade(tls_conn, host, port, req_path, opts)
            }
        }
    }

    /// Per-connection WSS green actor: runs the TLS handshake on the raw socket the reaper already tracks
    /// (so a stalled client blocks only itself and is closed on stop), then upgrades and runs the handler.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn wss_conn_actor<R>(cfd: i64, cert_der: String, priv_seed: String, handler: impl Fn(WsConn) -> R, opts: WsOpts, reaper: Pid<WsReaperMsg>) -> Symbol {
        let rd_tmo = wsopts_read_timeout_ms(opts);
        let tls_conn = tls::acr_tls_accept_fd(cfd, cert_der, priv_seed, (if (rd_tmo > 0) { rd_tmo } else { 15000 }));
        if tls_conn.is_none() {
            send(reaper, acr_ws::WsReaperMsg::WsReaperClosed(self_()));
            sym("bad-handshake")
        } else {
            let ws_conn = wss_upgrade_impl(tls_conn, opts, self_());
            if ws_conn.is_none() {
                send(reaper, acr_ws::WsReaperMsg::WsReaperClosed(self_()));
                sym("bad-upgrade")
            } else {
                send(
                    reaper,
                    acr_ws::WsReaperMsg::WsReaperTrack(self_(), wsconn_writer(ws_conn), wsconn_reader(ws_conn))
                );
                handler(ws_conn);
                acr_ws_close(ws_conn, 1000, "");
                send(reaper, acr_ws::WsReaperMsg::WsReaperClosed(self_()));
                sym("ok")
            }
        }
    }

    /// WSS reaper: takes ownership of each accepted socket before its handshake, spawns its connection
    /// actor, and closes sockets / kills helpers of crashed or (on stop) still-running connections.
    // local
    // !caps: (!io !fs-ro !actors !e)
    fn wss_reaper_loop<R>(cert_der: String, priv_seed: String, handler: impl Fn(WsConn) -> R, opts: WsOpts, reaper_self: Pid<WsReaperMsg>, active: HashMap<Pid<WsConnReply>, WsConnTrack>) -> Symbol {
        let __xar_msg = recv(); // recv-match
        if (is_pair(__xar_msg) && (head(__xar_msg) == sym("down")) && (is_pair(tail(__xar_msg)) && (is_pair(tail(tail(__xar_msg))) && tail(tail(tail(__xar_msg))).is_none()))) {
            let cpid = head(tail(__xar_msg));
            let reason = head(tail(tail(__xar_msg)));
            if (al_truthy(pidp(cpid)) && active.contains_key(cpid)) {
                if (!(al_eq(reason, sym("normal")))) {
                    ws_reaper_cleanup(active.get(cpid));
                }
                wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, map_del(active, cpid))
            } else {
                wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, active)
            }
        } else if matches!(__xar_msg, acr_ws::WsReaperMsg::WsReaperAccept(..)) {
            let cfd = __xar_msg.cfd;
            let cpid = spawn(
                (|| {
                    wss_conn_actor(cfd, cert_der, priv_seed, handler, opts, reaper_self)
                }),
                None
            );
            monitor(cpid);
            wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, map_put(active, cpid, make_wsconntrack(cfd, None, None)))
        } else if matches!(__xar_msg, acr_ws::WsReaperMsg::WsReaperTrack(..)) {
            let cpid = __xar_msg.cpid;
            let writer = __xar_msg.writer;
            let reader = __xar_msg.reader;
            if active.contains_key(cpid) {
                let tr = active.get(cpid);
                wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, map_put(active, cpid, make_wsconntrack(wsconntrack_cfd(tr), writer, reader)))
            } else {
                wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, active)
            }
        } else if matches!(__xar_msg, acr_ws::WsReaperMsg::WsReaperClosed(..)) {
            let cpid = __xar_msg.cpid;
            wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, (if active.contains_key(cpid) { map_del(active, cpid) } else { active }))
        } else if matches!(__xar_msg, acr_ws::WsReaperMsg::WsReaperStop(..)) {
            let reply_to = __xar_msg.reply_to;
            {
                let pending = ws_reaper_kill_all(active, map_keys(active), make_wspendingdowns(HashMap::new(), HashMap::new(), HashMap::new()));
                ws_reaper_await_downs(pending, (sys_time_ns() + 2000000000));
            }
            send(reply_to, acr_ws::WsReaperReply::WsReaperStopped(reaper_self));
            sym("stopped")
        } else {
            wss_reaper_loop(cert_der, priv_seed, handler, opts, reaper_self, active)
        }
    }

    /// Start a supervised green-actor WSS server on port (0 = ephemeral) with custom WsOpts. The accept loop
    /// only accepts raw TCP (polling every accept-poll-ms); each TLS handshake runs in its own actor, bounded
    /// by read-timeout-ms (15 s when <= 0). TLS record writes use acr_tls's fixed per-record write timeout.
    // !caps: (!io !fs-ro !actors !e)
    pub fn acr_wss_serve_opts<R>(port: i64, cert_der: String, priv_seed: String, handler: impl Fn(WsConn) -> R, opts: WsOpts) -> Option<WsServer> {
        let lp = net::acr_tcp_listen_opt(port);
        if lp.is_none() {
            None
        } else {
            let lfd = head(lp);
            let bound_port = tail(lp);
            let poll_ms = wsopts_accept_poll_ms(opts);
            let reaper = spawn(
                (|| {
                    wss_reaper_loop(cert_der, priv_seed, handler, opts, self_(), HashMap::new())
                }),
                None
            );
            let specs = vec![
                sup::acr_child_spec(
                    sym("wss-listener"),
                    (|| {
                        ws_accept_loop(lfd, reaper, poll_ms)
                    })
                )
            ];
            let sup_pid: Pid<WsSupCmd> = sup::start_supervisor_typed_opts(sym("one-for-one"), specs, 100, 60);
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
            make_wsserver(lfd, bound_port, sup_pid, reaper)
        }
    }

    /// Start a supervised green-actor WSS server on port (0 = ephemeral) with default WsOpts.
    // !caps: (!io !fs-ro !actors !e)
    pub fn acr_wss_serve<R>(port: i64, cert_der: String, priv_seed: String, handler: impl Fn(WsConn) -> R) -> Option<WsServer> {
        acr_wss_serve_opts(port, cert_der, priv_seed, handler, acr_ws_default_opts())
    }

}

