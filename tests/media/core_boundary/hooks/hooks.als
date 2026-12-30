;;; tests/media/core_boundary/hooks/hooks.als -- What the host calls while core_boundary_test.aln tests it: the tracked heap, the
;;; scripted native library, and the body of the four concurrent decode threads.
;;;
;;; These are leaves because the host calls them from its own worker thread and pthread_create starts one, and an Alien program
;;; can't run its functions on threads it didn't create. The words that several threads share are atomic or guarded by the
;;; tracker's lock. One command runs at a time, and its caller reads the trace only after the host hands the request back
;;; under its mutex.
;;;
;;; Build: --allow-static-mut --verify-ir --allow-extern-leaf <the leaves below>. entry_mods/harness.aln also compares every
;;; amm_* signature here with the generated headers, the host header among them.

(extern-leaf c_malloc "malloc" ((n u64)) -> c-ptr)
(extern-leaf c_calloc "calloc" ((n u64) (size u64)) -> c-ptr)
(extern-leaf c_free "free" ((p c-ptr)) -> void)
(extern-leaf c_yield "sched_yield" () -> void)
(extern-leaf c_exit "exit" ((status i32)) -> void)
(extern-leaf c_write "write" ((fd i32) (text (slice u8) :borrowed)) -> i64)
(extern-leaf host_alloc "amm_host_alloc" ((ctx c-ptr) (n i64)) -> c-ptr)
(extern-leaf host_alloc_meta "amm_host_alloc_meta" ((ctx c-ptr) (slot i64) (n i64)) -> c-ptr)
(extern-leaf sdk_decode "amm_decode" ((in c-ptr) (n u64) (limits c-ptr) (out c-ptr)) -> i32)
(extern-leaf sdk_image_init "amm_image_init" ((img c-ptr)) -> void)
(extern-leaf sdk_image_free "amm_image_free" ((img c-ptr)) -> void)
(extern-leaf cb_profile () -> i64)

;; ---- Memory by address. Address 0 traps. ----

(def- bytes ((p c-ptr)) -> (values (ptr u8 mut) i64) (let ((b (ptr u8 mut) (ptr-cast p (ptr u8 mut)))) (return (values b 0))))
(def- halves ((p c-ptr)) -> (values (ptr u32 mut) i64) (let ((b (ptr u32 mut) (ptr-cast p (ptr u32 mut)))) (return (values b 0))))
(def- words ((p c-ptr)) -> (values (ptr u64 mut) i64) (let ((b (ptr u64 mut) (ptr-cast p (ptr u64 mut)))) (return (values b 0))))

;; Byte i of p, the 32-bit field at word i, and the 64-bit word i.
(def- u8-at ((p c-ptr) (i i64)) -> i64
  (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf bytes p) (return (ptr-load-u8 b i))))
(def- u32-at ((p c-ptr) (i i64)) -> i64
  (let-mv ((b (ptr u32 mut)) (z i64)) (call-leaf halves p) (return (ptr-load-u32 b i))))
(def- u64-at ((p c-ptr) (i i64)) -> i64
  (let-mv ((b (ptr u64 mut)) (z i64)) (call-leaf words p) (return (ptr-load-u64 b i))))
(def- put-u8 ((p c-ptr) (i i64) (v i64)) -> void
  (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf bytes p) (ptr-put-u8! b i (bit-and v 255))))
(def- put-u32 ((p c-ptr) (i i64) (v i64)) -> void
  (let-mv ((b (ptr u32 mut)) (z i64)) (call-leaf halves p) (ptr-put-u32! b i v)))
(def- put-u64 ((p c-ptr) (i i64) (v i64)) -> void
  (let-mv ((b (ptr u64 mut)) (z i64)) (call-leaf words p) (ptr-put-u64! b i v)))

;; ---- Tracked heap ----

;; The suite renames the leaf's malloc and free and the host's calloc and free to these, so their leaks and extra frees show here. Each block ever returned
;; keeps a row of three words, its address, its size and whether it is live, because the C library reuses addresses.
(static-buf rows 196608 :align 8)
(static-i64 row_count 0)
(static-i64 heap_lock 0 :atomic)
(static-i64 fail_malloc 0 :atomic)
;; "MISMATCH tracker full\n" and "MISMATCH free of unknown or dead block\n".
(static-data full_text (array u8 22) (77 73 83 77 65 84 67 72 32 116 114 97 99 107 101 114 32 102 117 108 108 10) :ro)
(static-data dead_text (array u8 39)
  (77 73 83 77 65 84 67 72 32 102 114 101 101 32 111 102 32 117 110 107 110 111 119 110 32 111 114 32 100 101 97 100 32 98 108
   111 99 107 10) :ro)

