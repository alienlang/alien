;;; The preload shim that holds a snapshot writer between its last generation check and the publish the
;;; VMM then consumes, so run_os_desktop_hw_kvm_test.aln can land a SAK in exactly that gap.
;;;
;;; The suite builds it with lib/devtools_mods/abi_thunks.aln, which supplies what Typed Alien-S hasn't
;;; got: hooks named fsync and pthread_mutex_lock that enter here with an index, a call through a
;;; pointer, the symbol names, and a thread-local word. The word has to be thread-local, because the
;;; main thread takes mutexes while the writer is between the two calls, and a process-wide flag would
;;; delay the wrong thread and spend the one shot.
;;;
;;; A thread that syncs a directory arms itself. Its next mutex lock writes the exact marker
;;; "sal-hook-armed\n" to the file SAL_MARK names, sleeps 600 ms, and only then takes the lock.
;;; Writing known bytes (rather than leaving an empty file) lets the suite tell this shim's marker
;;; from a stray file. Everything else goes straight to the
;;; next library's function. Leaves have no unwind tables, so this would be wrong in a program that
;;; cancels threads; the VMM never does.
;;;
;;; The struct stat layout is x86-64 Linux's, which is the only host the desktop VMM runs on:
;;; 144 bytes, with st_mode at 24. check_uapi_pins.aln pins the same numbers against the host headers.

(extern-c c-dlsym ((handle i64) (name i64)) -> i64 "dlsym")
(extern-c c-fstat ((fd i32) (st c-ptr)) -> i32 "fstat")
(extern-c c-getenv ((name i64)) -> i64 "getenv")
(extern-c c-open ((path i64) (flags i32) (mode i32)) -> i32 "open" :variadic 2)
(extern-c c-close ((fd i32)) -> i32 "close")
(extern-c c-write ((fd i32) (buf i64) (n i64)) -> i64 "write")
(extern-c c-usleep ((usec i32)) -> i32 "usleep")
;; Calls fn with six argument words. The words a shorter function doesn't expect are harmless.
(extern-leaf sal_call ((fn i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
;; Address of name i: the two hooked symbols, then SAL_MARK and the marker bytes.
(extern-leaf sal_name ((i i64)) -> i64)
;; Address of this thread's own armed word, which starts at zero.
(extern-leaf sal_tls () -> i64)

(static-buf sal_real 16 :align 16)

;; Typed views of an address a thunk handed over.
(def- words ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))

;; This thread's armed word.
(def- armed () -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf words (call-leaf sal_tls)) (return (ptr-load-u64 a z))))

;; Arms or disarms this thread.
(def- set-armed ((v i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf words (call-leaf sal_tls)) (ptr-put-u64! a z v) (return 0)))

;; The next library's function for hook i, found once. Two threads racing here store the same address,
;; and the atomic pair keeps either of them from seeing half of it.
(def- real ((i i64)) -> i64
  (let ((fn i64 (atomic-load-u64 sal_real (* i 8) :acquire)))
    (if (= fn 0)
      (progn
        (set! fn (c-dlsym -1 (call-leaf sal_name i)))
        (if (!= fn 0) (atomic-store-u64! sal_real (* i 8) fn :release))))
    (return fn)))

;; fsync, then arm this thread when the descriptor was a directory. S_IFMT is 0170000 and S_IFDIR
;; 0040000.
(def- fsync-hook ((fn i64) (fd i64)) -> i64
  (local-buf st 144)
  (let ((rc i64 (call-leaf sal_call fn fd 0 0 0 0 0)))
    (if (and (= rc 0) (= (c-fstat fd st) 0) (= (bit-and (load-u32 st 24) 61440) 16384))
      (call-leaf set-armed 1))
    (return rc)))

;; pthread_mutex_lock, delayed once on an armed thread. The marker goes out first, so the client knows
;; the writer is inside the gap before it sends the SAK. O_WRONLY|O_CREAT|O_TRUNC is 577, the mode is
;; 0600, and the marker is 15 bytes. Truncating keeps a reused marker path from keeping stale bytes.
(def- lock-hook ((fn i64) (m i64)) -> i64
  (if (!= (call-leaf armed) 0)
    (progn
      (call-leaf set-armed 0)
      (let ((mk i64 (c-getenv (call-leaf sal_name 2))))
        (if (!= mk 0)
          (let ((f i64 (c-open mk 577 384)))
            (if (>= f 0) (progn (c-write f (call-leaf sal_name 3) 15) (c-close f))))))
      (c-usleep 600000)))
  (return (call-leaf sal_call fn m 0 0 0 0 0)))

;; Hook i, where 0 is fsync and 1 is pthread_mutex_lock. Both take one argument, in a0. Without a
;; next library there's nothing to forward to, so the call fails rather than jumping to null.
(def sal_hook ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (ra i64) (i i64)) -> i64
  (let ((fn i64 (call-leaf real i)))
    (if (= fn 0) (return -1))
    (if (= i 0) (return (call-leaf fsync-hook fn a0)))
    (return (call-leaf lock-hook fn a0))))
