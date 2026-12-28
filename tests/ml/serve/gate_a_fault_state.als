;;; Native process-local storage for the Gate A engine forwarding fixture.

(struct-layout Library (handle c-ptr))
(static-buf gate_a_counters 16 :align 4)
(static-buf gate_a_library 8 :align 8)

;; Advance the selected counter and return the new value.
(def gate_a_fault_bump ((off i64)) -> u64
  (let ((n u64 (+ (load-u32 gate_a_counters off) 1)))
    (put-u32! gate_a_counters off n)
    (return n)))

;; Read the selected process-local counter without advancing it.
(def gate_a_fault_count ((off i64)) -> u64
  (return (load-u32 gate_a_counters off)))

;; Return the retained production library handle.
(def gate_a_fault_get () -> c-ptr
  (return (field-get Library handle gate_a_library 0)))

;; Retain the production library handle for the lifetime of the fixture.
(def gate_a_fault_set ((h c-ptr)) -> c-ptr
  (field-put! Library handle gate_a_library 0 h)
  (return h))
