;;; A strict stand-in for libcuda.so.1, for the SwishLN codec probe (swishln_codec_probe.aln) on a host without a GPU. Its
;;; numbers say nothing about a GPU.
;;;
;;; No handle or device address is a host address. All of them lie above a base, 0x4000, or 0xb400000000010000 when the
;;; environment has STRICT_LIBCUDA_TAG: the top byte 0xb4 is what tagged addresses on ARM64 have. Every bit of one must come
;;; back while it is live. A call that breaks a rule returns 400, CUDA's status for a bad handle, and says why on stderr.
;;; The last release of the context prints a report line and forgets everything.
;;;
;;; The four kernels that the probe launches move bytes, so that a wrong address, length or argument shows in its files.
;;; Functions that take no handle come from ext/ml/mock_libcuda.c, against which the suite links this library.

;; A slice is two C arguments, its address and its length. getenv ignores the second one.
(extern-leaf c-write "write" ((fd i64) (text (slice u8) :borrowed)) -> i64)
(extern-leaf c-getenv "getenv" ((name (slice u8) :borrowed)) -> i64)
(const-cstr tag-switch "STRICT_LIBCUDA_TAG")

;; Lowest address, the context that is current (0 for none), and how often it is retained.
(static-i64 base 0)
(static-i64 current 0)
(static-i64 retained 0)
;; Streams, events and modules made, and the live ones as bits. Numbers are never used again. A stream is busy from its first
;; work until someone waits for it.
(static-i64 streams 0)
(static-i64 streams-live 0)
(static-i64 streams-busy 0)
(static-i64 events 0)
(static-i64 events-live 0)
(static-i64 modules 0)
(static-i64 modules-live 0)
;; The kernels that each module declares, as bits.
(static-buf declared 64)
;; Device blocks: place in the arena and size of each, 0 once it is freed.
(static-buf arena 2097152 :align 16)
(const-ptr-table Places ((static-addr arena)))
(static-buf blocks 1024 :align 8)
(static-i64 blocks-made 0)
(static-i64 arena-used 0)
;; Launches, refused calls, and a hash of all calls that does not depend on the base.
(static-i64 launches 0)
(static-i64 refused 0)
(static-i64 trace 0)

;; ---- Host memory by address ----

(def- words ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- halves ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- chars ((p i64)) -> (values (ptr u8 mut) i64) (return (values p 0)))
(def- ld64 ((p i64)) -> i64 (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf words p) (return (ptr-load-u64 a z))))
(def- ld32 ((p i64)) -> i64 (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf halves p) (return (ptr-load-u32 a z))))
(def- ld8 ((p i64)) -> i64 (let-mv ((a (ptr u8 mut)) (z i64)) (call-leaf chars p) (return (ptr-load-u8 a z))))
(def- st64 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u64 mut)) (z i64)) (call-leaf words p) (ptr-put-u64! a z v) (return 0)))
(def- st32 ((p i64) (v i64)) -> i64
  (let-mv ((a (ptr u32 mut)) (z i64)) (call-leaf halves p) (ptr-put-u32! a z v) (return 0)))
(def- st8 ((p i64) (v i64)) -> i64 (let-mv ((a (ptr u8 mut)) (z i64)) (call-leaf chars p) (ptr-put-u8! a z v) (return 0)))

;; Copies n bytes. Returns 0, for success.
(def- copy ((to i64) (from i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (call-leaf st8 (+ to i) (call-leaf ld8 (+ from i))) (set! i (+ i 1)))
    (return 0)))

;; ---- Reports ----

(def- say ((text (slice u8) :borrowed)) -> i64 (return (call-leaf c-write 2 text)))
;; Prints v as a decimal number.
(def- say-number ((v i64)) -> i64
  (local-buf digits 24)
  (let ((i i64 24))
    (while (and (> i 0) (or (= i 24) (!= v 0)))
      (set! i (- i 1))
      (put! digits i (+ 48 (urem v 10)))
      (set! v (udiv v 10)))
    (if (or (< i 0) (> i 24)) (return 0))
    (let ((text (slice u8) (slice-sub digits i (- 24 i)))) (return (call-leaf say text)))))

;; Refuses a call.
(def- refuse ((why (slice u8) :borrowed)) -> i64
  (static-set! refused (+ (static-get refused) 1))
  (call-leaf say (bytes "strict libcuda stand-in: refused "))
  (call-leaf say why)
  (call-leaf say (bytes "\n"))
  (return 400))
