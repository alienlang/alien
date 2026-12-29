;;; Strict stand-in for the CUDA driver calls of chain_driver.aln, for hosts without a GPU. No kernel runs. Every call must name
;;; a live context, module, function or memory block, and is written to standard error as one line: a letter and its arguments
;;; in hexadecimal. Two programs that make the same calls write the same lines.
;;;
;;; Contexts, modules and functions are numbered from 0x4000, 0x8000 and 0xc000 in steps of 16, and memory starts at 0x10000.
;;; When the environment sets QSERVE_TAGGED, the top byte of all of them is 0xb4, as in tagged addresses on ARM64. A handle
;;; that lost a bit is refused. The end of a context puts everything back to the start of the program: the next one needs
;;; cuInit again and gets the same numbers.
;;;
;;; Statuses: 0 success, 1 invalid value, 3 not initialized, 201 no such context, 218 bad PTX, 400 bad handle, 500 not found,
;;; 801 not supported.

(extern-leaf c_write "write" ((fd i64) (p (slice u8) :borrowed)) -> i64)
(extern-leaf c_getenv "getenv" ((name (slice u8) :borrowed)) -> i64)
(const-cstr tag-variable "QSERVE_TAGGED")

(static-i64 ready 0)
(static-i64 tag 0)
(static-i64 contexts 0)
(static-i64 context 0)
(static-i64 modules 0)
(static-i64 blocks 0)
(static-i64 next-block 0x10000)
;; Module n: a hash of its kernel's name, 0 once it is gone, how many 64-bit and 32-bit parameters the kernel has, and the
;; bytes per element of its spans.
(struct-layout Module (name u64) (wide u64) (narrow u64) (widths u64))
(static-buf module-rows 2048 :align 8)
;; Memory block n: its address, its bytes, 0 once it is freed, and 1 when all of it was written.
(struct-layout Block (start u64) (size u64) (written u64))
(static-buf block-rows 3072 :align 8)
(static-buf line 512)
(static-i64 used 0)

;; ---- Trace ----

(def- put-char ((c i64)) -> i64
  (let ((i i64 (static-get used)))
    (if (and (>= i 0) (< i 512)) (progn (put! line i c) (static-set! used (+ i 1))))
    (return 0)))

;; Starts a line with a letter.
(def- begin ((letter i64)) -> i64 (static-set! used 0) (return (call-leaf put-char letter)))

;; Adds a blank and v in hexadecimal.
(def- word ((v i64)) -> i64
  (let ((sh i64 60) (d i64 0))
    (call-leaf put-char 32)
    (while (and (> sh 0) (= (shr v sh) 0)) (set! sh (- sh 4)))
    (while (>= sh 0)
      (set! d (bit-and (shr v sh) 15))
      (call-leaf put-char (if (< d 10) (+ d 48) (+ d 87)))
      (set! sh (- sh 4)))
    (return 0)))

;; Ends the line, with an exclamation mark and the status of a refused call, and returns the status.
(def- done ((status i64)) -> i64
  (let ((n i64 0))
    (if (!= status 0) (progn (call-leaf put-char 32) (call-leaf put-char 33) (call-leaf word status)))
    (call-leaf put-char 10)
    (set! n (static-get used))
    (slice-sub text line 0 n)
    (call-leaf c_write 2 text)
    (return status)))

;; ---- Handles ----

;; Number of handle h among the count handles from base on, or -1. Every bit counts, also those of the tag.
(def- number ((h i64) (base i64) (count i64)) -> i64
  (let ((d i64 (- h (+ (static-get tag) base))))
    (return (if (and (u< d (* 16 count)) (= (bit-and d 15) 0)) (shr d 4) -1))))

;; Handle number n of those from base on.
(def- handle ((n i64) (base i64)) -> i64 (return (+ (static-get tag) (+ base (* 16 n)))))

;; Status of a call that needs a context: 3 before cuInit, 201 without a live context, otherwise 0.
(def- missing () -> i64 (return (cond ((= (static-get ready) 0) 3) ((= (static-get context) 0) 201) (else 0))))

