;;; bench/media/native/png_fault.als -- makes libpng warn on one chosen write of the media arms.
;;;
;;; Only the fault suite's own copy of the arms links this. Its media_arms.c is compiled to call this function in place
;;; of png_write_image, so the suite can tell a warning on the warm-up write from one that only a timed repetition gets.

(extern-leaf c_write_image "png_write_image" ((png i64) (rows i64)) -> void)
(extern-leaf c_warning "png_warning" ((png-const i64) (text i64)) -> void)
(extern-leaf c_getenv "getenv" ((name i64)) -> i64)
(extern-leaf c_strcmp "strcmp" ((text i64) (text-b i64)) -> i32)

(const-cstr variable "MEDIA_FAULT_WARN_AT")
(const-cstr first "1")
(const-cstr second "2")
(const-cstr message "injected write warning")
(const-ptr-table texts ((const-addr variable) (const-addr message) (const-addr first) (const-addr second)))

(static-i64 writes 0)

;; Writes the image, then warns when MEDIA_FAULT_WARN_AT names this write, counting from "1". Only the first two writes
;; can be named. Without the variable nothing is counted.
(def media_fault_write_image ((png i64) (rows i64)) -> void
  (call-leaf c_write_image png rows)
  (let ((at-write i64 (call-leaf c_getenv (table-ref texts 0))))
    (if (= at-write 0) (return))
    (static-set! writes (+ (static-get writes) 1))
    (if (> (static-get writes) 2) (return))
    (if (= (call-leaf c_strcmp at-write (table-ref texts (+ (static-get writes) 1))) 0)
      (call-leaf c_warning png (table-ref texts 1)))))
