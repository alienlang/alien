// [Alien pure view (go) | 19 fns, 0 structs | 6 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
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

// The Wave-T15 positive program: records with required, nullable and optional keys (the refined `Config` shape is
// declared for its predicates; refined fields at a def boundary fail closed in alien-lean), an open record,
// a two-parameter trait with a return-only parameter, an associated type through a parameterized impl, and
// constrained generics with an equality constraint.
// local
func xalStT15PosSrc() string {
	return alCat("(type Port (i64 p (and (>= p 1) (<= p 65535))))\n", "(type Config (record (:host str) (:port Port) (:tls (? bool)) (:timeout :opt i64)))\n", "(type Opn (record (:host str) &open))\n", "(type Cfg (record (:host str) (:port i64) (:tls (? bool)) (:timeout :opt i64)))\n", "(def endpoint ((c Cfg)) -> str (get c ':host))\n", "(def portof ((c Cfg)) -> i64 (get c ':port))\n", "(def tmo ((c Cfg)) -> any (get-or c ':timeout 5000))\n", "(def has-tmo ((c Cfg)) -> bool (has c ':timeout))\n", "(def secure ((c Cfg)) -> Cfg (put c ':port 443))\n", "(def drop-tmo ((c Cfg)) -> Cfg (del c ':timeout))\n", "(def mk ((c Cfg)) -> Cfg c)\n", "(def via ((c Cfg)) -> str (let (((d Cfg) (mk c))) (get (put d ':port 1) ':host)))\n", "(def opn-host ((o Opn)) -> str (get o ':host))\n", "(trait (Convert a b) (convert ((x a)) -> b))\n", "(impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))\n", "(impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0)))\n", "(def demo1 () -> bool (let (((s bool) (convert 42))) s))\n", "(def demo2 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n", "(def (to2 a b :where (Convert a b)) ((x a)) -> b (convert x))\n", "(def demo3 () -> bool (to2 5))\n", "(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))\n", "(impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))\n", "(impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))\n", "(def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))\n", "(def demo4 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n", "(trait (Ord2 a) (cmp2 ((x a) (y a)) -> i64))\n", "(impl (Ord2 i64) (def cmp2 ((x i64) (y i64)) -> i64 (- x y)))\n", "(def (refret-ok (a Ord2)) ((x a) (y a)) -> (a (>= (cmp2 result x) 0)) x)\n", "(def demo5 () -> i64 (refret-ok 3 1))\n", "(trait (Seq2 c) (:type Elem2) (seq2-at ((xs c) (i i64)) -> (Elem2 c)))\n", "(struct Box2 (v i64))\n", "(impl (Seq2 Box2) (:type Elem2 i64) (def seq2-at ((b Box2) (i i64)) -> i64 7))\n", "(def (t18a-rec-ok c :where (Seq2 c)) ((xs c) (m (map sym str))) -> (Elem2 c) (match m ((record (:path (: p str)) &open) (seq2-at xs (len p))) (_ (seq2-at xs 0))))\n", "(def (t18a-ty-ok c :where (Seq2 c)) ((xs c) (v any)) -> (Elem2 c) (match v ((: s str) (seq2-at xs (len s))) (_ (seq2-at xs 0))))\n", "(def (t18a-ifm-ok c :where (Seq2 c)) ((xs c) (m (map sym i64))) -> (Elem2 c) (if-match (record (:a x) &open) m (seq2-at xs x) (seq2-at xs 0)))\n")
}

