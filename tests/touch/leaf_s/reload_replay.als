;;; Replay a corpus of State migrations on any target. test_reload_leaf_s.aln appends this leaf to
;;; am_core_reload_leaf_s.aln, so it links nothing and runs on x86-64, on AArch64 under QEMU and in the Wasm
;;; interpreter. reload_migrate_cases.aln writes the corpus on x86-64, where its pins tie the results to the replaced
;;; C code.

;; Copy `n` bytes of `src` from `s` to the start of `dst`, then fill `dst` with 0xEE.
(def- rp_load ((dst (slice u8 mut)) (src (slice u8)) (s i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i (len dst))
      (cond
        ((<= (+ i 8) n) (put-u64! dst i (load-u64 src (+ s i))) (set! i (+ i 8)))
        ((and (>= i n) (<= (+ i 8) (len dst))) (put-u64! dst i -1229782938247303442) (set! i (+ i 8)))
        (t (put! dst i (if (< i n) (at src (+ s i)) 238)) (set! i (+ i 1)))))
    (return 0)))

;; One 64-bit FNV-1a style step per word.
(def- rp_mix ((x i64) (v i64)) -> i64 (return (* (bit-xor x v) 1099511628211)))

;; Run every record and return the digest of all results, which each runner compares with its pin. A record is the words
;; size, schema bytes, arena bytes used and arena capacity, the first nine words of the migration block, 64 u32 type
;; offsets, the schema and the arena. The digest covers what the migration promises to keep: the status, the arena use,
;; the work left, both counters and, after a success, the State and every used arena byte.
(def reload_replay ((data (slice u8)) (h (slice u8 mut)) (st (slice u8 mut)) (types (ptr u32 mut)) (none (slice u8)))
  -> i64
  (let ((p i64 0) (x i64 1469598103934665603) (i i64 0) (rc i64 0))
    (while (< p (len data))
      (slice-sub rec data p (load-u64 data p))
      (let ((dl i64 (load-u64 rec 8)) (used i64 (load-u64 rec 16)))
        (slice-sub arena h 0 (load-u64 rec 24))
        (set! rc (call-leaf rp_load st rec 32 72))
        (set! i 0)
        (while (< i 64)
          (ptr-put-u32! types i (load-u32 rec (+ 104 (shl i 2))))
          (set! i (+ i 1)))
        (slice-sub d rec 360 dl)
        (set! rc (call-leaf rp_load arena rec (+ 360 dl) used))
        (set! rc (call-leaf am_reload_s_migrate d types arena none st))
        (set! x (call-leaf rp_mix x rc))
        (set! i 8)
        (while (< i (if (= rc 0) 48 40))
          (set! x (call-leaf rp_mix x (load-u64 st i)))
          (set! i (+ i 8)))
        (set! i (if (= rc 0) 0 (load-u64 st 8)))
        (while (< i (load-u64 st 8))
          (set! x (call-leaf rp_mix x (load-u64 arena i)))
          (set! i (+ i 8))))
      (set! p (+ p (len rec))))
    (return x)))
