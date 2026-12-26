;; Static Linux comparison arm. The process-entry stub supplies the read-only
;; address because linux-syscall accepts pointer parameters but not byte slices.
(def boot_probe ((ready (ptr u8))) -> i64
  (let ((n i64 (linux-syscall 1 1 ready 6)))
    (return (linux-syscall 60 (if (= n 6) 0 1)))))
