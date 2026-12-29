;;; tests/otel/lib_hosts/lifecycle_host.als -- Native host of the main case in lib_lifecycle_test.aln: threads that detach or just
;;; end, traps that cross the C boundary, forks with and without a second live thread, and shutdown. Every call into the
;;; library goes through its callee_guard.aln guard, which traps when a callee-saved register or the stack pointer does
;;; not survive the call. This host would not notice: it reloads its own values after a call.

(extern-leaf lib_init "guard_alien_lib_init" () -> i32)
(extern-leaf lib_thread_detach "guard_alien_lib_thread_detach" () -> i32)
(extern-leaf lib_shutdown "guard_alien_lib_shutdown" () -> i32)
(extern-leaf lib_after_fork "guard_alien_otel_after_fork" () -> i64)
(extern-leaf otel_setup "guard_otel_setup" () -> i64)
(extern-leaf otel_work "guard_otel_work" ((x i64)) -> i64)
(extern-leaf otel_work_tag "guard_otel_work_tag" ((tag i64)) -> i64)
(extern-leaf otel_trap "guard_otel_trap" () -> i64)
(extern-leaf otel_ret_trap "guard_otel_ret_trap" () -> i64)
(extern-leaf otel_reent_outer "guard_otel_reent_outer" ((mode i64)) -> i64)
(extern-leaf otel_run_cb_trap "guard_otel_run_cb_trap" () -> i64)
(extern-leaf otel_rr_check "guard_otel_rr_check" ((h i64)) -> i64)
(extern-leaf otel_drain_cnt "guard_otel_drain_cnt" ((h i64)) -> i64)
(extern-leaf otel_finish "guard_otel_finish" ((h i64)) -> i64)

(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> c-ptr)
(extern-leaf c_free "free" ((p c-ptr)) -> void)
(extern-leaf c_exit "exit" ((status i32)) -> void)
(extern-leaf kit__exit ((status i32)) -> void)
(extern-leaf c_fork "fork" () -> i32)
(extern-leaf c_once "pthread_once" ((control c-ptr) (body c-ptr)) -> i32)
(extern-leaf kit_gate () -> c-ptr)
(extern-leaf kit_gate_hold ((g c-ptr)) -> void)
(extern-leaf kit_gate_await ((g c-ptr)) -> void)
(extern-leaf kit_gate_open ((g c-ptr)) -> void)
(extern-leaf kit_start ((body c-ptr) (arg c-ptr)) -> u64)
(extern-leaf kit_join ((id u64)) -> i64)
(extern-leaf kit_child_ok ((pid i32)) -> i64)
(extern-leaf kit_say_count ((ok i64) (n i64)) -> i64)

;; ---- Functions that the library calls ----

;; Calls back into the library, where the call ends in an error (mode 0) or in an early return (mode 1).
(def c_reenter_trap ((mode i64)) -> i64
  (if (= mode 1) (call-leaf otel_ret_trap) (call-leaf otel_trap))
  (return 1))

;; Calls the callback once, without arguments, on this thread. Returns 1, or 0 when it was not called.
(def c_invoke_cb ((cb c-ptr)) -> i64
  (let ((control c-ptr (call-leaf c_calloc 1 8)) (rc i64 0))
    (if (= control 0) (return 0))
    (set! rc (call-leaf c_once control cb))
    (call-leaf c_free control)
    (return (if (= rc 0) 1 0))))

;; ---- Threads ----

;; Works, then detaches.
(def- thread_detach ((arg c-ptr)) -> c-ptr
  (if (!= (call-leaf otel_work 10) 11) (call-leaf c_exit 2))
  (if (!= (call-leaf lib_thread_detach) 0) (call-leaf c_exit 3))
  (return 0))

;; Works and ends without detaching, so that the thread-local destructor has to clean up.
(def- thread_end ((arg c-ptr)) -> c-ptr
  (if (!= (call-leaf otel_work 20) 21) (call-leaf c_exit 4))
  (return 0))

;; Emits three spans named after its argument, 1 or 2.
(def- thread_tag ((tag c-ptr)) -> c-ptr
  (if (!= (call-leaf otel_work_tag tag) tag) (call-leaf c_exit 7))
  (if (!= (call-leaf lib_thread_detach) 0) (call-leaf c_exit 8))
  (return 0))

;; Works and stays attached until the gate opens.
(def- thread_hold ((gate c-ptr)) -> c-ptr
  (if (!= (call-leaf otel_work 30) 31) (call-leaf c_exit 5))
  (call-leaf kit_gate_hold gate)
  (if (!= (call-leaf lib_thread_detach) 0) (call-leaf c_exit 6))
  (return 0))

(const-ptr-table bodies ((leaf-addr thread_detach) (leaf-addr thread_end) (leaf-addr thread_tag) (leaf-addr thread_hold)))

