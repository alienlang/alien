// [Alien pure view (go) | 7 fns, 0 structs | 1 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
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

// Shared Port and PrivPort refinement prelude.
// local
func xanStT18Port() string {
	return "(type Port (i64 p (and (>= p 1) (<= p 65535)))) (type PrivPort (Port p (<= p 1023)))"
}

// Wave-T18D container-element refinement positives (part 1: lists and vectors).
// local
func xanStT18GoodLv() any {
	p := xanStT18Port()
	return []any{
		alCat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))"),
		alCat(p, " (def second-port ((xs (list Port))) -> i64 (requires (>= (len xs) 2)) (ensures (>= result 1)) (car (cdr xs)))"),
		alCat(p, " (def nth-port ((xs (list Port)) (i i64)) -> i64 (requires (and (>= i 0) (< i (len xs))))", " (ensures (and (>= result 1) (<= result 65535))) (nth i xs))"),
		alCat(p, " (def hd-or0 ((xs (list Port))) -> i64 (ensures (>= result 0)) (list-head-or xs 0))"),
		alCat(p, " (def hd-orp ((xs (list Port))) -> Port (list-head-or xs 80))"),
		alCat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (ensures (>= result 0)) (first-port (list 80 443)))"),
		alCat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (let ((xs (list 80 443))) (first-port xs)))"),
		alCat(p, " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (first-port (list)))"),
		alCat(p, " (def mk-list () -> (list Port) (list 80 443))"),
		alCat(p, " (def add-port ((xs (list Port)) (q Port)) -> (list Port) (cons q xs))"),
		alCat(p, " (def add-lit ((xs (list Port))) -> (list Port) (let ((ys (cons 443 xs))) ys))"),
		alCat(p, " (def v0 ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (>= result 1)) (vec-ref v 0))"),
		alCat(p, " (def a0 ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (<= result 65535)) (at v 0))"),
		alCat(p, " (def vg0 ((v (vec Port))) -> i64 (ensures (>= result 0)) (vec-get-or v 0 0))"),
		alCat(p, " (def vgp ((v (vec Port))) -> Port (vec-get-or v 0 80))"),
		alCat(p, " (def vs ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 443))"),
		alCat(p, " (def vp ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (ensures (= result 443))", " (vec-ref (put v 0 443) 0))"),
		alCat(p, " (def mk-vec () -> (vec Port) (vec 80 443))"),
		alCat(p, " (def mk-vlit () -> (vec Port) #(80 443))"),
		alCat(p, " (def mk-vmake () -> (vec Port) (vec-make 3 80))"),
		alCat(p, " (def use-v ((v (vec Port))) -> i64 (vec-len v))", " (def ok () -> i64 (let ((v (vec 80 443))) (use-v v)))"),
		alCat(p, " (def v2 ((v (vec Port 2))) -> i64 (ensures (>= result 1)) (vec-ref v 1))"),
		alCat(p, " (def ok-vgo-wrap ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))", " (ensures (and (>= result 1) (<= result 65535))) (vec-get-or v -1 0))"),
		alCat(p, " (def ok-pgo-wrap ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2))", " (ensures (and (>= result 1) (<= result 65535))) (pvec-get-or v -1 0))"),
		alCat(p, " (def ok-vgo-wrap-rb ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))", " (ensures (= result 443)) (vec-get-or (vec-set v 1 443) -1 999))"),
		alCat(p, " (def ok-vgo-oob-neg ((v (vec Port))) -> i64 (requires (= (vec-len v) 2))", " (ensures (= result 999)) (vec-get-or v -3 999))"),
	}
}