;; Number of the live module h, or -1.
(def- live-module ((h i64) (base i64)) -> i64
  (let ((n i64 (call-leaf number h base (static-get modules))))
    (if (or (< n 0) (>= n 64)) (return -1))
    (return (if (= (field-get Module name module-rows (* n (sizeof Module))) 0) -1 n))))

;; Row of the live block that holds the n bytes at address p, or -1.
(def- block-row ((p i64) (n i64)) -> i64
  (let ((i i64 0) (d i64 0) (size i64 0))
    (while (and (< i (static-get blocks)) (< i 128))
      (set! size (field-get Block size block-rows (* i (sizeof Block))))
      (set! d (- p (field-get Block start block-rows (* i (sizeof Block)))))
      (if (and (u< d size) (u<= n (- size d))) (return (* i (sizeof Block))))
      (set! i (+ i 1)))
    (return -1)))

;; ---- Start and context ----

;; Puts everything but the trace line back to what it was when the program started.
(def- reset_ctx_state () -> i64
  (static-set! ready 0)
  (static-set! tag 0)
  (static-set! contexts 0)
  (static-set! context 0)
  (static-set! modules 0)
  (static-set! blocks 0)
  (static-set! next-block 0x10000)
  (slice-memset! module-rows 0 0 2048)
  (slice-memset! block-rows 0 0 3072)
  (return 0))

;; A refused call changes nothing.
(def qs_init ((flags u32)) -> i32 (attrs (link-name "cuInit"))
  (call-leaf begin 73)
  (call-leaf word flags)
  (if (!= flags 0) (return (call-leaf done 1)))
  (static-set! ready 1)
  (static-set! tag (if (= (call-leaf c_getenv tag-variable) 0) 0 0xb400000000000000))
  (return (call-leaf done 0)))

(def qs_device ((out (ptr u32 mut)) (ordinal i32)) -> i32 (attrs (link-name "cuDeviceGet"))
  (call-leaf begin 68)
  (if (= (static-get ready) 0) (return (call-leaf done 3)))
  (if (!= ordinal 0) (return (call-leaf done 101)))
  (ptr-put-u32! out 0 0)
  (return (call-leaf done 0)))

(def qs_context ((out (ptr u64 mut)) (flags u32) (dev i32)) -> i32 (attrs (link-name "cuCtxCreate_v2"))
  (call-leaf begin 67)
  (if (= (static-get ready) 0) (return (call-leaf done 3)))
  (if (or (!= flags 0) (!= dev 0) (!= (static-get context) 0)) (return (call-leaf done 1)))
  (static-set! context (call-leaf handle (static-get contexts) 0x4000))
  (static-set! contexts (+ (static-get contexts) 1))
  (ptr-put-u64! out 0 (static-get context))
  (call-leaf word (static-get context))
  (return (call-leaf done 0)))

;; Ends the context with all its modules and memory, and notes how many of either were still live.
(def qs_destroy ((ctx u64)) -> i32 (attrs (link-name "cuCtxDestroy_v2"))
  (let ((i i64 0) (live i64 0))
    (call-leaf begin 88)
    (call-leaf word ctx)
    (if (= (static-get ready) 0) (return (call-leaf done 3)))
    (if (or (= ctx 0) (!= ctx (static-get context))) (return (call-leaf done 201)))
    (while (< i 128)
      (if (!= (field-get Block size block-rows (* i (sizeof Block))) 0) (set! live (+ live 1)))
      (if (< i 64) (if (!= (field-get Module name module-rows (* i (sizeof Module))) 0) (set! live (+ live 1))))
      (set! i (+ i 1)))
    (call-leaf reset_ctx_state)
    (call-leaf word live)
    (return (call-leaf done 0))))

(def qs_sync () -> i32 (attrs (link-name "cuCtxSynchronize"))
  (call-leaf begin 83)
  (return (call-leaf done (call-leaf missing))))

;; ---- Modules ----

