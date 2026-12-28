;;; The C library functions that the AArch64 drivers import, over raw Linux system calls. These programs run under QEMU
;;; without a sysroot: main is the entry point, and it leaves through exit.

;; Fresh zeroed pages for each block. The drivers allocate a few hundred, and the process never frees them.
(def malloc ((n u64)) -> i64
  (let ((p i64 (linux-syscall 222 0 n 3 34 -1 0)))
    (return (if (and (< p 0) (> p -4096)) 0 p))))
(def free ((p i64)) -> i64 (return (bit-and p 0)))

(def exit ((status i64)) -> i64 (return (linux-syscall 94 status)))

;; No environment and no auxiliary vector.
(def getenv ((name i64)) -> i64 (return (bit-and name 0)))
(def getauxval ((kind i64)) -> i64 (return (bit-and kind 0)))

;; One thread. ENOSYS makes the Alien runtime derive the stack limit itself.
(def pthread_self () -> i64 (return 1))
(def pthread_getattr_np ((thread i64) (attr i64)) -> i64 (return (+ 38 (bit-and (+ thread attr) 0))))
(def pthread_attr_getstack ((attr i64) (base i64) (size i64)) -> i64
  (return (+ 38 (bit-and (+ attr (+ base size)) 0))))
(def pthread_attr_destroy ((attr i64)) -> i64 (return (bit-and attr 0)))
