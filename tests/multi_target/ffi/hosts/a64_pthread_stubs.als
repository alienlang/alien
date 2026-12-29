;;; tests/multi_target/ffi/hosts/a64_pthread_stubs.als -- pthread and TLS functions for the freestanding AArch64 hosts of
;;; ffi_cstruct_call_test and ffi_indirect_cfn_call_test, which link with -nostdlib and run one thread under qemu-aarch64.
;;; pthread_key_t is 32 bits wide, and an int argument leaves the upper half of its register undefined.

;; One u64 value and one in-use word for each of the 16 keys.
(static-buf tls_values 128 :align 8)
(static-buf tls_used 128 :align 8)

;; Initial sp, stored by _start.
(static-i64 g_sp0 0 :export)

(def pthread_self () -> u64
  (return 1))

(def pthread_getattr_np ((thr u64) (a u64)) -> i64
  (return 0))

(def pthread_attr_destroy ((a u64)) -> i64
  (return 0))

;; The main stack: the 4 MiB below the page that holds the initial sp.
(def pthread_attr_getstack ((a u64) (base (ptr u64 mut)) (size (ptr u64 mut))) -> i64
  (ptr-put-u64! base 0 (- (bit-and (static-get g_sp0) -4096) 4194304))
  (ptr-put-u64! size 0 4194304)
  (return 0))

;; Hand out the lowest free key, with a null value. EAGAIN (11) when all 16 are taken.
(def pthread_key_create ((key (ptr u32 mut)) (dtor u64)) -> i64
  (let ((k i64 0))
    (while (and (< k 16) (!= (load-u64 tls_used (shl k 3)) 0)) (set! k (+ k 1)))
    (if (>= k 16) (return 11))
    (put-u64! tls_used (shl k 3) 1)
    (put-u64! tls_values (shl k 3) 0)
    (ptr-put-u32! key 0 k)
    (return 0)))

;; Byte offset of a key that is in use, or -1.
(def- key-offset ((key i64)) -> i64
  (let ((k i64 (bit-and key 0xffffffff)))
    (if (>= k 16) (return -1))
    (return (if (= (load-u64 tls_used (shl k 3)) 0) -1 (shl k 3)))))

;; EINVAL (22) for a key that is not in use.
(def pthread_key_delete ((key i64)) -> i64
  (let ((o i64 (call-leaf key-offset key)))
    (if (< o 0) (return 22))
    (put-u64! tls_used o 0)
    (return 0)))

(def pthread_getspecific ((key i64)) -> u64
  (let ((o i64 (call-leaf key-offset key)))
    (return (if (< o 0) 0 (load-u64 tls_values o)))))

(def pthread_setspecific ((key i64) (v u64)) -> i64
  (let ((o i64 (call-leaf key-offset key)))
    (if (< o 0) (return 22))
    (put-u64! tls_values o v)
    (return 0)))

(def pthread_join ((thr u64) (r (ptr u64 mut))) -> i64
  (if (not (ptr-null? r)) (ptr-put-u64! r 0 0))
  (return 0))
