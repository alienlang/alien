//! examples/traits_demo.aln -- Wave-T9C, Wave-T15 & Wave-T18B traits, associated types, records & dyn showcase
//! Showcases: (trait (Ord a)) and (trait (Show a)) declarations, (impl ...) blocks for i64, str and
//! a named (struct Score ...), one generic tail-recursive bottom-up merge sort reused at all three
//! element types, a constrained (clamp (a Ord)), an effect-polymorphic (map-sorted (a Ord) !e),
//! Wave-T15 multi-parameter (trait (Convert a b)), associated-type (trait (Seq c) (:type Elem)),
//! structural records with optional keys and row polymorphism, inline ensures contracts, and the
//! Wave-T18B effect-polymorphic (trait (Store s !e)) with an effect-preserving parameterized impl
//! and object-safe (dyn Trait) existentials built with pack-dyn. Every static trait call is
//! monomorphized at compile time into a direct call to its impl; only an explicit (dyn Trait) call
//! dispatches at run time, through one slot of its pack's inline vtable.
//! The effectful (!fs-ro) Store impl lives in examples/traits_fs_demo.aln, since --caps none refuses
//! any capability-declaring function in this module.
//! Run: build/alien --strict-types --caps none --file examples/traits_demo.aln --run main

/// Named record ordered by points first and tag second, showing traits over a user struct type.
struct score { tag: str, pts: i64 }

/// Total order over one type: cmp returns a negative, zero, or positive i64 like strcmp.
trait ord<a> {
  fn cmp(x: a, y: a) -> i64;
}

/// Rendering of one type to a stable, human-readable string.
trait show<a> {
  fn show(x: a) -> str;
}

/// Three-way integer comparison normalized to -1/0/1, contracted so callers may rely on the sign
/// alone and never on a subtraction that could overflow the 61-bit fixnum range.
fn `i64-cmp`(x: i64, y: i64) -> i64 {
  ensures(result >= -1 && result <= 1);
  cond {
    `fx<`(x, y) => -1,
    `fx>`(x, y) => 1,
    t => 0,
  }
}

sexp("(impl (Ord i64)\n  ;; Integers order by value, through the contracted normalizing helper.\n  (def cmp ((x i64) (y i64)) -> i64 (i64-cmp x y)))")

sexp("(impl (Show i64)\n  ;; Decimal rendering of an integer.\n  (def show ((x i64)) -> str (str x)))")

/// Compares two strings byte by byte from index i, the loop behind the (Ord str) impl.
fn `str-cmp-at`(x: str, y: str, i: i64) -> i64 {
  requires(i >= 0 && i <= len(x));
  decreases(len(x) - i);
  cond {
    i >= len(x) && i >= len(y) => 0,
    i >= len(x) => -1,
    i >= len(y) => 1,
    `fx<`(byte(x, i), byte(y, i)) => -1,
    `fx>`(byte(x, i), byte(y, i)) => 1,
    t => `str-cmp-at`(x, y, i + 1),
  }
}

sexp("(impl (Ord str)\n  ;; Lexicographic byte order, with a shorter prefix sorting before its extensions.\n  (def cmp ((x str) (y str)) -> i64 (str-cmp-at x y 0)))")

sexp("(impl (Show str)\n  ;; Strings render as themselves.\n  (def show ((x str)) -> str x))")

sexp("(impl (Ord Score)\n  ;; Orders by points and breaks ties by tag, reusing the (Ord str) impl for the tie-break.\n  (def cmp ((x Score) (y Score)) -> i64\n    (let ((d (cmp (Score-pts x) (Score-pts y))))\n      (if (fx= d 0) (cmp (Score-tag x) (Score-tag y)) d))))")

sexp("(impl (Show Score)\n  ;; Renders a score as tag:points.\n  (def show ((x Score)) -> str (cat (Score-tag x) \":\" (str (Score-pts x)))))")

/// Reverses one element list onto acc in a single tail-recursive pass, the loop every worker shares.
fn `rev-onto`<a>(xs: list<a>, acc: list<a>) -> list<a> {
  if null(xs) { acc } else { `rev-onto`(cdr(xs), cons(car(xs), acc)) }
}

