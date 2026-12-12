% [Alien pure view (erlang) | 17 fns, 0 structs | 5 effectful]
% effects: sys-exec=6
-module(alien_mod).
-export([xar_st_sk_balanced_p/1, xar_st_swift/1, xar_st_kotlin/1]).

%% Skip a double-quoted string literal in Swift/Kotlin source, handling backslash escapes.
% local
% -spec xar_st_sk_skip_str(string(), integer(), integer()) -> integer().
xar_st_sk_skip_str(S, I, N) ->
    case (I >= N) of
        true -> -1;
        false -> case (al_at(S, I) =:= 92) of
            true -> xar_st_sk_skip_str(S, al_wrap((I + 2)), N);
            false -> case (al_at(S, I) =:= 34) of
                true -> al_wrap((I + 1));
                false -> xar_st_sk_skip_str(S, al_wrap((I + 1)), N)
            end
        end
    end.

%% Skip a backtick-quoted Swift/Kotlin identifier, returning -1 if unterminated.
% local
% -spec xar_st_sk_skip_bt(string(), integer(), integer()) -> integer().
xar_st_sk_skip_bt(S, I, N) ->
    case (I >= N) of
        true -> -1;
        false -> case (al_at(S, I) =:= 96) of
            true -> al_wrap((I + 1));
            false -> case (al_at(S, I) =:= 10) of
                true -> -1;
                false -> xar_st_sk_skip_bt(S, al_wrap((I + 1)), N)
            end
        end
    end.

%% Skip a nestable `/* ... */` block comment in Swift/Kotlin, returning -1 if unterminated.
% local
% -spec xar_st_sk_skip_blk(string(), integer(), integer(), integer()) -> integer().
xar_st_sk_skip_blk(S, I, N, Depth) ->
    case (Depth =< 0) of
        true -> I;
        false -> case (al_wrap((I + 1)) >= N) of
            true -> -1;
            false -> case ((al_at(S, I) =:= 47) andalso (al_at(S, al_wrap((I + 1))) =:= 42)) of
                true -> xar_st_sk_skip_blk(S, al_wrap((I + 2)), N, al_wrap((Depth + 1)));
                false -> case ((al_at(S, I) =:= 42) andalso (al_at(S, al_wrap((I + 1))) =:= 47)) of
                    true -> xar_st_sk_skip_blk(S, al_wrap((I + 2)), N, al_wrap((Depth - 1)));
                    false -> xar_st_sk_skip_blk(S, al_wrap((I + 1)), N, Depth)
                end
            end
        end
    end.

%% Skip a `// ...` line comment to the next newline or EOF.
% local
% -spec xar_st_sk_skip_line(string(), integer(), integer()) -> integer().
xar_st_sk_skip_line(S, I, N) ->
    Nl = bytes_find_byte(S, I, 10),
    case (Nl < 0) of
        true -> N;
        false -> al_wrap((Nl + 1))
    end.

%% Scan Swift/Kotlin source verifying balanced `()`, `[]`, `{}` delimiters outside strings, backticks, and comments.
% local
% -spec xar_st_sk_bal_loop(string(), integer(), integer(), any()) -> boolean().
xar_st_sk_bal_loop(S, I, N, Stk) ->
    case (I >= N) of
        true -> (Stk =:= nil orelse Stk =:= []);
        false ->
            Cc = al_at(S, I),
            case (Cc =:= 0) of
                true -> nil;
                false -> case (Cc =:= 34) of
                    true -> Nxt = xar_st_sk_skip_str(S, al_wrap((I + 1)), N),
                    case (Nxt < 0) of
                        true -> nil;
                        false -> xar_st_sk_bal_loop(S, Nxt, N, Stk)
                    end;
                    false -> case (Cc =:= 96) of
                        true -> Nxt_1 = xar_st_sk_skip_bt(S, al_wrap((I + 1)), N),
                        case (Nxt_1 < 0) of
                            true -> nil;
                            false -> xar_st_sk_bal_loop(S, Nxt_1, N, Stk)
                        end;
                        false -> case ((Cc =:= 47) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 47)) of
                            true -> xar_st_sk_bal_loop(S, xar_st_sk_skip_line(S, al_wrap((I + 2)), N), N, Stk);
                            false -> case ((Cc =:= 47) andalso (al_wrap((I + 1)) < N) andalso (al_at(S, al_wrap((I + 1))) =:= 42)) of
                                true -> Nxt_2 = xar_st_sk_skip_blk(S, al_wrap((I + 2)), N, 1),
                                case (Nxt_2 < 0) of
                                    true -> nil;
                                    false -> xar_st_sk_bal_loop(S, Nxt_2, N, Stk)
                                end;
                                false -> case ((Cc =:= 40) orelse (Cc =:= 91) orelse (Cc =:= 123)) of
                                    true -> xar_st_sk_bal_loop(S, al_wrap((I + 1)), N, al_cons(Cc, Stk));
                                    false -> case (Cc =:= 41) of
                                        true -> case ((is_list(Stk) andalso Stk =/= []) andalso (al_car(Stk) =:= 40)) of
                                            true -> xar_st_sk_bal_loop(S, al_wrap((I + 1)), N, al_cdr(Stk));
                                            false -> nil
                                        end;
                                        false -> case (Cc =:= 93) of
                                            true -> case ((is_list(Stk) andalso Stk =/= []) andalso (al_car(Stk) =:= 91)) of
                                                true -> xar_st_sk_bal_loop(S, al_wrap((I + 1)), N, al_cdr(Stk));
                                                false -> nil
                                            end;
                                            false -> case (Cc =:= 125) of
                                                true -> case ((is_list(Stk) andalso Stk =/= []) andalso (al_car(Stk) =:= 123)) of
                                                    true -> xar_st_sk_bal_loop(S, al_wrap((I + 1)), N, al_cdr(Stk));
                                                    false -> nil
                                                end;
                                                false -> xar_st_sk_bal_loop(S, al_wrap((I + 1)), N, Stk)
                                            end
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
    end.

