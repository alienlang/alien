;;; tests/ml/recsys_perf/sequence/bar_scalar/stand_in_cuda.als -- A strict libcuda.so.1 for bar_driver.aln on hosts without a
;;; GPU. It runs one kernel, y = silu(x + bias) + res, and proves nothing about the PTX of that kernel.
;;;
;;; Device addresses and handles are not host addresses, and a call that takes one back needs all 64 bits of it. A context owns
;;; its module, kernel and memory. Destroying it ends them all and puts the library back in its state at program start, so cuInit
;;; has to come first again. Every call writes one line with its arguments and its status to the trace, and what it knows of that
;;; line before it reads or writes through a pointer of the caller. The variable STAND_IN plans the run:
;;; "TAG FAIL IDLE POKE VALUE TRACE".
;;;   TAG 180          top byte 0xb4 for every address and handle, as on ARM64 with tagged pointers
;;;   FAIL n           call number n, counted from 1, does nothing and returns 999
;;;   IDLE 1           the kernel writes nothing
;;;   POKE n VALUE v   the kernel also stores the 16 bits v in element n - 1 of the block that holds y
;;;   TRACE path       file for the trace, which must exist: lines go to its end
;;; A number is 0 when it is not used.

(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_strstr "strstr" ((s i64) (part i64)) -> i64)
(extern-leaf c_getenv "getenv" ((name (slice u8) :borrowed)) -> i64)
(extern-leaf c_open "open" ((path i64) (flags i64)) -> i32)
(extern-leaf c_lseek "lseek" ((fd i32) (at i64) (from i64)) -> i64)
(extern-leaf c_close "close" ((fd i32)) -> i64)
(extern-leaf c_write "write" ((fd i32) (p (slice u8) :borrowed)) -> i64)
(extern-leaf c_exp "exp" ((x f64)) -> f64)

;; "STAND_IN" with its terminator.
(static-data plan-name (array u8 9) (83 84 65 78 68 95 73 78 0) :ro)
;; The five numbers of the plan.
(static-buf plan 40 :align 8)

;; Number of calls so far, and the trace file, or -1.
(static-i64 calls 0)
(static-i64 trace -1)
;; Whether cuInit ran, and the live context, module and kernel, or 0. The name of a bf16 kernel ends with bf16.
(static-i64 ready 0)
(static-i64 context 0)
(static-i64 module 0)
(static-i64 kernel 0)
(static-i64 kernel-bf16 0)
;; Status of the last launch, which cuCtxSynchronize returns, and the PTX text of the module.
(static-i64 pending 0)
(static-i64 image 0)
;; 8 rows of a device address, the host block behind it and its size. Address 0 marks a free row.
(static-buf blocks 192 :align 8)
(static-i64 made 0)
;; The line of the trace that the current call writes.
(static-buf line 512 :align 8)
(static-i64 used 0)

;; ---- Memory by address ----

(def- bytes-of ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))
(def- words ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- halves ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- shorts ((p i64)) -> (values (ptr u16 mut) i64) (return (values p 0)))
(def- byte-at ((p i64)) -> i64 (let-mv ((q (ptr u8 mut)) (z i64)) (call-leaf bytes-of p) (return (ptr-load-u8 q z))))
(def- word-at ((p i64)) -> i64 (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf words p) (return (ptr-load-u64 q z))))
(def- half-at ((p i64)) -> i64 (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf halves p) (return (ptr-load-u32 q z))))
(def- short-at ((p i64)) -> i64 (let-mv ((q (ptr u16 mut)) (z i64)) (call-leaf shorts p) (return (ptr-load-u16 q z))))
(def- put-word ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf words p) (ptr-put-u64! q z v) (return 0)))
(def- put-short ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u16 mut)) (z i64)) (call-leaf shorts p) (ptr-put-u16! q z (bit-and v 65535)) (return 0)))

;; Reads the plan and opens the trace at its end. Without a plan every number stays 0.
(def- start () -> i64
  (let ((s i64 (call-leaf c_getenv plan-name)) (k i64 0) (c i64 0) (i i64 0))
    (if (= s 0) (return 0))
    (while (< i 40)
      (set! c (call-leaf byte-at (+ s k)))
      (if (and (>= c 48) (<= c 57))
        (put-u64! plan i (+ (* (load-u64 plan i) 10) (- c 48)))
        (set! i (+ i 8)))
      (set! k (+ k 1)))
    (static-set! trace (call-leaf c_open (+ s k) 1))
    (if (>= (static-get trace) 0) (call-leaf c_lseek (static-get trace) 0 2))
    (return 0)))