/// Reverses a list of runs, the same loop one level up, so each merge pass can rebuild in input order.
fn `rev-runs`<a>(runs: list<list<a>>, acc: list<list<a>>) -> list<list<a>> {
  if null(runs) { acc } else { `rev-runs`(cdr(runs), cons(car(runs), acc)) }
}

/// Merges two Ord-sorted lists into one, accumulating in reverse to stay tail recursive and stable.
sexp("(def- (merge-onto (a Ord)) ((xs (list a)) (ys (list a)) (acc (list a))) -> (list a)\n  (cond ((null xs) (rev-onto acc ys))\n        ((null ys) (rev-onto acc xs))\n        ((<= (cmp (car xs) (car ys)) 0) (merge-onto (cdr xs) ys (cons (car xs) acc)))\n        (t (merge-onto xs (cdr ys) (cons (car ys) acc)))))")

/// Wraps one element as a one-element run, the base case every bottom-up merge starts from.
fn `one-run`<a>(x: a) -> list<a> { list(x) }

/// Seeds the bottom-up sort with one single-element run per input element, in input order.
fn singletons<a>(xs: list<a>, acc: list<list<a>>) -> list<list<a>> {
  if null(xs) { `rev-runs`(acc, nil) } else { singletons(cdr(xs), cons(`one-run`(car(xs)), acc)) }
}

/// Merges adjacent run pairs once, halving the run count while preserving stability.
sexp("(def- (merge-pass (a Ord)) ((runs (list (list a))) (acc (list (list a)))) -> (list (list a))\n  (cond ((null runs) (rev-runs acc nil))\n        ((null (cdr runs)) (merge-pass (cdr runs) (cons (merge-onto (car runs) nil nil) acc)))\n        (t (merge-pass (cdr (cdr runs))\n                       (cons (merge-onto (car runs) (car (cdr runs)) nil) acc)))))")

/// Repeats merge passes until a single run remains, giving O(n log n) merges in O(1) stack.
sexp("(def- (merge-rounds (a Ord)) ((runs (list (list a)))) -> (list a)\n  (cond ((null runs) nil)\n        ((null (cdr runs)) (car runs))\n        (t (merge-rounds (merge-pass runs nil)))))")

/// Stable bottom-up merge sort for any Ord type, specialized per element type with no dispatch.
sexp("(def (merge-sort (a Ord)) ((xs (list a))) -> (list a)\n  (merge-rounds (singletons xs nil)))")

/// Clamps x into the inclusive lo..hi window of any Ord type, returning one of its three arguments.
sexp("(def (clamp (a Ord)) ((x a) (lo a) (hi a)) -> a\n  (ensures (or (equal result x) (equal result lo) (equal result hi)))\n  (cond ((fx< (cmp x lo) 0) lo) ((fx> (cmp x hi) 0) hi) (t x)))")

/// Applies an effect-annotated transform to every element, preserving order and the caller's effect.
fn `map-onto`<a, !e>(f: fn(a) !e -> a, xs: list<a>, acc: list<a>) -> list<a> !e {
  if null(xs) { `rev-onto`(acc, nil) } else { `map-onto`(f, cdr(xs), cons(funcall(f, car(xs)), acc)) }
}

/// Sorts first, then maps: one constrained generic that is generic in its element type and its effect.
sexp("(def (map-sorted (a Ord) !e) ((f (fn (a) a !e)) (xs (list a))) -> (list a) !e\n  (map-onto f (merge-sort xs) nil))")

/// Joins shown elements with commas, the tail-recursive worker behind render.
sexp("(def- (show-onto (a Show)) ((xs (list a)) (acc str)) -> str\n  (if (null xs)\n    acc\n    (show-onto (cdr xs) (if (equal acc \"\") (show (car xs)) (cat acc \",\" (show (car xs)))))))")

/// Renders any Show list as a single comma-separated line, so every demo row prints identically.
sexp("(def (render (a Show)) ((xs (list a))) -> str (show-onto xs \"\"))")

/// Doubles a score's points, the pure transform passed to map-sorted at the Score instance.
fn `double-pts`(s: score) -> score { `make-score`(`score-tag`(s), 2 * `score-pts`(s)) }

