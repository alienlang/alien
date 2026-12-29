;; Live callers of the functions that the bound proofs extract, checked by bound_callers.aln with the rules that
;; bench/verify/app_bind/live_callers.aln explains. One form per production module. A row that no longer matches means that
;; production makes the decision another way: route the caller back through the proved function, or prove what it does now.

("db.protocol_guard"
  (root "db.protocol_guard/resolve-by-status"
    (call "lib/db/acr_dist_alnr.aln" resolve
      (first (pg/resolve-by-status (cdr st) (not (null pr))))))
  (root "db.protocol_guard/resolve-by-abort"
    (call "lib/db/acr_dist_alnr.aln" resolve
      (out (pg/resolve-by-abort (cdr ab) again))))
  (root "db.protocol_guard/quorum-p"
    (call "lib/db/acr_dist_alnr_node.aln" quorum-p
      (def- _ ((s NodeSt)) -> _ (pg/quorum-p (len (nodest-fols s)) (nodest-rf s))))
    (call "lib/db/acr_dist_alnr_node.aln" ok-replies
      (let ((won (or repl (pg/quorum-p (count-gt oks i 0) (nodest-rf s))))) (ok-replies s (cdr items) oks (fx+ i 1) (cons (reply (if won 0 4) pl) acc)))))
  (root "db.protocol_guard/needs-quorum-p"
    (call "lib/db/acr_dist_alnr_node.aln" rep-status
      (if (pg/needs-quorum-p op status) (len (nodest-fols s)) 0)))
  (root "db.protocol_guard/reply-status"
    (call "lib/db/acr_dist_alnr_node.aln" rep-status
      (def- _ ((s NodeSt) (op i64) (status i64)) -> _ (pg/reply-status op status (if (pg/needs-quorum-p op status) (len (nodest-fols s)) 0) (nodest-rf s))))))

("db.acr_dist_alnr_node"
  (root "db.acr_dist_alnr_node/quorum-p"
    (call "lib/db/acr_dist_alnr_node.aln" ok-replies
      (let ((lost (and dep (nodest-primary s) (not (quorum-p s))))) _))
    (call "lib/db/acr_dist_alnr_node.aln" cdc-read
      ((and (fx> (nodest-rf s) 1) (not (quorum-p s))) (reply 4 "")))
    (call "lib/db/acr_dist_alnr_node.aln" snap-read
      (if (and (fx= op 35) (not (quorum-p s))) (reply 4 "") _)))
  (root "db.acr_dist_alnr_node/rep-status"
    (call "lib/db/acr_dist_alnr_node.aln" group-add
      ((PlanReply st payload) (group-rep g (if repl 4 (rep-status s op st)) payload)))
    (call "lib/db/acr_dist_alnr_node.aln" direct-write
      ((PlanReply st pl) (cons s (reply (rep-status s op st) pl))))))

("db.wal"
  (helper "db.wal/wal-op-begin" "db.wal/valid-opcode-plen-p")
  (helper "db.wal/wal-op-put" "db.wal/valid-opcode-plen-p")
  (helper "db.wal/wal-op-del" "db.wal/valid-opcode-plen-p")
  (helper "db.wal/wal-op-commit" "db.wal/valid-opcode-plen-p")
  (helper "db.wal/wal-op-schema-reg" "db.wal/valid-opcode-plen-p")
  (helper "db.wal/wal-f-single-op" "db.wal/valid-opcode-plen-p")
  (root "db.wal/valid-opcode-plen-p"
    (call "lib/db/wal.aln" validate-frame-header
      ((not (valid-opcode-plen-p op plen)) (w-corrupt-wal off "frame illegal opcode or payload length")))))

("db.pager_wb"
  (root "db.pager_wb/layout-word"
    (call "lib/db/pager_gap.aln" set-count
      (wr (wr st (fx+ b (px n)) n) (fx+ b (px free)) (wb/layout-word n start)))
    (call "lib/db/pager_gap.aln" page-init
      (wr _ (fx+ b 4) (wb/layout-word 0 0)))
    (call "lib/db/pager_vacuum.aln" page-img
      (wr (wr (wr (wr t0 0 (fx+ (PG-MAGIC) (fxshl ty 32))) 1 pid) 3 n) 4 (wb/layout-word n ns))))
  (through "db.pager_wb/slots-fit-p" "db.pager_wb/layout-ok-p")
  (root "db.pager_wb/layout-ok-p"
    (call "lib/db/pager.aln" page-load-live
      (if (not (wb/layout-ok-p n w4)) (set-err st (PG-ERR-CORRUPT)) _))
    (call "lib/db/pager.aln" root-height
      ((not (and (wb/page-valid-p s pid) (wb/layout-ok-p (bytes-i64-at s 24) (bytes-i64-at s 32)))) 0))
    (call "lib/db/pager_mmap.aln" hdr-ok-p
      (and (fx= (fxand w0 4294967295) (PG-MAGIC)) (or (fx= (fxshr w0 32) 1) (fx= (fxshr w0 32) 2)) (wb/layout-ok-p n w4)))
    (call "lib/db/pager_mmap.aln" chunk-ok-p
      (and (fx= (bytes-u32-at s o) (PG-MAGIC)) (= (bytes-i64-at s (fx+ o 8)) (fx+ pid0 i)) _ (wb/layout-ok-p n w4) (wb/words-fix-p s o 7) _ (chunk-ok-p s pid0 (fx+ i 1) k)))
    (call "lib/db/pager_vacuum.aln" page-at
      (and (wb/page-valid-p s pid) (wb/layout-ok-p (bytes-i64-at s 24) (bytes-i64-at s 32))))
    (call "lib/db/pager.aln" image-recs
      (if (and img _ (wb/layout-ok-p n (bytes-i64-at b (fx+ p 32)))) _ _))
    (call "lib/db/pager_wb.aln" live-pages
      ((not (and (page-valid-p s pid) (layout-ok-p (bytes-i64-at s 24) (bytes-i64-at s 32)))) 0))
    (call "lib/db/pager_wb.aln" chain-rows
      (and (page-valid-p s pid) (layout-ok-p (bytes-i64-at s 24) (bytes-i64-at s 32))))))

