// [Alien pure view (rust) | 10 fns, 0 structs | 4 effectful]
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
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Shared Wave-T18D declarations used across positive and negative suites.
// local
fn xal_st_t18_prelude() -> String {
    concat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type PrivPort (Port q (<= q 1023)))\n", "(type NE (str s (> (string-length s) 0)))\n", "(type PortList (list Port))\n", "(type Config (record (:host NE) (:port Port) (:timeout :opt Port)))\n", "(type Opn (record (:host str) (:port i64) &open))\n", "(type OpnRef (record (:host NE) (:port Port) (:timeout :opt i64) &open))\n")
}

/// Positive Wave-T18D program: refined list/vec/pvec/map, refined records, and open records.
// local
fn xal_st_t18_pos_src() -> String {
    concat(xal_st_t18_prelude(), "(def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n", "(def head-port ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 65535))) (car xs))\n", "(def nth-port ((xs (list Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len xs)))) (ensures (>= result 1)) (nth i xs))\n", "(def head-or-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (list-head-or xs 80))\n", "(def tail-ports ((xs (list Port))) -> (list Port) (cdr xs))\n", "(def add-port ((p Port) (xs (list Port))) -> (list Port) (cons p xs))\n", "(def mk-ports () -> (list Port) (list 80 443))\n", "(def empty-ports () -> (list Port) nil)\n", "(def rev-ports ((xs (list Port))) -> (list Port) (reverse xs))\n", "(def cat-ports ((xs (list Port)) (ys (list Port))) -> (list Port) (append xs ys))\n", "(def len-nonnull-port ((xs (list Port))) -> i64 (ensures (>= result 1)) (if (> (len xs) 0) (car xs) 80))\n", "(def call-first-port () -> i64 (ensures (>= result 0)) (first-port (list 80 443)))\n", "(def priv-head ((xs (list PrivPort))) -> i64 (requires (not (null xs))) (ensures (and (>= result 1) (<= result 1023))) (car xs))\n", "(def ne-head-len ((xs (list NE))) -> i64 (requires (not (null xs))) (ensures (>= result 1)) (string-length (car xs)))\n", "(def alias-first-port ((xs PortList)) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))\n", "(def vec-get-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 1)) (vec-ref v i))\n", "(def vec-at-port ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len v)))) (ensures (>= result 1)) (at v i))\n", "(def vec-getor-port ((v (vec Port)) (i i64)) -> i64 (ensures (>= result 1)) (vec-get-or v i 80))\n", "(def vec-set-port ((v (vec Port)) (i i64) (p Port)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (vec-set v i p))\n", "(def vec-put-lit ((v (vec Port)) (i i64)) -> (vec Port) (requires (and (>= i 0) (< i (vec-len v)))) (put v i 443))\n", "(def mk-vec-ports () -> (vec Port) (vec 80 443))\n", "(def vec-if-head ((v (vec Port))) -> i64 (ensures (>= result 1)) (if (> (vec-len v) 0) (vec-ref v 0) 80))\n", "(def vec-set-from-list ((v (vec Port)) (xs (list Port))) -> (vec Port) (requires (and (> (vec-len v) 0) (not (null xs)))) (vec-set v 0 (car xs)))\n", "(def id-pvec ((pv (pvec Port))) -> (pvec Port) pv)\n", "(def call-pvec ((pv (pvec Port))) -> (pvec Port) (id-pvec pv))\n", "(def map-get-port ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n", "(def map-if-get ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (if (has m k) (get m k) 80))\n", "(def map-getor-port ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get-or m k 80))\n", "(def map-put-port ((m (map str Port)) (k str) (p Port)) -> (map str Port) (put m k p))\n", "(def map-del-port ((m (map str Port)) (k str)) -> (map str Port) (del m k))\n", "(def mk-map-ports () -> (map str Port) (map \"http\" 80 \"https\" 443))\n", "(def empty-map-ports () -> (map str Port) (make-map))\n", "(def sym-map-get ((m (map sym Port)) (k sym)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))\n", "(def cfg-port ((c Config)) -> i64 (ensures (and (>= result 1) (<= result 65535))) (get c ':port))\n", "(def cfg-host-len ((c Config)) -> i64 (ensures (>= result 1)) (string-length (get c ':host)))\n", "(def cfg-tmo-if ((c Config)) -> i64 (ensures (>= result 1)) (if (has c ':timeout) (get c ':timeout) 80))\n", "(def cfg-tmo-getor ((c Config)) -> i64 (ensures (>= result 1)) (get-or c ':timeout 80))\n", "(def cfg-mk () -> Config (map ':host \"localhost\" ':port 80))\n", "(def cfg-call-ok () -> i64 (ensures (>= result 1)) (cfg-port (map ':host \"h\" ':port 80)))\n", "(def cfg-put-ok ((c Config)) -> Config (put c ':port 443))\n", "(def cfg-put-var ((c Config) (p Port)) -> Config (put c ':port p))\n", "(def cfg-del-tmo ((c Config)) -> Config (del c ':timeout))\n", "(def cfg-roundtrip ((c Config)) -> i64 (ensures (= result 443)) (cfg-port (cfg-put-ok c)))\n", "(def opn-get-port ((o Opn)) -> i64 (get o ':port))\n", "(def opn-getor-port ((o Opn)) -> i64 (get-or o ':port 80))\n", "(def opn-has-host ((o Opn)) -> bool (ensures (eq result t)) (has o ':host))\n", "(def opn-put-port ((o Opn)) -> Opn (put o ':port 443))\n", "(def opn-put-keeps-host ((o Opn)) -> str (ensures (equal result (get o ':host))) (get (put o ':port 443) ':host))\n", "(def opn-extra-lit () -> Opn (map ':host \"h\" ':port 80 ':extra 99))\n", "(def opnref-port ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port))\n", "(def opnref-put-ok ((o OpnRef)) -> OpnRef (put o ':port 443))\n", "(def opnref-opt-getor ((o OpnRef)) -> i64 (get-or o ':timeout 5000))\n", "(def opnref-extra-lit () -> OpnRef (map ':host \"h\" ':port 80 ':extra 99))\n")
}

