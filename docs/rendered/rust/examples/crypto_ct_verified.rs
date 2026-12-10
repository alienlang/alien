// [Alien pure view (rust) | 8 fns, 0 structs | 0 effectful]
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

/// Fold the XOR of every byte pair into diff, so the loop never exits early on a mismatch; the trip count
/// depends only on the public length.
/// ct-declassify
// local
fn bytes_ct_eq_loop(a: String, b: String, i: i64, n: i64, diff: i64) -> bool {
    if (i >= n) {
        (diff == 0)
    } else {
        bytes_ct_eq_loop(a, b, al_wrap((i + 1)), n, (diff | (al_at(a, i) ^ al_at(b, i))))
    }
}

/// Constant-time byte-string equality: lengths are public, contents are compared without early exit.
/// ct-check: 0s,1s
pub fn bytes_ct_eq(a: String, b: String) -> bool {
    (if (a.len() == b.len()) { bytes_ct_eq_loop(a, b, 0, a.len(), 0) } else { None })
}

/// Check a request tag against HMAC-SHA256(key, body) in constant time; key, body and tag may all be secret.
/// ct-check: 0s,1s,2s
pub fn verify_api_hmac(key: String, body: String, tag: String) -> bool {
    bytes_ct_eq(hmac_sha256(key, body), tag)
}

/// Append b ^ (mask & (a ^ b)) for bytes i..n: every byte of both keys is read whatever the mask.
// local
// !unique: sb: !strbuf, -> !strbuf
fn select_loop(mask: i64, a: String, b: String, i: i64, n: i64, sb: Strbuf) -> Strbuf {
    if (i >= n) {
        sb
    } else {
        let xb = al_at(b, i);
        select_loop(mask, a, b, al_wrap((i + 1)), n, strbuf_push_byte_bang(sb, (xb ^ (mask & (al_at(a, i) ^ xb)))))
    }
}

/// Pick the primary key when use-primary is 1 and the fallback key when it is 0, with no secret branch or index:
/// the bit becomes an all-ones or all-zero mask. Both keys have the same public length.
/// ct-check: 0x,1s,2s
pub fn select_fallback_key(use_primary: i64, primary: String, fallback: String) -> String {
    let n = fallback.len();
    if (primary.len() == n) {
        strbuf_to_str(select_loop(al_wrap((0 - (use_primary & 1))), primary, fallback, 0, n, strbuf_new(n)))
    } else {
        panic!("{}", "select-fallback-key: key length mismatch");
    }
}

/// INSECURE, kept as a counterexample. It returns the same answers as bytes-ct-eq but stops at the first differing
/// byte, so its running time tells an attacker how many leading tag bytes are right. alien-ir-verify --ct-check
/// insecure-early-exit-eq:0s,1s rejects it at Level A (br on the byte compare) and Level B (jcc / b.cond on secret
/// flags) on both targets. Do not annotate it with `ct-check:`.
pub fn insecure_early_exit_eq(a: String, b: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else if (!(al_at(a, i) == al_at(b, i))) {
        None
    } else {
        insecure_early_exit_eq(a, b, al_wrap((i + 1)), n)
    }
}

/// One "name=ok" line, or "name=FAIL" when a self-check does not hold.
// local
fn check(name: String, ok: bool) -> String {
    concat(name, (if al_truthy(&(ok)) { "=ok" } else { "=FAIL" }))
}

/// Pure demo driver: RFC 4231 test case 2 MAC verification, a forged tag, key selection and the leaky compare.
pub fn main() -> String {
    let key = "Jefe";
    let body = "what do ya want for nothing?";
    let tag = hmac_sha256(key, body);
    let forged = concat((&tag[0..31] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&tag[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
    let k1 = "primary-key-0123456789abcdef0123";
    let k2 = "fallback-key-0123456789abcdef012";
    string_join(
        vec![
            check("rfc4231-tc2", ((tag.len() == 32) && (bytes_u32be_at(tag, 0) == 1541194054))),
            check("verify-good", verify_api_hmac(key, body, tag)),
            check("reject-forged", (!(al_truthy(&(verify_api_hmac(key, body, forged)))))),
            check("select-primary", (select_fallback_key(1, k1, k2) == k1)),
            check("select-fallback", (select_fallback_key(0, k1, k2) == k2)),
            check("leaky-same-answer", (insecure_early_exit_eq(tag, forged, 0, 32) == bytes_ct_eq(tag, forged)))
        ],
        " "
    )
}

