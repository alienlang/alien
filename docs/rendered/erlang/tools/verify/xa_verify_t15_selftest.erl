% [Alien pure view (erlang) | 14 fns, 0 structs | 3 effectful]
-module(alien_mod).
-export([xan_st_t15_traits_records/0]).

%% Shared trait prelude: a two-parameter trait with two concrete impls in both directions.
% local
% -spec xan_st_t15_conv() -> string().
xan_st_t15_conv() ->
    ("(trait (Convert a b) (convert ((x a)) -> b))" ++ " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))" ++ " (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))").

%% Shared associated-type prelude: a parameterized impl over lists and a concrete impl, each binding Elem.
% local
% -spec xan_st_t15_seq() -> string().
xan_st_t15_seq() ->
    ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem)))" ++ " (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs))" ++ " (def seq-nil ((xs (list a))) -> (? a) nil))" ++ " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil))").

%% Shared record prelude: a refined port, a closed record with required, nullable and optional keys.
% local
% -spec xan_st_t15_cfg() -> string().
xan_st_t15_cfg() ->
    ("(type Port (i64 p (and (>= p 1) (<= p 65535))))" ++ " (type Config (record (:host i64) (:port Port) (:tls (? bool)) (:timeout :opt i64)))").

%% Wave-T15 positives: every program must verify.
% local
xan_st_t15_good() ->
    C = xan_st_t15_conv(),
    S = xan_st_t15_seq(),
    R = xan_st_t15_cfg(),
    [
        (C ++ " (def demo () -> bool (let (((s bool) (convert 42))) s))"),
        (C ++ " (trait (Show a) (shw ((x a)) -> i64)) (impl (Show i64) (def shw ((x i64)) -> i64 x))" ++ " (def demo ((x i64)) -> bool (if (> (shw x) 0) (convert x) nil))"),
        (C ++ " (def demo ((b bool)) -> i64 (ensures (>= result 0)) (convert b))"),
        (C ++ " (def (to2 a b :where (Convert a b)) ((x a)) -> b (convert x)) (def demo () -> bool (to2 5))"),
        (C ++ " (def demo () -> bool (convert 7))"),
        (C ++ " (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z)))" ++ " (impl (Bij i64 bool)) (def u () -> bool (back 3 t))"),
        (S ++ " (def u ((xs (list i64))) -> i64 (ensures (>= result 0)) (seq-len xs))"),
        (S ++ " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))" ++ " (def u ((xs (list i64))) -> i64 (sum-seq xs))"),
        (S ++ " (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h)))" ++ " (def u ((xs (list i64))) -> i64 (first-or xs 0))"),
        ("(trait (Sz a) (sz ((x a)) -> i64)) (impl (Sz i64) (def sz ((x i64)) -> i64 1))" ++ " (def (g a :where (Sz a)) ((x a)) -> i64 (sz x)) (def u () -> i64 (g 3))"),
        (R ++ " (def h ((c Config)) -> i64 (get c ':host))"),
        (R ++ " (def p ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port))"),
        (R ++ " (def tm ((c Config)) -> i64 (get-or c ':timeout 5000))"),
        (R ++ " (def tm ((c Config)) -> bool (has c ':timeout))"),
        (R ++ " (def s ((c Config)) -> Config (put c ':port 443))"),
        (R ++ " (def s ((c Config)) -> Config (put c ':timeout 9))"),
        (R ++ " (def s ((c Config)) -> Config (del c ':timeout))"),
        (R ++ " (def n ((c Config)) -> i64 (ensures (>= result 3)) (len c))"),
        (R ++ " (def mk () -> Config (map ':host 1 ':port 8080 ':tls nil))" ++ " (def u () -> i64 (ensures (= result 8080)) (get (mk) ':port))"),
        ("(type A (record (:x i64) (:y i64))) (type B (record (:y i64)))" ++ " (def m ((a A) (b B)) -> A (map-merge a b))"),
        ("(type In (record (:z i64))) (type Out (record (:i In)))" ++ " (def z ((o Out)) -> In (get o ':i))")
    ].

