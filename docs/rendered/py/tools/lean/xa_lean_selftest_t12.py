# [Alien pure view (python) | 12 fns, 0 structs | 4 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]

# The Wave-T12 positive program: every construct the SPEC requires proven, including its
# headline closed-singleton-symbol-union `case` and the untouched literal length index.
# local
def xal_st_t12_pos_src():
    return ("(type Method (or 'get 'post 'put 'delete))\n" + "(def code ((m Method)) -> i64 (ensures (>= result 200))\n" + "  (case m ((get) 200) ((post) 201) ((put) 200) ((delete) 204)))\n" + "(type Ok 'ok)\n" + "(def okid ((x Ok)) -> Ok x)\n" + "(def mixed ((x (or 'ok str))) -> i64 0)\n" + "(def catchall ((m Method)) -> i64 (ensures (>= result 0)) (case m ((get) 1) (t 0)))\n" + "(def pairkeys ((m Method)) -> i64 (ensures (>= result 1)) (case m ((get post) 1) (t 2)))\n" + "(type Port (i64 pv (and (>= pv 1) (<= pv 65535))))\n" + "(type Port2 (i64 pv (>= pv 1) (<= pv 65535)))\n" + "(type PrivPort (Port2 q (<= q 1023)))\n" + "(type NonEmptyStr (str s (> (string-length s) 0)))\n" + "(type NonNeg (i64 n (>= n 0)))\n" + "(def clamp1 ((x Port)) -> Port x)\n" + "(def clamp2 ((x Port2)) -> Port2 x)\n" + "(def privok ((x PrivPort)) -> Port2 x)\n" + "(struct Endpoint (host NonEmptyStr) (port Port2))\n" + "(struct Interval (lo i64) (hi (i64 h (>= h 0))))\n" + "(data Bounds (Range (lo NonNeg) (hi NonNeg)))\n" + "(def mkep ((h NonEmptyStr) (p Port2)) -> Endpoint (make-Endpoint h p))\n" + "(def epport ((e Endpoint)) -> Port2 (Endpoint-port e))\n" + "(def epdown ((e Endpoint)) -> i64 (ensures (>= result 1)) (Endpoint-port e))\n" + "(def mkiv ((h NonNeg)) -> Interval (make-Interval 0 h))\n" + "(def ivhi ((v Interval)) -> i64 (ensures (>= result 0)) (Interval-hi v))\n" + "(def setport ((e Endpoint) (p Port2)) -> Endpoint (Endpoint-with-port e p))\n" + "(def mkb ((a NonNeg) (b NonNeg)) -> Bounds (Range a b))\n" + "(def (at2 N) ((a (i64-vec N)) (b (i64-vec N)) (i i64))\n" + "  -> int (requires (and (>= i 0) (< i (i64-vec-len a))))\n" + "  (ensures (= result (i64-vec-ref b i))) (i64-vec-ref b i))\n" + "(def (copyv N) ((a (i64-vec N))) -> (i64-vec N) a)\n" + "(def (u8at N) ((a (u8-vec N)) (b (u8-vec N)) (i i64)) -> i64\n" + "  (requires (and (>= i 0) (< i (u8-vec-len a)))) (ensures (>= result 0)) (u8-vec-ref b i))\n" + "(def (fok N) ((a (f64-vec N)) (b (f64-vec N))) -> i64 (ensures (= result 0)) 0)\n" + "(def (f32ok N) ((a (f32-vec N))) -> i64 (ensures (= result 0)) 0)\n" + "(type P (i64 p (>= p 1)))\n" + "(def pid1 ((x P)) -> i64 (ensures (>= result 1)) x)\n" + "(module t12m (export R pid2)\n" + "  (type R (i64 r (>= r 1)))\n" + "  (def pid2 ((x R)) -> i64 (ensures (>= result 1)) x))\n" + "(type MixAl (or 'ok str))\n" + "(def mixal ((x MixAl)) -> i64 (fx+ 1 2))\n" + "(type Meth2 Method)\n" + "(def code2 ((m Meth2)) -> i64 (ensures (>= result 200)) (case m ((get) 200) (t 200)))\n" + "(type MyI i64)\n" + "(struct Boxed (hi (MyI h (>= h 0))))\n" + "(def mkboxed ((h NonNeg)) -> Boxed (make-Boxed h))\n" + "(def litv ((a (i64-vec 4)) (i i64)) -> i64 (requires (and (>= i 0) (< i 4))) (i64-vec-ref a i))\n" + "(def callsym () -> Ok (okid 'ok))\n" + "(def calllit ((y i64)) -> i64 (ensures (>= result 200)) (code 'post))\n" + "(def callbr ((y i64)) -> i64 (ensures (>= result 200)) (code (if (fx> y 0) 'get 'delete)))\n" + "(type M3 (or 'get 'post 'put))\n" + "(def fnarrow1 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq x 'get) 0 (case x ((post) 2) ((put) 3))))\n" + "(def fnarrow2 ((x M3)) -> i64 (ensures (>= result 0)) (if (eq 'get x) 0 (case x ((post) 2) ((put) 3))))\n" + "(def fnarrow3 ((x M3)) -> i64 (ensures (>= result 0)) (if (equal x 'get) 0 (case x ((post) 2) ((put) 3))))\n" + "(def fnarrow4 ((x M3)) -> i64 (ensures (>= result 0)) (if (not (eq x 'get)) (case x ((post) 2) ((put) 3)) 0))\n" + "(def fnarrow5 ((x M3)) -> i64 (ensures (>= result 1)) (cond ((eq x 'get) 1) ((eq x 'post) 2) (t (case x ((put) 3)))))\n" + "(def optp1 ((p (? Port))) -> i64 (ensures (>= result 0)) (if (null p) 0 p))\n" + "(def optp2 ((x i64)) -> (? Port) (if (and (>= x 1) (<= x 65535)) x nil))\n" + "(type Q2 (i64 p (<= p 10)))\n" + "(def pqsum ((x P) (y Q2)) -> int (ensures (and (>= x 1) (<= y 10))) (+ x y))\n" + "(type PSub (P p (<= p 10)))\n" + "(def psub1 ((x PSub)) -> i64 (ensures (and (>= result 1) (<= result 10))) x)\n" + "(def (idveci N) ((v (vec i64 N))) -> (vec i64 N) v)\n" + "(def (idveca a N) ((v (vec a N))) -> (vec a N) v)\n" + "(def (pickveca a N) ((x (vec a N)) (y (vec a N))) -> (vec a N) y)\n" + "(def (idi32 N) ((v (i32-vec N))) -> (i32-vec N) v)\n" + "(def (idu8 N) ((v (u8-vec N))) -> (u8-vec N) v)\n" + "(def main () -> i64 (ensures (>= result 200)) (calllit 1))\n")

