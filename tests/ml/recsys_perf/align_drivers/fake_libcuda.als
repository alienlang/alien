;;; A stand-in for the CUDA driver library that the alignment drivers of this directory can run on without a GPU. It keeps
;;; one context, module and kernel and a few memory blocks, and refuses every handle, address or size that it did not give
;;; out. It does not run PTX: a launch checks what the real kernel checks, then fills the output with bytes that depend on
;;; every input byte. A bad launch traps, so each later call but cuCtxDestroy_v2 returns 719.
;;;
;;; Every call writes a line "cuda-stand-in NAME ARGUMENT... = STATUS" with hexadecimal numbers to stderr. Copied bytes
;;; appear as a hash, and kernel arguments as the values behind both levels of pointers.
;;;
;;; STAND_IN_CUDA_TAGGED=1 gives handles and addresses the top byte 0xb4, as tagged ones on ARM64 have.
;;; STAND_IN_CUDA_FAULT makes a mistake that a driver must find: 1 a wrong last byte when the input is not aligned to 16
;;; bytes, 2 no trap for a misaligned address, 3 a trap with status 700, 4 a download that leaves out the last byte.
;;; With 5 the launch itself reports the trap, as real drivers may.

(extern-leaf c_getenv "getenv" ((name (slice u8) :borrowed)) -> i64)
(extern-leaf c_write "write" ((fd i64) (text (slice u8) :borrowed)) -> i64)

(static-buf memory 65536 :align 64)
(static-buf blocks 128 :align 8)
(static-buf entry 128 :align 8)
(static-buf args 128 :align 8)
(static-i64 ready 0)
(static-i64 tag 0)
(static-i64 fault 0)
(static-i64 context 0)
(static-i64 module 0)
(static-i64 kernel 0)
(static-i64 block-count 0)
(static-i64 used 0)
(static-i64 trapped 0)
;; The trace, which outlives a context.
(static-buf line 1024 :align 8)
(static-i64 line-end 0)

;; Forgets everything but the trace.
(def- reset_ctx_state () -> i64
  (let ((i i64 0))
    (while (< i 65536) (put! memory i 0) (set! i (+ i 1)))
    (set! i 0)
    (while (< i 128) (put! blocks i 0) (put! entry i 0) (put! args i 0) (set! i (+ i 1))))
  (static-set! ready 0) (static-set! tag 0) (static-set! fault 0) (static-set! context 0) (static-set! module 0)
  (static-set! kernel 0) (static-set! block-count 0) (static-set! used 0) (static-set! trapped 0)
  (return 0))

;; ---- Memory of the caller ----

(def- words ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- halves ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- octets ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- load64 ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (return (ptr-load-u64 p z))))
(def- load32 ((a i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf halves a) (return (ptr-load-u32 p z))))
(def- load8 ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf octets a) (return (ptr-load-u8 p z))))
(def- store64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf words a) (ptr-put-u64! p z v) (return 0)))
(def- store32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf halves a) (ptr-put-u32! p z v) (return 0)))
(def- store8 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf octets a) (ptr-put-u8! p z v) (return 0)))

;; The low 32 bits of a C int or unsigned argument. The caller leaves the upper half undefined.
(def- low32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

;; ---- Trace ----

;; Appends a byte.
(def- letter ((c i64)) -> i64
  (let ((i i64 (static-get line-end)))
    (if (and (>= i 0) (< i 1024)) (progn (put! line i c) (static-set! line-end (+ i 1))))
    (return 0)))

;; Appends text.
(def- say ((text (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len text)) (call-leaf letter (at text i)) (set! i (+ i 1)))
    (return 0)))

;; Appends a space and v in hexadecimal.
(def- number ((v i64)) -> i64
  (let ((s i64 60) (d i64 0))
    (call-leaf letter 32)
    (while (and (> s 0) (= (shr v s) 0)) (set! s (- s 4)))
    (while (>= s 0)
      (set! d (bit-and (shr v s) 15))
      (call-leaf letter (+ d (if (< d 10) 48 87)))
      (set! s (- s 4)))
    (return 0)))

;; Starts the line of call name.
(def- begin ((name (slice u8))) -> i64
  (static-set! line-end 0)
  (call-leaf say (bytes "cuda-stand-in "))
  (return (call-leaf say name)))

