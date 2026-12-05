// [Alien pure view (go) | 178 fns, 22 structs | 96 effectful]
// effects: sys-exec=1, spawn=8
package acr_qos

// Alien semantics helpers used below
type AlSym string

type AlPid[M any] any

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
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
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alRecv() any { return nil }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// module acr_qos

// export: qosconfig, qos-build-flag-p, qos-config, qos-config-from-environ, qos-config-from-file, qos-enabled-p, qos-parse-cpu-list, qos-format-cpu-list, qos-affinity-syscall-nr, qos-get-affinity, qos-thread-affinity, qos-cpu-count, qos-threads, qos-thread-cpu, qos-set-thread-affinity, qos-pin-worker, qos-pin-workers, qos-pin-tool, qostask, qosreply, qosworkercmd, qoscmd, qosstats, qossubmit, qosdone, qosfailed, qossubmitted, qosprioack, qoscancelack, qosstatsack, qoslaneack, qosstopack, qos-sched-start, qos-sched-start-opts, qos-sched-start-capped, qos-submit, qos-await, qos-call, qos-spawn-lane, qos-set-priority, qos-stats, qos-sched-stop, qos-lane-norm, qosmeter, qosguardmsg, qosnotice, qosdown, qoshandle, qoshandoff, qoshandoffmsg, qos-spawn-quota, qos-charge, qos-release, qos-check-quota, qos-quota-stats, qoshandle-id, qoshandle-worker, qoshandle-guard, qosconfig-enabled, qosconfig-source, qosconfig-pin-workers, qosconfig-heap-quota-kb, qosconfig-mbox-watermark, qoschancmd, qoschanreply, qoschanstats, qossendresult, qosrecvresult, qosaccepted, qosfull, qostimedout, qosdeadconsumer, qosclosed, qosgot, qosempty, qosrecvtimedout, qosrecvclosed, qosrecvdenied, qos-chan-new, qos-chan-bind, qos-try-send, qos-send-backpressure, qos-recv, qos-chan-stats, qos-chan-close

// import acr_supervisor as sup

// import result as res

// Compile-time `--acr-rt-qos` stamp: the driver's rt-qos entries rewrite this exact form to t.
// local
func qosBuildFlagP() bool {
	return nil
}

// Effective rt-qos configuration: whether QoS enforcement defaults are on, why, and the knob values.
type QosConfig struct {
	Enabled bool
	Source AlSym
	PinWorkers bool
	HeapQuotaKb int64
	MboxWatermark int64
}

func makeQosconfig(enabled bool, source AlSym, pinWorkers bool, heapQuotaKb int64, mboxWatermark int64) QosConfig {
	return QosConfig{Enabled: enabled, Source: source, PinWorkers: pinWorkers, HeapQuotaKb: heapQuotaKb, MboxWatermark: mboxWatermark}
}

// Parse a non-negative decimal integer at [i, n) of s, returning -1 on an empty, non-digit, or
// oversized (> 12 digits) field; the bound is checked before multiplying, so it never wraps.
// local
func qosParseUintLoop(s string, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else if ((alAt(s, i) >= 48) && (alAt(s, i) <= 57) && (acc < 100000000000)) {
		return qosParseUintLoop(
			s,
			alWrap((i + 1)),
			n,
			alWrap((alWrap((func() any { if (acc < 0) { return 0 }; return acc }() * 10)) + alWrap((alAt(s, i) - 48)))),
		)
	} else {
		return -1
	}
}

// Parse a whole string as a non-negative decimal integer, or -1 when it is malformed or empty.
// local
func qosParseUint(s *string) int64 {
	if ((s == nil) || (alLen(s) == 0)) {
		return -1
	} else {
		return qosParseUintLoop(s, 0, alLen(s), -1)
	}
}

// Index of the first NUL byte at or after i in s, or n when none remains.
// local
func qosNulAt(s string, i int64, n int64) int64 {
	if (i >= n) {
		return n
	} else if (alAt(s, i) == 0) {
		return i
	} else {
		return qosNulAt(s, alWrap((i + 1)), n)
	}
}

// Scan NUL-separated KEY=VALUE records from i for the exact prefix pfx.
// local
func qosEnvironScan(env string, pfx string, i int64, n int64) *string {
	if (i >= n) {
		return nil
	} else {
		e := qosNulAt(env, i, n)
		if alTruthy(stringEqAt(env, i, pfx)) {
			return alSub(env, alWrap((i + alLen(pfx))), e)
		} else {
			return qosEnvironScan(env, pfx, alWrap((e + 1)), n)
		}
	}
}

// Look up one variable in a raw /proc/self/environ image (exact name match), or nil.
// local
func qosEnvironGet(env string, name string) *string {
	return qosEnvironScan(env, alCat(name, "="), 0, alLen(env))
}

// Build the effective configuration from a raw environ image and the compile-time stamp; the
// knobs are ignored unless rt-qos is enabled, so stray variables never change a non-QoS build.
func qosConfigFromEnviron(env string, buildFlag bool) QosConfig {
	onEnv := alEqual(qosEnvironGet(env, "ALIEN_ACR_RT_QOS"), "1")
	enabled := alOr(buildFlag, func() any { return onEnv })
	src := func() any {
		if alTruthy(buildFlag) {
			return alSym(":flag")
		} else if alTruthy(onEnv) {
			return alSym(":env")
		} else {
			return alSym(":off")
		}
	}()
	pin := alAnd(enabled, func() any { return alEqual(qosEnvironGet(env, "ALIEN_ACR_PIN_WORKERS"), "1") })
	qkb := qosParseUint(qosEnvironGet(env, "ALIEN_ACR_HEAP_QUOTA_KB"))
	wm := qosParseUint(qosEnvironGet(env, "ALIEN_ACR_MBOX_WATERMARK"))
	return makeQosconfig(
		enabled,
		src,
		pin,
		func() any { if (alTruthy(enabled) && (qkb > 0)) { return qkb }; return 0 }(),
		func() any { if (alTruthy(enabled) && (wm > 0)) { return wm }; return 0 }(),
	)
}

// Configuration from a raw environ image file (as /proc/self/environ); a missing, unreadable or
// non-regular path is trapped and reads as an empty environment instead of raising.
// !caps: (!fs-ro !try)
func qosConfigFromFile(path string, buildFlag bool) QosConfig {
	env := qosReadProc(path)
	return qosConfigFromEnviron(func() any { if (env == nil) { return "" }; return env }(), buildFlag)
}

// Effective rt-qos configuration of the running process.
// !caps: (!fs-ro !try)
func qosConfig() QosConfig {
	return qosConfigFromFile("/proc/self/environ", qosBuildFlagP())
}

// True when rt-qos was requested by `--acr-rt-qos` or ALIEN_ACR_RT_QOS=1.
// !caps: (!fs-ro !try)
func qosEnabledP() bool {
	return qosconfigEnabled(qosConfig())
}

// Largest CPU id and largest CPU count a cpulist may name (Linux NR_CPUS tops out far below).
// local
func qosCpuIdMax() int64 {
	return 65535
}

// Push lo..hi (inclusive, ascending) onto a reversed accumulator.
// local
func qosAddRange(lo int64, hi int64, acc []int64) []int64 {
	if (lo > hi) {
		return acc
	} else {
		return qosAddRange(alWrap((lo + 1)), hi, alCons(lo, acc))
	}
}

