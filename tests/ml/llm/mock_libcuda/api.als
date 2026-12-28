;;; tests/ml/llm/mock_libcuda/api.als -- Part 4 of the mock CUDA driver: devices, contexts, streams, events, memory and copies.
;;; Alien reads names without case, so each `cu...` function is lower case here and gets its exact C name when
;;; alien_serve_mock_libcuda.aln links the library. Functions return a CUresult: 0 success, 1 invalid value, 2 out of
;;; memory, 101 invalid device, 201 invalid context, 400 invalid handle, 500 not found, 600 not ready, 700 launch failed.

;; Handles. `ptrs` starts 256 buffer addresses that a graph capture recorded. A graph has no context of its own.
(struct-layout Stream (ctx u64) (flags u64) (capturing u64) (cap_n u64) (ptrs u64))
(struct-layout Event (st u64) (ctx u64) (seq u64))
(struct-layout Graph (ctx u64) (n u64) (ptrs u64))

;; ---- Devices and contexts ----

(def cuinit ((f i64)) -> i64 (return 0))
(def cudrivergetversion ((v i64)) -> i64 (return (call-leaf stoi v 12090)))
(def cudevicegetcount ((n i64)) -> i64 (return (call-leaf stoi n (call-leaf get (offsetof St dev_cnt)))))
(def cudeviceget ((d i64) (o i64)) -> i64 (return (call-leaf stoi d o)))
;; Attributes 75 and 76 are the compute capability, 108 and 109 the L2 cache and persisting window sizes.
(def cudevicegetattribute ((v i64) (a i64) (d i64)) -> i64
  (let ((k i64 (call-leaf sx a)))
    (return (call-leaf stoi v
              (cond ((= k 75) (call-leaf get (offsetof St sm_maj)))
                    ((= k 76) (call-leaf get (offsetof St sm_min)))
                    ((= k 108) (call-leaf get (offsetof St l2_attr_p)))
                    ((= k 109) (call-leaf get (offsetof St l2_attr_w)))
                    (else 132))))))

;; Primary context of device d: 0x3000 + 0x100 * d.
(def- prim ((d i64)) -> i64 (return (+ 12288 (shl d 8))))
(def- is_prim ((c i64)) -> i64
  (return (if (and (u< (- c 12288) 262144) (= (bit-and c 255) 0)) 1 0)))
;; Device of the current context, or -1.
(def- cur_dev () -> i64
  (let ((d i64 (sar (- (call-leaf ctx) 12288) 8)))
    (return (if (u< d 1024) d -1))))

(def cudeviceprimaryctxretain ((c i64) (dev i64)) -> i64
  (let ((d i64 (call-leaf sx dev)) (row i64 0))
    (if (not (u< d 1024)) (return 101))
    (if (= (call-leaf inj 11) 1) (return 201))
    (set! row (call-leaf at_ref d))
    (call-leaf lock)
    (call-leaf sto row (+ (call-leaf ld row) 1))
    (call-leaf unlock)
    (call-leaf sto c (call-leaf prim d))
    (return 0)))

;; The last reference is gone: free the pinned buffers of context c. Work that still used one is a violation, and a buffer
;; with a queued copy stays allocated for that copy. The caller holds the lock.
(def- invalidate_pins ((c i64)) -> i64
  (let ((i i64 0)
        (row i64 (call-leaf at_pin 0))
        (p i64 0)
        (sz i64 0)
        (q i64 0))
    (while (< i 512)
      (if (and (!= (call-leaf ld (+ row (offsetof Pin live))) 0) (= (call-leaf ld (+ row (offsetof Pin ctx))) c))
        (progn
          (set! p (call-leaf ld row))
          (set! sz (call-leaf ld (+ row (offsetof Pin sz))))
          (set! q (call-leaf queued_locked p sz 1))
          (if (or (= q 1)
                (= (call-leaf sref_busy_locked p sz) 1)
                (= p (call-leaf get (offsetof St u64_r_buf)))
                (= p (call-leaf get (offsetof St u64_w_buf))))
            (call-leaf hit (offsetof St viol_host)))
          (call-leaf sto (+ row (offsetof Pin live)) 0)
          (call-leaf sto (+ row (offsetof Pin invalidated)) 1)
          (call-leaf drop (offsetof St live_host))
          (if (= q 0) (call-leaf c_free p))))
      (set! row (+ row (sizeof Pin)))
      (set! i (+ i 1)))
    (return 0)))

