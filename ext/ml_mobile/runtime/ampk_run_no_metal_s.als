
;;; What libampk.a of an Apple target reports without the objects of build_metal.aln, which come first in the link. This
;;; object stays out of an image that has them.
(extern-c run-report ((e (ptr u32 mut)) (k i64) (rc i64)) -> i64 "ampk_run_report")
(extern-c mtl-close ((m i64)) -> i64 "ampk_mtl_close")
(def ampk_metal_init ((m i64) (qe i64) (made (ptr u32 mut)) (e (ptr u32 mut))) -> i32
  (if (not (ptr-null? made)) (ptr-put-u32! made 0 0))
  (return (run-report e 96 0)))
(def ampk_metal_exec_step ((m i64) (pos i64) (n i64) (last i64)) -> i32 (return 8))
(def ampk_metal_sample_argmax ((m i64) (out i64)) -> i32 (return 8))
(def ampk_metal_close ((m i64)) -> void (mtl-close m))
