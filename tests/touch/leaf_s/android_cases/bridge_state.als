;;; File-local state of the Typed Alien-S JNI bridge, for the bridge cases. That program links the modules with g_slots exported.
;;; A slot is 112 bytes with its owned pointers at 24, 32, 40, 72, 80 and 96.
(static-buf am_aot_vtable 72 :export)
(const-ptr-table bridge ((link-addr g_slots) (static-addr am_aot_vtable)))
(const-table owned (array u8 6) (24 32 40 72 80 96))

;; Give slot i six independent owned heap blocks; record their identities at r for the counted free.
(def- own ((m (slice u8 mut)) (base i64) (i i64) (r i64)) -> i64
  (let ((k i64 0))
    (while (< k 6)
      (let ((p i64 (call-leaf poisoned 8)))
        (call-leaf wr (+ r (shl k 3)) p)
        (call-leaf wr (+ (table-ref bridge 0) (+ (* i 112) (table-ref owned k))) p))
      (set! k (+ k 1)))
    (return 0)))
;; 1 iff slot i is in use or has an app.
(def- live ((m (slice u8 mut)) (base i64) (i i64)) -> i64
  (let ((s i64 (+ (table-ref bridge 0) (* i 112)))) (return (if (and (= (call-leaf byte s) 0) (= (call-leaf rd (+ s 16)) 0)) 0 1))))
;; Address used when JNI falls back to the embedded AOT vtable.
(def- embedded ((m (slice u8 mut)) (base i64)) -> i64 (return (table-ref bridge 1)))

;; The receipt envelope has three nested ABI input arrays. Give each its own bounds independently of the header.
(extern-leaf raw_receipts "pack_receipts" ((p i64) (out i64) (cap i64)) -> i64)
(def- receipt-input ((p i64) (n i64)) -> i64
  (if (or (= p 0) (= n 0)) (return 0))
  (let ((q i64 (call-leaf alloc n))) (call-leaf heap_copy q p n) (return q)))
(def- t_receipts ((p i64) (out i64) (cap i64)) -> i64
  (call-leaf stage p 72 1 out (* 4 cap) 2 0 0 0)
  (let* ((h i64 (call-leaf staged 0)) (a i64 0) (r i64 0) (k i64 0) (rc i64 0))
    (if (and (!= out 0) (> cap 0))
      (progn
        (set! a (call-leaf receipt-input (call-leaf rd (+ h 32)) (* 8 (bit-and (call-leaf rd (+ p 28)) 0xffffffff))))
        (set! r (call-leaf receipt-input (call-leaf rd (+ h 48)) (* 8 (bit-and (call-leaf rd (+ p 40)) 0xffffffff))))
        (set! k (call-leaf receipt-input (call-leaf rd (+ h 64)) (* 12 (bit-and (call-leaf rd (+ p 56)) 0xffffffff))))
        (call-leaf wr (+ h 32) a)
        (call-leaf wr (+ h 48) r)
        (call-leaf wr (+ h 64) k)))
    (set! rc (call-leaf raw_receipts h (call-leaf staged 1) cap))
    (call-leaf heap_free a)
    (call-leaf heap_free r)
    (call-leaf heap_free k)
    (return (call-leaf unstage rc))))

;; Direct probe for copy_in_bytes_slice: exercises zero-length return status and pending-exception cleanup.
(extern-leaf raw_copy_in "copy_in_bytes_slice"
  ((env i64) (arr i64) (req i64) (mode i64) (maxb i64) (sbuf i64) (scap i64) (out_buf i64) (out_len i64)) -> i64)
(def- t_copy_in ((env i64) (arr i64) (req i64) (mode i64) (maxb i64) (sbuf i64) (scap i64) (out_buf i64) (out_len i64)) -> i64
  (return (sar (shl (call-leaf raw_copy_in env arr req mode maxb sbuf scap out_buf out_len) 32) 32)))
