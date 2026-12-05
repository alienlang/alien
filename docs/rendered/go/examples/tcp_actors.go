// [Alien pure view (go) | 10 fns, 1 structs | 7 effectful]
// effects: sys-exec=1, spawn=1
package alien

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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alHead(x any) any { return x.(AlPair).Head }
func alListHeadOr(xs any, d any) any {
	if xs == nil {
		return d
	}
	switch v := xs.(type) {
	case AlPair:
		return v.Head
	case []any:
		if len(v) == 0 {
			return d
		}
		return v[0]
	default:
		panic("list-head-or: expected list")
	}
}
func alTail(x any) any { return x.(AlPair).Tail }
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// TCP port number used for local loopback actor node communication.
type Port = int64

// Integer vector payload transmitted inside TCP actor request messages.
type PayloadVec = []int64

// Reply fields keep the doubled arbitrary-precision integer unconstrained by an i64 guard.
type TcpReplyTuple = []any

// Message protocol ADT exchanged between the TCP server and client actor nodes.
// The n/doubled payloads stay gradual any: the wire carries arbitrary-precision integers that an
// i64 guard, and therefore any closed union over i64, would reject.
type TcpMsg interface {
	isTcpMsg()
}

type TcpReq struct {
	N any
	Values PayloadVec
}

func (TcpReq) isTcpMsg() {}

type TcpOk struct {
	Tag AlSym
	Doubled any
	Count int64
}

func (TcpOk) isTcpMsg() {}

// Handle to a peer actor node speaking the TcpMsg protocol, making every send statically checked.
type TcpPid = AlPid[TcpMsg]

// sys-exec reply list: the child exit code followed by its captured stdout and stderr.
type ExecResult = []any /* int64 | string */

// Handle to the actor collecting the launched server's ExecResult.
type ExecPid = AlPid[ExecResult]

// Pure 0-tag helpers
// Guards server handling by accepting only exact integers (rejecting f64) paired with a vector payload.
// local
func validTcpReqP(n any, vals any) bool {
	return (numberp(n) && (!f64p(n)) && vecp(vals))
}

// Builds the TcpOk reply carrying twice the received integer and the vector's element count.
// local
func buildTcpReply(n any, vals PayloadVec) TcpMsg {
	return TcpOk{Tag: alSym("tcp-actors-ok"), Doubled: (n * 2), Count: alLen(vals)}
}

// Derives an adjacent (server-port, client-port) pair from a monotonic nanosecond timestamp.
// local
func choosePorts(now int64) (Port, Port) {
	serverPort := (22000 + alMod(alDiv(now, 1000), 10000))
	return serverPort, (serverPort + 1)
}

// TCP / Actor shell functions
// Listens as node 1, validates one TcpReq within 2 seconds, connects to node 2, and replies with TcpOk.
// !caps: (!actors !net)
func runServer(serverPort Port, clientPort Port) any {
	nodeListen(1, serverPort)
	__xar_msg := alRecvTimeout(2000) // recv-match
	if __xar_msg == nil {
		panic("Actor server timed out")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(TcpReq); ok {
			n := __xar_v.N
			_ = n
			vals := __xar_v.Values
			_ = vals
			if alTruthy(validTcpReqP(n, vals)) {
				nodeConnect(2, "127.0.0.1", clientPort)
				var peer TcpPid = makePid(2, 1)
				return send(peer, buildTcpReply(n, vals))
			}
		}
		panic("Invalid actor request")
	}
}

// Connects to node 1, sends a BigInt + vector TcpReq, and returns the verified TcpOk fields as a tuple.
// !caps: (!actors !net)
func runClient(serverPort Port) TcpReplyTuple {
	nodeConnect(1, "127.0.0.1", serverPort)
	{
		var server TcpPid = makePid(1, 1)
		send(
			server,
			TcpReq{N: alBigInt("1000000000000000000000000000000"), Values: []any{10, 20, 30, 40}},
		)
	}
	__xar_msg := alRecvTimeout(2000) // recv-match
	if __xar_msg == nil {
		panic("Actor client timed out")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if __xar_v, ok := __xar_m.(TcpOk); ok {
			tag := __xar_v.Tag
			_ = tag
			doubled := __xar_v.Doubled
			_ = doubled
			count := __xar_v.Count
			_ = count
			if alEq(tag, alSym("tcp-actors-ok")) {
				return []any{tag, doubled, count}
			}
		}
		panic("non-exhaustive")
	}
}

// Waits up to timeout-ms for the background server actor exit code, returning nil on timeout.
// local
// !caps: !actors
func awaitServerExit(timeoutMs int64) *int64 {
	__xar_msg := alRecvTimeout(timeoutMs) // recv-match
	if __xar_msg == nil {
		return nil
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if (alIsPair(__xar_m) &&
			(alIsPair(alTail(__xar_m)) &&
				(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
			rc := alHead(__xar_m)
			_ = rc
			_out := alHead(alTail(__xar_m))
			_ = _out
			_err := alHead(alTail(alTail(__xar_m)))
			_ = _err
			return rc
		}
		panic("non-exhaustive")
	}
}

// Invokes an effect-annotated client runner against server-port without requiring !dyn.
// local
// !caps: (!actors !net)
func callClient(f func(Port) TcpReplyTuple, serverPort Port) TcpReplyTuple {
	return f(serverPort)
}

// Background actor that launches a server command and forwards its exit tuple.
// !caps: (!actors !exec)
func spawnServer(parent ExecPid, argv []string, serverPort Port, clientPort Port) any {
	return send(
		parent,
		sysExec(
			append(
				argv,
				[]any{
					"--call",
					"run-server",
					"--args",
					alCat("(", alStr(serverPort), " ", alStr(clientPort), ")"),
				},
			),
			"",
		),
	)
}

// Runs the loopback exchange with either a compiled server or an evaluator command prefix.
// !caps: (!io !net !exec !actors)
func demoWithServer(argv []string) []any {
	serverPort, clientPort := choosePorts(sysTimeNs())
	_ = nodeListen(2, clientPort)
	var parent ExecPid = self()
	_worker := spawn(spawnServer, []any{parent, argv, serverPort, clientPort})
	earlyRc := awaitServerExit(200)
	if (!(earlyRc == nil)) {
		panic(alCat("Actor server exited early with code ", alStr(earlyRc)))
	} else {
		reply := callClient(
			func(p Port) TcpReplyTuple {
				return runClient(p)
			},
			serverPort,
		)
		serverRc := awaitServerExit(2000)
		if (alEq(alAt(reply, 0), alSym("tcp-actors-ok")) && (!(serverRc == nil)) && (serverRc == 0)) {
			return []any{alAt(reply, 0), alAt(reply, 1), alAt(reply, 2)}
		} else {
			panic("Actor exchange did not complete")
		}
	}
}

// Re-executes the current native program as the server, preserving the default demo entry point.
// !caps: (!io !net !exec !actors)
func demo() []any {
	return demoWithServer([]any{alListHeadOr(sysArgv(), "")})
}

