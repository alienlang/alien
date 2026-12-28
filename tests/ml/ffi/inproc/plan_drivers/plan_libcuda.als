;;; tests/ml/ffi/inproc/plan_drivers/plan_libcuda.als -- A strict stand-in for the CUDA driver library that runs the kernels of the
;;; plan driver on the CPU, so that its CUDA checks also run on a host without a GPU.
;;;
;;; Device memory starts at 0xb400000000010000 and every other handle has the top byte 0xb4 too, as tagged addresses on ARM64
;;; do. No handle is a host address. A call only accepts a handle that this library gave out for that purpose and that is
;;; still alive, with every bit of it, and a device address only inside a live block that holds the whole access. Anything else is
;;; a fault: the call fails and is counted. Without a context, so is every call for streams, events, modules, memory or graphs. The
;;; last release of the context writes a line to stderr with the calls, the faults, what is still alive, and a digest of all calls with
;;; their handles, addresses and sizes, for comparing two programs. Then everything but these counts is as at program start.
;;;
;;; Build: --allow-static-mut --allow-extern-c --allow-fp-simd.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memmove "memmove" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_write "write" ((fd i64) (p (slice u8) :borrowed)) -> i64)
(extern-leaf c_strcmp "strcmp" ((a i64) (b (slice u8))) -> i64)

