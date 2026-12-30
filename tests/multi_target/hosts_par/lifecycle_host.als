;;; tests/multi_target/hosts_par/lifecycle_host.als -- freestanding host of the --lib module that
;;; tests/multi_target/par_actor_lifecycle_test.aln builds, with no runtime of its own. Every call into the
;;; library, lifecycle included, goes through a register guard of lib/ml/cabi_callee_guard.aln, which traps
;;; when a callee-saved register or the stack pointer does not survive the call. This host would not notice
;;; on its own, because it reloads its values after a call.
;;;
;;; The linker routes pthread_create here (par_actor_lifecycle_test.aln renames pal_wrap_pthread_create and
;;; real_pthread_create to the names GNU ld wants for --wrap). While node-listen starts its accept thread, the
;;; hook holds it there until another thread has polled (self) 2000 times: first with a failing
;;; pthread_create, then with a good one while a client already connects and sends. The same hook holds an
;;; actor's node-listen open while the main thread shuts the library down.
;;;
;;; Running it with no arguments calls every export of the library once in a single process. The suite uses
;;; that run, and only that run, to prove that a register lost in any one guard is seen: the checks that
;;; matter stay in the nine named modes, each in a process of its own.
;;;
;;; Linux is assumed throughout (/proc/self/task, RLIMIT_NPROC, the
;;; layout of struct dirent). The numbers below are the Linux ones, and they are the same on x86-64 and
;;; AArch64: EAGAIN 11, RLIMIT_NPROC 6, RLIMIT_AS 9, CLOCK_MONOTONIC 1, RTLD_LAZY 1, and d_name at byte 19
;;; of struct dirent. pthread_barrier_t takes 32 bytes and cpu_set_t 128, so both get more than that.

(extern-leaf lib_init "guard_alien_lib_init" () -> i32)
(extern-leaf lib_detach "guard_alien_lib_thread_detach" () -> i32)
(extern-leaf lib_shutdown "guard_alien_lib_shutdown" () -> i32)
(extern-leaf lib_trim "guard_alien_lib_thread_trim" () -> i64)
(extern-leaf lib_self_touch "guard_self_touch" () -> i64)
(extern-leaf lib_wait_down "guard_wait_down" ((ms i64)) -> i64)
(extern-leaf lib_spawn_oks "guard_spawn_oks" ((n i64) (ok i64)) -> i64)
(extern-leaf lib_watch_ids "guard_watch_ids" ((lo i64) (hi i64)) -> i64)
(extern-leaf lib_count_downs "guard_count_downs" ((n i64) (acc i64)) -> i64)
(extern-leaf lib_self_on "guard_self_on" ((node i64) (lid i64)) -> i64)
(extern-leaf lib_node_up "guard_node_up" ((port i64)) -> i64)
(extern-leaf lib_take_num "guard_take_num" ((ms i64)) -> i64)
(extern-leaf lib_spawn_listen "guard_spawn_listen" ((port i64)) -> i64)
(extern-leaf lib_pool_len "guard_pool_len" () -> i64)
(extern-leaf lib_h_new "guard_h_new" () -> i64)
(extern-leaf lib_h_take "guard_h_take" ((h i64)) -> i64)
(extern-leaf lib_h_put "guard_h_put" ((h i64)) -> i64)
(extern-leaf lib_h_free "guard_h_free" ((h i64)) -> i64)

