% [Alien pure view (erlang) | 7 fns, 0 structs | 1 effectful]
-module(alien_mod).
-export([xan_st_t18_container_ref_open_rec/0]).

%% Shared Port and PrivPort refinement prelude.
% local
% -spec xan_st_t18_port() -> string().
xan_st_t18_port() ->
    "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (type PrivPort (Port p (<= p 1023)))".

%% Wave-T18D container-element refinement positives (part 1: lists and vectors).
% local
xan_st_t18_good_lv() ->
    P = xan_st_t18_port(),
    [
        (P ++ " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))"),
        (P ++ " (def second-port ((xs (list Port))) -> i64 (requires (>= (len xs) 2)) (ensures (>= result 1)) (car (cdr xs)))"),
        (P ++ " (def nth-port ((xs (list Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len xs))))" ++ " (ensures (and (>= result 1) (<= result 65535))) (nth i xs))"),
        (P ++ " (def hd-or0 ((xs (list Port))) -> i64 (ensures (>= result 0)) (list-head-or xs 0))"),
        (P ++ " (def hd-orp ((xs (list Port))) -> Port (list-head-or xs 80))"),
        (P ++ " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))" ++ " (def ok () -> i64 (ensures (>= result 0)) (first-port (list 80 443)))"),
        (P ++ " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))" ++ " (def ok () -> i64 (let ((xs (list 80 443))) (first-port xs)))"),
        (P ++ " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))" ++ " (def ok () -> i64 (first-port (list)))"),
        (P ++ " (def mk-list () -> (list Port) (list 80 443))"),
        (P ++ " (def add-port ((xs (list Port)) (q Port)) -> (list Port) (cons q xs))"),
        (P ++ " (def add-lit ((xs (list Port))) -> (list Port) (let ((ys (cons 443 xs))) ys))"),
        (P ++ " (def v0 ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (>= result 1)) (vec-ref v 0))"),
        (P ++ " (def a0 ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (<= result 65535)) (at v 0))"),
        (P ++ " (def vg0 ((v (vec Port))) -> i64 (ensures (>= result 0)) (vec-get-or v 0 0))"),
        (P ++ " (def vgp ((v (vec Port))) -> Port (vec-get-or v 0 80))"),
        (P ++ " (def vs ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 443))"),
        (P ++ " (def vp ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (= result 443))" ++ " (vec-ref (put v 0 443) 0))"),
        (P ++ " (def mk-vec () -> (vec Port) (vec 80 443))"),
        (P ++ " (def mk-vlit () -> (vec Port) #(80 443))"),
        (P ++ " (def mk-vmake () -> (vec Port) (vec-make 3 80))"),
        (P ++ " (def use-v ((v (vec Port))) -> i64 (vec-len v))" ++ " (def ok () -> i64 (let ((v (vec 80 443))) (use-v v)))"),
        (P ++ " (def v2 ((v (vec Port 2))) -> i64 (ensures (>= result 1)) (vec-ref v 1))"),
        (P ++ " (def ok-vgo-wrap ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))" ++ " (ensures (and (>= result 1) (<= result 65535))) (vec-get-or v -1 0))"),
        (P ++ " (def ok-pgo-wrap ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2))" ++ " (ensures (and (>= result 1) (<= result 65535))) (pvec-get-or v -1 0))"),
        (P ++ " (def ok-vgo-wrap-rb ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))" ++ " (ensures (= result 443)) (vec-get-or (vec-set v 1 443) -1 999))"),
        (P ++ " (def ok-vgo-oob-neg ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))" ++ " (ensures (= result 999)) (vec-get-or v -3 999))")
    ].