// Parse one decimal CPU id at [i, n) as (pair value end); value -1 when there is no digit or the id
// exceeds qos-cpu-id-max (checked before each multiply, so accumulation never wraps).
// local
func qosCpuNum(s string, i int64, n int64, acc int64, any_2 bool) struct{ Head int64; Tail int64 } {
	if ((i < n) && (alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		v := alWrap((alWrap((acc * 10)) + alWrap((alAt(s, i) - 48))))
		if (v > qosCpuIdMax()) {
			return alCons(-1, i)
		} else {
			return qosCpuNum(s, alWrap((i + 1)), n, v, true)
		}
	} else {
		return alCons(func() any { if alTruthy(any_2) { return acc }; return -1 }(), i)
	}
}

// Parse comma-separated `a` / `a-b` tokens strictly from i; nil on any malformed token (signs,
// stray bytes, empty fields, reversed ranges) or once more than qos-cpu-id-max + 1 ids accumulate.
// local
func qosCpuTokens(s string, i int64, n int64, acc []int64, cnt int64) *[]int64 {
	a := qosCpuNum(s, i, n, 0, nil)
	lo := alHead(a)
	j := alTail(a)
	if (lo < 0) {
		return nil
	} else {
		rng := ((j < n) && (alAt(s, j) == 45))
		b := func() any { if alTruthy(rng) { return qosCpuNum(s, alWrap((j + 1)), n, 0, nil) }; return alCons(lo, j) }()
		hi := alHead(b)
		k := alTail(b)
		cnt1 := alWrap((cnt + alWrap((alWrap((hi - lo)) + 1))))
		if ((hi < 0) || (lo > hi) || (cnt1 > alWrap((qosCpuIdMax() + 1)))) {
			return nil
		} else if (k == n) {
			return qosAddRange(lo, hi, acc)
		} else if ((alAt(s, k) == 44) && (alWrap((k + 1)) < n)) {
			return qosCpuTokens(s, alWrap((k + 1)), n, qosAddRange(lo, hi, acc), cnt1)
		} else {
			return nil
		}
	}
}

// End of s with trailing newline, carriage return, space, and tab bytes trimmed.
// local
func qosTrimEnd(s string, n int64) int64 {
	if ((n > 0) &&
		((alAt(s, alWrap((n - 1))) == 10) ||
			(alAt(s, alWrap((n - 1))) == 13) ||
			(alAt(s, alWrap((n - 1))) == 32) ||
			(alAt(s, alWrap((n - 1))) == 9))) {
		return qosTrimEnd(s, alWrap((n - 1)))
	} else {
		return n
	}
}

// Merge two ascending id lists.
// local
func qosMerge(a []int64, b []int64, acc []int64) []int64 {
	if (a == nil) {
		return append(reverse(acc), b)
	} else if (b == nil) {
		return append(reverse(acc), a)
	} else if (alHead(a) <= alHead(b)) {
		return qosMerge(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return qosMerge(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Deal a list alternately into two halves.
// local
func qosSplit(xs []int64, a []int64, b []int64) struct{ Head []int64; Tail []int64 } {
	if (xs == nil) {
		return alCons(a, b)
	} else {
		return qosSplit(alTail(xs), alCons(alHead(xs), b), a)
	}
}

// O(n log n) merge sort of an id list (recursion depth is log2 n).
// local
func qosMsort(xs []int64) []int64 {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		p := qosSplit(xs, nil, nil)
		return qosMerge(qosMsort(alHead(p)), qosMsort(alTail(p)), nil)
	}
}

// Drop adjacent duplicates of an ascending list.
// local
func qosDedup(xs []int64, acc []int64) []int64 {
	if (xs == nil) {
		return reverse(acc)
	} else if ((!(acc == nil)) && (alHead(xs) == alHead(acc))) {
		return qosDedup(alTail(xs), acc)
	} else {
		return qosDedup(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Canonical CPU set: ascending with duplicates removed, so procfs readback compares exactly.
// local
func qosCpuSet(xs []int64) []int64 {
	return qosDedup(qosMsort(xs), nil)
}

// Parse a Linux cpulist (`0-3,8,10-11`, trailing newline allowed) into an ascending, duplicate-free
// CPU id list; a malformed list (`-1`, `2x3`, `1--4`, empty fields, reversed ranges) yields nil.
func qosParseCpuList(s string) []int64 {
	n := qosTrimEnd(s, alLen(s))
	if (n == 0) {
		return nil
	} else {
		r := qosCpuTokens(s, 0, n, nil, 0)
		if (r == nil) {
			return nil
		} else {
			return qosCpuSet(r)
		}
	}
}

// Render a CPU id list as a comma-separated cpulist accepted by taskset -c.
func qosFormatCpuList(cpus []int64) string {
	return stringJoin(qosCpuStrs(cpus, nil), ",")
}

// Convert CPU ids to decimal strings, preserving order.
// local
func qosCpuStrs(cpus []int64, acc []string) []string {
	if (cpus == nil) {
		return reverse(acc)
	} else {
		return qosCpuStrs(alTail(cpus), alCons(alStr(alHead(cpus)), acc))
	}
}

// Verified Linux syscall numbers for affinity work: x86-64 203/204/309, AArch64 122/123/168
// (asm-generic); -1 for unknown names or targets. Mirrors xa-acr-rt-qos-syscall-nr in the driver.
func qosAffinitySyscallNr(target AlSym, name AlSym) int64 {
	if alEq(target, alSym(":x86-64")) {
		if alEq(name, alSym(":sched_setaffinity")) {
			return 203
		} else if alEq(name, alSym(":sched_getaffinity")) {
			return 204
		} else if alEq(name, alSym(":getcpu")) {
			return 309
		} else {
			return -1
		}
	} else if alEq(target, alSym(":aarch64")) {
		if alEq(name, alSym(":sched_setaffinity")) {
			return 122
		} else if alEq(name, alSym(":sched_getaffinity")) {
			return 123
		} else if alEq(name, alSym(":getcpu")) {
			return 168
		} else {
			return -1
		}
	} else {
		return -1
	}
}

// Verdict sent by a one-shot liveness proxy.
type QosProbeMsg interface {
	isQosProbeMsg()
}

type QosProbe struct {
	Ref int64
	Alive bool
}

func (QosProbe) isQosProbeMsg() {}

// Busy-wait until CLOCK_MONOTONIC has moved past t0 (a few nanoseconds).
// local
// !caps: !io
func qosTickPast(t0 int64) bool {
	if (sysTimeNs() > t0) {
		return true
	} else {
		return qosTickPast(t0)
	}
}

// Per-actor strictly increasing correlation ref: the CLOCK_MONOTONIC tick, returned only after the
// clock has moved past it, so two calls in one actor never share a ref; requests pair it with the
// requester pid, which makes (pid, ref) unique across actors too.
// local
// !caps: !io
func qosFreshRef() int64 {
	t0 := sysTimeNs()
	qosTickPast(t0)
	return t0
}

// Liveness proxy body: trap exits and link p (a reaped p reports `exit ... noproc` at once), then
// unlink and report, so the caller's own links, monitors, and trap flag stay untouched.
// local
// !caps: !actors
func qosProbeBody[M any](p AlPid[M], to_2 AlPid[QosProbeMsg], ref int64) bool {
	sup.trapExit(true)
	sup.link(p)
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		sup.unlink(p)
		send(to_2, QosProbe{Ref: ref, Alive: true})
		return true
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("exit")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			q := alHead(alTail(__xar_m))
			_ = q
			if alEqual(q, p) {
				send(to_2, QosProbe{Ref: ref, Alive: nil})
				return true
			}
		}
		panic("non-exhaustive")
	}
}

// True unless p is a reaped local actor; spawns one short-lived proxy, used only on slow paths.
// local
// !caps: (!io !actors)
func qosAliveP[M any](p AlPid[M]) bool {
	ref := qosFreshRef()
	var me AlPid[QosProbeMsg] = self()
	spawn(
		func() any {
			return qosProbeBody(p, me, ref)
		},
		nil,
	)
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return true
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosProbe); ok {
			r2 := __xar_v.Ref
			_ = r2
			alive := __xar_v.Alive
			_ = alive
			if (r2 == ref) {
				return alive
			}
		}
		panic("non-exhaustive")
	}
}

// Exponential liveness-probe backoff in ms: 25, 50, ... capped at 2000.
// local
func qosNextSlice(s int64) int64 {
	if (s >= 1000) {
		return 2000
	} else {
		return alWrap((s * 2))
	}
}

// Whole milliseconds left before deadline (sys-time-ns), rounded UP so a positive sub-millisecond
// remainder still waits 1 ms instead of spinning on `:after 0`; 0 once the deadline has passed.
// local
// !caps: !io
func qosMsLeft(deadline int64) int64 {
	rem := alWrap((deadline - sysTimeNs()))
	if (rem <= 0) {
		return 0
	} else {
		return alWrap((1 + alWrap(alDiv(alWrap((rem - 1)), 1000000))))
	}
}

// Quiet-slice wait before the next liveness probe: the slice, capped by the deadline (< 0: none).
// local
// !caps: !io
func qosSliceWait(slice int64, deadline int64) int64 {
	if (deadline < 0) {
		return slice
	} else {
		left := qosMsLeft(deadline)
		if (left < slice) {
			return left
		} else {
			return slice
		}
	}
}

// Send from a server actor, trapping a raised send failure (a message nested past the wire encoder's
// depth limit, a full mailbox): t when the runtime took the message, nil when the send raised. A send to
// a dead pid is taken and silently dropped, so dead peers are detected through links or probes instead.
// local
// !caps: (!actors !try)
func qosSend[M any](p AlPid[M], msg M) bool {
	r := xaTry(
		func() bool {
			return send(p, msg)
		},
	)
	return (vecp(r) && alEq(alAt(r, 0), alSym("ok")))
}

// Skip spaces and tabs from i.
// local
func qosSkipWs(s string, i int64, n int64) int64 {
	if ((i < n) && ((alAt(s, i) == 32) || (alAt(s, i) == 9))) {
		return qosSkipWs(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Value of a `Key:\tvalue` line in a /proc status image, or nil when the key is absent.
// local
func qosStatusField(text string, key string) *string {
	pfx := alCat(key, ":")
	p0 := func() any { if alTruthy(stringEqAt(text, 0, pfx)) { return 0 }; return stringFind(text, alCat("\n", pfx), 0) }()
	start := func() any {
		if (p0 < 0) {
			return -1
		} else if (p0 == 0) {
			return alLen(pfx)
		} else {
			return alWrap((p0 + alWrap((1 + alLen(pfx)))))
		}
	}()
	if (start < 0) {
		return nil
	} else {
		n := alLen(text)
		v0 := qosSkipWs(text, start, n)
		nl := stringFind(text, "\n", v0)
		return alSub(text, v0, func() any { if (nl < 0) { return n }; return nl }())
	}
}

// Read a procfs file, or nil when it is missing or vanishes between lookup and read (a thread that
// exited, a missing mount): the read is trapped, so no I/O error escapes the Result API.
// local
// !caps: (!fs-ro !try)
func qosReadProc(path string) *string {
	r := xaTry(
		func() string {
			return readFile(path)
		},
	)
	if (vecp(r) && alEq(alAt(r, 0), alSym("ok")) && stringp(alAt(r, 1))) {
		return alAt(r, 1)
	} else {
		panic("non-exhaustive")
	}
}

// Parse Cpus_allowed_list from a status image into an Ok CPU list, or Err :affinity_unavailable.
// local
func qosAffinityOf(text *string) res.Result[[]int64, AlSym] {
	v := func() any { if (text == nil) { return nil }; return qosStatusField(text, "Cpus_allowed_list") }()
	if (v == nil) {
		return res.err(alSym(":affinity_unavailable"))
	} else {
		cpus := qosParseCpuList(v)
		if (cpus == nil) {
			return res.err(alSym(":affinity_unavailable"))
		} else {
			return res.ok(cpus)
		}
	}
}

// CPUs this process may run on (sched_getaffinity view honoring cgroup cpusets).
// !caps: (!fs-ro !try)
func qosGetAffinity() res.Result[[]int64, AlSym] {
	return qosAffinityOf(qosReadProc("/proc/self/status"))
}

// CPUs one OS thread of this process may run on, or Err :no_such_thread.
// !caps: (!fs-ro !try)
func qosThreadAffinity(tid int64) res.Result[[]int64, AlSym] {
	text := qosReadProc(alCat("/proc/self/task/", alStr(tid), "/status"))
	if (text == nil) {
		return res.err(alSym(":no_such_thread"))
	} else {
		return qosAffinityOf(text)
	}
}

// Number of CPUs usable by this process (affinity mask, then sysfs online list, then 1).
// !caps: (!fs-ro !try)
func qosCpuCount() int64 {
	_ = qosGetAffinity()
	if false {
		return alLen(cpus)
	}
	if false {
		on := qosReadProc("/sys/devices/system/cpu/online")
		n := func() any { if (on == nil) { return 0 }; return alLen(qosParseCpuList(on)) }()
		if (n > 0) {
			return n
		} else {
			return 1
		}
	}
	panic("non-exhaustive")
}

// Parse decimal directory names into thread ids, ignoring anything else.
// local
func qosTidsOf(names []string, acc []int64) []int64 {
	if (names == nil) {
		return acc
	} else {
		v := qosParseUint(alHead(names))
		return qosTidsOf(alTail(names), func() any { if (v > 0) { return alCons(v, acc) }; return acc }())
	}
}

// Ascending OS thread ids of this process (main thread, ACR workers, dirty I/O, reactor).
// !caps: (!fs-ro !try)
func qosThreads() []int64 {
	r := xaTry(
		func() []string {
			return sysReaddir("/proc/self/task")
		},
	)
	if (vecp(r) && alEq(alAt(r, 0), alSym("ok"))) {
		return qosCpuSet(qosTidsOf(alAt(r, 1), nil))
	} else {
		panic("non-exhaustive")
	}
}

// Index of the last ')' in s (end of the comm field of a stat line), or -1.
// local
func qosLastParen(s string, i int64) int64 {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 41) {
		return i
	} else {
		return qosLastParen(s, alWrap((i - 1)))
	}
}

// Return the k-th space-separated field of s starting at i, or nil.
// local
func qosNthField(s string, i int64, n int64, k int64) *string {
	b := qosSkipWs(s, i, n)
	e := stringFind(s, " ", b)
	e1 := func() any { if (e < 0) { return n }; return e }()
	if (b >= n) {
		return nil
	} else if (k == 0) {
		return alSub(s, b, e1)
	} else {
		return qosNthField(s, e1, n, alWrap((k - 1)))
	}
}

// CPU a thread last ran on (`/proc/self/task/<tid>/stat` field 39, the getcpu view), or -1.
// !caps: (!fs-ro !try)
func qosThreadCpu(tid int64) int64 {
	st := qosReadProc(alCat("/proc/self/task/", alStr(tid), "/stat"))
	if (st == nil) {
		return -1
	} else {
		rp := qosLastParen(st, alWrap((alLen(st) - 1)))
		if (rp < 0) {
			return -1
		} else {
			f := qosNthField(st, alWrap((rp + 1)), alLen(st), 36)
			return qosParseUint(f)
		}
	}
}

// True when path is a regular file with at least one execute bit (directories never qualify).
// local
// !caps: (!fs-ro !try)
func qosExecFileP(path string) bool {
	r := xaTry(
		func() any {
			return sysStat(path)
		},
	)
	if (vecp(r) && alEq(alAt(r, 0), alSym("ok")) && pairp(alAt(r, 1))) {
		mode := nth(2, alAt(r, 1))
		return (numberp(mode) && ((mode & 61440) == 32768) && (!((mode & 73) == 0)))
	} else {
		panic("non-exhaustive")
	}
}

// First executable regular taskset among the trusted system bin directories, or nil.
// !caps: (!fs-ro !try)
func qosPinTool() *string {
	if alTruthy(qosExecFileP("/usr/bin/taskset")) {
		return "/usr/bin/taskset"
	} else if alTruthy(qosExecFileP("/bin/taskset")) {
		return "/bin/taskset"
	} else if alTruthy(qosExecFileP("/usr/local/bin/taskset")) {
		return "/usr/local/bin/taskset"
	} else {
		return nil
	}
}

// True when every element of xs is a member of allowed.
// local
func qosAllMember(xs []int64, allowed []int64) bool {
	if (xs == nil) {
		return true
	} else if (member(alHead(xs), allowed) == nil) {
		return nil
	} else {
		return qosAllMember(alTail(xs), allowed)
	}
}

// Restrict one OS thread to cpus (sched_setaffinity via taskset), verifying the canonical (sorted,
// deduplicated) set through procfs. Errors: :empty_cpu_set, :affinity_unavailable,
// :cpu_not_allowed (outside the container cpuset), :no_such_thread, :pin_tool_missing,
// :pin_denied, :pin_unverified.
// !caps: (!fs-ro !exec !try)
func qosSetThreadAffinity(tid int64, cpus0 []int64) res.Result[[]int64, AlSym] {
	cpus := qosCpuSet(cpus0)
	if (cpus == nil) {
		return res.err(alSym(":empty_cpu_set"))
	} else {
		_ = qosGetAffinity()
		if false {
			return res.err(e)
		}
		if false {
			if (!(alTruthy(qosAllMember(cpus, allowed)))) {
				return res.err(alSym(":cpu_not_allowed"))
			} else if alTruthy(res.errP(qosThreadAffinity(tid))) {
				return res.err(alSym(":no_such_thread"))
			} else {
				tool := qosPinTool()
				if (tool == nil) {
					return res.err(alSym(":pin_tool_missing"))
				} else {
					ex := sysExec([]any{tool, "-p", "-c", qosFormatCpuList(cpus), alStr(tid)}, "")
					if (!(nth(0, ex) == 0)) {
						if alTruthy(res.errP(qosThreadAffinity(tid))) {
							return res.err(alSym(":no_such_thread"))
						} else {
							return res.err(alSym(":pin_denied"))
						}
					} else {
						_ = qosThreadAffinity(tid)
						if false {
							if alEqual(now, cpus) {
								return res.ok(now)
							} else {
								return res.err(alSym(":pin_unverified"))
							}
						}
						if false {
							return res.err(e)
						}
						panic("non-exhaustive")
					}
				}
			}
		}
		panic("non-exhaustive")
	}
}

// Pin one OS thread (an ACR worker) to a single CPU.
// !caps: (!fs-ro !exec !try)
func qosPinWorker(tid int64, cpu int64) res.Result[int64, AlSym] {
	_ = qosSetThreadAffinity(tid, []any{cpu})
	if false {
		return res.ok(cpu)
	}
	if false {
		return res.err(e)
	}
	panic("non-exhaustive")
}

// Best-effort restore of saved (tid . original-cpus) affinities after a partial pin failure.
// local
// !caps: (!fs-ro !exec !try)
func qosPinRollback(saved []struct{ Head int64; Tail []int64 }) bool {
	if (saved == nil) {
		return true
	} else {
		qosSetThreadAffinity(alHead(alHead(saved)), alTail(alHead(saved)))
		return qosPinRollback(alTail(saved))
	}
}

// Pin each thread in tids round-robin over allowed CPUs. A thread that exits meanwhile is skipped;
// any other error restores every thread already pinned to its original mask and is returned.
// local
// !caps: (!fs-ro !exec !try)
func qosPinLoop(tids []int64, cpus []int64, all []int64, acc []struct{ Head int64; Tail int64 }, saved []struct{ Head int64; Tail []int64 }) res.Result[[]struct{ Head int64; Tail int64 }, AlSym] {
	if (tids == nil) {
		return res.ok(reverse(acc))
	} else {
		tid := alHead(tids)
		cpu := func() any { if (cpus == nil) { return alHead(all) }; return alHead(cpus) }()
		rest := func() any { if (cpus == nil) { return alTail(all) }; return alTail(cpus) }()
		_ = qosThreadAffinity(tid)
		if false {
			return qosPinLoop(alTail(tids), cpus, all, acc, saved)
		}
		if false {
			_ = qosPinWorker(tid, cpu)
			if false {
				return qosPinLoop(
					alTail(tids),
					rest,
					all,
					alCons(alCons(tid, cpu), acc),
					alCons(alCons(tid, orig), saved),
				)
			}
			if false {
				if alEq(e, alSym(":no_such_thread")) {
					return qosPinLoop(alTail(tids), cpus, all, acc, saved)
				} else {
					qosPinRollback(alCons(alCons(tid, orig), saved))
					return res.err(e)
				}
			}
			panic("non-exhaustive")
		}
		panic("non-exhaustive")
	}
}

// Remove one id from an ascending id list.
// local
func qosDropId(xs []int64, id int64, acc []int64) []int64 {
	if (xs == nil) {
		return reverse(acc)
	} else if (alHead(xs) == id) {
		return qosDropId(alTail(xs), id, acc)
	} else {
		return qosDropId(alTail(xs), id, alCons(alHead(xs), acc))
	}
}

// Pin every non-main OS thread (ACR scheduler workers plus I/O helpers) to its own allowed CPU,
// returning (tid . cpu) pairs; a failure leaves no thread partially pinned (see qos-pin-loop).
// !caps: (!fs-ro !exec !try)
func qosPinWorkers() res.Result[[]struct{ Head int64; Tail int64 }, AlSym] {
	_ = qosGetAffinity()
	if false {
		return res.err(e)
	}
	if false {
		selfLink := sysReadlink("/proc/self")
		mainTid := func() any { if (selfLink == nil) { return -1 }; return qosParseUint(selfLink) }()
		all := qosThreads()
		tids := func() any {
			if (mainTid > 0) {
				return qosDropId(all, mainTid, nil)
			} else if (all == nil) {
				return nil
			} else {
				return alTail(all)
			}
		}()
		if (all == nil) {
			return res.err(alSym(":no_such_thread"))
		} else {
			return qosPinLoop(tids, allowed, allowed, nil, nil)
		}
	}
	panic("non-exhaustive")
}

// Map any lane symbol onto :high, :normal, or :low (unknown lanes run as :normal).
func qosLaneNorm(lane AlSym) AlSym {
	if alEq(lane, alSym(":high")) {
		return alSym(":high")
	} else if alEq(lane, alSym(":low")) {
		return alSym(":low")
	} else {
		return alSym(":normal")
	}
}

// Telemetry snapshot: counters keyed "submitted.<lane>", "done.<lane>", "queued.<lane>",
// "dispatched.<lane>", "maxwait_us.<lane>", "failed", "aged", "burst", "reprioritized",
// "reprio_rejected", "canceled", "abandoned", "workers", "idle", "pinned", "rejected", "cap".
type QosStats = map[string]int64

// One submitted unit of work: a scheduler-assigned id (strictly increasing per scheduler) and the
// submitter's sys-time-ns stamp.
type QosTask[A any, R any] struct {
	Id int64
	Lane AlSym
	Arg A
	ReplyTo AlPid[QosReply[R]]
	SubmitNs int64
}

func makeQostask[A any, R any](id int64, lane AlSym, arg A, replyTo AlPid[QosReply[R]], submitNs int64) QosTask[A, R] {
	return QosTask[A, R]{Id: id, Lane: lane, Arg: arg, ReplyTo: replyTo, SubmitNs: submitNs}
}

// Replies sent by the dispatcher. Every admitted task gets exactly one terminal QosDone or
// QosFailed, unless its caller canceled it first (qos-call timeout). Task ids are only unique per
// scheduler, so terminal replies carry the dispatcher's pid (sched) to keep schedulers apart.
type QosReply[R any] interface {
	isQosReply()
}

type QosDone[R any] struct {
	Sched AlPid[AlSym]
	Id int64
	Lane AlSym
	Val R
	WaitNs int64
	RunNs int64
}

func (QosDone[R]) isQosReply() {}

type QosFailed[R any] struct {
	Sched AlPid[AlSym]
	Id int64
	Lane AlSym
}

func (QosFailed[R]) isQosReply() {}

type QosSubmitted[R any] struct {
	Ref int64
	Id int64
	Ok bool
}

func (QosSubmitted[R]) isQosReply() {}

type QosPrioAck[R any] struct {
	Ref int64
	Found bool
}

func (QosPrioAck[R]) isQosReply() {}

type QosCancelAck[R any] struct {
	Ref int64
	State AlSym
}

func (QosCancelAck[R]) isQosReply() {}

type QosStatsAck[R any] struct {
	Ref int64
	Stats QosStats
}

func (QosStatsAck[R]) isQosReply() {}

type QosLaneAck[R any] struct {
	Ref int64
	Count int64
}

func (QosLaneAck[R]) isQosReply() {}

type QosStopAck[R any] struct {
	Ref int64
	Clean bool
}

func (QosStopAck[R]) isQosReply() {}

// Commands accepted by a lane worker actor.
type QosWorkerCmd[A any, R any] interface {
	isQosWorkerCmd()
}

type QosRun[A any, R any] struct {
	Task QosTask[A, R]
}

func (QosRun[A, R]) isQosWorkerCmd() {}

// Commands accepted by the QoS dispatcher actor (workers report results through it, so the
// dispatcher alone decides each task's terminal outcome).
type QosCmd[A any, R any] interface {
	isQosCmd()
}

type QosSubmit[A any, R any] struct {
	Ref int64
	Lane AlSym
	Arg A
	ReplyTo AlPid[QosReply[R]]
	SubmitNs int64
}

func (QosSubmit[A, R]) isQosCmd() {}

type QosResult[A any, R any] struct {
	Worker AlPid[QosWorkerCmd[A, R]]
	Id int64
	Val R
	WaitNs int64
	RunNs int64
}

func (QosResult[A, R]) isQosCmd() {}

type QosSetPrio[A any, R any] struct {
	Ref int64
	Id int64
	Lane AlSym
	ReplyTo AlPid[QosReply[R]]
}

func (QosSetPrio[A, R]) isQosCmd() {}

type QosCancel[A any, R any] struct {
	Ref int64
	Id int64
	ReplyTo AlPid[QosReply[R]]
}

func (QosCancel[A, R]) isQosCmd() {}

type QosAddLane[A any, R any] struct {
	Ref int64
	Lane AlSym
	Count int64
	ReplyTo AlPid[QosReply[R]]
}

func (QosAddLane[A, R]) isQosCmd() {}

type QosStatsReq[A any, R any] struct {
	Ref int64
	ReplyTo AlPid[QosReply[R]]
}

func (QosStatsReq[A, R]) isQosCmd() {}

type QosSchedStop[A any, R any] struct {
	Ref int64
	ReplyTo AlPid[QosReply[R]]
}

func (QosSchedStop[A, R]) isQosCmd() {}

// Persistent two-list FIFO of queued tasks with its length.
type QosQueue[A any, R any] struct {
	Front []QosTask[A, R]
	Back []QosTask[A, R]
	N int64
}

func makeQosqueue[A any, R any](front []QosTask[A, R], back []QosTask[A, R], n int64) QosQueue[A, R] {
	return QosQueue[A, R]{Front: front, Back: back, N: n}
}

// Dispatcher state: per-lane queues, idle workers by class (:any or a dedicated lane), busy
// assignments, worker classes, counters, the consecutive higher-lane streak, policy knobs, the
// per-lane queue cap, the last assigned task id, and in-flight ids whose callers gave up.
type QosSt[A any, R any] struct {
	Hi QosQueue[A, R]
	Nm QosQueue[A, R]
	Lo QosQueue[A, R]
	Idle map[AlSym][]AlPid[QosWorkerCmd[A, R]]
	Busy map[AlPid[QosWorkerCmd[A, R]]]QosTask[A, R]
	Classes map[AlPid[QosWorkerCmd[A, R]]]AlSym
	Ctr map[string]int64
	Streak int64
	AgingNs int64
	Burst int64
	Cap int64
	Seq int64
	Abandoned map[int64]bool
}

func makeQosst[A any, R any](hi QosQueue[A, R], nm QosQueue[A, R], lo QosQueue[A, R], idle map[AlSym][]AlPid[QosWorkerCmd[A, R]], busy map[AlPid[QosWorkerCmd[A, R]]]QosTask[A, R], classes map[AlPid[QosWorkerCmd[A, R]]]AlSym, ctr map[string]int64, streak int64, agingNs int64, burst int64, cap int64, seq int64, abandoned map[int64]bool) QosSt[A, R] {
	return QosSt[A, R]{Hi: hi, Nm: nm, Lo: lo, Idle: idle, Busy: busy, Classes: classes, Ctr: ctr, Streak: streak, AgingNs: agingNs, Burst: burst, Cap: cap, Seq: seq, Abandoned: abandoned}
}

// Empty task queue.
// local
func qosQEmpty[A any, R any]() QosQueue[A, R] {
	return makeQosqueue(nil, nil, 0)
}

// Append a task at the back of a queue.
// local
func qosQPush[A any, R any](q QosQueue[A, R], t0 QosTask[A, R]) QosQueue[A, R] {
	return makeQosqueue(qosqueueFront(q), alCons(t0, qosqueueBack(q)), alWrap((qosqueueN(q) + 1)))
}

// Normalize a queue so a non-empty queue always has a non-empty front.
// local
func qosQNorm[A any, R any](q QosQueue[A, R]) QosQueue[A, R] {
	if ((qosqueueFront(q) == nil) && (!(qosqueueBack(q) == nil))) {
		return makeQosqueue(reverse(qosqueueBack(q)), nil, qosqueueN(q))
	} else {
		return q
	}
}

// Oldest queued task of a normalized queue, or nil (never reverses: callers persist qos-q-norm).
// local
func qosQHead[A any, R any](q QosQueue[A, R]) *QosTask[A, R] {
	if (qosqueueFront(q) == nil) {
		return nil
	} else {
		return alHead(qosqueueFront(q))
	}
}

// Normalized queue without its oldest task.
// local
func qosQPop[A any, R any](q QosQueue[A, R]) QosQueue[A, R] {
	q1 := qosQNorm(q)
	if (qosqueueFront(q1) == nil) {
		return q1
	} else {
		return qosQNorm(makeQosqueue(alTail(qosqueueFront(q1)), qosqueueBack(q1), alWrap((qosqueueN(q1) - 1))))
	}
}

// Remove the first task with id from a list, returning (pair found-task remaining-list).
// Clamp millisecond durations so multiplying by 1_000_000 ns never wraps i64.
// local
func qosBoundedMs(ms int64) int64 {
	if (ms <= 0) {
		return 0
	} else if (ms > 1000000000) {
		return 1000000000
	} else {
		return ms
	}
}

// Remove the task with id owned by owner (when owner is non-nil) from xs.
// local
func qosTakeIdFor[A any, R any](xs []QosTask[A, R], id int64, owner *AlPid[QosReply[R]], pre []QosTask[A, R]) struct{ Head *QosTask[A, R]; Tail []QosTask[A, R] } {
	if (xs == nil) {
		return alCons(nil, reverse(pre))
	} else if ((qostaskId(alHead(xs)) == id) &&
		((owner == nil) || alEqual(qostaskReplyTo(alHead(xs)), owner))) {
		return alCons(alHead(xs), append(reverse(pre), alTail(xs)))
	} else {
		return qosTakeIdFor(alTail(xs), id, owner, alCons(alHead(xs), pre))
	}
}

// Remove the task with id owned by owner (when non-nil) from a queue, returning (pair found-task new-queue).
// local
func qosQRemoveFor[A any, R any](q QosQueue[A, R], id int64, owner *AlPid[QosReply[R]]) struct{ Head *QosTask[A, R]; Tail QosQueue[A, R] } {
	all := append(qosqueueFront(q), reverse(qosqueueBack(q)))
	hit := qosTakeIdFor(all, id, owner, nil)
	if (alHead(hit) == nil) {
		return alCons(nil, q)
	} else {
		return alCons(alHead(hit), makeQosqueue(alTail(hit), nil, alWrap((qosqueueN(q) - 1))))
	}
}

// Add delta to one named counter.
// local
func qosBump(ctr map[string]int64, k string, delta int64) map[string]int64 {
	return alPut(ctr, k, alWrap((alMapGetOr(ctr, k, 0) + delta)))
}

// Raise one named counter to at least v.
// local
func qosRaise(ctr map[string]int64, k string, v int64) map[string]int64 {
	if (v > alMapGetOr(ctr, k, 0)) {
		return alPut(ctr, k, v)
	} else {
		return ctr
	}
}

// Short lane label used in counter keys.
// local
func qosLaneKey(lane AlSym) string {
	if alEq(lane, alSym(":high")) {
		return "high"
	} else if alEq(lane, alSym(":low")) {
		return "low"
	} else {
		return "normal"
	}
}

// Queue of one lane.
// local
func qosStQueue[A any, R any](st QosSt[A, R], lane AlSym) QosQueue[A, R] {
	if alEq(lane, alSym(":high")) {
		return qosstHi(st)
	} else if alEq(lane, alSym(":low")) {
		return qosstLo(st)
	} else {
		return qosstNm(st)
	}
}

// Replace all three lane queues.
// local
func qosStSetQueues[A any, R any](st QosSt[A, R], hi QosQueue[A, R], nm QosQueue[A, R], lo QosQueue[A, R]) QosSt[A, R] {
	return makeQosst(
		hi,
		nm,
		lo,
		qosstIdle(st),
		qosstBusy(st),
		qosstClasses(st),
		qosstCtr(st),
		qosstStreak(st),
		qosstAgingNs(st),
		qosstBurst(st),
		qosstCap(st),
		qosstSeq(st),
		qosstAbandoned(st),
	)
}

// Replace the queue of one lane.
// local
func qosStSetQueue[A any, R any](st QosSt[A, R], lane AlSym, q QosQueue[A, R]) QosSt[A, R] {
	return qosStSetQueues(
		st,
		func() any { if alEq(lane, alSym(":high")) { return q }; return qosstHi(st) }(),
		func() any { if alEq(lane, alSym(":normal")) { return q }; return qosstNm(st) }(),
		func() any { if alEq(lane, alSym(":low")) { return q }; return qosstLo(st) }(),
	)
}

// Persist normalized lane queues, so peeking a head never re-reverses a backlog (amortized O(1)).
// local
func qosStNorm[A any, R any](st QosSt[A, R]) QosSt[A, R] {
	return qosStSetQueues(st, qosQNorm(qosstHi(st)), qosQNorm(qosstNm(st)), qosQNorm(qosstLo(st)))
}

// Replace the worker bookkeeping maps.
// local
func qosStSetWorkers[A any, R any](st QosSt[A, R], idle map[AlSym][]AlPid[QosWorkerCmd[A, R]], busy map[AlPid[QosWorkerCmd[A, R]]]QosTask[A, R], classes map[AlPid[QosWorkerCmd[A, R]]]AlSym) QosSt[A, R] {
	return makeQosst(
		qosstHi(st),
		qosstNm(st),
		qosstLo(st),
		idle,
		busy,
		classes,
		qosstCtr(st),
		qosstStreak(st),
		qosstAgingNs(st),
		qosstBurst(st),
		qosstCap(st),
		qosstSeq(st),
		qosstAbandoned(st),
	)
}

// Replace the counters and streak.
// local
func qosStSetCtr[A any, R any](st QosSt[A, R], ctr map[string]int64, streak int64) QosSt[A, R] {
	return makeQosst(
		qosstHi(st),
		qosstNm(st),
		qosstLo(st),
		qosstIdle(st),
		qosstBusy(st),
		qosstClasses(st),
		ctr,
		streak,
		qosstAgingNs(st),
		qosstBurst(st),
		qosstCap(st),
		qosstSeq(st),
		qosstAbandoned(st),
	)
}

// Replace the last assigned id and the abandoned set.
// local
func qosStSetIds[A any, R any](st QosSt[A, R], seq int64, abandoned map[int64]bool) QosSt[A, R] {
	return makeQosst(
		qosstHi(st),
		qosstNm(st),
		qosstLo(st),
		qosstIdle(st),
		qosstBusy(st),
		qosstClasses(st),
		qosstCtr(st),
		qosstStreak(st),
		qosstAgingNs(st),
		qosstBurst(st),
		qosstCap(st),
		seq,
		abandoned,
	)
}

// Bump one counter, keeping the streak.
// local
func qosStBump[A any, R any](st QosSt[A, R], k string) QosSt[A, R] {
	return qosStSetCtr(st, qosBump(qosstCtr(st), k, 1), qosstStreak(st))
}

// Idle worker list of one class.
// local
func qosIdleOf[A any, R any](st QosSt[A, R], cls AlSym) []AlPid[QosWorkerCmd[A, R]] {
	return alMapGetOr(qosstIdle(st), cls, nil)
}

// Wait of a normalized queue head at now (clamped at 0, so a stamp ahead of the dispatcher's clock
// never reads as empty), or -1 strictly for an empty queue.
// local
func qosHeadWait[A any, R any](q QosQueue[A, R], now int64) int64 {
	h := qosQHead(q)
	if (h == nil) {
		return -1
	} else {
		w := alWrap((now - qostaskSubmitNs(h)))
		if (w < 0) {
			return 0
		} else {
			return w
		}
	}
}

// The dispatcher's own pid, stamped on terminal replies (only ever called inside the dispatcher).
// local
// !caps: !actors
func qosMe() AlPid[AlSym] {
	return self()
}

// Terminal failure reply for task tk.
// local
// !caps: (!actors !try)
func qosSendFailed[A any, R any](tk QosTask[A, R]) bool {
	return qosSend(qostaskReplyTo(tk), QosFailed{Sched: qosMe(), Id: qostaskId(tk), Lane: qostaskLane(tk)})
}

// Choose the lane a general worker serves next (weighted round-robin with aging) from a state
// whose queues are normalized. While :high work waits it wins, except that after `burst`
// consecutive higher-lane picks with lower work waiting the oldest lower head is served (:burst),
// so :high keeps its latency yet :normal/:low get at least 1/(burst+1) of dispatches. Without :high
// work, :normal wins over :low unless the :low head has waited aging-ns (then they alternate 1:1,
// :aged) or the burst share is due. Returns (pair lane reason) with reason :aged, :burst, or
// :strict, or a nil lane when every queue is empty.
// local
func qosPickLane[A any, R any](st QosSt[A, R], now int64) struct{ Head *AlSym; Tail AlSym } {
	wh := qosHeadWait(qosstHi(st), now)
	wn := qosHeadWait(qosstNm(st), now)
	wl := qosHeadWait(qosstLo(st), now)
	share := (qosstStreak(st) >= qosstBurst(st))
	lower := func() any {
		if ((wl >= 0) && (wl >= wn)) {
			return alSym(":low")
		} else if (wn >= 0) {
			return alSym(":normal")
		} else {
			return nil
		}
	}()
	if (wh >= 0) {
		if (alTruthy(share) && (!(lower == nil))) {
			return alCons(lower, alSym(":burst"))
		} else {
			return alCons(alSym(":high"), alSym(":strict"))
		}
	} else if ((wn >= 0) && (wl >= 0)) {
		if ((wl >= qosstAgingNs(st)) && (qosstStreak(st) >= 1)) {
			return alCons(alSym(":low"), alSym(":aged"))
		} else if alTruthy(share) {
			return alCons(alSym(":low"), alSym(":burst"))
		} else {
			return alCons(alSym(":normal"), alSym(":strict"))
		}
	} else if (wn >= 0) {
		return alCons(alSym(":normal"), alSym(":strict"))
	} else if (wl >= 0) {
		return alCons(alSym(":low"), alSym(":strict"))
	} else {
		return alCons(nil, alSym(":strict"))
	}
}

// Hand task to worker w, recording it busy and updating wait counters. A task the runtime cannot
// forward (its argument nested past the wire depth limit) fails alone with QosFailed (counter
// "undeliverable") and w is offered the next task, so the dispatcher itself never dies of it.
// local
// !caps: (!io !actors !try)
func qosDispatch[A any, R any](st QosSt[A, R], w AlPid[QosWorkerCmd[A, R]], task QosTask[A, R], now int64) QosSt[A, R] {
	if (!(alTruthy(qosSend(w, QosRun{Task: task})))) {
		qosSendFailed(task)
		return qosAssign(qosStBump(st, "undeliverable"), w, alMapGetOr(qosstClasses(st), w, alSym(":any")))
	} else {
		lane := qostaskLane(task)
		k := qosLaneKey(lane)
		ctr := qosRaise(
			qosBump(qosstCtr(st), alCat("dispatched.", k), 1),
			alCat("maxwait_us.", k),
			alWrap(alDiv(alWrap((now - qostaskSubmitNs(task))), 1000)),
		)
		return qosStSetWorkers(
			qosStSetCtr(st, ctr, qosstStreak(st)),
			qosstIdle(st),
			alPut(qosstBusy(st), w, task),
			qosstClasses(st),
		)
	}
}

// Park an idle worker of class cls on its idle list.
// local
func qosParkIdle[A any, R any](st QosSt[A, R], w AlPid[QosWorkerCmd[A, R]], cls AlSym) QosSt[A, R] {
	idle := qosstIdle(st)
	return qosStSetWorkers(
		st,
		alPut(idle, cls, alCons(w, alMapGetOr(idle, cls, nil))),
		alDel(qosstBusy(st), w),
		qosstClasses(st),
	)
}

// Give an idle worker of class cls its next task, or park it on the idle list for its class.
// local
// !caps: (!io !actors !try)
func qosAssign[A any, R any](st0 QosSt[A, R], w AlPid[QosWorkerCmd[A, R]], cls AlSym) QosSt[A, R] {
	st := qosStNorm(st0)
	now := sysTimeNs()
	pick := func() any { if alEq(cls, alSym(":any")) { return qosPickLane(st, now) }; return alCons(cls, alSym(":strict")) }()
	lane0 := alHead(pick)
	if (lane0 == nil) {
		return qosParkIdle(st, w, cls)
	} else {
		lane := qosLaneNorm(lane0)
		q := qosStQueue(st, lane)
		task := qosQHead(q)
		if (task == nil) {
			return qosParkIdle(st, w, cls)
		} else {
			st1 := qosStSetQueue(st, lane, qosQPop(q))
			others := func() any {
				if alEq(lane, alSym(":high")) {
					return alWrap((qosqueueN(qosstNm(st1)) + qosqueueN(qosstLo(st1))))
				} else if alEq(lane, alSym(":normal")) {
					return qosqueueN(qosstLo(st1))
				} else {
					return 0
				}
			}()
			reason := alTail(pick)
			streak := func() any {
				if (!(alEq(cls, alSym(":any")))) {
					return qosstStreak(st1)
				} else if (alEq(reason, alSym(":strict")) && (others > 0)) {
					return alWrap((qosstStreak(st1) + 1))
				} else {
					return 0
				}
			}()
			ctr0 := qosstCtr(st1)
			ctr := func() any {
				if alEq(reason, alSym(":aged")) {
					return qosBump(ctr0, "aged", 1)
				} else if alEq(reason, alSym(":burst")) {
					return qosBump(ctr0, "burst", 1)
				} else {
					return ctr0
				}
			}()
			return qosDispatch(qosStSetCtr(st1, ctr, streak), w, task, now)
		}
	}
}

// Re-offer queued work to each worker in ws (each is parked again when nothing suits it).
// local
// !caps: (!io !actors !try)
func qosAssignAll[A any, R any](st QosSt[A, R], ws []AlPid[QosWorkerCmd[A, R]], cls AlSym) QosSt[A, R] {
	if (ws == nil) {
		return st
	} else {
		return qosAssignAll(qosAssign(st, alHead(ws), cls), alTail(ws), cls)
	}
}

// Re-offer queued work to every idle worker of the given classes, in order.
// local
// !caps: (!io !actors !try)
func qosPumpClasses[A any, R any](st QosSt[A, R], cs []AlSym) QosSt[A, R] {
	if (cs == nil) {
		return st
	} else {
		cls := alHead(cs)
		ws := qosIdleOf(st, cls)
		st1 := qosStSetWorkers(st, alPut(qosstIdle(st), cls, nil), qosstBusy(st), qosstClasses(st))
		return qosPumpClasses(qosAssignAll(st1, ws, cls), alTail(cs))
	}
}

// Dispatch queued work onto idle eligible workers (dedicated lanes first, then general workers);
// run after a task changes lane so an idle reserved worker picks it up at once.
// local
// !caps: (!io !actors !try)
func qosPump[A any, R any](st QosSt[A, R]) QosSt[A, R] {
	return qosPumpClasses(st, []any{alSym(":high"), alSym(":normal"), alSym(":low"), alSym(":any")})
}

// Lane worker loop: run worker-fn on each task and report the result (and the observed wait) to
// the dispatcher, which relays the single terminal reply to the submitter.
// local
// !caps: (!io !actors !e)
func qosWorkerLoop[A any, R any](sched AlPid[QosCmd[A, R]], workerFn func(A) R) AlSym {
	var me AlPid[QosWorkerCmd[A, R]] = self()
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(QosRun); ok {
		task := __xar_v.Task
		_ = task
		t0 := sysTimeNs()
		v := workerFn(qostaskArg(task))
		t1 := sysTimeNs()
		send(
			sched,
			QosResult{Worker: me, Id: qostaskId(task), Val: v, WaitNs: alWrap((t0 - qostaskSubmitNs(task))), RunNs: alWrap((t1 - t0))},
		)
		return qosWorkerLoop(sched, workerFn)
	}
	return qosWorkerLoop(sched, workerFn)
}

// Spawn one worker linked to the exit-trapping dispatcher.
// local
// !caps: (!io !actors !e)
func qosSpawnWorker[A any, R any](sched AlPid[QosCmd[A, R]], workerFn func(A) R) AlPid[QosWorkerCmd[A, R]] {
	var w AlPid[QosWorkerCmd[A, R]] = spawn(
		func() any {
			return qosWorkerLoop(sched, workerFn)
		},
		nil,
	)
	sup.link(w)
	return w
}

// Spawn n workers of class cls, registering each and offering it queued work.
// local
// !caps: (!io !actors !try !e)
func qosAddWorkers[A any, R any](st QosSt[A, R], sched AlPid[QosCmd[A, R]], workerFn func(A) R, cls AlSym, n int64) QosSt[A, R] {
	if (n <= 0) {
		return st
	} else {
		w := qosSpawnWorker(sched, workerFn)
		st1 := qosStSetWorkers(st, qosstIdle(st), qosstBusy(st), alPut(qosstClasses(st), w, cls))
		return qosAddWorkers(qosAssign(st1, w, cls), sched, workerFn, cls, alWrap((n - 1)))
	}
}

// Pick an idle worker able to run a task of lane: a dedicated lane worker first, then a general one.
// Returns (pair class-or-nil worker-list).
// local
func qosFindIdle[A any, R any](st QosSt[A, R], lane AlSym) struct{ Head *AlSym; Tail []AlPid[QosWorkerCmd[A, R]] } {
	ded := qosIdleOf(st, lane)
	if (!(ded == nil)) {
		return alCons(lane, ded)
	} else {
		gen := qosIdleOf(st, alSym(":any"))
		if (gen == nil) {
			return alCons(nil, nil)
		} else {
			return alCons(alSym(":any"), gen)
		}
	}
}

// Admit one submitted task under the next id: acknowledge the submitter (QosSubmitted), then
// dispatch it to a suitable idle worker, append it to its lane queue, or reject it with QosFailed
// (counter "rejected") when that queue already holds `cap` tasks. A submit stamp ahead of the
// dispatcher's clock is clamped to now, so reported waits are never negative.
// local
// !caps: (!io !actors !try)
func qosAdmit[A any, R any](st0 QosSt[A, R], ref int64, task0 QosTask[A, R]) QosSt[A, R] {
	now := sysTimeNs()
	task := func() any { if (qostaskSubmitNs(task0) > now) { return makeQostask(qostaskId(task0), qostaskLane(task0), qostaskArg(task0), qostaskReplyTo(task0), now) }; return task0 }()
	lane := qostaskLane(task)
	id := qostaskId(task)
	from := qostaskReplyTo(task)
	st := qosStSetIds(qosStBump(st0, alCat("submitted.", qosLaneKey(lane))), id, qosstAbandoned(st0))
	hit := qosFindIdle(st, lane)
	cls := alHead(hit)
	if ((cls == nil) && (qosqueueN(qosStQueue(st, lane)) >= qosstCap(st))) {
		qosSend(from, QosSubmitted{Ref: ref, Id: id, Ok: nil})
		qosSendFailed(task)
		return qosStBump(st, "rejected")
	} else if (cls == nil) {
		qosSend(from, QosSubmitted{Ref: ref, Id: id, Ok: true})
		return qosStSetQueue(st, lane, qosQPush(qosStQueue(st, lane), task))
	} else {
		qosSend(from, QosSubmitted{Ref: ref, Id: id, Ok: true})
		ws := alTail(hit)
		st2 := qosStSetWorkers(st, alPut(qosstIdle(st), cls, alTail(ws)), qosstBusy(st), qosstClasses(st))
		return qosDispatch(st2, alHead(ws), task, sysTimeNs())
	}
}

// Remove a queued task by id owned by owner (when non-nil) from whichever lane holds it.
// local
func qosRemoveAnyFor[A any, R any](st QosSt[A, R], id int64, owner *AlPid[QosReply[R]]) struct{ Head *QosTask[A, R]; Tail QosSt[A, R] } {
	h := qosQRemoveFor(qosstHi(st), id, owner)
	if (!(alHead(h) == nil)) {
		return alCons(alHead(h), qosStSetQueue(st, alSym(":high"), alTail(h)))
	} else {
		n := qosQRemoveFor(qosstNm(st), id, owner)
		if (!(alHead(n) == nil)) {
			return alCons(alHead(n), qosStSetQueue(st, alSym(":normal"), alTail(n)))
		} else {
			l := qosQRemoveFor(qosstLo(st), id, owner)
			if (!(alHead(l) == nil)) {
				return alCons(alHead(l), qosStSetQueue(st, alSym(":low"), alTail(l)))
			} else {
				return alCons(nil, st)
			}
		}
	}
}

// Move a queued task owned by from (its submitter, like a cancel) to another lane, keeping its submit
// stamp and honoring the target lane cap; (pair outcome new-state) with outcome :moved, :same,
// :capped, or :missing (also for another actor's task, so ids cannot be hijacked).
// local
func qosReprio[A any, R any](st QosSt[A, R], id int64, lane AlSym, from AlPid[QosReply[R]]) struct{ Head AlSym; Tail QosSt[A, R] } {
	rm := qosRemoveAnyFor(st, id, from)
	found := alHead(rm)
	if (found == nil) {
		return alCons(alSym(":missing"), st)
	} else if alEq(qostaskLane(found), lane) {
		return alCons(alSym(":same"), st)
	} else if (qosqueueN(qosStQueue(st, lane)) >= qosstCap(st)) {
		return alCons(alSym(":capped"), qosStBump(st, "reprio_rejected"))
	} else {
		st1 := qosStBump(alTail(rm), "reprioritized")
		moved := makeQostask(
			qostaskId(found),
			lane,
			qostaskArg(found),
			qostaskReplyTo(found),
			qostaskSubmitNs(found),
		)
		return alCons(alSym(":moved"), qosStSetQueue(st1, lane, qosQPush(qosStQueue(st1, lane), moved)))
	}
}

// True when some busy worker in ws runs the task with id owned by owner.
// local
func qosBusyIdForP[A any, R any](ws []AlPid[QosWorkerCmd[A, R]], busy map[AlPid[QosWorkerCmd[A, R]]]QosTask[A, R], id int64, owner AlPid[QosReply[R]]) bool {
	if (ws == nil) {
		return nil
	} else if alTruthy(func() any {
		tsk := alGet(busy, alHead(ws))
		return ((qostaskId(tsk) == id) && alEqual(qostaskReplyTo(tsk), owner))
	}()) {
		return true
	} else {
		return qosBusyIdForP(alTail(ws), busy, id, owner)
	}
}

// Count all idle workers across classes.
// local
func qosIdleCount[A any, R any](idle map[AlSym][]AlPid[QosWorkerCmd[A, R]]) int64 {
	return alWrap((alWrap((alLen(alMapGetOr(idle, alSym(":any"), nil)) + alLen(alMapGetOr(idle, alSym(":high"), nil)))) + alWrap((alLen(alMapGetOr(idle, alSym(":normal"), nil)) + alLen(alMapGetOr(idle, alSym(":low"), nil))))))
}

// Telemetry snapshot of the dispatcher state.
// local
func qosSnapshot[A any, R any](st QosSt[A, R]) QosStats {
	return alPut(alPut(alPut(alPut(alPut(alPut(alPut(qosstCtr(st), "queued.high", qosqueueN(qosstHi(st))), "queued.normal", qosqueueN(qosstNm(st))), "queued.low", qosqueueN(qosstLo(st))), "workers", alLen(qosstClasses(st))), "idle", qosIdleCount(qosstIdle(st))), "abandoned", alLen(qosstAbandoned(st))), "cap", qosstCap(st))
}

// Reply QosFailed to every task in a list.
// local
// !caps: (!actors !try)
func qosFailList[A any, R any](xs []QosTask[A, R]) bool {
	if (xs == nil) {
		return true
	} else {
		qosSendFailed(alHead(xs))
		return qosFailList(alTail(xs))
	}
}

// Fail every queued task of a queue.
// local
// !caps: (!actors !try)
func qosFailQueue[A any, R any](q QosQueue[A, R]) bool {
	qosFailList(qosqueueFront(q))
	return qosFailList(reverse(qosqueueBack(q)))
}

// Remove one pid from a worker list.
// local
func qosRemovePid[A any, R any](ws []AlPid[QosWorkerCmd[A, R]], w AlPid[QosWorkerCmd[A, R]], acc []AlPid[QosWorkerCmd[A, R]]) []AlPid[QosWorkerCmd[A, R]] {
	if (ws == nil) {
		return reverse(acc)
	} else if alEqual(alHead(ws), w) {
		return qosRemovePid(alTail(ws), w, acc)
	} else {
		return qosRemovePid(alTail(ws), w, alCons(alHead(ws), acc))
	}
}

// Complete the task worker w reported: relay QosDone to its submitter unless the caller abandoned
// it, count it done, and mark w no longer busy. A stale or duplicate report changes nothing.
// local
// !caps: (!actors !try)
func qosComplete[A any, R any](st QosSt[A, R], w AlPid[QosWorkerCmd[A, R]], id int64, v R, wait int64, run int64) struct{ Head bool; Tail QosSt[A, R] } {
	busy := qosstBusy(st)
	if (alHas(busy, w) && (qostaskId(alGet(busy, w)) == id)) {
		tk := alGet(busy, w)
		abd := qosstAbandoned(st)
		lane := qostaskLane(tk)
		if alHas(abd, id) {
			_ = nil
		} else {
			qosSend(
				qostaskReplyTo(tk),
				QosDone{Sched: qosMe(), Id: id, Lane: lane, Val: v, WaitNs: wait, RunNs: run},
			)
		}
		return alCons(true, qosStSetIds(
			qosStSetWorkers(
				qosStBump(st, alCat("done.", qosLaneKey(lane))),
				qosstIdle(st),
				alDel(busy, w),
				qosstClasses(st),
			),
			qosstSeq(st),
			alDel(abd, id),
		))
	} else {
		return alCons(nil, st)
	}
}

// Fail the task held by a dead (or abandoned-at-stop) worker w: QosFailed unless its caller already
// gave up, counted "failed"; w is no longer busy.
// local
// !caps: (!actors !try)
func qosFailBusy[A any, R any](st QosSt[A, R], w AlPid[QosWorkerCmd[A, R]]) QosSt[A, R] {
	busy := qosstBusy(st)
	if alHas(busy, w) {
		tk := alGet(busy, w)
		id := qostaskId(tk)
		abd := qosstAbandoned(st)
		if alHas(abd, id) {
			_ = nil
		} else {
			qosSendFailed(tk)
		}
		return qosStSetIds(
			qosStSetWorkers(qosStBump(st, "failed"), qosstIdle(st), alDel(busy, w), qosstClasses(st)),
			qosstSeq(st),
			alDel(abd, id),
		)
	} else {
		return st
	}
}

// Forget a dead worker: drop it from its idle list and the class map.
// local
func qosForgetWorker[A any, R any](st QosSt[A, R], w AlPid[QosWorkerCmd[A, R]]) QosSt[A, R] {
	cls := alMapGetOr(qosstClasses(st), w, alSym(":any"))
	idle := qosstIdle(st)
	return qosStSetWorkers(
		st,
		alPut(idle, cls, qosRemovePid(alMapGetOr(idle, cls, nil), w, nil)),
		qosstBusy(st),
		alDel(qosstClasses(st), w),
	)
}

// Fail the tasks of every worker in ws.
// local
// !caps: (!actors !try)
func qosFailAllBusy[A any, R any](st QosSt[A, R], ws []AlPid[QosWorkerCmd[A, R]]) QosSt[A, R] {
	if (ws == nil) {
		return st
	} else {
		return qosFailAllBusy(qosFailBusy(st, alHead(ws)), alTail(ws))
	}
}

// Send an untrappable kill to every worker (they stay linked, so each death is reported back).
// local
// !caps: !actors
func qosKillAll[A any, R any](ws []AlPid[QosWorkerCmd[A, R]]) bool {
	if (ws == nil) {
		return true
	} else {
		sup.exitActor(alHead(ws), alSym("kill"))
		return qosKillAll(alTail(ws))
	}
}

// Answer a cancel from a qos-call that timed out: only the task's submitter (reply-to == from)
// may cancel it; a queued task is dropped silently (:removed), an in-flight task is marked so its
// result is discarded (:abandoned), anything else is :gone.
// local
// !caps: (!actors !try)
func qosOnCancel[A any, R any](st QosSt[A, R], ref int64, id int64, from AlPid[QosReply[R]]) QosSt[A, R] {
	rm := qosRemoveAnyFor(st, id, from)
	if (!(alHead(rm) == nil)) {
		qosSend(from, QosCancelAck{Ref: ref, State: alSym(":removed")})
		return qosStBump(alTail(rm), "canceled")
	} else if alTruthy(qosBusyIdForP(mapKeys(qosstBusy(st)), qosstBusy(st), id, from)) {
		qosSend(from, QosCancelAck{Ref: ref, State: alSym(":abandoned")})
		return qosStSetIds(st, qosstSeq(st), alPut(qosstAbandoned(st), id, true))
	} else {
		qosSend(from, QosCancelAck{Ref: ref, State: alSym(":gone")})
		return st
	}
}

// After stop: reject every message already queued (submits get QosSubmitted nil plus QosFailed,
// controls get negative acks), collecting extra stop requesters; ends when the mailbox is empty.
// local
// !caps: (!io !actors !try)
func qosStopDrain[A any, R any](st QosSt[A, R], stoppers []struct{ Head int64; Tail AlPid[QosReply[R]] }) []struct{ Head int64; Tail AlPid[QosReply[R]] } {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return stoppers
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosSubmit); ok {
			ref := __xar_v.Ref
			_ = ref
			lane := __xar_v.Lane
			_ = lane
			from := __xar_v.ReplyTo
			_ = from
			id := alWrap((qosstSeq(st) + 1))
			qosSend(from, QosSubmitted{Ref: ref, Id: id, Ok: nil})
			qosSend(from, QosFailed{Sched: qosMe(), Id: id, Lane: qosLaneNorm(lane)})
			return qosStopDrain(qosStSetIds(st, id, qosstAbandoned(st)), stoppers)
		}
		if __xar_v, ok := __xar_m.(QosSetPrio); ok {
			ref := __xar_v.Ref
			_ = ref
			from := __xar_v.ReplyTo
			_ = from
			qosSend(from, QosPrioAck{Ref: ref, Found: nil})
			return qosStopDrain(st, stoppers)
		}
		if __xar_v, ok := __xar_m.(QosCancel); ok {
			ref := __xar_v.Ref
			_ = ref
			from := __xar_v.ReplyTo
			_ = from
			qosSend(from, QosCancelAck{Ref: ref, State: alSym(":gone")})
			return qosStopDrain(st, stoppers)
		}
		if __xar_v, ok := __xar_m.(QosAddLane); ok {
			ref := __xar_v.Ref
			_ = ref
			from := __xar_v.ReplyTo
			_ = from
			qosSend(from, QosLaneAck{Ref: ref, Count: -1})
			return qosStopDrain(st, stoppers)
		}
		if __xar_v, ok := __xar_m.(QosStatsReq); ok {
			ref := __xar_v.Ref
			_ = ref
			from := __xar_v.ReplyTo
			_ = from
			qosSend(from, QosStatsAck{Ref: ref, Stats: qosSnapshot(st)})
			return qosStopDrain(st, stoppers)
		}
		if __xar_v, ok := __xar_m.(QosSchedStop); ok {
			ref := __xar_v.Ref
			_ = ref
			from := __xar_v.ReplyTo
			_ = from
			return qosStopDrain(st, alCons(alCons(ref, from), stoppers))
		}
		return qosStopDrain(st, stoppers)
	}
}

// Acknowledge every stop requester with whether all workers were confirmed dead.
// local
// !caps: (!actors !try)
func qosAckStoppers[R any](xs []struct{ Head int64; Tail AlPid[QosReply[R]] }, clean bool) bool {
	if (xs == nil) {
		return true
	} else {
		qosSend(alTail(alHead(xs)), QosStopAck{Ref: alHead(alHead(xs)), Clean: clean})
		return qosAckStoppers(alTail(xs), clean)
	}
}

// Wait (until deadline-ns) for every killed worker's exit report, relaying results that raced the
// kill, so each task gets exactly one terminal outcome; then drain the mailbox and acknowledge.
// local
// !caps: (!io !actors !try)
func qosStopWait[A any, R any](st QosSt[A, R], deadline int64, stoppers []struct{ Head int64; Tail AlPid[QosReply[R]] }) AlSym {
	if (alLen(qosstClasses(st)) == 0) {
		qosAckStoppers(qosStopDrain(st, stoppers), true)
		return alSym("stopped")
	} else {
		left := alWrap(alDiv(alWrap((deadline - sysTimeNs())), 1000000))
		__xar_msg := alRecvTimeout(func() any { if (left < 0) { return 0 }; return left }()) // recv-match
		if __xar_msg == nil {
			st1 := qosFailAllBusy(st, mapKeys(qosstBusy(st)))
			qosAckStoppers(qosStopDrain(st1, stoppers), nil)
			return alSym("stopped")
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(QosResult); ok {
				w := __xar_v.Worker
				_ = w
				id := __xar_v.Id
				_ = id
				v := __xar_v.Val
				_ = v
				wait := __xar_v.WaitNs
				_ = wait
				run := __xar_v.RunNs
				_ = run
				return qosStopWait(alTail(qosComplete(st, w, id, v, wait, run)), deadline, stoppers)
			}
			if (alIsPair(__xar_m) &&
				(alHead(__xar_m) == alSym("exit")) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				dead := alHead(alTail(__xar_m))
				_ = dead
				if (alTruthy(pidp(dead)) && alHas(qosstClasses(st), dead)) {
					return qosStopWait(qosForgetWorker(qosFailBusy(st, dead), dead), deadline, stoppers)
				}
			}
			if __xar_v, ok := __xar_m.(QosSchedStop); ok {
				ref := __xar_v.Ref
				_ = ref
				from := __xar_v.ReplyTo
				_ = from
				return qosStopWait(st, deadline, alCons(alCons(ref, from), stoppers))
			}
			panic("non-exhaustive")
		}
	}
}

// Begin stop: fail every queued task, kill every worker, and wait up to 5 s for their exits.
// local
// !caps: (!io !actors !try)
func qosStopBegin[A any, R any](st QosSt[A, R], ref int64, from AlPid[QosReply[R]]) AlSym {
	qosFailQueue(qosstHi(st))
	qosFailQueue(qosstNm(st))
	qosFailQueue(qosstLo(st))
	qosKillAll(mapKeys(qosstClasses(st)))
	return qosStopWait(
		qosStSetQueues(st, qosQEmpty(), qosQEmpty(), qosQEmpty()),
		alWrap((sysTimeNs() + 5000000000)),
		[]any{alCons(ref, from)},
	)
}

// Dispatcher recv-match TCO loop: admission, results, reprioritization (with immediate dispatch),
// cancellation, lane growth, telemetry, crash replacement (an in-flight task of a crashed worker
// gets QosFailed), and stop.
// local
// !caps: (!io !actors !try !e)
func qosSchedLoop[A any, R any](me AlPid[QosCmd[A, R]], workerFn func(A) R, st QosSt[A, R]) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(QosSubmit); ok {
		ref := __xar_v.Ref
		_ = ref
		lane := __xar_v.Lane
		_ = lane
		arg := __xar_v.Arg
		_ = arg
		from := __xar_v.ReplyTo
		_ = from
		subNs := __xar_v.SubmitNs
		_ = subNs
		return qosSchedLoop(
			me,
			workerFn,
			qosAdmit(st, ref, makeQostask(alWrap((qosstSeq(st) + 1)), qosLaneNorm(lane), arg, from, subNs)),
		)
	}
	if __xar_v, ok := __xar_msg.(QosResult); ok {
		w := __xar_v.Worker
		_ = w
		id := __xar_v.Id
		_ = id
		v := __xar_v.Val
		_ = v
		wait := __xar_v.WaitNs
		_ = wait
		run := __xar_v.RunNs
		_ = run
		c := qosComplete(st, w, id, v, wait, run)
		return qosSchedLoop(
			me,
			workerFn,
			func() any { if alTruthy(alHead(c)) { return qosAssign(alTail(c), w, alMapGetOr(qosstClasses(st), w, alSym(":any"))) }; return alTail(c) }(),
		)
	}
	if __xar_v, ok := __xar_msg.(QosSetPrio); ok {
		ref := __xar_v.Ref
		_ = ref
		id := __xar_v.Id
		_ = id
		lane := __xar_v.Lane
		_ = lane
		from := __xar_v.ReplyTo
		_ = from
		rp := qosReprio(st, id, qosLaneNorm(lane), from)
		out := alHead(rp)
		qosSend(
			from,
			QosPrioAck{Ref: ref, Found: (alEq(out, alSym(":moved")) || alEq(out, alSym(":same")))},
		)
		return qosSchedLoop(
			me,
			workerFn,
			func() any { if alEq(out, alSym(":moved")) { return qosPump(alTail(rp)) }; return alTail(rp) }(),
		)
	}
	if __xar_v, ok := __xar_msg.(QosCancel); ok {
		ref := __xar_v.Ref
		_ = ref
		id := __xar_v.Id
		_ = id
		from := __xar_v.ReplyTo
		_ = from
		return qosSchedLoop(me, workerFn, qosOnCancel(st, ref, id, from))
	}
	if __xar_v, ok := __xar_msg.(QosAddLane); ok {
		ref := __xar_v.Ref
		_ = ref
		lane := __xar_v.Lane
		_ = lane
		n := __xar_v.Count
		_ = n
		from := __xar_v.ReplyTo
		_ = from
		cls := func() any { if alEq(lane, alSym(":any")) { return alSym(":any") }; return qosLaneNorm(lane) }()
		st1 := qosAddWorkers(st, me, workerFn, cls, n)
		qosSend(from, QosLaneAck{Ref: ref, Count: alLen(qosstClasses(st1))})
		return qosSchedLoop(me, workerFn, st1)
	}
	if __xar_v, ok := __xar_msg.(QosStatsReq); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		qosSend(from, QosStatsAck{Ref: ref, Stats: qosSnapshot(st)})
		return qosSchedLoop(me, workerFn, st)
	}
	if __xar_v, ok := __xar_msg.(QosSchedStop); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		return qosStopBegin(st, ref, from)
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("exit")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		dead := alHead(alTail(__xar_msg))
		_ = dead
		if (alTruthy(pidp(dead)) && alHas(qosstClasses(st), dead)) {
			cls := alGet(qosstClasses(st), dead)
			st1 := qosForgetWorker(qosFailBusy(st, dead), dead)
			return qosSchedLoop(me, workerFn, qosAddWorkers(st1, me, workerFn, cls, 1))
		} else {
			return qosSchedLoop(me, workerFn, st)
		}
	}
	return qosSchedLoop(me, workerFn, st)
}

