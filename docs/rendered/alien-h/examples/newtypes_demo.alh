//! examples/newtypes_demo.aln -- Zero-cost nominal newtypes showcase
//! Demonstrates compiler-native (newtype ...) with zero imports and zero runtime boxing:
//!   - Nominal i64 wrapper (newtype UserId i64) distinct from plain i64
//!   - Unboxed f64 wrapper (newtype Meters f64) preserving the unboxed f64 calling convention
//!   - Refined (newtype Port (i64 p (and (>= p 1) (<= p 65535)))) with verified constructor contracts
//!   - Coexisting trait impls for a newtype and its base plus closed-world (dyn Trait) dispatch
//!   - Affine (newtype Buf (!vec i64)) with borrow-projected &Buf reads and post-borrow FBIP updates
//! Run:
//!   build/alien --strict-types --caps none --file examples/newtypes_demo.aln --run main
//! Verify pure core (BEGIN..END VERIFIABLE CORE excludes unmodelled f64 Meters ops; alien-verify
//! checks the entire core including affine Buf, while alien-lean extracts the typed Port + dyn core
//! since untyped AVal vec-set is conservatively rejected alongside refined types in one Lean file):
//!   d=$(mktemp -d)
//!   sed -n '/BEGIN VERIFIABLE CORE/,/END VERIFIABLE CORE/p' examples/newtypes_demo.aln > "$d/nt_core.aln"
//!   build/alien --verify-native --caps none --file "$d/nt_core.aln"
//!   build/alien-lean --file "$d/nt_core.aln" --module NewtypesCore \
//!     --roots port-number,bump-port,sum-dyn-weights,pack-and-sum-dyn,verify-port-demo \
//!     --out "$d/NewtypesCore.lean" && lean -DwarningAsError=true "$d/NewtypesCore.lean"

/// BEGIN VERIFIABLE CORE

/// Nominal 64-bit user identifier erased to bare i64 at run time.
newtype userid = i64;

/// Refined TCP port newtype enforcing the 1..65535 range at construction and update.
newtype port = (i64 as p where p >= 1 && p <= 65535);

/// Affine unique buffer newtype over (!vec i64) supporting &Buf borrows and FBIP updates.
newtype buf = !vec<i64>;

/// Pure numeric weight trait implemented separately for UserId, its base i64, and Port.
trait weight<a> {
  fn `weight-of`(x: a) -> i64;
}

sexp("(impl (Weight UserId)\n  ;; UserId weights stay in 10..1000009 while remaining distinct from the plain i64 impl.\n  (def weight-of ((x UserId)) -> i64\n    (let ((v (userid-val x)))\n      (if (and (>= v 0) (< v 1000000)) (+ v 10) 10))))")

sexp("(impl (Weight i64)\n  ;; Plain i64 values carry a 100-point base weight, coexisting with (Weight UserId) at zero cost.\n  (def weight-of ((x i64)) -> i64\n    (if (and (>= x 0) (< x 1000000)) (+ x 100) 100)))")

sexp("(impl (Weight Port)\n  ;; Port values contribute their validated port number directly.\n  (def weight-of ((x Port)) -> i64\n    (port-val x)))")

/// Reads the validated numeric port out of a Port newtype, statically guaranteed in 1..65535.
pub fn `port-number`(p: port) -> i64 {
  ensures(result >= 1 && result <= 65535);
  `port-val`(p)
}

/// Increments a port below 65535 while preserving the Port refinement contract.
pub fn `bump-port`(p: port) -> port {
  requires(`port-val`(p) < 65535);
  `port-with-val`(p, `port-val`(p) + 1)
}

/// Sums two closed-world (dyn Weight) values, verified against every packed Weight instance.
pub fn `sum-dyn-weights`(a: dyn weight, b: dyn weight) -> (i64 where result >= 2 && result <= 2100000) { `weight-of`(a) + `weight-of`(b) }

/// Reads the length of a borrowed &Buf through borrow projection without consuming ownership.
fn `buf-len`(b: &buf) -> i64 { `vec-len`(`buf-val`(b)) }

/// Reads slot 0 of a borrowed &Buf safely without consuming the caller's unique handle.
fn `buf-head`(b: &buf) -> i64 { `vec-get-or`(`buf-val`(b), 0, 0) }

/// Updates slot 0 of an affine Buf in place via FBIP and returns the updated Buf handle.
fn `buf-set-head`(b: buf, v: i64) -> buf {
  if `vec-len`(`buf-val`(b)) > 0 { `make-buf`(`vec-set`(`buf-val`(b), 0, v)) } else { b }
}

/// Borrows an affine Buf twice, updates slot 0 in place via FBIP, and sums len, old, and new heads.
pub fn `buf-roundtrip`(b: buf, v: i64) -> i64 {
  let n = `buf-len`(b);
  let before = `buf-head`(b);
  let b2 = `buf-set-head`(b, v);
  let after = `buf-head`(b2);
  if and(n >= 0, n <= 1000000, before >= -1000000, before <= 1000000, after >= -1000000, after <= 1000000) { n + (before + after) } else { 0 }
}

/// Closed-world pack driver supplying concrete UserId and Port pack sites for sum-dyn-weights.
sexp("(def pack-and-sum-dyn ((u UserId) (p Port)) -> int\n  (sum-dyn-weights (pack-dyn Weight u) (pack-dyn Weight p)))")

/// Verifiable refined Port entry proving bump-port produces a valid port in 1..65535.
pub fn `verify-port-demo`() -> i64 {
  ensures(result >= 1 && result <= 65535);
  `port-number`(`bump-port`(`make-port`(8080)))
}

/// Affine Buf demo entry exercising &Buf borrow projection and post-borrow FBIP update (native-verified).
pub fn `verify-buf-demo`() -> i64 { `buf-roundtrip`(`make-buf`([10, 20, 30]), 50) }

/// END VERIFIABLE CORE

/// Nominal distance in meters erased to unboxed f64 across private helper calls.
newtype meters = f64;

/// Adds two distances using unboxed f64 parameters and return without allocating any wrapper.
fn `add-meters`(a: meters, b: meters) -> meters { `make-meters`(`f64+`(`meters-val`(a), `meters-val`(b))) }

/// Scales a distance by a constant factor while preserving the nominal Meters type.
fn `scale-meters`(m: meters, k: f64) -> meters { `make-meters`(`f64*`(`meters-val`(m), k)) }

/// Computes the scaled distance in meters as an integer, shared by eval-demo and main.
fn `demo-meters`() -> i64 {
  `f64->int`(`meters-val`(`scale-meters`(`add-meters`(`make-meters`(1.5), `make-meters`(2.5)), 3.0)))
}

/// Runs the UserId, unboxed Meters, refined Port, and affine Buf subset (matches alien-eval identically).
pub fn `eval-demo`() -> list<i64> {
  let uid = `make-userid`(7);
  let uid2 = `userid-with-val`(uid, 12);
  list(`userid-val`(uid2), `demo-meters`(), `verify-port-demo`(), `verify-buf-demo`())
}

/// Runs all nominal, unboxed f64, refined, coexisting trait/dyn, and affine/borrow newtype demos.
pub fn main() -> list<int> {
  let uid = `make-userid`(7);
  let uid2 = `userid-with-val`(uid, 12);
  list(`userid-val`(uid2), `demo-meters`(), `verify-port-demo`(), `weight-of`(uid), `weight-of`(7), `pack-and-sum-dyn`(uid, `make-port`(8081)), `verify-buf-demo`())
}
