;;; Native driver imports the three production leaves at their flattened C ABI.
(extern-leaf am_vm_s_verify ((hdr (slice u8)) (body (slice u8))) -> i64)
(extern-leaf am_vm_s_consts ((pool (slice u8)) (strings i64)) -> i64)
(extern-leaf am_vm_s_run ((body (slice u8)) (nf i64) (consts (slice u8))
                           (regs (slice u8 mut)) (st (slice u8 mut)) (work (slice u8 mut))) -> i64)
