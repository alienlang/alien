// [Alien pure view (rust) | 124 fns, 10 structs | 28 effectful]
// effects: spawn=6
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
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

pub mod acr_h3 {
    // export: h3frame, h3data, h3headers, h3settings, h3goaway, h3cancelpush, h3maxpushid, h3unknown, h3request, h3response, h3server, h3client, make-h3request, h3request-method, h3request-path, h3request-authority, h3request-headers, h3request-body, make-h3response, h3response-status, h3response-headers, h3response-body, h3client-conn, qpack-static-count, qpack-static-entry, qpack-encode-int, qpack-decode-int, qpack-encode-field-section, qpack-decode-field-section, h3-encode-frame, h3-encode-frames, h3-decode-frames, h3-header-get, h3-parse-request, h3-parse-response, h3-control-check, h3-control-check-client, h3-request-frame-check, h3-uni-check, acr-h3-start, acr-h3-start-opts, acr-h3-port, acr-h3-stop, acr-h3-connect, acr-h3-request, acr-h3-goaway, acr-h3-client-polling, acr-h3-close

    use acr_quic as q;

    /// Emit the continuation bytes of a prefix integer, 7 bits at a time.
    // local
    fn qint_tail(v: i64, acc: Vec<String>) -> String {
        if (v < 128) {
            bytes_concat(reverse(cons(bytes_byte(v), acc)))
        } else {
            qint_tail((v >> 7), cons(bytes_byte((128 | (v & 127))), acc))
        }
    }

    /// Encode v with an n-bit prefix; flags supplies the bits above the prefix in the first byte.
    pub fn qpack_encode_int(flags: i64, n: i64, v: i64) -> String {
        let maxp = al_wrap((al_wrap((1 << (n & 63))) - 1));
        if (v < maxp) {
            bytes_byte((flags | v))
        } else {
            concat(bytes_byte((flags | maxp)), qint_tail(al_wrap((v - maxp)), None))
        }
    }

    /// Largest prefix integer accepted (2^53 - 1), far below the fixnum range so sums never wrap.
    // local
    fn qint_max() -> i64 {
        9007199254740991
    }

    /// Fold continuation bytes, rejecting a shift beyond 49 bits and any value above qint-max, so a
    /// hostile encoding can never wrap into a negative index or length.
    // local
    fn qint_loop(s: String, off: i64, acc: i64, shift: i64) -> Option<(i64, i64)> {
        if ((off >= s.len()) || (shift > 49)) {
            None
        } else if (al_at(s, off) < 128) {
            let v = al_wrap((acc + al_wrap((al_at(s, off) << (shift & 63)))));
            if ((v < 0) || (v > qint_max())) {
                None
            } else {
                cons(v, al_wrap((off + 1)))
            }
        } else {
            qint_loop(s, al_wrap((off + 1)), al_wrap((acc + al_wrap(((al_at(s, off) & 127) << (shift & 63))))), al_wrap((shift + 7)))
        }
    }

    /// Decode an n-bit prefix integer at off as (value . next-offset), or nil when truncated/oversized.
    pub fn qpack_decode_int(s: String, off: i64, n: i64) -> Option<(i64, i64)> {
        if ((off < 0) || (off >= s.len()) || (n < 1) || (n > 8)) {
            None
        } else {
            let maxp = al_wrap((al_wrap((1 << (n & 63))) - 1));
            let v = (al_at(s, off) & maxp);
            if (v < maxp) {
                cons(v, al_wrap((off + 1)))
            } else {
                qint_loop(s, al_wrap((off + 1)), maxp, 0)
            }
        }
    }

    /// Encode a raw (non-Huffman) string literal with an n-bit length prefix under flags.
    // local
    fn qstr(flags: i64, n: i64, s: String) -> String {
        concat(qpack_encode_int(flags, n, s.len()), s)
    }

    /// Decode a string literal whose H bit is bit n of the first byte; Huffman strings are rejected.
    // local
    fn qstr_dec(s: String, off: i64, n: i64) -> Option<(String, i64)> {
        if ((off >= s.len()) || ((al_at(s, off) & al_wrap((1 << (n & 63)))) == al_wrap((1 << (n & 63))))) {
            None
        } else {
            let r = qpack_decode_int(s, off, n);
            if (r.is_none() || (head(r) < 0) || (al_wrap((tail(r) + head(r))) > s.len())) {
                None
            } else {
                cons(
                    (&s[tail(r)..al_wrap((tail(r) + head(r)))] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    al_wrap((tail(r) + head(r)))
                )
            }
        }
    }

    /// Static table names, indexed 0..98.
    // local
    fn st_names() -> Vec<String> {
        vec![
            ":authority",
            ":path",
            "age",
            "content-disposition",
            "content-length",
            "cookie",
            "date",
            "etag",
            "if-modified-since",
            "if-none-match",
            "last-modified",
            "link",
            "location",
            "referer",
            "set-cookie",
            ":method",
            ":method",
            ":method",
            ":method",
            ":method",
            ":method",
            ":method",
            ":scheme",
            ":scheme",
            ":status",
            ":status",
            ":status",
            ":status",
            ":status",
            "accept",
            "accept",
            "accept-encoding",
            "accept-ranges",
            "access-control-allow-headers",
            "access-control-allow-headers",
            "access-control-allow-origin",
            "cache-control",
            "cache-control",
            "cache-control",
            "cache-control",
            "cache-control",
            "cache-control",
            "content-encoding",
            "content-encoding",
            "content-type",
            "content-type",
            "content-type",
            "content-type",
            "content-type",
            "content-type",
            "content-type",
            "content-type",
            "content-type",
            "content-type",
            "content-type",
            "range",
            "strict-transport-security",
            "strict-transport-security",
            "strict-transport-security",
            "vary",
            "vary",
            "x-content-type-options",
            "x-xss-protection",
            ":status",
            ":status",
            ":status",
            ":status",
            ":status",
            ":status",
            ":status",
            ":status",
            ":status",
            "accept-language",
            "access-control-allow-credentials",
            "access-control-allow-credentials",
            "access-control-allow-headers",
            "access-control-allow-methods",
            "access-control-allow-methods",
            "access-control-allow-methods",
            "access-control-expose-headers",
            "access-control-request-headers",
            "access-control-request-method",
            "access-control-request-method",
            "alt-svc",
            "authorization",
            "content-security-policy",
            "early-data",
            "expect-ct",
            "forwarded",
            "if-range",
            "origin",
            "purpose",
            "server",
            "timing-allow-origin",
            "upgrade-insecure-requests",
            "user-agent",
            "x-forwarded-for",
            "x-frame-options",
            "x-frame-options"
        ]
    }

    /// Static table values, indexed 0..98.
    // local
    fn st_values() -> Vec<String> {
        vec![
            "",
            "/",
            "0",
            "",
            "0",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "",
            "CONNECT",
            "DELETE",
            "GET",
            "HEAD",
            "OPTIONS",
            "POST",
            "PUT",
            "http",
            "https",
            "103",
            "200",
            "304",
            "404",
            "503",
            "*/*",
            "application/dns-message",
            "gzip, deflate, br",
            "bytes",
            "cache-control",
            "content-type",
            "*",
            "max-age=0",
            "max-age=2592000",
            "max-age=604800",
            "no-cache",
            "no-store",
            "public, max-age=31536000",
            "br",
            "gzip",
            "application/dns-message",
            "application/javascript",
            "application/json",
            "application/x-www-form-urlencoded",
            "image/gif",
            "image/jpeg",
            "image/png",
            "text/css",
            "text/html; charset=utf-8",
            "text/plain",
            "text/plain;charset=utf-8",
            "bytes=0-",
            "max-age=31536000",
            "max-age=31536000; includesubdomains",
            "max-age=31536000; includesubdomains; preload",
            "accept-encoding",
            "origin",
            "nosniff",
            "1; mode=block",
            "100",
            "204",
            "206",
            "302",
            "400",
            "403",
            "421",
            "425",
            "500",
            "",
            "FALSE",
            "TRUE",
            "*",
            "get",
            "get, post, options",
            "options",
            "content-length",
            "content-type",
            "get",
            "post",
            "clear",
            "",
            "script-src 'none'; object-src 'none'; base-uri 'none'",
            "1",
            "",
            "",
            "",
            "",
            "prefetch",
            "",
            "*",
            "1",
            "",
            "",
            "deny",
            "sameorigin"
        ]
    }

    /// Number of static table entries.
    pub fn qpack_static_count() -> i64 {
        99
    }

    /// Static table entry i as (name . value); i must be 0..98.
    pub fn qpack_static_entry(i: i64) -> (String, String) {
        cons(al_at(st_names(), i), al_at(st_values(), i))
    }

    /// Index of the first entry matching name (and value when want-value), or -1.
    // local
    fn st_find(ns: Vec<String>, vs: Vec<String>, name: String, value: String, want_value: bool, i: i64) -> i64 {
        if (i >= 99) {
            -1
        } else if ((al_at(ns, i) == name) && ((!al_truthy(&(want_value))) || (al_at(vs, i) == value))) {
            i
        } else {
            st_find(ns, vs, name, value, want_value, al_wrap((i + 1)))
        }
    }

    /// Fast-path static QPACK encoding for the common HTTP/3 pseudo-headers, returning "" on miss.
    // local
    fn enc_field_fast(name: String, value: String) -> String {
        if ((name == ":method") && (value == "GET")) {
            bytes_byte(209)
        } else if ((name == ":method") && (value == "POST")) {
            bytes_byte(212)
        } else if ((name == ":scheme") && (value == "https")) {
            bytes_byte(215)
        } else if ((name == ":status") && (value == "200")) {
            bytes_byte(217)
        } else if ((name == ":path") && (value == "/")) {
            bytes_byte(193)
        } else if (name == ":path") {
            concat(bytes_byte(81), qstr(0, 7, value))
        } else if ((name == ":authority") && (value.len() > 0)) {
            concat(bytes_byte(80), qstr(0, 7, value))
        } else {
            ""
        }
    }

    /// Encode one field line: indexed (static) when exact, else literal with static name reference,
    /// else literal with literal name; values are never Huffman coded and N (never-index) stays clear.
    // local
    fn enc_field(ns: Vec<String>, vs: Vec<String>, name: String, value: String) -> String {
        let fast = enc_field_fast(name, value);
        if (fast.len() > 0) {
            fast
        } else {
            let exact = st_find(ns, vs, name, value, true, 0);
            if (exact >= 0) {
                qpack_encode_int(192, 6, exact)
            } else {
                let ni = st_find(ns, vs, name, "", None, 0);
                if (ni >= 0) {
                    concat(qpack_encode_int(80, 4, ni), qstr(0, 7, value))
                } else {
                    concat(qstr(32, 3, name), qstr(0, 7, value))
                }
            }
        }
    }

    /// Encode field lines in order.
    // local
    fn enc_fields(ns: Vec<String>, vs: Vec<String>, fs: Vec<(String, String)>, acc: Vec<String>) -> String {
        if fs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            enc_fields(ns, vs, tail(fs), cons(enc_field(ns, vs, head(head(fs)), tail(head(fs))), acc))
        }
    }

    /// Encode a field section: zero Required Insert Count and Delta Base prefix, then the field lines.
    pub fn qpack_encode_field_section(fields: Vec<(String, String)>) -> String {
        concat(bytes_byte(0), bytes_byte(0), enc_fields(st_names(), st_values(), fields, None))
    }