// Wave-T15 programs every one of which must be REJECTED at extraction (each fail-closed path).
// local
func xalStT15ExtractNegs() any {
	cfg := "(type Config (record (:host str) (:port i64) (:timeout :opt i64)))"
	cv := alCat("(trait (Convert a b) (convert ((x a)) -> b))", " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0)))")
	return []any{
		alCat(cfg, " (def g ((c Config) (k sym)) -> any (get c k))"),
		alCat(cfg, " (def g ((c Config)) -> any (get c ':prot))"),
		alCat(cfg, " (def g ((c Config)) -> Config (put c ':prot 1))"),
		alCat(cfg, " (def g ((c Config)) -> Config (del c ':host))"),
		alCat(cfg, " (def g ((c Config)) -> any (map-keys c))"),
		alCat(cfg, " (def g ((f (fn () any))) -> any (let (((c Config) (funcall f))) (get c ':host)))"),
		alCat(cfg, " (def g ((x any)) -> any (let (((c Config) x)) (get c ':host)))"),
		alCat(cfg, " (def g () -> Config (map ':host \"h\"))"),
		alCat(cfg, " (def g () -> Config (map ':host \"h\" ':port 1 ':x 2))"),
		"(def g ((o (record (:a i64) &open))) -> any (get o ':b))",
		"(def g ((o (record (:a i64) &open))) -> i64 (len o))",
		"(def g ((c (record (:a i64) (:a i64)))) -> i64 1)",
		"(def g ((c (record (a i64)))) -> i64 1)",
		"(def g ((c (record (:a (list (record (:b i64))))))) -> i64 1)",
		"(type P (i64 p (> p 0))) (def g ((c (record (:a (list P))))) -> i64 1)",
		"(def g ((c (record (:a i64) &open r))) -> i64 1)",
		"(def g ((c (record (:a (fn (i64) i64))))) -> i64 1)",
		"(trait (| c| a) (f ((x a)) -> a))",
		alCat(cv, " (def demo () -> any (convert 42))"),
		alCat(cv, " (trait (D a b) (dd ((x a)) -> b)) (def (zero a b :where (D a b)) ((x a)) -> b (dd x))"),
		"(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (:type Elem (fn (i64) i64)) (def n ((xs i64)) -> i64 0))",
		"(trait (Seq c) (:type Elem) (n ((xs c)) -> i64)) (impl (Seq i64) (def n ((xs i64)) -> i64 0))",
		"(trait (Show a) (shw ((v a)) -> str)) (impl (Show (record (:a i64))) (def shw ((v (record (:a i64)))) -> str \"x\"))",
		"(trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64 bool) (def f ((x i64) (y bool)) -> i64 1)) (impl (a) (C i64 a) (def f ((x i64) (y a)) -> i64 2))",
		alCat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)))", " (def (sum-seq c :where (Seq c) (= (Elem c) i64)) ((xs c)) -> i64 (seq-len xs))", " (def u ((xs (list bool))) -> i64 (sum-seq xs))"),
		"(def f ((x |__xal_rec_00 x|)) -> i64 1)",
		"(def f ((x |__xal_recref_00|)) -> i64 1)",
		"(type Port (i64 p (>= p 1))) (type Inner (record (:port Port))) (type Outer (record (:in Inner))) (def use-o ((o Outer)) -> i64 1)",
		alCat(cfg, " (def g ((c Config)) -> Config (del (put c ':port 443) ':host))"),
		"(type Opn (record (:host str) &open)) (def g ((o Opn)) -> i64 (len (put o ':host \"x\")))",
		alCat(cfg, " (def id ((x any)) -> any x) (def g ((x any)) -> str (let (((c Config) (id x))) (get c ':host)))"),
		"(trait (T a b) (def m ((x a) (y b)) -> i64 0)) (impl (T i64 bool) (def m ((x i64) (y bool)) -> i64 999)) (def demo () -> i64 (m 1 t))",
		"(type I i64) (trait (C a b) (cv ((x a) (y b)) -> i64)) (impl (C i64 bool) (def cv ((x i64) (y bool)) -> i64 1)) (impl (C I bool) (def cv ((x I) (y bool)) -> i64 2))",
		alCat("(trait (T1 a b) (foo ((x a) (y b)) -> i64)) (trait (T2 a b) (foo ((x a) (y b)) -> i64))", " (impl (T1 i64 bool) (def foo ((x i64) (y bool)) -> i64 1)) (impl (T2 i64 bool) (def foo ((x i64) (y bool)) -> i64 2))"),
		alCat("(trait (Show a) (shw ((x a)) -> i64)) (impl ((a Show)) (Show (list a)) (def shw ((x (list a))) -> i64 1))", " (struct Unshow (v i64)) (trait (Wrap a b) (wrp ((x a)) -> b)) (impl ((a Show)) (Wrap a i64) (def wrp ((x a)) -> i64 42))", " (def demo ((xs (list Unshow))) -> i64 (wrp xs))"),
		alCat("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))", " (def (bad a :where (Convert a i64)) ((x a)) -> i64 x) (def f () -> i64 (bad 7))"),
		alCat("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))", " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> i64 (convert x)) (def f () -> i64 (bad 7 8))"),
		alCat("(trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 i64) (def convert ((x i64)) -> i64 x))", " (def (bad a b :where (Convert a b)) ((x a) (y b)) -> b x) (def f () -> i64 (bad 1 2))"),
		alCat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (bad c :where (Seq c)) ((xs c)) -> i64 (seq-at xs 0)) (def f () -> i64 (bad (make-Box 7)))"),
		alCat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (bad c :where (Seq c)) ((xs c)) -> i64 (fx+ (seq-at xs 0) 1)) (def f () -> i64 (bad (make-Box 7)))"),
		alCat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (bad c :where (Seq c)) ((xs c)) -> (Elem c) (seq-len xs)) (def f () -> i64 (bad (make-Box 7)))"),
		alCat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 (Box-v b)))", " (def (h c :where (Seq c)) ((xs c)) -> (Elem c) (seq-at xs 0))", " (def (bad c :where (Seq c)) ((xs c)) -> i64 (h xs)) (def f () -> i64 (bad (make-Box 7)))"),
		alCat("(trait (Eq2 a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super (Eq2 b a) (rf ((x a) (y b)) -> i64))", " (impl (Eq2 i64 i64) (def eqv ((x i64) (y i64)) -> i64 1)) (impl (R i64 i64) (def rf ((x i64) (y i64)) -> i64 1))", " (def (bad a b :where (R a b)) ((x a) (y b)) -> i64 (eqv x y)) (def f () -> i64 (bad 1 2))"),
		alCat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))", " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (match m ((record (:a x) &open) x) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
		alCat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))", " (def (bad c :where (Seq c)) ((xs c) (v any)) -> (Elem c) (match v ((: n i64) n) (_ (seq-at xs 0)))) (def main () -> i64 0)"),
		alCat("(trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-at ((xs c) (i i64)) -> (Elem c)))", " (struct Box (v i64)) (impl (Seq Box) (:type Elem i64) (def seq-len ((b Box)) -> i64 1) (def seq-at ((b Box) (i i64)) -> i64 7))", " (def (bad c :where (Seq c)) ((xs c) (m (map sym i64))) -> (Elem c) (if-match (record (:a x) &open) m x (seq-at xs 0))) (def main () -> i64 0)"),
	}
}

