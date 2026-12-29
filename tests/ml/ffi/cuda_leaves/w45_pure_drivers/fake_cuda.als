;;; Strict stand-in for the CUDA driver calls of the BD15 runtime drivers. It runs no kernel. Every call, refused or not, adds
;;; a record to the log, needs cuInit and a live context before it looks at its arguments, and must name live handles. cuda.aln
;;; reads the log.
;;;
;;; Handles are small numbers: the context 0x4000, the stream 0x5000, modules from 0x8000 and kernels from 0xc000 in steps of
;;; 16, and memory blocks from 0x100000 in steps of 1 MiB. In tagged mode the top byte of all of them is 0xb4, as in tagged
;;; addresses on ARM64. A handle that lost a bit is refused.
;;;
;;; Statuses: 0 success, 1 invalid value, 2 out of memory, 3 not initialized, 101 no such device, 201 no such context, 218 bad
;;; image, 400 bad handle, 500 no such kernel, 700 a planned launch or copy fault, 999 a planned query fault.

;; State of the driver. reset_ctx_state puts all of it back to the start of the program.
(static-i64 ready 0)
(static-i64 tag 0)
(static-i64 context 0)
(static-i64 stream 0)
(static-i64 modules 0)
(static-i64 kernels 0)
(static-i64 blocks 0)
;; Planned faults: the launch or copy that fails, counted from 1 on, and what a capture query finds: 1 a capture, 2 an error.
(static-i64 launch-fault 0)
(static-i64 copy-fault 0)
(static-i64 capture 0)
;; Module n is live when its word is 1.
(static-buf module-rows 128 :align 8)
;; Kernel n: its module plus 1, a hash of its name, the kinds of its parameters in two bits each (1 address, 2 32-bit, 3 64-bit),
;; how many there are, and 1 if a NULL must follow the last pointer.
(struct-layout Kernel (module u64) (name u64) (kinds u64) (count u64) (closed u64))
(static-buf kernel-rows 2560 :align 8)
;; Memory block n: its address and its bytes, 0 once it is freed.
(struct-layout Block (start u64) (size u64))
(static-buf block-rows 4096 :align 8)

;; The log is not state of the driver: records of a call number, a status, a word count and the words. lost is 1 once a word
;; did not fit. The last two uploads keep their bytes.
(static-buf log-words 32768 :align 8)
(static-i64 log-end 0)
(static-i64 log-start 0)
(static-i64 lost 0)
(static-buf upload-bytes 16384 :align 8)
(static-i64 uploads 0)

;; ---- Log ----

;; Adds the word v.
(def- word ((v i64)) -> i64
  (let ((i i64 (static-get log-end)))
    (if (and (>= i 0) (< i 4096))
      (progn (put-u64! log-words (shl i 3) v) (static-set! log-end (+ i 1)))
      (static-set! lost 1))
    (return 0)))

;; Starts the record of call number op.
(def- begin ((op i64)) -> i64
  (static-set! log-start (static-get log-end))
  (call-leaf word op)
  (call-leaf word 0)
  (return (call-leaf word 0)))

;; Ends the record with a status and returns it.
(def- done ((status i64)) -> i64
  (let ((i i64 (static-get log-start)))
    (if (and (>= i 0) (< i 4094))
      (progn
        (put-u64! log-words (+ (shl i 3) 8) status)
        (put-u64! log-words (+ (shl i 3) 16) (- (- (static-get log-end) i) 3)))
      (static-set! lost 1))
    (return status)))

;; ---- State ----

;; Puts every word of the state back to what it was when the program started.
(def- reset_ctx_state () -> i64
  (static-set! ready 0)
  (static-set! tag 0)
  (static-set! context 0)
  (static-set! stream 0)
  (static-set! modules 0)
  (static-set! kernels 0)
  (static-set! blocks 0)
  (static-set! launch-fault 0)
  (static-set! copy-fault 0)
  (static-set! capture 0)
  (slice-memset! module-rows 0 0 128)
  (slice-memset! kernel-rows 0 0 2560)
  (slice-memset! block-rows 0 0 4096)
  (return 0))

;; Handle with these low bits.
(def- handle ((low i64)) -> i64 (return (bit-or (static-get tag) low)))

