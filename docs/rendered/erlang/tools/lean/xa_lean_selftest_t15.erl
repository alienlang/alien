% [Alien pure view (erlang) | 19 fns, 0 structs | 6 effectful]
-module(alien_mod).
-export([xal_st_prep_t15/3, xal_st_finish_t15/5]).

%% The Wave-T15 positive program: records with required, nullable and optional keys (the refined `Config` shape is
%% declared for its predicates; refined fields at a def boundary fail closed in alien-lean), an open record,
%% a two-parameter trait with a return-only parameter, an associated type through a parameterized impl, and
%% constrained generics with an equality constraint.
% local
% -spec xal_st_t15_pos_src() -> string().
xal_st_t15_pos_src() ->
    ("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n" ++ "(type Config (record (:host str) (:port Port) (:tls (? bool)) (:timeout :opt i64)))\n" ++ "(type Opn (record (:host str) &open))\n" ++ "(type Cfg (record (:host str) (:port i64) (:tls (? bool)) (:timeout :opt i64)))\n" ++ "(def endpoint ((c Cfg)) -> str (get c ':host))\n" ++ "(def portof ((c Cfg)) -> i64 (get c ':port))\n" ++ "(def tmo ((c Cfg)) -> any (get-or c ':timeout 5000))\n" ++ "(def has-tmo ((c Cfg)) -> bool (has c ':timeout))\n" ++ "(def secure ((c Cfg)) -> Cfg (put c ':port 443))\n" ++ "(def drop-tmo ((c Cfg)) -> Cfg (del c ':timeout))\n" ++ "(def mk ((c Cfg)) -> Cfg c)\n" ++ "(def via ((c Cfg)) -> str (let (((d Cfg) (mk c))) (get (put d ':port 1) ':host)))\n" ++ "(def opn-host ((o Opn)) -> str (get o ':host))\n" ++ "(trait (Convert a b) (convert ((x a)) -> b))\n" ++ "(impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))\n" ++ "(impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))\n" ++ "(def demo1 () -> bool (let (((s bool) (convert 42))) s))\n" ++ "(def demo2 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n" ++ "(def (to2 a b :where (Convert a b)) ((x a)) -> b (convert x))\n" ++ "(def demo3 () -> bool (to2 5))\n" ++ "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))\n" ++ "(impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))\n" ++ "(impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))\n" ++ "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))\n" ++ "(def demo4 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n" ++ "(trait (Ord2 a) (cmp2 ((x a) (y a)) -> i64))\n" ++ "(impl (Ord2 i64) (def cmp2 ((x i64) (y i64)) -> i64 (- x y)))\n" ++ "(def (refret-ok (a Ord2)) ((x a) (y a)) -> (a (>= (cmp2 result x) 0)) x)\n" ++ "(def demo5 () -> i64 (refret-ok 3 1))\n" ++ "(trait (Seq2 c) (:type Elem2) (seq2-at ((xs c) (i i64)) -> (Elem2 c)))\n" ++ "(struct Box2 (v i64))\n" ++ "(impl (Seq2 Box2) (:type Elem2 i64) (def seq2-at ((b Box2) (i i64)) -> i64 7))\n" ++ "(def (t18a-rec-ok c :where (Seq2 c)) ((xs c) (m (map sym str))) -> (Elem2 c) (match m ((record (:path (: p str)) &open) (seq2-at xs (len p))) (_ (seq2-at xs 0))))\n" ++ "(def (t18a-ty-ok c :where (Seq2 c)) ((xs c) (v any)) -> (Elem2 c) (match v ((: s str) (seq2-at xs (len s))) (_ (seq2-at xs 0))))\n" ++ "(def (t18a-ifm-ok c :where (Seq2 c)) ((xs c) (m (map sym i64))) -> (Elem2 c) (if-match (record (:a x) &open) m (seq2-at xs x) (seq2-at xs 0)))\n").

