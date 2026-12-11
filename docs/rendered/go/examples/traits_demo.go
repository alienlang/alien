// [Alien pure view (go) | 41 fns, 3 structs | 3 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }
func alNarrow[T any](x any) T {
	var zero T
	if x == nil { return zero }
	if v, ok := x.(T); ok { return v }
	switch any(zero).(type) {
	case int64:
		if n, ok := x.(int); ok { return any(int64(n)).(T) }
		if p, ok := x.(*int64); ok && p != nil { return any(*p).(T) }
	case *int64:
		switch n := x.(type) {
		case int64: return any(&n).(T)
		case int: v := int64(n); return any(&v).(T)
		}
	case *string:
		if s, ok := x.(string); ok { return any(&s).(T) }
	case *bool:
		if b, ok := x.(bool); ok { return any(&b).(T) }
	case *float64:
		if f, ok := x.(float64); ok { return any(&f).(T) }
	}
	return x.(T)
}
func alSliceHeadOpt[T any](xs []T) *T {
	if len(xs) == 0 { return nil }
	v := xs[0]
	return &v
}

// Named record ordered by points first and tag second, showing traits over a user struct type.
type Score struct {
	Tag string
	Pts int64
}

func makeScore(tag string, pts int64) Score {
	return Score{Tag: tag, Pts: pts}
}

// Total order over one type: cmp returns a negative, zero, or positive i64 like strcmp.
// Alien trait Ord: statically monomorphized, zero runtime dispatch.
type Ord[A any] interface {
	cmp(x A, y A) int64
}

// Rendering of one type to a stable, human-readable string.
// Alien trait Show: statically monomorphized, zero runtime dispatch.
type Show interface {
	show() string
}

// Three-way integer comparison normalized to -1/0/1, contracted so callers may rely on the sign
// alone and never on a subtraction that could overflow the 61-bit fixnum range.
// local
func i64Cmp(x int64, y int64) int64 {
	result := func() int64 {
		if (x < y) {
			return -1
		} else if (x > y) {
			return 1
		} else {
			return 0
		}
	}()
	alAssert(((result >= -1) && (result <= 1)), "ensures")
	return result
}

func ordI64Cmp(x int64, y int64) int64 {
	return i64Cmp(x, y)
}

// Alien impl (Ord i64)
type OrdI64 struct{}

func (OrdI64) cmp(x int64, y int64) int64 {
	return ordI64Cmp(x, y)
}

var _ Ord[int64] = OrdI64{}

func showI64Show(x int64) string {
	return alStr(x)
}

// Alien impl (Show i64)
type ShowDynI64 struct{ recv int64 }

func (w ShowDynI64) show() string {
	return showI64Show(w.recv)
}

var _ Show = ShowDynI64{}

// Compares two strings byte by byte from index i, the loop behind the (Ord str) impl.
// local
func strCmpAt(x string, y string, i int64) int64 {
	// decreases: (alLen(x) - i)
	alAssert(((i >= 0) && (i <= alLen(x))), "requires")
	if ((i >= alLen(x)) && (i >= alLen(y))) {
		return 0
	} else if (i >= alLen(x)) {
		return -1
	} else if (i >= alLen(y)) {
		return 1
	} else if (alAt(x, i) < alAt(y, i)) {
		return -1
	} else if (alAt(x, i) > alAt(y, i)) {
		return 1
	} else {
		return strCmpAt(x, y, (i + 1))
	}
}

func ordStrCmp(x string, y string) int64 {
	return strCmpAt(x, y, 0)
}

// Alien impl (Ord str)
type OrdStr struct{}

func (OrdStr) cmp(x string, y string) int64 {
	return ordStrCmp(x, y)
}

var _ Ord[string] = OrdStr{}

func showStrShow(x string) string {
	return x
}

// Alien impl (Show str)
type ShowDynStr struct{ recv string }

func (w ShowDynStr) show() string {
	return showStrShow(w.recv)
}

