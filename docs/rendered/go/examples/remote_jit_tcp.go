// [Alien pure view (go) | 19 fns, 1 structs | 12 effectful]
// effects: sys-exec=4, xa-jit-call=1, spawn=1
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
func alIsPair(x any) bool { _, ok := x.(AlPair); return ok }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }
func alRecvTimeout(ms int64) any { _ = ms; return nil }

// TCP port number used for local loopback actor node communication.
type Port = int64

// Iterative AST-validator worklist item pairing a subexpression with its nesting depth.
type AstWorkItem = []any

// Explicit stack of pending `AstWorkItem` nodes for bounded AST validation.
type AstWorkStack = []AstWorkItem

// Symbol-keyed map holding untrusted remote request arguments.
type PayloadMap = map[AlSym]any

// Message protocol ADT exchanged between remote JIT TCP client and sandboxed server nodes.
// The code/payload/ans fields stay gradual any: they carry untrusted remote ASTs and sandbox results that
// no type describes, so this file is deliberately not `--strict-types` clean. The arbitrary-precision
// integers it also carries would now fit the exact `int` type, but the AST and result fields would not.
type JitMsg interface {
	isJitMsg()
}

type JitReq struct {
	ReplyPid JitPid
	ReplyPort Port
	Code []any
	FnName string
	Payload PayloadMap
}

func (JitReq) isJitMsg() {}

type JitResp struct {
	Tag AlSym
	Worker JitPid
	Ans any
}

func (JitResp) isJitMsg() {}

type JitBye struct{}

func (JitBye) isJitMsg() {}

// Handle to a node speaking the JitMsg protocol, making every request and reply send statically checked.
type JitPid = AlPid[JitMsg]

// sys-exec reply list: the server exit code followed by its captured stdout and stderr.
type ExecResult = []any /* int64 | string */

// Handle to the actor collecting the launched server's ExecResult.
type ExecPid = AlPid[ExecResult]

// Pure 0-tag helpers
// Pushes vector elements paired with depth d as (tuple any i64) onto the traversal stack for ast-bounded-loop.
// local
func astPushVec(v []any, i int64, n int64, d int64, stk AstWorkStack) AstWorkStack {
	if (i >= n) {
		return stk
	} else {
		return astPushVec(v, alWrap((i + 1)), n, d, alCons([]any{alAt(v, i), d}, stk))
	}
}

// Iterative worklist validator rejecting remote ASTs exceeding node budget, nesting depth, or 64 KiB strings.
// local
func astBoundedLoop(stk AstWorkStack, rem int64, maxDepth int64) bool {
	if (rem < 0) {
		return nil
	} else if (stk == nil) {
		return true
	} else {
		item := alHead(stk)
		rest := alTail(stk)
		node := alAt(item, 0)
		d := alAt(item, 1)
		if (d > maxDepth) {
			return nil
		} else if pairp(node) {
			return astBoundedLoop(
				alCons([]any{alHead(node), alWrap((d + 1))}, alCons([]any{alTail(node), d}, rest)),
				alWrap((rem - 1)),
				maxDepth,
			)
		} else if vecp(node) {
			n := alLen(node)
			if (n > rem) {
				return nil
			} else {
				return astBoundedLoop(astPushVec(node, 0, n, alWrap((d + 1)), rest), alWrap((rem - 1)), maxDepth)
			}
		} else if stringp(node) {
			if (alLen(node) > 65536) {
				return nil
			} else {
				return astBoundedLoop(rest, alWrap((rem - 1)), maxDepth)
			}
		} else {
			return astBoundedLoop(rest, alWrap((rem - 1)), maxDepth)
		}
	}
}

// Checks that an untrusted remote AST obeys strict node-count, depth, and string-length bounds.
// local
func astBoundedP(form any, maxNodes int64, maxDepth int64) bool {
	return astBoundedLoop([]any{[]any{form, 0}}, maxNodes, maxDepth)
}

// Validates incoming JitReq fields (unprivileged reply port, bounded AST, and entry name <= 128 bytes)
// so malformed requests are dropped before reaching the JIT sandbox. Parameters stay gradual on purpose:
// a peer can put any value on the wire (field guards run at construction, not on receive), so an annotation
// here would trap where this returns nil. `fixnump` proves the 61-bit range before the `fx` port comparisons.
// local
func validReqFieldsP(replyPid any, replyPort any, code any, fnName any) bool {
	return (alTruthy(pidp(replyPid)) &&
		alTruthy(fixnump(replyPort)) &&
		(replyPort >= 1024) &&
		(replyPort <= 65535) &&
		pairp(code) &&
		alTruthy(astBoundedP(code, 4096, 64)) &&
		stringp(fnName) &&
		(alLen(fnName) > 0) &&
		(alLen(fnName) <= 128))
}

// Strips trailing CR/LF characters from sys-exec stdout strings such as mktemp paths and ports.
// local
func rstripNlLoop(s string, end int64) string {
	if (end <= 0) {
		return ""
	} else {
		cc := alAt(s, alWrap((end - 1)))
		if ((cc == 10) || (cc == 13)) {
			return rstripNlLoop(s, alWrap((end - 1)))
		} else {
			return alSub(s, 0, end)
		}
	}
}

