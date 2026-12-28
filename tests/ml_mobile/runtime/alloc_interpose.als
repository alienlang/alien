;;; No-GC allocation audit wrappers. The test link binds real_* to the GNU ld
;;; __real_* entries and publishes wrap_* as __wrap_*.
(extern-leaf real_malloc ((n i64)) -> i64)
(extern-leaf real_calloc ((n i64) (size i64)) -> i64)
(extern-leaf real_realloc ((p i64) (n i64)) -> i64)
(extern-leaf real_free ((p i64)) -> i64)
(extern-leaf real_posix_memalign ((out i64) (align i64) (n i64)) -> i64)
(extern-leaf real_mprotect ((p i64) (n i64) (prot i64)) -> i64)
(extern-leaf real_mmap ((p i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64)
(extern-leaf real_munmap ((p i64) (n i64)) -> i64)
(extern-leaf real_pthread_create ((thread i64) (attr i64) (start i64) (arg i64)) -> i64)
(extern-leaf pthread_attr_getstacksize ((attr i64) (size (slice u8 mut) :borrowed)) -> i64)
(extern-leaf mlm_ip_event ((kind i64)) -> i64)
(extern-leaf mlm_ip_mapped ((n i64) (anon i64) (prot i64)) -> i64)
(extern-leaf mlm_ip_unmapped ((n i64)) -> i64)
(extern-leaf mlm_ip_thread ((n i64)) -> i64)

;; Record an owned allocation only when libc returns a pointer.
(def wrap_malloc ((n i64)) -> i64
  (let ((p i64 (call-leaf real_malloc n)))
    (call-leaf mlm_ip_event (if (!= p 0) 3 0))
    (return p)))

;; Count failed calloc attempts without adding an owned allocation.
(def wrap_calloc ((n i64) (size i64)) -> i64
  (let ((p i64 (call-leaf real_calloc n size)))
    (call-leaf mlm_ip_event (if (!= p 0) 3 0))
    (return p)))

;; Count realloc once regardless of how libc implements it.
(def wrap_realloc ((p i64) (n i64)) -> i64
  (call-leaf mlm_ip_event 0)
  (return (call-leaf real_realloc p n)))

;; Record a release before libc frees a non-null pointer.
(def wrap_free ((p i64)) -> i64
  (call-leaf mlm_ip_event (if (!= p 0) 4 0))
  (call-leaf real_free p)
  (return 0))

;; Forward the aligned allocation result and preserve its C int.
(def wrap_posix_memalign ((out i64) (align i64) (n i64)) -> i64
  (call-leaf mlm_ip_event 0)
  (return (call-leaf real_posix_memalign out align n)))

;; Protection changes are mapping events.
(def wrap_mprotect ((p i64) (n i64) (prot i64)) -> i64
  (call-leaf mlm_ip_event 1)
  (return (call-leaf real_mprotect p n prot)))

;; Track owned bytes only for successful mappings. Linux MAP_ANONYMOUS is 0x20.
(def wrap_mmap ((p i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64
  (call-leaf mlm_ip_event 1)
  (let ((mapped i64 (call-leaf real_mmap p n prot flags fd off)))
    (if (!= mapped -1) (call-leaf mlm_ip_mapped n (bit-and flags 32) prot))
    (return mapped)))

;; Drop the mapped bytes from the open-time tally only after a successful unmap.
(def wrap_munmap ((p i64) (n i64)) -> i64
  (call-leaf mlm_ip_event 1)
  (let ((rc i64 (call-leaf real_munmap p n)))
    (if (= (bit-and rc 0xffffffff) 0) (call-leaf mlm_ip_unmapped n))
    (return rc)))

;; The borrowed libc output stays private and is serialized across creators.
(static-buf stack_size 8)
(static-i64 stack_size_lock 0 :atomic)

;; pthread_attr_getstacksize consumes the pointer word of the trailing borrowed slice.
;; SysV and AAPCS64 ignore the unused length register.
(def- requested_stack ((attr i64)) -> i64
  (if (= attr 0) (return 0))
  (while (!= (static-atomic-cas! stack_size_lock 0 1) 0) (progn))
  (let* ((rc i64 (call-leaf pthread_attr_getstacksize attr stack_size))
         (n i64 (if (= (bit-and rc 0xffffffff) 0) (load-u64 stack_size 0) 0)))
    (static-atomic-store! stack_size_lock 0)
    (return n)))

;; Record the requested stack size only for a successfully created thread.
(def wrap_pthread_create ((thread i64) (attr i64) (start i64) (arg i64)) -> i64
  (call-leaf mlm_ip_event 2)
  (let ((rc i64 (call-leaf real_pthread_create thread attr start arg)))
    (if (= (bit-and rc 0xffffffff) 0) (call-leaf mlm_ip_thread (call-leaf requested_stack attr)))
    (return rc)))