%% Wave-T15 negatives: each must be rejected, and for the expected reason (`(source . message-substring)`).
% local
xan_st_t15_bad() ->
    C = xan_st_t15_conv(),
    S = xan_st_t15_seq(),
    R = xan_st_t15_cfg(),
    [
        al_cons((C ++ " (def demo () -> any (convert 42))"), "cannot determine type parameter b"),
        al_cons((C ++ " (def demo () -> i64 (convert \"s\"))"), "do not implement trait convert"),
        al_cons((C ++ " (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def ok ((x a) (y b)) -> bool t)) (impl (Bij i64 str))"), "required by the impl of bij"),
        al_cons("(trait (D a b) (def dd ((x a) (y b)) -> i64 1))", "default method dd of trait d has zero checked instances"),
        al_cons(("(type Flags (record (:flag :opt bool))) (def ub ((f Flags)) -> i64 (requires (has f ':flag))" ++ " (requires (null (get f ':flag))) (ensures (= result 1)) (if (null (get-or f ':flag t)) 0 1))"), "could not prove ensures in ub"),
        al_cons("(type Cfg (record (:timeout :opt i64))) (def bad-put ((c Cfg)) -> Cfg (put c ':timeout nil))", "Type mismatch in let binding __xan_ov"),
        al_cons("(type Cfg (record (:timeout :opt i64))) (def bad-lit () -> Cfg (map ':timeout nil))", "Type mismatch in let binding __xan_ov"),
        al_cons(("(type R (record (:x i64))) (def bad-bind () -> i64 (ensures (= result 10)) (let (((r R) (map ':x 10)))" ++ " (bind (get y) (values (lambda (m k) 999) 1) (get r ':x))))"), "record value passed to get"),
        al_cons(("(trait (T a b) (def m ((x a) (y b)) -> i64 (ensures (= result 999)) 0))" ++ " (impl (T i64 bool) (def m ((x i64) (y bool)) -> i64 (ensures (= result 999)) 999)) (def demo () -> i64 (m 1 t))"), "default method m of trait t has zero checked instances"),
        al_cons("(type Port (i64 p (>= p 1))) (type Inner (record (:port Port))) (type Outer (record (:in Inner))) (def mk () -> Outer (map ':in (map ':port 0)))", "record with refined fields nested in record field :in"),
        al_cons(("(type I i64) (trait (C a b) (cv ((x a) (y b)) -> i64)) (impl (C i64 bool) (def cv ((x i64) (y bool)) -> i64 1))" ++ " (impl (C I bool) (def cv ((x I) (y bool)) -> i64 2)) (def demo ((x I)) -> i64 (ensures (= result 2)) (cv x t))"), "names a type alias"),
        al_cons(("(trait (T1 a b) (:type Elem) (foo ((x a) (y b)) -> i64)) (trait (T2 a b) (:type Elem) (foo ((x a) (y b)) -> i64))" ++ " (impl (T1 i64 bool) (:type Elem i64) (def foo ((x i64) (y bool)) -> i64 1))" ++ " (impl (T2 i64 bool) (:type Elem bool) (def foo ((x i64) (y bool)) -> i64 2)) (def demo () -> i64 (foo 1 t))"), "method foo is declared by traits t1 and t2"),
        al_cons(("(trait (Show a) (shw ((x a)) -> i64)) (impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> i64 1))" ++ " (struct Unshow (v i64)) (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42))" ++ " (def demo ((xs (list Unshow))) -> i64 (wrp xs))"), "do not implement trait wrap"),
        al_cons("(type Cfg (record (:host i64))) (def del-missing ((c Cfg)) -> Cfg (del c ':nonexistent))", "record has no key :nonexistent to delete"),
        al_cons("(trait (C a b) (f ((x a)) -> i64))", "does not mention type parameter b"),
        al_cons("(trait (C a a) (f ((x a)) -> a))", "declares type parameter a twice"),
        al_cons("(trait (C a :b) (f ((x a)) -> a))", "keyword :b is not a type parameter"),
        al_cons("(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64 bool) (def f ((x i64) (y bool)) -> i64 1)) (impl (a) (C i64 a) (def f ((x i64) (y a)) -> i64 2))", "overlapping impls of trait c"),
        al_cons("(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (a b) (C a b) (def f ((x a) (y b)) -> i64 1))", "must anchor at least one position"),
        al_cons("(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (a) (C (pair a a) i64) (def f ((x (pair a a)) (y i64)) -> i64 1))", "occurs twice in the target"),
        al_cons("(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1))", "expects 2 type arguments, got 1"),
        al_cons((C ++ " (trait (D a b) (dd ((x a)) -> b)) (def (ok1 a b :where (Convert a b)) ((x a)) -> b (convert x))" ++ " (def (zero a b :where (D a b)) ((x a)) -> b (dd x))"), "zero has zero checked instances"),
        al_cons("(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (a) (Seq (vec a)) (:type Elem a) (def n ((xs (vec a))) -> i64 0))", "has zero checked instances"),
        al_cons("(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (def n ((xs i64)) -> i64 0))", "does not bind associated type elem"),
        al_cons("(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem bool) (:type Foo i64) (def n ((xs i64)) -> i64 0))", "foo is not an associated type"),
        al_cons("(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem (fn (i64) i64)) (def n ((xs i64)) -> i64 0))", "Unmodelled associated type binding"),
        al_cons((S ++ " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))" ++ " (def u ((xs (list bool))) -> i64 (sum-seq xs))"), "is bool, but sum-seq requires i64"),
        al_cons((S ++ " (def (g c :where (Seq c)) ((e (Elem c))) -> i64 1)"), "type parameter c of g is not determined"),
        al_cons((S ++ " (trait (Sz a) (sz ((x a)) -> i64)) (def (g c :where (Sz c)) ((xs c) (e (Elem c))) -> i64 1)"), "requires a (seq c) constraint"),
        al_cons((C ++ " (def (g a :where) ((x a)) -> i64 1)"), ":where needs at least one constraint"),
        al_cons("(trait (| c| a) (f ((x a)) -> a))", "names may not start with a space"),
        al_cons("(trait (C a) (:type | e|) (f ((x a)) -> a))", "names may not start with a space"),
        al_cons((R ++ " (def g ((c Config)) -> any (get c ':prot))"), "record has no key :prot"),
        al_cons((R ++ " (def g ((c Config)) -> Config (del c ':host))"), "cannot delete required record key :host"),
        al_cons((R ++ " (def g ((c Config) (k sym)) -> any (get c k))"), "dynamic key"),
        al_cons((R ++ " (def g () -> Config (map ':host 1 ':tls nil))"), "missing required key :port"),
        al_cons((R ++ " (def g () -> Config (map ':host 1 ':port 80 ':tls nil ':x 1))"), "closed record does not accept key :x"),
        al_cons("(def g ((c (record (:a i64) (:a i64)))) -> i64 1)", "duplicate record key :a"),
        al_cons("(def g ((c (record (a i64)))) -> i64 1)", "record key must be a keyword symbol"),
        al_cons("(def g ((c (record (:a)))) -> i64 1)", "malformed record field"),
        al_cons("(def g ((c (record (:a (list (record (:b i64))))))) -> i64 1)", "nested inside a container"),
        al_cons("(type Port (i64 p (> p 0))) (def g ((c (record (:a (list Port))))) -> i64 1)", "Wave-T12 type nested inside record field"),
        al_cons((R ++ " (def g ((f (fn () any))) -> any (get (funcall f) ':host))"), "closure result"),
        al_cons("(def g ((x any)) -> i64 (let (((c (record (:a i64))) x)) (get c ':a)))", "cannot cast an untyped value"),
        al_cons((R ++ " (def g ((c Config)) -> any (print c))"), "record value passed to print"),
        al_cons("(def g ((c (record (:a i64) &open))) -> any (get c ':b))", "undeclared key :b of an open record"),
        al_cons("(def g ((c (record (:a i64) &open r))) -> i64 1)", "row variable"),
        al_cons((R ++ " (def g ((c Config)) -> i64 (ensures (>= result 1)) (get (put c ':port 0) ':port))"), "could not prove"),
        al_cons((R ++ " (def g ((c Config)) -> Config (put c ':port 0))"), "could not prove"),
        al_cons(("(type A (record (:x i64) (:y :opt i64))) (type B (record (:y :opt bool)))" ++ " (def m ((a A) (b B)) -> A (map-merge a b))"), "map-merge joins key :y at two types"),
        al_cons("(type D (record (:z i64) &open)) (def g ((d D)) -> i64 (len d))", "len of an open record"),
        al_cons("(def __xan_rec_x () -> i64 (let ((c 1)) c)) (def g ((c (record (:a i64)))) -> i64 1)", "Reserved verifier name"),
        al_cons("(trait (Show a) (shw ((v a)) -> str)) (impl (Show (record (:a i64))) (def shw ((v (record (:a i64)))) -> str \"x\"))", "a structural record type cannot be an impl target")
    ].

