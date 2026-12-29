;;; tests/ml/llm/pure_drivers/prelude.als -- Shared first part of the Typed Alien-S test drivers under tests/ml.
;;;
;;; driver_build.aln joins this file, the generated C record accessors and the parts of one driver into one module. The drivers
;;; run in processes that also load C code, mock libraries and signal handlers, so they use no Alien runtime.
;;;
;;; Every buffer that a test hands to the code under test is a separate heap block of the exact size, and `raw` leaves it
;;; uninitialized, so Memcheck sees a one-byte overrun and a word that the callee forgot to write.

(extern-leaf c_malloc "malloc" ((n usize)) -> u64)
(extern-leaf c_free "free" ((p c-ptr)) -> i64)
(extern-leaf c_memset "memset" ((p c-ptr) (v i64) (n usize)) -> u64)
(extern-leaf c_memcpy "memcpy" ((d c-ptr) (s c-ptr) (n usize)) -> u64)
(extern-leaf c_strlen "strlen" ((s c-ptr)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p c-ptr) (n usize)) -> i64)
(extern-leaf c_creat "creat" ((path c-ptr) (mode i64)) -> i64)
(extern-leaf c_open "open" ((path c-ptr) (flags i64)) -> i64)
(extern-leaf c_close "close" ((fd i64)) -> i64)
(extern-leaf c_exit "exit" ((code i64)) -> i64)
(extern-leaf c_clock "clock_gettime" ((clock i64) (ts c-ptr)) -> i64)

;; A leaf that takes a literal takes it first and copies it before any other call. The verifier refuses a read-only address
;; that is spilled to the stack or still sits in an argument register at an external call.

;; ---- Memory by address. The index counts elements, and address 0 traps. ----

(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- as_u16p ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_f32p ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
(def- as_f64p ((a i64)) -> (values (ptr f64 mut) i64) (return (values a 0)))

;; Low 32 bits of a C int result, sign-extended. A C callee leaves the upper half undefined.
(def- int ((v i64)) -> i64 (return (sar (shl v 32) 32)))

(def- u8_at ((a c-ptr) (i i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p (+ a i)) (return (ptr-load-u8 p z))))
(def- u32_at ((a c-ptr) (i i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p (+ a (shl i 2))) (return (ptr-load-u32 p z))))
(def- i32_at ((a c-ptr) (i i64)) -> i64 (return (call-leaf int (call-leaf u32_at a i))))
(def- i64_at ((a c-ptr) (i i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p (+ a (shl i 3))) (return (ptr-load-u64 p z))))
(def- f32_at ((a c-ptr) (i i64)) -> f32
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p (+ a (shl i 2))) (return (ptr-load-f32 p z))))
(def- f64_at ((a c-ptr) (i i64)) -> f64
  (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64p (+ a (shl i 3))) (return (ptr-load-f64 p z))))

(def- put8 ((a c-ptr) (i i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p (+ a i)) (ptr-put-u8! p z (bit-and v 255)) (return 0)))
(def- put16 ((a c-ptr) (i i64) (v i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p (+ a (shl i 1)))
    (ptr-put-u16! p z (bit-and v 65535))
    (return 0)))
(def- put32 ((a c-ptr) (i i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p (+ a (shl i 2)))
    (ptr-put-u32! p z (bit-and v 0xffffffff))
    (return 0)))
(def- put64 ((a c-ptr) (i i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p (+ a (shl i 3))) (ptr-put-u64! p z v) (return 0)))
(def- putf32 ((a c-ptr) (i i64) (v f32)) -> i64
  (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p (+ a (shl i 2))) (ptr-put-f32! p z v) (return 0)))
(def- putf64 ((a c-ptr) (i i64) (v f64)) -> i64
  (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64p (+ a (shl i 3))) (ptr-put-f64! p z v) (return 0)))

;; ---- Output and checks ----

