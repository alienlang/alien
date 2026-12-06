// [Alien pure view (rust) | 5 fns, 0 structs | 2 effectful]
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }

/// The Wave-T12 positive program: every construct the SPEC requires proven, including its
/// headline closed-singleton-symbol-union `case` and the untouched literal length index.
// local
fn xal_st_t12_pos_src() -> Val {
    concat("(type Method (or 'get 'post 'put 'delete))\n", "(def code ((m Method)) -> i64 (ensures (>= result 200))\n", "  (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n", "(type Ok 'ok)\n", "(def okid ((x Ok)) -> Ok x)\n", "(def mixed ((x (or 'ok str))) -> i64 0)\n", "(def catchall ((m Method)) -> i64 (ensures (>= result 0)) (case m ((get) 1) (t 0)))\n", "(def pairkeys ((m Method)) -> i64 (ensures (>= result 1)) (case m ((get post) 1) (t 2)))\n", "(type Port (i64 pv (and (>= pv 1) (<= pv 65535))))\n", "(type Port2 (i64 pv (>= pv 1) (<= pv 65535)))\n", "(type PrivPort (Port2 q (<= q 1023)))\n", "(type NonEmptyStr (str s (> (string-length s) 0)))\n", "(type NonNeg (i64 n (>= n 0)))\n", "(def clamp1 ((x Port)) -> Port x)\n", "(def clamp2 ((x Port2)) -> Port2 x)\n", "(def privok ((x PrivPort)) -> Port2 x)\n", "(struct Endpoint (host NonEmptyStr) (port Port2))\n", "(struct Interval (lo i64) (hi (i64 h (>= h 0))))\n", "(data Bounds (Range (lo NonNeg) (hi NonNeg)))\n", "(def mkep ((h NonEmptyStr) (p Port2)) -> Endpoint (make-Endpoint h p))\n", "(def epport ((e Endpoint)) -> Port2 (Endpoint-port e))\n", "(def epdown ((e Endpoint)) -> i64 (ensures (>= result 1)) (Endpoint-port e))\n", "(def mkiv ((h NonNeg)) -> Interval (make-Interval 0 h))\n", "(def ivhi ((v Interval)) -> i64 (ensures (>= result 0)) (Interval-hi v))\n", "(def setport ((e Endpoint) (p Port2)) -> Endpoint (Endpoint-with-port e p))\n", "(def mkb ((a NonNeg) (b NonNeg)) -> Bounds (Range a b))\n", "(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64))\n", "  -> int (requires (and (>= i 0) (< i (i64-vec-len a))))\n", "  (ensures (= result (i64-vec-ref b i))) (i64-vec-ref b i))\n", "(def (copyv N) ((a (i64-vec N))) -> (i64-vec N) a)\n", "(def (u8at N) ((a (u8-vec N)) (b (u8-vec N)) (i i64)) -> i64\n", "  (requires (and (>= i 0) (< i (u8-vec-len a)))) (ensures (>= result 0)) (u8-vec-ref b i))\n", "(def (fok N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 (ensures (= result 0)) 0)\n", "(def (f32ok N) ((a (f32-vec N))) -> i64 (ensures (= result 0)) 0)\n", "(type P (i64 p (>= p 1)))\n", "(def pid1 ((x P)) -> i64 (ensures (>= result 1)) x)\n", "(module t12m (export R pid2)\n", "  (type R (i64 r (>= r 1)))\n", "  (def pid2 ((x R)) -> i64 (ensures (>= result 1)) x))\n", "(type MixAl (or 'ok str))\n", "(def mixal ((x MixAl)) -> i64 (fx+ 1 2))\n", "(type Meth2 Method)\n", "(def code2 ((m Meth2)) -> i64 (ensures (>= result 200)) (case m ((get) 200) (t 200)))\n", "(type MyI i64)\n", "(struct Boxed (hi (MyI h (>= h 0))))\n", "(def mkboxed ((h NonNeg)) -> Boxed (make-Boxed h))\n", "(def litv ((a (i64-vec 4)) (i i64)) -> i64 (requires (and (>= i 0) (< i 4))) (i64-vec-ref a i))\n", "(def callsym () -> Ok (okid 'ok))\n", "(def calllit ((y i64)) -> i64 (ensures (>= result 200)) (code 'post))\n", "(def callbr ((y i64)) -> i64 (ensures (>= result 200)) (code (if (fx> y 0) 'get 'delete)))\n", "(type M3 (or 'get 'post 'put))\n", "(def fnarrow1 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq x 'get) 0 (case x ((post) 2) ((put) 3))))\n", "(def fnarrow2 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq 'get x) 0 (case x ((post) 2) ((put) 3))))\n", "(def fnarrow3 ((x M3)) -> i64 (ensures (>= result 0)) (if (equal x 'get) 0 (case x ((post) 2) ((put) 3))))\n", "(def fnarrow4 ((x M3)) -> i64 (ensures (>= result 0)) (if (not (eq x 'get)) (case x ((post) 2) ((put) 3)) 0))\n", "(def fnarrow5 ((x M3)) -> i64 (ensures (>= result 1)) (cond ((eq x 'get) 1) ((eq x 'post) 2) (t (case x ((put) 3)))))\n", "(def optp1 ((p (? Port))) -> i64 (ensures (>= result 0)) (if (null p) 0 p))\n", "(def optp2 ((x i64)) -> (? Port) (if (and (>= x 1) (<= x 65535)) x nil))\n", "(type Q2 (i64 p (<= p 10)))\n", "(def pqsum ((x P) (y Q2)) -> int (ensures (and (>= x 1) (<= y 10))) (+ x y))\n", "(type PSub (P p (<= p 10)))\n", "(def psub1 ((x PSub)) -> i64 (ensures (and (>= result 1) (<= result 10))) x)\n", "(def (idveci N) ((v (vec i64 N))) -> (vec i64 N) v)\n", "(def (idveca a N) ((v (vec a N))) -> (vec a N) v)\n", "(def (pickveca a N) ((x (vec a N)) (y (vec a N))) -> (vec a N) y)\n", "(def (idi32 N) ((v (i32-vec N))) -> (i32-vec N) v)\n", "(def (idu8 N) ((v (u8-vec N))) -> (u8-vec N) v)\n", "(def main () -> i64 (ensures (>= result 200)) (calllit 1))\n")
}