%% Shared module prelude (OM6): the two-parameter trait declared and exported inside a module.
% local
% -spec xan_st_t15_mcv() -> string().
xan_st_t15_mcv() ->
    ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b))" ++ " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))" ++ " (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0))))").

%% Shared module prelude (OM6): an associated type declared, bound and exported inside a module.
% local
% -spec xan_st_t15_msq() -> string().
xan_st_t15_msq() ->
    ("(module sq (export Seq seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" ++ " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1)))").

%% Module-scoped Wave-T15 positives (OM6): flattened exactly as the compiler does, each verifies as its flat twin.
% local
xan_st_t15_mod_good() ->
    C = xan_st_t15_mcv(),
    S = xan_st_t15_msq(),
    [
        ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))) (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))) " ++ "(module sq (export Seq seq-len first-or) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem))) (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)) (def seq-nil ((xs (list a))) -> (? a) nil)) (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil)) (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h)))) " ++ "(module bj (import cv) (export Bij back) (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z))) (impl (Bij i64 bool))) " ++ "(module m2 (import sq :as q) (export z) (impl (q/Seq str) (:type q/Elem str) (def seq-len ((xs str)) -> i64 (len xs)) (def seq-nil ((xs str)) -> (? str) nil)) (def z ((s str)) -> i64 (ensures (>= result 0)) (q/seq-len s))) " ++ "(import cv) " ++ "(import sq) " ++ "(import bj) " ++ "(import m2) " ++ "(def demo1 ((b bool)) -> i64 (ensures (>= result 0)) (convert b)) " ++ "(def (sum-seq c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs)) " ++ "(def demo2 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs)) " ++ "(def demo3 ((xs (list i64))) -> i64 (first-or xs 0)) " ++ "(def demo4 () -> bool (back 3 t)) " ++ "(def demo5 ((s str)) -> i64 (ensures (>= result 0)) (z s))"),
        (C ++ " (import cv :as k) (def (to2 a b :where (k/Convert a b)) ((x a)) -> b (k/convert x)) (def demo () -> bool (to2 5))"),
        (S ++ " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))" ++ " (def f () -> i64 (ensures (= result 1)) (g 3))"),
        ("(module e (export E eqv R rv) (trait (E a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super ((E b a)) (rv ((x a) (y b)) -> i64))" ++ " (impl (E bool i64) (def eqv ((x bool) (y i64)) -> i64 5)) (impl (E i64 bool) (def eqv ((x i64) (y bool)) -> i64 9))" ++ " (impl (R i64 bool) (def rv ((x i64) (y bool)) -> i64 6))) (import e)" ++ " (def (g a b :where (R a b)) ((x a) (y b)) -> i64 (eqv y x)) (def f ((n i64)) -> i64 (ensures (= result 5)) (g n t))"),
        ("(module w (export Show shw Wrap wrp) (trait (Show a) (shw ((x a)) -> i64)) (impl (Show i64) (def shw ((x i64)) -> i64 x))" ++ " (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42)))" ++ " (import w) (def demo ((n i64)) -> i64 (ensures (= result 42)) (wrp n))"),
        ("(module cv (export Conv conv) (trait (Conv a b) (conv ((x a)) -> b)) (impl (a) (Conv (list a) i64) (def conv ((x (list a))) -> i64 (len x)))" ++ " (impl (Conv i64 bool) (def conv ((x i64)) -> bool (> x 0)))) (import cv) (def f ((xs (list bool))) -> i64 (ensures (>= result 0)) (conv xs))"),
        ("(module u (export one) (def one () -> i64 1)) (import u) (trait (Seq c) (:type Elem) (hd ((xs c)) -> Elem))" ++ " (impl (Seq i64) (:type Elem i64) (def hd ((xs i64)) -> i64 (one))) (def (g c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (hd xs))" ++ " (def f () -> i64 (ensures (= result 1)) (g 5))")
    ].

