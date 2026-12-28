;;; Strict libcuda.so.1 stand-in for the FSM, embedding and diffusion engines. The build appends libcublas.als to it, and
;;; standin.aln has its controls. A refused call returns an error, counts and says why on stderr.
;;;
;;; Every address and handle has exactly the top byte 0xb4, as tagged addresses on ARM64 do, so host code that
;;; dereferences one crashes and code that reads one as signed sends back a value that is refused. Below the tag, bits 52
;;; to 55 are the kind and bits 36 to 51 the row in a table. No row is used twice, so a stale handle stays invalid.
;;; Kinds: 0 device memory, 1 context, 2 library, 3 kernel, 4 stream, 5 event, 6 graph, 7 executable graph, 8 graph node,
;;; 9 cuBLASLt handle, 10 matmul descriptor, 11 matrix layout, 12 matmul preference.

(extern-leaf c_write "write" ((fd i64) (text i64) (n i64)) -> i64)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c_memset "memset" ((d i64) (v i64) (n i64)) -> i64)
(extern-leaf c_usleep "usleep" ((us i64)) -> i64)
(extern-leaf c_once "pthread_once" ((once i64) (body i64)) -> i64)
(extern-leaf c_key_create "pthread_key_create" ((key i64) (at_exit i64)) -> i64)
(extern-leaf c_key_get "pthread_getspecific" ((key i64)) -> i64)
(extern-leaf c_key_set "pthread_setspecific" ((key i64) (v i64)) -> i64)

;; Three words for each row: its kind plus 1 while it is live, then two of its own. Device memory keeps its size and the
;; host memory behind it, a kernel its number, a stream its context, and a matrix layout its data type.
(static-buf rows 1572864 :align 8)
(static-i64 next-row 0 :atomic)

;; Counters, and for each kind of failure the calls to let through, the calls to fail (-1 is all) and their status.
(static-buf counts 256 :align 8)
(static-buf fails 384 :align 8)
;; Settings: whether new device memory has no host memory behind it, the type of every graph node, and the gate that
;; holds cuEventSynchronize while it is 1.
(static-i64 thin-memory 0)
(static-i64 node-type 0)
(static-i64 gate 0 :atomic)
(static-i64 at-gate 0 :atomic)

;; Context stacks of up to 64 threads, each a depth and 16 contexts. A thread keeps the number of its stack in a key.
(static-buf stacks 8704 :align 8)
(static-i64 threads 0 :atomic)
(static-buf key 8 :align 8)
(static-buf once 8 :align 8)

;; A kernel: library, parameters, which of them are 64 bits wide and which are addresses, .reqntid and handle. Its name
;; is in names. Both rows have 80 bytes, which lets the verifier bound them together.
(struct-layout Kernel (library i64) (params i64) (wide i64) (addresses i64) (reqntid i64) (handle i64) (spare (array i64 4)))
(static-buf kernels 10240 :align 8)
(static-buf names 10240 :align 8)
(static-i64 kernel-count 0)
;; The last launch: number of the kernel, the seven sizes and the value of each parameter.
(static-i64 last-kernel -1)
(static-buf sizes 56 :align 8)
(static-buf values 512 :align 8)

(static-buf line 128 :align 8)
(static-i64 last-device -1)

;; ---- Memory by address ----

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- ld64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- ld32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
;; Stores a result and returns CUDA_SUCCESS.
(def- give64 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (ptr-put-u64! p z v) (return 0)))
(def- give32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z (bit-and v 0xffffffff)) (return 0)))
;; A C int or unsigned argument. Callers leave the upper half of the register undefined.
(def- int32 ((v i64)) -> i64 (return (sar (shl v 32) 32)))
(def- uint32 ((v i64)) -> i64 (return (bit-and v 0xffffffff)))

;; ---- Counters, failures and refusals ----

(def standin_count ((k i64)) -> i64 (return (atomic-load-u64 counts (shl (bit-and k 31) 3))))
(def standin_add ((k i64) (n i64)) -> i64 (return (atomic-xadd-u64! counts (shl (bit-and k 31) 3) n)))

;; Lets skip calls of failure k through, then fails the next n with status rc.
(def standin_fail ((k i64) (skip i64) (n i64) (rc i64)) -> i64
  (let ((o i64 (* (bit-and k 15) 24)))
    (put-u64! fails o skip)
    (put-u64! fails (+ o 8) n)
    (put-u64! fails (+ o 16) rc)
    (return 0)))
