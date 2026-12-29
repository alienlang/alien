;;; Strict stand-in for libamdhip64.so and libhiprtc.so of ROCm 7.0, with the calls that ext/ml/rocm makes to start up,
;;; compile a module and launch a kernel. standin.aln has its controls.
;;;
;;; Every call takes one row of a log, refused or not. A new object is named after the row of the call that made it, so no
;;; handle is ever used twice: handle = tag * 2^56 + 0x10000 + row * 16. The tag is 0, or 0xb4 as in tagged ARM64
;;; addresses. A call accepts a handle only if all its bits match a live object of the right kind.
;;;
;;; Only hipRuntimeGetVersion, hiprtcVersion, hipGetDevice and hipStreamIsCapturing work without hipInit, because
;;; ext/ml/rocm calls them first. Before hipInit and after a context reset, every other call is refused before it looks at
;;; what its arguments point to: with 2 from hiprtcCreateProgram, 4 from the calls about a program and 3 from the rest.
;;;
;;; A symbol here is its C name in lower case. m35_rocm_pure_aln_test.aln renames them, so that --verify-ir can check this file.

;; The log: four words for each row, which are the number of the call, the handle it took, what it stored, and its status.
;; Nothing ever clears it.
(static-buf log 32768 :align 8)
(static-i64 rows 0)