(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> c-ptr)
(extern-leaf c_create "pthread_create" ((id c-ptr) (attr c-ptr) (body c-ptr) (arg c-ptr)) -> i32)
(extern-leaf real_pthread_create ((id c-ptr) (attr c-ptr) (body c-ptr) (arg c-ptr)) -> i32)
(extern-leaf c_join "pthread_join" ((id u64) (result c-ptr)) -> void)
(extern-leaf c_barrier_init "pthread_barrier_init" ((b c-ptr) (attr c-ptr) (n u32)) -> i32)
(extern-leaf c_barrier_wait "pthread_barrier_wait" ((b c-ptr)) -> void)
(extern-leaf c_self "pthread_self" () -> u64)
(extern-leaf c_equal "pthread_equal" ((a u64) (b u64)) -> i32)
(extern-leaf c_yield "sched_yield" () -> void)
(extern-leaf c_usleep "usleep" ((us u32)) -> void)
(extern-leaf c_system "system" ((cmd c-ptr)) -> i32)
(extern-leaf c_abort "abort" () -> void)
(extern-leaf c_getpid "getpid" () -> i32)
(extern-leaf c_geteuid "geteuid" () -> u32)
(extern-leaf c_setrlimit "setrlimit" ((what i32) (rl c-ptr)) -> i32)
(extern-leaf c_getrlimit "getrlimit" ((what i32) (rl c-ptr)) -> i32)
(extern-leaf c_clock "clock_gettime" ((clock i32) (ts c-ptr)) -> void)
(extern-leaf c_readdir "readdir" ((d c-ptr)) -> c-ptr)
(extern-leaf c_closedir "closedir" ((d c-ptr)) -> void)
(extern-leaf c_atoi "atoi" ((s c-ptr)) -> i32)
(extern-leaf c_getcpu "sched_getcpu" () -> i32)
(extern-leaf c_setaffinity "sched_setaffinity" ((pid i32) (size u64) (set c-ptr)) -> i32)
(extern-leaf c_fork "fork" () -> i32)
(extern-leaf c_waitpid "waitpid" ((pid i32) (status c-ptr) (options i32)) -> i32)
(extern-leaf exit_process ((status i32)) -> void)
(extern-leaf pal_st_get ((i i64)) -> i64)
(extern-leaf pal_st_set ((i i64) (v i64)) -> i64)
(extern-leaf pal_st_inc ((i i64)) -> i64)
(extern-leaf pal_word ((a c-ptr) (off i64)) -> i64)
(extern-leaf pal_word_set ((a c-ptr) (off i64) (v i64)) -> void)
(extern-leaf pal_byte ((a c-ptr) (off i64)) -> i64)
(extern-leaf pal_byte_set ((a c-ptr) (off i64) (v i64)) -> void)
(extern-leaf pal_half ((a c-ptr)) -> i64)
(extern-leaf pal_mode_code ((a c-ptr)) -> i64)
(extern-leaf pal_say ((code i64) (a i64) (b i64) (c i64)) -> void)
(extern-leaf pal_client_cmd ((cli c-ptr) (port i64) (n i64) (sz i64) (k i64) (bg i64)) -> c-ptr)
(extern-leaf pal_lib_word ((code i64)) -> c-ptr)
(extern-leaf pal_verbose () -> i64)
(extern-leaf pal_opendir_task () -> c-ptr)

;; Shared words (lifecycle_state.als). The hook modes are 0 pass through, 1 fail the lister's
;; pthread_create, 2 let it succeed while a client sends, and 3 hold another thread's call for shutdown.
;; The hook mode word.
(def- w_mode () -> i64 (return 0))

;; How many lister calls the hook held.
(def- w_held () -> i64 (return 1))

;; The word that releases a held call and stops the poller.
(def- w_stop () -> i64 (return 2))

;; Whether the poller ever saw a node id.
(def- w_off_zero () -> i64 (return 3))

;; How many times the poller polled (self).
(def- w_polls () -> i64 (return 4))

;; The thread whose node-listen the hook holds.
(def- w_lister () -> i64 (return 5))

;; The suite's TCP client path.
(def- w_cli () -> i64 (return 6))

;; The port the held node-listen is trying.
(def- w_port () -> i64 (return 7))

;; The barrier a started thread reaches once it is up.
(def- w_up () -> i64 (return 8))

;; The barrier that lets a started thread go on.
(def- w_go () -> i64 (return 9))

