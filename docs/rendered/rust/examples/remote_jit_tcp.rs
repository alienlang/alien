// [Alien pure view (rust) | 19 fns, 1 structs | 12 effectful]
// effects: sys-exec=4, xa-jit-call=1, spawn=1
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// TCP port number used for local loopback actor node communication.
pub type Port = i64;

/// Iterative AST-validator worklist item pairing a subexpression with its nesting depth.
pub type AstWorkItem = (Val, i64);

/// Explicit stack of pending `AstWorkItem` nodes for bounded AST validation.
pub type AstWorkStack = Vec<AstWorkItem>;

/// Symbol-keyed map holding untrusted remote request arguments.
pub type PayloadMap = HashMap<Symbol, Val>;

/// Message protocol ADT exchanged between remote JIT TCP client and sandboxed server nodes.
/// The code/payload/ans fields stay gradual any: they carry untrusted remote ASTs and sandbox results that
/// no type describes, so this file is deliberately not `--strict-types` clean. The arbitrary-precision
/// integers it also carries would now fit the exact `int` type, but the AST and result fields would not.
#[derive(Debug, Clone, PartialEq)]
pub enum JitMsg {
    JitReq(JitPid, Port, Vec<Val>, String, PayloadMap),
    JitResp(Symbol, JitPid, Val),
    JitBye,
}

/// Handle to a node speaking the JitMsg protocol, making every request and reply send statically checked.
pub type JitPid = Pid<JitMsg>;

/// sys-exec reply list: the server exit code followed by its captured stdout and stderr.
pub type ExecResult = Vec<AlienVal<(i64, String)>>;

/// Handle to the actor collecting the launched server's ExecResult.
pub type ExecPid = Pid<ExecResult>;

/// Pure 0-tag helpers
/// Pushes vector elements paired with depth d as (tuple any i64) onto the traversal stack for ast-bounded-loop.
// local
fn ast_push_vec(v: Vec<Val>, i: i64, n: i64, d: i64, stk: AstWorkStack) -> AstWorkStack {
    if (i >= n) {
        stk
    } else {
        ast_push_vec(v, al_wrap((i + 1)), n, d, cons(vec![al_at(v, i), d], stk))
    }
}

/// Iterative worklist validator rejecting remote ASTs exceeding node budget, nesting depth, or 64 KiB strings.
// local
fn ast_bounded_loop(stk: AstWorkStack, rem: i64, max_depth: i64) -> bool {
    if (rem < 0) {
        None
    } else if stk.is_none() {
        true
    } else {
        let item = head(stk);
        let rest = tail(stk);
        let node = al_at(item, 0);
        let d = al_at(item, 1);
        if (d > max_depth) {
            None
        } else if pairp(node) {
            ast_bounded_loop(cons(vec![head(node), al_wrap((d + 1))], cons(vec![tail(node), d], rest)), al_wrap((rem - 1)), max_depth)
        } else if vecp(node) {
            let n = node.len();
            if (n > rem) {
                None
            } else {
                ast_bounded_loop(ast_push_vec(node, 0, n, al_wrap((d + 1)), rest), al_wrap((rem - 1)), max_depth)
            }
        } else if stringp(node) {
            if (node.len() > 65536) {
                None
            } else {
                ast_bounded_loop(rest, al_wrap((rem - 1)), max_depth)
            }
        } else {
            ast_bounded_loop(rest, al_wrap((rem - 1)), max_depth)
        }
    }
}

/// Checks that an untrusted remote AST obeys strict node-count, depth, and string-length bounds.
// local
fn ast_bounded_p(form: Val, max_nodes: i64, max_depth: i64) -> bool {
    ast_bounded_loop(vec![vec![form, 0]], max_nodes, max_depth)
}