%% Wave-T18D container-element refinement positives (part 2: pvecs, maps, subtyping, aliases and modules).
% local
xan_st_t18_good_pm() ->
    P = xan_st_t18_port(),
    [
        (P ++ " (def pv0 ((v (pvec Port))) -> i64 (requires (> (pvec-len v) 0)) (ensures (>= result 1)) (pvec-ref v 0))"),
        (P ++ " (def pvg ((v (pvec Port))) -> i64 (ensures (>= result 0)) (pvec-get-or v 0 0))"),
        (P ++ " (def pvs ((v (pvec Port))) -> (pvec Port) (requires (> (pvec-len v) 0)) (pvec-set v 0 443))"),
        (P ++ " (def mk-pv () -> (pvec Port) (pvec-push (pvec-push (pvec-empty) 80) 443))"),
        (P ++ " (def use-pv ((v (pvec Port))) -> i64 (pvec-len v))" ++ " (def ok () -> i64 (let ((v (pvec-push (pvec-empty) 80))) (use-pv v)))"),
        (P ++ " (def mg1 ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))"),
        (P ++ " (def mg2 ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (if (map-has m k) (map-get m k) 80))"),
        (P ++ " (def mg3 ((m (map str Port)) (k str)) -> i64 (ensures (>= result 0))" ++ " (let ((v (get m k))) (if (null v) 0 v)))"),
        (P ++ " (def mgo ((m (map str Port)) (k str)) -> i64 (ensures (>= result 0)) (get-or m k 0))"),
        (P ++ " (def mgop ((m (map str Port)) (k str)) -> Port (map-get-or m k 80))"),
        (P ++ " (def mput ((m (map str Port)) (k str)) -> i64 (ensures (= result 443)) (get (put m k 443) k))"),
        (P ++ " (def mdel ((m (map str Port)) (k str)) -> (map str Port) (del m k))"),
        (P ++ " (def mk-map () -> (map str Port) (map \"http\" 80 \"https\" 443))"),
        (P ++ " (def use-m ((m (map sym Port))) -> i64 (ensures (>= result 0)) (get-or m ':http 0))" ++ " (def ok () -> i64 (let ((m (map ':http 80 ':https 443))) (use-m m)))"),
        (P ++ " (def mk-empty () -> (map str Port) (make-map))"),
        (P ++ " (def f ((xs (list Port))) -> i64 (len xs)) (def g ((xs (list PrivPort))) -> i64 (f xs))"),
        (P ++ " (def g ((xs (vec PrivPort))) -> (vec Port) xs)"),
        (P ++ " (def g ((m (map str PrivPort))) -> (map str Port) m)"),
        (P ++ " (def count-raw ((xs (list i64))) -> i64 (len xs)) (def g ((xs (list Port))) -> i64 (count-raw xs))"),
        (P ++ " (type P2 Port) (def g ((xs (list P2))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))"),
        "(type NES (str s (> (len s) 0))) (def f ((xs (vec NES))) -> i64 (requires (> (vec-len xs) 0)) (ensures (> result 0)) (len (vec-ref xs 0)))",
        "(module mp (export P hd) (type P (i64 p (>= p 1))) (def hd ((xs (list P))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))))"
    ].

%% Wave-T18D open-record (&open) and refined-record positives.
% local
xan_st_t18_good_open_rec() ->
    P = xan_st_t18_port(),
    Ocfg = "(type OpenCfg (record (:host str) (:port i64) (:timeout :opt i64) &open))",
    [
        (Ocfg ++ " (def g ((r OpenCfg)) -> i64 (get r ':port))"),
        (Ocfg ++ " (def go ((r OpenCfg)) -> i64 (get-or r ':timeout 5000))"),
        (Ocfg ++ " (def h ((r OpenCfg)) -> bool (has r ':host))"),
        (Ocfg ++ " (def ho ((r OpenCfg)) -> bool (has r ':timeout))"),
        (Ocfg ++ " (def p ((r OpenCfg)) -> OpenCfg (put r ':port 443))"),
        (Ocfg ++ " (def po ((r OpenCfg)) -> OpenCfg (put r ':timeout 1000))"),
        (Ocfg ++ " (def d ((r OpenCfg)) -> OpenCfg (del r ':timeout))"),
        (P ++ " (type ORef (record (:host str) (:port Port) &open))" ++ " (def gp ((r ORef)) -> i64 (ensures (>= result 1)) (get r ':port))" ++ " (def sp ((r ORef)) -> ORef (put r ':port 443))" ++ " (def ok1 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 80)))" ++ " (def ok2 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 80 ':extra 99)))"),
        (P ++ " (type OOpt (record (:host str) (:port :opt Port) &open))" ++ " (def gp ((r OOpt)) -> i64 (ensures (>= result 1)) (get-or r ':port 80))" ++ " (def ok1 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\")))" ++ " (def ok2 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 443)))"),
        (P ++ " (type P2 Port) (type OP2 (record (:port P2) &open))" ++ " (def gp ((r OP2)) -> i64 (ensures (>= result 1)) (get r ':port))"),
        (P ++ " (type Full (record (:host str) (:port Port) (:extra i64)))" ++ " (type Narrow (record (:host str) (:port Port) &open))" ++ " (def gp ((r Narrow)) -> i64 (ensures (>= result 1)) (get r ':port))" ++ " (def call-it ((c Full)) -> i64 (ensures (>= result 1)) (gp c))"),
        ("(type Wide (record (:a i64) (:b str) &open)) (type Slim (record (:a i64) &open))" ++ " (def proj ((w Wide)) -> Slim w)"),
        "(type In (record (:z i64))) (type Out (record (:i In) &open)) (def f ((o Out)) -> i64 (get (get o ':i) ':z))",
        "(type EmptyOpen (record &open)) (def id-open ((r EmptyOpen)) -> EmptyOpen r) (def mk () -> EmptyOpen (map ':x 1))",
        "(def mk-nested-vec () -> (vec (vec i64)) (vec-make 2 (vec 1 2)))",
        "(def mk-nested-empty () -> (vec (vec i64)) (vec-make 2 (vec)))",
        "(def mk-exint-let ((x int)) -> (vec int) (let ((w (vec-make 2 x))) w))",
        "(def mk-exint-big () -> (vec int) (vec-make 2 (* 1000000000000 1000000000000)))"
    ].

