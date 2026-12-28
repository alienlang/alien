;;; tests/ml/runtime_leaves/w11_pure_drivers/io_cell.als -- One word that holds the address of the I/O step driver's state.
;;; It is a module of its own because some builds of the compiler refuse static storage in a module that also calls C.

;; Address of the state block, or 0 before io_main has allocated it.
(static-i64 root 0)

;; Read the address.
(def io_root () -> i64 (return (static-get root)))

;; Set the address and return it.
(def io_root_set ((p i64)) -> i64
  (static-set! root p)
  (return p))
