;;; The Win32 functions that a Win64 object under test imports, emulated on Linux x86-64, and the process-wide state of its
;;; host. These are plain System V leaves: win64_adapter.aln gives each one an entry with the Windows calling convention.
;;; They call libc and never an Alien runtime, because the tested library also enters them from threads that no host started.
;;;
;;; Build: w64-link in cabi_host_build.aln, which lists the libc functions below for --allow-extern-leaf.

(extern-leaf c-key-create "pthread_key_create" ((key i64) (dtor i64)) -> i32)
(extern-leaf c-key-delete "pthread_key_delete" ((k u32)) -> i32)
(extern-leaf c-getspecific "pthread_getspecific" ((k u32)) -> i64)
(extern-leaf c-setspecific "pthread_setspecific" ((k u32) (v i64)) -> i32)
(extern-leaf c-self "pthread_self" () -> i64)
(extern-leaf c-getattr "pthread_getattr_np" ((th i64) (attr i64)) -> i32)
(extern-leaf c-getstack "pthread_attr_getstack" ((attr i64) (base i64) (size i64)) -> i32)
(extern-leaf c-attr-destroy "pthread_attr_destroy" ((attr i64)) -> void)
(extern-leaf c-mmap "mmap" ((p i64) (n i64) (prot i32) (flags i32) (fd i32) (off i64)) -> i64)
(extern-leaf c-mprotect "mprotect" ((p i64) (n i64) (prot i32)) -> i32)
(extern-leaf c-madvise "madvise" ((p i64) (n i64) (advice i32)) -> void)
(extern-leaf c-write "write" ((fd i32) (p i64) (n i64)) -> i64)
(extern-leaf c-usleep "usleep" ((us u32)) -> void)
(extern-leaf c-yield "sched_yield" () -> void)
(extern-leaf c-clock "clock_gettime" ((id i32) (ts i64)) -> i32)
(extern-leaf c-getenv "getenv" ((name i64)) -> i64)
(extern-leaf c-strlen "strlen" ((s i64)) -> i64)
(extern-leaf c-strcmp "strcmp" ((a i64) (b i64)) -> i32)
(extern-leaf c-memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
(extern-leaf c-malloc "malloc" ((n i64)) -> i64)
(extern-leaf c-free "free" ((p i64)) -> void)

;; This thread's Win32 LastError, and how often any thread called TlsGetValue.
(static-i64 last_error 0 :tls)
(static-i64 tls_reads 0 :atomic)
;; Up to 48 imports that a host adds or replaces: C string names and Windows-convention entry points.
(static-i64 extras 0)
(static-buf extra_names 384 :align 8)
(static-buf extra_fns 384 :align 8)
;; The standard handles 0x100, 1 and 2 and an unused word, as bytes so that they can be read and written atomically.
(static-data std_handles (array u8 32) (0 1 0 0 0 0 0 0 1 0 0 0 0 0 0 0 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0) :align 8)
;; Address of the code and data that win64_adapter.aln writes, once it exists.
(static-i64 adapter 0 :atomic)

(def w64_get_last_err () -> u32 (return (static-get last_error)))
(def w64_set_last_err ((e u32)) -> void (static-set! last_error e))
(def w64_get_tls_calls () -> i64 (return (static-atomic-load tls_reads)))

;; Address of the adapter; a nonzero p sets it first.
(def w64_adapter ((p i64)) -> i64
  (if (!= p 0) (static-atomic-store! adapter p))
  (return (static-atomic-load adapter)))

;; Add the import with the C string name nm; a 49th is dropped.
(def w64_register_extra ((nm i64) (fn i64)) -> void
  (let ((n i64 (static-get extras)))
    (if (< n 48)
      (progn
        (put-u64! extra_names (* n 8) nm)
        (put-u64! extra_fns (* n 8) fn)
        (static-set! extras (+ n 1))))))

;; Entry point of the first added import called nm, or 0.
(def w64_extra_fn ((nm i64)) -> i64
  (let ((i i64 0))
    (while (and (< i (static-get extras)) (< i 48))
      (if (= (call-leaf c-strcmp (load-u64 extra_names (* i 8)) nm) 0) (return (load-u64 extra_fns (* i 8))))
      (set! i (+ i 1)))
    (return 0)))

;; Map n bytes that can be read, written and executed; 0 on failure.
(def w64_mmap_rwx ((n i64)) -> i64
  (let ((p i64 (call-leaf c-mmap 0 n 7 34 -1 0))) (return (if (= p -1) 0 p))))

;; mprotect with read 1, write 2 and execute 4, which are the values of Linux.
(def w64_mprotect ((p i64) (n i64) (prot i32)) -> i32 (return (call-leaf c-mprotect p n (bit-and prot 7))))

;; ---- Results ----

;; An int, BOOL or DWORD result v. Windows leaves its upper half undefined, so callers must not read it.
(def- dword ((v i64)) -> i64 (return (bit-or (bit-and v 0xffffffff) 0x0e2f1a5300000000)))
;; TRUE for a libc result of 0.
(def- ok ((rc i64)) -> i64 (return (call-leaf dword (if (= rc 0) 1 0))))
;; What rax holds after a function without a result.
(def- no_result () -> i64 (return 0x0e2f1a534b1d9c07))
;; Set LastError to e and return v.
(def- fail ((e i64) (v i64)) -> i64 (static-set! last_error e) (return v))

;; Results of functions that this emulation does not provide. They fail with ERROR_INVALID_HANDLE and return a zero of 32 or
;; 64 bits, SOCKET_ERROR, or a 64-bit INVALID_HANDLE_VALUE.
(def- no32 () -> i64 (return (call-leaf dword (call-leaf fail 6 0))))
(def- no64 () -> i64 (return (call-leaf fail 6 0)))
(def- sock_error () -> i64 (return (call-leaf dword (call-leaf fail 6 -1))))
(def- no_handle () -> i64 (return (call-leaf fail 6 -1)))
;; Functions that only report success, and ones that do nothing and have no result.
(def- yes () -> i64 (return (call-leaf dword 1)))
(def- nothing () -> i64 (return (call-leaf no_result)))
;; For calls that make no sense: end the process with code 70.
(def- unreachable () -> void (let ((rc i64 (linux-syscall 231 70))) (set! rc 0)))

;; Load the word at address a.
(def- word-at ((a i64)) -> i64
  (let ((s (slice u8) (slice-from-addr a 8))) (return (load-u64 s 0))))

;; ---- Errors, thread-local storage and locks ----

;; A TLS index is a pthread key plus 64, so small numbers, which an unset variable may hold, are not valid.

(def- get_last_error () -> i64 (return (call-leaf dword (static-get last_error))))
(def- set_last_error ((e u32)) -> i64 (static-set! last_error e) (return (call-leaf no_result)))
(def- tls_alloc () -> i64
  (let* ((k i64 (call-leaf c-malloc 8))
         (rc i64 (call-leaf c-key-create k 0))
         (v i64 (if (= rc 0) (+ (bit-and (call-leaf word-at k) 0xffffffff) 64) -1)))
    (call-leaf c-free k)
    (return (call-leaf dword v))))
(def- pthread_key ((index i64)) -> i64 (return (bit-and (- index 64) 0xffffffff)))
(def- tls_free ((index u32)) -> i64 (return (call-leaf ok (call-leaf c-key-delete (call-leaf pthread_key index)))))
;; A successful TlsGetValue clears LastError.
(def- tls_get_value ((index u32)) -> i64
  (static-atomic-xadd! tls_reads 1)
  (let ((v i64 (call-leaf c-getspecific (call-leaf pthread_key index))))
    (static-set! last_error 0)
    (return v)))
(def- tls_set_value ((index u32) (v i64)) -> i64
  (return (call-leaf ok (call-leaf c-setspecific (call-leaf pthread_key index) v))))

(def- acquire_srw ((lock (ptr u64 mut))) -> i64
  (while (!= (atomic-xchg-u64! lock 0 1 :acquire) 0) (call-leaf c-yield))
  (return (call-leaf no_result)))
(def- release_srw ((lock (ptr u64 mut))) -> i64
  (atomic-store-u64! lock 0 0 :release)
  (return (call-leaf no_result)))
;; Every wait ends after 50 microseconds as if woken, which condition variables allow.
(def- sleep_cv ((cv i64) (lock (ptr u64 mut))) -> i64
  (call-leaf release_srw lock)
  (call-leaf c-usleep 50)
  (call-leaf acquire_srw lock)
  (return (call-leaf dword 1)))

;; ---- Handles ----

(def- create_file () -> i64 (return (call-leaf fail 2 -1)))
;; Only standard input can be read, and it is empty.
(def- read_file ((h i64) (buf i64) (n u32) (got (ptr u32 mut))) -> i64
  (if (!= h 0x100) (return (call-leaf dword (call-leaf fail 6 0))))
  (if (not (ptr-null? got)) (ptr-put-u32! got 0 0))
  (return (call-leaf dword 1)))
(def- write_file ((h i64) (buf i64) (n u32) (put (ptr u32 mut))) -> i64
  (if (and (!= h 1) (!= h 2)) (return (call-leaf dword (call-leaf fail 6 0))))
  (let ((r i64 (call-leaf c-write h buf n)))
    (if (not (ptr-null? put)) (ptr-put-u32! put 0 (if (> r 0) r 0)))
    (return (call-leaf dword (if (>= r 0) 1 0)))))
;; FILE_TYPE_CHAR for the standard handles, FILE_TYPE_DISK for others, and FILE_TYPE_UNKNOWN for those that are none.
(def- file_type ((h i64)) -> i64
  (if (or (= h 1) (= h 2) (= h 0x100)) (return (call-leaf dword 2)))
  (if (or (= h 0) (= h -1)) (return (call-leaf dword (call-leaf fail 6 0))))
  (return (call-leaf dword 1)))
;; Closing a descriptor clears its standard slot, then looks for another slot with the same handle. id is -10, -11 or -12.
(def- get_std_handle ((id i32)) -> i64
  (if (or (< id -12) (> id -10)) (return (call-leaf fail 87 -1)))
  (return (atomic-load-acq-u64 std_handles (* 8 (bit-and (- -10 id) 3)))))
(def- set_std_handle ((id i32) (h i64)) -> i64
  (if (or (< id -12) (> id -10)) (return (call-leaf dword (call-leaf fail 87 0))))
  (atomic-store-rel-u64! std_handles (* 8 (bit-and (- -10 id) 3)) h)
  (return (call-leaf dword 1)))

;; ---- Memory ----

;; Linux protection of a PAGE_* constant; read and write for those that this table does not name.
(def- prot_of ((page i64)) -> i64
  (let ((b i64 (bit-and page 255)))
    (cond ((= b 1) (return 0)) ((= b 2) (return 1)) ((= b 16) (return 4)) ((= b 32) (return 5)) ((= b 64) (return 7))
          (else (return 3)))))
;; MEM_RESERVE maps, at the address when there is one and nothing is in the way; MEM_COMMIT alone sets the protection. Any
;; other kind means that the library called this by mistake.
(def- virtual_alloc ((a i64) (n i64) (kind u32) (page u32)) -> i64
  (if (or (= kind 0) (!= (bit-and kind 0xffffcfff) 0)) (call-leaf unreachable))
  (if (!= (bit-and kind 0x2000) 0)
    (let ((p i64 (call-leaf c-mmap a n (if (!= (bit-and kind 0x1000) 0) (call-leaf prot_of page) 0)
                   (if (= a 0) 34 0x100022) -1 0)))
      (return (if (= p -1) (call-leaf fail 8 0) p))))
  (if (= (call-leaf c-mprotect a n (call-leaf prot_of page)) 0) (return a))
  (return (call-leaf fail 87 0)))
;; MEM_DECOMMIT drops the pages. MEM_RELEASE keeps them, since the host does not record sizes.
(def- virtual_free ((a i64) (n i64) (kind u32)) -> i64
  (if (!= (bit-and kind 0x4000) 0)
    (let ((rc i64 (call-leaf c-mprotect a n 0))) (set! rc 0) (call-leaf c-madvise a n 4)))
  (return (call-leaf dword 1)))
(def- virtual_protect ((a i64) (n i64) (page u32) (old (ptr u32 mut))) -> i64
  (if (not (ptr-null? old)) (ptr-put-u32! old 0 4))
  (return (call-leaf ok (call-leaf c-mprotect a n (call-leaf prot_of page)))))

;; Fails, with a zeroed 48-byte MEMORY_BASIC_INFORMATION, because the library's runtime reads that without checking the result.
(def- virtual_query ((a i64) (info (ptr u64 mut))) -> i64
  (let ((i i64 0))
    (while (< i 6) (ptr-put-u64! info i 0) (set! i (+ i 1)))
    (return (call-leaf no64))))

;; ---- Process, threads and time ----

(def- exit_process ((code u32)) -> void (let ((rc i64 (linux-syscall 231 code))) (set! rc 0)))
(def- current_thread_id () -> i64 (return (call-leaf dword (linux-syscall 186))))
;; The block holds the pthread_attr_t (56 bytes), the lowest address of the stack and its size.
(def- stack_limits ((lo (ptr u64 mut)) (hi (ptr u64 mut))) -> i64
  (let* ((b i64 (call-leaf c-malloc 72))
         (rc i64 (call-leaf c-getattr (call-leaf c-self) b))
         (rc2 i64 (if (= rc 0) (call-leaf c-getstack b (+ b 56) (+ b 64)) -1))
         (base i64 (if (= rc2 0) (call-leaf word-at (+ b 56)) 0))
         (size i64 (if (= rc2 0) (call-leaf word-at (+ b 64)) 0)))
    (if (= rc 0) (call-leaf c-attr-destroy b))
    (call-leaf c-free b)
    (ptr-put-u64! lo 0 base)
    (ptr-put-u64! hi 0 (+ base size))
    (return (call-leaf no_result))))
;; The length without the NUL when the value fits, else the size it needs.
(def- environment_variable ((name i64) (buf i64) (size u32)) -> i64
  (let ((v i64 (call-leaf c-getenv name)))
    (if (= v 0) (return (call-leaf dword (call-leaf fail 203 0))))
    (let ((n i64 (call-leaf c-strlen v)))
      (if (> (+ n 1) size) (return (call-leaf dword (+ n 1))))
      (call-leaf c-memcpy buf v (+ n 1))
      (return (call-leaf dword n)))))
;; Nanoseconds on Linux clock id.
(def- nanoseconds ((id i64)) -> i64
  (let* ((b i64 (call-leaf c-malloc 16))
         (rc i64 (call-leaf c-clock id b))
         (ns i64 (if (= rc 0) (+ (* (call-leaf word-at b) 1000000000) (call-leaf word-at (+ b 8))) 0)))
    (call-leaf c-free b)
    (return ns)))
;; A FILETIME counts 100 ns ticks since 1601.
(def- file_time ((out (ptr u64 mut))) -> i64
  (ptr-put-u64! out 0 (+ (udiv (call-leaf nanoseconds 0) 100) 116444736000000000))
  (return (call-leaf no_result)))
(def- counter ((out (ptr u64 mut))) -> i64 (ptr-put-u64! out 0 (call-leaf nanoseconds 1)) (return (call-leaf dword 1)))
(def- counter_rate ((out (ptr u64 mut))) -> i64 (ptr-put-u64! out 0 1000000000) (return (call-leaf dword 1)))
(def- sleep_ms ((ms u32)) -> i64 (call-leaf c-usleep (bit-and (* ms 1000) 0xffffffff)) (return (call-leaf no_result)))
(def- switch_thread () -> i64 (call-leaf c-yield) (return (call-leaf dword 1)))
;; A 48-byte SYSTEM_INFO that reports four processors and nothing else.
(def- system_info ((si (ptr u64 mut))) -> i64
  (let ((i i64 0))
    (while (< i 6) (ptr-put-u64! si i (if (= i 4) 4 0)) (set! i (+ i 1)))
    (return (call-leaf no_result))))
;; Not random, so that runs repeat.
(def- random_bytes ((alg i64) (buf (ptr u8 mut)) (n u32)) -> i64
  (let ((i i64 0))
    (while (< i n) (ptr-put-u8! buf i (bit-and (+ (* i 37) 13) 255)) (set! i (+ i 1)))
    (return (call-leaf dword 0))))

;; The functions above in the order of import-names in win64_adapter.aln.
(static-data imports (array u64 53)
  ((leaf-addr get_last_error) (leaf-addr set_last_error) (leaf-addr tls_alloc) (leaf-addr tls_free) (leaf-addr tls_get_value)
   (leaf-addr tls_set_value) (leaf-addr acquire_srw) (leaf-addr release_srw) (leaf-addr sleep_cv) (leaf-addr nothing)
   (leaf-addr yes) (leaf-addr create_file) (leaf-addr read_file) (leaf-addr write_file) (leaf-addr get_std_handle)
   (leaf-addr set_std_handle) (leaf-addr virtual_alloc) (leaf-addr virtual_free) (leaf-addr virtual_protect)
   (leaf-addr exit_process) (leaf-addr current_thread_id) (leaf-addr stack_limits) (leaf-addr environment_variable)
   (leaf-addr no32) (leaf-addr no32) (leaf-addr no32) (leaf-addr file_time) (leaf-addr no32) (leaf-addr switch_thread)
   (leaf-addr no32) (leaf-addr virtual_query) (leaf-addr sock_error) (leaf-addr no32) (leaf-addr sock_error) (leaf-addr sock_error)
   (leaf-addr counter_rate) (leaf-addr counter) (leaf-addr sleep_ms) (leaf-addr no64) (leaf-addr no32) (leaf-addr system_info)
   (leaf-addr random_bytes) (leaf-addr no32) (leaf-addr no32) (leaf-addr no_handle) (leaf-addr no32)
   (leaf-addr no32) (leaf-addr file_type) (leaf-addr no32) (leaf-addr no32) (leaf-addr no_handle)
   (leaf-addr no32) (leaf-addr no32))
  :ro)

;; Address of import i, or 0 past the last one.
(def w64_import_fn ((i i64)) -> i64 (if (>= i 53) (return 0)) (return (table-ref imports i)))