("db.pitr"
  (root "db.pitr/record-past-target-p"
    (call "lib/db/pitr.aln" step-apwr-rec
      ((record-past-target-p target end-lsn cts) (res/Ok (make-replayout snap t max-ts))))))

("db.ssi"
  (root "db.ssi/txns-concurrent-p"
    (call "lib/db/ssi.aln" record-read-conflicts
      (and (not (null ot)) (txns-concurrent-p reader ot) (has (ssitxn-write-keys ot) ks)))
    (call "lib/db/ssi.aln" record-read-conflicts
      (and (not (null ot)) (txns-concurrent-p reader ot) (wkeys-match-range-p (ssitxn-write-keys ot) tid lo hi)))
    (call "lib/db/ssi.aln" record-read-conflicts
      (and (not (null ot)) (txns-concurrent-p reader ot)))
    (call "lib/db/ssi.aln" record-write-conflicts
      (and (not (null ot)) (txns-concurrent-p ot writer)))
    (call "lib/db/ssi.aln" record-write-conflicts
      (and (not (null ot)) (txns-concurrent-p ot writer) (locks-match-key-p (ssitxn-read-locks ot) tid pk))))
  (root "db.ssi/gc-prunable-p"
    (call "lib/db/ssi.aln" ssi-gc
      (if (gc-prunable-p tx ms) (cons tid acc) acc)))
  (root "db.ssi/pred-matches-key-p"
    (call "lib/db/ssi.aln" locks-match-key-p
      ((pred-matches-key-p (car locks) tid pk) t)))
  (root "db.ssi/in-range-p"
    (call "lib/db/ssi.aln" wkeys-match-range-p
      (if hit t (bind (t0 p0 ok) (parse-key-str ks) (and ok (in-range-p tid lo-pk hi-pk t0 p0))))))
  (root "db.ssi/overlap-p"
    (call "lib/db/ssi.aln" txns-concurrent-p
      (t (overlap-p (active-state-p (ssitxn-state t1)) (ssitxn-commit-ver t1) (ssitxn-snap-ver t1) (active-state-p (ssitxn-state t2)) (ssitxn-commit-ver t2) (ssitxn-snap-ver t2)))))
  (root "db.ssi/prunable-p"
    (call "lib/db/ssi.aln" gc-prunable-p
      (and (committed-state-p (ssitxn-state tx)) (prunable-p (ssitxn-commit-ver tx) min-snap)))))

("mvc.core"
  (root "mvc.core/changeset-new"
    (call "lib/mvc/changeset.aln" cs-new
      (def _ ((model-tag sym) (op-kind sym) (expected-ver i64) (data a)) -> _ (core/changeset-new model-tag op-kind expected-ver data nil)))
    (call "lib/mvc/schema.aln" emit-cs-body
      (let* _ (mvc.core/changeset-new (quote ,(sym n)) (quote ,op-sym) ,ver-expr mvc_d ,(cdr th))))
    (call "lib/mvc/shell_mods/admin_core.aln" admin-errs->changeset
      (def _ ((es (list (pair str str)))) -> _ (core/changeset-new 'admin 'update 0 0 (fixed-errs es nil)))))
  (root "mvc.core/changeset-with-error"
    (call "lib/mvc/changeset.aln" cs-add-error
      (def _ ((cs (core/Changeset a)) (field str) (code str) (msg str)) -> _ (core/changeset-with-error cs (core/make-fielderr field code msg))))))