(def cudeviceprimaryctxrelease_v2 ((dev i64)) -> i64
  (let ((d i64 (call-leaf sx dev)) (row i64 0) (n i64 0) (c i64 0))
    (if (not (u< d 1024)) (return 101))
    (if (= (call-leaf inj 12) 1) (return 201))
    (set! row (call-leaf at_ref d))
    (set! c (call-leaf prim d))
    (call-leaf lock)
    (set! n (call-leaf ld row))
    (if (= n 1)
      (progn
        (if (= (call-leaf ctx) c) (call-leaf hit (offsetof St viol_ctx)))
        (call-leaf sta (call-leaf at_l2 d) 0)))
    (if (> n 0) (call-leaf sto row (- n 1)))
    (if (<= n 1) (call-leaf invalidate_pins c))
    (call-leaf unlock)
    (if (and (<= n 1) (= (call-leaf ctx) c)) (call-leaf set_ctx 0))
    (return 0)))

(def cuctxgetcurrent ((c i64)) -> i64 (return (call-leaf sto c (call-leaf ctx))))
(def cuctxsetcurrent ((c i64)) -> i64
  (if (and (= (call-leaf ctx) 12288) (!= c 12288))
    (if (= (call-leaf inj 0) 1) (return 201)))
  (if (= (call-leaf is_prim c) 1)
    (if (= (call-leaf inj 6) 1) (return 201)))
  (call-leaf set_ctx c)
  (return 0))
(def cuctxsynchronize () -> i64
  (let ((c i64 (call-leaf ctx)) (s i64 0) (i i64 0))
    (if (= c 0) (return 201))
    (if (= (call-leaf inj 1) 1) (return 700))
    (call-leaf flush)
    (call-leaf ldma_done c)
    (call-leaf kbusy_done)
    (call-leaf retire (call-leaf at_shaz 0) (sizeof Shaz) (offsetof St shaz_n) (offsetof Shaz ctx) c (offsetof Shaz seq) -1)
    (call-leaf retire (call-leaf at_sref 0) (sizeof Sref) (offsetof St sref_n) (offsetof Sref ctx) c (offsetof Sref seq) -1)
    (call-leaf lock)
    (while (< i 2)
      (set! s (call-leaf get (+ (offsetof St u64_r_st) (shl i 3))))
      (if (!= s 0)
        (if (= (call-leaf ld (+ s (offsetof Stream ctx))) c) (call-leaf u64_forget i)))
      (set! i (+ i 1)))
    (call-leaf unlock)
    (return 0)))
(def cuctxpushcurrent_v2 ((c i64)) -> i64
  (let ((s i64 (call-leaf stk)) (n i64 0))
    (if (= s 0)
      (progn
        (set! s (call-leaf c_malloc 136))
        (call-leaf sto s 0)
        (call-leaf set_stk s)))
    (set! n (call-leaf ld s))
    (if (< n 16)
      (progn
        (call-leaf sto (+ (+ s 8) (shl n 3)) (call-leaf ctx))
        (call-leaf sto s (+ n 1))))
    (call-leaf set_ctx c)
    (return 0)))
(def cuctxpopcurrent_v2 ((c i64)) -> i64
  (let ((s i64 (call-leaf stk)) (n i64 0) (prev i64 0))
    (if (!= c 0) (call-leaf sto c (call-leaf ctx)))
    (if (!= s 0)
      (progn
        (set! n (- (call-leaf ld s) 1))
        (set! prev (call-leaf ld (+ (+ s 8) (shl n 3))))
        (call-leaf sto s n)
        (if (= n 0) (progn (call-leaf c_free s) (call-leaf set_stk 0)))))
    (call-leaf set_ctx prev)
    (return 0)))
(def cuctxgetdevice ((d i64)) -> i64
  (let ((c i64 (call-leaf ctx)))
    (if (= c 0) (return 201))
    (return (call-leaf stoi d (shr (- c 12288) 8)))))
(def cuctxgetid ((c i64) (id i64)) -> i64
  (if (= c 0) (return 201))
  (return (call-leaf sto id c)))