%% Verify that rendered Swift or Kotlin source has balanced delimiters and zero NUL bytes.
% -spec xar_st_sk_balanced_p(string()) -> boolean().
xar_st_sk_balanced_p(S) ->
    case (al_len(S) > 0) of true -> xar_st_sk_bal_loop(S, 0, al_len(S), nil); false -> nil end.

%% Build a standalone compile-clean Alien fixture suitable for external `swiftc -parse` and `kotlinc` verification.
% local
% -spec xar_st_sk_standalone_src() -> string().
xar_st_sk_standalone_src() ->
    (";; Counter state struct.\n" ++ "(struct State (count i64))\n" ++ ";; Recursive tree ADT.\n" ++ "(data Tree (Leaf (v i64)) (Node (l Tree) (r Tree)))\n" ++ ";; Generic option ADT.\n" ++ "(data (Option a) (None) (Some (val a)))\n" ++ "(type PosI64 (i64 n (> n 0)))\n" ++ "(type NoSlash (str s (not (equal s \"/*\"))))\n" ++ "(type OptUnion (? (or str i64)))\n" ++ ";; Start the counter at zero.\n" ++ "(def init () -> State (make-State 0))\n" ++ ";; Private helper with refinement and let*.\n" ++ "(def- bump ((s State) (delta i64 (>= delta 0))) -> (i64 (>= result 0))\n" ++ "  (let* ((c (State-count s))\n" ++ "         (f (lambda ((x i64)) -> i64 (+ x delta))))\n" ++ "    (funcall f c)))\n" ++ ";; ADT match with :when guard.\n" ++ "(def unwrap-pos ((o (Option i64)) (fallback i64)) -> i64\n" ++ "  (match o\n" ++ "    (None fallback)\n" ++ "    ((Some v) :when (> v 0) v)\n" ++ "    ((Some _) fallback)))\n" ++ ";; Simple unguarded ADT match.\n" ++ "(def tree-sum ((tr Tree)) -> i64\n" ++ "  (match tr\n" ++ "    ((Leaf v) v)\n" ++ "    ((Node l r) (+ (tree-sum l) (tree-sum r)))))\n" ++ ";; Cond, effects, bool params, wildcard params, and keyword identifiers.\n" ++ "(def classify ((default i64) (in i64) (val i64) (when i64) (flag bool) (_ i64)) -> str !io\n" ++ "  (progn\n" ++ "    (print \"$100\")\n" ++ "    (if flag\n" ++ "      \"flag\"\n" ++ "      (cond\n" ++ "        ((let ((y default)) (< y in)) \"lo\")\n" ++ "        ((= val when) \"eq\")\n" ++ "        (t \"hi\")))))\n" ++ "(def collections ((xs (vec i64)) (m (map str i64)) (p (tuple str i64))) -> (? i64)\n" ++ "  (if (> (len xs) 0)\n" ++ "    (get-or m (car p) 0)\n" ++ "    nil))\n").

%% Build the extended regression fixture covering nested sub-patterns, partial ADT match, quasiquote, recv-match, and bare top-level forms.
% local
% -spec xar_st_sk_edge_src() -> string().
xar_st_sk_edge_src() ->
    ("(struct State (count i64))\n" ++ "(data (Option a) (None) (Some (val a)))\n" ++ "(type RegPid (? (pid (list (or str i64)))))\n" ++ "(def nested-match ((o (Option i64))) -> str\n" ++ "  (match o\n" ++ "    ((Some 0) \"zero\")\n" ++ "    ((Some (or 1 2)) \"small\")\n" ++ "    ((Some _) \"other\")\n" ++ "    (None \"none\")))\n" ++ "(def partial-match ((o (Option i64))) -> i64\n" ++ "  (match o\n" ++ "    ((Some v) v)))\n" ++ "(def qq-demo (x) `(a ,x))\n" ++ "(def actor-wait () !actors (recv-match (nil 0) (x x) (after 10 -1)))\n" ++ "(def helpers ((s State) (tag sym) (pr (pair i64 i64)))\n" ++ "  (let* ((s2 (State-with-count s 9))\n" ++ "         (ok (State-p s2))\n" ++ "         (c (case tag ((a b) 1) (else 2))))\n" ++ "    (match pr\n" ++ "      ((cons h tail) (+ h (+ tail c)))\n" ++ "      (_ (if ok 1 0)))))\n" ++ "(print \"top\")\n").