// Wave-T18D container-element refinement positives (part 2: pvecs, maps, subtyping, aliases and modules).
// local
func xanStT18GoodPm() any {
	p := xanStT18Port()
	return []any{
		alCat(p, " (def pv0 ((v (pvec Port))) -> i64 (requires (> (pvec-len v) 0)) (ensures (>= result 1)) (pvec-ref v 0))"),
		alCat(p, " (def pvg ((v (pvec Port))) -> i64 (ensures (>= result 0)) (pvec-get-or v 0 0))"),
		alCat(p, " (def pvs ((v (pvec Port))) -> (pvec Port) (requires (> (pvec-len v) 0)) (pvec-set v 0 443))"),
		alCat(p, " (def mk-pv () -> (pvec Port) (pvec-push (pvec-push (pvec-empty) 80) 443))"),
		alCat(p, " (def use-pv ((v (pvec Port))) -> i64 (pvec-len v))", " (def ok () -> i64 (let ((v (pvec-push (pvec-empty) 80))) (use-pv v)))"),
		alCat(p, " (def mg1 ((m (map str Port)) (k str)) -> i64 (requires (has m k)) (ensures (>= result 1)) (get m k))"),
		alCat(p, " (def mg2 ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (if (map-has m k) (map-get m k) 80))"),
		alCat(p, " (def mg3 ((m (map str Port)) (k str)) -> i64 (ensures (>= result 0))", " (let ((v (get m k))) (if (null v) 0 v)))"),
		alCat(p, " (def mgo ((m (map str Port)) (k str)) -> i64 (ensures (>= result 0)) (get-or m k 0))"),
		alCat(p, " (def mgop ((m (map str Port)) (k str)) -> Port (map-get-or m k 80))"),
		alCat(p, " (def mput ((m (map str Port)) (k str)) -> i64 (ensures (= result 443)) (get (put m k 443) k))"),
		alCat(p, " (def mdel ((m (map str Port)) (k str)) -> (map str Port) (del m k))"),
		alCat(p, " (def mk-map () -> (map str Port) (map \"http\" 80 \"https\" 443))"),
		alCat(p, " (def use-m ((m (map sym Port))) -> i64 (ensures (>= result 0)) (get-or m ':http 0))", " (def ok () -> i64 (let ((m (map ':http 80 ':https 443))) (use-m m)))"),
		alCat(p, " (def mk-empty () -> (map str Port) (make-map))"),
		alCat(p, " (def f ((xs (list Port))) -> i64 (len xs)) (def g ((xs (list PrivPort))) -> i64 (f xs))"),
		alCat(p, " (def g ((xs (vec PrivPort))) -> (vec Port) xs)"),
		alCat(p, " (def g ((m (map str PrivPort))) -> (map str Port) m)"),
		alCat(p, " (def count-raw ((xs (list i64))) -> i64 (len xs)) (def g ((xs (list Port))) -> i64 (count-raw xs))"),
		alCat(p, " (type P2 Port) (def g ((xs (list P2))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))"),
		"(type NES (str s (> (len s) 0))) (def f ((xs (vec NES))) -> i64 (requires (> (vec-len xs) 0)) (ensures (> result 0)) (len (vec-ref xs 0)))",
		"(module mp (export P hd) (type P (i64 p (>= p 1))) (def hd ((xs (list P))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs))))",
	}
}

// Wave-T18D open-record (&open) and refined-record positives.
// local
func xanStT18GoodOpenRec() any {
	p := xanStT18Port()
	ocfg := "(type OpenCfg (record (:host str) (:port i64) (:timeout :opt i64) &open))"
	return []any{
		alCat(ocfg, " (def g ((r OpenCfg)) -> i64 (get r ':port))"),
		alCat(ocfg, " (def go ((r OpenCfg)) -> i64 (get-or r ':timeout 5000))"),
		alCat(ocfg, " (def h ((r OpenCfg)) -> bool (has r ':host))"),
		alCat(ocfg, " (def ho ((r OpenCfg)) -> bool (has r ':timeout))"),
		alCat(ocfg, " (def p ((r OpenCfg)) -> OpenCfg (put r ':port 443))"),
		alCat(ocfg, " (def po ((r OpenCfg)) -> OpenCfg (put r ':timeout 1000))"),
		alCat(ocfg, " (def d ((r OpenCfg)) -> OpenCfg (del r ':timeout))"),
		alCat(p, " (type ORef (record (:host str) (:port Port) &open))", " (def gp ((r ORef)) -> i64 (ensures (>= result 1)) (get r ':port))", " (def sp ((r ORef)) -> ORef (put r ':port 443))", " (def ok1 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 80)))", " (def ok2 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 80 ':extra 99)))"),
		alCat(p, " (type OOpt (record (:host str) (:port :opt Port) &open))", " (def gp ((r OOpt)) -> i64 (ensures (>= result 1)) (get-or r ':port 80))", " (def ok1 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\")))", " (def ok2 () -> i64 (ensures (>= result 1)) (gp (map ':host \"h\" ':port 443)))"),
		alCat(p, " (type P2 Port) (type OP2 (record (:port P2) &open))", " (def gp ((r OP2)) -> i64 (ensures (>= result 1)) (get r ':port))"),
		alCat(p, " (type Full (record (:host str) (:port Port) (:extra i64)))", " (type Narrow (record (:host str) (:port Port) &open))", " (def gp ((r Narrow)) -> i64 (ensures (>= result 1)) (get r ':port))", " (def call-it ((c Full)) -> i64 (ensures (>= result 1)) (gp c))"),
		alCat("(type Wide (record (:a i64) (:b str) &open)) (type Slim (record (:a i64) &open))", " (def proj ((w Wide)) -> Slim w)"),
		"(type In (record (:z i64))) (type Out (record (:i In) &open)) (def f ((o Out)) -> i64 (get (get o ':i) ':z))",
		"(type EmptyOpen (record &open)) (def id-open ((r EmptyOpen)) -> EmptyOpen r) (def mk () -> EmptyOpen (map ':x 1))",
		"(def mk-nested-vec () -> (vec (vec i64)) (vec-make 2 (vec 1 2)))",
		"(def mk-nested-empty () -> (vec (vec i64)) (vec-make 2 (vec)))",
		"(def mk-exint-let ((x int)) -> (vec int) (let ((w (vec-make 2 x))) w))",
		"(def mk-exint-big () -> (vec int) (vec-make 2 (* 1000000000000 1000000000000)))",
	}
}