/// Appended positive theorems verifying open-record extra-key preservation and `aAllPvec` semantics.
// local
fn xal_st_t18_extra_pos_thms(opn_pred: String) -> String {
    concat("theorem t18_open_put_preserves_extra (o : AVal) (h : ", opn_pred, " o = true) :\n", "    aMapGet (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapGet o (AVal.sym \":extra\") := by\n", "  grind [", opn_pred, ", aMapGet_put_sym_ne]\n", "#print axioms t18_open_put_preserves_extra\n", "theorem t18_open_put_preserves_extra_has (o : AVal) (h : ", opn_pred, " o = true) :\n", "    aMapHasB (aMapPut o (AVal.sym \":port\") (AVal.int 443)) (AVal.sym \":extra\") = aMapHasB o (AVal.sym \":extra\") := by\n", "  grind [", opn_pred, ", aMapHasB_put_sym_ne]\n", "#print axioms t18_open_put_preserves_extra_has\n", "theorem t18_pvec_ok : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n", "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n", "               AVal.vec (AVal.int 80 :: List.replicate 31 AVal.nil)]) = true := by decide\n", "#print axioms t18_pvec_ok\n", "theorem t18_pvec_bad_false : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n", "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n", "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = false := by decide\n", "#print axioms t18_pvec_bad_false\n")
}

/// Direct Lean theorems appended to the extracted file that the Lean 4.36.0 kernel MUST refute.
// local
fn xal_st_t18_direct_negs(opn_pred: String) -> Vec<String> {
    vec![
        concat("theorem t18_neg_open_extra_absent (o : AVal) (h : ", opn_pred, " o = true) :\n", "    aMapHasB o (AVal.sym \":extra\") = false := by\n", "  grind [", opn_pred, "]\n"),
        concat("theorem t18_neg_pvec_zero : aAllPvec (aFix61Pred (fun p => decide (p ≥ 1) && decide (p ≤ 65535)))\n", "    (AVal.vec [AVal.sym \"__pvec\", AVal.int 1, AVal.int 5, AVal.nil,\n", "               AVal.vec (AVal.int 0 :: List.replicate 31 AVal.nil)]) = true := by decide\n")
    ]
}