%% Build the mobile UI fixture modeled on `examples/touch/counter.aln`.
% local
% -spec xar_st_sk_touch_src() -> string().
xar_st_sk_touch_src() ->
    ("(struct State (count i64))\n" ++ ";; Start the counter at zero on a fresh app instance.\n" ++ "(def init () -> State (make-State 0))\n" ++ ";; Increment only on the counter button's committed tap binding.\n" ++ "(def update ((s State) (ev Event))\n" ++ "  (cons (if (= (ev-handler-id ev) 1) (make-State (+ (State-count s) 1)) s) nil))\n" ++ ";; Keep widget identities stable.\n" ++ "(def view ((s State))\n" ++ "  (let ((st (make-style -1 -1 0 536870911 0 536870911 16 16 16 16 16 0 1 -1 3 0 255))\n" ++ "        (button-style (make-style 1536 704 0 536870911 0 536870911 0 0 0 0 0 0 0 -1 0 0 255)))\n" ++ "    (v-vstack 1 st\n" ++ "      (vec (v-text 2 (default-style) (str-cat \"Count: \" (int->str (State-count s))))\n" ++ "           (v-button 3 button-style \"Increment\" 1)))))\n").

%% Build the regression fixture covering H1-H3, M6-M8, and L1 across Swift and Kotlin.
% local
% -spec xar_st_sk_regress_src() -> string().
xar_st_sk_regress_src() ->
    ("(struct Pt (x i64) (y i64))\n" ++ "(data (Res a) (Ok (v a)) (Err (v a)))\n" ++ "(module m\n" ++ "  (data Color (Red) (Blue))\n" ++ "  (extern-c c-add \"c_add\" ((a i64)) -> i64)\n" ++ "  (export-c \"al_add\" c-add ((a i64)) -> i64))\n" ++ "(def pair-guard ((p (pair i64 i64))) -> i64\n" ++ "  (match p ((cons a b) :when (> a b) a) (_ 0)))\n" ++ "(def pt-guard ((pt Pt)) -> i64\n" ++ "  (match pt ((Pt x y) :when (or (> x 0) (> y 0)) (+ x y)) (_ 0)))\n" ++ "(def unwrap-or ((x (Res i64))) -> i64\n" ++ "  (match x ((or (Ok v) (Err v)) v)))\n" ++ "(def unwrap-or-pos ((x (Res i64))) -> i64\n" ++ "  (match x ((or (Ok v) (Err v)) :when (> v 0) v) (_ 0)))\n" ++ "(def greet ((flag bool)) -> str\n" ++ "  (cat (if flag \"yes\" \"no\") \"!\"))\n" ++ "(def str-lens ((s str) (arr (vec i64))) -> i64\n" ++ "  (let ((s2 (cat s \"!\"))\n" ++ "        (t2 (sub s 0 1))\n" ++ "        (n2 (str (len arr))))\n" ++ "    (+ (len s) (len s2) (len t2) (len n2) (len (string-downcase s)))))\n" ++ "(def mut-demo ((n i64)) -> i64\n" ++ "  (let ((acc 0) (step 1))\n" ++ "    (let* ((i 0) (k 2))\n" ++ "      (while (< i n)\n" ++ "        (setq acc (+ acc step))\n" ++ "        (setq i (+ i 1)))\n" ++ "      (+ acc k))))\n" ++ "(def color-code ((c m/Color)) -> i64\n" ++ "  (match c (m/Red 1) (m/Blue 2)))\n" ++ "(def drop-rest ((_ i64) &rest (_ (list str))) -> i64 0)\n" ++ "(def packed-nums () -> (list i64)\n" ++ "  (vec 10000 20000 30000 40000 50000 60000 70000 80000 90000 100000 110000 120000 130000 140000))\n" ++ "(def opt-vec-rec ((x (? (vec (record (:a i64)))))) -> (? (vec (record (:a i64)))) x)\n" ++ "(def opt-map-sym ((x (? (map (or 'a 'b) i64)))) -> (? (map (or 'a 'b) i64)) x)\n" ++ "(def opt-fn-rec ((x (? (fn ((record (:a i64))) i64)))) -> (? (fn ((record (:a i64))) i64)) x)\n" ++ "(def opt-vec-len ((x (? (vec (record (:a i64)) 3)))) -> (? (vec (record (:a i64)) 3)) x)\n" ++ "(def opt-vec-fn ((x (? (vec (fn (i64) i64))))) -> (? (vec (fn (i64) i64))) x)\n" ++ "(def opt-fn-ret-opt ((x (? (fn (i64) (? i64))))) -> (? (fn (i64) (? i64))) x)\n" ++ "(def opt-fn-ret-opt-fn ((x (? (fn (i64) (? (fn (i64) i64)))))) -> (? (fn (i64) (? (fn (i64) i64)))) x)\n" ++ "(def opt-vec-sym-glob ((x (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))))) -> (? (vec (or '|opt/*/bin| '|/*/*/| '|/**/*/|))) x)\n" ++ "(def prec-neg-diff ((a i64) (b i64) (c i64) (d i64)) -> i64 (- (- (+ a b) (+ c d))))\n" ++ "(def prec-not-eq ((a i64) (b i64) (c i64) (d i64)) -> bool (not (= (+ a b) (+ c d))))\n" ++ "(def prec-str-diff ((a i64) (b i64) (c i64) (d i64)) -> str (str (- (+ a b) (+ c d))))\n" ++ "(def prec-cond-if ((a (? i64)) (x (? i64)) (y (? i64))) -> i64 (if (if a x y) 1 2))\n" ++ "(def prec-cat-null ((s str) (x (? i64))) -> str (cat s (null x)))\n" ++ "(def prec-str-paren ((a (? i64)) (b (? i64))) -> i64 (if (equal (if a \"(a\" \"b\") (if b \"c\" \")\")) 1 2))\n").