var _ Show = ShowDynStr{}

func ordScoreCmp(x Score, y Score) int64 {
	d := cmp(scorePts(x), scorePts(y))
	if (d == 0) {
		return cmp(scoreTag(x), scoreTag(y))
	} else {
		return d
	}
}

// Alien impl (Ord score)
type OrdScore struct{}

func (OrdScore) cmp(x Score, y Score) int64 {
	return ordScoreCmp(x, y)
}

var _ Ord[Score] = OrdScore{}

// Alien resolves trait method cmp statically; this view forwards to the impls.
func cmp(x any, y any) int64 {
	if _, ok := x.(int64); ok {
		return ordI64Cmp(x.(int64), y.(int64))
	}
	if _, ok := x.(string); ok {
		return ordStrCmp(x.(string), y.(string))
	}
	return ordScoreCmp(x.(Score), y.(Score))
}

func showScoreShow(x Score) string {
	return alCat(scoreTag(x), ":", alStr(scorePts(x)))
}

// Alien impl (Show score)
func (x Score) show() string {
	return showScoreShow(x)
}

var _ Show = Score{}

// Alien resolves trait method show statically; this view forwards to the impls.
func show(x any) string {
	if _, ok := x.(int64); ok {
		return showI64Show(x.(int64))
	}
	if _, ok := x.(string); ok {
		return showStrShow(x.(string))
	}
	return showScoreShow(x.(Score))
}

