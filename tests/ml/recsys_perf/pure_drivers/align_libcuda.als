;;; A strict stand-in for the 11 functions of libcuda.so.1 that align_probe_driver.aln can call, for hosts without a GPU. It
;;; runs no kernel: it checks each handle and argument of the FP8 quantizers, answers with status codes of the real driver, and
;;; writes every call with its values to stderr as a line "STANDIN name values -> status".
;;;
;;; Handles and device addresses are small numbers, or with STANDIN_TAG in the environment the same numbers below a top byte
;;; of 0xb4, as tagged addresses on ARM64 have. No call may use one after cuCtxDestroy_v2.
;;;
;;; As in the real driver, every call before cuInit returns 3, and one that needs a context returns 201 without it. Unlike
;;; there, cuCtxDestroy_v2 also undoes cuInit, so that a second context starts from exactly what the first one did.
;;;
;;; Function NAME of libcuda is standin_NAME here, which the compiler writes in lower case. The suite gives each one the name
;;; that callers look up when it builds the library.

;; A slice is its address and its length. getenv ignores the length.
(extern-leaf c_write "write" ((fd i64) (text (slice u8) :borrowed)) -> i64)
(extern-leaf c_getenv "getenv" ((name (slice u8) :borrowed)) -> i64)

(static-data tag-name (array u8 12) (83 84 65 78 68 73 78 95 84 65 71 0) :ro)
(static-buf line 512 :align 8)
(static-i64 line-end 0)

;; 1 after cuInit, which also chooses the top byte of every handle.
(static-i64 started 0)
(static-i64 tag 0)
;; The context and what belongs to it: whether it lives, modules, kernels, device blocks (first address and size of each),
;; the bytes that all blocks took, and the error that stays after a trap. A kernel name has 64 bytes.
(static-i64 context 0)
(static-i64 modules 0)
(static-i64 functions 0)
(static-i64 blocks 0)
(static-i64 heap 0)
(static-i64 fault 0)
(static-buf names 128 :align 8)
(static-buf block-table 256 :align 8)

;; Sets everything but the trace line to 0, as it was when the library was loaded.
(def- reset_ctx_state () -> i64
  (static-set! started 0)
  (static-set! tag 0)
  (static-set! context 0)
  (static-set! modules 0)
  (static-set! functions 0)
  (static-set! blocks 0)
  (static-set! heap 0)
  (static-set! fault 0)
  (let ((i i64 0))
    (while (< i 128) (put! names i 0) (set! i (+ i 1)))
    (set! i 0)
    (while (< i 256) (put! block-table i 0) (set! i (+ i 1)))
    (return 0)))

;; ---- The trace ----

;; Adds one byte to the line.
(def- put_byte ((c i64)) -> i64
  (let ((i i64 (static-get line-end)))
    (put! line i c)
    (static-set! line-end (+ i 1))
    (return 0)))
;; Adds a text.
(def- say ((text (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len text)) (call-leaf put_byte (at text i)) (set! i (+ i 1)))
    (return 0)))
;; Adds a space and v in hexadecimal.
(def- hex ((v i64)) -> i64
  (let ((shift i64 60) (d i64 0))
    (call-leaf put_byte 32)
    (while (and (> shift 0) (= (shr v shift) 0)) (set! shift (- shift 4)))
    (while (>= shift 0)
      (set! d (bit-and (shr v shift) 15))
      (call-leaf put_byte (+ d (if (< d 10) 48 87)))
      (set! shift (- shift 4)))
    (return 0)))
;; The same for an int argument, whose upper half a caller leaves undefined. Gives its low half.
(def- hex32 ((v i64)) -> i64
  (call-leaf hex (bit-and v 0xffffffff))
  (return (bit-and v 0xffffffff)))
;; Starts the line of a call.
(def- begin ((name (slice u8))) -> i64
  (static-set! line-end 0)
  (call-leaf say (bytes "STANDIN "))
  (return (call-leaf say name)))
;; Ends it with the status rc, writes it and returns rc.
(def- end ((rc i64)) -> i64
  (call-leaf say (bytes " ->"))
  (call-leaf hex rc)
  (call-leaf put_byte 10)
  (slice-sub written line 0 (static-get line-end))
  (call-leaf c_write 2 written)
  (return rc))

;; ---- Memory by address ----