/// Wave-T12 programs that must FAIL CLOSED at extraction: a construct the model cannot discharge
/// is rejected with a clear message, never accepted vacuously.
// local
fn xal_st_t12_extract_negs() -> Val {
    vec![
        "(type Method (or 'get 'post 'put)) (def code ((m Method)) -> i64 (case m ((get) 200) ((post) 201)))",
        "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) ((geet) 201) (t 0)))",
        "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) ((get) 201) (t 0)))",
        "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get post) 200) ((post) 201) (t 0)))",
        "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m (('get) 200) ((post) 201) (t 0)))",
        "(def code ((m sym)) -> i64 (case m ((get) 200) ((post) 201)))",
        "(type Method (or 'get)) (def code ((m Method)) -> i64 (case m ((get) 200)))",
        "(type Method (or 'get 'get)) (def code ((m Method)) -> i64 (case m ((get) 200)))",
        "(type Bad 'nil)",
        "(type Bad 't)",
        "(type Bad '(a b))",
        "(type Bad '\"s\")",
        "(type Bad '3)",
        "(def f ((v (vec 'ok))) -> i64 0)",
        "(def f ((v (map str 'ok))) -> i64 0)",
        "(def f ((v (? 'ok))) -> i64 0)",
        "(def f ((v (list 'ok))) -> i64 0)",
        "(def copyv ((a (i64-vec N))) -> i64 0)",
        "(def (f N) ((a (vec N N))) -> i64 0)",
        "(def (f N) ((a (f64-vec N))) -> (i64-vec N) a)",
        "(def (f N) ((a i64)) -> (i64-vec N) a)",
        "(def (f N) ((a (i64-vec (i64-vec N)))) -> i64 0)",
        "(def (g N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def (h M) ((p (f64-vec 4)) (q (f64-vec 8))) -> i64 (g p q))",
        "(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def (h M N2) ((p (i64-vec M)) (q (i64-vec N2))) -> i64 (g p q))",
        "(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def h ((p (i64-vec 4)) (q (i64-vec 8))) -> i64 (g p q))",
        "(def (g N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def (h M) ((p (i64-vec 4)) (q (i64-vec M))) -> i64 (g p q))",
        "(def f ((x (or 'ok str))) -> i64 (ensures (>= result 0)) (case x ((ok) 1)))",
        "(type NonNeg (i64 n (>= n 0))) (struct Iv (hi NonNeg)) (def bad ((v (vec Iv))) -> i64 (ensures (>= result 0)) (Iv-hi (vec-ref v 0)))",
        "(type Port (i64 p (>= p 1))) (struct Iv (hi (Port p (< p 99)))) (def mk ((x i64)) -> Iv (requires (and (>= x 1) (< x 99))) (make-Iv x))",
        "(type Port (i64 p))",
        "(type A (B b (> b 0))) (type B (A a (> a 0))) (def f ((x A)) -> i64 x)",
        "(type P (P p (> p 0))) (def f ((x P)) -> i64 x)",
        "(struct Ep (host str) (port (i64 p (>= p 1)))) (def bad ((e Ep)) -> any (vec-set e 1 99))",
        "(data Bn (Range (lo (i64 p (>= p 0))) (hi i64))) (def bad ((e Bn)) -> any (vec-set e 1 99))",
        "(type NonNeg (i64 n (>= n 0))) (struct Iv (lo NonNeg)) (def bad ((x i64)) -> Iv (let ((y 1)) (make-Iv y)))",
        "(type Q (i64 p (< p x))) (def bogus ((x Q)) -> i64 (ensures (= result 999)) 0)",
        "(type A2 (i64 p (< p q))) (type B2 (A2 q (> q 0))) (def bogus ((x B2)) -> i64 (ensures (= result 999)) 0)",
        "(type Q (i64 p (> p lo))) (def f ((lo Q)) -> i64 (ensures (= result 999)) 0)",
        "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def forge ((n NonNeg)) -> Bounds (let ((n -999)) (Range n n)))",
        "(type Prt (i64 pv (>= pv 1))) (struct Ep (host str) (port Prt)) (def forge2 ((p Prt)) -> i64 (let ((p 0)) (Ep-port (make-Ep \"ok\" p))))",
        "(type Prt (i64 pv (>= pv 1))) (struct Ep (host str) (port Prt)) (def forge3 ((e Ep) (p Prt)) -> i64 (let ((p 0)) (Ep-port (Ep-with-port e p))))",
        "(def (bad1 N) ((a (f64-vec N))) -> (f64-vec N) a)",
        "(def (bad2 N) ((a (f64-vec N)) (b (f64-vec 3))) -> (f64-vec N) b)",
        "(def (bad3 N) ((a (i64-vec N)) (b (f64-vec 3))) -> (f64-vec N) b)",
        "(def (bad4 N M) ((a (f64-vec N)) (b (f64-vec M))) -> (f64-vec N) b)",
        "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def (badc M K) ((p (f64-vec M)) (q (f64-vec K))) -> i64 (let ((x p) (y q)) (dot x y)))",
        "(def (dot N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 0) (def badc2 ((p (f64-vec 4)) (q (f64-vec 8))) -> i64 (let ((x p) (y q)) (dot x y)))",
        "(def (dotm N) ((a (i64-vec N)) (b (i64-vec N))) -> i64 0) (def badc3 ((p (i64-vec 4)) (q (i64-vec 8))) -> i64 (dotm p q))",
        "(type Method (or 'get 'post)) (def f1 ((m Method)) -> i64 (let ((x m)) (case x ((get) 200) ((geet) 201) ((post) 202))))",
        "(type Method (or 'get 'post)) (def f2 ((m Method)) -> i64 (let ((x m)) (case x ((get) 200) ((get) 201) ((post) 202))))",
        "(def (f N) ((a (i64-vec N)) (b N)) -> i64 (fx+ 1 2))",
        "(def (g N) ((a (vec (list N) N))) -> i64 (fx+ 1 2))",
        "(def (h N) ((a (i64-vec N))) -> N a)",
        "(def f ((x (or 'get 'get))) -> i64 0)",
        "(def f ((x (or 'ok 'ok str))) -> i64 0)",
        "(struct S (m (or 'get 'get)))",
        "(def f ((x (or 'get 'GET))) -> i64 0)",
        "(def f ((v (vec (or 'get 'post)))) -> i64 0)",
        "(def f ((v (? (or 'get 'post)))) -> i64 0)",
        "(def f ((v (map str (or 'get 'post)))) -> i64 0)",
        "(def f ((x (or (or 'get 'post) 'put))) -> i64 0)",
        "(def f ((x (or (or 'get 'post) 'get))) -> i64 0)",
        "(def f ((x (i64 p (> p 0)))) -> i64 (ensures (> result 0)) x)",
        "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x)",
        "(type Bad (i64 len (> len 0))) (def f ((x Bad)) -> i64 x)",
        "(type P (P p (> p 0)))",
        "(type Prt (i64 pv (>= pv 1))) (struct Ep (port Prt)) (def bad ((e Ep)) -> any (put e 0 99))",
        "(def (oobx N) ((a (i64-vec N)) (i i64)) -> int (requires (>= i 0)) (i64-vec-ref a i))",
        "(type M3 (or 'get 'post 'put)) (def badfn ((x M3)) -> i64 (if (eq x 'get) 0 (case x ((post) 2))))",
        "(def badoptbool ((x i64)) -> (? bool) (ensures (not (null result))) (> x 5))"
    ]
}