;; ---- Streams ----

;; Record that the work on stream s uses p, or add p to the graph that s is capturing.
(def- sref_record ((s i64) (p i64)) -> i64
  (let ((i i64 0) (n i64 0))
    (if (or (= s 0) (= p 0)) (return 0))
    (if (= (call-leaf ld (+ s (offsetof Stream capturing))) 0) (return (call-leaf sref_add s (call-leaf ctx) p)))
    (set! n (call-leaf ld (+ s (offsetof Stream cap_n))))
    (while (< i n)
      (if (= (call-leaf ld (+ (+ s (offsetof Stream ptrs)) (shl i 3))) p) (return 0))
      (set! i (+ i 1)))
    (if (< n 256)
      (progn
        (call-leaf sto (+ (+ s (offsetof Stream ptrs)) (shl n 3)) p)
        (call-leaf sto (+ s (offsetof Stream cap_n)) (+ n 1))))
    (return 0)))

(def custreamcreate ((out i64) (flags i64)) -> i64
  (let ((s i64 0))
    (call-leaf take_res)
    (if (= (call-leaf ctx) 0) (return 201))
    (if (= (call-leaf inj 14) 1) (return 2))
    (set! s (call-leaf calloc 1 2080))
    (if (= s 0) (return 2))
    (call-leaf sto (+ s (offsetof Stream ctx)) (call-leaf ctx))
    (call-leaf sto (+ s (offsetof Stream flags)) (bit-and flags 0xffffffff))
    (call-leaf sto out s)
    (call-leaf hit (offsetof St live_streams))
    (return 0)))
(def custreamgetctx ((s i64) (c i64)) -> i64
  (if (= s 0) (return 1))
  (return (call-leaf sto c (call-leaf ld (+ s (offsetof Stream ctx))))))
;; Count a violation if handle h, whose context is c, does not belong to the current context. Returns 1 if so.
(def- foreign ((c i64)) -> i64
  (if (= c (call-leaf ctx)) (return 0))
  (call-leaf hit (offsetof St viol_dev))
  (return 1))
(def custreamdestroy_v2 ((s i64)) -> i64
  (if (= s 0) (return 400))
  (if (!= (call-leaf ctx) 0) (call-leaf foreign (call-leaf ld (+ s (offsetof Stream ctx)))))
  (if (= (call-leaf inj 16) 1) (return 700))
  (call-leaf retire (call-leaf at_shaz 0) (sizeof Shaz) (offsetof St shaz_n) (offsetof Shaz st) s (offsetof Shaz seq) -1)
  (call-leaf c_free s)
  (call-leaf drop (offsetof St live_streams))
  (return 0))

;; Shared body of synchronize and query. The NULL stream completes legacy-stream DMA only and orders no other stream.
(def- drain ((s i64)) -> i64
  (if (!= s 0)
    (if (= (call-leaf foreign (call-leaf ld (+ s (offsetof Stream ctx)))) 1) (return 201)))
  (if (= (call-leaf inj 1) 1) (return 700))
  (if (= s 0)
    (progn
      (if (= (call-leaf inj 7) 1) (return 700))
      (if (= (call-leaf get (offsetof St ldma_drop)) 0) (call-leaf ldma_done (call-leaf ctx)))
      (return 0)))
  (call-leaf flush)
  (call-leaf kbusy_done)
  (call-leaf stream_done s -1)
  (return 0))
(def custreamsynchronize ((s i64)) -> i64
  (let ((rc i64 0))
    (if (= (call-leaf ctx) 0) (return 201))
    (call-leaf hit (offsetof St st_syncs))
    (set! rc (call-leaf drain s))
    (if (and (= rc 0) (!= s 0))
      (progn
        (call-leaf lock)
        (if (= s (call-leaf get (offsetof St u64_r_st))) (call-leaf u64_forget 0))
        (if (= s (call-leaf get (offsetof St u64_w_st))) (call-leaf u64_forget 1))
        (call-leaf unlock)))
    (return rc)))