;; Ends the line with status rc, writes it and returns rc.
(def- finish ((rc i64)) -> i64
  (call-leaf say (bytes " ="))
  (call-leaf number rc)
  (call-leaf letter 10)
  (let ((n i64 (static-get line-end)))
    (slice-sub text line 0 n)
    (call-leaf c_write 2 text)
    (return rc)))

;; ---- State ----

;; The one digit that environment variable STAND_IN_CUDA_name holds, or 0 without one. The line buffer holds its name.
(def- setting ((name (slice u8))) -> i64
  (static-set! line-end 0)
  (call-leaf say (bytes "STAND_IN_CUDA_"))
  (call-leaf say name)
  (call-leaf letter 0)
  (let ((p i64 (call-leaf c_getenv line)))
    (if (= p 0) (return 0))
    (return (- (call-leaf load8 p) 48))))

;; Handle n of this context.
(def- handle ((n i64)) -> i64 (return (bit-or (static-get tag) (shl n 20))))

;; Address of the first memory block.
(def- memory_start () -> i64 (return (if (= (static-get tag) 0) 0x4000 0xb400000000010000)))

;; Status that a call finds before it does anything: 201 without a context, or 719 after a trap.
(def- status () -> i64 (return (if (= (static-get context) 0) 201 (static-get trapped))))

;; Offset in memory of the n bytes at device address a, or -1 unless one block holds all of them.
(def- place ((a i64) (n i64)) -> i64
  (let ((i i64 0) (base i64 0) (size i64 0))
    (while (< i (static-get block-count))
      (if (or (< i 0) (>= i 8)) (return -1))
      (set! base (load-u64 blocks (shl i 4)))
      (set! size (load-u64 blocks (+ (shl i 4) 8)))
      (if (and (u<= (- a base) size) (u<= n (- size (- a base)))) (return (- a (call-leaf memory_start))))
      (set! i (+ i 1)))
    (return -1)))

;; Hash h with the byte b.
(def- mix ((h i64) (b i64)) -> i64 (return (* (bit-xor h b) 0x100000001b3)))

;; Hash h with the n bytes of memory at offset o.
(def- hash ((h i64) (o i64) (n i64)) -> i64
  (let ((i i64 0) (k i64 0))
    (while (< i n)
      (set! k (+ o i))
      (if (u>= k 65536) (return 0))
      (set! h (call-leaf mix h (load-u8 memory k)))
      (set! i (+ i 1)))
    (return h)))

;; Stores v at offset k of memory. The unsigned comparison leaves out a negative k too.
(def- poke ((k i64) (v i64)) -> i64 (if (u< k 65536) (put! memory k (bit-and v 255))) (return 0))

;; ---- Driver functions ----

(def cuinit ((flags i64)) -> i64
  (static-set! tag (if (= (call-leaf setting (bytes "TAGGED")) 1) 0xb400000000000000 0))
  (static-set! fault (call-leaf setting (bytes "FAULT")))
  (static-set! ready 1)
  (call-leaf begin (bytes "cuInit"))
  (call-leaf number (call-leaf low32 flags))
  (return (call-leaf finish (if (= (call-leaf low32 flags) 0) 0 1))))

(def cudeviceget ((out i64) (i i64)) -> i64
  (call-leaf begin (bytes "cuDeviceGet"))
  (call-leaf number (call-leaf low32 i))
  (if (= (static-get ready) 0) (return (call-leaf finish 3)))
  (if (!= (call-leaf low32 i) 0) (return (call-leaf finish 101)))
  (call-leaf store32 out 0)
  (return (call-leaf finish 0)))

(def cuctxcreate_v2 ((out i64) (flags i64) (dev i64)) -> i64
  (call-leaf begin (bytes "cuCtxCreate_v2"))
  (call-leaf number (call-leaf low32 flags))
  (call-leaf number (call-leaf low32 dev))
  (if (= (static-get ready) 0) (return (call-leaf finish 3)))
  (if (or (!= (static-get context) 0) (!= (call-leaf low32 (bit-or flags dev)) 0)) (return (call-leaf finish 1)))
  (static-set! context (call-leaf handle 1))
  (call-leaf store64 out (static-get context))
  (call-leaf number (static-get context))
  (return (call-leaf finish 0)))

