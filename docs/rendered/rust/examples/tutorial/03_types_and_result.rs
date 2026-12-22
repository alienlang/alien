// [Alien pure view (rust) | 5 fns, 1 structs | 1 effectful]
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

use result as res;

/// Parsed expense entry validated from raw input fields.
pub struct Entry {
    pub tag: String,
    pub cents: i64,
}

pub fn make_entry(tag: String, cents: i64) -> Entry {
    Entry { tag, cents }
}

/// Validates a non-empty tag, returning Ok or a descriptive Err without throwing exceptions.
pub fn validate_tag(tag: String) -> res::Result<String, String> {
    if (tag.len() == 0) {
        res::err("empty category tag")
    } else {
        res::ok(tag)
    }
}

/// Validates that an expense amount is strictly positive and within the $10,000 single-item cap.
pub fn validate_cents(cents: i64) -> res::Result<i64, String> {
    if (cents <= 0) {
        res::err("amount must be positive")
    } else if (cents > 1000000) {
        res::err("amount exceeds single-item cap")
    } else {
        res::ok(cents)
    }
}

/// Chains both pure checks via result-and-then, short-circuiting on the first Err.
pub fn build_entry(tag: String, cents: i64) -> res::Result<Entry, String> {
    res::result_and_then(
        validate_tag(tag),
        (|clean_tag: String| -> res::Result<Entry, String> {
            res::result_map(
                validate_cents(cents),
                (|clean_cents: i64| -> Entry {
                    make_entry(clean_tag, clean_cents)
                })
            )
        })
    )
}

/// Formats a Result into a human-readable status line using explicit Ok/Err accessors.
pub fn describe_outcome(r: res::Result<Entry, String>) -> String {
    if al_truthy(&(res::ok_p(r))) {
        let e = res::ok_val(r);
        concat("OK: ", entry_tag(e), " = ", entry_cents(e).to_string(), "c")
    } else {
        concat("ERR: ", res::err_err(r))
    }
}

/// Exercises valid and invalid inputs under --strict-types with zero exceptions.
// !caps: !io
pub fn main() -> i64 {
    print(describe_outcome(build_entry("travel", 8900)));
    print(describe_outcome(build_entry("", 500)));
    print(describe_outcome(build_entry("food", -50)));
    0
}