// Lean name of a record shape predicate from the program's record alias (`aIsRec_<h>`, or with `ref` the refined
// boundary guard `aIsRecRef_<h>`).
// local
func xalStT15PredName(alias string, ref bool, forms any) string {
	aliases := xalT15CollectAliases(forms, map[any]any{})
	ra := xalT15RegAliases(
		mapKeys(aliases),
		xalT15Rctx(map[any]any{}, map[any]any{}, map[any]any{}, map[any]any{}, aliases, nil),
	)
	sn := alMapGetOr(alAt(alAt(ra, 2), 0), alias, "")
	return alCat(func() any { if alTruthy(ref) { return "aIsRecRef_" }; return "aIsRec_" }(), alSub(sn, alLen(xalT15RecPfx()), alLen(sn)))
}

// Lean map literal text over `(key . value-text)` entries.
// local
func xalStT15Lmap(kvs any) string {
	return alCat("(AVal.map [", xalJoin(xalStT15LmapItems(kvs, nil), ", "), "])")
}

// Entries of xal-st-t15-lmap.
// local
func xalStT15LmapItems(kvs any, acc any) any {
	if (kvs == nil) {
		return reverse(acc)
	} else {
		return xalStT15LmapItems(
			alTail(kvs),
			alCons(alCat("(AVal.sym \"", alHead(alHead(kvs)), "\", ", alTail(alHead(kvs)), ")"), acc),
		)
	}
}

// A valid Config value (host, port, tls; timeout absent).
// local
func xalStT15GoodCfg() string {
	return xalStT15Lmap(
		[]any{
			alCons(":host", "AVal.str ([104] : List UInt8)"),
			alCons(":port", "AVal.int 8080"),
			alCons(":tls", "AVal.nil"),
		},
	)
}