(def- lock () -> void
  (while (!= (static-atomic-xchg! heap_lock 1 :acquire) 0) (call-leaf c_yield)))
(def- unlock () -> void (static-atomic-xchg! heap_lock 0 :release))

;; Records one block of n bytes and hands it back, or NULL as it came.
(def- tracked-block ((p c-ptr) (n u64)) -> c-ptr
  (let ((at i64 0))
    (if (= p 0) (return 0))
    (call-leaf lock)
    (set! at (* (static-get row_count) 24))
    (if (or (< at 0) (> at 196584)) (progn (call-leaf c_write 2 full_text) (call-leaf c_exit 42) (return 0)))
    (let ((pi i64 p)) (put-u64! rows at pi))
    (put-u64! rows (+ at 8) n)
    (put-u64! rows (+ at 16) 1)
    (static-set! row_count (+ (static-get row_count) 1))
    (call-leaf unlock)
    (return p)))

;; malloc for the leaf. The next call after cb_fail_malloc returns NULL once.
(def amm_track_malloc ((n u64)) -> c-ptr
  (if (!= (static-atomic-xchg! fail_malloc 0) 0) (return 0))
  (return (call-leaf tracked-block (call-leaf c_malloc n) n)))

;; calloc for the host, whose context, error text and requests start zeroed. A failed call records nothing,
;; and a call that succeeded can't have overflowed its size.
(def amm_track_calloc ((n u64) (size u64)) -> c-ptr
  (return (call-leaf tracked-block (call-leaf c_calloc n size) (* n size))))

;; Offset of the live row of p, or -1. The caller holds the lock.
(def- live-row ((p c-ptr)) -> i64
  (let ((at i64 (- (* (static-get row_count) 24) 24)) (pi i64 p))
    (while (and (>= at 0) (<= at 196584))
      (if (and (= (load-u64 rows at) pi) (= (load-u64 rows (+ at 16)) 1)) (return at))
      (set! at (- at 24)))
    (return -1)))

;; free for the leaf and the host. A block that isn't live ends the program with status 42.
(def amm_track_free ((p c-ptr)) -> void (attrs (visibility default))
  (if (= p 0) (return))
  (call-leaf lock)
  (let ((at i64 (call-leaf live-row p)))
    (if (or (< at 0) (> at 196584)) (progn (call-leaf c_write 2 dead_text) (call-leaf c_exit 42) (return)))
    (put-u64! rows (+ at 16) 0)
    (call-leaf unlock)
    (call-leaf c_free p)))

;; Makes the next amm_track_malloc fail.
(def cb_fail_malloc () -> void (static-atomic-store! fail_malloc 1))

;; Live blocks.
(def cb_live_count () -> i64
  (call-leaf lock)
  (let ((n i64 0) (at i64 (- (* (static-get row_count) 24) 24)))
    (while (and (>= at 0) (<= at 196584))
      (set! n (+ n (load-u64 rows (+ at 16))))
      (set! at (- at 24)))
    (call-leaf unlock)
    (return n)))

;; Size that the leaf or the host asked for the live block p, or 0.
(def cb_tracked_size ((p c-ptr)) -> u64
  (call-leaf lock)
  (let* ((at i64 (call-leaf live-row p)) (n i64 (if (and (>= at 0) (<= at 196584)) (load-u64 rows (+ at 8)) 0)))
    (call-leaf unlock)
    (return n)))

;; ---- Scripted native library ----

(static-i64 detach_rc 0 :atomic)
(static-i64 shut_rc 0 :atomic)
(static-i64 teardowns 0 :atomic)
(static-i64 trace_kind 0 :atomic)
(static-i64 calls 0 :atomic)
;; The argument vector of the last command, then its extent and error capacity.
(static-buf trace 112 :align 8)
;; "stub runtime trap"
(static-data trap_text (array u8 18) (115 116 117 98 32 114 117 110 116 105 109 101 32 116 114 97 112 0) :ro)
(static-data addresses (array u64 2) ((static-addr trap_text) (leaf-addr decode_thread)) :ro)

