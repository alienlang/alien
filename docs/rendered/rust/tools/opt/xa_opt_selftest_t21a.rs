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

/// Check that `newtype` is reserved for macros and rejected as a `->>` step head.
// local
// !caps: !io
fn xao_st_t21a_reserved() -> bool {
    let bad_th = xao_parse_program("(def f ((x i64)) -> i64 (->> x (newtype UserId)))");
    let ok = if al_truthy(&(xao_macro_reserved_p(sym("newtype")))) {
        (if al_truthy(&(xao_thread_bad_head_p("newtype"))) { head(bad_th).is_none() } else { None })
    } else {
        None
    };
    xao_st_report(
        "t21a-newtype-reserved-and-thread-bad-head",
        ok,
        "newtype reserved in xao-macro-reserved-p, xao-thread-bad-head-p, and rejected in ->>"
    )
}

/// Check that top-level and module newtypes pass through untouched and helper calls stay opaque while pure args optimize.
// local
// !caps: (!io !fs-ro !try)
fn xao_st_t21a_passthrough(laws: Val) -> bool {
    xao_st_t15_chk(
        "t21a-newtype-passthrough-and-opaque-helpers",
        concat("(newtype UserId i64)\n", "(newtype Price f64 amount)\n", "(newtype (Id a) i64)\n", "(newtype (Cb !e) (fn (i64) i64 !e))\n", "(newtype Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(newtype Buf (!vec i64))\n", "(module acct (export UserId make-userid userid-val) (newtype UserId i64))\n", "(def use-nt ((u UserId) (p Price)) -> i64 (fx+ (userid-val (make-userid (fx+ 1 2))) (fx+ (userid-val u) 0)))\n", "(def use-buf ((b !Buf)) -> Buf (buf-with-val b (buf-val b)))\n"),
        vec![
            "(newtype userid i64)",
            "(newtype price f64 amount)",
            "(newtype (id a) i64)",
            "(newtype (cb !e) (fn (i64) i64 !e))",
            "(newtype port (i64 p (and (>= p 1) (<= p 65535))))",
            "(newtype buf (!vec i64))",
            "(make-userid 3)",
            "(userid-val u)",
            "(buf-with-val b (buf-val b))"
        ],
        vec!["(fx+ 1 2)"],
        1,
        laws
    )
}

/// Check that a newtype over exact `int` taints its accessor so fixnum-only laws do not rewrite across it.
// local
// !caps: (!io !fs-ro !try)
fn xao_st_t21a_taint(laws: Val) -> bool {
    xao_st_t15_chk(
        "t21a-newtype-int-accessor-tainted",
        concat("(newtype BigId int)\n", "(def bad ((x BigId)) -> i64 (fx* (bigid-val x) 8))\n", "(def ok ((n i64)) -> i64 (fx+ n 0))\n"),
        vec!["(newtype bigid int)", "(fx* (bigid-val x) 8)", "(def ok ((n i64)) -> i64 n)"],
        vec!["(fx+ n 0)"],
        1,
        laws
    )
}

/// Run all Wave-T21 Pillar A optimizer self-tests.
// !caps: (!io !fs-ro !try)
pub fn xao_st_test_t21a(laws: Val) -> bool {
    xao_all_pass(xao_st_t21a_reserved(), xao_st_t21a_passthrough(laws), xao_st_t21a_taint(laws))
}

