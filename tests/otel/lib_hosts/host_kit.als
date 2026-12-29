;;; tests/otel/lib_hosts/host_kit.als -- What the native hosts of the --lib --otel suites share: memory words, a gate that
;;; holds one thread until the main thread lets it go, child processes and one line of output. The hosts import these
;;; leaves, so that no host keeps static data next to memory from malloc, which the IR verifier would refuse.

(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> c-ptr)
(extern-leaf c_malloc "malloc" ((n u64)) -> c-ptr)
(extern-leaf c_free "free" ((p c-ptr)) -> void)
(extern-leaf c_write "write" ((fd i32) (p c-ptr) (n u64)) -> i64)
(extern-leaf c_waitpid "waitpid" ((pid i32) (status c-ptr) (options i32)) -> i32)
(extern-leaf c_thread_create "pthread_create" ((id c-ptr) (attr c-ptr) (body c-ptr) (arg c-ptr)) -> i32)
(extern-leaf c_thread_join "pthread_join" ((id u64) (result c-ptr)) -> i32)
(extern-leaf c_mutex_init "pthread_mutex_init" ((m c-ptr) (attr c-ptr)) -> i32)
(extern-leaf c_mutex_lock "pthread_mutex_lock" ((m c-ptr)) -> void)
(extern-leaf c_mutex_unlock "pthread_mutex_unlock" ((m c-ptr)) -> void)
(extern-leaf c_cond_init "pthread_cond_init" ((c c-ptr) (attr c-ptr)) -> i32)
(extern-leaf c_cond_wait "pthread_cond_wait" ((c c-ptr) (m c-ptr)) -> void)
(extern-leaf c_cond_signal "pthread_cond_signal" ((c c-ptr)) -> void)
(extern-leaf c_syscall "syscall" ((nr i64) (a i64) (b i64)) -> i64)
(extern-leaf c_uname "uname" ((p c-ptr)) -> i32)

;; ---- Memory ----

(def- words ((a c-ptr)) -> (ptr i64 mut) (return (ptr-cast a (ptr i64 mut))))
(def- halves ((a c-ptr)) -> (ptr u32 mut) (return (ptr-cast a (ptr u32 mut))))
(def- chars ((a c-ptr)) -> (ptr u8 mut) (return (ptr-cast a (ptr u8 mut))))

;; The 64-bit word off bytes behind a.
(def kit_word ((a c-ptr) (off i64)) -> i64
  (let ((p (ptr i64 mut) (call-leaf words (+ a off)))) (return (ptr-load-i64 p 0))))
(def kit_word_set ((a c-ptr) (off i64) (v i64)) -> void
  (let ((p (ptr i64 mut) (call-leaf words (+ a off)))) (ptr-put-i64! p 0 v))
  (return))

;; 1 on AArch64 (the machine field of utsname starts with "aarc"), else 0. Only a positive identification
;; counts: when uname itself fails the caller keeps the x86-64 path. Compares single bytes: a word load needs
;; an 8-aligned address and 260 is not one.
(def kit_aarch64 () -> i64
  (let ((uts c-ptr (call-leaf c_calloc 1 390)))
    (if (= uts 0) (return 0))
    (if (!= (call-leaf c_uname uts) 0) (progn (call-leaf c_free uts) (return 0)))
    (let ((p (ptr u8 mut) (call-leaf chars (+ uts 260)))
          (ok i64 0))
      (if (and (= (ptr-load-u8 p 0) 97)
            (= (ptr-load-u8 p 1) 97)
            (= (ptr-load-u8 p 2) 114)
            (= (ptr-load-u8 p 3) 99))
        (set! ok 1))
      (call-leaf c_free uts)
      (return ok))))

;; ---- Threads ----

;; A gate is a mutex, a condition variable, two flags and a word for its owner. Mutexes take 40 bytes on x86-64 and 48 on AArch64.
(struct-layout Gate (mutex (array u8 64)) (cond (array u8 64)) (ready i64) (done i64) (word i64))

;; A closed gate that no thread holds yet, or 0. The caller frees it.
(def kit_gate () -> c-ptr
  (let ((g c-ptr (call-leaf c_calloc 1 (sizeof Gate))))
    (if (= g 0) (return 0))
    (if (!= (call-leaf c_mutex_init g 0) 0) (return 0))
    (if (!= (call-leaf c_cond_init (+ g (offsetof Gate cond)) 0) 0) (return 0))
    (return g)))

;; Sets flag off of the gate and wakes the other side. The caller has the mutex.
(def- raise ((g c-ptr) (off i64)) -> void
  (call-leaf kit_word_set g off 1)
  (call-leaf c_cond_signal (+ g (offsetof Gate cond)))
  (return))

