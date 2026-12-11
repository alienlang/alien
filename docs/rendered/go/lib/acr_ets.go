// [Alien pure view (go) | 40 fns, 3 structs | 26 effectful]
// effects: spawn=1
package acr_ets

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }
func alDel(m any, k any) map[any]any {
	mp, ok := m.(map[any]any)
	if !ok { panic("map-del: expected map") }
	out := make(map[any]any, len(mp))
	for mk, mv := range mp { if mk != k { out[mk] = mv } }
	return out
}
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_ets

// export: etstable, etsshardcmd, etsshardreply, ets-new, ets-put, ets-get, ets-has, ets-del, ets-get-many, ets-put-many, ets-update-counter, ets-size, ets-keys, ets-delete-table

// import acr_ref as ref

// Non-inlinable hook stub rewritten by acr-pass to (call.rt (sym rt_acr_pid_alive) p).
// local
// !caps: !actors
func __acr_rt_pid_alive[M any](p AlPid[M]) bool {
	_s := self()
	if alEq(p, _s) {
		return true
	} else {
		return pidp(p)
	}
}

// Allocate a process-wide unique correlation reference (falling back to clock only on stock runtime).
// local
// !caps: (!io !actors)
func etsFreshRef() int64 {
	r := ref.acrMakeRef()
	if (r == nil) {
		return sysTimeNs()
	} else {
		return r
	}
}

// Reply messages sent from a shard actor back to the calling actor.
type EtsShardReply interface {
	isEtsShardReply()
}

type EtsReplyOk struct {
	Ref int64
}

func (EtsReplyOk) isEtsShardReply() {}

type EtsReplyVal struct {
	Ref int64
	Val *string
}

func (EtsReplyVal) isEtsShardReply() {}

type EtsReplyBool struct {
	Ref int64
	Flag bool
}

func (EtsReplyBool) isEtsShardReply() {}

type EtsReplyInt struct {
	Ref int64
	Num int64
}

func (EtsReplyInt) isEtsShardReply() {}

type EtsReplyKeys struct {
	Ref int64
	Ks []string
}

func (EtsReplyKeys) isEtsShardReply() {}

type EtsReplyMany struct {
	Ref int64
	Entries []struct{ Head string; Tail string }
}

func (EtsReplyMany) isEtsShardReply() {}

type EtsReplyErr struct {
	Ref int64
	Reason AlSym
}

func (EtsReplyErr) isEtsShardReply() {}

// Command messages accepted by each ETS shard actor; deadline is an absolute sys-time-ns (0 = none).
type EtsShardCmd interface {
	isEtsShardCmd()
}

type EtsCmdPut struct {
	Key string
	Val string
	ReplyTo AlPid[EtsShardReply]
	Ref int64
	Deadline int64
}

func (EtsCmdPut) isEtsShardCmd() {}

type EtsCmdGet struct {
	Key string
	ReplyTo AlPid[EtsShardReply]
	Ref int64
	Deadline int64
}

func (EtsCmdGet) isEtsShardCmd() {}

type EtsCmdHas struct {
	Key string
	ReplyTo AlPid[EtsShardReply]
	Ref int64
	Deadline int64
}

func (EtsCmdHas) isEtsShardCmd() {}

type EtsCmdDel struct {
	Key string
	ReplyTo AlPid[EtsShardReply]
	Ref int64
	Deadline int64
}

func (EtsCmdDel) isEtsShardCmd() {}

type EtsCmdUpdateCounter struct {
	Key string
	Delta int64
	ReplyTo AlPid[EtsShardReply]
	Ref int64
	Deadline int64
}

func (EtsCmdUpdateCounter) isEtsShardCmd() {}

type EtsCmdSize struct {
	ReplyTo AlPid[EtsShardReply]
	Ref int64
	Deadline int64
}

func (EtsCmdSize) isEtsShardCmd() {}

type EtsCmdKeys struct {
	ReplyTo AlPid[EtsShardReply]
	Ref int64
	Deadline int64
}

func (EtsCmdKeys) isEtsShardCmd() {}

type EtsCmdGetMany struct {
	Keys []string
	ReplyTo AlPid[EtsShardReply]
	Ref int64
	Deadline int64
}

func (EtsCmdGetMany) isEtsShardCmd() {}