(const-bytes ALLOC_ERROR "stub allocation failed")
(const-bytes CORRUPT_ERROR "stub corrupt input")
(const-bytes EXIF_ERROR "stub exif error")
(const-bytes PROBE_ERROR "stub probe error")
(const-bytes META_ERROR "stub meta error")
(const-bytes META_ALLOC_ERROR "stub meta allocation failed")
(const-bytes META_OFF_ERROR "stub meta unavailable")

(def amm_alien_lib_init () -> i32 (return 0))
(def amm_alien_lib_thread_detach () -> i32
  (static-atomic-xadd! teardowns 1)
  (return (static-atomic-load detach_rc)))
(def amm_alien_lib_shutdown () -> i32
  (static-atomic-xadd! teardowns 1)
  (return (static-atomic-load shut_rc)))
(def amm_alien_last_error () -> c-ptr (let ((p c-ptr (table-ref addresses 0))) (return p)))

;; Status codes of the next teardown.
(def cb_set_teardown ((detach i64) (shut i64)) -> void
  (static-atomic-store! detach_rc detach)
  (static-atomic-store! shut_rc shut))
;; Teardown calls so far.
(def cb_teardowns () -> i64 (return (static-atomic-load teardowns)))
;; Commands so far, and the kind of the last one.
(def cb_execute_calls () -> i64 (return (static-atomic-load calls)))
(def cb_trace_kind () -> i64 (return (static-atomic-load trace_kind)))
;; Word i of the last argument vector, 12 for its extent and 13 for its error capacity.
(def cb_trace ((i i64)) -> i64 (return (load-u64 trace (shl i 3))))

;; Writes text to err as a string that fits cap bytes, and returns rc.
(def- err-reply ((err c-ptr) (cap i64) (rc i64) (text (slice u8))) -> i64
  (if (and (!= err 0) (> cap 0))
    (let ((n i64 (if (>= (len text) cap) (- cap 1) (len text))) (i i64 0))
      (while (< i n) (call-leaf put-u8 err i (at text i)) (set! i (+ i 1)))
      (call-leaf put-u8 err n 0)))
  (return rc))

;; Fills p[0..n) with the bytes seed + 7i.
(def- fill-out ((p c-ptr) (n i64) (seed i64)) -> void
  (let ((i i64 0))
    (while (< i n) (call-leaf put-u8 p i (+ seed (* i 7))) (set! i (+ i 1)))))

;; Clears the 32 bytes of a wire record.
(def- clear-wire ((wire c-ptr)) -> void
  (let ((i i64 0)) (while (< i 4) (call-leaf put-u64 wire i 0) (set! i (+ i 1)))))

;; Image reply for every kind that makes one. The first input byte picks the outcome: 0 succeeds, 1 errors after allocating, 2
;; traps after allocating, 3 lies about the output length, and 4 succeeds with an empty output.
(def- image-reply ((kind i64) (in c-ptr) (ctx c-ptr) (wire c-ptr) (err c-ptr) (cap i64) (source i64)) -> i64
  (let* ((tag i64 (call-leaf u8-at in 0)) (n i64 (if (= tag 4) 0 (+ (call-leaf u8-at in 1) 1)))
         (p c-ptr (call-leaf host_alloc ctx n)))
    (if (= p 0) (return (call-leaf err-reply err cap -5 ALLOC_ERROR)))
    (call-leaf fill-out p n (call-leaf u8-at in 2))
    (call-leaf clear-wire wire)
    (call-leaf put-u32 wire 0 (+ 100 kind))
    (call-leaf put-u32 wire 1 50)
    (call-leaf put-u32 wire 2 4)
    (call-leaf put-u32 wire 3 3)
    (call-leaf put-u32 wire 4 (bit-or (shl source 16) 262))
    (call-leaf put-u32 wire 5 (if (= tag 3) (+ n 1) n))
    (if (= tag 1) (return (call-leaf err-reply err cap -4 CORRUPT_ERROR)))
    (return (if (= tag 2) 0 1))))