;; How many actors the spawner managed to spawn.
(def- w_spawned () -> i64 (return 10))

;; Linux --lib records no argv, and without one node-listen finds no environment, so the host sets one.
;; Returns 0 when the library's words aren't there.
(def- use_env () -> i64
  (let ((argc c-ptr (call-leaf pal_lib_word 0))
        (argv c-ptr (call-leaf pal_lib_word 1))
        (none c-ptr (call-leaf c_calloc 1 8)))
    (if (or (= argc 0) (= argv 0) (= none 0)) (return 0))
    (call-leaf pal_word_set argc 0 0)
    (call-leaf pal_word_set argv 0 none)
    (return 1)))

;; ---- Threads ----

;; A barrier for two threads, or 0.
(def- barrier () -> c-ptr
  (let ((b c-ptr (call-leaf c_calloc 1 64)))
    (if (= b 0) (return 0))
    (if (!= (call-leaf c_barrier_init b 0 2) 0) (return 0))
    (return b)))

;; Makes both barriers. A mode that can't have them would hang at the first wait, so it says so instead.
(def- barriers () -> i64
  (call-leaf pal_st_set (call-leaf w_up) (call-leaf barrier))
  (call-leaf pal_st_set (call-leaf w_go) (call-leaf barrier))
  (return (if (and (!= (call-leaf pal_st_get (call-leaf w_up)) 0)
                (!= (call-leaf pal_st_get (call-leaf w_go)) 0)) 1 0)))

;; Starts body(arg) and returns the thread, or 0. The call goes through the hook below.
(def- start ((body c-ptr) (arg c-ptr)) -> u64
  (let ((cell c-ptr (call-leaf c_calloc 1 8)) (id u64 0))
    (if (= cell 0) (return 0))
    (if (= (call-leaf c_create cell 0 body arg) 0) (set! id (call-leaf pal_word cell 0)))
    (return id)))

;; Second library thread, which gives it actor id 3. It detaches unless arg asks it to just exit.
(def- watched ((exits c-ptr)) -> c-ptr
  (call-leaf lib_self_touch)
  (call-leaf c_barrier_wait (call-leaf pal_st_get (call-leaf w_up)))
  (call-leaf c_barrier_wait (call-leaf pal_st_get (call-leaf w_go)))
  (if (= exits 0) (let ((ignored i64 (call-leaf lib_detach))) (return 0)))
  (return 0))

;; Spawns actors as hard as it can once the main thread has taken the process slots away.
(def- spawner ((arg c-ptr)) -> c-ptr
  (call-leaf c_barrier_wait (call-leaf pal_st_get (call-leaf w_go)))
  (call-leaf pal_st_set (call-leaf w_spawned) (call-leaf lib_spawn_oks 4000 0))
  (let ((ignored i64 (call-leaf lib_detach))) (return 0)))

;; Second library thread, actor id 3, polling (self) until the main thread stops it.
(def- poller ((arg c-ptr)) -> c-ptr
  (while (= (call-leaf pal_st_get (call-leaf w_stop)) 0)
    (if (= (call-leaf lib_self_on 0 3) 0) (call-leaf pal_st_set (call-leaf w_off_zero) 1))
    (call-leaf pal_st_inc (call-leaf w_polls)))
  (let ((ignored i64 (call-leaf lib_detach))) (return arg)))

;; The poller of the guard run has no library to poll yet, so it isn't started there.
(const-ptr-table bodies ((leaf-addr watched) (leaf-addr spawner) (leaf-addr poller)))

;; ---- The pthread_create hook ----