type EtsCmdPutMany struct {
	Entries []struct{ Head string; Tail string }
	ReplyTo AlPid[EtsShardReply]
	Ref int64
	Deadline int64
}

func (EtsCmdPutMany) isEtsShardCmd() {}

type EtsCmdStop struct{}

func (EtsCmdStop) isEtsShardCmd() {}

// Sharded ETS table handle holding the list of typed shard actor pids.
type EtsTable struct {
	Shards []AlPid[EtsShardCmd]
	NShards int64
}

func makeEtstable(shards []AlPid[EtsShardCmd], nShards int64) EtsTable {
	return EtsTable{Shards: shards, NShards: nShards}
}

// Accumulate a DJB2-style hash one byte at a time for string keys.
// local
func hashBytesLoop(s string, i int64, n int64, h int64) int64 {
	if (i >= n) {
		return h
	} else {
		return hashBytesLoop(
			s,
			alWrap((i + 1)),
			n,
			(alWrap((alWrap((alWrap(alShl(h, 5)) + h)) + alAt(s, i))) & 2147483647),
		)
	}
}

// Deterministic non-negative shard index for a string key.
// local
func etsHashKey(key string, nShards int64) int64 {
	return alMod(hashBytesLoop(key, 0, alLen(key), 5381), nShards)
}

// Largest 61-bit fixnum; counters never leave the fixnum range so shard arithmetic cannot trap.
// local
func etsFxMax() int64 {
	return 1152921504606846975
}

// Smallest 61-bit fixnum.
// local
func etsFxMin() int64 {
	return -1152921504606846976
}

// Accumulate a decimal magnitude with fixnum-only arithmetic, checking acc*10+d <= max before each step;
// nil on a non-digit byte or when the magnitude would exceed the largest fixnum.
// local
func etsParseDigits(s string, i int64, n int64, acc int64) *int64 {
	if (i >= n) {
		return acc
	} else {
		b := alAt(s, i)
		if ((b < 48) || (b > 57)) {
			return nil
		} else {
			d := alWrap((b - 48))
			if (acc > alWrap(alDiv(alWrap((etsFxMax() - d)), 10))) {
				return nil
			} else {
				return etsParseDigits(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 10)) + d)))
			}
		}
	}
}

// Parse an optionally negative decimal string into a fixnum; nil when malformed or out of fixnum range.
// The one magnitude above the largest fixnum, the smallest fixnum itself, is matched exactly.
// local
func etsParseFixnum(s string) *int64 {
	n := alLen(s)
	neg := ((n > 0) && (alAt(s, 0) == 45))
	start := func() any { if alTruthy(neg) { return 1 }; return 0 }()
	if (start >= n) {
		return nil
	} else if alEqual(s, "-1152921504606846976") {
		return etsFxMin()
	} else {
		mag := etsParseDigits(s, start, n, 0)
		if (mag == nil) {
			return nil
		} else if alTruthy(neg) {
			return alWrap((0 - mag))
		} else {
			return mag
		}
	}
}

// Add delta to the counter text, returning the new fixnum or a failure symbol ('badarg / 'overflow);
// the range check runs before the addition so fixnum arithmetic never wraps.
// local
func etsCounterAdd(curText *string, delta int64) any /* int64 | AlSym */ {
	cur := func() any { if (curText == nil) { return 0 }; return etsParseFixnum(curText) }()
	if (cur == nil) {
		return alSym("badarg")
	} else if ((delta > 0) && (cur > alWrap((etsFxMax() - delta)))) {
		return alSym("overflow")
	} else if ((delta < 0) && (cur < alWrap((etsFxMin() - delta)))) {
		return alSym("overflow")
	} else {
		return alWrap((cur + delta))
	}
}

// True when a request deadline has passed, so the shard drops it without applying it.
// local
// !caps: !io
func etsExpiredP(deadline int64) bool {
	return ((deadline > 0) && (sysTimeNs() > deadline))
}

// Collect only present keys without a separate membership probe.
// local
func etsReadEntries(data map[string]string, keys []string, acc []struct{ Head string; Tail string }) []struct{ Head string; Tail string } {
	if (keys == nil) {
		return acc
	} else {
		key := alHead(keys)
		value := alMapGetOr(data, key, nil)
		return etsReadEntries(
			data,
			alTail(keys),
			func() any { if (value == nil) { return acc }; return alCons(alCons(key, value), acc) }(),
		)
	}
}

