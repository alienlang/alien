;;; Smallest NCCL library that two daemons on one host can use without a GPU. Both ranks map the file that the environment
;;; variable ALIEN_ML_MOCK_IPC_FILE names, which starts with zeros, and exchange all-gather blocks through it. The other
;;; collectives only copy their input. Results: 0 success, 1 unhandled CUDA or system error, 4 invalid argument.

(extern-leaf c_getenv "getenv" ((name (slice u8) :borrowed)) -> i64)
(extern-leaf c_open "open" ((path i64) (flags i64)) -> i32)
(extern-leaf c_close "close" ((fd i64)) -> void)
(extern-leaf c_mmap "mmap" ((at i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64)
(extern-leaf c_munmap "munmap" ((p i64) (n i64)) -> void)
(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(extern-leaf c_free "free" ((p i64)) -> void)
(extern-leaf c_memset "memset" ((p i64) (v i64) (n i64)) -> i64)
(extern-leaf c_memcpy "memcpy" ((to i64) (from i64) (n i64)) -> i64)
(extern-leaf c_memmove "memmove" ((to i64) (from i64) (n i64)) -> i64)
(extern-leaf c_time "time" ((out i64)) -> i64)
(extern-leaf c_usleep "usleep" ((us i64)) -> void)

(const-cstr file-variable "ALIEN_ML_MOCK_IPC_FILE")
;; Rank r counts its rounds in seq[r] once its block is in place, and in ack[r] once it has read both blocks.
(struct-layout Shared (seq (array u32 2)) (ack (array u32 2)) (blocks (array u8 32768)))
(struct-layout Comm (rank u32) (ranks u32) (step u32) (shared u64))

;; Typed views of an address.
(def- words ((p i64)) -> (values (ptr u32 mut) i64) (return (values p 0)))
(def- wide ((p i64)) -> (values (ptr u64 mut) i64) (return (values p 0)))
(def- word-at ((p i64)) -> i64 (let-mv ((w (ptr u32 mut)) (z i64)) (call-leaf words p) (return (ptr-load-u32 w z))))
(def- put-word ((p i64) (v i64)) -> i64 (let-mv ((w (ptr u32 mut)) (z i64)) (call-leaf words p) (ptr-put-u32! w z v) (return 0)))
(def- wide-at ((p i64)) -> i64 (let-mv ((w (ptr u64 mut)) (z i64)) (call-leaf wide p) (return (ptr-load-u64 w z))))
(def- put-wide ((p i64) (v i64)) -> i64 (let-mv ((w (ptr u64 mut)) (z i64)) (call-leaf wide p) (ptr-put-u64! w z v) (return 0)))

;; Publishes everything that this rank wrote before, by storing v in the shared counter at p.
(def- publish ((p i64) (v i64)) -> i64
  (let-mv ((w (ptr u32 mut)) (z i64)) (call-leaf words p) (atomic-store-rel-u32! w z v) (return 0)))

;; Waits until the shared counter at p reaches want, polling every 200 us. Returns 0 after 10 seconds without that.
(def- reached ((p i64) (want i64)) -> i64
  (let ((start i64 (call-leaf c_time 0)))
    (let-mv ((w (ptr u32 mut)) (z i64)) (call-leaf words p)
      (while (< (atomic-load-acq-u32 w z) want)
        (if (>= (- (call-leaf c_time 0) start) 10) (return 0))
        (call-leaf c_usleep 200)))
    (return 1)))

(def ipc_version ((out i64)) -> i32 (attrs (link-name "ncclGetVersion"))
  (if (!= out 0) (call-leaf put-word out 22105))
  (return 0))

;; The id is "MOCK_IPC_2R" and zeros up to 128 bytes.
(def ipc_unique_id ((out i64)) -> i32 (attrs (link-name "ncclGetUniqueId"))
  (if (!= out 0)
    (progn (call-leaf c_memset out 0 128)
           (call-leaf put-wide out 0x4350495f4b434f4d)
           (call-leaf put-word (+ out 8) 0x52325f)))
  (return 0))

;; Joins rank to the group of two whose file the environment names.
(def- join ((out i64) (ranks i64) (rank i64)) -> i64
  (let ((path i64 (call-leaf c_getenv file-variable)) (fd i64 0) (shared i64 0) (comm i64 0))
    (if (or (= path 0) (!= ranks 2) (< rank 0) (>= rank 2)) (return 4))
    (set! fd (call-leaf c_open path 2))
    (if (< fd 0) (return 1))
    (set! shared (call-leaf c_mmap 0 (sizeof Shared) 3 1 fd 0))
    (call-leaf c_close fd)
    (if (= shared -1) (return 1))
    (set! comm (call-leaf c_calloc 1 (sizeof Comm)))
    (if (= comm 0) (progn (call-leaf c_munmap shared (sizeof Shared)) (return 1)))
    (call-leaf put-word (+ comm (offsetof Comm rank)) rank)
    (call-leaf put-word (+ comm (offsetof Comm ranks)) ranks)
    (call-leaf put-wide (+ comm (offsetof Comm shared)) shared)
    (if (!= out 0) (call-leaf put-wide out comm))
    (return 0)))

;; ncclCommInitRank takes the 128 bytes of the id by value. On x86-64 they are on the stack, which leaves three register
;; arguments, and AArch64 passes their address between the other two. The linker gives the one for this host the C name.
(def ipc_join_x64 ((out i64) (ranks i32) (rank i32)) -> i32 (return (call-leaf join out ranks rank)))
(def ipc_join_a64 ((out i64) (ranks i32) (id i64) (rank i32)) -> i32 (return (call-leaf join out ranks rank)))

(def- leave ((comm i64)) -> i64
  (let ((shared i64 0))
    (if (= comm 0) (return 0))
    (set! shared (call-leaf wide-at (+ comm (offsetof Comm shared))))
    (if (!= shared 0) (call-leaf c_munmap shared (sizeof Shared)))
    (call-leaf c_free comm)
    (return 0)))
(def ipc_destroy ((comm i64)) -> i32 (attrs (link-name "ncclCommDestroy")) (return (call-leaf leave comm)))
(def ipc_abort ((comm i64)) -> i32 (attrs (link-name "ncclCommAbort")) (return (call-leaf leave comm)))

(def ipc_async_error ((comm i64) (out i64)) -> i32 (attrs (link-name "ncclCommGetAsyncError"))
  (if (!= out 0) (call-leaf put-word out 0))
  (return 0))
(def ipc_group_start () -> i32 (attrs (link-name "ncclGroupStart")) (return 0))
(def ipc_group_end () -> i32 (attrs (link-name "ncclGroupEnd")) (return 0))

;; Bytes of n elements: one each for the 8-bit types 0 and 1, two for F16 (6) and BF16 (9), and four for the rest, which is
;; enough for what the daemon sends here.
(def- bytes-of ((n i64) (type i64)) -> i64
  (return (* n (cond ((u<= type 1) 1) ((or (= type 6) (= type 9)) 2) (else 4)))))

;; Both ranks put their block into the file, wait for the other one, copy both out, and wait until the other one has too.
(def ipc_all_gather ((from i64) (to i64) (n i64) (type u32) (comm i64) (stream i64)) -> i32 (attrs (link-name "ncclAllGather"))
  (let ((size i64 (call-leaf bytes-of n type)) (shared i64 0) (r i64 0) (peer i64 0) (step i64 0) (blocks i64 0))
    (if (= comm 0) (return 4))
    (set! shared (call-leaf wide-at (+ comm (offsetof Comm shared))))
    (if (or (= shared 0) (u> size 16384)) (return 4))
    (set! r (call-leaf word-at (+ comm (offsetof Comm rank))))
    (set! peer (- 1 r))
    (set! step (+ (call-leaf word-at (+ comm (offsetof Comm step))) 1))
    (call-leaf put-word (+ comm (offsetof Comm step)) step)
    (set! blocks (+ shared (offsetof Shared blocks)))
    (call-leaf c_memcpy (+ blocks (* r 16384)) from size)
    (call-leaf publish (+ (+ shared (offsetof Shared seq)) (* 4 r)) step)
    (if (= (call-leaf reached (+ (+ shared (offsetof Shared seq)) (* 4 peer)) step) 0) (return 1))
    (call-leaf c_memcpy (+ to (* r size)) (+ blocks (* r 16384)) size)
    (call-leaf c_memcpy (+ to (* peer size)) (+ blocks (* peer 16384)) size)
    (call-leaf publish (+ (+ shared (offsetof Shared ack)) (* 4 r)) step)
    (return (if (= (call-leaf reached (+ (+ shared (offsetof Shared ack)) (* 4 peer)) step) 0) 1 0))))

;; What the other collectives do: the input becomes the output.
(def- echo ((from i64) (to i64) (n i64) (type i64)) -> i64
  (if (and (!= from 0) (!= to 0) (!= from to) (!= n 0)) (call-leaf c_memmove to from (call-leaf bytes-of n type)))
  (return 0))
(def ipc_all_reduce ((from i64) (to i64) (n i64) (type u32) (op i64) (comm i64) (stream i64)) -> i32
  (attrs (link-name "ncclAllReduce")) (return (call-leaf echo from to n type)))
(def ipc_reduce_scatter ((from i64) (to i64) (n i64) (type u32) (op i64) (comm i64) (stream i64)) -> i32
  (attrs (link-name "ncclReduceScatter")) (return (call-leaf echo from to n type)))
(def ipc_broadcast ((from i64) (to i64) (n i64) (type u32) (root i64) (comm i64) (stream i64)) -> i32
  (attrs (link-name "ncclBroadcast")) (return (call-leaf echo from to n type)))