(def custreamquery ((s i64)) -> i64
  (let ((stall i64 0))
    (if (= (call-leaf ctx) 0) (return 201))
    (set! stall (call-leaf c_tls_get (call-leaf ldi (+ (call-leaf st) (offsetof St stall_key)))))
    (if (and (= s 0) (= stall 3)) (return 600))
    (if (and (!= s 0) (= stall 2) (= (call-leaf ctx) 12544))
      (return 600))
    (return (call-leaf drain s))))
(def custreamwaitevent ((s i64) (e i64) (f i64)) -> i64
  (return (if (= (call-leaf ctx) 0) 201 0)))

;; ---- Events ----

(def cueventcreate ((out i64) (f i64)) -> i64
  (let ((e i64 0))
    (call-leaf take_res)
    (if (= (call-leaf ctx) 0) (return 201))
    (set! e (call-leaf calloc 1 (sizeof Event)))
    (if (= e 0) (return 2))
    (call-leaf sto (+ e (offsetof Event ctx)) (call-leaf ctx))
    (call-leaf sto out e)
    (call-leaf hit (offsetof St live_events))
    (return 0)))
(def cueventdestroy_v2 ((e i64)) -> i64
  (if (= e 0) (return 400))
  (if (!= (call-leaf ctx) 0) (call-leaf foreign (call-leaf ld (+ e (offsetof Event ctx)))))
  (if (= (call-leaf inj 17) 1) (return 700))
  (call-leaf c_free e)
  (call-leaf drop (offsetof St live_events))
  (return 0))
(def cueventrecord ((e i64) (s i64)) -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (if (!= e 0)
    (progn
      (call-leaf sto (+ e (offsetof Event st)) s)
      (call-leaf sto (+ e (offsetof Event seq)) (call-leaf get (offsetof St seq)))))
  (return 0))
;; The work that event e recorded is done.
(def- event_done ((e i64)) -> i64
  (if (!= e 0)
    (call-leaf stream_done (call-leaf ld (+ e (offsetof Event st))) (call-leaf ld (+ e (offsetof Event seq)))))
  (return 0))
(def cueventquery ((e i64)) -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (call-leaf flush)
  (return (call-leaf event_done e)))
(def cueventsynchronize ((e i64)) -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (if (!= (call-leaf get (offsetof St fail_ev)) 0) (return 700))
  (call-leaf flush)
  (call-leaf kbusy_done)
  (return (call-leaf event_done e)))

;; ---- Device memory ----

(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (let ((sz i64 (if (= n 0) 256 n)) (m i64 0) (i i64 0) (hi i64 0) (row i64 0))
    (call-leaf take_res)
    (if (= (call-leaf ctx) 0) (return 201))
    (if (= (call-leaf inj 10) 1) (return 2))
    (if (u> (+ (call-leaf get (offsetof St mem_used)) sz) (call-leaf get (offsetof St mem_total))) (return 2))
    (set! m (call-leaf c_memalign 256 sz))
    (if (= m 0) (return 2))
    (call-leaf c_memset m 0 sz)
    (call-leaf lock)
    (set! hi (call-leaf get (offsetof St allocs_hi)))
    (set! row (call-leaf at_alloc 0))
    (while (and (< i hi) (!= (call-leaf ld (+ row (offsetof Alloc live))) 0))
      (set! row (+ row (sizeof Alloc)))
      (set! i (+ i 1)))
    (if (= i 8192)
      (progn
        (call-leaf unlock)
        (call-leaf c_free m)
        (return 2)))
    (if (= i hi) (call-leaf put (offsetof St allocs_hi) (+ hi 1)))
    (call-leaf sto row m)
    (call-leaf sto (+ row (offsetof Alloc sz)) sz)
    (call-leaf sto (+ row (offsetof Alloc live)) 1)
    (call-leaf sto (+ row (offsetof Alloc ctx)) (call-leaf ctx))
    (call-leaf xadd (+ (call-leaf st) (offsetof St mem_used)) sz)
    (call-leaf unlock)
    (call-leaf sto out m)
    (call-leaf hit (offsetof St live_dev))
    (return 0)))
(def cumemgetinfo_v2 ((f i64) (total i64)) -> i64
  (let ((tot i64 (call-leaf get (offsetof St mem_total))) (used i64 (call-leaf get (offsetof St mem_used))))
    (if (= (call-leaf ctx) 0) (return 201))
    (call-leaf sto total tot)
    (return (call-leaf sto f (if (u< used tot) (- tot used) 0)))))