# Wave-T12 programs that must FAIL CLOSED at extraction: a construct the model cannot discharge
# is rejected with a clear message, never accepted vacuously.
# local
def xal_st_t12_extract_negs():
    return [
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
        "(def f ((xs (list (i64 p (> p 0))))) -> i64 (ensures (> result 0)) 1)",
        "(struct Foo (a i64)) (type Bad (i64 Foo (> Foo 0))) (def f ((x Bad)) -> i64 x)",
        "(type Bad (i64 len (> len 0))) (def f ((x Bad)) -> i64 x)",
        "(type P (P p (> p 0)))",
        "(type Prt (i64 pv (>= pv 1))) (struct Ep (port Prt)) (def bad ((e Ep)) -> any (put e 0 99))",
        "(def (oobx N) ((a (i64-vec N)) (i i64)) -> int (requires (>= i 0)) (i64-vec-ref a i))",
        "(type M3 (or 'get 'post 'put)) (def badfn ((x M3)) -> i64 (if (eq x 'get) 0 (case x ((post) 2))))",
        "(def badoptbool ((x i64)) -> (? bool) (ensures (not (null result))) (> x 5))"
    ]

# Wave-T12 programs that must extract cleanly and then be REFUTED by the live Lean 4.36.0 kernel.
# local
def xal_st_t12_kernel_negs():
    return [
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

# Prepares the Wave-T12 suite: the positive file, the fail-closed rejections, and the programs
# whose deliberately false contracts the live kernel must refute.
# local
# !caps: !fs
def xal_st_prep_t12(lean_bin, tmp_dir, use_pre):
    negs = xal_st_t12_extract_negs()
    all_rej = xal_st_all_rejected_p(negs)
    rej_cnt = xal_proper_list_len(negs)
    pres = xal_parse_lisp(xal_st_t12_pos_src())
    if (all_rej is None):
        return [sym("done"), None, "T12 negative extraction case was not rejected"]
    elif (head(pres) is None):
        return [sym("done"), None, tail(pres)]
    elif (lean_bin is None):
        return [sym("skip")]
    else:
        ok, lean_code, dcnt, _lcnt = xal_translate_program_opts(tail(pres), "T12TypesTest", use_pre)
        if (ok is None):
            return [sym("done"), None, ("T12 positive suite failed to extract: " + lean_code)]
        else:
            p = (tmp_dir + "/t12_types.lean")
            thms = xal_st_count_occ(lean_code, "\ntheorem ", 0, 0)
            has_model = (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            (
                                                (
                                                    (
                                                        (
                                                            (
                                                                (
                                                                    (
                                                                        (
                                                                            (
                                                                                (
                                                                                    (
                                                                                        (
                                                                                            (
                                                                                                (
                                                                                                    (
                                                                                                        (
                                                                                                            (
                                                                                                                (
                                                                                                                    (
                                                                                                                        (
                                                                                                                            (
                                                                                                                                (
                                                                                                                                    (
                                                                                                                                        (
                                                                                                                                            xal_str_contains_p(lean_code, "def litv_typed")
                                                                                                                                            if al_truthy(xal_str_contains_p(lean_code, "(code_typed (AVal.sym \"post\"))"))
                                                                                                                                            else None
                                                                                                                                        )
                                                                                                                                        if al_truthy(xal_str_contains_p(lean_code, "(okid_typed (AVal.sym \"ok\"))"))
                                                                                                                                        else None
                                                                                                                                    )
                                                                                                                                    if al_truthy(xal_str_contains_p(lean_code, "theorem main_spec"))
                                                                                                                                    else None
                                                                                                                                )
                                                                                                                                if al_truthy(xal_str_contains_p(lean_code, "theorem callbr_spec"))
                                                                                                                                else None
                                                                                                                            )
                                                                                                                            if al_truthy(xal_str_contains_p(lean_code, "theorem calllit_spec"))
                                                                                                                            else None
                                                                                                                        )
                                                                                                                        if al_truthy(xal_str_contains_p(lean_code, "theorem callsym_spec"))
                                                                                                                        else None
                                                                                                                    )
                                                                                                                    if al_truthy(xal_str_contains_p(lean_code, "theorem f32ok_spec"))
                                                                                                                    else None
                                                                                                                )
                                                                                                                if al_truthy(xal_str_contains_p(lean_code, "theorem fok_spec"))
                                                                                                                else None
                                                                                                            )
                                                                                                            if al_truthy(xal_str_contains_p(lean_code, "theorem u8at_spec"))
                                                                                                            else None
                                                                                                        )
                                                                                                        if al_truthy(xal_str_contains_p(lean_code, "theorem copyv_spec"))
                                                                                                        else None
                                                                                                    )
                                                                                                    if al_truthy(xal_str_contains_p(lean_code, "theorem mkboxed_spec"))
                                                                                                    else None
                                                                                                )
                                                                                                if al_truthy(xal_str_contains_p(lean_code, "theorem code2_spec"))
                                                                                                else None
                                                                                            )
                                                                                            if al_truthy(xal_str_contains_p(lean_code, "def mixal "))
                                                                                            else None
                                                                                        )
                                                                                        if al_truthy(xal_str_contains_p(lean_code, "theorem t12m_pid2_spec"))
                                                                                        else None
                                                                                    )
                                                                                    if al_truthy(xal_str_contains_p(lean_code, "theorem pid1_spec"))
                                                                                    else None
                                                                                )
                                                                                if al_truthy(xal_str_contains_p(lean_code, "theorem at2_spec"))
                                                                                else None
                                                                            )
                                                                            if al_truthy(xal_str_contains_p(lean_code, "theorem mkb_spec"))
                                                                            else None
                                                                        )
                                                                        if al_truthy(xal_str_contains_p(lean_code, "theorem setport_spec"))
                                                                        else None
                                                                    )
                                                                    if al_truthy(xal_str_contains_p(lean_code, "theorem ivhi_spec"))
                                                                    else None
                                                                )
                                                                if al_truthy(xal_str_contains_p(lean_code, "theorem mkiv_spec"))
                                                                else None
                                                            )
                                                            if al_truthy(xal_str_contains_p(lean_code, "theorem epdown_spec"))
                                                            else None
                                                        )
                                                        if al_truthy(xal_str_contains_p(lean_code, "theorem epport_spec"))
                                                        else None
                                                    )
                                                    if al_truthy(xal_str_contains_p(lean_code, "theorem mkep_spec"))
                                                    else None
                                                )
                                                if al_truthy(xal_str_contains_p(lean_code, "theorem privok_spec"))
                                                else None
                                            )
                                            if al_truthy(xal_str_contains_p(lean_code, "theorem clamp2_spec"))
                                            else None
                                        )
                                        if al_truthy(xal_str_contains_p(lean_code, "theorem clamp1_spec"))
                                        else None
                                    )
                                    if al_truthy(xal_str_contains_p(lean_code, "theorem pairkeys_spec"))
                                    else None
                                )
                                if al_truthy(xal_str_contains_p(lean_code, "theorem catchall_spec"))
                                else None
                            )
                            if al_truthy(xal_str_contains_p(lean_code, "theorem okid_spec"))
                            else None
                        )
                        if al_truthy(xal_str_contains_p(lean_code, "__xal_var_m = (AVal.sym \"put\")"))
                        else None
                    )
                    if al_truthy(xal_str_contains_p(lean_code, "__xal_var_m = (AVal.sym \"delete\")"))
                    else None
                )
                if al_truthy(xal_str_contains_p(lean_code, "theorem code_spec"))
                else None
            )
            no_false_key = al_bool((not al_truthy(xal_str_contains_p(lean_code, "inductive Method"))))
            no_sorry_src = al_bool((not al_truthy(xal_str_contains_p(lean_code, "sorry"))))
            nr = (write_file(p, lean_code), xal_st_prep_neg_batches(xal_st_t12_kernel_negs(), tmp_dir, "T12Neg", 0, None, None))[-1]
            return [
                sym("run"),
                cons(["t12_types", p], head(nr)),
                [p, dcnt, rej_cnt, no_sorry_src, has_model, thms, tail(nr), no_false_key]
            ]

