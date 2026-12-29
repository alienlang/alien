;;; Recording CUDA driver behind the jagged attention dispatchers. Every call goes into the trace, a running 64-bit
;;; FNV-1a digest that is also printed when one case is traced. Modules and kernels are handles with a tag in the top
;;; byte, never host addresses. Parameter sizes come from the declaration of a kernel in its PTX text.

(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_strcmp "strcmp" ((a i64) (b i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p i64) (n i64)) -> i64)
(extern-leaf c_abort "abort" () -> i64)
(extern-leaf state "jag_state" () -> i64)
(extern-leaf check_attention "jag_check_attention" ((p i64)) -> i64)

;; All state is one zeroed block, which the program allocates and trace_state.als remembers. First what the program
;; reads and writes too, in the order of jag_state.aln.
(struct-layout Vars
  (trace i64) (flags i64)                       ; digest of the trace, and that of errno and the floating-point flags
  (quiet i64) (print i64) (plain i64)           ; plain: the request is unmodified
  (calls i64) (fail i64)
  ; driver calls of a request, and which fails: one, or all from fail - 100 on
  (allocs i64) (oom i64)                        ; the same for zeroed host allocations
  (optin i64) (sms i64) (cc i64)                ; device attributes
  (next i64) (rng i64) (errno_at i64) (out_at i64) (n_fns i64)
  (session i64) (streams i64) (tokens i64) (token_at i64) (buffers i64) (tag i64) (n_slots i64) (n_tokens i64)
  (thresholds i64)
  (zero_digest i64) (offsets (array u32 8)))
(struct-layout Kernel (name (array u8 80)) (module i64) (used i64) (n i64) (size (array i64 24)))
(struct-layout Block (vars Vars) (text (array i64 11)) (kernel (array Kernel 160))) ; text: the PTX of each module

(def- as_u64 ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u8 ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- ld64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (return (ptr-load-u64 p z))))
(def- ld32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 a) (return (ptr-load-u32 p z))))
(def- ld8 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 a) (return (ptr-load-u8 p z))))
(def- st64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64 a) (ptr-put-u64! p z v) (return 0)))
(def- st32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32 a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
(def- st8 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8 a) (ptr-put-u8! p z v) (return 0)))
;; A C unsigned and int. The caller may leave the upper half of the register undefined.
(def- u32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))
(def- c_int ((v i64)) -> i64 (return (sar (shl v 32) 32)))
(def- must ((ok i64)) -> i64 (if (!= ok 1) (call-leaf c_abort)) (return 0))

(def- var ((off i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf state) off))))
(def- set_var ((off i64) (v i64)) -> i64 (call-leaf st64 (+ (call-leaf state) off) v) (return v))
(def- bump ((off i64)) -> i64 (return (call-leaf set_var off (+ (call-leaf var off) 1))))

;; ---- For the program ----

(def jag_block_size () -> i64 (return (sizeof Block)))
(def jag_get ((i i64)) -> i64 (return (call-leaf var (shl i 3))))
(def jag_set ((i i64) (v i64)) -> i64 (call-leaf set_var (shl i 3) v) (return 0))
;; Next number below n of a 32-bit xorshift generator.
(def jag_rnd ((n i64)) -> i64
  (let ((x i64 (call-leaf var (offsetof Vars rng))))
    (set! x (bit-and (bit-xor x (shl x 13)) 0xffffffff))
    (set! x (bit-xor x (shr x 17)))
    (set! x (bit-and (bit-xor x (shl x 5)) 0xffffffff))
    (call-leaf set_var (offsetof Vars rng) x)
    (return (urem x n))))
;; Folds v into the digest at off as one step of FNV-1a.
(def- fold ((off i64) (v i64)) -> i64
  (return (call-leaf set_var off (* (bit-xor (call-leaf var off) v) 1099511628211))))
(def jag_note_flags ((v i64)) -> i64 (call-leaf fold (offsetof Vars flags) v) (return 0))
;; Digest of n bytes.
(def jag_digest ((p i64) (n i64)) -> i64
  (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8 p)
    (let ((h i64 0xcbf29ce484222325) (i i64 z))
      (while (< i n) (set! h (* (bit-xor h (ptr-load-u8 b i)) 1099511628211)) (set! i (+ i 1)))
      (return h))))

