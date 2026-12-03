// [Alien pure view (rust) | 11 fns, 3 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default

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
                    adt::core::Option::Some(adt::core::Result::Ok(n)) if (n > 10) => {
                        (n * 2)
                    }
                    adt::core::Option::Some(adt::core::Result::Ok(n)) if (n > 0) => {
                        n
                    }
                    adt::core::Option::Some(adt::core::Result::Ok(_)) => {
                        0
                    }
                    adt::core::Option::Some(adt::core::Result::Err(_msg)) => {
                        0
                    }
                }
            };
            debug_assert!((result >= 0));
            result
        }

    }
}

use crate::adt::core as adt;

/// Fixed-element integer vector representing one agent's `(index, index^2)` entry.
pub type EntryVec = Vec<i64>;

/// Map associating string keys with 64-bit integer scores.
pub type ScoreMap = HashMap<String, i64>;

/// Map indexing agent name strings to their `EntryVec` pairs.
pub type EntryIndex = HashMap<String, EntryVec>;

/// Generic polymorphic pair swap demonstrating explicit function-level type parameters.
pub fn swap<A, B>(p: (A, B)) -> (B, A) {
    cons(tail(p), head(p))
}

/// Applies a statically checked unary endomorphism twice to a polymorphic value.
pub fn apply_twice<A>(f: impl Fn(A) -> A, x: A) -> A {
    f(f(x))
}

/// Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
// local
fn clamp_pos(x: i64) -> i64 {
    debug_assert!((x > 0));
    let result = (if (x > 100) { 100 } else { x });
    debug_assert!((result >= 0));
    result
}

/// Populates a linear (!map str EntryVec) with "agent-<i>" -> #(i, i^2) entries using in-place (!vec i64) updates.
// local
// !unique: m: (!map str entryvec), -> (!map str entryvec)
fn build_unique_index(i: i64, n: i64, m: HashMap<String, EntryVec>) -> HashMap<String, EntryVec> {
    if (i >= n) {
        m
    } else {
        let k = concat("agent-", i.to_string());
        let v0: Vec<i64> = vec![0, 0]; // !unique
        let v1: Vec<i64> = map_put(v0, 0, i); // !unique
        let v2: Vec<i64> = map_put(v1, 1, (i * i)); // !unique
        build_unique_index((i + 1), n, map_put(m, k, v2))
    }
}

/// Increments every element in [i, n) of a linear !i32-vec in place via tail recursion.
// local
// !unique: iv: !i32-vec, -> !i32-vec
fn bump_i32(iv: Vec<i32>, i: i64, n: i64) -> Vec<i32> {
    if (i >= n) {
        iv
    } else {
        bump_i32(map_put(iv, i, (al_at(iv, i) + 1)), (i + 1), n)
    }
}

/// Exercises packed f32-vec, !i32-vec, and u8-vec SIMD primitives and collects their scalar results.
// local
fn simd_summary() -> Vec<i64> {
    let fv = (vec![f64(1), f64(2), f64(3), f64(4)]).clone();
    let fv2 = f32_vec_scale(fv, f64(2));
    let fdot = f64_to_int(f32_vec_dot(fv, fv2));
    let iv0: Vec<i32> = vec![10; (4) as usize]; // !unique
    let iv1: Vec<i32> = bump_i32(iv0, 0, 4); // !unique
    let isum = iv1.iter().sum();
    let uv = (vec![65, 76, 73, 69, 78]).clone();
    let uidx = u8_vec_find(uv, 73, 0);
    let usum = uv.iter().sum();
    vec![fdot, isum, uidx, usum]
}

/// Returns map length along with the indexed id and square for key as multiple return values.
// local
fn stats(m: EntryIndex, key: String) -> Val {
    let v: EntryVec = al_map_get_or(m, key, vec![0, 0]);
    (m.len(), al_vec_get_or(v, 0, 0), al_vec_get_or(v, 1, 0))
}

/// Looks up a default score from a typed ScoreMap with a non-negative fallback.
// local
fn default_score(m: ScoreMap, key: String) -> i64 {
    al_map_get_or(m, key, 0)
}

/// End-to-end pure v2 showcase combining qualified ADTs, parameterized containers, generics,
/// checked fn types, with-arena linear maps, SIMD vecs, and bytes-*.
pub fn demo() -> Val {
    let seed_pair = swap(cons(0, 19));
    let seed_val = apply_twice((|n| {
        (n + 1)
    }), head(seed_pair));
    let boxed = adt::make_box(clamp_pos(seed_val));
    let opt_hit = adt::core::Option::adt::Some(adt::core::Result::adt::Ok(adt::box_val(boxed)));
    let opt_miss = adt::core::Option::adt::None;
    let defaults: ScoreMap = HashMap::from([("fallback", 7)]);
    let fallback = default_score(defaults, "fallback");
    let arena_res = {
        let m0: HashMap<String, EntryVec> = HashMap::new(); // !unique
        let m1: HashMap<String, EntryVec> = build_unique_index(0, 100, m0); // !unique
        let orig_cnt = m1.len();
        let m2: HashMap<String, EntryVec> = map_del(m1, "agent-0"); // !unique
        let s_score = adt::score_result(opt_hit);
        let s_none = adt::unwrap_or(opt_miss, fallback);
        let (cnt, id, sq) = stats(m2, "agent-42");
        vec![orig_cnt, cnt, id, sq, s_score, s_none]
    };
    let hdr = bytes_concat(vec!["ALIN", bytes_u32(1), bytes_u64(42)]);
    let simd = simd_summary();
    vec![
        sym("pure-ok"),
        vec![
            sym("orig-len"),
            nth(0, arena_res),
            sym("after-del"),
            nth(1, arena_res),
            sym("id"),
            nth(2, arena_res),
            sym("sq"),
            nth(3, arena_res)
        ],
        vec![sym("adt-score"), nth(4, arena_res), sym("adt-none"), nth(5, arena_res)],
        vec![
            sym("simd-f32-dot"),
            nth(0, simd),
            sym("i32-sum"),
            nth(1, simd),
            sym("u8-find"),
            nth(2, simd),
            sym("u8-sum"),
            nth(3, simd)
        ],
        vec![
            sym("bytes-len"),
            hdr.len(),
            sym("magic"),
            (&hdr[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
            sym("ver"),
            bytes_u32_at(hdr, 4),
            sym("val"),
            bytes_u64_at(hdr, 8)
        ]
    ]
}