;; The kernels of the module, each with the bytes of its parameters.
(const-bytes kernel_table "alien_embed_hip_rmsnorm_bf16 888444
alien_embed_hip_pool_bf16 88844444
alien_embed_hip_validate_cu_seqlens 84448
alien_embed_hip_flash_varlen_bf16 8888844444448
")

;; State that ends with the primary context, and is all 0 at first. An object is its kind and the row of its owner. A kernel
;; also has a line: 1 more than where its line of the table starts.
(static-i64 ready 0)
(static-buf kinds 8192 :align 8)
(static-buf owners 8192 :align 8)
(static-buf lines 8192 :align 8)
(static-i64 tag 0)
(static-i64 launches 0)
(static-i64 failing 0)
;; The last launch: row of the kernel, seven sizes, and up to 16 parameter words.
(static-buf launch 192 :align 8)

;; Ends every object and setting of the context, and keeps only the log.
(def- reset_ctx_state () -> i64
  (let ((i i64 0))
    (while (< i 8192)
      (put-u64! kinds i 0)
      (put-u64! owners i 0)
      (put-u64! lines i 0)
      (set! i (+ i 8)))
    (set! i 0)
    (while (< i 192) (put-u64! launch i 0) (set! i (+ i 8)))
    (static-set! ready 0)
    (static-set! tag 0)
    (static-set! launches 0)
    (static-set! failing 0)
    (return 0)))

;; ---- Memory by address ----

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- ld64 ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- ld32 ((a i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
(def- ld8 ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))
(def- st64 ((a i64) (v i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
(def- st32 ((a i64) (v i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z v) (return 0)))
(def- st8 ((a i64) (v i64)) -> i64 (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (ptr-put-u8! p z v) (return 0)))

;; ---- Log and handles ----

;; Row of the next call. The log has 1024, and standin.aln fails when a driver needs more.
(def- next_row () -> i64 (return (bit-and (static-get rows) 1023)))
;; Records a call, and returns its status.
(def- note ((call i64) (object i64) (stored i64) (status i64)) -> i64
  (let ((o i64 (shl (call-leaf next_row) 5)))
    (put-u64! log o call)
    (put-u64! log (+ o 8) object)
    (put-u64! log (+ o 16) stored)
    (put-u64! log (+ o 24) status)
    (static-set! rows (+ (static-get rows) 1))
    (return status)))
;; Records a call that stores the int v at out, or refuses a null address with hipErrorInvalidValue.
(def- note_int ((call i64) (out i64) (v i64)) -> i64
  (if (= out 0) (return (call-leaf note call 0 0 1)))
  (call-leaf st32 out v)
  (return (call-leaf note call 0 v 0)))

(def- handle_of ((row i64)) -> i64 (return (+ (+ (shl (static-get tag) 56) 0x10000) (shl row 4))))
;; Row of a live handle of that kind, or -1. A kernel also needs its module.
(def- row_of ((h i64) (kind i64)) -> i64
  (let ((r i64 (bit-and (shr (- h 0x10000) 4) 1023)))
    (if (or (!= h (call-leaf handle_of r)) (!= (load-u64 kinds (shl r 3)) kind)) (return -1))
    (if (and (= kind 3) (!= (load-u64 kinds (shl (bit-and (load-u64 owners (shl r 3)) 1023) 3)) 2)) (return -1))
    (return r)))
;; Makes an object of that kind, which this call stores at out, and records the call.
(def- make ((call i64) (from i64) (out i64) (kind i64) (owner i64)) -> i64
  (let* ((r i64 (call-leaf next_row)) (h i64 (call-leaf handle_of r)))
    (put-u64! kinds (shl r 3) kind)
    (put-u64! owners (shl r 3) owner)
    (call-leaf st64 out h)
    (return (call-leaf note call from h 0))))

;; ---- Devices ----

(def hipInit ((flags i64)) -> i64
  (if (!= (bit-and flags 0xffffffff) 0) (return (call-leaf note 0 0 0 1)))
  (static-set! ready 1)
  (return (call-leaf note 0 0 0 0)))
(def hipRuntimeGetVersion ((v i64)) -> i64 (return (call-leaf note_int 1 v 70051831)))
(def hipGetDeviceCount ((n i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 2 0 0 3)))
  (return (call-leaf note_int 2 n 1)))
(def hipGetDevice ((d i64)) -> i64 (return (call-leaf note_int 3 d 0)))
;; hipErrorInvalidDevice for any device but 0.
(def hipSetDevice ((d i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 4 0 0 3)))
  (return (call-leaf note 4 0 0 (if (= (bit-and d 0xffffffff) 0) 0 101))))
;; A device with waves of 64 lanes, which warpSize at byte 308 says, and gfx942 as the name of its architecture at 1160.
(def hipGetDevicePropertiesR0600 ((p i64) (d i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 5 0 0 3)))
  (let ((i i64 0))
    (if (or (= p 0) (!= (bit-and d 0xffffffff) 0)) (return (call-leaf note 5 0 0 101)))
    (while (< i 1472) (call-leaf st8 (+ p i) 0) (set! i (+ i 1)))
    (call-leaf st32 (+ p 308) 64)
    (call-leaf st64 (+ p 1160) 0x323439786667)
    (return (call-leaf note 5 0 0 0))))
;; There are no streams, so only the default one is valid, and nothing captures.
(def hipStreamIsCapturing ((s i64) (state i64)) -> i64
  (if (!= s 0) (return (call-leaf note 6 s 0 400)))
  (return (call-leaf note_int 6 state 0)))
;; Ends the primary context of the device.
(def hipDevicePrimaryCtxReset ((d i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 7 0 0 3)))
  (if (!= (bit-and d 0xffffffff) 0) (return (call-leaf note 7 0 0 101)))
  (call-leaf reset_ctx_state)
  (return (call-leaf note 7 0 0 0)))

;; ---- Programs: kind 1 ----

(def hiprtcVersion ((major i64) (minor i64)) -> i64
  (if (or (= major 0) (= minor 0)) (return (call-leaf note 8 0 0 3)))
  (call-leaf st32 minor 0)
  (return (call-leaf note_int 8 major 9)))
(def hiprtcCreateProgram ((out i64) (source i64) (name i64) (n i64) (headers i64) (includes i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 9 0 0 2)))
  (if (or (= out 0) (= source 0) (!= (bit-and n 0xffffffff) 0)) (return (call-leaf note 9 0 0 3)))
  (return (call-leaf make 9 0 out 1 0)))
;; Records a call about program p. HIPRTC_ERROR_INVALID_PROGRAM if there is none, HIPRTC_ERROR_INVALID_INPUT unless ok.
(def- about_program ((call i64) (p i64) (ok i64) (v i64)) -> i64
  (return
    (call-leaf note
      call
      p
      v
      (cond
        ((< (call-leaf row_of p 1) 0) 4)
        ((= ok 0) 3)
        (t 0)))))