;; Adds v to the hash. Returns 0, for success.
(def- note ((v i64)) -> i64 (static-set! trace (bit-xor (* (static-get trace) 0x100000001b3) v)) (return 0))

;; ---- Handles and device blocks ----

;; Handle n of kind kind: 1 the context, 2 a stream, 3 an event, 4 a module, 5 a kernel.
(def- handle ((kind i64) (n i64)) -> i64 (return (+ (static-get base) (+ (shl kind 32) (shl n 4)))))
;; Number below 1024 of the handle h of kind kind, or -1.
(def- number-of ((h i64) (kind i64)) -> i64
  (let ((d i64 (- h (call-leaf handle kind 0))))
    (return (if (and (>= d 0) (< d 16384) (= (bit-and d 15) 0)) (shr d 4) -1))))
;; Whether h is a handle of kind kind whose bit is set in live.
(def- live ((h i64) (kind i64) (live-bits i64)) -> i64
  (let ((n i64 (call-leaf number-of h kind)))
    (return (if (and (>= n 0) (< n 64)) (bit-and (shr live-bits n) 1) 0))))
(def- stream-ok ((s i64)) -> i64 (return (call-leaf live s 2 (static-get streams-live))))
;; Notes work on stream s. Returns 0, for success.
(def- work-on ((s i64)) -> i64
  (static-set! streams-busy (bit-or (static-get streams-busy) (shl 1 (bit-and (call-leaf number-of s 2) 63))))
  (return (call-leaf note (+ 1400 (call-leaf number-of s 2)))))
;; Whether the context is current.
(def- ready () -> i64 (return (if (and (!= (static-get current) 0) (> (static-get retained) 0)) 1 0)))

;; Host address of the n bytes at device address p, or 0. Block i lies at i MiB above the base.
(def- host ((p i64) (n i64)) -> i64
  (let* ((d i64 (- p (static-get base))) (i i64 (sar d 20)) (at i64 (bit-and d 0xfffff)))
    (if (or (< i 0) (>= i 64) (< n 1)) (return 0))
    (if (> (+ at n) (load-u64 blocks (+ (shl i 4) 8))) (return 0))
    (return (+ (table-ref Places 0) (+ (load-u64 blocks (shl i 4)) at)))))
;; The same for the n bytes from p to the end of its block, off bytes behind its start.
(def- exact ((p i64) (off i64) (n i64)) -> i64
  (let* ((d i64 (- p (static-get base))) (i i64 (sar d 20)))
    (if (or (< i 0) (>= i 64) (!= (bit-and d 0xfffff) off)) (return 0))
    (if (!= (+ off n) (load-u64 blocks (+ (shl i 4) 8))) (return 0))
    (return (call-leaf host p n))))

;; ---- Context, streams and events ----

(def cu_retain ((out i64) (dev i64)) -> i64
  (attrs (link-name "cuDevicePrimaryCtxRetain"))
  (if (= (static-get retained) 0)
    (static-set! base (if (= (call-leaf c-getenv tag-switch) 0) 0x4000 0xb400000000010000)))
  (static-set! retained (+ (static-get retained) 1))
  (call-leaf st64 out (call-leaf handle 1 0))
  (return (call-leaf note 1)))

;; Prints the report and forgets the context with all that it had.
(def- end-context () -> i64
  (call-leaf say (bytes "strict libcuda stand-in: tagged="))
  (call-leaf say-number (if (= (static-get base) 0x4000) 0 1))
  (call-leaf say (bytes " launches="))
  (call-leaf say-number (static-get launches))
  (call-leaf say (bytes " blocks="))
  (call-leaf say-number (static-get blocks-made))
  (call-leaf say (bytes " refused="))
  (call-leaf say-number (static-get refused))
  (let ((left i64 (bit-or (static-get streams-live) (bit-or (static-get events-live) (static-get modules-live)))) (i i64 0))
    (while (< i 64) (set! left (bit-or left (load-u64 blocks (+ (shl i 4) 8)))) (put-u64! blocks (+ (shl i 4) 8) 0)
           (set! i (+ i 1)))
    (call-leaf say (bytes " leaked="))
    (call-leaf say-number (if (= left 0) 0 1)))
  (call-leaf say (bytes " trace="))
  (call-leaf say-number (static-get trace))
  (call-leaf say (bytes "\n"))
  (static-set! current 0) (static-set! streams 0) (static-set! streams-live 0) (static-set! streams-busy 0)
  (static-set! events 0) (static-set! events-live 0)
  (static-set! modules 0) (static-set! modules-live 0) (static-set! blocks-made 0) (static-set! arena-used 0)
  (static-set! launches 0) (static-set! refused 0) (static-set! trace 0)
  (return 0))