%% Wave-T15 programs every one of which must be REJECTED at extraction (each fail-closed path).
% local
xal_st_t15_extract_negs() ->
    Cfg = "(type Config (record (:host str) (:port i64) (:timeout :opt i64)))",
    Cv = ("(trait (Convert a b) (convert ((x a)) -> b))" ++ " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))"),
    [
        (Cfg ++ " (def g ((c Config) (k sym)) -> any (get c k))"),
        (Cfg ++ " (def g ((c Config)) -> any (get c ':prot))"),
        (Cfg ++ " (def g ((c Config)) -> Config (put c ':prot 1))"),
        (Cfg ++ " (def g ((c Config)) -> Config (del c ':host))"),
        (Cfg ++ " (def g ((c Config)) -> any (map-keys c))"),
        (Cfg ++ " (def g ((f (fn () any))) -> any (let (((c Config) (funcall f))) (get c ':host)))"),
        (Cfg ++ " (def g ((x any)) -> any (let (((c Config) x)) (get c ':host)))"),
        (Cfg ++ " (def g () -> Config (map ':host \"h\"))"),
        (Cfg ++ " (def g () -> Config (map ':host \"h\" ':port 1 ':x 2))"),
        "(def g ((o (record (:a i64) &open))) -> any (get o ':b))",
        "(def g ((o (record (:a i64) &open))) -> i64 (len o))",
        "(def g ((c (record (:a i64) (:a i64)))) -> i64 1)",
        "(def g ((c (record (a i64)))) -> i64 1)",
        "(def g ((c (record (:a (list (record (:b i64))))))) -> i64 1)",
        "(type P (i64 p (> p 0))) (def g ((c (record (:a (list P))))) -> i64 1)",
        "(def g ((c (record (:a i64) &open r))) -> i64 1)",
        "(def g ((c (record (:a (fn (i64) i64))))) -> i64 1)",
        "(trait (| c| a) (f ((x a)) -> a))",
        (Cv ++ " (def demo () -> any (convert 42))"),
        (Cv ++ " (trait (D a b) (dd ((x a)) -> b)) (def (zero a b :where (D a b)) ((x a)) -> b (dd x))"),
        "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem (fn (i64) i64)) (def n ((xs i64)) -> i64 0))",
        "(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (def n ((xs i64)) -> i64 0))",
        "(trait (Show a) (shw ((v a)) -> str)) (impl (Show (record (:a i64))) (def shw ((v (record (:a i64)))) -> str \"x\"))",
        "(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64 bool) (def f ((x i64) (y bool)) -> i64 1)) (impl (a) (C i64 a) (def f ((x i64) (y a)) -> i64 2))",
        ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" ++ " (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))" ++ " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))" ++ " (def u ((xs (list bool))) -> i64 (sum-seq xs))"),
        "(def f ((x |__xal_rec_00 x|)) -> i64 1)",
        "(def f ((x |__xal_recref_00|)) -> i64 1)",
        "(type Port (i64 p (>= p 1))) (type Inner (record (:port Port))) (type Outer (record (:in Inner))) (def use-o ((o Outer)) -> i64 1)",
        (Cfg ++ " (def g ((c Config)) -> Config (del (put c ':port 443) ':host))"),
        "(type Opn (record (:host str) &open)) (def g ((o Opn)) -> i64 (len (put o ':host \"x\")))",
        (Cfg ++ " (def id ((x any)) -> any x) (def g ((x any)) -> str (let (((c Config) (id x))) (get c ':host)))"),
        "(trait (T a b) (def m ((x a) (y b)) -> i64 0)) (impl (T i64 bool) (def m ((x i64) (y bool)) -> i64 999)) (def demo () -> i64 (m 1 t))",
        "(type I i64) (trait (C a b) (cv ((x a) (y b)) -> i64)) (impl (C i64 bool) (def cv ((x i64) (y bool)) -> i64 1)) (impl (C I bool) (def cv ((x I) (y bool)) -> i64 2))",
        ("(trait (T1 a b) (foo ((x a) (y b)) -> i64)) (trait (T2 a b) (foo ((x a) (y b)) -> i64))" ++ " (impl (T1 i64 bool) (def foo ((x i64) (y bool)) -> i64 1)) (impl (T2 i64 bool) (def foo ((x i64) (y bool)) -> i64 2))"),
        ("(trait (Show a) (shw ((x a)) -> i64)) (impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> i64 1))" ++ " (struct Unshow (v i64)) (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42))" ++ " (def demo ((xs (list Unshow))) -> i64 (wrp xs))"),
        ("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))" ++ " (def (bad a :where (Convert a i64)) ((x a)) -> i64 x) (def f () -> i64 (bad 7))"),
        ("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))" ++ " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> i64 (convert x)) (def f () -> i64 (bad 7 8))"),
        ("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))" ++ " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> b x) (def f () -> i64 (bad 1 2))"),
        ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" ++ " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))" ++ " (def (bad c :where (Seq c)) ((xs c)) -> i64 (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7)))"),
        ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" ++ " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))" ++ " (def (bad c :where (Seq c)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f () -> i64 (bad (make-Box 7)))"),
        ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" ++ " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))" ++ " (def (bad c :where (Seq c)) ((xs c)) -> (Elem c) (seq-len xs)) (def f () -> i64 (bad (make-Box 7)))"),
        ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" ++ " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))" ++ " (def (h c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0))" ++ " (def (bad c :where (Seq c)) ((xs c)) -> i64 (h xs)) (def f () -> i64 (bad (make-Box 7)))"),
        ("(trait (Eq2 a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super (Eq2 b a) (rf ((x a) (y b)) -> i64))" ++ " (impl (Eq2 i64 i64) (def eqv ((x i64) (y i64)) -> i64 1)) (impl (R i64 i64) (def rf ((x i64) (y i64)) -> i64 1))" ++ " (def (bad a b :where (R a b)) ((x a) (y b)) -> i64 (eqv x y)) (def f () -> i64 (bad 1 2))"),
        ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" ++ " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))" ++ " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (match m ((record (:a x) &open) x) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
        ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" ++ " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))" ++ " (def (bad c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: n i64) n) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
        ("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))" ++ " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))" ++ " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m x (seq-at xs 0))) (def main () -> i64 0)")
    ].

