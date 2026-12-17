// [Alien pure view (rust) | 10 fns, 1 structs | 8 effectful]
// effects: spawn=3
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

/// Integer identifier assigned to each spawned Fibonacci worker actor.
pub type WorkerId = i64;

/// Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors.
pub type EchoTuple = (i64, i64, String, Vec<f32>, Vec<u8>);

/// Summary tuple carrying worker count, worker total, and combined total with future result.
pub type WorkerSummary = (i64, i64, i64);

/// Summary tuple carrying echoed byte count, pointer-identity flags, and SIMD vector sums.
pub type ZeroCopySummary = (i64, bool, bool, i64, i64);

/// Top-level result tuple returned by demo combining worker and zero-copy summaries.
pub type ActorDemoResult = (Symbol, WorkerSummary, ZeroCopySummary);

/// Message protocol ADT exchanged between the demo parent and worker/echo actors.
#[derive(Debug, Clone, PartialEq)]
pub enum ActorMsg {
    WorkResult(WorkerId, i64),
    BinBatch(String, Vec<f32>, Vec<u8>),
    EchoReply(i64, i64, String, Vec<f32>, Vec<u8>),
}

/// Parent mailbox protocol: ActorMsg replies plus the raw binary the demo self-sends to promote SHARED_BIN.
pub type ParentMsg = AlienVal<(ActorMsg, String)>;

/// Handle to the demo parent actor, which accepts ParentMsg.
pub type ParentPid = Pid<ParentMsg>;

/// Handle to a spawned worker or echo actor, which accepts the ActorMsg protocol.
pub type WorkerPid = Pid<ActorMsg>;

/// Ordered list of spawned worker actor PIDs.
pub type WorkerPids = Vec<WorkerPid>;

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
/// Launches a typed (future i64) computing fib(n) concurrently alongside actor workers.
// local
// !caps: !actors
fn spawn_fib_future(n: i64) -> Future<i64> {
    future(fib(n, 0, 1))
}

/// Forces a nullable future via flow-sensitive futurep narrowing, returning 0 when absent.
// local
// !caps: !actors
fn await_opt_future(f: Option<Future<i64>>) -> i64 {
    if al_truthy(&(futurep(f))) {
        force(f)
    } else {
        0
    }
}

/// Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent.
// local
// !caps: !actors
fn worker(parent: ParentPid, id: WorkerId, n: i64) -> Symbol {
    send(parent, ActorMsg::WorkResult(id, fib(n, 0, 1)));
    sym("sent")
}

/// Spawns one Fibonacci worker actor per worker id and returns their collected pids.
// local
// !caps: !actors
fn spawn_fib_workers(parent: ParentPid, ids: Vec<WorkerId>, n: i64, acc: WorkerPids) -> WorkerPids {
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
fn echo_bin(parent: ParentPid) -> Symbol {
    let __xar_msg = recv_timeout(5000); // recv-match
    match __xar_msg {
        None => {
            panic!("{}", "Timed out waiting for BinBatch");
        }
        Some(__xar_m) => {
            match __xar_m {
                ActorMsg::BinBatch(b, fv, uv) => {
                    send(parent, ActorMsg::EchoReply(b.len(), al_at(b, 0), b, fv, uv));
                    sym("echoed")
                }
            }
        }
    }
}

/// Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields into a typed EchoTuple.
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

/// Runs 4 parallel Fibonacci workers plus a typed (future i64) and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD check.
// !caps: !actors
pub fn demo() -> ActorDemoResult {
    let me: ParentPid = self_();
    let fut_fib: Future<i64> = spawn_fib_future(30);
    let _workers = spawn_fib_workers(me, vec![1, 2, 3, 4], 30, None);
    let total = collect_results(4, 0);
    let fut_val = await_opt_future(fut_fib);
    let combine = (|a: i64, b: i64| -> i64 {
        (a + b)
    });
    let grand_total = combine(total, fut_val);
    let big = dbl_str("ALIEN001", 17);
    let _p_2 = send(me, big);
    let sb = recv();
    let fv = (vec![f64(1), f64(2), f64(3), f64(4)]).clone();
    let uv = (vec![65, 76, 73, 69, 78]).clone();
    let w1: WorkerPid = spawn(echo_bin, vec![me]);
    let w2: WorkerPid = spawn(echo_bin, vec![me]);
    send(w1, ActorMsg::BinBatch(sb, fv, uv));
    send(w2, ActorMsg::BinBatch(sb, fv, uv));
    let r1 = recv_echo();
    let r2 = recv_echo();
    let b1 = al_at(r1, 2);
    let b2 = al_at(r2, 2);
    let fv1 = al_at(r1, 3);
    let uv1 = al_at(r1, 4);
    vec![
        sym("actors-ok"),
        vec![4, total, grand_total],
        vec![
            al_at(r1, 0),
            al_eq(sb, b1),
            al_eq(b1, b2),
            f64_to_int(fv1.iter().copied().sum::<f32>()),
            uv1.iter().map(|&x| x as i64).sum::<i64>()
        ]
    ]
}