;; Words of cells.als: 0 counts the checks, 1 to 3 belong to the buffer list below, and 4 is for the driver.
(extern-leaf drv_cell ((i i64)) -> i64)
(extern-leaf drv_cell_set ((i i64) (v i64)) -> i64)

;; Checks that have run. A failure prints the number, which tells apart checks with one message in a loop.
(def- checks_run () -> i64 (return (call-leaf drv_cell 0)))

;; Append a decimal number of at least `width` digits at d and return its length.
(def- put_num ((d c-ptr) (v i64) (width i64)) -> i64
  (let* ((neg i64 (if (< v 0) 1 0)) (m i64 (if (< v 0) (- 0 v) v)) (n i64 0) (i i64 0) (tmp i64 0))
    (while (or (!= m 0) (< n width))
      (call-leaf put8 d (+ neg n) (+ 48 (urem m 10)))
      (set! m (udiv m 10))
      (set! n (+ n 1)))
    (while (< i (shr n 1))
      (set! tmp (call-leaf u8_at d (+ neg i)))
      (call-leaf put8 d (+ neg i) (call-leaf u8_at d (+ neg (- (- n 1) i))))
      (call-leaf put8 d (+ neg (- (- n 1) i)) tmp)
      (set! i (+ i 1)))
    (if (= neg 1) (call-leaf put8 d 0 45))
    (return (+ n neg))))

;; Append the literal s at d and return its length.
(def- put_lit ((d c-ptr) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s))
      (call-leaf put8 d i (at s i))
      (set! i (+ i 1)))
    (return (len s))))

;; Append the C string at s and return its length.
(def- put_str ((d c-ptr) (s c-ptr)) -> i64
  (let ((n i64 (call-leaf c_strlen s)))
    (call-leaf c_memcpy d s n)
    (return n)))

;; Append v / 10^digits, where v is a scaled number.
(def- put_fixed ((d c-ptr) (v i64) (digits i64)) -> i64
  (let ((n i64 0) (i i64 0) (pow i64 1))
    (while (< i digits)
      (set! pow (* pow 10))
      (set! i (+ i 1)))
    (set! n (call-leaf put_num d (/ v pow) 1))
    (call-leaf put8 d n 46)
    (return (+ (+ n 1) (call-leaf put_num (+ d (+ n 1)) (mod v pow) digits)))))

;; Write text at d with a NUL and return its length. f holds n bytes, and each directive in it takes the next argument.
(def- fmt_run ((d c-ptr) (f c-ptr) (n i64) (args c-ptr)) -> i64
  (let ((i i64 0) (w i64 0) (c i64 0) (v i64 0) (ap i64 0))
    (while (< i n)
      (set! c (call-leaf u8_at f i))
      (if (and (= c 37) (< i (- n 1)))
        (progn
          (set! i (+ i 1))
          (set! c (call-leaf u8_at f i))
          (set! v (call-leaf i64_at args ap))
          (set! ap (+ ap 1))
          (cond
            ((= c 115) (set! w (+ w (call-leaf put_str (+ d w) v))))
            ((= c 100) (set! w (+ w (call-leaf put_num (+ d w) v 1))))
            ((= c 51) (set! w (+ w (call-leaf put_num (+ d w) v 3))))
            ((= c 44) (if (!= v 0) (set! w (+ w (call-leaf put_lit (+ d w) (bytes ","))))))
            (else (set! w (+ w (call-leaf put_fixed (+ d w) v (- c 48)))))))
        (progn
          (call-leaf put8 d w c)
          (set! w (+ w 1))))
      (set! i (+ i 1)))
    (call-leaf put8 d w 0)
    (return w)))
;; The six arguments and a copy of the literal s, in one block that the caller frees. The literal moves to the heap because
;; the verifier refuses a read-only address that the allocator spills to the stack.
(def- fmt_block ((s (slice u8)) (a0 i64) (a1 i64)) -> c-ptr
  (let ((p c-ptr (call-leaf c_malloc (+ 49 (len s)))))
    (call-leaf put_lit (+ p 48) s)
    (call-leaf put64 p 0 a0)
    (call-leaf put64 p 1 a1)
    (return p)))