// Start a QoS dispatcher with `general` workers serving all lanes by priority, `reserved` workers
// dedicated to :high, aging-ms (>= 1) before a waiting :normal/:low head is promoted, `burst` (>= 1)
// consecutive higher-lane picks before a lower lane is served, and at most `cap` (>= 1) queued tasks
// per lane. With rt-qos enabled and ALIEN_ACR_PIN_WORKERS=1 the dispatcher first pins every
// scheduler OS thread to its own allowed CPU (stats key "pinned": thread count, or -1 on failure).
// !caps: (!io !fs-ro !exec !try !actors !e)
func qosSchedStartCapped[A any, R any](general int64, reserved int64, agingMs int64, burst int64, cap_2 int64, workerFn func(A) R) AlPid[QosCmd[A, R]] {
	cfg := qosConfig()
	ng := func() any { if (general < 1) { return 1 }; return general }()
	nr := func() any { if (reserved < 0) { return 0 }; return reserved }()
	age := alWrap((qosBoundedMs(func() any { if (agingMs < 1) { return 1 }; return agingMs }()) * 1000000))
	bst := func() any { if (burst < 1) { return 1 }; return burst }()
	lcap := func() any { if (cap_2 < 1) { return 1 }; return cap_2 }()
	return spawn(
		func() any {
			sup.trapExit(true)
			var me AlPid[QosCmd[A, R]] = self()
			pinned := func() any {
				if alTruthy(qosconfigPinWorkers(cfg)) {
					_ = qosPinWorkers()
					if false {
						return alLen(ps)
					}
					if false {
						return -1
					}
					return nil
				} else {
					return 0
				}
			}()
			st0 := makeQosst(
				qosQEmpty(),
				qosQEmpty(),
				qosQEmpty(),
				map[any]any{},
				map[any]any{},
				map[any]any{},
				alPut(map[any]any{}, "pinned", pinned),
				0,
				age,
				bst,
				lcap,
				0,
				map[any]any{},
			)
			st1 := qosAddWorkers(st0, me, workerFn, alSym(":any"), ng)
			st2 := qosAddWorkers(st1, me, workerFn, alSym(":high"), nr)
			return qosSchedLoop(me, workerFn, st2)
		},
		nil,
	)
}

