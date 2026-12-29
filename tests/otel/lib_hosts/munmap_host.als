;;; tests/otel/lib_hosts/munmap_host.als -- Native host whose failed alien_lib_init can't give back its shard (200,704 bytes) and extents
;;; (65,536 bytes), because every munmap of these lengths fails. The library must keep them on its books, use them after the next
;;; init, and give them back in a forked child and at shutdown, once munmap works again.

(extern-leaf lib_init "c_alien_lib_init" () -> i32)
(extern-leaf lib_thread_detach "c_alien_lib_thread_detach" () -> i32)
(extern-leaf lib_shutdown "c_alien_lib_shutdown" () -> i32)
(extern-leaf lib_after_fork "c_alien_otel_after_fork" () -> i64)
(extern-leaf rb_budget_chk () -> i64)
(extern-leaf rb_alloc_chk () -> i64)

(extern-leaf c_munmap "munmap" ((a i64) (n i64)) -> i32)
(extern-leaf c_fork "fork" () -> i32)
(extern-leaf kit__exit ((status i32)) -> void)
(extern-leaf kit_child_ok ((pid i32)) -> i64)
(extern-leaf cell_get ((i i64)) -> i64)
(extern-leaf cell_set ((i i64) (v i64)) -> void)
(extern-leaf cell_count ((i i64)) -> i64)
(extern-leaf trap_arg0 ((uc c-ptr)) -> i64)
(extern-leaf trap_arg1 ((uc c-ptr)) -> i64)
(extern-leaf trap_result ((uc c-ptr) (v i64)) -> void)
(extern-leaf trap_munmap ((handler c-ptr) (len0 i64) (len1 i64) (len2 i64) (len3 i64)) -> i64)

;; Shared words: 0 the library should fail to start, 1 calls for the shard, 2 calls for extents, 3 refuse such calls.
(def host_fail_init () -> i64 (return (call-leaf cell_get 0)))

;; Unmaps [a, a+n) in two calls with other lengths, which the filter lets through. Returns 0 or -EPERM.
(def- unmap-parts ((a i64) (n i64) (first i64)) -> i64
  (let ((r1 i64 (call-leaf c_munmap a first)) (r2 i64 (call-leaf c_munmap (+ a first) (- n first))))
    (return (if (and (= r1 0) (= r2 0)) 0 -1))))

;; SIGSYS handler: counts the call, then refuses it with -EPERM or makes it. Another length gets -ENOSYS.
(def- on_munmap ((sig i32) (info c-ptr) (uc c-ptr)) -> void
  (let ((a i64 (call-leaf trap_arg0 uc)) (n i64 (call-leaf trap_arg1 uc)) (r i64 -38))
    (if (= n 200704) (progn (call-leaf cell_count 1) (set! r (if (= (call-leaf cell_get 3) 1) -1 (call-leaf unmap-parts a n 4096)))))
    (if (= n 65536) (progn (call-leaf cell_count 2) (set! r (if (= (call-leaf cell_get 3) 1) -1 (call-leaf unmap-parts a n 32768)))))
    (call-leaf trap_result uc r))
  (return))
(const-ptr-table handlers ((leaf-addr on_munmap)))

;; Forked child: gives back the extents and records a span. Returns its exit status.
(def- child-run () -> i64
  (if (!= (call-leaf lib_after_fork) 0) (return 10))
  (if (< (call-leaf cell_get 2) 2) (return 11))
  (return (if (= (call-leaf rb_alloc_chk) 1) 0 12)))

;; Entry of the program. Returns 0, 77 without seccomp, or the number of the first check that failed.
(def host_main () -> i32
  (call-leaf cell_set 0 1)
  (call-leaf cell_set 3 1)
  ;; trap_munmap answers 1 on success, 0 without kernel filters, or the 77 skip sentinel on AArch64.
  (if (!= (call-leaf trap_munmap (table-ref handlers 0) 200704 65536 65536 65536) 1) (return 77))
  (if (= (call-leaf lib_init) 0) (return 1))
  (if (or (< (call-leaf cell_get 1) 1) (< (call-leaf cell_get 2) 2)) (return 2))
  (call-leaf cell_set 0 0)
  (if (!= (call-leaf lib_init) 0) (return 3))
  (if (!= (call-leaf rb_budget_chk) 1) (return 4))
  (call-leaf cell_set 3 0)
  (call-leaf cell_set 2 0)
  (let ((pid i64 (call-leaf c_fork)))
    (if (= pid 0) (call-leaf kit__exit (call-leaf child-run)))
    (if (= (call-leaf kit_child_ok pid) 0) (return 5)))
  (if (!= (call-leaf lib_thread_detach) 0) (return 6))
  (if (!= (call-leaf lib_shutdown) 0) (return 7))
  (return (if (< (call-leaf cell_get 2) 2) 8 0)))
