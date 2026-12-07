// [Alien pure view (rust) | 9 fns, 0 structs | 2 effectful]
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

/// Positive Pillar C program exercising linear lengths and all six builtins across modelled families.
// local
fn xal_st_t21c_pos_src() -> String {
    concat("(def (join-i64 M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n", "  (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554432))\n", "  (vec-append a b))\n", "(def join-lit () -> (i64-vec 9)\n", "  (vec-append (i64-vec-make 4 1) (i64-vec-make 5 2)))\n", "(def (join-i32 M N) ((a (i32-vec M)) (b (i32-vec N))) -> (i32-vec (+ M N))\n", "  (requires (<= (+ (i32-vec-len a) (i32-vec-len b)) 134217724))\n", "  (vec-append a b))\n", "(def (join-u8 M N) ((a (u8-vec M)) (b (u8-vec N))) -> (u8-vec (+ M N))\n", "  (requires (<= (+ (u8-vec-len a) (u8-vec-len b)) 268435456))\n", "  (vec-append a b))\n", "(def (join-vec M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n", "  (requires (<= (+ (vec-len a) (vec-len b)) 33554432))\n", "  (vec-append a b))\n", "(def (push-i64 N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1))\n", "  (requires (< (i64-vec-len v) 33554432))\n", "  (vec-push v x))\n", "(def (push-i64-max N) ((v (i64-vec N))) -> (i64-vec (+ N 1))\n", "  (requires (< (i64-vec-len v) 33554432))\n", "  (vec-push v 9223372036854775807))\n", "(def (push-i64-int N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1))\n", "  (requires (and (< (i64-vec-len v) 33554432) (>= x -9223372036854775808) (<= x 9223372036854775807)))\n", "  (vec-push v x))\n", "(def (push-i32 N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1))\n", "  (requires (and (< (i32-vec-len v) 134217724) (>= x -2147483648) (<= x 2147483647)))\n", "  (vec-push v x))\n", "(def (push-u8 N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1))\n", "  (requires (and (< (u8-vec-len v) 268435456) (>= x 0) (<= x 255)))\n", "  (vec-push v x))\n", "(def push-f32 ((v f32-vec) (x i64)) -> f32-vec\n", "  (requires (< (f32-vec-len v) 134217724))\n", "  (ensures (= (f32-vec-len result) (+ (f32-vec-len v) 1)))\n", "  (vec-push v x))\n", "(def (slice-v N) ((v (i64-vec N)) (lo i64) (hi i64)) -> i64\n", "  (requires (and (>= lo 0) (<= lo hi) (<= hi (i64-vec-len v))))\n", "  (ensures (= result (- hi lo)))\n", "  (i64-vec-len (vec-sub v lo hi)))\n", "(def (take-v N) ((v (i64-vec N)) (k i64)) -> i64\n", "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n", "  (ensures (= result k))\n", "  (i64-vec-len (vec-take v k)))\n", "(def (drop-v N) ((v (i64-vec N)) (k i64)) -> i64\n", "  (requires (and (>= k 0) (<= k (i64-vec-len v))))\n", "  (ensures (= result (- (i64-vec-len v) k)))\n", "  (i64-vec-len (vec-drop v k)))\n", "(def (my-tail N) ((v (i64-vec N))) -> (i64-vec (- N 1))\n", "  (vec-tail v))\n", "(def (push-tail N) ((v (i64-vec N)) (x i64)) -> (i64-vec N)\n", "  (requires (< (i64-vec-len v) 33554432))\n", "  (vec-tail (vec-push v x)))\n", "(def (split-join N) ((v (i64-vec N)) (k i64)) -> (i64-vec N)\n", "  (requires (and (<= (i64-vec-len v) 33554432) (>= k 0) (<= k (i64-vec-len v))))\n", "  (vec-append (vec-take v k) (vec-drop v k)))\n", "(def (drop1 N) ((a (i64-vec (+ N 1)))) -> (i64-vec N)\n", "  (vec-tail a))\n", "(def (grow1 N) ((a (i64-vec (- N 1)))) -> (i64-vec N)\n", "  (requires (< (i64-vec-len a) 33554432))\n", "  (vec-push a 0))\n", "(def (dbl N) ((a (i64-vec N)) (b (i64-vec (* 2 N)))) -> i64\n", "  (ensures (= result (* 2 (i64-vec-len a))))\n", "  (i64-vec-len b))\n", "(def c5 ((a (i64-vec (+ 2 3)))) -> i64\n", "  (ensures (= result 5))\n", "  (i64-vec-len a))\n", "(def (push-append-sub M N) ((a (i64-vec M)) (b (i64-vec N)) (x (i64 p (and (>= p 0) (<= p 10))))) -> (i64-vec (+ M N))\n", "  (requires (and (<= (i64-vec-len a) 1000) (<= (i64-vec-len b) 1000)))\n", "  (let ((j (vec-push (vec-append a b) x)))\n", "    (vec-sub j 0 (+ (i64-vec-len a) (i64-vec-len b)))))\n")
}

