// [Alien pure view (rust) | 8 fns, 3 structs | 0 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error

pub mod adt {
    pub mod core {
        // export: option, none, some, option-p, none-p, some-p, some-val, result, ok, err, result-p, ok-p, err-p, ok-val, err-msg, box, make-box, box-p, box-val, box-with-val, unwrap-or, score-result

        #[derive(Debug, Clone, PartialEq)]
        pub enum Option<A> {
            None,
            Some(A),
        }

        #[derive(Debug, Clone, PartialEq)]
        pub enum Result<Ok, Err> {
            Ok(Ok),
            Err(Err),
        }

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

/// Caps a refined positive integer at 100 while preserving the >= 0 postcondition.
// local
fn clamp_pos(x: i64) -> i64 {
    debug_assert!((x > 0));
    let result = (if (x > 100) { 100 } else { x });
    debug_assert!((result >= 0));
    result
}

/// Populates a linear !map with "agent-<i>" -> #(i, i^2) entries using in-place !vec updates.
// local
// !unique: m: !map, -> !map
fn build_unique_index(i: i64, n: i64, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (i >= n) {
        m
    } else {
        let k = concat("agent-", i.to_string());
        let v0: Vec<Val> = vec![0, 0]; // !unique
        let v1: Vec<Val> = map_put(v0, 0, i); // !unique
        let v2: Vec<Val> = map_put(v1, 1, (i * i)); // !unique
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
fn simd_summary() -> Val {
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
fn stats(m: HashMap<Val, Val>, key: String) -> Val {
    let v: Vec<Val> = m.get(key);
    (m.len(), al_at(v, 0), al_at(v, 1))
}

/// End-to-end pure v2 showcase combining qualified ADTs, with-arena linear maps, SIMD vecs, and bytes-*.
pub fn demo() -> Val {
    let boxed = adt::make_box(clamp_pos(21));
    let opt_hit = adt::core::Option::adt::Some(adt::core::Result::adt::Ok(adt::box_val(boxed)));
    let opt_miss = adt::core::Option::adt::None;
    let arena_res = {
    let m0: HashMap<Val, Val> = HashMap::new(); // !unique
    let m1: HashMap<Val, Val> = build_unique_index(0, 100, m0); // !unique
    let orig_cnt = m1.len();
    let m2: HashMap<Val, Val> = map_del(m1, "agent-0"); // !unique
    let s_score = adt::score_result(opt_hit);
    let s_none = adt::unwrap_or(opt_miss, 7);
    let (cnt, id, sq) = stats(m2, "agent-42");
    vec![orig_cnt, cnt, id, sq, s_score, s_none]
};
    let hdr = bytes_concat(vec!["ALIN", bytes_u32(1), bytes_u64(42)]);
    let simd = simd_summary();
    vec![sym("pure-ok"), vec![sym("orig-len"), nth(0, arena_res), sym("after-del"), nth(1, arena_res), sym("id"), nth(2, arena_res), sym("sq"), nth(3, arena_res)], vec![sym("adt-score"), nth(4, arena_res), sym("adt-none"), nth(5, arena_res)], vec![sym("simd-f32-dot"), nth(0, simd), sym("i32-sum"), nth(1, simd), sym("u8-find"), nth(2, simd), sym("u8-sum"), nth(3, simd)], vec![sym("bytes-len"), hdr.len(), sym("magic"), (&hdr[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */), sym("ver"), bytes_u32_at(hdr, 4), sym("val"), bytes_u64_at(hdr, 8)]]
}