;; Number i of the plan.
(def- planned ((i i64)) -> i64 (return (load-u64 plan (* 8 i))))

;; ---- Trace ----

;; Appends one byte to the line. A line that is full stays as it is.
(def- put-byte ((c i64)) -> i64
  (let ((n i64 (static-get used)))
    (if (u< n 512) (progn (put! line n (bit-and c 255)) (static-set! used (+ n 1))))
    (return 0)))
;; Appends a space and the hexadecimal digits of v.
(def- put-hex ((v i64)) -> i64
  (let ((shift i64 60) (d i64 0))
    (call-leaf put-byte 32)
    (while (and (> shift 0) (= (shr v shift) 0)) (set! shift (- shift 4)))
    (while (>= shift 0)
      (set! d (bit-and (shr v shift) 15))
      (call-leaf put-byte (+ d (if (< d 10) 48 87)))
      (set! shift (- shift 4)))
    (return 0)))

;; Starts the line of a call. Returns 999 when this call has to fail, otherwise 0.
(def- begin ((name (slice u8))) -> i64
  (let ((i i64 0) (n i64 (+ (static-get calls) 1)))
    (if (= n 1) (call-leaf start))
    (static-set! calls n)
    (static-set! used 0)
    (while (< i (len name)) (call-leaf put-byte (at name i)) (set! i (+ i 1)))
    (return (if (= n (call-leaf planned 1)) 999 0))))
;; Writes the line so far to the trace. A call does so before it follows a pointer that could crash it.
(def- flush () -> i64
  (if (>= (static-get trace) 0)
    (let ((text (slice u8 mut) (slice-sub line 0 (static-get used))))
      (call-leaf c_write (static-get trace) text)))
  (static-set! used 0)
  (return 0))
;; Ends the line with the status of the call and returns the status.
(def- finish ((status i64)) -> i64
  (call-leaf put-hex status)
  (call-leaf put-byte 10)
  (call-leaf flush)
  (return status))

;; ---- Handles and device memory ----

;; Address or handle low with the planned top byte.
(def- handle ((low i64)) -> i64 (return (+ low (shl (call-leaf planned 0) 56))))
;; Stores a new handle at out and in the trace. Returns 0.
(def- give ((out i64) (v i64)) -> i64
  (call-leaf put-hex v)
  (call-leaf flush)
  (return (call-leaf put-word out v)))

;; Host address of the n bytes at device address d, or 0 unless one block has them all.
(def- host-of ((d i64) (n i64)) -> i64
  (let ((i i64 0) (off i64 0))
    (while (< i 192)
      (set! off (- d (load-u64 blocks i)))
      (if (and (!= (load-u64 blocks i) 0) (u<= off (load-u64 blocks (+ i 16))))
        (if (u<= n (- (load-u64 blocks (+ i 16)) off)) (return (+ (load-u64 blocks (+ i 8)) off))))
      (set! i (+ i 24)))
    (return 0)))
;; Frees the block at device address d, or every block when d is 0. Returns how many there were.
(def- drop ((d i64)) -> i64
  (let ((i i64 0) (n i64 0) (a i64 0))
    (while (< i 192)
      (set! a (load-u64 blocks i))
      (if (and (!= a 0) (or (= d 0) (= a d)))
        (progn
          (call-leaf c_free (load-u64 blocks (+ i 8)))
          (put-u64! blocks i 0)
          (set! n (+ n 1))))
      (set! i (+ i 24)))
    (return n)))