# Checks the live Lean 4.36.0 results for the Wave-T12 suite: singleton symbol unions, polymorphic
# length-indexed vectors and refinement invariants proved with 0 sorry and 0 warnings, every
# fail-closed case rejected at extraction, and every false contract refuted by the kernel.
# local
# !caps: (!io !exec)
def xal_st_finish_t12(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    if al_eq(tag, sym("skip")):
        return xal_st_skip("t12-symunion-vlen-refine-lean4")
    elif al_eq(tag, sym("done")):
        return xal_st_report("t12-symunion-vlen-refine-lean4", al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        p = al_at(st, 0)
        dcnt = al_at(st, 1)
        rej_cnt = al_at(st, 2)
        no_sorry_src = al_at(st, 3)
        has_model = al_at(st, 4)
        thms = al_at(st, 5)
        nkeys = al_at(st, 6)
        no_false_key = al_at(st, 7)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t12_types", p, use_pre)
        rc = nth(0, ex)
        out = nth(1, ex)
        err = nth(2, ex)
        no_sorry_ax = xal_st_no_sorry_ax_p(out, err)
        no_warn = xal_st_no_warn_p(out, err)
        kern_ok = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, nkeys, use_pre)
        pass_ = (
            (
                (
                    (
                        ((kern_ok if al_truthy(no_false_key) else None) if al_truthy(has_model) else None)
                        if al_truthy(no_warn)
                        else None
                    )
                    if al_truthy(no_sorry_ax)
                    else None
                )
                if al_truthy(no_sorry_src)
                else None
            )
            if al_num_eq(rc, 0)
            else None
        )
        return xal_st_report(
            "t12-symunion-vlen-refine-lean4",
            pass_,
            (
                ("exit=0 sorry=0 warnings=0 theorems=" + str(thms) + " defuns=" + str(dcnt) + " rejected=" + str(rej_cnt) + " kernel_refuted=" + str(xal_proper_list_len(xal_st_t12_kernel_negs())))
                if al_truthy(pass_)
                else ("rc=" + str(rc) + " warn_ok=" + ("t" if al_truthy(no_warn) else "nil") + " has_model=" + ("t" if al_truthy(has_model) else "nil") + " no_false_key=" + ("t" if al_truthy(no_false_key) else "nil") + " kernel_refuted=" + ("t" if al_truthy(kern_ok) else "nil") + " err=" + err + " out=" + out)
            )
        )

# Shared declarations of the Wave-T14 programs: a refined alias, a closed symbol union, a refined
# string alias, and a generic two-variant result type.
# local
def xal_st_t14_prelude() -> str:
    return ("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n" + "(type Verb (or 'get 'post))\n" + "(data (Result a e) (Good (val a)) (Bad (err e)))\n" + "(def verb-code ((v Verb)) -> i64 (case v ((get) 1) ((post) 2)))\n")

# The Wave-T14 positive program: refined-alias, inline, string and symbol-union payloads, wildcard,
# nested, generic, constructor-built and module-qualified binders, all proved from the ADT model.
# local
def xal_st_t14_pos_src() -> str:
    return (xal_st_t14_prelude() + "(type NE (str s (> (string-length s) 0)))\n" + "(data Res (Err (v Verb)))\n" + "(def rc ((r Res)) -> i64 (match r ((Err v) (verb-code v))))\n" + "(data Ep (Tcp (port Port)) (No))\n" + "(def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))\n" + "(def plret ((e Ep)) -> Port (match e ((Tcp p) p) ((No) 80)))\n" + "(def plw ((e Ep)) -> i64 (ensures (>= result 0)) (match e ((Tcp _) 1) ((No) 0)))\n" + "(data Iv (R (lo i64) (hi (i64 h (>= h 0)))))\n" + "(def ivm ((v Iv)) -> i64 (ensures (>= result 0)) (match v ((R a b) b)))\n" + "(data Span (SpanRange (lo Port) (hi Port)))\n" + "(def plo ((s Span)) -> i64 (ensures (>= result 1)) (match s ((SpanRange lo hi) lo)))\n" + "(data Wrapped (Wrap (inner Span)))\n" + "(def nested-port ((w Wrapped)) -> i64 (ensures (>= result 1)) (match w ((Wrap (SpanRange _ p)) p)))\n" + "(def mkw ((a Port) (b Port)) -> Wrapped (Wrap (SpanRange a b)))\n" + "(def usemk () -> i64 (ensures (>= result 1)) (match (mkw 80 443) ((Wrap (SpanRange a _)) a)))\n" + "(data Hst (Host (hn NE)))\n" + "(def hl ((x Hst)) -> i64 (ensures (>= result 1)) (match x ((Host h) (string-length h))))\n" + "(def generic-port ((r (Result Port str))) -> i64 (ensures (>= result 1)) (match r ((Good p) p) ((Bad _) 1)))\n" + "(def generic-verb ((r (Result i64 Verb))) -> i64 (match r ((Good _) 2) ((Bad v) (verb-code v))))\n" + "(def make-generic ((p Port)) -> (Result Port str) (Good p))\n" + "(def rebuild ((e Ep)) -> (Result Port str) (match e ((Tcp p) (Good p)) ((No) (Bad \"none\"))))\n" + "(def epeq ((a Ep) (b Ep)) -> i64 (if (equal a b) 1 0))\n" + "(module t14m (export MCap MYes MNo inside)\n" + "  (type InPort (i64 p (>= p 1)))\n" + "  (data MCap (MYes (port InPort)) (MNo))\n" + "  (def inside ((r MCap)) -> i64 (ensures (>= result 1)) (match r ((MYes p) p) ((MNo) 1))))\n" + "(module t14n (import t14m) (export outside)\n" + "  (def outside ((r t14m/MCap)) -> i64 (ensures (>= result 1))\n" + "    (match r ((t14m/MYes p) p) ((t14m/MNo) 1))))\n")

# Wave-T14 programs that must FAIL CLOSED at extraction: a forged proof marker, an untyped
# scrutinee, a forged value cast from `any`, an untyped caller, a refined container element, the unextracted
# construction paths (C1 top-level calls, C2 untyped or effectful forgery), and the merge-review triggers
# (tparam-shadowed symbol union, generic constructors, refined structs and calls at top level, `:after`, `vec-set`).
# local
def xal_st_t14_extract_negs() -> list[str]:
    pre = xal_st_t14_prelude()
    ep = "(data Ep (Tcp (port Port)) (No)) (def pl ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))"
    gp = "(def generic-port ((r (Result Port str))) -> i64 (ensures (>= result 1)) (match r ((Good p) p) ((Bad _) 1)))"
    return [
        (pre + gp + " (generic-port (Good (- 0 5)))"),
        (pre + ep + " (pl (Tcp (- 0 5)))"),
        (pre + ep + " (Tcp (- 0 5))"),
        (pre + ep + " (def- forge () (Tcp (- 0 5))) (def use () -> i64 (ensures (>= result 1)) (pl (forge)))"),
        (pre + ep + " (def- forge () (Tcp (- 0 5))) (pl (forge))"),
        (pre + ep + " (def- forge () !io (pl (Tcp (- 0 5))))"),
        (pre + "(struct S (r (Result Port str))) (def- mk () (make-S (Good (- 0 5))))"),
        (pre + "(struct S (r (Result Port str)))" + " (def g ((s S)) -> i64 (ensures (>= result 1)) (match (S-r s) ((Good p) p) ((Bad _) 1)))" + " (g (make-S (Good (- 0 5))))"),
        "(type a (or 'get 'post)) (data (G a) (Mk (v a))) (def use ((g (G sym))) -> i64 (ensures (<= result 2)) (match g ((Mk v) (case v ((get) 1) ((post) 2) (else 99)))))",
        (pre + gp + " (def mkbad () -> (Result Port str) (let ((v (vec (- 0 5)))) (Good (vec-ref v 0))))"),
        (pre + gp + " (def (wrap a) ((x a)) -> (Result a str) (Good x)) (def mkbad () -> (Result Port str) (wrap (- 0 5)))"),
        (pre + gp + " (def- forge () (Good (- 0 5)))"),
        (pre + gp + " (Good (- 0 5))"),
        (pre + "(struct Box (port Port)) (def get-p ((b Box)) -> i64 (ensures (>= result 1)) (Box-port b)) (get-p (make-Box (- 0 5)))"),
        (pre + "(struct Box (port Port)) (def ok-box () -> Box (make-Box 80))" + " (def get-p ((b Box)) -> i64 (ensures (>= result 1)) (Box-port b)) (get-p (Box-with-port (ok-box) (- 0 5)))"),
        (pre + "(def pq ((p Port)) -> i64 (ensures (>= result 1)) p) (pq (- 0 5))"),
        (pre + ep + " (def main () -> i64 (!io !actors) (recv-match ('never 0) ((:after (progn (print (pl (Tcp (- 0 5)))) 0)) 0)))"),
        (pre + ep + " (def- tamper (e) (vec-set e 1 (- 0 5)))"),
        (pre + "(def pick ((v (vec (Result Port str)))) -> (Result Port str) (vec-ref v 0))"),
        "(data D (A (x (__xat_match_field i64 q (>= q 1))))) (def f ((d D)) -> i64 (ensures (>= result 1)) (match d ((A x) x)))",
        (pre + "(data Ep (Tcp (port Port)) (No)) (def f ((e any)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) (_ 1)))"),
        (pre + "(data Ep (Tcp (port Port)) (No)) (def- cast ((v any)) -> Ep v)" + " (def f ((x any)) -> i64 (ensures (>= result 1)) (match (cast x) ((Tcp p) p) ((No) 1)))"),
        (pre + "(data Ep (Tcp (port Port)) (No)) (def g ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))" + " (def- cast ((v any)) -> Ep v) (def f ((x any)) -> i64 (g (cast x)))"),
        (pre + "(def f ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-ref v 0))"),
        (pre + "(def g ((r (Result Port str))) -> i64 (ensures (>= result 1)) (match r ((Good p) p) ((Bad _) 1)))" + " (def h ((x any)) -> i64 (g x))")
    ]

# Wave-T14 programs that must extract and then be REFUTED by the live kernel: a binder proves
# exactly its own variant's invariant, never another variant's, a plain field's or a shadow's.
# local
def xal_st_t14_kernel_negs() -> list[str]:
    pre = xal_st_t14_prelude()
    return [
        (pre + "(data Ep (Tcp (port Port)) (No)) (def wrong ((e Ep)) -> i64 (ensures (>= result 99999)) (match e ((Tcp p) p) ((No) 1)))"),
        "(data Ep (Tcp (port i64)) (No)) (def wrong ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) p) ((No) 1)))",
        (pre + "(data D (A (x Port)) (B (x i64))) (def wrong ((d D)) -> i64 (ensures (>= result 1)) (match d ((B x) x) ((A x) x)))"),
        (pre + "(data D (A (x Port)) (B (x i64))) (def wrong ((d D)) -> i64 (ensures (>= result 1)) (match d ((or (A x) (B x)) x)))"),
        (pre + "(data Ep (Tcp (port Port)) (No)) (def wrong ((e Ep)) -> i64 (ensures (>= result 1)) (match e ((Tcp p) (let ((p (- 0 5))) p)) ((No) 1)))"),
        (pre + "(data Ep (Tcp (port Port)) (No)) (def wrong ((a i64)) -> Ep (Tcp a))"),
        (pre + "(data Ep (Tcp (port Port)) (No)) (def wrong ((e Ep)) -> Port (match e ((Tcp p) (- p 1)) ((No) 80)))"),
        (pre + "(def wrong ((r (Result i64 str))) -> i64 (ensures (>= result 1)) (match r ((Good v) v) ((Bad _) 1)))"),
        (pre + "(def wrong ((p i64)) -> (Result Port str) (Good p))"),
        (pre + "(def wrong ((r (Result i64 Verb))) -> i64 (ensures (>= result 2)) (match r ((Good _) 2) ((Bad v) (verb-code v))))"),
        (pre + "(data Res (Err (v Verb))) (def wrong () -> Res (Err 'delete))"),
        (pre + "(data Ep (Tcp (port Port)) (No)) (def wrong () -> Ep (let ((e (Tcp (- 0 5)))) e))"),
        (pre + "(struct S (r (Result Port str))) (def wrong () -> S (make-S (Good (- 0 5))))"),
        "(type a (i64 p (>= p 100))) (data (G a) (Mk (v a))) (def wrong ((g (G i64))) -> i64 (ensures (>= result 100)) (match g ((Mk v) v)))",
        "(data Iv (R (lo i64) (hi (i64 h (>= h 0))))) (def wrong ((v Iv)) -> i64 (ensures (>= result 0)) (match v ((R a b) a)))"
    ]

# The extracted model must show the proof-carrying representation and every expected theorem.
# local
def xal_st_t14_model_p(lean_code: str) -> bool:
    return xal_list_all_p(
        (lambda s: xal_str_contains_p(lean_code, s)),
        [
            "(Subtype (α := Int) (fun __xal_var_p => (__xal_var_p ≥ 1 ∧ __xal_var_p ≤ 65535)))",
            "(Subtype (α := AVal)",
            "_h_t14__xal_var_p⟩",
            "def rc_typed",
            "theorem pl_spec",
            "theorem plret_spec",
            "theorem plw_spec",
            "theorem ivm_spec",
            "theorem plo_spec",
            "theorem nested_port_spec",
            "theorem mkw_spec",
            "theorem usemk_spec",
            "theorem hl_spec",
            "theorem generic_port_spec",
            "def generic_verb_typed",
            "def make_generic_typed",
            "def rebuild_typed",
            "theorem t14m_inside_spec",
            "theorem t14n_outside_spec"
        ]
    )

# Prepares the Wave-T14 suite: the positive file, the fail-closed rejections and the kernel negatives.
# local
# !caps: !fs
def xal_st_prep_t14(lean_bin, tmp_dir, use_pre):
    negs = xal_st_t14_extract_negs()
    pres = xal_parse_lisp(xal_st_t14_pos_src())
    if (xal_st_all_rejected_p(negs) is None):
        return [sym("done"), None, "T14 negative extraction case was not rejected"]
    elif (head(pres) is None):
        return [sym("done"), None, tail(pres)]
    elif (lean_bin is None):
        return [sym("skip")]
    else:
        ok, lean_code, dcnt, _lcnt = xal_translate_program_opts(tail(pres), "T14MatchTest", use_pre)
        if (ok is None):
            return [sym("done"), None, ("T14 positive suite failed to extract: " + lean_code)]
        else:
            p = (tmp_dir + "/t14_match.lean")
            thms = xal_st_count_occ(lean_code, "\ntheorem ", 0, 0)
            good = (
                al_bool((not al_truthy(xal_str_contains_p(lean_code, "sorry"))))
                if al_truthy(xal_st_t14_model_p(lean_code))
                else None
            )
            nr = (write_file(p, lean_code), xal_st_prep_neg_batches(xal_st_t14_kernel_negs(), tmp_dir, "T14Neg", 0, None, None))[-1]
            return [
                sym("run"),
                cons(["t14_match", p], head(nr)),
                [p, dcnt, xal_proper_list_len(negs), good, thms, tail(nr)]
            ]

# Checks the live Lean results for the Wave-T14 suite: 0 sorry, 0 warnings, standard axioms only,
# every fail-closed case rejected at extraction and every false claim refuted by the kernel.
# local
# !caps: (!io !exec)
def xal_st_finish_t14(lean_bin, tmp_dir, prep, res_map, use_pre):
    tag = al_at(prep, 0)
    name = "t14-match-binders-lean4"
    if al_eq(tag, sym("skip")):
        return xal_st_skip(name)
    elif al_eq(tag, sym("done")):
        return xal_st_report(name, al_at(prep, 1), al_at(prep, 2))
    else:
        st = al_at(prep, 2)
        ex = xal_st_get_lean_res(lean_bin, tmp_dir, res_map, "t14_match", al_at(st, 0), use_pre)
        rc = nth(0, ex)
        out = nth(1, ex)
        err = nth(2, ex)
        no_warn = xal_st_no_warn_p(out, err)
        kern_ok = xal_st_ta_negs_refuted_p(lean_bin, tmp_dir, res_map, al_at(st, 5), use_pre)
        pass_ = (
            (
                (
                    (kern_ok if al_truthy(no_warn) else None)
                    if al_truthy(xal_st_no_sorry_ax_p(out, err))
                    else None
                )
                if al_truthy(al_at(st, 3))
                else None
            )
            if al_num_eq(rc, 0)
            else None
        )
        return xal_st_report(
            name,
            pass_,
            (
                ("exit=0 sorry=0 warnings=0 theorems=" + str(al_at(st, 4)) + " defuns=" + str(al_at(st, 1)) + " rejected=" + str(al_at(st, 2)) + " kernel_refuted=" + str(xal_proper_list_len(xal_st_t14_kernel_negs())))
                if al_truthy(pass_)
                else ("rc=" + str(rc) + " warn_ok=" + ("t" if al_truthy(no_warn) else "nil") + " model=" + ("t" if al_truthy(al_at(st, 3)) else "nil") + " kernel_refuted=" + ("t" if al_truthy(kern_ok) else "nil") + " err=" + err + " out=" + out)
            )
        )