;; Holds the lister's call: in good mode a client connects and sends first, and either way the poller gets
;; 2000 more turns before node-listen can return.
(def- hold_lister () -> void
  (call-leaf pal_st_inc (call-leaf w_held))
  (if (= (call-leaf pal_st_get (call-leaf w_mode)) 2)
    (progn
      ;; pal_client_cmd returns 0 for a too-long path, with nothing written; that ends the run here.
      (let ((cmd c-ptr (call-leaf pal_client_cmd (call-leaf pal_st_get (call-leaf w_cli)) (call-leaf pal_st_get (call-leaf w_port)) 1 0 0 1)))
        (if (= cmd 0) (call-leaf c_abort))
        (if (!= (call-leaf c_system cmd) 0) (call-leaf c_abort)))
      (call-leaf c_usleep 300000)))
  (let ((want i64 (+ (call-leaf pal_st_get (call-leaf w_polls)) 2000)))
    (while (< (call-leaf pal_st_get (call-leaf w_polls)) want) (call-leaf c_yield)))
  (return))

;; Every pthread_create of the program, the library's and this host's alike.
(def pal_wrap_pthread_create ((id c-ptr) (attr c-ptr) (body c-ptr) (arg c-ptr)) -> i32
  (let ((mode i64 (call-leaf pal_st_get (call-leaf w_mode)))
        (rc i64 11)
        (mine i64 0))
    (if (!= mode 1) (set! rc (call-leaf real_pthread_create id attr body arg)))
    (set! mine (call-leaf c_equal (call-leaf c_self) (call-leaf pal_st_get (call-leaf w_lister))))
    (if (and (= mode 3) (= mine 0))
      (progn
        (call-leaf pal_st_set (call-leaf w_held) 1)
        (while (= (call-leaf pal_st_get (call-leaf w_stop)) 0) (call-leaf c_yield))
        ;; node-listen returns well inside shutdown
        (call-leaf c_usleep 100000)
        (return rc)))
    (if (or (= mode 0) (= mode 3) (= mine 0)) (return rc))
    (call-leaf hold_lister)
    (return rc)))

;; ---- Modes. Each returns 0, 77 for its own skip, or what went wrong. ----

;; A watcher gets (down pid normal) when a monitored host thread detaches, and when it just exits.
(def- mode_down ((exits i64)) -> i64
  (let ((bad i64 0) (th u64 0))
    (if (!= (call-leaf lib_init) 0) (return 1))
    (call-leaf lib_self_touch)
    (if (= (call-leaf barriers) 0) (return 1))
    (set! th (call-leaf start (table-ref bodies 0) exits))
    (if (= th 0) (return 1))
    (call-leaf c_barrier_wait (call-leaf pal_st_get (call-leaf w_up)))
    (call-leaf lib_watch_ids 3 4)
    (if (!= (call-leaf lib_wait_down 20) -1) (set! bad (bit-or bad 2)))
    (call-leaf c_barrier_wait (call-leaf pal_st_get (call-leaf w_go)))
    (call-leaf c_join th 0)
    (if (!= (call-leaf lib_wait_down 2000) 1) (set! bad (bit-or bad 4)))
    (if (or (!= (call-leaf lib_detach) 0) (!= (call-leaf lib_shutdown) 0)) (set! bad (bit-or bad 8)))
    (return bad)))

;; Thread trim refuses a taken FFI handle, and works again once the handle is put back.
(def- mode_trim () -> i64
  (let ((bad i64 0) (h i64 0))
    (if (!= (call-leaf lib_init) 0) (return 1))
    (set! h (call-leaf lib_h_new))
    (if (< (call-leaf lib_trim) 0) (set! bad (bit-or bad 2)))
    (if (or (!= (call-leaf lib_h_take h) 3) (!= (call-leaf lib_trim) -1)) (set! bad (bit-or bad 4)))
    (if (or (!= (call-leaf lib_h_put h) 1) (< (call-leaf lib_trim) 0)) (set! bad (bit-or bad 8)))
    (if (or (!= (call-leaf lib_h_free h) 1) (!= (call-leaf lib_detach) 0)
          (!= (call-leaf lib_shutdown) 0))
      (set! bad (bit-or bad 16)))
    (return bad)))