%% Module-scoped Wave-T15 negatives (OM6): flattening accepts nothing the flat passes would refuse, and module
%% visibility still applies to traits and associated types (`(source . message-substring)`).
% local
xan_st_t15_mod_bad() ->
    C = xan_st_t15_mcv(),
    S = xan_st_t15_msq(),
    [
        al_cons((C ++ " (import cv) (def demo ((b bool)) -> i64 (ensures (>= result 2)) (convert b))"), "could not prove ensures in demo"),
        al_cons((C ++ " (import cv) (def demo () -> any (convert 42))"), "cannot determine type parameter b of trait cv__convert"),
        al_cons((S ++ " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))" ++ " (def f () -> i64 (ensures (= result 4)) (g 3))"), "could not prove ensures in f"),
        al_cons((S ++ " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) bool)) ((xs c)) -> i64 (sq/seq-len xs)) (def u () -> i64 (g 1))"), "g has zero checked instances"),
        al_cons((S ++ " (module m2 (import sq) (export z) (impl (Seq str) (def seq-len ((xs str)) -> i64 2)) (def z () -> i64 1)) (import m2)"), "does not bind associated type sq__elem"),
        al_cons((S ++ " (module m2 (import sq) (export z) (impl (Seq str) (:type Elem str) (def seq-len ((xs str)) -> i64 (len xs)))" ++ " (def z ((s str)) -> i64 (ensures (>= result 1)) (seq-len s))) (import m2)"), "could not prove ensures in m2__z"),
        al_cons(("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" ++ " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (sq/Seq c)) ((xs c)) -> i64 1)"), "'seq' is not exported by module sq"),
        al_cons(("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" ++ " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (= (sq/Elem c) i64)) ((xs c)) -> i64 1)"), "'elem' is not exported by module sq"),
        al_cons("(module m (export C f) (trait (C a b) (f ((x a)) -> i64)))", "method m__f of trait m__c does not mention type parameter b"),
        al_cons("(module m (export C f) (trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1)))", "trait m__c expects 2 type arguments, got 1"),
        al_cons("(module m (export C) (trait (C a b) (:type m/E) (f ((x a) (y b)) -> i64)))", "malformed associated type in module m")
    ].

