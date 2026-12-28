;;; The two page calls of probe_host.aln for the AArch64 codec programs, which link no libc. They are not in
;;; a64_process.als, because other programs link that file with page calls of their own.

(def mmap ((at i64) (n i64) (prot i64) (flags i64) (fd i64) (off i64)) -> i64
  (return (linux-syscall 222 at n prot flags fd off)))
(def mprotect ((p i64) (n i64) (prot i64)) -> i64 (return (linux-syscall 226 p n prot)))