// qos-sched-start-capped with the default per-lane cap of 65536 queued tasks.
// !caps: (!io !fs-ro !exec !try !actors !e)
func qosSchedStartOpts[A any, R any](general int64, reserved int64, agingMs int64, burst int64, workerFn func(A) R) AlPid[QosCmd[A, R]] {
	return qosSchedStartCapped(general, reserved, agingMs, burst, 65536, workerFn)
}

// Start a QoS dispatcher with default policy: 1 reserved :high worker, 5 ms aging, burst 8.
// !caps: (!io !fs-ro !exec !try !actors !e)
func qosSchedStart[A any, R any](workers int64, workerFn func(A) R) AlPid[QosCmd[A, R]] {
	return qosSchedStartOpts(workers, 1, 5, 8, workerFn)
}

// Take an already-queued dispatcher reply for ref without waiting, or nil.
// local
// !caps: !actors
func qosCtlDrain[R any](ref int64) *QosReply[R] {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosSubmitted); ok {
			r2 := __xar_v.Ref
			_ = r2
			i := __xar_v.Id
			_ = i
			o := __xar_v.Ok
			_ = o
			if (r2 == ref) {
				return QosSubmitted{Ref: r2, Id: i, Ok: o}
			}
		}
		if __xar_v, ok := __xar_m.(QosPrioAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			f := __xar_v.Found
			_ = f
			if (r2 == ref) {
				return QosPrioAck{Ref: r2, Found: f}
			}
		}
		if __xar_v, ok := __xar_m.(QosCancelAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			s := __xar_v.State
			_ = s
			if (r2 == ref) {
				return QosCancelAck{Ref: r2, State: s}
			}
		}
		if __xar_v, ok := __xar_m.(QosStatsAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			s := __xar_v.Stats
			_ = s
			if (r2 == ref) {
				return QosStatsAck{Ref: r2, Stats: s}
			}
		}
		if __xar_v, ok := __xar_m.(QosLaneAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			c := __xar_v.Count
			_ = c
			if (r2 == ref) {
				return QosLaneAck{Ref: r2, Count: c}
			}
		}
		if __xar_v, ok := __xar_m.(QosStopAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			c := __xar_v.Clean
			_ = c
			if (r2 == ref) {
				return QosStopAck{Ref: r2, Clean: c}
			}
		}
		panic("non-exhaustive")
	}
}