;; Sleeps until flag off of the gate is set. The caller has the mutex.
(def- wait ((g c-ptr) (off i64)) -> void
  (while (= (call-leaf kit_word g off) 0) (call-leaf c_cond_wait (+ g (offsetof Gate cond)) g))
  (return))

;; Thread side: reports that the thread is here, and returns when the main thread opens the gate.
(def kit_gate_hold ((g c-ptr)) -> void
  (call-leaf c_mutex_lock g)
  (call-leaf raise g (offsetof Gate ready))
  (call-leaf wait g (offsetof Gate done))
  (call-leaf c_mutex_unlock g)
  (return))

;; Main side: returns when a thread holds the gate.
(def kit_gate_await ((g c-ptr)) -> void
  (call-leaf c_mutex_lock g)
  (call-leaf wait g (offsetof Gate ready))
  (call-leaf c_mutex_unlock g)
  (return))

;; Main side: lets the thread go.
(def kit_gate_open ((g c-ptr)) -> void
  (call-leaf c_mutex_lock g)
  (call-leaf raise g (offsetof Gate done))
  (call-leaf c_mutex_unlock g)
  (return))

;; Starts body(arg) and returns the thread, or 0.
(def kit_start ((body c-ptr) (arg c-ptr)) -> u64
  (let ((cell c-ptr (call-leaf c_calloc 1 8)) (id u64 0))
    (if (= cell 0) (return 0))
    (if (= (call-leaf c_thread_create cell 0 body arg) 0) (set! id (call-leaf kit_word cell 0)))
    (call-leaf c_free cell)
    (return id)))

;; Returns 1 when the thread has ended.
(def kit_join ((id u64)) -> i64
  (return (if (= (call-leaf c_thread_join id 0) 0) 1 0)))

;; Ends a forked child with status, async-signal-safe: exit_group through libc syscall(2), whose number is
;; per architecture (231 on x86-64, 94 on AArch64). Never exit or quick_exit after fork: they flush stdio and
;; run atexit handlers while other threads of the address space are still alive.
(def kit__exit ((status i32)) -> void
  (let ((nr i64 231))
    (if (= (call-leaf kit_aarch64) 1) (set! nr 94))
    (call-leaf c_syscall nr status 0)
    (call-leaf c_syscall nr 1 0))
  (return))

;; ---- Children ----

;; Waits for the child and returns 1 when it exited with status 0. Its exit status and the signal that ended it are both in the
;; low 16 bits of the word that waitpid fills in, which holds 1 before.
(def kit_child_ok ((pid i32)) -> i64
  (let ((cell c-ptr (call-leaf c_malloc 4)) (ok i64 0))
    (if (or (<= pid 0) (= cell 0)) (return 0))
    (let ((p (ptr u32 mut) (call-leaf halves cell)))
      (ptr-put-u32! p 0 1)
      (if (= (call-leaf c_waitpid pid cell 0) pid)
        (if (= (bit-and (ptr-load-u32 p 0) 65535) 0) (set! ok 1))))
    (call-leaf c_free cell)
    (return ok)))

;; ---- Output ----

(def- put-char ((to c-ptr) (c i64)) -> c-ptr
  (let ((p (ptr u8 mut) (call-leaf chars to))) (ptr-put-u8! p 0 c))
  (return (+ to 1)))
(def- put-text ((to c-ptr) (s (slice u8))) -> c-ptr
  (let ((end c-ptr to) (i i64 0))
    (while (< i (len s)) (set! end (call-leaf put-char end (at s i))) (set! i (+ i 1)))
    (return end)))
(def- put-decimal ((to c-ptr) (v i64)) -> c-ptr
  (let ((end c-ptr to) (u i64 (if (< v 0) (neg v) v)) (d i64 1))
    (if (< v 0) (set! end (call-leaf put-char end 45)))
    (while (u>= (udiv u d) 10) (set! d (* d 10)))
    (while (> d 0) (set! end (call-leaf put-char end (+ 48 (urem (udiv u d) 10)))) (set! d (udiv d 10)))
    (return end)))

;; Writes "LIB_OTEL_OK cnt=N" to stdout when ok is 1, or "cnt=N" to stderr. Returns 1 when the line was written.
(def kit_say_count ((ok i64) (n i64)) -> i64
  (let ((line c-ptr (call-leaf c_malloc 64)) (end c-ptr 0) (done i64 0))
    (if (= line 0) (return 0))
    (set! end line)
    (if (= ok 1) (set! end (call-leaf put-text end (bytes "LIB_OTEL_OK "))))
    (set! end (call-leaf put-char (call-leaf put-decimal (call-leaf put-text end (bytes "cnt=")) n) 10))
    (if (= (call-leaf c_write (if (= ok 1) 1 2) line (- end line)) (- end line)) (set! done 1))
    (call-leaf c_free line)
    (return done)))
