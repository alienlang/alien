//! examples/macros_demo.aln -- Standard pure, hygienic macro library and Wave-T18A showcase
//! Demonstrates all 15 macros exported by lib/macros.aln:
//!   when, unless, if-let, when-let, ->, doto, let-ok, cond-let,
//!   some->, as->, cond->, and-let*, let-result, let-some, do-with
//! Also showcases compiler-native zero-cost (newtype ...), which works without (import macros)
//! (see examples/newtypes_demo.aln for nominal, refined, trait/dyn, and affine newtypes),
//! Wave-T7 nullable (? T) narrowing, Wave-T9A closed unions (or i64 str),
//! Wave-T18A structural record patterns with :opt defaults, (: p T) typed union matching,
//! and compiler-builtin if-some / when-some / if-match alongside (tuple ...), (values ...),
//! typed lambda, and effect-polymorphic (fn ... !e) helpers.
//! Run:
//!   build/alien --strict-types --lib-dir lib --file examples/macros_demo.aln --out-elf /tmp/macros_demo && /tmp/macros_demo --call demo

import macros;

import result as result;

/// Map associating string keys with 64-bit integer scores for lookup demos.
type scoremap = map<str, i64>;

/// Nullable score used by the nil-short-circuiting macro examples.
type optscore = ?i64;

/// Fixed-shape card pairing an entry label with its normalized score.
type scorecard = (str, i64);

/// Closed-union payload of a parse-positive result: the accepted score or its error message.
type parseout = i64 | str;

/// Request record demonstrating Wave-T18A structural record patterns with an optional :timeout field.
type jobreq = record { :kind: str, :path: str, :timeout?: i64 };

/// Closed union matched exhaustively via nil, (: p T) type patterns, and open record patterns.
type eventpayload = i64 | sym | ?jobreq;

/// Strict element type for tagged demo summary rows (zero explicit 'any').
type demoatom = ?(sym | int | str | list<int> | pair<sym, parseout>);

/// Strict top-level entry in the demo summary list.
type demorow = sym | list<demoatom>;

/// Zero-cost nominal integer wrapper declared via compiler-native `newtype` (no macro import needed).
newtype score = i64;

/// Increments a number by 1; used as a bare-symbol step in some-> demos.
fn inc(n: i64) -> i64 { n + 1 }

/// Doubles a number; used as a bare-symbol step in -> and cond-> demos.
fn dbl(n: i64) -> i64 { n * 2 }

/// Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64).
fn `lookup-pos`(m: scoremap, key: str) -> optscore {
  let_par { v = `map-get-or`(m, key, 0) } { if v > 0 { v } else { nil } }
}

/// Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines.
fn `safe-half`(n: i64) -> optscore { if `=`(n % 2, 0) { n / 2 } else { nil } }

/// Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking.
fn `score-or`(v: optscore, fallback: i64) -> i64 { if !null(v) { v } else { fallback } }

/// Splits an integer into quotient and remainder using statically checked multiple return values.
fn `split-score`(n: i64) -> values(i64, i64) { `values`(n / 2, n % 2) }

/// Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64).
fn `make-score-card`(label: str, v: optscore) -> scorecard { [label, `score-or`(v, 0)] }

/// Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score.
fn `apply-score`<!e>(f: fn(i64) !e -> i64, n: i64) -> i64 !e { f(n) }

/// Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
/// widening each payload into the closed union (or i64 str).
fn `parse-positive`(n: i64) -> pair<sym, parseout> {
  if n > 0 { let_par { v: parseout = n } { cons('ok, v) } } else { let_par { v: parseout = "non-positive" } { cons('err, v) } }
}

/// Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message.
fn `parse-out-i64`(v: parseout) -> i64 { if stringp(v) { 0 } else { v } }

/// Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos.
fn `check-pos-res`(n: i64) -> result::result<i64, str> { if n > 0 { result::ok(n) } else { result::err("non-positive") } }

/// Looks up a strictly positive score as a typed Option for let-some and do-with demos.
fn `lookup-pos-opt`(m: scoremap, key: str) -> result::option<i64> {
  let_par { v = `map-get-or`(m, key, 0) } { if v > 0 { result::some(v) } else { result::none() } }
}

/// Routes a JobReq exhaustively using Wave-T18A structural record patterns and an :opt default.
sexp("(def- route-job ((q JobReq)) -> i64\n  (match q\n    ((record (:kind \"GET\") (:path p) (:timeout :opt tmo 5000)) (+ (len p) tmo))\n    ((record (:kind k) (:path _) (:timeout :opt _)) (len k))))")

/// Summarizes an EventPayload exhaustively via nil, (: p T) type patterns, and an open record pattern.
sexp("(def- describe-payload ((v EventPayload)) -> i64\n  (match v\n    (nil 0)\n    ((: n i64) n)\n    ((: tag sym) (len (str tag)))\n    ((record (:path p) &open) (len p))))")

