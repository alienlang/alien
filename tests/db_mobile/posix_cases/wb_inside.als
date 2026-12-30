;; tests/db_mobile/posix_cases/wb_inside.als -- wb_adapter.aln compiles this text as the end of the whitebox's copy of
;; adm_store_posix_s.als, for what no other object can reach: both words of a private leaf's pair result, and local data.

;; Address of the adapter's own errno table.
(def wb_errnos () -> i64 (attrs (visibility default)) (return (table-ref p_addrs 1)))

(def open_reg_in_ed ((fd i32) (name i64) (acc i32) (site i32) (size i64) (dirty i64)) -> i64 (attrs (visibility default))
  (let-mv ((r i64) (n i64)) (call-leaf open_reg fd name acc site (if (= size 0) 0 (call-leaf ld64 size)) dirty)
    (if (!= size 0) (call-leaf st64 size n))
    (return r)))

;; file_op with the kind, word 4 and word 3 of w in one request, and word 1 as its descriptor.
(def run_io ((h i64) (name i64) (w i64) (buf i64) (n i64) (off i64)) -> i64 (attrs (visibility default))
  (let ((req i64 (bit-or (call-leaf ld64 w)
                         (bit-or (shl (bit-and (call-leaf ld64 (+ w 32)) 255) 8) (shl (call-leaf ld64 (+ w 24)) 16)))))
    (let-mv ((rc i64) (_z i64)) (call-leaf file_op h name req (call-leaf ld64 (+ w 8)) buf n off) (return rc))))

(def list_edition_dirs_opt ((s i64) (fd i32) (fresh u32) (dirs i64) (cap i64) (n i64)) -> i64 (attrs (visibility default))
  (let-mv ((st i64) (cnt i64)) (call-leaf list_editions s fd (bit-and fresh 1) dirs cap)
    (call-leaf st64 n cnt)
    (return st)))