;; Hash of the name at s from byte i on, which ends at a NUL, a blank or a parenthesis. It is never 0.
(def- name-hash ((s (ptr u8)) (i i64)) -> i64
  (let ((h i64 0xcbf29ce484222325) (c i64 (ptr-load-u8 s i)))
    (while (and (!= c 0) (!= c 32) (!= c 40))
      (set! h (* (bit-xor h c) 0x100000001b3))
      (set! i (+ i 1))
      (set! c (ptr-load-u8 s i)))
    (return (bit-or h 1))))

;; 1 if the text at s has the bytes of want from byte i on, otherwise 0. Nothing after the first other byte is read, so
;; nothing after the NUL either.
(def- has ((s (ptr u8)) (i i64) (want (slice u8))) -> i64
  (let ((k i64 0))
    (while (< k (len want))
      (if (!= (ptr-load-u8 s (+ i k)) (at want k)) (return 0))
      (set! k (+ k 1)))
    (return 1)))

;; Position after the ".entry " of the PTX text at s, or -1.
(def- entry-at ((s (ptr u8))) -> i64
  (let ((i i64 0))
    (while (!= (ptr-load-u8 s i) 0)
      (if (= (call-leaf has s i (bytes ".entry ")) 1) (return (+ i 7)))
      (set! i (+ i 1)))
    (return -1)))

;; Bytes per element of the spans of the kernel whose name is at byte i of s, one hexadecimal digit each, the first span last.
;; PTX does not say it. 0 for a kernel that is not known here. copy is the kernel of stand_in_checks.aln.
(def- widths-of ((s (ptr u8)) (i i64)) -> i64
  (cond ((= (call-leaf has s i (bytes "alien_qmlp_q4_gemv_f16(")) 1) (return 0x222412))
        ((= (call-leaf has s i (bytes "alien_qmlp_q4_tc_f16(")) 1) (return 0x222412))
        ((= (call-leaf has s i (bytes "alien_tbe_q4_qpf16_fwd_f32_sum_uw(")) 1) (return 0x444421))
        ((= (call-leaf has s i (bytes "dlrm_dot_interact_concat_f16_f32_f16(")) 1) (return 0x242))
        ((= (call-leaf has s i (bytes "copy(")) 1) (return 0x11)))
  (return 0))

;; Reads the name of the kernel and the widths of its parameters from its PTX. The 64-bit ones must come first. Only a module
;; that is accepted gets a row.
(def qs_load ((out (ptr u64 mut)) (ptx (ptr u8)) (n u32) (keys u64) (vals u64)) -> i32
  (attrs (link-name "cuModuleLoadDataEx"))
  (let ((start i64 0) (i i64 0) (wide i64 0) (narrow i64 0) (row i64 (* (static-get modules) (sizeof Module))))
    (call-leaf begin 76)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (or (!= n 0) (!= keys 0) (!= vals 0) (>= (static-get modules) 64)) (return (call-leaf done 1)))
    (set! start (call-leaf entry-at ptx))
    (if (< start 0) (return (call-leaf done 218)))
    (set! i start)
    (while (and (!= (ptr-load-u8 ptx i) 41) (!= (ptr-load-u8 ptx i) 0))
      (if (= (ptr-load-u8 ptx i) 46)
        (if (= (ptr-load-u8 ptx (+ i 1)) 117)
          (cond ((= (ptr-load-u8 ptx (+ i 2)) 51) (set! narrow (+ narrow 1)))
                ((= narrow 0) (set! wide (+ wide 1)))
                (else (return (call-leaf done 218))))))
      (set! i (+ i 1)))
    (if (= (ptr-load-u8 ptx i) 0) (return (call-leaf done 218)))
    (field-put! Module name module-rows row (call-leaf name-hash ptx start))
    (field-put! Module wide module-rows row wide)
    (field-put! Module narrow module-rows row narrow)
    (field-put! Module widths module-rows row (call-leaf widths-of ptx start))
    (ptr-put-u64! out 0 (call-leaf handle (static-get modules) 0x8000))
    (call-leaf word (call-leaf handle (static-get modules) 0x8000))
    (call-leaf word (field-get Module name module-rows row))
    (static-set! modules (+ (static-get modules) 1))
    (return (call-leaf done 0))))