;; Address of the name of kernel i, and whether a valid request launched it.
(def- kernel_at ((i i64)) -> i64 (return (+ (+ (call-leaf state) (offsetof Block kernel)) (* i (sizeof Kernel)))))
(def- kernel ((i i64) (off i64)) -> i64 (return (call-leaf ld64 (+ (call-leaf kernel_at i) off))))
(def- text_at ((m i64)) -> i64 (return (+ (+ (call-leaf state) (offsetof Block text)) (shl m 3))))
(def jag_kernel_used ((i i64)) -> i64 (return (call-leaf kernel i (offsetof Kernel used))))
(def jag_kernel_name ((i i64)) -> i64 (return (call-leaf kernel_at i)))

;; ---- Trace ----

(def- show ((c i64)) -> i64
  (if (= (call-leaf var (offsetof Vars print)) 0) (return 0))
  (call-leaf st8 (call-leaf var (offsetof Vars out_at)) c)
  (return (call-leaf c_write 1 (call-leaf var (offsetof Vars out_at)) 1)))
(def- put_char ((c i64)) -> i64
  (if (!= (call-leaf var (offsetof Vars quiet)) 0) (return 0))
  (call-leaf fold (offsetof Vars trace) c)
  (return (call-leaf show c)))
;; Adds the C string s, a literal, an unsigned decimal, a hexadecimal number, and a pointer as glibc prints it.
(def jag_text ((s i64)) -> i64
  (let ((c i64 (call-leaf ld8 s)))
    (while (!= c 0) (call-leaf put_char c) (set! s (+ s 1)) (set! c (call-leaf ld8 s)))
    (return 0)))
(def- lit ((s (slice u8))) -> i64
  (let ((i i64 0)) (while (< i (len s)) (call-leaf put_char (at s i)) (set! i (+ i 1))) (return 0)))
(def- dec ((v i64)) -> i64
  (let ((p i64 1))
    (while (u<= p (udiv v 10)) (set! p (* p 10)))
    (while (!= p 0) (call-leaf put_char (+ 48 (urem (udiv v p) 10))) (set! p (udiv p 10)))
    (return 0)))
(def- hex ((v i64)) -> i64
  (let ((i i64 0) (d i64 0))
    (while (and (< i 60) (!= (shr v (+ i 4)) 0)) (set! i (+ i 4)))
    (while (>= i 0)
      (set! d (bit-and (shr v i) 15))
      (call-leaf put_char (+ d (if (< d 10) 48 87)))
      (set! i (- i 4)))
    (return 0)))
(def- pointer ((p i64)) -> i64
  (if (= p 0) (progn (call-leaf lit (bytes "(nil)")) (return 0)))
  (call-leaf lit (bytes "0x"))
  (return (call-leaf hex p)))
(def- comma_dec ((v i64)) -> i64 (call-leaf put_char 44) (return (call-leaf dec v)))
(def- comma_ptr ((p i64)) -> i64
  (call-leaf put_char 44)
  (call-leaf pointer p)
  (return (call-leaf put_char 41)))

;; The same for a string of the program, and the words of a request from the verb on.
(def jag_note ((s i64)) -> i64 (return (call-leaf jag_text s)))
(def jag_request () -> i64
  (let ((i i64 3) (n i64 (call-leaf var (offsetof Vars n_tokens))) (at i64 (call-leaf var (offsetof Vars tokens))))
    (call-leaf jag_text (+ at 96))
    (while (< i n) (call-leaf put_char 32) (call-leaf jag_text (+ at (* i 48))) (set! i (+ i 1)))
    (return 0)))
(def jag_set_offset ((i i64) (v i64)) -> i64
  (return (call-leaf st32 (+ (+ (call-leaf state) (offsetof Vars offsets)) (shl i 2)) v)))

;; ---- Failures ----

;; Numbers a driver call and gives its result.
(def- step () -> i64
  (let ((n i64 (call-leaf bump (offsetof Vars calls))) (fail i64 (call-leaf var (offsetof Vars fail))))
    (return (if (or (= n fail) (and (> fail 100) (>= n (- fail 100)))) 700 0))))
;; calloc of the runtime.
(def t_calloc ((n i64) (size i64)) -> i64
  (if (= (call-leaf bump (offsetof Vars allocs)) (call-leaf var (offsetof Vars oom)))
    (progn (call-leaf st32 (call-leaf var (offsetof Vars errno_at)) 12) (return 0)))
  (return (call-leaf c_calloc n size)))

