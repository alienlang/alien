# Alien Concurrency Guide

[Docs Index](README.md) · [Language Guide](language-guide.md) · [ACR Reference](ACR.md) · [API Reference](api-reference.md) · [CLI & Tooling](cli-and-tooling.md)

This guide is the practical reference for writing concurrent, parallel, fault-tolerant, and networked programs in **Alien** - written for both human engineers and coding agents. It covers Alien's pure deterministic fork-join primitives, stock OS-thread actors, and the opt-in **ACR (Alien Concurrent Runtime)** M:N preemptive green-actor runtime (`build/alien --acr`), along with verified head-to-head benchmarks and an opinionated playbook for choosing the right model.

## Table of Contents

1. [At a Glance: Picking the Right Concurrency Model](#1-at-a-glance-picking-the-right-concurrency-model)
2. [Core Concepts & Mental Model](#2-core-concepts--mental-model)
3. [Pure Deterministic Parallelism](#3-pure-deterministic-parallelism)
4. [Actor Basics & Selective Receive](#4-actor-basics--selective-receive)
5. [Links, Trapping Exits & Supervision Trees](#5-links-trapping-exits--supervision-trees)
6. [Non-Blocking Networking & File I/O under ACR](#6-non-blocking-networking--file-io-under-acr)
7. [Running, Cross-Compiling & Tuning ACR](#7-running-cross-compiling--tuning-acr)
8. [Measured Benchmark Results](#8-measured-benchmark-results)
9. [How to Use ACR Well - and When NOT to Bother](#9-how-to-use-acr-well---and-when-not-to-bother)

---

## 1. At a Glance: Picking the Right Concurrency Model

Alien gives you four concurrency tiers over one immutable language. Pick the simplest tier that fits the workload:

| Model | Entrypoint / Primitives | Capabilities | Execution Backing | Typical Footprint / Scale | Best For |
|---|---|---|---|---|---|
| **Sequential pure** | Plain `def`, `with-arena`, `!T` FBIP, AVX2/NEON SIMD | *(none)* | Single OS thread (+ auto 4-chunk SIMD for `>= 128 KB` vectors) | 1 thread, 32 MiB nursery | CLI tools, compilers, parsers, numeric kernels, formally verified pure code (`--verify`) |
| **Pure fork-join** | `par-let`, `pmap-vec`, `pfold`, `par-run`, `future`/`force`, borrowed `pmap` | *(none)* (`pmap`: `!actors`) | Fixed OS worker pool (stock runtime) | Zero-copy read-only borrow; `<= 126` items zero `mmap` | Deterministic CPU-bound batch parallelism, divide-and-conquer, map-reduce |
| **Stock OS-thread actors** | `spawn`, `self`, `send`, `recv`, `recv-timeout`, `recv-match`, `monitor`, `node-listen`/`node-connect` | `!actors` (plus `!net` for remote nodes) | 1 Linux `clone` OS thread per actor (default `build/alien`) | `256 KB` nursery + `2 MiB` guarded stack per actor; tens to hundreds of actors | Small actor scripts (`<= 16` actors), distributed multi-node TCP actors, programs mixing actors with `xa-jit-*` or `mmap-file` |
| **ACR M:N green actors** | Core actor ops + unified `future`/`force`/`pmap`/`pmap-vec`/`pfold`/`par-run`/`par-let` + `lib/acr_supervisor.aln` + `lib/acr_net.aln` (IPv4/IPv6 TCP, UDP, DNS) + `lib/acr_http.aln` (HTTP/1.1 + SSE) + non-blocking `unix-*`, `sys-exec`/`proc-*`/`read-line` & dirty FS I/O | `!actors` (plus `!io`/`!net`/`!fs`/`!exec` as needed) | M:N preemptive green actors (`build/alien --acr`, x86-64 & AArch64) | `64 KB` initial nursery + `256 KB` guarded stack (~31.4 KB resident/actor at 100k live on 5 OS threads) | Hundreds to 100k+ concurrent actors, high-fanout HTTP/TCP/UDP/Unix servers, fault-tolerant supervision trees, preemptive fairness on few cores, rapid actor churn |

Default stock builds (`build/alien` without `--acr`) never invoke ACR codegen or runtime code and pay **zero runtime overhead**.

---

## 2. Core Concepts & Mental Model

Because every Alien value is strictly immutable and there are no mutable globals or heap write barriers, Alien avoids locks and shared-memory data races by construction.

### Isolated Per-Actor Heaps & Guarded Stacks

- **Zero global stop-the-world GC pauses**: Every actor owns a private Thread Context (TC) and private nursery (`64 KB` initial nursery under ACR, `256 KB` under stock OS-thread actors), so one actor's GC never pauses another actor.
- **Stack overflow safety**: Each ACR green actor receives a demand-paged guarded stack (default `256 KB` via `ALIEN_ACR_STACK_KB`, vs `2 MiB` for stock OS threads) with a `PROT_NONE` red-zone guard page and a soft stack-overflow trap that unwinds cleanly instead of crashing the process with `SIGSEGV`.

### Share-Nothing Messaging & Zero-Copy Large Binaries

- Messages sent via `(send pid val)` are copied into the recipient's isolated heap, **except** immutable strings/binaries `>= 4 KB`, which are promoted once to off-heap atomic reference-counted `SHARED_BIN` buffers and shared across actors with zero copying.
- Closures are rejected in actor messages on every backend (both stock and ACR) to preserve strict heap isolation.

### Preemptive Reduction Scheduling vs. Cooperative Starvation

- Under `build/alien --acr`, the compiler inserts a reduction-budget poll (`rt_acr_poll`, a three-instruction fast path on x86-64) at function entry and every loop header (with a post-RA CFG verifier rejecting any poll-free loop or unpolled tail-jump fail-closed).
- Each actor runs for up to `ALIEN_ACR_BUDGET` reductions (default `2000`) before yielding cleanly back to its worker queue.
- **Why preemption matters**: Under `--acr-coop` (cooperative mode, no preemption polls), a tight CPU loop starves peer actors on the same worker for **5,011 ms**. With default preemptive ACR on `W=1` worker, latency stays at **`p50 = 10 us, p99 = 33 us`** (even tighter than stock OS threads at `p50 = 20 us, p99 = 52 us`).

### M:N Workers, Work-Stealing, Pooling & Zero-Syscall Switches

- **M:N workers**: ACR maps arbitrarily many green actors onto `ALIEN_ACR_WORKERS` OS worker threads (default `min(nproc, 8)`, range `1..64`) using power-of-two-choices spawn placement.
- **Work-stealing with Dekker idle wakeup**: Idle workers steal runnable actors via non-blocking `cmpxchg` trylocks (`ALIEN_ACR_WORK_STEAL=1`) and are woken promptly via Dekker synchronization when work arrives, scaling CPU-bound actor fan-out to **3.59x** (up to **4.19x**) on 4 workers vs **2.42x** without stealing.
- **Zero-syscall `(stack, TC, nursery, remset)` pooling**: Reaped actor stacks, Thread Contexts, 64 KiB nurseries, and 4 KiB remsets are recycled into a bounded per-worker freelist (`ALIEN_ACR_POOL_CAP`, default `16`), eliminating `mmap`/`munmap` and page-fault churn on rapid spawn/exit workloads (**6.23 us/actor** on `churn 5000` W=1, **41x** faster than stock OS threads).
- **Zero-syscall context switches**:
  - **x86-64**: Runtime-probes `/proc/self/auxv` (`AT_HWCAP2`) for `FSGSBASE`; when supported (`ALIEN_ACR_FSGSBASE=1`, default), switches `GS` with a single `wrgsbase rdx` instruction and Dekker-guarded futex skips (**161 ns/hop** on `pingpong 50000`, **53x** faster than stock OS threads), falling back automatically to `arch_prctl` on older kernels/CPUs.
  - **AArch64**: Switches the pinned TC register `x28` and mirrors it in `TPIDR_EL0` without syscalls, while preserving AAPCS64 integer and floating-point (`d8..d15`) callee-saves.

### Non-Blocking I/O: Dirty Pool vs. `epoll` Reactor & `ST_WAITING_IO`

ACR keeps scheduler workers responsive under blocking I/O through two dedicated subsystems and a distinct actor park state:

- **`ST_WAITING_IO` (state 5)**: Parks an actor specifically on an in-flight I/O completion rather than a mailbox receive, preventing incoming messages or exit signals from prematurely waking an actor while a kernel or dirty-worker operation owns its request.
- **Bounded dirty I/O thread pool (`ALIEN_ACR_DIRTY_WORKERS`, default `2`, range `1..16`)**: Offloads blocking filesystem and subprocess builtins (`read-file`, `write-file`, `append-file`, `bytes-write-file`, `sys-stat`, `sys-lstat`, `sys-readlink`, `sys-getcwd`, `sys-readdir`, `sys-mkdir`, `sys-rename`, `sys-unlink`, `read-line`, `sys-exec`, `proc-spawn`, `proc-write`, `proc-read-line`, `proc-wait`) off scheduler workers, marshaling arguments off-heap and reconstructing the Alien return value on the actor's own private heap on wake.
- **Single dedicated Linux `epoll` + `eventfd2` reactor OS thread**: Multiplexes all non-blocking `unix-*` (all 8 builtins), IPv4/IPv6 TCP (`acr-tcp-*`, `acr-tcp6-*`), IPv4/IPv6 UDP (`acr-udp-*`), pure-Alien RFC-1035 DNS (`acr-dns-*`), and green-actor HTTP/1.1 + SSE (`lib/acr_http.aln`) across both x86-64 (12-byte packed `epoll_event`) and AArch64 (16-byte aligned `epoll_event`) using ABA-free handle slots, `close_key` cancellation, and `MSG_NOSIGNAL` - without stalling either scheduler workers or the dirty I/O pool.

---

## 3. Pure Deterministic Parallelism

Use pure fork-join constructs whenever you have CPU-bound data parallelism and want **deterministic results** with zero locks and (except for `pmap`) zero capability tags.

> **Note:** `future`, `force`, `pmap`, `pmap-vec`, `pfold`, `par-run`, and `par-let` now work identically on **both stock Alien and `--acr`** (where `src/xa_acr_par.aln` lowers them onto ACR green actors with exact stdout parity and `ST_WAITING_IO` parking in `force`). For standalone CPU-bound batch programs without actors, stock Alien still avoids scheduler init overhead.

### Structured Fork-Join: `par-let`, `pmap-vec`, `pfold`, `par-run`, `future`/`force`

- **`(par-let ((x e1) (y e2) ...) body...)`**: Pure structured fork-join supporting 2-level nested divide-and-conquer, affine `!T` unique bindings, and direct Lean 4 extraction (modeled as pure sequential `let`).
- **`(pmap-vec f v)`**: Chunked pure parallel map over flat vector `v`.
- **`(pfold f c e xs)`**: Deterministic parallel map-reduce (**3.14x** measured on 4 vCPUs). Splits `xs` of length `n` into `K = clamp(floor(n / 32), 1, 4096)` deterministic chunks, folds each chunk left from `e`, and folds chunk results left with `c`. Output is **bit-for-bit identical** across 1 core, 4+ cores, and `alien-eval` for any combiner `c`.
- **`(par-run thunks)`**: Evaluates a list of zero-argument pure thunks in parallel and returns their results in order.
- **`(future expr)` / `(force fut)` / `(futurep v)`**: Lazy asynchronous worker-pool task (with deterministic inline fallback inside sandboxes).

```lisp
(def- fib ((n i64) (a i64) (b i64)) -> i64
  (if (<= n 0) a (fib (- n 1) b (+ a b))))

(def main ()
  (par-let ((f35 (fib 35 0 1))
            (f36 (fib 36 0 1)))
    (let ((sum-sq (pfold (lambda (x) (* x x)) + 0 '(1 2 3 4 5 6 7 8)))
          (mapped (pmap-vec (lambda (x) (+ x 10)) #(1 2 3 4)))
          (fut (future (fib 30 0 1))))
      (list f35 f36 sum-sq mapped (force fut)))))
```

Compile and run with `--caps none` (pure!):

```bash
build/alien --file pure_par.aln --caps none --run main
```

### Zero-Copy Borrowed `pmap` with `with-arena`

For parallel list processing over large inputs (such as parsing dozens of files), pair `(pmap f xs)` (`!actors`, with a statically verified pure worker `f`) with `(with-arena ...)` inside the worker:

- Read-only inputs are borrowed directly across pool workers with **zero `mmap`/`munmap` for `<= 126` items**.
- Each worker reclaims its temporary allocations in O(1) on `(with-arena ...)` exit, returning only the compact summary.
- Traps are reconciled deterministically at the **lowest failing index**.

```lisp
(def- summarize-blob ((blob str)) -> i64
  (with-arena
    (let ((forms (parse-lisp blob)))
      (len forms))))

(def count-all-forms ((blobs (list str))) -> (list i64) !actors
  (pmap summarize-blob blobs))
```

This exact `pmap` + `with-arena` pattern powers the `parallel-batch` benchmark (`199.9 ms` in Alien `-O2` vs `276.6 ms` in `rustc -O` and `293.3 ms` in `gcc -O2`).

### `catch-return` Barrier Rule

Every concurrent task body (`par-let`, `pmap`, `pmap-vec`, `pfold`, `future`) establishes a hard `catch-return` barrier: calling `(return-val ...)` inside a task cannot escape an enclosing `catch-return` outside the task and raises `return-val outside catch-return` across all modes.

---

## 4. Actor Basics & Selective Receive

Both stock OS-thread actors and ACR `--acr` green actors expose the exact same core message-passing API under `!actors`:

| Primitive | Behavior |
|---|---|
| `(spawn fn args)` | Spawns a new isolated actor calling `(apply fn args)` and returns its `pid`. |
| `(self)` | Returns the calling actor's `pid`. |
| `(send pid msg)` | Asynchronously enqueues `msg` into `pid`'s mailbox (lock-free MPSC; zero-copy for strings/binaries `>= 4 KB`). |
| `(recv)` | Blocks until any message arrives and returns it. |
| `(recv-timeout ms)` | Waits up to `ms` ms; returns `(cons t msg)` on message arrival or `nil` on timeout. |
| `(recv-match clauses...)` | Selective receive matching ADT/list/literal patterns with optional `:when` guards and monotonic `(:after ms body...)`; unmatched messages remain in a GC-rooted FIFO stash for later receives. |
| `(monitor pid)` | Requests a unidirectional `(down pid normal)` or `(down pid error)` notice when `pid` terminates (does not crash the monitor). |

### Example: Selective Receive & Crash Isolation (`monitor`)

The program below runs identically on stock Alien (`build/alien`) and on ACR (`build/alien --acr`):

```lisp
(data JobReply
  (OkVal (id i64) (val i64)))

(def- worker ((parent pid) (id i64) (n i64)) !actors
  (if (= n 0)
    (error "division by zero requested")
    (send parent (OkVal id (/ 1000 n)))))

(def- collect ((remaining i64) (acc i64)) -> i64 !actors
  (if (<= remaining 0)
    acc
    (recv-match
      ;; Only accept positive results; keep unrelated messages stashed
      ((OkVal id v) :when (> id 0)
       (collect (- remaining 1) (+ acc v)))
      ;; Handle monitored worker crashes gracefully
      ((list 'down _pid 'error)
       (collect (- remaining 1) acc))
      ((list 'down _pid 'normal)
       (collect remaining acc))
      ((:after 2000)
       (error "timed out waiting for workers")))))

(def main () -> i64 !actors
  (let* ((me (self))
         (w1 (spawn worker (list me 1 10)))
         (w2 (spawn worker (list me 2 0)))   ; crashes cleanly in isolation
         (w3 (spawn worker (list me 3 25))))
    (monitor w1)
    (monitor w2)
    (monitor w3)
    (collect 3 0)))
; => 140  (100 + 40; worker 2 crash is isolated and counted via (down pid error))
```

Run it with either runtime:

```bash
# Stock OS-thread actors
build/alien --file actor_basics.aln --run main

# ACR M:N green actors
build/alien --acr --file actor_basics.aln --run main
```

---

## 5. Links, Trapping Exits & Supervision Trees

Under `--acr`, the standard library module **`lib/acr_supervisor.aln`** (`(import acr_supervisor)` or `(import acr_supervisor :as sup)`) adds Erlang/OTP-style bidirectional links, exit trapping, explicit exit signals, and restart supervisors.

### `monitor` vs. `link`

| Mechanism | Direction | Default Behavior on Crash | Typical Use |
|---|---|---|---|
| `(monitor pid)` | One-way (observer -> target) | Delivers `(down pid normal\|error)` message to observer; observer stays alive | Request/response waiters, health probes, inspecting worker completion |
| `(link pid)` | Bidirectional (A <-> B) | Abnormal exit of either actor kills the other unless it enabled `(trap-exit t)` | Fate-sharing worker groups, parent/child supervision trees |

### Low-Level Link Primitives (`lib/acr_supervisor.aln`)

- `(link pid)` / `(unlink pid)`: Establish or remove a bidirectional link with `pid`.
- `(trap-exit flag)`: Enable (`t`) or disable (`nil`) exit trapping on the current actor, returning the previous boolean state. When enabled, abnormal exit signals arrive in the mailbox as `(list 'exit from-pid reason)` instead of terminating the actor (except an untrappable `'kill` signal).
- `(exit-actor pid reason)`: Send an exit signal with `reason` (e.g. `'shutdown`, `'kill`, `'error`) to `pid`.

### Choosing a Supervision Strategy & Sliding Restart Intensity

Pass a strategy symbol, a list of child specs `(list id fn args)`, and restart limits to `start-supervisor-opts` (or `start-supervisor`, which defaults to a 60-second window):

```lisp
(sup/start-supervisor-opts strategy child-specs max-restarts max-seconds)
(sup/start-supervisor strategy child-specs max-restarts) ; default max-seconds = 60
```

| Strategy | What Restarts on Child Crash | When to Use |
|---|---|---|
| `'one-for-one` | Only the crashed child | Independent peers (TCP connection handlers, stateless worker pools) |
| `'one-for-all` | Kills all siblings and restarts every child in spec order | Tightly coupled actors that cannot make sense without a shared fresh start |
| `'rest-for-one` | Keeps earlier children intact; kills and restarts the crashed child plus all downstream children in spec order | Ordered pipelines or layered services (e.g. `cache -> parser -> router`) where later stages depend on earlier stages |

**Sliding restart-intensity window**: If more than `max-restarts` abnormal crashes occur within the trailing `max-seconds` monotonic window, the supervisor terminates all remaining children, notifies its parent with `(list 'sup-max-restarts cid dead-pid count)`, and exits.

**Supervisor protocol messages** (sent to the parent actor that called `start-supervisor*`):
- On startup: `(list 'sup-ready sup-pid ((id pid) ...))`
- On `'one-for-one` restart: `(list 'child-restarted cid old-pid new-pid recent-count)`
- On `'one-for-all` / `'rest-for-one` restart: `(list 'children-restarted strategy cid dead-pid ((id pid) ...) recent-count)`
- On normal child completion: `(list 'child-done cid dead-pid)`
- On restart-intensity overflow: `(list 'sup-max-restarts cid dead-pid count)`
- Control messages you can send to `sup-pid`: `(list 'which-children reply-pid)` -> replies `(list 'children ((id pid) ...))`; `'stop` -> kills children cleanly and replies `(list 'sup-stopped sup-pid)`.

### Example: `rest-for-one` Pipeline Supervisor with Sliding Intensity Window

```lisp
(import acr_supervisor :as sup)

(def- stage-loop ((parent pid) stage-name (n i64)) !actors
  (recv-match
    ('stop 'bye)
    ('crash (error (cat "stage crashed: " (str stage-name))))
    ('ping
     (send parent (list 'pong stage-name (self) n))
     (stage-loop parent stage-name (+ n 1)))))

(def- start-stage ((parent pid) stage-name) !actors
  (send parent (list 'started stage-name (self)))
  (stage-loop parent stage-name 0))

(def- wait-started (want) -> pid !actors
  (recv-match
    ((list 'started nm p) :when (eq nm want) p)
    ((:after 5000) (error (cat "timeout waiting for " (str want))))))

(def main () (!io !actors !dyn)
  (let* ((me (self))
         (specs (list (list 'ingest start-stage (list me 'ingest))
                      (list 'parse  start-stage (list me 'parse))
                      (list 'emit   start-stage (list me 'emit))))
         ;; Allow at most 3 restarts in any sliding 10-second window
         (sup-pid (sup/start-supervisor-opts 'rest-for-one specs 3 10))
         (p-ingest (wait-started 'ingest))
         (p-parse  (wait-started 'parse))
         (p-emit   (wait-started 'emit)))
    ;; Crash the middle stage: ingest stays alive, parse + emit restart in order
    (send p-parse 'crash)
    (let ((p-parse-2 (wait-started 'parse))
          (p-emit-2  (wait-started 'emit)))
      (send p-ingest 'ping)
      (send sup-pid 'stop)
      (recv-match ((list 'sup-stopped _) 'ok) ((:after 5000) 'timeout))
      (list (not (equal p-parse p-parse-2))
            (not (equal p-emit p-emit-2))))))
```

Compile and run with `--acr` and `--lib-dir lib`:

```bash
build/alien --acr --lib-dir lib -O2 --file sup_demo.aln --run main
# => (t t)
```

---

## 6. Non-Blocking Networking & File I/O under ACR

Under `--acr`, network sockets and filesystem I/O never stall scheduler worker threads:

- **IPv4/IPv6 TCP, UDP & pure-Alien DNS (`lib/acr_net.aln`)**, **HTTP/1.1 + SSE (`lib/acr_http.aln`)**, and **Unix domain sockets (`unix-*`)** share the dedicated single Linux `epoll` + `eventfd2` reactor OS thread.
- **Filesystem & subprocess operations** (`read-file`, `write-file`, `append-file`, `bytes-write-file`, `sys-stat`, `sys-lstat`, `sys-readlink`, `sys-getcwd`, `sys-readdir`, `sys-mkdir`, `sys-rename`, `sys-unlink`, `read-line`, `sys-exec`, `proc-*`) execute on the bounded dirty I/O thread pool.

### TCP, UDP, IPv6, DNS (`lib/acr_net.aln`) & HTTP/1.1 + SSE (`lib/acr_http.aln`)

Import with `(import acr_net :as net)` or `(import acr_http :as http)`. Backed by an owned 4,096-slot ABA-safe handle table (`CLOSING` sentinel + `close_key` cancellation) and `MSG_NOSIGNAL`:

| Function | Signature | Return Value |
|---|---|---|
| `acr-tcp-listen` / `acr-tcp6-listen` | `(port i64)` | `(cons lfd bound-port)` on success, or `nil` on error (`0` picks ephemeral on `127.0.0.1` / `[::1]`; `< 0` binds `0.0.0.0` / `[::]`). |
| `acr-tcp-accept` | `(lfd i64) (timeout-ms i64)` | Client `fd` on success, or `nil` on timeout/error (`timeout-ms < 0` waits indefinitely). Works for both IPv4 and IPv6 listeners. |
| `acr-tcp-connect` / `acr-tcp6-connect` | `(host str) (port i64) (timeout-ms i64)` | Connected `fd` on success, or `nil` on timeout/error (`host` is dotted IPv4 / IPv6 literal or `"localhost"`). |
| `acr-tcp-read` | `(fd i64) (max-bytes i64) (timeout-ms i64)` | Non-empty `str` chunk, `""` on clean EOF, or `nil` on timeout/error. |
| `acr-tcp-write` | `(fd i64) (data str) (timeout-ms i64)` | Total bytes written on success, or `nil` on timeout/error. |
| `acr-tcp-close` | `(fd i64)` | `t` on success (immediately waking any parked accept/read/write actors with `nil`), or `nil` on invalid `fd`. |
| `acr-udp-bind` | `(host str) (port i64)` | `(cons ufd bound-port)` for non-blocking IPv4/IPv6 UDP, or `nil`. |
| `acr-udp-send-to` / `acr-udp-recv-from` / `acr-udp-close` | `(fd ...)` | Non-blocking datagram send/recv (`(list payload peer-ip peer-port)`) and close over the `epoll` reactor. |
| `acr-dns-resolve` / `acr-dns-query-server` | `(host [server port qtype] timeout-ms)` | Pure-Alien non-blocking RFC-1035 DNS A/AAAA resolution (`/etc/hosts` + `/etc/resolv.conf` UDP queries, zero libc). |
| `acr-http-start` / `acr-http-router` / `acr-http-get` / `acr-http-stream-*` | `(lib/acr_http.aln)` | Supervised green-actor HTTP/1.1 server (keep-alive, chunked/SSE streaming, per-connection crash isolation) & client (**14,388 req/s** keep-alive on 64 concurrent clients). |

#### Example: Concurrent IPv4 TCP Echo Server

Each accepted connection spawns its own lightweight green actor; hundreds or thousands of idle connections park in `ST_WAITING_IO` inside the single `epoll` reactor without holding OS threads:

```lisp
(import acr_net :as net)

(def- echo-client ((cfd i64)) (!io !actors)
  (let ((chunk (net/acr-tcp-read cfd 4096 10000)))
    (cond
      ((null chunk)
       (net/acr-tcp-close cfd)
       'timeout-or-err)
      ((= (len chunk) 0)
       (net/acr-tcp-close cfd)
       'eof)
      (t
       (let ((nw (net/acr-tcp-write cfd chunk 10000)))
         (if (null nw)
           (progn (net/acr-tcp-close cfd) 'write-err)
           (echo-client cfd)))))))

(def- accept-loop ((lfd i64) (remaining i64) (parent pid)) (!io !actors)
  (if (<= remaining 0)
    (send parent 'server-done)
    (let ((cfd (net/acr-tcp-accept lfd 10000)))
      (if (null cfd)
        (accept-loop lfd remaining parent)
        (progn
          (spawn echo-client (list cfd))
          (accept-loop lfd (- remaining 1) parent))))))

(def- run-client ((port i64) (parent pid)) (!io !actors)
  (let ((fd (net/acr-tcp-connect "127.0.0.1" port 5000)))
    (net/acr-tcp-write fd "hello-acr" 5000)
    (let ((reply (net/acr-tcp-read fd 64 5000)))
      (net/acr-tcp-close fd)
      (send parent (list 'client-got reply)))))

(def main () (!io !actors)
  (let* ((me (self))
         (lp (net/acr-tcp-listen 0))
         (lfd (car lp))
         (port (cdr lp)))
    (spawn accept-loop (list lfd 1 me))
    (spawn run-client (list port me))
    (let ((reply (recv-match ((list 'client-got s) s) ((:after 5000) "timeout"))))
      (recv-match ('server-done 'ok) ((:after 5000) 'timeout))
      (net/acr-tcp-close lfd)
      reply)))
; => "hello-acr"
```

```bash
build/alien --acr --lib-dir lib -O2 --file tcp_echo.aln --run main
```

### Non-Blocking Unix Domain Sockets (`unix-*`)

All 8 `AF_UNIX` builtins (`unix-listen`, `unix-connect`, `unix-accept`, `unix-read-line`, `unix-read-line-bounded`, `unix-write`, `unix-write-bounded`, `unix-close`) are automatically lowered by ACR to the same non-blocking `epoll` reactor:

```lisp
(def- ux-handler ((ch i64)) (!net !actors)
  (let ((line (unix-read-line-bounded ch 4096 5000)))
    (if (stringp line)
      (unix-write-bounded ch (cat "ECHO:" line "\n") 5000)
      nil)
    (unix-close ch)))

(def- ux-server ((lh i64) (parent pid)) (!net !actors)
  (let ((ch (unix-accept lh)))
    (if (not (null ch))
      (spawn ux-handler (list ch))
      nil)
    (send parent 'ux-accepted)))

(def main () (!net !fs !actors)
  (let* ((me (self))
         (sock "/tmp/alien-acr-demo.sock"))
    (sys-unlink sock)
    (let ((lh (unix-listen sock)))
      (spawn ux-server (list lh me))
      (let ((ch (unix-connect sock)))
        (unix-write ch "ping\n")
        (let ((reply (unix-read-line ch)))
          (unix-close ch)
          (recv-match ('ux-accepted 'ok) ((:after 5000) 'timeout))
          (unix-close lh)
          (sys-unlink sock)
          reply)))))
; => "ECHO:ping"
```

### Non-Blocking File I/O Alongside Live Actors

Because ACR offloads `read-file`, `write-file`, `append-file`, `bytes-write-file`, `sys-stat`, `sys-mkdir`, `sys-rename`, and `sys-unlink` to the dirty I/O pool, a disk-bound actor will not stall a latency-sensitive peer actor even when `ALIEN_ACR_WORKERS=1`:

```lisp
(def- writer-actor ((path str) (parent pid)) (!fs !actors)
  (write-file path "header:")
  (append-file path "payload")
  (let ((data (read-file path)))
    (sys-unlink path)
    (send parent (list 'file-ok data))))

(def- fast-pong () !actors
  (recv-match
    ((list 'ping from) (send from 'pong) (fast-pong))
    ('stop 'bye)))

(def main () (!fs !actors)
  (let* ((me (self))
         (pong (spawn fast-pong nil)))
    (spawn writer-actor (list "/tmp/acr-dirty-demo.txt" me))
    (send pong (list 'ping me))
    (let ((p (recv-match ('pong 'pong) ((:after 5000) 'timeout)))
          (f (recv-match ((list 'file-ok s) s) ((:after 5000) "timeout"))))
      (send pong 'stop)
      (list p f))))
; => (pong "header:payload")
```

---

## 7. Running, Cross-Compiling & Tuning ACR

### CLI Flags (`build/alien`)

| Flag | Description |
|---|---|
| `--acr` *(or `--runtime=acr`)* | Compile and link with the opt-in ACR M:N green-actor runtime (default is `--runtime=stock`). |
| `--acr-workers <N>` | Set the default scheduler worker count when executing via `--run`. |
| `--acr-coop` | Disable preemptive reduction polls (cooperative yielding only; useful for benchmarking preemption overhead vs starvation). |
| `--no-actor-fastpath` | Force ACR codegen even for single-file actor-free programs (by default, strictly actor-free single-file programs automatically delegate to stock `air-m4b`). |
| `--target <x86-64-linux\|aarch64-linux>` | Target architecture (`x86-64-linux` default; full AArch64 E2E supported under `--acr`). |
| `--lib-dir lib` | Search root for `(import acr_supervisor)` and `(import acr_net)`. |

```bash
# Compile and run on x86-64 Linux with -O2 and 4 scheduler workers
build/alien --acr -O2 --lib-dir lib --acr-workers 4 --file server.aln --run main

# Build a standalone static ELF64 binary (zero libc)
build/alien --acr -O2 --lib-dir lib --file server.aln --out-elf build/server
ALIEN_ACR_WORKERS=4 ALIEN_ACR_MAX_MBOX=100000 build/server --call main

# Cross-compile an ACR actor program to Linux AArch64
build/alien --acr --target aarch64-linux -O2 --lib-dir lib \
  --file server.aln --out-elf build/server_arm64

# Run the full ACR test gates and benchmarks
make test-acr      # x86-64 strict test suite (91/91)
make test-acr-a64  # AArch64 QEMU E2E suite (22/22)
make bench-acr     # head-to-head ACR vs stock benchmark suite
```

### Runtime Environment Variables (`ALIEN_ACR_*`)

Every compiled ACR binary reads these optional environment variables once at scheduler startup:

| Environment Variable | Range | Default | Purpose |
|---|---|---|---|
| `ALIEN_ACR_WORKERS` | `1..64` | `min(nproc, 8)` | Number of OS scheduler worker threads |
| `ALIEN_ACR_BUDGET` | `1..100000000` | `2000` | Reductions per preemptive time slice before yielding |
| `ALIEN_ACR_STACK_KB` | `64..2048` | `256` | Demand-paged guarded stack size (KiB) per green actor |
| `ALIEN_ACR_MAX_LIVE` | `1..1000000` | `100000` | Maximum simultaneous live green actors |
| `ALIEN_ACR_MAX_MBOX` | `1..100000000` | `1000000` | Maximum queued messages per actor mailbox (back-pressure cap) |
| `ALIEN_ACR_FSGSBASE` | `0..1` | `1` (auto) | Use x86-64 `wrgsbase` when kernel `HWCAP2_FSGSBASE` is present (`0` forces `arch_prctl`) |
| `ALIEN_ACR_POOL_CAP` | `0..256` | `16` | Per-worker recycled `(stack, TC)` freelist capacity (`0` disables pooling) |
| `ALIEN_ACR_WORK_STEAL` | `0..1` | `1` | Enable non-blocking `cmpxchg` work-stealing with Dekker idle-worker wakeup |
| `ALIEN_ACR_DIRTY_WORKERS` | `1..16` | `2` | Bounded dirty I/O OS thread pool size for blocking filesystem builtins |

---

## 8. Measured Benchmark Results

All numbers below are verified head-to-head measurements from `bench/acr/run_acr_bench.aln` (Linux x86-64, `-O2`) and the `tests/acr/` verification suites:

### Core Microbenchmarks & Scale (ACR vs. Stock OS Threads, `-O2`)

| Workload | Stock OS Threads (`air-m4b`) | ACR Green Actors (`--acr`) | Speedup / Takeaway |
|---|---:|---:|---|
| `pingpong 50000` (hop latency) | `8,666 ns/hop` (`878 ms`) | **`161 ns/hop`** (`16 ms`, `W=4` & `W=1`, `FSGSBASE=1` + Dekker wake skip) | **53.8x faster** overall |
| `churn 5000` (spawn + exit, `W=1`) | `255.20 us/actor` (`1,291 ms`) | **`6.23 us/actor`** (`31 ms`, pooled `(stack, TC, nursery, remset)`) | **41.0x faster** overall |
| `acr_http_bench` (`64` clients, `W=4`) | *(OS-thread per conn)* | **`14,388 req/sec`** keep-alive (`p50 = 987 us`) / **`6,391 req/sec`** fresh-conn (`p50 = 4.2 ms`) | Supervised green-actor HTTP/1.1 + SSE |
| `fanout 1000` (live actors) | `254 ms` (`1,001` OS threads) | **`157 ms`** (`5` OS threads) | **1.62x faster**, 200x fewer OS threads |
| `fanout 100000` (live actors) | Cannot spawn on standard Linux thread limits | **`23.25 s`** (`4` workers / `5` OS threads, `VmHWM = 3.00 GiB`, `~31.4 KB/actor`) | 100,000 simultaneously live actors |
| `hog 200` (CPU hog fairness, `W=1`) | `p50 = 20 us`, `p99 = 52 us` | **`p50 = 10 us`, `p99 = 33 us`** (vs `--acr-coop` starving `5,011 ms`) | Preemptive fairness beats cooperative starvation and matches/beats OS preemption |
| `examples/multicore_actors.aln` | **`10 ms`** (identical stdout) | `14 ms` (identical stdout) | Drop-in parity; tiny short-lived scripts start slightly faster on stock OS threads |

### Multicore Work-Stealing, `epoll` Reactor & Cross-Arch Gates

- **Work-stealing scaling (`t09_work_stealing`, `W=4`)**: **`3.59x`** (up to **`4.19x`**) multicore speedup with Dekker idle-worker wakeup enabled (`WORK_STEAL=1`), vs `2.42x` with `WORK_STEAL=0` - and **`3.12x` to `3.65x`** on AArch64 under `qemu-aarch64`.
- **Single-thread `epoll` reactor & HTTP/1.1 (`t13`..`t19`)**: 64 simultaneous TCP clients + 16 Unix domain socket clients + IPv6 TCP + 32 UDP datagram actors + RFC-1035 DNS + 256 concurrent HTTP/1.1 & SSE requests with handler crash isolation + non-blocking `sys-exec`/`proc-*`/`read-line` + unified `future`/`pmap`/`pfold`/`par-let` **PASS** on both x86-64 and AArch64 QEMU.
- **Verification gates**:
  - x86-64 `tests/acr/run-acr-tests.aln --strict`: **91/91 PASS, 0 FAIL, 0 SKIP** (`t01`..`t19` + `t13_lifecycle`)
  - AArch64 `tests/acr/run-acr-a64-tests.aln`: **22/22 PASS** under `qemu-aarch64` (`t01`..`t19`).

---

## 9. How to Use ACR Well - and When NOT to Bother

ACR is a specialized server and concurrency runtime, not a blanket replacement for stock Alien. Both human developers and coding agents should choose it intentionally.

### When ACR Shines

- **Hundreds to 100,000+ concurrent actors**: Connection-per-actor network servers, chat/pub-sub brokers, state machines, and fan-out coordinators where spawning OS threads hits kernel limits or wastes memory (`~31.4 KB/actor` at 100k live actors on 5 OS threads).
- **High-fanout HTTP/1.1, TCP, UDP, DNS, and Unix domain socket servers**: Programs using `lib/acr_http.aln`, `lib/acr_net.aln`, and `unix-*` where many connections sit idle or stream concurrently on one `epoll` reactor thread.
- **Fairness under mixed CPU + latency-sensitive actors**: Workloads where long-running compute actors must share a small core budget (`W=1..4`) with low-latency message/socket handlers without starvation (`p99 = 33 us` on `W=1`).
- **Fault-tolerant supervision trees**: Long-lived services that need `link`, `trap-exit`, `one-for-one`, `one-for-all`, `rest-for-one`, and sliding restart-intensity budgets (`lib/acr_supervisor.aln`).
- **High actor churn & tight message ping-pong**: Request-per-actor architectures spawning thousands of short-lived actors (**41x** faster churn W=1, **53.8x** faster hop latency than OS threads).

### When NOT to Bother with ACR

- **Standalone CPU-bound batch parallelism (no actors)**: While `par-let`, `pmap`, `pmap-vec`, `pfold`, `par-run`, and `future`/`force` all work under `--acr`, standalone batch CPU jobs without actors run cleanly on **stock Alien** with zero scheduler startup cost and zero-copy borrowed `pmap` + `with-arena` (plus AVX2/NEON auto-parallel SIMD).
- **Small, short-lived scripts (`<= 16` actors)**: For quick CLI tools like `examples/multicore_actors.aln`, stock OS threads finish in **10 ms** vs **14 ms** on ACR (because ACR initializes its scheduler workers). Stock Alien is simpler and faster to start.
- **Programs requiring features that fail closed under `--acr`**: ACR explicitly rejects the remaining unsupported primitives at compile time (`acr-pass:` / `acr-compile:`):
  - Distributed TCP actor nodes: `node-listen`, `node-connect` (use stock Alien for multi-node TCP actors, or `lib/acr_net.aln` / `lib/acr_http.aln` for explicit IPv4/IPv6 TCP/UDP/HTTP protocols under ACR)
  - In-process JIT & sandboxes: `xa-jit-call`, `xa-jit-sandbox*`
  - Memory-mapped files: `mmap-file`
- **Formally verified pure cores (`--verify` / `--verify-native`)**: Keep verification-critical algorithms in pure functions with no `!actors` tag; verify them directly with `--verify` / `--verify-native`, then call them from actors as needed.

### High-Leverage Patterns & Anti-Patterns

- **Message sizing**: Keep routine control messages small (fixnums, symbols, small structs/ADTs) or send large immutable payloads as `>= 4 KB` strings/binaries so they take the zero-copy ref-counted `SHARED_BIN` path. Avoid repeatedly sending huge nested lists between actors.
- **Back-pressure**: Set `ALIEN_ACR_MAX_MBOX` to a realistic bound for your service so a slow consumer fails fast or triggers supervision instead of growing unboundedly.
- **Worker sizing**: Size `ALIEN_ACR_WORKERS` to available physical cores (default `min(nproc, 8)`). Oversubscribing workers beyond physical cores adds contention without improving throughput.
- **Dirty I/O sizing**: If your service runs heavy concurrent disk writes/reads alongside actors, raise `ALIEN_ACR_DIRTY_WORKERS` (up to `16`); otherwise keep the default (`2`).
- **Supervisor strategy discipline**:
  - Use `'one-for-one` for independent connection/request handlers.
  - Use `'rest-for-one` for ordered startup pipelines where stage `k+1` depends on stage `k`.
  - Use `'one-for-all` only when sibling actors share an indivisible invariant.
  - Enable `(trap-exit t)` only in supervisors or dedicated coordinator actors - let ordinary worker actors crash cleanly so their supervisor handles recovery.
- **Socket hygiene**: Always pass a finite `timeout-ms` to `acr-tcp-accept`, `acr-tcp-read`, and `acr-tcp-write`, and close every client `fd` on timeout, EOF, and error branches so slots in the 4,096-entry handle table are returned promptly.
- **Never disable preemption in production**: `--acr-coop` exists for ablation benchmarks; keep default preemptive scheduling enabled so a single busy loop cannot freeze socket accepts or heartbeats.

### Pre-Flight Checklist for Coding Agents Before Adding `--acr`

Before choosing `build/alien --acr` for a task, verify all 6 items:

1. **Does the program actually use actors (`!actors`) at scale, need supervision (`acr_supervisor`), or need concurrent HTTP/TCP/UDP/Unix sockets (`acr_http` / `acr_net` / `unix-*`)?** If it only needs parallel batch CPU work, stock Alien with `par-let`/`pmap`/`pfold` + `with-arena` is simpler and has zero scheduler startup cost.
2. **Are any fail-closed primitives used?** Check that the program does not call `node-listen`, `node-connect`, `xa-jit-*`, or `mmap-file`.
3. **Is `--lib-dir lib` passed** whenever importing `acr_supervisor`, `acr_net`, or `acr_http`?
4. **Are timeouts and clean closes in place** on every `acr-tcp-*` / `unix-*` and `recv-match` path (`(:after ms ...)`) so actors never leak or hang?
5. **Are capability annotations minimal and accurate** (`!actors`, `!io`, `!net`, `!fs`, plus `!dyn` when using `start-supervisor*`)?
6. **Have you tested with both `ALIEN_ACR_WORKERS=1` and `ALIEN_ACR_WORKERS=4` (and `-O2`)** to catch any hidden ordering assumptions or race conditions?
