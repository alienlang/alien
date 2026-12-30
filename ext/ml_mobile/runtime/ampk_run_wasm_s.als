
;;; Readers of Wasm32, whose indirect calls need the exact types of C. Every model runs on the CPU there.

(struct-layout RunReaderBytes
  (read_at (c-fn ((ctx c-ptr) (off u64) (dst u32) (n u32) (got u32)) -> c-ptr))
  (read_seq (c-fn ((ctx c-ptr) (dst u32) (n u32) (got u32)) -> c-ptr))
  (size (c-fn ((ctx c-ptr) (out u32)) -> c-ptr))
  (ctx c-ptr))
(extern-c copy ((d u32) (s u32) (n u32)) -> int "memcpy")
(extern-c initial-extent () -> i64 "ampk_wasm_initial_extent")

;; Store the size of a package at out. Returns 0, or a message number for an incomplete reader or a failed call.
(def- read-size ((r (ptr RunReaderBytes)) (out u32)) -> i64
  (if (or (ptr-null? r) (ptr-null? (field-get RunReaderBytes size r))
          (and (ptr-null? (field-get RunReaderBytes read_at r)) (ptr-null? (field-get RunReaderBytes read_seq r)))) (return 33))
  (return (if (= (call-fn-ptr (field-get RunReaderBytes size r) (field-get RunReaderBytes ctx r) out) 0) 0 34)))

;; Read n bytes at off. Returns 1, or 0 when the first read finds the end, else -1.
(def- read-all ((r (ptr RunReaderBytes)) (off i64) (dst u32) (n u32)) -> i64
  (local-buf got 4)
  (let ((first i64 0) (count i64 0) (ctx c-ptr (field-get RunReaderBytes ctx r))
        (at (c-fn ((ctx c-ptr) (off u64) (dst u32) (n u32) (got u32)) -> c-ptr) (field-get RunReaderBytes read_at r))
        (seq (c-fn ((ctx c-ptr) (dst u32) (n u32) (got u32)) -> c-ptr) (field-get RunReaderBytes read_seq r)))
    (while (!= n 0)
      (put-u32! got 0 0)
      (if (!= (if (ptr-null? at) (call-fn-ptr seq ctx dst n (run-at got 0)) (call-fn-ptr at ctx off dst n (run-at got 0))) 0)
        (return -1))
      (set! count (load-u32 got 0))
      (if (= count 0) (return first))
      (if (> count n) (return -1))
      (set! first -1)
      (set! off (+ off count))
      (set! dst (bit-and (+ dst count) word-mask))
      (set! n (bit-and (- n count) word-mask)))
    (return 1)))
(def ampk_read_exact ((r (ptr RunReaderBytes)) (off u64) (dst u32) (n u32)) -> u32
  (return (if (= (call-leaf read-all r off dst n) 1) 1 0)))

(def- step ((m (ptr RunModelBytes mut)) (pos i64) (n i64) (last i64)) -> i64
  (return (exec-step m (bit-and pos word-mask) (bit-and n word-mask) (bit-and last word-mask))))
