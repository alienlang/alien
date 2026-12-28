;;; Strict libcuda.so.1 stand-in for the AlienMoE engine. It loads real PTX only, resolves only the names that a module
;;; declares, and checks every attribute, launch and tensor map. A refused call counts and says why on stderr.
;;;
;;; No handle or device address can be dereferenced: device memory is host memory moved up by 2^48, and all other handles
;;; lie above 2^49. So a launch that passes the address of a cell instead of its value is refused, and host code that
;;; touches device memory crashes. The build gives the driver functions their exact C names.

(extern-leaf c_write "write" ((fd i64) (text i64) (n i64)) -> i64)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_memalign "aligned_alloc" ((align i64) (n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memset "memset" ((d i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)

;; Devices 0 to 3 are an H100, an A100, a 9.1 part and one that is too old.
(static-data sm-major (array u32 4) (9 8 9 7) :ro)
(static-data sm-minor (array u32 4) (0 0 1 5) :ro)
(static-buf retained 32 :align 8)
(static-buf released 32 :align 8)

;; Failures to inject: a status that stays on, or a one-shot.
(static-i64 fail-init 0)
(static-i64 fail-memset 0)
(static-i64 fail-sync 0)
(static-i64 fail-stream 0)
(static-i64 fail-ctx-sync 0)
(static-i64 fail-get-ctx 0)
(static-i64 fail-set-to 0)

;; What the driver has seen.
(static-i64 refused 0)
(static-i64 set-hits 0)
(static-i64 sm-queries 0)
(static-i64 stream-syncs 0)
(static-i64 ctx-syncs 0)
(static-i64 live-dev 0)
(static-i64 live-host 0)
(static-i64 tensor-maps 0)
(static-i64 carveouts 0)
(static-i64 sm90-launches 0)
(static-i64 b1-launches 0)
(static-i64 shared-launches 0)
(static-i64 quant-launches 0)
(static-i64 pack-launches 0)
(static-i64 gate-up-splits 0)
(static-i64 swiglu-splits 0)
(static-i64 down-splits 0)
(static-i64 down-reduce-splits 0)

(static-i64 context 0)
(static-i64 device 0)
(static-i64 depth 0)
(static-buf context-stack 256 :align 8)

;; Handle tables: the context of each stream, whether each event lives, and base and size of each device block. A tensor
;; of the test is only a range of addresses, up to tensor-end.
(static-buf streams 512 :align 8)
(static-buf events 512 :align 8)
(static-buf blocks 2048 :align 8)
(static-i64 tensor-end 0)

;; A kernel: its library, .shared bytes, .reqntid, parameters, which of them are tensor maps or 64-bit words, and the
;; opt-in to dynamic shared memory on each device. The name has 80 bytes of its own. maps and words have a bit for each
;; parameter, so a kernel has at most 64 of them.
(struct-layout Kernel
  (library i64) (smem i64) (reqntid i64) (params i64) (maps i64) (words i64)
  (opt0 i64) (opt1 i64) (opt2 i64) (opt3 i64))
(static-buf kernels 10240 :align 8)
(static-buf names 10240 :align 8)
(static-buf line 128 :align 8)
(const-ptr-table buffers ((static-addr names) (static-addr line)))
(static-i64 kernel-count 0)
(static-i64 library-count 0)

;; ---- Memory by address, and C arguments ----

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- ld64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- ld32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
(def- ld8 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))
;; Stores a result and returns CUDA_SUCCESS.
(def- give64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
(def- give32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))

;; An int and an unsigned argument. Callers leave the upper half of the register undefined.
(def- int32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))
(def- uint32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

;; Writes at most 128 bytes of text to stderr.
(def- say ((text (slice u8))) -> i64
  (let ((i i64 0))
    (while (and (< i (len text)) (< i 128)) (put! line i (at text i)) (set! i (+ i 1)))
    (return (call-leaf c_write 2 (table-ref buffers 1) i))))
;; Counts a refused call, says why, and returns the status rc.
(def- refuse ((why (slice u8)) (rc i64)) -> i64
  (static-set! refused (+ (static-get refused) 1))
  (call-leaf say (bytes "MOCK_CUDA REJECT: "))
  (call-leaf say why)
  (call-leaf say (bytes "\n"))
  (return rc))

;; Handle number i of a kind: 1 a library, 2 a kernel, 3 a stream, 4 an event, 5 a tensor.
(def- handle ((kind i64) (i i64)) -> i64 (return (+ (shl kind 49) (shl (+ i 1) 6))))
;; Number of a handle of that kind below count, or -1.
(def- number ((kind i64) (h i64) (count i64)) -> i64
  (let ((i i64 (- (shr (- h (shl kind 49)) 6) 1)))
    (return (if (and (>= i 0) (< i count) (= (call-leaf handle kind i) h)) i -1))))

;; ---- PTX text ----

;; First place of pat in text between i and end, or -1.
(def- find ((text (slice u8)) (i i64) (end i64) (pat (slice u8))) -> i64
  (while (<= (+ i (len pat)) end)
    (if (= (at text i) (at pat 0))
      (if (= (slice-memcmp text i pat 0 (len pat)) 0) (return i)))
    (set! i (+ i 1)))
  (return -1))

;; The decimal number at i, after any spaces.
(def- decimal ((text (slice u8)) (i i64)) -> i64
  (let ((v i64 0))
    (while (= (at text i) 32) (set! i (+ i 1)))
    (while (and (>= (at text i) 48) (<= (at text i) 57))
      (set! v (+ (* v 10) (- (at text i) 48)))
      (set! i (+ i 1)))
    (return v)))

;; Number of the kernel of library lib with the n-byte name at i in text, or -1.
(def- kernel_named ((text (slice u8)) (i i64) (n i64) (lib i64)) -> i64
  (let ((k i64 0))
    (if (or (< n 0) (> n 79)) (return -1))
    (while (and (< k (static-get kernel-count)) (< k 128))
      (if (and (= (field-get Kernel library kernels (* k 80)) lib) (= (at names (+ (* k 80) n)) 0))
        (if (= (slice-memcmp names (* k 80) text i n) 0) (return k)))
      (set! k (+ k 1)))
    (return -1)))

;; Records the parameters of kernel k that are declared from i to end, or returns -1 for more than 64. It takes every .u64
;; parameter for a device address, so a kernel that gets a plain 64-bit number that way needs a change here.
(def- read_params ((text (slice u8)) (i i64) (end i64) (k i64)) -> i64
  (let ((n i64 0) (maps i64 0) (words i64 0) (q i64 (call-leaf find text i end (bytes ".param "))))
    (while (>= q 0)
      (if (> n 63) (return -1))
      (if (= (call-leaf find text q (+ q 21) (bytes ".param .align 64 .b8 ")) q) (set! maps (bit-or maps (shl 1 n))))
      (if (= (call-leaf find text q (+ q 12) (bytes ".param .u64 ")) q) (set! words (bit-or words (shl 1 n))))
      (set! n (+ n 1))
      (set! q (call-leaf find text (+ q 7) end (bytes ".param "))))
    (field-put! Kernel params kernels (* k 80) n)
    (field-put! Kernel maps kernels (* k 80) maps)
    (field-put! Kernel words kernels (* k 80) words)
    (return n)))

;; Bytes of the .shared arrays declared from i to end.
(def- shared_bytes ((text (slice u8)) (i i64) (end i64)) -> i64
  (let ((sum i64 0) (q i64 (call-leaf find text i end (bytes ".shared "))) (b i64 0))
    (while (>= q 0)
      (set! b (call-leaf find text q end (bytes "[")))
      (if (>= b 0) (set! sum (+ sum (call-leaf decimal text (+ b 1)))))
      (set! q (call-leaf find text (+ q 8) end (bytes ".shared "))))
    (return sum)))

;; Records the kernel whose name starts at i. Returns where its body ends, -1 for text that is no whole entry, or -2 for a
;; kernel with too many parameters.
(def- read_entry ((text (slice u8)) (i i64) (lib i64)) -> i64
  (let* ((k i64 (static-get kernel-count)) (open i64 (call-leaf find text i (len text) (bytes "("))) (n i64 (- open i))
         (close i64 (if (< open 0) -1 (call-leaf find text open (len text) (bytes ")"))))
         (body i64 (if (< close 0) -1 (call-leaf find text close (len text) (bytes "{"))))
         (end i64 (if (< body 0) -1 (call-leaf find text body (len text) (bytes "}"))))
         (req i64 0) (j i64 0))
    (while (and (> n 0) (<= (at text (- (+ i n) 1)) 32)) (set! n (- n 1)))
    (if (or (< end 0) (> n 79) (>= k 128)) (return -1))
    (if (>= (call-leaf kernel_named text i n lib) 0) (return end))
    (if (< (call-leaf read_params text open close k) 0) (return -2))
    (while (< j n)
      (put! names (+ (* k 80) j) (at text (+ i j)))
      (set! j (+ j 1)))
    (static-set! kernel-count (+ k 1))
    (field-put! Kernel library kernels (* k 80) lib)
    (set! req (call-leaf find text close body (bytes ".reqntid ")))
    (field-put! Kernel reqntid kernels (* k 80) (if (< req 0) 0 (call-leaf decimal text (+ req 9))))
    (field-put! Kernel smem kernels (* k 80) (call-leaf shared_bytes text body end))
    (return end)))

;; ---- Controls and counters ----

;; Sets failure k to v.
(def moe_mock_fail ((k i64) (v i64)) -> i64
  (cond ((= k 0) (static-set! fail-init v)) ((= k 1) (static-set! fail-memset v)) ((= k 2) (static-set! fail-sync v))
        ((= k 3) (static-set! fail-stream v)) ((= k 4) (static-set! fail-ctx-sync v))
        ((= k 5) (static-set! fail-get-ctx v)) (else (static-set! fail-set-to v)))
  (return 0))

;; Counter k.
(def moe_mock_count ((k i64)) -> i64
  (return
    (cond ((= k 0) (static-get refused)) ((= k 1) (static-get set-hits)) ((= k 2) (static-get sm-queries))
          ((= k 3) (static-get stream-syncs)) ((= k 4) (static-get ctx-syncs)) ((= k 5) (static-get live-dev))
          ((= k 6) (static-get live-host)) ((= k 7) (static-get tensor-maps)) ((= k 8) (static-get carveouts))
          ((= k 9) (static-get sm90-launches)) ((= k 10) (static-get b1-launches))
          ((= k 11) (static-get shared-launches)) ((= k 12) (static-get quant-launches))
          ((= k 13) (static-get pack-launches)) ((= k 14) (static-get gate-up-splits))
          ((= k 15) (static-get swiglu-splits)) ((= k 16) (static-get down-splits))
          (else (static-get down-reduce-splits)))))

(def moe_mock_retains ((d i64)) -> i64 (return (load-u64 retained (shl d 3))))
(def moe_mock_releases ((d i64)) -> i64 (return (load-u64 released (shl d 3))))
(def moe_mock_context () -> i64 (return (static-get context)))
(def moe_mock_bind ((c i64) (d i64)) -> i64 (static-set! context c) (static-set! device d) (return 0))

;; Address of a new tensor of n bytes on the device.
(def moe_mock_tensor ((n i64)) -> i64
  (if (= (static-get tensor-end) 0) (static-set! tensor-end (call-leaf handle 5 3)))
  (let ((p i64 (static-get tensor-end)))
    (static-set! tensor-end (+ p (bit-and (+ n 511) -256)))
    (return p)))

;; ---- Devices and contexts ----

;; Primary context of device d.
(def moe_mock_primary ((d i64)) -> i64 (return (+ 0x2000 (shl d 8))))
(def- bad_device ((d i64)) -> i64 (return (if (or (< d 0) (> d 3)) 1 0)))
;; Makes c current. A context that is no primary one counts as device 0.
(def- bind ((c i64)) -> i64
  (static-set! context c)
  (if (!= c 0) (static-set! device (if (and (>= c 0x2000) (< c 0x2400)) (shr (- c 0x2000) 8) 0)))
  (return 0))

(def cuinit ((flags i64)) -> i64 (return (if (= (static-get fail-init) 0) 0 3)))
(def cudrivergetversion ((v i64)) -> i64 (return (call-leaf give32 v 12080)))
(def cudevicegetcount ((n i64)) -> i64 (return (call-leaf give32 n 4)))
(def cudeviceget ((d i64) (ordinal i64)) -> i64
  (let ((o i64 (call-leaf int32 ordinal)))
    (if (= (call-leaf bad_device o) 1) (return 101))
    (return (call-leaf give32 d o))))
(def cudevicegetattribute ((v i64) (attr i64) (dev i64)) -> i64
  (let ((a i64 (call-leaf int32 attr)) (d i64 (call-leaf int32 dev)))
    (if (or (< d 0) (> d 3)) (return 101))
    (if (= a 16) (static-set! sm-queries (+ (static-get sm-queries) 1)))
    (return (call-leaf give32 v (cond ((= a 75) (table-ref sm-major d)) ((= a 76) (table-ref sm-minor d)) (else 108))))))
(def cudeviceprimaryctxretain ((c i64) (dev i64)) -> i64
  (let ((d i64 (call-leaf int32 dev)))
    (if (= (call-leaf bad_device d) 1) (return 101))
    (put-u64! retained (shl d 3) (+ (load-u64 retained (shl d 3)) 1))
    (return (call-leaf give64 c (call-leaf moe_mock_primary d)))))
(def cudeviceprimaryctxrelease_v2 ((dev i64)) -> i64
  (let ((d i64 (call-leaf int32 dev)))
    (if (= (call-leaf bad_device d) 1) (return 101))
    (put-u64! released (shl d 3) (+ (load-u64 released (shl d 3)) 1))
    (return 0)))

(def cuctxgetcurrent ((c i64)) -> i64
  (if (= (static-get fail-get-ctx) 0) (return (call-leaf give64 c (static-get context))))
  (static-set! fail-get-ctx 0)
  (call-leaf give64 c 0)
  (return 999))
(def cuctxsetcurrent ((c i64)) -> i64
  (if (or (= (static-get fail-set-to) 0) (!= c (static-get fail-set-to))) (return (call-leaf bind c)))
  (static-set! fail-set-to 0)
  (static-set! set-hits (+ (static-get set-hits) 1))
  (return 999))
(def cuctxpushcurrent_v2 ((c i64)) -> i64
  (let ((n i64 (static-get depth)))
    (if (or (< n 0) (> n 31)) (return (call-leaf refuse (bytes "cuCtxPushCurrent: stack full") 2)))
    (put-u64! context-stack (shl n 3) (static-get context))
    (static-set! depth (+ n 1))
    (return (call-leaf bind c))))
(def cuctxpopcurrent_v2 ((out i64)) -> i64
  (let ((n i64 (- (static-get depth) 1)))
    (if (!= out 0) (call-leaf give64 out (static-get context)))
    (if (or (< n 0) (> n 31)) (return (call-leaf refuse (bytes "cuCtxPopCurrent: empty stack") 201)))
    (static-set! depth n)
    (return (call-leaf bind (load-u64 context-stack (shl n 3))))))
(def cuctxgetdevice ((d i64)) -> i64
  (if (= (static-get context) 0) (return 201))
  (return (call-leaf give32 d (static-get device))))
(def cuctxgetid ((c i64) (id i64)) -> i64 (return (call-leaf give64 id (if (= c 0) (static-get context) c))))
(def cuctxsynchronize () -> i64
  (static-set! ctx-syncs (+ (static-get ctx-syncs) 1))
  (return (if (= (static-get fail-ctx-sync) 0) 0 700)))

;; ---- Streams and events ----

;; A stream that no context of this driver owns.
(def moe_mock_foreign () -> i64 (return 0x999000))
;; Context of stream s, or -1 for an unknown one. Handles 0 to 2 stand for the default stream of the current context.
(def- stream_context ((s i64)) -> i64
  (if (u<= s 2) (return (static-get context)))
  (let ((i i64 (call-leaf number 3 s 64)))
    (if (or (< i 0) (> i 63)) (return -1))
    (return (- (load-u64 streams (shl i 3)) 1))))
(def- known_event ((e i64)) -> i64
  (let ((i i64 (call-leaf number 4 e 64)))
    (return (if (and (>= i 0) (< i 64)) (load-u64 events (shl i 3)) 0))))
;; First free word of a handle table, which then holds v, or -1.
(def- claim ((text (slice u8 mut) :borrowed) (v i64)) -> i64
  (let ((i i64 0))
    (while (< i (shr (len text) 3))
      (if (= (load-u64 text (shl i 3)) 0) (progn (put-u64! text (shl i 3) v) (return i)))
      (set! i (+ i 1)))
    (return -1)))

(def custreamcreate ((s i64) (flags i64)) -> i64
  (let ((i i64 (call-leaf claim streams (+ (static-get context) 1))))
    (if (< i 0) (return 2))
    (return (call-leaf give64 s (call-leaf handle 3 i)))))
(def custreamdestroy_v2 ((s i64)) -> i64
  (let ((i i64 (call-leaf number 3 s 64)))
    (if (or (< i 0) (> i 63) (= (call-leaf stream_context s) -1))
      (return (call-leaf refuse (bytes "cuStreamDestroy on unknown stream") 400)))
    (put-u64! streams (shl i 3) 0)
    (return 0)))
(def custreamgetctx ((s i64) (c i64)) -> i64
  (if (= s (call-leaf moe_mock_foreign)) (return (call-leaf give64 c 0x999000)))
  (let ((owner i64 (call-leaf stream_context s)))
    (if (= owner -1) (return (call-leaf refuse (bytes "cuStreamGetCtx on unknown stream") 400)))
    (return (call-leaf give64 c owner))))
(def custreamsynchronize ((s i64)) -> i64
  (static-set! stream-syncs (+ (static-get stream-syncs) 1))
  (if (and (!= s (call-leaf moe_mock_foreign)) (= (call-leaf stream_context s) -1))
    (return (call-leaf refuse (bytes "cuStreamSynchronize on unknown stream") 400)))
  (if (or (!= (static-get fail-sync) 0) (and (!= (static-get fail-stream) 0) (= s (static-get fail-stream)))) (return 700))
  (return 0))
(def custreamwaitevent ((s i64) (e i64) (flags i64)) -> i64
  (if (or (= (call-leaf stream_context s) -1) (= (call-leaf known_event e) 0))
    (return (call-leaf refuse (bytes "cuStreamWaitEvent on unknown stream or event") 400)))
  (return 0))
(def custreamiscapturing ((s i64) (out i64)) -> i64 (return (call-leaf give32 out 0)))
(def cueventcreate ((e i64) (flags i64)) -> i64
  (let ((i i64 (call-leaf claim events 1)))
    (if (< i 0) (return 2))
    (return (call-leaf give64 e (call-leaf handle 4 i)))))
(def cueventdestroy_v2 ((e i64)) -> i64
  (let ((i i64 (call-leaf number 4 e 64)))
    (if (or (< i 0) (> i 63) (= (call-leaf known_event e) 0))
      (return (call-leaf refuse (bytes "cuEventDestroy on unknown event") 400)))
    (put-u64! events (shl i 3) 0)
    (return 0)))
(def cueventrecord ((e i64) (s i64)) -> i64
  (if (or (= (call-leaf stream_context s) -1) (= (call-leaf known_event e) 0))
    (return (call-leaf refuse (bytes "cuEventRecord on unknown stream or event") 400)))
  (return 0))

;; ---- Memory ----

;; Host memory behind the n device bytes at p, or 0 if no block holds them all.
(def- backing ((p i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i 128)
      (let ((base i64 (load-u64 blocks (shl i 4))) (size i64 (load-u64 blocks (+ (shl i 4) 8))))
        (if (and (!= base 0) (u>= p base) (u<= n size) (u<= (- p base) (- size n))) (return (- p (shl 1 48)))))
      (set! i (+ i 1)))
    (return 0)))
;; Whether p is an address on the device: a tensor of the test or a byte of a block.
(def- on_device ((p i64)) -> i64
  (if (and (u>= p (shl 5 49)) (u< p (static-get tensor-end))) (return 1))
  (return (if (= (call-leaf backing p 1) 0) 0 1)))
;; Number of the block that starts at p, or -1.
(def- block_at ((p i64)) -> i64
  (let ((i i64 0))
    (while (< i 128)
      (if (= (load-u64 blocks (shl i 4)) p) (return i))
      (set! i (+ i 1)))
    (return -1)))

(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (let* ((i i64 (call-leaf block_at 0)) (size i64 (if (= n 0) 256 (bit-and (+ n 255) -256)))
         (p i64 (if (< i 0) 0 (call-leaf c_memalign 256 size))))
    (if (or (< i 0) (> i 127)) (return (call-leaf refuse (bytes "cuMemAlloc: all 128 blocks are in use") 2)))
    (if (= p 0) (return 2))
    (call-leaf c_memset p 0 size)
    (put-u64! blocks (shl i 4) (+ p (shl 1 48)))
    (put-u64! blocks (+ (shl i 4) 8) (if (= n 0) 256 n))
    (static-set! live-dev (+ (static-get live-dev) 1))
    (return (call-leaf give64 out (+ p (shl 1 48))))))
(def cumemfree_v2 ((p i64)) -> i64
  (if (= p 0) (return 0))
  (let ((i i64 (call-leaf block_at p)))
    (if (or (< i 0) (> i 127)) (return (call-leaf refuse (bytes "cuMemFree on unknown block") 1)))
    (put-u64! blocks (shl i 4) 0)
    (static-set! live-dev (- (static-get live-dev) 1))
    (call-leaf c_free (- p (shl 1 48)))
    (return 0)))
(def cumemhostalloc ((out i64) (n i64) (flags i64)) -> i64
  (let* ((size i64 (if (= n 0) 16 (bit-and (+ n 15) -16))) (p i64 (call-leaf c_memalign 16 size)))
    (if (= p 0) (return 2))
    (call-leaf c_memset p 0 size)
    (static-set! live-host (+ (static-get live-host) 1))
    (return (call-leaf give64 out p))))
(def cumemfreehost ((p i64)) -> i64
  (if (= p 0) (return 0))
  (static-set! live-host (- (static-get live-host) 1))
  (call-leaf c_free p)
  (return 0))
(def cumemsetd8async ((p i64) (v i64) (n i64) (s i64)) -> i64
  (if (= (call-leaf stream_context s) -1) (return (call-leaf refuse (bytes "cuMemsetD8Async on unknown stream") 400)))
  (if (!= (static-get fail-memset) 0) (return 1))
  (let ((h i64 (call-leaf backing p n)))
    (if (= h 0) (return (call-leaf refuse (bytes "cuMemsetD8Async outside a block") 1)))
    (call-leaf c_memset h v n)
    (return 0)))
(def cumemcpydtohasync_v2 ((d i64) (p i64) (n i64) (s i64)) -> i64
  (if (= (call-leaf stream_context s) -1) (return (call-leaf refuse (bytes "cuMemcpyDtoHAsync on unknown stream") 400)))
  (let ((h i64 (call-leaf backing p n)))
    (if (or (= h 0) (= d 0)) (return (call-leaf refuse (bytes "cuMemcpyDtoHAsync outside a block") 1)))
    (call-leaf c_memcpy d h n)
    (return 0)))

;; ---- Modules and kernels ----

;; Records every entry of the module text as library lib. Returns 0, or the status of the refusal.
(def- read_module ((text (slice u8)) (lib i64)) -> i64
  (let ((i i64 (call-leaf find text 0 (len text) (bytes ".visible .entry "))))
    (while (>= i 0)
      (set! i (call-leaf read_entry text (+ i 16) lib))
      (if (= i -2) (return (call-leaf refuse (bytes "cuLibraryLoadData: kernel with more than 64 parameters") 218)))
      (if (>= i 0) (set! i (call-leaf find text i (len text) (bytes ".visible .entry ")))))
    (return 0)))

;; 0 if the current device runs module t, else the status of the refusal.
(def- module_status ((text (slice u8))) -> i64
  (let ((g i64 (call-leaf find text 0 (len text) (bytes ".target "))) (d i64 (static-get device)) (sm90 i64 0))
    (if (or (!= (call-leaf find text 0 (len text) (bytes ".version ")) 0) (< g 0)
            (< (call-leaf find text 0 (len text) (bytes ".address_size 64")) 0))
      (return (call-leaf refuse (bytes "cuLibraryLoadData: not PTX") 200)))
    (if (= (call-leaf find text g (len text) (bytes ".target sm_90a")) g) (set! sm90 1)
      (if (!= (call-leaf find text g (len text) (bytes ".target sm_80")) g)
        (return (call-leaf refuse (bytes "cuLibraryLoadData: unknown .target") 200))))
    (if (= (static-get context) 0) (return (call-leaf refuse (bytes "cuLibraryLoadData: no current context") 201)))
    (if (if (= sm90 1) (or (!= (table-ref sm-major d) 9) (!= (table-ref sm-minor d) 0)) (< (table-ref sm-major d) 8))
      (return (call-leaf refuse (bytes "cuLibraryLoadData: no binary for GPU") 209)))
    (return 0)))

(def culibraryloaddata ((out i64) (code i64) (o i64) (ov i64) (on i64) (lo i64) (lv i64) (ln i64)) -> i64
  (if (= code 0) (return (call-leaf refuse (bytes "cuLibraryLoadData: not PTX") 200)))
  (let ((text (slice u8) (slice-from-addr code (call-leaf c_strlen code))))
    (let ((rc i64 (call-leaf module_status text)) (lib i64 (static-get library-count)))
      (if (!= rc 0) (return rc))
      (if (> lib 7) (return (call-leaf refuse (bytes "cuLibraryLoadData: module table full") 2)))
      (static-set! library-count (+ lib 1))
      (set! rc (call-leaf read_module text lib))
      (if (!= rc 0) (return rc))
      (return (call-leaf give64 out (call-leaf handle 1 lib))))))

(def culibrarygetkernel ((out i64) (lib i64) (name i64)) -> i64
  (let ((l i64 (call-leaf number 1 lib (static-get library-count))) (k i64 -1))
    (if (or (< l 0) (= name 0)) (return (call-leaf refuse (bytes "cuLibraryGetKernel: unknown module") 1)))
    (let ((text (slice u8) (slice-from-addr name (call-leaf c_strlen name))))
      (if (< (len text) 80) (set! k (call-leaf kernel_named text 0 (len text) l))))
    (if (< k 0) (return (call-leaf refuse (bytes "cuLibraryGetKernel: unknown kernel name") 500)))
    (return (call-leaf give64 out (call-leaf handle 2 k)))))

;; Bytes from the start of a kernel to its opt-in on device d.
(def- opt_in ((k i64) (d i64)) -> i64 (return (+ (+ (* k 80) (offsetof Kernel opt0)) (shl d 3))))

(def cukernelsetattribute ((attr i64) (value i64) (kernel i64) (dev i64)) -> i64
  (let ((a i64 (call-leaf int32 attr)) (v i64 (call-leaf int32 value)) (d i64 (call-leaf int32 dev))
        (k i64 (call-leaf number 2 kernel (static-get kernel-count))) (cap i64 166912))
    (if (or (< k 0) (< d 0) (> d 3)) (return (call-leaf refuse (bytes "cuKernelSetAttribute: bad kernel or device") 1)))
    (if (>= (table-ref sm-major d) 9) (set! cap 232448))
    (if (= a 8)
      (progn
        (if (or (< v 0) (> (+ v (field-get Kernel smem kernels (* k 80))) cap))
          (return (call-leaf refuse (bytes "cuKernelSetAttribute: shared memory above the device limit") 1)))
        (put-u64! kernels (call-leaf opt_in k d) v)
        (return 0)))
    (if (!= a 9) (return (call-leaf refuse (bytes "cuKernelSetAttribute: unknown attribute") 1)))
    (if (or (< v 0) (> v 100)) (return (call-leaf refuse (bytes "cuKernelSetAttribute: carveout outside 0 to 100") 1)))
    (if (= v 100) (static-set! carveouts (+ (static-get carveouts) 1)))
    (return 0)))

;; ---- Launches ----

;; Whether the name of kernel k has pat in it.
(def- named ((k i64) (pat (slice u8))) -> i64
  (let ((name (slice u8) (slice-from-addr (+ (table-ref buffers 0) (* k 80)) 80)))
    (return (if (< (call-leaf find name 0 80 pat) 0) 0 1))))
;; Split count of a launch: the int behind parameter i if kernel k is the one called pat, else the old count.
(def- splits ((k i64) (pat (slice u8)) (params i64) (i i64) (old i64)) -> i64
  (if (or (= (call-leaf named k pat) 0) (<= (field-get Kernel params kernels (* k 80)) i)) (return old))
  (return (call-leaf int32 (call-leaf ld32 (call-leaf ld64 (+ params (shl i 3)))))))

;; Adds an accepted launch to the counters of its family.
(def- count_launch ((k i64) (params i64)) -> i64
  (static-set! sm90-launches (+ (static-get sm90-launches) (call-leaf named k (bytes "sm90_"))))
  (static-set! b1-launches (+ (static-get b1-launches) (call-leaf named k (bytes "gemv_b1"))))
  (static-set! shared-launches (+ (static-get shared-launches) (call-leaf named k (bytes "shared_"))))
  (static-set! quant-launches (+ (static-get quant-launches) (call-leaf named k (bytes "quant_"))))
  (static-set! pack-launches (+ (static-get pack-launches) (call-leaf named k (bytes "pack_w4"))))
  (static-set! gate-up-splits
    (call-leaf splits k (bytes "amoe_sm80_gemv_b1_gate_up_kernel") params 16 (static-get gate-up-splits)))
  (static-set! swiglu-splits
    (call-leaf splits k (bytes "amoe_splitk_reduce_swiglu_kernel") params 15 (static-get swiglu-splits)))
  (static-set! down-splits
    (call-leaf splits k (bytes "amoe_sm80_gemv_b1_down_kernel") params 14 (static-get down-splits)))
  (static-set! down-reduce-splits
    (call-leaf splits k (bytes "amoe_splitk_reduce_down_kernel") params 9 (static-get down-reduce-splits)))
  (return 0))

;; Checks each parameter: params holds the addresses of their cells, a tensor map must be one that the encoder made, and
;; a 64-bit word must be null or an address on the device.
(def- params_status ((k i64) (params i64)) -> i64
  (let ((i i64 0) (cell i64 0) (n i64 (field-get Kernel params kernels (* k 80)))
        (maps i64 (field-get Kernel maps kernels (* k 80))) (words i64 (field-get Kernel words kernels (* k 80))))
    (while (< i n)
      (set! cell (call-leaf ld64 (+ params (shl i 3))))
      (if (= cell 0) (return (call-leaf refuse (bytes "cuLaunchKernel: null parameter slot") 1)))
      (if (= (bit-and (shr maps i) 1) 1)
        (if (or (!= (bit-and cell 63) 0) (!= (call-leaf ld8 cell) 0xA5) (!= (call-leaf ld8 (+ cell 127)) 0xA5))
          (return (call-leaf refuse (bytes "cuLaunchKernel: parameter is no encoded tensor map") 1))))
      (if (= (bit-and (shr words i) 1) 1)
        (if (and (!= (call-leaf ld64 cell) 0) (= (call-leaf on_device (call-leaf ld64 cell)) 0))
          (return (call-leaf refuse (bytes "cuLaunchKernel: pointer parameter is no device address") 1))))
      (set! i (+ i 1)))
    (return 0)))

;; Checks the grid, the block and the shared memory of a launch of kernel k.
(def- shape_status ((k i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (sm i64)) -> i64
  (let ((req i64 (field-get Kernel reqntid kernels (* k 80))) (opt i64 0) (d i64 (static-get device)))
    (if (or (= gx 0) (= gy 0) (= gz 0) (> gx 2147483647) (> gy 65535) (> gz 65535))
      (return (call-leaf refuse (bytes "cuLaunchKernel: invalid grid") 1)))
    (if (or (= bx 0) (= by 0) (= bz 0) (> bx 1024) (> by 1024) (> bz 64) (> (* (* bx by) bz) 1024))
      (return (call-leaf refuse (bytes "cuLaunchKernel: invalid block") 1)))
    (if (and (!= req 0) (or (!= bx req) (!= by 1) (!= bz 1)))
      (return (call-leaf refuse (bytes "cuLaunchKernel: block differs from .reqntid") 1)))
    (set! opt (load-u64 kernels (call-leaf opt_in k d)))
    (if (and (> (+ (field-get Kernel smem kernels (* k 80)) sm) 49152) (or (= opt 0) (> sm opt)))
      (return (call-leaf refuse (bytes "cuLaunchKernel: over 48 KiB of shared memory without an opt-in") 1)))
    (return 0)))

(def culaunchkernel ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (s i64)
                     (params i64) (extra i64)) -> i64
  (let ((k i64 (call-leaf number 2 f (static-get kernel-count))) (owner i64 (call-leaf stream_context s)) (rc i64 0))
    (if (or (< k 0) (= params 0)) (return (call-leaf refuse (bytes "cuLaunchKernel: bad kernel or parameters") 1)))
    (if (= (static-get context) 0) (return (call-leaf refuse (bytes "cuLaunchKernel: no current context") 201)))
    (set! rc (call-leaf shape_status k (call-leaf uint32 gx) (call-leaf uint32 gy) (call-leaf uint32 gz)
                        (call-leaf uint32 bx) (call-leaf uint32 by) (call-leaf uint32 bz) (call-leaf uint32 smem)))
    (if (!= rc 0) (return rc))
    (if (= owner -1) (return (call-leaf refuse (bytes "cuLaunchKernel: unknown or destroyed stream") 400)))
    (if (!= owner (static-get context))
      (return (call-leaf refuse (bytes "cuLaunchKernel: stream belongs to another context") 1)))
    (set! rc (call-leaf params_status k params))
    (if (!= rc 0) (return rc))
    (return (call-leaf count_launch k params))))

;; Checks every field that the engine sets, then fills the map with a mark that the launch looks for.
(def cutensormapencodetiled ((tm i64) (dtype i64) (rank i64) (p i64) (dims i64) (strides i64) (box i64) (steps i64)
                             (interleave i64) (swizzle i64) (l2 i64) (fill i64)) -> i64
  (let* ((dt i64 (call-leaf int32 dtype)) (size i64 (if (= dt 0) 1 (if (= dt 9) 2 0))) (n i64 (call-leaf uint32 rank))
         (i i64 0) (least i64 0) (dim i64 0) (b i64 0) (stride i64 0))
    (if (or (= tm 0) (!= (bit-and tm 63) 0) (= size 0) (< n 2) (> n 3) (= (call-leaf on_device p) 0)
            (!= (bit-and p 15) 0) (= dims 0) (= strides 0) (= box 0) (= steps 0))
      (return (call-leaf refuse (bytes "tensor map: dtype, rank, address or alignment") 1)))
    (if (or (!= (call-leaf int32 interleave) 0) (!= (call-leaf int32 swizzle) 3) (!= (call-leaf int32 l2) 3)
            (!= (call-leaf int32 fill) 0))
      (return (call-leaf refuse (bytes "tensor map: interleave, swizzle, L2 or fill (want NONE, 128B, 256B, NONE)") 1)))
    (while (< i n)
      (set! dim (call-leaf ld64 (+ dims (shl i 3))))
      (set! b (call-leaf ld32 (+ box (shl i 2))))
      (if (or (= dim 0) (u> dim 4294967296) (= b 0) (> b 256) (!= (call-leaf ld32 (+ steps (shl i 2))) 1))
        (return (call-leaf refuse (bytes "tensor map: dimension, box or element stride") 1)))
      (if (= i 0)
        (if (or (> (* b size) 128) (!= (bit-and (* b size) 15) 0))
          (return (call-leaf refuse (bytes "tensor map: inner box must be a multiple of 16 bytes up to 128") 1))))
      (set! least (if (= i 0) (* dim size) (* stride dim)))
      (set! i (+ i 1))
      (if (< i n)
        (progn
          (set! stride (call-leaf ld64 (+ strides (shl (- i 1) 3))))
          (if (or (!= (bit-and stride 15) 0) (u>= stride (shl 1 40)) (u< stride least))
            (return (call-leaf refuse (bytes "tensor map: stride alignment, range or order") 1))))))
    (call-leaf c_memset tm 0xA5 128)
    (static-set! tensor-maps (+ (static-get tensor-maps) 1))
    (return 0)))
