;;; Thread bodies of dw_driver.aln, and its view of the process's memory. Threads that the driver starts are native ones, on
;;; which hosted Alien code does not run. Each takes the address of a block of 64-bit words: the engine handle, then its
;;; results. 10 is DW_ERR_POISONED, which dw_driver.aln compares with the header.

(extern-leaf c_open "open" ((path i64) (flags i64)) -> i64)
(extern-leaf c_read "read" ((fd i64) (to (slice u8 mut) :borrowed)) -> i64)
(extern-leaf c_close "close" ((fd i64)) -> i64)
(extern-leaf c_self "pthread_self" () -> i64)
(extern-leaf c_cancel "pthread_cancel" ((thread i64)) -> i64)
(extern-leaf c_testcancel "pthread_testcancel" () -> i64)
(extern-leaf gate_arm "ag_gatez_arm" ((on i64)) -> i64)
(extern-leaf gate_host_allocs "ag_gatez_host_allocs" () -> i64)
(extern-leaf compute_plan "dw_compute_plan" ((cfg i64) (out i64)) -> i64)
(extern-leaf acquire "dw_ffi_stage_acquire_lease" ((h i64) (token i64)) -> i64)
(extern-leaf abort_lease "dw_ffi_stage_abort_lease" ((h i64) (token i64)) -> i64)
(extern-leaf aln_acquire "dw_ffi_stage_acquire_lease_aln" ((h i64)) -> i64)
(extern-leaf aln_write "dw_ffi_stage_write_i32_aln" ((h i64) (token i64) (at i64) (v i64)) -> i64)
(extern-leaf aln_read "dw_ffi_stage_read_i32_aln" ((h i64) (token i64) (at i64)) -> i64)
(extern-leaf aln_abort "dw_ffi_stage_abort_lease_aln" ((h i64) (token i64)) -> i64)

(static-buf text 4096 :align 8)
(static-data maps-path (array u8 16) (47 112 114 111 99 47 115 101 108 102 47 109 97 112 115 0) :ro)
;; 1 once the racing thread runs, and 2 once the driver has poisoned its engine.
(static-i64 race 0 :atomic)

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- word ((block i64) (i i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p (+ block (* 8 i))) (return (ptr-load-u64 p z))))
(def- set_word ((block i64) (i i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p (+ block (* 8 i))) (ptr-put-u64! p z v) (return 0)))
;; A C int result.
(def- int32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))

;; Value of a lower-case hexadecimal digit, or -1.
(def- digit ((c i64)) -> i64
  (return (cond ((and (>= c 48) (<= c 57)) (- c 48)) ((and (>= c 97) (<= c 102)) (- c 87)) (else -1))))

;; Bytes of anonymous memory in /proc/self/maps, or -1 if it cannot be read. A line has a range, permissions, an offset, a
;; device and an inode, and a path unless the memory is anonymous. Nothing here allocates.
(def dw_anonymous_bytes () -> i64
  (let ((fd i64 (call-leaf int32 (call-leaf c_open (table-ref paths 0) 0))) (total i64 0) (n i64 0) (i i64 0) (c i64 0)
        (field i64 0) (gap i64 1) (lo i64 0) (hi i64 0) (inode i64 0))
    (if (< fd 0) (return -1))
    (set! n (call-leaf c_read fd text))
    (while (> n 0)
      (set! i 0)
      (while (and (< i n) (< i (len text)))
        (set! c (at text i))
        (cond
          ((= c 10)
           (if (and (= field 5) (= inode 0)) (set! total (+ total (- hi lo))))
           (set! field 0) (set! gap 1) (set! lo 0) (set! hi 0) (set! inode 0))
          ((= c 32) (set! gap 1))
          (else
            (set! field (+ field gap))
            (set! gap 0)
            (cond
              ((and (= field 1) (= c 45)) (set! lo hi) (set! hi 0))
              ((= field 1) (set! hi (+ (shl hi 4) (call-leaf digit c))))
              ((= field 5) (set! inode (+ (* inode 10) (- c 48)))))))
        (set! i (+ i 1)))
      (set! n (call-leaf c_read fd text)))
    (call-leaf c_close fd)
    (return (if (< n 0) -1 total))))

