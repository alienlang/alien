;;; A function with the name of an AlienDW stream leaf. Linked with and without hidden visibility into Mach-O libraries, it
;;; shows that the export audit finds a leaked leaf and accepts a hidden one.
(def dw_fs_read_want () -> i64 (return 42))