;; Text from the literal s. The directives are:
;;   %s C string   %d number   %3 number of at least three digits   %, a comma unless the argument is 0
;;   %4 and %2 a number scaled by 10000 and by 100, with four and two decimals
(def- fmt6 ((d c-ptr) (s (slice u8)) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64
  (let ((n i64 (len s)) (p c-ptr (call-leaf fmt_block s a0 a1)))
    (return (call-leaf fmt_rest d p n a2 a3 a4 a5))))
;; Add the last arguments to a block with n bytes of text, format it and free it.
(def- fmt_rest ((d c-ptr) (p c-ptr) (n i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64
  (call-leaf put64 p 2 a2)
  (call-leaf put64 p 3 a3)
  (call-leaf put64 p 4 a4)
  (call-leaf put64 p 5 a5)
  (let ((w i64 (call-leaf fmt_run d (+ p 48) n p)))
    (call-leaf c_free p)
    (return w)))
(def- fmt1 ((d c-ptr) (s (slice u8)) (a0 i64)) -> i64 (return (call-leaf fmt6 d s a0 0 0 0 0 0)))
(def- fmt2 ((d c-ptr) (s (slice u8)) (a0 i64) (a1 i64)) -> i64 (return (call-leaf fmt6 d s a0 a1 0 0 0 0)))

;; Write all n bytes at p to fd. Returns 1, or 0 on an error.
(def- write_all ((fd i64) (p c-ptr) (n i64)) -> i64
  (let ((w i64 0) (off i64 0))
    (while (> n 0)
      (set! w (call-leaf c_write fd (+ p off) n))
      (if (<= w 0) (return 0))
      (set! off (+ off w))
      (set! n (- n w)))
    (return 1)))

;; Print text to fd 1 or 2. See fmt6 for the directives.
(def- say6 ((fd i64) (s (slice u8)) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64
  (let ((n i64 (len s)) (p c-ptr (call-leaf fmt_block s a0 a1)) (b c-ptr 0))
    (set! b (call-leaf c_malloc 4096))
    (call-leaf write_all fd b (call-leaf fmt_rest b p n a2 a3 a4 a5))
    (return (call-leaf c_free b))))
(def- say0 ((fd i64) (s (slice u8))) -> i64 (return (call-leaf say6 fd s 0 0 0 0 0 0)))
(def- say1 ((fd i64) (s (slice u8)) (a0 i64)) -> i64 (return (call-leaf say6 fd s a0 0 0 0 0 0)))
(def- say2 ((fd i64) (s (slice u8)) (a0 i64) (a1 i64)) -> i64 (return (call-leaf say6 fd s a0 a1 0 0 0 0)))

;; Report a failed check and stop the process with status 1.
(def- fail ((what (slice u8))) -> i64
  (call-leaf say1 2 (bytes "DRIVER_FAIL: check %d: ") (call-leaf checks_run))
  (call-leaf say0 2 what)
  (call-leaf say0 2 (bytes "\n"))
  (return (call-leaf c_exit 1)))

;; Count a check and return its result.
(def- count_check ((ok i64)) -> i64
  (call-leaf drv_cell_set 0 (+ (call-leaf checks_run) 1))
  (return ok))
;; Count a check and fail unless ok is nonzero.
(def- chk ((what (slice u8)) (ok i64)) -> i64
  (if (!= (call-leaf count_check ok) 0) (return 1))
  (return (call-leaf fail what)))

;; ---- Buffers ----
;; `mark` starts a scope and `release` frees the buffers made since then, last first. A leaf that calls `raw`, `zeroed`, `z`,
;; `exact`, `join` or a list form returns them this way or passes the duty to its caller.

;; Address of the list of live buffers, its length and its capacity.
(def- pool () -> i64 (return (call-leaf drv_cell 1)))
(def- pool_n () -> i64 (return (call-leaf drv_cell 2)))
(def- pool_cap () -> i64 (return (call-leaf drv_cell 3)))

;; Remember buffer p for `release` and return it.
(def- keep ((p c-ptr)) -> c-ptr
  (if (= p 0) (call-leaf fail (bytes "out of memory")))
  (if (= (call-leaf pool_n) (call-leaf pool_cap))
    (let* ((cap i64 (+ (* (call-leaf pool_cap) 2) 64)) (q c-ptr (call-leaf c_malloc (shl cap 3))))
      (if (= q 0) (call-leaf fail (bytes "out of memory")))
      (if (> (call-leaf pool_n) 0) (call-leaf c_memcpy q (call-leaf pool) (shl (call-leaf pool_n) 3)))
      (call-leaf c_free (call-leaf pool))
      (call-leaf drv_cell_set 1 q)
      (call-leaf drv_cell_set 3 cap)))
  (call-leaf put64 (call-leaf pool) (call-leaf pool_n) p)
  (call-leaf drv_cell_set 2 (+ (call-leaf pool_n) 1))
  (return p))

;; Start a scope.
(def- mark () -> i64 (return (call-leaf pool_n)))
;; Free every buffer made since the mark m.
(def- release ((m i64)) -> i64
  (while (> (call-leaf pool_n) m)
    (call-leaf drv_cell_set 2 (- (call-leaf pool_n) 1))
    (call-leaf c_free (call-leaf i64_at (call-leaf pool) (call-leaf pool_n))))
  (return 0))
;; Free the newest buffer.
(def- release_last () -> i64 (return (call-leaf release (- (call-leaf pool_n) 1))))

;; Uninitialized buffer of exactly n bytes.
(def- raw ((n i64)) -> c-ptr (return (call-leaf keep (call-leaf c_malloc n))))
;; Zeroed buffer of exactly n bytes. It avoids calloc, which the mock CUDA driver makes fail on purpose.
(def- zeroed ((n i64)) -> c-ptr (return (call-leaf c_memset (call-leaf raw n) 0 n)))
;; Buffer with exactly the bytes of s and no NUL, for a callee that takes a length.
(def- exact ((s (slice u8))) -> c-ptr
  (let ((p c-ptr (call-leaf raw (len s))))
    (call-leaf put_lit p s)
    (return p)))
;; NUL-terminated copy of s.
(def- z ((s (slice u8))) -> c-ptr
  (let ((p c-ptr (call-leaf raw (+ (len s) 1))))
    (call-leaf put8 p (call-leaf put_lit p s) 0)
    (return p)))
;; NUL-terminated path: the directory dir and then s, which starts with a slash.
(def- join ((s (slice u8)) (dir c-ptr)) -> c-ptr
  (let* ((q c-ptr (call-leaf z s)) (p c-ptr (call-leaf raw (+ (+ (call-leaf c_strlen dir) (call-leaf c_strlen q)) 1))))
    (call-leaf fmt2 p (bytes "%s%s") dir q)
    (return p)))

;; ---- Arrays written as text: numbers separated by one space. `z` keeps the text until the scope ends. ----

;; Number of entries in the text q, which isn't empty.
(def- entries ((q c-ptr)) -> i64
  (let ((i i64 0) (n i64 1))
    (while (!= (call-leaf u8_at q i) 0)
      (if (= (call-leaf u8_at q i) 32) (set! n (+ n 1)))
      (set! i (+ i 1)))
    (return n)))

;; Whether byte c belongs to a number.
(def- in_entry ((c i64)) -> i64 (return (if (or (= c 0) (= c 32)) 0 1)))

;; Text after the first entry of q.
(def- next_entry ((q c-ptr)) -> c-ptr
  (let ((i i64 0))
    (while (= (call-leaf in_entry (call-leaf u8_at q i)) 1) (set! i (+ i 1)))
    (return (if (= (call-leaf u8_at q i) 32) (+ q (+ i 1)) (+ q i)))))

;; Digits of the first entry as an integer. A minus sign negates it and a point is skipped.
(def- entry_int ((q c-ptr)) -> i64
  (let ((v i64 0) (neg i64 0) (i i64 0) (c i64 (call-leaf u8_at q 0)))
    (while (= (call-leaf in_entry c) 1)
      (cond ((= c 45) (set! neg 1))
            ((!= c 46) (set! v (+ (* v 10) (- c 48)))))
      (set! i (+ i 1))
      (set! c (call-leaf u8_at q i)))
    (return (if (= neg 1) (- 0 v) v))))

;; Ten to the number of digits after the point of the first entry.
(def- entry_scale ((q c-ptr)) -> f64
  (let ((p f64 1.0) (seen i64 0) (i i64 0) (c i64 (call-leaf u8_at q 0)))
    (while (= (call-leaf in_entry c) 1)
      (if (= seen 1) (set! p (f64* p 10.0)))
      (if (= c 46) (set! seen 1))
      (set! i (+ i 1))
      (set! c (call-leaf u8_at q i)))
    (return p)))

;; int32_t or uint32_t array.
(def- i32s ((s (slice u8))) -> c-ptr
  (let* ((q c-ptr (call-leaf z s)) (p c-ptr (call-leaf raw (shl (call-leaf entries q) 2))) (k i64 0))
    (while (!= (call-leaf u8_at q 0) 0)
      (call-leaf put32 p k (call-leaf entry_int q))
      (set! q (call-leaf next_entry q))
      (set! k (+ k 1)))
    (return p)))
;; int64_t or uint64_t array.
(def- i64s ((s (slice u8))) -> c-ptr
  (let* ((q c-ptr (call-leaf z s)) (p c-ptr (call-leaf raw (shl (call-leaf entries q) 3))) (k i64 0))
    (while (!= (call-leaf u8_at q 0) 0)
      (call-leaf put64 p k (call-leaf entry_int q))
      (set! q (call-leaf next_entry q))
      (set! k (+ k 1)))
    (return p)))
;; uint16_t array.
(def- u16s ((s (slice u8))) -> c-ptr
  (let* ((q c-ptr (call-leaf z s)) (p c-ptr (call-leaf raw (shl (call-leaf entries q) 1))) (k i64 0))
    (while (!= (call-leaf u8_at q 0) 0)
      (call-leaf put16 p k (call-leaf entry_int q))
      (set! q (call-leaf next_entry q))
      (set! k (+ k 1)))
    (return p)))
;; float array. Each entry has few enough digits that the division rounds once.
(def- f32s ((s (slice u8))) -> c-ptr
  (let* ((q c-ptr (call-leaf z s)) (p c-ptr (call-leaf raw (shl (call-leaf entries q) 2))) (k i64 0))
    (while (!= (call-leaf u8_at q 0) 0)
      (call-leaf putf32 p k (f64->f32 (f64/ (i64->f64 (call-leaf entry_int q)) (call-leaf entry_scale q))))
      (set! q (call-leaf next_entry q))
      (set! k (+ k 1)))
    (return p)))

;; Nanoseconds and seconds of the monotonic clock.
(def- now_ns () -> i64
  (let* ((ts c-ptr (call-leaf c_malloc 16)) (r i64 0))
    (call-leaf c_clock (call-leaf clock_monotonic) ts)
    (set! r (+ (* (call-leaf i64_at ts 0) 1000000000) (call-leaf i64_at ts 1)))
    (call-leaf c_free ts)
    (return r)))
(def- now_s () -> f64 (return (f64* (i64->f64 (call-leaf now_ns)) 0.000000001)))