(def cu_release ((dev i64)) -> i64
  (attrs (link-name "cuDevicePrimaryCtxRelease_v2"))
  (if (< (static-get retained) 1) (return (call-leaf refuse (bytes "the release of a context that nobody has"))))
  (static-set! retained (- (static-get retained) 1))
  (call-leaf note 2)
  (return (if (= (static-get retained) 0) (call-leaf end-context) 0)))

(def cu_set_current ((ctx i64)) -> i64
  (attrs (link-name "cuCtxSetCurrent"))
  (if (and (!= ctx 0) (or (!= ctx (call-leaf handle 1 0)) (= (static-get retained) 0)))
      (return (call-leaf refuse (bytes "a context"))))
  (static-set! current ctx)
  (return (call-leaf note (if (= ctx 0) 3 4))))

(def cu_stream ((out i64) (flags i64)) -> i64
  (attrs (link-name "cuStreamCreate"))
  (let ((n i64 (static-get streams)))
    (if (or (= (call-leaf ready) 0) (>= n 64)) (return (call-leaf refuse (bytes "a new stream"))))
    (static-set! streams (+ n 1))
    (static-set! streams-live (bit-or (static-get streams-live) (shl 1 n)))
    (call-leaf st64 out (call-leaf handle 2 n))
    (return (call-leaf note (+ 100 n)))))
(def cu_stream_end ((s i64)) -> i64
  (attrs (link-name "cuStreamDestroy_v2"))
  (if (= (call-leaf stream-ok s) 0) (return (call-leaf refuse (bytes "the end of a stream"))))
  (static-set! streams-live (bit-xor (static-get streams-live) (shl 1 (bit-and (call-leaf number-of s 2) 63))))
  (return (call-leaf note (+ 200 (call-leaf number-of s 2)))))
(def cu_sync ((s i64)) -> i64
  (attrs (link-name "cuStreamSynchronize"))
  (if (= (call-leaf stream-ok s) 0) (return (call-leaf refuse (bytes "a wait for a stream"))))
  (static-set! streams-busy (bit-and (static-get streams-busy) (bit-xor -1 (shl 1 (bit-and (call-leaf number-of s 2) 63)))))
  (return (call-leaf note (+ 300 (call-leaf number-of s 2)))))
(def cu_query ((s i64)) -> i64
  (attrs (link-name "cuStreamQuery"))
  (if (= (call-leaf stream-ok s) 0) (return (call-leaf refuse (bytes "a query of a stream"))))
  (return (call-leaf note (+ 400 (call-leaf number-of s 2)))))
(def cu_capturing ((s i64) (status i64)) -> i64
  (attrs (link-name "cuStreamIsCapturing"))
  (if (= (call-leaf stream-ok s) 0) (return (call-leaf refuse (bytes "the capture status of a stream"))))
  (call-leaf st32 status 0)
  (return (call-leaf note (+ 500 (call-leaf number-of s 2)))))

(def cu_event ((out i64) (flags i64)) -> i64
  (attrs (link-name "cuEventCreate"))
  (let ((n i64 (static-get events)))
    (if (or (= (call-leaf ready) 0) (>= n 64)) (return (call-leaf refuse (bytes "a new event"))))
    (static-set! events (+ n 1))
    (static-set! events-live (bit-or (static-get events-live) (shl 1 n)))
    (call-leaf st64 out (call-leaf handle 3 n))
    (return (call-leaf note (+ 600 n)))))
(def cu_event_end ((e i64)) -> i64
  (attrs (link-name "cuEventDestroy_v2"))
  (if (= (call-leaf live e 3 (static-get events-live)) 0) (return (call-leaf refuse (bytes "the end of an event"))))
  (static-set! events-live (bit-xor (static-get events-live) (shl 1 (bit-and (call-leaf number-of e 3) 63))))
  (return (call-leaf note (+ 700 (call-leaf number-of e 3)))))

;; ---- Memory ----