// Apply writes in list order so later duplicate keys win.
// local
func etsWriteEntries(data map[string]string, entries []struct{ Head string; Tail string }) map[string]string {
	if (entries == nil) {
		return data
	} else {
		entry := alHead(entries)
		return etsWriteEntries(alPut(data, alHead(entry), alTail(entry)), alTail(entries))
	}
}

// Shard actor recv-match TCO loop managing one partition of the key-value table.
// local
// !caps: (!io !actors)
func etsShardLoop(data map[string]string) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(EtsCmdPut); ok {
		key := __xar_v.Key
		_ = key
		val := __xar_v.Val
		_ = val
		from := __xar_v.ReplyTo
		_ = from
		ref_2 := __xar_v.Ref
		_ = ref_2
		dl := __xar_v.Deadline
		_ = dl
		if alTruthy(etsExpiredP(dl)) {
			return etsShardLoop(data)
		} else {
			send(from, EtsReplyOk{Ref: ref_2})
			return etsShardLoop(alPut(data, key, val))
		}
	}
	if __xar_v, ok := __xar_msg.(EtsCmdGet); ok {
		key := __xar_v.Key
		_ = key
		from := __xar_v.ReplyTo
		_ = from
		ref_2 := __xar_v.Ref
		_ = ref_2
		dl := __xar_v.Deadline
		_ = dl
		if alTruthy(etsExpiredP(dl)) {
			_ = nil
		} else {
			send(from, EtsReplyVal{Ref: ref_2, Val: alMapGetOr(data, key, nil)})
		}
		return etsShardLoop(data)
	}
	if __xar_v, ok := __xar_msg.(EtsCmdHas); ok {
		key := __xar_v.Key
		_ = key
		from := __xar_v.ReplyTo
		_ = from
		ref_2 := __xar_v.Ref
		_ = ref_2
		dl := __xar_v.Deadline
		_ = dl
		if alTruthy(etsExpiredP(dl)) {
			_ = nil
		} else {
			send(from, EtsReplyBool{Ref: ref_2, Flag: alHas(data, key)})
		}
		return etsShardLoop(data)
	}
	if __xar_v, ok := __xar_msg.(EtsCmdDel); ok {
		key := __xar_v.Key
		_ = key
		from := __xar_v.ReplyTo
		_ = from
		ref_2 := __xar_v.Ref
		_ = ref_2
		dl := __xar_v.Deadline
		_ = dl
		if alTruthy(etsExpiredP(dl)) {
			return etsShardLoop(data)
		} else {
			data1 := func() any { if alHas(data, key) { return alDel(data, key) }; return data }()
			send(from, EtsReplyOk{Ref: ref_2})
			return etsShardLoop(data1)
		}
	}
	if __xar_v, ok := __xar_msg.(EtsCmdUpdateCounter); ok {
		key := __xar_v.Key
		_ = key
		delta := __xar_v.Delta
		_ = delta
		from := __xar_v.ReplyTo
		_ = from
		ref_2 := __xar_v.Ref
		_ = ref_2
		dl := __xar_v.Deadline
		_ = dl
		if alTruthy(etsExpiredP(dl)) {
			return etsShardLoop(data)
		} else {
			res := etsCounterAdd(alMapGetOr(data, key, nil), delta)
			if symbolp(res) {
				send(from, EtsReplyErr{Ref: ref_2, Reason: res})
				return etsShardLoop(data)
			} else {
				var newVal int64 = res
				send(from, EtsReplyInt{Ref: ref_2, Num: newVal})
				return etsShardLoop(alPut(data, key, alStr(newVal)))
			}
		}
	}
	if __xar_v, ok := __xar_msg.(EtsCmdSize); ok {
		from := __xar_v.ReplyTo
		_ = from
		ref_2 := __xar_v.Ref
		_ = ref_2
		dl := __xar_v.Deadline
		_ = dl
		if alTruthy(etsExpiredP(dl)) {
			_ = nil
		} else {
			send(from, EtsReplyInt{Ref: ref_2, Num: alLen(data)})
		}
		return etsShardLoop(data)
	}
	if __xar_v, ok := __xar_msg.(EtsCmdKeys); ok {
		from := __xar_v.ReplyTo
		_ = from
		ref_2 := __xar_v.Ref
		_ = ref_2
		dl := __xar_v.Deadline
		_ = dl
		if alTruthy(etsExpiredP(dl)) {
			_ = nil
		} else {
			send(from, EtsReplyKeys{Ref: ref_2, Ks: mapKeys(data)})
		}
		return etsShardLoop(data)
	}
	if __xar_v, ok := __xar_msg.(EtsCmdGetMany); ok {
		keys := __xar_v.Keys
		_ = keys
		from := __xar_v.ReplyTo
		_ = from
		ref_2 := __xar_v.Ref
		_ = ref_2
		dl := __xar_v.Deadline
		_ = dl
		if alTruthy(etsExpiredP(dl)) {
			_ = nil
		} else {
			send(from, EtsReplyMany{Ref: ref_2, Entries: etsReadEntries(data, keys, nil)})
		}
		return etsShardLoop(data)
	}
	if __xar_v, ok := __xar_msg.(EtsCmdPutMany); ok {
		entries := __xar_v.Entries
		_ = entries
		from := __xar_v.ReplyTo
		_ = from
		ref_2 := __xar_v.Ref
		_ = ref_2
		dl := __xar_v.Deadline
		_ = dl
		if alTruthy(etsExpiredP(dl)) {
			return etsShardLoop(data)
		} else {
			data1 := etsWriteEntries(data, entries)
			send(from, EtsReplyOk{Ref: ref_2})
			return etsShardLoop(data1)
		}
	}
	if _, ok := __xar_msg.(EtsCmdStop); ok {
		return alSym("stopped")
	}
	return etsShardLoop(data)
}