// Wait for the dispatcher's reply to ref, probing its liveness after each quiet slice; nil once
// the dispatcher is gone with no reply queued (a live dispatcher always answers).
// local
// !caps: (!io !actors)
func qosCtlWait[A any, R any](sched AlPid[QosCmd[A, R]], ref int64, slice int64) *QosReply[R] {
	__xar_msg := alRecvTimeout(slice) // recv-match
	if __xar_msg == nil {
		if alTruthy(qosAliveP(sched)) {
			return qosCtlWait(sched, ref, qosNextSlice(slice))
		} else {
			return qosCtlDrain(ref)
		}
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosSubmitted); ok {
			r2 := __xar_v.Ref
			_ = r2
			i := __xar_v.Id
			_ = i
			o := __xar_v.Ok
			_ = o
			if (r2 == ref) {
				return QosSubmitted{Ref: r2, Id: i, Ok: o}
			}
		}
		if __xar_v, ok := __xar_m.(QosPrioAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			f := __xar_v.Found
			_ = f
			if (r2 == ref) {
				return QosPrioAck{Ref: r2, Found: f}
			}
		}
		if __xar_v, ok := __xar_m.(QosCancelAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			s := __xar_v.State
			_ = s
			if (r2 == ref) {
				return QosCancelAck{Ref: r2, State: s}
			}
		}
		if __xar_v, ok := __xar_m.(QosStatsAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			s := __xar_v.Stats
			_ = s
			if (r2 == ref) {
				return QosStatsAck{Ref: r2, Stats: s}
			}
		}
		if __xar_v, ok := __xar_m.(QosLaneAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			c := __xar_v.Count
			_ = c
			if (r2 == ref) {
				return QosLaneAck{Ref: r2, Count: c}
			}
		}
		if __xar_v, ok := __xar_m.(QosStopAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			c := __xar_v.Clean
			_ = c
			if (r2 == ref) {
				return QosStopAck{Ref: r2, Clean: c}
			}
		}
		panic("non-exhaustive")
	}
}

// Submit arg on lane and return its scheduler-assigned id (strictly increasing per scheduler), or
// -1 when the scheduler is gone. The synchronous admission ack bounds each submitter to one
// in-flight submit; the terminal QosDone/QosFailed for the id later goes to the caller.
// !caps: (!io !actors)
func qosSubmit[A any, R any](sched AlPid[QosCmd[A, R]], lane AlSym, arg A) int64 {
	var me AlPid[QosReply[R]] = self()
	ref := qosFreshRef()
	send(
		sched,
		QosSubmit{Ref: ref, Lane: qosLaneNorm(lane), Arg: arg, ReplyTo: me, SubmitNs: sysTimeNs()},
	)
	var rep *QosReply[R] = qosCtlWait(sched, ref, 25)
	if (rep == nil) {
		return -1
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosSubmitted); ok {
			id := __xar_v.Id
			_ = id
			return id
		}
		return -1
	}
}

// Take an already-queued terminal reply from sched for id (any id when id < 0) without waiting:
// (pair :ok reply), or (pair :dead nil) when there is none.
// local
// !caps: !actors
func qosAwaitDrain[A any, R any](sched AlPid[QosCmd[A, R]], id int64) struct{ Head AlSym; Tail *QosReply[R] } {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return alCons(alSym(":dead"), nil)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosDone); ok {
			s := __xar_v.Sched
			_ = s
			i := __xar_v.Id
			_ = i
			l := __xar_v.Lane
			_ = l
			v := __xar_v.Val
			_ = v
			w := __xar_v.WaitNs
			_ = w
			x := __xar_v.RunNs
			_ = x
			if (alEqual(s, sched) && ((id < 0) || (i == id))) {
				return alCons(alSym(":ok"), QosDone{Sched: s, Id: i, Lane: l, Val: v, WaitNs: w, RunNs: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosFailed); ok {
			s := __xar_v.Sched
			_ = s
			i := __xar_v.Id
			_ = i
			l := __xar_v.Lane
			_ = l
			if (alEqual(s, sched) && ((id < 0) || (i == id))) {
				return alCons(alSym(":ok"), QosFailed{Sched: s, Id: i, Lane: l})
			}
		}
		panic("non-exhaustive")
	}
}

// Wait until deadline (< 0: none) for sched's terminal reply to id (any id when id < 0), matching
// only that scheduler's replies and probing its liveness after each quiet slice: (pair :ok reply),
// (pair :timeout nil), or (pair :dead nil) once the dispatcher is gone with nothing queued.
// local
// !caps: (!io !actors)
func qosAwaitLoop[A any, R any](sched AlPid[QosCmd[A, R]], id int64, slice int64, deadline int64) struct{ Head AlSym; Tail *QosReply[R] } {
	__xar_msg := alRecvTimeout(qosSliceWait(slice, deadline)) // recv-match
	if __xar_msg == nil {
		if ((deadline >= 0) && (sysTimeNs() >= deadline)) {
			return alCons(alSym(":timeout"), nil)
		} else if alTruthy(qosAliveP(sched)) {
			return qosAwaitLoop(sched, id, qosNextSlice(slice), deadline)
		} else {
			return qosAwaitDrain(sched, id)
		}
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosDone); ok {
			s := __xar_v.Sched
			_ = s
			i := __xar_v.Id
			_ = i
			l := __xar_v.Lane
			_ = l
			v := __xar_v.Val
			_ = v
			w := __xar_v.WaitNs
			_ = w
			x := __xar_v.RunNs
			_ = x
			if (alEqual(s, sched) && ((id < 0) || (i == id))) {
				return alCons(alSym(":ok"), QosDone{Sched: s, Id: i, Lane: l, Val: v, WaitNs: w, RunNs: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosFailed); ok {
			s := __xar_v.Sched
			_ = s
			i := __xar_v.Id
			_ = i
			l := __xar_v.Lane
			_ = l
			if (alEqual(s, sched) && ((id < 0) || (i == id))) {
				return alCons(alSym(":ok"), QosFailed{Sched: s, Id: i, Lane: l})
			}
		}
		panic("non-exhaustive")
	}
}

// Wait for sched's reply to one submitted id (any id when id < 0); nil on timeout or once the
// dispatcher is gone (timeout-ms < 0 waits until one of those, 0 only takes an already-queued reply).
// Replies from other schedulers are never taken, even when their ids collide.
// !caps: (!io !actors)
func qosAwait[A any, R any](sched AlPid[QosCmd[A, R]], id int64, timeoutMs int64) *QosReply[R] {
	return alTail(qosAwaitLoop(sched, id, 25, qosDeadline(timeoutMs)))
}

// Value of a QosDone reply, or nil.
// local
func qosReplyVal[R any](rep QosReply[R]) *R {
	__xar_m := rep
	if __xar_v, ok := __xar_m.(QosDone[R]); ok {
		v := __xar_v.Val
		_ = v
		return v
	}
	return nil
}

// After a qos-call timeout, cancel the task and settle it: once the dispatcher acks, no reply for
// id can arrive later, so a completion that raced the timeout is collected here instead of leaking
// into a later qos-await.
// local
// !caps: (!io !actors)
func qosCallAbandon[A any, R any](sched AlPid[QosCmd[A, R]], id int64) *R {
	var me AlPid[QosReply[R]] = self()
	ref := qosFreshRef()
	send(sched, QosCancel{Ref: ref, Id: id, ReplyTo: me})
	qosCtlWait(sched, ref, 25)
	var late *QosReply[R] = alTail(qosAwaitDrain(sched, id))
	if (late == nil) {
		return nil
	} else {
		return qosReplyVal(late)
	}
}

// Synchronous submit: the task result, or nil on failure, timeout (a timed-out task is canceled and
// leaves no stray reply behind), or the dispatcher's death (even with timeout-ms < 0).
// !caps: (!io !actors)
func qosCall[A any, R any](sched AlPid[QosCmd[A, R]], lane AlSym, arg A, timeoutMs int64) *R {
	id := qosSubmit(sched, lane, arg)
	if (id < 0) {
		return nil
	} else {
		w := qosAwaitLoop(sched, id, 25, qosDeadline(timeoutMs))
		var rep *QosReply[R] = alTail(w)
		if (!(rep == nil)) {
			return qosReplyVal(rep)
		} else if alEq(alHead(w), alSym(":dead")) {
			return nil
		} else {
			return qosCallAbandon(sched, id)
		}
	}
}

// Add count workers dedicated to lane (:high, :normal, :low, or :any for general workers);
// returns the total worker count, or -1 when the scheduler is gone or stopping.
// !caps: (!io !actors)
func qosSpawnLane[A any, R any](sched AlPid[QosCmd[A, R]], lane AlSym, count int64) int64 {
	var me AlPid[QosReply[R]] = self()
	ref := qosFreshRef()
	send(sched, QosAddLane{Ref: ref, Lane: lane, Count: count, ReplyTo: me})
	rep := qosCtlWait(sched, ref, 25)
	if (rep == nil) {
		return -1
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosLaneAck); ok {
			c := __xar_v.Count
			_ = c
			return c
		}
		return -1
	}
}

// Move a still-queued task to another lane, dispatching it at once if an eligible worker is idle;
// t when it was found queued and the target lane had room.
// !caps: (!io !actors)
func qosSetPriority[A any, R any](sched AlPid[QosCmd[A, R]], id int64, lane AlSym) bool {
	var me AlPid[QosReply[R]] = self()
	ref := qosFreshRef()
	send(sched, QosSetPrio{Ref: ref, Id: id, Lane: lane, ReplyTo: me})
	rep := qosCtlWait(sched, ref, 25)
	if (rep == nil) {
		return nil
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosPrioAck); ok {
			f := __xar_v.Found
			_ = f
			return f
		}
		return nil
	}
}

// Dispatcher telemetry snapshot (an empty map when the scheduler is gone).
// !caps: (!io !actors)
func qosStats[A any, R any](sched AlPid[QosCmd[A, R]]) QosStats {
	var me AlPid[QosReply[R]] = self()
	ref := qosFreshRef()
	send(sched, QosStatsReq{Ref: ref, ReplyTo: me})
	rep := qosCtlWait(sched, ref, 25)
	if (rep == nil) {
		return map[any]any{}
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosStatsAck); ok {
			s := __xar_v.Stats
			_ = s
			return s
		}
		return map[any]any{}
	}
}

// Stop the dispatcher: queued tasks and tasks of killed workers get QosFailed (each task's terminal
// outcome is sent at most once), submits that raced the stop are rejected, and the ack waits for
// every worker's exit. t when all workers were confirmed dead within 5 s; nil otherwise or when the
// scheduler was already gone.
// !caps: (!io !actors)
func qosSchedStop[A any, R any](sched AlPid[QosCmd[A, R]]) bool {
	var me AlPid[QosReply[R]] = self()
	ref := qosFreshRef()
	send(sched, QosSchedStop{Ref: ref, ReplyTo: me})
	rep := qosCtlWait(sched, ref, 25)
	if (rep == nil) {
		return nil
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosStopAck); ok {
			c := __xar_v.Clean
			_ = c
			return c
		}
		return nil
	}
}

// Usage reports sent by a metered actor to its guard: absolute used and peak bytes after every change
// (releases included), so the guard's final view is exact; over marks a refused overrun.
type QosGuardMsg interface {
	isQosGuardMsg()
}

type QosUsage struct {
	Used int64
	Peak int64
	Over bool
}

func (QosUsage) isQosGuardMsg() {}

// Supervisor notice delivered exactly once when a quota-guarded actor terminates (reason :normal,
// :error, :heap_quota_exceeded, :guard_down when its guard died first and the actor was killed, or
// :unknown when only a liveness probe saw it die), with its final used and peak bytes and its quota.
type QosNotice interface {
	isQosNotice()
}

type QosDown struct {
	Id AlSym
	Reason AlSym
	Used int64
	Peak int64
	Quota int64
}

func (QosDown) isQosNotice() {}

// Guard-to-notifier messages: the usage shadow after each report, then the final notice fields.
type QosNotifyMsg interface {
	isQosNotifyMsg()
}

type QosShadow struct {
	Used int64
	Peak int64
}

func (QosShadow) isQosNotifyMsg() {}

type QosFinal struct {
	Reason AlSym
	Used int64
	Peak int64
}

func (QosFinal) isQosNotifyMsg() {}

// Allocation meter threaded through a quota-guarded actor: charges are checked against the quota
// (invariant 0 <= used <= quota) and every change is reported to the guard.
type QosMeter struct {
	Guard AlPid[QosGuardMsg]
	Quota int64
	Used int64
	Peak int64
	Charges int64
}

