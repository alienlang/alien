;;; tests/ml/w31_pure_drivers/c_bridge.als
;;; Serves the table of bridge_table.aln inside a whitebox suite. The table is written once before any thread starts and only read
;;; afterwards, so lookups need no lock.
;;;
;;; Build: --alien-s --allow-static-mut --verify-ir.

(static-i64 table 0)
(static-i64 slide 0)
(static-i64 slot 0)

;; This function's own address, which the loader has already relocated.
(static-data self (array u64 1) ((leaf-addr bridge_k)) :ro)

;; Typed views of an address.
(def- words ((p i64)) -> (values (ptr u64) i64) (return (values p 0)))
(def- halves ((p i64)) -> (values (ptr u32) i64) (return (values p 0)))
(def- chars ((p i64)) -> (values (ptr u8) i64) (return (values p 0)))

;; Loads one 64-bit word.
(def- word-at ((p i64)) -> i64
  (let-mv ((a (ptr u64)) (z i64)) (call-leaf words p) (return (ptr-load-u64 a z))))

;; Loads one unsigned 32-bit word.
(def- half-at ((p i64)) -> i64
  (let-mv ((a (ptr u32)) (z i64)) (call-leaf halves p) (return (ptr-load-u32 a z))))

;; Loads one byte.
(def- char-at ((p i64)) -> i64
  (let-mv ((a (ptr u8)) (z i64)) (call-leaf chars p) (return (ptr-load-u8 a z))))

;; Compares two NUL-terminated strings bytewise.
(def- compare ((a i64) (b i64)) -> i64
  (let ((i i64 0))
    (while (and (= (call-leaf char-at (+ a i)) (call-leaf char-at (+ b i))) (!= (call-leaf char-at (+ a i)) 0))
      (set! i (+ i 1)))
    (return (- (call-leaf char-at (+ a i)) (call-leaf char-at (+ b i))))))

;; Installs the table at p, which must stay mapped, and derives the load bias of this image.
(def bridge_open ((p i64)) -> i64
  (static-set! table p)
  (static-set! slide (- (table-ref self 0) (call-leaf word-at (+ p 8))))
  (return (call-leaf word-at p)))

;; Uninstalls the table and returns its address, so that the caller can free it.
(def bridge_close () -> i64
  (let ((p i64 (static-get table)))
    (static-set! table 0)
    (return p)))

;; Value of the entry called name (an address is already relocated), or 2^64 - 1.
(def bridge_k ((name i64)) -> i64
  (let ((rows i64 (static-get table)) (lo i64 0) (hi i64 0))
    (if (= rows 0) (return -1))
    (set! hi (call-leaf word-at rows))
    (while (< lo hi)
      (let* ((mid i64 (shr (+ lo hi) 1)) (e i64 (+ rows (+ 16 (* mid 16))))
             (c i64 (call-leaf compare name (+ rows (call-leaf half-at (+ e 8))))))
        (if (= c 0)
          (return (+ (call-leaf word-at e) (if (= (call-leaf half-at (+ e 12)) 1) (static-get slide) 0))))
        (if (< c 0) (set! hi mid) (set! lo (+ mid 1)))))
    (return -1)))

;; One address for the driver's own state, so that a callback, which takes no context argument, can reach it.
(def bridge_slot () -> i64 (return (static-get slot)))
(def bridge_slot_set ((p i64)) -> i64 (static-set! slot p) (return 0))
