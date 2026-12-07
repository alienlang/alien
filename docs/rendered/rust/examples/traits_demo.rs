// [Alien pure view (rust) | 41 fns, 3 structs | 3 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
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

/// Named record ordered by points first and tag second, showing traits over a user struct type.
#[derive(Clone)]
pub struct Score {
    pub tag: String,
    pub pts: i64,
}

pub fn make_score(tag: String, pts: i64) -> Score {
    Score { tag, pts }
}

/// Total order over one type: cmp returns a negative, zero, or positive i64 like strcmp.
// Alien trait Ord: statically monomorphized, zero runtime dispatch.
pub trait Ord {
    fn cmp(x: Self, y: Self) -> i64;
}

/// Rendering of one type to a stable, human-readable string.
// Alien trait Show: statically monomorphized, zero runtime dispatch.
pub trait Show {
    fn show(&self) -> String;
}

/// Three-way integer comparison normalized to -1/0/1, contracted so callers may rely on the sign
/// alone and never on a subtraction that could overflow the 61-bit fixnum range.
// local
fn i64_cmp(x: i64, y: i64) -> i64 {
    let result = (if (x < y) { -1 } else { (if (x > y) { 1 } else { 0 }) });
    debug_assert!(((result >= -1) && (result <= 1)));
    result
}

// Alien impl (Ord i64)
impl Ord for i64 {
    fn cmp(x: i64, y: i64) -> i64 {
        i64_cmp(x, y)
    }
}

// Alien impl (Show i64)
impl Show for i64 {
    fn show(&self) -> String {
        let x = self.clone();
        x.to_string()
    }
}

/// Compares two strings byte by byte from index i, the loop behind the (Ord str) impl.
// local
fn str_cmp_at(x: String, y: String, i: i64) -> i64 {
    // decreases: (x.len() - i)
    debug_assert!(((i >= 0) && (i <= x.len())));
    if ((i >= x.len()) && (i >= y.len())) {
        0
    } else if (i >= x.len()) {
        -1
    } else if (i >= y.len()) {
        1
    } else if (al_at(x, i) < al_at(y, i)) {
        -1
    } else if (al_at(x, i) > al_at(y, i)) {
        1
    } else {
        str_cmp_at(x, y, (i + 1))
    }
}

// Alien impl (Ord str)
impl Ord for String {
    fn cmp(x: String, y: String) -> i64 {
        str_cmp_at(x, y, 0)
    }
}

// Alien impl (Show str)
impl Show for String {
    fn show(&self) -> String {
        let x = self.clone();
        x
    }
}

// Alien impl (Ord score)
impl Ord for Score {
    fn cmp(x: Score, y: Score) -> i64 {
        let d = cmp(score_pts(x), score_pts(y));
        if (d == 0) {
            cmp(score_tag(x), score_tag(y))
        } else {
            d
        }
    }
}

// Alien resolves trait method cmp statically; this view forwards through the trait bound.
pub fn cmp<A: Ord>(x: A, y: A) -> i64 {
    A::cmp(x, y)
}

// Alien impl (Show score)
impl Show for Score {
    fn show(&self) -> String {
        let x = self.clone();
        concat(score_tag(x), ":", score_pts(x).to_string())
    }
}

// Alien resolves trait method show statically; this view forwards through the trait bound.
pub fn show<A: Show>(x: A) -> String {
    x.show()
}

/// Reverses one element list onto acc in a single tail-recursive pass, the loop every worker shares.
// local
fn rev_onto<A>(xs: Vec<A>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        acc
    } else {
        rev_onto(tail(xs), cons(head(xs), acc))
    }
}

/// Reverses a list of runs, the same loop one level up, so each merge pass can rebuild in input order.
// local
fn rev_runs<A>(runs: Vec<Vec<A>>, acc: Vec<Vec<A>>) -> Vec<Vec<A>> {
    if runs.is_none() {
        acc
    } else {
        rev_runs(tail(runs), cons(head(runs), acc))
    }
}

/// Merges two Ord-sorted lists into one, accumulating in reverse to stay tail recursive and stable.
// local
fn merge_onto<A: Ord + Clone>(xs: Vec<A>, ys: Vec<A>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        rev_onto(acc, ys)
    } else if ys.is_none() {
        rev_onto(acc, xs)
    } else if (A::cmp(head(xs), head(ys)) <= 0) {
        merge_onto(tail(xs), ys, cons(head(xs), acc))
    } else {
        merge_onto(xs, tail(ys), cons(head(ys), acc))
    }
}

