;;; Checked capability-table indexing for the Capstone kernel self-tests.

;; Returns the byte offset of a complete domain table, or -1 for an invalid slice or slot.
;; kcapstone.c pins the 16 domains and 1024-byte stride against the generated C ABI.
(def capstone_test_caps_offset ((tables (slice u8)) (domain i64)) -> i64
  (if (or (slice-null? tables) (< domain 0) (>= domain 16)) (return -1))
  (let ((off i64 (* domain 1024)))
    (return (if (< (len tables) (+ off 1024)) -1 off))))
