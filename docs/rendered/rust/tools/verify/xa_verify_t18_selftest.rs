// [Alien pure view (rust) | 7 fns, 0 structs | 1 effectful]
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

/// Shared Port and PrivPort refinement prelude.
// local
fn xan_st_t18_port() -> String {
    "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (type PrivPort (Port p (<= p 1023)))"
}

/// Wave-T18D container-element refinement positives (part 1: lists and vectors).
// local
fn xan_st_t18_good_lv() -> Val {
    let p = xan_st_t18_port();
    vec![
        concat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))"),
        concat(p, " (def second-port ((xs (list Port))) -> i64 (requires (>= (len xs) 2)) (ensures (>= result 1)) (car (cdr xs)))"),
        concat(p, " (def nth-port ((xs (list Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len xs))))", " (ensures (and (>= result 1) (<= result 65535))) (nth i xs))"),
        concat(p, " (def hd-or0 ((xs (list Port))) -> i64 (ensures (>= result 0)) (list-head-or xs 0))"),
        concat(p, " (def hd-orp ((xs (list Port))) -> Port (list-head-or xs 80))"),
        concat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (ensures (>= result 0)) (first-port (list 80 443)))"),
        concat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (let ((xs (list 80 443))) (first-port xs)))"),
        concat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (first-port (list)))"),
        concat(p, " (def mk-list () -> (list Port) (list 80 443))"),
        concat(p, " (def add-port ((xs (list Port)) (q Port)) -> (list Port) (cons q xs))"),
        concat(p, " (def add-lit ((xs (list Port))) -> (list Port) (let ((ys (cons 443 xs))) ys))"),
        concat(p, " (def v0 ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (>= result 1)) (vec-ref v 0))"),
        concat(p, " (def a0 ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (<= result 65535)) (at v 0))"),
        concat(p, " (def vg0 ((v (vec Port))) -> i64 (ensures (>= result 0)) (vec-get-or v 0 0))"),
        concat(p, " (def vgp ((v (vec Port))) -> Port (vec-get-or v 0 80))"),
        concat(p, " (def vs ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 443))"),
        concat(p, " (def vp ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (= result 443))", " (vec-ref (put v 0 443) 0))"),
        concat(p, " (def mk-vec () -> (vec Port) (vec 80 443))"),
        concat(p, " (def mk-vlit () -> (vec Port) #(80 443))"),
        concat(p, " (def mk-vmake () -> (vec Port) (vec-make 3 80))"),
        concat(p, " (def use-v ((v (vec Port))) -> i64 (vec-len v))", " (def ok () -> i64 (let ((v (vec 80 443))) (use-v v)))"),
        concat(p, " (def v2 ((v (vec Port 2))) -> i64 (ensures (>= result 1)) (vec-ref v 1))"),
        concat(p, " (def ok-vgo-wrap ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))", " (ensures (and (>= result 1) (<= result 65535))) (vec-get-or v -1 0))"),
        concat(p, " (def ok-pgo-wrap ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2))", " (ensures (and (>= result 1) (<= result 65535))) (pvec-get-or v -1 0))"),
        concat(p, " (def ok-vgo-wrap-rb ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))", " (ensures (= result 443)) (vec-get-or (vec-set v 1 443) -1 999))"),
        concat(p, " (def ok-vgo-oob-neg ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))", " (ensures (= result 999)) (vec-get-or v -3 999))")
    ]
}