/// Wave-T18D programs that MUST fail closed at extraction (unmodelled shapes & forgery paths).
// local
fn xal_st_t18_extract_negs() -> Vec<String> {
    let pre = xal_st_t18_prelude();
    vec![
        concat(pre, "(def f ((xs (list (list Port)))) -> i64 0)"),
        concat(pre, "(def f ((xs (vec (list Port)))) -> i64 0)"),
        concat(pre, "(def f ((xs (list (vec Port)))) -> i64 0)"),
        concat(pre, "(def f ((m (map str (list Port)))) -> i64 0)"),
        concat(pre, "(def f ((pv (pvec (vec Port)))) -> i64 0)"),
        concat(pre, "(def f ((m (map Port i64))) -> i64 0)"),
        concat(pre, "(def f ((xs (list (i64 p (> p 0))))) -> i64 0)"),
        concat(pre, "(struct S (xs (list Port))) (def f ((s S)) -> i64 0)"),
        concat(pre, "(data D (Mk (v (vec Port)))) (def f ((d D)) -> i64 0)"),
        concat(pre, "(def f ((c (record (:a (list Port))))) -> i64 0)"),
        concat(pre, "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (car xs))"),
        concat(pre, "(def f ((xs (list Port))) -> i64 (ensures (>= result 1)) (nth 0 xs))"),
        concat(pre, "(def f ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-ref v 0))"),
        concat(pre, "(def f ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get m k))"),
        concat(pre, "(def f ((o Opn)) -> any (map-keys o))"),
        concat(pre, "(def f ((o Opn) (k sym)) -> any (get o k))"),
        concat(pre, "(def f ((o Opn)) -> any (get o ':undeclared))"),
        concat(pre, "(def f ((o Opn)) -> any (get-or o ':undeclared 0))"),
        concat(pre, "(def f ((o Opn)) -> bool (has o ':undeclared))"),
        concat(pre, "(def f ((o Opn)) -> Opn (put o ':undeclared 1))"),
        concat(pre, "(def f ((o Opn)) -> i64 (len o))"),
        concat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (use-cfg (map ':host \"h\" ':port 0))"),
        concat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 !io (use-cfg (map ':host \"h\" ':port 0)))"),
        concat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def- unt (x) (use-cfg x))"),
        concat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (law bad-l (x) (use-cfg x) 1)"),
        concat(pre, "(def bad ((x any)) -> i64 (let (((c Config) x)) (get c ':port)))"),
        concat(pre, "(def bad ((c Config)) -> any (get c ':port))"),
        concat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (first-p (list 0))"),
        concat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 !io (first-p (list 0)))"),
        concat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def- unt (xs) (first-p xs))"),
        concat(pre, "(def v-id ((v (vec Port))) -> (vec Port) v) (def- tamper (v) (vec-set v 0 0))"),
        "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (list AnyInt) (list (Box-v b)))",
        "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (vec AnyInt) (vec (Box-v b)))",
        "(type AnyInt (int n (or (>= n 0) (< n 0)))) (struct (Box a) (v a)) (def mk ((b (Box int))) -> (map str AnyInt) (map \"k\" (Box-v b)))",
        "(type AnyStr (str s (>= (string-length s) 0))) (struct (Box a) (v a)) (def mk ((b (Box str))) -> (list AnyStr) (list (Box-v b)))",
        "(def f ((a i64-vec) (b i64-vec) (i i64)) -> i64 (if (and (>= i 0) (= (length a) (length b)) (< i (i64-vec-len a))) (i64-vec-ref b i) 0))",
        concat(pre, "(def mk () -> (? Config) (map ':host \"h\" ':port 0))"),
        concat(pre, "(def mk ((xs (list Config))) -> i64 0)"),
        concat(pre, "(def mk ((xs (vec Config))) -> i64 0)"),
        concat(pre, "(def mk ((m (map str Config))) -> i64 0)"),
        concat(pre, "(def mk () -> (or i64 Config) 0)"),
        concat(pre, "(struct WrapC (c Config)) (def f ((w WrapC)) -> i64 0)"),
        concat(pre, "(def bad-oob ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v 99 80))) 80))"),
        concat(pre, "(def bad-oob-neg ((v (vec Port))) -> i64 (ensures (= result 80)) (let ((v2 (vec-set v (- 0 99) 80))) 80))"),
        concat(pre, "(def bad-put-oob ((v (vec Port)) (i i64)) -> (vec Port) (put v i 80))"),
        "(type BigFx (int x (fx> x 0))) (def f ((xs (list BigFx))) -> int (requires (not (null xs))) (ensures (> result 0)) (car xs))",
        "(type BigSum (i64 x (fx> (+ x x) 0))) (def f ((xs (list BigSum))) -> i64 (requires (not (null xs))) (ensures (> result 0)) (car xs))",
        "(type BigFx (int x (fx> x 0))) (type RecFx (record (:x BigFx))) (def f ((r RecFx)) -> int (get r ':x))",
        "(def f ((x __xal_t18_ctr)) -> i64 0)"
    ]
}