(def- word_at ((p i64)) -> i64 (let ((s (slice u8) (slice-from-addr p 8))) (return (load-u64 s 0))))
(def- half_at ((p i64)) -> i64 (let ((s (slice u8) (slice-from-addr p 4))) (return (load-u32 s 0))))
;; Address p as a pointer to 32-bit words, two of which a handle takes.
(def- halves ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
;; Stores the handle v at address p and adds it to the line.
(def- give ((p i64) (v i64)) -> i64
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf halves p)
    (ptr-put-u32! q z (bit-and v 0xffffffff))
    (ptr-put-u32! q (+ z 1) (shr v 32))
    (return (call-leaf hex v))))
;; FNV-1a hash of n bytes at p.
(def- hash_of ((p i64) (n i64)) -> i64
  (let ((h i64 0xcbf29ce484222325) (i i64 0))
    (let ((s (slice u8) (slice-from-addr p n)))
      (while (< i n) (set! h (* (bit-xor h (at s i)) 0x100000001b3)) (set! i (+ i 1))))
    (return h)))

;; Handle number low of this run, whose top byte is 0 or 0xb4.
(def- handle ((low i64)) -> i64 (return (bit-or (static-get tag) low)))
;; Number i of the handles base, base + 0x100 and so on below count, or -1.
(def- number ((h i64) (base i64) (count i64)) -> i64
  (let ((i i64 (shr (- h (call-leaf handle base)) 8)))
    (return (if (and (u< i count) (= (call-leaf handle (+ base (shl i 8))) h)) i -1))))
;; 1 when the n bytes at device address p lie in a live block.
(def- inside ((p i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i (static-get blocks))
      (let ((first i64 (load-u64 block-table (shl i 4))) (size i64 (load-u64 block-table (+ (shl i 4) 8))))
        (if (and (u>= p first) (u<= n size)) (if (u<= (- p first) (- size n)) (return 1))))
      (set! i (+ i 1)))
    (return 0)))
;; Status of a call that needs the context: 0, 3 before cuInit, 201 without a context, or the error of an earlier trap.
(def- ready () -> i64
  (return
    (cond
      ((= (static-get started) 0) 3)
      ((= (static-get context) 0) 201)
      (t (static-get fault)))))

;; ---- The driver ----

(def standin_cuInit ((flags i64)) -> i64
  (call-leaf begin (bytes "cuInit"))
  (if (!= (bit-and flags 0xffffffff) 0) (return (call-leaf end 1)))
  (static-set! tag (if (= (call-leaf c_getenv tag-name) 0) 0 0xb400000000000000))
  (static-set! started 1)
  (return (call-leaf end 0)))

(def standin_cuDeviceGet ((dev i64) (ordinal i64)) -> i64
  (call-leaf begin (bytes "cuDeviceGet"))
  (if (= (static-get started) 0) (return (call-leaf end 3)))
  (if (!= (call-leaf hex32 ordinal) 0) (return (call-leaf end 101)))
  (let-mv ((q (ptr u32 mut)) (z i64)) (call-leaf halves dev)
    (ptr-put-u32! q z 0)
    (return (call-leaf end 0))))

(def standin_cuCtxCreate_v2 ((out i64) (flags i64) (dev i64)) -> i64
  (call-leaf begin (bytes "cuCtxCreate_v2"))
  (call-leaf hex32 flags)
  (if (= (static-get started) 0) (return (call-leaf end 3)))
  (if (or (!= (call-leaf hex32 dev) 0) (!= (static-get context) 0)) (return (call-leaf end 101)))
  (static-set! context 1)
  (call-leaf give out (call-leaf handle 0x4000))
  (return (call-leaf end 0)))

(def standin_cuCtxDestroy_v2 ((ctx i64)) -> i64
  (call-leaf begin (bytes "cuCtxDestroy_v2"))
  (call-leaf hex ctx)
  (if (= (static-get started) 0) (return (call-leaf end 3)))
  (if (or (= (static-get context) 0) (!= ctx (call-leaf handle 0x4000))) (return (call-leaf end 201)))
  (call-leaf reset_ctx_state)
  (return (call-leaf end 0)))

(def standin_cuCtxSynchronize () -> i64
  (call-leaf begin (bytes "cuCtxSynchronize"))
  (return (call-leaf end (call-leaf ready))))

