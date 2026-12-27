;;; Threads, TLS keys and a few libc calls for the freestanding AArch64 Linux hosts, which run under qemu-aarch64 without a
;;; libc. cs_a64.S -DA64_HOST_RT holds what needs a register or another stack: _start, the clone call, the entry of a new thread, and
;;; the thread pointer, which it passes to these leaves as `self`. An int argument leaves the upper register half undefined,
;;; so a leaf that uses one masks it first.

;; Thread blocks, 512 bytes each. Block 0 belongs to the main thread. TPIDR_EL0 and pthread_t are the block's address.
;; Words 0..31 are TLS slots (key 0 is never handed out). The others:
;;   32 1 while the thread runs; the kernel clears it and wakes its futex at exit
;;   33 stack base, 34 stack size, 35 initial sp, 36 entry point, 37 argument of the next call, 38 result
;;   39 1 while the block is taken, 40 1 when the stack is ours to unmap, 41 1 once word 38 is set
;;   42 the mark 0x7468726561643634 from creation until the thread is joined, 43 the next TLS key whose destructor may run
(static-buf hrt_threads 33280 :align 64 :export)

;; Next free key; keys are never reused. Destructor of each key.
(static-i64 next-key 1 :atomic)
(static-buf dtors 256)
(static-i64 tls-reads 0 :atomic)

;; sp at _start.
(static-i64 entry_sp 0 :export)

;; Kernel errors (-4095..-1) become -1; there is no errno.
(def- c_ret ((r i64)) -> i64 (return (if (u>= r -4095) -1 r)))