;; New blocks hold 0xa5 bytes, which no input of the probe has everywhere.
(def cu_alloc ((out i64) (n i64)) -> i64
  (attrs (link-name "cuMemAlloc_v2"))
  (let ((i i64 (static-get blocks-made)) (at i64 (static-get arena-used)) (j i64 0))
    (if (or (= (call-leaf ready) 0) (< i 0) (>= i 64) (< n 1) (> n 1048576) (> (+ at n) 2097152))
        (return (call-leaf refuse (bytes "an allocation"))))
    (put-u64! blocks (shl i 4) at)
    (put-u64! blocks (+ (shl i 4) 8) n)
    (static-set! blocks-made (+ i 1))
    (static-set! arena-used (+ at (bit-and (+ n 15) -16)))
    (while (< j n) (call-leaf st8 (+ (table-ref Places 0) (+ at j)) 0xa5) (set! j (+ j 1)))
    (call-leaf st64 out (+ (static-get base) (shl i 20)))
    (return (call-leaf note (+ 1000 n)))))
(def cu_free ((p i64)) -> i64
  (attrs (link-name "cuMemFree_v2"))
  (let* ((d i64 (- p (static-get base))) (i i64 (sar d 20)))
    (if (or (= (call-leaf ready) 0) (!= (bit-and d 0xfffff) 0) (= (call-leaf host p 1) 0) (< i 0) (>= i 64))
        (return (call-leaf refuse (bytes "a free"))))
    (put-u64! blocks (+ (shl i 4) 8) 0)
    (return (call-leaf note (+ 800 i)))))

(def cu_upload ((to i64) (from i64) (n i64)) -> i64
  (attrs (link-name "cuMemcpyHtoD_v2"))
  (let ((h i64 (call-leaf host to n)))
    (if (or (= (call-leaf ready) 0) (= h 0) (= from 0)) (return (call-leaf refuse (bytes "a copy to the device"))))
    (call-leaf note (+ 0x10000000 (- to (static-get base))))
    (call-leaf note n)
    (return (call-leaf copy h from n))))
(def cu_download ((to i64) (from i64) (n i64)) -> i64
  (attrs (link-name "cuMemcpyDtoH_v2"))
  (let ((h i64 (call-leaf host from n)))
    (if (or (= (call-leaf ready) 0) (= h 0) (= to 0)) (return (call-leaf refuse (bytes "a copy to the host"))))
    (if (!= (static-get streams-busy) 0)
        (return (call-leaf refuse (bytes "a copy to the host before a wait for every stream"))))
    (call-leaf note (+ 0x20000000 (- from (static-get base))))
    (call-leaf note n)
    (return (call-leaf copy to h n))))
(def cu_move ((to i64) (from i64) (n i64) (s i64)) -> i64
  (attrs (link-name "cuMemcpyDtoDAsync_v2"))
  (let ((d i64 (call-leaf host to n)) (h i64 (call-leaf host from n)))
    (if (or (= (call-leaf stream-ok s) 0) (= d 0) (= h 0)) (return (call-leaf refuse (bytes "a copy on the device"))))
    (call-leaf work-on s)
    (call-leaf note (+ 0x30000000 (- to (static-get base))))
    (call-leaf note (- from (static-get base)))
    (call-leaf note n)
    (return (call-leaf copy d h n))))

;; ---- Modules ----

;; Length of name when the text at p starts with it, else 0.
(def- starts ((p i64) (name (slice u8) :borrowed)) -> i64
  (let ((i i64 0))
    (while (< i (len name))
      (if (!= (call-leaf ld8 (+ p i)) (at name i)) (return 0))
      (set! i (+ i 1)))
    (return (len name))))
;; Number of the kernel whose name is at p with the byte end behind it: 1 to 4 for those that the probe launches, else 0.
(def- kernel-at ((p i64) (end i64)) -> i64
  (let ((n i64 (call-leaf starts p (bytes "probe_sw_fp8"))))
    (if (> n 0) (return (if (= (call-leaf ld8 (+ p n)) end) 1 0)))
    (set! n (call-leaf starts p (bytes "alien_swishln_fwd_bf16_generic_sm_80")))
    (if (> n 0) (return (if (= (call-leaf ld8 (+ p n)) end) 2 0)))
    (set! n (call-leaf starts p (bytes "alien_swishln_fwd_bf16_d256_sm_80")))
    (if (> n 0) (return (if (= (call-leaf ld8 (+ p n)) end) 3 0)))
    (set! n (call-leaf starts p (bytes "alien_copy_u16")))
    (return (if (and (> n 0) (= (call-leaf ld8 (+ p n)) end)) 4 0))))

