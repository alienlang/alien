// [Alien pure view (rust) | 18 fns, 0 structs | 0 effectful]
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;

// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default

#[repr(transparent)]
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct UserId(pub i64);

#[repr(transparent)]
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash)]
pub struct Port(pub i64);

#[repr(transparent)]
#[derive(Debug)]
pub struct Buf(pub Vec<i64>);

/// Pure numeric weight trait implemented separately for UserId, its base i64, and Port.
// Alien trait Weight: statically monomorphized, zero runtime dispatch.
pub trait Weight {
    fn weight_of(&self) -> i64;
}

// Alien impl (Weight userid)
impl Weight for UserId {
    fn weight_of(&self) -> i64 {
        let x = self.clone();
        let v = x.0;
        if ((v >= 0) && (v < 1000000)) {
            (v + 10)
        } else {
            10
        }
    }
}

// Alien impl (Weight i64)
impl Weight for i64 {
    fn weight_of(&self) -> i64 {
        let x = self.clone();
        if ((x >= 0) && (x < 1000000)) {
            (x + 100)
        } else {
            100
        }
    }
}

// Alien impl (Weight port)
impl Weight for Port {
    fn weight_of(&self) -> i64 {
        let x = self.clone();
        x.0
    }
}

// Alien resolves trait method weight-of statically; this view forwards through the trait bound.
pub fn weight_of<A: Weight>(x: A) -> i64 {
    x.weight_of()
}

/// Reads the validated numeric port out of a Port newtype, statically guaranteed in 1..65535.
pub fn port_number(p: Port) -> i64 {
    let result = p.0;
    debug_assert!(((result >= 1) && (result <= 65535)));
    result
}

/// Increments a port below 65535 while preserving the Port refinement contract.
pub fn bump_port(p: Port) -> Port {
    debug_assert!((p.0 < 65535));
    Port((p.0 + 1))
}

/// Sums two closed-world (dyn Weight) values, verified against every packed Weight instance.
pub fn sum_dyn_weights(a: Box<dyn Weight>, b: Box<dyn Weight>) -> i64 {
    let result = (a.weight_of() + b.weight_of());
    debug_assert!(((result >= 2) && (result <= 2100000)));
    result
}

/// Reads the length of a borrowed &Buf through borrow projection without consuming ownership.
// local
fn buf_len(b: &Buf) -> i64 {
    b.0.len()
}

/// Reads slot 0 of a borrowed &Buf safely without consuming the caller's unique handle.
// local
fn buf_head(b: &Buf) -> i64 {
    al_vec_get_or(b.0, 0, 0)
}

/// Updates slot 0 of an affine Buf in place via FBIP and returns the updated Buf handle.
// local
fn buf_set_head(b: Buf, v: i64) -> Buf {
    if (b.0.len() > 0) {
        Buf(vec_set(b.0, 0, v))
    } else {
        b
    }
}

/// Borrows an affine Buf twice, updates slot 0 in place via FBIP, and sums len, old, and new heads.
pub fn buf_roundtrip(b: Buf, v: i64) -> i64 {
    let n = buf_len(&b);
    let before = buf_head(&b);
    let b2 = buf_set_head(b, v);
    let after = buf_head(&b2);
    if ((n >= 0) &&
        (n <= 1000000) &&
        (before >= -1000000) &&
        (before <= 1000000) &&
        (after >= -1000000) &&
        (after <= 1000000)) {
        (n + (before + after))
    } else {
        0
    }
}

/// Closed-world pack driver supplying concrete UserId and Port pack sites for sum-dyn-weights.
pub fn pack_and_sum_dyn(u: UserId, p: Port) -> AlienInt {
    sum_dyn_weights((Box::new(u) as Box<dyn Weight>), (Box::new(p) as Box<dyn Weight>))
}

/// Verifiable refined Port entry proving bump-port produces a valid port in 1..65535.
pub fn verify_port_demo() -> i64 {
    let result = port_number(bump_port(Port(8080)));
    debug_assert!(((result >= 1) && (result <= 65535)));
    result
}

/// Affine Buf demo entry exercising &Buf borrow projection and post-borrow FBIP update (native-verified).
pub fn verify_buf_demo() -> i64 {
    buf_roundtrip(Buf(vec![10, 20, 30]), 50)
}

#[repr(transparent)]
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Meters(pub f64);

/// Adds two distances using unboxed f64 parameters and return without allocating any wrapper.
// local
fn add_meters(a: Meters, b: Meters) -> Meters {
    Meters((a.0 + b.0))
}

/// Scales a distance by a constant factor while preserving the nominal Meters type.
// local
fn scale_meters(m: Meters, k: f64) -> Meters {
    Meters((m.0 * k))
}

/// Computes the scaled distance in meters as an integer, shared by eval-demo and main.
// local
fn demo_meters() -> i64 {
    f64_to_int((scale_meters(add_meters(Meters(1.5), Meters(2.5)), 3.0)).0)
}

/// Runs the UserId, unboxed Meters, refined Port, and affine Buf subset (matches alien-eval identically).
pub fn eval_demo() -> Vec<i64> {
    let uid = UserId(7);
    let uid2 = UserId(12);
    vec![uid2.0, demo_meters(), verify_port_demo(), verify_buf_demo()]
}

/// Runs all nominal, unboxed f64, refined, coexisting trait/dyn, and affine/borrow newtype demos.
pub fn main() -> Vec<AlienInt> {
    let uid = UserId(7);
    let uid2 = UserId(12);
    vec![
        uid2.0,
        demo_meters(),
        verify_port_demo(),
        weight_of(uid),
        weight_of(7),
        pack_and_sum_dyn(uid, Port(8081)),
        verify_buf_demo()
    ]
}