;; void *mmap(void *, size_t, int, int, int, off_t) and int mprotect(void *, size_t, int).
(def mmap ((p c-ptr) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> c-ptr
  (return (call-leaf c_ret (linux-syscall 222 p n (bit-and prot 0xffffffff) (bit-and flags 0xffffffff) (bit-and fd 0xffffffff) off))))
(def mprotect ((p c-ptr) (n i64) (prot i64)) -> i64
  (return (call-leaf c_ret (linux-syscall 226 p n (bit-and prot 0xffffffff)))))
(def- munmap ((p c-ptr) (n i64)) -> i64 (return (linux-syscall 215 p n)))
;; Wait (op 0) while the 32-bit word at p holds v, or wake (op 1) up to v waiters.
(def- futex ((p i64) (op i64) (v i64)) -> i64 (return (linux-syscall 98 p op v)))

;; No environment and no auxiliary vector.
(def getenv ((name c-ptr)) -> c-ptr (return 0))
(def getauxval ((type u64)) -> u64 (return 0))

;; Record the main thread's stack: the 4 MiB below the page that holds the initial sp.
(def hrt_main_init ((sp i64)) -> i64
  (static-set! entry_sp sp)
  (put-u64! hrt_threads 264 (- (bit-and sp -4096) 4194304))
  (put-u64! hrt_threads 272 4194304)
  (put-u64! hrt_threads 312 1)
  (return 0))

;; Take a free block for a thread that will run fn(arg) on the attribute's stack, or on a new 2 MiB one. Returns the block's
;; offset in hrt_threads, or a negative errno value.
(def hrt_thread_new ((attr (ptr u64)) (fn i64) (arg i64)) -> i64
  (let ((i i64 1) (base i64 0) (size i64 2097152))
    (while (and (< i 65) (!= (atomic-cas-u64! hrt_threads (+ (shl i 9) 312) 0 1) 0)) (set! i (+ i 1)))
    (if (or (< i 1) (>= i 65)) (return -11))
    (if (not (ptr-null? attr))
      (if (and (!= (ptr-load-u64 attr 0) 0) (u>= (ptr-load-u64 attr 1) 65536))
        (progn (set! base (ptr-load-u64 attr 0)) (set! size (ptr-load-u64 attr 1)))))
    (let ((o i64 (shl i 9)))
      (slice-memset! hrt_threads o 0 312)
      (put-u64! hrt_threads (+ o 320) (if (= base 0) 1 0))
      (put-u64! hrt_threads (+ o 328) 0)
      (if (= base 0)
        (set! base (call-leaf mmap 0 size 3 0x22 -1 0)))
      (if (= base -1)
        (progn (atomic-store-rel-u64! hrt_threads (+ o 312) 0) (return -12)))
      (put-u64! hrt_threads (+ o 256) 1)
      (put-u64! hrt_threads (+ o 264) base)
      (put-u64! hrt_threads (+ o 272) size)
      (put-u64! hrt_threads (+ o 280) (bit-and (+ base size) -16))
      (put-u64! hrt_threads (+ o 288) fn)
      (put-u64! hrt_threads (+ o 296) arg)
      (put-u64! hrt_threads (+ o 336) 0x7468726561643634)
      (put-u64! hrt_threads (+ o 344) 1)
      (return o))))

;; Unmap the thread's own stack and give its block back.
(def- release ((t0 (ptr u64 mut))) -> i64
  (if (= (ptr-load-u64 t0 40) 1)
    (call-leaf munmap (ptr-load-u64 t0 33) (ptr-load-u64 t0 34)))
  (ptr-put-u64! t0 42 0)
  (atomic-store-rel-u64! t0 39 0)
  (return 0))

;; Finish pthread_create with the result of clone: store the thread, or give everything back.
(def hrt_thread_started ((out (ptr u64 mut)) (t0 (ptr u64 mut)) (rc i64)) -> i64
  (if (< rc 0) (progn (call-leaf release t0) (return 11)))
  (ptr-put-u64! out 0 (ptr-addr t0))
  (return 0))

;; Called with the result of the thread function, and again after each key destructor. Returns the next destructor to run,
;; with its argument in word 37, or 0. The scan runs once, in key order, as the C runtime's did: a destructor that sets
;; its own key again can't keep the thread alive.
(def hrt_thread_next ((r i64) (self (ptr u64 mut))) -> i64
  (if (= (ptr-load-u64 self 41) 0)
    (progn (ptr-put-u64! self 38 r) (ptr-put-u64! self 41 1)))
  (let ((k i64 (ptr-load-u64 self 43)))
    (if (< k 1) (set! k 1))
    (while (< k 32)
      (let ((v i64 (ptr-load-u64 self k)) (d i64 (load-u64 dtors (shl k 3))))
        (set! k (+ k 1))
        (ptr-put-u64! self 43 k)
        (if (and (!= v 0) (!= d 0))
          (progn (ptr-put-u64! self (- k 1) 0) (ptr-put-u64! self 37 v) (return d)))))
    (return 0)))

;; int pthread_join(pthread_t, void **): wait until the kernel has cleared word 32, so nothing runs on the stack any more. A
;; handle that is no thread, or one that was joined before, ends the process with status 97.
(def pthread_join ((t0 (ptr u64 mut)) (res (ptr u64 mut))) -> i64
  (if (!= (ptr-load-u64 t0 42) 0x7468726561643634) (return (linux-syscall 94 97)))
  (while (!= (atomic-load-acq-u64 t0 32) 0)
    (call-leaf futex (+ (ptr-addr t0) 256) 0 1))
  (if (not (ptr-null? res)) (ptr-put-u64! res 0 (ptr-load-u64 t0 38)))
  (return (call-leaf release t0)))
;; EBUSY (16) while the thread runs. The mark comes first: a buffer that is no thread often has something in word 32, and
;; reading that as a running thread would return EBUSY for a handle pthread_join ends the process on.
(def pthread_tryjoin_np ((t0 (ptr u64 mut)) (res (ptr u64 mut))) -> i64
  (if (!= (ptr-load-u64 t0 42) 0x7468726561643634) (return (linux-syscall 94 97)))
  (if (!= (atomic-load-acq-u64 t0 32) 0) (return 16))
  (return (call-leaf pthread_join t0 res)))

;; Attributes are two words: stack base and stack size.
(def pthread_attr_setstack ((a (ptr u64 mut)) (base c-ptr) (size i64)) -> i64
  (ptr-put-u64! a 0 base)
  (ptr-put-u64! a 1 size)
  (return 0))
(def pthread_attr_init ((a (ptr u64 mut))) -> i64
  (return (call-leaf pthread_attr_setstack a 0 0)))
(def pthread_attr_destroy ((a c-ptr)) -> i64 (return 0))
(def pthread_getattr_np ((t0 (ptr u64)) (a (ptr u64 mut))) -> i64
  (return (call-leaf pthread_attr_setstack a (ptr-load-u64 t0 33) (ptr-load-u64 t0 34))))
(def pthread_attr_getstack ((a (ptr u64)) (base (ptr u64 mut)) (size (ptr u64 mut))) -> i64
  (ptr-put-u64! base 0 (ptr-load-u64 a 0))
  (ptr-put-u64! size 0 (ptr-load-u64 a 1))
  (return 0))

;; TLS keys. Deleting a key clears it in every thread, because the library may delete a key that other threads still hold.
(def pthread_key_create ((key (ptr u32 mut)) (dtor i64)) -> i64
  (let ((k i64 (static-atomic-xadd! next-key 1)))
    (if (>= k 32) (return 11))
    (put-u64! dtors (shl k 3) dtor)
    (ptr-put-u32! key 0 k)
    (return 0)))
(def pthread_key_delete ((key i64)) -> i64
  (let ((k i64 (bit-and key 0xffffffff)) (i i64 0))
    (if (>= k 32) (return 22))
    (put-u64! dtors (shl k 3) 0)
    (while (< i 65) (put-u64! hrt_threads (+ (shl i 9) (shl k 3)) 0) (set! i (+ i 1)))
    (return 0)))

;; pthread_getspecific and pthread_setspecific of the thread self. cabi_tls_reads counts the lookups: a call that takes the
;; fast path makes none.
(def hrt_getspecific ((key i64) (self (ptr u64))) -> i64
  (let ((k i64 (bit-and key 0xffffffff)))
    (static-atomic-xadd! tls-reads 1)
    (return (if (< k 32) (ptr-load-u64 self k) 0))))
(def hrt_setspecific ((key i64) (v i64) (self (ptr u64 mut))) -> i64
  (let ((k i64 (bit-and key 0xffffffff)))
    (if (>= k 32) (return 22))
    (ptr-put-u64! self k v)
    (return 0)))
(def cabi_tls_reads () -> i64 (return (static-atomic-load tls-reads)))

;; pthread barriers: word 0 threads that have arrived, word 1 completed rounds, word 2 thread count.
(def pthread_barrier_init ((b (ptr u32 mut)) (attr c-ptr) (n i64)) -> i64
  (ptr-put-u32! b 0 0)
  (ptr-put-u32! b 1 0)
  (ptr-put-u32! b 2 (bit-and n 0xffffffff))
  (return 0))
(def pthread_barrier_destroy ((b c-ptr)) -> i64 (return 0))
(def pthread_barrier_wait ((b (ptr u32 mut))) -> i64
  (let ((round i64 (atomic-load-acq-u32 b 1)))
    (if (= (+ (atomic-xadd-u32! b 0 1) 1) (ptr-load-u32 b 2))
      (progn (atomic-store-rel-u32! b 0 0)
             (atomic-store-rel-u32! b 1 (+ round 1))
             (call-leaf futex (+ (ptr-addr b) 4) 1 0x7fffffff)
             (return -1)))
    (while (= (atomic-load-acq-u32 b 1) round)
      (call-leaf futex (+ (ptr-addr b) 4) 0 round))
    (return 0)))

;; Address of a symbol in the table of the linked cs_a64.S, or 0. Entries are 40 bytes: a zero-padded name and the address.
(def hrt_dlsym ((name (ptr u8)) (tab (slice u8))) -> i64
  (let ((o i64 0))
    (while (<= o (- (len tab) 40))
      (let ((i i64 0))
        (while (and (< i 32) (= (ptr-load-u8 name i) (at tab (+ o i))) (!= (at tab (+ o i)) 0)) (set! i (+ i 1)))
        (if (and (< i 32) (= (ptr-load-u8 name i) (at tab (+ o i))))
          (return (load-u64 tab (+ o 32)))))
      (set! o (+ o 40)))
    (return 0)))

;; The dual-arch hosts ask for these (see cabi_x64_rt.als): this is the freestanding runtime, and it has no arm that counts
;; iterations.
(def cabi_is_fs () -> i64 (return 1))
(def cabi_mt_tick () -> i64 (return 0))
(def cabi_fn_word ((fn i64)) -> i64 (return fn))

;; Fill 4 KiB of dead stack with v, so that a library cannot pass by reading what an earlier call left there. Returning one
;; of the words keeps the stores.
(def cabi_scrub ((v i64)) -> i64
  (let ((i i64 0))
    (local-buf b 4096)
    (while (< i 4096) (put-u64! b i v) (set! i (+ i 8)))
    (return (load-u64 b (bit-and v 4088)))))