    /// Decode one field line at off as ((name . value) . next), or nil for dynamic references or errors; the
    /// never-index N bit (0x20 of a name reference, 0x10 of a literal name) is accepted either way.
    // local
    fn dec_field(ns: Vec<String>, vs: Vec<String>, s: String, off: i64) -> Option<((String, String), i64)> {
        let b = al_at(s, off);
        if ((b & 192) == 192) {
            let r = qpack_decode_int(s, off, 6);
            if (r.is_none() || (head(r) < 0) || (head(r) >= 99)) {
                None
            } else {
                cons(cons(al_at(ns, head(r)), al_at(vs, head(r))), tail(r))
            }
        } else if ((b & 208) == 80) {
            let r = qpack_decode_int(s, off, 4);
            if (r.is_none() || (head(r) < 0) || (head(r) >= 99)) {
                None
            } else {
                let v = qstr_dec(s, tail(r), 7);
                if v.is_none() {
                    None
                } else {
                    cons(cons(al_at(ns, head(r)), head(v)), tail(v))
                }
            }
        } else if ((b & 224) == 32) {
            let nm = qstr_dec(s, off, 3);
            if nm.is_none() {
                None
            } else {
                let v = qstr_dec(s, tail(nm), 7);
                if v.is_none() {
                    None
                } else {
                    cons(cons(head(nm), head(v)), tail(v))
                }
            }
        } else {
            None
        }
    }

    /// Advertised SETTINGS_MAX_FIELD_SECTION_SIZE: the most uncompressed field section bytes accepted,
    /// counted as name + value + 32 per field line (RFC 9114 Section 4.2.2).
    // local
    fn max_field_section_size() -> i64 {
        65536
    }

    /// Most field lines accepted in one field section.
    // local
    fn max_field_lines() -> i64 {
        1024
    }

    /// Decode field lines until the end of the section, failing as soon as the decoded size (size so far)
    /// or the line count passes its limit, so a small encoded block cannot expand without bound.
    // local
    fn dec_fields(ns: Vec<String>, vs: Vec<String>, s: String, off: i64, size: i64, n: i64, acc: Vec<(String, String)>) -> Option<Vec<(String, String)>> {
        if (off >= s.len()) {
            reverse(acc)
        } else {
            let r = dec_field(ns, vs, s, off);
            if r.is_none() {
                None
            } else {
                let sz = al_wrap((size + al_wrap((32 + al_wrap((head(head(r)).len() + tail(head(r)).len()))))));
                if ((sz > max_field_section_size()) || (n >= max_field_lines())) {
                    None
                } else {
                    dec_fields(ns, vs, s, tail(r), sz, al_wrap((n + 1)), cons(head(r), acc))
                }
            }
        }
    }

    /// Decode a field section; a nonzero Required Insert Count (dynamic table use) is rejected, as is a
    /// Sign bit of 1, whose Base would be negative (RFC 9204 Section 4.5.1.2); any Delta Base with Sign 0 is
    /// allowed since the section references no dynamic entry. Sections larger than the advertised
    /// field section size are rejected, and an empty section decodes to the empty list.
    pub fn qpack_decode_field_section(s: String) -> Option<Vec<(String, String)>> {
        let ric = qpack_decode_int(s, 0, 8);
        if (ric.is_none() ||
            (!(head(ric) == 0)) ||
            (tail(ric) >= s.len()) ||
            ((al_at(s, tail(ric)) & 128) == 128)) {
            None
        } else {
            let base = qpack_decode_int(s, tail(ric), 7);
            if base.is_none() {
                None
            } else {
                dec_fields(st_names(), st_values(), s, tail(base), 0, 0, None)
            }
        }
    }

    /// Value of the first field named name, or "".
    pub fn h3_header_get(fs: Vec<(String, String)>, name: String) -> String {
        if fs.is_none() {
            ""
        } else if (head(head(fs)) == name) {
            tail(head(fs))
        } else {
            h3_header_get(tail(fs), name)
        }
    }

    /// HTTP/3 frames; H3Unknown keeps reserved/unknown frame types so receivers can skip them.
    #[derive(Debug, Clone, PartialEq)]
    pub enum H3Frame {
        H3Data(String),
        H3Headers(String),
        H3Settings(Vec<(i64, i64)>),
        H3Goaway(i64),
        H3CancelPush(i64),
        H3MaxPushId(i64),
        H3Unknown(i64, String),
    }

    /// Encode a varint the library produced itself; an out-of-range value is a bug.
    // local
    fn vlq(v: i64) -> String {
        let e = q::quic_vlq_encode(v);
        if e.is_none() {
            panic!("{}", "acr_h3: varint out of range");
        } else {
            e
        }
    }

    /// Encode SETTINGS identifier/value pairs.
    // local
    fn enc_settings(ps: Vec<(i64, i64)>, acc: Vec<String>) -> String {
        if ps.is_none() {
            bytes_concat(reverse(acc))
        } else {
            enc_settings(tail(ps), cons(concat(vlq(head(head(ps))), vlq(tail(head(ps)))), acc))
        }
    }

    /// Frame type and payload of a frame.
    // local
    fn frame_parts(f: H3Frame) -> (i64, String) {
        match f {
            acr_h3::H3Frame::H3Data(d) => {
                cons(0, d)
            }
            acr_h3::H3Frame::H3Headers(b) => {
                cons(1, b)
            }
            acr_h3::H3Frame::H3Settings(ps) => {
                cons(4, enc_settings(ps, None))
            }
            acr_h3::H3Frame::H3Goaway(id) => {
                cons(7, vlq(id))
            }
            acr_h3::H3Frame::H3CancelPush(id) => {
                cons(3, vlq(id))
            }
            acr_h3::H3Frame::H3MaxPushId(id) => {
                cons(13, vlq(id))
            }
            acr_h3::H3Frame::H3Unknown(ft, p) => {
                cons(ft, p)
            }
        }
    }

    /// Wire encoding: type varint, length varint, payload.
    pub fn h3_encode_frame(f: H3Frame) -> String {
        let p = frame_parts(f);
        concat(vlq(head(p)), vlq(tail(p).len()), tail(p))
    }

    /// Concatenated wire encoding of several frames.
    pub fn h3_encode_frames(fs: Vec<H3Frame>) -> String {
        bytes_concat(h3_enc_list(fs, None))
    }

    /// Encode frames into an ordered chunk list.
    // local
    fn h3_enc_list(fs: Vec<H3Frame>, acc: Vec<String>) -> Vec<String> {
        if fs.is_none() {
            reverse(acc)
        } else {
            h3_enc_list(tail(fs), cons(h3_encode_frame(head(fs)), acc))
        }
    }

    /// True for identifiers reserved for greasing (0x1f * N + 0x21).
    // local
    fn reserved_id(v: i64) -> bool {
        ((v >= 33) && (al_mod(al_wrap((v - 33)), 31) == 0))
    }

    /// True when a SETTINGS payload is a complete list of pairs with no duplicate and no HTTP/2-only ids;
    /// seen ids live in a map so the duplicate check stays linear.
    // local
    fn settings_valid(s: String, off: i64, seen: HashMap<i64, bool>) -> bool {
        if (off >= s.len()) {
            true
        } else {
            let k = q::quic_vlq_decode(s, off);
            if k.is_none() {
                None
            } else {
                let v = q::quic_vlq_decode(s, tail(k));
                if v.is_none() {
                    None
                } else if ((head(k) == 0) || ((head(k) >= 2) && (head(k) <= 5))) {
                    None
                } else if seen.contains_key(head(k)) {
                    None
                } else {
                    settings_valid(s, tail(v), map_put(seen, head(k), true))
                }
            }
        }
    }

    /// Bind adjacent QUIC varint results without attempting the second read when the first fails.
    // macro
    pub fn with_vlq_pair(names: Val, s: Val, off: Val, body: Val) -> Val {
        let fst = head(names);
        let snd = head(tail(names));
        vec![sym("let*"), vec![vec![fst, vec![sym("q/quic-vlq-decode"), s, off]], vec![snd, vec![sym("if"), vec![sym("null"), fst], None, vec![sym("q/quic-vlq-decode"), s, vec![sym("cdr"), fst]]]]], unquote_splicing(body)]
    }

    /// Decode the pairs of a validated SETTINGS payload.
    // local
    fn dec_settings(s: String, off: i64, acc: Vec<(i64, i64)>) -> Vec<(i64, i64)> {
        with_vlq_pair(k(v), s, off, if (k.is_none() || v.is_none()) {
            reverse(acc)
        } else {
            dec_settings(s, tail(v), cons(cons(head(k), head(v)), acc))
        })
    }

    /// Decode a payload that must be exactly one varint.
    // local
    fn dec_one(p: String) -> i64 {
        let r = q::quic_vlq_decode(p, 0);
        if ((!r.is_none()) && (tail(r) == p.len())) {
            head(r)
        } else {
            -1
        }
    }

    /// Build a frame of type ft from its payload; nil for malformed payloads, PUSH_PROMISE and HTTP/2 types.
    // local
    fn make_frame(ft: i64, p: String) -> Option<H3Frame> {
        if (ft == 0) {
            acr_h3::H3Frame::H3Data(p)
        } else if (ft == 1) {
            acr_h3::H3Frame::H3Headers(p)
        } else if (ft == 4) {
            if al_truthy(&(settings_valid(p, 0, HashMap::new()))) {
                acr_h3::H3Frame::H3Settings(dec_settings(p, 0, None))
            } else {
                None
            }
        } else if ((ft == 3) || (ft == 7) || (ft == 13)) {
            let v = dec_one(p);
            if (v < 0) {
                None
            } else if (ft == 3) {
                acr_h3::H3Frame::H3CancelPush(v)
            } else if (ft == 7) {
                acr_h3::H3Frame::H3Goaway(v)
            } else {
                acr_h3::H3Frame::H3MaxPushId(v)
            }
        } else if ((ft == 2) || (ft == 5) || (ft == 6) || (ft == 8) || (ft == 9)) {
            None
        } else {
            acr_h3::H3Frame::H3Unknown(ft, p)
        }
    }

    /// Status of the frame at off: 1 complete, 0 incomplete, -1 malformed (a varint that does not decode
    /// although 8 bytes are present); bounds use subtraction so a huge length cannot wrap.
    // local
    fn frame_status(s: String, off: i64) -> i64 {
        let t1 = q::quic_vlq_decode(s, off);
        if t1.is_none() {
            if (8 <= al_wrap((s.len() - off))) {
                -1
            } else {
                0
            }
        } else {
            let l1 = q::quic_vlq_decode(s, tail(t1));
            if l1.is_none() {
                if (8 <= al_wrap((s.len() - tail(t1)))) {
                    -1
                } else {
                    0
                }
            } else if ((head(l1) < 0) || (head(l1) > al_wrap((s.len() - tail(l1))))) {
                0
            } else {
                1
            }
        }
    }