;; Status that this call of failure k must return, or 0.
(def standin_failing ((k i64)) -> i64
  (let* ((o i64 (* (bit-and k 15) 24)) (skip i64 (load-u64 fails o)) (n i64 (load-u64 fails (+ o 8))))
    (if (= n 0) (return 0))
    (if (> skip 0) (progn (put-u64! fails o (- skip 1)) (return 0)))
    (if (> n 0) (put-u64! fails (+ o 8) (- n 1)))
    (return (load-u64 fails (+ o 16)))))

(const-ptr-table blocks ((static-addr line) (static-addr key) (static-addr once) (static-addr names)))

(def- say ((text (slice u8))) -> i64
  (let ((i i64 0))
    (while (and (< i (len text)) (< i 128)) (put! line i (at text i)) (set! i (+ i 1)))
    (return (call-leaf c_write 2 (table-ref blocks 0) i))))
;; Counts a refused call, says which and why, and returns the status rc.
(def- refuse ((call (slice u8)) (why (slice u8)) (rc i64)) -> i64
  (call-leaf standin_add 0 1)
  (call-leaf say (bytes "STANDIN REFUSED "))
  (call-leaf say call)
  (call-leaf say (bytes ": "))
  (call-leaf say why)
  (call-leaf say (bytes "\n"))
  (return rc))

;; ---- Handles ----

;; Handle of a row. The first one of all is 0xb400000000010000.
(def standin_handle ((kind i64) (row i64)) -> i64
  (return (+ (+ (shl (+ 0xb40 kind) 52) (shl row 36)) 0x10000)))
;; Row of a live handle of that kind, or -1.
(def- row_of ((h i64) (kind i64)) -> i64
  (let ((r i64 (bit-and (shr h 36) 0xffff)))
    (return (if (and (= h (call-leaf standin_handle kind r)) (= (load-u64 rows (* r 24)) (+ kind 1))) r -1))))
;; Makes a row with the words x and y. Returns its handle, or 0 once all 65536 rows are used.
(def standin_make ((kind i64) (x i64) (y i64)) -> i64
  (let* ((n i64 (static-atomic-xadd! next-row 1)) (r i64 (bit-and n 0xffff)))
    (if (!= n r) (progn (call-leaf refuse (bytes "stand-in") (bytes "all 65536 rows are used") 2) (return 0)))
    (put-u64! rows (+ (* r 24) 8) x)
    (put-u64! rows (+ (* r 24) 16) y)
    (put-u64! rows (* r 24) (+ kind 1))
    (if (> kind 3) (call-leaf standin_add 15 1))
    (return (call-leaf standin_handle kind r))))
;; Whether h is a live handle of that kind.
(def standin_live ((h i64) (kind i64)) -> i64 (return (if (< (call-leaf row_of h kind) 0) 0 1)))
;; Whether h was a handle of that kind and is dead.
(def standin_dead ((h i64) (kind i64)) -> i64
  (let ((r i64 (bit-and (shr h 36) 0xffff)) (made i64 (static-atomic-load next-row)))
    (return (if (and (= h (call-leaf standin_handle kind r)) (< r made) (= (load-u64 rows (* r 24)) 0)) 1 0))))
;; First word of a live handle, or 0.
(def standin_word ((h i64) (kind i64)) -> i64
  (let ((r i64 (call-leaf row_of h kind)))
    (if (< r 0) (return 0))
    (return (load-u64 rows (+ (* (bit-and r 0xffff) 24) 8)))))
;; Ends a live handle and returns 0. Counter 15 is how many handles from streams on are live.
(def standin_end ((h i64) (kind i64)) -> i64
  (let ((r i64 (call-leaf row_of h kind)))
    (if (>= r 0) (put-u64! rows (* (bit-and r 0xffff) 24) 0))
    (if (and (>= r 0) (> kind 3)) (call-leaf standin_add 15 -1))
    (return 0)))

;; Row of the live block that holds the n device bytes at p, or -1.
(def- block_of ((p i64) (n i64)) -> i64
  (let ((r i64 (bit-and (shr p 36) 0xffff)) (at i64 (- (bit-and p 0xfffffffff) 0x10000)))
    (if (or (!= (shr p 52) 0xb40) (!= (load-u64 rows (* r 24)) 1) (< at 0)) (return -1))
    (let ((size i64 (load-u64 rows (+ (* r 24) 8))))
      (return (if (and (u<= n size) (u<= at (- size n))) r -1)))))
(def standin_holds ((p i64) (n i64)) -> i64 (return (if (< (call-leaf block_of p n) 0) 0 1)))
;; Host memory behind device address p, or 0.
(def- backing ((p i64)) -> i64
  (let ((host i64 (load-u64 rows (+ (* (bit-and (shr p 36) 0xffff) 24) 16))))
    (return (if (= host 0) 0 (+ host (- (bit-and p 0xfffffffff) 0x10000))))))

;; ---- Contexts ----