// Returns a distinct (server-port, client-port) pair as multiple return values in 20000..31999.
// local
func parsePortPair(p1 Port, p2Raw Port) (Port, Port) {
	return p1, func() any { if (p2Raw == p1) { return func() any { if (p1 < 31999) { return alWrap((p1 + 1)) }; return 20000 }() }; return p2Raw }()
}

// Server & Client shell functions with explicit minimal effect tags
// Receives validated JitReq messages, executes their AST inside a zero-cap sandbox (1 MiB / 100k steps),
// and replies with JitResp until JitBye or a 5-second idle timeout.
// !caps: (!actors !net !jit !try)
func srvLoop() any {
	__xar_msg := alRecvTimeout(5000) // recv-match
	if __xar_msg == nil {
		return alSym("timeout")
	} else {
		__xar_m := alAt(__xar_msg, 1)
		if _, ok := __xar_m.(JitBye); ok {
			return alSym("bye")
		}
		if __xar_v, ok := __xar_m.(JitReq); ok {
			replyPid := __xar_v.ReplyPid
			_ = replyPid
			replyPort := __xar_v.ReplyPort
			_ = replyPort
			code := __xar_v.Code
			_ = code
			fnName := __xar_v.FnName
			_ = fnName
			payload := __xar_v.Payload
			_ = payload
			if alTruthy(validReqFieldsP(replyPid, replyPort, code, fnName)) {
				sbRes := xaJitSandbox(code, fnName, []any{payload}, "none", 1048576, 100000)
				jitAns := func() any { if (vecp(sbRes) && alEq(alAt(sbRes, 0), alSym("ok"))) { return alAt(sbRes, 1) }; return []any{alSym("sandbox-err"), sbRes} }()
				xaTry(
					func() any {
						nodeConnect(2, "127.0.0.1", replyPort)
						return send(replyPid, JitResp{Tag: alSym("remote-jit-ok"), Worker: self(), Ans: jitAns})
					},
				)
				return srvLoop()
			}
		}
		return srvLoop()
	}
}

// Starts the authenticated server, then publishes readiness before entering the sandboxed JIT loop.
// !caps: (!actors !net !jit !try !fs)
func runServer(port Port, ready string) any {
	nodeListen(1, port)
	writeFile(ready, "ready")
	return srvLoop()
}

// Connects to node 1, ships a sample AST and payload in JitReq, awaits JitResp, and sends JitBye.
// !caps: (!actors !net)
func runClient(srvPort Port, cliPort Port) []any {
	nodeConnect(1, "127.0.0.1", srvPort)
	var remoteMain JitPid = makePid(1, 1)
	code := []any{
		[]any{
			alSym("def"),
			alSym("agent-task"),
			[]any{alSym("m")},
			[]any{
				alSym("list"),
				[]any{alSym("get"), alSym("m"), []any{alSym("quote"), alSym("kind")}},
				[]any{alSym("*"), []any{alSym("get"), alSym("m"), []any{alSym("quote"), alSym("n")}}, 2},
				[]any{alSym("len"), []any{alSym("get"), alSym("m"), []any{alSym("quote"), alSym("v")}}},
			},
		},
	}
	var m PayloadMap = map[any]any{
		alSym("kind"): alSym("shipped-ast"),
		alSym("n"): alBigInt("1000000000000000000000000000000"),
		alSym("v"): []any{10, 20, 30, 40},
	}
	_s := send(
		remoteMain,
		JitReq{ReplyPid: self(), ReplyPort: cliPort, Code: code, FnName: "agent-task", Payload: m},
	)
	ans := func() any {
		__xar_msg := alRecvTimeout(5000) // recv-match
		if __xar_msg == nil {
			panic("Remote JIT client timed out")
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if __xar_v, ok := __xar_m.(JitResp); ok {
				tag := __xar_v.Tag
				_ = tag
				worker := __xar_v.Worker
				_ = worker
				res := __xar_v.Ans
				_ = res
				return []any{tag, worker, res}
			}
			return nil
		}
	}()
	send(remoteMain, JitBye{})
	return ans
}

// Launches the separate JIT server process and reports its exit tuple to the parent.
// !caps: (!actors !exec)
func spawnSrv(parent ExecPid, comp string, srvLp string, port Port, ready string) any {
	return send(
		parent,
		sysExec(
			[]any{
				comp,
				"--jit-aln",
				srvLp,
				"--call",
				"run-server",
				"--args",
				formatSexp([]any{port, ready}),
			},
			"",
		),
	)
}

