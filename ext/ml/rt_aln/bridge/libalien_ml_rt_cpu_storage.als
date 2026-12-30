;;; Freestanding Typed Alien-S diagnostic for the CPU ML bridge.
;;;
;;; The Shampoo registry diagnostic lives here, apart from the core storage leaf, because
;;; only the CPU library exports it. A teardown test may call it from a fresh host thread
;;; before any session or after disposal, and it must never attach the hosted runtime:
;;; alien_lib_shutdown still succeeds right after it with no thread to detach.
(extern-c root-load () -> i64 "ml_bridge_root_load")
(extern-c c-getpid () -> i32 "getpid")
(extern-c c-yield () -> i32 "sched_yield")

;; Views one bridge heap block as words. The registry keeps its lock and PID in the first
;; two words and 64 session pointers from word 6; a session keeps its Shampoo count in
;; word 10, apart from pinned blocks, so reading it stays O(1) per session.
(def- words ((p c-ptr)) -> (ptr u64 mut)
  (return (ptr-cast p (ptr u64 mut))))

;; The registry lock as the 32-bit word the hosted bridge spins on.
(def- lock-word ((p c-ptr)) -> (ptr u32 mut)
  (return (ptr-cast p (ptr u32 mut))))

;; Writes one counter through its output cell, when the caller gave one.
(def- store ((out c-ptr) (value i64)) -> void
  (if (!= out 0) (ptr-put-u64! (call-leaf words out) 0 value)))

;; Live Shampoo states in this process's registry, counted under its lock. No registry,
;; a disposed one, and a parent's registry inherited across a fork all read as empty, and
;; reading never creates anything.
(def- live-states () -> i64
  (let ((root i64 (root-load)))
    (if (or (= root 0) (= root 1)) (return 0))
    (let* ((r c-ptr root) (w (ptr u64 mut) (call-leaf words r))
           (lock (ptr u32 mut) (call-leaf lock-word r)))
      (if (!= (bit-and (shr (ptr-load-u64 w 1) 0) 4294967295) (c-getpid)) (return 0))
      (while (!= (atomic-cas-u32! lock 0 0 1) 0)
        (c-yield))
      (let ((n i64 0) (i i64 0))
        (while (< i 64)
          (let ((st c-ptr (ptr-load-u64 w (+ 6 i))))
            (if (!= st 0)
              (set! n (+ n (ptr-load-u64 (call-leaf words st) 10)))))
          (set! i (+ i 1)))
        (atomic-store-rel-u32! lock 0 0)
        (return n)))))

;; The registry diagnostic: live states, whether any storage exists, and no CUDA
;; contexts. Storage exists exactly while a state does, as the C table frees itself
;; when its last state goes.
(def ml_bridge_shampoo_stats ((live c-ptr) (alloc c-ptr) (cu-len c-ptr) (cu-alloc c-ptr)) -> void
  (attrs (visibility default) (link-name "alien_ml_test_shampoo_reg_stats"))
  (let ((n i64 (call-leaf live-states)))
    (call-leaf store live n)
    (call-leaf store alloc (if (> n 0) 1 0))
    (call-leaf store cu-len 0)
    (call-leaf store cu-alloc 0)))
