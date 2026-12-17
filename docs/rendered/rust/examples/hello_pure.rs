// [Alien pure view (rust) | 23 fns, 3 structs | 1 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored

pub mod adt {
    pub mod core {
        // export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-msg, box, make-box, box-p, box-val, box-with-val, unwrap-or, score-result

        /// Optional value ADT representing either absence (`None`) or a present payload (`Some`).
        #[derive(Debug, Clone, PartialEq)]
        pub enum Option<A> {
            None,
            Some(A),
        }

        /// Fallible outcome ADT representing either a success value (`Ok`) or an error message (`Err`).
        #[derive(Debug, Clone, PartialEq)]
        pub enum Result<Ok, Err> {
            Ok(Ok),
            Err(Err),
        }

        /// Generic single-field immutable wrapper struct.
        pub struct Box<A> {
            pub val: A,
        }

        pub fn make_box<A>(val: A) -> Box<A> {
            Box { val }
        }

        /// Extracts a positive Some payload or falls back to preserve the >= 0 refinement postcondition.
        pub fn unwrap_or(opt: Option<i64>, fallback: i64) -> i64 {
            debug_assert!((fallback >= 0));
            let result = {
                match opt {
                    adt::core::Option::None => {
                        fallback
                    }
                    adt::core::Option::Some(v) if (v > 0) => {
                        v
                    }
                    adt::core::Option::Some(_) => {
                        fallback
                    }
                }
            };
            debug_assert!((result >= 0));
            result
        }

        /// Demonstrates nested Option/Result pattern matching with :when guards and a non-negative refinement.
        pub fn score_result(opt: Option<Result<i64, String>>) -> i64 {
            let result = {
                match opt {
                    adt::core::Option::None => {
                        0
                    }
                    adt::core::Option::Some(res) => {
                        match res {
                            adt::core::Result::Ok(n) if ((n > 10) && (n <= 1000000)) => {
                                (n * 2)
                            }
                            adt::core::Result::Ok(n) if (n > 0) => {
                                n
                            }
                            adt::core::Result::Ok(_) => {
                                0
                            }
                            adt::core::Result::Err(_msg) => {
                                0
                            }
                        }
                    }
                }
            };
            debug_assert!((result >= 0));
            result
        }

    }
}

use crate::adt::core as adt;

/// Non-negative 61-bit integer refinement alias.
pub type NonNegI64 = i64 /* refine n: (>= n 0) */;

/// Strictly positive 61-bit integer refinement alias.
pub type PosI64 = i64 /* refine n: (> n 0) */;

/// Closed singleton symbol union tagging the outcome of demo.
pub type PureStatus = Symbol /* 'pure-ok | 'pure-degraded */;

/// Optional integer score returning nil outside the supported tier range.
pub type OptScore = Option<i64>;

/// Fixed 2-tuple pairing quotient and remainder scores.
pub type ScorePair = (i64, i64);

/// Fixed 6-tuple carrying budget, entry, and ADT scores produced inside the arena pass.
pub type ArenaReport = (i64, i64, i64, i64, i64, i64);

/// Fixed 4-tuple summarizing arena budget quotient, remainder, entry id, and squared id.
pub type ArenaStats = (i64, i64, i64, i64);

/// Fixed 2-tuple pairing scored Some/Ok and None fallback ADT outcomes.
pub type AdtStats = (i64, i64);

/// Fixed 4-tuple summarizing packed i32-vec and u8-vec SIMD dot, sum, and find results.
pub type SimdStats = (i64, i64, i64, i64);

/// Fixed 3-tuple packing magic tag, version number, and payload value.
pub type HeaderInfo = (String, i64, i64);

/// Top-level result tuple returned by demo combining status, arena, ADT, SIMD, and header summaries.
pub type DemoResult = (Symbol, ArenaStats, AdtStats, SimdStats, HeaderInfo);