/// Wave-T18D container-element refinement positives (part 2: pvecs, maps, subtyping, aliases and modules).
// local
fn xan_st_t18_good_pm() -> Val {
    let p = xan_st_t18_port();
    vec![
        concat(p, " (def pv0 ((v (pvec Port))) -> i64 (requires (> (pvec-len v) 0)) (ensures (>= result 1)) (pvec-ref v 0))"),
        concat(p, " (def pvg ((v (pvec Port))) -> i64 (ensures (>= result 0)) (pvec-get-or v 0 0))"),
        concat(p, " (def pvs ((v (pvec Port))) -> (pvec Port) (requires (> (pvec-len v) 0)) (pvec-set v 0 443))"),
        concat(p, " (def mk-pv () -> (pvec Port) (pvec-push (pvec-push (pvec-empty) 80) 443))"),
        concat(p, " (def use-pv ((v (pvec Port))) -> i64 (pvec-len v))", " (def ok () -> i64 (let ((v (pvec-push (pvec-empty) 80))) (use-pv v)))"),
        concat(p, " (def mg1 ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))"),
        concat(p, " (def mg2 ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (if (map-has m k) (map-get m k) 80))"),
        concat(p, " (def mg3 ((m (map str Port)) (k str)) -> i64 (ensures (>= result 0))", " (let ((v (get m k))) (if (null v) 0 v)))"),
        concat(p, " (def mgo ((m (map str Port)) (k str)) -> i64 (ensures (>= result 0)) (get-or m k 0))"),
        concat(p, " (def mgop ((m (map str Port)) (k str)) -> Port (map-get-or m k 80))"),
        concat(p, " (def mput ((m (map str Port)) (k str)) -> i64 (ensures (= result 443)) (get (put m k 443) k))"),
        concat(p, " (def mdel ((m (map str Port)) (k str)) -> (map str Port) (del m k))"),
        concat(p, " (def mk-map () -> (map str Port) (map \"http\" 80 \"https\" 443))"),
        concat(p, " (def use-m ((m (map sym Port))) -> i64 (ensures (>= result 0)) (get-or m ':http 0))", " (def ok () -> i64 (let ((m (map ':http 80 ':https 443))) (use-m m)))"),
        concat(p, " (def mk-empty () -> (map str Port) (make-map))"),
        concat(p, " (def f ((xs (list Port))) -> i64 (len xs)) (def g ((xs (list PrivPort))) -> i64 (f xs))"),
        concat(p, " (def g ((xs (vec PrivPort))) -> (vec Port) xs)"),
        concat(p, " (def g ((m (map str PrivPort))) -> (map str Port) m)"),
        concat(p, " (def count-raw ((xs (list i64))) -> i64 (len xs)) (def g ((xs (list Port))) -> i64 (count-raw xs))"),
        concat(p, " (type P2 Port) (def g ((xs (list P2))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))"),
        "(type NES (str s (> (len s) 0))) (def f ((xs (vec NES))) -> i64 (requires (> (vec-len xs) 0)) (ensures (> result 0)) (len (vec-ref xs 0)))",
        "(module mp (export P hd) (type P (i64 p (>= p 1))) (def hd ((xs (list P))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))))"
    ]
}

/// Wave-T18D open-record (&open) and refined-record positives.
// local
fn xan_st_t18_good_open_rec() -> Val {
    let p = xan_st_t18_port();
    let ocfg = "(type OpenCfg (record (:host str) (:port i64) (:timeout :opt i64) &open))";
    vec![
        concat(ocfg, " (def g ((r OpenCfg)) -> i64 (get r ':port))"),
        concat(ocfg, " (def go ((r OpenCfg)) -> i64 (get-or r ':timeout 5000))"),
        concat(ocfg, " (def h ((r OpenCfg)) -> bool (has r ':host))"),
        concat(ocfg, " (def ho ((r OpenCfg)) -> bool (has r ':timeout))"),
        concat(ocfg, " (def p ((r OpenCfg)) -> OpenCfg (put r ':port 443))"),
        concat(ocfg, " (def po ((r OpenCfg)) -> OpenCfg (put r ':timeout 1000))"),
        concat(ocfg, " (def d ((r OpenCfg)) -> OpenCfg (del r ':timeout))"),
        concat(p, " (type ORef (record (:host str) (:port Port) &open))", " (def gp ((r ORef)) -> i64 (ensures (>= result 1)) (get r ':port))", " (def sp ((r ORef)) -> ORef (put r ':port 443))", " (def ok1 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 80)))", " (def ok2 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 80 ':extra 99)))"),
        concat(p, " (type OOpt (record (:host str) (:port :opt Port) &open))", " (def gp ((r OOpt)) -> i64 (ensures (>= result 1)) (get-or r ':port 80))", " (def ok1 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\")))", " (def ok2 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 443)))"),
        concat(p, " (type P2 Port) (type OP2 (record (:port P2) &open))", " (def gp ((r OP2)) -> i64 (ensures (>= result 1)) (get r ':port))"),
        concat(p, " (type Full (record (:host str) (:port Port) (:extra i64)))", " (type Narrow (record (:host str) (:port Port) &open))", " (def gp ((r Narrow)) -> i64 (ensures (>= result 1)) (get r ':port))", " (def call-it ((c Full)) -> i64 (ensures (>= result 1)) (gp c))"),
        concat("(type Wide (record (:a i64) (:b str) &open)) (type Slim (record (:a i64) &open))", " (def proj ((w Wide)) -> Slim w)"),
        "(type In (record (:z i64))) (type Out (record (:i In) &open)) (def f ((o Out)) -> i64 (get (get o ':i) ':z))",
        "(type EmptyOpen (record &open)) (def id-open ((r EmptyOpen)) -> EmptyOpen r) (def mk () -> EmptyOpen (map ':x 1))",
        "(def mk-nested-vec () -> (vec (vec i64)) (vec-make 2 (vec 1 2)))",
        "(def mk-nested-empty () -> (vec (vec i64)) (vec-make 2 (vec)))",
        "(def mk-exint-let ((x int)) -> (vec int) (let ((w (vec-make 2 x))) w))",
        "(def mk-exint-big () -> (vec int) (vec-make 2 (* 1000000000000 1000000000000)))"
    ]
}

