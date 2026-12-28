;;; Linux AArch64 guard mapping for the hosted Alien driver, linked without a target sysroot.

;; A guard size that is a multiple of every supported Linux AArch64 base page size.
(def getpagesize () -> i64 (return 65536))

;; Map the requested borrowed span using the AArch64 mmap ABI.
(def mmap ((addr i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64
  (return (linux-syscall 222 addr n prot flags fd off)))

;; Enable access only to the inner part of the guard span.
(def mprotect ((addr i64) (n i64) (prot i64)) -> i64 (return (linux-syscall 226 addr n prot)))

;; Release the entire mapping after all comparisons.
(def munmap ((addr i64) (n i64)) -> i64 (return (linux-syscall 215 addr n)))