;; An rlimit of cur and max.
(def- limit ((cur i64) (max i64)) -> c-ptr
  (let ((rl c-ptr (call-leaf c_calloc 1 16)))
    (if (!= rl 0) (progn (call-leaf pal_word_set rl 0 cur) (call-leaf pal_word_set rl 8 max)))
    (return rl)))

;; Every monitor on a failed spawn is answered: 60 rounds of monitors race 4000 spawns that can't start.
(def- mode_spawnfail () -> i64
  (let ((th u64 0) (r i64 0) (want i64 240000) (got i64 0))
    ;; RLIMIT_NPROC does not bind root
    (if (= (call-leaf c_geteuid) 0) (return 77))
    (if (!= (call-leaf lib_init) 0) (return 1))
    (call-leaf lib_self_touch)
    (if (= (call-leaf barriers) 0) (return 1))
    (call-leaf pal_st_set (call-leaf w_spawned) -1)
    (set! th (call-leaf start (table-ref bodies 1) 0))
    (if (= th 0) (return 1))
    (if (!= (call-leaf c_setrlimit 6 (call-leaf limit 1 1)) 0) (return 2))
    (call-leaf c_barrier_wait (call-leaf pal_st_get (call-leaf w_go)))
    (while (< r 60)
      (call-leaf lib_watch_ids 3 4003)
      (set! r (+ r 1)))
    (call-leaf c_join th 0)
    (set! got (call-leaf lib_count_downs want 0))
    (if (or (!= (call-leaf pal_st_get (call-leaf w_spawned)) 0) (!= got want))
      (call-leaf pal_say 1 (call-leaf pal_st_get (call-leaf w_spawned)) got want))
    (return (if (and (= (call-leaf pal_st_get (call-leaf w_spawned)) 0) (= got want)) 0 1))))

;; 64 monitors, then a detach that cannot map memory. Every down still arrives.
(def- mode_downoom () -> i64
  (let ((was c-ptr (call-leaf c_calloc 1 16)) (th u64 0) (i i64 0) (got i64 0))
    (if (!= (call-leaf lib_init) 0) (return 1))
    (call-leaf lib_self_touch)
    (if (= (call-leaf barriers) 0) (return 1))
    (set! th (call-leaf start (table-ref bodies 0) 0))
    (if (= th 0) (return 1))
    (call-leaf c_barrier_wait (call-leaf pal_st_get (call-leaf w_up)))
    (while (< i 64)
      (call-leaf lib_watch_ids 3 4)
      (set! i (+ i 1)))
    (if (or (= was 0) (!= (call-leaf c_getrlimit 9 was) 0)) (return 2))
    (if (!= (call-leaf c_setrlimit 9 (call-leaf limit 1 (call-leaf pal_word was 8))) 0) (return 2))
    (call-leaf c_barrier_wait (call-leaf pal_st_get (call-leaf w_go)))
    (call-leaf c_join th 0)
    (if (!= (call-leaf c_setrlimit 9 was) 0) (return 3))
    (set! got (call-leaf lib_count_downs 65 0))
    (if (!= got 64) (call-leaf pal_say 2 got 64 0))
    (return (if (= got 64) 0 1))))

