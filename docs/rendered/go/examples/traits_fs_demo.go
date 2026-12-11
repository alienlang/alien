// [Alien pure view (go) | 6 fns, 2 structs | 4 effectful]
package alien

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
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

// Key-value source whose lookups perform effect !e, bound by each impl.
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

// Read-only directory store: key k names the file dir/k.
type FileStore struct {
	Dir string
}

func makeFilestore(dir string) FileStore {
	return FileStore{Dir: dir}
}

func storeMemstoreStoreGet(x MemStore, k string) *string {
	return alNarrow[*string](alGet(memstoreM(x), k))
}

// Alien impl (Store memstore)
func (x MemStore) storeGet(k string) *string {
	return storeMemstoreStoreGet(x, k)
}

var _ Store = MemStore{}

// Drops one trailing newline, so a one-line file reads as its bare value.
// local
func chomp(s string) string {
	if ((alLen(s) > 0) && (alAt(s, alWrap((alLen(s) - 1))) == 10)) {
		return alSub(s, 0, alWrap((alLen(s) - 1)))
	} else {
		return s
	}
}

// !caps: !fs-ro
func storeFilestoreStoreGet(x FileStore, k string) *string {
	path := alCat(filestoreDir(x), "/", k)
	if alTruthy(sysStat(path)) {
		return chomp(readFile(path))
	} else {
		panic("non-exhaustive")
	}
}

// Alien impl (Store filestore)
func (x FileStore) storeGet(k string) *string {
	return storeFilestoreStoreGet(x, k)
}

var _ Store = FileStore{}

// Alien resolves trait method store-get statically; this view forwards to the impls.
func storeGet(x any, k any) *string {
	if _, ok := x.(MemStore); ok {
		return storeMemstoreStoreGet(x.(MemStore), k.(string))
	}
	return storeFilestoreStoreGet(x.(FileStore), k.(string))
}

// Effect-polymorphic lookup with a default: pure for MemStore, !fs-ro for FileStore.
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

// First store in a (dyn (Store !fs-ro)) chain holding k, or d; each call is charged !fs-ro.
// local
// !caps: !fs-ro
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

// Pure and !fs-ro lookups, then one heterogeneous trait-object chain over both instances.
// !caps: !fs-ro
func main() []string {
	var mem MemStore = makeMemstore(map[any]any{"ostype": "mem-first", "lang": "alien"})
	var disk FileStore = makeFilestore("/proc/sys/kernel")
	var chain []Store = []Store{Store(disk), Store(mem)}
	return []any{
		alCat("mem=", fetchOr(mem, "lang", "?")),
		alCat("disk=", fetchOr(disk, "ostype", "?"), "/", fetchOr(disk, "no-such-key", "-")),
		alCat("chain=", dynFetch(chain, "ostype", "-"), "/", dynFetch(chain, "lang", "-"), "/", dynFetch(chain, "zz", "-")),
	}
}

