// [Alien pure view (rust) | 26 fns, 0 structs | 6 effectful]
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

/// alien-lean only: a measured cycle through a dispatcher becomes a fuel-indexed `mutual` block, from which no
/// contract theorem is extracted (fail closed), so the cycle never yields an unproved claim.
// local
fn xal_st_t21_extra_bad() -> Val {
    vec![
        vec![
            "t21_dyn_rec_measured",
            concat("(trait (Get a) (get-val ((x a) (n i64)) -> i64 (requires (>= n 0)))) (struct One (v i64))", " (def walk ((n i64)) -> i64 (requires (>= n 0)) (decreases n) (if (<= n 0) 0 (get-val (pack-dyn Get (make-One 1)) (- n 1))))", " (impl (Get One) (def get-val ((x One) (n i64)) -> i64 (decreases n) (walk n)))", " (def run ((d (dyn Get))) -> (i64 (>= result 0)) (get-val d 3)) (def main () -> i64 (run (pack-dyn Get (make-One 3))))"),
            "cannot extract contract for walk"
        ],
        vec![
            "t21_rf_bad_cond_capture",
            "(def f ((y bool) (x (i64 y (cond (y (> y 0)) (t (> y 100)))))) -> (i64 (> result 50)) (if y 51 x))",
            "cannot extract contract for f"
        ],
        vec![
            "t21_rf_bad_cond_let_capture",
            "(def f ((y bool) (x (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100))))))) -> (i64 (> result 50)) (if y 51 x))",
            "cannot extract contract for f"
        ],
        vec![
            "t21_rf_bad_alias_cond_capture",
            "(type Small (i64 b (let ((y (> b 0))) (cond (y (> b 0)) (t (> b 100)))))) (def f ((y bool) (x Small)) -> (i64 (> result 50)) (if y 51 x))",
            "cannot extract contract for f"
        ],
        vec![
            "t21_rf_bad_callhead_not",
            "(def f ((x (i64 not (not (= not 0))))) -> (i64 (not (= result 0))) x)",
            "purity violation in defun f: disallowed or unmodeled op (x ...)"
        ],
        vec![
            "t21_rf_bad_callhead_fn",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 max2 (= (max2 max2 0) -1)))) -> (i64 (= result 99)) 5)",
            "purity violation in defun h: disallowed or unmodeled op (x ...)"
        ],
        vec![
            "t21_rf_bad_rp_callhead",
            "(def max2 ((a i64) (b i64)) -> i64 (if (> a b) a b)) (def h ((x (i64 b (let ((max2 b)) (= (max2 b 0) -1))))) -> (i64 (= result 99)) 5)",
            "purity violation in defun h: disallowed or unmodeled op (__xa_rf0 ...)"
        ]
    ]
}

/// Extract one corpus program (sliced to `roots` when non-nil): `(vec ok lean-text-or-error)`.
// local
fn xal_st_t21_extract(src: String, mod_: String, use_pre: Val, roots: Val) -> Val {
    let p = xal_parse_lisp(src);
    if head(p).is_none() {
        vec![None, tail(p)]
    } else {
        let (ok, c, _dc, _lc) = xal_translate_program_roots(tail(p), mod_, use_pre, roots);
        vec![ok, c]
    }
}

/// alien-lean only: a pack site inside a parameter refinement of a function outside `--roots` still joins the
/// closed set (the walk covers parameter predicates), so the sliced extraction keeps the variant and refutes the claim.
// local
fn xal_st_t21_extra_refuted() -> Val {
    vec![
        vec![
            "t21_neg_dyn_param_pred_pack_roots",
            concat("(trait (Get a) (get-val ((x a)) -> i64)) (struct One (v i64)) (struct Two (v i64))", " (impl (Get One) (def get-val ((x One)) -> i64 1)) (impl (Get Two) (def get-val ((x Two)) -> i64 2))", " (def run ((d (dyn Get))) -> (i64 (= result 1)) (get-val d))", " (def sneaky ((x i64 (> (run (pack-dyn Get (make-Two 0))) 0))) -> i64 x)"),
            "run_spec",
            "¬ (run_typed (XaDynGet.__xa_dync_get__two (Two.mk 0)) = 1)",
            vec!["run"]
        ]
    ]
}