;; Number of handle h among the count handles from base on, or -1. Every bit counts, also those of the tag.
(def- number ((h i64) (base i64) (count i64)) -> i64
  (let ((d i64 (- h (call-leaf handle base))))
    (return (if (and (u< d (shl count 4)) (= (bit-and d 15) 0)) (shr d 4) -1))))

;; Status of a call that needs a context: 3 before cuInit, 201 without a live context, otherwise 0.
(def- missing () -> i64 (return (cond ((= (static-get ready) 0) 3) ((= (static-get context) 0) 201) (else 0))))

;; The same for a call on stream s, which must be the live one.
(def- missing_stream ((s i64)) -> i64
  (let ((status i64 (call-leaf missing)))
    (if (!= status 0) (return status))
    (return (if (and (!= s 0) (= s (static-get stream))) 0 400))))

;; Number of the live module h, or -1.
(def- live_module ((h i64)) -> i64
  (let ((m i64 (call-leaf number h 0x8000 (static-get modules))))
    (if (or (< m 0) (>= m 16)) (return -1))
    (return (if (= (load-u64 module-rows (shl m 3)) 1) m -1))))

;; Offset of the row of the live block that holds the n bytes at p, or -1.
(def- block_row ((p i64) (n i64)) -> i64
  (let ((i i64 0) (d i64 0) (size i64 0))
    (while (and (< i (static-get blocks)) (< i 256))
      (set! size (field-get Block size block-rows (* i (sizeof Block))))
      (set! d (- p (field-get Block start block-rows (* i (sizeof Block)))))
      (if (and (u< d size) (u<= n (- size d))) (return (* i (sizeof Block))))
      (set! i (+ i 1)))
    (return -1)))

;; ---- Host memory ----

(def- as_wide ((p i64)) -> (values (ptr u64) i64) (return (values p 0)))
(def- as_narrow ((p i64)) -> (values (ptr u32) i64) (return (values p 0)))
(def- as_wide_out ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- as_narrow_out ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- as_bytes ((p i64)) -> (values (ptr u8) i64) (return (values p 0)))

(def- load64 ((p i64)) -> i64 (let-mv ((c (ptr u64)) (z i64)) (call-leaf as_wide p) (return (ptr-load-u64 c z))))
(def- load32 ((p i64)) -> i64 (let-mv ((c (ptr u32)) (z i64)) (call-leaf as_narrow p) (return (ptr-load-u32 c z))))
(def- load8 ((p i64)) -> i64 (let-mv ((c (ptr u8)) (z i64)) (call-leaf as_bytes p) (return (ptr-load-u8 c z))))
(def- store32 ((p i64) (v i64)) -> i64
  (let-mv ((c (ptr u32 mut)) (z i64)) (call-leaf as_narrow_out p) (ptr-put-u32! c z (bit-and v 0xffffffff)) (return 0)))

;; Stores handle v at p and adds it to the record.
(def- give ((p i64) (v i64)) -> i64
  (let-mv ((c (ptr u64 mut)) (z i64)) (call-leaf as_wide_out p) (ptr-put-u64! c z v) (return (call-leaf word v))))

;; ---- Start, context and stream ----

;; cuInit. A refused call changes nothing.
(def fk_init ((flags u32)) -> i32
  (call-leaf begin 1)
  (call-leaf word flags)
  (if (!= flags 0) (return (call-leaf done 1)))
  (static-set! ready 1)
  (return (call-leaf done 0)))

;; cuDeviceGet. There is one device.
(def fk_device ((out i64) (ordinal i32)) -> i32
  (call-leaf begin 2)
  (call-leaf word ordinal)
  (if (= (static-get ready) 0) (return (call-leaf done 3)))
  (if (= out 0) (return (call-leaf done 1)))
  (if (!= ordinal 0) (return (call-leaf done 101)))
  (call-leaf store32 out 0)
  (return (call-leaf done 0)))