%% Every negative is rejected with a message containing its expected substring; returns `(cons ok count-or-detail)`.
% local
% !caps: (!try)
% -spec xan_st_t15_all_bad(any(), integer()) -> any().
xan_st_t15_all_bad(Cases, N) ->
    case (Cases =:= nil orelse Cases =:= []) of
        true -> al_cons(true, N);
        false ->
            R = xan_verify_source(al_car(al_car(Cases))),
            case al_truthy(al_car(R)) of
                true -> al_cons(nil, ("accepted: " ++ al_car(al_car(Cases))));
                false -> case (not al_truthy(xan_str_contains_p(al_cdr(R), al_cdr(al_car(Cases))))) of
                    true -> al_cons(nil, ("wrong reason (" ++ al_cdr(R) ++ ") for: " ++ al_car(al_car(Cases))));
                    false -> xan_st_t15_all_bad(al_cdr(Cases), al_wrap((N + 1)))
                end
            end
    end.

%% Every positive verifies; returns `(cons ok count-or-detail)`.
% local
% !caps: (!try)
% -spec xan_st_t15_all_good(any(), integer()) -> any().
xan_st_t15_all_good(Srcs, N) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> al_cons(true, N);
        false ->
            R = xan_verify_source(al_car(Srcs)),
            case al_truthy(al_car(R)) of
                true -> xan_st_t15_all_good(al_cdr(Srcs), al_wrap((N + 1)));
                false -> al_cons(nil, (al_cdr(R) ++ " in: " ++ al_car(Srcs)))
            end
    end.