// Positive theorems appended to the extracted program: the shape and refined predicates accept a valid value, an
// absent optional key is modelled as absent, and `get-or` propagates a trapping default even for a present key.
// local
func xalStT15PosThms(rec string, ref string, opn string) string {
	return alCat("theorem t15_rec_ok : ", rec, " ", xalStT15GoodCfg(), " = true := by simp\n", "theorem t15_ref_ok : ", ref, " ", xalStT15GoodCfg(), " = true := by simp\n", "theorem t15_rec_opt_present : ", rec, " ", xalStT15Lmap(
		[]any{
			alCons(":host", "AVal.str ([104] : List UInt8)"),
			alCons(":port", "AVal.int 1"),
			alCons(":tls", "AVal.nil"),
			alCons(":timeout", "AVal.int 5"),
		},
	), " = true := by simp\n", "theorem t15_open_extra_ok : ", opn, " ", xalStT15Lmap([]any{alCons(":host", "AVal.str ([104] : List UInt8)"), alCons(":x", "AVal.int 1")}), " = true := by simp\n", "theorem t15_getor_trap : aMapGetOr ", xalStT15Lmap([]any{alCons(":a", "AVal.int 1")}), " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.err \"trap\" := by simp\n", "theorem t15_getor_present : aMapGetOr ", xalStT15Lmap([]any{alCons(":a", "AVal.int 1")}), " (AVal.sym \":a\") (AVal.int 7) = AVal.int 1 := by simp\n", "theorem t15_nodup_dup : aMapNoDup ", xalStT15Lmap([]any{alCons(":a", "AVal.int 1"), alCons(":a", "AVal.int 2")}), " = false := by simp\n", "theorem t15_rec_missing_false : ", rec, " ", xalStT15Lmap([]any{alCons(":host", "AVal.str ([104] : List UInt8)"), alCons(":tls", "AVal.nil")}), " = false := by simp\n", "theorem t15_ref_zero_false : ", ref, " ", xalStT15Lmap(
		[]any{
			alCons(":host", "AVal.str ([104] : List UInt8)"),
			alCons(":port", "AVal.int 0"),
			alCons(":tls", "AVal.nil"),
		},
	), " = false := by simp\n", "theorem t15_open_dup_false : ", opn, " ", xalStT15Lmap([]any{alCons(":host", "AVal.str ([104] : List UInt8)"), alCons(":host", "AVal.int 2")}), " = false := by simp\n")
}

// Kernel negatives: each false theorem appended to the extracted program must be refuted.
// local
func xalStT15NegThms(rec string, ref string, opn string) []string {
	return []any{
		alCat("theorem t15_neg_trap : aMapGetOr ", xalStT15Lmap([]any{alCons(":a", "AVal.int 1")}), " (AVal.sym \":a\") (AVal.err \"trap\") = AVal.int 1 := by simp"),
		alCat("theorem t15_neg_ref : ", ref, " ", xalStT15Lmap(
			[]any{
				alCons(":host", "AVal.str ([104] : List UInt8)"),
				alCons(":port", "AVal.int 0"),
				alCons(":tls", "AVal.nil"),
			},
		), " = true := by simp"),
		alCat("theorem t15_neg_missing : ", rec, " ", xalStT15Lmap([]any{alCons(":host", "AVal.str ([104] : List UInt8)"), alCons(":tls", "AVal.nil")}), " = true := by simp"),
		alCat("theorem t15_neg_extra : ", rec, " ", xalStT15Lmap(
			[]any{
				alCons(":host", "AVal.str ([104] : List UInt8)"),
				alCons(":port", "AVal.int 1"),
				alCons(":tls", "AVal.nil"),
				alCons(":x", "AVal.int 2"),
			},
		), " = true := by simp"),
		alCat("theorem t15_neg_kind : ", rec, " ", xalStT15Lmap(
			[]any{
				alCons(":host", "AVal.str ([104] : List UInt8)"),
				alCons(":port", "AVal.str ([56, 48] : List UInt8)"),
				alCons(":tls", "AVal.nil"),
			},
		), " = true := by simp"),
		alCat("theorem t15_neg_dupkey : ", opn, " ", xalStT15Lmap([]any{alCons(":host", "AVal.str ([104] : List UInt8)"), alCons(":host", "AVal.int 2")}), " = true := by simp"),
	}
}