%% Verify Swift H1/H2/M7/M8/L1 and nested optional regressions against the rendered regression fixture.
% local
% -spec xar_st_swift_regress_ok(string()) -> boolean().
xar_st_swift_regress_ok(S) ->
    case al_truthy(xar_st_sk_balanced_p(S)) of
        true ->
            case al_truthy(xar_has_all(
                S,
                "if __match.0 > __match.1 {",
                "if __match is Pt && (__match.x > 0 || __match.y > 0) {",
                "case .ok(let v), .err(let v):\n        return v",
                "case .ok(let v) where v > 0, .err(let v) where v > 0:",
                "var acc = 0",
                "let step = 1",
                "var i = 0",
                "let k = 2",
                "    // !caps: !ffi\n    // extern-c:",
                "    // export-c:",
                "func dropRest(_: Int64, _: String...) -> Int64",
                "func optVecRec(_ x: [[AnyHashable: Any] /* record {:a: Int64} */]?) -> [[AnyHashable: Any] /* record {:a: Int64} */]?",
                "func optMapSym(_ x: [String /* 'a | 'b */: Int64]?) -> [String /* 'a | 'b */: Int64]?",
                "func optFnRec(_ x: (([AnyHashable: Any] /* record {:a: Int64} */) -> Int64)?) -> (([AnyHashable: Any] /* record {:a: Int64} */) -> Int64)?",
                "func optVecLen(_ x: [[AnyHashable: Any] /* record {:a: Int64} */]? /* len=3 */) -> [[AnyHashable: Any] /* record {:a: Int64} */]? /* len=3 */",
                "func optVecFn(_ x: [(Int64) -> Int64]?) -> [(Int64) -> Int64]?",
                "func optFnRetOpt(_ x: ((Int64) -> Int64?)?) -> ((Int64) -> Int64?)?",
                "func optFnRetOptFn(_ x: ((Int64) -> ((Int64) -> Int64)?)?) -> ((Int64) -> ((Int64) -> Int64)?)?",
                "func optVecSymGlob(_ x: [String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */]?) -> [String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */]?",
                "return -((a + b) - (c + d))",
                "return !((a + b) == (c + d))",
                "return s + (x == nil)"
            )) of
                true ->
                    ((not al_truthy(xar_str_contains_p(S, "return -(a + b) - (c + d)"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "return !(a + b) == (c + d)"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "return s + x == nil"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "if a > b {"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "let v2"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "fatalError(\"non-exhaustive\")"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "_ _:"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "[String? /* 'a | 'b */: Int64]"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "opt/ */bin"))));
                false -> nil
            end;
        false -> nil
    end.