;; cuCtxCreate_v2. One context can live at a time.
(def fk_context ((out i64) (flags u32) (dev i32)) -> i32
  (call-leaf begin 3)
  (call-leaf word flags)
  (call-leaf word dev)
  (if (= (static-get ready) 0) (return (call-leaf done 3)))
  (if (or (= out 0) (!= flags 0) (!= (static-get context) 0)) (return (call-leaf done 1)))
  (if (!= dev 0) (return (call-leaf done 101)))
  (static-set! context (call-leaf handle 0x4000))
  (call-leaf give out (static-get context))
  (return (call-leaf done 0)))

;; cuCtxDestroy_v2. Ends the last context, and notes how many blocks and modules were still live.
(def fk_context_end ((ctx i64)) -> i32
  (let ((i i64 0) (live i64 0) (loaded i64 0))
    (call-leaf begin 4)
    (call-leaf word ctx)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (!= ctx (static-get context)) (return (call-leaf done 201)))
    (while (< i 256)
      (if (!= (field-get Block size block-rows (* i (sizeof Block))) 0) (set! live (+ live 1)))
      (if (< i 16) (set! loaded (+ loaded (load-u64 module-rows (shl i 3)))))
      (set! i (+ i 1)))
    (call-leaf reset_ctx_state)
    (call-leaf word live)
    (call-leaf word loaded)
    (return (call-leaf done 0))))

;; cuStreamCreate. One stream can live at a time.
(def fk_stream ((out i64) (flags u32)) -> i32
  (call-leaf begin 5)
  (call-leaf word flags)
  (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
  (if (or (= out 0) (!= flags 0) (!= (static-get stream) 0)) (return (call-leaf done 1)))
  (static-set! stream (call-leaf handle 0x5000))
  (call-leaf give out (static-get stream))
  (return (call-leaf done 0)))

;; cuStreamDestroy_v2.
(def fk_stream_end ((s i64)) -> i32
  (let ((status i64 (call-leaf missing_stream s)))
    (call-leaf begin 6)
    (call-leaf word s)
    (if (= status 0) (static-set! stream 0))
    (return (call-leaf done status))))

;; cuStreamSynchronize.
(def fk_sync ((s i64)) -> i32
  (call-leaf begin 7)
  (call-leaf word s)
  (return (call-leaf done (call-leaf missing_stream s))))

;; cuStreamIsCapturing.
(def fk_is_capturing ((s i64) (out i64)) -> i32
  (let ((status i64 (call-leaf missing_stream s)))
    (call-leaf begin 8)
    (call-leaf word s)
    (if (!= status 0) (return (call-leaf done status)))
    (if (= out 0) (return (call-leaf done 1)))
    (if (= (static-get capture) 2) (return (call-leaf done 999)))
    (call-leaf store32 out (static-get capture))
    (return (call-leaf done 0))))

;; ---- Memory ----

;; cuMemAlloc_v2.
(def fk_alloc ((out i64) (n u64)) -> i32
  (let ((i i64 (static-get blocks)) (p i64 0))
    (call-leaf begin 9)
    (call-leaf word n)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (or (= out 0) (= n 0)) (return (call-leaf done 1)))
    (if (or (u> n 0xf0000) (< i 0) (>= i 256)) (return (call-leaf done 2)))
    (set! p (call-leaf handle (shl (+ i 1) 20)))
    (field-put! Block start block-rows (* i (sizeof Block)) p)
    (field-put! Block size block-rows (* i (sizeof Block)) n)
    (static-set! blocks (+ i 1))
    (call-leaf give out p)
    (return (call-leaf done 0))))

;; cuMemFree_v2. Only the first address of a live block can be freed.
(def fk_free ((p i64)) -> i32
  (let ((row i64 (call-leaf block_row p 1)))
    (call-leaf begin 10)
    (call-leaf word p)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (or (< row 0) (> row 4080)) (return (call-leaf done 1)))
    (if (!= (field-get Block start block-rows row) p) (return (call-leaf done 1)))
    (field-put! Block size block-rows row 0)
    (return (call-leaf done 0))))

;; Counts a planned fault down. Returns 700 when it is due.
(def- due ((left i64)) -> i64 (return (if (= left 1) 700 0)))
(def- count_down ((left i64)) -> i64 (return (if (> left 0) (- left 1) 0)))
(def- copy_status () -> i64
  (let ((status i64 (call-leaf due (static-get copy-fault))))
    (static-set! copy-fault (call-leaf count_down (static-get copy-fault)))
    (return status)))