// Wave-T18D container-element refinement negatives: `(source . expected-error-substring)`.
// local
func xanStT18BadContainers() any {
	p := xanStT18Port()
	fp := "(def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))"
	return []any{
		alCons(alCat(p, " ", fp, " (def bad () -> i64 (first-port (list 1 0 3)))"), "could not prove"),
		alCons(alCat(p, " ", fp, " (def bad () -> i64 (let ((xs (list 1 0 3))) (first-port xs)))"), "could not prove"),
		alCons(alCat(p, " ", fp, " (def bad ((xs (list i64))) -> i64 (first-port xs))"), "Cannot discharge element refinement"),
		alCons(alCat(p, " (def uv ((v (vec Port))) -> i64 (vec-len v)) (def bad ((v (vec i64))) -> i64 (uv v))"), "Cannot discharge element refinement"),
		alCons(alCat(p, " (def up ((v (pvec Port))) -> i64 (pvec-len v)) (def bad ((v (pvec i64))) -> i64 (up v))"), "Cannot discharge element refinement"),
		alCons(alCat(p, " (def um ((m (map str Port))) -> i64 (get-or m \"a\" 0)) (def bad ((m (map str i64))) -> i64 (um m))"), "Cannot discharge element refinement"),
		alCons(alCat(p, " (def bad ((x i64)) -> (list Port) (list x))"), "could not prove"),
		alCons(alCat(p, " (def bad ((xs (list Port))) -> (list Port) (cons 0 xs))"), "could not prove"),
		alCons(alCat(p, " (def bad ((xs (list Port))) -> (list Port) (let ((ys (cons 0 xs))) ys))"), "could not prove"),
		alCons(alCat(p, " (def bad ((xs (list i64))) -> (list Port) (cons 80 xs))"), "Cannot discharge element refinement"),
		alCons(alCat(p, " (def bad ((x i64)) -> (vec Port) (vec-make 2 x))"), "could not prove"),
		alCons("(def bad () -> (vec i64) (vec-make 2 \"bad\"))", "vec-make element type mismatch"),
		alCons("(def bad ((x int)) -> (vec i64) (vec-make 2 x))", "vec-make element type mismatch"),
		alCons("(def bad ((x int)) -> (vec i64) (let ((w (vec-make 2 x))) w))", "Return type mismatch"),
		alCons("(def bad () -> (vec i64) (vec-make 2 (* 1000000000000 1000000000000)))", "vec-make i64 fix61"),
		alCons("(def bad () -> (vec i64) (let ((w (vec-make 2 (* 1000000000000 1000000000000)))) w))", "vec-make i64 fix61"),
		alCons("(def bad () -> (vec i64) (let* ((w (vec-make 2 (* 1000000000000 1000000000000)))) w))", "vec-make i64 fix61"),
		alCons(alCat(p, " (def bad () -> (vec Port) #(80 0))"), "could not prove"),
		alCons(alCat(p, " (def bad ((v (vec Port))) -> (vec Port) (requires (> (vec-len v) 0)) (vec-set v 0 0))"), "could not prove"),
		alCons(alCat(p, " (def bad ((v (vec Port))) -> i64 (requires (> (vec-len v) 0)) (vec-ref (put v 0 0) 0))"), "could not prove"),
		alCons(alCat(p, " (def bad ((v (pvec Port))) -> (pvec Port) (requires (> (pvec-len v) 0)) (pvec-set v 0 0))"), "could not prove"),
		alCons(alCat(p, " (def bad ((v (pvec Port))) -> (pvec Port) (pvec-push v 0))"), "could not prove"),
		alCons(alCat(p, " (def bad ((m (map str Port))) -> (map str Port) (put m \"k\" 0))"), "could not prove"),
		alCons(alCat(p, " (def bad () -> (map str Port) (map \"ok\" 80 \"bad\" 0))"), "could not prove"),
		alCons(alCat(p, " (def bad ((xs (list Port))) -> i64 (ensures (>= result 1)) (car xs))"), "non-empty list"),
		alCons(alCat(p, " (def bad ((xs (list Port))) -> i64 (nth 0 xs))"), "index < len"),
		alCons(alCat(p, " (def bad ((v (vec Port))) -> i64 (at v 0))"), "index < len"),
		alCons(alCat(p, " (def bad ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get m k))"), "Return type mismatch"),
		alCons(alCat(p, " (def bad ((m (map str Port)) (k str)) -> i64 (ensures (>= result 1)) (get-or m k 0))"), "could not prove ensures"),
		alCons(alCat(p, " (def bad ((v (vec Port))) -> i64 (ensures (>= result 1)) (vec-get-or v 0 0))"), "could not prove ensures"),
		alCons(alCat(p, " (def bad ((xs (list Port))) -> i64 (ensures (>= result 1)) (list-head-or xs 0))"), "could not prove ensures"),
		alCons(alCat(p, " (def bad-vgo ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (ensures (= result 999)) (vec-get-or v -1 999))"), "could not prove ensures"),
		alCons(alCat(p, " (def bad-pgo ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2)) (ensures (= result 999)) (pvec-get-or v -1 999))"), "could not prove ensures"),
		alCons(alCat(p, " (def bad-vgo2 ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (ensures (= result 999)) (vec-get-or v -2 999))"), "could not prove ensures"),
		alCons(alCat(p, " (def bad-vr ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (vec-ref v -1))"), "index >= 0"),
		alCons(alCat(p, " (def bad-at ((v (vec Port))) -> i64 (requires (= (vec-len v) 2)) (at v -1))"), "index >= 0"),
		alCons(alCat(p, " (def bad-pr ((v (pvec Port))) -> i64 (requires (= (pvec-len v) 2)) (pvec-ref v -1))"), "index >= 0"),
		alCons(alCat(p, " (def bad-nth ((xs (list Port))) -> i64 (requires (= (len xs) 2)) (nth -1 xs))"), "index >= 0"),
		alCons(alCat(p, " (def bad ((xs (list Port))) -> (list PrivPort) xs)"), "could not prove"),
		alCons("(type Taut (i64 x (= x x))) (def u ((xs (list Taut))) -> i64 1) (def bad ((v (vec i64))) -> i64 (requires (> (vec-len v) 0)) (let ((xs (list (vec-ref v 0)))) (u xs)))", "Unvalidated value"),
		alCons(alCat(p, " ", fp, " (def bad ((xs (list i64))) -> i64 !io (first-port xs))"), "cannot be discharged in a non-pure body"),
		alCons(alCat(p, " (def bad ((m (map Port i64))) -> i64 1)"), "where nothing discharges its predicate"),
		alCons(alCat(p, " (def bad ((xs (vec (list Port)))) -> i64 1)"), "where nothing discharges its predicate"),
		alCons(alCat(p, " (def bad ((xs (? (list Port)))) -> i64 1)"), "where nothing discharges its predicate"),
		alCons(alCat(p, " (def bad ((tp (tuple Port i64))) -> i64 1)"), "where nothing discharges its predicate"),
	}
}