// Insert theorem text before the namespace's closing `end <mod>` line.
// local
func xalStT15Insert(code string, mod string, thms string) string {
	tail := alCat("end ", mod, "\n")
	if ((alLen(code) >= alLen(tail)) &&
		alEqual(alSub(code, alWrap((alLen(code) - alLen(tail))), alLen(code)), tail)) {
		return alCat(alSub(code, 0, alWrap((alLen(code) - alLen(tail)))), thms, "\n", tail)
	} else {
		return alCat(code, "\n", thms, "\n")
	}
}

// Write each negative as its own Lean file; returns the job list and the `(key . path)` pairs.
// local
// !caps: !fs
func xalStT15WriteNegs(negs any, code string, tmpDir string, i int64, jobs any, keys any) any {
	if (negs == nil) {
		return alCons(reverse(jobs), reverse(keys))
	} else {
		key := alCat("t15_neg_", alStr(i))
		p := alCat(tmpDir, "/", key, ".lean")
		writeFile(p, xalStT15Insert(code, "T15Test", alHead(negs)))
		return xalStT15WriteNegs(
			alTail(negs),
			code,
			tmpDir,
			alWrap((i + 1)),
			alCons([]any{key, p}, jobs),
			alCons(alCons(key, p), keys),
		)
	}
}

// The module-scoped Wave-T15 positive program (OM6): multi-parameter and associated-type traits, parameterized and
// concrete impls, a module-internal :where generic, an index-mapped :super default method in an importing module,
// an impl of an imported trait binding `q/Elem` through an alias, and top-level :where generics over `sq/Elem`.
// local
func xalStT15ModPosSrc() string {
	return alCat("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b)) (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))) (impl (Convert bool i64) (def convert ((x bool)) -> i64 (if x 1 0))))\n", "(module sq (export Seq seq-len first-or) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64) (seq-nil ((xs c)) -> (? Elem))) (impl (a) (Seq (list a)) (:type Elem a) (def seq-len ((xs (list a))) -> i64 (len xs)) (def seq-nil ((xs (list a))) -> (? a) nil)) (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1) (def seq-nil ((xs i64)) -> (? i64) nil)) (def (first-or c :where (Seq c)) ((xs c) (d (Elem c))) -> (Elem c) (let ((h (seq-nil xs))) (if (null h) d h))))\n", "(module bj (import cv) (export Bij back) (trait (Bij a b) :super ((Convert a b) (Convert b a)) (def back ((x a) (y b)) -> b (let (((z b) (convert x))) z))) (impl (Bij i64 bool)))\n", "(module m2 (import sq :as q) (export z) (impl (q/Seq str) (:type q/Elem str) (def seq-len ((xs str)) -> i64 (len xs)) (def seq-nil ((xs str)) -> (? str) nil)) (def z ((s str)) -> i64 (ensures (>= result 0)) (q/seq-len s)))\n", "(import cv)\n", "(import sq)\n", "(import bj)\n", "(import m2)\n", "(def demo1 ((b bool)) -> i64 (ensures (>= result 0)) (convert b))\n", "(def (sum-seq c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))\n", "(def demo2 ((xs (list i64))) -> i64 (ensures (>= result 0)) (sum-seq xs))\n", "(def demo3 ((xs (list i64))) -> i64 (first-or xs 0))\n", "(def demo4 () -> bool (back 3 t))\n", "(def demo5 ((s str)) -> i64 (ensures (>= result 0)) (z s))\n")
}

// Shared module prelude of the module negatives: an associated type declared, bound and exported in a module.
// local
func xalStT15Msq() string {
	return alCat("(module sq (export Seq seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1)))")
}