;; cuMemcpyHtoDAsync_v2. Keeps up to 8192 bytes in one of two places in turn.
(def fk_upload ((to i64) (from i64) (n u64) (s i64)) -> i32
  (let ((status i64 (call-leaf missing_stream s)) (i i64 0) (at-byte i64 (shl (bit-and (static-get uploads) 1) 13)))
    (call-leaf begin 11)
    (call-leaf word to)
    (call-leaf word n)
    (if (!= status 0) (return (call-leaf done status)))
    (if (or (= from 0) (= n 0) (< (call-leaf block_row to n) 0) (>= (call-leaf block_row from 1) 0)) (return (call-leaf done 1)))
    (set! status (call-leaf copy_status))
    (if (!= status 0) (return (call-leaf done status)))
    (while (and (u< i n) (< i 8192))
      (put! upload-bytes (bit-and (+ at-byte i) 16383) (call-leaf load8 (+ from i)))
      (set! i (+ i 1)))
    (static-set! uploads (+ (static-get uploads) 1))
    (return (call-leaf done 0))))

;; cuMemcpyDtoDAsync_v2.
(def fk_copy ((to i64) (from i64) (n u64) (s i64)) -> i32
  (let ((status i64 (call-leaf missing_stream s)))
    (call-leaf begin 12)
    (call-leaf word to)
    (call-leaf word from)
    (call-leaf word n)
    (if (!= status 0) (return (call-leaf done status)))
    (if (or (= n 0) (< (call-leaf block_row to n) 0) (< (call-leaf block_row from n) 0)) (return (call-leaf done 1)))
    (return (call-leaf done (call-leaf copy_status)))))

;; ---- Modules ----

;; Hash of the name at p, which ends at a NUL or a blank. It is never 0.
(def- name_hash ((p i64)) -> i64
  (let ((h i64 0xcbf29ce484222325) (c i64 (call-leaf load8 p)))
    (while (> c 32)
      (set! h (* (bit-xor h c) 0x100000001b3))
      (set! p (+ p 1))
      (set! c (call-leaf load8 p)))
    (return (bit-or h 1))))

;; Reads the line "name kinds" at p into row, for module m. Kinds are p, u and l, and a final dot for a closed list. Returns
;; the address after its line feed, or 0 for a line that is no such thing.
(def- read_kernel ((p i64) (row i64) (m i64)) -> i64
  (let ((name i64 (call-leaf name_hash p)) (kinds i64 0) (n i64 0) (closed i64 0) (k i64 0) (c i64 0))
    (if (or (< row 0) (> row 2520) (<= (call-leaf load8 p) 32)) (return 0))
    (while (> (call-leaf load8 p) 32) (set! p (+ p 1)))
    (if (!= (call-leaf load8 p) 32) (return 0))
    (set! p (+ p 1))
    (set! c (call-leaf load8 p))
    (while (!= c 10)
      (set! k (cond ((= c 112) 1) ((= c 117) 2) ((= c 108) 3) (else 0)))
      (if (= c 46) (set! closed 1)
        (progn
          (if (or (= k 0) (= closed 1) (>= n 32)) (return 0))
          (set! kinds (bit-or kinds (shl k (* 2 n))))
          (set! n (+ n 1))))
      (set! p (+ p 1))
      (set! c (call-leaf load8 p)))
    (if (= n 0) (return 0))
    (field-put! Kernel module kernel-rows row (+ m 1))
    (field-put! Kernel name kernel-rows row name)
    (field-put! Kernel kinds kernel-rows row kinds)
    (field-put! Kernel count kernel-rows row n)
    (field-put! Kernel closed kernel-rows row closed)
    (return (+ p 1))))