;; ---- Modules and kernels ----

(def- module_no ((m i64)) -> i64
  (let ((i i64 (- m 0xb400000000700000)))
    (call-leaf must (if (u< i 11) 1 0))
    (return i)))
(def jag_load ((out i64) (text i64) (n i64) (opts i64) (vals i64)) -> i64
  (let ((i i64 0) (log i64 0))
    (while (and (< i 11) (!= (call-leaf ld64 (call-leaf text_at i)) 0)
                (!= (call-leaf ld64 (call-leaf text_at i)) text)) (set! i (+ i 1)))
    (call-leaf must (if (< i 11) 1 0))
    (call-leaf st64 (call-leaf text_at i) text)
    (call-leaf lit (bytes " load("))
    (call-leaf dec i)
    (call-leaf comma_dec (call-leaf u32 n))
    (call-leaf put_char 41)
    (call-leaf st64 out (+ 0xb400000000700000 i))
    (if (= (call-leaf u32 n) 2)
      (progn
        (call-leaf must (if (and (= (call-leaf ld32 opts) 5) (= (call-leaf ld32 (+ opts 4)) 6)
                                 (= (call-leaf ld64 (+ vals 8)) 2048)) 1 0))
        (set! log (call-leaf ld64 vals))
        (call-leaf st64 log 0x676f6c222074696a)          ; jit "log"
        (call-leaf st8 (+ log 8) 34)
        (call-leaf st8 (+ log 9) 0)))
    (return (call-leaf step))))
(def jag_unload ((m i64)) -> i64
  (call-leaf lit (bytes " unload("))
  (call-leaf dec (call-leaf module_no m))
  (call-leaf put_char 41)
  (return 0))

;; Whether the text at p starts with a literal, and what follows the string s there, or 0 if it starts otherwise.
(def- starts ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s)) (if (!= (call-leaf ld8 (+ p i)) (at s i)) (return 0)) (set! i (+ i 1)))
    (return 1)))
(def- after ((p i64) (s i64)) -> i64
  (let ((c i64 (call-leaf ld8 s)))
    (while (!= c 0)
      (if (!= (call-leaf ld8 p) c) (return 0))
      (set! p (+ p 1))
      (set! s (+ s 1))
      (set! c (call-leaf ld8 s)))
    (return p)))
;; Size of the parameter declared at p: ".param .align A .b8 NAME[N]" has N bytes, ".param .u64 NAME" 8 and any other
;; 4.
(def- param_size ((p i64)) -> i64
  (let ((n i64 0))
    (if (= (call-leaf starts p (bytes ".param .align ")) 1)
      (progn
        (while (!= (call-leaf ld8 p) 91) (set! p (+ p 1)))
        (set! p (+ p 1))
        (while (u< (- (call-leaf ld8 p) 48) 10) (set! n (+ (* n 10) (- (call-leaf ld8 p) 48))) (set! p (+ p 1)))
        (return n)))
    (return (if (= (call-leaf starts (+ p 9) (bytes "64 ")) 1) 8 4))))
;; Reads the parameters of kernel i from ".entry NAME(...)" in the text of its module.
(def- read_params ((i i64)) -> i64
  (let ((p i64 (call-leaf ld64 (call-leaf text_at (call-leaf kernel i (offsetof Kernel module)))))
        (row i64 (call-leaf kernel_at i))
        (n i64 0) (e i64 0))
    (while (= e 0)
      (call-leaf must (if (!= (call-leaf ld8 p) 0) 1 0))
      (if (= (call-leaf starts p (bytes ".entry ")) 1) (set! e (call-leaf after (+ p 7) row)))
      (if (and (!= e 0) (!= (call-leaf ld8 e) 40)) (set! e 0))
      (set! p (+ p 1)))
    (while (!= (call-leaf ld8 e) 41)
      (if (= (call-leaf starts e (bytes ".param ")) 1)
        (progn
          (call-leaf must (if (< n 24) 1 0))
          (call-leaf st64 (+ (+ row (offsetof Kernel size)) (shl n 3)) (call-leaf param_size e))
          (set! n (+ n 1))))
      (set! e (+ e 1)))
    (return (call-leaf st64 (+ row (offsetof Kernel n)) n))))