;; A thread polling (self) while pthread_create fails inside node-listen never sees a node id, and a frame
;; sent before node-listen returns from a good pthread_create is delivered.
(def- mode_listenrace () -> i64
  (let ((bad i64 0) (th u64 0) (i i64 0) (port i64 0))
    (if (!= (call-leaf lib_init) 0) (return 1))
    (call-leaf lib_self_touch)
    (if (= (call-leaf use_env) 0) (return 2))
    (call-leaf pal_st_set (call-leaf w_lister) (call-leaf c_self))
    (set! port (+ 32000 (mod (call-leaf c_getpid) 700)))
    (set! th (call-leaf start (table-ref bodies 2) 0))
    (if (= th 0) (return 2))
    (while (< (call-leaf pal_st_get (call-leaf w_polls)) 10) (call-leaf c_yield))
    ;; a taken port fails before pthread_create, so try the next one
    (call-leaf pal_st_set (call-leaf w_mode) 1)
    (while (and (< i 50) (= (call-leaf pal_st_get (call-leaf w_held)) 0))
      (set! port (+ port 1))
      (call-leaf pal_st_set (call-leaf w_port) port)
      (if (!= (call-leaf lib_node_up port) 0) (set! bad (bit-or bad 4)))
      (set! i (+ i 1)))
    (if (!= (call-leaf pal_st_get (call-leaf w_held)) 1) (set! bad (bit-or bad 8)))
    (if (or (!= (call-leaf pal_st_get (call-leaf w_off_zero)) 0) (= (call-leaf lib_self_on 0 2) 0))
      (set! bad (bit-or bad 16)))
    (call-leaf pal_st_set (call-leaf w_mode) 2)
    (if (or (!= (call-leaf lib_node_up port) 1) (!= (call-leaf pal_st_get (call-leaf w_held)) 2))
      (set! bad (bit-or bad 32)))
    (call-leaf pal_st_set (call-leaf w_mode) 0)
    (if (!= (call-leaf lib_take_num 5000) 1) (set! bad (bit-or bad 64)))
    (if (= (call-leaf lib_self_on 7 2) 0) (set! bad (bit-or bad 128)))
    (call-leaf pal_st_set (call-leaf w_stop) 1)
    (call-leaf c_join th 0)
    (if (!= bad 0)
      (call-leaf pal_say 3 bad (call-leaf pal_st_get (call-leaf w_held))
        (call-leaf pal_st_get (call-leaf w_polls))))
    (return (if (= bad 0) 0 1))))

;; Shuts the library down with the hook released at the same moment, and times it. A thread that shutdown
;; can't stop takes its 5 s limit, so anything over 3 s is a failure.
(def- timed_shutdown () -> i64
  (let ((a c-ptr (call-leaf c_calloc 1 16)) (b c-ptr (call-leaf c_calloc 1 16)) (rc i64 0) (ms i64 0))
    (if (or (= a 0) (= b 0) (!= (call-leaf lib_detach) 0)) (return 2))
    (call-leaf c_clock 1 a)
    (call-leaf pal_st_set (call-leaf w_stop) 1)
    (set! rc (call-leaf lib_shutdown))
    (call-leaf c_clock 1 b)
    (set! ms (+ (* (- (call-leaf pal_word b 0) (call-leaf pal_word a 0)) 1000)
                (/ (- (call-leaf pal_word b 8) (call-leaf pal_word a 8)) 1000000)))
    (if (or (!= (call-leaf pal_verbose) 0) (!= rc 0) (> ms 3000))
      (call-leaf pal_say 4 rc ms 0))
    (return (if (and (= rc 0) (<= ms 3000)) 0 1))))

;; Shutdown stops a connection reader that waits because 4096 unread one-byte frames already fill its
;; 16 MiB cap. rt_remote_pend counts the bytes queued so far.
(def- mode_stopflood () -> i64
  (let ((port i64 (+ 32400 (mod (call-leaf c_getpid) 300))) (up i64 0) (i i64 0) (pend c-ptr 0) (cmd c-ptr 0))
    (if (!= (call-leaf lib_init) 0) (return 1))
    (call-leaf lib_self_touch)
    (if (= (call-leaf use_env) 0) (return 2))
    (while (and (< i 50) (= up 0))
      (set! port (+ port 1))
      (set! up (call-leaf lib_node_up port))
      (set! i (+ i 1)))
    (set! pend (call-leaf pal_lib_word 2))
    ;; A too-long client path returns 0 with nothing written behind the buffer; that is an error here.
    (if (or (= up 0) (= pend 0)) (return 2))
    (set! cmd (call-leaf pal_client_cmd (call-leaf pal_st_get (call-leaf w_cli)) port 0 1 4097 0))
    (if (or (= cmd 0) (!= (call-leaf c_system cmd) 0)) (return 2))
    (set! i 0)
    (while (and (< i 5000) (< (call-leaf pal_word pend 0) 16777216))
      (call-leaf c_usleep 1000)
      (set! i (+ i 1)))
    (if (!= (call-leaf pal_word pend 0) 16777216) (return 3))
    ;; let the reader take the last header and start to wait
    (call-leaf c_usleep 50000)
    (return (call-leaf timed_shutdown))))

