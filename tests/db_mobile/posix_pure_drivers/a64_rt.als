;;; The libc subset the freestanding AArch64 drivers need, in Typed Alien-S.
;;; The runner links this instead of a sysroot, which the AArch64 check has never required. Allocations are
;;; tracked mappings, so a driver that leaks one or frees a pointer it doesn't own fails the run instead of
;;; passing quietly under emulation. Guard pages and the strstr oracle don't run in this build, so signal and
;;; dlsym fail closed here rather than pretending to work.

;; Live mappings as (address, length) pairs. Address 0 marks a free entry, and pleaf_exit requires the
;; table to be empty.
(static-buf live 4096)

;; Offset of the first entry with address p, or 4096 when there is none.
(def- live_at ((p i64)) -> i64
  (let ((i i64 0))
    (while (and (< i 4096) (!= (load-u64 live i) p)) (set! i (+ i 16)))
    (return i)))

;; Kernel errors become -1, as the C calls report them. There is no errno.
(def- c_ret ((r i64)) -> i64
  (return (if (u>= r -4095) -1 r)))

;; void *mmap(void *, size_t, int, int, int, off_t). A full table fails the call.
(def mmap ((addr c-ptr) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> c-ptr
  (let ((i i64 (call-leaf live_at 0)))
    (if (>= i 4096) (return -1))
    (let ((p i64 (call-leaf c_ret (linux-syscall 222 addr n (bit-and prot 0xffffffff) (bit-and flags 0xffffffff)
                                                 (bit-and fd 0xffffffff) off))))
      (if (!= p -1) (progn (put-u64! live i p) (put-u64! live (+ i 8) n)))
      (return p))))

;; int munmap(void *, size_t). Only a whole live mapping may go, so a partial release fails and leaves its
;; entry for pleaf_exit to report.
(def munmap ((addr c-ptr) (n i64)) -> i64
  (let ((i i64 (call-leaf live_at addr)))
    (if (or (= addr 0) (>= i 4096)) (return -1))
    (if (!= (load-u64 live (+ i 8)) n) (return -1))
    (let ((r i64 (call-leaf c_ret (linux-syscall 215 addr n))))
      (if (= r 0) (put-u64! live i 0))
      (return r))))

;; int mprotect(void *, size_t, int).
(def mprotect ((addr c-ptr) (n i64) (prot i64)) -> i64
  (return (call-leaf c_ret (linux-syscall 226 addr n (bit-and prot 0xffffffff)))))

;; void *malloc(size_t): private pages, or null on a failed mapping. Every buffer gets its own mapping,
;; which keeps the drivers' one-allocation-per-buffer rule true here as well. Fresh pages happen to read
;; as zero, so the hosted Valgrind run is the one that proves no driver depends on that.
(def malloc ((n i64)) -> c-ptr
  (if (= n 0) (return 0))
  (let ((p i64 (call-leaf mmap 0 n 3 34 -1 0)))
    (return (if (= p -1) 0 p))))

;; void free(void *). Freeing a pointer that isn't live ends the run with 98.
(def free ((p c-ptr)) -> i64
  (let ((i i64 (call-leaf live_at p)))
    (if (= p 0) (return 0))
    (if (>= i 4096) (return (linux-syscall 93 98)))
    (return (call-leaf munmap p (load-u64 live (+ i 8))))))

;; Exit with main's result. A passing run that left a mapping behind exits 99 instead.
(def pleaf_exit ((rc i64)) -> i64
  (let ((i i64 0))
    (while (and (< i 4096) (= (load-u64 live i) 0)) (set! i (+ i 16)))
    (return (linux-syscall 93 (if (and (= rc 0) (< i 4096)) 99 rc)))))

;; void *memcpy(void *, const void *, size_t), forward as the disjoint-range contract allows.
(def memcpy ((dst (ptr u8 mut)) (src (ptr u8)) (n usize)) -> c-ptr
  (let ((i i64 0))
    (while (u< i n)
      (ptr-put-u8! dst i (ptr-load-u8 src i))
      (set! i (+ i 1))))
  (return (ptr-addr dst)))

;; void *memset(void *, int, size_t). Only the low byte of the value counts.
(def memset ((dst (ptr u8 mut)) (v i64) (n usize)) -> c-ptr
  (let ((i i64 0) (b i64 (bit-and v 255)))
    (while (u< i n)
      (ptr-put-u8! dst i b)
      (set! i (+ i 1))))
  (return (ptr-addr dst)))

;; int memcmp(const void *, const void *, size_t), comparing unsigned bytes.
(def memcmp ((a (ptr u8)) (b (ptr u8)) (n usize)) -> i64
  (let ((i i64 0))
    (while (u< i n)
      (let ((x i64 (ptr-load-u8 a i)) (y i64 (ptr-load-u8 b i)))
        (if (!= x y) (return (if (< x y) -1 1))))
      (set! i (+ i 1))))
  (return 0))

;; char *strstr(const char *, const char *). The hosted build uses libc's; this one keeps the freestanding
;; link honest even though the oracle itself doesn't run there.
(def strstr ((hay (ptr u8)) (needle (ptr u8))) -> c-ptr
  (let ((i i64 0))
    (while (!= (ptr-load-u8 hay i) 0)
      (let ((j i64 0))
        (while (and (!= (ptr-load-u8 needle j) 0) (= (ptr-load-u8 hay (+ i j)) (ptr-load-u8 needle j)))
          (set! j (+ j 1)))
        (if (= (ptr-load-u8 needle j) 0) (return (+ (ptr-addr hay) i))))
      (set! i (+ i 1)))
    (return (if (= (ptr-load-u8 needle 0) 0) (+ (ptr-addr hay) i) 0))))

;; long sysconf(int). Guard pages don't run without libc, so no page size is claimed.
(def sysconf ((name i64)) -> i64 (return -1))

;; Signal installation and symbol lookup need a real libc and loader. Both fail closed.
(def signal ((sig i64) (handler c-ptr)) -> c-ptr (return -1))
(def dlsym ((lib c-ptr) (name c-ptr)) -> c-ptr (return 0))

;; The Alien runtime asks for the main thread's stack. ENOSYS sends it to its own fallback rather than
;; inventing a stack base, and these drivers are single-threaded.
(def pthread_self () -> i64 (return 1))
(def pthread_getattr_np ((tb i64) (attr c-ptr)) -> i64 (return 38))
(def pthread_attr_getstack ((attr c-ptr) (addr c-ptr) (size c-ptr)) -> i64 (return 38))
(def pthread_attr_destroy ((attr c-ptr)) -> i64 (return 0))