;; An allocation belongs to the context that made it. From another context, or once freed, its pointer is unknown.
(def cumemgetaddressrange_v2 ((b i64) (s i64) (p i64)) -> i64
  (let ((row i64 0) (base i64 0) (sz i64 0))
    (if (= (call-leaf ctx) 0) (return 201))
    (if (= (call-leaf inj 13) 1) (return 700))
    (call-leaf lock)
    (set! row (call-leaf find_alloc p 1))
    (if (!= row 0)
      (if (= (call-leaf ld (+ row (offsetof Alloc ctx))) (call-leaf ctx))
        (progn
          (set! base (call-leaf ld row))
          (set! sz (call-leaf ld (+ row (offsetof Alloc sz)))))))
    (call-leaf unlock)
    (if (= base 0) (return (call-leaf get (offsetof St range_unknown))))
    (if (!= b 0) (call-leaf sto b (- base (if (= p base) (call-leaf get (offsetof St range_shift)) 0))))
    (if (!= s 0) (call-leaf sto s sz))
    (return 0)))

;; Clear the row of the allocation that starts at p, if it can be freed now. Returns a CUresult. The caller holds the lock
;; from the search to the clear: another thread could free p, and a new allocation take its row, in between.
(def- release_alloc ((p i64)) -> i64
  (let ((row i64 (call-leaf find_alloc p 1)) (sz i64 0) (ok i64 0))
    (if (!= row 0)
      (if (and (= (call-leaf ld row) p) (= (call-leaf ld (+ row (offsetof Alloc ctx))) (call-leaf ctx))) (set! ok 1)))
    ;; An unknown, freed or foreign pointer is a double or stale free.
    (if (= ok 0) (progn (call-leaf hit (offsetof St viol_dev)) (return 1)))
    (if (= (call-leaf inj 8) 1) (return 700))
    (set! sz (call-leaf ld (+ row (offsetof Alloc sz))))
    (if (= (call-leaf queued_locked p sz 0) 1) (progn (call-leaf hit (offsetof St viol_dev)) (return 700)))
    (if (or (= (call-leaf kbusy_hit_locked p) 1)
          (= (call-leaf ldma_hit_locked p) 1)
          (= (call-leaf sref_busy_locked p sz) 1))
      (progn (call-leaf hit (offsetof St viol_busy)) (return 700)))
    (call-leaf sto (+ row (offsetof Alloc live)) 0)
    (call-leaf xadd (+ (call-leaf st) (offsetof St mem_used)) (- 0 sz))
    (return 0)))
(def cumemfree_v2 ((p i64)) -> i64
  (let ((rc i64 0))
    (if (= p 0) (return 0))
    (call-leaf hit (offsetof St free_calls))
    (if (!= (call-leaf xchg (+ (call-leaf st) (offsetof St cof)) 0) 0)
      (call-leaf as_mock_calloc_fail (call-leaf get (offsetof St cof_a)) (call-leaf get (offsetof St cof_b)) 100000000))
    (if (= (call-leaf ctx) 0) (return 201))
    (call-leaf lock)
    (set! rc (call-leaf release_alloc p))
    (call-leaf unlock)
    (if (!= rc 0) (return rc))
    (call-leaf drop (offsetof St live_dev))
    (call-leaf c_free p)
    (return 0)))

;; Clears of 10240 bytes (a block table row) and 4 bytes (FSM state) have their own injected failures.
(def cumemsetd8async ((p i64) (v i64) (n i64) (s i64)) -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (if (= n 10240) (if (= (call-leaf inj 2) 1) (return 700)))
  (if (= n 4) (if (= (call-leaf inj 5) 1) (return 700)))
  (if (= n 0) (return 0))
  (if (= (call-leaf check_range p n) 0) (return 1))
  (call-leaf sref_record s p)
  (call-leaf c_memset p (bit-and v 255) n)
  (return 0))

;; ---- Pinned host memory ----