/// Generic polymorphic tuple swap demonstrating explicit function-level type parameters.
pub fn swap<A, B>(p: (A, B)) -> (B, A) {
    vec![p[1], p[0]]
}

/// Computes an optional tier bonus returning nil outside the supported 1..100 range.
// local
fn lookup_bonus(tier: i64) -> OptScore {
    if ((tier > 0) && (tier <= 100)) {
        (tier * 7)
    } else {
        None
    }
}

/// Unwraps a nullable score via flow-sensitive narrowing to a guaranteed i64.
pub fn score_or(opt: OptScore, fallback: i64) -> i64 {
    if (!opt.is_none()) {
        opt
    } else {
        fallback
    }
}

/// Accepts any effect-annotated endomorphism and returns its seed value while preserving effect !e.
// !caps: !e
pub fn keep_seed<A>(_f: impl Fn(A) -> A, x: A) -> A {
    x
}

/// Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
// local
fn clamp_pos(x: PosI64) -> NonNegI64 {
    if (x > 100) {
        100
    } else {
        x
    }
}

/// Maps a closed PureStatus tag to its status code via exhaustive bare-key case (no catch-all arm).
// local
fn status_code(st: PureStatus) -> i64 {
    let __xar_case_k = st;
    if __xar_case_k == sym("pure-ok") {
        1
    } else if __xar_case_k == sym("pure-degraded") {
        0
    } else {
        unreachable!("non-exhaustive case")
    }
}

/// Computes a boxed, clamped, and scored ADT value from a seed integer with verified refinements.
// local
fn compute_adt_score(seed: i64) -> i64 {
    let clamped = (if (seed > 0) { clamp_pos(seed) } else { 0 });
    let boxed = adt::make_box(clamped);
    adt::score_result(adt::core::Option::adt::Some(adt::core::Result::adt::Ok(adt::box_val(boxed))))
}

/// Unwraps an empty Option against a non-negative fallback with verified refinements.
// local
fn compute_adt_none(fallback: i64) -> i64 {
    adt::unwrap_or(adt::core::Option::adt::None, (if (fallback >= 0) { fallback } else { 0 }))
}

/// Increments elements [0, rem) of a linear 4-lane !i32-vec in place with verified bounds and termination.
// local
fn bump_i32(iv: [i32; 4], rem: NonNegI64) -> [i32; 4] {
    // decreases: rem
    if (rem <= 0) {
        iv
    } else {
        let idx = (rem - 1);
        if ((idx >= 0) && (idx < iv.len())) {
            let cur = al_vec_ref(iv, idx);
            bump_i32(i32_vec_set(iv, idx, (if ((cur >= -1000000) && (cur <= 1000000)) { (cur + 1) } else { cur })), idx)
        } else {
            iv
        }
    }
}

/// Polymorphic bounded dot product requiring both packed i32 vectors to share the same static length N.
// local
fn dot_i32(a: Vec<i32> /* len=N */, b: Vec<i32> /* len=N */) -> NonNegI64 {
    let raw = i32_vec_dot(a, b);
    if ((raw >= 0) && (raw <= 1000000)) {
        raw
    } else {
        0
    }
}

/// Allocates a 4-element !i32-vec initialized to 10 and increments every slot in place.
// local
fn make_bumped_i32() -> [i32; 4] {
    bump_i32(vec![10; (4) as usize], 4)
}

/// Allocates the 4-lane packed i32 weight vector consumed by the dot product.
// local
fn make_weights_i32() -> [i32; 4] {
    vec![2; (4) as usize]
}

/// Builds the 5-byte u8 tag buffer carrying a marker byte at index 2.
// local
fn make_tags_u8() -> [u8; 5] {
    u8_vec_set(vec![65; (5) as usize], 2, 73)
}

