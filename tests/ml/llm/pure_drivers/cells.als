;;; tests/ml/llm/pure_drivers/cells.als -- The words that a driver keeps between calls.
;;; They are a module of their own because the verifier refuses to follow pointers from malloc in a module that has mutable
;;; static storage. prelude.als says what each word holds.

(static-data words (array u64 5) (0 0 0 0 0))

;; Word i.
(def drv_cell ((i i64)) -> i64 (return (table-ref words i)))
;; Set word i and return the value.
(def drv_cell_set ((i i64) (v i64)) -> i64
  (table-set! words i v)
  (return v))