%% Wave-T18D container-element refinement negatives: `(source . expected-error-substring)`.
% local
xan_st_t18_bad_containers() ->
    P = xan_st_t18_port(),
    Fp = "(def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))",
    [
        al_cons((P ++ " " ++ Fp ++ " (def bad () -> i64 (first-port (list 1 0 3)))"), "could not prove"),
        al_cons((P ++ " " ++ Fp ++ " (def bad () -> i64 (let ((xs (list 1 0 3))) (first-port xs)))"), "could not prove"),
        al_cons((P ++ " " ++ Fp ++ " (def bad ((xs (list i64))) -> i64 (first-port xs))"), "Cannot discharge element refinement"),
        al_cons((P ++ " (def uv ((v (vec Port))) -> i64 (vec-len v)) (def bad ((v (vec i64))) -> i64 (uv v))"), "Cannot discharge element refinement"),
        al_cons((P ++ " (def up ((v (pvec Port))) -> i64 (pvec-len v)) (def bad ((v (pvec i64))) -> i64 (up v))"), "Cannot discharge element refinement"),
        al_cons((P ++ " (def um ((m (map str Port))) -> i64 (get-or m \"a\" 0)) (def bad ((m (map str i64))) -> i64 (um m))"), "Cannot discharge element refinement"),
        al_cons((P ++ " (def bad ((x i64)) -> (list Port) (list x))"), "could not prove"),
        al_cons((P ++ " (def bad ((xs (list Port))) -> (list Port) (cons 0 xs))"), "could not prove"),
        al_cons((P ++ " (def bad ((xs (list Port))) -> (list Port) (let ((ys (cons 0 xs))) ys))"), "could not prove"),
        al_cons((P ++ " (def bad ((xs (list i64))) -> (list Port) (cons 80 xs))"), "Cannot discharge element refinement"),
        al_cons((P ++ " (def bad ((x i64)) -> (vec Port) (vec-make 2 x))"), "could not prove"),
        al_cons("(def bad () -> (vec i64) (vec-make 2 \"bad\"))", "vec-make element type mismatch"),
        al_cons("(def bad ((x int)) -> (vec i64) (vec-make 2 x))", "vec-make element type mismatch"),
        al_cons("(def bad ((x int)) -> (vec i64) (let ((w (vec-make 2 x))) w))", "Return type mismatch"),
        al_cons("(def bad () -> (vec i64) (vec-make 2 (* 1000000000000 1000000000000)))", "vec-make i64 fix61"),
        al_cons("(def bad () -> (vec i64) (let ((w (vec-make 2 (* 1000000000000 1000000000000)))) w))", "vec-make i64 fix61"),
        al_cons("(def bad () -> (vec i64) (let* ((w (vec-make 2 (* 1000000000000 1000000000000)))) w))", "vec-make i64 fix61"),
        al_cons((P ++ " (def bad () -> (vec Port) #(80 0))"), "could not prove"),
        al_cons((P ++ " (def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 0))"), "could not prove"),
        al_cons((P ++ " (def bad ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (vec-ref (put v 0 0) 0))"), "could not prove"),
        al_cons((P ++ " (def bad ((v (pvec Port))) -> (pvec Port) (requires (> (pvec-len v) 0)) (pvec-set v 0 0))"), "could not prove"),
        al_cons((P ++ " (def bad ((v (pvec Port))) -> (pvec Port) (pvec-push v 0))"), "could not prove"),
        al_cons((P ++ " (def bad ((m (map str Port))) -> (map str Port) (put m \"k\" 0))"), "could not prove"),
        al_cons((P ++ " (def bad () -> (map str Port) (map \"ok\" 80 \"bad\" 0))"), "could not prove"),
        al_cons((P ++ " (def bad ((xs (list Port))) -> i64 (ensures (>= result 1)) (car xs))"), "non-empty list"),
        al_cons((P ++ " (def bad ((xs (list Port))) -> i64 (nth 0 xs))"), "index < len"),
        al_cons((P ++ " (def bad ((v (vec Port))) -> i64 (at v 0))"), "index < len"),
        al_cons((P ++ " (def bad ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get m k))"), "Return type mismatch"),
        al_cons((P ++ " (def bad ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get-or m k 0))"), "could not prove ensures"),
        al_cons((P ++ " (def bad ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-get-or v 0 0))"), "could not prove ensures"),
        al_cons((P ++ " (def bad ((xs (list Port))) -> i64 (ensures (>= result 1)) (list-head-or xs 0))"), "could not prove ensures"),
        al_cons((P ++ " (def bad-vgo ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (ensures (= result 999)) (vec-get-or v -1 999))"), "could not prove ensures"),
        al_cons((P ++ " (def bad-pgo ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2)) (ensures (= result 999)) (pvec-get-or v -1 999))"), "could not prove ensures"),
        al_cons((P ++ " (def bad-vgo2 ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (ensures (= result 999)) (vec-get-or v -2 999))"), "could not prove ensures"),
        al_cons((P ++ " (def bad-vr ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (vec-ref v -1))"), "index >= 0"),
        al_cons((P ++ " (def bad-at ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (at v -1))"), "index >= 0"),
        al_cons((P ++ " (def bad-pr ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2)) (pvec-ref v -1))"), "index >= 0"),
        al_cons((P ++ " (def bad-nth ((xs (list Port))) -> i64 (requires (= (len xs) 2)) (nth -1 xs))"), "index >= 0"),
        al_cons((P ++ " (def bad ((xs (list Port))) -> (list PrivPort) xs)"), "could not prove"),
        al_cons("(type Taut (i64 x (= x x))) (def u ((xs (list Taut))) -> i64 1) (def bad ((v (vec i64))) -> i64 (requires (> (vec-len v) 0)) (let ((xs (list (vec-ref v 0)))) (u xs)))", "Unvalidated value"),
        al_cons((P ++ " " ++ Fp ++ " (def bad ((xs (list i64))) -> i64 !io (first-port xs))"), "cannot be discharged in a non-pure body"),
        al_cons((P ++ " (def bad ((m (map Port i64))) -> i64 1)"), "where nothing discharges its predicate"),
        al_cons((P ++ " (def bad ((xs (vec (list Port)))) -> i64 1)"), "where nothing discharges its predicate"),
        al_cons((P ++ " (def bad ((xs (? (list Port)))) -> i64 1)"), "where nothing discharges its predicate"),
        al_cons((P ++ " (def bad ((tp (tuple Port i64))) -> i64 1)"), "where nothing discharges its predicate")
    ].

