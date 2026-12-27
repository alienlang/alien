;;; tests/touch/allocfail/no_asan.als -- Stand-ins for the two AddressSanitizer calls of test_allocfail.aln.
;;; The sweep makes the memory past a shrunk limit unreadable. Only the ASan runtime can do that, so an ASan link
;;; binds these names to its functions, and every other build links this file, which does nothing.

;; Forbid access to n bytes at p.
(def allocfail_poison ((p (ptr u8)) (n usize)) -> i64
  (return 0))

;; Allow it again.
(def allocfail_unpoison ((p (ptr u8)) (n usize)) -> i64
  (return 0))
