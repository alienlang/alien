;;; What vm_value_cases.aln and the C core need from a C library and from touch_test_abi.c besides a64_process.als and
;;; tagged_sha256.als, for the AArch64 program of vm_tagged_checks.aln, which links no libc.

(static-i64 slots 0)
(extern-object slab-compact "AM_SLAB_COMPACT" u8 :linker)

;; A typed pointer to an address.
(def- bytes-at ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))

;; The byte at an address, and a store of one.
(def- byte-at ((a i64)) -> i64 (let-mv ((p (ptr u8 mut)) (none i64)) (call-leaf bytes-at a) (return (ptr-load-u8 p 0))))
(def- set-byte ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (none i64)) (call-leaf bytes-at a) (ptr-put-u8! p 0 (bit-and v 255)) (return 0)))

;; Counting down keeps the compiler from turning a loop into a call of the function it is in.
(def memset ((p c-ptr) (v i64) (n u64)) -> c-ptr
  (let ((i i64 n)) (while (!= i 0) (set! i (- i 1)) (call-leaf set-byte (+ p i) v)))
  (return p))
(def memcpy ((d c-ptr) (s c-ptr) (n u64)) -> c-ptr
  (let ((i i64 n)) (while (!= i 0) (set! i (- i 1)) (call-leaf set-byte (+ d i) (call-leaf byte-at (+ s i)))))
  (return d))

;; Fresh pages are zeroed.
(def calloc ((n u64) (size u64)) -> c-ptr (return (linux-syscall 222 0 (* n size) 3 34 -1 0)))

;; am_t_slots: the shared words of the test modules, one page made on first use.
(def am_t_slots () -> i64
  (if (= (static-get slots) 0) (static-set! slots (linux-syscall 222 0 4096 3 34 -1 0)))
  (return (static-get slots)))

;; am_t_slab_preset: the drivers here only ask for preset 1.
(def am_t_slab_preset ((id i64)) -> i64
  (if (!= (bit-and id 4294967295) 1) (return 0))
  (return (link-addr slab-compact)))