%% Lean name of a record shape predicate from the program's record alias (`aIsRec_<h>`, or with `ref` the refined
%% boundary guard `aIsRecRef_<h>`).
% local
% -spec xal_st_t15_pred_name(string(), boolean(), any()) -> string().
xal_st_t15_pred_name(Alias, Ref, Forms) ->
    Aliases = xal_t15_collect_aliases(Forms, #{}),
    Ra = xal_t15_reg_aliases(maps:keys(Aliases), xal_t15_rctx(#{}, #{}, #{}, #{}, Aliases, nil)),
    Sn = al_map_get_or(al_at(al_at(Ra, 2), 0), Alias, ""),
    (case al_truthy(Ref) of
    true -> "aIsRecRef_";
    false -> "aIsRec_"
end ++ al_sub(Sn, al_len(xal_t15_rec_pfx()), al_len(Sn))).

%% Lean map literal text over `(key . value-text)` entries.
% local
% -spec xal_st_t15_lmap(any()) -> string().
xal_st_t15_lmap(Kvs) ->
    ("(AVal.map [" ++ xal_join(xal_st_t15_lmap_items(Kvs, nil), ", ") ++ "])").

%% Entries of xal-st-t15-lmap.
% local
xal_st_t15_lmap_items(Kvs, Acc) ->
    case (Kvs =:= nil orelse Kvs =:= []) of
        true -> lists:reverse(Acc);
        false ->
            xal_st_t15_lmap_items(
                al_cdr(Kvs),
                al_cons(("(AVal.sym \"" ++ al_car(al_car(Kvs)) ++ "\", " ++ al_cdr(al_car(Kvs)) ++ ")"), Acc)
            )
    end.

%% A valid Config value (host, port, tls; timeout absent).
% local
% -spec xal_st_t15_good_cfg() -> string().
xal_st_t15_good_cfg() ->
    xal_st_t15_lmap(
        [
            al_cons(":host", "AVal.str ([104] : List UInt8)"),
            al_cons(":port", "AVal.int 8080"),
            al_cons(":tls", "AVal.nil")
        ]
    ).

%% Positive theorems appended to the extracted program: the shape and refined predicates accept a valid value, an
%% absent optional key is modelled as absent, and `get-or` propagates a trapping default even for a present key.
% local
% -spec xal_st_t15_pos_thms(string(), string(), string()) -> string().
xal_st_t15_pos_thms(Rec, Ref, Opn) ->
    ("theorem t15_rec_ok : " ++ Rec ++ " " ++ xal_st_t15_good_cfg() ++ " = true := by simp\n" ++ "theorem t15_ref_ok : " ++ Ref ++ " " ++ xal_st_t15_good_cfg() ++ " = true := by simp\n" ++ "theorem t15_rec_opt_present : " ++ Rec ++ " " ++ xal_st_t15_lmap(
    [
        al_cons(":host", "AVal.str ([104] : List UInt8)"),
        al_cons(":port", "AVal.int 1"),
        al_cons(":tls", "AVal.nil"),
        al_cons(":timeout", "AVal.int 5")
    ]
) ++ " = true := by simp\n" ++ "theorem t15_open_extra_ok : " ++ Opn ++ " " ++ xal_st_t15_lmap([al_cons(":host", "AVal.str ([104] : List UInt8)"), al_cons(":x", "AVal.int 1")]) ++ " = true := by simp\n" ++ "theorem t15_getor_trap : aMapGetOr " ++ xal_st_t15_lmap([al_cons(":a", "AVal.int 1")]) ++ " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.err \"trap\" := by simp\n" ++ "theorem t15_getor_present : aMapGetOr " ++ xal_st_t15_lmap([al_cons(":a", "AVal.int 1")]) ++ " (AVal.sym \":a\") (AVal.int 7) = AVal.int 1 := by simp\n" ++ "theorem t15_nodup_dup : aMapNoDup " ++ xal_st_t15_lmap([al_cons(":a", "AVal.int 1"), al_cons(":a", "AVal.int 2")]) ++ " = false := by simp\n" ++ "theorem t15_rec_missing_false : " ++ Rec ++ " " ++ xal_st_t15_lmap([al_cons(":host", "AVal.str ([104] : List UInt8)"), al_cons(":tls", "AVal.nil")]) ++ " = false := by simp\n" ++ "theorem t15_ref_zero_false : " ++ Ref ++ " " ++ xal_st_t15_lmap(
    [
        al_cons(":host", "AVal.str ([104] : List UInt8)"),
        al_cons(":port", "AVal.int 0"),
        al_cons(":tls", "AVal.nil")
    ]
) ++ " = false := by simp\n" ++ "theorem t15_open_dup_false : " ++ Opn ++ " " ++ xal_st_t15_lmap([al_cons(":host", "AVal.str ([104] : List UInt8)"), al_cons(":host", "AVal.int 2")]) ++ " = false := by simp\n").

%% Kernel negatives: each false theorem appended to the extracted program must be refuted.
% local
% -spec xal_st_t15_neg_thms(string(), string(), string()) -> list(string()).
xal_st_t15_neg_thms(Rec, Ref, Opn) ->
    [
        ("theorem t15_neg_trap : aMapGetOr " ++ xal_st_t15_lmap([al_cons(":a", "AVal.int 1")]) ++ " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.int 1 := by simp"),
        ("theorem t15_neg_ref : " ++ Ref ++ " " ++ xal_st_t15_lmap(
            [
                al_cons(":host", "AVal.str ([104] : List UInt8)"),
                al_cons(":port", "AVal.int 0"),
                al_cons(":tls", "AVal.nil")
            ]
        ) ++ " = true := by simp"),
        ("theorem t15_neg_missing : " ++ Rec ++ " " ++ xal_st_t15_lmap([al_cons(":host", "AVal.str ([104] : List UInt8)"), al_cons(":tls", "AVal.nil")]) ++ " = true := by simp"),
        ("theorem t15_neg_extra : " ++ Rec ++ " " ++ xal_st_t15_lmap(
            [
                al_cons(":host", "AVal.str ([104] : List UInt8)"),
                al_cons(":port", "AVal.int 1"),
                al_cons(":tls", "AVal.nil"),
                al_cons(":x", "AVal.int 2")
            ]
        ) ++ " = true := by simp"),
        ("theorem t15_neg_kind : " ++ Rec ++ " " ++ xal_st_t15_lmap(
            [
                al_cons(":host", "AVal.str ([104] : List UInt8)"),
                al_cons(":port", "AVal.str ([56, 48] : List UInt8)"),
                al_cons(":tls", "AVal.nil")
            ]
        ) ++ " = true := by simp"),
        ("theorem t15_neg_dupkey : " ++ Opn ++ " " ++ xal_st_t15_lmap([al_cons(":host", "AVal.str ([104] : List UInt8)"), al_cons(":host", "AVal.int 2")]) ++ " = true := by simp")
    ].

%% Insert theorem text before the namespace's closing `end <mod>` line.
% local
% -spec xal_st_t15_insert(string(), string(), string()) -> string().
xal_st_t15_insert(Code, Mod, Thms) ->
    Tail = ("end " ++ Mod ++ "\n"),
    case ((al_len(Code) >= al_len(Tail)) andalso
        (al_sub(Code, al_wrap((al_len(Code) - al_len(Tail))), al_len(Code)) =:= Tail)) of
        true -> (al_sub(Code, 0, al_wrap((al_len(Code) - al_len(Tail)))) ++ Thms ++ "\n" ++ Tail);
        false -> (Code ++ "\n" ++ Thms ++ "\n")
    end.

%% Write each negative as its own Lean file; returns the job list and the `(key . path)` pairs.
% local
% !caps: !fs
% -spec xal_st_t15_write_negs(any(), string(), string(), integer(), any(), any()) -> any().
xal_st_t15_write_negs(Negs, Code, TmpDir, I, Jobs, Keys) ->
    case (Negs =:= nil orelse Negs =:= []) of
        true -> al_cons(lists:reverse(Jobs), lists:reverse(Keys));
        false ->
            Key = ("t15_neg_" ++ al_str(I)),
            P = (TmpDir ++ "/" ++ Key ++ ".lean"),
            write_file(P, xal_st_t15_insert(Code, "T15Test", al_car(Negs))),
            xal_st_t15_write_negs(
                al_cdr(Negs),
                Code,
                TmpDir,
                al_wrap((I + 1)),
                al_cons([Key, P], Jobs),
                al_cons(al_cons(Key, P), Keys)
            )
    end.

%% The module-scoped Wave-T15 positive program (OM6): multi-parameter and associated-type traits, parameterized and
%% concrete impls, a module-internal :where generic, an index-mapped :super default method in an importing module,
%% an impl of an imported trait binding `q/Elem` through an alias, and top-level :where generics over `sq/Elem`.
% local
% -spec xal_st_t15_mod_pos_src() -> string().
xal_st_t15_mod_pos_src() ->
    ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))) (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0))))\n" ++ "(module sq (export Seq seq-len first-or) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem))) (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)) (def seq-nil ((xs (list a))) -> (? a) nil)) (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil)) (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h))))\n" ++ "(module bj (import cv) (export Bij back) (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z))) (impl (Bij i64 bool)))\n" ++ "(module m2 (import sq :as q) (export z) (impl (q/Seq str) (:type q/Elem str) (def seq-len ((xs str)) -> i64 (len xs)) (def seq-nil ((xs str)) -> (? str) nil)) (def z ((s str)) -> i64 (ensures (>= result 0)) (q/seq-len s)))\n" ++ "(import cv)\n" ++ "(import sq)\n" ++ "(import bj)\n" ++ "(import m2)\n" ++ "(def demo1 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n" ++ "(def (sum-seq c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))\n" ++ "(def demo2 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n" ++ "(def demo3 ((xs (list i64))) -> i64 (first-or xs 0))\n" ++ "(def demo4 () -> bool (back 3 t))\n" ++ "(def demo5 ((s str)) -> i64 (ensures (>= result 0)) (z s))\n").

%% Shared module prelude of the module negatives: an associated type declared, bound and exported in a module.
% local
% -spec xal_st_t15_msq() -> string().
xal_st_t15_msq() ->
    ("(module sq (export Seq seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" ++ " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1)))").

%% Module-scoped Wave-T15 programs every one of which must be REJECTED at extraction: flattening accepts nothing
%% the flat passes refuse, and module visibility still applies to traits and associated types.
% local
xal_st_t15_mod_extract_negs() ->
    S = xal_st_t15_msq(),
    Cv = ("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b))" ++ " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))))"),
    [
        (Cv ++ " (import cv) (def demo () -> any (convert 42))"),
        (S ++ " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) bool)) ((xs c)) -> i64 (sq/seq-len xs)) (def u () -> i64 (g 1))"),
        (S ++ " (module m2 (import sq) (export z) (impl (Seq str) (def seq-len ((xs str)) -> i64 2)) (def z () -> i64 1)) (import m2)"),
        ("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" ++ " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (sq/Seq c)) ((xs c)) -> i64 1)"),
        ("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))" ++ " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (= (sq/Elem c) i64)) ((xs c)) -> i64 1)"),
        "(module m (export C f) (trait (C a b) (f ((x a)) -> i64)))",
        "(module m (export C f) (trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1)))",
        "(module m (export C) (trait (C a b) (:type m/E) (f ((x a) (y b)) -> i64)))"
    ].

%% Module-scoped programs that extract but carry a false `ensures`: the live kernel must refute each spec theorem.
% local
xal_st_t15_mod_kernel_negs() ->
    S = xal_st_t15_msq(),
    [
        (S ++ " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))" ++ " (def f () -> i64 (ensures (= result 4)) (g 3))"),
        ("(module e (export E eqv R rv) (trait (E a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super ((E b a)) (rv ((x a) (y b)) -> i64))" ++ " (impl (E bool i64) (def eqv ((x bool) (y i64)) -> i64 5)) (impl (E i64 bool) (def eqv ((x i64) (y bool)) -> i64 9))" ++ " (impl (R i64 bool) (def rv ((x i64) (y bool)) -> i64 6))) (import e)" ++ " (def (g a b :where (R a b)) ((x a) (y b)) -> i64 (eqv y x)) (def f ((n i64)) -> i64 (ensures (= result 9)) (g n t))"),
        (S ++ " (module m2 (import sq) (export z) (impl (Seq str) (:type Elem str) (def seq-len ((xs str)) -> i64 7))" ++ " (def z ((s str)) -> i64 (ensures (= result 8)) (seq-len s))) (import m2)")
    ].

%% Extracts each module kernel negative to its own Lean file; returns `(cons ok-or-error (cons jobs keys))`.
% local
% !caps: !fs
% -spec xal_st_t15_write_mod_negs(any(), string(), any(), integer(), any(), any()) -> any().
xal_st_t15_write_mod_negs(Srcs, TmpDir, UsePre, I, Jobs, Keys) ->
    case (Srcs =:= nil orelse Srcs =:= []) of
        true -> [true | al_cons(lists:reverse(Jobs), lists:reverse(Keys))];
        false ->
            Pr = xal_parse_lisp(al_car(Srcs)),
            case al_null(al_car(Pr)) of
                true -> [al_cdr(Pr)];
                false ->
                    {values, Ok, Code, _Dc, _Lc} = xal_translate_program_opts(al_cdr(Pr), "T15ModNeg", UsePre),
                    case (Ok =:= nil orelse Ok =:= []) of
                        true -> [("T15 module kernel negative failed to extract: " ++ Code)];
                        false ->
                            Key = ("t15_mneg_" ++ al_str(I)),
                            P = (TmpDir ++ "/" ++ Key ++ ".lean"),
                            write_file(P, Code),
                            xal_st_t15_write_mod_negs(
                                al_cdr(Srcs),
                                TmpDir,
                                UsePre,
                                al_wrap((I + 1)),
                                al_cons([Key, P], Jobs),
                                al_cons(al_cons(Key, P), Keys)
                            )
                    end
            end
    end.

%% Prepares the module-scoped part of the suite: `(vec err jobs path has-model neg-keys)` with `err` nil on success.
% local
% !caps: !fs
% -spec xal_st_t15_prep_mods(string(), any()) -> any().
xal_st_t15_prep_mods(TmpDir, UsePre) ->
    Pres = xal_parse_lisp(xal_st_t15_mod_pos_src()),
    case al_null(xal_st_all_rejected_p(xal_st_t15_mod_extract_negs())) of
        true -> al_vec(["T15 module negative extraction case was not rejected"]);
        false -> case al_null(al_car(Pres)) of
            true -> al_vec([al_cdr(Pres)]);
            false -> {values, Ok, Code, _Dc, _Lc} = xal_translate_program_opts(al_cdr(Pres), "T15ModTest", UsePre),
            case (Ok =:= nil orelse Ok =:= []) of
                true -> al_vec([("T15 module positive failed to extract: " ++ Code)]);
                false ->
                    P = (TmpDir ++ "/t15_mods.lean"),
                    HasModel = case (not al_truthy(xal_str_contains_p(Code, "sorry"))) of
                        true ->
                            case al_truthy(xal_str_contains_p(Code, "theorem demo1_spec")) of
                                true ->
                                    case al_truthy(xal_str_contains_p(Code, "theorem demo2_spec")) of
                                        true ->
                                            case al_truthy(xal_str_contains_p(Code, "theorem m2_z_spec")) of
                                                true ->
                                                    xal_str_contains_p(Code, "def __xt15_impl_sqz2fseq_str_sqz2fseqz2dlen");
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end,
                    Nr = begin
                        write_file(P, Code),
                        xal_st_t15_write_mod_negs(xal_st_t15_mod_kernel_negs(), TmpDir, UsePre, 0, nil, nil)
                    end,
                    case (not (al_car(Nr) =:= true)) of
                        true -> al_vec([al_car(Nr)]);
                        false -> al_vec([nil, al_cons(["t15_mods", P], al_car(al_cdr(Nr))), P, HasModel, al_cdr(al_cdr(Nr))])
                    end
            end
        end
    end.

%% Prepares the Wave-T15 suite: the positive file (extracted program plus positive theorems), the extraction-time
%% rejections, and one file per kernel negative.
% !caps: !fs
xal_st_prep_t15(LeanBin, TmpDir, UsePre) ->
    Negs = xal_st_t15_extract_negs(),
    AllRej = xal_st_all_rejected_p(Negs),
    Pres = xal_parse_lisp(xal_st_t15_pos_src()),
    case (AllRej =:= nil orelse AllRej =:= []) of
        true -> al_vec([done, nil, "T15 negative extraction case was not rejected"]);
        false -> case al_null(al_car(Pres)) of
            true -> al_vec([done, nil, al_cdr(Pres)]);
            false -> case (LeanBin =:= nil orelse LeanBin =:= []) of
                true -> al_vec([skip]);
                false -> {values, Ok, LeanCode, Dcnt, _Lcnt} = xal_translate_program_opts(al_cdr(Pres), "T15Test", UsePre),
                case (Ok =:= nil orelse Ok =:= []) of
                    true -> al_vec([done, nil, ("T15 positive suite failed to extract: " ++ LeanCode)]);
                    false ->
                        Forms = al_cdr(Pres),
                        Rec = xal_st_t15_pred_name("config", nil, Forms),
                        Ref = xal_st_t15_pred_name("config", true, Forms),
                        Opn = xal_st_t15_pred_name("opn", nil, Forms),
                        P = (TmpDir ++ "/t15_types.lean"),
                        Full = xal_st_t15_insert(LeanCode, "T15Test", xal_st_t15_pos_thms(Rec, Ref, Opn)),
                        HasModel = case al_truthy(xal_str_contains_p(LeanCode, ("def " ++ Rec ++ " (v : AVal) : Bool"))) of
                            true ->
                                case al_truthy(xal_str_contains_p(LeanCode, "aMapNoDup v")) of
                                    true ->
                                        case al_truthy(xal_str_contains_p(
                                            LeanCode,
                                            "decide (aMapLenN v = 3 + (if aMapHasB v (AVal.sym \":timeout\") then 1 else 0))"
                                        )) of
                                            true ->
                                                case al_truthy(xal_str_contains_p(LeanCode, ("def " ++ Ref ++ " (v : AVal) : Bool"))) of
                                                    true ->
                                                        case al_truthy(xal_str_contains_p(LeanCode, "def __xt15_impl_convert_i64__bool_convert")) of
                                                            true ->
                                                                case al_truthy(xal_str_contains_p(LeanCode, "def __xt15_impl_seq_z28listz20i64z29_seqz2dlen")) of
                                                                    true ->
                                                                        case al_truthy(xal_str_contains_p(LeanCode, "def sum_seq__xt15_z28listz20i64z29")) of
                                                                            true ->
                                                                                xal_str_contains_p(LeanCode, "theorem demo4_spec");
                                                                            false -> nil
                                                                        end;
                                                                    false -> nil
                                                                end;
                                                            false -> nil
                                                        end;
                                                    false -> nil
                                                end;
                                            false -> nil
                                        end;
                                    false -> nil
                                end;
                            false -> nil
                        end,
                        NoSorrySrc = (not al_truthy(xal_str_contains_p(Full, "sorry"))),
                        Nr = begin
                            write_file(P, Full),
                            xal_st_t15_write_negs(xal_st_t15_neg_thms(Rec, Ref, Opn), LeanCode, TmpDir, 0, nil, nil)
                        end,
                        Mp = xal_st_t15_prep_mods(TmpDir, UsePre),
                        case (not al_null(al_at(Mp, 0))) of
                            true -> al_vec([done, nil, al_at(Mp, 0)]);
                            false ->
                                al_vec([
                                    run,
                                    al_cons(["t15_types", P], xal_append_fast(al_car(Nr), al_at(Mp, 1))),
                                    al_vec([P, Dcnt, xal_proper_list_len(Negs), NoSorrySrc, HasModel, al_cdr(Nr), Mp])
                                ])
                        end
                end
            end
        end
    end.

%% True when every kernel negative was refuted: non-zero exit with `simp` reducing the false claim to an unsolved
%% `False` goal, never a crash, an unknown name or a missing result.
% local
% !caps: !exec
xal_st_t15_negs_refuted_p(LeanBin, TmpDir, ResMap, Keys, UsePre) ->
    case (Keys =:= nil orelse Keys =:= []) of
        true -> true;
        false -> Ex = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, al_car(al_car(Keys)), al_cdr(al_car(Keys)), UsePre),
        Both = (al_nth(1, Ex) ++ "\n" ++ al_nth(2, Ex)),
        case (not (al_nth(0, Ex) =:= 0)) of
            true ->
                case al_truthy(xal_str_contains_p(Both, "unsolved goals")) of
                    true ->
                        case al_truthy(xal_str_contains_p(Both, "⊢ False")) of
                            true ->
                                xal_st_t15_negs_refuted_p(LeanBin, TmpDir, ResMap, al_cdr(Keys), UsePre);
                            false -> nil
                        end;
                    false -> nil
                end;
            false -> nil
        end
    end.

%% Checks the live Lean results for the Wave-T15 suite.
% !caps: (!io !exec)
xal_st_finish_t15(LeanBin, TmpDir, Prep, ResMap, UsePre) ->
    Tag = al_at(Prep, 0),
    case (Tag =:= skip) of
        true -> xal_st_skip("t15-traits-records-lean4");
        false -> case (Tag =:= done) of
            true -> xal_st_report("t15-traits-records-lean4", al_at(Prep, 1), al_at(Prep, 2));
            false -> St = al_at(Prep, 2),
            Ex = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t15_types", al_at(St, 0), UsePre),
            Out = al_nth(1, Ex),
            Err = al_nth(2, Ex),
            NoSorryAx = xal_st_no_sorry_ax_p(Out, Err),
            NoWarn = xal_st_no_warn_p(Out, Err),
            KernOk = xal_st_t15_negs_refuted_p(LeanBin, TmpDir, ResMap, al_at(St, 5), UsePre),
            Mp = al_at(St, 6),
            Mex = xal_st_get_lean_res(LeanBin, TmpDir, ResMap, "t15_mods", al_at(Mp, 2), UsePre),
            ModsOk = case (al_nth(0, Mex) =:= 0) of
                true ->
                    case al_truthy(al_at(Mp, 3)) of
                        true ->
                            case al_truthy(xal_st_no_sorry_ax_p(al_nth(1, Mex), al_nth(2, Mex))) of
                                true ->
                                    case al_truthy(xal_st_no_warn_p(al_nth(1, Mex), al_nth(2, Mex))) of
                                        true ->
                                            xal_st_t15_negs_refuted_p(LeanBin, TmpDir, ResMap, al_at(Mp, 4), UsePre);
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            Pass = case (al_nth(0, Ex) =:= 0) of
                true ->
                    case al_truthy(al_at(St, 3)) of
                        true ->
                            case al_truthy(NoSorryAx) of
                                true ->
                                    case al_truthy(NoWarn) of
                                        true ->
                                            case al_truthy(al_at(St, 4)) of
                                                true ->
                                                    case al_truthy(KernOk) of true -> ModsOk; false -> nil end;
                                                false -> nil
                                            end;
                                        false -> nil
                                    end;
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            xal_st_report(
                "t15-traits-records-lean4",
                Pass,
                case al_truthy(Pass) of
                    true -> ("exit=0 sorry=0 warnings=0 defuns=" ++ al_str(al_at(St, 1)) ++ " rejected=" ++ al_str(al_at(St, 2)) ++ " kernel_refuted=" ++ al_str(xal_proper_list_len(al_at(St, 5))) ++ " positive_theorems=10" ++ " module_rejected=" ++ al_str(xal_proper_list_len(xal_st_t15_mod_extract_negs())) ++ " module_kernel_refuted=" ++ al_str(xal_proper_list_len(al_at(Mp, 4))));
                    false ->
                        ("rc=" ++ al_str(al_nth(0, Ex)) ++ " warn_ok=" ++ case al_truthy(NoWarn) of
                    true -> "t";
                    false -> "nil"
                end ++ " has_model=" ++ case al_truthy(al_at(St, 4)) of
                    true -> "t";
                    false -> "nil"
                end ++ " kernel_refuted=" ++ case al_truthy(KernOk) of
                    true -> "t";
                    false -> "nil"
                end ++ " mods_ok=" ++ case al_truthy(ModsOk) of
                    true -> "t";
                    false -> "nil"
                end ++ " mods_rc=" ++ al_str(al_nth(0, Mex)) ++ " mods_err=" ++ al_nth(2, Mex) ++ " err=" ++ Err ++ " out=" ++ Out)
                end
            )
        end
    end.

%% Alien semantics helpers

al_truthy(nil) -> false;
al_truthy(false) -> false;
al_truthy(_) -> true.

al_wrap(X) when is_integer(X) ->
    ((X + (1 bsl 60)) band ((1 bsl 61) - 1)) - (1 bsl 60).

al_vec(Xs) -> {al_vec, Xs}.

al_at(nil, _) -> nil;
al_at({al_vec, L}, I) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L);
al_at(L, I) when is_list(L) ->
    Len = length(L),
    K = case I < 0 of true -> Len + I; false -> I end,
    lists:nth(K + 1, L).

al_map_get_or(M, K, D) when is_map(M) ->
    case maps:find(K, M) of
        {ok, V} -> V;
        error -> D
    end;
al_map_get_or(_, _, _) -> erlang:error(badarg).

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_sub({al_vec, L}, I, J) -> {al_vec, lists:sublist(L, I + 1, J - I)};
al_sub(L, I, J) when is_list(L) -> lists:sublist(L, I + 1, J - I).

al_nth(I, L) when is_list(L), I >= 0 ->
    case I < length(L) of
        true -> lists:nth(I + 1, L);
        false -> nil
    end;
al_nth(_, _) -> nil.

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