;; Keeps the name of the first kernel in a text as that of module m. Returns 218 for a text without one.
(def- keep_name ((text (slice u8)) (entry (slice u8)) (m i64)) -> i64
  (let ((i i64 0) (n i64 0))
    (while (< n (len entry))
      (if (= (at text i) 0) (return 218))
      (set! n (if (= (at text i) (at entry n)) (+ n 1) 0))
      (set! i (+ i 1)))
    (set! n 0)
    (while (and (> (at text i) 32) (!= (at text i) 40) (< n 63))
      (put! names (+ (shl m 6) n) (at text i))
      (set! n (+ n 1))
      (set! i (+ i 1)))
    (return 0)))

(def standin_cuModuleLoadData ((out i64) (image i64)) -> i64
  (call-leaf begin (bytes "cuModuleLoadData"))
  (let ((m i64 (static-get modules)) (rc i64 (call-leaf ready)))
    (if (!= rc 0) (return (call-leaf end rc)))
    (if (or (= image 0) (> m 1)) (return (call-leaf end 200)))
    (let ((text (slice u8) (slice-from-addr image 0x100000)))
      (set! rc (call-leaf keep_name text (bytes ".entry ") m)))
    (if (!= rc 0) (return (call-leaf end rc)))
    (static-set! modules (+ m 1))
    (call-leaf give out (call-leaf handle (+ 0x5000 (shl m 8))))
    (return (call-leaf end 0))))

;; Adds a kernel name to the line. Returns 1 when it is the name of module m.
(def- same_name ((name (slice u8)) (m i64)) -> i64
  (let ((i i64 0) (same i64 1))
    (while (and (< i 63) (!= (at name i) 0))
      (if (!= (at name i) (at names (+ (shl m 6) i))) (set! same 0))
      (call-leaf put_byte (at name i))
      (set! i (+ i 1)))
    (return (if (and (> i 0) (= (at names (+ (shl m 6) i)) 0)) same 0))))

;; Gives the kernel of a module, whose handle has the number of the module.
(def standin_cuModuleGetFunction ((out i64) (module i64) (name i64)) -> i64
  (call-leaf begin (bytes "cuModuleGetFunction"))
  (call-leaf hex module)
  (call-leaf put_byte 32)
  (let ((m i64 (call-leaf number module 0x5000 (static-get modules))) (rc i64 (call-leaf ready)))
    (if (!= rc 0) (return (call-leaf end rc)))
    (if (or (< m 0) (> m 1) (= name 0)) (return (call-leaf end 400)))
    (let ((text (slice u8) (slice-from-addr name 64)))
      (if (= (call-leaf same_name text m) 0) (return (call-leaf end 500))))
    (static-set! functions (bit-or (static-get functions) (shl 1 m)))
    (call-leaf give out (call-leaf handle (+ 0x6000 (shl m 8))))
    (return (call-leaf end 0))))

;; Blocks start at 0x10000 and are at least 0x10000 bytes apart.
(def standin_cuMemAlloc_v2 ((out i64) (n i64)) -> i64
  (call-leaf begin (bytes "cuMemAlloc_v2"))
  (call-leaf hex n)
  (let ((i i64 (static-get blocks)) (rc i64 (call-leaf ready)) (p i64 (call-leaf handle (+ 0x10000 (static-get heap)))))
    (if (!= rc 0) (return (call-leaf end rc)))
    (if (or (= n 0) (u> n 0x100000) (> i 15)) (return (call-leaf end 2)))
    (put-u64! block-table (shl i 4) p)
    (put-u64! block-table (+ (shl i 4) 8) n)
    (static-set! blocks (+ i 1))
    (static-set! heap (+ (static-get heap) (bit-and (+ n 0x1ffff) -0x10000)))
    (call-leaf give out p)
    (return (call-leaf end 0))))

;; Ends the block that starts at p. After a trap this still works, but the status is the error.
(def standin_cuMemFree_v2 ((p i64)) -> i64
  (call-leaf begin (bytes "cuMemFree_v2"))
  (call-leaf hex p)
  (let ((i i64 0) (rc i64 (call-leaf ready)))
    (if (or (= rc 3) (= rc 201)) (return (call-leaf end rc)))
    (while (< i (static-get blocks))
      (if (and (= (load-u64 block-table (shl i 4)) p) (!= (load-u64 block-table (+ (shl i 4) 8)) 0))
        (progn (put-u64! block-table (+ (shl i 4) 8) 0) (return (call-leaf end rc))))
      (set! i (+ i 1)))
    (return (call-leaf end 1))))

