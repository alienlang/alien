;; Production faults for bench/verify/db/DbWalFrameProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "begin-with-payload" "lib/db/wal.aln"
  "((fx= op (WAL-OP-BEGIN)) (fx= plen 0))"
  "((fx= op (WAL-OP-BEGIN)) (fx>= plen 0))" ""
  (("frame_length_accepted_iff"
    "have g := claim 1 1 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [valid_opcode_plen_p, wal_op_begin, wal_op_put, wal_op_del, wal_op_commit, wal_op_schema_reg, wal_f_single_op, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "put-without-key" "lib/db/wal.aln"
  "((fx= op (WAL-OP-PUT)) (fx>= plen 12))"
  "((fx= op (WAL-OP-PUT)) (fx>= plen 11))" ""
  (("frame_length_accepted_iff"
    "have g := claim 2 11 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  revert g; decide")))
(fault "shortest-delete-refused" "lib/db/wal.aln"
  "((fx= op (WAL-OP-DEL)) (fx>= plen 8))"
  "((fx= op (WAL-OP-DEL)) (fx> plen 8))" ""
  (("frame_length_accepted_iff"
    "have g := claim 3 8 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [valid_opcode_plen_p, wal_op_begin, wal_op_put, wal_op_del, wal_op_commit, wal_op_schema_reg, wal_f_single_op, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "long-commit" "lib/db/wal.aln"
  "((fx= op (WAL-OP-COMMIT)) (fx= plen 12))"
  "((fx= op (WAL-OP-COMMIT)) (fx>= plen 12))" ""
  (("frame_length_accepted_iff"
    "have g := claim 4 13 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [valid_opcode_plen_p, wal_op_begin, wal_op_put, wal_op_del, wal_op_commit, wal_op_schema_reg, wal_f_single_op, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "short-schema" "lib/db/wal.aln"
  "((fx= op (WAL-OP-SCHEMA-REG)) (fx>= plen 14))"
  "((fx= op (WAL-OP-SCHEMA-REG)) (fx>= plen 13))" ""
  (("frame_length_accepted_iff"
    "have g := claim 5 13 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [valid_opcode_plen_p, wal_op_begin, wal_op_put, wal_op_del, wal_op_commit, wal_op_schema_reg, wal_f_single_op, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "short-single-operation" "lib/db/wal.aln"
  "((fx= op (WAL-F-SINGLE-OP)) (fx>= plen 9))\n      (t nil)))"
  "((fx= op (WAL-F-SINGLE-OP)) (fx>= plen 8))\n      (t nil)))" ""
  (("frame_length_accepted_iff"
    "have g := claim 6 8 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [valid_opcode_plen_p, wal_op_begin, wal_op_put, wal_op_del, wal_op_commit, wal_op_schema_reg, wal_f_single_op, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "unknown-opcode-accepted" "lib/db/wal.aln"
  "((fx= op (WAL-F-SINGLE-OP)) (fx>= plen 9))\n      (t nil)))"
  "((fx>= op (WAL-F-SINGLE-OP)) (fx>= plen 9))\n      (t nil)))" ""
  (("frame_length_accepted_iff"
    "have g := claim 7 9 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [valid_opcode_plen_p, wal_op_begin, wal_op_put, wal_op_del, wal_op_commit, wal_op_schema_reg, wal_f_single_op, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(control "same-lengths-other-order" "lib/db/wal.aln"
  "((fx= op (WAL-OP-PUT)) (fx>= plen 12))\n      ((fx= op (WAL-OP-DEL)) (fx>= plen 8))"
  "((fx= op (WAL-OP-DEL)) (fx>= plen 8))\n      ((fx= op (WAL-OP-PUT)) (fx>= plen 12))" ""
  (("frame_length_accepted_iff"
    "have g := claim 2 11 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  revert g; decide")))
