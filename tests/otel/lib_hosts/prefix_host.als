;;; tests/otel/lib_hosts/prefix_host.als -- Native host of three libraries in one program: foo_ and bar_ have prefixed runtimes, the
;;; third has plain names. A thread that is attached to one of them must not make a fork look unsafe to the other two.

(extern-leaf foo_init "foo_alien_lib_init" () -> i32)
(extern-leaf bar_init "bar_alien_lib_init" () -> i32)
(extern-leaf np_init "c_alien_lib_init" () -> i32)
(extern-leaf foo_detach "foo_alien_lib_thread_detach" () -> i32)
(extern-leaf bar_detach "bar_alien_lib_thread_detach" () -> i32)
(extern-leaf np_detach "c_alien_lib_thread_detach" () -> i32)
(extern-leaf foo_shutdown "foo_alien_lib_shutdown" () -> i32)
(extern-leaf bar_shutdown "bar_alien_lib_shutdown" () -> i32)
(extern-leaf np_shutdown "c_alien_lib_shutdown" () -> i32)
(extern-leaf foo_after_fork "foo_alien_otel_after_fork" () -> i64)
(extern-leaf bar_after_fork "bar_alien_otel_after_fork" () -> i64)
(extern-leaf np_after_fork "c_alien_otel_after_fork" () -> i64)
(extern-leaf foo_fn ((x i64)) -> i64)
(extern-leaf bar_fn ((x i64)) -> i64)
(extern-leaf np_fn ((x i64)) -> i64)

(extern-leaf c_exit "exit" ((status i32)) -> void)
(extern-leaf kit__exit ((status i32)) -> void)
(extern-leaf c_free "free" ((p c-ptr)) -> void)
(extern-leaf c_fork "fork" () -> i32)
(extern-leaf kit_gate () -> c-ptr)
(extern-leaf kit_gate_hold ((g c-ptr)) -> void)
(extern-leaf kit_gate_await ((g c-ptr)) -> void)
(extern-leaf kit_gate_open ((g c-ptr)) -> void)
(extern-leaf kit_start ((body c-ptr) (arg c-ptr)) -> u64)
(extern-leaf kit_join ((id u64)) -> i64)
(extern-leaf kit_child_ok ((pid i32)) -> i64)

;; Each attaches to one library and stays until the gate opens.
(def- hold_foo ((gate c-ptr)) -> c-ptr
  (if (!= (call-leaf foo_fn 1) 2) (call-leaf c_exit 21))
  (call-leaf kit_gate_hold gate)
  (if (!= (call-leaf foo_detach) 0) (call-leaf c_exit 22))
  (return 0))
(def- hold_bar ((gate c-ptr)) -> c-ptr
  (if (!= (call-leaf bar_fn 1) 3) (call-leaf c_exit 23))
  (call-leaf kit_gate_hold gate)
  (if (!= (call-leaf bar_detach) 0) (call-leaf c_exit 24))
  (return 0))
(const-ptr-table holders ((leaf-addr hold_foo) (leaf-addr hold_bar)))

;; In a forked child, asks all three libraries whether they may go on. Returns the exit status of the child.
(def- after-fork-status ((foo i64) (bar i64) (np i64)) -> i64
  (let ((got-foo i64 (call-leaf foo_after_fork))
        (got-bar i64 (call-leaf bar_after_fork))
        (got-np i64 (call-leaf np_after_fork)))
    (return
      (if (and (= got-foo foo) (= got-bar bar) (= got-np np))
        0
        9))))

;; Forks while the thread body holds the gate. Returns 1 when the child got the wanted answers.
(def- busy-fork-ok ((body c-ptr) (foo i64) (bar i64) (np i64)) -> i64
  (let ((gate c-ptr (call-leaf kit_gate)) (th u64 0) (pid i64 0) (ok i64 0))
    (if (= gate 0) (return 0))
    (set! th (call-leaf kit_start body gate))
    (if (= th 0) (return 0))
    (call-leaf kit_gate_await gate)
    (set! pid (call-leaf c_fork))
    (if (= pid 0) (call-leaf kit__exit (call-leaf after-fork-status foo bar np)))
    (set! ok (call-leaf kit_child_ok pid))
    (call-leaf kit_gate_open gate)
    (if (= (call-leaf kit_join th) 0) (return 0))
    (call-leaf c_free gate)
    (return ok)))

;; Forks without another thread. The child may use all three libraries.
(def- quiet-child () -> i64
  (if (!= (call-leaf after-fork-status 0 0 0) 0) (return 9))
  (if (!= (call-leaf foo_fn 1) 2) (return 9))
  (if (!= (call-leaf bar_fn 1) 3) (return 9))
  (return (if (= (call-leaf np_fn 1) 4) 0 9)))
(def- quiet-fork-ok () -> i64
  (let ((pid i64 (call-leaf c_fork)))
    (if (= pid 0) (call-leaf kit__exit (call-leaf quiet-child)))
    (return (call-leaf kit_child_ok pid))))

;; Entry of the program. Returns 0, or the number of the first check that failed.
(def host_main () -> i32
  (if (!= (call-leaf foo_init) 0) (return 1))
  (if (!= (call-leaf bar_init) 0) (return 1))
  (if (!= (call-leaf np_init) 0) (return 1))
  (if (!= (call-leaf foo_fn 10) 11) (return 2))
  (if (!= (call-leaf bar_fn 10) 12) (return 2))
  (if (!= (call-leaf np_fn 10) 13) (return 2))
  (if (= (call-leaf busy-fork-ok (table-ref holders 0) -1 0 0) 0) (return 3))
  (if (= (call-leaf busy-fork-ok (table-ref holders 1) 0 -1 0) 0) (return 4))
  (if (= (call-leaf quiet-fork-ok) 0) (return 5))
  (if (!= (call-leaf foo_detach) 0) (return 6))
  (if (!= (call-leaf bar_detach) 0) (return 6))
  (if (!= (call-leaf np_detach) 0) (return 6))
  (if (!= (call-leaf foo_shutdown) 0) (return 7))
  (if (!= (call-leaf bar_shutdown) 0) (return 7))
  (if (!= (call-leaf np_shutdown) 0) (return 7))
  (return 0))
