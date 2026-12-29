;;; abi_objs supplies the function addresses and NUL-terminated names together.

(def- phase0-name-equal ((name (ptr u8)) (start u64)) -> i32
  (let ((i u64 0))
    (while (u< (+ start i) (call-leaf phase0-byte-count))
      (let ((expected u32 (table-ref phase0-name-bytes (+ start i))))
        (if (!= (ptr-load-u8 name i) expected) (return 0))
        (if (= expected 0) (return 1)))
      (set! i (+ i 1)))
    (return 0)))

(def am_t_fn ((name (ptr u8))) -> c-ptr
  (if (ptr-null? name) (return 0))
  (let ((i u64 0))
    (while (u< i (call-leaf phase0-name-count))
      (if (= (call-leaf phase0-name-equal name (table-ref phase0-offsets i)) 1)
        (return (table-ref phase0-fns i)))
      (set! i (+ i 1)))
    (return 0)))