func makeQosmeter(guard AlPid[QosGuardMsg], quota int64, used int64, peak int64, charges int64) QosMeter {
	return QosMeter{Guard: guard, Quota: quota, Used: used, Peak: peak, Charges: charges}
}

// Start-up handoff from a freshly spawned quota-guarded actor to its creator.
type QosHandoff[M any] interface {
	isQosHandoff()
}

type QosHandoffMsg[M any] struct {
	Ref int64
	Worker AlPid[M]
	Guard AlPid[QosGuardMsg]
}

func (QosHandoffMsg[M]) isQosHandoff() {}

// Handle of a quota-guarded actor: id, the actor (typed by its own protocol), and its guard.
type QosHandle[M any] struct {
	Id AlSym
	Worker AlPid[M]
	Guard AlPid[QosGuardMsg]
}

func makeQoshandle[M any](id AlSym, worker AlPid[M], guard AlPid[QosGuardMsg]) QosHandle[M] {
	return QosHandle[M]{Id: id, Worker: worker, Guard: guard}
}

// Largest fixnum, the saturation point of usage telemetry.
// local
func qosFixMax() int64 {
	return 1152921504606846975
}

// Largest of three byte counts.
// local
func qosMax3(a int64, b int64, c int64) int64 {
	ab := func() any { if (a > b) { return a }; return b }()
	if (ab > c) {
		return ab
	} else {
		return c
	}
}

// Send a usage report, retrying up to tries more times (1 ms apart) while the send raises (a full guard
// mailbox); a raised send failure never escapes. t once the runtime took the report.
// local
// !caps: (!actors !try)
func qosReport(g AlPid[QosGuardMsg], used int64, peak int64, over bool, tries int64) bool {
	if alTruthy(qosSend(g, QosUsage{Used: used, Peak: peak, Over: over})) {
		return true
	} else if (tries <= 0) {
		return nil
	} else {
		{
			__xar_msg := alRecvTimeout(1) // recv-match
			if __xar_msg == nil {
				_ = true
			} else {
			}
		}
		return qosReport(g, used, peak, over, alWrap((tries - 1)))
	}
}

// Charge bytes (>= 0) against the meter. The fit test compares against the remaining capacity
// before adding, so no charge (even 2^60-1) can wrap the meter. Crossing the quota delivers the
// overrun to the guard (retrying while its mailbox is full), which kills the actor even if it
// catches the raised "heap_quota_exceeded". Every accepted charge is reported. The guard's death is
// enforced by its link to the actor (and, for an actor that traps exits, the hidden notifier's
// untrappable kill), not by charges. A negative charge raises "qos: negative byte count".
// !caps: (!actors !try)
func qosCharge(m QosMeter, bytes int64) QosMeter {
	used0 := qosmeterUsed(m)
	room := alWrap((qosmeterQuota(m) - used0))
	if (bytes < 0) {
		panic("qos: negative byte count")
	} else if (bytes > room) {
		sat := func() any { if (bytes > alWrap((qosFixMax() - used0))) { return qosFixMax() }; return alWrap((used0 + bytes)) }()
		qosReport(qosmeterGuard(m), sat, sat, true, 5000)
		panic("heap_quota_exceeded")
	} else {
		used := alWrap((used0 + bytes))
		peak := func() any { if (used > qosmeterPeak(m)) { return used }; return qosmeterPeak(m) }()
		if (bytes > 0) {
			qosReport(qosmeterGuard(m), used, peak, nil, 0)
		}
		return makeQosmeter(qosmeterGuard(m), qosmeterQuota(m), used, peak, alWrap((qosmeterCharges(m) + 1)))
	}
}

// Return bytes (>= 0) the actor no longer retains to the meter (usage never drops below 0) and report
// the new usage; a negative count raises "qos: negative byte count", matching qos-charge.
// !caps: (!actors !try)
func qosRelease(m QosMeter, bytes int64) QosMeter {
	if (bytes < 0) {
		panic("qos: negative byte count")
	} else {
		used := func() any { if (bytes > qosmeterUsed(m)) { return 0 }; return alWrap((qosmeterUsed(m) - bytes)) }()
		if (used < qosmeterUsed(m)) {
			qosReport(qosmeterGuard(m), used, qosmeterPeak(m), nil, 0)
		}
		return makeQosmeter(qosmeterGuard(m), qosmeterQuota(m), used, qosmeterPeak(m), qosmeterCharges(m))
	}
}

// True when charging bytes more would still fit the quota (nil for a negative count, matching
// qos-charge); overflow-free because it compares against the remaining capacity.
func qosCheckQuota(m QosMeter, bytes int64) bool {
	return ((bytes >= 0) && (bytes <= alWrap((qosmeterQuota(m) - qosmeterUsed(m)))))
}

// Meter telemetry: "used", "peak", "quota", "remaining", "charges".
func qosQuotaStats(m QosMeter) map[string]int64 {
	return alPut(alPut(alPut(alPut(alPut(map[any]any{}, "used", qosmeterUsed(m)), "peak", qosmeterPeak(m)), "quota", qosmeterQuota(m)), "remaining", alWrap((qosmeterQuota(m) - qosmeterUsed(m)))), "charges", qosmeterCharges(m))
}

// Map a local exit reason onto the notice reason vocabulary.
// local
func qosDownReason(why AlSym, over bool) AlSym {
	if alTruthy(over) {
		return alSym(":heap_quota_exceeded")
	} else if alEq(why, alSym("normal")) {
		return alSym(":normal")
	} else {
		return alSym(":error")
	}
}

// Fold reports already queued behind the actor's exit, then hand the final notice to the notifier,
// which delivers it, so the notice still goes out exactly once if this guard dies right after.
// local
// !caps: (!actors !try)
func qosGuardFinal[M any](w AlPid[M], quota int64, nt AlPid[QosNotifyMsg], used int64, peak int64, over bool, why AlSym) AlSym {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		qosSend(
			nt,
			QosFinal{Reason: func() any { if alTruthy(over) { return alSym(":heap_quota_exceeded") }; return why }(), Used: used, Peak: peak},
		)
		return alSym("done")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosUsage); ok {
			u := __xar_v.Used
			_ = u
			p := __xar_v.Peak
			_ = p
			o := __xar_v.Over
			_ = o
			return qosGuardFinal(
				w,
				quota,
				nt,
				u,
				qosMax3(peak, p, u),
				alOr(over, func() any { return alOr(o, func() any { return (u > quota) }) }),
				why,
			)
		}
		panic("non-exhaustive")
	}
}

// Guard watchdog loop: trapping the exit of the actor it is linked to, it tracks reported usage
// (mirroring it to the notifier), kills the actor on overrun, and finalizes once it exits. A
// liveness probe after 5 s of silence covers an exit notice the runtime dropped on a full mailbox.
// local
// !caps: (!io !actors !try)
func qosGuardLoop[M any](w AlPid[M], quota int64, nt AlPid[QosNotifyMsg], used int64, peak int64, over bool) AlSym {
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		if alTruthy(qosAliveP(w)) {
			return qosGuardLoop(w, quota, nt, used, peak, over)
		} else {
			return qosGuardFinal(w, quota, nt, used, peak, over, alSym(":unknown"))
		}
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosUsage); ok {
			u := __xar_v.Used
			_ = u
			p := __xar_v.Peak
			_ = p
			o := __xar_v.Over
			_ = o
			nowOver := alOr(over, func() any { return alOr(o, func() any { return (u > quota) }) })
			pk := qosMax3(peak, p, u)
			if (alTruthy(nowOver) && (!alTruthy(over))) {
				sup.exitActor(w, alSym("kill"))
			}
			qosSend(nt, QosShadow{Used: u, Peak: pk})
			return qosGuardLoop(w, quota, nt, u, pk, nowOver)
		}
		if (alIsPair(__xar_m) &&
			(alHead(__xar_m) == alSym("exit")) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			p := alHead(alTail(__xar_m))
			_ = p
			why := alHead(alTail(alTail(__xar_m)))
			_ = why
			if (alTruthy(pidp(p)) && alEqual(p, w)) {
				return qosGuardFinal(
					w,
					quota,
					nt,
					used,
					peak,
					over,
					qosDownReason(func() any { if symbolp(why) { return why }; return alSym("error") }(), nil),
				)
			}
		}
		return qosGuardLoop(w, quota, nt, used, peak, over)
	}
}

// Hidden notifier loop (its pid is never handed out): it sends the single QosDown, either the guard's
// final notice or, when the guard dies first, :guard_down with the last usage shadow after killing
// the guarded actor, which could otherwise keep running without a quota.
// local
// !caps: (!actors !try)
func qosNotifyLoop[M any](id AlSym, w AlPid[M], g AlPid[QosGuardMsg], quota int64, supPid AlPid[QosNotice], used int64, peak int64, wDead bool) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(QosShadow); ok {
		u := __xar_v.Used
		_ = u
		p := __xar_v.Peak
		_ = p
		return qosNotifyLoop(id, w, g, quota, supPid, u, p, wDead)
	}
	if __xar_v, ok := __xar_msg.(QosFinal); ok {
		why := __xar_v.Reason
		_ = why
		u := __xar_v.Used
		_ = u
		p := __xar_v.Peak
		_ = p
		qosSend(supPid, QosDown{Id: id, Reason: why, Used: u, Peak: p, Quota: quota})
		return alSym("done")
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("down")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		q := alHead(alTail(__xar_msg))
		_ = q
		if (alTruthy(pidp(q)) && alEqual(q, w)) {
			return qosNotifyLoop(id, w, g, quota, supPid, used, peak, true)
		}
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("exit")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		q := alHead(alTail(__xar_msg))
		_ = q
		if (alTruthy(pidp(q)) && alEqual(q, g)) {
			sup.exitActor(w, alSym("kill"))
			if alTruthy(wDead) {
				_ = true
			} else {
				__xar_msg_2 := alRecvTimeout(5000) // recv-match
				if __xar_msg_2 == nil {
					_ = true
				} else {
					__xar_m := alAt(__xar_msg_2, 1)
					if ((alIsPair(__xar_m) &&
							(alHead(__xar_m) == alSym("down")) &&
							(alIsPair(alTail(__xar_m)) &&
								(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) &&
						func() bool { q2 := alHead(alTail(__xar_m)); _ = q2; return (alTruthy(pidp(q2)) && alEqual(q2, w)) }()) {
						q2 := alHead(alTail(__xar_m))
						_ = q2
						_ = true
					}
				}
			}
			qosSend(
				supPid,
				QosDown{Id: id, Reason: alSym(":guard_down"), Used: used, Peak: peak, Quota: quota},
			)
			return alSym("guard-down")
		}
	}
	return qosNotifyLoop(id, w, g, quota, supPid, used, peak, wDead)
}

// Guard entry: trap exits and link the actor (so killing the guard also kills the actor), start the
// hidden notifier, then release the actor's start gate.
// local
// !caps: (!io !actors !try)
func qosGuardStart[M any](id AlSym, w AlPid[M], gate AlPid[QosGuardMsg], quota int64, supPid AlPid[QosNotice]) AlSym {
	sup.trapExit(true)
	sup.link(w)
	var g AlPid[QosGuardMsg] = self()
	var nt AlPid[QosNotifyMsg] = spawn(
		func() any {
			sup.trapExit(true)
			sup.link(g)
			monitor(w)
			return qosNotifyLoop(id, w, g, quota, supPid, 0, 0, nil)
		},
		nil,
	)
	qosSend(gate, QosUsage{Used: 0, Peak: 0, Over: nil})
	return qosGuardLoop(w, quota, nt, 0, 0, nil)
}

// Spawn body under a heap quota (bytes; <= 0 uses ALIEN_ACR_HEAP_QUOTA_KB when rt-qos is enabled,
// else 64 MiB). A guard actor linked to the body kills it when it charges past its quota, and sup-pid
// receives (QosDown id :heap_quota_exceeded used peak quota) while siblings keep running. Normal and
// crashed exits are reported as :normal and :error; killing the guard kills the body (:guard_down).
// !caps: (!io !fs-ro !actors !try !e)
func qosSpawnQuota[M any, R any](supPid AlPid[QosNotice], id AlSym, quota int64, body func(QosMeter) R) QosHandle[M] {
	qkb := func() any { if (quota > 0) { return 0 }; return qosconfigHeapQuotaKb(qosConfig()) }()
	q := func() any {
		if (quota > 0) {
			return quota
		} else if (qkb > 0) {
			return alWrap((qkb * 1024))
		} else {
			return 67108864
		}
	}()
	ref := qosFreshRef()
	var me AlPid[QosHandoff[M]] = self()
	var w0 AlPid[M] = spawn(
		func() any {
			var wg AlPid[QosGuardMsg] = self()
			var wm AlPid[M] = self()
			var g AlPid[QosGuardMsg] = spawn(
				func() any {
					return qosGuardStart(id, wm, wg, q, supPid)
				},
				nil,
			)
			{
				__xar_msg := alRecvTimeout(10000) // recv-match
				if __xar_msg == nil {
					panic("qos-spawn-quota: guard failed to start")
				} else {
					__xar_m := alAt(__xar_msg, 1)
					if func() bool { _, ok := __xar_m.(QosUsage); return ok }() {
						_ = true
					}
				}
			}
			send(me, QosHandoffMsg{Ref: ref, Worker: wm, Guard: g})
			return body(makeQosmeter(g, q, 0, 0, 0))
		},
		nil,
	)
	__xar_msg := alRecvTimeout(10000) // recv-match
	if __xar_msg == nil {
		panic("qos-spawn-quota: actor failed to start")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosHandoffMsg); ok {
			r2 := __xar_v.Ref
			_ = r2
			w := __xar_v.Worker
			_ = w
			g := __xar_v.Guard
			_ = g
			if ((r2 == ref) && alEqual(w, w0)) {
				return makeQoshandle(id, w, g)
			}
		}
		panic("non-exhaustive")
	}
}

// Outcome of a send attempt.
type QosSendResult interface {
	isQosSendResult()
}

type QosAccepted struct {
	Depth int64
}

func (QosAccepted) isQosSendResult() {}

type QosFull struct {
	Depth int64
}

func (QosFull) isQosSendResult() {}

type QosTimedOut struct{}

func (QosTimedOut) isQosSendResult() {}

type QosDeadConsumer struct{}

func (QosDeadConsumer) isQosSendResult() {}

type QosClosed struct{}

func (QosClosed) isQosSendResult() {}

// Outcome of a receive attempt (QosRecvDenied: another actor is the bound consumer).
type QosRecvResult[V any] interface {
	isQosRecvResult()
}

type QosGot[V any] struct {
	Val V
}

func (QosGot[V]) isQosRecvResult() {}

type QosEmpty[V any] struct{}

func (QosEmpty[V]) isQosRecvResult() {}

type QosRecvTimedOut[V any] struct{}

func (QosRecvTimedOut[V]) isQosRecvResult() {}

type QosRecvClosed[V any] struct{}

func (QosRecvClosed[V]) isQosRecvResult() {}

type QosRecvDenied[V any] struct{}

func (QosRecvDenied[V]) isQosRecvResult() {}

// Channel telemetry: "depth", "max_depth", "high", "low", "backpressure" (0/1), "blocked",
// "waiting" (0/1), "sent", "received", "full", "timeouts", "bp_episodes", "dead_wakes", "dropped",
// "pruned", "denied", "bind_rejected", "dead", "closed".
type QosChanStats = map[string]int64

// Replies sent by a channel broker (QosRCancelAck canceled=nil means the decision was sent first).
// QosRGot hands over an item at the same nesting depth its QosPut carried it, so any value a producer
// could send can be delivered; QosRItem carries the other receive outcomes.
type QosChanReply[V any] interface {
	isQosChanReply()
}

type QosRSent[V any] struct {
	Ref int64
	Res QosSendResult
}

func (QosRSent[V]) isQosChanReply() {}

type QosRGot[V any] struct {
	Ref int64
	Val V
}

func (QosRGot[V]) isQosChanReply() {}

type QosRCancelAck[V any] struct {
	Ref int64
	Canceled bool
}

func (QosRCancelAck[V]) isQosChanReply() {}

type QosRItem[V any] struct {
	Ref int64
	Res QosRecvResult[V]
}

func (QosRItem[V]) isQosChanReply() {}

type QosRStats[V any] struct {
	Ref int64
	Stats QosChanStats
}

func (QosRStats[V]) isQosChanReply() {}

type QosRBind[V any] struct {
	Ref int64
	Ok bool
}

func (QosRBind[V]) isQosChanReply() {}

type QosRAck[V any] struct {
	Ref int64
}

func (QosRAck[V]) isQosChanReply() {}

// Commands accepted by a channel broker. Requests and cancels are matched on (ref, reply-to).
type QosChanCmd[V any] interface {
	isQosChanCmd()
}

type QosPut[V any] struct {
	Ref int64
	Val V
	Block bool
	ReplyTo AlPid[QosChanReply[V]]
}

func (QosPut[V]) isQosChanCmd() {}

type QosPutCancel[V any] struct {
	Ref int64
	ReplyTo AlPid[QosChanReply[V]]
}

func (QosPutCancel[V]) isQosChanCmd() {}

type QosTake[V any] struct {
	Ref int64
	Block bool
	ReplyTo AlPid[QosChanReply[V]]
}

func (QosTake[V]) isQosChanCmd() {}

type QosTakeCancel[V any] struct {
	Ref int64
	ReplyTo AlPid[QosChanReply[V]]
}

func (QosTakeCancel[V]) isQosChanCmd() {}

type QosBind[V any] struct {
	Ref int64
	Consumer AlPid[QosChanReply[V]]
}

func (QosBind[V]) isQosChanCmd() {}

type QosCStats[V any] struct {
	Ref int64
	ReplyTo AlPid[QosChanReply[V]]
}

func (QosCStats[V]) isQosChanCmd() {}

type QosCClose[V any] struct {
	Ref int64
	ReplyTo AlPid[QosChanReply[V]]
}

func (QosCClose[V]) isQosChanCmd() {}

type QosWatchDown[V any] struct {
	Who AlPid[QosChanReply[V]]
}

func (QosWatchDown[V]) isQosChanCmd() {}

// Commands for a channel's death watcher (reference-counted links to parked producers and the consumer).
type QosWatchCmd[V any] interface {
	isQosWatchCmd()
}

type QosWatch[V any] struct {
	Who AlPid[QosChanReply[V]]
}

func (QosWatch[V]) isQosWatchCmd() {}

type QosUnwatch[V any] struct {
	Who AlPid[QosChanReply[V]]
}