;; Adds a kernel with this name to the table. It counts as an allocation, as it was one in the driver that the digests
;; come from, but not one that can fail.
(def- add_kernel ((i i64) (m i64) (name i64)) -> i64
  (let ((row i64 (call-leaf kernel_at i)) (n i64 0) (c i64 (call-leaf ld8 name)))
    (call-leaf must (if (and (< i 160) (!= (call-leaf bump (offsetof Vars allocs))
                                           (call-leaf var (offsetof Vars oom)))) 1 0))
    (while (!= c 0)
      (call-leaf must (if (< n 79) 1 0))
      (call-leaf st8 (+ row n) c)
      (set! n (+ n 1))
      (set! c (call-leaf ld8 (+ name n))))
    (call-leaf st64 (+ row (offsetof Kernel module)) m)
    (call-leaf set_var (offsetof Vars n_fns) (+ i 1))
    (return (call-leaf read_params i))))
(def jag_getfn ((out i64) (module i64) (name i64)) -> i64
  (let ((m i64 (call-leaf module_no module)) (i i64 0) (n i64 (call-leaf var (offsetof Vars n_fns))))
    (while (and (< i n)
                (or (!= (call-leaf kernel i (offsetof Kernel module)) m)
                    (!= (call-leaf c_int (call-leaf c_strcmp (call-leaf kernel_at i) name)) 0)))
      (set! i (+ i 1)))
    (call-leaf lit (bytes " fn("))
    (call-leaf dec m)
    (call-leaf put_char 44)
    (call-leaf jag_text name)
    (call-leaf put_char 41)
    (if (= i n) (call-leaf add_kernel i m name))
    (call-leaf st64 out (+ 0xb400000000a00000 i))
    (return (call-leaf step))))

;; Number of the kernel with this handle, and its name in the trace.
(def- kernel_no ((f i64)) -> i64
  (let ((i i64 (- f 0xb400000000a00000)))
    (call-leaf must (if (u< i (call-leaf var (offsetof Vars n_fns))) 1 0))
    (return i)))
(def- kernel_text ((i i64)) -> i64 (return (call-leaf jag_text (call-leaf kernel_at i))))
;; cuFuncSetAttribute. The program exports it under that name, which needs capital letters.
(def jag_set_attribute ((f i64) (attribute i64) (v i64)) -> i64
  (call-leaf lit (bytes " attr("))
  (call-leaf kernel_text (call-leaf kernel_no f))
  (call-leaf comma_dec (call-leaf u32 attribute))
  (call-leaf comma_dec (call-leaf u32 v))
  (call-leaf put_char 41)
  (return (call-leaf step)))

;; Digest of a parameter block. The time-bucket thresholds at the end of the 2280 bytes of the attention block come
;; from log() of the host, so the program checks them, and only whether there are any counts.
(def- block_digest ((p i64) (n i64)) -> i64
  (if (!= n 2280) (return (call-leaf jag_digest p n)))
  (let ((set i64 (call-leaf check_attention p)))
    (return (+ (call-leaf jag_digest p 224) set))))
;; Prints the words of a block that aren't zero.
(def- show_block ((p i64) (n i64)) -> i64
  (let ((i i64 0) (trace i64 (call-leaf var (offsetof Vars trace))))
    (if (= (call-leaf var (offsetof Vars print)) 0) (return 0))
    (while (< i n)
      (if (!= (call-leaf ld32 (+ p i)) 0)
        (progn (call-leaf lit (bytes " [")) (call-leaf dec i) (call-leaf lit (bytes "]="))
          (call-leaf hex (call-leaf ld32 (+ p i)))))
      (set! i (+ i 4)))
    (return (call-leaf set_var (offsetof Vars trace) trace))))
(def- dims ((a i64) (b i64) (c i64)) -> i64
  (call-leaf dec (call-leaf u32 a))
  (call-leaf comma_dec (call-leaf u32 b))
  (return (call-leaf comma_dec (call-leaf u32 c))))
