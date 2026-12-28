;;; tests/touch/ios_host/shapes.als -- A class whose methods have every kind of argument and result that the host's methods need.
;;; base_probe.aln calls them on Linux, and the simulator run calls them through real Objective-C. Joined after the host's files.

;; ---- Methods: arguments of each kind, and a result of each kind ----

;; void, with an object. BOOL, with a BOOL whose upper bits are undefined. int, with a signed int. Pointer. double.
;; A CGRect argument is its four doubles on arm64.
(def- on-void ((self i64) (cmd i64) (o i64)) -> i64 (c_store (call-leaf to-words (+ (c_indexed self) 88)) o) (return 0))
(def- on-bool ((self i64) (cmd i64) (on i64)) -> i64 (return (if (= (bit-and on 255) 0) 1 0)))
(def- on-int ((self i64) (cmd i64) (x i64)) -> i64 (return (/ (sar (shl x 32) 32) 4)))
(def- on-pointer ((self i64) (cmd i64)) -> i64 (return (c_indexed self)))
(def- on-double ((self i64) (cmd i64) (x f64)) -> f64 (return (f64* x 0.5)))
(def- on-rect ((self i64) (cmd i64) (x f64) (y f64) (w f64) (h f64) (scale i64)) -> f64
  (return (f64+ (f64+ x y) (f64* (f64* w h) (i64->f64 scale)))))

(struct-layout ShapeImps
  (void_m (c-fn ((self i64) (cmd i64) (o i64)) -> i64)) (bool_m (c-fn ((self i64) (cmd i64) (on i64)) -> i64))
  (int_m (c-fn ((self i64) (cmd i64) (x i64)) -> i64)) (pointer_m (c-fn ((self i64) (cmd i64)) -> i64))
  (double_m (c-fn ((self i64) (cmd i64) (x f64)) -> f64))
  (rect_m (c-fn ((self i64) (cmd i64) (x f64) (y f64) (w f64) (h f64) (scale i64)) -> f64)))
(const-cstr shape-methods "keep: v@:@ flip: B@:B quarter: i@:i words ^v@: half: d@:d area:scale: d@:{CGRect={CGPoint=dd}{CGSize=dd}}q ")
(const-cstr shape-name "AMUIKitShape")
(def- to-shape-imps ((p c-ptr)) -> (ptr ShapeImps mut) (return (ptr-cast p (ptr ShapeImps mut))))
(def x_shape_class () -> i64
  (let ((c i64 (c_alloc_pair (c_class nsobject-name) shape-name 0)) (p i64 (c_calloc 1 (sizeof ShapeImps))) (rc i64 0))
    (if (or (= c 0) (= p 0)) (return 0))
    (let ((m (ptr ShapeImps mut) (call-leaf to-shape-imps p)))
      (field-put! ShapeImps void_m m (leaf-addr on-void)) (field-put! ShapeImps bool_m m (leaf-addr on-bool))
      (field-put! ShapeImps int_m m (leaf-addr on-int)) (field-put! ShapeImps pointer_m m (leaf-addr on-pointer))
      (field-put! ShapeImps double_m m (leaf-addr on-double)) (field-put! ShapeImps rect_m m (leaf-addr on-rect)))
    (set! rc (call-leaf add-methods c (call-leaf to-words p) shape-methods 6))
    (c_free p)
    (c_register_pair c)
    (return (if (= rc 0) c 0))))