/// Wraps one element as a one-element run, the base case every bottom-up merge starts from.
// local
fn one_run<A>(x: A) -> Vec<A> {
    vec![x]
}

/// Seeds the bottom-up sort with one single-element run per input element, in input order.
// local
fn singletons<A>(xs: Vec<A>, acc: Vec<Vec<A>>) -> Vec<Vec<A>> {
    if xs.is_none() {
        rev_runs(acc, None)
    } else {
        singletons(tail(xs), cons(one_run(head(xs)), acc))
    }
}

/// Merges adjacent run pairs once, halving the run count while preserving stability.
// local
fn merge_pass<A: Ord + Clone>(runs: Vec<Vec<A>>, acc: Vec<Vec<A>>) -> Vec<Vec<A>> {
    if runs.is_none() {
        rev_runs(acc, None)
    } else if tail(runs).is_none() {
        merge_pass(tail(runs), cons(merge_onto(head(runs), None, None), acc))
    } else {
        merge_pass(tail(tail(runs)), cons(merge_onto(head(runs), head(tail(runs)), None), acc))
    }
}

/// Repeats merge passes until a single run remains, giving O(n log n) merges in O(1) stack.
// local
fn merge_rounds<A: Ord + Clone>(runs: Vec<Vec<A>>) -> Vec<A> {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        merge_rounds(merge_pass(runs, None))
    }
}

/// Stable bottom-up merge sort for any Ord type, specialized per element type with no dispatch.
pub fn merge_sort<A: Ord + Clone>(xs: Vec<A>) -> Vec<A> {
    merge_rounds(singletons(xs, None))
}

/// Clamps x into the inclusive lo..hi window of any Ord type, returning one of its three arguments.
pub fn clamp<A: Ord + Clone>(x: A, lo: A, hi: A) -> A {
    let result = (if (A::cmp(x.clone(), lo.clone()) < 0) { lo } else { (if (A::cmp(x.clone(), hi.clone()) > 0) { hi } else { x }) });
    debug_assert!(((result == x) || (result == lo) || (result == hi)));
    result
}

/// Applies an effect-annotated transform to every element, preserving order and the caller's effect.
// local
// !caps: !e
fn map_onto<A>(f: impl Fn(A) -> A, xs: Vec<A>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        rev_onto(acc, None)
    } else {
        map_onto(f, tail(xs), cons(f(head(xs)), acc))
    }
}

/// Sorts first, then maps: one constrained generic that is generic in its element type and its effect.
// !caps: !e
pub fn map_sorted<A: Ord + Clone>(f: impl Fn(A) -> A, xs: Vec<A>) -> Vec<A> {
    map_onto(f, merge_sort(xs), None)
}

/// Joins shown elements with commas, the tail-recursive worker behind render.
// local
fn show_onto<A: Show + Clone>(xs: Vec<A>, acc: String) -> String {
    if xs.is_none() {
        acc
    } else {
        show_onto(tail(xs), (if (acc == "") { A::show(&head(xs)) } else { concat(acc, ",", A::show(&head(xs))) }))
    }
}

/// Renders any Show list as a single comma-separated line, so every demo row prints identically.
pub fn render<A: Show + Clone>(xs: Vec<A>) -> String {
    show_onto(xs, "")
}

/// Doubles a score's points, the pure transform passed to map-sorted at the Score instance.
// local
fn double_pts(s: Score) -> Score {
    make_score(score_tag(s), (2 * score_pts(s)))
}

/// Integer sample carrying duplicates and negatives, declared so its element type is inferable.
// local
fn nums() -> Vec<i64> {
    vec![42, -7, 13, 0, 13, 99, -7]
}

/// String sample carrying a duplicate and a shared prefix, to exercise lexicographic byte order.
// local
fn fruits() -> Vec<String> {
    vec!["pear", "fig", "apple", "fig", "quince"]
}

/// Score roster whose ties on points are broken by tag, exercising both impls of the struct type.
// local
fn roster() -> Vec<Score> {
    vec![make_score("mu", 30), make_score("alpha", 12), make_score("zeta", 30), make_score("beta", 7)]
}