// Spawn n shard actors and collect their typed pids.
// local
// !caps: (!io !actors)
func etsSpawnShards(n int64, acc []AlPid[EtsShardCmd]) []AlPid[EtsShardCmd] {
	if (n <= 0) {
		return acc
	} else {
		var p AlPid[EtsShardCmd] = spawn(
			func() any {
				return etsShardLoop(map[any]any{})
			},
			nil,
		)
		return etsSpawnShards(alWrap((n - 1)), alCons(p, acc))
	}
}

// Create a new sharded ETS table with at least 1 actor shard.
// !caps: (!io !actors)
func etsNew(nShards int64) EtsTable {
	n := func() any { if (nShards < 1) { return 1 }; return nShards }()
	pids := etsSpawnShards(n, nil)
	return makeEtstable(pids, n)
}

// Route a key to its shard actor pid.
// local
func etsShardFor(tbl EtsTable, key string) AlPid[EtsShardCmd] {
	return nth(etsHashKey(key, etstableNShards(tbl)), etstableShards(tbl))
}

// Milliseconds a request may wait in a shard queue before it is dropped unapplied.
// local
func etsTimeoutMs() int64 {
	return 10000
}

// Absolute deadline for a new request.
// local
// !caps: !io
func etsDeadline() int64 {
	return alWrap((sysTimeNs() + alWrap((etsTimeoutMs() * 1000000))))
}

// Caller wait: the request deadline plus a grace period for a reply sent just before it.
// local
func etsWaitMs() int64 {
	return alWrap((etsTimeoutMs() + 2000))
}

// Discard replies left over from earlier timed-out calls; calls are synchronous, so none are current.
// local
// !caps: !actors
func etsFlushStale() bool {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return true
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(EtsReplyOk); ok {
			return etsFlushStale()
		}
		if _, ok := __xar_m.(EtsReplyVal); ok {
			return etsFlushStale()
		}
		if _, ok := __xar_m.(EtsReplyBool); ok {
			return etsFlushStale()
		}
		if _, ok := __xar_m.(EtsReplyInt); ok {
			return etsFlushStale()
		}
		if _, ok := __xar_m.(EtsReplyKeys); ok {
			return etsFlushStale()
		}
		if _, ok := __xar_m.(EtsReplyMany); ok {
			return etsFlushStale()
		}
		if _, ok := __xar_m.(EtsReplyErr); ok {
			return etsFlushStale()
		}
		panic("non-exhaustive")
	}
}