/// Wave-T18D container-element refinement negatives: `(source . expected-error-substring)`.
// local
fn xan_st_t18_bad_containers() -> Val {
    let p = xan_st_t18_port();
    let fp = "(def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))";
    vec![
        cons(concat(p, " ", fp, " (def bad () -> i64 (first-port (list 1 0 3)))"), "could not prove"),
        cons(
            concat(p, " ", fp, " (def bad () -> i64 (let ((xs (list 1 0 3))) (first-port xs)))"),
            "could not prove"
        ),
        cons(
            concat(p, " ", fp, " (def bad ((xs (list i64))) -> i64 (first-port xs))"),
            "Cannot discharge element refinement"
        ),
        cons(
            concat(p, " (def uv ((v (vec Port))) -> i64 (vec-len v)) (def bad ((v (vec i64))) -> i64 (uv v))"),
            "Cannot discharge element refinement"
        ),
        cons(
            concat(p, " (def up ((v (pvec Port))) -> i64 (pvec-len v)) (def bad ((v (pvec i64))) -> i64 (up v))"),
            "Cannot discharge element refinement"
        ),
        cons(
            concat(p, " (def um ((m (map str Port))) -> i64 (get-or m \"a\" 0)) (def bad ((m (map str i64))) -> i64 (um m))"),
            "Cannot discharge element refinement"
        ),
        cons(concat(p, " (def bad ((x i64)) -> (list Port) (list x))"), "could not prove"),
        cons(concat(p, " (def bad ((xs (list Port))) -> (list Port) (cons 0 xs))"), "could not prove"),
        cons(
            concat(p, " (def bad ((xs (list Port))) -> (list Port) (let ((ys (cons 0 xs))) ys))"),
            "could not prove"
        ),
        cons(
            concat(p, " (def bad ((xs (list i64))) -> (list Port) (cons 80 xs))"),
            "Cannot discharge element refinement"
        ),
        cons(concat(p, " (def bad ((x i64)) -> (vec Port) (vec-make 2 x))"), "could not prove"),
        cons("(def bad () -> (vec i64) (vec-make 2 \"bad\"))", "vec-make element type mismatch"),
        cons("(def bad ((x int)) -> (vec i64) (vec-make 2 x))", "vec-make element type mismatch"),
        cons("(def bad ((x int)) -> (vec i64) (let ((w (vec-make 2 x))) w))", "Return type mismatch"),
        cons("(def bad () -> (vec i64) (vec-make 2 (* 1000000000000 1000000000000)))", "vec-make i64 fix61"),
        cons(
            "(def bad () -> (vec i64) (let ((w (vec-make 2 (* 1000000000000 1000000000000)))) w))",
            "vec-make i64 fix61"
        ),
        cons(
            "(def bad () -> (vec i64) (let* ((w (vec-make 2 (* 1000000000000 1000000000000)))) w))",
            "vec-make i64 fix61"
        ),
        cons(concat(p, " (def bad () -> (vec Port) #(80 0))"), "could not prove"),
        cons(
            concat(p, " (def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 0))"),
            "could not prove"
        ),
        cons(
            concat(p, " (def bad ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (vec-ref (put v 0 0) 0))"),
            "could not prove"
        ),
        cons(
            concat(p, " (def bad ((v (pvec Port))) -> (pvec Port) (requires (> (pvec-len v) 0)) (pvec-set v 0 0))"),
            "could not prove"
        ),
        cons(concat(p, " (def bad ((v (pvec Port))) -> (pvec Port) (pvec-push v 0))"), "could not prove"),
        cons(
            concat(p, " (def bad ((m (map str Port))) -> (map str Port) (put m \"k\" 0))"),
            "could not prove"
        ),
        cons(concat(p, " (def bad () -> (map str Port) (map \"ok\" 80 \"bad\" 0))"), "could not prove"),
        cons(
            concat(p, " (def bad ((xs (list Port))) -> i64 (ensures (>= result 1)) (car xs))"),
            "non-empty list"
        ),
        cons(concat(p, " (def bad ((xs (list Port))) -> i64 (nth 0 xs))"), "index < len"),
        cons(concat(p, " (def bad ((v (vec Port))) -> i64 (at v 0))"), "index < len"),
        cons(
            concat(p, " (def bad ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get m k))"),
            "Return type mismatch"
        ),
        cons(
            concat(p, " (def bad ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get-or m k 0))"),
            "could not prove ensures"
        ),
        cons(
            concat(p, " (def bad ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-get-or v 0 0))"),
            "could not prove ensures"
        ),
        cons(
            concat(p, " (def bad ((xs (list Port))) -> i64 (ensures (>= result 1)) (list-head-or xs 0))"),
            "could not prove ensures"
        ),
        cons(
            concat(p, " (def bad-vgo ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (ensures (= result 999)) (vec-get-or v -1 999))"),
            "could not prove ensures"
        ),
        cons(
            concat(p, " (def bad-pgo ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2)) (ensures (= result 999)) (pvec-get-or v -1 999))"),
            "could not prove ensures"
        ),
        cons(
            concat(p, " (def bad-vgo2 ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (ensures (= result 999)) (vec-get-or v -2 999))"),
            "could not prove ensures"
        ),
        cons(
            concat(p, " (def bad-vr ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (vec-ref v -1))"),
            "index >= 0"
        ),
        cons(
            concat(p, " (def bad-at ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (at v -1))"),
            "index >= 0"
        ),
        cons(
            concat(p, " (def bad-pr ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2)) (pvec-ref v -1))"),
            "index >= 0"
        ),
        cons(
            concat(p, " (def bad-nth ((xs (list Port))) -> i64 (requires (= (len xs) 2)) (nth -1 xs))"),
            "index >= 0"
        ),
        cons(concat(p, " (def bad ((xs (list Port))) -> (list PrivPort) xs)"), "could not prove"),
        cons(
            "(type Taut (i64 x (= x x))) (def u ((xs (list Taut))) -> i64 1) (def bad ((v (vec i64))) -> i64 (requires (> (vec-len v) 0)) (let ((xs (list (vec-ref v 0)))) (u xs)))",
            "Unvalidated value"
        ),
        cons(
            concat(p, " ", fp, " (def bad ((xs (list i64))) -> i64 !io (first-port xs))"),
            "cannot be discharged in a non-pure body"
        ),
        cons(
            concat(p, " (def bad ((m (map Port i64))) -> i64 1)"),
            "where nothing discharges its predicate"
        ),
        cons(
            concat(p, " (def bad ((xs (vec (list Port)))) -> i64 1)"),
            "where nothing discharges its predicate"
        ),
        cons(
            concat(p, " (def bad ((xs (? (list Port)))) -> i64 1)"),
            "where nothing discharges its predicate"
        ),
        cons(
            concat(p, " (def bad ((tp (tuple Port i64))) -> i64 1)"),
            "where nothing discharges its predicate"
        )
    ]
}

