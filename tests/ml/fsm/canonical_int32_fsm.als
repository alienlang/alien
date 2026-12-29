;; Strict stand-in for the three FSM calls that take an int32_t: trap unless the whole register is sign extended.
;; The real library sign extends again, so it alone cannot show that the CPython adapter lost the extension.
(extern-leaf real-fill "real_fill_bitmask" ((m i64) (out i64) (words i32)) -> i32)
(extern-leaf real-accept "real_accept_token" ((m i64) (token i32)) -> i32)
(extern-leaf real-rollback "real_rollback" ((m i64) (count i32)) -> i32)

;; Divide by zero, which always traps, when n is not the sign extension of its own low 32 bits.
(def- canonical ((n i64)) -> i64
  (if (!= n (sar (shl n 32) 32)) (return (sdiv 1 0)))
  (return n))

;; Check the word count, then fill with the real library.
(def checked-fill ((m i64) (out i64) (words i64)) -> i64
  (return (call-leaf real-fill m out (call-leaf canonical words))))

;; Check the token, then accept it with the real library.
(def checked-accept ((m i64) (token i64)) -> i64
  (return (call-leaf real-accept m (call-leaf canonical token))))

;; Check the count, then roll back with the real library.
(def checked-rollback ((m i64) (count i64)) -> i64
  (return (call-leaf real-rollback m (call-leaf canonical count))))