("mvc.changeset"
  (root "mvc.changeset/cs-for-create"
    (call "lib/touch/runtime_mods/mvc.aln" cs-new
      (def _ ((d a)) -> _ (mvcs/cs-for-create 'mobile d)))
    (call "lib/touch/runtime_mods/mvc.aln" cs-for-create
      (def _ ((model-tag sym) (d a)) -> _ (mvcs/cs-for-create model-tag d)))
    (call "lib/mvc/schema.aln" emit-cs-body
      (if (eq op-sym 'create) `(mvc.changeset/cs-for-create (quote ,(sym n)) mvc_d) _))
    (call "examples/alienpic/mvc/alienpic_schema.aln" ap-changeset-comment
      (cs0 (chg/cs-for-create 'comment cand))))
  (root "mvc.changeset/cs-for-update"
    (call "lib/touch/runtime_mods/mvc.aln" cs-for-update
      (def _ ((model-tag sym) (expected-ver i64) (d a)) -> _ (mvcs/cs-for-update model-tag expected-ver d)))
    (call "lib/mvc/schema.aln" emit-cs-body
      (if (eq op-sym 'create) _ `(mvc.changeset/cs-for-update (quote ,(sym n)) ,ver-expr mvc_d))))
  (root "mvc.changeset/cs-new"
    (call "lib/mvc/changeset.aln" cs-for-create
      (def _ ((model-tag sym) (data a)) -> _ (cs-new model-tag 'create 0 data)))
    (call "lib/mvc/changeset.aln" cs-for-update
      (def _ ((model-tag sym) (expected-ver i64) (data a)) -> _ (cs-new model-tag 'update expected-ver data))))
  (root "mvc.changeset/cs-add-error"
    (call "examples/alienpic/mvc/alienpic_schema.aln" ap-changeset-comment
      (if (fx>= (bytes-find-byte body 0 0) 0) (chg/cs-add-error cs2 "body" "nul" "must not contain NUL bytes") cs2))
    (call "lib/mvc/changeset.aln" validate-required
      ((fx= n 0) (cs-add-error cs field "required" "can't be blank")))
    (call "lib/mvc/changeset.aln" validate-required
      ((blank-loop v 0 n) (cs-add-error cs field "required" "can't be blank")))
    (call "lib/mvc/changeset.aln" check-length
      ((fx< n lo) (cs-add-error cs field "length" (if (and (fx= lo 1) (equal unit " bytes")) "must be at least 1 bytes" (cat "must be at least " (str lo) unit)))))
    (call "lib/mvc/changeset.aln" check-length
      ((fx> n hi) (cs-add-error cs field "length" (cat "must be at most " (str hi) unit))))
    (call "lib/mvc/changeset.aln" validate-utf8-length
      (cond ((fx< n 0) (cs-add-error cs field "utf8" "is not valid UTF-8")) ((and (fx>= n lo) (fx<= n hi)) cs) (t (check-length cs field n lo hi " characters"))))
    (call "lib/mvc/changeset.aln" validate-range-i64
      ((fx< v lo) (cs-add-error cs field "range" (cat "must be greater than or equal to " (str lo)))))
    (call "lib/mvc/changeset.aln" validate-range-i64
      ((fx> v hi) (cs-add-error cs field "range" (cat "must be less than or equal to " (str hi)))))
    (call "lib/mvc/changeset.aln" validate-inclusion
      (if (member-str-p v allowed) cs (cs-add-error cs field "inclusion" "is not included in the list")))
    (call "lib/mvc/changeset.aln" validate-format
      ((fx> (len pattern) (MVC-MAX-FORMAT-PATTERN-BYTES)) (cs-add-error cs field "format" "has an unsupported format rule")))
    (call "lib/mvc/changeset.aln" validate-format
      ((fx> (len v) (MVC-MAX-FORMAT-INPUT-BYTES)) (cs-add-error cs field "format" "is too long to validate")))
    (call "lib/mvc/changeset.aln" validate-format
      ((res/Err _) (cs-add-error cs field "format" "has an unsupported format rule")))
    (call "lib/mvc/changeset.aln" validate-format
      (if (rx/regex-full-match-p re v) cs (cs-add-error cs field "format" "has invalid format")))
    (call "lib/mvc/changeset.aln" validate-custom
      (if (funcall pred (core/changeset-data cs)) cs (cs-add-error cs field code msg)))
    (call "lib/mvc/schema.aln" mvc__chk-i64
      ((res/Err _) (chg/cs-add-error cs k "type" "is not a valid integer")))
    (call "lib/mvc/schema.aln" mvc__chk-bool
      ((res/Err _) (chg/cs-add-error cs k "type" "is not a valid boolean")))
    (call "lib/mvc/schema.aln" validator-form
      ((fx= (len mvc_v) 0) (mvc.changeset/cs-add-error ,cs ,f "required" "can't be blank")))
    (call "lib/touch/runtime_mods/mvc.aln" cs-add-error
      (def _ ((cs (mvcc/Changeset a)) (field str) (code str) (msg str)) -> _ (mvcs/cs-add-error cs field code msg))))
  (helper "mvc.changeset/cs-valid-p" "mvc.changeset/cs-write-refusal")
  (root "mvc.changeset/cs-write-refusal"
    (call "lib/mvc/model.aln" mvc__create-tx!
      (no (chg/cs-write-refusal cs tag 'create)))
    (call "lib/mvc/model.aln" mvc__update-tx!
      (no (chg/cs-write-refusal cs tag 'update)))
    (call "lib/mvc/model_pin.aln" mvc__upsert-pinned!
      (no (chg/cs-write-refusal cs tag 'upsert)))
    (call "lib/mvc/model_pin.aln" mvc__update-pinned!
      (no (chg/cs-write-refusal cs tag 'update)))
    (call "lib/mvc/model_pin.aln" mvc__update-pinned-etag!
      (no (chg/cs-write-refusal cs tag 'update)))
    (call "lib/mvc/model_pin.aln" mvc__create-etag-tx!
      (no (chg/cs-write-refusal cs tag 'create)))
    (call "lib/mvc/model_pin.aln" mvc__update-etag-tx!
      (no (chg/cs-write-refusal cs tag 'update)))))

("mvc.session"
  (root "mvc.session/mvc-nonce-encode"
    (call "lib/mvc/app.aln" run-finite
      (match (sess/mvc-nonce-encode (runtime-epoch r) slot seq) ((res/Err _) (proxy/drain-503-resp)) _))
    (call "lib/mvc/test_pure.aln" test-request
      (match (sess/mvc-nonce-encode 0 slot seq) ((res/Err _) (wt/resp-text 500 "Test nonce exhausted")) _))))

("mvc.controller"
  (root "mvc.controller/location-bytes-p"
    (call "lib/mvc/controller.aln" redirect-external-allowlisted
      (and (fx<= (len s) 4096) (location-bytes-p s 0))))
  (through "mvc.controller/mvc-safe-local-redirect-p" "mvc.controller/mvc-local-redirect-target")
  (root "mvc.controller/mvc-local-redirect-target"
    (call "lib/mvc/auth_flows.aln" oidc-start-flow
      (rt (ctrl/mvc-local-redirect-target (param ctx "return_to"))))
    (call "lib/mvc/controller.aln" redirect-with-flash
      (redirect (mvc-local-redirect-target s) flash))))

("mvc.sync"
  (helper "mvc.sync/resync-max" "mvc.sync/sync-cursor-advance")
  (helper "mvc.sync/cursor-ret" "mvc.sync/sync-cursor-advance")
  (helper "mvc.sync/cursor-with-state" "mvc.sync/sync-cursor-advance")
  (helper "mvc.sync/cursor-resync-if-live" "mvc.sync/sync-cursor-advance")
  (root "mvc.sync/sync-cursor-advance"
    (call "examples/alienpic/mvc/run_live_sync.aln" client-ingest-sse
      (adv (sy/sync-cursor-advance (deviceclient-cur c) ev)))
    (call "examples/alienpic/mvc/run_offline_sync.aln" ingest-sse
      (adv (sy/sync-cursor-advance (offlinedevice-cur d) ev)))
    (call "examples/alienpic/mvc/test_universal_alienpic.aln" apply-sse-eng
      (adv (sy/sync-cursor-advance cur ev)))
    (call "examples/alienpic/mvc/test_universal_alienpic.aln" apply-sse-desk
      (adv (sy/sync-cursor-advance cur ev)))
    (call "examples/alienpic/mvc/touch_app.aln" touch-ingest-sse
      (adv (sy/sync-cursor-advance cur ev)))))

("dw.schema"
  (helper "dw.schema/str-cmp-loop" "dw.schema/dw-str-cmp-slice")
  (helper "dw.schema/dw-str-cmp-slice" "dw.schema/dw-str-cmp")
  (root "dw.schema/dw-str-cmp"
    (call "lib/dw/codec_parquet.aln" pq-chunk->zonemap
      (fx<= (s/dw-str-cmp lo hi) 0))
    (call "lib/dw/column.aln" zm-str-loop
      (fx< (s/dw-str-cmp st mn) 0))
    (call "lib/dw/column.aln" zm-str-loop
      (fx> (s/dw-str-cmp st mx) 0))
    (call "lib/dw/column.aln" zm-str-loop
      (fx<= (s/dw-str-cmp prev st) 0))
    (call "lib/dw/column.aln" zm-str-loop
      (fx>= (s/dw-str-cmp prev st) 0))
    (call "lib/dw/column.aln" zm-dict-scan
      (cmp (s/dw-str-cmp (pvec-ref dict prev-c) (pvec-ref dict c))))
    (call "lib/dw/column.aln" zm-dict-minmax
      (fx< (s/dw-str-cmp st mn) 0))
    (call "lib/dw/column.aln" zm-dict-minmax
      (fx> (s/dw-str-cmp st mx) 0))
    (call "lib/dw/column.aln" zm-str-view-nn
      (fx< (s/dw-str-cmp st mn) 0))
    (call "lib/dw/column.aln" zm-str-view-nn
      (fx> (s/dw-str-cmp st mx) 0))
    (call "lib/dw/column.aln" zm-str-view-nn
      (fx<= (s/dw-str-cmp prev st) 0))
    (call "lib/dw/column.aln" zm-str-view-nn
      (fx>= (s/dw-str-cmp prev st) 0))
    (call "lib/dw/column.aln" dw-zone-merge
      (fx<= (s/dw-str-cmp mn1 mn2) 0))
    (call "lib/dw/column.aln" dw-zone-merge
      (fx>= (s/dw-str-cmp mx1 mx2) 0))
    (call "lib/dw/column.aln" str-zone-may-match
      (c-lo (s/dw-str-cmp mn k1)))
    (call "lib/dw/column.aln" str-zone-may-match
      (if hm (s/dw-str-cmp mx k1) 1))
    (call "lib/dw/column.aln" str-zone-may-match
      (fx<= (s/dw-str-cmp k1 k2) 0))
    (call "lib/dw/column.aln" str-zone-may-match
      (fx<= (s/dw-str-cmp mn k2) 0))
    (call "lib/dw/exec_scan.aln" build-dict-cmp-lut
      (cm (s/dw-str-cmp (pvec-ref dict i) k)))
    (call "lib/dw/format_core.aln" str-zone-valid-p
      (fx<= (s/dw-str-cmp mn mx) 0))
    (call "lib/dw/format_core.aln" del-entry-cmp
      (c1 (s/dw-str-cmp (dwdelentry-pk-bytes a) (dwdelentry-pk-bytes b))))
    (call "lib/dw/schema.aln" dw-val-cmp
      ((DwValStr y) (dw-str-cmp x y)))
    (call "lib/dw/schema.aln" dw-val-cmp
      ((DwValBytes y) (dw-str-cmp x y)))))

("dw.column"
  (helper "dw.column/zm-flag-has-pos-inf" "dw.column/dw-zone-flt-inf-p")
  (helper "dw.column/zm-flag-has-neg-inf" "dw.column/dw-zone-flt-inf-p")
  (helper "dw.column/find-non-ff-loop" "dw.column/truncate-str-max")
  (root "dw.column/truncate-str-max"
    (call "lib/dw/column.aln" zm-str-loop
      (if (fx= nn 0) (cons nil "") (truncate-str-max mx)))
    (call "lib/dw/column.aln" zm-str-view-nn
      (tmax-pr (truncate-str-max mx)))
    (call "lib/dw/column.aln" dw-zone-build-str
      (tmax-pr (truncate-str-max (cdr mm)))))
  (root "dw.column/truncate-str-min"
    (call "lib/dw/column.aln" zm-str-loop
      (if (fx= nn 0) "" (truncate-str-min mn)))
    (call "lib/dw/column.aln" zm-str-view-nn
      (tmin (truncate-str-min mn)))
    (call "lib/dw/column.aln" dw-zone-build-str
      (tmin (truncate-str-min (car mm)))))
  (root "dw.column/dw-zone-span-below-p"
    (call "lib/dw/aql_exec_mods/aql_exec_agg.aln" dense-int-dom
      (and (fx> nn 0) (fx>= mx mn) (c/dw-zone-span-below-p mn mx max-span)))
    (call "lib/dw/aql_exec_mods/aql_exec_ext.aln" disjoint-st-lp
      ((or (fx< zmx zmn) (not (c/dw-zone-span-below-p zmn zmx 131072))) nil))
    (call "lib/dw/aql_exec_mods/aql_exec_fast.aln" scan-seg-bounds
      (if (or (fx= seen 0) (not (c/dw-zone-span-below-p mn mx 4096))) nil _))
    (call "lib/dw/aql_exec_mods/aql_exec_fast.aln" scan-items-bounds
      (if (or (fx= seen 0) (not (c/dw-zone-span-below-p smin smax 4096))) nil _))
    (call "lib/dw/aql_exec_mods/aql_exec_fast.aln" dw-fast-build-star-ht-items
      (and (fx>= kmax kmin) (c/dw-zone-span-below-p kmin kmax 131072)))
    (call "lib/dw/aql_exec_mods/aql_exec_fused_join.aln" dw-fj-col-direct-range
      (and (fx<= mn mx) (c/dw-zone-span-below-p mn mx 524288)))
    (call "lib/dw/aql_exec_mods/aql_exec_fused_join.aln" dw-fj-mp-col-range
      (and (fx<= mn mx) (c/dw-zone-span-below-p mn mx 524288)))
    (call "lib/dw/aql_exec_mods/aql_exec_par_ext.aln" dw-par-try-glob-unfilt-fast
      (and (fx= nl 0) (fx> nn 0) (fx>= mx mn) (c/dw-zone-span-below-p mn mx 262144))))
  (root "dw.column/dw-zone-flt-inf-p"
    (call "lib/dw/aql_exec_mods/aql_exec_util.aln" meta-agg-one
      ((c/dw-zone-flt-inf-p fl) nil))
    (call "lib/dw/aql_exec_mods/aql_exec_util.aln" meta-agg-one
      ((c/dw-zone-flt-inf-p fl) nil)))
  (through "dw.column/flt-zone-nonnull-p" "dw.column/dw-zone-may-match")
  (through "dw.column/flt-zone-lo-rank" "dw.column/dw-zone-may-match")
  (through "dw.column/flt-zone-hi-rank" "dw.column/dw-zone-may-match")
  (through "dw.column/flt-zone-keep-p" "dw.column/dw-zone-may-match")
  (helper "dw.column/zone-int-lit-p" "dw.column/int-zone-may-match")
  (helper "dw.column/zone-str-same-kind-p" "dw.column/str-zone-may-match")
  (through "dw.column/int-zone-may-match" "dw.column/dw-zone-may-match")
  (through "dw.column/str-zone-may-match" "dw.column/dw-zone-may-match")
  (root "dw.column/int-zone-all-match-p"
    (call "lib/dw/exec_scan.aln" zone-all-match-check
      ((c/IntZone mn mx nn nl _) (c/int-zone-all-match-p mn mx nn nl op m1 m2))))
  (root "dw.column/dw-zone-may-match"
    (call "lib/db/dw_bridge.aln" filter-base-stripes
      (may-hit (dwc/dw-zone-may-match zm (dwc/ZmBetween) (dws/DwValI64 mn) (dws/DwValI64 mx))))
    (call "lib/db/dw_htap_delta.aln" suppress-stripes
      (may-hit (c/dw-zone-may-match zm (c/ZmBetween) (s/DwValI64 mn) (s/DwValI64 mx))))
    (call "lib/dw/aql_exec_mods/aql_exec_vec.aln" outside-key-range-p
      (and (fx>= kc 0) (fx< kc (pvec-len zs)) (not (c/dw-zone-may-match (pvec-ref zs kc) (c/ZmBetween) (s/DwValI64 (vec-ref rng 1)) (s/DwValI64 (vec-ref rng 2))))))
    (call "lib/dw/exec_agg.aln" q1-stripes-loop
      (and (c/dw-zone-may-match zt (c/ZmBetween) (s/DwValI64 (q1cfg-t0 cfg)) (s/DwValI64 (q1cfg-t1 cfg))) _ _))
    (call "lib/dw/exec_agg.aln" q1-stripes-loop
      (and _ (c/dw-zone-may-match (pvec-ref zms (q1cfg-reg-c cfg)) (c/ZmEq) (s/DwValI32 (q1cfg-reg-v cfg)) (s/DwValNull)) _))
    (call "lib/dw/exec_agg.aln" q1-stripes-loop
      (and _ _ (c/dw-zone-may-match za1 (c/ZmGt) (s/DwValF64 (q1cfg-min-amt cfg)) (s/DwValNull))))
    (call "lib/dw/exec_join.aln" q4-surviving-chunks
      (and (c/dw-zone-may-match zt (c/ZmGe) (s/DwValI64 t0) (s/DwValNull)) _))
    (call "lib/dw/exec_join.aln" q4-surviving-chunks
      (and _ (c/dw-zone-may-match zu (c/ZmBetween) (s/DwValI64 lo) (s/DwValI64 hi))))
    (call "lib/dw/exec_join.aln" q4-surv-stripes-lp
      (if (and (c/dw-zone-may-match zt (c/ZmGe) (s/DwValI64 t0) (s/DwValNull)) (c/dw-zone-may-match zu (c/ZmBetween) (s/DwValI64 lo) (s/DwValI64 hi))) _ _))
    (call "lib/dw/exec_par.aln" q1-surviving-stripes
      (and (c/dw-zone-may-match zt (c/ZmBetween) (s/DwValI64 t0) (s/DwValI64 t1)) _ _))
    (call "lib/dw/exec_par.aln" q1-surviving-stripes
      (and _ (c/dw-zone-may-match (pvec-ref zms reg-c) (c/ZmEq) (s/DwValI32 reg-v) (s/DwValNull)) _))
    (call "lib/dw/exec_par.aln" q1-surviving-stripes
      (and _ _ (c/dw-zone-may-match za (c/ZmGt) (s/DwValF64 min-amt) (s/DwValNull))))
    (call "lib/dw/exec_scan.aln" checks-prune-loop
      (if (and ok-idx (not (null l1)) (not (null l2)) (not (c/dw-zone-may-match (pvec-ref zms cidx) (vec-ref ck 1) l1 l2))) t _))
    (call "lib/dw/exec_stream.aln" q1-zone-prune-p
      (and (c/dw-zone-may-match (pvec-ref zones c-ts) (c/ZmBetween) (s/DwValI64 ts-lo) (s/DwValI64 ts-hi)) _ _))
    (call "lib/dw/exec_stream.aln" q1-zone-prune-p
      (and _ (c/dw-zone-may-match (pvec-ref zones c-reg) (c/ZmEq) (s/DwValI32 reg-eq) (s/DwValNull)) _))
    (call "lib/dw/exec_stream.aln" q1-zone-prune-p
      (and _ _ (c/dw-zone-may-match (pvec-ref zones c-amt) (c/ZmGe) (s/DwValF64 min-amt) (s/DwValNull))))
    (call "lib/dw/query_dsl.aln" defquery-udf-filter-agg
      (and (dw.column/dw-zone-may-match __dw_tz (dw.column/ZmBetween) (dw.schema/DwValI64 __dw_tlo) (dw.schema/DwValI64 __dw_thi)) _))
    (call "lib/dw/query_dsl.aln" defquery-udf-filter-agg
      (and _ (dw.column/dw-zone-may-match __dw_rz (dw.column/ZmEq) (dw.schema/DwValI32 __dw_req) (dw.schema/DwValNull)))))
  (root "dw.column/dw-zone-all-in-p"
    (call "lib/dw/exec_agg.aln" q1-stripes-loop
      (q1-stripes-loop stripes (fx+ si 1) ns chs1 0 (pvec-len chs1) (c/dw-zone-all-in-p zt (q1cfg-t0 cfg) (q1cfg-t1 cfg)) za1 cfg cnt sum comp sn sq))
    (call "lib/dw/exec_agg.aln" q9-stripes-loop
      (and (fx< (fx+ (fx* max-r stride) (fx- stride 1)) cap) (>= thresh -288230376151711743) (<= thresh 288230376151711743) (c/dw-zone-all-in-p (pvec-ref zms u-c) -288230376151711743 288230376151711743) (c/dw-zone-all-in-p (pvec-ref zms r-c) 0 max-r) (c/dw-zone-all-in-p (pvec-ref zms c-c) 0 (fx- stride 1))))
    (call "lib/dw/exec_join.aln" q4-surviving-chunks
      (if (c/dw-zone-all-in-p zt t0 (s/DW-I61-MAX)) 1 0))
    (call "lib/dw/exec_join.aln" q4-surviving-chunks
      (if (c/dw-zone-all-in-p zu lo hi) 2 0))
    (call "lib/dw/exec_join.aln" q4-surv-stripes-lp
      (fxor (if (c/dw-zone-all-in-p zt t0 (s/DW-I61-MAX)) 1 0) (if (c/dw-zone-all-in-p zu (fx+ lo 0) (fx+ hi 0)) 2 0)))
    (call "lib/dw/exec_par.aln" q1-surviving-stripes
      (if (c/dw-zone-all-in-p zt t0 t1) 1 0))
    (call "lib/dw/exec_par.aln" q2-tagged-stripes
      (if (c/dw-zone-all-in-p (pvec-ref (c/dwstripe-zones st) key-c) 0 (fx- cap 1)) 1 0))
    (call "lib/dw/exec_stream.aln" q1-stripes-strided-mmap
      (ts-full (c/dw-zone-all-in-p (pvec-ref zs c-ts) ts-lo ts-hi)))
    (call "lib/dw/exec_stream.aln" q1-stripe-uring
      (ts-full (c/dw-zone-all-in-p (pvec-ref zs c-ts) ts-lo ts-hi)))
    (call "lib/dw/query_dsl.aln" dw-zone-all-in-range
      (def _ ((zm c/DwZoneMap) (lo i64) (hi i64)) -> _ (c/dw-zone-all-in-p zm lo hi)))))

("xa_air"
  (root "xa-air-cap-allowed-p"
    (call "src/acr/xa_acr_pass.aln" xa-acr-p-fn-declares-cap-p
      (and (numberp c) (fx> b 0) (xa-air-cap-allowed-p b c)))
    (call "src/acr/xa_acr_pass.aln" xa-acr-src-stub-bad
      ((not (let ((req (xa-acr-p-hook-cap-mask (nth 1 hk))) (held (xa-acr-p-hook-cap-mask (if (pairp ce) (car ce) nil))))
             (and (fx> req 0) (xa-air-cap-allowed-p req held))))
       (xa-acr-p-hook-cap-refusal nm (nth 1 hk))))
    (call "src/air/opt/xa_air_opt_airh.aln" xa-air-opt-h-inline-insts
      (and (xa-air-cap-allowed-p callee-caps caller-caps) _ _ (xa-air-opt-h-inline-args-match-p cargs cparams cur-vt) _ (xa-air-opt-h-inline-fbip-args-ok-p cargs callee) _ _))
    (call "src/air/opt/xa_air_opt_airh.aln" xa-air-opt-h-tc-devirt-ok-p
      (and (or (fx= cc 0) (fx= cc 512)) (xa-air-cap-allowed-p cc caller-caps)))
    (call "src/air/opt/xa_air_opt_ipa.aln" xa-air-ipa-pick-hof-arg
      (if (xa-air-cap-allowed-p lcaps hcaps) _ nil))
    (call "src/air/opt/xa_air_opt_ipa.aln" xa-air-ipa-hof-rw-call
      (or (null hof) _ (not (xa-air-cap-allowed-p (let ((c (xa-air-fn-caps hof))) (if (numberp c) c 0)) caller-caps)) _ _))
    (call "src/air/opt/xa_air_opt_ipa.aln" xa-air-ipa-hof-rw-tail
      (or (null hof) _ (not (xa-air-cap-allowed-p (let ((c (xa-air-fn-caps hof))) (if (numberp c) c 0)) caller-caps)) _ _))
    (call "src/air/opt/xa_air_opt_ipa_ret.aln" xa-air-ipa-site-spec
      (and (not (null hfn)) (xa-air-ipa-call-ok-p ins vt) (xa-air-cap-allowed-p (let ((c (xa-air-fn-caps hfn))) (if (numberp c) c 0)) ccaps) _ _))
    (call "src/air/opt/xa_air_opt_loop_vec.aln" xa-air-opt-lv-try-loop
      (and closed-trap (xa-air-cap-allowed-p (xa-air-cap-bit "ffi") (xa-air-fn-caps fn)) (xa-air-opt-licm-tag-p (xa-air-blk-attrs hblk) "lv-bce-fh")))
    (call "src/air/xa_air_pgo.aln" xa-pgo-airh-scan
      (and (xa-air-cap-allowed-p cal-caps ccaps) (xa-air-opt-h-inline-args-match-p cargs cparams vt) _ (xa-air-opt-h-inline-callee-tc-safe-p cblocks 0 cnb cname)))
    (call "src/air/xa_air_verify.aln" xa-air-v-check-req-cap-list
      (or (fx= r 0) (xa-air-cap-allowed-p r allowed)))
    (call "src/air/xa_air_verify.aln" xa-air-v-check-req-cap-list
      ((xa-air-cap-allowed-p (str r) allowed) _))
    (call "src/air/xa_air_verify.aln" xa-air-v-check-cap-allowed
      (or (fx= req 0) (xa-air-cap-allowed-p req allowed)))
    (call "src/air/xa_air_verify.aln" xa-air-v-check-cap-allowed
      (or (fx= rmask 0) (xa-air-cap-allowed-p rmask allowed)))
    (call "src/air/xa_air_verify.aln" xa-air-v-check-cap-allowed
      ((xa-air-cap-allowed-p rmask allowed) errs))
    (call "src/air/xa_air_verify.aln" xa-air-v-check-cap-allowed
      ((xa-air-cap-allowed-p (str req) allowed) errs))
    (call "src/be/xa_be_leaf_frame.aln" xa-be-leaf-mem-ok-p
      (and (xa-be-leaf-fn-has-op-p lfn '("l.i64.to.ptr")) (xa-air-cap-allowed-p (xa-air-cap-bit "ffi") (xa-air-fn-caps lfn)) (xa-be-leaf-addr-tag-p tags)))
    (call "src/be/xa_be_leaf_rw.aln" xa-be-leaf-rw-r17
      (cap-ok (xa-air-cap-allowed-p (xa-air-cap-bit "ffi") (let ((c (get ref "caps"))) (if (null c) 0 c)))))
    (call "src/be/xa_be_leaf_unify.aln" xa-be-leaf-ub-round
      (xa-be-leaf-ub-r5a17-cands (nth 0 s1a) (get (nth 0 s1a) "order") nil (xa-air-cap-allowed-p (xa-air-cap-bit "ffi") (let ((c (get (nth 0 s1a) "caps"))) (if (null c) 0 c))) nil nil))
    (call "src/be/xa_be_leaf_unify.aln" xa-be-leaf-ub-final-ok-p
      (or _ (xa-air-cap-allowed-p (xa-air-cap-bit "ffi") (let ((c (get ref1 "caps"))) (if (null c) 0 c)))))
    (call "src/comp/macro/xa_comp_modscope.aln" xa-air-cwclo-match-call
      (and (not (null lfn)) _ (pairp dsts) (null (cdr dsts)) (equal (str (xa-air-v-param-type (car dsts))) "val") (xa-air-ipa-call-ok-p ins vt) (xa-air-sroa-clo-attrs-ok (xa-air-inst-attrs ins)) (xa-air-ipa-ops-all-val-p cargs vt) (xa-air-cap-allowed-p lcaps caller-caps)))
    (call "src/comp/macro/xa_comp_modscope.aln" xa-air-cwclo-match-tail
      (and (not (null lfn)) _ (xa-air-ipa-ops-all-val-p cargs vt) (xa-air-cap-allowed-p lcaps caller-caps)))
    (call "src/obj/xa_obj_wasm.aln" xa-be-wasm-fns-have-ffi-p
      ((xa-air-cap-allowed-p 512 (xa-air-fn-caps (car fns))) t)))
  (root "xa-air-v-cap-minus"
    (call "src/air/xa_air_verify.aln" xa-air-v-eff-add
      (am (xa-air-v-cap-minus (xa-air-v-attrs-req-mask attrs 0) (xa-air-v-clo-decl-mask opstr args fn-map))))))

("db.pager_mmap"
  (root "db.pager_mmap/hdr-ok-p"
    (call "lib/db/pager_mmap.aln" mread-hdr
      (if (and (fixnump w0r) (fixnump nr) (fixnump w4r) (hdr-ok-p w0r nr w4r)) _ _)))
  (root "db.pager_mmap/chunk-ok-p"
    (call "lib/db/pager_mmap.aln" pages-ok-p
      (and (fx= (len s) (fx* k 4096)) (chunk-ok-p s pid 0 k) (pages-ok-p fd (fx+ pid k) m)))))

("mvc.admin_core"
  (root "mvc.admin_core/admin-errs->changeset"
    (call "lib/mvc/shell_mods/admin.aln" invalid-resp
      (chg/cs-errors->json (ac/admin-errs->changeset es)))))

("dw.query_dsl"
  (root "dw.query_dsl/dw-zone-all-in-range"
    (call "lib/dw/query_dsl.aln" qdg-find-next
      (nr (dw-zone-all-in-range (pvec-ref (c/dwstripe-zones st) key-col) 0 (fx- cap 1))))
    (call "lib/dw/query_dsl.aln" qdg-fast-driver
      (nrng (dw-zone-all-in-range (pvec-ref (c/dwstripe-zones st) key-col) 0 (fx- cap 1))))
    (call "lib/dw/query_dsl.aln" defquery-udf-filter-agg
      (__dw_tsf (dw.query_dsl/dw-zone-all-in-range __dw_tz __dw_tlo __dw_thi)))))

("dw.exec_stream"
  (root "dw.exec_stream/q1-zone-prune-p"
    (call "lib/dw/exec_stream.aln" q1-stripes-strided-mmap
      ((q1-zone-prune-p zs c-ts c-reg c-amt ts-lo ts-hi reg-eq min-amt) _))
    (call "lib/dw/exec_stream.aln" q1-stripe-uring
      ((q1-zone-prune-p zs c-ts c-reg c-amt ts-lo ts-hi reg-eq min-amt) (res/Ok (vec 0 0.0 0 0 1))))))

("dw.aql_exec_vec"
  (root "dw.aql_exec_vec/outside-key-range-p"
    (call "lib/dw/aql_exec_mods/aql_exec_vec.aln" collect-work-lp
      (if (or (outside-key-range-p st rng) (es/dw-stripe-pruned-p sc st pred)) _ _))))