/// Wave-T18D programs that MUST extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel.
// local
fn xal_st_t18_kernel_negs() -> Vec<String> {
    let pre = xal_st_t18_prelude();
    vec![
        concat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"),
        concat(pre, "(def use-cfg ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"\" ':port 80)))"),
        concat(pre, "(def bad-ret ((c Config)) -> Config (put c ':port 0))"),
        concat(pre, "(def bad-hi ((c Config)) -> Config (put c ':port 70000))"),
        concat(pre, "(def bad-tmo ((c Config)) -> Config (put c ':timeout 0))"),
        concat(pre, "(def bad-over ((c Config)) -> i64 (ensures (>= result 2)) (get c ':port))"),
        concat(pre, "(def bad-drop ((c Config)) -> i64 (ensures (>= result 1)) (let ((c2 (put c ':port 0))) (get c2 ':port)))"),
        concat(pre, "(def use-opn ((o OpnRef)) -> i64 (ensures (>= result 1)) (get o ':port)) (def bad () -> i64 (use-opn (map ':host \"h\" ':port 0 ':extra 1)))"),
        concat(pre, "(def first-p ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))) (def bad () -> i64 (first-p (list 80 0)))"),
        concat(pre, "(def bad () -> (list Port) (list 0))"),
        concat(pre, "(def bad ((xs (list Port))) -> (list Port) (cons 0 xs))"),
        concat(pre, "(def bad ((xs (list Port))) -> i64 (requires (not (null xs))) (ensures (>= result 2)) (car xs))"),
        concat(pre, "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 0))"),
        concat(pre, "(def bad ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (let ((v2 (vec-set v 0 0))) 1))"),
        concat(pre, "(def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (put v 0 0))"),
        concat(pre, "(def bad () -> (vec Port) (vec 80 0))"),
        concat(pre, "(def bad ((v (vec Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (vec-len v)))) (ensures (>= result 2)) (vec-ref v i))"),
        concat(pre, "(def bad ((m (map str Port))) -> (map str Port) (put m \"a\" 0))"),
        concat(pre, "(def bad ((m (map str Port))) -> i64 (let ((m2 (put m \"a\" 0))) 1))"),
        concat(pre, "(def bad () -> (map str Port) (map \"a\" 0))"),
        concat(pre, "(def bad ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 2)) (get m k))")
    ]
}

/// Writes direct Lean negative theorems appended to `code`, returning `(cons jobs keys)`.
// local
// !caps: !fs
fn xal_st_t18_write_direct_negs(negs: Val, code: String, tmp_dir: String, i: i64, jobs: Val, keys: Val) -> Val {
    if negs.is_none() {
        cons(reverse(jobs), reverse(keys))
    } else {
        let key = concat("t18_dneg_", i.to_string());
        let p = concat(tmp_dir, "/", key, ".lean");
        write_file(p, xal_st_t15_insert(code, "T18Test", head(negs)));
        xal_st_t18_write_direct_negs(tail(negs), code, tmp_dir, al_wrap((i + 1)), cons(vec![key, p], jobs), cons(cons(key, p), keys))
    }
}