/// Extraction-time fail-closed rejections (C10, C1/C2/C7/C8, nested/union lengths, family/element mismatches).
// local
fn xal_st_t21c_extract_negs() -> Vec<(String, String)> {
    vec![
        cons(
            "(def (bad N) ((a (i64-vec (* 2 N)))) -> (i64-vec N) (vec-take a 0))",
            "Unmodelled length obligation"
        ),
        cons("(def (bad N) ((a (i64-vec (+ 1 (* 3 N))))) -> i64 (i64-vec-len a))", "divisibility"),
        cons(
            "(def (bad N) ((a (f64-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))",
            "Unmodelled length obligation"
        ),
        cons(
            "(def (bad N) ((a (f32-vec N)) (b (i64-vec (+ N 1)))) -> i64 (i64-vec-len b))",
            "float-lane anchor"
        ),
        cons(
            "(def (bad N) ((a (i64-vec N))) -> (f32-vec (+ N 1)) (f32-vec-make 1 0))",
            "Unmodelled length obligation"
        ),
        cons(
            "(def bad ((a f64-vec) (b f64-vec)) -> f64-vec (vec-append a b))",
            "Unmodelled length obligation"
        ),
        cons("(def bad ((a f64-vec)) -> f64-vec (vec-push a 1))", "Unmodelled length obligation"),
        cons("(def bad ((a f64-vec)) -> f64-vec (vec-tail a))", "Unmodelled length obligation"),
        cons(
            "(def (bad M N) ((a (i64-vec (+ M N)))) -> i64 (i64-vec-len a))",
            "Unmodelled length obligation"
        ),
        cons("(def (bad N) ((a (i64-vec (- 5 N)))) -> i64 (i64-vec-len a))", "Unmodelled length obligation"),
        cons("(def bad ((a (i64-vec (- 1 2)))) -> i64 0)", "is negative"),
        cons("(def (bad M N) ((a (i64-vec (* M N)))) -> i64 0)", "nonlinear length"),
        cons("(def (bad N) ((a (i64-vec (* 1048576 (* 2 N))))) -> i64 0)", "exceeds the length budget"),
        cons("(def (bad N) ((a (i64-vec (/ N 2)))) -> i64 0)", "is not a length operator"),
        cons("(def (bad N) ((a (? (i64-vec (+ N 1))))) -> i64 0)", "top level"),
        cons("(def (bad N) ((a (or (i64-vec (+ N 1)) i64))) -> i64 0)", "top level"),
        cons("(def (bad N) ((a (list (i64-vec (+ N 1))))) -> i64 0)", "top level"),
        cons(
            "(def (let-lin-bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec M) (let (((j (i64-vec (+ M N))) a)) j))",
            "malformed or duplicate let bindings"
        ),
        cons(
            "(def (bad M N) ((a (i64-vec M)) (b (i32-vec N))) -> i64 (i64-vec-len (vec-append a b)))",
            "family mismatch"
        ),
        cons("(def bad ((v f32-vec)) -> f32-vec (vec-push v \"bad\"))", "element type mismatch")
    ]
}

