;;; tests/multi_target/ffi/ffi_b_drivers/a64_fs_minilibc.als -- Freestanding AArch64 Linux mini-libc & single-thread
;;; pthread/TLS stubs in Typed Alien-S (--verify-ir), paired with a64_fs_start.S.

(static-i64 g_sp0 0 :export)
(static-i64 g_top 0 :atomic)
(static-buf g_heap 1048576 :align 16)
(static-buf g_tls 128 :align 8)
(static-buf g_num_buf 32 :align 8)
(static-i64 g_nk 0 :atomic)
(static-data g_addrs (array u64 2) ((static-addr g_heap) (static-addr g_num_buf)) :ro)

(extern-leaf fs_env_byte "fs_env_byte" ((k i64) (i i64)) -> i64)
(extern-leaf fs_env_val "fs_env_val" ((k i64) (off i64)) -> c-ptr)

;; Bounded NUL-terminated string length up to 1 MiB.
(def xw_len ((s (ptr u8))) -> i64
  (let ((n i64 0))
    (while (and (< n 1048576) (!= (ptr-load-u8 s n) 0))
      (set! n (+ n 1)))
    (return n)))

;; Write NUL-terminated string s to fd 1 via Linux AArch64 SYS_write (64).
(def xw ((s (ptr u8))) -> i64
  (let ((n i64 (call-leaf xw_len s)))
    (return (linux-syscall 64 1 (ptr-addr s) n))))

;; Write signed 64-bit decimal integer v to fd 1 via Linux AArch64 SYS_write (64).
(def xn ((v i64)) -> i64
  (let ((i i64 31)
        (neg i64 (if (< v 0) 1 0))
        (u u64 (if (< v 0) (- 0 v) v)))
    (put-u8! g_num_buf 31 0)
    (while (u> u 0)
      (set! i (- i 1))
      (put-u8! g_num_buf i (+ 48 (urem u 10)))
      (set! u (udiv u 10)))
    (if (= i 31)
      (progn (set! i 30) (put-u8! g_num_buf 30 48)))
    (if (= neg 1)
      (progn (set! i (- i 1)) (put-u8! g_num_buf i 45)))
    (return (linux-syscall 64 1 (+ (at g_addrs 1) i) (- 31 i)))))

;; C strlen over s.
(def strlen ((s (ptr u8))) -> u64
  (return (call-leaf xw_len s)))

;; C getenv walking startup envp via fs_env_byte / fs_env_val.
(def getenv ((name (ptr u8))) -> c-ptr
  (if (ptr-null? name) (return 0))
  (let ((k i64 0))
    (while (< k 4096)
      (if (< (call-leaf fs_env_byte k 0) 0) (return 0))
      (let ((i i64 0))
        (while (and (< i 4096) (!= (ptr-load-u8 name i) 0) (= (call-leaf fs_env_byte k i) (ptr-load-u8 name i)))
          (set! i (+ i 1)))
        (if (and (< i 4096) (= (ptr-load-u8 name i) 0) (= (call-leaf fs_env_byte k i) 61))
          (return (call-leaf fs_env_val k (+ i 1)))))
      (set! k (+ k 1)))
    (return 0)))

;; Lock-free 16-byte-aligned bump allocator over 1 MiB g_heap.
(def malloc ((n u64)) -> c-ptr
  (let ((a u64 (bit-and (+ n 15) -16)))
    (if (u> a 1048576) (return 0))
    (let ((o u64 (static-atomic-xadd! g_top a)))
      (if (or (u> o 1048576) (u> a (- 1048576 o))) (return 0))
      (return (+ (at g_addrs 0) o)))))

(def free ((p c-ptr)) -> void (return))
(def getpid () -> i64 (return (linux-syscall 172)))
(def getauxval ((t0 u64)) -> u64 (return 0))
(def clock_gettime ((clk i64) (ts c-ptr)) -> i64
  (return (if (= (linux-syscall 113 (bit-and clk 0xffffffff) ts) 0) 0 -1)))

;; Single-thread freestanding pthread/TLS stubs.
(def pthread_self () -> u64 (return 1))
(def pthread_getattr_np ((t0 u64) (a c-ptr)) -> i64 (return 0))
(def pthread_attr_init ((a c-ptr)) -> i64 (return 0))
(def pthread_attr_setstack ((a c-ptr) (s c-ptr) (n u64)) -> i64 (return 0))
(def pthread_attr_destroy ((a c-ptr)) -> i64 (return 0))
(def pthread_attr_getstack ((a c-ptr) (addr (ptr u64 mut)) (sz (ptr u64 mut))) -> i64
  (let ((sp u64 (static-get g_sp0)))
    (ptr-put-u64! sz 0 4194304)
    (ptr-put-u64! addr 0 (- (bit-and sp -4096) 4194304))
    (return 0)))
(def pthread_create ((t0 c-ptr) (a c-ptr) (f c-ptr) (arg c-ptr)) -> i64 (return 11))
(def pthread_tryjoin_np ((t0 u64) (r c-ptr)) -> i64 (return 16))
(def pthread_join ((t0 u64) (r (ptr u64 mut))) -> i64
  (if (not (ptr-null? r)) (ptr-put-u64! r 0 0))
  (return 0))
(def pthread_key_create ((k (ptr u32 mut)) (d c-ptr)) -> i64
  (let ((idx i64 (static-atomic-xadd! g_nk 1)))
    (if (>= idx 16) (return 11))
    (ptr-put-u32! k 0 idx)
    (return 0)))
(def pthread_key_delete ((k i64)) -> i64 (return 0))
(def pthread_getspecific ((k i64)) -> c-ptr
  (let ((idx i64 (bit-and k 0xffffffff)))
    (return (if (< idx 16) (load-u64 g_tls (shl idx 3)) 0))))
(def pthread_setspecific ((k i64) (v c-ptr)) -> i64
  (let ((idx i64 (bit-and k 0xffffffff)))
    (if (< idx 16) (put-u64! g_tls (shl idx 3) v))
    (return 0)))