// Emit a scalar shard call with a fresh ref and dead-shard fast-fail, matching only its reply and optional error.
// macro
func etsKeyRpc(tbl any, key any, command any, args any, reply any, field any, errorReply any) any {
	guard := []any{alSym("fx="), alSym("r2#"), alSym("ref#")}
	pat := func() any { if alTruthy(field) { return []any{reply, alSym("r2#"), field} }; return []any{reply, alSym("r2#")} }()
	ok := []any{
		pat,
		alSym(":when"),
		guard,
		func() any { if alTruthy(field) { return field }; return true }(),
	}
	timeout := []any{[]any{alSym(":after"), []any{alSym("ets-wait-ms")}}, nil}
	clauses := func() any {
		if alTruthy(errorReply) {
			return []any{
				ok,
				[]any{[]any{errorReply, alSym("r2#"), alSym("_")}, alSym(":when"), guard, nil},
				timeout,
			}
		} else {
			return []any{ok, timeout}
		}
	}()
	return []any{
		alSym("let"),
		[]any{[]any{alSym("sh#"), []any{alSym("ets-shard-for"), tbl, key}}},
		[]any{
			alSym("if"),
			[]any{alSym("not"), []any{alSym("__acr_rt_pid_alive"), alSym("sh#")}},
			nil,
			[]any{
				alSym("progn"),
				[]any{alSym("ets-flush-stale")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{[]any{alSym("me#"), []any{alSym("pid"), alSym("etsshardreply")}}, []any{alSym("self")}},
						[]any{alSym("ref#"), []any{alSym("ets-fresh-ref")}},
					},
					[]any{
						alSym("send"),
						alSym("sh#"),
						alCons(command, alCons(key, append(args, []any{alSym("me#"), alSym("ref#"), []any{alSym("ets-deadline")}}))),
					},
					alCons(alSym("recv-match"), clauses),
				},
			},
		},
	}
}

// Insert or update a key-value pair in the sharded ETS table.
// !caps: (!io !actors)
func etsPut(tbl EtsTable, key string, val string) bool {
	return etsKeyRpc(tbl, key, etscmdput, val(), etsreplyok, nil, nil)
}

// Retrieve the value for a key, or nil if absent.
// !caps: (!io !actors)
func etsGet(tbl EtsTable, key string) *string {
	return etsKeyRpc(tbl, key, etscmdget, nil, etsreplyval, val, nil)
}

// Check whether a key exists in the sharded ETS table.
// !caps: (!io !actors)
func etsHas(tbl EtsTable, key string) bool {
	return etsKeyRpc(tbl, key, etscmdhas, nil, etsreplybool, flag, nil)
}

// Delete a key from the sharded ETS table.
// !caps: (!io !actors)
func etsDel(tbl EtsTable, key string) bool {
	return etsKeyRpc(tbl, key, etscmddel, nil, etsreplyok, nil, nil)
}

// Atomically add delta to a decimal counter key, returning nil on invalid input, overflow or timeout.
// !caps: (!io !actors)
func etsUpdateCounter(tbl EtsTable, key string, delta int64) *int64 {
	return etsKeyRpc(tbl, key, etscmdupdatecounter, delta(), etsreplyint, val, etsreplyerr)
}

// Group keys by shard; a read does not need to preserve input order.
// local
func etsGroupKeys(keys []string, n int64, groups map[int64][]string) map[int64][]string {
	if (keys == nil) {
		return groups
	} else {
		key := alHead(keys)
		idx := etsHashKey(key, n)
		return etsGroupKeys(alTail(keys), n, alPut(groups, idx, alCons(key, alMapGetOr(groups, idx, nil))))
	}
}

// Accumulate writes in reverse input order. Reverse each group before sending.
// local
func etsGroupEntries(entries []struct{ Head string; Tail string }, n int64, groups map[int64][]struct{ Head string; Tail string }) map[int64][]struct{ Head string; Tail string } {
	if (entries == nil) {
		return groups
	} else {
		entry := alHead(entries)
		idx := etsHashKey(alHead(entry), n)
		return etsGroupEntries(
			alTail(entries),
			n,
			alPut(groups, idx, alCons(entry, alMapGetOr(groups, idx, nil))),
		)
	}
}