;; Growth from one such number to the next, 0 when it did not grow, or -1 when one is missing.
(def- growth ((a i64) (b i64)) -> i64 (return (cond ((or (< a 0) (< b 0)) -1) ((> b a) (- b a)) (else 0))))

;; Takes and gives back a lease while a cancellation of this thread is pending. Word 1 says whether both worked.
(def- cancel_body ((block i64)) -> i64
  (let ((r1 i64 0) (r2 i64 -1))
    (call-leaf c_cancel (call-leaf c_self))
    (call-leaf set_word block 2 0)
    (set! r1 (call-leaf int32 (call-leaf acquire (call-leaf word block 0) (+ block 16))))
    (if (= r1 0) (set! r2 (call-leaf int32 (call-leaf abort_lease (call-leaf word block 0) (call-leaf word block 2)))))
    (call-leaf set_word block 1 (if (and (= r1 0) (= r2 0)) 1 0))
    (call-leaf c_testcancel)
    (return 0)))

;; The first call on a thread maps its Alien context once, and the calls after it allocate nothing. Words 1 to 4 are the
;; bytes that the first call mapped, those that the lease calls mapped, their host allocations, and whether they worked.
(def- attach_body ((block i64)) -> i64
  (let ((h i64 (call-leaf word block 0)) (a i64 (call-leaf dw_anonymous_bytes)) (b i64 0) (token i64 0) (w i64 0)
        (r i64 0) (e i64 0))
    (call-leaf compute_plan 0 0)
    (set! b (call-leaf dw_anonymous_bytes))
    (call-leaf set_word block 1 (call-leaf growth a b))
    (set! a (call-leaf dw_anonymous_bytes))
    (call-leaf gate_arm 1)
    (set! token (call-leaf aln_acquire h))
    (set! w (call-leaf aln_write h token 0 123))
    (set! r (call-leaf aln_read h token 0))
    (set! e (call-leaf aln_abort h token))
    (call-leaf gate_arm 0)
    (call-leaf set_word block 3 (call-leaf gate_host_allocs))
    (set! b (call-leaf dw_anonymous_bytes))
    (call-leaf set_word block 2 (call-leaf growth a b))
    (call-leaf set_word block 4 (if (and (>= token 1) (= w 0) (= r 123) (= e 0)) 1 0))
    (return 0)))

;; Takes and gives back leases until it sees that the engine is poisoned, or 50000 times after it is. Word 1 says whether it
;; saw that. The count starts late because the driver may have to wait for the processor.
(def- race_body ((block i64)) -> i64
  (let ((h i64 (call-leaf word block 0)) (i i64 0) (rc i64 0))
    (call-leaf compute_plan 0 0)
    (static-atomic-store! race 1)
    (while (< i 50000)
      (call-leaf set_word block 2 0)
      (set! rc (call-leaf int32 (call-leaf acquire h (+ block 16))))
      (cond
        ((= rc 0) (call-leaf abort_lease h (call-leaf word block 2)))
        ((= rc 10) (call-leaf set_word block 1 1) (break)))
      (if (= (static-atomic-load race) 2) (set! i (+ i 1))))
    (return 0)))
(def dw_race () -> i64 (return (static-atomic-load race)))
(def dw_race_poisoned () -> i64 (static-atomic-store! race 2) (return 0))

(const-ptr-table paths ((static-addr maps-path)))
(const-ptr-table bodies ((leaf-addr cancel_body) (leaf-addr attach_body) (leaf-addr race_body)))
;; Address of thread body i for pthread_create.
(def dw_thread_body ((i i64)) -> i64 (return (table-ref bodies i)))