(def hiprtcCompileProgram ((p i64) (n i64) (options i64)) -> i64
  (let ((count i64 (bit-and n 0xffffffff)))
    (return (call-leaf about_program 10 p (if (or (= count 0) (and (< count 0x80000000) (!= options 0))) 1 0) count))))
;; The code is 16 bytes long: the handle of the program, and then its complement.
(def hiprtcGetCodeSize ((p i64) (size i64)) -> i64
  (if (and (!= size 0) (>= (call-leaf row_of p 1) 0)) (call-leaf st64 size 16))
  (return (call-leaf about_program 11 p size 16)))
(def hiprtcGetCode ((p i64) (code i64)) -> i64
  (if (and (!= code 0) (>= (call-leaf row_of p 1) 0))
    (progn (call-leaf st64 code p) (call-leaf st64 (+ code 8) (bit-xor p -1))))
  (return (call-leaf about_program 12 p code 0)))
(def hiprtcDestroyProgram ((p i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 13 0 0 4)))
  (let* ((h i64 (if (= p 0) 0 (call-leaf ld64 p))) (r i64 (call-leaf row_of h 1)))
    (if (>= r 0) (put-u64! kinds (shl (bit-and r 1023) 3) 0))
    (return (call-leaf note 13 h 0 (if (< r 0) 4 0)))))

;; ---- Modules: kind 2, and their kernels: kind 3 ----

;; hipErrorInvalidImage for anything but code from hiprtcGetCode.
(def hipModuleLoadData ((out i64) (code i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 14 0 0 3)))
  (if (or (= out 0) (= code 0)) (return (call-leaf note 14 0 0 1)))
  (let ((p i64 (call-leaf ld64 code)))
    (if (or (= p 0) (!= (bit-xor p (call-leaf ld64 (+ code 8))) -1)) (return (call-leaf note 14 0 0 200)))
    (return (call-leaf make 14 p out 2 0))))
(def hipModuleUnload ((m i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 15 m 0 3)))
  (let ((r i64 (call-leaf row_of m 2)))
    (if (>= r 0) (put-u64! kinds (shl (bit-and r 1023) 3) 0))
    (return (call-leaf note 15 m 0 (if (< r 0) 400 0)))))
;; The line of the kernel with that name, or 0. In the table, 32 ends a name and 10 a line.
(def- line_of ((name i64)) -> i64
  (let ((start i64 0) (i i64 0) (c i64 0))
    (while (< (+ start i) (len kernel_table))
      (set! c (at kernel_table (+ start i)))
      (cond
        ((and (= c 32) (= (call-leaf ld8 (+ name i)) 0)) (return (+ start 1)))
        ((and (!= c 32) (= (call-leaf ld8 (+ name i)) c)) (set! i (+ i 1)))
        (t (while (and (< (+ start i) (len kernel_table)) (!= (at kernel_table (+ start i)) 10)) (set! i (+ i 1)))
           (set! start (+ (+ start i) 1))
           (set! i 0))))
    (return 0)))
;; hipErrorNotFound for a kernel that is not in the table.
(def hipModuleGetFunction ((out i64) (m i64) (name i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 16 m 0 3)))
  (let ((owner i64 (call-leaf row_of m 2)) (line i64 0))
    (if (< owner 0) (return (call-leaf note 16 m 0 400)))
    (if (or (= out 0) (= name 0)) (return (call-leaf note 16 m 0 1)))
    (set! line (call-leaf line_of name))
    (if (= line 0) (return (call-leaf note 16 m 0 500)))
    (put-u64! lines (shl (call-leaf next_row) 3) line)
    (return (call-leaf make 16 m out 3 owner))))
;; Every attribute, such as the bytes of spilled registers, is 0.
(def hipFuncGetAttribute ((v i64) (attribute i64) (f i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 17 f 0 3)))
  (if (or (= v 0) (< (call-leaf row_of f 3) 0)) (return (call-leaf note 17 f 0 400)))
  (call-leaf st32 v 0)
  (return (call-leaf note 17 f 0 0)))