// Module-scoped Wave-T15 programs every one of which must be REJECTED at extraction: flattening accepts nothing
// the flat passes refuse, and module visibility still applies to traits and associated types.
// local
func xalStT15ModExtractNegs() any {
	s := xalStT15Msq()
	cv := alCat("(module cv (export Convert convert) (trait (Convert a b) (convert ((x a)) -> b))", " (impl (Convert i64 bool) (def convert ((x i64)) -> bool (> x 0))))")
	return []any{
		alCat(cv, " (import cv) (def demo () -> any (convert 42))"),
		alCat(s, " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) bool)) ((xs c)) -> i64 (sq/seq-len xs)) (def u () -> i64 (g 1))"),
		alCat(s, " (module m2 (import sq) (export z) (impl (Seq str) (def seq-len ((xs str)) -> i64 2)) (def z () -> i64 1)) (import m2)"),
		alCat("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (sq/Seq c)) ((xs c)) -> i64 1)"),
		alCat("(module sq (export seq-len) (trait (Seq c) (:type Elem) (seq-len ((xs c)) -> i64))", " (impl (Seq i64) (:type Elem i64) (def seq-len ((xs i64)) -> i64 1))) (import sq) (def (g c :where (= (sq/Elem c) i64)) ((xs c)) -> i64 1)"),
		"(module m (export C f) (trait (C a b) (f ((x a)) -> i64)))",
		"(module m (export C f) (trait (C a b) (f ((x a) (y b)) -> i64)) (impl (C i64) (def f ((x i64) (y i64)) -> i64 1)))",
		"(module m (export C) (trait (C a b) (:type m/E) (f ((x a) (y b)) -> i64)))",
	}
}

// Module-scoped programs that extract but carry a false `ensures`: the live kernel must refute each spec theorem.
// local
func xalStT15ModKernelNegs() any {
	s := xalStT15Msq()
	return []any{
		alCat(s, " (import sq) (def (g c :where (sq/Seq c) (= (sq/Elem c) i64)) ((xs c)) -> i64 (sq/seq-len xs))", " (def f () -> i64 (ensures (= result 4)) (g 3))"),
		alCat("(module e (export E eqv R rv) (trait (E a b) (eqv ((x a) (y b)) -> i64)) (trait (R a b) :super ((E b a)) (rv ((x a) (y b)) -> i64))", " (impl (E bool i64) (def eqv ((x bool) (y i64)) -> i64 5)) (impl (E i64 bool) (def eqv ((x i64) (y bool)) -> i64 9))", " (impl (R i64 bool) (def rv ((x i64) (y bool)) -> i64 6))) (import e)", " (def (g a b :where (R a b)) ((x a) (y b)) -> i64 (eqv y x)) (def f ((n i64)) -> i64 (ensures (= result 9)) (g n t))"),
		alCat(s, " (module m2 (import sq) (export z) (impl (Seq str) (:type Elem str) (def seq-len ((xs str)) -> i64 7))", " (def z ((s str)) -> i64 (ensures (= result 8)) (seq-len s))) (import m2)"),
	}
}

// Extracts each module kernel negative to its own Lean file; returns `(cons ok-or-error (cons jobs keys))`.
// local
// !caps: !fs
func xalStT15WriteModNegs(srcs any, tmpDir string, usePre any, i int64, jobs any, keys any) any {
	if (srcs == nil) {
		return alCons(true, alCons(reverse(jobs), reverse(keys)))
	} else {
		pr := xalParseLisp(alHead(srcs))
		if (alHead(pr) == nil) {
			return alCons(alTail(pr), nil)
		} else {
			ok, code, _, _ := xalTranslateProgramOpts(alTail(pr), "T15ModNeg", usePre)
			if (ok == nil) {
				return alCons(alCat("T15 module kernel negative failed to extract: ", code), nil)
			} else {
				key := alCat("t15_mneg_", alStr(i))
				p := alCat(tmpDir, "/", key, ".lean")
				writeFile(p, code)
				return xalStT15WriteModNegs(
					alTail(srcs),
					tmpDir,
					usePre,
					alWrap((i + 1)),
					alCons([]any{key, p}, jobs),
					alCons(alCons(key, p), keys),
				)
			}
		}
	}
}