/// Structural record with an optional :note key, checked statically on map literals and updates.
pub type ScoreRec = HashMap<Val, Val> /* record {:note?: String, :pts: i64, :tag: String} */;

/// Multi-parameter conversion trait resolved at compile time from argument and expected types.
// Alien trait Convert: statically monomorphized, zero runtime dispatch.
pub trait Convert<B> {
    fn convert(x: Self) -> B;
}

// Alien impl (Convert i64 str)
impl Convert<String> for i64 {
    fn convert(x: i64) -> String {
        x.to_string()
    }
}

// Alien impl (Convert score str)
impl Convert<String> for Score {
    fn convert(x: Score) -> String {
        concat(score_tag(x), "=", score_pts(x).to_string())
    }
}

/// Renders a ScoreRec structural record, including its optional :note when present.
// local
fn format_rec(x: ScoreRec) -> String {
    let note = al_map_get_or(x, sym(":note"), "");
    if (note == "") {
        concat(x.get(sym(":tag")), ":", x.get(sym(":pts")).to_string())
    } else {
        concat(x.get(sym(":tag")), ":", x.get(sym(":pts")).to_string(), "[", note, "]")
    }
}

/// Sequence trait with an associated element type Elem, avoiding extra type parameters on callers.
// Alien trait Seq: statically monomorphized, zero runtime dispatch.
pub trait Seq {
    type Elem;
    fn seq_head(xs: Self) -> Option<Self::Elem>;
    fn seq_len(xs: Self) -> i64;
}

// Alien impl (Seq (list a))
impl<A> Seq for Vec<A> {
    type Elem = A;
    fn seq_head(xs: Vec<A>) -> Option<A> {
        if xs.is_none() {
            None
        } else {
            head(xs)
        }
    }

    fn seq_len(xs: Vec<A>) -> i64 {
        xs.len()
    }
}

// Alien impl (Seq str)
impl Seq for String {
    type Elem = i64;
    fn seq_head(xs: String) -> Option<i64> {
        if (xs.len() == 0) {
            None
        } else {
            al_at(xs, 0)
        }
    }

    fn seq_len(xs: String) -> i64 {
        xs.len()
    }
}

/// Returns the leading element of any Seq container, falling back to default d when empty.
pub fn first_or<C>(xs: C, d: <C as Seq>::Elem) -> <C as Seq>::Elem where C: Seq + Clone {
    let h = <C as Seq>::seq_head(xs.clone());
    if h.is_none() {
        d
    } else {
        h
    }
}

/// Row-polymorphic updater that replaces :tag while preserving every other key of the caller's record.
pub fn with_tag(rec: HashMap<Val, Val> /* record {:tag: String} open */, tag: String) -> HashMap<Val, Val> /* record {:tag: String} open */ {
    map_put(rec, sym(":tag"), tag)
}

/// Key-value source whose lookups perform effect !e: each impl binds !e, to !pure for an in-memory map or
/// to a capability for an effectful source (the !fs-ro FileStore of examples/traits_fs_demo.aln).
// Alien trait Store: statically monomorphized, zero runtime dispatch.
// Effects: !e
pub trait Store {
    fn store_get(&self, k: String) -> Option<String>;
}

/// Pure in-memory store.
#[derive(Clone)]
pub struct MemStore {
    pub m: HashMap<String, String>,
}

pub fn make_memstore(m: HashMap<String, String>) -> MemStore {
    MemStore { m }
}

/// Overlay store: a pure top map consulted before a base store of any type and any effects.
#[derive(Clone)]
pub struct Layered<S> {
    pub top: HashMap<String, String>,
    pub base: S,
}

pub fn make_layered<S>(top: HashMap<String, String>, base: S) -> Layered<S> {
    Layered { top, base }
}

// Alien impl (Store memstore)
impl Store for MemStore {
    fn store_get(&self, k: String) -> Option<String> {
        let x = self.clone();
        memstore_m(x).get(k)
    }
}

// Alien impl (Store layered-s)
impl<S: Store + Clone> Store for Layered<S> {
    fn store_get(&self, k: String) -> Option<String> {
        let x = self.clone();
        let h = layered_top(x).get(k);
        if al_truthy(&(h)) {
            h
        } else {
            S::store_get(&layered_base(x), k.clone())
        }
    }
}

// Alien resolves trait method store-get statically; this view forwards through the trait bound.
pub fn store_get<S: Store>(x: S, k: String) -> Option<String> {
    x.store_get(k)
}

