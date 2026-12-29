;;; tests/audio_rt/bridges/os_media_litmus_s.als -- The permit seqlock litmus in Typed Alien-S.
;;; One source gives both halves of the concurrent revoke-then-regrant litmus for x86-64, where a pthread runs
;;; the writer, and for freestanding AArch64, where a raw clone does. Both halves call the production exports of
;;; adsp_os_media_gate_leaf_s.als through extern-leaf, so the link also checks their signatures.
;;; The caller owns one zeroed block of 640 bytes, aligned to 128. In 64-bit words it holds the permit page
;;; at 0, the reader-ready, writer-ready, saw-middle and stop flags at 16 to 19, the last generation at 32, the fewest
;;; reads at 33, the writer's tuple at 48 and the reader's snapshot at 64.
;;; Every leaf also takes the permit page, and the tuple or the snapshot, as the struct pointers those exports want.
;;; Build with --verify-ir --emit-leaf-sigs and --allow-extern-leaf for the three permit exports.

(struct-layout adsp_permit_tuple
  (boot_id u64) (sensor u64) (sess_id u64) (sess_epoch u64) (power_epoch u64) (display_epoch u64))
(struct-layout adsp_permit_shm
  (seq u64) (boot_id u64) (sensor u64) (sess_id u64) (sess_epoch u64) (power_epoch u64) (display_epoch u64)
  (expires_ms u64) (revocation_gen u64) (valid u64) (rail_ok u64))
(struct-layout adsp_permit_snapshot
  (seq u64) (tuple adsp_permit_tuple) (expires_ms u64) (revocation_gen u64) (valid u64) (rail_ok u64))

(extern-leaf adsp_os_media_permit_init ((shm (ptr adsp_permit_shm mut))) -> void)
(extern-leaf adsp_os_media_permit_publish ((shm (ptr adsp_permit_shm mut)) (tuple (ptr adsp_permit_tuple)) (expires_ms u64)
                                           (revocation_gen u64) (valid u64) (rail_ok u64)) -> void)
(extern-leaf adsp_os_media_permit_read_snapshot ((shm (ptr adsp_permit_shm)) (out_snap (ptr adsp_permit_snapshot mut))) -> i32)

;; Publish generation gen. Odd ones grant and even ones revoke, and every field is a function of gen,
;; so a reader can tell a snapshot that mixes two generations.
(def- publish-gen ((ctx (ptr u64 mut)) (shm (ptr adsp_permit_shm mut)) (tuple (ptr adsp_permit_tuple)) (gen i64)) -> void
  (let ((odd i64 (bit-and gen 1)))
    (ptr-put-u64! ctx 48 7)
    (ptr-put-u64! ctx 49 4)
    (ptr-put-u64! ctx 50 (+ 1000 gen))
    (ptr-put-u64! ctx 51 (+ 2000 gen))
    (ptr-put-u64! ctx 52 (+ 3000 gen))
    (ptr-put-u64! ctx 53 (+ 4000 gen))
    (call-leaf adsp_os_media_permit_publish shm tuple (* odd (+ 50000 gen)) gen odd odd)))

;; Return 1 when the snapshot at words 64 to 74 holds exactly one generation.
(def- snapshot-whole ((ctx (ptr u64))) -> i64
  (let* ((g i64 (ptr-load-u64 ctx 72)) (odd i64 (bit-and g 1)))
    (if (or (!= (ptr-load-u64 ctx 65) 7) (!= (ptr-load-u64 ctx 66) 4)
            (!= (ptr-load-u64 ctx 67) (+ 1000 g)) (!= (ptr-load-u64 ctx 68) (+ 2000 g))
            (!= (ptr-load-u64 ctx 69) (+ 3000 g)) (!= (ptr-load-u64 ctx 70) (+ 4000 g)))
      (return 0))
    (return (if (and (= (ptr-load-u64 ctx 71) (* odd (+ 50000 g)))
                     (= (ptr-load-u64 ctx 73) odd) (= (ptr-load-u64 ctx 74) odd)) 1 0))))

;; Set up a zeroed block with generation 0 published. last must be even.
(def omg_litmus_init ((ctx (ptr u64 mut)) (shm (ptr adsp_permit_shm mut)) (tuple (ptr adsp_permit_tuple)) (last i64)
                      (min_reads i64)) -> i64
  (call-leaf adsp_os_media_permit_init shm)
  (ptr-put-u64! ctx 32 last)
  (ptr-put-u64! ctx 33 min_reads)
  (call-leaf publish-gen ctx shm tuple 0)
  (return 0))

;; Writer thread: publish generations 1 to last, and wait halfway until the reader has seen one of the first half.
(def omg_litmus_writer ((ctx (ptr u64 mut)) (shm (ptr adsp_permit_shm mut)) (tuple (ptr adsp_permit_tuple))) -> i64
  (let ((last i64 (ptr-load-u64 ctx 32)) (gen i64 1))
    (atomic-store-u64! ctx 17 1 :release)
    (while (= (atomic-load-u64 ctx 16 :acquire) 0))
    (while (<= gen last)
      (call-leaf publish-gen ctx shm tuple gen)
      (if (= gen (shr last 1))
        (while (= (atomic-load-u64 ctx 18 :acquire) 0)))
      (set! gen (+ gen 1)))
    (atomic-store-u64! ctx 19 1 :release)
    (return 0)))

;; Reader thread: 0 when every snapshot was whole, 1 for a torn one, and 2 when too few reads overlapped the writer.
(def omg_litmus_reader ((ctx (ptr u64 mut)) (shm (ptr adsp_permit_shm)) (snap (ptr adsp_permit_snapshot mut))) -> i64
  (let ((last i64 (ptr-load-u64 ctx 32)) (min_reads i64 (ptr-load-u64 ctx 33)) (reads i64 0) (overlap i64 0))
    (atomic-store-u64! ctx 16 1 :release)
    (while (= (atomic-load-u64 ctx 17 :acquire) 0))
    (while (or (= (atomic-load-u64 ctx 19 :acquire) 0) (< reads min_reads))
      (let ((done i64 (atomic-load-u64 ctx 19 :acquire)))
        (if (!= (call-leaf adsp_os_media_permit_read_snapshot shm snap) 0)
          (let ((g i64 (ptr-load-u64 ctx 72)))
            (if (= (call-leaf snapshot-whole ctx) 0)
              (progn (atomic-store-u64! ctx 18 1 :release) (return 1)))
            (set! reads (+ reads 1))
            (if (and (= done 0) (> g 0) (< g last))
              (progn
                (set! overlap (+ overlap 1))
                (if (<= g (shr last 1)) (atomic-store-u64! ctx 18 1 :release))))))))
    (return (if (or (= (atomic-load-u64 ctx 18 :acquire) 0) (= overlap 0)) 2 0))))

;; Acquire load of word i, for the flags that the hosted ring stress shares between threads.
(def omg_load_acq ((p (ptr u64)) (i i64)) -> i64
  (return (atomic-load-u64 p i :acquire)))

;; Release store to word i.
(def omg_store_rel ((p (ptr u64 mut)) (i i64) (v i64)) -> i64
  (atomic-store-u64! p i v :release)
  (return 0))