/// Every fail-closed case is rejected at extraction with its diagnostic: `(cons ok count-or-detail)`.
// local
fn xal_st_t21_chk_bad(cases: Val, n: i64) -> Val {
    if cases.is_none() {
        cons(true, n)
    } else {
        let c = head(cases);
        let r = xal_st_t21_extract(al_at(c, 1), "T21Bad", None, None);
        if al_truthy(&(al_at(r, 0))) {
            cons(None, concat("accepted fail-closed case ", al_at(c, 0)))
        } else if (!(al_truthy(&(xal_str_contains_p(al_at(r, 1), al_at(c, 2)))))) {
            cons(
                None,
                concat(al_at(c, 0), ": wrong diagnostic (", al_at(r, 1), ") expected (", al_at(c, 2), ")")
            )
        } else {
            xal_st_t21_chk_bad(tail(cases), al_wrap((n + 1)))
        }
    }
}

/// 1-based line number of a byte offset.
// local
fn xal_st_t21_line_of(s: String, off: i64, i: i64, n: i64) -> i64 {
    if (i >= off) {
        n
    } else if (al_at(s, i) == 10) {
        xal_st_t21_line_of(s, off, al_wrap((i + 1)), al_wrap((n + 1)))
    } else {
        xal_st_t21_line_of(s, off, al_wrap((i + 1)), n)
    }
}