;; Probe reply: a 1920x1080 record whose width grows by the third input byte. The first input byte 1 is an error.
(def- probe-reply ((in c-ptr) (wire c-ptr) (err c-ptr) (cap i64)) -> i64
  (if (= (call-leaf u8-at in 0) 1) (return (call-leaf err-reply err cap -2 PROBE_ERROR)))
  (call-leaf put-u32 wire 0 4)
  (call-leaf put-u32 wire 1 (+ 1920 (call-leaf u8-at in 2)))
  (call-leaf put-u32 wire 2 1080)
  (call-leaf put-u32 wire 3 3)
  (call-leaf put-u32 wire 4 8)
  (call-leaf put-u32 wire 5 1)
  (call-leaf put-u32 wire 6 0)
  (call-leaf put-u32 wire 7 6)
  (return 1))

;; Metadata reply: input byte 0 set to 5 asks for only the EXIF slot, and the other values fill all three. 1 is an error and 2 a
;; trap, both after allocating. The decode-only wrapper has no slots to fill.
(def- meta-reply ((in c-ptr) (own c-ptr) (wire c-ptr) (err c-ptr) (cap i64)) -> i64
  (call-leaf clear-wire wire)
  (if (< (call-leaf cb_profile) 1) (return (call-leaf err-reply err cap -2 META_OFF_ERROR)))
  (let ((tag i64 (call-leaf u8-at in 0)) (i i64 0))
    (while (< i 3)
      (let ((n i64 (if (and (= tag 5) (!= i 1)) 0 (+ (+ 4 (* i 3)) (urem (call-leaf u8-at in 1) 7)))))
        (call-leaf put-u32 wire i n)
        (if (!= n 0)
          (let ((q c-ptr (call-leaf host_alloc_meta own i n)))
            (if (= q 0) (return (call-leaf err-reply err cap -5 META_ALLOC_ERROR)))
            (call-leaf fill-out q n (+ (call-leaf u8-at in 2) (* i 40)))))
        (set! i (+ i 1))))
    (if (= tag 1) (return (call-leaf err-reply err cap -4 META_ERROR)))
    (return (if (= tag 2) 0 1))))

;; Words in the argument vector of each kind.
(def- arg-count ((kind i64)) -> i64
  (if (or (= kind 1) (= kind 6) (= kind 8))
    (return 3))
  (if (or (= kind 2) (= kind 9)) (return 7))
  (if (= kind 3) (return 11))
  (if (= kind 4) (return 12))
  (return (if (= kind 7) 9 0)))

;; The one native entry that the worker calls. It records the checked argument vector exactly as the wrapper built it, with -777
;; in the words that the kind doesn't have, and then answers like the real library: kind picks the reply, the first input
;; byte picks the outcome, and a thumbnail that asked for a preview publishes the embedded source unless the fourth input
;; byte forces the main image. The replies depend only on the input, so concurrent callers can't take each other's outcome.
(def amm_native_execute ((kind i64) (args u64) (extent i64) (limits c-ptr) (own c-ptr) (wire c-ptr) (err c-ptr) (cap i64)) -> i64
  (static-atomic-xadd! calls 1)
  (static-atomic-store! trace_kind kind)
  (put-u64! trace 96 extent)
  (put-u64! trace 104 cap)
  (let ((argp c-ptr args) (i i64 0) (n i64 (if (= args 0) 0 (call-leaf arg-count kind))))
    (while (< i 12)
      (put-u64! trace (shl i 3) (if (< i n) (call-leaf u64-at argp i) -777))
      (set! i (+ i 1))))
  (if (or (= args 0) (= limits 0) (= own 0) (= wire 0) (= err 0))
    (return -1))
  (let* ((argp2 c-ptr args) (in c-ptr (call-leaf u64-at argp2 0)))
    (if (= kind 1)
      (let ((orientation i64 (call-leaf u8-at in 0)))
        (if (and (>= orientation 1) (<= orientation 8)) (return orientation))
        (return (call-leaf err-reply err cap -4 EXIF_ERROR))))
    (if (or (= kind 2) (= kind 3)) (return (call-leaf image-reply kind in own wire err cap 0)))
    (if (= kind 4)
      (let ((outp c-ptr (call-leaf u64-at argp2 10))) (call-leaf fill-out outp extent (call-leaf u8-at in 2)) (return 1)))
    (if (= kind 6) (return (call-leaf probe-reply in wire err cap)))
    ;; A region reports a stored orientation and a source, which publication has to clear.
    (if (= kind 7) (return (call-leaf image-reply kind in own wire err cap 1)))
    (if (= kind 8) (return (call-leaf meta-reply in own wire err cap)))
    (if (= kind 9)
      (return (call-leaf image-reply kind in own wire err cap
                         (if (and (= (call-leaf u64-at argp2 6) 1) (= (call-leaf u8-at in 3) 0)) 1 0))))
    (return -1)))

