;;; tests/ml/runtime_leaves/w54_pure_drivers/teardown_worker.als -- What the teardown probes do outside the Alien heap:
;;; threads that close or fault a shared control page of the capture channel, and stores that a thread of the runtime
;;; may read at the same time.

(extern-leaf begin_close "c_rt_dma_cap_begin_close" ((channel i64)) -> i64)
(extern-leaf faulted "c_rt_dma_cap_faulted" ((channel i64)) -> i64)

;; Argument of a thread: the channel it closes or, when that is 0, the control page that it faults, the address of the
;; word that starts all threads, how often it looks at that word again before it acts, whether the channel had a fault
;; after the close, and 1 once the thread waits for the start.
(struct-layout Racer (channel i64) (page i64) (go i64) (late i64) (fault i64) (ready i64))

;; The word or half word at an address that C or a probe gives.
(def- as_u64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))

;; Stores v at a, after everything stored before.
(def w54_release ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (atomic-store-rel-u64! p z v) (return 0)))

;; What the emitted watchdog of a kernel does: a plain 32-bit release store of FAULT at byte 4096 of the control page,
;; never a read-modify-write.
(def w54_watchdog ((page i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 (+ page 4096)) (atomic-store-rel-u32! p z 1) (return 0)))

;; Body of a thread. Waits for the start and its own delay, then closes its channel or faults its page.
(def w54_racer ((arg i64)) -> i64
  (call-leaf w54_release (+ arg (offsetof Racer ready)) 1)
  (let ((racer (slice u8) (slice-from-addr arg (offsetof Racer fault))))
    (let-mv ((go (ptr u64 mut)) (z i64)) (call-leaf as_u64 (load-u64 racer (offsetof Racer go)))
      (while (= (atomic-load-acq-u64 go z) 0))
      (let ((left i64 (load-u64 racer (offsetof Racer late))))
        (while (> left 0) (set! left (- left (atomic-load-acq-u64 go z))))))
    (let ((channel i64 (load-u64 racer (offsetof Racer channel))))
      (if (= channel 0) (return (call-leaf w54_watchdog (load-u64 racer (offsetof Racer page)))))
      (call-leaf begin_close channel)
      (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 (+ arg (offsetof Racer fault)))
        (ptr-put-u64! p z (bit-and (call-leaf faulted channel) 255))))
    (return 0)))