// Prepares the module-scoped part of the suite: `(vec err jobs path has-model neg-keys)` with `err` nil on success.
// local
// !caps: !fs
func xalStT15PrepMods(tmpDir string, usePre any) any {
	pres := xalParseLisp(xalStT15ModPosSrc())
	if (xalStAllRejectedP(xalStT15ModExtractNegs()) == nil) {
		return []any{"T15 module negative extraction case was not rejected"}
	} else if (alHead(pres) == nil) {
		return []any{alTail(pres)}
	} else {
		ok, code, _, _ := xalTranslateProgramOpts(alTail(pres), "T15ModTest", usePre)
		if (ok == nil) {
			return []any{alCat("T15 module positive failed to extract: ", code)}
		} else {
			p := alCat(tmpDir, "/t15_mods.lean")
			hasModel := alAnd(
				(!(alTruthy(xalStrContainsP(code, "sorry")))),
				func() any {
					return alAnd(
						xalStrContainsP(code, "theorem demo1_spec"),
						func() any {
							return alAnd(
								xalStrContainsP(code, "theorem demo2_spec"),
								func() any {
									return alAnd(
										xalStrContainsP(code, "theorem m2_z_spec"),
										func() any {
											return xalStrContainsP(code, "def __xt15_impl_sqz2fseq_str_sqz2fseqz2dlen")
										},
									)
								},
							)
						},
					)
				},
			)
			nr := func() any {
				writeFile(p, code)
				return xalStT15WriteModNegs(xalStT15ModKernelNegs(), tmpDir, usePre, 0, nil, nil)
			}()
			if (!(alEq(alHead(nr), true))) {
				return []any{alHead(nr)}
			} else {
				return []any{nil, alCons([]any{"t15_mods", p}, alHead(alTail(nr))), p, hasModel, alTail(alTail(nr))}
			}
		}
	}
}