;; Rows 0 and 1 are the primary contexts of the two devices. Any other row is a context of the caller, on device row mod 2.
(def- a_context ((c i64)) -> i64
  (return (if (= c (call-leaf standin_handle 1 (bit-and (shr c 36) 0xffff))) 1 0)))
(def- make_key () -> i64 (return (call-leaf c_key_create (table-ref blocks 1) 0)))
(const-ptr-table bodies ((leaf-addr make_key)))
;; Offset of the stack of the calling thread.
(def- stack () -> i64
  (call-leaf c_once (table-ref blocks 2) (table-ref bodies 0))
  (let ((n i64 (call-leaf c_key_get (load-u32 key 0))))
    (if (= n 0)
      (progn (set! n (+ (static-atomic-xadd! threads 1) 1)) (call-leaf c_key_set (load-u32 key 0) n)))
    (if (or (< n 1) (> n 64)) (progn (call-leaf refuse (bytes "stand-in") (bytes "more than 64 threads") 1) (set! n 64)))
    (return (* (- n 1) 136))))
(def standin_current () -> i64
  (let* ((s i64 (call-leaf stack)) (d i64 (bit-and (load-u64 stacks s) 15))) (return (load-u64 stacks (+ (+ s 8) (shl d 3))))))
;; Pushes of the calling thread that are still open.
(def standin_depth () -> i64 (return (load-u64 stacks (call-leaf stack))))
;; Makes c the only context on the stack of the calling thread.
(def standin_bind ((c i64)) -> i64
  (let ((s i64 (call-leaf stack))) (put-u64! stacks s 0) (put-u64! stacks (+ s 8) c) (return 0)))

;; Common checks of a call that needs a current primary context: 201 without one, 400 unless ok is 1, then failure k.
(def standin_check ((ok i64) (call (slice u8)) (k i64)) -> i64
  (let ((c i64 (call-leaf standin_current)))
    (if (and (!= c (call-leaf standin_handle 1 0)) (!= c (call-leaf standin_handle 1 1)))
      (return (call-leaf refuse call (bytes "no primary context is current") 201)))
    (if (!= ok 1) (return (call-leaf refuse call (bytes "bad handle, address or size") 400)))
    (return (call-leaf standin_failing k))))

(def cuinit ((flags i64)) -> i64 (return (if (= (call-leaf uint32 flags) 0) 0 1)))
(def cudrivergetversion ((v i64)) -> i64 (return (call-leaf give32 v 12080)))
(def- a_device ((d i64)) -> i64 (return (if (u< (call-leaf uint32 d) 2) 1 0)))
(def cudeviceget ((d i64) (ordinal i64)) -> i64
  (if (= (call-leaf a_device ordinal) 0) (return (call-leaf refuse (bytes "cuDeviceGet") (bytes "no such device") 101)))
  (return (call-leaf give32 d ordinal)))
(def cudevicegetname ((name i64) (n i64) (d i64)) -> i64
  (if (< (call-leaf int32 n) 8) (return 1))
  (return (call-leaf give64 name 0x3030314120)))
;; Compute capability 8.0 and 101376 bytes of shared memory for a block.
(def cudevicegetattribute ((v i64) (attr i64) (d i64)) -> i64
  (let ((a i64 (call-leaf int32 attr)))
    (if (= (call-leaf a_device d) 0) (return (call-leaf refuse (bytes "cuDeviceGetAttribute") (bytes "no such device") 101)))
    (return (call-leaf give32 v (cond ((= a 75) 8) ((= a 97) 101376) (else 0))))))
(def cudevicetotalmem_v2 ((n i64) (d i64)) -> i64 (return (call-leaf give64 n 85899345920)))
(def cumemgetinfo_v2 ((free i64) (total i64)) -> i64
  (call-leaf give64 free 10737418240)
  (return (call-leaf give64 total 85899345920)))

(def cudeviceprimaryctxretain ((c i64) (d i64)) -> i64
  (if (= (call-leaf a_device d) 0) (return (call-leaf refuse (bytes "cuDevicePrimaryCtxRetain") (bytes "no such device") 101)))
  (call-leaf standin_add 3 1)
  (static-set! last-device (call-leaf uint32 d))
  (return (call-leaf give64 c (call-leaf standin_handle 1 (call-leaf uint32 d)))))
(def standin_last_device () -> i64 (return (static-get last-device)))
(def cudeviceprimaryctxrelease_v2 ((d i64)) -> i64
  (if (>= (call-leaf standin_add 4 1) (call-leaf standin_count 3))
    (return (call-leaf refuse (bytes "cuDevicePrimaryCtxRelease") (bytes "not retained") 201)))
  (return 0))
