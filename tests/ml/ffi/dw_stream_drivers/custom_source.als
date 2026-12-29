;;; tests/ml/ffi/dw_stream_drivers/custom_source.als -- A rt_dw_source_t whose functions count their calls.
;;;
;;; The stream calls them on its own threads, where Alien code with a runtime can't run. The first read returns the frame,
;;; borrowed or copied to the caller's scratch buffer. Every later read clears the frame and returns the terminal status,
;;; so a stream that still used a borrowed frame would show. A rewind always fails.

(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((to i64) (from i64) (n i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)

(struct-layout Custom
  (data (array u8 1024)) (size u64) (reads u64) (rewinds u64) (closes u64) (borrow u64) (terminal i64))
(static-data vtable (array u64 3) ((leaf-addr custom_read) (leaf-addr custom_rewind) (leaf-addr custom_close)) :ro)

;; An address as a pointer to 64-bit or 32-bit words.
(def- as64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- ld ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as64 a) (return (ptr-load-u64 p z))))
(def- st ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as64 a) (ptr-put-u64! p z v) (return 0)))
(def- st32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as32 a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
(def- add1 ((a i64)) -> i64 (return (call-leaf st a (+ (call-leaf ld a) 1))))
;; A C int argument.
(def- int32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))

;; Invalid (-1) without a stop descriptor or with a scratch buffer smaller than the frame.
(def- custom_read ((c i64) (scratch i64) (cap i64) (stop i64) (frame i64) (size i64)) -> i64
  (let ((n i64 (call-leaf ld (+ c (offsetof Custom size)))) (seen i64 0))
    (if (or (< (call-leaf int32 stop) 0) (u> n cap)) (return -1))
    (set! seen (call-leaf ld (+ c (offsetof Custom reads))))
    (call-leaf add1 (+ c (offsetof Custom reads)))
    (if (!= seen 0)
      (progn (call-leaf c_memset c 0 n) (return (call-leaf ld (+ c (offsetof Custom terminal))))))
    (if (= (call-leaf ld (+ c (offsetof Custom borrow))) 0)
      (progn (call-leaf c_memcpy scratch c n) (call-leaf st frame scratch))
      (call-leaf st frame c))
    (return (call-leaf st size n))))
(def- custom_rewind ((c i64)) -> i64
  (call-leaf add1 (+ c (offsetof Custom rewinds)))
  (return -2))
(def- custom_close ((c i64)) -> i64 (return (call-leaf add1 (+ c (offsetof Custom closes)))))

;; Fills the source at out, which reads the n bytes at frame, at most 1024. Stores the address of its counters at fix.
(def dw_shim_custom_open ((frame i64) (n i64) (borrow i64) (terminal i64) (out i64) (fix i64)) -> i64
  (let ((c i64 (call-leaf c_calloc 1 (sizeof Custom))))
    (call-leaf c_memcpy c frame n)
    (call-leaf st (+ c (offsetof Custom size)) n)
    (call-leaf st (+ c (offsetof Custom borrow)) (call-leaf int32 borrow))
    (call-leaf st (+ c (offsetof Custom terminal)) (call-leaf int32 terminal))
    (call-leaf st out (table-ref vtable 0))
    (call-leaf st (+ out 8) (table-ref vtable 1))
    (call-leaf st (+ out 16) (table-ref vtable 2))
    (call-leaf st (+ out 24) c)
    (return (call-leaf st fix c))))
;; Stores the three counters as C ints.
(def dw_shim_custom_stats ((c i64) (reads i64) (rewinds i64) (closes i64)) -> i64
  (call-leaf st32 reads (call-leaf ld (+ c (offsetof Custom reads))))
  (call-leaf st32 rewinds (call-leaf ld (+ c (offsetof Custom rewinds))))
  (return (call-leaf st32 closes (call-leaf ld (+ c (offsetof Custom closes))))))
(def dw_shim_custom_free ((c i64)) -> i64 (call-leaf c_free c) (return 0))