    /// Decode the complete frame at off as (frame . next).
    // local
    fn frame_at(s: String, off: i64) -> Option<(H3Frame, i64)> {
        with_vlq_pair(t1(l1), s, off, if (t1.is_none() || l1.is_none()) {
            None
        } else {
            {
                let p0 = tail(l1);
                let n = head(l1);
                let f = if ((n < 0) || (n > al_wrap((s.len() - p0)))) {
                    None
                } else {
                    make_frame(head(t1), (&s[p0..al_wrap((p0 + n))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
                };
                if f.is_none() {
                    None
                } else {
                    cons(f, al_wrap((p0 + n)))
                }
            }
        })
    }

    /// Decode every frame in a complete buffer.
    // local
    fn dec_frames(s: String, off: i64, acc: Vec<H3Frame>) -> Option<Vec<H3Frame>> {
        if (off >= s.len()) {
            reverse(acc)
        } else {
            let r = frame_at(s, off);
            if r.is_none() {
                None
            } else {
                dec_frames(s, tail(r), cons(head(r), acc))
            }
        }
    }

    /// Decode a complete sequence of frames (a finished request or response stream), or nil.
    pub fn h3_decode_frames(s: String) -> Option<Vec<H3Frame>> {
        dec_frames(s, 0, None)
    }

    /// An HTTP/3 request as seen by handlers (headers exclude pseudo-header fields).
    pub struct H3Request {
        pub method: String,
        pub path: String,
        pub authority: String,
        pub headers: Vec<(String, String)>,
        pub body: String,
    }

    pub fn make_h3request(method: String, path: String, authority: String, headers: Vec<(String, String)>, body: String) -> H3Request {
        H3Request { method, path, authority, headers, body }
    }

    /// An HTTP/3 response (headers exclude :status).
    pub struct H3Response {
        pub status: i64,
        pub headers: Vec<(String, String)>,
        pub body: String,
    }

    pub fn make_h3response(status: i64, headers: Vec<(String, String)>, body: String) -> H3Response {
        H3Response { status, headers, body }
    }

    /// Control protocol of HTTP/3 server and client helper actors. H3Charge asks a server connection
    /// actor to reserve n buffered request-body bytes for the sending stream (n <= 0 releases, unanswered).
    #[derive(Debug, Clone, PartialEq)]
    pub enum H3Ctl {
        H3Stop(Pid<H3Ack>, i64),
        H3GoawaySeen(i64),
        H3Query(Pid<H3Ack>, i64),
        H3Polling(Pid<H3Ack>, i64),
        H3Claim(Pid<H3Ack>, i64, i64),
        H3Charge(Pid<H3Ack>, i64, i64),
    }

    /// Replies to H3Stop, H3Query, H3Polling, H3Claim and a positive H3Charge (1 granted, 0 refused).
    #[derive(Debug, Clone, PartialEq)]
    pub enum H3Ack {
        H3Ok(i64, i64),
    }

    /// Running HTTP/3 server handle.
    pub struct H3Server {
        pub lst: q::Quiclistener,
        pub pid: Pid<H3Ctl>,
        pub port: i64,
    }

    pub fn make_h3server(lst: q::Quiclistener, pid: Pid<H3Ctl>, port: i64) -> H3Server {
        H3Server { lst, pid, port }
    }

    /// Connected HTTP/3 client handle: QUIC connection, control stream id and helper actor.
    pub struct H3Client {
        pub conn: q::Quicconn,
        pub ctl_sid: i64,
        pub ctl: Pid<H3Ctl>,
        pub host: String,
    }

    pub fn make_h3client(conn: q::Quicconn, ctl_sid: i64, ctl: Pid<H3Ctl>, host: String) -> H3Client {
        H3Client { conn, ctl_sid, ctl, host }
    }

    /// Our SETTINGS: no dynamic table, no blocked streams, 64 KiB field sections, plus one grease pair.
    // local
    fn our_settings() -> H3Frame {
        acr_h3::H3Frame::H3Settings(vec![cons(1, 0), cons(7, 0), cons(6, 65536), cons(64, 7)])
    }

    /// Control stream preface: stream type 0x00, SETTINGS, then a reserved frame receivers must skip.
    // local
    fn control_preface() -> String {
        concat(bytes_byte(0), h3_encode_frame(our_settings()), h3_encode_frame(acr_h3::H3Frame::H3Unknown(33, "grease")))
    }

    /// Lowercase ASCII header names (RFC 9114 Section 4.2 requires lowercase field names).
    // local
    fn lower_loop(s: String, i: i64, acc: Vec<String>) -> String {
        if (i >= s.len()) {
            bytes_concat(reverse(acc))
        } else {
            let c = al_at(s, i);
            lower_loop(s, al_wrap((i + 1)), cons(bytes_byte((if ((c >= 65) && (c <= 90)) { al_wrap((c + 32)) } else { c })), acc))
        }
    }

    /// Lowercase every header name.
    // local
    fn lower_headers(hs: Vec<(String, String)>, acc: Vec<(String, String)>) -> Vec<(String, String)> {
        if hs.is_none() {
            reverse(acc)
        } else {
            lower_headers(tail(hs), cons(cons(lower_loop(head(head(hs)), 0, None), tail(head(hs))), acc))
        }
    }

    /// True for an RFC 9110 tchar that may appear in an HTTP/3 field name: lowercase letters, digits and
    /// !#$%&'*+-.^_`|~ (uppercase is malformed in HTTP/3, RFC 9114 Section 4.2).
    // local
    fn tchar_lower(c: i64) -> bool {
        (
            ((c >= 97) && (c <= 122)) ||
            (
                ((c >= 48) && (c <= 57)) ||
                (
                    (c == 33) ||
                    (
                        (c == 35) ||
                        (
                            (c == 36) ||
                            (
                                (c == 37) ||
                                (
                                    (c == 38) ||
                                    (
                                        (c == 39) ||
                                        (
                                            (c == 42) ||
                                            (
                                                (c == 43) ||
                                                (
                                                    (c == 45) ||
                                                    ((c == 46) || ((c == 94) || ((c == 95) || ((c == 96) || ((c == 124) || (c == 126))))))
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

    /// True when s[i..] is non-empty and made only of lowercase tchar bytes (an RFC 9110 token).
    // local
    fn token_lower(s: String, i: i64) -> bool {
        if (i >= s.len()) {
            (i > 0)
        } else if al_truthy(&(tchar_lower(al_at(s, i)))) {
            token_lower(s, al_wrap((i + 1)))
        } else {
            None
        }
    }

    /// True for any RFC 9110 tchar byte (including uppercase letters, used to validate :method).
    // local
    fn tchar(c: i64) -> bool {
        (if ((c >= 65) && (c <= 90)) { true } else { tchar_lower(c) })
    }

    /// True when s[i..] is non-empty and made only of RFC 9110 tchar bytes.
    // local
    fn token_ok(s: String, i: i64) -> bool {
        if (i >= s.len()) {
            (i > 0)
        } else if al_truthy(&(tchar(al_at(s, i)))) {
            token_ok(s, al_wrap((i + 1)))
        } else {
            None
        }
    }

    /// True for an ASCII letter (A-Z or a-z).
    // local
    fn alpha_p(c: i64) -> bool {
        (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)))
    }

    /// True when s[i..] matches RFC 3986 Section 3.1 scheme tail characters (ALPHA / DIGIT / "+" / "-" / ".").
    // local
    fn scheme_tail(s: String, i: i64) -> bool {
        if (i >= s.len()) {
            true
        } else {
            let c = al_at(s, i);
            if (al_truthy(&(alpha_p(c))) || ((c >= 48) && (c <= 57)) || (c == 43) || (c == 45) || (c == 46)) {
                scheme_tail(s, al_wrap((i + 1)))
            } else {
                None
            }
        }
    }

    /// True when s is a valid RFC 3986 URI scheme.
    // local
    fn scheme_ok(s: String) -> bool {
        if (s.len() > 0) {
            (if al_truthy(&(alpha_p(al_at(s, 0)))) { scheme_tail(s, 1) } else { None })
        } else {
            None
        }
    }

    /// True when s contains ASCII space or horizontal tab.
    // local
    fn has_ws(s: String) -> bool {
        ((bytes_find_byte(s, 0, 32) >= 0) || (bytes_find_byte(s, 0, 9) >= 0))
    }

    /// True when s is a well-formed :authority or host value (non-empty, no whitespace, userinfo or path/query/fragment).
    // local
    fn authority_ok(s: String) -> bool {
        (
            (s.len() > 0) &&
            (
                (!al_truthy(&(has_ws(s)))) &&
                (
                    (bytes_find_byte(s, 0, 64) < 0) &&
                    (
                        (bytes_find_byte(s, 0, 47) < 0) &&
                        ((bytes_find_byte(s, 0, 63) < 0) && (bytes_find_byte(s, 0, 35) < 0))
                    )
                )
            )
        )
    }

    /// True when n is a valid field name: a lowercase token, or ':' followed by one for pseudo-headers.
    // local
    fn name_ok(n: String) -> bool {
        if al_truthy(&(pseudo_p(n))) {
            if (n.len() > 1) {
                token_lower((&n[1..n.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0)
            } else {
                None
            }
        } else {
            token_lower(n, 0)
        }
    }

    /// True for a byte allowed in a field value: HTAB, SP, VCHAR or obs-text (RFC 9110 Section 5.5).
    // local
    fn value_byte(b: i64) -> bool {
        ((b == 9) || (((b >= 32) && (b <= 126)) || (b >= 128)))
    }

    /// True when s[i..] holds only field value bytes.
    // local
    fn value_bytes(s: String, i: i64) -> bool {
        if (i >= s.len()) {
            true
        } else if al_truthy(&(value_byte(al_at(s, i)))) {
            value_bytes(s, al_wrap((i + 1)))
        } else {
            None
        }
    }

    /// True when b is SP or HTAB.
    // local
    fn ows_byte(b: i64) -> bool {
        ((b == 32) || (b == 9))
    }

    /// True when s is not a valid field-content sequence: a control byte (NUL, CR, LF and other CTLs, DEL)
    /// or leading/trailing SP/HTAB makes the field malformed (RFC 9114 Sections 4.2 and 10.3).
    // local
    fn has_ctl(s: String) -> bool {
        if (!(al_truthy(&(value_bytes(s, 0))))) {
            true
        } else {
            if (s.len() > 0) {
                al_or(ows_byte(al_at(s, 0)), || ows_byte(al_at(s, al_wrap((s.len() - 1)))))
            } else {
                None
            }
        }
    }

    /// True when field names are lowercase RFC 9110 tokens, every value is valid field-content and every
    /// pseudo-header precedes the regular fields.
    // local
    fn fields_valid(fs: Vec<(String, String)>, seen_regular: bool) -> bool {
        if fs.is_none() {
            true
        } else {
            let n = head(head(fs));
            let pseudo = pseudo_p(n);
            if ((!al_truthy(&(name_ok(n)))) || al_truthy(&(has_ctl(tail(head(fs)))))) {
                None
            } else if (al_truthy(&(pseudo)) && al_truthy(&(seen_regular))) {
                None
            } else {
                fields_valid(tail(fs), (if al_truthy(&(seen_regular)) { seen_regular } else { (!al_truthy(&(pseudo))) }))
            }
        }
    }

    /// True for a pseudo-header field name (leading colon).
    // local
    fn pseudo_p(n: String) -> bool {
        ((n.len() > 0) && (al_at(n, 0) == 58))
    }

    /// True for connection-specific fields that make an HTTP/3 message malformed (RFC 9114 Section 4.2);
    /// te is allowed only with the value "trailers".
    // local
    fn conn_specific(n: String, v: String) -> bool {
        (
            (n == "connection") ||
            (
                (n == "keep-alive") ||
                (
                    (n == "proxy-connection") ||
                    ((n == "transfer-encoding") || ((n == "upgrade") || ((n == "te") && (!(v == "trailers")))))
                )
            )
        )
    }

    /// True when every pseudo-header is one of allowed and appears once, and no connection-specific
    /// field is present (RFC 9114 Sections 4.2 and 4.3).
    // local
    fn fields_allowed(fs: Vec<(String, String)>, allowed: Vec<String>, seen: Vec<String>) -> bool {
        if fs.is_none() {
            true
        } else {
            let n = head(head(fs));
            if al_truthy(&(conn_specific(n, tail(head(fs))))) {
                None
            } else if al_truthy(&(pseudo_p(n))) {
                if ((member(n, allowed)).is_none() || (!(member(n, seen)).is_none())) {
                    None
                } else {
                    fields_allowed(tail(fs), allowed, cons(n, seen))
                }
            } else {
                fields_allowed(tail(fs), allowed, seen)
            }
        }
    }

    /// Number of fields named name.
    // local
    fn count_field(fs: Vec<(String, String)>, name: String, acc: i64) -> i64 {
        if fs.is_none() {
            acc
        } else {
            count_field(tail(fs), name, (if (head(head(fs)) == name) { al_wrap((acc + 1)) } else { acc }))
        }
    }

    /// True when :authority and host headers (when present) are valid and consistent (RFC 9114 Section 4.3.1).
    // local
    fn host_authority_ok(fs: Vec<(String, String)>) -> bool {
        let ac = count_field(fs, ":authority", 0);
        let hc = count_field(fs, "host", 0);
        let au = h3_header_get(fs, ":authority");
        let ho = h3_header_get(fs, "host");
        if (hc <= 1) {
            if al_truthy(&((if (ac == 0) { true } else { authority_ok(au) }))) {
                if (hc == 0) {
                    true
                } else {
                    if al_truthy(&(authority_ok(ho))) {
                        ((ac == 0) || (lower_loop(au, 0, None) == lower_loop(ho, 0, None)))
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
    }

    /// True when :path is valid for the request scheme and method (RFC 9114 Section 4.3.1).
    // local
    fn path_ok(m: String, sc: String, p: String) -> bool {
        let sl = lower_loop(sc, 0, None);
        (
            (p.len() > 0) &&
            (
                (!al_truthy(&(has_ws(p)))) &&
                (
                    (!((sl == "http") || (sl == "https"))) ||
                    ((al_at(p, 0) == 47) || ((m == "OPTIONS") && (p == "*")))
                )
            )
        )
    }

    /// True for a well-formed request header section: valid names/values, only request pseudo-headers, each at
    /// most once, valid :method token, consistent :authority/host, and :scheme plus :path for every method but CONNECT.
    // local
    fn request_fields_ok(fs: Vec<(String, String)>) -> bool {
        let m = h3_header_get(fs, ":method");
        let sc = h3_header_get(fs, ":scheme");
        let p = h3_header_get(fs, ":path");
        if al_truthy(&(fields_valid(fs, None))) {
            if al_truthy(&(fields_allowed(fs, vec![":method", ":scheme", ":authority", ":path"], None))) {
                if al_truthy(&(token_ok(m, 0))) {
                    if al_truthy(&(host_authority_ok(fs))) {
                        if (m == "CONNECT") {
                            (
                                (count_field(fs, ":scheme", 0) == 0) &&
                                ((count_field(fs, ":path", 0) == 0) && (count_field(fs, ":authority", 0) == 1))
                            )
                        } else {
                            (if al_truthy(&(scheme_ok(sc))) { path_ok(m, sc, p) } else { None })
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

    /// True for a well-formed response header section: valid names and exactly one :status pseudo-header.
    // local
    fn response_fields_ok(fs: Vec<(String, String)>) -> bool {
        if al_truthy(&(fields_valid(fs, None))) {
            if al_truthy(&(fields_allowed(fs, vec![":status"], None))) {
                (count_field(fs, ":status", 0) == 1)
            } else {
                None
            }
        } else {
            None
        }
    }

    /// True when a trailer section decodes and is well formed: valid names, no pseudo-headers and no
    /// connection-specific fields (RFC 9114 Section 4.1).
    // local
    fn trailers_ok(blk: String) -> bool {
        let fs = qpack_decode_field_section(blk);
        if (!fs.is_none()) {
            (if al_truthy(&(fields_valid(fs, None))) { fields_allowed(fs, None, None) } else { None })
        } else {
            None
        }
    }

    /// Regular (non-pseudo) fields in order.
    // local
    fn regular_fields(fs: Vec<(String, String)>, acc: Vec<(String, String)>) -> Vec<(String, String)> {
        if fs.is_none() {
            reverse(acc)
        } else {
            regular_fields(tail(fs), (if al_truthy(&(pseudo_p(head(head(fs))))) { acc } else { cons(head(fs), acc) }))
        }
    }

    /// Concatenate DATA payloads, skipping unknown frames; nil when HEADERS appear after DATA except one
    /// valid trailer section, or when anything follows the trailers.
    // local
    fn data_body(fs: Vec<H3Frame>, acc: Vec<String>, trailers: bool) -> Option<String> {
        if fs.is_none() {
            bytes_concat(reverse(acc))
        } else {
            match head(fs) {
                acr_h3::H3Frame::H3Data(d) => {
                    if al_truthy(&(trailers)) {
                        None
                    } else {
                        data_body(tail(fs), cons(d, acc), None)
                    }
                }
                acr_h3::H3Frame::H3Headers(b) => {
                    if (al_truthy(&(trailers)) || (!al_truthy(&(trailers_ok(b))))) {
                        None
                    } else {
                        data_body(tail(fs), acc, true)
                    }
                }
                acr_h3::H3Frame::H3Unknown(_, _) => {
                    data_body(tail(fs), acc, trailers)
                }
                _ => {
                    None
                }
            }
        }
    }

    /// Drop leading unknown frames.
    // local
    fn skip_unknown(fs: Vec<H3Frame>) -> Vec<H3Frame> {
        if fs.is_none() {
            fs
        } else {
            match head(fs) {
                acr_h3::H3Frame::H3Unknown(_, _) => {
                    skip_unknown(tail(fs))
                }
                _ => {
                    fs
                }
            }
        }
    }

    /// Split DATA bodies into frames of at most 16 KiB.
    // local
    fn data_frames(body: String, off: i64, acc: Vec<H3Frame>) -> Vec<H3Frame> {
        if (off >= body.len()) {
            reverse(acc)
        } else {
            let e = (if (al_wrap((off + 16384)) < body.len()) { al_wrap((off + 16384)) } else { body.len() });
            data_frames(body, e, cons(
                acr_h3::H3Frame::H3Data((&body[off..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */)),
                acc
            ))
        }
    }

    /// Parse a complete request stream into an H3Request, or nil when malformed (H3_MESSAGE_ERROR).
    pub fn h3_parse_request(wire: String) -> Option<H3Request> {
        let fs0 = h3_decode_frames(wire);
        if fs0.is_none() {
            None
        } else {
            let fs = skip_unknown(fs0);
            if fs.is_none() {
                None
            } else {
                match head(fs) {
                    acr_h3::H3Frame::H3Headers(blk) => {
                        let fields = qpack_decode_field_section(blk);
                        let body = data_body(tail(fs), None, None);
                        if (fields.is_none() ||
                            body.is_none() ||
                            (!al_truthy(&(request_fields_ok(fields)))) ||
                            (!(al_truthy(&(length_ok(fields, body.len(), true)))))) {
                            None
                        } else {
                            make_h3request(
                                h3_header_get(fields, ":method"),
                                h3_header_get(fields, ":path"),
                                h3_header_get(fields, ":authority"),
                                regular_fields(fields, None),
                                body
                            )
                        }
                    }
                    _ => {
                        None
                    }
                }
            }
        }
    }

    /// Parse a decimal string of 1..18 digits, or -1.
    // local
    fn parse_dec(s: String, i: i64, acc: i64) -> i64 {
        if ((s.len() == 0) || (s.len() > 18)) {
            -1
        } else if (i >= s.len()) {
            acc
        } else if ((al_at(s, i) >= 48) && (al_at(s, i) <= 57)) {
            parse_dec(s, al_wrap((i + 1)), al_wrap((al_wrap((acc * 10)) + al_wrap((al_at(s, i) - 48)))))
        } else {
            -1
        }
    }

    /// True when content-length appears at most once with a decimal value that (when check) equals the
    /// received body length; duplicate, empty or non-numeric values are malformed.
    // local
    fn length_ok(fields: Vec<(String, String)>, n: i64, check: bool) -> bool {
        let k = count_field(fields, "content-length", 0);
        if (k == 0) {
            true
        } else if (k > 1) {
            None
        } else {
            let v = parse_dec(h3_header_get(fields, "content-length"), 0, 0);
            ((v >= 0) && ((!al_truthy(&(check))) || (v == n)))
        }
    }

    /// Parse a three-digit :status value, or -1.
    // local
    fn parse_status(s: String) -> i64 {
        if (!(s.len() == 3)) {
            -1
        } else {
            let a = al_wrap((al_at(s, 0) - 48));
            let b = al_wrap((al_at(s, 1) - 48));
            let c = al_wrap((al_at(s, 2) - 48));
            if ((a < 1) || (a > 9) || (b < 0) || (b > 9) || (c < 0) || (c > 9)) {
                -1
            } else {
                al_wrap((al_wrap((a * 100)) + al_wrap((al_wrap((b * 10)) + c))))
            }
        }
    }

    /// Skip interim (1xx) response header blocks after validating them; 101 is not valid in HTTP/3 and
    /// content-length or transfer-encoding on a 1xx response is malformed (RFC 9110 Sections 8.6, 15.2).
    // local
    fn final_response(fs: Vec<H3Frame>) -> Option<(Vec<(String, String)>, Vec<H3Frame>)> {
        let fs1 = skip_unknown(fs);
        if fs1.is_none() {
            None
        } else {
            match head(fs1) {
                acr_h3::H3Frame::H3Headers(blk) => {
                    let fields = qpack_decode_field_section(blk);
                    if (fields.is_none() || (!al_truthy(&(response_fields_ok(fields))))) {
                        None
                    } else {
                        let st = parse_status(h3_header_get(fields, ":status"));
                        if ((st < 0) || (st == 101)) {
                            None
                        } else if (st < 200) {
                            if ((count_field(fields, "content-length", 0) > 0) ||
                                (count_field(fields, "transfer-encoding", 0) > 0)) {
                                None
                            } else {
                                final_response(tail(fs1))
                            }
                        } else {
                            cons(fields, tail(fs1))
                        }
                    }
                }
                _ => {
                    None
                }
            }
        }
    }

    /// True for a final response that never has content: any response to HEAD, 204 and 304 (RFC 9110
    /// Section 6.4.1); its DATA must be empty and its content-length is not compared with the body.
    // local
    fn no_content(status: i64, head_2: bool) -> bool {
        (if al_truthy(&(head_2)) { head_2 } else { ((status == 204) || (status == 304)) })
    }

    /// Parse a complete response stream (interim 1xx blocks skipped; HEAD, 204 and 304 responses must
    /// carry no DATA bytes and skip the content-length body comparison) into an H3Response, or nil when
    /// malformed.
    pub fn h3_parse_response(wire: String, head_2: bool) -> Option<H3Response> {
        let fs = h3_decode_frames(wire);
        if fs.is_none() {
            None
        } else {
            let fr = final_response(fs);
            if fr.is_none() {
                None
            } else {
                let fields = head(fr);
                let body = data_body(tail(fr), None, None);
                let status = parse_status(h3_header_get(fields, ":status"));
                if (body.is_none() ||
                    (status < 0) ||
                    (al_truthy(&(no_content(status, head_2))) && (body.len() > 0)) ||
                    (!(al_truthy(&(length_ok(fields, body.len(), (!(al_truthy(&(no_content(status, head_2))))))))))) {
                    None
                } else {
                    make_h3response(status, regular_fields(fields, None), body)
                }
            }
        }
    }

    /// Drop pseudo-headers, content-length and connection-specific fields from application headers so
    /// the library-generated message stays well formed.
    // local
    fn user_headers(hs: Vec<(String, String)>, acc: Vec<(String, String)>) -> Vec<(String, String)> {
        if hs.is_none() {
            reverse(acc)
        } else {
            let n = head(head(hs));
            user_headers(tail(hs), if (al_truthy(&(pseudo_p(n))) ||
                    (n == "content-length") ||
                    (n == "te") ||
                    al_truthy(&(conn_specific(n, tail(head(hs)))))) {
                acc
            } else {
                cons(head(hs), acc)
            })
        }
    }

    /// Wire form of a response: HEADERS (with :status and content-length) and DATA frames; 204 and 304
    /// responses carry neither content-length nor DATA (RFC 9110 Sections 8.6, 15.3.5, 15.4.5) and HEAD
    /// responses keep content-length without DATA.
    // local
    fn response_wire(r: H3Response, head_2: bool) -> String {
        let body = h3response_body(r);
        let st = h3response_status(r);
        let bare = ((st == 204) || (st == 304));
        let fields = append(
            vec![cons(":status", st.to_string())],
            user_headers(lower_headers(h3response_headers(r), None), None),
            (if al_truthy(&(bare)) { None } else { vec![cons("content-length", body.len().to_string())] })
        );
        h3_encode_frames(cons(
            acr_h3::H3Frame::H3Headers(qpack_encode_field_section(fields)),
            (if (al_truthy(&(head_2)) || al_truthy(&(bare))) { None } else { data_frames(body, 0, None) })
        ))
    }

    /// H3 connection error for the first frame that may not appear on a request stream (RFC 9114 Sections
    /// 7.1, 7.2): HTTP/2-only types (0x02, 0x06, 0x08, 0x09) and control-only frames (CANCEL_PUSH,
    /// SETTINGS, GOAWAY, MAX_PUSH_ID) are H3_FRAME_UNEXPECTED (261), as is a client's PUSH_PROMISE; a
    /// server's PUSH_PROMISE is H3_ID_ERROR (264) since push is never enabled, and a frame truncated by the
    /// end of the stream is H3_FRAME_ERROR (262). Returns 0 when every frame is permitted.
    // local
    fn request_frame_code(s: String, off: i64, from_server: bool) -> i64 {
        if (off >= s.len()) {
            0
        } else {
            with_vlq_pair(t1(l1), s, off, {
                let ft = (if t1.is_none() { -1 } else { head(t1) });
                if ((ft == 2) ||
                    (ft == 3) ||
                    (ft == 4) ||
                    (ft == 6) ||
                    (ft == 7) ||
                    (ft == 8) ||
                    (ft == 9) ||
                    (ft == 13)) {
                    261
                } else if (ft == 5) {
                    if al_truthy(&(from_server)) {
                        264
                    } else {
                        261
                    }
                } else if (l1.is_none() || (head(l1) > al_wrap((s.len() - tail(l1))))) {
                    262
                } else {
                    request_frame_code(s, al_wrap((tail(l1) + head(l1))), from_server)
                }
            })
        }
    }

    /// Test hook: the H3 connection error for a complete request (from-server nil) or response stream, or 0.
    pub fn h3_request_frame_check(wire: String, from_server: bool) -> i64 {
        request_frame_code(wire, 0, from_server)
    }

    /// Read a stream to FIN within deadline-ns, refusing more than limit bytes; nil on error or timeout.
    // local
    // !caps: (!io !actors)
    fn read_to_fin(c: q::Quicconn, sid: i64, acc: Vec<String>, total: i64, limit: i64, deadline: i64) -> Option<String> {
        let left = al_wrap(al_div(al_wrap((deadline - sys_time_ns())), 1000000));
        if (left <= 0) {
            None
        } else {
            let r = q::quic_stream_recv(c, sid, (if (left < 5000) { left } else { 5000 }));
            if r.is_none() {
                None
            } else if (al_wrap((total + head(r).len())) > limit) {
                None
            } else if al_truthy(&(tail(r))) {
                bytes_concat(reverse(cons(head(r), acc)))
            } else {
                read_to_fin(c, sid, cons(head(r), acc), al_wrap((total + head(r).len())), limit, deadline)
            }
        }
    }

    /// Outcome of examining the start of a control stream buffer: code 0 means more data is needed, 1
    /// means one frame was consumed (next offset, GOAWAY id or -1, SETTINGS flag), and any code >= 256
    /// is the H3 error to close the connection with.
    pub struct H3CtlStep {
        pub code: i64,
        pub next: i64,
        pub goaway: i64,
        pub settings: bool,
    }

    pub fn make_h3ctlstep(code: i64, next: i64, goaway: i64, settings: bool) -> H3CtlStep {
        H3CtlStep { code, next, goaway, settings }
    }

    /// Largest control stream buffer kept while waiting for a frame to complete (64 KiB).
    // local
    fn ctl_buf_max() -> i64 {
        65536
    }

    /// H3 error for a complete control frame that failed to decode: malformed SETTINGS is
    /// H3_SETTINGS_ERROR, other malformed known frames H3_FRAME_ERROR and reserved HTTP/2 or
    /// PUSH_PROMISE types H3_FRAME_UNEXPECTED, all preceded by the SETTINGS-first rule.
    // local
    fn bad_ctl_code(buf: String, got: bool) -> i64 {
        let t1 = q::quic_vlq_decode(buf, 0);
        let ft = (if t1.is_none() { -1 } else { head(t1) });
        if (ft == 4) {
            if al_truthy(&(got)) {
                261
            } else {
                265
            }
        } else if (!al_truthy(&(got))) {
            266
        } else if ((ft == 3) || (ft == 7) || (ft == 13)) {
            262
        } else {
            261
        }
    }

    /// Declared payload length of the frame at the start of buf, or -1 while its header is incomplete.
    // local
    fn declared_len(buf: String) -> i64 {
        with_vlq_pair(t1(l1), buf, 0, (if l1.is_none() { -1 } else { head(l1) }))
    }

    /// Apply the control stream rules (RFC 9114 Sections 5.2, 6.2.1, 7.2) to the first frame in buf:
    /// SETTINGS must come first and only once, DATA/HEADERS are unexpected, and a buffer or declared frame
    /// payload over 64 KiB is H3_EXCESSIVE_LOAD before anything is decoded. A GOAWAY id may never exceed
    /// the previous one (last, -1 = none) and a client (the receiving side is a client) needs a
    /// client-initiated bidirectional stream id in GOAWAY (else H3_ID_ERROR) and never accepts MAX_PUSH_ID.
    // local
    fn control_next(buf: String, got: bool, client: bool, last: i64) -> H3CtlStep {
        let st = frame_status(buf, 0);
        if (st < 0) {
            make_h3ctlstep(262, 0, -1, None)
        } else if (declared_len(buf) > ctl_buf_max()) {
            make_h3ctlstep(263, 0, -1, None)
        } else if (st == 0) {
            if (buf.len() > al_wrap((ctl_buf_max() + 16))) {
                make_h3ctlstep(263, 0, -1, None)
            } else {
                make_h3ctlstep(0, 0, -1, None)
            }
        } else {
            let r = frame_at(buf, 0);
            if r.is_none() {
                make_h3ctlstep(bad_ctl_code(buf, got), 0, -1, None)
            } else {
                let nx = tail(r);
                match head(r) {
                    acr_h3::H3Frame::H3Settings(_) => {
                        if al_truthy(&(got)) {
                            make_h3ctlstep(261, 0, -1, None)
                        } else {
                            make_h3ctlstep(1, nx, -1, true)
                        }
                    }
                    acr_h3::H3Frame::H3Goaway(id) => {
                        if (!al_truthy(&(got))) {
                            make_h3ctlstep(266, 0, -1, None)
                        } else if ((al_truthy(&(client)) && (!((id & 3) == 0))) || ((last >= 0) && (id > last))) {
                            make_h3ctlstep(264, 0, -1, None)
                        } else {
                            make_h3ctlstep(1, nx, id, None)
                        }
                    }
                    acr_h3::H3Frame::H3Unknown(_, _) => {
                        if al_truthy(&(got)) {
                            make_h3ctlstep(1, nx, -1, None)
                        } else {
                            make_h3ctlstep(266, 0, -1, None)
                        }
                    }
                    acr_h3::H3Frame::H3MaxPushId(_) => {
                        if (!al_truthy(&(got))) {
                            make_h3ctlstep(266, 0, -1, None)
                        } else if al_truthy(&(client)) {
                            make_h3ctlstep(261, 0, -1, None)
                        } else {
                            make_h3ctlstep(1, nx, -1, None)
                        }
                    }
                    acr_h3::H3Frame::H3CancelPush(_) => {
                        if al_truthy(&(got)) {
                            make_h3ctlstep(1, nx, -1, None)
                        } else {
                            make_h3ctlstep(266, 0, -1, None)
                        }
                    }
                    _ => {
                        make_h3ctlstep((if al_truthy(&(got)) { 261 } else { 266 }), 0, -1, None)
                    }
                }
            }
        }
    }

    /// Fold control-next over a whole buffer, returning the first H3 error code or 0.
    // local
    fn ctl_check(buf: String, got: bool, client: bool, last: i64) -> i64 {
        let s = control_next(buf, got, client, last);
        if (h3ctlstep_code(s) == 1) {
            ctl_check((&buf[h3ctlstep_next(s)..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (if al_truthy(&(got)) { got } else { h3ctlstep_settings(s) }), client, (if (h3ctlstep_goaway(s) >= 0) { h3ctlstep_goaway(s) } else { last }))
        } else {
            h3ctlstep_code(s)
        }
    }

    /// Test hook: run the control stream rules a server applies to a client's control stream bytes
    /// (after the stream type); returns the H3 error code the connection would close with, or 0.
    pub fn h3_control_check(buf: String) -> i64 {
        ctl_check(buf, None, None, -1)
    }

    /// Test hook: the control stream rules a client applies to a server's control stream bytes.
    pub fn h3_control_check_client(buf: String) -> i64 {
        ctl_check(buf, None, true, -1)
    }

    /// H3 error for a new peer unidirectional stream of type ty given the critical types already seen:
    /// push streams and duplicate control/QPACK streams are H3_STREAM_CREATION_ERROR (259), else 0.
    pub fn h3_uni_check(claimed: Vec<i64>, ty: i64) -> i64 {
        if (ty == 1) {
            259
        } else if (((ty == 0) || (ty == 2) || (ty == 3)) && (!(member(ty, claimed)).is_none())) {
            259
        } else {
            0
        }
    }

    /// True while the QUIC connection is still open (a closed or vanished connection ends reads quietly).
    // local
    // !caps: (!io !actors)
    fn conn_open(c: q::Quicconn) -> bool {
        let st = q::quic_stats(c);
        ((!st.is_none()) && (q::quicstats_state(st) < 2))
    }

    /// A critical stream ended: close with H3_CLOSED_CRITICAL_STREAM unless the connection is already closing.
    // local
    // !caps: (!io !actors)
    fn critical_closed(c: q::Quicconn) -> Symbol {
        if al_truthy(&(conn_open(c))) {
            q::quic_close(c, 260, "critical stream closed");
            sym("error")
        } else {
            sym("closed")
        }
    }

    /// Read and act on a peer control stream: SETTINGS first, GOAWAY reported to owner; violations close
    /// the connection with the H3 error from control-next, and the stream ending closes it with 260.
    // local
    // !caps: (!io !actors)
    fn control_loop(c: q::Quicconn, sid: i64, buf: String, got_settings: bool, owner: Pid<H3Ctl>, client: bool, last: i64) -> Symbol {
        let s = control_next(buf, got_settings, client, last);
        let code = h3ctlstep_code(s);
        if (code >= 256) {
            q::quic_close(c, code, "control stream error");
            sym("error")
        } else if (code == 1) {
            if (h3ctlstep_goaway(s) >= 0) {
                send(owner, acr_h3::H3Ctl::H3GoawaySeen(h3ctlstep_goaway(s)));
            }
            control_loop(c, sid, (&buf[h3ctlstep_next(s)..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (if al_truthy(&(got_settings)) { got_settings } else { h3ctlstep_settings(s) }), owner, client, (if (h3ctlstep_goaway(s) >= 0) { h3ctlstep_goaway(s) } else { last }))
        } else {
            let r = q::quic_stream_recv(c, sid, 30000);
            if r.is_none() {
                critical_closed(c)
            } else if al_truthy(&(tail(r))) {
                critical_closed(c)
            } else {
                control_loop(c, sid, concat(buf, head(r)), got_settings, owner, client, last)
            }
        }
    }

    /// Discard the rest of an unknown unidirectional stream.
    // local
    // !caps: (!io !actors)
    fn drain_loop(c: q::Quicconn, sid: i64) -> Symbol {
        let r = q::quic_stream_recv(c, sid, 30000);
        if (r.is_none() || al_truthy(&(tail(r)))) {
            sym("done")
        } else {
            drain_loop(c, sid)
        }
    }

    /// Discard QPACK encoder/decoder instructions (the dynamic table is disabled); the stream ending is
    /// H3_CLOSED_CRITICAL_STREAM.
    // local
    // !caps: (!io !actors)
    fn critical_drain(c: q::Quicconn, sid: i64) -> Symbol {
        let r = q::quic_stream_recv(c, sid, 30000);
        if (r.is_none() || al_truthy(&(tail(r)))) {
            critical_closed(c)
        } else {
            critical_drain(c, sid)
        }
    }

    /// Ask the connection owner to register a critical stream type; returns the H3 error code (0 = ok,
    /// -1 when the owner did not answer).
    // local
    // !caps: (!io !actors)
    fn claim_type(owner: Pid<H3Ctl>, ty: i64) -> i64 {
        let tag = sys_time_ns();
        send(owner, acr_h3::H3Ctl::H3Claim(self_(), tag, ty));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                -1
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h3::H3Ack::H3Ok(tg, v) if (tg == tag) => {
                        v
                    }
                    _ => None
                }
            }
        }
    }

    /// Peer unidirectional stream: dispatch on the stream type varint (at most 8 bytes; larger types
    /// are unknown and drained); control and QPACK streams are registered with the owner first.
    // local
    // !caps: (!io !actors)
    fn uni_stream(c: q::Quicconn, sid: i64, owner: Pid<H3Ctl>, buf: String, client: bool) -> Symbol {
        let ty = q::quic_vlq_decode(buf, 0);
        if (ty.is_none() && (buf.len() >= 8)) {
            drain_loop(c, sid)
        } else if ty.is_none() {
            let r = q::quic_stream_recv(c, sid, 30000);
            if (r.is_none() || (al_truthy(&(tail(r))) && (head(r).len() == 0))) {
                sym("closed")
            } else {
                uni_stream(c, sid, owner, concat(buf, head(r)), client)
            }
        } else if (head(ty) > 3) {
            drain_loop(c, sid)
        } else {
            let code = claim_type(owner, head(ty));
            let rest = (&buf[tail(ty)..buf.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            if (code < 0) {
                sym("closed")
            } else if (code > 0) {
                q::quic_close(c, code, "unidirectional stream not allowed");
                sym("error")
            } else if (head(ty) == 0) {
                control_loop(c, sid, rest, None, owner, client, -1)
            } else {
                critical_drain(c, sid)
            }
        }
    }

    /// Largest request (frames as received) one stream may buffer before it is refused (16 MiB).
    // local
    fn max_request_bytes() -> i64 {
        16777216
    }

    /// Default request-body bytes one server connection may buffer across all of its unfinished request
    /// streams (16 MiB, the acr_h2 per-connection cap; acr-h3-start-opts sets another); without it a single peer
    /// could pin up to 100 streams x 16 MiB, since QUIC keeps granting credit while each stream's reader consumes.
    // local
    fn conn_body_budget() -> i64 {
        16777216
    }

    /// Bytes each request stream buffers before charging the connection budget, and the reservation step
    /// after that, so requests up to 64 KiB never message the connection actor.
    // local
    fn body_quantum() -> i64 {
        65536
    }

    /// Ask the connection actor to reserve n more buffered request bytes for this stream; nil when the
    /// connection budget is exhausted or the actor does not answer.
    // local
    // !caps: (!io !actors)
    fn reserve(owner: Pid<H3Ctl>, n: i64) -> bool {
        let tag = sys_time_ns();
        send(owner, acr_h3::H3Ctl::H3Charge(self_(), tag, n));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h3::H3Ack::H3Ok(tg, v) if (tg == tag) => {
                        (v == 1)
                    }
                    _ => None
                }
            }
        }
    }

    /// Outcome of reading one request stream: the frames (nil on error, timeout, size limit or refusal),
    /// the bytes reserved from the connection budget (to release) and whether the budget refused it.
    pub struct H3Body {
        pub wire: Option<String>,
        pub held: i64,
        pub refused: bool,
    }

    pub fn make_h3body(wire: Option<String>, held: i64, refused: bool) -> H3Body {
        H3Body { wire, held, refused }
    }

    /// Server read-to-fin: past the free first quantum, buffered bytes are reserved from the connection
    /// budget one quantum at a time, and a refusal stops buffering at once.
    // local
    // !caps: (!io !actors)
    fn read_request(c: q::Quicconn, sid: i64, owner: Pid<H3Ctl>, acc: Vec<String>, total: i64, held: i64, deadline: i64) -> H3Body {
        let left = al_wrap(al_div(al_wrap((deadline - sys_time_ns())), 1000000));
        if (left <= 0) {
            make_h3body(None, held, None)
        } else {
            let r = q::quic_stream_recv(c, sid, (if (left < 5000) { left } else { 5000 }));
            if r.is_none() {
                make_h3body(None, held, None)
            } else {
                let n = al_wrap((total + head(r).len()));
                let need = al_wrap((n - al_wrap((body_quantum() + held))));
                let grant = if (need <= 0) {
                    0
                } else {
                    al_wrap((body_quantum() * al_wrap(al_div(al_wrap((need + al_wrap((body_quantum() - 1)))), body_quantum()))))
                };
                if (n > max_request_bytes()) {
                    make_h3body(None, held, None)
                } else if ((grant > 0) && (!(al_truthy(&(reserve(owner, grant)))))) {
                    make_h3body(None, held, true)
                } else if al_truthy(&(tail(r))) {
                    make_h3body(bytes_concat(reverse(cons(head(r), acc))), al_wrap((held + grant)), None)
                } else {
                    read_request(c, sid, owner, cons(head(r), acc), n, al_wrap((held + grant)), deadline)
                }
            }
        }
    }

    /// Discard the rest of a refused request stream until FIN, reset or the deadline: without
    /// STOP_SENDING the peer keeps sending, and only reading returns that flow-control credit.
    // local
    // !caps: (!io !actors)
    fn drain_until(c: q::Quicconn, sid: i64, deadline: i64) -> Symbol {
        let left = al_wrap(al_div(al_wrap((deadline - sys_time_ns())), 1000000));
        if (left <= 0) {
            sym("drained")
        } else {
            let r = q::quic_stream_recv(c, sid, (if (left < 5000) { left } else { 5000 }));
            if (r.is_none() || al_truthy(&(tail(r)))) {
                sym("drained")
            } else {
                drain_until(c, sid, deadline)
            }
        }
    }

    /// Request stream actor: read within the connection budget, release the reservation, run the
    /// handler and write the response with FIN. A frame that may not appear on a request stream closes the
    /// connection with its H3 error code; a malformed or oversized request resets the stream with
    /// H3_MESSAGE_ERROR and a budget refusal with H3_EXCESSIVE_LOAD, then the rest is drained.
    /// The !e parameter publishes the handler's capabilities, so calling it needs no dynamic dispatch.
    // local
    // !caps: (!io !actors !e)
    fn request_actor(c: q::Quicconn, sid: i64, owner: Pid<H3Ctl>, handler: impl Fn(H3Request) -> H3Response) -> Symbol {
        let deadline = al_wrap((sys_time_ns() + 30000000000));
        let rd = read_request(c, sid, owner, None, 0, 0, deadline);
        let _rel = if (h3body_held(rd) > 0) {
            send(owner, acr_h3::H3Ctl::H3Charge(self_(), 0, al_wrap((0 - h3body_held(rd)))))
        } else {
            None
        };
        let wire = h3body_wire(rd);
        let code = (if wire.is_none() { 0 } else { request_frame_code(wire, 0, None) });
        let req = (if (wire.is_none() || (code > 0)) { None } else { h3_parse_request(wire) });
        if (code > 0) {
            q::quic_close(c, code, "frame not allowed on request stream");
            sym("error")
        } else if req.is_none() {
            q::quic_stream_reset(c, sid, (if al_truthy(&(h3body_refused(rd))) { 263 } else { 270 }));
            if wire.is_none() {
                drain_until(c, sid, deadline)
            } else {
                sym("malformed")
            }
        } else {
            let resp = handler(req);
            q::quic_stream_send(c, sid, response_wire(resp, (h3request_method(req) == "HEAD")), true);
            sym("served")
        }
    }

    /// Per-connection request-body accounting: the byte cap, the bytes currently reserved and each request
    /// actor's share (released when its body is complete or the actor exits).
    pub struct H3Budget {
        pub cap: i64,
        pub held: i64,
        pub charged: HashMap<Pid<H3Ack>, i64>,
    }

    pub fn make_h3budget(cap: i64, held: i64, charged: HashMap<Pid<H3Ack>, i64>) -> H3Budget {
        H3Budget { cap, held, charged }
    }

    /// Apply one H3Charge of n bytes from requester r (n <= 0 releases at most what r holds): returns
    /// (reply . budget), reply 1 when granted and 0 when the cap would be exceeded.
    // local
    fn budget_step(b: H3Budget, r: Pid<H3Ack>, n: i64) -> (i64, H3Budget) {
        let charged = h3budget_charged(b);
        let held = h3budget_held(b);
        let have = al_map_get_or(charged, r, 0);
        let d = (if (n > 0) { (if (al_wrap((held + n)) <= h3budget_cap(b)) { n } else { 0 }) } else { (if (have < al_wrap((0 - n))) { al_wrap((0 - have)) } else { n }) });
        let left = al_wrap((have + d));
        cons(
            (if ((n <= 0) || (d > 0)) { 1 } else { 0 }),
            make_h3budget(
                h3budget_cap(b),
                al_wrap((held + d)),
                (if (left > 0) { map_put(charged, r, left) } else { (if charged.contains_key(r) { map_del(charged, r) } else { charged }) })
            )
        )
    }

    /// Release whatever an exited request actor p still held.
    // local
    fn budget_drop(b: H3Budget, p: Pid<H3Ack>) -> H3Budget {
        let charged = h3budget_charged(b);
        if charged.contains_key(p) {
            make_h3budget(h3budget_cap(b), al_wrap((h3budget_held(b) - charged.get(p))), map_del(charged, p))
        } else {
            b
        }
    }

    /// Remove one entry from a request tracking map if present.
    // local
    fn untrack(active: HashMap<Pid<H3Ctl>, i64>, p: Pid<H3Ctl>) -> HashMap<Pid<H3Ctl>, i64> {
        if active.contains_key(p) {
            map_del(active, p)
        } else {
            active
        }
    }

    /// Wait for in-flight requests to finish (bounded), then close with H3_NO_ERROR. Budget requests keep
    /// being answered so uploads already in flight can complete during the drain.
    // local
    // !caps: (!io !actors)
    fn conn_drain(c: q::Quicconn, active: HashMap<Pid<H3Ctl>, i64>, deadline: i64, bud: H3Budget) -> bool {
        if ((map_keys(active).len() == 0) || (sys_time_ns() >= deadline)) {
            q::quic_close(c, 256, "server shutdown")
        } else {
            let __xar_msg = recv_timeout(50); // recv-match
            match __xar_msg {
                None => {
                    conn_drain(c, active, deadline, bud)
                }
                Some(__xar_m) => {
                    if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                        let p = head(tail(__xar_m));
                        conn_drain(c, untrack(active, p), deadline, budget_drop(bud, p))
                    } else if matches!(__xar_m, acr_h3::H3Ctl::H3Charge(..)) {
                        let reply = __xar_m.reply;
                        let rtag = __xar_m.tag;
                        let n = __xar_m.n;
                        let r = budget_step(bud, reply, n);
                        if (n > 0) {
                            send(reply, acr_h3::H3Ack::H3Ok(rtag, head(r)));
                        }
                        conn_drain(c, active, deadline, tail(r))
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Per-connection server actor: control stream, request dispatch, critical unidirectional stream
    /// registration (claimed types), the request-body budget and graceful GOAWAY shutdown.
    // local
    // !caps: (!io !actors !e)
    fn server_conn(c: q::Quicconn, handler: impl Fn(H3Request) -> H3Response, ctl_sid: i64, tag: i64, active: HashMap<Pid<H3Ctl>, i64>, max_bidi: i64, claimed: Vec<i64>, bud: H3Budget) -> Symbol {
        let __xar_msg = recv_timeout(60000); // recv-match
        match __xar_msg {
            None => {
                server_conn(c, handler, ctl_sid, tag, active, max_bidi, claimed, bud)
            }
            Some(__xar_m) => {
                if (false && (tg == tag)) {
                    if (sid >= 0) {
                        let me = self_();
                        let p = if ((sid & 2) == 2) {
                            spawn(
                                (|| {
                                    uni_stream(c, sid, me, "", None)
                                }),
                                None
                            )
                        } else {
                            spawn(
                                (|| {
                                    request_actor(c, sid, me, handler)
                                }),
                                None
                            )
                        };
                        let ntag = sys_time_ns();
                        monitor(p);
                        q::quic_accept_stream_async(c, ntag, 1000);
                        server_conn(c, handler, ctl_sid, ntag, (if ((sid & 2) == 2) { active } else { map_put(active, p, sid) }), (if ((sid & 2) == 2) { max_bidi } else { (if (sid > max_bidi) { sid } else { max_bidi }) }), claimed, bud)
                    } else {
                        if (!al_truthy(&(conn_open(c)))) {
                            sym("closed")
                        } else {
                            let ntag = sys_time_ns();
                            q::quic_accept_stream_async(c, ntag, 1000);
                            server_conn(c, handler, ctl_sid, ntag, active, max_bidi, claimed, bud)
                        }
                    }
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3Claim(..)) {
                    let reply = __xar_m.reply;
                    let rtag = __xar_m.tag;
                    let ty = __xar_m.ty;
                    let code = h3_uni_check(claimed, ty);
                    send(reply, acr_h3::H3Ack::H3Ok(rtag, code));
                    server_conn(c, handler, ctl_sid, tag, active, max_bidi, (if (code == 0) { cons(ty, claimed) } else { claimed }), bud)
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3Charge(..)) {
                    let reply = __xar_m.reply;
                    let rtag = __xar_m.tag;
                    let n = __xar_m.n;
                    let r = budget_step(bud, reply, n);
                    if (n > 0) {
                        send(reply, acr_h3::H3Ack::H3Ok(rtag, head(r)));
                    }
                    server_conn(c, handler, ctl_sid, tag, active, max_bidi, claimed, tail(r))
                } else if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                    let p = head(tail(__xar_m));
                    let reason = head(tail(tail(__xar_m)));
                    if (active.contains_key(p) && (!(al_eq(reason, sym("normal"))))) {
                        q::quic_stream_reset(c, active.get(p), 258);
                    }
                    server_conn(c, handler, ctl_sid, tag, untrack(active, p), max_bidi, claimed, budget_drop(bud, p))
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3Stop(..)) {
                    let reply = __xar_m.reply;
                    let rtag = __xar_m.tag;
                    let goaway = (if (max_bidi < 0) { 0 } else { al_wrap((max_bidi + 4)) });
                    q::quic_stream_send(c, ctl_sid, h3_encode_frame(acr_h3::H3Frame::H3Goaway(goaway)), None);
                    conn_drain(c, active, al_wrap((sys_time_ns() + 5000000000)), bud);
                    send(reply, acr_h3::H3Ack::H3Ok(rtag, goaway));
                    sym("stopped")
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3GoawaySeen(..)) {
                    server_conn(c, handler, ctl_sid, tag, active, max_bidi, claimed, bud)
                } else {
                    None
                }
            }
        }
    }

    /// Per-connection actor entry: open the control stream, then serve with a request-body budget of cap bytes.
    // local
    // !caps: (!io !actors !e)
    fn server_conn_start(c: q::Quicconn, handler: impl Fn(H3Request) -> H3Response, cap: i64) -> Symbol {
        let ctl = q::quic_open_stream(c, None);
        let tag = sys_time_ns();
        if (ctl < 0) {
            q::quic_close(c, 259, "cannot open control stream");
            sym("error")
        } else {
            q::quic_stream_send(c, ctl, control_preface(), None);
            q::quic_accept_stream_async(c, tag, 1000);
            server_conn(c, handler, ctl, tag, HashMap::new(), -1, None, make_h3budget(cap, 0, HashMap::new()))
        }
    }

    /// Ask every connection actor to shut down gracefully, all at once.
    // local
    // !caps: !actors
    fn send_stops(ps: Vec<Pid<H3Ctl>>, tag: i64) -> bool {
        if ps.is_none() {
            true
        } else {
            send(head(ps), acr_h3::H3Ctl::H3Stop(self_(), tag));
            send_stops(tail(ps), tag)
        }
    }

    /// Wait (bounded by deadline) until every connection actor acknowledged or exited.
    // local
    // !caps: (!io !actors)
    fn await_stops(ps: Vec<Pid<H3Ctl>>, tag: i64, deadline: i64) -> bool {
        let left = al_wrap(al_div(al_wrap((deadline - sys_time_ns())), 1000000));
        if (ps.is_none() || (left <= 0)) {
            ps.is_none()
        } else {
            let __xar_msg = recv_timeout(left); // recv-match
            match __xar_msg {
                None => {
                    None
                }
                Some(__xar_m) => {
                    if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                        let p = head(tail(__xar_m));
                        await_stops(remove_pid(ps, p, None), tag, deadline)
                    } else if (matches!(__xar_m, acr_h3::H3Ack::H3Ok(..)) && (|tg| (tg == tag))(__xar_m.tag)) {
                        let tg = __xar_m.tag;
                        await_stops(ps, tag, deadline)
                    } else {
                        None
                    }
                }
            }
        }
    }

    /// Remove a pid from a list.
    // local
    fn remove_pid(ps: Vec<Pid<H3Ctl>>, p: Pid<H3Ctl>, acc: Vec<Pid<H3Ctl>>) -> Vec<Pid<H3Ctl>> {
        if ps.is_none() {
            reverse(acc)
        } else if (head(ps) == p) {
            remove_pid(tail(ps), p, acc)
        } else {
            remove_pid(tail(ps), p, cons(head(ps), acc))
        }
    }

    /// Acceptor actor: accept QUIC connections and spawn a server actor (request-body budget cap) for each
    /// until stopped.
    // local
    // !caps: (!io !actors !e)
    fn acceptor(l: q::Quiclistener, handler: impl Fn(H3Request) -> H3Response, tag: i64, conns: Vec<Pid<H3Ctl>>, cap: i64) -> Symbol {
        let __xar_msg = recv_timeout(60000); // recv-match
        match __xar_msg {
            None => {
                acceptor(l, handler, tag, conns, cap)
            }
            Some(__xar_m) => {
                if (false && (tg == tag)) {
                    let ntag = sys_time_ns();
                    q::quic_accept_async(l, ntag, 1000);
                    if al_truthy(&(pidp(p))) {
                        let qc = q::make_quicconn(p, None);
                        let cp = spawn(
                            (|| {
                                server_conn_start(qc, handler, cap)
                            }),
                            None
                        );
                        monitor(cp);
                        acceptor(l, handler, ntag, cons(cp, conns), cap)
                    } else {
                        acceptor(l, handler, ntag, conns, cap)
                    }
                } else if (is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                    let p = head(tail(__xar_m));
                    acceptor(l, handler, tag, remove_pid(conns, p, None), cap)
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3Stop(..)) {
                    let reply = __xar_m.reply;
                    let rtag = __xar_m.tag;
                    {
                        let tag2 = sys_time_ns();
                        send_stops(conns, tag2);
                        await_stops(conns, tag2, al_wrap((sys_time_ns() + 20000000000)));
                    }
                    q::quic_listener_close(l);
                    send(reply, acr_h3::H3Ack::H3Ok(rtag, conns.len()));
                    sym("stopped")
                } else {
                    None
                }
            }
        }
    }

    /// Start an HTTP/3 server on 127.0.0.1-or-any host:port with an Ed25519 identity config, holding at most
    /// max-buffered bytes of unfinished request bodies per connection (a request past it is refused with
    /// H3_EXCESSIVE_LOAD, so it also bounds the largest request body).
    // !caps: (!io !actors !fs-ro !e)
    pub fn acr_h3_start_opts(host: String, port: i64, cfg: q::Quicconfig, handler: impl Fn(H3Request) -> H3Response, max_buffered: i64) -> Option<H3Server> {
        let l = q::quic_listen(host, port, cfg);
        let cap = (if (max_buffered < 0) { 0 } else { max_buffered });
        if l.is_none() {
            None
        } else {
            let p = spawn(
                (|| {
                    let tag = sys_time_ns();
                    q::quic_accept_async(l, tag, 1000);
                    acceptor(l, handler, tag, None, cap)
                }),
                None
            );
            make_h3server(l, p, q::quic_listener_port(l))
        }
    }

    /// Start an HTTP/3 server with the default 16 MiB per-connection request-body budget.
    // !caps: (!io !actors !fs-ro !e)
    pub fn acr_h3_start(host: String, port: i64, cfg: q::Quicconfig, handler: impl Fn(H3Request) -> H3Response) -> Option<H3Server> {
        acr_h3_start_opts(host, port, cfg, handler, conn_body_budget())
    }

    /// Bound UDP port of a server.
    pub fn acr_h3_port(s: H3Server) -> i64 {
        h3server_port(s)
    }

    /// Gracefully stop: GOAWAY on every connection, drain in-flight requests, CONNECTION_CLOSE
    /// with H3_NO_ERROR, then close the listener. Returns t once stopped.
    // !caps: (!io !actors)
    pub fn acr_h3_stop(s: H3Server) -> bool {
        let tag = sys_time_ns();
        send(h3server_pid(s), acr_h3::H3Ctl::H3Stop(self_(), tag));
        let __xar_msg = recv_timeout(30000); // recv-match
        match __xar_msg {
            None => {
                None
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h3::H3Ack::H3Ok(tg, _) if (tg == tag) => {
                        true
                    }
                    _ => None
                }
            }
        }
    }

    /// Client helper actor: read server unidirectional streams (a server-initiated bidirectional stream is
    /// H3_STREAM_CREATION_ERROR, RFC 9114 Section 6.1), register critical stream types and remember the
    /// GOAWAY id (-1 = none, validated by control-next); once the QUIC connection is gone (negative accept reply, :DOWN
    /// of the monitored QUIC actor, or a failed liveness check on the idle timeout) it stops polling.
    // local
    // !caps: (!io !actors)
    fn client_ctl(c: q::Quicconn, tag: i64, goaway: i64, claimed: Vec<i64>) -> Symbol {
        let __xar_msg = recv_timeout(60000); // recv-match
        match __xar_msg {
            None => {
                if al_truthy(&(conn_open(c))) {
                    client_ctl(c, tag, goaway, claimed)
                } else {
                    client_ctl_closed(goaway)
                }
            }
            Some(__xar_m) => {
                if ((is_pair(__xar_m) && (head(__xar_m) == sym("down")) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) &&
                    (|p| (p == q::quicconn_pid(c)))(head(tail(__xar_m)))) {
                    let p = head(tail(__xar_m));
                    client_ctl_closed(goaway)
                } else if (false && (tg == tag)) {
                    if ((sid < 0) && (!al_truthy(&(conn_open(c))))) {
                        client_ctl_closed(goaway)
                    } else if ((sid >= 0) && ((sid & 2) == 0)) {
                        q::quic_close(c, 259, "server-initiated bidirectional stream");
                        client_ctl_closed(goaway)
                    } else {
                        let ntag = sys_time_ns();
                        let me = self_();
                        if (sid >= 0) {
                            spawn(
                                (|| {
                                    uni_stream(c, sid, me, "", true)
                                }),
                                None
                            );
                        }
                        q::quic_accept_stream_async(c, ntag, 1000);
                        client_ctl(c, ntag, goaway, claimed)
                    }
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3Claim(..)) {
                    let reply = __xar_m.reply;
                    let rtag = __xar_m.tag;
                    let ty = __xar_m.ty;
                    let code = h3_uni_check(claimed, ty);
                    send(reply, acr_h3::H3Ack::H3Ok(rtag, code));
                    client_ctl(c, tag, goaway, (if (code == 0) { cons(ty, claimed) } else { claimed }))
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3GoawaySeen(..)) {
                    let id = __xar_m.id;
                    if ((goaway >= 0) && (id > goaway)) {
                        q::quic_close(c, 264, "GOAWAY id increased");
                        client_ctl(c, tag, goaway, claimed)
                    } else {
                        client_ctl(c, tag, id, claimed)
                    }
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3Query(..)) {
                    let reply = __xar_m.reply;
                    let rtag = __xar_m.tag;
                    send(reply, acr_h3::H3Ack::H3Ok(rtag, goaway));
                    client_ctl(c, tag, goaway, claimed)
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3Polling(..)) {
                    let reply = __xar_m.reply;
                    let rtag = __xar_m.tag;
                    send(reply, acr_h3::H3Ack::H3Ok(rtag, 1));
                    client_ctl(c, tag, goaway, claimed)
                } else if matches!(__xar_m, acr_h3::H3Ctl::H3Stop(..)) {
                    let reply = __xar_m.reply;
                    let rtag = __xar_m.tag;
                    send(reply, acr_h3::H3Ack::H3Ok(rtag, goaway));
                    sym("stopped")
                } else {
                    None
                }
            }
        }
    }

    /// Client helper after the QUIC connection closed: answer queries without polling the connection and
    /// exit on H3Stop or after 60 s without messages.
    // local
    // !caps: !actors
    fn client_ctl_closed(goaway: i64) -> Symbol {
        let __xar_msg = recv_timeout(60000); // recv-match
        match __xar_msg {
            None => {
                sym("closed")
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h3::H3Ctl::H3GoawaySeen(id) => {
                        client_ctl_closed((if (goaway < 0) { id } else { goaway }))
                    }
                    acr_h3::H3Ctl::H3Claim(reply, rtag, _) => {
                        send(reply, acr_h3::H3Ack::H3Ok(rtag, 0));
                        client_ctl_closed(goaway)
                    }
                    acr_h3::H3Ctl::H3Query(reply, rtag) => {
                        send(reply, acr_h3::H3Ack::H3Ok(rtag, goaway));
                        client_ctl_closed(goaway)
                    }
                    acr_h3::H3Ctl::H3Polling(reply, rtag) => {
                        send(reply, acr_h3::H3Ack::H3Ok(rtag, 0));
                        client_ctl_closed(goaway)
                    }
                    acr_h3::H3Ctl::H3Stop(reply, rtag) => {
                        send(reply, acr_h3::H3Ack::H3Ok(rtag, goaway));
                        sym("closed")
                    }
                }
            }
        }
    }

    /// Connect to an HTTP/3 server: QUIC handshake (ALPN from cfg), control stream with SETTINGS.
    // !caps: (!io !actors !fs-ro)
    pub fn acr_h3_connect(host: String, port: i64, cfg: q::Quicconfig, tmo: i64) -> Option<H3Client> {
        let c = q::quic_connect(host, port, cfg, tmo);
        if c.is_none() {
            None
        } else {
            let ctl = q::quic_open_stream(c, None);
            if ((ctl < 0) || (!(al_truthy(&(q::quic_stream_send(c, ctl, control_preface(), None)))))) {
                q::quic_close(c, 258, "control stream");
                None
            } else {
                let p = spawn(
                    (|| {
                        let tag = sys_time_ns();
                        monitor(q::quicconn_pid(c));
                        q::quic_accept_stream_async(c, tag, 1000);
                        client_ctl(c, tag, -1, None)
                    }),
                    None
                );
                make_h3client(c, ctl, p, host)
            }
        }
    }

    /// GOAWAY stream id received from the server, or -1 when none arrived yet.
    // !caps: (!io !actors)
    pub fn acr_h3_goaway(cl: H3Client) -> i64 {
        let tag = sys_time_ns();
        send(h3client_ctl(cl), acr_h3::H3Ctl::H3Query(self_(), tag));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                -1
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h3::H3Ack::H3Ok(tg, v) if (tg == tag) => {
                        v
                    }
                    _ => None
                }
            }
        }
    }

    /// Diagnostic hook: 1 while the client helper still polls the QUIC connection for peer streams, 0
    /// once it noticed the connection is gone, -1 when the helper does not answer.
    // !caps: (!io !actors)
    pub fn acr_h3_client_polling(cl: H3Client) -> i64 {
        let tag = sys_time_ns();
        send(h3client_ctl(cl), acr_h3::H3Ctl::H3Polling(self_(), tag));
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                -1
            }
            Some(__xar_m) => {
                match __xar_m {
                    acr_h3::H3Ack::H3Ok(tg, v) if (tg == tag) => {
                        v
                    }
                    _ => None
                }
            }
        }
    }

    /// Send one request on a new bidirectional stream and wait up to tmo ms for the full response.
    /// Returns nil after GOAWAY, on stream errors, malformed responses or timeout; a frame that may not
    /// appear on a request stream also closes the connection with its H3 error code.
    // !caps: (!io !actors)
    pub fn acr_h3_request(cl: H3Client, method: String, path: String, headers: Vec<(String, String)>, body: String, tmo: i64) -> Option<H3Response> {
        if (acr_h3_goaway(cl) >= 0) {
            None
        } else {
            let c = h3client_conn(cl);
            let sid = q::quic_open_stream(c, true);
            let fields = append(
                vec![
                    cons(":method", method),
                    cons(":scheme", "https"),
                    cons(":authority", h3client_host(cl)),
                    cons(":path", path)
                ],
                user_headers(lower_headers(headers, None), None),
                (if (body.len() > 0) { vec![cons("content-length", body.len().to_string())] } else { None })
            );
            let wire = h3_encode_frames(cons(acr_h3::H3Frame::H3Headers(qpack_encode_field_section(fields)), data_frames(body, 0, None)));
            if ((sid < 0) || (!(al_truthy(&(q::quic_stream_send(c, sid, wire, true)))))) {
                None
            } else {
                let resp = read_to_fin(c, sid, None, 0, 67108864, al_wrap((sys_time_ns() + al_wrap((tmo * 1000000)))));
                let code = (if resp.is_none() { 0 } else { request_frame_code(resp, 0, true) });
                if resp.is_none() {
                    None
                } else if (code > 0) {
                    q::quic_close(c, code, "frame not allowed on request stream");
                    None
                } else {
                    h3_parse_response(resp, (method == "HEAD"))
                }
            }
        }
    }

    /// Close the client: GOAWAY on the control stream, then CONNECTION_CLOSE with H3_NO_ERROR.
    // !caps: (!io !actors)
    pub fn acr_h3_close(cl: H3Client) -> bool {
        let c = h3client_conn(cl);
        let tag = sys_time_ns();
        q::quic_stream_send(c, h3client_ctl_sid(cl), h3_encode_frame(acr_h3::H3Frame::H3Goaway(0)), None);
        send(h3client_ctl(cl), acr_h3::H3Ctl::H3Stop(self_(), tag));
        {
            let __xar_msg = recv_timeout(2000); // recv-match
            match __xar_msg {
                None => {
                    None;
                }
                Some(__xar_m) => {
                    match __xar_m {
                        acr_h3::H3Ack::H3Ok(tg, _) if (tg == tag) => {
                            true;
                        }
                        _ => {}
                    }
                }
            }
        }
        q::quic_close(c, 256, "client done")
    }

}

