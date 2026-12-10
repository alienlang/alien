// [Alien pure view (rust) | 4 fns, 0 structs | 4 effectful]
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

pub mod acr_linear {
    // export: recv-i64-vec, recv-f64-vec

    /// Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_i64_vec) timeout-ms).
    /// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !actors
    // !unique: -> !i64-vec
    fn __acr_rt_recv_i64_vec(timeout_ms: i64) -> Vec<i64> {
        let _s = self_();
        vec![timeout_ms; ((if al_truthy(&(pidp(_s))) { 0 } else { 1 })) as usize]
    }

    /// Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_f64_vec) timeout-ms).
    /// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
    // local
    // !caps: !actors
    // !unique: -> !f64-vec
    fn __acr_rt_recv_f64_vec(timeout_ms: i64) -> Vec<f64> {
        let _s = self_();
        (if al_truthy(&(pidp(_s))) { None } else { vec![f64(timeout_ms)] }).clone()
    }

    /// Receive the next message as a uniquely owned i64-vec (timeout-ms < 0 waits forever). A timeout or a message
    /// that is not an i64-vec raises an error, which crashes the receiving actor like any uncaught error.
    // !caps: !actors
    // !unique: -> !i64-vec
    pub fn recv_i64_vec(timeout_ms: i64) -> Vec<i64> {
        __acr_rt_recv_i64_vec(timeout_ms)
    }

    /// Receive the next message as a uniquely owned f64-vec (timeout-ms < 0 waits forever). A timeout or a message
    /// that is not an f64-vec raises an error, which crashes the receiving actor like any uncaught error.
    // !caps: !actors
    // !unique: -> !f64-vec
    pub fn recv_f64_vec(timeout_ms: i64) -> Vec<f64> {
        __acr_rt_recv_f64_vec(timeout_ms)
    }

}