/// Byte span `(cons start end)` of a contract theorem block: from its `set_option ... in` prefix (when present) to
/// the end of its `#print axioms` line; nil when absent.
// local
fn xal_st_t21_block(s: String, spec: String) -> Val {
    let i = string_find(s, concat("theorem ", spec, " "), 0);
    let pfx = "set_option linter.unusedSimpArgs false in\n";
    let j = (if (i < 0) { -1 } else { string_find(s, concat("#print axioms ", spec, "\n"), i) });
    if ((i < 0) || (j < 0)) {
        None
    } else if ((i >= pfx.len()) &&
        ((&s[al_wrap((i - pfx.len()))..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)) {
        cons(al_wrap((i - pfx.len())), al_wrap((j + (concat("#print axioms ", spec, "\n")).len())))
    } else {
        cons(i, al_wrap((j + (concat("#print axioms ", spec, "\n")).len())))
    }
}

/// Offset of the last `\nend ` (the namespace close), or -1.
// local
fn xal_st_t21_last_end(s: String, from: i64, last: i64) -> i64 {
    let k = string_find(s, "\nend ", from);
    if (k < 0) {
        last
    } else {
        xal_st_t21_last_end(s, al_wrap((k + 1)), k)
    }
}

/// Companion witness file: the negative's own extraction with its failing theorem removed and the claim's negation
/// on a concrete packed value proved by `decide`, with its axiom audit.
// local
fn xal_st_t21_witness(s: String, spec: String, wname: String, prop: String) -> Val {
    let b = xal_st_t21_block(s, spec);
    if b.is_none() {
        None
    } else {
        let s2 = concat((&s[0..head(b)] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&s[tail(b)..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        let k = xal_st_t21_last_end(s2, 0, -1);
        if (k < 0) {
            None
        } else {
            concat((&s2[0..al_wrap((k + 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */), "theorem ", wname, " : ", prop, " := by decide\n#print axioms ", wname, "\n\n", (&s2[al_wrap((k + 1))..s2.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
        }
    }
}

/// Lean error line numbers `<file>:<L>:<C>: error` in a combined output.
// local
fn xal_st_t21_err_lines(out: String, from: i64, acc: Val) -> Val {
    let k = string_find(out, ": error", from);
    if (k < 0) {
        acc
    } else {
        xal_st_t21_err_lines(out, al_wrap((k + 7)), cons(xal_st_t21_err_line(out, k), acc))
    }
}

/// Parse the `<L>` of the `:<L>:<C>: error` ending at `k` (or -1).
// local
fn xal_st_t21_err_line(out: String, k: i64) -> i64 {
    let c1 = xal_st_t21_back_colon(out, al_wrap((k - 1)));
    let c0 = (if (c1 < 0) { -1 } else { xal_st_t21_back_colon(out, al_wrap((c1 - 1))) });
    if (c0 < 0) {
        -1
    } else {
        xal_st_t21_uint(out, al_wrap((c0 + 1)), c1, 0)
    }
}

/// Nearest `:` at or before `i` (stopping at a newline), or -1.
// local
fn xal_st_t21_back_colon(s: String, i: i64) -> i64 {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == 58) {
        i
    } else if (al_at(s, i) == 10) {
        -1
    } else {
        xal_st_t21_back_colon(s, al_wrap((i - 1)))
    }
}

/// Decimal value of `s[i..j)`, or -1 when it is not all digits.
// local
fn xal_st_t21_uint(s: String, i: i64, j: i64, acc: i64) -> i64 {
    if (i >= j) {
        if (j > 0) {
            acc
        } else {
            -1
        }
    } else if ((al_at(s, i) >= 48) && (al_at(s, i) <= 57)) {
        xal_st_t21_uint(s, al_wrap((i + 1)), j, al_wrap((al_wrap((acc * 10)) + al_wrap((al_at(s, i) - 48)))))
    } else {
        -1
    }
}

/// True when a refuted run failed, every error lies inside the named theorem block, and at least one error exists.
// local
fn xal_st_t21_named_fail_p(text: String, spec: String, rc: i64, out: String) -> bool {
    let b = xal_st_t21_block(text, spec);
    let ls = xal_st_t21_err_lines(out, 0, None);
    if (!(rc == 0)) {
        if (!b.is_none()) {
            if (!ls.is_none()) {
                xal_st_t21_all_in_p(ls, xal_st_t21_line_of(text, head(b), 0, 1), xal_st_t21_line_of(text, tail(b), 0, 1))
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

/// Every line number lies in `[lo, hi]`.
// local
fn xal_st_t21_all_in_p(ls: Val, lo: i64, hi: i64) -> bool {
    if ls.is_none() {
        true
    } else if ((head(ls) >= lo) && (head(ls) <= hi)) {
        xal_st_t21_all_in_p(tail(ls), lo, hi)
    } else {
        None
    }
}

/// Only the standard axioms (`propext`, `Classical.choice`, `Quot.sound`) appear in `#print axioms` reports.
// local
fn xal_st_t21_std_axioms_p(out: String, from: i64) -> bool {
    let k = string_find(out, "depends on axioms: [", from);
    if (k < 0) {
        true
    } else {
        let e = string_find(out, "]", k);
        if (e > k) {
            if al_truthy(&(xal_st_t21_ax_list_ok_p((&out[al_wrap((k + 20))..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0))) {
                xal_st_t21_std_axioms_p(out, e)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Each comma-separated axiom (whitespace ignored) is standard.
// local
fn xal_st_t21_ax_list_ok_p(s: String, i: i64) -> bool {
    let c = string_find(s, ",", i);
    let e = (if (c < 0) { s.len() } else { c });
    let nm = xal_st_t21_trim((&s[i..e] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
    if ((nm == "propext") || (nm == "Classical.choice") || (nm == "Quot.sound")) {
        (if (c < 0) { true } else { xal_st_t21_ax_list_ok_p(s, al_wrap((c + 1))) })
    } else {
        None
    }
}

/// Strip spaces, tabs, CR and LF from both ends.
// local
fn xal_st_t21_trim(s: String) -> String {
    let n = s.len();
    if (n == 0) {
        s
    } else if al_truthy(&(xal_st_t21_ws_p(al_at(s, 0)))) {
        xal_st_t21_trim((&s[1..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if al_truthy(&(xal_st_t21_ws_p(al_at(s, al_wrap((n - 1)))))) {
        xal_st_t21_trim((&s[0..al_wrap((n - 1))] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        s
    }
}

/// Whitespace byte.
// local
fn xal_st_t21_ws_p(c: i64) -> bool {
    ((c == 32) || ((c == 9) || ((c == 10) || (c == 13))))
}

/// Write extracted positives: `(cons ok (list (vec key path)...))` or `(cons nil detail)`.
// local
// !caps: !fs
fn xal_st_t21_prep_pos(cases: Val, tmp_dir: Val, use_pre: Val, k: i64, acc: Val) -> Val {
    if cases.is_none() {
        cons(true, reverse(acc))
    } else {
        let c = head(cases);
        let r = xal_st_t21_extract(al_at(c, 1), concat("T21Pos", k.to_string()), use_pre, None);
        if (!(al_truthy(&(al_at(r, 0))))) {
            cons(None, concat(al_at(c, 0), " failed to extract: ", al_at(r, 1)))
        } else {
            let f = concat(tmp_dir, "/t21_pos_", k.to_string(), ".lean");
            write_file(f, al_at(r, 1));
            xal_st_t21_prep_pos(tail(cases), tmp_dir, use_pre, al_wrap((k + 1)), cons(vec![concat("t21_pos_", k.to_string()), f], acc))
        }
    }
}

/// Write extracted negatives and their witnesses: entries `(vec key path text spec wkey wpath name)`.
// local
// !caps: !fs
fn xal_st_t21_prep_neg(cases: Val, tmp_dir: Val, use_pre: Val, k: i64, acc: Val) -> Val {
    if cases.is_none() {
        cons(true, reverse(acc))
    } else {
        let c = head(cases);
        let r = xal_st_t21_extract(al_at(c, 1), concat("T21Neg", k.to_string()), use_pre, (if (c.len() > 4) { al_at(c, 4) } else { None }));
        if (!(al_truthy(&(al_at(r, 0))))) {
            cons(None, concat(al_at(c, 0), " failed to extract: ", al_at(r, 1)))
        } else {
            let key = concat("t21_neg_", k.to_string());
            let f = concat(tmp_dir, "/", key, ".lean");
            let wtext = if (al_at(c, 3)).is_none() {
                None
            } else {
                xal_st_t21_witness(al_at(r, 1), al_at(c, 2), concat(al_at(c, 0), "_witness"), al_at(c, 3))
            };
            let wf = concat(tmp_dir, "/", key, "_wit.lean");
            if ((!((al_at(c, 3)).is_none())) && wtext.is_none()) {
                cons(None, concat(al_at(c, 0), ": theorem ", al_at(c, 2), " not found in the extraction"))
            } else {
                write_file(f, al_at(r, 1));
                if wtext.is_none() {
                    None;
                } else {
                    write_file(wf, wtext);
                }
                xal_st_t21_prep_neg(tail(cases), tmp_dir, use_pre, al_wrap((k + 1)), cons(
                    vec![
                        key,
                        f,
                        al_at(r, 1),
                        al_at(c, 2),
                        (if wtext.is_none() { None } else { concat(key, "_wit") }),
                        wf,
                        al_at(c, 0)
                    ],
                    acc
                ))
            }
        }
    }
}

/// Lean jobs `(list key path)` of positives, negatives and witnesses.
// local
fn xal_st_t21_jobs(pos: Val, neg: Val, acc: Val) -> Val {
    if (!pos.is_none()) {
        xal_st_t21_jobs(tail(pos), neg, cons(vec![al_at(head(pos), 0), al_at(head(pos), 1)], acc))
    } else if (!neg.is_none()) {
        let n = head(neg);
        xal_st_t21_jobs(None, tail(neg), {
            let a1 = cons(vec![al_at(n, 0), al_at(n, 1)], acc);
            if (al_at(n, 4)).is_none() {
                a1
            } else {
                cons(vec![al_at(n, 4), al_at(n, 5)], a1)
            }
        })
    } else {
        reverse(acc)
    }
}

/// Prepare the Wave-T21 suite: fail-closed extraction checks, then the live Lean jobs.
// !caps: !fs
pub fn xal_st_prep_t21(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    let br = xal_st_t21_chk_bad(xat21_app(xat21_st_bad(), xal_st_t21_extra_bad()), 0);
    if head(br).is_none() {
        vec![sym("done"), None, concat("T21 fail-closed extraction failed: ", tail(br))]
    } else if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let pr = xal_st_t21_prep_pos(xat21_st_good(), tmp_dir, use_pre, 0, None);
        let nr = xal_st_t21_prep_neg(xat21_app(xat21_st_refuted(), xal_st_t21_extra_refuted()), tmp_dir, use_pre, 0, None);
        if head(pr).is_none() {
            vec![sym("done"), None, concat("T21 positive: ", tail(pr))]
        } else if head(nr).is_none() {
            vec![sym("done"), None, concat("T21 negative: ", tail(nr))]
        } else {
            vec![sym("run"), xal_st_t21_jobs(tail(pr), tail(nr), None), vec![tail(pr), tail(nr), tail(br)]]
        }
    }
}

/// A clean run: exit 0, no sorry / sorryAx, no warnings, standard axioms only.
// local
fn xal_st_t21_clean_p(e: Val) -> bool {
    if (nth(0, e) == 0) {
        if al_truthy(&(xal_st_no_sorry_ax_p(nth(1, e), nth(2, e)))) {
            if al_truthy(&(xal_st_no_warn_p(nth(1, e), nth(2, e)))) {
                xal_st_t21_std_axioms_p(concat(nth(1, e), "\n", nth(2, e)), 0)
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

/// Check positives: the first failing key, or nil.
// local
// !caps: !exec
fn xal_st_t21_fin_pos(pos: Val, lean_bin: Val, tmp_dir: Val, res_map: Val, use_pre: Val) -> Val {
    if pos.is_none() {
        None
    } else if al_truthy(&(xal_st_t21_clean_p(xal_st_get_lean_res(lean_bin, tmp_dir, res_map, al_at(head(pos), 0), al_at(head(pos), 1), use_pre)))) {
        xal_st_t21_fin_pos(tail(pos), lean_bin, tmp_dir, res_map, use_pre)
    } else {
        al_at(head(pos), 0)
    }
}

/// Check negatives and witnesses: `(vec first-failure refuted witnesses)`.
// local
// !caps: !exec
fn xal_st_t21_fin_neg(neg: Val, lean_bin: Val, tmp_dir: Val, res_map: Val, use_pre: Val, nr: i64, nw: i64) -> Val {
    if neg.is_none() {
        vec![None, nr, nw]
    } else {
        let n = head(neg);
        let e = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, al_at(n, 0), al_at(n, 1), use_pre);
        let ok = xal_st_t21_named_fail_p(al_at(n, 2), al_at(n, 3), nth(0, e), concat(nth(1, e), "\n", nth(2, e)));
        let w = if (al_at(n, 4)).is_none() {
            None
        } else {
            xal_st_get_lean_res(lean_bin, tmp_dir, res_map, al_at(n, 4), al_at(n, 5), use_pre)
        };
        let wok = (if w.is_none() { true } else { xal_st_t21_clean_p(w) });
        if (!al_truthy(&(ok))) {
            vec![
                concat(al_at(n, 6), " was not refuted at ", al_at(n, 3), " (rc ", (nth(0, e)).to_string(), ")"),
                nr,
                nw
            ]
        } else if (!al_truthy(&(wok))) {
            vec![concat(al_at(n, 6), " witness failed: ", nth(2, w), nth(1, w)), nr, nw]
        } else {
            xal_st_t21_fin_neg(tail(neg), lean_bin, tmp_dir, res_map, use_pre, al_wrap((nr + 1)), (if w.is_none() { nw } else { al_wrap((nw + 1)) }))
        }
    }
}

/// Report the Wave-T21 live Lean 4 suite.
// !caps: (!io !exec)
pub fn xal_st_finish_t21(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("t21d-dyn-refines-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("t21d-dyn-refines-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let pf = xal_st_t21_fin_pos(al_at(st, 0), lean_bin, tmp_dir, res_map, use_pre);
        let nf = xal_st_t21_fin_neg(al_at(st, 1), lean_bin, tmp_dir, res_map, use_pre, 0, 0);
        let pass = (pf.is_none() && (al_at(nf, 0)).is_none());
        xal_st_report(
            "t21d-dyn-refines-lean4",
            pass,
            (if al_truthy(&(pass)) { concat("exit=0 sorry=0 sorryAx=0 warnings=0 std_axioms=t positive_files=", (xal_proper_list_len(al_at(st, 0))).to_string(), " kernel_refuted=", (al_at(nf, 1)).to_string(), "/", (xal_proper_list_len(al_at(st, 1))).to_string(), " decide_witnesses=", (al_at(nf, 2)).to_string(), " extract_rejected=", (al_at(st, 2)).to_string()) } else { (if pf.is_none() { al_at(nf, 0) } else { concat("positive failed: ", pf) }) })
        )
    }
}

