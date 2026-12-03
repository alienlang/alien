// [Alien pure view (rust) | 8 fns, 1 structs | 6 effectful]
// effects: spawn=3
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default

/// Integer identifier assigned to each spawned Fibonacci worker actor.
pub type WorkerId = i64;

/// Ordered list of spawned worker actor PIDs.
pub type WorkerPids = Vec<Pid>;

/// Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors.
pub type EchoTuple = Vec<Val>;

/// Message protocol ADT exchanged between the demo parent and worker/echo actors.
#[derive(Debug, Clone, PartialEq)]
pub enum ActorMsg {
    WorkResult(WorkerId, i64),
    BinBatch(String, Vec<f32>, Vec<u8>),
    EchoReply(i64, i64, String, Vec<f32>, Vec<u8>),
}

/// Pure 0-tag compute helpers
/// Tail-recursive Fibonacci accumulator run concurrently across OS-thread worker actors.
// local
fn fib(n: i64, a: i64, b: i64) -> i64 {
    if (n <= 0) {
        a
    } else {
        fib((n - 1), b, (a + b))
    }
}

/// Repeatedly self-concatenates a string k times to construct the 1 MiB zero-copy binary payload.
// local
fn dbl_str(s: String, k: i64) -> String {
    if (k <= 0) {
        s
    } else {
        dbl_str(concat(s, s), (k - 1))
    }
}

/// Actor shell functions (!actors)
/// Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent.
// local
// !caps: !actors
fn worker(parent: Pid, id: WorkerId, n: i64) -> Val {
    send(parent, ActorMsg::WorkResult(id, fib(n, 0, 1)))
}

/// Spawns one Fibonacci worker actor per worker id and returns their collected pids.
// local
// !caps: !actors
fn spawn_fib_workers(parent: Pid, ids: Vec<WorkerId>, n: i64, acc: WorkerPids) -> WorkerPids {
    if ids.is_none() {
        reverse(acc)
    } else {
        spawn_fib_workers(parent, tail(ids), n, cons(spawn(worker, vec![parent, head(ids), n]), acc))
    }
}

/// Selectively receives k positive-id WorkResult messages into a sum, erroring on a 5-second timeout.
// local
// !caps: !actors
fn collect_results(k: i64, acc: i64) -> i64 {
    if (k <= 0) {
        acc
    } else {
        let __xar_msg = recv_timeout(5000); // recv-match
        match __xar_msg {
            None => {
                panic!("{}", "Timed out waiting for actor worker result");
            }
            Some(__xar_m) => {
                match __xar_m {
                    ActorMsg::WorkResult(id, val) if (id > 0) => {
                        collect_results((k - 1), (acc + val))
                    }
                    _ => None
                }
            }
        }
    }
}

/// Receives a BinBatch and echoes its byte length, first byte, and handles back without copying buffers.
// local
// !caps: !actors
fn echo_bin(parent: Pid) -> Val {
    let __xar_msg = recv_timeout(5000); // recv-match
    match __xar_msg {
        None => {
            panic!("{}", "Timed out waiting for BinBatch");
        }
        Some(__xar_m) => {
            match __xar_m {
                ActorMsg::BinBatch(b, fv, uv) => {
                    send(parent, ActorMsg::EchoReply(b.len(), al_at(b, 0), b, fv, uv))
                }
            }
        }
    }
}

/// Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields for identity and sum checks.
// local
// !caps: !actors
fn recv_echo() -> EchoTuple {
    let __xar_msg = recv_timeout(5000); // recv-match
    match __xar_msg {
        None => {
            panic!("{}", "Timed out waiting for EchoReply");
        }
        Some(__xar_m) => {
            match __xar_m {
                ActorMsg::EchoReply(nb, b0, buf, fv, uv) if (nb > 0) => {
                    vec![nb, b0, buf, fv, uv]
                }
                _ => None
            }
        }
    }
}

/// Runs 4 parallel Fibonacci workers and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD fan-out check.
// !caps: !actors
pub fn demo() -> Val {
    let me = self_();
    let _workers = spawn_fib_workers(me, vec![1, 2, 3, 4], 30, None);
    let total = collect_results(4, 0);
    let big = dbl_str("ALIEN001", 17);
    let _p = send(me, big);
    let sb = recv();
    let fv = (vec![f64(1), f64(2), f64(3), f64(4)]).clone();
    let uv = (vec![65, 76, 73, 69, 78]).clone();
    let w1 = spawn(echo_bin, vec![me]);
    let w2 = spawn(echo_bin, vec![me]);
    send(w1, ActorMsg::BinBatch(sb, fv, uv));
    send(w2, ActorMsg::BinBatch(sb, fv, uv));
    let r1 = recv_echo();
    let r2 = recv_echo();
    let b1 = nth(2, r1);
    let b2 = nth(2, r2);
    let fv1 = nth(3, r1);
    let uv1 = nth(4, r1);
    vec![
        sym("actors-ok"),
        vec![sym("workers"), 4, sym("fib30x4"), total],
        vec![
            sym("zerocopy-bytes"),
            nth(0, r1),
            sym("ptr-eq-1"),
            al_eq(sb, b1),
            sym("ptr-eq-2"),
            al_eq(b1, b2),
            sym("f32-sum"),
            f64_to_int(fv1.iter().sum()),
            sym("u8-sum"),
            uv1.iter().sum()
        ]
    ]
}