(def cuctxgetcurrent ((c i64)) -> i64 (return (call-leaf give64 c (call-leaf standin_current))))
(def cuctxsetcurrent ((c i64)) -> i64
  (if (and (!= c 0) (= (call-leaf a_context c) 0)) (return (call-leaf refuse (bytes "cuCtxSetCurrent") (bytes "no context") 201)))
  (let ((s i64 (call-leaf stack))) (put-u64! stacks (+ (+ s 8) (shl (bit-and (load-u64 stacks s) 15) 3)) c) (return 0)))
(def cuctxpushcurrent_v2 ((c i64)) -> i64
  (let* ((rc i64 (call-leaf standin_failing 1)) (s i64 (call-leaf stack)) (d i64 (load-u64 stacks s)))
    (if (!= rc 0) (return rc))
    (if (or (= (call-leaf a_context c) 0) (< d 0) (> d 14))
      (return (call-leaf refuse (bytes "cuCtxPushCurrent") (bytes "no context, or 15 are open") 201)))
    (put-u64! stacks (+ (+ s 16) (shl d 3)) c)
    (put-u64! stacks s (+ d 1))
    (call-leaf standin_add 5 1)
    (return 0)))
;; Failure 2 leaves the context where it is. Failure 3 is reported after the pop.
(def cuctxpopcurrent_v2 ((out i64)) -> i64
  (let* ((rc i64 (call-leaf standin_failing 2)) (s i64 (call-leaf stack)) (d i64 (load-u64 stacks s)))
    (if (!= rc 0) (return rc))
    (if (or (< d 1) (> d 15)) (return (call-leaf refuse (bytes "cuCtxPopCurrent") (bytes "no push is open") 201)))
    (if (!= out 0) (call-leaf give64 out (load-u64 stacks (+ (+ s 8) (shl d 3)))))
    (put-u64! stacks s (- d 1))
    (call-leaf standin_add 6 1)
    (return (call-leaf standin_failing 3))))
(def cuctxgetid ((c i64) (id i64)) -> i64
  (if (= (call-leaf a_context c) 0) (return (call-leaf refuse (bytes "cuCtxGetId") (bytes "no context") 201)))
  (return (call-leaf give64 id c)))
(def cuctxgetdevice ((d i64)) -> i64
  (let ((c i64 (call-leaf standin_current)))
    (if (= c 0) (return (call-leaf refuse (bytes "cuCtxGetDevice") (bytes "no context is current") 201)))
    (return (call-leaf give32 d (bit-and (shr c 36) 1)))))
(def cuctxsynchronize () -> i64 (return (call-leaf standin_check 1 (bytes "cuCtxSynchronize") 0)))

;; ---- Streams and events ----

;; Whether s is a stream of the current context. 0 is its default stream.
(def standin_stream ((s i64)) -> i64
  (return (if (or (= s 0) (and (= (call-leaf standin_live s 4) 1) (= (call-leaf standin_word s 4) (call-leaf standin_current)))) 1 0)))
(def- event_on ((e i64) (s i64)) -> i64 (return (bit-and (call-leaf standin_live e 5) (call-leaf standin_stream s))))
;; Makes a handle for out. Returns 0, or the status of a refusal or failure.
(def standin_create ((out i64) (kind i64) (x i64) (call (slice u8)) (k i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (if (= out 0) 0 1) call k)))
    (if (!= rc 0) (return rc))
    (return (call-leaf give64 out (call-leaf standin_make kind x 0)))))
;; Ends handle h. A failure k keeps it alive.
(def standin_destroy ((h i64) (kind i64) (call (slice u8)) (k i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (call-leaf standin_live h kind) call k)))
    (if (!= rc 0) (return rc))
    (return (call-leaf standin_end h kind))))

(def custreamcreate ((s i64) (flags i64)) -> i64
  (return (call-leaf standin_create s 4 (call-leaf standin_current) (bytes "cuStreamCreate") 0)))
;; The stream is gone even when this fails.
(def custreamdestroy_v2 ((s i64)) -> i64
  (let ((rc i64 (call-leaf standin_destroy s 4 (bytes "cuStreamDestroy") 0)))
    (return (if (!= rc 0) rc (call-leaf standin_failing 4)))))
(def custreamgetctx ((s i64) (c i64)) -> i64
  (if (= (call-leaf standin_live s 4) 0) (return (call-leaf refuse (bytes "cuStreamGetCtx") (bytes "no stream") 400)))
  (return (call-leaf give64 c (call-leaf standin_word s 4))))
(def custreamsynchronize ((s i64)) -> i64
  (return (call-leaf standin_check (call-leaf standin_stream s) (bytes "cuStreamSynchronize") 5)))