;; ---- Memory by host address ----

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_f32p ((a i64)) -> (values (ptr f32 mut) i64) (return (values a 0)))
(def- as_f64p ((a i64)) -> (values (ptr f64 mut) i64) (return (values a 0)))
(def- ld ((a i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- st ((a i64) (v i64)) -> i64 (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
(def- ldw ((a i64)) -> i64 (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
(def- stw ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
(def- ldf ((a i64)) -> f32 (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (return (ptr-load-f32 p z))))
(def- stf ((a i64) (v f32)) -> i64 (let-mv ((p (ptr f32 mut)) (z i64)) (call-leaf as_f32p a) (ptr-put-f32! p z v) (return 0)))
(def- ldd ((a i64)) -> f64 (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64p a) (return (ptr-load-f64 p z))))
(def- std ((a i64) (v f64)) -> i64 (let-mv ((p (ptr f64 mut)) (z i64)) (call-leaf as_f64p a) (ptr-put-f64! p z v) (return 0)))

;; ---- Calls, faults and the digest ----

(static-i64 calls 0)
(static-i64 faults 0)
(static-i64 digest 0xcbf29ce484222325)

;; Adds word v to the digest.
(def- note ((v i64)) -> i64
  (static-set! digest (* (bit-xor (static-get digest) v) 0x100000001b3))
  (return 0))
;; Starts call number k of this library.
(def- called ((k i64)) -> i64 (static-set! calls (+ (static-get calls) 1)) (return (call-leaf note k)))
;; Counts a fault and returns status rc.
(def- fault ((rc i64)) -> i64 (static-set! faults (+ (static-get faults) 1)) (return rc))

;; How often the context is retained.
(static-i64 retains 0)
;; Starts call number k of a function that needs a context. 1 when there is one, or 0 and a fault.
(def- entered ((k i64)) -> i64
  (call-leaf called k)
  (if (= (static-get retains) 0) (return (call-leaf fault 0)))
  (return 1))

;; ---- Handles: 0xb47f, the kind and a number that is used once. objs has the kind of each live one, or 0, and a word of data ----

(static-buf objs 65536)
(static-i64 last-id 0)
(static-i64 live 0)

(def- context () -> i64 (return 1))
(def- stream () -> i64 (return 2))
(def- event () -> i64 (return 3))
(def- module () -> i64 (return 4))
(def- function () -> i64 (return 5))
(def- graph () -> i64 (return 6))
(def- exec () -> i64 (return 7))

(def- handle ((kind i64) (id i64)) -> i64 (return (bit-or 0xb47f000000000000 (bit-or (shl kind 32) id))))
;; Stores a new handle with data at address out. Status 2 when there are no numbers left.
(def- give ((out i64) (kind i64) (data i64)) -> i64
  (let ((id i64 (+ (static-get last-id) 1)))
    (if (= out 0) (return (call-leaf fault 1)))
    (if (>= id 4096) (return (call-leaf fault 2)))
    (static-set! last-id id)
    (static-set! live (+ (static-get live) 1))
    (put-u64! objs (* id 16) kind)
    (put-u64! objs (+ (* id 16) 8) data)
    (call-leaf note id)
    (return (call-leaf st out (call-leaf handle kind id)))))
;; Number of handle h, or 0 and a fault when it is no live handle of that kind.
(def- known ((h i64) (kind i64)) -> i64
  (let ((id i64 (bit-and h 0xfff)))
    (if (and (= h (call-leaf handle kind id)) (= (load-u64 objs (* id 16)) kind))
      (progn (call-leaf note id) (return id)))
    (call-leaf fault 0)
    (return 0)))
(def- data-of ((id i64)) -> i64 (return (load-u64 objs (+ (* (bit-and id 0xfff) 16) 8))))
;; Ends handle h. Status 400, CUDA's one for a bad handle, unless it is a live one of that kind.
(def- end ((h i64) (kind i64)) -> i64
  (let ((id i64 (bit-and (call-leaf known h kind) 0xfff)))
    (if (= id 0) (return 400))
    (put-u64! objs (* id 16) 0)
    (static-set! live (- (static-get live) 1))
    (return 0)))
(def- status ((h i64) (kind i64)) -> i64 (return (if (= (call-leaf known h kind) 0) 400 0)))

;; ---- Device memory: address, size and host address of each live block, each a malloc block of exactly its size ----

(static-buf blocks 24576)
(static-i64 blocks-n 0)
(static-i64 next-address 0xb400000000010000)
;; Host address of each block of pinned memory.
(static-buf pins 8192)
(static-i64 pins-n 0)

;; Host address of the n bytes at device address d, or 0 and a fault unless one live block has all of them.
(def- host ((d i64) (n i64)) -> i64
  (let ((i i64 0) (at i64 0))
    (call-leaf note d)
    (call-leaf note n)
    (while (< i (static-get blocks-n))
      (let ((base i64 (load-u64 blocks (* (bit-and i 1023) 24))) (size i64 (load-u64 blocks (+ (* (bit-and i 1023) 24) 8))))
        (if (and (u>= d base) (u<= n size) (u<= (- d base) (- size n)))
          (progn (set! at (+ (load-u64 blocks (+ (* (bit-and i 1023) 24) 16)) (- d base))) (break))))
      (set! i (+ i 1)))
    (if (= at 0) (call-leaf fault 0))
    (return at)))

;; ---- Graphs: a count and up to 64 nodes of 14 words, which are an operation and its arguments ----

(static-i64 capture-on 0)
(static-i64 capture-to 0)

(def- node-bytes () -> i64 (return 112))
(def- graph-bytes () -> i64 (return 7176))
;; Refuses a call that a capture doesn't allow.
(def- idle () -> i64 (return (if (= (static-get capture-on) 0) 0 (call-leaf fault 900))))

;; ---- Operations ----

(def- op-add () -> i64 (return 1))
(def- op-mul () -> i64 (return 2))
(def- op-check () -> i64 (return 3))
(def- op-adamw () -> i64 (return 4))
(def- op-adagrad () -> i64 (return 5))
(def- op-advance () -> i64 (return 6))
(def- op-batch-copy () -> i64 (return 7))
(def- op-copy () -> i64 (return 8))
(def- op-set8 () -> i64 (return 9))
(def- op-set32 () -> i64 (return 10))

;; Argument i of node p.
(def- arg ((p i64) (i i64)) -> i64 (return (call-leaf ld (+ p (* (+ i 1) 8)))))
;; 1 unless the n bytes at d are a fault. A null address passes when it may.
(def- fine ((d i64) (n i64) (null-too i64)) -> i64
  (if (and (= d 0) (= null-too 1)) (return 1))
  (return (if (= (call-leaf host d n) 0) 0 1)))

;; out[i] = a[i] + b[i], or a[i] * b[i].
(def- run-vec ((p i64)) -> i64
  (let* ((n i64 (call-leaf arg p 3)) (a i64 (call-leaf host (call-leaf arg p 0) (* n 4))) (b i64 (call-leaf host (call-leaf arg p 1) (* n 4)))
         (o i64 (call-leaf host (call-leaf arg p 2) (* n 4))) (add i64 (if (= (call-leaf ld p) (call-leaf op-add)) 1 0)) (i i64 0))
    (if (or (= a 0) (= b 0) (= o 0)) (return 1))
    (while (< i n)
      (let ((x f32 (call-leaf ldf (+ a (* i 4)))) (y f32 (call-leaf ldf (+ b (* i 4)))))
        (if (= add 1) (call-leaf stf (+ o (* i 4)) (f32+ x y)) (call-leaf stf (+ o (* i 4)) (f32* x y))))
      (set! i (+ i 1)))
    (return 0)))

;; Sets the flag when one of the words has all bits of the mask, which means infinity or NaN.
(def- run-check ((p i64)) -> i64
  (let* ((n i64 (call-leaf arg p 1)) (mask i64 (call-leaf arg p 3)) (g i64 (call-leaf host (call-leaf arg p 0) (* n 4)))
         (flag i64 (call-leaf host (call-leaf arg p 6) 4)) (i i64 0))
    (if (or (= g 0) (= flag 0)) (return 1))
    (while (< i n)
      (if (= (bit-and (call-leaf ldw (+ g (* i 4))) mask) mask) (call-leaf stw flag 1))
      (set! i (+ i 1)))
    (return 0)))

;; Counts a step and raises both powers unless the flag is set.
(def- run-advance ((p i64)) -> i64
  (let ((flag i64 (call-leaf host (call-leaf arg p 0) 4)) (s i64 (call-leaf host (call-leaf arg p 1) 24)))
    (if (or (= flag 0) (= s 0) (= (call-leaf fine (call-leaf arg p 2) 4 1) 0)) (return 1))
    (if (!= (call-leaf arg p 2) 0) (call-leaf stw (call-leaf host (call-leaf arg p 2) 4) (call-leaf ldw flag)))
    (if (= (call-leaf ldw flag) 0)
      (progn
        (call-leaf std s (f64+ (call-leaf ldd s) 1.0))
        (call-leaf std (+ s 8) (f64* (call-leaf ldd (+ s 8)) (call-leaf ldd (+ p 32))))
        (call-leaf std (+ s 16) (f64* (call-leaf ldd (+ s 16)) (call-leaf ldd (+ p 40))))))
    (return 0)))

;; The optimizer kernels only check that their tensors are there: the driver reads no parameter back.
(def- run-adamw ((p i64)) -> i64
  (let ((n i64 (* (call-leaf arg p 4) 4)))
    (return (if (and (= (call-leaf fine (call-leaf arg p 0) n 0) 1) (= (call-leaf fine (call-leaf arg p 1) n 0) 1)
                     (= (call-leaf fine (call-leaf arg p 2) n 0) 1) (= (call-leaf fine (call-leaf arg p 3) n 0) 1)
                     (= (call-leaf fine (call-leaf arg p 6) 4 0) 1) (= (call-leaf fine (call-leaf arg p 7) 4 1) 1)
                     (= (call-leaf fine (call-leaf arg p 8) 24 1) 1) (= (call-leaf fine (call-leaf arg p 9) 4 1) 1)) 0 1))))
(def- run-adagrad ((p i64)) -> i64
  (let ((rows i64 (* (call-leaf arg p 3) 4)) (n i64 (* (* (call-leaf arg p 3) (call-leaf arg p 4)) 4)))
    (return (if (and (= (call-leaf fine (call-leaf arg p 0) n 0) 1) (= (call-leaf fine (call-leaf arg p 1) n 0) 1)
                     (= (call-leaf fine (call-leaf arg p 2) rows 0) 1) (= (call-leaf fine (call-leaf arg p 6) 4 0) 1)
                     (= (call-leaf fine (call-leaf arg p 7) 4 1) 1) (= (call-leaf fine (call-leaf arg p 8) 4 1) 1)) 0 1))))

;; Copies args 2 bytes from args 1 to args 0.
(def- run-copy ((p i64)) -> i64
  (let* ((n i64 (call-leaf arg p 2)) (d i64 (call-leaf host (call-leaf arg p 0) n)) (s i64 (call-leaf host (call-leaf arg p 1) n)))
    (if (or (= d 0) (= s 0)) (return 1))
    (call-leaf c_memmove d s n)
    (return 0)))

;; Sets arg 2 elements of arg 3 bytes at arg 0 to arg 1.
(def- run-set ((p i64)) -> i64
  (let* ((n i64 (call-leaf arg p 2)) (w i64 (call-leaf arg p 3)) (d i64 (call-leaf host (call-leaf arg p 0) (* n w))) (i i64 0))
    (if (= d 0) (return 1))
    (if (= w 1) (call-leaf c_memset d (call-leaf arg p 1) n)
      (while (< i n) (call-leaf stw (+ d (* i 4)) (call-leaf arg p 1)) (set! i (+ i 1))))
    (return 0)))

;; Runs node p and returns its status.
(def- run-node ((p i64)) -> i64
  (let ((op i64 (call-leaf ld p)))
    (cond
      ((or (= op (call-leaf op-add)) (= op (call-leaf op-mul))) (return (call-leaf run-vec p)))
      ((= op (call-leaf op-check)) (return (call-leaf run-check p)))
      ((= op (call-leaf op-adamw)) (return (call-leaf run-adamw p)))
      ((= op (call-leaf op-adagrad)) (return (call-leaf run-adagrad p)))
      ((= op (call-leaf op-advance)) (return (call-leaf run-advance p)))
      ((= op (call-leaf op-copy)) (return (call-leaf run-copy p)))
      ((or (= op (call-leaf op-set8)) (= op (call-leaf op-set32))) (return (call-leaf run-set p))))
    (return (call-leaf fault 1))))

(static-buf scratch 112 :align 16)
(static-data scratch-at (array u64 1) ((static-addr scratch)) :ro)

;; Runs the node in scratch on stream s, or adds it to the graph that captures s.
(def- submit ((s i64)) -> i64
  (let ((p i64 (table-ref scratch-at 0)) (g i64 (static-get capture-to)))
    (if (= (call-leaf known s (call-leaf stream)) 0) (return 400))
    (if (!= (static-get capture-on) s) (return (call-leaf run-node p)))
    (if (>= (call-leaf ld g) 64) (return (call-leaf fault 2)))
    (call-leaf c_memcpy (+ (+ g 8) (* (call-leaf ld g) (call-leaf node-bytes))) p (call-leaf node-bytes))
    (return (call-leaf st g (+ (call-leaf ld g) 1)))))
;; Sets operation op and four arguments in scratch.
(def- node ((op i64) (a i64) (b i64) (c i64) (d i64)) -> i64
  (put-u64! scratch 0 op)
  (put-u64! scratch 8 a)
  (put-u64! scratch 16 b)
  (put-u64! scratch 24 c)
  (put-u64! scratch 32 d)
  (return 0))
;; Runs or records a node.
(def- memory-op ((op i64) (a i64) (b i64) (c i64) (d i64) (s i64)) -> i64
  (call-leaf node op a b c d)
  (return (call-leaf submit s)))

;; ---- Devices and the context ----

(def x_init ((flags i64)) -> i64 (attrs (link-name "cuInit")) (call-leaf called 1) (return 0))
(def x_count ((n i64)) -> i64 (attrs (link-name "cuDeviceGetCount")) (call-leaf called 2) (return (call-leaf stw n 1)))
(def x_device ((dev i64) (i i64)) -> i64 (attrs (link-name "cuDeviceGet")) (call-leaf called 3) (return (call-leaf stw dev 0)))
;; Leaves the name empty.
(def x_name ((p i64) (n i64) (dev i64)) -> i64 (attrs (link-name "cuDeviceGetName")) (call-leaf called 4) (return (call-leaf c_memset p 0 n)))
;; A device of compute capability 9.0 with 132 processors and 48 KiB of shared memory per block, or all 227 KiB on request.
(def x_attribute ((out i64) (which i64) (dev i64)) -> i64
  (attrs (link-name "cuDeviceGetAttribute"))
  (let ((k i64 (bit-and which 0xffffffff)))
    (call-leaf called 5)
    (cond ((= k 75) (return (call-leaf stw out 9))) ((= k 76) (return (call-leaf stw out 0)))
          ((= k 8) (return (call-leaf stw out 49152))) ((or (= k 81) (= k 97)) (return (call-leaf stw out 232448)))
          ((= k 16) (return (call-leaf stw out 132))))
    (return (call-leaf fault 1))))
(static-i64 context-id 0)
;; Every retain gives the same context until as many releases have ended it. Device 0 is the only one, and another is status 101.
(def x_retain ((out i64) (dev i64)) -> i64
  (attrs (link-name "cuDevicePrimaryCtxRetain"))
  (call-leaf called 6)
  (if (!= (bit-and dev 0xffffffff) 0) (return (call-leaf fault 101)))
  (if (= out 0) (return (call-leaf fault 1)))
  (static-set! retains (+ (static-get retains) 1))
  (if (> (static-get retains) 1) (return (call-leaf st out (call-leaf handle (call-leaf context) (static-get context-id)))))
  (static-set! context-id (+ (static-get last-id) 1))
  (return (call-leaf give out (call-leaf context) 0)))
(def x_current ((c i64)) -> i64
  (attrs (link-name "cuCtxSetCurrent"))
  (call-leaf called 7)
  (return (if (= c 0) 0 (call-leaf status c (call-leaf context)))))

(static-buf line 108)
(const-bytes report "[plan_libcuda] calls=................ faults=................ live=................ digest=................\n")
;; Writes v as 16 hexadecimal digits at offset k of the line.
(def- hex ((k i64) (v i64)) -> i64
  (let ((i i64 0))
    (while (< i 16)
      (let ((d i64 (bit-and (shr v (* (- 15 i) 4)) 15))) (put! line (+ k i) (if (< d 10) (+ d 48) (+ d 87))))
      (set! i (+ i 1)))
    (return 0)))
;; Frees the host memory of all that is still alive, and gives each static but the log, which is calls, faults and digest, the bytes
;; that it has at program start.
(def- reset_ctx_state () -> i64
  (let ((i i64 0))
    (while (< i (static-get blocks-n)) (call-leaf c_free (load-u64 blocks (+ (* (bit-and i 1023) 24) 16))) (set! i (+ i 1)))
    (set! i 0)
    (while (< i (static-get pins-n)) (call-leaf c_free (load-u64 pins (* (bit-and i 1023) 8))) (set! i (+ i 1)))
    (set! i 1)
    (while (<= i (static-get last-id))
      (let ((kind i64 (load-u64 objs (* (bit-and i 0xfff) 16))))
        (if (or (= kind (call-leaf graph)) (= kind (call-leaf exec))) (call-leaf c_free (call-leaf data-of i))))
      (set! i (+ i 1)))
    (if (!= (static-get capture-on) 0) (call-leaf c_free (static-get capture-to)))
    (secure-wipe! objs)
    (secure-wipe! blocks)
    (secure-wipe! pins)
    (secure-wipe! scratch)
    (secure-wipe! line)
    (static-set! retains 0)
    (static-set! context-id 0)
    (static-set! last-id 0)
    (static-set! live 0)
    (static-set! blocks-n 0)
    (static-set! next-address 0xb400000000010000)
    (static-set! pins-n 0)
    (static-set! capture-on 0)
    (static-set! capture-to 0)
    (return 0)))
;; Undoes one retain. The last one ends the context and reports the calls. What is alive includes the blocks of memory.
(def x_release ((dev i64)) -> i64
  (attrs (link-name "cuDevicePrimaryCtxRelease_v2"))
  (let ((i i64 0))
    (call-leaf called 8)
    (if (!= (bit-and dev 0xffffffff) 0) (return (call-leaf fault 101)))
    (if (= (static-get retains) 0) (return (call-leaf fault 201)))
    (static-set! retains (- (static-get retains) 1))
    (if (> (static-get retains) 0) (return 0))
    (call-leaf end (call-leaf handle (call-leaf context) (static-get context-id)) (call-leaf context))
    (while (< i 108) (put! line i (at report i)) (set! i (+ i 1)))
    (call-leaf hex 21 (static-get calls))
    (call-leaf hex 45 (static-get faults))
    (call-leaf hex 67 (+ (static-get live) (+ (static-get blocks-n) (static-get pins-n))))
    (call-leaf hex 91 (static-get digest))
    (call-leaf c_write 2 line)
    (return (call-leaf reset_ctx_state))))

;; ---- Streams and events ----

(def x_stream ((out i64) (flags i64)) -> i64
  (attrs (link-name "cuStreamCreate")) (if (= (call-leaf entered 10) 0) (return 201)) (return (call-leaf give out (call-leaf stream) 0)))
;; The null stream is the default one.
(def x_stream_sync ((s i64)) -> i64
  (attrs (link-name "cuStreamSynchronize"))
  (if (= (call-leaf entered 11) 0) (return 201))
  (if (!= (call-leaf idle) 0) (return 900))
  (return (if (= s 0) 0 (call-leaf status s (call-leaf stream)))))
(def x_stream_end ((s i64)) -> i64
  (attrs (link-name "cuStreamDestroy_v2")) (if (= (call-leaf entered 12) 0) (return 201)) (return (call-leaf end s (call-leaf stream))))
(def x_stream_wait ((s i64) (e i64) (flags i64)) -> i64
  (attrs (link-name "cuStreamWaitEvent"))
  (if (= (call-leaf entered 13) 0) (return 201))
  (if (= (call-leaf known s (call-leaf stream)) 0) (return 400))
  (return (call-leaf status e (call-leaf event))))
(def x_event ((out i64) (flags i64)) -> i64
  (attrs (link-name "cuEventCreate")) (if (= (call-leaf entered 14) 0) (return 201)) (return (call-leaf give out (call-leaf event) 0)))
(def x_event_record ((e i64) (s i64)) -> i64
  (attrs (link-name "cuEventRecord"))
  (if (= (call-leaf entered 15) 0) (return 201))
  (if (= (call-leaf known s (call-leaf stream)) 0) (return 400))
  (return (call-leaf status e (call-leaf event))))
(def x_event_sync ((e i64)) -> i64
  (attrs (link-name "cuEventSynchronize")) (if (= (call-leaf entered 16) 0) (return 201)) (return (call-leaf status e (call-leaf event))))
(def x_event_end ((e i64)) -> i64
  (attrs (link-name "cuEventDestroy_v2")) (if (= (call-leaf entered 17) 0) (return 201)) (return (call-leaf end e (call-leaf event))))

;; ---- Modules and kernels. A function's data is its operation and, from bit 8 on, the number of its module ----

(def x_module ((out i64) (image i64) (n i64) (keys i64) (vals i64)) -> i64
  (attrs (link-name "cuModuleLoadDataEx"))
  (if (= (call-leaf entered 20) 0) (return 201))
  (if (!= (call-leaf idle) 0) (return 900))
  (return (call-leaf give out (call-leaf module) 0)))
(def x_module_end ((m i64)) -> i64
  (attrs (link-name "cuModuleUnload")) (if (= (call-leaf entered 21) 0) (return 201)) (return (call-leaf end m (call-leaf module))))

(const-cstr name-add "alien_vec_add_f32")
(const-cstr name-mul "alien_vec_mul_f32")
(const-cstr name-check "alien_og_finite_check")
(const-cstr name-adamw "alien_og_adamw")
(const-cstr name-adagrad "alien_og_adagrad")
(const-cstr name-advance "alien_og_step_advance")
(const-cstr name-batch-copy "alien_plan_batch_copy")
(def- same ((r i64)) -> i64 (return (if (= (bit-and r 0xffffffff) 0) 1 0)))
;; Operation of kernel name, or 0 for one that this library can't run.
(def- op-of ((name i64)) -> i64
  (cond ((= (call-leaf same (call-leaf c_strcmp name name-add)) 1) (return (call-leaf op-add)))
        ((= (call-leaf same (call-leaf c_strcmp name name-mul)) 1) (return (call-leaf op-mul)))
        ((= (call-leaf same (call-leaf c_strcmp name name-check)) 1) (return (call-leaf op-check)))
        ((= (call-leaf same (call-leaf c_strcmp name name-adamw)) 1) (return (call-leaf op-adamw)))
        ((= (call-leaf same (call-leaf c_strcmp name name-adagrad)) 1) (return (call-leaf op-adagrad)))
        ((= (call-leaf same (call-leaf c_strcmp name name-advance)) 1) (return (call-leaf op-advance)))
        ((= (call-leaf same (call-leaf c_strcmp name name-batch-copy)) 1) (return (call-leaf op-batch-copy))))
  (return 0))
;; A function lives as long as its module and isn't counted as alive itself.
(def x_function ((out i64) (m i64) (name i64)) -> i64
  (attrs (link-name "cuModuleGetFunction"))
  (let ((owner i64 0))
    (if (= (call-leaf entered 22) 0) (return 201))
    (set! owner (call-leaf known m (call-leaf module)))
    (if (= owner 0) (return 400))
    (static-set! live (- (static-get live) 1))
    (return (call-leaf give out (call-leaf function) (bit-or (shl owner 8) (call-leaf op-of name))))))
;; Data of function f, or -1 and a fault when f or its module is gone.
(def- function-data ((f i64)) -> i64
  (let ((id i64 (call-leaf known f (call-leaf function))) (data i64 0))
    (if (= id 0) (return -1))
    (set! data (call-leaf data-of id))
    (if (= (call-leaf known (call-leaf handle (call-leaf module) (shr data 8)) (call-leaf module)) 0) (return -1))
    (return data)))
(def x_function_set ((f i64) (which i64) (v i64)) -> i64
  (attrs (link-name "cuFuncSetAttribute")) (if (= (call-leaf entered 23) 0) (return 201)) (return (if (= (call-leaf function-data f) -1) 400 0)))

;; Which of the first 12 parameters of operation op have four bytes, as a bit mask, and how many parameters a node keeps.
(def- halves ((op i64)) -> i64
  (cond ((= op (call-leaf op-check)) (return 0x38)) ((or (= op (call-leaf op-adamw)) (= op (call-leaf op-adagrad))) (return 0x20)))
  (return 0))
(def- parameters ((op i64)) -> i64
  (cond ((= op (call-leaf op-check)) (return 7)) ((= op (call-leaf op-adamw)) (return 10)) ((= op (call-leaf op-adagrad)) (return 9))
        ((= op (call-leaf op-advance)) (return 5)))
  (return 4))
;; Copies the blocks of a table {to, from, bytes} that is itself the first parameter. A graph can't hold it.
(def- batch-copy ((s i64) (args i64)) -> i64
  (let ((table i64 (call-leaf ld args)) (n i64 (call-leaf ldw (call-leaf ld (+ args 8)))) (i i64 0) (rc i64 (call-leaf idle)))
    (while (and (< i n) (= rc 0))
      (let ((e i64 (+ table (* i 24))))
        (set! rc (call-leaf memory-op (call-leaf op-copy) (call-leaf ld e) (call-leaf ld (+ e 8)) (call-leaf ld (+ e 16)) 0 s)))
      (set! i (+ i 1)))
    (return rc)))
(def x_launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (s i64) (args i64) (extra i64)) -> i64
  (attrs (link-name "cuLaunchKernel"))
  (let ((data i64 0) (op i64 0) (i i64 0))
    (if (= (call-leaf entered 24) 0) (return 201))
    (call-leaf note (bit-and gx 0xffffffff))
    (call-leaf note (bit-and bx 0xffffffff))
    (set! data (call-leaf function-data f))
    (if (= data -1) (return 400))
    (set! op (bit-and data 255))
    (if (= op 0) (return (call-leaf fault 1)))
    (if (= op (call-leaf op-batch-copy)) (return (call-leaf batch-copy s args)))
    (put-u64! scratch 0 op)
    (while (< i (call-leaf parameters op))
      (let ((p i64 (call-leaf ld (+ args (* i 8)))))
        (put-u64! scratch (* (+ i 1) 8)
          (if (= (bit-and (shr (call-leaf halves op) i) 1) 1) (call-leaf ldw p) (call-leaf ld p))))
      (set! i (+ i 1)))
    (return (call-leaf submit s))))

;; ---- Memory ----

(def x_alloc ((out i64) (n i64)) -> i64
  (attrs (link-name "cuMemAlloc_v2"))
  (let ((k i64 (static-get blocks-n)) (a i64 (static-get next-address)))
    (if (= (call-leaf entered 30) 0) (return 201))
    (call-leaf note n)
    (if (!= (call-leaf idle) 0) (return 900))
    (if (= out 0) (return (call-leaf fault 1)))
    (if (or (= n 0) (>= k 1024)) (return (call-leaf fault 2)))
    (put-u64! blocks (* k 24) a)
    (put-u64! blocks (+ (* k 24) 8) n)
    (put-u64! blocks (+ (* k 24) 16) (call-leaf c_malloc n))
    (static-set! blocks-n (+ k 1))
    ;; Never used again, so that a stale address is always a fault.
    (static-set! next-address (+ a (bit-and (+ n 511) -256)))
    (return (call-leaf st out a))))
;; Frees the block that starts at d, and moves the last one into its place.
(def x_free ((d i64)) -> i64
  (attrs (link-name "cuMemFree_v2"))
  (let ((i i64 0) (last i64 (* (bit-and (- (static-get blocks-n) 1) 1023) 24)))
    (if (= (call-leaf entered 31) 0) (return 201))
    (call-leaf note d)
    (if (!= (call-leaf idle) 0) (return 900))
    (while (< i (static-get blocks-n))
      (let ((e i64 (* (bit-and i 1023) 24)))
        (if (= (load-u64 blocks e) d)
          (progn
            (call-leaf c_free (load-u64 blocks (+ e 16)))
            (put-u64! blocks e (load-u64 blocks last))
            (put-u64! blocks (+ e 8) (load-u64 blocks (+ last 8)))
            (put-u64! blocks (+ e 16) (load-u64 blocks (+ last 16)))
            (static-set! blocks-n (- (static-get blocks-n) 1))
            (return 0))))
      (set! i (+ i 1)))
    (return (call-leaf fault 1))))

;; Copies n bytes between host address p, which must not be null, and device address d, to the device when in is 1.
(def- transfer ((p i64) (d i64) (n i64) (in i64)) -> i64
  (let ((h i64 (call-leaf host d n)))
    (if (= h 0) (return 1))
    (if (= p 0) (return (call-leaf fault 1)))
    (if (= in 1) (call-leaf c_memcpy h p n) (call-leaf c_memcpy p h n))
    (return 0)))
(def x_to_device ((d i64) (p i64) (n i64)) -> i64
  (attrs (link-name "cuMemcpyHtoD_v2"))
  (if (= (call-leaf entered 32) 0) (return 201)) (return (if (= (call-leaf idle) 0) (call-leaf transfer p d n 1) 900)))
(def x_to_host ((p i64) (d i64) (n i64)) -> i64
  (attrs (link-name "cuMemcpyDtoH_v2"))
  (if (= (call-leaf entered 33) 0) (return 201)) (return (if (= (call-leaf idle) 0) (call-leaf transfer p d n 0) 900)))
(def x_to_device_async ((d i64) (p i64) (n i64) (s i64)) -> i64
  (attrs (link-name "cuMemcpyHtoDAsync_v2"))
  (if (= (call-leaf entered 34) 0) (return 201))
  (if (or (!= (call-leaf idle) 0) (!= (call-leaf status s (call-leaf stream)) 0)) (return 400))
  (return (call-leaf transfer p d n 1)))
(def x_to_host_async ((p i64) (d i64) (n i64) (s i64)) -> i64
  (attrs (link-name "cuMemcpyDtoHAsync_v2"))
  (if (= (call-leaf entered 35) 0) (return 201))
  (if (or (!= (call-leaf idle) 0) (!= (call-leaf status s (call-leaf stream)) 0)) (return 400))
  (return (call-leaf transfer p d n 0)))
(def x_copy_async ((to i64) (from i64) (n i64) (s i64)) -> i64
  (attrs (link-name "cuMemcpyDtoDAsync_v2"))
  (if (= (call-leaf entered 36) 0) (return 201)) (return (call-leaf memory-op (call-leaf op-copy) to from n 0 s)))
(def x_set8_async ((d i64) (v i64) (n i64) (s i64)) -> i64
  (attrs (link-name "cuMemsetD8Async"))
  (if (= (call-leaf entered 37) 0) (return 201)) (return (call-leaf memory-op (call-leaf op-set8) d (bit-and v 255) n 1 s)))
(def x_set32_async ((d i64) (v i64) (n i64) (s i64)) -> i64
  (attrs (link-name "cuMemsetD32Async"))
  (if (= (call-leaf entered 38) 0) (return 201)) (return (call-leaf memory-op (call-leaf op-set32) d (bit-and v 0xffffffff) n 4 s)))
;; Pinned memory is host memory, so its address is no handle.
(def x_pin ((out i64) (n i64) (flags i64)) -> i64
  (attrs (link-name "cuMemHostAlloc"))
  (if (= (call-leaf entered 39) 0) (return 201))
  (call-leaf note n)
  (if (!= (call-leaf idle) 0) (return 900))
  (if (or (= out 0) (= n 0)) (return (call-leaf fault 1)))
  (let ((k i64 (static-get pins-n)) (p i64 0))
    (if (>= k 1024) (return (call-leaf fault 2)))
    (set! p (call-leaf c_malloc n))
    (if (= p 0) (return (call-leaf fault 2)))
    (put-u64! pins (* k 8) p)
    (static-set! pins-n (+ k 1))
    (return (call-leaf st out p))))
;; Frees the pinned block that starts at p, and moves the last address into its place.
(def x_unpin ((p i64)) -> i64
  (attrs (link-name "cuMemFreeHost"))
  (if (= (call-leaf entered 40) 0) (return 201))
  (if (!= (call-leaf idle) 0) (return 900))
  (let ((i i64 0) (last i64 (- (static-get pins-n) 1)))
    (while (<= i last)
      (if (= (load-u64 pins (* (bit-and i 1023) 8)) p)
        (progn
          (call-leaf c_free p)
          (put-u64! pins (* (bit-and i 1023) 8) (load-u64 pins (* (bit-and last 1023) 8)))
          (static-set! pins-n last)
          (return 0)))
      (set! i (+ i 1)))
    (return (call-leaf fault 1))))

;; ---- Capture and graphs, whose data is the address of their nodes ----

(def x_begin ((s i64) (mode i64)) -> i64
  (attrs (link-name "cuStreamBeginCapture_v2"))
  (if (= (call-leaf entered 50) 0) (return 201))
  (if (!= (call-leaf idle) 0) (return 900))
  (if (= (call-leaf known s (call-leaf stream)) 0) (return 400))
  (static-set! capture-to (call-leaf c_malloc (call-leaf graph-bytes)))
  (call-leaf st (static-get capture-to) 0)
  (static-set! capture-on s)
  (return 0))
(def x_end ((s i64) (out i64)) -> i64
  (attrs (link-name "cuStreamEndCapture"))
  (if (= (call-leaf entered 51) 0) (return 201))
  (if (or (= s 0) (!= (static-get capture-on) s)) (return (call-leaf fault 400)))
  (static-set! capture-on 0)
  (return (call-leaf give out (call-leaf graph) (static-get capture-to))))
(def x_capturing ((s i64) (out i64)) -> i64
  (attrs (link-name "cuStreamIsCapturing"))
  (if (= (call-leaf entered 52) 0) (return 201))
  (if (= (call-leaf known s (call-leaf stream)) 0) (return 400))
  (return (call-leaf stw out (if (= (static-get capture-on) s) 1 0))))
(def x_instantiate ((out i64) (g i64) (flags i64)) -> i64
  (attrs (link-name "cuGraphInstantiateWithFlags"))
  (let ((id i64 0) (copy i64 0))
    (if (= (call-leaf entered 53) 0) (return 201))
    (set! id (call-leaf known g (call-leaf graph)))
    (if (= id 0) (return 400))
    (set! copy (call-leaf c_malloc (call-leaf graph-bytes)))
    (call-leaf c_memcpy copy (call-leaf data-of id) (+ 8 (* (call-leaf ld (call-leaf data-of id)) (call-leaf node-bytes))))
    (return (call-leaf give out (call-leaf exec) copy))))
(def x_replay ((g i64) (s i64)) -> i64
  (attrs (link-name "cuGraphLaunch"))
  (let ((id i64 0) (p i64 0) (i i64 0) (rc i64 0))
    (if (= (call-leaf entered 54) 0) (return 201))
    (if (!= (call-leaf idle) 0) (return 900))
    (set! id (call-leaf known g (call-leaf exec)))
    (if (or (= id 0) (= (call-leaf known s (call-leaf stream)) 0)) (return 400))
    (set! p (call-leaf data-of id))
    (while (and (< i (call-leaf ld p)) (= rc 0))
      (set! rc (call-leaf run-node (+ (+ p 8) (* i (call-leaf node-bytes)))))
      (set! i (+ i 1)))
    (return rc)))
;; Ends a graph of either kind and frees its nodes.
(def- end-graph ((g i64) (kind i64)) -> i64
  (let ((p i64 (call-leaf data-of (bit-and g 0xfff))))
    (if (!= (call-leaf end g kind) 0) (return 400))
    (call-leaf c_free p)
    (return 0)))
(def x_graph_end ((g i64)) -> i64
  (attrs (link-name "cuGraphDestroy")) (if (= (call-leaf entered 55) 0) (return 201)) (return (call-leaf end-graph g (call-leaf graph))))
(def x_exec_end ((g i64)) -> i64
  (attrs (link-name "cuGraphExecDestroy")) (if (= (call-leaf entered 56) 0) (return 201)) (return (call-leaf end-graph g (call-leaf exec))))
