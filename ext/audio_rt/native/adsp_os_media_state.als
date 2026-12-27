;;; Typed Alien-S permit seqlock and ring state exports for the OS media gate.
;;; Gate steps in adsp_os_media_gate_leaf_s.aln chase the stored permit pointer, so C only calls hooks and kernels.
;;; Layouts come from `adsp_os_media_gate.h`: an 88-byte permit page and a 15,744-byte ring.

;; Read the seqlock once per attempt, optionally validate it, and write only a successful snapshot.
;; Keeping fields in registers avoids a stack buffer, so ThreadSanitizer builds verify too.
(def- permit-read ((shm (ptr u64)) (expected (ptr u64)) (now_ms i64) (block_ms i64)
                   (out (ptr u64 mut)) (check i64)) -> i64
  (let ((tries i64 0))
    (while (< tries 64)
      (let ((s1 i64 (atomic-load-u64 shm 0 :acquire)))
        (if (= (bit-and s1 1) 0)
          (let* ((f0 i64 (atomic-load-u64 shm 1 :relaxed))
                 (f1 i64 (atomic-load-u64 shm 2 :relaxed))
                 (f2 i64 (atomic-load-u64 shm 3 :relaxed))
                 (f3 i64 (atomic-load-u64 shm 4 :relaxed))
                 (f4 i64 (atomic-load-u64 shm 5 :relaxed))
                 (f5 i64 (atomic-load-u64 shm 6 :relaxed))
                 (expires_ms i64 (atomic-load-u64 shm 7 :relaxed))
                 (gen i64 (atomic-load-u64 shm 8 :relaxed))
                 (valid i64 (atomic-load-u64 shm 9 :relaxed))
                 (rail i64 (atomic-load-u64 shm 10 :relaxed)))
            (fence-acq)
            (if (= s1 (atomic-load-u64 shm 0 :relaxed))
              (progn
                (if (!= check 0)
                  (progn
                    (if (or (!= f0 (ptr-load-u64 expected 0)) (!= f1 (ptr-load-u64 expected 1))
                            (!= f2 (ptr-load-u64 expected 2)) (!= f3 (ptr-load-u64 expected 3))
                            (!= f4 (ptr-load-u64 expected 4)) (!= f5 (ptr-load-u64 expected 5)))
                      (return 0))
                    (if (or (!= valid 1) (!= rail 1) (= expires_ms 0) (= block_ms 0)) (return 0))
                    (if (u> block_ms (- -1 now_ms)) (return 0))
                    (if (or (u> (+ now_ms block_ms) expires_ms) (u>= now_ms expires_ms)) (return 0))))
                (if (not (ptr-null? out))
                  (progn
                    (ptr-put-u64! out 0 s1)
                    (ptr-put-u64! out 1 f0)
                    (ptr-put-u64! out 2 f1)
                    (ptr-put-u64! out 3 f2)
                    (ptr-put-u64! out 4 f3)
                    (ptr-put-u64! out 5 f4)
                    (ptr-put-u64! out 6 f5)
                    (ptr-put-u64! out 7 expires_ms)
                    (ptr-put-u64! out 8 gen)
                    (ptr-put-u64! out 9 valid)
                    (ptr-put-u64! out 10 rail)))
                (return 1))))))
      (set! tries (+ tries 1))))
  (return 0))

;; Leave the permit page revoked, with an even sequence and a release fence.
(def adsp_os_media_permit_init ((shm (ptr u64 mut))) -> i64
  (if (ptr-null? shm) (return 0))
  (let ((i i64 0))
    (while (< i 11)
      (atomic-store-u64! shm i 0 :relaxed)
      (set! i (+ i 1))))
  (fence-rel)
  (return 0))

;; Publish one permit update through the Boehm fenced seqlock, as its only writer.
(def adsp_os_media_permit_publish ((shm (ptr u64 mut)) (tuple (ptr u64)) (expires_ms i64)
                                   (revocation_gen i64) (valid i64) (rail_ok i64)) -> i64
  (if (or (ptr-null? shm) (ptr-null? tuple)) (return 0))
  (let ((s i64 (atomic-load-u64 shm 0 :relaxed)))
    (atomic-store-u64! shm 0 (+ s 1) :relaxed)
    (fence-rel)
    (let ((i i64 0))
      (while (< i 6)
        (atomic-store-u64! shm (+ i 1) (ptr-load-u64 tuple i) :relaxed)
        (set! i (+ i 1))))
    (atomic-store-u64! shm 7 expires_ms :relaxed)
    (atomic-store-u64! shm 8 revocation_gen :relaxed)
    (atomic-store-u64! shm 9 valid :relaxed)
    (atomic-store-u64! shm 10 rail_ok :relaxed)
    (atomic-store-u64! shm 0 (+ s 2) :release)
    (return 0)))

;; Read a consistent permit snapshot, failing closed when the seqlock stays busy.
(def adsp_os_media_permit_read_snapshot ((shm (ptr u64)) (out (ptr u64 mut))) -> i64
  (if (or (ptr-null? shm) (ptr-null? out)) (return 0))
  (return (call-leaf permit-read shm shm 0 0 out 0)))

;; Check identity, validity, the power rail, and overflow-safe expiry for one snapshot.
(def adsp_os_media_permit_read_valid ((shm (ptr u64)) (expected (ptr u64)) (now_ms i64)
                                      (block_ms i64) (out (ptr u64 mut))) -> i64
  (if (or (ptr-null? shm) (ptr-null? expected)) (return 0))
  (return (call-leaf permit-read shm expected now_ms block_ms out 1)))

;; Bind an empty four-slot ring to its permit page, clearing slots but not the header padding.
(def adsp_os_media_ring_init ((ring (ptr u64 mut)) (permit_shm (ptr u64))) -> i64
  (if (or (ptr-null? ring) (ptr-null? permit_shm)) (return -1))
  (atomic-store-u64! ring 0 0 :relaxed)
  (atomic-store-u64! ring 16 0 :relaxed)
  (atomic-store-u64! ring 32 0 :relaxed)
  (ptr-put-u64! ring 33 (ptr-addr permit_shm))
  (let ((i i64 34))
    (while (< i 1966)
      (ptr-put-u64! ring i 0)
      (set! i (+ i 1))))
  (fence-rel)
  (return 0))

;; Return the modular ring occupancy, capped at the four slots a valid ring can hold.
(def adsp_os_media_ring_occupancy ((ring (ptr u64))) -> i64
  (if (ptr-null? ring) (return 0))
  (let* ((tail i64 (atomic-load-u64 ring 16 :acquire))
         (head i64 (atomic-load-u64 ring 0 :acquire))
         (occ i64 (- head tail)))
    (return (if (u> occ 4) 4 occ))))

;; Return how many blocks the producer dropped because the ring was full.
(def adsp_os_media_ring_dropped ((ring (ptr u64))) -> i64
  (if (ptr-null? ring) (return 0))
  (return (atomic-load-u64 ring 32 :acquire)))