(def custreamwaitevent ((s i64) (e i64) (flags i64)) -> i64
  (return (call-leaf standin_check (call-leaf event_on e s) (bytes "cuStreamWaitEvent") 0)))
(def custreamiscapturing ((s i64) (out i64)) -> i64
  (call-leaf give32 out 0)
  (return (call-leaf standin_check (call-leaf standin_stream s) (bytes "cuStreamIsCapturing") 0)))
(def cueventcreate ((e i64) (flags i64)) -> i64 (return (call-leaf standin_create e 5 0 (bytes "cuEventCreate") 0)))
(def cueventdestroy_v2 ((e i64)) -> i64 (return (call-leaf standin_destroy e 5 (bytes "cuEventDestroy") 0)))
(def cueventrecord ((e i64) (s i64)) -> i64
  (return (call-leaf standin_check (call-leaf event_on e s) (bytes "cuEventRecord") 0)))
(def cueventquery ((e i64)) -> i64 (return (call-leaf standin_check (call-leaf standin_live e 5) (bytes "cuEventQuery") 0)))
(def cueventelapsedtime ((ms i64) (a i64) (b i64)) -> i64
  (call-leaf give32 ms 0x3e800000)
  (return (call-leaf standin_check (bit-and (call-leaf standin_live a 5) (call-leaf standin_live b 5))
                                   (bytes "cuEventElapsedTime") 0)))
(def cueventsynchronize ((e i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (call-leaf standin_live e 5) (bytes "cuEventSynchronize") 6)))
    (while (= (static-atomic-load gate) 1)
      (static-atomic-store! at-gate 1)
      (call-leaf c_usleep 500))
    (static-atomic-store! at-gate 0)
    (return rc)))
;; Holds every cuEventSynchronize while on is 1. Returns whether one is being held.
(def standin_gate ((on i64)) -> i64 (static-atomic-store! gate on) (return 0))
(def standin_held () -> i64 (return (static-atomic-load at-gate)))

;; ---- Memory ----

(def standin_thin ((on i64)) -> i64 (static-set! thin-memory on) (return 0))
(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (if (and (!= out 0) (> n 0) (< n 0xffff00000)) 1 0) (bytes "cuMemAlloc") 0)) (host i64 0))
    (if (!= rc 0) (return rc))
    (if (= (static-get thin-memory) 0)
      (progn (set! host (call-leaf c_calloc 1 n)) (if (= host 0) (return 2)) (call-leaf standin_add 7 1)))
    (return (call-leaf give64 out (call-leaf standin_make 0 n host)))))
(def cumemfree_v2 ((p i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (call-leaf standin_live p 0) (bytes "cuMemFree") 7)) (host i64 (call-leaf backing p)))
    (if (!= rc 0) (return rc))
    (if (!= host 0) (progn (call-leaf c_free host) (call-leaf standin_add 7 -1)))
    (return (call-leaf standin_end p 0))))
(def cumemallochost_v2 ((out i64) (n i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (if (= out 0) 0 1) (bytes "cuMemAllocHost") 0)) (p i64 0))
    (if (!= rc 0) (return rc))
    (set! p (call-leaf c_calloc 1 (if (= n 0) 1 n)))
    (if (= p 0) (return 2))
    (call-leaf standin_add 8 1)
    (return (call-leaf give64 out p))))
(def cumemfreehost ((p i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (if (= p 0) 0 1) (bytes "cuMemFreeHost") 0)))
    (if (!= rc 0) (return rc))
    (call-leaf standin_add 8 -1)
    (call-leaf c_free p)
    (return 0)))

;; Whether the n device bytes at p are in a live block and s is a stream to copy them on.
(def- span_on ((p i64) (n i64) (s i64)) -> i64 (return (bit-and (call-leaf standin_holds p n) (call-leaf standin_stream s))))
;; Copies n bytes from host memory to the device, or back. Thin memory takes no bytes and gives zeros.
(def- to_device ((d i64) (from i64) (n i64) (rc i64)) -> i64
  (if (!= rc 0) (return rc))
  (if (!= (call-leaf backing d) 0) (call-leaf c_memcpy (call-leaf backing d) from n))
  (return 0))
(def- to_host ((d i64) (from i64) (n i64) (rc i64)) -> i64
  (if (!= rc 0) (return rc))
  (if (= (call-leaf backing from) 0) (call-leaf c_memset d 0 n) (call-leaf c_memcpy d (call-leaf backing from) n))
  (return 0))
(def- fill ((d i64) (v i64) (n i64) (rc i64)) -> i64
  (if (!= rc 0) (return rc))
  (if (!= (call-leaf backing d) 0) (call-leaf c_memset (call-leaf backing d) (bit-and v 255) n))
  (return 0))