%% Verify Kotlin H2/H3/M6/M7/M8 and nested optional regressions against the rendered regression fixture.
% local
% -spec xar_st_kotlin_regress_ok(string()) -> boolean().
xar_st_kotlin_regress_ok(S) ->
    case al_truthy(xar_st_sk_balanced_p(S)) of
        true ->
            case al_truthy(xar_has_all(
                S,
                "is Res.Ok -> {\n            val v = x.v\n            return v",
                "is Res.Err -> {\n            val v = x.v\n            return v",
                "x is Res.Ok && x.v > 0L -> {",
                "x is Res.Err && x.v > 0L -> {",
                "(if (flag) \"yes\" else \"no\") + \"!\"",
                "arr.size",
                "s.length",
                "s2.length",
                "t2.length",
                "n2.length",
                "stringDowncase(s).length",
                "var acc = 0L",
                "val step = 1L",
                "var i = 0L",
                "val k = 2L",
                "    // !caps: !ffi\n    // extern-c:",
                "    // export-c:",
                "listOf(\n        10000L, 20000L, 30000L, 40000L, 50000L, 60000L, 70000L, 80000L, 90000L,\n        100000L, 110000L, 120000L, 130000L, 140000L\n    )",
                "fun optVecRec(x: List<Map<Any, Any?> /* record {:a: Long} */>?): List<Map<Any, Any?> /* record {:a: Long} */>?",
                "fun optMapSym(x: Map<String /* 'a | 'b */, Long>?): Map<String /* 'a | 'b */, Long>?",
                "fun optFnRec(x: ((Map<Any, Any?> /* record {:a: Long} */) -> Long)?): ((Map<Any, Any?> /* record {:a: Long} */) -> Long)?",
                "fun optVecLen(x: List<Map<Any, Any?> /* record {:a: Long} */>? /* len=3 */): List<Map<Any, Any?> /* record {:a: Long} */>? /* len=3 */",
                "fun optVecFn(x: List<(Long) -> Long>?): List<(Long) -> Long>?",
                "fun optFnRetOpt(x: ((Long) -> Long?)?): ((Long) -> Long?)?",
                "fun optFnRetOptFn(x: ((Long) -> ((Long) -> Long)?)?): ((Long) -> ((Long) -> Long)?)?",
                "fun optVecSymGlob(x: List<String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */>?): List<String /* 'opt/ * /bin | '/ * / * / | '/ ** / * / */>?",
                "return -((a + b) - (c + d))",
                "return !((a + b) == (c + d))",
                "return ((a + b) - (c + d)).toString()",
                "if ((if (a != null) x else y) != null) {",
                "if ((if (a != null) \"(a\" else \"b\") == (if (b != null) \"c\" else \")\")) {"
            )) of
                true ->
                    ((not al_truthy(xar_str_contains_p(S, "return -(a + b) - (c + d)"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "return !(a + b) == (c + d)"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "return (a + b) - (c + d).toString()"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "if (if (a != null) x else y != null)"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "if (if (a != null) \"(a\" else \"b\") == (if (b != null) \"c\" else \")\")"))) andalso
                        (xar_wrap_recv("(a + b) - (c + d)") =:= "((a + b) - (c + d))") andalso
                        (xar_wrap_recv("[1] + [2]") =:= "([1] + [2])") andalso
                        (xar_go_wrap_recv("(a + b) - (c + d)") =:= "((a + b) - (c + d))") andalso
                        (xar_cpp_wrap_recv("(a + b) - (c + d)") =:= "((a + b) - (c + d))") andalso
                        (xar_t21_pat_binders([record, [':s'], [':t', ':opt', u, "fb"]], nil) =:= [u, s]) andalso
                        (not al_truthy(xar_str_contains_p(S, "10000L,\n        20000L,"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "s.size"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "s2.size"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "error(\"non-exhaustive\")"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "Map<String? /* 'a | 'b */, Long>"))) andalso
                        (not al_truthy(xar_str_contains_p(S, "opt/ */bin"))));
                false -> nil
            end;
        false -> nil
    end.

%% Optional external `swiftc -parse` check; emits `[SKIP]` when `swiftc` is unavailable.
% local
% !caps: (!io !fs !exec)
% -spec xar_st_swift_tool_check(any(), string()) -> boolean().
xar_st_swift_tool_check(Td, Code) ->
    Swb = xar_which_cached("swiftc", Td),
    case (Swb =:= "") of
        true ->
            xar_skip("swiftc", "swift syntax check", (Td ++ "/x")),
            true;
        false ->
            P = xar_path_join(Td, "st_check.swift"),
            _W = write_file(P, Code),
            R = sys_exec([Swb, "-parse", P], ""),
            xar_safe_unlink(P),
            (al_car(R) =:= 0)
    end.

%% Optional external `kotlinc` check on the standalone fixture; emits `[SKIP]` when `kotlinc` is unavailable.
% local
% !caps: (!io !fs !exec)
% -spec xar_st_kotlin_tool_check(any(), string()) -> boolean().
xar_st_kotlin_tool_check(Td, Code) ->
    Ktb = xar_which_cached("kotlinc", Td),
    case (Ktb =:= "") of
        true ->
            xar_skip("kotlinc", "kotlin syntax check", (Td ++ "/x")),
            true;
        false ->
            P = xar_path_join(Td, "st_check.kt"),
            Jar = xar_path_join(Td, "st_check.jar"),
            _W = write_file(P, Code),
            R = sys_exec([Ktb, P, "-d", Jar], ""),
            xar_safe_unlink(P),
            xar_safe_unlink(Jar),
            (al_car(R) =:= 0)
    end.