/// Wave-T12 programs that must extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel.
// local
fn xal_st_t12_kernel_negs() -> Val {
    vec![
        "(type Method (or 'get 'post 'put 'delete)) (def code ((m Method)) -> i64 (ensures (>= result 205)) (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))",
        "(type Ok 'ok) (def bad ((x Ok)) -> i64 (ensures (= result 1)) 0)",
        "(type Method (or 'get 'post)) (def bad ((m Method)) -> i64 (ensures (>= result 2)) (case m ((get) 1) (t 3)))",
        "(type Port2 (i64 p (>= p 1) (<= p 65535))) (def bad ((x Port2)) -> i64 (ensures (>= result 2)) x)",
        "(type Port2 (i64 p (>= p 1) (<= p 65535))) (type PrivPort (Port2 q (<= q 1023))) (def bad ((x PrivPort)) -> i64 (ensures (<= result 1022)) x)",
        "(type Port2 (i64 p (>= p 1) (<= p 65535))) (type NonEmptyStr (str s (> (string-length s) 0))) (struct Endpoint (host NonEmptyStr) (port Port2)) (def bad () -> Endpoint (make-Endpoint \"ok\" 0))",
        "(struct Interval (lo i64) (hi (i64 h (>= h 0)))) (def bad () -> Interval (make-Interval 0 -1))",
        "(type NonNeg (i64 n (>= n 0))) (data Bounds (Range (lo NonNeg) (hi NonNeg))) (def bad () -> Bounds (Range 0 -1))",
        "(type Port2 (i64 p (>= p 1) (<= p 65535))) (type NonEmptyStr (str s (> (string-length s) 0))) (struct Endpoint (host NonEmptyStr) (port Port2)) (def bad ((e Endpoint)) -> Endpoint (Endpoint-with-port e 0))",
        "(def (oob N) ((a (i64-vec N)) (b (i64-vec N)) (i i64)) -> i64 (requires (and (>= i 0) (< i (i64-vec-len a)))) (ensures (= result 0)) (i64-vec-ref b i))",
        "(def (cpv N) ((a (i64-vec N)) (b (i64-vec N))) -> (i64-vec N) (ensures (= (i64-vec-len result) 7)) b)",
        "(def (cpv2 N) ((a (i64-vec N))) -> (i64-vec N) (ensures (> (i64-vec-len result) (i64-vec-len a))) a)",
        "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) (t 201))) (def bad ((y i64)) -> i64 (code 'delete))",
        "(type Method (or 'get 'post)) (def code ((m Method)) -> i64 (case m ((get) 200) (t 201))) (def bad ((y i64)) -> i64 (code (if (fx> y 0) 'get 'delete)))",
        "(type Ok 'ok) (def okid ((x Ok)) -> Ok x) (def bad () -> Ok (okid 'nope))",
        "(type M3 (or 'get 'post 'put)) (def badfn ((x M3)) -> i64 (ensures (>= result 3)) (if (eq x 'get) 3 (case x ((post) 2) ((put) 3))))",
        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def badop ((p (? Port))) -> i64 (ensures (>= result 2)) (if (null p) 2 p))",
        "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (def bador ((x i64)) -> (? Port) x)",
        "(def (badvec N M) ((a (vec i64 N)) (b (vec i64 M))) -> (vec i64 N) b)",
        "(def (badi32 N M) ((a (i32-vec N)) (b (i32-vec M))) -> (i32-vec N) b)",
        "(def (badu8 N M) ((a (u8-vec N)) (b (u8-vec M))) -> (u8-vec N) b)"
    ]
}