;; Copies the parameters of the kernel from row r, each by its size, and zeros after them. Copies none and returns 0 if
;; params lacks one, and otherwise returns 1. In the table, 56 is "8" and a line ends with 10.
(def- keep_params ((r i64) (params i64)) -> i64
  (let* ((sizes i64 (load-u64 lines (shl r 3))) (n i64 0) (i i64 0) (p i64 0) (v i64 0))
    (while (!= (at kernel_table (- sizes 1)) 32) (set! sizes (+ sizes 1)))
    (while (!= (at kernel_table (+ sizes n)) 10)
      (if (= (call-leaf ld64 (+ params (shl n 3))) 0) (return 0))
      (set! n (+ n 1)))
    (while (< i 16)
      (set! v 0)
      (if (< i n)
        (progn
          (set! p (call-leaf ld64 (+ params (shl i 3))))
          (set! v (if (= (at kernel_table (+ sizes i)) 56) (call-leaf ld64 p) (call-leaf ld32 p)))))
      (put-u64! launch (+ 64 (shl i 3)) v)
      (set! i (+ i 1)))
    (return 1)))
;; A C unsigned int argument, whose register may have anything in its upper half.
(def- low ((v i64)) -> i64 (return (bit-and v 0xffffffff)))
;; Whether a grid of blocks has any blocks, and each of them 1 to 1024 threads.
(def- sizes_ok ((gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64)) -> i64
  ;; Each at most 1024 first, so that the product cannot overflow.
  (if (or (> (call-leaf low bx) 1024) (> (call-leaf low by) 1024) (> (call-leaf low bz) 1024)) (return 0))
  (let ((threads i64 (* (* (call-leaf low bx) (call-leaf low by)) (call-leaf low bz))))
    (return (if (or (= (call-leaf low gx) 0) (= (call-leaf low gy) 0) (= (call-leaf low gz) 0) (< threads 1) (> threads 1024)) 0 1))))
;; Counts every launch that it doesn't refuse. The one that hip_standin_fail names returns 1.
(def hipModuleLaunchKernel ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (s i64) (params i64) (extra i64)) -> i64
  (if (= (static-get ready) 0) (return (call-leaf note 18 f 0 3)))
  (let ((r i64 (call-leaf row_of f 3)))
    (if (or (< r 0) (!= s 0)) (return (call-leaf note 18 f 0 400)))
    (if (or (= (call-leaf sizes_ok gx gy gz bx by bz) 0) (= params 0) (!= extra 0)) (return (call-leaf note 18 f 0 1)))
    (if (= (call-leaf keep_params r params) 0) (return (call-leaf note 18 f 0 1)))
    (put-u64! launch 0 r)
    (put-u64! launch 8 (call-leaf low gx))
    (put-u64! launch 16 (call-leaf low gy))
    (put-u64! launch 24 (call-leaf low gz))
    (put-u64! launch 32 (call-leaf low bx))
    (put-u64! launch 40 (call-leaf low by))
    (put-u64! launch 48 (call-leaf low bz))
    (put-u64! launch 56 (call-leaf low shared))
    (static-set! launches (+ (static-get launches) 1))
    (return (call-leaf note 18 f 0 (if (= (static-get launches) (static-get failing)) 1 0)))))

;; ---- Controls of the driver ----

(def hip_standin_tag ((v i64)) -> i64 (static-set! tag v) (return 0))
;; Fails launch number n, counted from 1; none for 0.
(def hip_standin_fail ((n i64)) -> i64 (static-set! failing n) (return 0))
(def hip_standin_launches () -> i64 (return (static-get launches)))
(def hip_standin_rows () -> i64 (return (static-get rows)))
;; Word i of a row of the log.
(def hip_standin_log ((row i64) (i i64)) -> i64 (return (load-u64 log (+ (shl (bit-and row 1023) 5) (shl (bit-and i 3) 3)))))
;; Byte i of the name of the kernel that the call in that row returned, and 0 at its end. Any other call has no name.
(def hip_standin_name ((row i64) (i i64)) -> i64
  (let* ((line i64 (load-u64 lines (shl (bit-and row 1023) 3))) (c i64 (if (= line 0) 32 (at kernel_table (+ (- line 1) i)))))
    (return (if (= c 32) 0 c))))
;; Word i of the last launch.
(def hip_standin_launch ((i i64)) -> i64 (return (load-u64 launch (shl (urem i 24) 3))))