%% Self-test case 50: Swift renderer (`--lang swift`) core language, regressions (H1-H5/M1-M9), mobile UI, `--annotate`, determinism, and balanced syntax.
% !caps: (!io !fs !exec)
xar_st_swift(Td) ->
    Csrc = xar_st_sk_standalone_src(),
    Esrc = xar_st_sk_edge_src(),
    Msrc = xar_st_sk_touch_src(),
    Rsrc = xar_st_sk_regress_src(),
    Cp = xar_parse_lisp(Csrc),
    Ep = xar_parse_lisp(Esrc),
    Mp = xar_parse_lisp(Msrc),
    Rp = xar_parse_lisp(Rsrc),
    case (al_null(al_car(Cp)) orelse
        al_null(al_car(Ep)) orelse
        al_null(al_car(Mp)) orelse
        al_null(al_car(Rp))) of
        true -> xar_st_report("swift-renderer", nil, "self-test source parse error");
        false ->
            {values, Sw1, _D1, _S1, _E1, _L1} = xar_render_program_src(Csrc, al_cdr(Cp), "swift", nil),
            {values, Sw2, _D2, _S2, _E2, _L2} = xar_render_program_src(Csrc, al_cdr(Cp), "swift", nil),
            {values, SwAnn, _D3, _S3, _E3, _L3} = xar_render_program_src(Csrc, al_cdr(Cp), "swift", true),
            {values, SwEdge, _D4, _S4, _E4, _L4} = xar_render_program_src(Esrc, al_cdr(Ep), "swift", nil),
            {values, SwMob, _D5, _S5, _E5, _L5} = xar_render_program_src(Msrc, al_cdr(Mp), "swift", nil),
            {values, SwReg, _D6, _S6, _E6, _L6} = xar_render_program_src(Rsrc, al_cdr(Rp), "swift", nil),
            Det = (Sw1 =:= Sw2),
            Bal = case al_truthy(xar_st_sk_balanced_p(Sw1)) of
                true ->
                    case al_truthy(xar_st_sk_balanced_p(SwAnn)) of
                        true ->
                            case al_truthy(xar_st_sk_balanced_p(SwEdge)) of
                                true ->
                                    xar_st_sk_balanced_p(SwMob);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            CoreOk = case al_truthy(xar_has_all(
                Sw1,
                "// Generated by alien-render --lang swift",
                "/// Counter state struct.",
                "struct State {",
                "let count: Int64",
                "indirect enum Tree {",
                "case leaf(Int64)",
                "case node(Tree, Tree)",
                "enum Option<A> {",
                "case none",
                "case some(A)",
                "typealias PosI64 = Int64 /* refine n: (> n 0) */",
                "typealias OptUnion = Any? /* String | Int64 */",
                "func `init`() -> State {",
                "return State(count: 0)",
                "private func bump(_ s: State, _ delta: Int64) -> Int64 {",
                "precondition(delta >= 0, \"requires contract failed\")",
                "precondition(result >= 0, \"ensures contract failed\")",
                "switch o {",
                "case .none:",
                "case .some(let v) where v > 0:",
                "if flag {",
                "if ({\n",
                "// !caps: !io",
                "_ `default`: Int64, _ `in`: Int64",
                "_: Int64",
                "[Int64]",
                "[String: Int64]",
                "(String, Int64)",
                "-> Int64?"
            )) of
                true ->
                    (not al_truthy(xar_str_contains_p(Sw1, "_ _:")));
                false -> nil
            end,
            EdgeOk = xar_has_all(
                SwEdge,
                "typealias RegPid = Any? /* pid<[Any]> */",
                "if case Option.some(let _p0) = __match { return _p0 == 0 }",
                "(_p0 == 1 || _p0 == 2)",
                "default:\n        fatalError(\"non-exhaustive\")",
                "[\"a\", x]",
                "State(count: 9)",
                "(s2 is State)",
                "case \"a\", \"b\":"
            ),
            RegOk = xar_st_swift_regress_ok(SwReg),
            AnnOk = xar_str_contains_p(SwAnn, "// Alien: (struct state (count i64))"),
            MobOk = xar_has_all(
                SwMob,
                "struct State {",
                "func `init`() -> State {",
                "func update(_ s: State, _ ev: Event) -> Any?",
                "State(count: 0)",
                "State(count: s.count + 1)",
                "evHandlerId(ev) == 1",
                "vVstack(",
                "\"Count: \" + String(s.count)",
                "vButton(3, buttonStyle, \"Increment\", 1)"
            ),
            ToolOk = case al_truthy(xar_st_swift_tool_check(Td, Sw1)) of
                true ->
                    xar_st_swift_tool_check(Td, SwEdge);
                false -> nil
            end,
            Ok = case al_truthy(Det) of
                true ->
                    case al_truthy(Bal) of
                        true ->
                            case al_truthy(CoreOk) of
                                true ->
                                    case al_truthy(EdgeOk) of
                                        true ->
                                            case al_truthy(RegOk) of
                                                true ->
                                                    case al_truthy(AnnOk) of
                                                        true ->
                                                            case al_truthy(MobOk) of true -> ToolOk; false -> nil end;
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
            xar_st_report(
                "swift-renderer",
                Ok,
                case al_truthy(Ok) of
                    true -> "swift struct/indirect-enum/switch-where/nested-pat/let/cond/lambda/private/effects/refinements/keywords/annotate/mobile-UI/regressions balanced and deterministic";
                    false ->
                        xar_st_m_flags(
                    ("det")(Det),
                    ("bal")(Bal),
                    ("core")(CoreOk),
                    ("edge")(EdgeOk),
                    ("reg")(RegOk),
                    ("ann")(AnnOk),
                    ("mob")(MobOk),
                    ("tool")(ToolOk)
                )
                end
            )
    end.