/// Kernel-refuted Pillar C negatives: pair of (Alien source . expected checked Lean call substring).
// local
fn xal_st_t21c_kernel_negs() -> Vec<(String, String)> {
    vec![
        cons(
            "(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (vec-append a b))",
            "aVecAppendChecked 33554432"
        ),
        cons(
            "(def (bad M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N)) (requires (<= (+ (i64-vec-len a) (i64-vec-len b)) 33554433)) (vec-append a b))",
            "aVecAppendChecked 33554432"
        ),
        cons(
            "(def (bad N) ((v (i64-vec N)) (x i64)) -> (i64-vec (+ N 1)) (vec-push v x))",
            "aVecPushChecked 33554432"
        ),
        cons(
            "(def (bad N) ((v (i64-vec N)) (x int)) -> (i64-vec (+ N 1)) (requires (< (i64-vec-len v) 33554432)) (vec-push v x))",
            "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"
        ),
        cons(
            "(def bad ((v (i64-vec 4))) -> (i64-vec 5) (vec-push v 9223372036854775808))",
            "aVecPushIntChecked 33554432 (-9223372036854775808) 9223372036854775807"
        ),
        cons(
            "(def (bad N) ((v (i32-vec N)) (x i64)) -> (i32-vec (+ N 1)) (requires (< (i32-vec-len v) 134217724)) (vec-push v x))",
            "aVecPushIntChecked 134217724 (-2147483648) 2147483647"
        ),
        cons(
            "(def (bad N) ((v (u8-vec N)) (x i64)) -> (u8-vec (+ N 1)) (requires (< (u8-vec-len v) 268435456)) (vec-push v x))",
            "aVecPushIntChecked 268435456 0 255"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (lo i64) (hi i64)) -> i64 (i64-vec-len (vec-sub v lo hi)))",
            "aVecSubChecked"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (>= k 0)) (i64-vec-len (vec-take v k)))",
            "aVecTakeChecked"
        ),
        cons(
            "(def bad ((v (i64-vec 4)) (k i64)) -> i64 (requires (<= k 4)) (i64-vec-len (vec-drop v k)))",
            "aVecDropChecked"
        ),
        cons("(def bad ((v (i64-vec 0))) -> i64 (i64-vec-len (vec-tail v)))", "aVecTailChecked"),
        cons(
            "(def (bad N) ((v (i64-vec N))) -> (i64-vec (+ N 2)) (requires (< (i64-vec-len v) 33554432)) (vec-push v 1))",
            "theorem bad_spec"
        )
    ]
}

/// Verify every extraction-time negative fails with its intended diagnostic substring.
// local
fn xal_st_t21c_chk_negs(cases: Vec<(String, String)>, n: i64) -> (bool, Val) {
    if cases.is_none() {
        cons(true, n)
    } else {
        let c = head(cases);
        let pr = xal_parse_lisp(head(c));
        if head(pr).is_none() {
            cons(None, concat("parse failed unexpectedly: ", head(c)))
        } else {
            let (ok, msg, _dc, _lc) = xal_translate_program_opts(tail(pr), "T21cNeg", None);
            if al_truthy(&(ok)) {
                cons(None, concat("unexpectedly extracted: ", head(c)))
            } else if (!(al_truthy(&(xal_str_contains_p(msg, tail(c)))))) {
                cons(None, concat("wrong diagnostic '", msg, "' (expected '", tail(c), "') in: ", head(c)))
            } else {
                xal_st_t21c_chk_negs(tail(cases), al_wrap((n + 1)))
            }
        }
    }
}

/// Verify every kernel-negative extracts cleanly with 0 sorry and contains its intended Lean obligation.
// local
fn xal_st_t21c_chk_knegs(cases: Vec<(String, String)>, use_pre: bool, n: i64) -> (bool, Val) {
    if cases.is_none() {
        cons(true, n)
    } else {
        let c = head(cases);
        let pr = xal_parse_lisp(head(c));
        if head(pr).is_none() {
            cons(None, concat("kneg parse failed: ", head(c)))
        } else {
            let (ok, code, _dc, _lc) = xal_translate_program_opts(tail(pr), "T21cKNeg", use_pre);
            if ok.is_none() {
                cons(None, concat("kneg failed to extract: ", code, " in: ", head(c)))
            } else if al_truthy(&(xal_str_contains_p(code, "sorry"))) {
                cons(None, concat("kneg emitted sorry in: ", head(c)))
            } else if (!(al_truthy(&(xal_str_contains_p(code, tail(c)))))) {
                cons(None, concat("kneg missing intended obligation '", tail(c), "' in: ", head(c)))
            } else {
                xal_st_t21c_chk_knegs(tail(cases), use_pre, al_wrap((n + 1)))
            }
        }
    }
}

