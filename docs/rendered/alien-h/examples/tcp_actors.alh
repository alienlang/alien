//! examples/tcp_actors.aln -- Two local processes exchange typed ADT messages over authenticated TCP.
//! Showcases: typed actor handles (pid M) with statically checked sends, refined (type Port ...) alias,
//! closed singleton symbol tag on TcpOk, the closed union (or i64 str) for sys-exec result lists,
//! (values Port Port) + typed bind, (? i64) nullable narrowing, heterogeneous (tuple ...), typed lambda,
//! and effect-annotated (fn ... (!actors !net)) callbacks.
//! Run: build/alien --file examples/tcp_actors.aln --out-elf build/ex_tcp_actors
//!      ALIEN_NODE_COOKIE="$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')" build/ex_tcp_actors --call demo
//! Both evaluator endpoints inherit the same fresh cookie when launched this way:
//!      ALIEN_NODE_COOKIE="$(head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \n')" \
//!        build/alien-eval --eval-file examples/tcp_actors.aln --call demo-with-server \
//!        --args '(("build/alien-eval" "--eval-file" "examples/tcp_actors.aln"))'
//! The wire payload uses arbitrary-precision integers beyond i64, carried by the exact `int` type.

/// Valid TCP port number (1..65535) used for local loopback actor node communication.
type port = (i64 as p where p >= 1 && p <= 65535);

/// Closed singleton reply tag carried by verified TcpOk messages.
type tcpoktag = '`tcp-actors-ok`;

/// Integer vector payload transmitted inside TCP actor request messages.
type payloadvec = vec<i64>;

/// Reply fields carry the doubled value as an exact `int`, which no 61-bit `i64` guard would admit.
type tcpreplytuple = (sym, int, i64);

/// Demo result list of the TcpOk fields. `(or sym int)` closes the union only because `int` is exact at
/// every width: the same union over `i64` would reject the BigInt this exchange carries.
type tcpreplylist = list<sym | int>;

/// Message protocol ADT exchanged between the TCP server and client actor nodes.
/// The n/doubled payloads are exact `int`: the wire carries arbitrary-precision integers that an
/// i64 guard, and therefore any closed union over i64, would reject.
enum tcpmsg { tcpreq(n: int, `values`: payloadvec), tcpok(tag: tcpoktag, doubled: int, count: i64) }

/// Handle to a peer actor node speaking the TcpMsg protocol, making every send statically checked.
type tcppid = pid<tcpmsg>;

/// sys-exec reply list: the child exit code followed by its captured stdout and stderr.
type execresult = list<i64 | str>;

/// Handle to the actor collecting the launched server's ExecResult.
type execpid = pid<execresult>;

/// Pure 0-tag helpers
/// Builds the TcpOk reply carrying twice the received integer and the vector's element count.
fn `build-tcp-reply`(n: int, vals: payloadvec) -> tcpmsg { tcpok('`tcp-actors-ok`, n * 2, len(vals)) }

/// Derives an adjacent (server-port, client-port) pair from a monotonic nanosecond timestamp.
fn `choose-ports`(now: i64) -> values(port, port) {
  let_par { `server-port` = 22000 + now / 1000 % 10000 } { `values`(`server-port`, `server-port` + 1) }
}

/// TCP / Actor shell functions
/// Listens as node 1, validates one TcpReq within 2 seconds, connects to node 2, and replies with TcpOk.
/// The shape test is inline rather than a typed helper: a peer can put any value on the wire (field guards
/// run at construction, not on receive), so a helper's `int` parameter guard would trap where this drops.
sexp("(def run-server ((server-port Port) (client-port Port)) -> bool (!actors !net)\n  (node-listen 1 server-port)\n  (recv-match\n    ((TcpReq n vals) :when (and (numberp n) (not (f64p n)) (vecp vals))\n     (node-connect 2 \"127.0.0.1\" client-port)\n     (let (((peer TcpPid) (make-pid 2 1)))\n       (send peer (build-tcp-reply n vals))\n       t))\n    (_ (error \"Invalid actor request\"))\n    ((:after 2000) (error \"Actor server timed out\"))))")

/// Connects to node 1, sends a BigInt + vector TcpReq, and returns the verified TcpOk fields as a tuple.
sexp("(def run-client ((server-port Port)) -> TcpReplyTuple (!actors !net)\n  (node-connect 1 \"127.0.0.1\" server-port)\n  (let (((server TcpPid) (make-pid 1 1)))\n    (send server\n      (TcpReq 1000000000000000000000000000000 #(10 20 30 40))))\n  (recv-match\n    ((TcpOk tag doubled count) :when (eq tag 'tcp-actors-ok)\n     (vec tag doubled count))\n    ((:after 2000)\n     (error \"Actor client timed out\"))))")

/// Waits up to timeout-ms for the background server actor exit code, returning nil on timeout.
sexp("(def- await-server-exit ((timeout-ms i64)) -> (? i64) !actors\n  (recv-match\n    ((list rc _out _err) rc)\n    ((:after timeout-ms) nil)))")

/// Invokes an effect-annotated client runner against server-port without requiring !dyn.
fn `call-client`(f: fn(port) (!actors !net) -> tcpreplytuple, `server-port`: port) -> tcpreplytuple (!actors !net) { f(`server-port`) }

/// Background actor that launches a server command and forwards its exit tuple.
pub fn `spawn-server`(parent: execpid, argv: list<str>, `server-port`: port, `client-port`: port) -> bool (!actors !exec) {
  send(parent, `sys-exec`(append(argv, list("--call", "run-server", "--args", cat("(", str(`server-port`), " ", str(`client-port`), ")"))), ""));
  t
}

/// Runs the loopback exchange with either a compiled server or an evaluator command prefix.
pub fn `demo-with-server`(argv: list<str>) -> tcpreplylist (!io !net !exec !actors) {
  let (`server-port`: port, `client-port`: port) = `choose-ports`(`sys-time-ns`());
  {
    let _ = `node-listen`(2, `client-port`);
    let parent: execpid = self();
    let _worker = spawn(`spawn-server`, list(parent, argv, `server-port`, `client-port`));
    let `early-rc` = `await-server-exit`(200);
    if !null(`early-rc`) {
      error(cat("Actor server exited early with code ", str(`early-rc`)))
    } else {
      let reply = `call-client`(|p: port| -> tcpreplytuple { `run-client`(p) }, `server-port`);
      let `server-rc` = `await-server-exit`(2000);
      if and(eq(reply[0], '`tcp-actors-ok`), !null(`server-rc`), `=`(`server-rc`, 0)) { list(reply[0], reply[1], reply[2]) } else { error("Actor exchange did not complete") }
    }
  }
}

/// Re-executes the current native program as the server, preserving the default demo entry point.
pub fn demo() -> tcpreplylist (!io !net !exec !actors) { `demo-with-server`(list(`list-head-or`(`sys-argv`(), ""))) }