;; Shutdown stops an accept thread whose node-listen is still running in a spawned actor.
(def- mode_stoplisten () -> i64
  ;; < 30000: below the 32768 ephemeral start
  (let ((port i64 (+ 29500 (mod (call-leaf c_getpid) 400))) (i i64 0) (j i64 0))
    (if (!= (call-leaf lib_init) 0) (return 1))
    (call-leaf lib_self_touch)
    (if (= (call-leaf use_env) 0) (return 2))
    (call-leaf pal_st_set (call-leaf w_lister) (call-leaf c_self))
    (call-leaf pal_st_set (call-leaf w_mode) 3)
    (while (and (< i 50) (= (call-leaf pal_st_get (call-leaf w_held)) 0))
      ;; a taken port ends this actor early, but the loop already scans the next port
      (call-leaf lib_spawn_listen port)
      (set! port (+ port 1))
      (set! j 0)
      (while (and (< j 200) (= (call-leaf pal_st_get (call-leaf w_held)) 0))
        (call-leaf c_usleep 1000)
        (set! j (+ j 1)))
      (set! i (+ i 1)))
    (return (if (!= (call-leaf pal_st_get (call-leaf w_held)) 0) (call-leaf timed_shutdown) 2))))

;; Puts every thread of the process on one processor, and returns how many there were besides this one,
;; or -1. A worker then often leaves its spin or futex wait only after others were joined, and still reads
;; the hot words in worker 1's mapping.
(def- pin_threads () -> i64
  (let ((set c-ptr (call-leaf c_calloc 1 128)) (d c-ptr 0) (e c-ptr 1) (helpers i64 0) (cpu i64 0))
    (if (= set 0) (return -1))
    (set! cpu (call-leaf c_getcpu))
    ;; cpu_set_t is 128 bytes, so a cpu outside 0..1023 is ignored instead of writing past it.
    (if (or (< cpu 0) (>= cpu 1024)) (return -1))
    (call-leaf pal_byte_set set (/ cpu 8) (shl 1 (mod cpu 8)))
    (set! d (call-leaf pal_opendir_task))
    (if (= d 0) (return -1))
    (while (!= e 0)
      (set! e (call-leaf c_readdir d))
      (if (and (!= e 0) (!= (call-leaf pal_byte e 19) 46))
        (let ((tid i64 (call-leaf c_atoi (+ e 19))))
          (if (!= (call-leaf c_setaffinity tid 128 set) 0) (return -2))
          (if (!= tid (call-leaf c_getpid)) (set! helpers (+ helpers 1))))))
    (call-leaf c_closedir d)
    (return helpers)))

;; One shutdown of a pool that has just run. 77 when the pool had one worker, which cannot outlive another.
(def- stop_child () -> i64
  (let ((helpers i64 0))
    (if (or (!= (call-leaf lib_init) 0) (!= (call-leaf lib_pool_len) 8) (!= (call-leaf lib_detach) 0))
      (return 1))
    (set! helpers (call-leaf pin_threads))
    (if (= helpers -1) (return 2))
    (if (= helpers -2) (return 4))
    (if (!= (call-leaf lib_shutdown) 0) (return 3))
    (return (if (>= helpers 2) 0 77))))