/// Wave-T18D open-record (&open) and refined-record negatives: `(source . expected-error-substring)`.
// local
fn xan_st_t18_bad_open_rec() -> Val {
    let p = xan_st_t18_port();
    vec![
        cons(
            "(type O (record (:host str) &open)) (def bad ((r O)) -> bool (ensures (not result)) (has r ':extra))",
            "undeclared key :extra of an open record"
        ),
        cons(
            "(type O (record (:host str) &open)) (def bad ((r O)) -> any (get r ':extra))",
            "undeclared key :extra of an open record"
        ),
        cons(
            "(type O (record (:host str) &open)) (def bad ((r O)) -> i64 (get-or r ':extra 0))",
            "undeclared key :extra of an open record"
        ),
        cons(
            "(type O (record (:host str) &open)) (def bad ((r O)) -> O (put r ':extra 1))",
            "record has no key :extra"
        ),
        cons(
            "(type O (record (:host str) &open)) (def bad ((r O)) -> i64 (ensures (= result 1)) (len r))",
            "len of an open record"
        ),
        cons(
            "(type O (record (:host str) &open)) (def bad ((r O)) -> any (map-keys r))",
            "map-keys of a record"
        ),
        cons(
            "(type O (record (:host str) &open)) (def bad ((r O)) -> any (map-vals r))",
            "map-vals of a record"
        ),
        cons(
            "(type O (record (:host str) &open)) (def bad ((r O) (k sym)) -> any (get r k))",
            "dynamic key"
        ),
        cons(
            concat(p, " (type Cfg (record (:host str) (:port Port)))", " (def use-cfg ((c Cfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"),
            "could not prove requires of use-cfg"
        ),
        cons(
            concat(p, " (type OCfg (record (:host str) (:port Port) &open))", " (def use-cfg ((c OCfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"),
            "could not prove requires of use-cfg"
        ),
        cons(
            concat(p, " (type OCfg (record (:host str) (:port Port) &open))", " (def use-cfg ((c OCfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0 ':extra 1)))"),
            "could not prove requires of use-cfg"
        ),
        cons(
            concat(p, " (type OOpt (record (:host str) (:port :opt Port) &open))", " (def use-opt ((c OOpt)) -> i64 (get-or c ':port 80)) (def bad () -> i64 (use-opt (map ':host \"h\" ':port 0)))"),
            "could not prove requires of use-opt"
        ),
        cons(
            concat(p, " (type P2 Port) (type OP2 (record (:port P2) &open))", " (def use-p2 ((c OP2)) -> i64 (get c ':port)) (def bad () -> i64 (use-p2 (map ':port 0)))"),
            "could not prove requires of use-p2"
        ),
        cons(
            concat(p, " (type OCfg (record (:host str) (:port Port) &open)) (def bad ((r OCfg)) -> OCfg (put r ':port 0))"),
            "could not prove ensures"
        ),
        cons(
            "(type O (record (:host str) &open)) (type C (record (:host str))) (def bad ((r O)) -> C r)",
            "record value returned"
        ),
        cons(
            "(type O1 (record (:host str) &open)) (type O2 (record (:host str) (:timeout :opt i64) &open)) (def bad ((r O1)) -> O2 r)",
            "open record may hold key :timeout at another type"
        ),
        cons(
            concat(p, " (type In (record (:port Port) &open)) (type Out (record (:in In) &open)) (def bad ((o Out)) -> i64 1)"),
            "record with refined fields nested in record field :in"
        ),
        cons(
            "(type O (record (:host str) &open)) (def f ((r O)) -> str (get r ':host)) (def bad () -> str (f (map ':host \"h\" ':x (/ 1 0))))",
            "divisor != 0"
        )
    ]
}