/// Integer sample carrying duplicates and negatives, declared so its element type is inferable.
fn nums() -> list<i64> { list(42, -7, 13, 0, 13, 99, -7) }

/// String sample carrying a duplicate and a shared prefix, to exercise lexicographic byte order.
fn fruits() -> list<str> { list("pear", "fig", "apple", "fig", "quince") }

/// Score roster whose ties on points are broken by tag, exercising both impls of the struct type.
fn roster() -> list<score> {
  list(`make-score`("mu", 30), `make-score`("alpha", 12), `make-score`("zeta", 30), `make-score`("beta", 7))
}

/// ---------------------------------------------------------------------------
/// Wave-T15 showcase: multi-parameter traits, associated types, structural records
/// ---------------------------------------------------------------------------

/// Structural record with an optional :note key, checked statically on map literals and updates.
type scorerec = record { :tag: str, :pts: i64, :note?: str };

/// Multi-parameter conversion trait resolved at compile time from argument and expected types.
trait convert<a, b> {
  fn convert(x: a) -> b;
}

sexp("(impl (Convert i64 str)\n  ;; Converts an integer into a signed decimal string.\n  (def convert ((x i64)) -> str (str x)))")

sexp("(impl (Convert Score str)\n  ;; Converts a Score struct into a compact tag=pts label.\n  (def convert ((x Score)) -> str (cat (Score-tag x) \"=\" (str (Score-pts x)))))")

/// Renders a ScoreRec structural record, including its optional :note when present.
fn `format-rec`(x: scorerec) -> str {
  let_par { note = `get-or`(x, :note, "") } {
    if note == "" { cat(get(x, :tag), ":", str(get(x, :pts))) } else { cat(get(x, :tag), ":", str(get(x, :pts)), "[", note, "]") }
  }
}

/// Sequence trait with an associated element type Elem, avoiding extra type parameters on callers.
trait seq<c> {
  type elem;
  fn `seq-head`(xs: c) -> ?elem;
  fn `seq-len`(xs: c) -> i64;
}

sexp("(impl (a) (Seq (list a))\n  (:type Elem a)\n  ;; Head element of a list, or nil when empty.\n  (def seq-head ((xs (list a))) -> (? a) (if (null xs) nil (car xs)))\n  ;; Length of a list.\n  (def seq-len ((xs (list a))) -> i64 (len xs)))")

sexp("(impl (Seq str)\n  (:type Elem i64)\n  ;; Leading byte of a string, or nil when empty.\n  (def seq-head ((xs str)) -> (? i64) (if (fx= (len xs) 0) nil (byte xs 0)))\n  ;; Byte length of a string.\n  (def seq-len ((xs str)) -> i64 (len xs)))")

/// Returns the leading element of any Seq container, falling back to default d when empty.
pub fn `first-or`<c>(xs: c, d: elem<c>) -> elem<c> where seq<c> { let_par { h = `seq-head`(xs) } { if null(h) { d } else { h } } }

/// Row-polymorphic updater that replaces :tag while preserving every other key of the caller's record.
sexp("(def (with-tag r) ((rec (record (:tag str) &open r)) (tag str))\n  -> (record (:tag str) &open r)\n  (put rec ':tag tag))")

/// ---------------------------------------------------------------------------
/// Wave-T18B showcase: effect-polymorphic traits and (dyn Trait) existentials
/// ---------------------------------------------------------------------------

/// Key-value source whose lookups perform effect !e: each impl binds !e, to !pure for an in-memory map or
/// to a capability for an effectful source (the !fs-ro FileStore of examples/traits_fs_demo.aln).
sexp("(trait (Store s !e)\n  (store-get ((x s) (k str)) -> (? str) !e))")

/// Pure in-memory store.
struct memstore { m: map<str, str> }

/// Overlay store: a pure top map consulted before a base store of any type and any effects.
struct layered<s> { top: map<str, str>, base: s }

sexp("(impl (Store MemStore)\n  ;; Plain map lookup, so this instance binds !e to !pure.\n  (def store-get ((x MemStore) (k str)) -> (? str) (get (MemStore-m x) k)))")