/// Effect-polymorphic lookup with a default: each specialization takes its store's effects, so the pure
/// instances below run under --caps none and an effectful store requires its capability at the caller.
// !caps: !e
pub fn fetch_or<A: Store + Clone>(st: A, k: String, d: String) -> String {
    let v = A::store_get(&st, k.clone());
    if al_truthy(&(v)) {
        v
    } else {
        d
    }
}

/// Joins a heterogeneous list of (dyn Show) trait objects, each dispatched through its own pack's vtable.
// local
fn show_dyns(xs: Vec<Box<dyn Show>>, acc: String) -> String {
    if xs.is_none() {
        acc
    } else {
        show_dyns(tail(xs), {
            let s = head(xs).show();
            if (acc == "") {
                s
            } else {
                concat(acc, ",", s)
            }
        })
    }
}

/// First store in a (dyn Store) chain holding k, or d; one loop serves packs of different concrete types.
// local
fn dyn_fetch(xs: Vec<Box<dyn Store>>, k: String, d: String) -> String {
    if xs.is_none() {
        d
    } else {
        let v = head(xs).store_get(k);
        if al_truthy(&(v)) {
            v
        } else {
            dyn_fetch(tail(xs), k, d)
        }
    }
}

/// The Wave-T18B rows: effect-polymorphic lookups on a pure and a layered store, then the same Show and
/// Store traits used as runtime trait objects over heterogeneous element types.
// local
fn t18b_rows() -> Vec<String> {
    let mem: MemStore = make_memstore(HashMap::from([("lang", "alien"), ("ed", "mem")]));
    let layered: Layered<MemStore> = make_layered(HashMap::from([("ed", "top")]), mem);
    let shows: Vec<Box<dyn Show>> = vec![
        (Box::new(42) as Box<dyn Show>),
        (Box::new("fig") as Box<dyn Show>),
        (Box::new(make_score("mu", 30)) as Box<dyn Show>)
    ];
    let chain: Vec<Box<dyn Store>> = vec![(Box::new(layered) as Box<dyn Store>), (Box::new(mem) as Box<dyn Store>)];
    vec![
        concat("fetch=", fetch_or(mem, "lang", "?"), "/", fetch_or(layered, "ed", "?"), "/", fetch_or(layered, "zz", "-")),
        concat("dyn=", show_dyns(shows, "")),
        concat("chain=", dyn_fetch(chain, "ed", "-"), "/", dyn_fetch(chain, "lang", "-"), "/", dyn_fetch(chain, "zz", "-"))
    ]
}

/// One generic sort, one generic clamp, an effect-polymorphic map, and the Wave-T15 and Wave-T18B demos.
pub fn main() -> Vec<String> {
    let clamped_i64: Vec<i64> = vec![clamp(42, 0, 10), clamp(-7, 0, 10), clamp(5, 0, 10)];
    let clamped_str: Vec<String> = vec![clamp("pear", "fig", "kiwi"), clamp("ant", "fig", "kiwi")];
    let clamped_score: Vec<Score> = vec![clamp(make_score("mu", 30), make_score("beta", 7), make_score("alpha", 12))];
    let rec0: ScoreRec = HashMap::from([(sym(":tag"), "omega"), (sym(":pts"), 42)]);
    let rec1: ScoreRec = with_tag(map_put(rec0, sym(":note"), "top"), "prime");
    let conv_n: String = <i64 as Convert<String>>::convert(42);
    let conv_s: String = <Score as Convert<String>>::convert(make_score("omega", 42));
    let lead: Score = first_or(merge_sort(roster()), make_score("none", 0));
    let lead_byte = first_or("Alien".to_string().to_string(), 0);
    append(
        vec![
            render(merge_sort(nums())),
            render(merge_sort(fruits())),
            render(merge_sort(roster())),
            render(clamped_i64),
            render(clamped_str),
            render(clamped_score),
            render(map_sorted(double_pts, roster())),
            concat(conv_n, "/", conv_s),
            format_rec(rec1),
            concat(show(lead), "/", (<Vec<Score> as Seq>::seq_len(roster())).to_string()),
            concat("b0=", lead_byte.to_string(), "/len=", (<String as Seq>::seq_len("Alien".to_string())).to_string())
        ],
        t18b_rows()
    )
}

