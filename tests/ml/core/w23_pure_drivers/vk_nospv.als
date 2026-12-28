;;; tests/ml/core/w23_pure_drivers/vk_nospv.als -- The Vulkan runtime built without SPIR-V: token ids at an odd address, and
;;; the error of every call on a null context. m15_wave3_fs_leaves_test.aln joins this file to prelude.als and links it with
;;; ext/ml/rt_vulkan_ops.c, which it builds with trapping alignment UBSan. The exit status is the number of the check that
;;; failed, or 0. Typed Alien-S reserves names that start with rt_, so the test binds each drv_vulkan_* to rt_vulkan_*.

(extern-leaf ids_ok "drv_vulkan_embed_ids_ok" ((ids i64) (n i64) (vocab i64) (kind i64)) -> i64)
(extern-leaf vk_add "drv_vulkan_add_f32" ((c i64) (a i64) (b i64) (o i64) (n i64)) -> i64)
(extern-leaf vk_norm "drv_vulkan_rmsnorm_f32" ((c i64) (x i64) (w i64) (y i64) (rows i64) (d i64) (eps f32)) -> i64)
(extern-leaf vk_copy "drv_vulkan_copy_strided_f32" ((c i64) (s i64) (d i64) (plan i64)) -> i64)

;; Whether one id of `size` bytes, one byte into a block that ends with it, is below vocab. The callee returns a bool, whose
;; upper bits are undefined. Kinds: 0 u32, 1 i32, 2 i64.
(def- id_ok ((v i64) (size i64) (vocab i64) (kind i64)) -> i64
  (let ((p i64 (call-leaf raw (+ size 1))))
    (if (= size 8) (call-leaf st (+ p 1) v) (call-leaf sti (+ p 1) v))
    (return (bit-and (call-leaf ids_ok (+ p 1) 1 vocab kind) 255))))

(def vk_nospv_main ((argc i64) (argv i64)) -> i64
  (let ((bad-handle i64 -6))
    (if (!= (call-leaf id_ok 7 8 8 2) 1) (return 1))
    (if (!= (call-leaf id_ok 7 8 7 2) 0) (return 2))
    (if (!= (call-leaf id_ok -1 4 3000000000 1) 0) (return 3))
    (if (!= (call-leaf id_ok 0 4 1 0) 1) (return 4))
    (if (!= (call-leaf sx (call-leaf vk_add 0 1 2 3 4)) bad-handle) (return 5))
    (if (!= (call-leaf sx (call-leaf vk_norm 0 1 0 3 1 4 0.00001)) bad-handle) (return 6))
    (if (!= (call-leaf sx (call-leaf vk_copy 0 1 2 0)) bad-handle) (return 7))
    (call-leaf drop 0)
    (return 0)))
