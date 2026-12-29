;;; Exact backing stores for the Java arrays used by the mock JNI driver. Handles and their counters remain stable.
(static-data held_arrays (array i64 3) (0 0 0))
(static-data saved_data (array i64 3) (0 0 0))

;; Byte size of the array's actual backing buffer, not the size a particular region call requests.
(def- array-bytes ((a i64)) -> i64
  (if (= a 0) (return 0))
  (let ((kind i64 (call-leaf rd a)))
    (return (* (call-leaf rd (+ a 8)) (cond ((= kind 2) 8) ((= kind 3) 2) ((= kind 4) 4) (t 1))))))

;; Take all original addresses before swizzling any handle, so alias checks still see the same reference.
(def- jni-stage ((a i64) (am i64) (b i64) (bm i64) (c i64) (cm i64)) -> i64
  (let* ((ap i64 (if (= a 0) 0 (call-leaf rd (+ a 16)))) (bp i64 (if (= b 0) 0 (call-leaf rd (+ b 16))))
         (cp i64 (if (= c 0) 0 (call-leaf rd (+ c 16)))) (i i64 0))
    (table-set! held_arrays 0 a)
    (table-set! held_arrays 1 b)
    (table-set! held_arrays 2 c)
    (table-set! saved_data 0 ap)
    (table-set! saved_data 1 bp)
    (table-set! saved_data 2 cp)
    (call-leaf stage ap (call-leaf array-bytes a) am bp (call-leaf array-bytes b) bm cp (call-leaf array-bytes c) cm)
    (while (< i 3)
      (let ((p i64 (table-ref held_arrays i)))
        (if (!= p 0) (call-leaf wr (+ p 16) (call-leaf staged i))))
      (set! i (+ i 1)))
    (return 0)))

;; Restore the descriptors and release the buffers once the wrapper returns (also on JNI exceptions).
(def- jni-unstage ((v i64)) -> i64
  (let ((i i64 0))
    (while (< i 3)
      (let ((a i64 (table-ref held_arrays i)))
        (if (!= a 0) (call-leaf wr (+ a 16) (table-ref saved_data i))))
      (set! i (+ i 1))))
  (return (call-leaf unstage v)))

;; Delta and effect entries live in bridge_arrays.als: only the bridge program links the Typed Alien-S bridge modules.
