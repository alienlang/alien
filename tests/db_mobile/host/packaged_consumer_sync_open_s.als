;;; tests/db_mobile/host/packaged_consumer_sync_open_s.als -- The mock core's adm_db_sync_open, in an object of its own.
;;;
;;; The packaged JNI driver links this leaf beside its hosted object. The missing-core check links the same driver
;;; without it, so the only undefined symbol there is the one that adm_jni.aln must refuse to lose. The mode and the
;;; observations live in the mock DB block at words 7..9, because the leaf keeps no state of its own. Word 0 is 1 while
;;; the DB is open. The smoke test compiles the leaf with `--trap-mode sym:jm_dead`, so a trap ends the run.

;; A mock DB address without its 0xb4 heap tag, as a pointer. Typed Alien-S turns an address into a pointer only
;; through a two-word return, so the second word is unused.
(def- db-ptr ((addr i64)) -> (values (ptr u64 mut) i64) (return (values (bit-and addr 72057594037927935) 0)))

;; Fill the whole response with 0x5A plaintext and record its span. Mode 0 reports 8 bytes, mode 1 fails with
;; ADM_ERR_AUTH_FAILED, and modes 2 and 3 report a length past the capacity, the second of them SIZE_MAX. A DB
;; that lost its tag, or one that is already closed, traps on a read past the request.
(def adm_db_sync_open ((h0 (ptr u64 mut)) (d i64) (q (slice u8)) (r (ptr u8 mut)) (rc u64) (rl (ptr u64 mut))) -> i64
  (if (ptr-null? h0) (return -1))
  (if (!= (bit-and (shr (ptr-addr h0) 56) 255) 180) (return (at q (len q))))
  (let-mv ((h (ptr u64 mut)) (_z i64))
    (call-leaf db-ptr (ptr-addr h0))
    (if (!= (ptr-load-u64 h 0) 1) (return (at q (len q))))
    (if (or (slice-null? q) (= (len q) 0) (ptr-null? r) (ptr-null? rl)) (return -1))
    (let ((mode i64 (ptr-load-u64 h 7))
          (i i64 0))
      (ptr-put-u64! h 8 (ptr-addr r))
      (ptr-put-u64! h 9 rc)
      (while (< i rc)
        (ptr-put-u8! r i 90)
        (set! i (+ i 1)))
      (ptr-put-u64! rl
        0
        (cond
          ((= mode 2) (+ rc 1))
          ((= mode 3) -1)
          (t 8)))
      (return (if (= mode 1) -18 0)))))