;; Shutdown frees worker 1, whose mapping holds the shared pool words, only after every other worker has
;; exited. 60 processes, because the race needs a worker to be late.
(def- mode_stoppool () -> i64
  (let ((bad i64 0)
        (few i64 0)
        (last i64 0)
        (i i64 0)
        (cell c-ptr (call-leaf c_calloc 1 8)))
    (if (= cell 0) (return 2))
    (while (< i 60)
      (let ((p i64 (call-leaf c_fork)) (st i64 0))
        (if (= p 0) (call-leaf exit_process (call-leaf stop_child)))
        (if (or (< p 0) (!= (call-leaf c_waitpid p cell 0) p)) (return 2))
        (set! st (call-leaf pal_half cell))
        (cond
          ;; WIFEXITED with status 77
          ((and (= (bit-and st 127) 0) (= (bit-and (shr st 8) 255) 77)) (set! few (+ few 1)))
          ((!= st 0) (progn (set! bad (+ bad 1)) (set! last st)))))
      (set! i (+ i 1)))
    (if (!= bad 0) (call-leaf pal_say 5 bad 60 last))
    (return
      (cond
        ((!= bad 0) 1)
        ((!= few 0) 77)
        (t 0)))))

;; Calls every export once, so that losing a register in any guard ends this run in that guard's trap.
;; Results that a mode already checks properly aren't checked again here, and the calls that would wait
;; ask for no wait: what this run has to show is that the program reaches each guard.
(def- mode_guards () -> i64
  (let ((h i64 0) (port i64 (+ 31000 (mod (call-leaf c_getpid) 500))) (up i64 0) (i i64 0))
    (if (!= (call-leaf lib_init) 0) (return 1))
    (call-leaf lib_self_touch)
    (if (= (call-leaf use_env) 0) (return 2))
    (call-leaf lib_watch_ids 3 4)
    (call-leaf lib_wait_down 20)
    (call-leaf lib_count_downs 0 0)
    (call-leaf lib_spawn_oks 1 0)
    (set! h (call-leaf lib_h_new))
    (call-leaf lib_h_take h)
    (call-leaf lib_h_put h)
    (call-leaf lib_trim)
    (call-leaf lib_h_free h)
    (if (!= (call-leaf lib_pool_len) 8) (return 3))
    (call-leaf lib_self_on 0 2)
    (while (and (< i 50) (= up 0))
      (set! port (+ port 1))
      (set! up (call-leaf lib_node_up port))
      (set! i (+ i 1)))
    (if (= up 0) (return 4))
    ;; the node is up already, so this actor's listen is refused and it ends
    (call-leaf lib_spawn_listen port)
    (call-leaf lib_take_num 10)
    (if (!= (call-leaf lib_detach) 0) (return 5))
    (return (if (= (call-leaf lib_shutdown) 0) 0 6))))

;; The mode a names, or 99. lifecycle_mem.als holds the names and their codes.
(def- run_mode ((a c-ptr)) -> i64
  (let ((code i64 (call-leaf pal_mode_code a)))
    (cond
      ((= code 1) (return (call-leaf mode_listenrace)))
      ((= code 2) (return (call-leaf mode_stoplisten)))
      ((= code 3) (return (call-leaf mode_stopflood)))
      ((= code 4) (return (call-leaf mode_stoppool)))
      ((= code 5) (return (call-leaf mode_down 0)))
      ((= code 6) (return (call-leaf mode_down 1)))
      ((= code 7) (return (call-leaf mode_trim)))
      ((= code 8) (return (call-leaf mode_spawnfail)))
      ((= code 9) (return (call-leaf mode_downoom))))
    (return 99)))

;; Entry of the program: a mode and the suite's TCP client, or nothing for the guard run.
(def pal_host_main ((argc i32) (argv c-ptr)) -> i32
  (if (<= argc 1) (return (call-leaf mode_guards)))
  (if (> argc 2) (call-leaf pal_st_set (call-leaf w_cli) (call-leaf pal_word argv 16)))
  (return (call-leaf run_mode (call-leaf pal_word argv 8))))
