// [Alien pure view (go) | 18 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alVecGetOr(v any, i any, d any) any {
	xs, ok := v.([]any)
	if !ok {
		panic("vec-get-or: expected vec")
	}
	var idx int64
	switch iv := i.(type) {
	case int64:
		idx = iv
	case int:
		idx = int64(iv)
	default:
		panic("vec-get-or: expected integer index")
	}
	if idx < 0 {
		idx += int64(len(xs))
	}
	if idx < 0 || idx >= int64(len(xs)) {
		return d
	}
	return xs[idx]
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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case int:
		return int64(v)
	case float64:
		return int64(v)
	case string:
		var n int64
		neg := false
		i := 0
		if i < len(v) && v[i] == '-' { neg = true; i++ }
		for ; i < len(v) && v[i] >= '0' && v[i] <= '9'; i++ { n = n*10 + int64(v[i]-'0') }
		if neg { return -n }
		return n
	default:
		return 0
	}
}
func alAssert(ok bool, kind string) { if !ok { panic(kind + " contract failed") } }

// Alien `int` is an exact integer; this Go view spells it as 64-bit AlInt: int arithmetic is checked and
// panics past the int64 range, and an integer literal beyond it is a compile error.
type AlInt = int64

type UserId int64

type Port int64

type Buf []int64

// Pure numeric weight trait implemented separately for UserId, its base i64, and Port.
// Alien trait Weight: statically monomorphized, zero runtime dispatch.
type Weight interface {
	weightOf() int64
}

func weightUseridWeightOf(x UserId) int64 {
	v := int64(x)
	if ((v >= 0) && (v < 1000000)) {
		return (v + 10)
	} else {
		return 10
	}
}

// Alien impl (Weight userid)
type WeightDynUserid struct{ recv UserId }

func (w WeightDynUserid) weightOf() int64 {
	return weightUseridWeightOf(w.recv)
}

var _ Weight = WeightDynUserid{}

func weightI64WeightOf(x int64) int64 {
	if ((x >= 0) && (x < 1000000)) {
		return (x + 100)
	} else {
		return 100
	}
}

// Alien impl (Weight i64)
type WeightDynI64 struct{ recv int64 }

func (w WeightDynI64) weightOf() int64 {
	return weightI64WeightOf(w.recv)
}

var _ Weight = WeightDynI64{}

func weightPortWeightOf(x Port) int64 {
	return int64(x)
}

// Alien impl (Weight port)
type WeightDynPort struct{ recv Port }

func (w WeightDynPort) weightOf() int64 {
	return weightPortWeightOf(w.recv)
}

var _ Weight = WeightDynPort{}

// Alien resolves trait method weight-of statically; this view forwards to the impls.
func weightOf(x any) int64 {
	if _, ok := x.(UserId); ok {
		return weightUseridWeightOf(x.(UserId))
	}
	if _, ok := x.(int64); ok {
		return weightI64WeightOf(x.(int64))
	}
	return weightPortWeightOf(x.(Port))
}

// Reads the validated numeric port out of a Port newtype, statically guaranteed in 1..65535.
func portNumber(p Port) int64 {
	result := int64(p)
	alAssert(((result >= 1) && (result <= 65535)), "ensures")
	return result
}

// Increments a port below 65535 while preserving the Port refinement contract.
func bumpPort(p Port) Port {
	alAssert((int64(p) < 65535), "requires")
	return Port((int64(p) + 1))
}

// Sums two closed-world (dyn Weight) values, verified against every packed Weight instance.
func sumDynWeights(a Weight, b Weight) int64 {
	result := (a.weightOf() + b.weightOf())
	alAssert(((result >= 2) && (result <= 2100000)), "ensures")
	return result
}

// Reads the length of a borrowed &Buf through borrow projection without consuming ownership.
// local
// &borrow: b: &buf
func bufLen(b Buf) int64 {
	return alLen([]int64(b))
}

// Reads slot 0 of a borrowed &Buf safely without consuming the caller's unique handle.
// local
// &borrow: b: &buf
func bufHead(b Buf) int64 {
	return alVecGetOr([]int64(b), 0, 0)
}

// Updates slot 0 of an affine Buf in place via FBIP and returns the updated Buf handle.
// local
func bufSetHead(b Buf, v int64) Buf {
	if (alLen([]int64(b)) > 0) {
		return Buf(vecSet([]int64(b), 0, v))
	} else {
		return b
	}
}

// Borrows an affine Buf twice, updates slot 0 in place via FBIP, and sums len, old, and new heads.
func bufRoundtrip(b Buf, v int64) int64 {
	n := bufLen(b)
	before := bufHead(b)
	b2 := bufSetHead(b, v)
	after := bufHead(b2)
	if ((n >= 0) &&
		(n <= 1000000) &&
		(before >= -1000000) &&
		(before <= 1000000) &&
		(after >= -1000000) &&
		(after <= 1000000)) {
		return (n + (before + after))
	} else {
		return 0
	}
}

// Closed-world pack driver supplying concrete UserId and Port pack sites for sum-dyn-weights.
func packAndSumDyn(u UserId, p Port) AlInt {
	return sumDynWeights(Weight(WeightDynUserid{recv: u}), Weight(WeightDynPort{recv: p}))
}

// Verifiable refined Port entry proving bump-port produces a valid port in 1..65535.
func verifyPortDemo() int64 {
	result := portNumber(bumpPort(Port(8080)))
	alAssert(((result >= 1) && (result <= 65535)), "ensures")
	return result
}

// Affine Buf demo entry exercising &Buf borrow projection and post-borrow FBIP update (native-verified).
func verifyBufDemo() int64 {
	return bufRoundtrip(Buf([]any{10, 20, 30}), 50)
}

type Meters float64

// Adds two distances using unboxed f64 parameters and return without allocating any wrapper.
// local
func addMeters(a Meters, b Meters) Meters {
	return Meters((float64(a) + float64(b)))
}

// Scales a distance by a constant factor while preserving the nominal Meters type.
// local
func scaleMeters(m Meters, k float64) Meters {
	return Meters((float64(m) * k))
}

// Computes the scaled distance in meters as an integer, shared by eval-demo and main.
// local
func demoMeters() int64 {
	return alInt(float64(scaleMeters(addMeters(Meters(1.5), Meters(2.5)), 3.0)))
}

// Runs the UserId, unboxed Meters, refined Port, and affine Buf subset (matches alien-eval identically).
func evalDemo() []int64 {
	uid := UserId(7)
	uid2 := UserId(12)
	return []any{int64(uid2), demoMeters(), verifyPortDemo(), verifyBufDemo()}
}

// Runs all nominal, unboxed f64, refined, coexisting trait/dyn, and affine/borrow newtype demos.
func main() []AlInt {
	uid := UserId(7)
	uid2 := UserId(12)
	return []any{
		int64(uid2),
		demoMeters(),
		verifyPortDemo(),
		weightOf(uid),
		weightOf(7),
		packAndSumDyn(uid, Port(8081)),
		verifyBufDemo(),
	}
}