/// Wave-T18D suite: container-element refinements and open records (&open), positives + negatives + counted certs.
// !caps: (!io !try)
pub fn xan_st_t18_container_ref_open_rec() -> Val {
    let good = xan_append_fast(
        xan_st_t18_good_lv(),
        xan_append_fast(xan_st_t18_good_pm(), xan_st_t18_good_open_rec())
    );
    let bad = xan_append_fast(xan_st_t18_bad_containers(), xan_st_t18_bad_open_rec());
    let gr = xan_st_t15_all_good(good, 0);
    let br = xan_st_t15_all_bad(bad, 0);
    let cnt1 = xan_verify_source(concat(xan_st_t18_port(), " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (first-port (list 80 443)))"));
    let cnt2 = xan_verify_source(concat(xan_st_t18_port(), " (type OCfg (record (:host str) (:port Port) &open))", " (def gp ((r OCfg)) -> i64 (ensures (>= result 1)) (get r ':port))", " (def ok () -> i64 (gp (map ':host \"h\" ':port 80 ':extra 1)))"));
    let ok = if al_truthy(&(head(gr))) {
        if al_truthy(&(head(br))) {
            (if al_truthy(&(head(cnt1))) { head(cnt2) } else { None })
        } else {
            None
        }
    } else {
        None
    };
    xan_st_report(
        "t18-container-ref-open-rec",
        ok,
        (if (!al_truthy(&(head(gr)))) { concat("positive suite failed: ", tail(gr).to_string()) } else { (if (!al_truthy(&(head(br)))) { concat("negative suite failed: ", tail(br).to_string()) } else { (if (!al_truthy(&(head(cnt1)))) { concat("counted container-ref positive failed: ", tail(cnt1).to_string()) } else { (if (!al_truthy(&(head(cnt2)))) { concat("counted open-record positive failed: ", tail(cnt2).to_string()) } else { concat("positive=", tail(gr).to_string(), " rejected=", tail(br).to_string(), "/", tail(br).to_string(), " container_vcs=", (al_at(tail(cnt1), 3)).to_string(), " container_kernel_certs=", (al_at(tail(cnt1), 4)).to_string(), " open_rec_vcs=", (al_at(tail(cnt2), 3)).to_string(), " open_rec_kernel_certs=", (al_at(tail(cnt2), 4)).to_string()) }) }) }) })
    )
}