(def qs_unload ((m u64)) -> i32 (attrs (link-name "cuModuleUnload"))
  (let ((n i64 (call-leaf live-module m 0x8000)))
    (call-leaf begin 77)
    (call-leaf word m)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (< n 0) (return (call-leaf done 400)))
    (field-put! Module name module-rows (* n (sizeof Module)) 0)
    (return (call-leaf done 0))))

(def qs_function ((out (ptr u64 mut)) (m u64) (name (ptr u8))) -> i32 (attrs (link-name "cuModuleGetFunction"))
  (let ((n i64 (call-leaf live-module m 0x8000)))
    (call-leaf begin 70)
    (call-leaf word m)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (call-leaf word (call-leaf name-hash name 0))
    (if (< n 0) (return (call-leaf done 400)))
    (if (!= (call-leaf name-hash name 0) (field-get Module name module-rows (* n (sizeof Module)))) (return (call-leaf done 500)))
    (ptr-put-u64! out 0 (call-leaf handle n 0xc000))
    (call-leaf word (call-leaf handle n 0xc000))
    (return (call-leaf done 0))))

;; ---- Memory ----

(def qs_alloc ((out (ptr u64 mut)) (n u64)) -> i32 (attrs (link-name "cuMemAlloc_v2"))
  (let ((row i64 (* (static-get blocks) (sizeof Block))) (p i64 (+ (static-get tag) (static-get next-block))))
    (call-leaf begin 65)
    (call-leaf word n)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (or (= n 0) (u> n 0x1000000) (>= (static-get blocks) 128)) (return (call-leaf done 1)))
    (field-put! Block start block-rows row p)
    (field-put! Block size block-rows row n)
    (field-put! Block written block-rows row 0)
    (static-set! blocks (+ (static-get blocks) 1))
    (static-set! next-block (+ (static-get next-block) (bit-and (+ n 511) (- 0 256))))
    (ptr-put-u64! out 0 p)
    (call-leaf word p)
    (return (call-leaf done 0))))

;; Only the first address of a live block can be freed.
(def qs_free ((p u64)) -> i32 (attrs (link-name "cuMemFree_v2"))
  (let ((row i64 (call-leaf block-row p 1)))
    (call-leaf begin 90)
    (call-leaf word p)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (< row 0) (return (call-leaf done 1)))
    (if (!= (field-get Block start block-rows row) p) (return (call-leaf done 1)))
    (field-put! Block size block-rows row 0)
    (return (call-leaf done 0))))

;; Notes a hash of the n bytes at src.
(def qs_upload ((to u64) (src (ptr u8)) (n u64)) -> i32 (attrs (link-name "cuMemcpyHtoD_v2"))
  (let ((row i64 (call-leaf block-row to n)) (h i64 0xcbf29ce484222325) (i i64 0))
    (call-leaf begin 85)
    (call-leaf word to)
    (call-leaf word n)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (or (< row 0) (= n 0)) (return (call-leaf done 1)))
    (while (u< i n) (set! h (* (bit-xor h (ptr-load-u8 src i)) 0x100000001b3)) (set! i (+ i 1)))
    (if (= n (field-get Block size block-rows row)) (field-put! Block written block-rows row 1))
    (call-leaf word h)
    (return (call-leaf done 0))))

;; ---- Launch ----

(def- as-wide ((p i64)) -> (values (ptr u64) i64) (return (values p 0)))
(def- as-narrow ((p i64)) -> (values (ptr u32) i64) (return (values p 0)))

;; The parameter in cell p, which has 64 or 32 bits.
(def- parameter ((p i64) (wide i64)) -> i64
  (if (!= wide 0) (let-mv ((c (ptr u64)) (z i64)) (call-leaf as-wide p) (return (ptr-load-u64 c z))))
  (let-mv ((c (ptr u32)) (z i64)) (call-leaf as-narrow p) (return (ptr-load-u32 c z))))

;; Row of the live block that holds the count elements of size bytes at address p, or -1. No block has more than 0x1000000 bytes.
(def- span-row ((p i64) (count i64) (size i64)) -> i64
  (return (if (u> count 0x1000000) -1 (call-leaf block-row p (* count size)))))