(def cumemcpyhtod_v2 ((d i64) (from i64) (n i64)) -> i64
  (return (call-leaf to_device d from n (call-leaf standin_check (call-leaf standin_holds d n) (bytes "cuMemcpyHtoD") 0))))
(def cumemcpyhtodasync_v2 ((d i64) (from i64) (n i64) (s i64)) -> i64
  (return (call-leaf to_device d from n (call-leaf standin_check (call-leaf span_on d n s) (bytes "cuMemcpyHtoDAsync") 0))))
(def cumemcpydtoh_v2 ((d i64) (from i64) (n i64)) -> i64
  (return (call-leaf to_host d from n (call-leaf standin_check (call-leaf standin_holds from n) (bytes "cuMemcpyDtoH") 0))))
(def cumemcpydtohasync_v2 ((d i64) (from i64) (n i64) (s i64)) -> i64
  (return (call-leaf to_host d from n (call-leaf standin_check (call-leaf span_on from n s) (bytes "cuMemcpyDtoHAsync") 0))))
(def cumemcpydtodasync_v2 ((d i64) (from i64) (n i64) (s i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (bit-and (call-leaf span_on d n s) (call-leaf standin_holds from n))
                                         (bytes "cuMemcpyDtoDAsync") 0)))
    (if (and (= rc 0) (!= (call-leaf backing d) 0) (!= (call-leaf backing from) 0))
      (call-leaf c_memcpy (call-leaf backing d) (call-leaf backing from) n))
    (return rc)))
(def cumemsetd8_v2 ((d i64) (v i64) (n i64)) -> i64
  (return (call-leaf fill d v n (call-leaf standin_check (call-leaf standin_holds d n) (bytes "cuMemsetD8") 0))))
(def cumemsetd8async ((d i64) (v i64) (n i64) (s i64)) -> i64
  (return (call-leaf fill d v n (call-leaf standin_check (call-leaf span_on d n s) (bytes "cuMemsetD8Async") 0))))

;; ---- Graphs ----

(def custreambegincapture_v2 ((s i64) (mode i64)) -> i64
  (return (call-leaf standin_check (call-leaf standin_stream s) (bytes "cuStreamBeginCapture") 0)))
(def custreamendcapture ((s i64) (out i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (call-leaf standin_stream s) (bytes "cuStreamEndCapture") 0)))
    (if (!= rc 0) (return rc))
    (call-leaf standin_add 9 1)
    (call-leaf standin_add 10 1)
    (return (call-leaf give64 out (call-leaf standin_make 6 0 0)))))
;; Every graph has two nodes of the type that standin_node_type sets.
(def cugraphgetnodes ((g i64) (nodes i64) (count i64)) -> i64
  (if (= (call-leaf standin_live g 6) 0) (return (call-leaf refuse (bytes "cuGraphGetNodes") (bytes "no graph") 400)))
  (if (!= nodes 0)
    (progn
      (if (u< (call-leaf ld64 count) 2) (return (call-leaf refuse (bytes "cuGraphGetNodes") (bytes "no room for two nodes") 1)))
      (call-leaf give64 nodes (call-leaf standin_handle 8 0))
      (call-leaf give64 (+ nodes 8) (call-leaf standin_handle 8 1))))
  (return (call-leaf give64 count 2)))
(def standin_node_type ((v i64)) -> i64 (static-set! node-type v) (return 0))
(def cugraphnodegettype ((node i64) (out i64)) -> i64
  (if (and (!= node (call-leaf standin_handle 8 0)) (!= node (call-leaf standin_handle 8 1)))
    (return (call-leaf refuse (bytes "cuGraphNodeGetType") (bytes "no node") 400)))
  (return (call-leaf give32 out (static-get node-type))))
(def cugraphinstantiatewithflags ((out i64) (g i64) (flags i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (call-leaf standin_live g 6) (bytes "cuGraphInstantiate") 8)))
    (if (!= rc 0) (return rc))
    (call-leaf standin_add 11 1)
    (return (call-leaf give64 out (call-leaf standin_make 7 0 0)))))
(def- graph_on ((ge i64) (s i64)) -> i64 (return (bit-and (call-leaf standin_live ge 7) (call-leaf standin_stream s))))
(def cugraphupload ((ge i64) (s i64)) -> i64
  (return (call-leaf standin_check (call-leaf graph_on ge s) (bytes "cuGraphUpload") 0)))
(def cugraphlaunch ((ge i64) (s i64)) -> i64
  (return (call-leaf standin_check (call-leaf graph_on ge s) (bytes "cuGraphLaunch") 0)))
