// [Alien pure view (go) | 4 fns, 0 structs | 4 effectful]
package acr_linear

// Alien semantics helpers used below
type AlPair struct {
	Head any
	Tail any
}

func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alVecFromList(xs any) []any {
	if s, ok := xs.([]any); ok {
		out := make([]any, len(s))
		copy(out, s)
		return out
	}
	var out []any
	for p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {
		out = append(out, p.Head)
		xs = p.Tail
	}
	return out
}

// module acr_linear

// export: recv-i64-vec, recv-f64-vec

// Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_i64_vec) timeout-ms).
// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !actors
// !unique: -> !i64-vec
func __acr_rt_recv_i64_vec(timeoutMs int64) []int64 {
	_s := self()
	return i64VecMake(func() any { if alTruthy(pidp(_s)) { return 0 }; return 1 }(), timeoutMs)
}

// Non-inlinable hook stub rewritten by src/xa_acr_pass.aln to (call.rt (sym rt_acr_recv_f64_vec) timeout-ms).
// Calls (self) so stock -O2 leaf inlining never eliminates the direct call site.
// local
// !caps: !actors
// !unique: -> !f64-vec
func __acr_rt_recv_f64_vec(timeoutMs int64) []float64 {
	_s := self()
	return alVecFromList(func() any { if alTruthy(pidp(_s)) { return nil }; return []any{f64(timeoutMs)} }())
}

// Receive the next message as a uniquely owned i64-vec (timeout-ms < 0 waits forever). A timeout or a message
// that is not an i64-vec raises an error, which crashes the receiving actor like any uncaught error.
// !caps: !actors
// !unique: -> !i64-vec
func recvI64Vec(timeoutMs int64) []int64 {
	return __acr_rt_recv_i64_vec(timeoutMs)
}

// Receive the next message as a uniquely owned f64-vec (timeout-ms < 0 waits forever). A timeout or a message
// that is not an f64-vec raises an error, which crashes the receiving actor like any uncaught error.
// !caps: !actors
// !unique: -> !f64-vec
func recvF64Vec(timeoutMs int64) []float64 {
	return __acr_rt_recv_f64_vec(timeoutMs)
}