// Prepares the Wave-T15 suite: the positive file (extracted program plus positive theorems), the extraction-time
// rejections, and one file per kernel negative.
// !caps: !fs
func xalStPrepT15(leanBin any, tmpDir any, usePre any) any {
	negs := xalStT15ExtractNegs()
	allRej := xalStAllRejectedP(negs)
	pres := xalParseLisp(xalStT15PosSrc())
	if (allRej == nil) {
		return []any{alSym("done"), nil, "T15 negative extraction case was not rejected"}
	} else if (alHead(pres) == nil) {
		return []any{alSym("done"), nil, alTail(pres)}
	} else if (leanBin == nil) {
		return []any{alSym("skip")}
	} else {
		ok, leanCode, dcnt, _ := xalTranslateProgramOpts(alTail(pres), "T15Test", usePre)
		if (ok == nil) {
			return []any{alSym("done"), nil, alCat("T15 positive suite failed to extract: ", leanCode)}
		} else {
			forms := alTail(pres)
			rec := xalStT15PredName("config", nil, forms)
			ref := xalStT15PredName("config", true, forms)
			opn := xalStT15PredName("opn", nil, forms)
			p := alCat(tmpDir, "/t15_types.lean")
			full := xalStT15Insert(leanCode, "T15Test", xalStT15PosThms(rec, ref, opn))
			hasModel := alAnd(
				xalStrContainsP(leanCode, alCat("def ", rec, " (v : AVal) : Bool")),
				func() any {
					return alAnd(
						xalStrContainsP(leanCode, "aMapNoDup v"),
						func() any {
							return alAnd(
								xalStrContainsP(
									leanCode,
									"decide (aMapLenN v = 3 + (if aMapHasB v (AVal.sym \":timeout\") then 1 else 0))",
								),
								func() any {
									return alAnd(
										xalStrContainsP(leanCode, alCat("def ", ref, " (v : AVal) : Bool")),
										func() any {
											return alAnd(
												xalStrContainsP(leanCode, "def __xt15_impl_convert_i64__bool_convert"),
												func() any {
													return alAnd(
														xalStrContainsP(leanCode, "def __xt15_impl_seq_z28listz20i64z29_seqz2dlen"),
														func() any {
															return alAnd(
																xalStrContainsP(leanCode, "def sum_seq__xt15_z28listz20i64z29"),
																func() any {
																	return xalStrContainsP(leanCode, "theorem demo4_spec")
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
			noSorrySrc := (!(alTruthy(xalStrContainsP(full, "sorry"))))
			nr := func() any {
				writeFile(p, full)
				return xalStT15WriteNegs(xalStT15NegThms(rec, ref, opn), leanCode, tmpDir, 0, nil, nil)
			}()
			mp := xalStT15PrepMods(tmpDir, usePre)
			if (!(alAt(mp, 0) == nil)) {
				return []any{alSym("done"), nil, alAt(mp, 0)}
			} else {
				return []any{
					alSym("run"),
					alCons([]any{"t15_types", p}, xalAppendFast(alHead(nr), alAt(mp, 1))),
					[]any{p, dcnt, xalProperListLen(negs), noSorrySrc, hasModel, alTail(nr), mp},
				}
			}
		}
	}
}

// True when every kernel negative was refuted: non-zero exit with `simp` reducing the false claim to an unsolved
// `False` goal, never a crash, an unknown name or a missing result.
// local
// !caps: !exec
func xalStT15NegsRefutedP(leanBin any, tmpDir any, resMap any, keys any, usePre any) any {
	if (keys == nil) {
		return true
	} else {
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, alHead(alHead(keys)), alTail(alHead(keys)), usePre)
		both := alCat(nth(1, ex), "\n", nth(2, ex))
		return alAnd(
			(!(nth(0, ex) == 0)),
			func() any {
				return alAnd(
					xalStrContainsP(both, "unsolved goals"),
					func() any {
						return alAnd(
							xalStrContainsP(both, "⊢ False"),
							func() any {
								return xalStT15NegsRefutedP(leanBin, tmpDir, resMap, alTail(keys), usePre)
							},
						)
					},
				)
			},
		)
	}
}

// Checks the live Lean results for the Wave-T15 suite.
// !caps: (!io !exec)
func xalStFinishT15(leanBin any, tmpDir any, prep any, resMap any, usePre any) any {
	tag := alAt(prep, 0)
	if alEq(tag, alSym("skip")) {
		return xalStSkip("t15-traits-records-lean4")
	} else if alEq(tag, alSym("done")) {
		return xalStReport("t15-traits-records-lean4", alAt(prep, 1), alAt(prep, 2))
	} else {
		st := alAt(prep, 2)
		ex := xalStGetLeanRes(leanBin, tmpDir, resMap, "t15_types", alAt(st, 0), usePre)
		out := nth(1, ex)
		err := nth(2, ex)
		noSorryAx := xalStNoSorryAxP(out, err)
		noWarn := xalStNoWarnP(out, err)
		kernOk := xalStT15NegsRefutedP(leanBin, tmpDir, resMap, alAt(st, 5), usePre)
		mp := alAt(st, 6)
		mex := xalStGetLeanRes(leanBin, tmpDir, resMap, "t15_mods", alAt(mp, 2), usePre)
		modsOk := alAnd(
			(nth(0, mex) == 0),
			func() any {
				return alAnd(
					alAt(mp, 3),
					func() any {
						return alAnd(
							xalStNoSorryAxP(nth(1, mex), nth(2, mex)),
							func() any {
								return alAnd(
									xalStNoWarnP(nth(1, mex), nth(2, mex)),
									func() any {
										return xalStT15NegsRefutedP(leanBin, tmpDir, resMap, alAt(mp, 4), usePre)
									},
								)
							},
						)
					},
				)
			},
		)
		pass := alAnd(
			(nth(0, ex) == 0),
			func() any {
				return alAnd(
					alAt(st, 3),
					func() any {
						return alAnd(
							noSorryAx,
							func() any {
								return alAnd(
									noWarn,
									func() any {
										return alAnd(alAt(st, 4), func() any { return alAnd(kernOk, func() any { return modsOk }) })
									},
								)
							},
						)
					},
				)
			},
		)
		return xalStReport(
			"t15-traits-records-lean4",
			pass,
			func() any { if alTruthy(pass) { return alCat("exit=0 sorry=0 warnings=0 defuns=", alStr(alAt(st, 1)), " rejected=", alStr(alAt(st, 2)), " kernel_refuted=", alStr(xalProperListLen(alAt(st, 5))), " positive_theorems=10", " module_rejected=", alStr(xalProperListLen(xalStT15ModExtractNegs())), " module_kernel_refuted=", alStr(xalProperListLen(alAt(mp, 4)))) }; return alCat("rc=", alStr(nth(0, ex)), " warn_ok=", func() any { if alTruthy(noWarn) { return "t" }; return "nil" }(), " has_model=", func() any { if alTruthy(alAt(st, 4)) { return "t" }; return "nil" }(), " kernel_refuted=", func() any { if alTruthy(kernOk) { return "t" }; return "nil" }(), " mods_ok=", func() any { if alTruthy(modsOk) { return "t" }; return "nil" }(), " mods_rc=", alStr(nth(0, mex)), " mods_err=", nth(2, mex), " err=", err, " out=", out) }(),
		)
	}
}