(def cu_load ((out i64) (image i64) (n i64) (keys i64) (vals i64)) -> i64
  (attrs (link-name "cuModuleLoadDataEx"))
  (let ((m i64 (static-get modules)) (p i64 image) (found i64 0))
    (if (or (= (call-leaf ready) 0) (< m 0) (>= m 64) (= image 0)) (return (call-leaf refuse (bytes "a module"))))
    (while (!= (call-leaf ld8 p) 0)
      (if (= (call-leaf ld8 p) 46)
        (if (> (call-leaf starts p (bytes ".entry ")) 0)
          (set! found (bit-or found (shl 1 (call-leaf kernel-at (+ p 7) 40))))))
      (set! p (+ p 1)))
    (put! declared m found)
    (static-set! modules (+ m 1))
    (static-set! modules-live (bit-or (static-get modules-live) (shl 1 m)))
    (call-leaf st64 out (call-leaf handle 4 m))
    (return (call-leaf note (+ 900 m)))))
(def cu_unload ((m i64)) -> i64
  (attrs (link-name "cuModuleUnload"))
  (if (= (call-leaf live m 4 (static-get modules-live)) 0) (return (call-leaf refuse (bytes "the end of a module"))))
  (static-set! modules-live (bit-xor (static-get modules-live) (shl 1 (bit-and (call-leaf number-of m 4) 63))))
  (return (call-leaf note (+ 1100 (call-leaf number-of m 4)))))
;; A kernel handle has the number of its module and of the kernel. Only the four kernels above can run.
(def cu_function ((out i64) (m i64) (name i64)) -> i64
  (attrs (link-name "cuModuleGetFunction"))
  (let ((n i64 (call-leaf number-of m 4)) (kernel i64 0))
    (if (or (= (call-leaf live m 4 (static-get modules-live)) 0) (< n 0) (>= n 64) (= name 0))
        (return (call-leaf refuse (bytes "the module of a kernel"))))
    (set! kernel (call-leaf kernel-at name 0))
    (if (= (bit-and (shr (at declared n) kernel) 1) 0) (return (call-leaf refuse (bytes "the name of a kernel"))))
    (call-leaf st64 out (call-leaf handle 5 (+ (shl n 3) kernel)))
    (return (call-leaf note (+ 1200 (+ (shl n 3) kernel))))))

;; ---- Launches ----

;; Argument i: args has the address of a cell for each one.
(def- arg64 ((args i64) (i i64)) -> i64 (return (call-leaf ld64 (call-leaf ld64 (+ args (shl i 3))))))
(def- arg32 ((args i64) (i i64)) -> i64 (return (call-leaf ld32 (call-leaf ld64 (+ args (shl i 3))))))
;; Whether the 64-bit arguments i to j - 1 are 0.
(def- nulls ((args i64) (i i64) (j i64)) -> i64
  (while (< i j) (if (!= (call-leaf arg64 args i) 0) (return 0)) (set! i (+ i 1)))
  (return 1))
;; Whether the last four arguments of a SwishLN kernel are eps = 1e-5, inverse scale 1, mode 0 and no F32 output.
(def- scalars ((args i64) (i i64)) -> i64
  (return (if (and (= (call-leaf arg32 args i) 0x3727c5ac) (= (call-leaf arg32 args (+ i 1)) 0x3f800000)
                   (= (call-leaf arg32 args (+ i 2)) 0) (= (call-leaf arg32 args (+ i 3)) 0)) 1 0)))

;; probe_sw_fp8: in, e4, e5, n. Gives bytes 3 and 2 of each input word instead of its codes.
(def- run-codec ((args i64) (gx i64)) -> i64
  (let* ((n i64 (call-leaf arg64 args 3)) (in i64 (call-leaf exact (call-leaf arg64 args 0) 0 (shl n 2)))
         (e4 i64 (call-leaf exact (call-leaf arg64 args 1) 0 n)) (e5 i64 (call-leaf exact (call-leaf arg64 args 2) 0 n))
         (i i64 0))
    (if (or (= in 0) (= e4 0) (= e5 0) (= e4 e5) (!= gx (udiv (+ n 255) 256)))
        (return (call-leaf refuse (bytes "the arguments of probe_sw_fp8"))))
    (while (< i n)
      (call-leaf st8 (+ e4 i) (call-leaf ld8 (+ in (+ (shl i 2) 3))))
      (call-leaf st8 (+ e5 i) (call-leaf ld8 (+ in (+ (shl i 2) 2))))
      (set! i (+ i 1)))
    (return 0)))