%% Wave-T18D open-record (&open) and refined-record negatives: `(source . expected-error-substring)`.
% local
xan_st_t18_bad_open_rec() ->
    P = xan_st_t18_port(),
    [
        al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> bool (ensures (not result)) (has r ':extra))", "undeclared key :extra of an open record"),
        al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> any (get r ':extra))", "undeclared key :extra of an open record"),
        al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> i64 (get-or r ':extra 0))", "undeclared key :extra of an open record"),
        al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> O (put r ':extra 1))", "record has no key :extra"),
        al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> i64 (ensures (= result 1)) (len r))", "len of an open record"),
        al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> any (map-keys r))", "map-keys of a record"),
        al_cons("(type O (record (:host str) &open)) (def bad ((r O)) -> any (map-vals r))", "map-vals of a record"),
        al_cons("(type O (record (:host str) &open)) (def bad ((r O) (k sym)) -> any (get r k))", "dynamic key"),
        al_cons((P ++ " (type Cfg (record (:host str) (:port Port)))" ++ " (def use-cfg ((c Cfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"), "could not prove requires of use-cfg"),
        al_cons((P ++ " (type OCfg (record (:host str) (:port Port) &open))" ++ " (def use-cfg ((c OCfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"), "could not prove requires of use-cfg"),
        al_cons((P ++ " (type OCfg (record (:host str) (:port Port) &open))" ++ " (def use-cfg ((c OCfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0 ':extra 1)))"), "could not prove requires of use-cfg"),
        al_cons((P ++ " (type OOpt (record (:host str) (:port :opt Port) &open))" ++ " (def use-opt ((c OOpt)) -> i64 (get-or c ':port 80)) (def bad () -> i64 (use-opt (map ':host \"h\" ':port 0)))"), "could not prove requires of use-opt"),
        al_cons((P ++ " (type P2 Port) (type OP2 (record (:port P2) &open))" ++ " (def use-p2 ((c OP2)) -> i64 (get c ':port)) (def bad () -> i64 (use-p2 (map ':port 0)))"), "could not prove requires of use-p2"),
        al_cons((P ++ " (type OCfg (record (:host str) (:port Port) &open)) (def bad ((r OCfg)) -> OCfg (put r ':port 0))"), "could not prove ensures"),
        al_cons("(type O (record (:host str) &open)) (type C (record (:host str))) (def bad ((r O)) -> C r)", "record value returned"),
        al_cons("(type O1 (record (:host str) &open)) (type O2 (record (:host str) (:timeout :opt i64) &open)) (def bad ((r O1)) -> O2 r)", "open record may hold key :timeout at another type"),
        al_cons((P ++ " (type In (record (:port Port) &open)) (type Out (record (:in In) &open)) (def bad ((o Out)) -> i64 1)"), "record with refined fields nested in record field :in"),
        al_cons("(type O (record (:host str) &open)) (def f ((r O)) -> str (get r ':host)) (def bad () -> str (f (map ':host \"h\" ':x (/ 1 0))))", "divisor != 0")
    ].

%% Wave-T18D suite: container-element refinements and open records (&open), positives + negatives + counted certs.
% !caps: (!io !try)
xan_st_t18_container_ref_open_rec() ->
    Good = xan_append_fast(
        xan_st_t18_good_lv(),
        xan_append_fast(xan_st_t18_good_pm(), xan_st_t18_good_open_rec())
    ),
    Bad = xan_append_fast(xan_st_t18_bad_containers(), xan_st_t18_bad_open_rec()),
    Gr = xan_st_t15_all_good(Good, 0),
    Br = xan_st_t15_all_bad(Bad, 0),
    Cnt1 = xan_verify_source((xan_st_t18_port() ++ " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))" ++ " (def ok () -> i64 (first-port (list 80 443)))")),
    Cnt2 = xan_verify_source((xan_st_t18_port() ++ " (type OCfg (record (:host str) (:port Port) &open))" ++ " (def gp ((r OCfg)) -> i64 (ensures (>= result 1)) (get r ':port))" ++ " (def ok () -> i64 (gp (map ':host \"h\" ':port 80 ':extra 1)))")),
    Ok = case al_truthy(al_car(Gr)) of
        true ->
            case al_truthy(al_car(Br)) of
                true ->
                    case al_truthy(al_car(Cnt1)) of true -> al_car(Cnt2); false -> nil end;
                false -> nil
            end;
        false -> nil
    end,
    xan_st_report(
        "t18-container-ref-open-rec",
        Ok,
        case (not al_truthy(al_car(Gr))) of
            true -> ("positive suite failed: " ++ al_str(al_cdr(Gr)));
            false -> case (not al_truthy(al_car(Br))) of
                true -> ("negative suite failed: " ++ al_str(al_cdr(Br)));
                false -> case (not al_truthy(al_car(Cnt1))) of
                    true -> ("counted container-ref positive failed: " ++ al_str(al_cdr(Cnt1)));
                    false -> case (not al_truthy(al_car(Cnt2))) of
                        true -> ("counted open-record positive failed: " ++ al_str(al_cdr(Cnt2)));
                        false -> ("positive=" ++ al_str(al_cdr(Gr)) ++ " rejected=" ++ al_str(al_cdr(Br)) ++ "/" ++ al_str(al_cdr(Br)) ++ " container_vcs=" ++ al_str(al_at(al_cdr(Cnt1), 3)) ++ " container_kernel_certs=" ++ al_str(al_at(al_cdr(Cnt1), 4)) ++ " open_rec_vcs=" ++ al_str(al_at(al_cdr(Cnt2), 3)) ++ " open_rec_kernel_certs=" ++ al_str(al_at(al_cdr(Cnt2), 4)))
                    end
                end
            end
        end
    ).

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_str(X) when is_integer(X) -> integer_to_list(X);
al_str(X) when is_float(X) -> float_to_list(X, [{decimals, 16}, compact]);
al_str(X) when is_atom(X) -> atom_to_list(X);
al_str(X) when is_list(X) -> X;
al_str(X) -> lists:flatten(io_lib:format("~p", [X])).