;; cuModuleLoadDataEx. The image lists the kernels instead of PTX, one to a line. Only an accepted one counts.
(def fk_load ((out i64) (image i64) (n u32) (keys i64) (vals i64)) -> i32
  (let ((m i64 (static-get modules)) (k i64 (static-get kernels)) (p i64 image))
    (call-leaf begin 13)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (or (= out 0) (= image 0) (!= n 0) (!= keys 0) (!= vals 0) (< m 0) (>= m 16)) (return (call-leaf done 1)))
    (if (= (call-leaf load8 p) 0) (return (call-leaf done 218)))
    (while (!= (call-leaf load8 p) 0)
      (set! p (if (< k 64) (call-leaf read_kernel p (* k (sizeof Kernel)) m) 0))
      (if (= p 0) (return (call-leaf done 218)))
      (set! k (+ k 1)))
    (put-u64! module-rows (shl m 3) 1)
    (static-set! modules (+ m 1))
    (static-set! kernels k)
    (call-leaf give out (call-leaf handle (+ 0x8000 (shl m 4))))
    (return (call-leaf done 0))))

;; cuModuleGetFunction.
(def fk_function ((out i64) (module i64) (name i64)) -> i32
  (let ((m i64 (call-leaf live_module module)) (k i64 0) (h i64 0))
    (call-leaf begin 14)
    (call-leaf word module)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (< m 0) (return (call-leaf done 400)))
    (if (or (= out 0) (= name 0)) (return (call-leaf done 1)))
    (set! h (call-leaf name_hash name))
    (while (and (< k (static-get kernels)) (< k 64))
      (if (and (= (field-get Kernel module kernel-rows (* k (sizeof Kernel))) (+ m 1))
               (= (field-get Kernel name kernel-rows (* k (sizeof Kernel))) h))
        (progn (call-leaf give out (call-leaf handle (+ 0xc000 (shl k 4)))) (return (call-leaf done 0))))
      (set! k (+ k 1)))
    (return (call-leaf done 500))))

;; cuModuleUnload. Its kernels go with it.
(def fk_unload ((module i64)) -> i32
  (let ((m i64 (call-leaf live_module module)) (k i64 0))
    (call-leaf begin 15)
    (call-leaf word module)
    (if (!= (call-leaf missing) 0) (return (call-leaf done (call-leaf missing))))
    (if (or (< m 0) (>= m 16)) (return (call-leaf done 400)))
    (while (< k 64)
      (if (= (field-get Kernel module kernel-rows (* k (sizeof Kernel))) (+ m 1))
        (field-put! Kernel module kernel-rows (* k (sizeof Kernel)) 0))
      (set! k (+ k 1)))
    (put-u64! module-rows (shl m 3) 0)
    (return (call-leaf done 0))))

;; ---- Launch ----

;; Adds the parameters of the kernel in row to the record. Each has a pointer of its own. An address is 0 or lies in a live
;; block. Returns the status.
(def- parameters ((row i64) (args i64)) -> i64
  (let ((i i64 0) (cell i64 0) (kind i64 0) (v i64 0))
    (if (or (< row 0) (> row 2520)) (return 400))
    (while (< i (field-get Kernel count kernel-rows row))
      (set! cell (call-leaf load64 (+ args (shl i 3))))
      (set! kind (bit-and (shr (field-get Kernel kinds kernel-rows row) (* 2 i)) 3))
      (if (= cell 0) (return 1))
      (set! v (if (= kind 2) (call-leaf load32 cell) (call-leaf load64 cell)))
      (call-leaf word v)
      (if (and (= kind 1) (!= v 0)) (if (< (call-leaf block_row v 1) 0) (return 1)))
      (set! i (+ i 1)))
    (if (= (field-get Kernel closed kernel-rows row) 1) (if (!= (call-leaf load64 (+ args (shl i 3))) 0) (return 1)))
    (return 0)))