;; Free row for a pinned buffer at m, or 0. A row of an invalidated buffer is reused last, so that a stale free of its
;; address is still found. The caller holds the lock.
(def- pin_slot ((m i64)) -> i64
  (let ((i i64 0) (row i64 (call-leaf at_pin 0)) (fresh i64 0) (any i64 0))
    (while (< i 512)
      (if (= (call-leaf ld row) m) (call-leaf sto (+ row (offsetof Pin invalidated)) 0))
      (if (= (call-leaf ld (+ row (offsetof Pin live))) 0)
        (progn
          (if (= any 0) (set! any row))
          (if (and (= fresh 0) (= (call-leaf ld (+ row (offsetof Pin invalidated))) 0)) (set! fresh row))))
      (set! row (+ row (sizeof Pin)))
      (set! i (+ i 1)))
    (return (if (!= fresh 0) fresh any))))

;; New pinned memory holds 0xA5 bytes, so that a read of it before a write shows.
(def cumemallochost_v2 ((out i64) (n i64)) -> i64
  (let ((m i64 0) (row i64 0))
    (call-leaf take_res)
    (if (= (call-leaf ctx) 0) (return 201))
    (if (or (= out 0) (= n 0)) (return 1))
    (set! m (call-leaf c_memalign 64 n))
    (if (= m 0) (return 2))
    (call-leaf c_memset m 165 n)
    (call-leaf lock)
    (set! row (call-leaf pin_slot m))
    (if (= row 0)
      (progn
        (call-leaf unlock)
        (call-leaf c_free m)
        (return 2)))
    (call-leaf sto row m)
    (call-leaf sto (+ row (offsetof Pin sz)) n)
    (call-leaf sto (+ row (offsetof Pin live)) 1)
    (call-leaf sto (+ row (offsetof Pin ctx)) (call-leaf ctx))
    (call-leaf sto (+ row (offsetof Pin invalidated)) 0)
    (call-leaf unlock)
    (call-leaf sto out m)
    (call-leaf hit (offsetof St live_host))
    (return 0)))

;; Row of the pinned buffer that starts at p and whose word at `flag` is set, or 0. The caller holds the lock.
(def- pin_at ((p i64) (flag i64)) -> i64
  (let ((i i64 0) (row i64 (call-leaf at_pin 0)))
    (while (< i 512)
      (if (and (= (call-leaf ld row) p) (!= (call-leaf ld (+ row flag)) 0)) (return row))
      (set! row (+ row (sizeof Pin)))
      (set! i (+ i 1)))
    (return 0)))
;; Count a host-memory violation and return rc.
(def- host_violation ((rc i64)) -> i64
  (call-leaf hit (offsetof St viol_host))
  (return rc))
;; Clear the row of the pinned buffer that starts at p, if it can be freed now. Returns a CUresult. The caller holds the
;; lock, as for release_alloc.
(def- release_pin ((p i64)) -> i64
  (let ((row i64 (call-leaf pin_at p (offsetof Pin live))) (sz i64 0) (owner i64 0))
    (if (= row 0)
      (return (if (!= (call-leaf pin_at p (offsetof Pin invalidated)) 0) (call-leaf host_violation 1) 1)))
    (set! sz (call-leaf ld (+ row (offsetof Pin sz))))
    (set! owner (call-leaf ld (+ row (offsetof Pin ctx))))
    (if (and (!= owner 0) (!= owner (call-leaf ctx))) (return (call-leaf host_violation 201)))
    (if (= (call-leaf inj 15) 1) (return 700))
    (if (or (= (call-leaf queued_locked p sz 1) 1)
          (= (call-leaf sref_busy_locked p sz) 1)
          (= p (call-leaf get (offsetof St u64_r_buf)))
          (= p (call-leaf get (offsetof St u64_w_buf))))
      (return (call-leaf host_violation 700)))
    (call-leaf sto (+ row (offsetof Pin live)) 0)
    (call-leaf sto (+ row (offsetof Pin ctx)) 0)
    (call-leaf sto (+ row (offsetof Pin invalidated)) 0)
    (return 0)))
(def cumemfreehost ((p i64)) -> i64
  (let ((rc i64 0))
    (if (= (call-leaf ctx) 0) (return 201))
    (if (= p 0) (return 0))
    (call-leaf lock)
    (set! rc (call-leaf release_pin p))
    (call-leaf unlock)
    (if (!= rc 0) (return rc))
    (call-leaf c_free p)
    (call-leaf drop (offsetof St live_host))
    (return 0)))

