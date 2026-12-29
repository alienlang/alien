;;; These names are C strings. The builder appends only this mode's address rows.
(extern-c same-name ((a (ptr u8)) (b (ptr u8))) -> i32 "strcmp")
(const-cstr fixnum-name "am_val_get_i64")

;; Decode only I_MOB fixnums. A rejected value does not change the output.
(def- am_val_get_i64 ((v u64) (out (ptr i64 mut))) -> i32
  (let ((x i64 (sar v 3)))
    (if (or (!= (bit-and v 7) 0) (!= (sar (shl x 5) 5) x)) (return 0))
    (ptr-put-i64! out 0 x)
    (return 1)))

;; The core arithmetic accessor is local; the remaining rows name linked functions.
(def am_t_fn ((name (ptr u8))) -> c-ptr
  (if (= (same-name name fixnum-name) 0) (return (ptr-addr (leaf-addr am_val_get_i64))))
  (return (call-leaf mode-fn name)))