%% Verify standalone alien-render --out rejects symlinks, input aliasing, and directories without clobbering targets.
% local
% !caps: (!io !fs !exec)
% -spec xar_st_out_guard_ok(any()) -> boolean().
xar_st_out_guard_ok(Td) ->
    SrcP = xar_path_join(Td, "og_src.aln"),
    TgtP = xar_path_join(Td, "og_tgt.txt"),
    SymP = xar_path_join(Td, "og_sym.out"),
    _W1 = write_file(SrcP, "(def f ((x i64)) -> i64 (+ x 1))\n"),
    _W2 = write_file(TgtP, "KEEP"),
    _Ln = sys_exec(["/bin/ln", "-s", TgtP, SymP], ""),
    SelfBin = al_car(sys_argv()),
    RSym = sys_exec(
        ["/bin/sh", "-c", "exec -- \"$@\"", "_", SelfBin, "--file", SrcP, "--lang", "py", "--out", SymP],
        ""
    ),
    RAli = sys_exec(
        ["/bin/sh", "-c", "exec -- \"$@\"", "_", SelfBin, "--file", SrcP, "--lang", "py", "--out", SrcP],
        ""
    ),
    RDir = sys_exec(
        ["/bin/sh", "-c", "exec -- \"$@\"", "_", SelfBin, "--file", SrcP, "--lang", "py", "--out", Td],
        ""
    ),
    Ok = case (not (al_car(RSym) =:= 0)) of
        true ->
            case (read_file(TgtP) =:= "KEEP") of
                true ->
                    case (not (al_car(RAli) =:= 0)) of
                        true ->
                            case al_truthy(xar_str_contains_p(read_file(SrcP), "(def f")) of
                                true ->
                                    (not (al_car(RDir) =:= 0));
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end;
        false -> nil
    end,
    xar_safe_unlink(SymP),
    xar_safe_unlink(TgtP),
    xar_safe_unlink(SrcP),
    Ok.