sexp("(impl (s !e :where (Store s !e)) (Store (Layered s) !e)\n  ;; Top map first, then the base store, so the instance has exactly the base's effects.\n  (def store-get ((x (Layered s)) (k str)) -> (? str) !e\n    (let ((h (get (Layered-top x) k))) (if h h (store-get (Layered-base x) k)))))")

/// Effect-polymorphic lookup with a default: each specialization takes its store's effects, so the pure
/// instances below run under --caps none and an effectful store requires its capability at the caller.
pub fn `fetch-or`<a, !e>(st: a, k: str, d: str) -> str !e where store<a, !e> { let_par { v = `store-get`(st, k) } { if v { v } else { d } } }

/// Joins a heterogeneous list of (dyn Show) trait objects, each dispatched through its own pack's vtable.
fn `show-dyns`(xs: list<dyn show>, acc: str) -> str {
  if null(xs) { acc } else {
    `show-dyns`(cdr(xs), let_par { s = show(car(xs)) } { if acc == "" { s } else { cat(acc, ",", s) } })
  }
}

/// First store in a (dyn Store) chain holding k, or d; one loop serves packs of different concrete types.
fn `dyn-fetch`(xs: list<dyn store>, k: str, d: str) -> str {
  if null(xs) { d } else {
    let_par { v = `store-get`(car(xs), k) } { if v { v } else { `dyn-fetch`(cdr(xs), k, d) } }
  }
}

/// The Wave-T18B rows: effect-polymorphic lookups on a pure and a layered store, then the same Show and
/// Store traits used as runtime trait objects over heterogeneous element types.
sexp("(def- t18b-rows () -> (list str)\n  (let* (((mem MemStore) (make-MemStore (map \"lang\" \"alien\" \"ed\" \"mem\")))\n         ((layered (Layered MemStore)) (make-Layered (map \"ed\" \"top\") mem))\n         ((shows (list (dyn Show)))\n          (list (pack-dyn Show 42) (pack-dyn Show \"fig\") (pack-dyn Show (make-Score \"mu\" 30))))\n         ((chain (list (dyn Store))) (list (pack-dyn Store layered) (pack-dyn Store mem))))\n    (list (cat \"fetch=\" (fetch-or mem \"lang\" \"?\") \"/\" (fetch-or layered \"ed\" \"?\") \"/\" (fetch-or layered \"zz\" \"-\"))\n          (cat \"dyn=\" (show-dyns shows \"\"))\n          (cat \"chain=\" (dyn-fetch chain \"ed\" \"-\") \"/\" (dyn-fetch chain \"lang\" \"-\") \"/\" (dyn-fetch chain \"zz\" \"-\")))))")

/// One generic sort, one generic clamp, an effect-polymorphic map, and the Wave-T15 and Wave-T18B demos.
pub fn main() -> list<str> {
  let `clamped-i64`: list<i64> = list(clamp(42, 0, 10), clamp(-7, 0, 10), clamp(5, 0, 10));
  let `clamped-str`: list<str> = list(clamp("pear", "fig", "kiwi"), clamp("ant", "fig", "kiwi"));
  let `clamped-score`: list<score> = list(clamp(`make-score`("mu", 30), `make-score`("beta", 7), `make-score`("alpha", 12)));
  let rec0: scorerec = #{ :tag: "omega", :pts: 42 };
  let rec1: scorerec = `with-tag`(put(rec0, :note, "top"), "prime");
  let `conv-n`: str = convert(42);
  let `conv-s`: str = convert(`make-score`("omega", 42));
  let lead: score = `first-or`(`merge-sort`(roster()), `make-score`("none", 0));
  let `lead-byte` = `first-or`("Alien", 0);
  append(list(render(`merge-sort`(nums())), render(`merge-sort`(fruits())), render(`merge-sort`(roster())), render(`clamped-i64`), render(`clamped-str`), render(`clamped-score`), render(`map-sorted`(`double-pts`, roster())), cat(`conv-n`, "/", `conv-s`), `format-rec`(rec1), cat(show(lead), "/", str(`seq-len`(roster()))), cat("b0=", str(`lead-byte`), "/len=", str(`seq-len`("Alien")))), `t18b-rows`())
}