/// Exercises Wave-T18A record patterns, :opt defaults, typed union match, and if-some/when-some/if-match.
sexp("(def- demo-t18a ((scores ScoreMap)) -> (list DemoAtom)\n  (let* (((get-dflt JobReq) (map ':kind \"GET\" ':path \"/jobs\"))\n         ((get-fast JobReq) (map ':kind \"GET\" ':path \"/jobs\" ':timeout 75))\n         ((post-req JobReq) (map ':kind \"POST\" ':path \"/jobs\"))\n         ((p-nil EventPayload) nil)\n         ((p-int EventPayload) 17)\n         ((p-sym EventPayload) 'hello)\n         ((p-req EventPayload) get-dflt)\n         (r-dflt (route-job get-dflt))\n         (r-fast (route-job get-fast))\n         (r-post (route-job post-req))\n         (u-sum (+ (+ (describe-payload p-nil) (describe-payload p-int))\n                   (+ (describe-payload p-sym) (describe-payload p-req))))\n         (is-chain (if-some ((x (lookup-pos scores \"alpha\"))\n                             (y (safe-half x)))\n                     (+ x y)\n                     0))\n         (ws-hit (when-some (x (lookup-pos scores \"alpha\")) (+ x 2)))\n         (im-rec\n           (if-match (record (:kind \"GET\") (:timeout :opt tmo 250) &open)\n             get-dflt\n             tmo\n             0))\n         (im-ty (if-match (: n i64) p-int (* n 2) 0)))\n    (list 't18a\n          'route-dflt r-dflt 'route-fast r-fast 'route-post r-post\n          'union-sum u-sum 'if-some is-chain 'when-some (score-or ws-hit 0)\n          'if-match-rec im-rec 'if-match-ty im-ty)))")

/// Widens any DemoAtom value uniformly so heterogeneous summary rows check under --strict-types.
fn da(x: demoatom) -> demoatom { x }

/// Exercises all 15 standard macros from lib/macros.aln alongside compiler-native newtype and typed forms.
pub fn demo() -> list<demorow> {
  let scores: scoremap = map("alpha", 10, "beta", 0);
  let a = when(3 > 2, 10, 11);
  let b = unless(nil, 22);
  let c = `if-let`(v(`lookup-pos`(scores, "alpha")), v * 3, 0);
  let d = `when-let`(v(`lookup-pos`(scores, "alpha")), v + 5);
  let e = `->`(3, `+`(4), dbl);
  let f = doto(list(1, 2), car(), cdr());
  let g = `let-ok`(x(`parse-positive`(7))(y(`parse-positive`(`parse-out-i64`(x) + 3))), cons('ok, `parse-out-i64`(y) * 2));
  let h = `cond-let`(v(`lookup-pos`(scores, "beta"), v + 100), v(`lookup-pos`(scores, "alpha"), v + 5), `else`(0));
  let i = `some->`(scores, `lookup-pos`("alpha"), `safe-half`, inc);
  let j = `some->`(scores, `lookup-pos`("beta"), `safe-half`, inc);
  let k = `as->`(3, n, n + 7, n * 2, 100 - n);
  let l = `cond->`(10, 2 > 1, `+`(5), 2 < 1, `*`(99), t, dbl);
  let m = `and-let*`(x(`lookup-pos`(scores, "alpha"))(y(`safe-half`(x))), x + y);
  let nt = `score-val`(`make-score`(42));
  let lr = `let-result`(x(`check-pos-res`(7))(y(`check-pos-res`(x + 3))), result::ok(y * 2));
  let ls = `let-some`(x(`lookup-pos-opt`(scores, "alpha"))(y(result::some(5))), result::some(x + y));
  let dw = `do-with`(`result/option-and-then`, x(`lookup-pos-opt`(scores, "alpha"))(_(result::some(0)), y(result::some(2))), result::some(x * y));
  let card = `make-score-card`("alpha", `lookup-pos`(scores, "alpha"));
  let boosted = `apply-score`(|x: i64| -> i64 { x + 1 }, card[1]);
  let `split-sum` = {
    let (q: i64, r: i64) = `split-score`(boosted);
    q + r
  };
  let r1: list<demoatom> = list(da('when), da(a), da('unless), da(b), da('`if-let`), da(c), da('`when-let`), da(d));
  let r2: list<demoatom> = list('thread, e, 'doto, f, '`let-ok`, g, '`cond-let`, h);
  let r3: list<demoatom> = list(da('`some-ok`), da(i), da('`some-nil`), da(j), da('`as`), da(k), da('`cond`), da(l), da('`and-let`), da(m));
  let r4: list<demoatom> = list(da('`newtype`), da(nt), da('`let-result`), da(`result/result-unwrap-or`(lr, 0)), da('`let-some`), da(`result/option-unwrap-or`(ls, 0)), da('`do-with`), da(`result/option-unwrap-or`(dw, 0)));
  let r5: list<demoatom> = list('`card-label`, card[0], 'boosted, boosted, '`split-sum`, `split-sum`);
  let r6: list<demoatom> = `demo-t18a`(scores);
  list('`macros-ok`, r1, r2, r3, r4, r5, r6)
}