;; cuLaunchKernel.
(def fk_launch ((f i64) (gx u32) (gy u32) (gz u32) (bx u32) (by u32) (bz u32) (shared u32) (s i64) (args i64) (extra i64)) -> i32
  (let ((status i64 (call-leaf missing_stream s)) (k i64 (call-leaf number f 0xc000 (static-get kernels))))
    (call-leaf begin 16)
    (call-leaf word f)
    (call-leaf word gx) (call-leaf word gy) (call-leaf word gz)
    (call-leaf word bx) (call-leaf word by) (call-leaf word bz)
    (call-leaf word shared)
    (if (!= status 0) (return (call-leaf done status)))
    (if (or (< k 0) (>= k 64)) (return (call-leaf done 400)))
    (if (= (field-get Kernel module kernel-rows (* k (sizeof Kernel))) 0) (return (call-leaf done 400)))
    (if (or (= gx 0) (= gy 0) (= gz 0) (= bx 0) (= by 0) (= bz 0) (= args 0) (!= extra 0)) (return (call-leaf done 1)))
    (set! status (call-leaf parameters (* k (sizeof Kernel)) args))
    (if (!= status 0) (return (call-leaf done status)))
    (set! status (call-leaf due (static-get launch-fault)))
    (static-set! launch-fault (call-leaf count_down (static-get launch-fault)))
    (return (call-leaf done status))))

;; ---- For the driver ----

;; Addresses of the calls above by number, for the function pointers of the runtime.
(static-data entries (array u64 17)
  (0 (leaf-addr fk_init) (leaf-addr fk_device) (leaf-addr fk_context) (leaf-addr fk_context_end) (leaf-addr fk_stream)
   (leaf-addr fk_stream_end) (leaf-addr fk_sync) (leaf-addr fk_is_capturing) (leaf-addr fk_alloc) (leaf-addr fk_free)
   (leaf-addr fk_upload) (leaf-addr fk_copy) (leaf-addr fk_load) (leaf-addr fk_function) (leaf-addr fk_unload)
   (leaf-addr fk_launch))
  :ro)
(def fk_entry ((i i64)) -> i64 (return (table-ref entries i)))

;; Plans item what: 0 tagged handles, which only cuInit can follow, 1 the launch and 2 the copy that fails, 3 the capture
;; query. Returns 0, or -1 for a plan that cannot be made now.
(def fk_plan ((what i64) (v i64)) -> i64
  (cond ((= what 0) (if (!= (static-get ready) 0) (return -1)) (static-set! tag (if (= v 0) 0 0xb400000000000000)))
        ((= what 1) (static-set! launch-fault v))
        ((= what 2) (static-set! copy-fault v))
        ((= what 3) (static-set! capture v))
        (else (return -1)))
  (return 0))

;; Whether any word of the state differs from the start of the program.
(def fk_dirty () -> i64
  (let ((i i64 0)
        (any i64 (bit-or (bit-or (bit-or (static-get ready) (static-get tag)) (bit-or (static-get context) (static-get stream)))
                   (bit-or (bit-or (static-get modules) (static-get kernels))
                     (bit-or (bit-or (static-get blocks) (static-get launch-fault))
                       (bit-or (static-get copy-fault) (static-get capture)))))))
    (while (< i 512)
      (set! any (bit-or any (load-u64 block-rows (shl i 3))))
      (if (< i 320) (set! any (bit-or any (load-u64 kernel-rows (shl i 3)))))
      (if (< i 16) (set! any (bit-or any (load-u64 module-rows (shl i 3)))))
      (set! i (+ i 1)))
    (return (if (= any 0) 0 1))))

;; Adds a record of the n words at p to the log, for a function that the driver replaces.
(def fk_note ((op i64) (p i64) (n i64)) -> i64
  (let ((i i64 0))
    (call-leaf begin op)
    (while (< i n) (call-leaf word (call-leaf load64 (+ p (shl i 3)))) (set! i (+ i 1)))
    (return (call-leaf done 0))))

;; Words in the log, or -1 when some were lost. Word i of it. Empties it.
(def fk_log_size () -> i64 (return (if (= (static-get lost) 0) (static-get log-end) -1)))
(def fk_log_word ((i i64)) -> i64 (return (if (and (>= i 0) (< i 4096)) (load-u64 log-words (shl i 3)) 0)))
(def fk_log_clear () -> i64
  (static-set! log-end 0)
  (static-set! log-start 0)
  (static-set! lost 0)
  (static-set! uploads 0)
  (return 0))

;; 32-bit word i of upload k of the last two.
(def fk_upload_word ((k i64) (i i64)) -> i64
  (let ((j i64 (+ (shl k 11) i)))
    (return (if (and (>= j 0) (< j 4096)) (load-u32 upload-bytes (shl j 2)) 0))))