/// Exercises packed length-indexed !i32-vec and u8-vec SIMD primitives and returns a fixed-arity SimdStats tuple.
// local
fn simd_summary() -> SimdStats {
    let w0 = make_weights_i32();
    let iv1 = make_bumped_i32();
    let idot = dot_i32(w0, iv1);
    let isum_raw = iv1.iter().map(|&x| x as i64).sum::<i64>();
    let isum = (if ((isum_raw >= 0) && (isum_raw <= 1000000)) { isum_raw } else { 0 });
    let uv1 = make_tags_u8();
    let uidx_raw = u8_vec_find(uv1, 73, 0);
    let uidx = (if ((uidx_raw >= -1) && (uidx_raw <= 1000000)) { uidx_raw } else { -1 });
    let usum_raw = uv1.iter().map(|&x| x as i64).sum::<i64>();
    let usum = (if ((usum_raw >= 0) && (usum_raw <= 1000000)) { usum_raw } else { 0 });
    vec![idot, isum, uidx, usum]
}

/// Packs a fixed-arity heterogeneous header record as (tuple str i64 i64).
// local
fn make_header(magic: String, ver: i64, val: i64) -> HeaderInfo {
    vec![magic, ver, val]
}

/// Returns a pure typed closure incrementing bounded integers by 2.
// local
fn make_stepper() -> impl Fn(i64) -> i64 {
    (|n: i64| -> i64 {
        if ((n >= -1000) && (n <= 1000)) {
            (n + 2)
        } else {
            0
        }
    })
}

/// Splits a bounded total into quotient and remainder via typed bind over (values ...).
// local
fn split_budget(total: i64) -> ScorePair {
    if ((total >= 0) && (total <= 10000)) {
        let (q, r): (i64, i64) = (al_div(total, 4), al_mod(total, 4));
        vec![q, r]
    } else {
        vec![0, 0]
    }
}

/// Builds a 2-element length-indexed (vec i64 2) holding (id, id^2) for bounded id values.
// local
fn make_entry(id: i64) -> [i64; 2] {
    if ((id >= 0) && (id <= 100000)) {
        vec![id, (id * id)]
    } else {
        vec![0, 0]
    }
}

/// Packs the 6 arena-pass integers into a fixed-arity ArenaReport tuple.
// local
fn pack_arena_report(q: i64, r: i64, id: i64, sq: i64, s_score: i64, s_none: i64) -> ArenaReport {
    vec![q, r, id, sq, s_score, s_none]
}

/// Runs the arena-scoped budget split, ADT scoring, and entry lookup, returning an ArenaReport tuple.
// local
fn run_arena_pass(seed_val: i64, fallback: i64) -> ArenaReport {
    {
        // with-arena
        let budget = split_budget(170);
        let s_score = compute_adt_score(seed_val);
        let s_none = compute_adt_none(fallback);
        let entry = make_entry(42);
        let (q, r, id, sq): (i64, i64, i64, i64) = (budget[0], budget[1], al_vec_get_or(entry, 0, 0), al_vec_get_or(entry, 1, 0));
        pack_arena_report(q, r, id, sq, s_score, s_none)
    }
}

/// End-to-end pure showcase combining qualified ADTs, strict types, nullable narrowing,
/// heterogeneous tuples, typed bind/lambda, effect polymorphism, arenas, and SIMD vecs.
pub fn demo() -> DemoResult {
    let seed_pair = swap(vec![0, 19]);
    let _stepper = make_stepper();
    let s0 = seed_pair[0];
    let seed_val = (if ((s0 > 0) && (s0 <= 1000)) { (s0 + 2) } else { 1 });
    let fallback = score_or(lookup_bonus(1), 0);
    let arena_res = run_arena_pass(seed_val, fallback);
    let simd = simd_summary();
    let hdr = make_header("ALIEN", 2, arena_res[2]);
    let st = (if (status_code(sym("pure-ok")) == 1) { sym("pure-ok") } else { sym("pure-degraded") });
    vec![
        st,
        vec![arena_res[0], arena_res[1], arena_res[2], arena_res[3]],
        vec![arena_res[4], arena_res[5]],
        simd,
        hdr
    ]
}