// Wave-T18D open-record (&open) and refined-record negatives: `(source . expected-error-substring)`.
// local
func xanStT18BadOpenRec() any {
	p := xanStT18Port()
	return []any{
		alCons("(type O (record (:host str) &open)) (def bad ((r O)) -> bool (ensures (not result)) (has r ':extra))", "undeclared key :extra of an open record"),
		alCons("(type O (record (:host str) &open)) (def bad ((r O)) -> any (get r ':extra))", "undeclared key :extra of an open record"),
		alCons("(type O (record (:host str) &open)) (def bad ((r O)) -> i64 (get-or r ':extra 0))", "undeclared key :extra of an open record"),
		alCons("(type O (record (:host str) &open)) (def bad ((r O)) -> O (put r ':extra 1))", "record has no key :extra"),
		alCons("(type O (record (:host str) &open)) (def bad ((r O)) -> i64 (ensures (= result 1)) (len r))", "len of an open record"),
		alCons("(type O (record (:host str) &open)) (def bad ((r O)) -> any (map-keys r))", "map-keys of a record"),
		alCons("(type O (record (:host str) &open)) (def bad ((r O)) -> any (map-vals r))", "map-vals of a record"),
		alCons("(type O (record (:host str) &open)) (def bad ((r O) (k sym)) -> any (get r k))", "dynamic key"),
		alCons(alCat(p, " (type Cfg (record (:host str) (:port Port)))", " (def use-cfg ((c Cfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"), "could not prove requires of use-cfg"),
		alCons(alCat(p, " (type OCfg (record (:host str) (:port Port) &open))", " (def use-cfg ((c OCfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0)))"), "could not prove requires of use-cfg"),
		alCons(alCat(p, " (type OCfg (record (:host str) (:port Port) &open))", " (def use-cfg ((c OCfg)) -> i64 (get c ':port)) (def bad () -> i64 (use-cfg (map ':host \"h\" ':port 0 ':extra 1)))"), "could not prove requires of use-cfg"),
		alCons(alCat(p, " (type OOpt (record (:host str) (:port :opt Port) &open))", " (def use-opt ((c OOpt)) -> i64 (get-or c ':port 80)) (def bad () -> i64 (use-opt (map ':host \"h\" ':port 0)))"), "could not prove requires of use-opt"),
		alCons(alCat(p, " (type P2 Port) (type OP2 (record (:port P2) &open))", " (def use-p2 ((c OP2)) -> i64 (get c ':port)) (def bad () -> i64 (use-p2 (map ':port 0)))"), "could not prove requires of use-p2"),
		alCons(alCat(p, " (type OCfg (record (:host str) (:port Port) &open)) (def bad ((r OCfg)) -> OCfg (put r ':port 0))"), "could not prove ensures"),
		alCons("(type O (record (:host str) &open)) (type C (record (:host str))) (def bad ((r O)) -> C r)", "record value returned"),
		alCons("(type O1 (record (:host str) &open)) (type O2 (record (:host str) (:timeout :opt i64) &open)) (def bad ((r O1)) -> O2 r)", "open record may hold key :timeout at another type"),
		alCons(alCat(p, " (type In (record (:port Port) &open)) (type Out (record (:in In) &open)) (def bad ((o Out)) -> i64 1)"), "record with refined fields nested in record field :in"),
		alCons("(type O (record (:host str) &open)) (def f ((r O)) -> str (get r ':host)) (def bad () -> str (f (map ':host \"h\" ':x (/ 1 0))))", "divisor != 0"),
	}
}