;; Frees everything, closes the trace and puts every static back to its value at program start.
(def- reset_ctx_state () -> i64
  (call-leaf drop 0)
  (call-leaf c_free (static-get image))
  (if (>= (static-get trace) 0) (call-leaf c_close (static-get trace)))
  (static-set! calls 0) (static-set! trace -1) (static-set! ready 0) (static-set! context 0) (static-set! module 0)
  (static-set! kernel 0) (static-set! kernel-bf16 0) (static-set! pending 0) (static-set! image 0) (static-set! made 0)
  (static-set! used 0)
  (let ((i i64 0))
    (while (< i 40) (put-u64! plan i 0) (set! i (+ i 8)))
    (set! i 0)
    (while (< i 192) (put-u64! blocks i 0) (set! i (+ i 8)))
    (set! i 0)
    (while (< i 512) (put-u64! line i 0) (set! i (+ i 8)))
    (return 0)))
;; Hash of n bytes at p for the trace.
(def- hash ((p i64) (n i64)) -> i64
  (let ((h i64 0xcbf29ce484222325) (i i64 0))
    (while (u< i n)
      (set! h (* (bit-xor h (call-leaf byte-at (+ p i))) 0x100000001b3))
      (set! i (+ i 1)))
    (return h)))

;; ---- The kernel ----

;; Value of the 16 bits h, and the 16 bits of a finite x rounded toward zero. A small f16 becomes a zero.
(def- decode ((h i64)) -> f64
  (return (f32->f64 (if (!= (static-get kernel-bf16) 0) (bf16-bits->f32 h) (f16-bits->f32 h)))))
(def- encode ((x f64)) -> i64
  (let* ((u i64 (f32->bits (f64->f32 x))) (sign i64 (bit-and (shr u 16) 32768)) (e i64 (- (bit-and (shr u 23) 255) 112)))
    (if (!= (static-get kernel-bf16) 0) (return (shr u 16)))
    (if (<= e 0) (return sign))
    (return (bit-or sign (bit-or (shl e 10) (bit-and (shr u 13) 1023))))))

;; Element i of the 16-bit tensor at host address p.
(def- elem ((p i64) (i i64)) -> f64 (return (call-leaf decode (call-leaf short-at (+ p (* 2 i))))))
;; Writes y for n elements at host addresses x, res, bias and y, where bias has c elements.
(def- compute ((x i64) (res i64) (bias i64) (y i64) (n i64) (c i64)) -> i64
  (let ((i i64 0) (v f64 0.0) (s f64 0.0))
    (while (< i n)
      (set! v (f64+ (call-leaf elem x i) (call-leaf elem bias (mod i c))))
      (set! s (f64/ v (f64+ 1.0 (call-leaf c_exp (f64- 0.0 v)))))
      (call-leaf put-short (+ y (* 2 i)) (call-leaf encode (f64+ s (call-leaf elem res i))))
      (set! i (+ i 1)))
    (return 0)))

;; Value of parameter i, of 8 bytes, or of 4.
(def- param ((ps i64) (i i64)) -> i64 (return (call-leaf word-at (call-leaf word-at (+ ps (* 8 i))))))
(def- param4 ((ps i64) (i i64)) -> i64 (return (call-leaf half-at (call-leaf word-at (+ ps (* 8 i))))))
;; Host address of the 16-bit tensor in parameters i and i + 1, its address and length. 0 unless it has n elements that one block
;; holds, and starts 2 bytes after a multiple of 16.
(def- tensor ((ps i64) (i i64) (n i64)) -> i64
  (let ((d i64 (call-leaf param ps i)))
    (if (or (!= (call-leaf param ps (+ i 1)) n) (!= (bit-and d 15) 2)) (return 0))
    (return (call-leaf host-of d (* 2 n)))))
;; Runs the kernel. Returns 0, or 719 as when a guard of the kernel traps.
(def- run ((ps i64)) -> i64
  (let* ((r i64 (call-leaf param4 ps 8))
         (c i64 (call-leaf param4 ps 9))
         (n i64 (* r c))
         (x i64 (call-leaf tensor ps 0 n))
         (res i64 (call-leaf tensor ps 2 n))
         (bias i64 (call-leaf tensor ps 4 c))
         (y i64 (call-leaf tensor ps 6 n))
         (at i64 (call-leaf planned 3)))
    (if (or (= n 0) (= x 0) (= res 0) (= bias 0) (= y 0))
      (return 719))
    (if (= (call-leaf planned 2) 0) (call-leaf compute x res bias y n c))
    (if (!= at 0) (call-leaf put-short (+ (- y 4) (* 2 at)) (call-leaf planned 4)))
    (return 0)))