;; args is an array of pointers to the parameters.
(def jag_launch
  ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (s i64) (args i64) (extra i64)) -> i64
  (let ((k i64 (call-leaf kernel_no f)) (i i64 0) (n i64 0) (size i64 0) (p i64 0))
    (call-leaf must (if (= extra 0) 1 0))
    (if (= (call-leaf var (offsetof Vars plain)) 1)
      (call-leaf st64 (+ (call-leaf kernel_at k) (offsetof Kernel used)) 1))
    (call-leaf put_char 32)
    (call-leaf kernel_text k)
    (call-leaf put_char 40)
    (call-leaf dims gx gy gz)
    (call-leaf put_char 47)
    (call-leaf dims bx by bz)
    (call-leaf lit (bytes " sm="))
    (call-leaf dec (call-leaf u32 shared))
    (call-leaf lit (bytes " s="))
    (call-leaf pointer s)
    (set! n (call-leaf kernel k (offsetof Kernel n)))
    (while (< i n)
      (set! size (call-leaf kernel k (+ (offsetof Kernel size) (shl i 3))))
      (set! p (call-leaf ld64 (+ args (shl i 3))))
      (call-leaf put_char 32)
      (call-leaf hex (cond ((> size 8) (call-leaf block_digest p size)) ((= size 8) (call-leaf ld64 p))
                           (else (call-leaf ld32 p))))
      (if (> size 8) (call-leaf show_block p size))
      (set! i (+ i 1)))
    (call-leaf put_char 41)
    (return (call-leaf step))))

;; ---- Memory and streams ----

(def jag_set32 ((p i64) (v i64) (n i64) (s i64)) -> i64
  (call-leaf lit (bytes " m32("))
  (call-leaf hex p)
  (call-leaf comma_dec (call-leaf u32 v))
  (call-leaf comma_dec n)
  (call-leaf comma_ptr s)
  (return (call-leaf step)))
(def jag_alloc ((out i64) (n i64)) -> i64
  (call-leaf lit (bytes " alloc("))
  (call-leaf dec n)
  (call-leaf put_char 41)
  (call-leaf st64 out 0)
  (if (!= (call-leaf step) 0) (return 700))
  (return (call-leaf st64 out (call-leaf set_var (offsetof Vars next)
                                         (+ (call-leaf var (offsetof Vars next)) 0x10000000)))))
(def jag_free ((p i64)) -> i64
  (call-leaf lit (bytes " free("))
  (call-leaf hex p)
  (call-leaf put_char 41)
  (return 0))
(def jag_sync ((s i64)) -> i64
  (call-leaf lit (bytes " sync("))
  (call-leaf pointer s)
  (call-leaf put_char 41)
  (return (call-leaf step)))
(def jag_copy ((to i64) (from i64) (n i64) (s i64)) -> i64
  (call-leaf lit (bytes " d2d("))
  (call-leaf hex to)
  (call-leaf put_char 44)
  (call-leaf hex from)
  (call-leaf comma_dec n)
  (call-leaf comma_ptr s)
  (return (call-leaf step)))
(def- offset_at ((k i64)) -> i64 (return (call-leaf ld32 (+ (+ (call-leaf state) (offsetof Vars offsets)) (shl k 2)))))
;; A download gives the four offsets of the first or second jagged side, and zeros behind them.
(def jag_download ((to i64) (from i64) (n i64)) -> i64
  (let ((i i64 0) (side i64 (if (= (bit-and from 0xfffffff) 0) 0 4)) (v i64 0))
    (call-leaf lit (bytes " d2h("))
    (call-leaf hex from)
    (call-leaf comma_dec n)
    (call-leaf put_char 41)
    (while (< i n)
      (set! v (if (< i 16) (call-leaf offset_at (+ side (shr i 2))) 0))
      (call-leaf st8 (+ to i) (bit-and (shr v (shl (bit-and i 3) 3)) 255))
      (set! i (+ i 1)))
    (return (call-leaf step))))
(def jag_attribute ((out i64) (attribute i64) (device i64)) -> i64
  (let ((a i64 (call-leaf c_int attribute)) (cc i64 (call-leaf var (offsetof Vars cc))))
    (call-leaf lit (bytes " devattr("))
    (call-leaf dec (call-leaf u32 a))
    (call-leaf put_char 41)
    (call-leaf st32 out (cond ((= a 97) (call-leaf var (offsetof Vars optin)))
                              ((= a 16) (call-leaf var (offsetof Vars sms)))
                              ((= a 75) (udiv cc 10)) (else (urem cc 10))))
    (return (call-leaf step))))
