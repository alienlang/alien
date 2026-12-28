;;; tests/db_mobile/host/packaged_consumer_sync_open_s.als -- The mock core's adm_db_sync_open, in an object of its own.
;;;
;;; The packaged JNI driver links this leaf beside its hosted object. The missing-core check links the same driver
;;; without it, so the only undefined symbol there is the one that adm_jni.c must refuse to lose. The mode and the
;;; observations live in the mock DB block at words 7..9, because the leaf keeps no state of its own. Word 0 is 1 while
;;; the DB is open. The smoke test compiles the leaf with `--trap-mode sym:jm_dead`, so a trap ends the run.

;; Fill the whole response with 0x5A plaintext and record its span. Mode 0 reports 8 bytes, mode 1 fails with
;; ADM_ERR_AUTH_FAILED, and mode 2 reports a length past the capacity. A closed DB traps on a read past the request.
(def adm_db_sync_open ((h (ptr u64 mut)) (d i64) (q (slice u8)) (r (ptr u8 mut)) (rc u64) (rl (ptr u64 mut))) -> i64
  (if (ptr-null? h) (return -1))
  (if (!= (ptr-load-u64 h 0) 1) (return (at q (len q))))
  (if (or (slice-null? q) (= (len q) 0) (ptr-null? r) (ptr-null? rl)) (return -1))
  (let ((mode i64 (ptr-load-u64 h 7)) (i i64 0))
    (ptr-put-u64! h 8 (ptr-addr r))
    (ptr-put-u64! h 9 rc)
    (while (< i rc)
      (ptr-put-u8! r i 90)
      (set! i (+ i 1)))
    (ptr-put-u64! rl 0 (if (= mode 2) (+ rc 1) 8))
    (return (if (= mode 1) -18 0))))