;; ---- The driver API. A status is 0, 1 for a bad argument, 3 before cuInit, 201 without that context, 400 for a bad handle
;; and 500 for a name that is not in the module. A null pointer is a bad argument, but the context comes first ----

(def cuinit ((flags i32)) -> i64
  (let ((e i64 (call-leaf begin (bytes "init"))))
    (call-leaf put-hex flags)
    (if (and (= e 0) (!= flags 0)) (set! e 1))
    (if (= e 0) (static-set! ready 1))
    (return (call-leaf finish e))))
(def cudeviceget ((out i64) (i i32)) -> i64
  (let ((e i64 (call-leaf begin (bytes "device"))))
    (call-leaf put-hex i)
    (if (= e 0) (set! e (cond ((= (static-get ready) 0) 3) ((= out 0) 1) ((!= i 0) 101) (else 0))))
    (call-leaf flush)
    (if (= e 0) (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf halves out) (ptr-put-u32! q z 0)))
    (return (call-leaf finish e))))
(def cuctxcreate_v2 ((out i64) (flags i32) (dev i32)) -> i64
  (let ((e i64 (call-leaf begin (bytes "context"))))
    (call-leaf put-hex flags)
    (call-leaf put-hex dev)
    (if (= e 0)
      (set! e (cond ((= (static-get ready) 0) 3) ((or (= out 0) (!= dev 0) (!= (static-get context) 0)) 1) (else 0))))
    (if (= e 0)
      (progn
        (static-set! context (call-leaf handle 0x920000))
        (call-leaf give out (static-get context))))
    (return (call-leaf finish e))))
(def cuctxdestroy_v2 ((c i64)) -> i64
  (let ((e i64 (call-leaf begin (bytes "destroy"))))
    (call-leaf put-hex c)
    (if (= e 0) (set! e (if (or (= c 0) (!= c (static-get context))) 201 0)))
    (call-leaf finish e)
    (if (= e 0) (call-leaf reset_ctx_state))
    (return e)))
(def cumoduleloaddata ((out i64) (ptx i64)) -> i64
  (let ((e i64 (call-leaf begin (bytes "module"))) (n i64 0))
    (if (= e 0)
      (set! e (cond ((= (static-get context) 0) 201) ((or (= out 0) (= ptx 0) (!= (static-get module) 0)) 1) (else 0))))
    (call-leaf flush)
    (if (= e 0)
      (progn
        (set! n (call-leaf c_strlen ptx))
        (call-leaf put-hex n)
        (if (= n 0) (set! e 1))))
    (if (= e 0)
      (progn
        (static-set! image (call-leaf c_calloc 1 (+ n 1)))
        (call-leaf c_memcpy (static-get image) ptx n)
        (static-set! module (call-leaf handle 0x940000))
        (call-leaf give out (static-get module))))
    (return (call-leaf finish e))))
(def cumodulegetfunction ((out i64) (m i64) (name i64)) -> i64
  (let ((e i64 (call-leaf begin (bytes "kernel"))) (n i64 0))
    (call-leaf put-hex m)
    (if (= e 0)
      (set! e (cond ((= (static-get context) 0) 201)
                    ((or (= m 0) (!= m (static-get module))) 400)
                    ((or (= out 0) (= name 0)) 1)
                    (else 0))))
    (call-leaf flush)
    (if (= e 0)
      (progn
        (set! n (call-leaf c_strlen name))
        (if (or (= n 0) (= (call-leaf c_strstr (static-get image) name) 0)) (set! e 500))))
    (if (= e 0)
      (progn
        (static-set! kernel (call-leaf handle 0x950000))
        (static-set! kernel-bf16 (if (and (>= n 4) (= (call-leaf byte-at (+ name (- n 4))) 98)) 1 0))
        (call-leaf give out (static-get kernel))))
    (return (call-leaf finish e))))

