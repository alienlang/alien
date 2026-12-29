;;; The public function of the shared library that m18_w6_rt_plan_fs_test.aln links with the archive of the hidden plan leaves
;;; when the runtime's own library is not built. It calls two of them, so the library has them and must not export them.

(extern-leaf w6g_segtree_build_static ((io i64) (io-len i64) (out i64) (out-len i64) (k i64)) -> i64)
(extern-leaf w6e_op_ref_spec ((op i64)) -> i64)

(def probe_entry ((x i64)) -> i64
  (return (+ (call-leaf w6g_segtree_build_static 0 0 0 0 x) (call-leaf w6e_op_ref_spec x))))