%% T9C abstract-body soundness positives for Wave-T15 generics and binderless refined caller-TV returns.
% local
xan_st_t15_t9c_good() ->
    Cv = "(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))",
    Sq = "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c))) (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))",
    Ord = "(trait (Ord a) (cmp ((x a) (y a)) -> i64)) (impl (Ord i64) (def cmp ((x i64) (y i64)) -> i64 (if (< x y) -1 (if (> x y) 1 0))))",
    [
        (Cv ++ " (def (ok a :where (Convert a i64)) ((x a)) -> i64 (convert x)) (def f () -> i64 (ok 7))"),
        (Sq ++ " (def (ok1 c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0)) (def f ((b Box)) -> i64 (ok1 b))"),
        (Sq ++ " (def (ok2 c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f ((b Box)) -> i64 (ok2 b))"),
        (Ord ++ " (def (k (a Ord)) ((x a) (y a)) -> (a (>= 0 0)) y) (def f () -> i64 (k 1 2))"),
        (Ord ++ " (def (k (a Ord)) ((x a) (y a)) -> (a (>= (cmp result x) 0)) x) (def f () -> i64 (k 1 2))"),
        (Sq ++ " (def (ok3 c :where (Seq c)) ((xs c) (m (map sym str))) -> (Elem c) (match m ((record (:path (: p str)) &open) (seq-at xs (len p))) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
        (Sq ++ " (def (ok4 c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: s str) (seq-at xs (len s))) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
        (Sq ++ " (def (ok5 c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m (seq-at xs x) (seq-at xs 0))) (def main () -> i64 0)"),
        (Sq ++ " (type R (record (:a i64) (:b i64))) (def (ok6 c :where (Seq c)) ((xs c) (r R)) -> (Elem c) (match r ((record (:a x) (:b y)) (seq-at xs x)))) (def main () -> i64 0)")
    ].

%% T9C abstract-body soundness negatives for multi-parameter and associated-type Wave-T15 generics, plus native byte
%% scans whose fixed i64 result is returned as the type variable (rejected by the audit, not by a later instance).
% local
xan_st_t15_t9c_bad() ->
    Cv = "(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))",
    Sh = "(trait (Sh a) (shw ((x a)) -> str)) (impl (Sh i64) (def shw ((x i64)) -> str \"i\"))",
    Sq = "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c))) (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))",
    Sq7 = "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c))) (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))",
    [
        al_cons((Cv ++ " (def (bad a :where (Convert a i64)) ((x a)) -> i64 x) (def f () -> i64 (bad 7))"), "Trait error: return in constrained generic bad expected i64, got a"),
        al_cons((Cv ++ " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> i64 (convert x)) (def f () -> i64 (bad 7 8))"), "Trait error: return in constrained generic bad expected i64, got b"),
        al_cons((Cv ++ " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> b x) (def f () -> i64 (bad 1 2))"), "Trait error: return in constrained generic bad expected b, got a"),
        al_cons((Cv ++ " (def (bad a :where (Convert a i64)) ((x a)) -> (i64 (>= result 0)) x) (def f () -> i64 (bad 7))"), "Trait error: return in constrained generic bad expected i64, got a"),
        al_cons((Sq ++ " (def (bad c :where (Seq c)) ((xs c)) -> i64 (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7)))"), "Trait error: return in constrained generic bad expected i64, got __xat_at_elem_c"),
        al_cons((Sq ++ " (def (bad c :where (Seq c)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f () -> i64 (bad (make-Box 7)))"), "Trait error: call argument in constrained generic bad expected i64, got __xat_at_elem_c"),
        al_cons((Sq ++ " (def (bad c :where (Seq c)) ((xs c)) -> (Elem c) (seq-len xs)) (def f () -> i64 (bad (make-Box 7)))"), "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"),
        al_cons((Sq ++ " (def (h c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0)) (def (bad c :where (Seq c)) ((xs c)) -> i64 (h xs)) (def f () -> i64 (bad (make-Box 7)))"), "Trait error: return in constrained generic bad expected i64, got __xat_at_elem_c"),
        al_cons((Sq ++ " (def (bad c d :where (Seq c) (Seq d)) ((xs c) (ys d)) -> (Elem d) (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7) (make-Box 8)))"), "Trait error: return in constrained generic bad expected __xat_at_elem_d, got __xat_at_elem_c"),
        al_cons(("(trait (Eq2 a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super (Eq2 b a) (rf ((x a) (y b)) -> i64))" ++ " (impl (Eq2 i64 i64) (def eqv ((x i64) (y i64)) -> i64 1)) (impl (R i64 i64) (def rf ((x i64) (y i64)) -> i64 1))" ++ " (def (bad a b :where (R a b)) ((x a) (y b)) -> i64 (eqv x y)) (def f () -> i64 (bad 1 2))"), "Trait error: call argument in constrained generic bad expected b, got a"),
        al_cons((Sq7 ++ " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (match m ((record (:a x) &open) x) (_ (seq-at xs 0)))) (def main () -> i64 0)"), "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"),
        al_cons((Sq7 ++ " (def (bad c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: n i64) n) (_ (seq-at xs 0)))) (def main () -> i64 0)"), "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"),
        al_cons((Sq7 ++ " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m x (seq-at xs 0))) (def main () -> i64 0)"), "Trait error: return in constrained generic bad expected __xat_at_elem_c, got i64"),
        al_cons((Sh ++ " (def (bad (a Sh)) ((x a) (s str)) -> a (bytes-find-byte s 0 60)) (def f () -> i64 (bad 1 \"<\"))"), "Trait error: return in constrained generic bad expected a, got i64"),
        al_cons((Sh ++ " (def (bad (a Sh)) ((x a) (s str)) -> a (bytes-find-html-special s 0)) (def f () -> i64 (bad 1 \"<\"))"), "Trait error: return in constrained generic bad expected a, got i64")
    ].

%% Wave-T15 suite: positives verify, negatives fail for their own reason, counted proofs ran, and the equivalence
%% checker never certifies an unsound literal-get fold.
% !caps: (!io !try)
xan_st_t15_traits_records() ->
    Gr = xan_st_t15_all_good(
        xan_append_fast(xan_st_t15_good(), xan_append_fast(xan_st_t15_mod_good(), xan_st_t15_t9c_good())),
        0
    ),
    Br = xan_st_t15_all_bad(
        xan_append_fast(xan_st_t15_bad(), xan_append_fast(xan_st_t15_mod_bad(), xan_st_t15_t9c_bad())),
        0
    ),
    Cnt = xan_verify_source((xan_st_t15_cfg() ++ " (def p ((c Config)) -> i64 (ensures (>= result 1)) (get c ':port))")),
    Cnt2 = xan_verify_source((xan_st_t15_conv() ++ " (def demo ((b bool)) -> i64 (ensures (>= result 0)) (convert b))")),
    Eqb = xan_verify_opt_equiv(
        "(def f ((x any)) -> any (get (map ':a 1 ':b (car x)) ':a))",
        "(def f ((x any)) -> any 1)"
    ),
    Ok = case al_truthy(al_car(Gr)) of
        true ->
            case al_truthy(al_car(Br)) of
                true ->
                    case al_truthy(al_car(Cnt)) of
                        true ->
                            case al_truthy(al_car(Cnt2)) of true -> al_null(al_car(Eqb)); false -> nil end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    Ok15 = xan_st_report(
        "t15-traits-records",
        Ok,
        case (not al_truthy(al_car(Gr))) of
            true -> ("positive suite failed: " ++ al_str(al_cdr(Gr)));
            false -> case (not al_truthy(al_car(Br))) of
                true -> ("negative suite failed: " ++ al_str(al_cdr(Br)));
                false -> case (not al_truthy(al_car(Cnt))) of
                    true -> ("counted record positive failed: " ++ al_str(al_cdr(Cnt)));
                    false -> case (not al_truthy(al_car(Cnt2))) of
                        true -> ("counted trait positive failed: " ++ al_str(al_cdr(Cnt2)));
                        false -> case al_truthy(al_car(Eqb)) of
                            true -> "an unsound literal-get fold was certified as equivalent";
                            false -> ("positive=" ++ al_str(al_cdr(Gr)) ++ " rejected=" ++ al_str(al_cdr(Br)) ++ "/" ++ al_str(al_cdr(Br)) ++ " record_vcs=" ++ al_str(al_at(al_cdr(Cnt), 3)) ++ " record_kernel_certs=" ++ al_str(al_at(al_cdr(Cnt), 4)) ++ " trait_vcs=" ++ al_str(al_at(al_cdr(Cnt2), 3)) ++ " trait_kernel_certs=" ++ al_str(al_at(al_cdr(Cnt2), 4)) ++ " equiv_unsound_rejected=1/1")
                        end
                    end
                end
            end
        end
    ),
    case al_truthy(Ok15) of true -> xan_st_t18b_eff_traits_dyn(); false -> nil end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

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

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