;; Blocks are 64 KiB apart and start at 0x4000, or at 0x10000 with a tag. New memory holds 0x5a bytes.
(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (let ((e i64 (call-leaf begin (bytes "alloc"))) (k i64 (static-get made)) (d i64 0))
    (call-leaf put-hex n)
    (if (= e 0)
      (set! e (cond ((= (static-get context) 0) 201) ((or (= out 0) (= n 0) (u< 65536 n)) 1) ((>= k 8) 2) (else 0))))
    (if (= e 0)
      (progn
        (set! d (call-leaf handle (+ (if (= (call-leaf planned 0) 0) 0x4000 0x10000) (shl k 16))))
        (put-u64! blocks (* 24 (bit-and k 7)) d)
        (put-u64! blocks (+ (* 24 (bit-and k 7)) 8) (call-leaf c_calloc 1 n))
        (put-u64! blocks (+ (* 24 (bit-and k 7)) 16) n)
        (static-set! made (+ k 1))
        (call-leaf c_memset (call-leaf host-of d n) 90 n)
        (call-leaf give out d)))
    (return (call-leaf finish e))))
(def cumemfree_v2 ((d i64)) -> i64
  (let ((e i64 (call-leaf begin (bytes "free"))))
    (call-leaf put-hex d)
    (if (= e 0) (set! e (cond ((= (static-get context) 0) 201) ((= d 0) 1) ((= (call-leaf drop d) 1) 0) (else 1))))
    (return (call-leaf finish e))))

;; Copies between a host block and n bytes at device address d. The trace has the hash of the bytes.
(def- copy ((e i64) (d i64) (h i64) (n i64) (up i64)) -> i64
  (let ((p i64 (call-leaf host-of d n)))
    (call-leaf put-hex d)
    (call-leaf put-hex n)
    (if (= e 0) (set! e (cond ((= (static-get context) 0) 201) ((or (= p 0) (= h 0)) 1) (else (static-get pending)))))
    (call-leaf flush)
    (if (= e 0)
      (progn
        (if (= up 0) (call-leaf c_memcpy h p n) (call-leaf c_memcpy p h n))
        (call-leaf put-hex (call-leaf hash p n))))
    (return (call-leaf finish e))))
(def cumemcpyhtod_v2 ((d i64) (h i64) (n i64)) -> i64 (return (call-leaf copy (call-leaf begin (bytes "upload")) d h n 1)))
(def cumemcpydtoh_v2 ((h i64) (d i64) (n i64)) -> i64 (return (call-leaf copy (call-leaf begin (bytes "download")) d h n 0)))

;; Runs the kernel on the grid that covers its output. Like the real driver, a trap shows up in the next call that waits.
(def culaunchkernel ((f i64) (gx i32) (gy i32) (gz i32) (bx i32) (by i32) (bz i32)
                     (shared i32) (stream i64) (ps i64) (extra i64)) -> i64
  (let ((e i64 (call-leaf begin (bytes "launch")))
        (i i64 0))
    (call-leaf put-hex f)
    (call-leaf put-hex gx)
    (call-leaf put-hex gy)
    (call-leaf put-hex gz)
    (call-leaf put-hex bx)
    (call-leaf put-hex by)
    (call-leaf put-hex bz)
    (call-leaf put-hex shared)
    (call-leaf put-hex stream)
    (call-leaf put-hex extra)
    (if (= e 0)
      (set! e (cond ((= (static-get context) 0) 201)
                    ((or (= f 0) (!= f (static-get kernel))) 400)
                    ((or (= ps 0) (!= stream 0) (!= extra 0)) 1)
                    (else 0))))
    (call-leaf flush)
    (while (and (= e 0) (< i 10))
      (if (= (call-leaf word-at (+ ps (* 8 i))) 0) (set! e 1))
      (set! i (+ i 1)))
    (if (= e 0)
      (progn
        (set! i 0)
        (while (< i 8) (call-leaf put-hex (call-leaf param ps i)) (set! i (+ i 1)))
        (while (< i 10) (call-leaf put-hex (call-leaf param4 ps i)) (set! i (+ i 1)))
        (static-set! pending
          (if (and (= gx 2)
                (= gy 3)
                (= gz 1)
                (= bx 256)
                (= by 1)
                (= bz 1)
                (= shared 0))
            (call-leaf run ps)
            719))))
    (return (call-leaf finish e))))
(def cuctxsynchronize () -> i64
  (let ((e i64 (call-leaf begin (bytes "wait"))))
    (if (= e 0) (set! e (if (= (static-get context) 0) 201 (static-get pending))))
    (return (call-leaf finish e))))