(def cuctxdestroy_v2 ((c i64)) -> i64
  (call-leaf begin (bytes "cuCtxDestroy_v2"))
  (call-leaf number c)
  (if (or (= (static-get context) 0) (!= c (static-get context))) (return (call-leaf finish 201)))
  (call-leaf reset_ctx_state)
  (return (call-leaf finish 0)))

(def cuctxsynchronize () -> i64
  (call-leaf begin (bytes "cuCtxSynchronize"))
  (return (call-leaf finish (call-leaf status))))

;; Position after the first ".entry " of the text at p, or 0 when it has none.
(def- after_entry ((p i64)) -> i64
  (let ((i i64 0)
        (c i64 (call-leaf load8 p)))
    (while (!= c 0)
      (set! i
        (cond
          ((= c (at (bytes ".entry ") i)) (+ i 1))
          ((= c 46) 1)
          (t 0)))
      (set! p (+ p 1))
      (if (= i 7) (return p))
      (set! c (call-leaf load8 p)))
    (return 0)))

;; Keeps the name of the kernel, which ends at a space or a parenthesis, since the caller may free its PTX text.
(def cumoduleloaddata ((out i64) (ptx i64)) -> i64
  (call-leaf begin (bytes "cuModuleLoadData"))
  (if (!= (call-leaf status) 0) (return (call-leaf finish (call-leaf status))))
  (let ((p i64 (call-leaf after_entry ptx)) (i i64 0) (c i64 0))
    (if (or (= p 0) (!= (static-get module) 0)) (return (call-leaf finish 218)))
    (set! c (call-leaf load8 p))
    (while (and (> c 32) (!= c 40))
      (if (or (< i 0) (>= i 127)) (return (call-leaf finish 218)))
      (put! entry i c)
      (set! i (+ i 1))
      (set! c (call-leaf load8 (+ p i))))
    (if (and (>= i 0) (< i 128)) (put! entry i 0))
    (static-set! module (call-leaf handle 2))
    (call-leaf store64 out (static-get module))
    (call-leaf number (static-get module))
    (return (call-leaf finish 0))))

(def cumodulegetfunction ((out i64) (m i64) (name i64)) -> i64
  (call-leaf begin (bytes "cuModuleGetFunction"))
  (call-leaf number m)
  (call-leaf letter 32)
  (if (!= (call-leaf status) 0) (return (call-leaf finish (call-leaf status))))
  (if (or (= (static-get module) 0) (!= m (static-get module))) (return (call-leaf finish 400)))
  (let ((i i64 0) (c i64 1))
    (while (!= c 0)
      (if (or (< i 0) (>= i 128)) (return (call-leaf finish 500)))
      (set! c (call-leaf load8 (+ name i)))
      (if (!= c (load-u8 entry i)) (return (call-leaf finish 500)))
      (if (!= c 0) (call-leaf letter c))
      (set! i (+ i 1)))
    (static-set! kernel (call-leaf handle 3))
    (call-leaf store64 out (static-get kernel))
    (call-leaf number (static-get kernel))
    (return (call-leaf finish 0))))

;; A block starts at a multiple of 256 and holds the bytes 0xa5 until a copy or a launch.
(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (call-leaf begin (bytes "cuMemAlloc_v2"))
  (call-leaf number n)
  (if (!= (call-leaf status) 0) (return (call-leaf finish (call-leaf status))))
  (let ((k i64 (static-get block-count)) (o i64 (static-get used)) (i i64 0) (a i64 0))
    (if (= n 0) (return (call-leaf finish 1)))
    (if (or (< k 0) (>= k 8) (u> n (- 65536 o))) (return (call-leaf finish 2)))
    (while (< i n) (call-leaf poke (+ o i) 0xa5) (set! i (+ i 1)))
    (set! a (+ (call-leaf memory_start) o))
    (put-u64! blocks (shl k 4) a)
    (put-u64! blocks (+ (shl k 4) 8) n)
    (static-set! block-count (+ k 1))
    (static-set! used (bit-and (+ (+ o n) 255) -256))
    (call-leaf store64 out a)
    (call-leaf number a)
    (return (call-leaf finish 0))))

