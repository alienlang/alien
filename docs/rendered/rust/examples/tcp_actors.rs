// [Alien pure view (rust) | 9 fns, 1 structs | 7 effectful]
// effects: sys-exec=1, spawn=1
// Alien `int` is an exact integer; this Rust view spells it i128 (AlienInt): int arithmetic is checked and
// panics past the i128 range, and an integer literal outside it is a compile error.
pub type AlienInt = i128;
pub fn al_int_add(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_add(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_sub(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_sub(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}
pub fn al_int_mul(a: impl Into<AlienInt>, b: impl Into<AlienInt>) -> AlienInt {
    a.into().checked_mul(b.into()).expect("Alien int overflow: exceeds the Rust view's i128 range")
}

fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored

/// Valid TCP port number (1..65535) used for local loopback actor node communication.
pub type Port = i64 /* refine p: (and (>= p 1) (<= p 65535)) */;

/// Closed singleton reply tag carried by verified TcpOk messages.
pub type TcpOkTag = Symbol /* 'tcp-actors-ok */;

/// Integer vector payload transmitted inside TCP actor request messages.
pub type PayloadVec = Vec<i64>;

/// Reply fields carry the doubled value as an exact `int`, which no 61-bit `i64` guard would admit.
pub type TcpReplyTuple = (Symbol, AlienInt, i64);

/// Demo result list of the TcpOk fields. `(or sym int)` closes the union only because `int` is exact at
/// every width: the same union over `i64` would reject the BigInt this exchange carries.
pub type TcpReplyList = Vec<AlienVal<(Symbol, AlienInt)>>;

/// Message protocol ADT exchanged between the TCP server and client actor nodes.
/// The n/doubled payloads are exact `int`: the wire carries arbitrary-precision integers that an
/// i64 guard, and therefore any closed union over i64, would reject.
#[derive(Debug, Clone, PartialEq)]
pub enum TcpMsg {
    TcpReq(AlienInt, PayloadVec),
    TcpOk(TcpOkTag, AlienInt, i64),
}

/// Handle to a peer actor node speaking the TcpMsg protocol, making every send statically checked.
pub type TcpPid = Pid<TcpMsg>;

/// sys-exec reply list: the child exit code followed by its captured stdout and stderr.
pub type ExecResult = Vec<AlienVal<(i64, String)>>;

/// Handle to the actor collecting the launched server's ExecResult.
pub type ExecPid = Pid<ExecResult>;

/// Pure 0-tag helpers
/// Builds the TcpOk reply carrying twice the received integer and the vector's element count.
// local
fn build_tcp_reply(n: AlienInt, vals: PayloadVec) -> TcpMsg {
    TcpMsg::TcpOk(sym("tcp-actors-ok"), al_int_mul(n, 2), vals.len())
}

/// Derives an adjacent (server-port, client-port) pair from a monotonic nanosecond timestamp.
// local
fn choose_ports(now: i64) -> (Port, Port) {
    let server_port = (22000 + al_mod(al_div(now, 1000), 10000));
    (server_port, (server_port + 1))
}

/// TCP / Actor shell functions
/// Listens as node 1, validates one TcpReq within 2 seconds, connects to node 2, and replies with TcpOk.
/// The shape test is inline rather than a typed helper: a peer can put any value on the wire (field guards
/// run at construction, not on receive), so a helper's `int` parameter guard would trap where this drops.
// !caps: (!actors !net)
pub fn run_server(server_port: Port, client_port: Port) -> bool {
    node_listen(1, server_port);
    let __xar_msg = recv_timeout(2000); // recv-match
    match __xar_msg {
        None => {
            panic!("{}", "Actor server timed out");
        }
        Some(__xar_m) => {
            match __xar_m {
                TcpMsg::TcpReq(n, vals) if (numberp(n) && (!f64p(n)) && vecp(vals)) => {
                    node_connect(2, "127.0.0.1", client_port);
                    let peer: TcpPid = make_pid(2, 1);
                    send(peer, build_tcp_reply(n, vals));
                    true
                }
                _ => {
                    panic!("{}", "Invalid actor request");
                }
            }
        }
    }
}

/// Connects to node 1, sends a BigInt + vector TcpReq, and returns the verified TcpOk fields as a tuple.
// !caps: (!actors !net)
pub fn run_client(server_port: Port) -> TcpReplyTuple {
    node_connect(1, "127.0.0.1", server_port);
    {
        let server: TcpPid = make_pid(1, 1);
        send(server, TcpMsg::TcpReq(1000000000000000000000000000000i128, vec![10, 20, 30, 40]));
    }
    let __xar_msg = recv_timeout(2000); // recv-match
    match __xar_msg {
        None => {
            panic!("{}", "Actor client timed out");
        }
        Some(__xar_m) => {
            match __xar_m {
                TcpMsg::TcpOk(tag, doubled, count) if al_eq(tag, sym("tcp-actors-ok")) => {
                    vec![tag, doubled, count]
                }
                _ => None
            }
        }
    }
}

/// Waits up to timeout-ms for the background server actor exit code, returning nil on timeout.
// local
// !caps: !actors
fn await_server_exit(timeout_ms: i64) -> Option<i64> {
    let __xar_msg = recv_timeout(timeout_ms); // recv-match
    match __xar_msg {
        None => {
            None
        }
        Some(__xar_m) => {
            if (is_pair(__xar_m) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                let rc = head(__xar_m);
                let _out = head(tail(__xar_m));
                let _err = head(tail(tail(__xar_m)));
                rc
            } else {
                None
            }
        }
    }
}

/// Invokes an effect-annotated client runner against server-port without requiring !dyn.
// local
// !caps: (!actors !net)
fn call_client(f: impl Fn(Port) -> TcpReplyTuple, server_port: Port) -> TcpReplyTuple {
    f(server_port)
}

/// Background actor that launches a server command and forwards its exit tuple.
// !caps: (!actors !exec)
pub fn spawn_server(parent: ExecPid, argv: Vec<String>, server_port: Port, client_port: Port) -> bool {
    send(
        parent,
        sys_exec(
            append(
                argv,
                vec![
                    "--call",
                    "run-server",
                    "--args",
                    concat("(", server_port.to_string(), " ", client_port.to_string(), ")")
                ]
            ),
            ""
        )
    );
    true
}

/// Runs the loopback exchange with either a compiled server or an evaluator command prefix.
// !caps: (!io !net !exec !actors)
pub fn demo_with_server(argv: Vec<String>) -> TcpReplyList {
    let (server_port, client_port): (Port, Port) = choose_ports(sys_time_ns());
    let _ = node_listen(2, client_port);
    let parent: ExecPid = self_();
    let _worker = spawn(spawn_server, vec![parent, argv, server_port, client_port]);
    let early_rc = await_server_exit(200);
    if (!early_rc.is_none()) {
        panic!("{}", concat("Actor server exited early with code ", early_rc.to_string()));
    } else {
        let reply = call_client((|p: Port| -> TcpReplyTuple {
            run_client(p)
        }), server_port);
        let server_rc = await_server_exit(2000);
        if (al_eq(al_at(reply, 0), sym("tcp-actors-ok")) && (!server_rc.is_none()) && (server_rc == 0)) {
            vec![al_at(reply, 0), al_at(reply, 1), al_at(reply, 2)]
        } else {
            panic!("{}", "Actor exchange did not complete");
        }
    }
}

/// Re-executes the current native program as the server, preserving the default demo entry point.
// !caps: (!io !net !exec !actors)
pub fn demo() -> TcpReplyList {
    demo_with_server(vec![al_list_head_or(sys_argv(), "")])
}

