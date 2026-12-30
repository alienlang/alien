;;; Float-only callees after a float-only call, in the shape a ray tracer's slab test takes.
;;; The first call leaves the integer result register call-clobbered dead. Nothing below reads it, because
;;; the slab and its caller chain take four `f64` values and return two, so the verifier must not invent an
;;; integer argument for them. The leaves stay exported, which keeps every optimizer level from inlining the
;;; calls away, and the mixed leaf at the end really does read its integer argument.

;; Dot product of two pairs, returning only in the first float register.
(def fp_leaf_a ((a f64) (b f64) (c f64) (d f64)) -> f64 (return (f64+ (f64* a b) (f64* c d))))

;; Entry and exit distances for one slab, ordered on either branch.
(def geom_slab ((a f64) (b f64) (c f64) (d f64)) -> (values f64 f64)
  (let* ((t1 f64 (f64/ (f64- c a) b)) (t2 f64 (f64/ (f64- d a) b)))
    (if (!= (f64-lt t1 t2) 0) (return (values t1 t2)))
    (return (values t2 t1))))

;; A float-only wrapper, so the slab's liveness has to travel through one call.
(def geom_chain ((a f64) (b f64) (c f64) (d f64)) -> (values f64 f64)
  (let-mv ((p f64) (q f64)) (call-leaf geom_slab a b c d)
    (return (values (f64+ p c) (f64+ q d)))))

;; The control case: this one reads `n`, so its caller has to set the integer argument again.
(def geom_mixed ((n i64) (a f64) (b f64) (c f64) (d f64)) -> (values f64 f64)
  (return (values (f64+ a (i64->f64 n)) (f64+ (f64- c d) b))))

;; A void float leaf, which returns in no register at all.
(def fp_void ((a f64) (b f64) (c f64) (d f64)) -> void
  (if (!= (f64-lt a b) 0) (return))
  (return))

;; Chain the calls so each one starts with the integer result register already dead.
(def geom_ray_scalar ((n i64) (a f64) (b f64) (c f64) (d f64)) -> f64
  (let* ((x f64 (call-leaf fp_leaf_a a b c d)))
    (let-mv ((p f64) (q f64)) (call-leaf geom_slab x b c d)
      (let-mv ((r f64) (s f64)) (call-leaf geom_chain p b c d)
        (call-leaf fp_void r b c d)
        (let-mv ((u f64) (v f64)) (call-leaf geom_mixed n r b c d)
          (return (f64+ (f64+ (f64+ p q) (f64+ r s)) (f64+ u v))))))))