(def cumemcpyhtod_v2 ((d i64) (h i64) (n i64)) -> i64
  (call-leaf begin (bytes "cuMemcpyHtoD_v2"))
  (call-leaf number d)
  (call-leaf number n)
  (if (!= (call-leaf status) 0) (return (call-leaf finish (call-leaf status))))
  (let ((o i64 (call-leaf place d n)) (i i64 0))
    (if (< o 0) (return (call-leaf finish 1)))
    (while (< i n) (call-leaf poke (+ o i) (call-leaf load8 (+ h i))) (set! i (+ i 1)))
    (call-leaf number (call-leaf hash 0xcbf29ce484222325 o n))
    (return (call-leaf finish 0))))

(def cumemcpydtoh_v2 ((h i64) (d i64) (n i64)) -> i64
  (call-leaf begin (bytes "cuMemcpyDtoH_v2"))
  (call-leaf number d)
  (call-leaf number n)
  (if (!= (call-leaf status) 0) (return (call-leaf finish (call-leaf status))))
  (let ((o i64 (call-leaf place d n)) (i i64 0) (m i64 (if (= (static-get fault) 4) (- n 1) n)))
    (if (< o 0) (return (call-leaf finish 1)))
    (while (< i m)
      (if (or (< (+ o i) 0) (>= (+ o i) 65536)) (return (call-leaf finish 1)))
      (call-leaf store8 (+ h i) (load-u8 memory (+ o i)))
      (set! i (+ i 1)))
    (call-leaf number (call-leaf hash 0xcbf29ce484222325 o n))
    (return (call-leaf finish 0))))

;; ---- Launches ----

;; Argument i.
(def- arg ((i i64)) -> i64 (if (or (< i 0) (>= i 16)) (return 0)) (return (load-u64 args (shl i 3))))

;; Whether argument i is the address of argument i + 1 elements of size bytes in one block, aligned to their size.
(def- array_ok ((i i64) (size i64)) -> i64
  (let ((a i64 (call-leaf arg i)) (n i64 (call-leaf arg (+ i 1))))
    (if (or (u> n 65536) (< (call-leaf place a (* n size)) 0)) (return 0))
    (return (if (or (= (static-get fault) 2) (= (urem a size) 0)) 1 0))))

;; Hash h with the array of argument i.
(def- hash_array ((h i64) (i i64) (size i64)) -> i64
  (let ((n i64 (* (call-leaf arg (+ i 1)) size)))
    (return (call-leaf hash h (call-leaf place (call-leaf arg i) n) n))))

;; Fills the array of argument i with bytes that follow from h.
(def- fill_array ((h i64) (i i64) (size i64)) -> i64
  (let ((n i64 (* (call-leaf arg (+ i 1)) size)) (o i64 (call-leaf place (call-leaf arg i) (* (call-leaf arg (+ i 1)) size)))
        (k i64 0) (wrong i64 (if (= (static-get fault) 1) (bit-and (call-leaf arg 0) 15) 0)))
    (while (< k n)
      (set! h (call-leaf mix h (bit-and k 255)))
      (call-leaf poke (+ o k) (bit-xor (shr h 32) (if (= k (- n 1)) wrong 0)))
      (set! k (+ k 1)))
    (return h)))

;; Runs the gate combination: gate logits, expert outputs, combined outputs and probabilities, then B D T Es Et. Returns 1,
;; or 0 for a trap.
(def- run_gate ((size i64) (grid i64) (block i64)) -> i64
  (let ((b i64 (call-leaf arg 8)) (d i64 (call-leaf arg 9)) (t0 i64 (call-leaf arg 10)) (shared i64 (call-leaf arg 11))
        (own i64 (call-leaf arg 12)) (h i64 0))
    (if (or (!= grid (bit-or b 0x100010000)) (!= block 0x100010100)) (return 0))
    (if (!= (call-leaf arg 1) (* (* b t0) (+ shared own))) (return 0))
    (if (!= (call-leaf arg 3) (* (* b (+ shared (* t0 own))) d)) (return 0))
    (if (or (!= (call-leaf arg 5) (* (* t0 b) d)) (!= (call-leaf arg 7) (call-leaf arg 1))) (return 0))
    (if (= 0 (* (* (call-leaf array_ok 0 size) (call-leaf array_ok 2 size)) (* (call-leaf array_ok 4 size) (call-leaf array_ok 6 4))))
      (return 0))
    (set! h (call-leaf hash_array (call-leaf hash_array 1 0 size) 2 size))
    (call-leaf fill_array (call-leaf fill_array h 4 size) 6 4)
    (return 1)))