/// Prepares the Wave-T12 suite: the positive file, the fail-closed rejections, and the programs
/// whose deliberately false contracts the live kernel must refute.
// local
// !caps: !fs
fn xal_st_prep_t12(lean_bin: Val, tmp_dir: Val, use_pre: Val) -> Val {
    let negs = xal_st_t12_extract_negs();
    let all_rej = xal_st_all_rejected_p(negs);
    let rej_cnt = xal_proper_list_len(negs);
    let pres = xal_parse_lisp(xal_st_t12_pos_src());
    if all_rej.is_none() {
        vec![sym("done"), None, "T12 negative extraction case was not rejected"]
    } else if head(pres).is_none() {
        vec![sym("done"), None, tail(pres)]
    } else if lean_bin.is_none() {
        vec![sym("skip")]
    } else {
        let (ok, lean_code, dcnt, _lcnt) = xal_translate_program_opts(tail(pres), "T12TypesTest", use_pre);
        if ok.is_none() {
            vec![sym("done"), None, concat("T12 positive suite failed to extract: ", lean_code)]
        } else {
            let p = concat(tmp_dir, "/t12_types.lean");
            let thms = xal_st_count_occ(lean_code, "\ntheorem ", 0, 0);
            let has_model = if al_truthy(&(xal_str_contains_p(lean_code, "theorem code_spec"))) {
                if al_truthy(&(xal_str_contains_p(lean_code, "__xal_var_m = (AVal.sym \"delete\")"))) {
                    if al_truthy(&(xal_str_contains_p(lean_code, "__xal_var_m = (AVal.sym \"put\")"))) {
                        if al_truthy(&(xal_str_contains_p(lean_code, "theorem okid_spec"))) {
                            if al_truthy(&(xal_str_contains_p(lean_code, "theorem catchall_spec"))) {
                                if al_truthy(&(xal_str_contains_p(lean_code, "theorem pairkeys_spec"))) {
                                    if al_truthy(&(xal_str_contains_p(lean_code, "theorem clamp1_spec"))) {
                                        if al_truthy(&(xal_str_contains_p(lean_code, "theorem clamp2_spec"))) {
                                            if al_truthy(&(xal_str_contains_p(lean_code, "theorem privok_spec"))) {
                                                if al_truthy(&(xal_str_contains_p(lean_code, "theorem mkep_spec"))) {
                                                    if al_truthy(&(xal_str_contains_p(lean_code, "theorem epport_spec"))) {
                                                        if al_truthy(&(xal_str_contains_p(lean_code, "theorem epdown_spec"))) {
                                                            if al_truthy(&(xal_str_contains_p(lean_code, "theorem mkiv_spec"))) {
                                                                if al_truthy(&(xal_str_contains_p(lean_code, "theorem ivhi_spec"))) {
                                                                    if al_truthy(&(xal_str_contains_p(lean_code, "theorem setport_spec"))) {
                                                                        if al_truthy(&(xal_str_contains_p(lean_code, "theorem mkb_spec"))) {
                                                                            if al_truthy(&(xal_str_contains_p(lean_code, "theorem at2_spec"))) {
                                                                                if al_truthy(&(xal_str_contains_p(lean_code, "theorem pid1_spec"))) {
                                                                                    if al_truthy(&(xal_str_contains_p(lean_code, "theorem t12m_pid2_spec"))) {
                                                                                        if al_truthy(&(xal_str_contains_p(lean_code, "def mixal "))) {
                                                                                            if al_truthy(&(xal_str_contains_p(lean_code, "theorem code2_spec"))) {
                                                                                                if al_truthy(&(xal_str_contains_p(lean_code, "theorem mkboxed_spec"))) {
                                                                                                    if al_truthy(&(xal_str_contains_p(lean_code, "theorem copyv_spec"))) {
                                                                                                        if al_truthy(&(xal_str_contains_p(lean_code, "theorem u8at_spec"))) {
                                                                                                            if al_truthy(&(xal_str_contains_p(lean_code, "theorem fok_spec"))) {
                                                                                                                if al_truthy(&(xal_str_contains_p(lean_code, "theorem f32ok_spec"))) {
                                                                                                                    if al_truthy(&(xal_str_contains_p(lean_code, "theorem callsym_spec"))) {
                                                                                                                        if al_truthy(&(xal_str_contains_p(lean_code, "theorem calllit_spec"))) {
                                                                                                                            if al_truthy(&(xal_str_contains_p(lean_code, "theorem callbr_spec"))) {
                                                                                                                                if al_truthy(&(xal_str_contains_p(lean_code, "theorem main_spec"))) {
                                                                                                                                    if al_truthy(&(xal_str_contains_p(lean_code, "(okid_typed (AVal.sym \"ok\"))"))) {
                                                                                                                                        if al_truthy(&(xal_str_contains_p(lean_code, "(code_typed (AVal.sym \"post\"))"))) {
                                                                                                                                            xal_str_contains_p(lean_code, "def litv_typed")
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
            let no_false_key = (!(al_truthy(&(xal_str_contains_p(lean_code, "inductive Method")))));
            let no_sorry_src = (!(al_truthy(&(xal_str_contains_p(lean_code, "sorry")))));
            let nr = {
                write_file(p, lean_code);
                xal_st_prep_neg_batches(xal_st_t12_kernel_negs(), tmp_dir, "T12Neg", 0, None, None)
            };
            vec![
                sym("run"),
                cons(vec!["t12_types", p], head(nr)),
                vec![p, dcnt, rej_cnt, no_sorry_src, has_model, thms, tail(nr), no_false_key]
            ]
        }
    }
}

/// Checks the live Lean 4.36.0 results for the Wave-T12 suite: singleton symbol unions, polymorphic
/// length-indexed vectors and refinement invariants proved with 0 sorry and 0 warnings, every
/// fail-closed case rejected at extraction, and every false contract refuted by the kernel.
// local
// !caps: (!io !exec)
fn xal_st_finish_t12(lean_bin: Val, tmp_dir: Val, prep: Val, res_map: Val, use_pre: Val) -> Val {
    let tag = al_at(prep, 0);
    if al_eq(tag, sym("skip")) {
        xal_st_skip("t12-symunion-vlen-refine-lean4")
    } else if al_eq(tag, sym("done")) {
        xal_st_report("t12-symunion-vlen-refine-lean4", al_at(prep, 1), al_at(prep, 2))
    } else {
        let st = al_at(prep, 2);
        let p = al_at(st, 0);
        let dcnt = al_at(st, 1);
        let rej_cnt = al_at(st, 2);
        let no_sorry_src = al_at(st, 3);
        let has_model = al_at(st, 4);
        let thms = al_at(st, 5);
        let nkeys = al_at(st, 6);
        let no_false_key = al_at(st, 7);
        let ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t12_types", p, use_pre);
        let rc = nth(0, ex);
        let out = nth(1, ex);
        let err = nth(2, ex);
        let no_sorry_ax = xal_st_no_sorry_ax_p(out, err);
        let no_warn = xal_st_no_warn_p(out, err);
        let kern_ok = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, nkeys, use_pre);
        let pass = if (rc == 0) {
            if al_truthy(&(no_sorry_src)) {
                if al_truthy(&(no_sorry_ax)) {
                    if al_truthy(&(no_warn)) {
                        if al_truthy(&(has_model)) {
                            (if al_truthy(&(no_false_key)) { kern_ok } else { None })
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
        xal_st_report(
            "t12-symunion-vlen-refine-lean4",
            pass,
            if al_truthy(&(pass)) {
                concat("exit=0 sorry=0 warnings=0 theorems=", thms.to_string(), " defuns=", dcnt.to_string(), " rejected=", rej_cnt.to_string(), " kernel_refuted=", xal_proper_list_len(xal_st_t12_kernel_negs()).to_string())
            } else {
                concat("rc=", rc.to_string(), " warn_ok=", (if al_truthy(&(no_warn)) { "t" } else { "nil" }), " has_model=", (if al_truthy(&(has_model)) { "t" } else { "nil" }), " no_false_key=", (if al_truthy(&(no_false_key)) { "t" } else { "nil" }), " kernel_refuted=", (if al_truthy(&(kern_ok)) { "t" } else { "nil" }), " err=", err, " out=", out)
            }
        )
    }
}

