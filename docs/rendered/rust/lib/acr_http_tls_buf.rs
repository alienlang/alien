// [Alien pure view (rust) | 8 fns, 0 structs | 6 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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

pub mod acr_http_tls_buf {
    // export: tls-read-chunk, tls-read-chunk-dl, tls-tail, tls-gather-delim

    use acr_tls as tls;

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

    /// Skip legal empty application records under one deadline. TLS reports every terminal failure as nil,
    /// so classify expiry by the clock and never read again from a state whose read returned nil.
    // local
    // !caps: !io
    fn tls_read_chunk_loop(conn: tls::Tlsconnection, deadline_ns: i64, rem_empty: i64, poll: bool) -> (Symbol, tls::Tlsconnection, String) {
        let ms = tls_chunk_ms_left(deadline_ns);
        let rd = (if ((ms == 0) && (!al_truthy(&(poll)))) { None } else { tls::acr_tls_read(conn, ms) });
        if rd.is_none() {
            vec![(if (tls_chunk_ms_left(deadline_ns) == 0) { sym("timeout") } else { sym("err") }), conn, ""]
        } else if al_eq(tail(rd), sym("eof")) {
            vec![sym("ok"), head(rd), ""]
        } else if (!stringp(tail(rd))) {
            vec![sym("err"), head(rd), ""]
        } else if (tail(rd).len() > 0) {
            vec![sym("ok"), head(rd), tail(rd)]
        } else if (rem_empty > 0) {
            tls_read_chunk_loop(head(rd), deadline_ns, al_wrap((rem_empty - 1)), poll)
        } else {
            let _ = tls::acr_tls_close(head(rd));
            vec![sym("err"), head(rd), ""]
        }
    }

    /// Read one TLS chunk under an absolute deadline; negative deadlines are already expired, not infinite.
    // !caps: !io
    pub fn tls_read_chunk_dl(conn: tls::Tlsconnection, deadline_ns: i64) -> (Symbol, tls::Tlsconnection, String) {
        if (deadline_ns < 0) {
            vec![sym("timeout"), conn, ""]
        } else {
            tls_read_chunk_loop(conn, deadline_ns, 16, None)
        }
    }

    /// Legacy chunk result collapsing timeout and error to nil; zero timeout permits a nonblocking read.
    // !caps: !io
    pub fn tls_read_chunk(conn: tls::Tlsconnection, timeout_ms: i64) -> P {
        let result = {
            let r = tls_read_chunk_loop(conn, tls_chunk_deadline(timeout_ms), 16, (timeout_ms == 0));
            if al_eq(al_at(r, 0), sym("ok")) {
                cons(al_at(r, 1), al_at(r, 2))
            } else {
                None
            }
        };
        debug_assert!(al_truthy(&(pair(tls::tlsconnection, str))));
        result
    }

    /// The last n bytes of s (all of s when shorter): the only bytes where a delimiter split across records can start.
    pub fn tls_tail(s: String, n: i64) -> String {
        let m = s.len();
        if (m <= n) {
            s
        } else {
            (&s[al_wrap((m - n))..m] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }

    /// Pushes s on a stack of pieces (newest on top, each at least twice as long as the one above), merging while the
    /// top is shorter than twice the merged piece: at most log2(n) + 1 pieces and O(n log n) copying for any record sizes.
    // local
    fn tls_piece_push(pieces: Vec<String>, s: String) -> Vec<String> {
        if ((!pieces.is_none()) && (head(pieces).len() < al_wrap((2 * s.len())))) {
            tls_piece_push(tail(pieces), concat(head(pieces), s))
        } else {
            cons(s, pieces)
        }
    }

    /// Gathers decrypted records after the total bytes held in pieces until delim appears, searching only each new record
    /// and the tail before it, so a peer sending 1-byte records costs neither quadratic copying nor a heap object per
    /// byte. Returns #(tag conn joined idx): 'ok with the delimiter offset, 'cap once cap bytes hold no delimiter,
    /// 'timeout or 'eof (idx is then the byte count held, 0 for a clean EOF).
    // !caps: !io
    pub fn tls_gather_delim(conn: tls::Tlsconnection, pieces: Vec<String>, total: i64, tail_2: String, delim: String, cap: i64, timeout_ms: i64) -> (Symbol, tls::Tlsconnection, String, i64) {
        let rd = tls_read_chunk(conn, timeout_ms);
        if rd.is_none() {
            vec![sym("timeout"), conn, "", total]
        } else if (tail(rd).len() == 0) {
            vec![sym("eof"), head(rd), "", total]
        } else {
            let data = tail(rd);
            let probe = (if (tail_2.len() == 0) { data } else { concat(tail_2, data) });
            let k = string_find(probe, delim, 0);
            let n = al_wrap((total + data.len()));
            if (k >= 0) {
                vec![
                    sym("ok"),
                    head(rd),
                    (if pieces.is_none() { data } else { bytes_concat(reverse(cons(data, pieces))) }),
                    al_wrap((al_wrap((total - tail_2.len())) + k))
                ]
            } else if (n >= cap) {
                vec![sym("cap"), head(rd), "", n]
            } else {
                tls_gather_delim(head(rd), tls_piece_push(pieces, data), n, tls_tail(probe, al_wrap((delim.len() - 1))), delim, cap, timeout_ms)
            }
        }
    }

}