// Waits for the server's readiness marker, or reports early server exit or a bounded startup timeout.
// local
// !caps: (!actors !io !fs-ro !try)
func waitSrvReady(ready string, deadline int64) any {
	if (!(sysLstat(ready) == nil)) {
		return true
	} else if (sysTimeNs() >= deadline) {
		panic("remote JIT server did not become ready within 10 seconds")
	} else {
		__xar_msg := alRecvTimeout(20) // recv-match
		if __xar_msg == nil {
			return waitSrvReady(ready, deadline)
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				rc := alHead(__xar_m)
				_ = rc
				_out := alHead(alTail(__xar_m))
				_ = _out
				err := alHead(alTail(alTail(__xar_m)))
				_ = err
				return serverExitError(rc, err)
			}
			return nil
		}
	}
}

// Attempts to create a private 0700 temp directory (umask 077), returning nil on failure.
// local
// !caps: !exec
func tryMkPrivDir() *string {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/alien_tcp_srv.XXXXXXXX\"",
		},
		"",
	)
	rc := nth(0, ex)
	td := rstripNlLoop(nth(1, ex), alLen(nth(1, ex)))
	if ((rc == 0) && (alLen(td) > 0) && (alAt(td, 0) == 47)) {
		return td
	} else {
		panic("non-exhaustive")
	}
}

// Creates a private 0700 temp directory for staging the server script, narrowing (? str) or erroring.
// local
// !caps: !exec
func mkPrivDir() string {
	td := tryMkPrivDir()
	if (!(td == nil)) {
		return td
	} else {
		panic("failed to create private temp dir")
	}
}

// Draws a random port in 20000..31999 from the kernel CSPRNG, returning nil on command failure.
// local
// !caps: !exec
func tryRandomPort() *Port {
	r := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; echo $((20000 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 12000))",
		},
		"",
	)
	out := rstripNlLoop(nth(1, r), alLen(nth(1, r)))
	if ((nth(0, r) == 0) && (alLen(out) > 0)) {
		return alInt(out)
	} else {
		panic("non-exhaustive")
	}
}

// Random port in 20000..31999 from the kernel CSPRNG, narrowing (? Port) or erroring.
// local
// !caps: !exec
func randomPort() Port {
	p := tryRandomPort()
	if (!(p == nil)) {
		return p
	} else {
		panic("no random port")
	}
}

// Report the launched server's exit status and stderr instead of a backend-specific client error.
// local
func serverExitError(rc int64, err string) any {
	panic(alCat("Remote JIT server exited (rc=", alStr(rc), "): ", err))
}

// Invokes a client callback against server and client ports while tracking its static effect set.
// local
// !caps: (!actors !net)
func runClientFn(f func(Port, Port) []any, p1 Port, p2 Port) []any {
	return f(p1, p2)
}

// Runs the client only after the staged server has bound the listener, reporting early server exits cleanly.
// local
// !caps: (!actors !io !net !fs !exec !try)
func runDemo(compilerBin string, td string, p1 Port, p2 Port) []any {
	srvLp := alCat(td, "/srv.aln")
	ready := alCat(td, "/ready")
	_w := bytesWriteFile(readFile("examples/remote_jit_tcp.aln"), srvLp, 384)
	_l := nodeListen(2, p2)
	_bg := spawn(spawnSrv, []any{self(), compilerBin, srvLp, p1, ready})
	_wait := waitSrvReady(ready, (sysTimeNs() + 10000000000))
	attempt := xaTry(
		func() []any {
			return runClientFn(
				func(sp Port, cp Port) []any {
					return runClient(sp, cp)
				},
				p1,
				p2,
			)
		},
	)
	{
		__xar_msg := alRecvTimeout(2000) // recv-match
		if __xar_msg == nil {
			_ = nil
		} else {
			__xar_m := alAt(__xar_msg, 1)
			if (alIsPair(__xar_m) &&
				(alIsPair(alTail(__xar_m)) &&
					(alIsPair(alTail(alTail(__xar_m))) && (alTail(alTail(alTail(__xar_m))) == nil)))) {
				rc := alHead(__xar_m)
				_ = rc
				_out := alHead(alTail(__xar_m))
				_ = _out
				err := alHead(alTail(alTail(__xar_m)))
				_ = err
				if (rc == 0) {
					_ = nil
				} else {
					serverExitError(rc, err)
				}
			}
		}
	}
	if alEq(alAt(attempt, 0), alSym("ok")) {
		return alAt(attempt, 1)
	} else {
		panic(alAt(attempt, 1))
	}
}

// Orchestrates the two-process demo and removes its private staging directory on success or error.
// !caps: (!actors !io !net !fs !exec !try)
func demo(compilerBin string) []any {
	p1, p2 := parsePortPair(randomPort(), randomPort())
	td := mkPrivDir()
	res := xaTry(
		func() []any {
			return runDemo(compilerBin, td, p1, p2)
		},
	)
	cleanup := sysExec([]any{"/bin/rm", "-rf", "--", td}, "")
	if (!(alEq(alAt(res, 0), alSym("ok")))) {
		panic(alAt(res, 1))
	} else if (!(alHead(cleanup) == 0)) {
		panic(alCat("Could not remove remote JIT scratch directory: ", td))
	} else {
		return alAt(res, 1)
	}
}

