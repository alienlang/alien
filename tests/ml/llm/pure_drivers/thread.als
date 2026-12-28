;;; tests/ml/llm/pure_drivers/thread.als -- Thread body for the drivers that start one.
;;; A driver defines `drv_thread`, and `drv_thread_body` gives the address that pthread_create needs. The table of addresses is
;;; a module of its own for the reason given in cells.als.

(extern-leaf drv_thread ((arg i64)) -> i64)

;; Run the driver's leaf.
(def- body ((arg i64)) -> i64 (return (call-leaf drv_thread arg)))
(const-ptr-table bodies ((leaf-addr body)))

;; Address of the thread body.
(def drv_thread_body () -> u64 (return (table-ref bodies 0)))
