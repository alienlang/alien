;;; tests/multi_target/hosts_par/init_retry_host.als -- freestanding host of the --lib module whose top level
;;; monitors its own actor 8 times and then recurses too deep for a small stack. The suite builds that module
;;; in tests/multi_target/par_actor_lifecycle_test.aln. Every call into it goes through a register guard of
;;; lib/ml/cabi_callee_guard.aln, so a callee-saved register or the stack pointer lost in any one of them
;;; traps here, and the suite also loses each register in turn to show that this run reaches every guard.
;;;
;;; Two failed inits on a 256 KiB stack come first, then a good one on the main thread. The failed ones must
;;; leave monitor usable: the freed perm slabs stay unmapped on purpose, because a rollback that left a
;;; watcher pointing into one of them would fault rather than quietly work.
;;;
;;; Linux numbers, the same on x86-64 and AArch64: MAP_PRIVATE 2 and MAP_ANONYMOUS 32, with PROT_NONE 0.
;;; pthread_attr_t takes 56 bytes on x86-64 and 64 bytes on AArch64, so an attribute gets 128 bytes.

(extern-leaf lib_init "guard_alien_lib_init" () -> i32)
(extern-leaf lib_detach "guard_alien_lib_thread_detach" () -> i32)
(extern-leaf lib_shutdown "guard_alien_lib_shutdown" () -> i32)
(extern-leaf lib_watch_self "guard_watch_self" ((n i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> c-ptr)
(extern-leaf c_create "pthread_create" ((id c-ptr) (attr c-ptr) (body c-ptr) (arg c-ptr)) -> i32)
(extern-leaf c_join "pthread_join" ((id u64) (result c-ptr)) -> void)
(extern-leaf c_attr_init "pthread_attr_init" ((a c-ptr)) -> i32)
(extern-leaf c_attr_stack "pthread_attr_setstacksize" ((a c-ptr) (size u64)) -> i32)
(extern-leaf pal_word ((a c-ptr) (off i64)) -> i64)
(extern-leaf pal_word_set ((a c-ptr) (off i64) (v i64)) -> void)
(extern-leaf c_mmap "mmap" ((addr i64) (size i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64)

;; A thread with a stack too small for the module's top level. Its init result goes in the cell it was given.
(def- small ((cell c-ptr)) -> c-ptr
  (call-leaf pal_word_set cell 0 (call-leaf lib_init))
  (return 0))

(const-ptr-table bodies ((leaf-addr small)))

;; One failed init, with the freed perm slabs kept unmapped afterwards. Returns 0, or 2 when the init
;; succeeded on a small stack or the thread couldn't start at all.
(def- failed_init () -> i64
  (let ((attr c-ptr (call-leaf c_calloc 1 128)) (cell c-ptr (call-leaf c_calloc 1 8))
        (id c-ptr (call-leaf c_calloc 1 8)) (j i64 0))
    (if (or (= attr 0) (= cell 0) (= id 0)) (return 2))
    (if (!= (call-leaf c_attr_init attr) 0) (return 2))
    (if (!= (call-leaf c_attr_stack attr 262144) 0) (return 2))
    (if (!= (call-leaf c_create id attr (table-ref bodies 0) cell) 0) (return 2))
    (call-leaf c_join (call-leaf pal_word id 0) 0)
    (if (= (call-leaf pal_word cell 0) 0) (return 2))
    ;; keep the freed perm slabs unmapped
    (while (< j 64)
      (call-leaf c_mmap 0 65536 0 34 -1 0)
      (set! j (+ j 1)))
    (return 0)))

;; Entry of the program. Monitor works after a failed and retried alien_lib_init.
(def pal_retry_main () -> i32
  (let ((i i64 0))
    (while (< i 2)
      (if (!= (call-leaf failed_init) 0) (return 2))
      (set! i (+ i 1)))
    (if (!= (call-leaf lib_init) 0) (return 3))
    (if (!= (call-leaf lib_watch_self 100) 1) (return 4))
    (if (!= (call-leaf lib_detach) 0) (return 5))
    (return (if (!= (call-leaf lib_shutdown) 0) 5 0))))