%% Self-test case 51: Kotlin renderer (`--lang kotlin` / `kt`) core language, regressions (H2-H5/M2-M9), mobile UI, `--annotate`, determinism, and balanced syntax.
% !caps: (!io !fs !exec)
xar_st_kotlin(Td) ->
    Csrc = xar_st_sk_standalone_src(),
    Esrc = xar_st_sk_edge_src(),
    Msrc = xar_st_sk_touch_src(),
    Rsrc = xar_st_sk_regress_src(),
    Cp = xar_parse_lisp(Csrc),
    Ep = xar_parse_lisp(Esrc),
    Mp = xar_parse_lisp(Msrc),
    Rp = xar_parse_lisp(Rsrc),
    case (al_null(al_car(Cp)) orelse
        al_null(al_car(Ep)) orelse
        al_null(al_car(Mp)) orelse
        al_null(al_car(Rp))) of
        true -> xar_st_report("kotlin-renderer", nil, "self-test source parse error");
        false ->
            {values, Kt1, _D1, _S1, _E1, _L1} = xar_render_program_src(Csrc, al_cdr(Cp), "kotlin", nil),
            {values, Kt2, _D2, _S2, _E2, _L2} = xar_render_program_src(Csrc, al_cdr(Cp), "kotlin", nil),
            {values, KtAnn, _D3, _S3, _E3, _L3} = xar_render_program_src(Csrc, al_cdr(Cp), "kotlin", true),
            {values, KtEdge, _D4, _S4, _E4, _L4} = xar_render_program_src(Esrc, al_cdr(Ep), "kotlin", nil),
            {values, KtMob, _D5, _S5, _E5, _L5} = xar_render_program_src(Msrc, al_cdr(Mp), "kotlin", nil),
            {values, KtReg, _D6, _S6, _E6, _L6} = xar_render_program_src(Rsrc, al_cdr(Rp), "kotlin", nil),
            Det = (Kt1 =:= Kt2),
            Bal = case al_truthy(xar_st_sk_balanced_p(Kt1)) of
                true ->
                    case al_truthy(xar_st_sk_balanced_p(KtAnn)) of
                        true ->
                            case al_truthy(xar_st_sk_balanced_p(KtEdge)) of
                                true ->
                                    xar_st_sk_balanced_p(KtMob);
                                false -> nil
                            end;
                        false -> nil
                    end;
                false -> nil
            end,
            CoreOk = xar_has_all(
                Kt1,
                "// Generated by alien-render --lang kotlin",
                "// Counter state struct.",
                "data class State(val count: Long)",
                "sealed interface Tree {",
                "data class Leaf(val v: Long) : Tree",
                "data class Node(val l: Tree, val r: Tree) : Tree",
                "sealed interface Option<out A> {",
                "data object None : Option<Nothing>",
                "data class Some<out A>(val `val`: A) : Option<A>",
                "typealias PosI64 = Long /* refine n: (> n 0) */",
                "typealias OptUnion = Any? /* String | Long */",
                "fun init(): State {",
                "return State(0L)",
                "private fun bump(s: State, delta: Long): Long {",
                "require(delta >= 0L) { \"requires contract failed\" }",
                "check(result >= 0L) { \"ensures contract failed\" }",
                "when (tr) {",
                "is Tree.Leaf -> {",
                "is Tree.Node -> {",
                "o is Option.Some && o.`val` > 0L -> {",
                "if (flag) {",
                "// !caps: !io",
                "println(\"\\$100\")",
                "`in`: Long, `val`: Long, `when`: Long, flag: Boolean, _unused: Long",
                "xs.size > 0L",
                "List<Long>",
                "Map<String, Long>",
                "Pair<String, Long>",
                "): Long?"
            ),
            EdgeOk = xar_has_all(
                KtEdge,
                "typealias RegPid = Any? /* pid<List<Any?>> */",
                "o is Option.Some && o.`val` == 0L -> {",
                "o is Option.Some && (o.`val` == 1L || o.`val` == 2L) -> {",
                "else -> {\n            error(\"non-exhaustive\")",
                "listOf(\"a\", x)",
                "private fun alInit",
                "s.copy(count = 9L)",
                "(s2 is State)",
                "\"a\", \"b\" -> {"
            ),
            RegOk = xar_st_kotlin_regress_ok(KtReg),
            AnnOk = xar_str_contains_p(KtAnn, "// Alien: (struct state (count i64))"),
            MobOk = case al_truthy(xar_has_all(
                KtMob,
                "data class State(val count: Long)",
                "fun init(): State {",
                "State(0L)",
                "State(s.count + 1L)",
                "Pair(if (evHandlerId(ev) == 1L) State(s.count + 1L) else s, null)",
                "makeStyle(\n        -1L, -1L, 0L, 536870911L, 0L, 536870911L, 16L, 16L, 16L, 16L, 16L, 0L, 1L,\n        -1L, 3L, 0L, 255L\n    )",
                "makeStyle(\n        1536L, 704L, 0L, 536870911L, 0L, 536870911L, 0L, 0L, 0L, 0L, 0L, 0L, 0L,\n        -1L, 0L, 0L, 255L\n    )",
                "vVstack(\n        1L,\n        st,\n        listOf(\n",
                "\"Count: \" + s.count.toString()",
                "vButton(3L, buttonStyle, \"Increment\", 1L)"
            )) of
                true ->
                    (not al_truthy(xar_str_contains_p(KtMob, "-1L,\n        -1L,")));
                false -> nil
            end,
            ToolOk = xar_st_kotlin_tool_check(Td, Kt1),
            OutOk = xar_st_out_guard_ok(Td),
            Ok = case al_truthy(Det) of
                true ->
                    case al_truthy(Bal) of
                        true ->
                            case al_truthy(CoreOk) of
                                true ->
                                    case al_truthy(EdgeOk) of
                                        true ->
                                            case al_truthy(RegOk) of
                                                true ->
                                                    case al_truthy(AnnOk) of
                                                        true ->
                                                            case al_truthy(MobOk) of
                                                                true ->
                                                                    case al_truthy(ToolOk) of true -> OutOk; false -> nil end;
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
            xar_st_report(
                "kotlin-renderer",
                Ok,
                case al_truthy(Ok) of
                    true -> "kotlin data-class/sealed-interface/when/nested-pat/val/lambda/private/effects/refinements/keywords/dollar-escape/annotate/mobile-UI/regressions balanced and deterministic";
                    false ->
                        xar_st_m_flags(
                    ("det")(Det),
                    ("bal")(Bal),
                    ("core")(CoreOk),
                    ("edge")(EdgeOk),
                    ("reg")(RegOk),
                    ("ann")(AnnOk),
                    ("mob")(MobOk),
                    ("tool")(ToolOk),
                    ("out")(OutOk)
                )
                end
            )
    end.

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

al_len(nil) -> 0;
al_len({al_vec, L}) -> length(L);
al_len(M) when is_map(M) -> map_size(M);
al_len(L) when is_list(L) -> length(L);
al_len(B) when is_binary(B) -> byte_size(B).

al_cons(H, nil) -> [H];
al_cons(H, T) -> [H | T].

al_car([H | _]) -> H;
al_car(_) -> nil.

al_cdr([_ | T]) -> T;
al_cdr(_) -> nil.

al_null(nil) -> true;
al_null([]) -> true;
al_null(_) -> false.

