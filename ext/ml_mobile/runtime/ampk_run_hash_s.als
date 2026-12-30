
;;; The C hash functions of the Metal host and of the tests, over the leaves of ampk_xxh64_e11_s.als. A runtime without
;;; Metal links none of it.
(extern-c hash-init ((s word) (n i64)) -> i64 "ampk_xxh64_e11_init")
(extern-c hash-update ((lanes word) (ln i64) (body word) (bn i64) (data word) (n i64)) -> i64 "ampk_xxh64_e11_update")
(extern-c hash-final ((s word) (n i64)) -> i64 "ampk_xxh64_e11_final")
(extern-c run-at ((p (ptr u8)) (off i64)) -> word "ampk_run_at")

(def ampk_xxh64_init ((st word)) -> void (hash-init st 80))
(def ampk_xxh64_update ((st word) (data word) (n word)) -> void (hash-update st 32 (bit-and (+ st 32) word-mask) 44 data n))
(def ampk_xxh64_final ((st word)) -> u64 (let ((h i64 (hash-final st 80))) (return h)))

;; Hash the committed KV rows by layer, side and head, or return 0 when there are none. For tests only.
(static-buf kv-space 80 :align 16) ; @wasm32
(def ampk_test_model_kv_hash ((m (ptr RunModelBytes))) -> u64
  (local-buf kv-space 80) ; @native
  (if (ptr-null? m) (return 0))
  (field-slice v RunModelBytes b m)
  ;; A model without committed rows may have no META yet.
  (if (or (= (field-get RunModel r3_kv v 0) 0) (= (field-get RunModel committed_pos v 0) 0)) (return 0))
  (let* ((st i64 (address kv-space)) (lay i64 (offsetof RunModel lay)) (base i64 (field-get RunModel r3_kv v 0)) (heads i64 (run-meta m 56))
         (sides i64 (* 2 (run-meta m 36))) (n i64 (* (field-get RunModel committed_pos v 0) (field-get RunLayout kv_row_bytes v lay)))
         (side i64 0) (head i64 0))
    (if (or (= n 0) (= heads 0) (= sides 0)) (return 0))
    (hash-init (bit-and st word-mask) 80)
    (while (< side sides)
      (set! head 0)
      (while (< head heads)
        (hash-update (bit-and st word-mask) 32 (bit-and (+ st 32) word-mask) 44
          (bit-and (+ (+ base (* head (field-get RunLayout kv_head_stride v lay)))
                      (+ (* (bit-and side 1) (field-get RunLayout kv_side_stride v lay)) (* (shr side 1) (field-get RunLayout kv_layer_stride v lay))))
                   word-mask) n)
        (set! head (+ head 1)))
      (set! side (+ side 1)))
    (let ((h i64 (hash-final (bit-and st word-mask) 80))) (return h))))
(extern-c run-meta ((m (ptr RunModelBytes)) (off i64)) -> int "ampk_run_meta")
