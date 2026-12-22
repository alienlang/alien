//! examples/multicore_actors.aln -- Erlang-style multicore actors + (future T) + selective recv-match + 1 MiB zero-copy + SIMD vecs
//! Showcases: typed actor handles (pid M) with statically checked sends, a closed union (or ActorMsg str)
//! parent protocol, explicit (future T) return/binding types, (? (future T)) with futurep narrowing,
//! heterogeneous (tuple ...) replies, typed lambda, --strict-types, and zero-copy SHARED_BIN fan-out.
//! Run: build/alien --strict-types --file examples/multicore_actors.aln --run demo

/// Integer identifier assigned to each spawned Fibonacci worker actor.
type workerid = i64;

/// Summary tuple carrying echoed byte count, sample byte, string, and SIMD vectors.
type echotuple = (i64, i64, str, `f32-vec`, `u8-vec`);

/// Summary tuple carrying worker count, worker total, and combined total with future result.
type workersummary = (i64, i64, i64);

/// Summary tuple carrying echoed byte count, pointer-identity flags, and SIMD vector sums.
type zerocopysummary = (i64, bool, bool, i64, i64);

/// Top-level result tuple returned by demo combining worker and zero-copy summaries.
type actordemoresult = (sym, workersummary, zerocopysummary);

/// Message protocol ADT exchanged between the demo parent and worker/echo actors.
enum actormsg { workresult(id: workerid, val: i64), binbatch(buf: str, f32s: `f32-vec`, u8s: `u8-vec`), echoreply(nbytes: i64, b0: i64, buf: str, f32s: `f32-vec`, u8s: `u8-vec`) }

/// Parent mailbox protocol: ActorMsg replies plus the raw binary the demo self-sends to promote SHARED_BIN.
type parentmsg = actormsg | str;

/// Handle to the demo parent actor, which accepts ParentMsg.
type parentpid = pid<parentmsg>;

/// Handle to a spawned worker or echo actor, which accepts the ActorMsg protocol.
type workerpid = pid<actormsg>;

/// Ordered list of spawned worker actor PIDs.
type workerpids = list<workerpid>;

/// Pure 0-tag compute helpers
/// Tail-recursive Fibonacci accumulator run concurrently across OS-thread worker actors.
fn fib(n: i64, a: i64, b: i64) -> i64 { if n <= 0 { a } else { fib(n - 1, b, a + b) } }

/// Repeatedly self-concatenates a string k times to construct the 1 MiB zero-copy binary payload.
fn `dbl-str`(s: str, k: i64) -> str { if k <= 0 { s } else { `dbl-str`(cat(s, s), k - 1) } }

/// Actor shell functions (!actors)
/// Launches a typed (future i64) computing fib(n) concurrently alongside actor workers.
fn `spawn-fib-future`(n: i64) -> future<i64> !actors { future(fib(n, 0, 1)) }

/// Forces a nullable future via flow-sensitive futurep narrowing, returning 0 when absent.
fn `await-opt-future`(f: ?future<i64>) -> i64 !actors { if futurep(f) { force(f) } else { 0 } }

/// Actor entry point that computes fib(n) on its own thread and sends WorkResult to parent.
fn worker(parent: parentpid, id: workerid, n: i64) -> sym !actors {
  do {
    send(parent, workresult(id, fib(n, 0, 1)));
    'sent
  }
}

/// Spawns one Fibonacci worker actor per worker id and returns their collected pids.
fn `spawn-fib-workers`(parent: parentpid, ids: list<workerid>, n: i64, acc: workerpids) -> workerpids !actors {
  if null(ids) { reverse(acc) } else {
    `spawn-fib-workers`(parent, cdr(ids), n, cons(spawn(worker, list(parent, car(ids), n)), acc))
  }
}

/// Selectively receives k positive-id WorkResult messages into a sum, erroring on a 5-second timeout.
sexp("(def- collect-results ((k i64) (acc i64)) -> i64 !actors\n  (if (<= k 0)\n    acc\n    (recv-match\n      ((WorkResult id val) :when (> id 0)\n       (collect-results (- k 1) (+ acc val)))\n      ((:after 5000)\n       (error \"Timed out waiting for actor worker result\")))))")

/// Receives a BinBatch and echoes its byte length, first byte, and handles back without copying buffers.
sexp("(def- echo-bin ((parent ParentPid)) -> sym !actors\n  (recv-match\n    ((BinBatch b fv uv)\n     (progn\n       (send parent (EchoReply (len b) (byte b 0) b fv uv))\n       'echoed))\n    ((:after 5000)\n     (error \"Timed out waiting for BinBatch\"))))")

/// Awaits a non-empty EchoReply (5-second timeout) and unpacks its fields into a typed EchoTuple.
sexp("(def- recv-echo () -> EchoTuple !actors\n  (recv-match\n    ((EchoReply nb b0 buf fv uv) :when (> nb 0)\n     (vec nb b0 buf fv uv))\n    ((:after 5000)\n     (error \"Timed out waiting for EchoReply\"))))")

/// Runs 4 parallel Fibonacci workers plus a typed (future i64) and a 2-actor zero-copy 1 MiB SHARED_BIN + SIMD check.
sexp("(def demo () -> ActorDemoResult !actors\n  (let* (((me ParentPid) (self))\n         ((fut-fib (future i64)) (spawn-fib-future 30))\n         (_workers (spawn-fib-workers me (list 1 2 3 4) 30 nil))\n         (total (collect-results 4 0))\n         (fut-val (await-opt-future fut-fib))\n         (combine (lambda ((a i64) (b i64)) -> i64 (+ a b)))\n         (grand-total (combine total fut-val))\n         ;; Promote 1 MiB binary once to off-heap atomic ref-counted SHARED_BIN,\n         ;; then fan out with packed f32-vec/u8-vec to 2 OS-thread actors (zero copies!).\n         (big (dbl-str \"ALIEN001\" 17))\n         (_p (send me big))\n         (sb (recv))\n         (fv (f32-vec-from-list (list (f64 1) (f64 2) (f64 3) (f64 4))))\n         (uv (u8-vec-from-list '(65 76 73 69 78)))\n         ((w1 WorkerPid) (spawn echo-bin (list me)))\n         ((w2 WorkerPid) (spawn echo-bin (list me))))\n    (send w1 (BinBatch sb fv uv))\n    (send w2 (BinBatch sb fv uv))\n    (let* ((r1 (recv-echo))\n           (r2 (recv-echo))\n           (b1 (at r1 2))\n           (b2 (at r2 2))\n           (fv1 (at r1 3))\n           (uv1 (at r1 4)))\n      (vec 'actors-ok\n           (vec 4 total grand-total)\n           (vec (at r1 0)\n                (eq sb b1)\n                (eq b1 b2)\n                (f64->int (f32-vec-sum fv1))\n                (u8-vec-sum uv1))))))")