/// Confirm the positive Lean extraction contains every expected theorem and checked operation with 0 sorry.
// local
fn xal_st_t21c_pos_model_ok_p(code: String) -> bool {
    if (!(al_truthy(&(xal_str_contains_p(code, "sorry"))))) {
        if al_truthy(&(xal_str_contains_p(code, "theorem join_i64_spec"))) {
            if al_truthy(&(xal_str_contains_p(code, "theorem join_i32_spec"))) {
                if al_truthy(&(xal_str_contains_p(code, "theorem join_u8_spec"))) {
                    if al_truthy(&(xal_str_contains_p(code, "theorem join_vec_spec"))) {
                        if al_truthy(&(xal_str_contains_p(code, "theorem push_i64_spec"))) {
                            if al_truthy(&(xal_str_contains_p(code, "theorem push_i64_max_spec"))) {
                                if al_truthy(&(xal_str_contains_p(code, "theorem push_i64_int_spec"))) {
                                    if al_truthy(&(xal_str_contains_p(code, "theorem push_i32_spec"))) {
                                        if al_truthy(&(xal_str_contains_p(code, "theorem push_u8_spec"))) {
                                            if al_truthy(&(xal_str_contains_p(code, "theorem push_f32_spec"))) {
                                                if al_truthy(&(xal_str_contains_p(code, "theorem slice_v_spec"))) {
                                                    if al_truthy(&(xal_str_contains_p(code, "theorem take_v_spec"))) {
                                                        if al_truthy(&(xal_str_contains_p(code, "theorem drop_v_spec"))) {
                                                            if al_truthy(&(xal_str_contains_p(code, "theorem my_tail_spec"))) {
                                                                if al_truthy(&(xal_str_contains_p(code, "theorem push_tail_spec"))) {
                                                                    if al_truthy(&(xal_str_contains_p(code, "theorem split_join_spec"))) {
                                                                        if al_truthy(&(xal_str_contains_p(code, "theorem drop1_spec"))) {
                                                                            if al_truthy(&(xal_str_contains_p(code, "theorem grow1_spec"))) {
                                                                                if al_truthy(&(xal_str_contains_p(code, "theorem dbl_spec"))) {
                                                                                    if al_truthy(&(xal_str_contains_p(code, "theorem c5_spec"))) {
                                                                                        if al_truthy(&(xal_str_contains_p(code, "aVecAppendChecked"))) {
                                                                                            if al_truthy(&(xal_str_contains_p(code, "aVecPushChecked"))) {
                                                                                                if al_truthy(&(xal_str_contains_p(code, "aVecPushIntChecked"))) {
                                                                                                    if al_truthy(&(xal_str_contains_p(code, "aVecSubChecked"))) {
                                                                                                        if al_truthy(&(xal_str_contains_p(code, "aVecTakeChecked"))) {
                                                                                                            if al_truthy(&(xal_str_contains_p(code, "aVecDropChecked"))) {
                                                                                                                xal_str_contains_p(code, "aVecTailChecked")
                                                                                                            } else {
                                                                                                                None
                                                                                                            }
                                                                                                        } else {
                                                                                                            None
                                                                                                        }
                                                                                                    } else {
                                                                                                        None
                                                                                                    }
                                                                                                } else {
                                                                                                    None
                                                                                                }
                                                                                            } else {
                                                                                                None
                                                                                            }
                                                                                        } else {
                                                                                            None
                                                                                        }
                                                                                    } else {
                                                                                        None
                                                                                    }
                                                                                } else {
                                                                                    None
                                                                                }
                                                                            } else {
                                                                                None
                                                                            }
                                                                        } else {
                                                                            None
                                                                        }
                                                                    } else {
                                                                        None
                                                                    }
                                                                } else {
                                                                    None
                                                                }
                                                            } else {
                                                                None
                                                            }
                                                        } else {
                                                            None
                                                        }
                                                    } else {
                                                        None
                                                    }
                                                } else {
                                                    None
                                                }
                                            } else {
                                                None
                                            }
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Extract only source strings from (src . marker) kernel-negative pairs for live Lean batching.
// local
fn xal_st_t21c_kneg_srcs(cases: Vec<(String, String)>, acc: Vec<String>) -> Vec<String> {
    if cases.is_none() {
        reverse(acc)
    } else {
        xal_st_t21c_kneg_srcs(tail(cases), cons(head(head(cases)), acc))
    }
}

/// Prepare Wave-T21 Pillar C Lean 4 jobs: extraction checks run always; kernel checks run when lean is installed.
// !caps: !fs
pub fn xal_st_prep_t21c(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    let nr = xal_st_t21c_chk_negs(xal_st_t21c_extract_negs(), 0);
    let kn = xal_st_t21c_kernel_negs();
    let kr = (if al_truthy(&(head(nr))) { xal_st_t21c_chk_knegs(kn, use_pre, 0) } else { cons(true, 0) });
    let pr = if (al_truthy(&(head(nr))) && al_truthy(&(head(kr)))) {
        xal_parse_lisp(xal_st_t21c_pos_src())
    } else {
        cons(None, "")
    };
    if head(nr).is_none() {
        vec![sym("done"), None, concat("T21C negative extraction failed: ", tail(nr))]
    } else if head(kr).is_none() {
        vec![sym("done"), None, concat("T21C kernel-neg extraction failed: ", tail(kr))]
    } else if head(pr).is_none() {
        vec![sym("done"), None, concat("T21C positive parse failed: ", tail(pr))]
    } else {
        let (ok, code, dc, _lc) = xal_translate_program_opts(tail(pr), "T21cTest", use_pre);
        if ok.is_none() {
            vec![sym("done"), None, concat("T21C positive extraction failed: ", code)]
        } else if (!al_truthy(&(xal_st_t21c_pos_model_ok_p(code)))) {
            vec![
                sym("done"),
                None,
                "T21C positive extraction missing expected theorem or checked op (or emitted sorry)"
            ]
        } else if lean_bin.is_none() {
            vec![sym("skip")]
        } else {
            let p = concat(tmp_dir, "/t21c_pos.lean");
            let thms = xal_st_count_occ(code, "\ntheorem ", 0, 0);
            let nb = {
                write_file(p, code);
                xal_st_prep_neg_batches(xal_st_t21c_kneg_srcs(kn, None), tmp_dir, "T21cNeg", 0, None, None)
            };
            vec![
                sym("run"),
                cons(vec!["t21c_pos", p], head(nb)),
                vec![p, dc, thms, tail(nr), tail(kr), tail(nb)]
            ]
        }
    }
}

/// Verify live Lean 4.36.0 results for Wave-T21 Pillar C (0 sorry, 0 sorryAx, 0 warnings, all knegs refuted).
// !caps: (!io !exec)
pub fn xal_st_finish_t21c(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("t21c-linear-vecn-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("t21c-linear-vecn-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t21c_pos", al_at(st, 0), use_pre);
        let ok_pos = if (nth(0, ex) == 0) {
            if al_truthy(&(xal_st_no_sorry_ax_p(nth(1, ex), nth(2, ex)))) {
                xal_st_no_warn_p(nth(1, ex), nth(2, ex))
            } else {
                None
            }
        } else {
            None
        };
        let ok_neg = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at(st, 5), use_pre);
        let ok = (if al_truthy(&(ok_pos)) { ok_neg } else { None });
        xal_st_report(
            "t21c-linear-vecn-lean4",
            ok,
            if al_truthy(&(ok)) {
                concat("exit=0 sorry=0 sorryAx=0 warnings=0 defuns=", (al_at(st, 1)).to_string(), " theorems=", (al_at(st, 2)).to_string(), " extract_rejected=", (al_at(st, 3)).to_string(), "/", (al_at(st, 3)).to_string(), " kernel_refuted=", (al_at(st, 4)).to_string(), "/", (al_at(st, 4)).to_string())
            } else {
                concat("exit=", (nth(0, ex)).to_string(), " ok_pos=", ok_pos.to_string(), " ok_neg=", ok_neg.to_string(), " out=", nth(1, ex), " err=", nth(2, ex))
            }
        )
    }
}

