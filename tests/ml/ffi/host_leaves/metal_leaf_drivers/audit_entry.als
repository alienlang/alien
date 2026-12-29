;;; The public function of the shared library that m18_c1_metal_fill_rand_fs_test.aln links with the hidden Metal leaves. It calls
;;; two of them, so the library has them, and the export audit must find this name and none of theirs.

(extern-leaf mtl_as_make_handle ((idx i64) (gen i64)) -> i64)
(extern-leaf vml_as_udiv32 ((a i64) (b i64)) -> i64)

(def c1_audit_entry ((x i64)) -> i64
  (return (+ (call-leaf mtl_as_make_handle (bit-and x 7) 2) (call-leaf vml_as_udiv32 100 7))))