/// Checks that every direct Lean negative file fails with a genuine proof refutation.
// local
// !caps: !exec
fn xal_st_t18_dnegs_refuted_p(lean_bin: Val, tmp_dir: Val, res_map: Val, keys: Val, use_pre: Val) -> Val {
    if keys.is_none() {
        true
    } else {
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, head(head(keys)), tail(head(keys)), use_pre);
        let out = concat(nth(1, ex), "\n", nth(2, ex));
        if (!(nth(0, ex) == 0)) {
            if al_truthy(&(al_or(xal_st_err_kinds_ok(out), || xal_str_contains_p(out, "`grind` failed")))) {
                xal_st_t18_dnegs_refuted_p(lean_bin, tmp_dir, res_map, tail(keys), use_pre)
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Prepares the Wave-T18D suite: positive theorems, extraction-time rejections, and kernel negatives.
// !caps: !fs
pub fn xal_st_prep_t18(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    let negs = xal_st_t18_extract_negs();
    let all_rej = xal_st_all_rejected_p(negs);
    let pres = xal_parse_lisp(xal_st_t18_pos_src());
    if all_rej.is_none() {
        vec![sym("done"), None, "T18 negative extraction case was not rejected"]
    } else if head(pres).is_none() {
        vec![sym("done"), None, tail(pres)]
    } else if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let (ok, lean_code, dcnt, _lcnt) = xal_translate_program_opts(tail(pres), "T18Test", use_pre);
        if ok.is_none() {
            vec![sym("done"), None, concat("T18 positive suite failed to extract: ", lean_code)]
        } else {
            let forms = tail(pres);
            let opn_pred = xal_st_t15_pred_name("opn", None, forms);
            let p = concat(tmp_dir, "/t18_refine.lean");
            let full = xal_st_t15_insert(lean_code, "T18Test", xal_st_t18_extra_pos_thms(opn_pred));
            let thms = xal_st_count_occ(full, "\ntheorem ", 0, 0);
            let has_model = if al_truthy(&(xal_str_contains_p(lean_code, "theorem first_port_spec"))) {
                if al_truthy(&(xal_str_contains_p(lean_code, "theorem cfg_port_spec"))) {
                    if al_truthy(&(xal_str_contains_p(lean_code, "theorem opn_put_keeps_host_spec"))) {
                        if al_truthy(&(xal_str_contains_p(lean_code, "aAllList"))) {
                            if al_truthy(&(xal_str_contains_p(lean_code, "aAllVec"))) {
                                if al_truthy(&(xal_str_contains_p(lean_code, "aAllPvec"))) {
                                    if al_truthy(&(xal_str_contains_p(lean_code, "aAllMapVals"))) {
                                        if al_truthy(&(xal_str_contains_p(lean_code, "aVecSetChecked"))) {
                                            if al_truthy(&(xal_str_contains_p(lean_code, "aMapPutChecked"))) {
                                                (!(al_truthy(&(xal_str_contains_p(full, "sorry")))))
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
            };
            let kn = {
                write_file(p, full);
                xal_st_prep_neg_batches(xal_st_t18_kernel_negs(), tmp_dir, "T18Neg", 0, None, None)
            };
            let dn = xal_st_t18_write_direct_negs(xal_st_t18_direct_negs(opn_pred), lean_code, tmp_dir, 0, None, None);
            vec![
                sym("run"),
                cons(vec!["t18_refine", p], xal_append_fast(head(kn), head(dn))),
                vec![p, dcnt, xal_proper_list_len(negs), has_model, thms, tail(kn), tail(dn)]
            ]
        }
    }
}

/// Checks the live Lean 4.36.0 results for the Wave-T18D suite.
// !caps: (!io !exec)
pub fn xal_st_finish_t18(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    let name = "t18-refcontainers-records-lean4";
    if al_eq(tag, sym("skip")) {
        xal_st_skip(name)
    } else if al_eq(tag, sym("done")) {
        xal_st_report(name, al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t18_refine", al_at(st, 0), use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let no_warn = xal_st_no_warn_p(out, err);
        let kern_ok = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at(st, 5), use_pre);
        let dir_ok = xal_st_t18_dnegs_refuted_p(lean_bin, tmp_dir, res_map, al_at(st, 6), use_pre);
        let pass = if (rc == 0) {
            if al_truthy(&(al_at(st, 3))) {
                if al_truthy(&(no_sorry_ax)) {
                    (if al_truthy(&(no_warn)) { (if al_truthy(&(kern_ok)) { dir_ok } else { None }) } else { None })
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        };
        xal_st_report(
            name,
            pass,
            if al_truthy(&(pass)) {
                concat("exit=0 sorry=0 warnings=0 theorems=", (al_at(st, 4)).to_string(), " defuns=", (al_at(st, 1)).to_string(), " rejected=", (al_at(st, 2)).to_string(), " kernel_refuted=", (al_wrap((xal_proper_list_len(xal_st_t18_kernel_negs()) + xal_proper_list_len(al_at(st, 6))))).to_string())
            } else {
                concat("rc=", rc.to_string(), " warn_ok=", (if al_truthy(&(no_warn)) { "t" } else { "nil" }), " has_model=", (if al_truthy(&(al_at(st, 3))) { "t" } else { "nil" }), " kern_ok=", (if al_truthy(&(kern_ok)) { "t" } else { "nil" }), " dir_ok=", (if al_truthy(&(dir_ok)) { "t" } else { "nil" }), " err=", err, " out=", out)
            }
        )
    }
}