;; ---- Concurrent decodes ----

;; "MISMATCH concurrent decode\n" and "MISMATCH concurrent decode image\n".
(static-data decode_text (array u8 27)
  (77 73 83 77 65 84 67 72 32 99 111 110 99 117 114 114 101 110 116 32 100 101 99 111 100 101 10) :ro)
(static-data image_text (array u8 33)
  (77 73 83 77 65 84 67 72 32 99 111 110 99 117 114 114 101 110 116 32 100 101 99 111 100 101 32 105 109 97 103 101 10) :ro)

;; Whether img is the image that a decode of n bytes with this seed must publish.
(def- image-ok ((img c-ptr) (n i64) (seed i64)) -> i64
  (let ((data c-ptr (call-leaf u64-at img 1)) (i i64 0))
    (if (or (!= (call-leaf u32-at img 0) 48) (= data 0) (!= (call-leaf u64-at img 2) n)) (return 0))
    (if (or (!= (call-leaf u32-at img 6) 102) (!= (call-leaf u32-at img 7) 50) (!= (call-leaf u8-at img 32) 4)
            (!= (call-leaf u32-at img 9) 3))
      (return 0))
    (if (or (!= (call-leaf u8-at img 40) 6) (!= (call-leaf u8-at img 41) 1) (!= (call-leaf u8-at img 42) 0)) (return 0))
    (while (< i n)
      (if (!= (call-leaf u8-at data i) (bit-and (+ seed (* i 7)) 255)) (return 0))
      (set! i (+ i 1)))
    (return 1)))

;; Ends the program with status 42 after a failed decode, or one with a wrong image. The other threads may wait forever then.
(def- need-decode ((ok i64) (text (slice u8) :borrowed)) -> void
  (if (= ok 0) (progn (call-leaf c_write 2 text) (call-leaf c_exit 42))))

;; Decode i of thread num. The input and the image are blocks of their own, so Memcheck sees a byte read or written past them.
(def- decode-once ((num i64) (i i64)) -> void
  (let ((in c-ptr (call-leaf c_malloc 8)) (img c-ptr (call-leaf c_malloc 48)))
    (call-leaf put-u64 in 0 0)
    (call-leaf put-u8 in 1 (+ i num))
    (call-leaf put-u8 in 2 (+ (* num 31) i))
    (call-leaf sdk_image_init img)
    (call-leaf need-decode (if (= (call-leaf sdk_decode in 8 0 img) 0) 1 0) decode_text)
    (call-leaf need-decode (call-leaf image-ok img (+ (+ i num) 1) (+ (* num 31) i)) image_text)
    (call-leaf sdk_image_free img)
    (call-leaf c_free in)
    (call-leaf c_free img)))

;; pthread body. Its two words are the thread number and the decodes done, which are 25 in the end.
(def decode_thread ((arg c-ptr)) -> c-ptr
  (let ((i i64 0))
    (while (< i 25)
      (call-leaf decode-once (call-leaf u64-at arg 0) i)
      (set! i (+ i 1)))
    (call-leaf put-u64 arg 1 i)
    (return 0)))
(def cb_decode_thread () -> u64 (return (table-ref addresses 1)))

;; ---- Random cases ----

;; xorshift64, and the case counter that the final record prints.
(static-i64 rng -7046029254386353131)
(static-i64 case_count 0)
(def cb_rnd64 () -> i64
  (let ((x u64 (static-get rng)))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (static-set! rng x)
    (return x)))
;; A number below n, an odd 64-bit number, and a 32-bit one.
(def cb_rnd ((n i64)) -> i64 (return (urem (call-leaf cb_rnd64) n)))
(def cb_rnd_odd () -> i64 (return (bit-or (call-leaf cb_rnd64) 1)))
(def cb_rnd_i32 () -> i64 (return (sar (shl (call-leaf cb_rnd64) 32) 32)))
(def cb_tally ((n i64)) -> i64
  (static-set! case_count (+ (static-get case_count) n))
  (return (static-get case_count)))