func (QosUnwatch[V]) isQosWatchCmd() {}

// A blocked producer waiting for the depth to fall to the low watermark.
type QosParked[V any] struct {
	Ref int64
	Val V
	ReplyTo AlPid[QosChanReply[V]]
}

func makeQosparked[V any](ref int64, val V, replyTo AlPid[QosChanReply[V]]) QosParked[V] {
	return QosParked[V]{Ref: ref, Val: val, ReplyTo: replyTo}
}

// The bound consumer's blocked take.
type QosWaiter[V any] struct {
	Ref int64
	ReplyTo AlPid[QosChanReply[V]]
}

func makeQoswaiter[V any](ref int64, replyTo AlPid[QosChanReply[V]]) QosWaiter[V] {
	return QosWaiter[V]{Ref: ref, ReplyTo: replyTo}
}

// Broker state: item FIFO, watermarks, hysteresis flag, parked producers (two-list FIFO), the
// consumer's blocked take, the bound consumer, the death watcher, terminal flags, and counters.
type QosChanSt[V any] struct {
	Front []V
	Back []V
	Depth int64
	High int64
	Low int64
	Bp bool
	Pfront []QosParked[V]
	Pback []QosParked[V]
	Npark int64
	Waiter *QosWaiter[V]
	Consumer *AlPid[QosChanReply[V]]
	Watcher AlPid[QosWatchCmd[V]]
	Dead bool
	Closed bool
	Ctr map[string]int64
}

func makeQoschanst[V any](front []V, back []V, depth int64, high int64, low int64, bp bool, pfront []QosParked[V], pback []QosParked[V], npark int64, waiter *QosWaiter[V], consumer *AlPid[QosChanReply[V]], watcher AlPid[QosWatchCmd[V]], dead bool, closed bool, ctr map[string]int64) QosChanSt[V] {
	return QosChanSt[V]{Front: front, Back: back, Depth: depth, High: high, Low: low, Bp: bp, Pfront: pfront, Pback: pback, Npark: npark, Waiter: waiter, Consumer: consumer, Watcher: watcher, Dead: dead, Closed: closed, Ctr: ctr}
}

// Replace the item FIFO and depth, tracking the depth high-water mark.
// local
func qosCsItems[V any](st QosChanSt[V], front []V, back []V, depth int64) QosChanSt[V] {
	return makeQoschanst(
		front,
		back,
		depth,
		qoschanstHigh(st),
		qoschanstLow(st),
		qoschanstBp(st),
		qoschanstPfront(st),
		qoschanstPback(st),
		qoschanstNpark(st),
		qoschanstWaiter(st),
		qoschanstConsumer(st),
		qoschanstWatcher(st),
		qoschanstDead(st),
		qoschanstClosed(st),
		qosRaise(qoschanstCtr(st), "max_depth", depth),
	)
}

// Replace the back-pressure flag and counters.
// local
func qosCsFlow[V any](st QosChanSt[V], bp bool, ctr map[string]int64) QosChanSt[V] {
	return makeQoschanst(
		qoschanstFront(st),
		qoschanstBack(st),
		qoschanstDepth(st),
		qoschanstHigh(st),
		qoschanstLow(st),
		bp,
		qoschanstPfront(st),
		qoschanstPback(st),
		qoschanstNpark(st),
		qoschanstWaiter(st),
		qoschanstConsumer(st),
		qoschanstWatcher(st),
		qoschanstDead(st),
		qoschanstClosed(st),
		ctr,
	)
}

// Replace the parked-producer FIFO.
// local
func qosCsPark[V any](st QosChanSt[V], pf []QosParked[V], pb []QosParked[V], n int64) QosChanSt[V] {
	return makeQoschanst(
		qoschanstFront(st),
		qoschanstBack(st),
		qoschanstDepth(st),
		qoschanstHigh(st),
		qoschanstLow(st),
		qoschanstBp(st),
		pf,
		pb,
		n,
		qoschanstWaiter(st),
		qoschanstConsumer(st),
		qoschanstWatcher(st),
		qoschanstDead(st),
		qoschanstClosed(st),
		qoschanstCtr(st),
	)
}

// Replace the consumer's blocked take.
// local
func qosCsWait[V any](st QosChanSt[V], w *QosWaiter[V]) QosChanSt[V] {
	return makeQoschanst(
		qoschanstFront(st),
		qoschanstBack(st),
		qoschanstDepth(st),
		qoschanstHigh(st),
		qoschanstLow(st),
		qoschanstBp(st),
		qoschanstPfront(st),
		qoschanstPback(st),
		qoschanstNpark(st),
		w,
		qoschanstConsumer(st),
		qoschanstWatcher(st),
		qoschanstDead(st),
		qoschanstClosed(st),
		qoschanstCtr(st),
	)
}

// Replace the bound consumer and terminal flags.
// local
func qosCsTerm[V any](st QosChanSt[V], consumer *AlPid[QosChanReply[V]], dead bool, closed bool) QosChanSt[V] {
	return makeQoschanst(
		qoschanstFront(st),
		qoschanstBack(st),
		qoschanstDepth(st),
		qoschanstHigh(st),
		qoschanstLow(st),
		qoschanstBp(st),
		qoschanstPfront(st),
		qoschanstPback(st),
		qoschanstNpark(st),
		qoschanstWaiter(st),
		consumer,
		qoschanstWatcher(st),
		dead,
		closed,
		qoschanstCtr(st),
	)
}

// Bump one broker counter by delta.
// local
func qosCsBump[V any](st QosChanSt[V], k string, delta int64) QosChanSt[V] {
	return qosCsFlow(st, qoschanstBp(st), qosBump(qoschanstCtr(st), k, delta))
}

// All parked producers in FIFO order.
// local
func qosCsParked[V any](st QosChanSt[V]) []QosParked[V] {
	return append(qoschanstPfront(st), reverse(qoschanstPback(st)))
}

// Append one item, engaging back-pressure when the depth reaches the high watermark.
// local
func qosCsEnqueue[V any](st QosChanSt[V], x V) QosChanSt[V] {
	d := alWrap((qoschanstDepth(st) + 1))
	st1 := qosCsItems(st, qoschanstFront(st), alCons(x, qoschanstBack(st)), d)
	engage := ((!alTruthy(qoschanstBp(st1))) && (d >= qoschanstHigh(st1)))
	return qosCsFlow(
		st1,
		alOr(qoschanstBp(st1), func() any { return engage }),
		qosBump(
			func() any { if alTruthy(engage) { return qosBump(qoschanstCtr(st1), "bp_episodes", 1) }; return qoschanstCtr(st1) }(),
			"sent",
			1,
		),
	)
}

// Deliver x straight to the consumer's blocked take, or enqueue it (also when that delivery fails,
// so an accepted item is never lost).
// local
// !caps: (!actors !try)
func qosCsOffer[V any](st QosChanSt[V], x V) QosChanSt[V] {
	w := qoschanstWaiter(st)
	if (w == nil) {
		return qosCsEnqueue(st, x)
	} else if alTruthy(qosSend(qoswaiterReplyTo(w), QosRGot{Ref: qoswaiterRef(w), Val: x})) {
		return qosCsBump(qosCsBump(qosCsWait(st, nil), "sent", 1), "received", 1)
	} else {
		return qosCsEnqueue(qosCsWait(st, nil), x)
	}
}

// Admit parked producers in FIFO order while back-pressure is released, releasing their watch.
// local
// !caps: (!actors !try)
func qosCsAdmit[V any](st QosChanSt[V]) QosChanSt[V] {
	pf0 := qoschanstPfront(st)
	pf := func() any { if (pf0 == nil) { return reverse(qoschanstPback(st)) }; return pf0 }()
	pb := func() any { if (pf0 == nil) { return nil }; return qoschanstPback(st) }()
	if ((pf == nil) || alTruthy(qoschanstBp(st))) {
		return st
	} else {
		p := alHead(pf)
		st1 := qosCsOffer(qosCsPark(st, alTail(pf), pb, alWrap((qoschanstNpark(st) - 1))), qosparkedVal(p))
		qosSend(
			qosparkedReplyTo(p),
			QosRSent{Ref: qosparkedRef(p), Res: QosAccepted{Depth: qoschanstDepth(st1)}},
		)
		qosSend(qoschanstWatcher(st), QosUnwatch{Who: qosparkedReplyTo(p)})
		return qosCsAdmit(st1)
	}
}

// Persist a normalized item FIFO, so a non-empty FIFO always has a non-empty front to peek.
// local
func qosCsNorm[V any](st QosChanSt[V]) QosChanSt[V] {
	if ((qoschanstFront(st) == nil) && (!(qoschanstBack(st) == nil))) {
		return qosCsItems(st, reverse(qoschanstBack(st)), nil, qoschanstDepth(st))
	} else {
		return st
	}
}

// Pop the oldest item as (pair (list item) state), with an empty list when the FIFO is empty (so a
// nil payload is never mistaken for emptiness), releasing back-pressure at the low watermark.
// local
// !caps: (!actors !try)
func qosCsPop[V any](st QosChanSt[V]) struct{ Head []V; Tail QosChanSt[V] } {
	front0 := qoschanstFront(st)
	front := func() any { if (front0 == nil) { return reverse(qoschanstBack(st)) }; return front0 }()
	back := func() any { if (front0 == nil) { return nil }; return qoschanstBack(st) }()
	if (front == nil) {
		return alCons(nil, st)
	} else {
		d := alWrap((qoschanstDepth(st) - 1))
		st1 := qosCsItems(st, alTail(front), back, d)
		release := alAnd(qoschanstBp(st1), func() any { return (d <= qoschanstLow(st1)) })
		st2 := qosCsFlow(
			st1,
			alAnd(qoschanstBp(st1), func() any { return (!alTruthy(release)) }),
			qosBump(qoschanstCtr(st1), "received", 1),
		)
		return alCons([]any{alHead(front)}, func() any { if alTruthy(release) { return qosCsAdmit(st2) }; return st2 }())
	}
}

// Wake every parked producer with res and release its watch, returning how many were woken.
// local
// !caps: (!actors !try)
func qosWakeParked[V any](ps []QosParked[V], res QosSendResult, watcher AlPid[QosWatchCmd[V]], n int64) int64 {
	if (ps == nil) {
		return n
	} else {
		qosSend(qosparkedReplyTo(alHead(ps)), QosRSent{Ref: qosparkedRef(alHead(ps)), Res: res})
		qosSend(watcher, QosUnwatch{Who: qosparkedReplyTo(alHead(ps))})
		return qosWakeParked(alTail(ps), res, watcher, alWrap((n + 1)))
	}
}

// Wake the consumer's blocked take, if any, with res.
// local
// !caps: (!actors !try)
func qosWakeWaiter[V any](w *QosWaiter[V], res QosRecvResult[V]) bool {
	if (w == nil) {
		return nil
	} else {
		qosSend(qoswaiterReplyTo(w), QosRItem{Ref: qoswaiterRef(w), Res: res})
		return true
	}
}

// Remove the parked producer matching (ref, from), returning (pair found new-list).
// local
func qosUnpark[V any](ps []QosParked[V], ref int64, from AlPid[QosChanReply[V]], pre []QosParked[V]) struct{ Head bool; Tail []QosParked[V] } {
	if (ps == nil) {
		return alCons(nil, reverse(pre))
	} else if ((qosparkedRef(alHead(ps)) == ref) && alEqual(qosparkedReplyTo(alHead(ps)), from)) {
		return alCons(true, append(reverse(pre), alTail(ps)))
	} else {
		return qosUnpark(alTail(ps), ref, from, alCons(alHead(ps), pre))
	}
}

// Drop every parked producer owned by a dead actor, returning (pair dropped-count kept-list).
// local
func qosPrune[V any](ps []QosParked[V], who AlPid[QosChanReply[V]], n int64, acc []QosParked[V]) struct{ Head int64; Tail []QosParked[V] } {
	if (ps == nil) {
		return alCons(n, reverse(acc))
	} else if alEqual(qosparkedReplyTo(alHead(ps)), who) {
		return qosPrune(alTail(ps), who, alWrap((n + 1)), acc)
	} else {
		return qosPrune(alTail(ps), who, n, alCons(alHead(ps), acc))
	}
}

// Bind c as the consumer and watch it so its death wakes blocked producers.
// local
// !caps: (!actors !try)
func qosCsBind[V any](st QosChanSt[V], c AlPid[QosChanReply[V]]) QosChanSt[V] {
	qosSend(qoschanstWatcher(st), QosWatch{Who: c})
	return qosCsTerm(st, c, qoschanstDead(st), qoschanstClosed(st))
}

// Telemetry snapshot of a broker.
// local
func qosCsSnapshot[V any](st QosChanSt[V]) QosChanStats {
	return alPut(alPut(alPut(alPut(alPut(alPut(alPut(alPut(qoschanstCtr(st), "depth", qoschanstDepth(st)), "high", qoschanstHigh(st)), "low", qoschanstLow(st)), "backpressure", func() any { if alTruthy(qoschanstBp(st)) { return 1 }; return 0 }()), "blocked", qoschanstNpark(st)), "waiting", func() any { if (qoschanstWaiter(st) == nil) { return 0 }; return 1 }()), "dead", func() any { if alTruthy(qoschanstDead(st)) { return 1 }; return 0 }()), "closed", func() any { if alTruthy(qoschanstClosed(st)) { return 1 }; return 0 }())
}

// Answer one put request according to the channel state; a blocking put that must wait is parked
// and its producer watched, so a producer that dies while parked is pruned.
// local
// !caps: (!actors !try)
func qosCsPut[V any](st QosChanSt[V], ref int64, x V, block bool, from AlPid[QosChanReply[V]]) QosChanSt[V] {
	if alTruthy(qoschanstClosed(st)) {
		qosSend(from, QosRSent{Ref: ref, Res: QosClosed{}})
		return st
	} else if alTruthy(qoschanstDead(st)) {
		qosSend(from, QosRSent{Ref: ref, Res: QosDeadConsumer{}})
		return st
	} else if (!alTruthy(qoschanstBp(st))) {
		st1 := qosCsOffer(st, x)
		qosSend(from, QosRSent{Ref: ref, Res: QosAccepted{Depth: qoschanstDepth(st1)}})
		return st1
	} else if alTruthy(block) {
		qosSend(qoschanstWatcher(st), QosWatch{Who: from})
		return qosCsPark(
			st,
			qoschanstPfront(st),
			alCons(makeQosparked(ref, x, from), qoschanstPback(st)),
			alWrap((qoschanstNpark(st) + 1)),
		)
	} else {
		qosSend(from, QosRSent{Ref: ref, Res: QosFull{Depth: qoschanstDepth(st)}})
		return qosCsBump(st, "full", 1)
	}
}

// Answer one take request. Only the bound consumer may take (the first taker binds when nobody
// is bound); others get QosRecvDenied. A dead or closed-and-empty channel answers QosRecvClosed.
// The oldest item is removed only once its delivery succeeded, so a failed send never loses it.
// local
// !caps: (!actors !try)
func qosCsTake[V any](st0 QosChanSt[V], ref int64, block bool, from AlPid[QosChanReply[V]]) QosChanSt[V] {
	c := qoschanstConsumer(st0)
	if alTruthy(qoschanstDead(st0)) {
		qosSend(from, QosRItem{Ref: ref, Res: QosRecvClosed{}})
		return st0
	} else if ((!(c == nil)) && (!(alEqual(c, from)))) {
		qosSend(from, QosRItem{Ref: ref, Res: QosRecvDenied{}})
		return qosCsBump(st0, "denied", 1)
	} else {
		st := qosCsNorm(func() any { if ((c == nil) && (!alTruthy(qoschanstClosed(st0)))) { return qosCsBind(st0, from) }; return st0 }())
		front := qoschanstFront(st)
		if (!(front == nil)) {
			if alTruthy(qosSend(from, QosRGot{Ref: ref, Val: alHead(front)})) {
				return alTail(qosCsPop(st))
			} else {
				return st
			}
		} else if alTruthy(qoschanstClosed(st)) {
			qosSend(from, QosRItem{Ref: ref, Res: QosRecvClosed{}})
			return st
		} else if alTruthy(block) {
			return qosCsWait(st, makeQoswaiter(ref, from))
		} else {
			qosSend(from, QosRItem{Ref: ref, Res: QosEmpty{}})
			return st
		}
	}
}

// React to a watched actor's death: the consumer's death drops queued items and wakes parked
// producers with QosDeadConsumer; a dead producer's parked puts are pruned.
// local
// !caps: (!actors !try)
func qosCsDown[V any](st QosChanSt[V], who AlPid[QosChanReply[V]]) QosChanSt[V] {
	c := qoschanstConsumer(st)
	if ((!(c == nil)) && alEqual(c, who) && (!alTruthy(qoschanstDead(st)))) {
		n := qosWakeParked(qosCsParked(st), QosDeadConsumer{}, qoschanstWatcher(st), 0)
		ctr := qosBump(qosBump(qoschanstCtr(st), "dead_wakes", n), "dropped", qoschanstDepth(st))
		st1 := qosCsWait(qosCsPark(qosCsItems(st, nil, nil, 0), nil, nil, 0), nil)
		return qosCsTerm(qosCsFlow(st1, nil, ctr), c, true, qoschanstClosed(st1))
	} else {
		pr := qosPrune(qosCsParked(st), who, 0, nil)
		if (alHead(pr) == 0) {
			return st
		} else {
			return qosCsBump(
				qosCsPark(st, alTail(pr), nil, alWrap((qoschanstNpark(st) - alHead(pr)))),
				"pruned",
				alHead(pr),
			)
		}
	}
}

// Close: wake parked producers with QosClosed and a blocked take with QosRecvClosed; queued items
// stay receivable and the broker exits once the FIFO is empty.
// local
// !caps: (!actors !try)
func qosCsClose[V any](st QosChanSt[V]) QosChanSt[V] {
	qosWakeParked(qosCsParked(st), QosClosed{}, qoschanstWatcher(st), 0)
	qosWakeWaiter(qoschanstWaiter(st), QosRecvClosed[V]{})
	return qosCsTerm(
		qosCsWait(qosCsPark(st, nil, nil, 0), nil),
		qoschanstConsumer(st),
		qoschanstDead(st),
		true,
	)
}

// Continue the broker loop, or exit (terminating the actor and, through its link, the watcher)
// once the channel is closed and drained.
// local
// !caps: (!actors !try)
func qosChanNext[V any](st QosChanSt[V]) AlSym {
	if (alTruthy(qoschanstClosed(st)) && (qoschanstDepth(st) == 0)) {
		return alSym("closed")
	} else {
		return qosChanLoop(st)
	}
}