;; The line has a hash of the bytes.
(def standin_cuMemcpyHtoD_v2 ((to i64) (from i64) (n i64)) -> i64
  (call-leaf begin (bytes "cuMemcpyHtoD_v2"))
  (call-leaf hex to)
  (call-leaf hex n)
  (let ((rc i64 (call-leaf ready)))
    (if (!= rc 0) (return (call-leaf end rc)))
    (if (or (= (call-leaf inside to n) 0) (= (call-leaf inside from 1) 1)) (return (call-leaf end 1)))
    (call-leaf hex (call-leaf hash_of from n))
    (return (call-leaf end 0))))

;; Address of the host cell of parameter i, or 0 for a null pointer or an address on the device.
(def- cell_of ((args i64) (i i64)) -> i64
  (let ((cell i64 (call-leaf word_at (+ args (shl i 3)))))
    (return (if (= (call-leaf inside cell 1) 1) 0 cell))))
;; Parameter i of a launch, whose value has 8 bytes, or 4 from number 6 on, and is read through its own host cell.
(def- parameter ((args i64) (i i64)) -> i64
  (let ((cell i64 (call-leaf cell_of args i)) (v i64 0))
    (if (= cell 0) (return -1))
    (set! v (if (< i 6) (call-leaf word_at cell) (call-leaf half_at cell)))
    (call-leaf hex v)
    (return v)))

;; Both kernels take three buffers with their lengths, the rows m and the columns k: floats, bytes and row scales to quantize,
;; and bytes, row scales and floats to go back. Like the PTX, they trap for a wrong length and for a float at an address that is
;; no multiple of 4, which the next synchronization reports as 719.
(def standin_cuLaunchKernel ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (stream i64) (args i64)
                     (extra i64)) -> i64
  (call-leaf begin (bytes "cuLaunchKernel"))
  (call-leaf hex f)
  (set! gx (call-leaf hex32 gx)) (set! gy (call-leaf hex32 gy)) (set! gz (call-leaf hex32 gz)) (set! bx (call-leaf hex32 bx))
  (set! by (call-leaf hex32 by)) (set! bz (call-leaf hex32 bz)) (set! shared (call-leaf hex32 shared))
  (call-leaf hex stream) (call-leaf hex extra)
  (let ((m i64 (call-leaf number f 0x6000 2)) (rc i64 (call-leaf ready)) (i i64 0) (p i64 0) (n i64 0) (row-major i64 0)
        (width i64 0) (rows i64 0) (cells i64 0) (trap i64 0) (back i64 0))
    (if (!= rc 0) (return (call-leaf end rc)))
    (if (or (< m 0) (> m 1) (= (bit-and (shr (static-get functions) (bit-and m 1)) 1) 0) (!= stream 0) (!= extra 0) (= gx 0)
            (!= gy 1) (!= gz 1))
      (return (call-leaf end 400)))
    ;; The rows and the columns say how much of each buffer the kernel uses, so their cells must be there first.
    (if (= args 0) (return (call-leaf end 1)))
    (if (or (= (call-leaf cell_of args 6) 0) (= (call-leaf cell_of args 7) 0)) (return (call-leaf end 1)))
    ;; Only the name of the second kernel has a "d" there: recsys_fp8_dequant_ and recsys_fp8_quant_.
    (set! back (if (= (at names (+ (shl m 6) 11)) 100) 1 0))
    (set! rows (call-leaf half_at (call-leaf cell_of args 6)))
    (set! cells (* rows (call-leaf half_at (call-leaf cell_of args 7))))
    (while (< i 3)
      (set! p (call-leaf parameter args (shl i 1)))
      (set! n (call-leaf parameter args (+ (shl i 1) 1)))
      (set! width (if (= i (if (= back 1) 0 1)) 1 4))
      (set! row-major (if (= i (if (= back 1) 1 2)) rows cells))
      (if (or (!= n row-major) (!= (bit-and p (- width 1)) 0)) (set! trap 1))
      (if (= (call-leaf inside p (* n width)) 0) (return (call-leaf end 700)))
      (set! i (+ i 1)))
    (call-leaf parameter args 6)
    (call-leaf parameter args 7)
    (if (or (= trap 1) (!= gx rows) (!= bx 128) (!= by 1) (!= bz 1) (!= shared 0)) (static-set! fault 719))
    (return (call-leaf end 0))))