/// Validates incoming JitReq fields (unprivileged reply port, bounded AST, and entry name <= 128 bytes)
/// so malformed requests are dropped before reaching the JIT sandbox. Parameters stay gradual on purpose:
/// a peer can put any value on the wire (field guards run at construction, not on receive), so an annotation
/// here would trap where this returns nil. `fixnump` proves the 61-bit range before the `fx` port comparisons.
// local
fn valid_req_fields_p(reply_pid: Val, reply_port: Val, code: Val, fn_name: Val) -> bool {
    if al_truthy(&(pidp(reply_pid))) {
        if al_truthy(&(fixnump(reply_port))) {
            if (reply_port >= 1024) {
                if (reply_port <= 65535) {
                    if pairp(code) {
                        if al_truthy(&(ast_bounded_p(code, 4096, 64))) {
                            (stringp(fn_name) && ((fn_name.len() > 0) && (fn_name.len() <= 128)))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Strips trailing CR/LF characters from sys-exec stdout strings such as mktemp paths and ports.
// local
fn rstrip_nl_loop(s: String, end: i64) -> String {
    if (end <= 0) {
        ""
    } else {
        let cc = al_at(s, al_wrap((end - 1)));
        if ((cc == 10) || (cc == 13)) {
            rstrip_nl_loop(s, al_wrap((end - 1)))
        } else {
            (&s[0..end] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        }
    }
}

/// Returns a distinct (server-port, client-port) pair as multiple return values in 20000..31999.
// local
fn parse_port_pair(p1: Port, p2_raw: Port) -> (Port, Port) {
    (p1, (if (p2_raw == p1) { (if (p1 < 31999) { al_wrap((p1 + 1)) } else { 20000 }) } else { p2_raw }))
}

/// Server & Client shell functions with explicit minimal effect tags
/// Receives validated JitReq messages, executes their AST inside a zero-cap sandbox (1 MiB / 100k steps),
/// and replies with JitResp until JitBye or a 5-second idle timeout.
// !caps: (!actors !net !jit !try)
pub fn srv_loop() -> Val {
    let __xar_msg = recv_timeout(5000); // recv-match
    match __xar_msg {
        None => {
            sym("timeout")
        }
        Some(__xar_m) => {
            match __xar_m {
                JitMsg::JitBye => {
                    sym("bye")
                }
                JitMsg::JitReq(reply_pid, reply_port, code, fn_name, payload) if al_truthy(&(valid_req_fields_p(reply_pid, reply_port, code, fn_name))) => {
                    let sb_res = xa_jit_sandbox(code, fn_name, vec![payload], "none", 1048576, 100000);
                    let jit_ans = if (vecp(sb_res) && al_eq(al_at(sb_res, 0), sym("ok"))) {
                        al_at(sb_res, 1)
                    } else {
                        vec![sym("sandbox-err"), sb_res]
                    };
                    xa_try(
                        (|| {
                            node_connect(2, "127.0.0.1", reply_port);
                            send(reply_pid, JitMsg::JitResp(sym("remote-jit-ok"), self_(), jit_ans))
                        })
                    );
                    srv_loop()
                }
                _ => {
                    srv_loop()
                }
            }
        }
    }
}

/// Starts the authenticated server, then publishes readiness before entering the sandboxed JIT loop.
// !caps: (!actors !net !jit !try !fs)
pub fn run_server(port: Port, ready: String) -> Val {
    node_listen(1, port);
    write_file(ready, "ready");
    srv_loop()
}

/// Connects to node 1, ships a sample AST and payload in JitReq, awaits JitResp, and sends JitBye.
// !caps: (!actors !net)
pub fn run_client(srv_port: Port, cli_port: Port) -> Vec<Val> {
    node_connect(1, "127.0.0.1", srv_port);
    let remote_main: JitPid = make_pid(1, 1);
    let code = vec![
        vec![
            sym("def"),
            sym("agent-task"),
            vec![sym("m")],
            vec![
                sym("list"),
                vec![sym("get"), sym("m"), vec![sym("quote"), sym("kind")]],
                vec![sym("*"), vec![sym("get"), sym("m"), vec![sym("quote"), sym("n")]], 2],
                vec![sym("len"), vec![sym("get"), sym("m"), vec![sym("quote"), sym("v")]]]
            ]
        ]
    ];
    let m: PayloadMap = HashMap::from([
        (sym("kind"), sym("shipped-ast")),
        (sym("n"), 1000000000000000000000000000000i128),
        (sym("v"), vec![10, 20, 30, 40])
    ]);
    let _s = send(remote_main, JitMsg::JitReq(self_(), cli_port, code, "agent-task", m));
    let ans = {
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                panic!("{}", "Remote JIT client timed out");
            }
            Some(__xar_m) => {
                match __xar_m {
                    JitMsg::JitResp(tag, worker, res) => {
                        vec![tag, worker, res]
                    }
                }
            }
        }
    };
    send(remote_main, JitMsg::JitBye);
    ans
}

/// Launches the separate JIT server process and reports its exit tuple to the parent.
// !caps: (!actors !exec)
pub fn spawn_srv(parent: ExecPid, comp: String, srv_lp: String, port: Port, ready: String) -> Val {
    send(
        parent,
        sys_exec(
            vec![comp, "--jit-aln", srv_lp, "--call", "run-server", "--args", format_sexp(vec![port, ready])],
            ""
        )
    )
}

/// Waits for the server's readiness marker, or reports early server exit or a bounded startup timeout.
// local
// !caps: (!actors !io !fs-ro !try)
fn wait_srv_ready(ready: String, deadline: i64) -> Val {
    if (!sys_lstat(ready).is_none()) {
        true
    } else if (sys_time_ns() >= deadline) {
        panic!("{}", "remote JIT server did not become ready within 10 seconds");
    } else {
        let __xar_msg = recv_timeout(20); // recv-match
        match __xar_msg {
            None => {
                wait_srv_ready(ready, deadline)
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                    let rc = head(__xar_m);
                    let _out = head(tail(__xar_m));
                    let err = head(tail(tail(__xar_m)));
                    server_exit_error(rc, err)
                } else {
                    None
                }
            }
        }
    }
}

/// Attempts to create a private 0700 temp directory (umask 077), returning nil on failure.
// local
// !caps: !exec
fn try_mk_priv_dir() -> Option<String> {
    let ex = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/alien_tcp_srv.XXXXXXXX\""
        ],
        ""
    );
    let rc = nth(0, ex);
    let td = rstrip_nl_loop(nth(1, ex), (nth(1, ex)).len());
    if ((rc == 0) && (td.len() > 0) && (al_at(td, 0) == 47)) {
        td
    } else {
        None
    }
}

/// Creates a private 0700 temp directory for staging the server script, narrowing (? str) or erroring.
// local
// !caps: !exec
fn mk_priv_dir() -> String {
    let td = try_mk_priv_dir();
    if (!td.is_none()) {
        td
    } else {
        panic!("{}", "failed to create private temp dir");
    }
}

/// Draws a random port in 20000..31999 from the kernel CSPRNG, returning nil on command failure.
// local
// !caps: !exec
fn try_random_port() -> Option<Port> {
    let r = sys_exec(
        vec![
            "/bin/sh",
            "-c",
            "PATH=/usr/bin:/bin; echo $((20000 + $(od -An -N2 -tu2 /dev/urandom | tr -d ' ') % 12000))"
        ],
        ""
    );
    let out = rstrip_nl_loop(nth(1, r), (nth(1, r)).len());
    if ((nth(0, r) == 0) && (out.len() > 0)) {
        (out as i64)
    } else {
        None
    }
}

/// Random port in 20000..31999 from the kernel CSPRNG, narrowing (? Port) or erroring.
// local
// !caps: !exec
fn random_port() -> Port {
    let p = try_random_port();
    if (!p.is_none()) {
        p
    } else {
        panic!("{}", "no random port");
    }
}

/// Report the launched server's exit status and stderr instead of a backend-specific client error.
// local
fn server_exit_error(rc: i64, err: String) -> Val {
    panic!("{}", concat("Remote JIT server exited (rc=", rc.to_string(), "): ", err));
}

/// Invokes a client callback against server and client ports while tracking its static effect set.
// local
// !caps: (!actors !net)
fn run_client_fn(f: impl Fn(Port, Port) -> Vec<Val>, p1: Port, p2: Port) -> Vec<Val> {
    f(p1, p2)
}

/// Runs the client only after the staged server has bound the listener, reporting early server exits cleanly.
// local
// !caps: (!actors !io !net !fs !exec !try)
fn run_demo(compiler_bin: String, td: String, p1: Port, p2: Port) -> Vec<Val> {
    let srv_lp = concat(td, "/srv.aln");
    let ready = concat(td, "/ready");
    let _w = bytes_write_file(read_file("examples/remote_jit_tcp.aln"), srv_lp, 384);
    let _l = node_listen(2, p2);
    let _bg = spawn(spawn_srv, vec![self_(), compiler_bin, srv_lp, p1, ready]);
    let _wait = wait_srv_ready(ready, (sys_time_ns() + 10000000000));
    let attempt = xa_try(
        (|| -> Vec<Val> {
            run_client_fn((|sp: Port, cp: Port| -> Vec<Val> {
                run_client(sp, cp)
            }), p1, p2)
        })
    );
    {
        let __xar_msg = recv_timeout(2000); // recv-match
        match __xar_msg {
            None => {
                None;
            }
            Some(__xar_m) => {
                if (is_pair(__xar_m) && (is_pair(tail(__xar_m)) && (is_pair(tail(tail(__xar_m))) && tail(tail(tail(__xar_m))).is_none()))) {
                    let rc = head(__xar_m);
                    let _out = head(tail(__xar_m));
                    let err = head(tail(tail(__xar_m)));
                    if (rc == 0) {
                        None;
                    } else {
                        server_exit_error(rc, err);
                    }
                }
            }
        }
    }
    if al_eq(al_at(attempt, 0), sym("ok")) {
        al_at(attempt, 1)
    } else {
        panic!("{}", al_at(attempt, 1));
    }
}

/// Orchestrates the two-process demo and removes its private staging directory on success or error.
// !caps: (!actors !io !net !fs !exec !try)
pub fn demo(compiler_bin: String) -> Vec<Val> {
    let (p1, p2): (Port, Port) = parse_port_pair(random_port(), random_port());
    let td = mk_priv_dir();
    let res = xa_try(
        (|| -> Vec<Val> {
            run_demo(compiler_bin, td, p1, p2)
        })
    );
    let cleanup = sys_exec(vec!["/bin/rm", "-rf", "--", td], "");
    if (!(al_eq(al_at(res, 0), sym("ok")))) {
        panic!("{}", al_at(res, 1));
    } else if (!(head(cleanup) == 0)) {
        panic!("{}", concat("Could not remove remote JIT scratch directory: ", td));
    } else {
        al_at(res, 1)
    }
}