// Reverses one element list onto acc in a single tail-recursive pass, the loop every worker shares.
// local
func revOnto[A any](xs []A, acc []A) []A {
	if (xs == nil) {
		return acc
	} else {
		return revOnto(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Reverses a list of runs, the same loop one level up, so each merge pass can rebuild in input order.
// local
func revRuns[A any](runs [][]A, acc [][]A) [][]A {
	if (runs == nil) {
		return acc
	} else {
		return revRuns(alTail(runs), alCons(alHead(runs), acc))
	}
}

// Merges two Ord-sorted lists into one, accumulating in reverse to stay tail recursive and stable.
// local
// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)
func mergeOnto[A any](xs []A, ys []A, acc []A) []A {
	if (xs == nil) {
		return revOnto(acc, ys)
	} else if (ys == nil) {
		return revOnto(acc, xs)
	} else if (cmp(alHead(xs), alHead(ys)) <= 0) {
		return mergeOnto(alTail(xs), ys, alCons(alHead(xs), acc))
	} else {
		return mergeOnto(xs, alTail(ys), alCons(alHead(ys), acc))
	}
}

// Wraps one element as a one-element run, the base case every bottom-up merge starts from.
// local
func oneRun[A any](x A) []A {
	return []any{x}
}

// Seeds the bottom-up sort with one single-element run per input element, in input order.
// local
func singletons[A any](xs []A, acc [][]A) [][]A {
	if (xs == nil) {
		return revRuns(acc, nil)
	} else {
		return singletons(alTail(xs), alCons(oneRun(alHead(xs)), acc))
	}
}

// Merges adjacent run pairs once, halving the run count while preserving stability.
// local
// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)
func mergePass[A any](runs [][]A, acc [][]A) [][]A {
	if (runs == nil) {
		return revRuns(acc, nil)
	} else if (alTail(runs) == nil) {
		return mergePass(alTail(runs), alCons(mergeOnto(alHead(runs), nil, nil), acc))
	} else {
		return mergePass(alTail(alTail(runs)), alCons(mergeOnto(alHead(runs), alHead(alTail(runs)), nil), acc))
	}
}

// Repeats merge passes until a single run remains, giving O(n log n) merges in O(1) stack.
// local
// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)
func mergeRounds[A any](runs [][]A) []A {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return mergeRounds(mergePass(runs, nil))
	}
}

// Stable bottom-up merge sort for any Ord type, specialized per element type with no dispatch.
// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)
func mergeSort[A any](xs []A) []A {
	return mergeRounds(singletons(xs, nil))
}

// Clamps x into the inclusive lo..hi window of any Ord type, returning one of its three arguments.
// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)
func clamp[A any](x A, lo A, hi A) A {
	result := func() A {
		if (cmp(x, lo) < 0) {
			return lo
		} else if (cmp(x, hi) > 0) {
			return hi
		} else {
			return x
		}
	}()
	alAssert((alEqual(result, x) || alEqual(result, lo) || alEqual(result, hi)), "ensures")
	return result
}

// Applies an effect-annotated transform to every element, preserving order and the caller's effect.
// local
// !caps: !e
func mapOnto[A any](f func(A) A, xs []A, acc []A) []A {
	if (xs == nil) {
		return revOnto(acc, nil)
	} else {
		return mapOnto(f, alTail(xs), alCons(f(alHead(xs)), acc))
	}
}

// Sorts first, then maps: one constrained generic that is generic in its element type and its effect.
// requires: A: Ord (checked by Alien; Go reaches impls through the trait forwarders)
// !caps: !e
func mapSorted[A any](f func(A) A, xs []A) []A {
	return mapOnto(f, mergeSort(xs), nil)
}

// Joins shown elements with commas, the tail-recursive worker behind render.
// local
// requires: A: Show (checked by Alien; Go reaches impls through the trait forwarders)
func showOnto[A any](xs []A, acc string) string {
	if (xs == nil) {
		return acc
	} else {
		return showOnto(
			alTail(xs),
			func() any { if alEqual(acc, "") { return show(alHead(xs)) }; return alCat(acc, ",", show(alHead(xs))) }(),
		)
	}
}

// Renders any Show list as a single comma-separated line, so every demo row prints identically.
// requires: A: Show (checked by Alien; Go reaches impls through the trait forwarders)
func render[A any](xs []A) string {
	return showOnto(xs, "")
}

// Doubles a score's points, the pure transform passed to map-sorted at the Score instance.
// local
func doublePts(s Score) Score {
	return makeScore(scoreTag(s), (2 * scorePts(s)))
}

// Integer sample carrying duplicates and negatives, declared so its element type is inferable.
// local
func nums() []int64 {
	return []any{42, -7, 13, 0, 13, 99, -7}
}

// String sample carrying a duplicate and a shared prefix, to exercise lexicographic byte order.
// local
func fruits() []string {
	return []any{"pear", "fig", "apple", "fig", "quince"}
}

// Score roster whose ties on points are broken by tag, exercising both impls of the struct type.
// local
func roster() []Score {
	return []any{makeScore("mu", 30), makeScore("alpha", 12), makeScore("zeta", 30), makeScore("beta", 7)}
}

// Structural record with an optional :note key, checked statically on map literals and updates.
type ScoreRec = map[any]any /* record {:note?: string; :pts int64; :tag string} */

// Multi-parameter conversion trait resolved at compile time from argument and expected types.
// Alien trait Convert[A, B]
type Convert[A any, B any] interface {
	Convert(x A) B
}

// Alien impl (Convert i64 str)
type convertI64Str struct{}

func (convertI64Str) Convert(x int64) string {
	return alStr(x)
}

var _ Convert[int64, string] = convertI64Str{}

// Alien impl (Convert score str)
type convertScoreStr struct{}

func (convertScoreStr) Convert(x Score) string {
	return alCat(scoreTag(x), "=", alStr(scorePts(x)))
}

var _ Convert[Score, string] = convertScoreStr{}

// Renders a ScoreRec structural record, including its optional :note when present.
// local
func formatRec(x ScoreRec) string {
	note := alNarrow[string](alMapGetOr(x, alSym(":note"), ""))
	if alEqual(note, "") {
		return alCat(alNarrow[string](alGet(x, alSym(":tag"))), ":", alStr(alNarrow[int64](alGet(x, alSym(":pts")))))
	} else {
		return alCat(alNarrow[string](alGet(x, alSym(":tag"))), ":", alStr(alNarrow[int64](alGet(x, alSym(":pts")))), "[", note, "]")
	}
}

// Sequence trait with an associated element type Elem, avoiding extra type parameters on callers.
// Alien trait Seq[C, Elem]
type Seq[C any, Elem any] interface {
	SeqHead(xs C) *Elem
	SeqLen(xs C) int64
}

// Alien impl (Seq list-a)
// type Elem = A
type seqList[A any] struct{}

func (seqList[A]) SeqHead(xs []A) *A {
	if (xs == nil) {
		return nil
	} else {
		return alSliceHeadOpt(xs)
	}
}

func (seqList[A]) SeqLen(xs []A) int64 {
	return alLen(xs)
}

// Alien impl (Seq str)
// type Elem = int64
type seqStr struct{}

func (seqStr) SeqHead(xs string) *int64 {
	if (alLen(xs) == 0) {
		return nil
	} else {
		return alNarrow[*int64](alAt(xs, 0))
	}
}

func (seqStr) SeqLen(xs string) int64 {
	return alLen(xs)
}

var _ Seq[string, int64] = seqStr{}

// Returns the leading element of any Seq container, falling back to default d when empty.
func firstOr[C any, ElemC any](__xar_w0 Seq[C, ElemC], xs C, d ElemC) ElemC {
	h := __xar_w0.SeqHead(xs)
	if (h == nil) {
		return d
	} else {
		return *h
	}
}

// Row-polymorphic updater that replaces :tag while preserving every other key of the caller's record.
func withTag(rec map[any]any /* record {:tag string} open */, tag string) map[any]any /* record {:tag string} open */ {
	return alNarrow[map[any]any](alPut(rec, alSym(":tag"), tag))
}

// Key-value source whose lookups perform effect !e: each impl binds !e, to !pure for an in-memory map or
// to a capability for an effectful source (the !fs-ro FileStore of examples/traits_fs_demo.aln).
// Alien trait Store: statically monomorphized, zero runtime dispatch.
// Effects: !e
type Store interface {
	storeGet(k string) *string
}

// Pure in-memory store.
type MemStore struct {
	M map[string]string
}

func makeMemstore(m map[string]string) MemStore {
	return MemStore{M: m}
}

// Overlay store: a pure top map consulted before a base store of any type and any effects.
type Layered[S any] struct {
	Top map[string]string
	Base S
}

func makeLayered[S any](top map[string]string, base S) Layered[S] {
	return Layered[S]{Top: top, Base: base}
}

func storeMemstoreStoreGet(x MemStore, k string) *string {
	return alNarrow[*string](alGet(memstoreM(x), k))
}

// Alien impl (Store memstore)
func (x MemStore) storeGet(k string) *string {
	return storeMemstoreStoreGet(x, k)
}

var _ Store = MemStore{}

// requires: S: Store (checked by Alien; Go reaches impls through the trait forwarders)
func storeLayeredSStoreGet[S any](x Layered[S], k string) *string {
	h := alGet(layeredTop(x), k)
	if alTruthy(h) {
		return h
	} else {
		return storeGet(layeredBase(x), k)
	}
}

func (x Layered[S]) alDispStoreStoreGet(k string) *string {
	return storeLayeredSStoreGet[S](x, k)
}

// Alien impl (Store layered-s)
// Alien resolves trait method store-get statically; this view forwards to the impls.
func storeGet(x any, k any) *string {
	if _, ok := x.(MemStore); ok {
		return storeMemstoreStoreGet(x.(MemStore), k.(string))
	}
	return x.(interface{ alDispStoreStoreGet(string) *string }).alDispStoreStoreGet(k.(string))
}

// Effect-polymorphic lookup with a default: each specialization takes its store's effects, so the pure
// instances below run under --caps none and an effectful store requires its capability at the caller.
// requires: A: Store (checked by Alien; Go reaches impls through the trait forwarders)
// !caps: !e
func fetchOr[A any](st A, k string, d string) string {
	v := storeGet(st, k)
	if alTruthy(v) {
		return v
	} else {
		return d
	}
}

// Joins a heterogeneous list of (dyn Show) trait objects, each dispatched through its own pack's vtable.
// local
func showDyns(xs []Show, acc string) string {
	if (xs == nil) {
		return acc
	} else {
		return showDyns(
			alTail(xs),
			func() any {
				s := alNarrow[Show](alHead(xs)).show()
				if alEqual(acc, "") {
					return s
				} else {
					return alCat(acc, ",", s)
				}
			}(),
		)
	}
}

// First store in a (dyn Store) chain holding k, or d; one loop serves packs of different concrete types.
// local
func dynFetch(xs []Store, k string, d string) string {
	if (xs == nil) {
		return d
	} else {
		v := alNarrow[Store](alHead(xs)).storeGet(k)
		if alTruthy(v) {
			return v
		} else {
			return dynFetch(alTail(xs), k, d)
		}
	}
}

// The Wave-T18B rows: effect-polymorphic lookups on a pure and a layered store, then the same Show and
// Store traits used as runtime trait objects over heterogeneous element types.
// local
func t18bRows() []string {
	var mem MemStore = makeMemstore(map[any]any{"lang": "alien", "ed": "mem"})
	var layered Layered[MemStore] = makeLayered(map[any]any{"ed": "top"}, mem)
	var shows []Show = []Show{Show(ShowDynI64{recv: 42}), Show(ShowDynStr{recv: "fig"}), Show(makeScore("mu", 30))}
	var chain []Store = []Store{Store(StoreDynLayeredMemstore{recv: layered}), Store(mem)}
	return []any{
		alCat("fetch=", fetchOr(mem, "lang", "?"), "/", fetchOr(layered, "ed", "?"), "/", fetchOr(layered, "zz", "-")),
		alCat("dyn=", showDyns(shows, "")),
		alCat("chain=", dynFetch(chain, "ed", "-"), "/", dynFetch(chain, "lang", "-"), "/", dynFetch(chain, "zz", "-")),
	}
}

// One generic sort, one generic clamp, an effect-polymorphic map, and the Wave-T15 and Wave-T18B demos.
func main() []string {
	var clampedI64 []int64 = []any{clamp(42, 0, 10), clamp(-7, 0, 10), clamp(5, 0, 10)}
	var clampedStr []string = []any{clamp("pear", "fig", "kiwi"), clamp("ant", "fig", "kiwi")}
	var clampedScore []Score = []any{clamp(makeScore("mu", 30), makeScore("beta", 7), makeScore("alpha", 12))}
	var rec0 ScoreRec = map[any]any{alSym(":tag"): "omega", alSym(":pts"): 42}
	var rec1 ScoreRec = withTag(alPut(rec0, alSym(":note"), "top"), "prime")
	var convN string = convertI64Str{}.Convert(42)
	var convS string = convertScoreStr{}.Convert(makeScore("omega", 42))
	var lead Score = firstOr(Seq[[]Score, Score](seqList[Score]{}), mergeSort(roster()), makeScore("none", 0))
	leadByte := firstOr(Seq[string, int64](seqStr{}), "Alien", 0)
	return append(
		[]any{
			render(mergeSort(nums())),
			render(mergeSort(fruits())),
			render(mergeSort(roster())),
			render(clampedI64),
			render(clampedStr),
			render(clampedScore),
			render(mapSorted(doublePts, roster())),
			alCat(convN, "/", convS),
			formatRec(rec1),
			alCat(show(lead), "/", alStr(seqList[Score]{}.SeqLen(roster()))),
			alCat("b0=", alStr(leadByte), "/len=", alStr(seqStr{}.SeqLen("Alien"))),
		},
		t18bRows(),
	)
}

