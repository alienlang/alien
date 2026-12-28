;;; The mutex of serve_interposer.als and its engine table. They are a module of their own because the verifier
;;; does not follow pointers from C in a module that has mutable static storage.

(extern-leaf c_lock "pthread_mutex_lock" ((m (slice u8 mut) :borrowed)) -> i64)
(extern-leaf c_unlock "pthread_mutex_unlock" ((m (slice u8 mut) :borrowed)) -> i64)

;; All-zero bytes are an unlocked mutex, and glibc needs at most 48. Its functions ignore the length of the slice.
(static-buf mutex 64 :align 16)
;; 64 entries of 1360 bytes, all free at first.
(static-buf engines 87040 :align 16)
(static-data engines_at (array u64 1) ((static-addr engines)) :ro)

(def e2e_lock () -> i64 (return (call-leaf c_lock mutex)))
(def e2e_unlock () -> i64 (return (call-leaf c_unlock mutex)))
;; Address of the table, from which the caller uses size bytes. More than it has trap, because udiv does so on 0.
(def e2e_table ((size i64)) -> i64
  (return (+ (table-ref engines_at 0) (udiv 0 (if (<= size (len engines)) 1 0)))))