// Bound each wait against the same batch deadline with the scalar reply grace period.
// local
// !caps: !io
func etsBatchWait(deadline int64) int64 {
	left := alWrap((alWrap((deadline + 2000000000)) - sysTimeNs()))
	if (left <= 0) {
		return 0
	} else {
		return alWrap((alWrap(alDiv(left, 1000000)) + 1))
	}
}

// Send one read batch per populated live shard; returns nil immediately if any target shard is dead.
// local
// !caps: !actors
func etsSendReads(shards []AlPid[EtsShardCmd], idx int64, groups map[int64][]string, me AlPid[EtsShardReply], ref int64, deadline int64) bool {
	if (shards == nil) {
		return true
	} else {
		keys := alMapGetOr(groups, idx, nil)
		if (keys == nil) {
			return etsSendReads(alTail(shards), alWrap((idx + 1)), groups, me, ref, deadline)
		} else if (!alTruthy(__acr_rt_pid_alive(alHead(shards)))) {
			return nil
		} else {
			send(alHead(shards), EtsCmdGetMany{Keys: keys, ReplyTo: me, Ref: ref, Deadline: deadline})
			return etsSendReads(alTail(shards), alWrap((idx + 1)), groups, me, ref, deadline)
		}
	}
}

// Send each populated live shard one ordered write batch; returns nil immediately if any target shard is dead.
// local
// !caps: !actors
func etsSendWrites(shards []AlPid[EtsShardCmd], idx int64, groups map[int64][]struct{ Head string; Tail string }, me AlPid[EtsShardReply], ref int64, deadline int64) bool {
	if (shards == nil) {
		return true
	} else {
		entries := alMapGetOr(groups, idx, nil)
		if (entries == nil) {
			return etsSendWrites(alTail(shards), alWrap((idx + 1)), groups, me, ref, deadline)
		} else if (!alTruthy(__acr_rt_pid_alive(alHead(shards)))) {
			return nil
		} else {
			send(
				alHead(shards),
				EtsCmdPutMany{Entries: reverse(entries), ReplyTo: me, Ref: ref, Deadline: deadline},
			)
			return etsSendWrites(alTail(shards), alWrap((idx + 1)), groups, me, ref, deadline)
		}
	}
}