;; ---- Copies ----

(def cumemcpyhtod_v2 ((d i64) (s i64) (n i64)) -> i64
  (let ((rc i64 0))
    (if (= (call-leaf ctx) 0) (return 201))
    (if (= (call-leaf inj 9) 1) (return 700))
    (set! rc (call-leaf htod_now d s n))
    (if (= rc 0) (call-leaf ldma_mark d n))
    (return rc)))
(def cumemcpydtoh_v2 ((d i64) (s i64) (n i64)) -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (if (!= (call-leaf get (offsetof St fail_dtoh)) 0) (return 700))
  (if (= d 0) (return 1))
  (if (= (call-leaf check_range s n) 0) (return 1))
  (call-leaf c_memcpy d s n)
  (return 0))
;; Queue an asynchronous copy whose host side is h and device side is `dev`.
(def- async_copy ((h i64) (dev i64) (n i64) (s i64) (d2h i64)) -> i64
  (if (= h 0) (return 1))
  (if (= (call-leaf check_range dev n) 0) (return 1))
  (if (= (call-leaf is_pinned h n) 0) (call-leaf hit (offsetof St viol_unpinned)))
  (call-leaf shaz_check s h n d2h)
  (call-leaf shaz_add s h n d2h)
  (call-leaf sref_record s dev)
  (call-leaf sref_record s h)
  (return (if (= d2h 1) (call-leaf enq h dev n 1) (call-leaf enq dev h n 0))))
(def cumemcpyhtodasync_v2 ((d i64) (s i64) (n i64) (stream i64)) -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (if (= (call-leaf inj 3) 1) (return 700))
  (return (call-leaf async_copy s d n stream 0)))
(def cumemcpydtohasync_v2 ((d i64) (s i64) (n i64) (stream i64)) -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (if (!= (call-leaf get (offsetof St fail_dtoh)) 0) (return 700))
  (if (= (call-leaf inj 3) 1) (return 700))
  (return (call-leaf async_copy d s n stream 1)))

;; Copy between device ranges on a stream. Returns 1 for a bad range.
(def- device_copy ((d i64) (s i64) (n i64) (stream i64)) -> i64
  (if (= n 0) (return 0))
  (if (or (= (call-leaf check_range d n) 0) (= (call-leaf check_range s n) 0)) (return 1))
  (call-leaf sref_record stream d)
  (call-leaf sref_record stream s)
  (call-leaf c_memcpy d s n)
  (return 0))
(def cumemcpydtodasync_v2 ((d i64) (s i64) (n i64) (stream i64)) -> i64
  (if (= (call-leaf ctx) 0) (return 201))
  (return (call-leaf device_copy d s n stream)))
(def cumemcpypeerasync ((d i64) (dc i64) (s i64) (sc i64) (n i64) (stream i64)) -> i64
  (let ((sq i64 0)
        (off i64 0))
    (if (or (= (call-leaf ctx) 0) (= dc 0) (= sc 0))
      (return 201))
    (if (= (call-leaf device_copy d s n stream) 1) (return 1))
    (set! sq (+ (call-leaf hit (offsetof St peer_seq)) 1))
    (call-leaf hit (offsetof St peer_copies))
    (set! off (call-leaf get (offsetof St corrupt_peer_off)))
    (if (and (= (call-leaf get (offsetof St corrupt_peer)) sq) (u< off n))
      (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8p d)
        (ptr-put-u8! b off (bit-xor (ptr-load-u8 b off) 255))))
    (return 0)))

;; ---- Peer access ----

(def cudevicecanaccesspeer ((can i64) (d i64) (p i64)) -> i64
  (let ((a i64 (call-leaf sx d))
        (b i64 (call-leaf sx p)))
    (if (= can 0) (return 1))
    (return
      (call-leaf stoi
        can
        (if (and (!= a b)
              (!= (call-leaf get (offsetof St can_peer)) 0)
              (>= a 0)
              (>= b 0))
          1
          0)))))
(def cuctxenablepeeraccess ((p i64) (f i64)) -> i64
  (let ((c i64 (call-leaf ctx)))
    (if (or (= c 0) (= p 0) (= p c))
      (return 1))
    (return (if (!= (call-leaf get (offsetof St can_peer)) 0) 0 705))))