(def cugraphexecdestroy ((ge i64)) -> i64
  (let ((rc i64 (call-leaf standin_destroy ge 7 (bytes "cuGraphExecDestroy") 9)))
    (if (= rc 0) (call-leaf standin_add 11 -1))
    (return rc)))
(def cugraphdestroy ((g i64)) -> i64
  (let ((rc i64 (call-leaf standin_destroy g 6 (bytes "cuGraphDestroy") 10)))
    (if (= rc 0) (call-leaf standin_add 10 -1))
    (return rc)))

;; ---- PTX text ----

;; First place of pat in text between i and end, or -1.
(def- find ((text (slice u8)) (i i64) (end i64) (pat (slice u8))) -> i64
  (while (<= (+ i (len pat)) end)
    (if (= (at text i) (at pat 0))
      (if (= (slice-memcmp text i pat 0 (len pat)) 0) (return i)))
    (set! i (+ i 1)))
  (return -1))
;; Whether pat is at i in text.
(def- starts ((text (slice u8)) (i i64) (pat (slice u8))) -> i64
  (return (if (= (call-leaf find text i (+ i (len pat)) pat) i) 1 0)))
;; The decimal number at i.
(def- decimal ((text (slice u8)) (i i64)) -> i64
  (let ((v i64 0))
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

;; Records the parameters declared from i to end for the kernel at o. Returns 0, or -1 for more than 64.
(def- read_params ((text (slice u8)) (i i64) (end i64) (o i64)) -> i64
  (let ((n i64 0) (wide i64 0) (addresses i64 0) (q i64 (call-leaf find text i end (bytes ".param ."))))
    (while (>= q 0)
      (if (> n 63) (return -1))
      (if (= (at text (+ q 9)) 54) (set! wide (bit-or wide (shl 1 n))))
      (if (= (call-leaf starts text q (bytes ".param .u64 ")) 1) (set! addresses (bit-or addresses (shl 1 n))))
      (set! n (+ n 1))
      (set! q (call-leaf find text (+ q 8) end (bytes ".param ."))))
    (field-put! Kernel params kernels o n)
    (field-put! Kernel wide kernels o wide)
    (field-put! Kernel addresses kernels o addresses)
    (return 0)))

;; Records the kernel whose name starts at i. Returns where its body starts, or -1.
(def- read_entry ((text (slice u8)) (i i64) (lib i64)) -> i64
  (let* ((k i64 (static-get kernel-count)) (o i64 (* k 80)) (open i64 (call-leaf find text i (len text) (bytes "(")))
         (n i64 (- open i)) (body i64 (if (< open 0) -1 (call-leaf find text open (len text) (bytes "{")))) (req i64 0) (j i64 0))
    (if (or (< body 0) (< n 1) (> n 79) (< k 0) (> k 127)) (return -1))
    (if (>= (call-leaf kernel_named text i n lib) 0) (return -1))
    (if (< (call-leaf read_params text open body o) 0) (return -1))
    (while (< j n)
      (put! names (+ (* k 80) j) (at text (+ i j)))
      (set! j (+ j 1)))
    (set! req (call-leaf find text open body (bytes ".reqntid ")))
    (field-put! Kernel library kernels o lib)
    (field-put! Kernel reqntid kernels o (if (< req 0) 0 (call-leaf decimal text (+ req 9))))
    (field-put! Kernel handle kernels o (call-leaf standin_make 3 k 0))
    (static-set! kernel-count (+ k 1))
    (return body)))

(def culibraryloaddata ((out i64) (code i64) (o i64) (ov i64) (on i64) (lo i64) (lv i64) (ln i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (if (= code 0) 0 1) (bytes "cuLibraryLoadData") 11)) (lib i64 0) (i i64 0))
    (if (!= rc 0) (return rc))
    (let ((text (slice u8) (slice-from-addr code (call-leaf c_strlen code))))
      (if (< (call-leaf find text 0 (len text) (bytes ".version ")) 0)
        (return (call-leaf refuse (bytes "cuLibraryLoadData") (bytes "no PTX") 200)))
      (if (< (call-leaf find text 0 (len text) (bytes ".target sm_80")) 0)
        (return (call-leaf refuse (bytes "cuLibraryLoadData") (bytes "no binary for sm_80") 209)))
      (set! lib (call-leaf standin_make 2 0 0))
      (set! i (call-leaf find text 0 (len text) (bytes ".visible .entry ")))
      (while (>= i 0)
        (set! i (call-leaf read_entry text (+ i 16) lib))
        (if (< i 0) (return (call-leaf refuse (bytes "cuLibraryLoadData") (bytes "bad kernel, or over 64 parameters") 218)))
        (set! i (call-leaf find text i (len text) (bytes ".visible .entry ")))))
    (call-leaf standin_add 1 1)
    (return (call-leaf give64 out lib))))