// Merge shard replies as they arrive, discarding partial read results on timeout.
// local
// !caps: (!io !actors)
func etsAwaitReads(n int64, ref int64, deadline int64, acc map[string]string) *map[string]string {
	if (n == 0) {
		return acc
	} else {
		__xar_msg := alRecvTimeout(etsBatchWait(deadline)) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(EtsReplyMany); ok {
				r2 := __xar_v.Ref
				_ = r2
				entries := __xar_v.Entries
				_ = entries
				if (r2 == ref) {
					return etsAwaitReads(alWrap((n - 1)), ref, deadline, etsWriteEntries(acc, entries))
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Acknowledge success only after every destination shard completes its batch.
// local
// !caps: (!io !actors)
func etsAwaitWrites(n int64, ref int64, deadline int64) bool {
	if (n == 0) {
		return true
	} else {
		__xar_msg := alRecvTimeout(etsBatchWait(deadline)) // recv-match
		if __xar_msg == nil {
			return nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(EtsReplyOk); ok {
				r2 := __xar_v.Ref
				_ = r2
				if (r2 == ref) {
					return etsAwaitWrites(alWrap((n - 1)), ref, deadline)
				}
			}
			panic("non-exhaustive")
		}
	}
}

// Read one snapshot per occupied shard, omitting missing keys. Return nil on dead shard or timeout.
// !caps: (!io !actors)
func etsGetMany(tbl EtsTable, keys []string) *map[string]string {
	if (keys == nil) {
		return map[any]any{}
	} else {
		groups := etsGroupKeys(keys, etstableNShards(tbl), map[any]any{})
		_flushed := etsFlushStale()
		ref_2 := etsFreshRef()
		deadline := etsDeadline()
		if alTruthy(etsSendReads(etstableShards(tbl), 0, groups, self(), ref_2, deadline)) {
			return etsAwaitReads(alLen(groups), ref_2, deadline, map[any]any{})
		} else {
			panic("non-exhaustive")
		}
	}
}

// Write independently across shards; last duplicate wins. Failure may leave partial writes.
// !caps: (!io !actors)
func etsPutMany(tbl EtsTable, entries []struct{ Head string; Tail string }) bool {
	if (entries == nil) {
		return true
	} else {
		groups := etsGroupEntries(entries, etstableNShards(tbl), map[any]any{})
		_flushed := etsFlushStale()
		ref_2 := etsFreshRef()
		deadline := etsDeadline()
		if alTruthy(etsSendWrites(etstableShards(tbl), 0, groups, self(), ref_2, deadline)) {
			return etsAwaitWrites(alLen(groups), ref_2, deadline)
		} else {
			panic("non-exhaustive")
		}
	}
}

// Accumulate shard sizes by querying each live shard sequentially (skipping dead shards without hanging).
// local
// !caps: (!io !actors)
func etsSizeLoop(tbl EtsTable, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		shard := nth(i, etstableShards(tbl))
		if (!alTruthy(__acr_rt_pid_alive(shard))) {
			return etsSizeLoop(tbl, alWrap((i + 1)), n, acc)
		} else {
			var me AlPid[EtsShardReply] = self()
			ref_2 := etsFreshRef()
			_s := send(shard, EtsCmdSize{ReplyTo: me, Ref: ref_2, Deadline: etsDeadline()})
			sz := func() any {
				__xar_msg := alRecvTimeout(etsWaitMs()) // recv-match
				if __xar_msg == nil {
					return 0
				} else {
					__xar_m := alAt(__xar_msg, 1)
					if __xar_v, ok := __xar_m.(EtsReplyInt); ok {
						r2 := __xar_v.Ref
						_ = r2
						val := __xar_v.Num
						_ = val
						if (r2 == ref_2) {
							return val
						}
					}
					return nil
				}
			}()
			return etsSizeLoop(tbl, alWrap((i + 1)), n, alWrap((acc + sz)))
		}
	}
}

// Return the total number of entries across all shards (not an atomic cross-shard snapshot).
// !caps: (!io !actors)
func etsSize(tbl EtsTable) int64 {
	etsFlushStale()
	return etsSizeLoop(tbl, 0, etstableNShards(tbl), 0)
}

// Accumulate keys from each live shard sequentially (skipping dead shards without hanging).
// local
// !caps: (!io !actors)
func etsKeysLoop(tbl EtsTable, i int64, n int64, acc []string) []string {
	if (i >= n) {
		return acc
	} else {
		shard := nth(i, etstableShards(tbl))
		if (!alTruthy(__acr_rt_pid_alive(shard))) {
			return etsKeysLoop(tbl, alWrap((i + 1)), n, acc)
		} else {
			var me AlPid[EtsShardReply] = self()
			ref_2 := etsFreshRef()
			_s := send(shard, EtsCmdKeys{ReplyTo: me, Ref: ref_2, Deadline: etsDeadline()})
			ks := func() any {
				__xar_msg := alRecvTimeout(etsWaitMs()) // recv-match
				if __xar_msg == nil {
					return nil
				} else {
					__xar_m := alAt(__xar_msg, 1)
					if __xar_v, ok := __xar_m.(EtsReplyKeys); ok {
						r2 := __xar_v.Ref
						_ = r2
						val := __xar_v.Ks
						_ = val
						if (r2 == ref_2) {
							return val
						}
					}
					return nil
				}
			}()
			return etsKeysLoop(tbl, alWrap((i + 1)), n, append(acc, ks))
		}
	}
}

// Return all keys across all shards as a single flat list (not an atomic cross-shard snapshot).
// !caps: (!io !actors)
func etsKeys(tbl EtsTable) []string {
	etsFlushStale()
	return etsKeysLoop(tbl, 0, etstableNShards(tbl), nil)
}

// Send stop signal to each shard actor in the list.
// local
// !caps: !actors
func etsDeleteShards(shards []AlPid[EtsShardCmd]) bool {
	if (shards == nil) {
		return true
	} else {
		send(alHead(shards), EtsCmdStop{})
		return etsDeleteShards(alTail(shards))
	}
}

// Delete the entire ETS table by asking every shard actor to stop (asynchronous; no exit barrier).
// !caps: !actors
func etsDeleteTable(tbl EtsTable) bool {
	return etsDeleteShards(etstableShards(tbl))
}