// Wave-T18D suite: container-element refinements and open records (&open), positives + negatives + counted certs.
// !caps: (!io !try)
func xanStT18ContainerRefOpenRec() any {
	good := xanAppendFast(xanStT18GoodLv(), xanAppendFast(xanStT18GoodPm(), xanStT18GoodOpenRec()))
	bad := xanAppendFast(xanStT18BadContainers(), xanStT18BadOpenRec())
	gr := xanStT15AllGood(good, 0)
	br := xanStT15AllBad(bad, 0)
	cnt1 := xanVerifySource(alCat(xanStT18Port(), " (def first-port ((xs (list Port))) -> i64 (ensures (>= result 0)) (if (null xs) 0 (car xs)))", " (def ok () -> i64 (first-port (list 80 443)))"))
	cnt2 := xanVerifySource(alCat(xanStT18Port(), " (type OCfg (record (:host str) (:port Port) &open))", " (def gp ((r OCfg)) -> i64 (ensures (>= result 1)) (get r ':port))", " (def ok () -> i64 (gp (map ':host \"h\" ':port 80 ':extra 1)))"))
	ok := alAnd(
		alHead(gr),
		func() any {
			return alAnd(alHead(br), func() any { return alAnd(alHead(cnt1), func() any { return alHead(cnt2) }) })
		},
	)
	return xanStReport(
		"t18-container-ref-open-rec",
		ok,
		func() any {
			if (!alTruthy(alHead(gr))) {
				return alCat("positive suite failed: ", alStr(alTail(gr)))
			} else if (!alTruthy(alHead(br))) {
				return alCat("negative suite failed: ", alStr(alTail(br)))
			} else if (!alTruthy(alHead(cnt1))) {
				return alCat("counted container-ref positive failed: ", alStr(alTail(cnt1)))
			} else if (!alTruthy(alHead(cnt2))) {
				return alCat("counted open-record positive failed: ", alStr(alTail(cnt2)))
			} else {
				return alCat("positive=", alStr(alTail(gr)), " rejected=", alStr(alTail(br)), "/", alStr(alTail(br)), " container_vcs=", alStr(alAt(alTail(cnt1), 3)), " container_kernel_certs=", alStr(alAt(alTail(cnt1), 4)), " open_rec_vcs=", alStr(alAt(alTail(cnt2), 3)), " open_rec_kernel_certs=", alStr(alAt(alTail(cnt2), 4)))
			}
		}(),
	)
}