;; Every kernel here takes pairs of an address and a number of elements, and then 32-bit numbers. The last address is the
;; output. The others must have been written before. A kernel with a lone 64-bit parameter is refused before its list is read.
;; A list with fewer addresses than the kernel has parameters cannot be bounds-checked, here or by the real driver, because the
;; CUDA ABI does not pass its length.
(def qs_launch ((f u64) (gx u32) (gy u32) (gz u32) (bx u32) (by u32) (bz u32) (shared u32) (stream u64) (args (ptr u64)) (extra u64))
  -> i32
  (attrs (link-name "cuLaunchKernel"))
  (let ((m i64 (call-leaf live-module f 0xc000)) (i i64 0) (wide i64 0) (n i64 0) (v i64 0) (row i64 0) (size i64 0))
    (call-leaf begin 75)
    (call-leaf word f) (call-leaf word gx) (call-leaf word gy) (call-leaf word gz)
    (call-leaf word bx) (call-leaf word by) (call-leaf word bz)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (or (< m 0) (>= m 64)) (return (call-leaf done 400)))
    (if (or (= gx 0) (= gy 0) (= gz 0) (= bx 0) (= by 0) (= bz 0) (!= shared 0) (!= stream 0) (!= extra 0))
      (return (call-leaf done 1)))
    (set! wide (field-get Module wide module-rows (* m (sizeof Module))))
    (if (!= (bit-and wide 1) 0) (return (call-leaf done 1)))
    (set! n (+ wide (field-get Module narrow module-rows (* m (sizeof Module)))))
    (while (< i n)
      (set! v (call-leaf parameter (ptr-load-u64 args i) (if (< i wide) 1 0)))
      (call-leaf word v)
      (if (and (< i wide) (= (bit-and i 1) 0))
        (progn
          (set! size (bit-and (shr (field-get Module widths module-rows (* m (sizeof Module))) (* 2 i)) 15))
          (if (= size 0) (return (call-leaf done 801)))
          (set! row (call-leaf span-row v (call-leaf parameter (ptr-load-u64 args (+ i 1)) 1) size))
          (if (< row 0) (return (call-leaf done 1)))
          (if (= i (- wide 2)) (field-put! Block written block-rows row 1))
          (if (= (field-get Block written block-rows row) 0) (return (call-leaf done 1)))))
      (set! i (+ i 1)))
    (return (call-leaf done 0))))

;; ---- Functions that the driver looks up and never calls ----

;; Status of a call that the stand-in does not support: that of a call without a context, or 801.
(def- unsupported () -> i64 (let ((status i64 (call-leaf missing))) (return (if (= status 0) 801 status))))

(def qs_download ((to u64) (from u64) (n u64)) -> i32 (attrs (link-name "cuMemcpyDtoH_v2"))
  (call-leaf begin 71)
  (call-leaf word from)
  (call-leaf word n)
  (return (call-leaf done (call-leaf unsupported))))

(def qs_event ((out u64) (flags u32)) -> i32 (attrs (link-name "cuEventCreate"))
  (call-leaf begin 69)
  (call-leaf word flags)
  (return (call-leaf done (call-leaf unsupported))))

(def qs_event_record ((event u64) (stream u64)) -> i32 (attrs (link-name "cuEventRecord"))
  (call-leaf begin 82)
  (call-leaf word event)
  (call-leaf word stream)
  (return (call-leaf done (call-leaf unsupported))))

(def qs_event_wait ((event u64)) -> i32 (attrs (link-name "cuEventSynchronize"))
  (call-leaf begin 87)
  (call-leaf word event)
  (return (call-leaf done (call-leaf unsupported))))

(def qs_event_time ((out u64) (from u64) (to u64)) -> i32 (attrs (link-name "cuEventElapsedTime"))
  (call-leaf begin 84)
  (call-leaf word from)
  (call-leaf word to)
  (return (call-leaf done (call-leaf unsupported))))

(def qs_event_end ((event u64)) -> i32 (attrs (link-name "cuEventDestroy_v2"))
  (call-leaf begin 89)
  (call-leaf word event)
  (return (call-leaf done (call-leaf unsupported))))
