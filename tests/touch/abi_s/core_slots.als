;;; One zero-filled slab for the lifetime of each linked test executable.
(static-buf slots 256 :align 8)
(static-data slots-address (array u64 1) ((static-addr slots)) :ro)

;; The driver and generated counters intentionally share this storage.
(def am_t_slots () -> c-ptr
  (return (table-ref slots-address 0)))