;; Runs the attention: Q, K, V and U in one array, sequence offsets and output, then B, tokens, heads, D, longest sequence,
;; causal, and two floats.
(def- run_attention ((size i64) (grid i64) (block i64)) -> i64
  (let ((b i64 (call-leaf arg 6)) (tokens i64 (call-leaf arg 7)) (heads i64 (call-leaf arg 8)) (d i64 (call-leaf arg 9))
        (blocks-x i64 (shr (+ (call-leaf arg 10) 31) 5)) (o i64 (call-leaf place (call-leaf arg 2) 8)) (h i64 0))
    (if (or (!= grid (bit-or blocks-x (bit-or (shl heads 16) (shl b 32)))) (!= block 0x100010080)) (return 0))
    (if (or (!= b 1) (!= d 64) (!= (call-leaf arg 3) 2)) (return 0))
    (if (or (!= (call-leaf arg 5) (* (* tokens heads) d)) (!= (call-leaf arg 1) (* 4 (call-leaf arg 5)))) (return 0))
    (if (= 0 (* (call-leaf array_ok 0 size) (* (call-leaf array_ok 2 4) (call-leaf array_ok 4 size)))) (return 0))
    (if (or (< o 0) (> o 65528)) (return 0))
    (if (or (!= (load-u32 memory o) 0) (!= (load-u32 memory (+ o 4)) tokens)) (return 0))
    (set! h (call-leaf hash_array (call-leaf hash_array 1 0 size) 2 4))
    (set! h (call-leaf mix (call-leaf mix (call-leaf mix h (call-leaf arg 11)) (call-leaf arg 12)) (call-leaf arg 13)))
    (call-leaf fill_array h 4 size)
    (return 1)))

;; Reads argument i, of 8 bytes for the first wide ones and 4 for the others, and adds it to the trace.
(def- take_args ((table i64) (wide i64) (count i64)) -> i64
  (let ((i i64 0) (cell i64 0) (v i64 0))
    (while (< i count)
      (if (or (< i 0) (>= i 16)) (return 0))
      (set! cell (call-leaf load64 (+ table (shl i 3))))
      (set! v (if (< i wide) (call-leaf load64 cell) (call-leaf load32 cell)))
      (put-u64! args (shl i 3) v)
      (call-leaf number v)
      (set! i (+ i 1)))
    (return 0)))

;; Three sizes of 16 bits in one word, or -1 when one does not fit.
(def- sizes ((x i64) (y i64) (z i64)) -> i64
  (let ((a i64 (call-leaf low32 x)) (b i64 (call-leaf low32 y)) (c i64 (call-leaf low32 z)))
    (call-leaf number a) (call-leaf number b) (call-leaf number c)
    (return (if (> (bit-or a (bit-or b c)) 65535) -1 (bit-or a (bit-or (shl b 16) (shl c 32)))))))

;; The kernels are mmoe_gate_combine_TYPE and alien_jagged_hstu_attn_TYPE_d64, where TYPE is f32 or a type of two bytes.
(def culaunchkernel ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (stream i64) (table i64)
                      (extra i64)) -> i64
  (call-leaf begin (bytes "cuLaunchKernel"))
  (call-leaf number f)
  (let ((grid i64 (call-leaf sizes gx gy gz)) (block i64 (call-leaf sizes bx by bz)) (gate i64 (if (= (load-u8 entry 0) 109) 1 0))
        (size i64 0) (ok i64 0))
    (call-leaf number (call-leaf low32 shared))
    (call-leaf number stream)
    (call-leaf number extra)
    (if (!= (call-leaf status) 0) (return (call-leaf finish (call-leaf status))))
    (if (or (= (static-get kernel) 0) (!= f (static-get kernel))) (return (call-leaf finish 400)))
    (if (!= (bit-or (call-leaf low32 shared) (bit-or stream extra)) 0) (return (call-leaf finish 1)))
    (set! size (if (= (load-u8 entry (if (= gate 1) 18 23)) 102) 4 2))
    (call-leaf take_args table (if (= gate 1) 8 6) (if (= gate 1) 13 14))
    (set! ok (if (= gate 1) (call-leaf run_gate size grid block) (call-leaf run_attention size grid block)))
    (if (= ok 0) (static-set! trapped (if (= (static-get fault) 3) 700 719)))
    (return (call-leaf finish (if (= (static-get fault) 5) (static-get trapped) 0)))))