;; The generic SwishLN kernel on 4 rows of 256 BF16 values, 2 bytes behind the start of both blocks. Copies them.
(def- run-generic ((args i64) (gx i64)) -> i64
  (let ((x i64 (call-leaf exact (call-leaf arg64 args 0) 2 2048)) (y i64 (call-leaf exact (call-leaf arg64 args 5) 2 2050)))
    (if (or (= x 0) (= y 0) (= (call-leaf nulls args 1 5) 0) (= (call-leaf nulls args 6 11) 0)
            (!= (call-leaf arg64 args 11) 4)
            (!= (call-leaf arg64 args 12) 256) (= (call-leaf scalars args 13) 0) (!= gx 4))
      (return (call-leaf refuse (bytes "the arguments of the generic SwishLN kernel"))))
    (return (call-leaf copy y x 2048))))
;; The SwishLN kernel for 256 columns with -7 rows, which has nothing to do.
(def- run-fast ((args i64) (gx i64)) -> i64
  (if (or (= (call-leaf exact (call-leaf arg64 args 0) 2 2048) 0) (= (call-leaf exact (call-leaf arg64 args 5) 0 512) 0)
          (= (call-leaf nulls args 1 5) 0) (= (call-leaf nulls args 6 11) 0) (!= (call-leaf arg64 args 11) -7)
          (= (call-leaf scalars args 12) 0)
          (!= gx 1))
    (return (call-leaf refuse (bytes "the arguments of the SwishLN kernel for 256 columns"))))
  (return 0))
;; alien_copy_u16: in, out, n. Copies n halfwords.
(def- run-copy ((args i64)) -> i64
  (let* ((n i64 (call-leaf arg64 args 2)) (small i64 (if (and (> n 0) (< n 524288)) n 0))
         (from i64 (call-leaf host (call-leaf arg64 args 0) (shl small 1)))
         (to i64 (call-leaf host (call-leaf arg64 args 1) (shl small 1))))
    (if (or (= from 0) (= to 0)) (return (call-leaf refuse (bytes "the arguments of alien_copy_u16"))))
    (call-leaf note (- (call-leaf arg64 args 0) (static-get base)))
    (call-leaf note (- (call-leaf arg64 args 1) (static-get base)))
    (call-leaf note n)
    (return (call-leaf copy to from (shl n 1)))))

(def cu_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (s i64) (args i64) (extra i64))
     -> i64
  (attrs (link-name "cuLaunchKernel"))
  (let* ((n i64 (call-leaf number-of f 5)) (kernel i64 (bit-and n 7)) (x i64 (bit-and gx 0xffffffff)))
    (if (or (= (call-leaf ready) 0) (< n 0)
            (= (call-leaf live (call-leaf handle 4 (sar n 3)) 4 (static-get modules-live)) 0))
      (return (call-leaf refuse (bytes "a kernel"))))
    (if (or (= (call-leaf stream-ok s) 0) (= args 0) (!= extra 0))
        (return (call-leaf refuse (bytes "the stream or arguments of a launch"))))
    (if (or (!= (bit-and gy 0xffffffff) 1) (!= (bit-and gz 0xffffffff) 1) (!= (bit-and bx 0xffffffff) 256)
            (!= (bit-and by 0xffffffff) 1)
            (!= (bit-and bz 0xffffffff) 1) (!= (bit-and shared 0xffffffff) 0))
      (return (call-leaf refuse (bytes "the shape of a launch"))))
    (static-set! launches (+ (static-get launches) 1))
    (call-leaf work-on s)
    (call-leaf note (+ 1300 kernel))
    (call-leaf note x)
    (cond ((= kernel 1) (return (call-leaf run-codec args x)))
          ((= kernel 2) (return (call-leaf run-generic args x)))
          ((= kernel 3) (return (call-leaf run-fast args x)))
          ((= kernel 4) (return (call-leaf run-copy args))))
    (return (call-leaf refuse (bytes "a kernel that the probe has no use for")))))