;; ---- The parts of the run. Each returns 0, or the number of the first check that failed. ----

;; The first span comes from a thread that detaches, so its shard must retire. Then traps cross the boundary, which must leave the
;; outer span as it was, and two threads leave in both ways at the same time.
(def- run-spans () -> i64
  (let ((t0 u64 (call-leaf kit_start (table-ref bodies 0) 0)) (t1 u64 0) (t2 u64 0))
    (if (= t0 0) (return 12))
    (if (= (call-leaf kit_join t0) 0) (return 12))
    (if (!= (call-leaf otel_reent_outer 0) 77) (return 13))
    (if (!= (call-leaf otel_reent_outer 1) 77) (return 24))
    (if (!= (call-leaf otel_run_cb_trap) 88) (return 25))
    (if (!= (call-leaf otel_work 1) 2) (return 14))
    (call-leaf otel_trap)
    (set! t1 (call-leaf kit_start (table-ref bodies 0) 0))
    (if (= t1 0) (return 15))
    (set! t2 (call-leaf kit_start (table-ref bodies 1) 0))
    (if (= t2 0) (return 16))
    (if (= (call-leaf kit_join t1) 0) (return 15))
    (if (= (call-leaf kit_join t2) 0) (return 16))
    (return 0)))

;; Two threads emit three spans each into shards of their own. Draining one span twice must reach both shards.
(def- run-fairness ((h i64)) -> i64
  (let ((ta u64 (call-leaf kit_start (table-ref bodies 2) 1)) (tb u64 0))
    (if (= ta 0) (return 26))
    (set! tb (call-leaf kit_start (table-ref bodies 2) 2))
    (if (= tb 0) (return 27))
    (if (= (call-leaf kit_join ta) 0) (return 26))
    (if (= (call-leaf kit_join tb) 0) (return 27))
    (return (if (= (call-leaf otel_rr_check h) 1) 0 28))))

;; A child forked while another thread is attached must be refused with -1. The parent keeps the span of that thread.
(def- run-busy-fork () -> i64
  (let ((gate c-ptr (call-leaf kit_gate)) (th u64 0) (pid i64 0) (ok i64 0))
    (if (= gate 0) (return 18))
    (set! th (call-leaf kit_start (table-ref bodies 3) gate))
    (if (= th 0) (return 18))
    (call-leaf kit_gate_await gate)
    (set! pid (call-leaf c_fork))
    (if (= pid 0) (call-leaf kit__exit (if (= (call-leaf lib_after_fork) -1) 0 30)))
    (set! ok (call-leaf kit_child_ok pid))
    (call-leaf kit_gate_open gate)
    (if (= (call-leaf kit_join th) 0) (return 18))
    (call-leaf c_free gate)
    (return (if (= ok 1) 0 19))))

;; The child of a quiescent fork starts over with a ring of its own. Returns the exit status of the child.
(def- child-run () -> i64
  (if (!= (call-leaf lib_after_fork) 0) (return 20))
  (let ((h i64 (call-leaf otel_setup)))
    (if (<= h 0) (return 21))
    (if (!= (call-leaf otel_work 5) 6) (return 22))
    (if (!= (call-leaf otel_drain_cnt h) 1) (return 23))
    (if (!= (call-leaf otel_finish h) 1) (return 24))
    (return 0)))
(def- run-quiet-fork () -> i64
  (let ((pid i64 (call-leaf c_fork)))
    (if (= pid 0) (call-leaf kit__exit (call-leaf child-run)))
    (return (if (= (call-leaf kit_child_ok pid) 1) 0 20))))

;; Entry of the program. Returns 0 after a line with the span count, or the number of the first check that failed.
(def host_main () -> i32
  (if (!= (call-leaf lib_init) 0) (return 10))
  (let ((h i64 (call-leaf otel_setup)) (bad i64 0) (cnt i64 0))
    (if (<= h 0) (return 11))
    (set! bad (call-leaf run-spans))
    (if (!= bad 0) (return bad))
    (set! cnt (call-leaf otel_drain_cnt h))
    (if (!= cnt 11) (progn (call-leaf kit_say_count 0 cnt) (return 17)))
    (set! bad (call-leaf run-fairness h))
    (if (!= bad 0) (return bad))
    (set! bad (call-leaf run-busy-fork))
    (if (!= bad 0) (return bad))
    (if (!= (call-leaf otel_drain_cnt h) 1) (return 31))
    (set! bad (call-leaf run-quiet-fork))
    (if (!= bad 0) (return bad))
    (if (!= (call-leaf otel_finish h) 1) (return 21))
    (if (!= (call-leaf lib_thread_detach) 0) (return 22))
    (if (!= (call-leaf lib_shutdown) 0) (return 23))
    (return (if (= (call-leaf kit_say_count 1 cnt) 1) 0 29))))