(def culibrarygetkernel ((out i64) (lib i64) (name i64)) -> i64
  (let ((k i64 -1))
    (if (or (= (call-leaf standin_live lib 2) 0) (= name 0))
      (return (call-leaf refuse (bytes "cuLibraryGetKernel") (bytes "no library or name") 400)))
    (let ((text (slice u8) (slice-from-addr name (call-leaf c_strlen name))))
      (set! k (call-leaf kernel_named text 0 (len text) lib)))
    (if (or (< k 0) (> k 127)) (return (call-leaf refuse (bytes "cuLibraryGetKernel") (bytes "no such kernel") 500)))
    (return (call-leaf give64 out (field-get Kernel handle kernels (* k 80))))))

;; ---- Launches ----

;; Reads the value behind each of the n parameters into values. params holds the addresses of their cells. An address must
;; be null or lie in a live block. The kernels of the three engines take no plain number as .u64. Returns 1 if all are good.
(def- read_values ((o i64) (params i64)) -> i64
  (let ((i i64 0) (n i64 (field-get Kernel params kernels o)) (wide i64 (field-get Kernel wide kernels o))
        (addresses i64 (field-get Kernel addresses kernels o)) (cell i64 0) (v i64 0))
    (while (and (< i n) (< i 64))
      (set! cell (call-leaf ld64 (+ params (shl i 3))))
      (if (or (= cell 0) (u>= cell (shl 1 52))) (return 0))
      (set! v (if (= (bit-and (shr wide i) 1) 1) (call-leaf ld64 cell) (call-leaf ld32 cell)))
      (if (and (= (bit-and (shr addresses i) 1) 1) (!= v 0) (= (call-leaf standin_holds v 1) 0)) (return 0))
      (put-u64! values (shl i 3) v)
      (set! i (+ i 1)))
    (return 1)))
;; Whether the sizes of a launch are legal: no zero, a grid within the limits, .reqntid blocks and 48 KiB of memory.
(def- sizes_ok ((req i64)) -> i64
  (let ((gx i64 (load-u64 sizes 0)) (gy i64 (load-u64 sizes 8)) (gz i64 (load-u64 sizes 16)) (bx i64 (load-u64 sizes 24))
        (by i64 (load-u64 sizes 32)) (bz i64 (load-u64 sizes 40)))
    (if (or (= gx 0) (= gy 0) (= gz 0) (> gx 0x7fffffff) (> gy 65535) (> gz 65535)) (return 0))
    (if (or (= bx 0) (= by 0) (= bz 0) (> bx 1024) (> by 1024) (> bz 64) (> (* (* bx by) bz) 1024)) (return 0))
    (if (and (!= req 0) (or (!= bx req) (!= by 1) (!= bz 1))) (return 0))
    (return (if (u<= (load-u64 sizes 48) 49152) 1 0))))

(def culaunchkernel ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (s i64) (params i64)
                     (extra i64)) -> i64
  (let* ((k i64 (bit-and (call-leaf standin_word f 3) 127)) (o i64 (* k 80))
         (rc i64 (call-leaf standin_check (bit-and (call-leaf standin_live f 3) (call-leaf standin_stream s))
                                          (bytes "cuLaunchKernel") 12)))
    (if (!= rc 0) (return rc))
    (put-u64! sizes 0 (call-leaf uint32 gx))
    (put-u64! sizes 8 (call-leaf uint32 gy))
    (put-u64! sizes 16 (call-leaf uint32 gz))
    (put-u64! sizes 24 (call-leaf uint32 bx))
    (put-u64! sizes 32 (call-leaf uint32 by))
    (put-u64! sizes 40 (call-leaf uint32 bz))
    (put-u64! sizes 48 (call-leaf uint32 smem))
    (if (= (call-leaf sizes_ok (field-get Kernel reqntid kernels o)) 0)
      (return (call-leaf refuse (bytes "cuLaunchKernel") (bytes "grid, block or shared memory") 1)))
    (if (or (= params 0) (= (call-leaf read_values o params) 0))
      (return (call-leaf refuse (bytes "cuLaunchKernel") (bytes "parameter cell or address") 1)))
    (static-set! last-kernel k)
    (call-leaf standin_add 2 1)
    (return 0)))

;; The last launch: size i in the order of cuLaunchKernel, the value of parameter i, and the address of the kernel's name.
(def standin_size ((i i64)) -> i64 (return (if (u< i 7) (load-u64 sizes (shl i 3)) -1)))
(def standin_value ((i i64)) -> i64 (return (load-u64 values (shl (bit-and i 63) 3))))
(def standin_name () -> i64
  (return (+ (table-ref blocks 3) (* (static-get last-kernel) 80))))