// Broker recv-match TCO loop.
// local
// !caps: (!actors !try)
func qosChanLoop[V any](st QosChanSt[V]) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(QosPut); ok {
		ref := __xar_v.Ref
		_ = ref
		x := __xar_v.Val
		_ = x
		block := __xar_v.Block
		_ = block
		from := __xar_v.ReplyTo
		_ = from
		return qosChanNext(qosCsPut(st, ref, x, block, from))
	}
	if __xar_v, ok := __xar_msg.(QosPutCancel); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		hit := qosUnpark(qosCsParked(st), ref, from, nil)
		qosSend(from, QosRCancelAck{Ref: ref, Canceled: alHead(hit)})
		if alTruthy(alHead(hit)) {
			qosSend(qoschanstWatcher(st), QosUnwatch{Who: from})
			return qosChanNext(qosCsBump(qosCsPark(st, alTail(hit), nil, alWrap((qoschanstNpark(st) - 1))), "timeouts", 1))
		} else {
			return qosChanNext(st)
		}
	}
	if __xar_v, ok := __xar_msg.(QosTake); ok {
		ref := __xar_v.Ref
		_ = ref
		block := __xar_v.Block
		_ = block
		from := __xar_v.ReplyTo
		_ = from
		return qosChanNext(qosCsTake(st, ref, block, from))
	}
	if __xar_v, ok := __xar_msg.(QosTakeCancel); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		w := qoschanstWaiter(st)
		hit := ((!(w == nil)) && (qoswaiterRef(w) == ref) && alEqual(qoswaiterReplyTo(w), from))
		qosSend(from, QosRCancelAck{Ref: ref, Canceled: hit})
		return qosChanNext(func() any { if alTruthy(hit) { return qosCsBump(qosCsWait(st, nil), "timeouts", 1) }; return st }())
	}
	if __xar_v, ok := __xar_msg.(QosBind); ok {
		ref := __xar_v.Ref
		_ = ref
		c := __xar_v.Consumer
		_ = c
		cur := qoschanstConsumer(st)
		if (alTruthy(qoschanstDead(st)) || alTruthy(qoschanstClosed(st))) {
			qosSend(c, QosRBind{Ref: ref, Ok: nil})
			return qosChanNext(st)
		} else if (cur == nil) {
			qosSend(c, QosRBind{Ref: ref, Ok: true})
			return qosChanNext(qosCsBind(st, c))
		} else if alEqual(cur, c) {
			qosSend(c, QosRBind{Ref: ref, Ok: true})
			return qosChanNext(st)
		} else {
			qosSend(c, QosRBind{Ref: ref, Ok: nil})
			return qosChanNext(qosCsBump(st, "bind_rejected", 1))
		}
	}
	if __xar_v, ok := __xar_msg.(QosCStats); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		qosSend(from, QosRStats{Ref: ref, Stats: qosCsSnapshot(st)})
		return qosChanNext(st)
	}
	if __xar_v, ok := __xar_msg.(QosCClose); ok {
		ref := __xar_v.Ref
		_ = ref
		from := __xar_v.ReplyTo
		_ = from
		st1 := qosCsClose(st)
		qosSend(from, QosRAck{Ref: ref})
		return qosChanNext(st1)
	}
	if __xar_v, ok := __xar_msg.(QosWatchDown); ok {
		who := __xar_v.Who
		_ = who
		return qosChanNext(qosCsDown(st, who))
	}
	return qosChanNext(st)
}

// Unlink every watched actor.
// local
// !caps: !actors
func qosUnlinkAll[V any](ps []AlPid[QosChanReply[V]]) bool {
	if (ps == nil) {
		return true
	} else {
		sup.unlink(alHead(ps))
		return qosUnlinkAll(alTail(ps))
	}
}

// Death watcher loop: reference-counted trapped links to the consumer and parked producers report
// each death to the broker; when the broker exits the watcher unlinks everyone and exits, so a
// closed channel leaves no actor, link, or monitor behind.
// local
// !caps: (!actors !try)
func qosWatchLoop[V any](broker AlPid[QosChanCmd[V]], cnt map[AlPid[QosChanReply[V]]]int64) AlSym {
	__xar_msg := alRecv() // recv-match
	if __xar_v, ok := __xar_msg.(QosWatch); ok {
		p := __xar_v.Who
		_ = p
		c := alMapGetOr(cnt, p, 0)
		if (c == 0) {
			sup.link(p)
		}
		return qosWatchLoop(broker, alPut(cnt, p, alWrap((c + 1))))
	}
	if __xar_v, ok := __xar_msg.(QosUnwatch); ok {
		p := __xar_v.Who
		_ = p
		c := alMapGetOr(cnt, p, 0)
		if (c <= 0) {
			return qosWatchLoop(broker, cnt)
		} else if (c == 1) {
			sup.unlink(p)
			return qosWatchLoop(broker, alDel(cnt, p))
		} else {
			return qosWatchLoop(broker, alPut(cnt, p, alWrap((c - 1))))
		}
	}
	if (alIsPair(__xar_msg) &&
		(alHead(__xar_msg) == alSym("exit")) &&
		(alIsPair(alTail(__xar_msg)) &&
			(alIsPair(alTail(alTail(__xar_msg))) && (alTail(alTail(alTail(__xar_msg))) == nil)))) {
		q := alHead(alTail(__xar_msg))
		_ = q
		if alTruthy(pidp(q)) {
			if alEqual(q, broker) {
				qosUnlinkAll(mapKeys(cnt))
				return alSym("done")
			} else if alHas(cnt, q) {
				qosSend(broker, QosWatchDown{Who: q})
				return qosWatchLoop(broker, alDel(cnt, q))
			} else {
				return qosWatchLoop(broker, cnt)
			}
		}
	}
	return qosWatchLoop(broker, cnt)
}

// Watcher entry: trap exits and link the broker (a broker that already exited reports noproc).
// local
// !caps: (!actors !try)
func qosWatchStart[V any](broker AlPid[QosChanCmd[V]]) AlSym {
	sup.trapExit(true)
	sup.link(broker)
	return qosWatchLoop(broker, map[any]any{})
}

// Create a bounded channel: back-pressure engages when depth reaches high (<= 0 uses
// ALIEN_ACR_MBOX_WATERMARK under rt-qos, else 1024) and releases at low (clamped below high).
// !caps: (!fs-ro !actors !try)
func qosChanNew[V any](high int64, low int64) AlPid[QosChanCmd[V]] {
	wm := func() any { if (high > 0) { return 0 }; return qosconfigMboxWatermark(qosConfig()) }()
	h := func() any {
		if (high > 0) {
			return high
		} else if (wm > 0) {
			return wm
		} else {
			return 1024
		}
	}()
	l := func() any {
		if (low < 0) {
			return 0
		} else if (low >= h) {
			return alWrap((h - 1))
		} else {
			return low
		}
	}()
	return spawn(
		func() any {
			var me AlPid[QosChanCmd[V]] = self()
			var w AlPid[QosWatchCmd[V]] = spawn(
				func() any {
					return qosWatchStart(me)
				},
				nil,
			)
			return qosChanLoop(makeQoschanst(nil, nil, 0, h, l, nil, nil, nil, 0, nil, nil, w, nil, nil, map[any]any{}))
		},
		nil,
	)
}

// Take an already-queued broker reply for ref without waiting: (pair :ok reply) or (pair :dead nil).
// local
// !caps: !actors
func qosCwDrain[V any](ref int64) struct{ Head AlSym; Tail *QosChanReply[V] } {
	__xar_msg := alRecvTimeout(0) // recv-match
	if __xar_msg == nil {
		return alCons(alSym(":dead"), nil)
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosRSent); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Res
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRSent{Ref: r2, Res: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRGot); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Val
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRGot{Ref: r2, Val: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRCancelAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Canceled
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRCancelAck{Ref: r2, Canceled: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRItem); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Res
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRItem{Ref: r2, Res: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRStats); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Stats
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRStats{Ref: r2, Stats: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRBind); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Ok
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRBind{Ref: r2, Ok: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRAck{Ref: r2})
			}
		}
		panic("non-exhaustive")
	}
}

// Wait for the broker's next reply to ref until deadline-ns (< 0: no deadline), probing broker
// liveness after each quiet slice; the wait rounds the remaining time up, so a sub-millisecond rest
// never spins. Returns (pair :ok reply), (pair :timeout nil) only while the broker is alive, or (pair
// :dead nil) once it is gone with nothing queued (a dead broker can admit nothing further).
// local
// !caps: (!io !actors)
func qosCwWait[V any](ch AlPid[QosChanCmd[V]], ref int64, slice int64, deadline int64) struct{ Head AlSym; Tail *QosChanReply[V] } {
	__xar_msg := alRecvTimeout(qosSliceWait(slice, deadline)) // recv-match
	if __xar_msg == nil {
		if ((deadline >= 0) && (sysTimeNs() >= deadline)) {
			if alTruthy(qosAliveP(ch)) {
				return alCons(alSym(":timeout"), nil)
			} else {
				return qosCwDrain(ref)
			}
		} else if alTruthy(qosAliveP(ch)) {
			return qosCwWait(ch, ref, qosNextSlice(slice), deadline)
		} else {
			return qosCwDrain(ref)
		}
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(QosRSent); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Res
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRSent{Ref: r2, Res: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRGot); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Val
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRGot{Ref: r2, Val: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRCancelAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Canceled
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRCancelAck{Ref: r2, Canceled: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRItem); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Res
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRItem{Ref: r2, Res: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRStats); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Stats
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRStats{Ref: r2, Stats: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRBind); ok {
			r2 := __xar_v.Ref
			_ = r2
			x := __xar_v.Ok
			_ = x
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRBind{Ref: r2, Ok: x})
			}
		}
		if __xar_v, ok := __xar_m.(QosRAck); ok {
			r2 := __xar_v.Ref
			_ = r2
			if (r2 == ref) {
				return alCons(alSym(":ok"), QosRAck{Ref: r2})
			}
		}
		panic("non-exhaustive")
	}
}

// Absolute deadline timeout-ms from now (clamped against i64 overflow), or -1 to wait without one.
// local
// !caps: !io
func qosDeadline(timeoutMs int64) int64 {
	if (timeoutMs < 0) {
		return -1
	} else {
		return alWrap((sysTimeNs() + alWrap((qosBoundedMs(timeoutMs) * 1000000))))
	}
}

// Send result carried by a reply, or QosClosed for anything else.
// local
func qosSentOf[V any](rep *QosChanReply[V]) QosSendResult {
	if (rep == nil) {
		return QosClosed{}
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosRSent); ok {
			x := __xar_v.Res
			_ = x
			return x
		}
		return QosClosed{}
	}
}

// Receive result carried by a reply, or QosRecvClosed for anything else.
// local
func qosItemOf[V any](rep *QosChanReply[V]) QosRecvResult[V] {
	if (rep == nil) {
		return QosRecvClosed[V]{}
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosRGot); ok {
			x := __xar_v.Val
			_ = x
			return QosGot[V]{Val: x}
		}
		if __xar_v, ok := __xar_m.(QosRItem); ok {
			x := __xar_v.Res
			_ = x
			return x
		}
		return QosRecvClosed[V]{}
	}
}

// Settle a canceled put: wait for the broker's cancel ack (and the decision, which the broker sends
// first when it already admitted or failed the put). Returns that decision, QosTimedOut only when
// the broker confirmed the put was withdrawn, or QosClosed when it died before deciding, so a
// timed-out value is never admitted behind the caller's back.
// local
// !caps: (!io !actors)
func qosSendSettle[V any](ch AlPid[QosChanCmd[V]], ref int64, got *QosSendResult, acked bool) QosSendResult {
	w := qosCwWait(ch, ref, 25, -1)
	rep := alTail(w)
	if ((!(alEq(alHead(w), alSym(":ok")))) || (rep == nil)) {
		if (got == nil) {
			return QosClosed{}
		} else {
			return got
		}
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosRSent); ok {
			x := __xar_v.Res
			_ = x
			if alTruthy(acked) {
				return x
			} else {
				return qosSendSettle(ch, ref, x, nil)
			}
		}
		if __xar_v, ok := __xar_m.(QosRCancelAck); ok {
			canceled := __xar_v.Canceled
			_ = canceled
			if alTruthy(canceled) {
				return QosTimedOut{}
			} else if (!(got == nil)) {
				return got
			} else {
				return qosSendSettle(ch, ref, nil, true)
			}
		}
		return qosSendSettle(ch, ref, got, acked)
	}
}

// Settle a canceled take, like qos-send-settle: an item the broker handed over before the cancel
// is returned, never silently consumed.
// local
// !caps: (!io !actors)
func qosRecvSettle[V any](ch AlPid[QosChanCmd[V]], ref int64, got *QosRecvResult[V], acked bool) QosRecvResult[V] {
	w := qosCwWait(ch, ref, 25, -1)
	rep := alTail(w)
	if ((!(alEq(alHead(w), alSym(":ok")))) || (rep == nil)) {
		if (got == nil) {
			return QosRecvClosed[V]{}
		} else {
			return got
		}
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosRGot); ok {
			x := __xar_v.Val
			_ = x
			if alTruthy(acked) {
				return QosGot[V]{Val: x}
			} else {
				return qosRecvSettle(ch, ref, QosGot{Val: x}, nil)
			}
		}
		if __xar_v, ok := __xar_m.(QosRItem); ok {
			x := __xar_v.Res
			_ = x
			if alTruthy(acked) {
				return x
			} else {
				return qosRecvSettle(ch, ref, x, nil)
			}
		}
		if __xar_v, ok := __xar_m.(QosRCancelAck); ok {
			canceled := __xar_v.Canceled
			_ = canceled
			if alTruthy(canceled) {
				return QosRecvTimedOut[V]{}
			} else if (!(got == nil)) {
				return got
			} else {
				return qosRecvSettle(ch, ref, nil, true)
			}
		}
		return qosRecvSettle(ch, ref, got, acked)
	}
}

// Bind the calling actor as the channel's only consumer (its death wakes blocked producers with
// QosDeadConsumer); t once the broker accepted, nil when another consumer is bound, the channel
// is closed or dead, or the broker is gone.
// !caps: (!io !actors)
func qosChanBind[V any](ch AlPid[QosChanCmd[V]]) bool {
	var me AlPid[QosChanReply[V]] = self()
	ref := qosFreshRef()
	send(ch, QosBind{Ref: ref, Consumer: me})
	w := qosCwWait(ch, ref, 25, -1)
	rep := alTail(w)
	if (rep == nil) {
		return nil
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosRBind); ok {
			ok := __xar_v.Ok
			_ = ok
			return ok
		}
		return nil
	}
}

// Non-blocking send: QosAccepted, QosFull while back-pressure is engaged, QosDeadConsumer, or
// QosClosed (also when the broker is gone); it never parks, so it needs no cancellation.
// !caps: (!io !actors)
func qosTrySend[V any](ch AlPid[QosChanCmd[V]], x V) QosSendResult {
	var me AlPid[QosChanReply[V]] = self()
	ref := qosFreshRef()
	send(ch, QosPut{Ref: ref, Val: x, Block: nil, ReplyTo: me})
	return qosSentOf(alTail(qosCwWait(ch, ref, 25, -1)))
}

// Blocking send honoring back-pressure: waits (up to timeout-ms; < 0 waits forever) until the depth
// falls to the low watermark, waking immediately with QosDeadConsumer or QosClosed. QosTimedOut
// means the broker withdrew the value; a put admitted while the timeout raced reports QosAccepted.
// !caps: (!io !actors)
func qosSendBackpressure[V any](ch AlPid[QosChanCmd[V]], x V, timeoutMs int64) QosSendResult {
	var me AlPid[QosChanReply[V]] = self()
	ref := qosFreshRef()
	send(ch, QosPut{Ref: ref, Val: x, Block: true, ReplyTo: me})
	w := qosCwWait(ch, ref, 25, qosDeadline(timeoutMs))
	if alEq(alHead(w), alSym(":timeout")) {
		send(ch, QosPutCancel{Ref: ref, ReplyTo: me})
		return qosSendSettle(ch, ref, nil, nil)
	} else {
		return qosSentOf(alTail(w))
	}
}

// Receive the oldest item: timeout-ms 0 polls (QosEmpty), < 0 waits forever, otherwise waits up to
// timeout-ms (QosRecvTimedOut, only once the broker withdrew the take). The first receiver becomes
// the bound consumer; other actors get QosRecvDenied. A gone broker yields QosRecvClosed.
// !caps: (!io !actors)
func qosRecv[V any](ch AlPid[QosChanCmd[V]], timeoutMs int64) QosRecvResult[V] {
	var me AlPid[QosChanReply[V]] = self()
	ref := qosFreshRef()
	send(ch, QosTake{Ref: ref, Block: (!(timeoutMs == 0)), ReplyTo: me})
	w := qosCwWait(
		ch,
		ref,
		25,
		func() any { if (timeoutMs > 0) { return qosDeadline(timeoutMs) }; return -1 }(),
	)
	if alEq(alHead(w), alSym(":timeout")) {
		send(ch, QosTakeCancel{Ref: ref, ReplyTo: me})
		return qosRecvSettle(ch, ref, nil, nil)
	} else {
		return qosItemOf(alTail(w))
	}
}

// Channel telemetry snapshot (an empty map when the broker is gone).
// !caps: (!io !actors)
func qosChanStats[V any](ch AlPid[QosChanCmd[V]]) QosChanStats {
	var me AlPid[QosChanReply[V]] = self()
	ref := qosFreshRef()
	send(ch, QosCStats{Ref: ref, ReplyTo: me})
	rep := alTail(qosCwWait(ch, ref, 25, -1))
	if (rep == nil) {
		return map[any]any{}
	} else {
		__xar_m := rep
		if __xar_v, ok := __xar_m.(QosRStats); ok {
			s := __xar_v.Stats
			_ = s
			return s
		}
		return map[any]any{}
	}
}

// Close the channel: blocked producers get QosClosed, a blocked take QosRecvClosed, later sends
// fail, queued items stay receivable, and the broker (with its watcher) exits once drained.
// t once closed (including when the broker was already gone).
// !caps: (!io !actors)
func qosChanClose[V any](ch AlPid[QosChanCmd[V]]) bool {
	var me AlPid[QosChanReply[V]] = self()
	ref := qosFreshRef()
	send(ch, QosCClose{Ref: ref, ReplyTo: me})
	qosCwWait(ch, ref, 25, -1)
	return true
}

