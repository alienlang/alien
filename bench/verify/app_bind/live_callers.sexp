;; Live callers of every extracted root, checked by bench/verify/app_bind/live_callers.aln, which explains the rows.
;; `_` stands for any one form. A row that no longer matches means that production makes the decision another way: route
;; the caller back through the proved function, or prove what it does now.

("AcrRaftExtracted"
  (root "acr_raft_wire/majority-p"
    (call "lib/acr_raft.aln" find-quorum-bsearch
      (if (rw/majority-p (rw/count-replicated-voters vs mid id last mi 0) nv) _ _))
    (call "lib/acr_raft.aln" find-figure8-commit-voters
      (if (rw/majority-p (rw/count-replicated-voters vs idx id last mi 0) nv) _ _))
    (call "lib/acr_raft.aln" maybe-win
      (if (and (eq (raftnodestate-role st) 'candidate) (rw/majority-p (rw/count-votes-voters vs (raftnodert-votes rt) 0) (len vs))) _ _))
    (call "lib/acr_raft.aln" note-ack (if (rw/majority-p cnt (len vs)) _ _))
    (call "lib/acr_raft.aln" answer-reads
      (ready (and (raft-read-ready st) (rw/majority-p (rw/count-acked-voters vs (raftnodestate-id st) (raftnodert-acked rt) (raftpendread-round pr) 0) (raftnodert-n rt)))))
    (call "lib/acr_raft.aln" router-best-leader-voters
      (if (and (router-alive-p rs id) (eq (get-or (raftrouterst-roles rs) id 'follower) 'leader) (rw/majority-p (live-in-group-voters rs (raftrouterst-voters rs) (rw/node-group (raftrouterst-groups rs) id) 0) (len (raftrouterst-voters rs))) (fx> term best-term)) _ _))
    (call "lib/acr_raft.aln" raft-majority (def _ ((votes i64) (total i64)) -> _ (rw/majority-p votes total))))
  (root "acr_raft_wire/log-up-to-date-p"
    (call "lib/acr_raft.aln" raft-log-up-to-date
      (def _ ((candidate-term i64) (candidate-index i64) (voter-term i64) (voter-index i64)) -> _ (rw/log-up-to-date-p candidate-term candidate-index voter-term voter-index))))
  (root "acr_raft_wire/vote-code"
    (call "lib/acr_raft.aln" raft-request-vote
      (code (rw/vote-code (raftnodestate-term st) (not (null vf)) (if (null vf) 0 vf) (raftnodestate-last-term st) (raftnodestate-last-index st) candidate term last-term last-index))))
  (root "acr_raft_wire/leader-commit"
    (call "lib/acr_raft.aln" find-figure8-commit-voters
      (let* _ (rw/leader-commit cur-commit q (raft-term-at st q) cur-term)))
    (call "lib/acr_raft.aln" append-reply-voters
      (if _ (rw/leader-commit cur-c capped (raft-term-at st capped) cur-t) _)))
  (root "acr_raft_wire/follower-commit"
    (call "lib/acr_raft.aln" st-follower-append-commit
      (new-c (rw/follower-commit (raftnodestate-commit-index st) lc idx)))
    (call "lib/acr_raft.aln" raft-append-entries
      (new-commit (rw/follower-commit old-commit leader-commit last-new))))
  (root "acr_raft_wire/merge-code"
    (call "lib/acr_raft.aln" merge-contiguous
      (case (rw/merge-code i et expected-index rpc-term prev-term (raftnodestate-snapshot-index st) last (raftnodestate-commit-index st) (if (fx> i last) -1 (raft-term-at st i))) _ _ _ _ _))
    (call "lib/acr_raft.aln" raft-append-entries
      ((and (not (null entries)) (null (cdr entries)) (fx= prev-index (raftnodestate-last-index st1)) (fx= (rw/merge-code (raftlogentry-index (car entries)) (raftlogentry-term (car entries)) (fx+ prev-index 1) term prev-term (raftnodestate-snapshot-index st1) prev-index (raftnodestate-commit-index st1) -1) 3)) _)))
  (root "acr_raft_wire/config-ok-p"
    (call "lib/acr_raft.aln" handle-config-write
      ((not (rw/config-ok-p (raftnodert-config-index rt) (raftnodestate-commit-index st) (raftnodestate-last-index st) nid (eq tag 'cfg-add) (rs/voters-has vs nid) (len vs))) _ _)))
  (root "acr_raft_wire/pack-append"
    (call "lib/acr_raft.aln" send-append-reply
      (packed (rw/pack-append (raftnodestate-id st) to term ok idx round))))
  (root "acr_raft_wire/packed-from"
    (call "lib/acr_raft.aln" node-loop (on-append-reply _ (rw/packed-from a) _ _ _ _))
    (call "lib/acr_raft.aln" router-loop (from (rw/packed-from a))))
  (root "acr_raft_wire/packed-to"
    (call "lib/acr_raft.aln" node-loop
      (if (and (fixnump a) (fixnump b) (fx= (rw/packed-to a) (raftnodestate-id old))) _ _))
    (call "lib/acr_raft.aln" router-loop (to (rw/packed-to a))))
  (root "acr_raft_wire/packed-term"
    (call "lib/acr_raft.aln" node-loop (on-append-reply _ _ (rw/packed-term a) _ _ _)))
  (root "acr_raft_wire/packed-ok"
    (call "lib/acr_raft.aln" node-loop (on-append-reply _ _ _ (rw/packed-ok a) _ _)))
  (root "acr_raft_wire/packed-match"
    (call "lib/acr_raft.aln" node-loop (on-append-reply _ _ _ _ (rw/packed-match b) _)))
  (root "acr_raft_wire/packed-round"
    (call "lib/acr_raft.aln" node-loop (on-append-reply _ _ _ _ _ (rw/packed-round b))))
  (root "acr_raft_wire/pack-put-base-ok-p"
    (call "lib/acr_raft.aln" broadcast-put-fast (ok (rw/pack-put-base-ok-p id term prev prev-term lc rnd)))
    (call "lib/acr_raft_wire.aln" pack-put-append
      (if (pack-put-base-ok-p from term prev prev-term leader-commit round) _ -1)))
  (root "acr_raft_wire/pack-put-a"
    (call "lib/acr_raft.aln" broadcast-put-fast (broadcast-put-loop _ _ _ _ _ (if ok (rw/pack-put-a id term) -1) _ _ _ _ _ _ _))
    (call "lib/acr_raft_wire.aln" pack-put-append (pack-put-to (pack-put-a from term) to)))
  (root "acr_raft_wire/pack-put-to"
    (call "lib/acr_raft.aln" broadcast-put-loop
      (let ((a (rw/pack-put-to a-base peer))) (if (fx>= a 0) (send (raftnodert-router rt) (rw/make-fastputappend a b c key val)) _)))
    (call "lib/acr_raft_wire.aln" pack-put-append (if _ (pack-put-to (pack-put-a from term) to) -1)))
  (root "acr_raft_wire/pack-put-b"
    (call "lib/acr_raft.aln" broadcast-put-fast (broadcast-put-loop _ _ _ _ _ _ (if ok (rw/pack-put-b prev rnd) 0) _ _ _ _ _ _))
    (call "lib/acr_raft_wire.aln" pack-put-append (make-fastputappend a (pack-put-b prev round) _ key val)))
  (root "acr_raft_wire/pack-put-c"
    (call "lib/acr_raft.aln" broadcast-put-fast (broadcast-put-loop _ _ _ _ _ _ _ (if ok (rw/pack-put-c lc prev-term) 0) _ _ _ _ _))
    (call "lib/acr_raft_wire.aln" pack-put-append (make-fastputappend a _ (pack-put-c leader-commit prev-term) key val)))
  (root "acr_raft_wire/fpa-from"
    (call "lib/acr_raft.aln" node-handle-put-append (from (rw/fpa-from a)))
    (call "lib/acr_raft.aln" router-loop (from (rw/fpa-from a))))
  (root "acr_raft_wire/fpa-to"
    (call "lib/acr_raft.aln" node-loop (if (fx= (rw/fpa-to a) (raftnodestate-id old)) _ _))
    (call "lib/acr_raft.aln" router-loop (to (rw/fpa-to a))))
  (root "acr_raft_wire/fpa-term"
    (call "lib/acr_raft.aln" node-handle-put-append (term (rw/fpa-term a))))
  (root "acr_raft_wire/fpa-prev"
    (call "lib/acr_raft.aln" node-handle-put-append (prev (rw/fpa-prev b))))
  (root "acr_raft_wire/fpa-round"
    (call "lib/acr_raft.aln" node-handle-put-append (round (rw/fpa-round b))))
  (root "acr_raft_wire/fpa-commit"
    (call "lib/acr_raft.aln" node-handle-put-append (lc (rw/fpa-commit c))))
  (root "acr_raft_wire/fpa-prev-term"
    (call "lib/acr_raft.aln" node-handle-put-append (prev-term (rw/fpa-prev-term c))))
  (root "acr_raft_store/voters-has"
    (call "lib/acr_raft.aln" append-reply-voters
      (if (and (fx= (len vs) 3) (not (fx= peer id)) (rs/voters-has vs id) (rs/voters-has vs peer)) _ _))
    (call "lib/acr_raft.aln" handle-config-write (rw/config-ok-p _ _ _ _ _ (rs/voters-has vs nid) _))
    (call "lib/acr_raft.aln" node-progress
      (if (and (fx= (raftnodert-n rt) 1) (rs/voters-has vs (raftnodestate-id st0))) _ _))
    (call "lib/acr_raft.aln" node-progress
      (self-removed (and (fx> (raftnodert-config-index rt1) 0) (eq (raftnodestate-role st1) 'leader) (not (rs/voters-has (raftnodert-voters rt1) (raftnodestate-id st1))) (fx>= (raftnodestate-commit-index st1) (raftnodert-config-index rt1)))))
    (call "lib/acr_raft.aln" node-tick (if (and (fx= (len vs) 1) (rs/voters-has vs (raftnodestate-id st))) _ _))
    (call "lib/acr_raft.aln" node-tick
      ((and (not (rs/voters-has vs (raftnodestate-id st))) (fx<= (raftnodert-config-index rt) (raftnodestate-commit-index st))) _)))
  (root "acr_raft_store/voters-add"
    (call "lib/acr_raft_wire.aln" apply-cfg-cmd ((eq tag 'cfg-add) (rs/voters-add vs nid))))
  (root "acr_raft_store/voters-rem"
    (call "lib/acr_raft_wire.aln" apply-cfg-cmd ((eq tag 'cfg-rem) (rs/voters-rem vs nid))))
  (via "apply-cfg-cmd" "lib/acr_raft.aln" handle-config-write (vs1 (rw/apply-cfg-cmd vs cmd)))
  (copy "lib/acr_raft.aln" node-handle-put-append
    (if (and _ _ (fx= term _) (fx= prev (raftnodestate-last-index st)) (fx= prev-term (raftnodestate-last-term st)) (fx>= prev (raftnodestate-snapshot-index st)) (fx< idx 1152921504606846974)) _ _))
  (copy "lib/acr_raft.aln" append-reply-voters (if (and (fx= (len vs) 3) _ _ _) _ _))
  (copy "lib/acr_raft.aln" find-figure8-commit-voters (if (or (fx<= idx cur-commit) (not (fx= (raft-term-at st idx) cur-term))) cur-commit _))
  (copy "lib/acr_raft.aln" start-election (raftnodestate-with-voted-for _ id)))

("AcrH2FlowExtracted"
  (root "acr_h2_hpack/credit-over-p"
    (call "lib/acr_h2.aln" writer-window-update (if (hp/credit-over-p (h2wstate-conn-win ws) inc) _ _))
    (call "lib/acr_h2.aln" writer-window-update (if (hp/credit-over-p (get swins sid) inc) _ _))
    (call "lib/acr_h2_conn.aln" stream-wins-overflow-p
      ((and (has swins (car ks)) (credit-over-p (get swins (car ks)) 0)) _)))
  (root "acr_h2_hpack/send-quota"
    (call "lib/acr_h2.aln" drain-pending-pass
      (avail (hp/send-quota cwin swin (h2wstate-max-frame ws) rem (outbuf-data-limit (h2wstate-out ws) (writer-cap ws) rem)))))
  (root "acr_h2_hpack/body-fits-p"
    (call "lib/acr_h2.aln" writer-emit-block
      (if (and (null (h2wstate-pending ws1)) (hp/body-fits-p blen cwin swin (h2wstate-max-frame ws1))) _ _)))
  (root "acr_h2_hpack/batch-room"
    (call "lib/acr_h2_conn.aln" outbuf-data-limit (def _ ((ob H2OutBuf) (cap i64) (rem i64)) -> _ (batch-room (h2outbuf-bytes ob) cap rem))))
  (root "acr_h2_hpack/recv-over-p"
    (call "lib/acr_h2.aln" srv-on-data (if (hp/recv-over-p flen conn-win) _ _))
    (call "lib/acr_h2.aln" srv-on-data ((hp/recv-over-p flen (h2srvstream-recv-win st)) _))
    (call "lib/acr_h2.aln" cli-on-data (if (hp/recv-over-p flen conn-win) _ _))
    (call "lib/acr_h2.aln" cli-on-data ((hp/recv-over-p flen (h2clistream-recv-win st)) _)))
  (root "acr_h2_hpack/recv-credit"
    (call "lib/acr_h2.aln" srv-on-data (ccons1 (hp/recv-credit (h2srvstate-conn-consumed ss) flen)))
    (call "lib/acr_h2.aln" srv-on-data (scons1 (hp/recv-credit (h2srvstream-recv-consumed st) flen)))
    (call "lib/acr_h2.aln" cli-on-data (ccons1 (hp/recv-credit (h2clistate-conn-consumed cs) flen)))
    (call "lib/acr_h2.aln" cli-on-data (scons1 (hp/recv-credit (h2clistream-recv-consumed st) flen))))
  (root "acr_h2_hpack/recv-refill-p"
    (call "lib/acr_h2.aln" srv-on-data (upd-c (hp/recv-refill-p ccons1)))
    (call "lib/acr_h2.aln" srv-on-data (upd-s (hp/recv-refill-p scons1)))
    (call "lib/acr_h2.aln" cli-on-data (upd-c (hp/recv-refill-p ccons1)))
    (call "lib/acr_h2.aln" cli-on-data (upd-s (and (not es) (hp/recv-refill-p scons1)))))
  (root "acr_h2_hpack/recv-win-next"
    (call "lib/acr_h2.aln" srv-on-data (h2srvstate-with-conn-win _ (hp/recv-win-next conn-win flen ccons1 upd-c)))
    (call "lib/acr_h2.aln" srv-on-data
      (make-h2srvstream _ _ _ _ _ _ _ _ (hp/recv-win-next (h2srvstream-recv-win st) flen scons1 upd-s) _))
    (call "lib/acr_h2.aln" cli-on-data (h2clistate-with-conn-win _ (hp/recv-win-next conn-win flen ccons1 upd-c)))
    (call "lib/acr_h2.aln" cli-on-data
      (make-h2clistream _ _ _ _ _ _ _ (hp/recv-win-next (h2clistream-recv-win st) flen scons1 upd-s) _ _ _)))
  (root "acr_h2_hpack/recv-owed-next"
    (call "lib/acr_h2.aln" srv-on-data (h2srvstate-with-conn-consumed _ (hp/recv-owed-next ccons1 upd-c)))
    (call "lib/acr_h2.aln" srv-on-data (make-h2srvstream _ _ _ _ _ _ _ _ _ (hp/recv-owed-next scons1 upd-s)))
    (call "lib/acr_h2.aln" cli-on-data (h2clistate-with-conn-consumed _ (hp/recv-owed-next ccons1 upd-c)))
    (call "lib/acr_h2.aln" cli-on-data (make-h2clistream _ _ _ _ _ _ _ _ (hp/recv-owed-next scons1 upd-s) _ _)))
  (root "acr_h2_hpack/hpack-entry-size"
    (call "lib/acr_h2_hpack.aln" hpack-evict (esz (hpack-entry-size on ov)))
    (call "lib/acr_h2_hpack.aln" hpack-insert (esz (hpack-entry-size name val)))
    (call "lib/acr_h2_hpack.aln" hpack-decode-loop (fx+ _ (hpack-entry-size (car entry) (cdr entry))))
    (call "lib/acr_h2_hpack.aln" hpack-decode-loop (fx+ _ (hpack-entry-size name val))))
  (via "outbuf-data-limit" "lib/acr_h2.aln" drain-pending-pass (hp/send-quota _ _ _ _ (outbuf-data-limit (h2wstate-out ws) (writer-cap ws) rem)))
  (via "stream-wins-overflow-p" "lib/acr_h2.aln" writer-peer-settings
    (and (fx> peak-iw iw) (fx> peak-iw old-iw) (stream-wins-overflow-p (adjust-stream-wins sw0 ks (fx- peak-iw old-iw)) ks)))
  (via "stream-wins-overflow-p" "lib/acr_h2.aln" writer-peer-settings (if (or peak-ovf (stream-wins-overflow-p sw1 ks)) _ _))
  (copy "lib/acr_grpc.aln" gs-send-one (avail (gc/imin (gc/imin (gsconn-conn-send-win st) (gsstream-send-win s)) _)))
  (copy "lib/acr_grpc.aln" gs-on-window-update (if (fx> nw 2147483647) (gs-fatal _ _ _) _))
  (copy "lib/acr_grpc.aln" gs-on-window-update (if (fx> nw 2147483647) (gs-reset-checked _ _ _) _))
  (copy "lib/acr_grpc_stream.aln" gc-send-one (avail (gc/imin _ (gc/imin (gc/imin (gcconn-peer-max-frame st) 16384) rem)))))

("AcrQuicRulesExtracted"
  (helper "imin" "pn-decode")
  (helper "imax" "mul-ratio" "loss-cwnd" "bif-release" "amp-ok-p" "loss-delay-ns" "pto-ns" "pn-encode-len" "pn-decode" "window-end")
  (root "fx-sat-add"
    (call "lib/acr_quic.aln" add-tx (qconn-with-tx-bytes _ (fx-sat-add (imax 0 (qconn-tx-bytes c)) (imax 0 n))))
    (call "lib/acr_quic_cc.aln" path-add-rx (qpath-with-rx _ (w/fx-sat-add (w/imax 0 (qpath-rx p)) (w/imax 0 n))))
    (call "lib/acr_quic_cc.aln" path-add-tx (qpath-with-tx _ (w/fx-sat-add (w/imax 0 (qpath-tx p)) (w/imax 0 n))))
    (call "lib/acr_quic_cc.aln" cubic-on-ack
      (w/qcong-with-cwnd _ (w/fx-sat-add (w/imax 0 (w/qcong-cwnd cc)) grow)))
    (call "lib/acr_quic_wire.aln" flow-consume-credit (read (fx-sat-add (imax 0 (qstream-rx-read st)) dn)))
    (call "lib/acr_quic_wire.aln" flow-consume-credit (tot (fx-sat-add (imax 0 (qflow-rx-read fl)) dn)))
    (call "lib/acr_quic_wire.aln" stream-totals-map (stream-totals-map m _ (fx-sat-add b (ck-bytes ch)) _ _))
    (call "lib/acr_quic_wire.aln" stream-totals-map (stream-totals-map m _ _ (fx-sat-add n (ck-count ch)) _))
    (call "lib/acr_quic_wire.aln" stream-totals-map (stream-totals-map m _ _ _ (fx-sat-add off (qstream-rx-off st))))
    (call "lib/acr_quic_wire.aln" pn-window-add (imax floor (fx-sat-add (car (car gone)) 1)))
    (call "lib/acr_quic_wire.aln" deadline-after
      (def _ ((now i64) (tmo i64)) -> _ (fx-sat-add now (fx-sat-mul-pos (imax 0 tmo) 1000000))))
    (call "lib/acr_quic_wire.aln" loss-deadline-loop (dl (fx-sat-add (qsent-time (car ps)) (imax 0 delay))))
    (call "lib/acr_quic_wire.aln" cc-on-ack (qcong-with-cwnd bif (fx-sat-add cw sz)))
    (call "lib/acr_quic_wire.aln" cc-on-ack (qcong-with-cwnd bif (fx-sat-add cw (imax 1 inc))))
    (call "lib/acr_quic_tx.aln" ku-next-deadline (if _ -1 (w/fx-sat-add born (w/imax 0 hs-tmo))))
    (call "lib/acr_quic_tx.aln" ku-next-deadline (w/dl-min (w/fx-sat-add last-rx (idle-timeout-ns idle-ms)) _))
    (call "lib/acr_quic_tx.aln" pto-deadline-val
      (if _ -1 (w/fx-sat-add ls (w/fx-sat-mul-pos (w/pto-period cc i) (fxshl 1 (w/imin 10 (w/imax 0 (w/qcong-pto-count cc))))))))
    (call "lib/acr_quic_cc.aln" cubic-ca-ack (cubic-w-cubic _ _ (w/fx-sat-add t-ms rtt-ms)))
    (call "lib/acr_quic_cc.aln" cubic-ca-ack
      (west (w/fx-sat-add (if live (w/imax 0 (w/qcong-w-est cc)) cw) (w/imax 1 (cubic-west-inc ap cw-safe)))))
    (call "lib/acr_quic_cc.aln" cubic-ca-ack (cap15 (w/fx-sat-add cw (fx/ cw 2))))
    (call "lib/acr_quic_cc.aln" cubic-ca-ack (w/make-qcong (w/fx-sat-add cw inc) _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _))
    (call "lib/acr_quic_cc.aln" cubic-scale-div
      ((fx>= acked cw-safe) (w/fx-sat-add (w/fx-sat-mul-pos (fx/ acked cw-safe) diff) (fx/ (w/fx-sat-mul-pos (fxmod acked cw-safe) (fxshr diff 30)) (w/imax 1 (fxshr cw-safe 30))))))
    (call "lib/acr_quic_cc.aln" cubic-rtt-update (fx>= cm (w/fx-sat-add mr thresh)))
    (call "lib/acr_quic_cc.aln" cubic-w-cubic (w/imax 2400 (w/fx-sat-add w-max delta)))
    (call "lib/acr_quic_cc.aln" path-next-token (n (w/fx-sat-add (w/imax 0 (qpath-seq p)) 1)))
    (call "lib/acr_quic.aln" quic-accept-stream (call-int c _ tag (fx-sat-add (imax 0 tmo) 5000)))
    (call "lib/acr_quic.aln" quic-stream-recv (quic-await p tag (fx-sat-add (imax 0 tmo) 5000) _ _ nil))
    (call "lib/acr_quic.aln" quic-stream-rpc (quic-await p rtag (fx-sat-add (imax 0 tmo) 5000) _ _ nil))
    (call "lib/acr_quic.aln" quic-connect-cipher (quic-await pid tag (fx-sat-add (imax 0 tmo) 5000) _ ok nil))
    (call "lib/acr_quic.aln" quic-accept (quic-await p tag (fx-sat-add (imax 0 tmo) 5000) _ _ nil))
    (call "lib/acr_quic.aln" commit-1rtt-ku
      (exp (fx-sat-add now (fx-sat-mul-pos 3 (imax 0 (qtx/pto-deadline-val 0 t (qconn-cc c) 2)))))))
  (root "fx-sat-sub"
    (call "lib/acr_quic_wire.aln" flow-consume-credit (fx< (fx-sat-sub (qstream-rx-max st) read) _))
    (call "lib/acr_quic_wire.aln" flow-consume-credit (fx< (fx-sat-sub (qflow-rx-max-data fl) tot) _))
    (call "lib/acr_quic_wire.aln" cc-on-ack (imax 0 (fx-sat-sub (qcong-bif cc) sz)))
    (call "lib/acr_quic_cc.aln" cubic-burst-cap (w/imax 0 (w/fx-sat-sub (w/qcong-cwnd cc) (w/qcong-bif cc))))
    (call "lib/acr_quic_cc.aln" cubic-ca-ack (fx/ (w/fx-sat-sub now epoch) 1000000))
    (call "lib/acr_quic_cc.aln" cubic-w-cubic (raw (w/fx-sat-sub t-ms k-ms))))
  (root "fx-sat-mul-pos"
    (call "lib/acr_quic_wire.aln" deadline-after (fx-sat-add now (fx-sat-mul-pos (imax 0 tmo) 1000000)))
    (call "lib/acr_quic_wire.aln" cc-on-ack (if _ _ (fx-sat-mul-pos 1200 (fx/ sz cw))))
    (call "lib/acr_quic_tx.aln" pto-deadline-val
      (w/fx-sat-add ls (w/fx-sat-mul-pos (w/pto-period cc i) (fxshl 1 (w/imin 10 (w/imax 0 (w/qcong-pto-count cc)))))))
    (call "lib/acr_quic_cc.aln" cubic-ca-ack (if _ _ (w/fx-sat-mul-pos 12 (fx/ ap cw-safe))))
    (call "lib/acr_quic_cc.aln" cubic-scale-div (w/fx-sat-add (w/fx-sat-mul-pos (fx/ acked cw-safe) diff) _))
    (call "lib/acr_quic_cc.aln" cubic-scale-div (fx/ (w/fx-sat-mul-pos (fxmod acked cw-safe) (fxshr diff 30)) _))
    (call "lib/acr_quic_cc.aln" cubic-scale-div (fx/ (w/fx-sat-mul-pos (fxshr diff 30) acked) _))
    (call "lib/acr_quic_cc.aln" cubic-west-inc (fx/ (w/fx-sat-mul-pos (fx/ acked 17) 10800) cw-safe))
    (call "lib/acr_quic.aln" commit-1rtt-ku
      (fx-sat-add now (fx-sat-mul-pos 3 (imax 0 (qtx/pto-deadline-val 0 t (qconn-cc c) 2))))))
  (helper "vlq-ceiling" "pn-decode" "window-end")
  (root "mul-ratio"
    (call "lib/acr_quic_cc.aln" cubic-on-loss (if _ (w/mul-ratio cw 17 20) _))
    (call "lib/acr_quic_wire.aln" loss-cwnd (imax _ (mul-ratio cwnd 7 10))))
  (root "loss-cwnd"
    (call "lib/acr_quic_cc.aln" cubic-on-loss (ncw (w/loss-cwnd cw))))
  (root "in-recovery-p"
    (call "lib/acr_quic_cc.aln" cubic-on-ack ((w/in-recovery-p (w/qsent-time p) (w/qcong-recovery cc)) _))
    (call "lib/acr_quic_cc.aln" cubic-on-loss (if (w/in-recovery-p sent-time (w/qcong-recovery cc)) _ _)))
  (root "bif-release"
    (call "lib/acr_quic.aln" discard-space (qcong-with-bif _ (bif-release (qcong-bif cc) freed)))
    (call "lib/acr_quic.aln" declare-lost (qcong-with-bif _ (bif-release (qcong-bif cc) (qsent-size p))))
    (call "lib/acr_quic.aln" probe-space (qcong-with-bif _ (bif-release (qcong-bif cc) (qsent-size p))))
    (call "lib/acr_quic_cc.aln" cubic-on-ack (bif (w/bif-release (w/qcong-bif cc) sz))))
  (root "can-send-p"
    (call "lib/acr_quic.aln" next-packet (can (can-send-p (qcong-probes cc) (qcong-bif cc) (qcong-cwnd cc)))))
  (root "amp-ok-p"
    (call "lib/acr_quic.aln" amp-ok
      (def- _ ((c QConn) (n i64)) -> _ (or (qconn-validated c) (amp-ok-p (qconn-rx-bytes c) (qconn-tx-bytes c) n))))
    (call "lib/acr_quic_cc.aln" path-amp-ok (def _ ((p QPath) (n i64)) -> _ (w/amp-ok-p (qpath-rx p) (qpath-tx p) n))))
  (root "pkt-lost-p"
    (call "lib/acr_quic_wire.aln" lost-packets (if (pkt-lost-p la (qsent-pn p) (qsent-time p) cutoff) _ _)))
  (root "loss-delay-ns"
    (call "lib/acr_quic_wire.aln" loss-delay (def _ ((cc QCong)) -> _ (loss-delay-ns (qcong-srtt cc) (qcong-latest cc)))))
  (root "pto-ns"
    (call "lib/acr_quic_wire.aln" pto-period (def _ ((cc QCong) (i i64)) -> _ (pto-ns (qcong-srtt cc) (qcong-rttvar cc) i))))
  (root "srtt-next"
    (call "lib/acr_quic_wire.aln" rtt-update (qcong-with-srtt _ (srtt-next srtt s))))
  (root "rttvar-next"
    (call "lib/acr_quic_wire.aln" rtt-update (var (rttvar-next (qcong-rttvar cc) srtt s))))
  (root "pn-encode-len"
    (call "lib/acr_quic_crypto.aln" protect-short-slot-cipher (pnlen (w/pn-encode-len pn largest-acked)))
    (call "lib/acr_quic_crypto.aln" protect-short-cipher (pnlen (w/pn-encode-len pn largest-acked)))
    (call "lib/acr_quic_crypto.aln" protect-long-cipher (pnlen (w/pn-encode-len pn largest-acked)))
    (call "lib/acr_quic_wire.aln" pad-short-1200 (fx- _ (pn-encode-len pn largest-acked)))
    (call "lib/acr_quic.aln" quic-pn-encode-len (def _ ((pn i64) (largest-acked i64)) -> _ (pn-encode-len pn largest-acked))))
  (root "pn-decode"
    (call "lib/acr_quic_crypto.aln" unmask-short-cipher
      (pn (w/pn-decode largest (w/be-int pnraw 0 (len pnraw) 0) (fx* 8 pnlen))))
    (call "lib/acr_quic_crypto.aln" unmask-short-slot-cipher (pn (w/pn-decode largest pn-be (fx* 8 pnlen))))
    (call "lib/acr_quic_crypto.aln" unmask-short-slot-cipher
      (pn (w/pn-decode largest (w/be-int pnraw 0 (len pnraw) 0) (fx* 8 pnlen))))
    (call "lib/acr_quic_crypto.aln" unprotect-core
      (pn (w/pn-decode largest (w/be-int pnraw 0 (len pnraw) 0) (fx* 8 pnlen))))
    (call "lib/acr_quic.aln" quic-pn-decode
      (def _ ((largest i64) (truncated i64) (nbits i64)) -> _ (pn-decode largest truncated nbits))))
  (root "window-end"
    (call "lib/acr_quic_wire.aln" flow-consume-credit (smax (window-end read w)))
    (call "lib/acr_quic_wire.aln" flow-consume-credit (cmax (window-end tot cw))))
  (via "amp-ok" "lib/acr_quic.aln" build-packet (and (has-path-frame fs) (amp-ok c 1200)))
  (via "amp-ok" "lib/acr_quic.aln" flush-batch (if (or (fx>= n lim) (conn-done c) (not (space-tx-ok c i)) (not (amp-ok c (max-pkt)))) _ _))
  (via "amp-ok" "lib/acr_quic.aln" flush ((not (amp-ok c (len (qconn-close-dgram c)))) _))
  (via "amp-ok" "lib/acr_quic.aln" local-close (sendable (and (fx> (len pkt) 0) (amp-ok c (len pkt)))))
  (via "path-amp-ok" "lib/acr_quic_tx.aln" sku-mig-finish-probe (ppkt (sku-protect-1rtt sk dcid pn la raw (qcc/path-amp-ok p1 1200))))
  (via "path-amp-ok" "lib/acr_quic_tx.aln" sku-mig-finish-probe (ok (and (fx> (len ppkt) 0) (qcc/path-amp-ok p1 (len ppkt)))))
  (via "path-amp-ok" "lib/acr_quic_tx.aln" mig-finish-probe
    (ppkt (mig-build-probe cipher phase dcid pn la raw key iv hp (qcc/path-amp-ok p1 1200))))
  (via "path-amp-ok" "lib/acr_quic_tx.aln" mig-finish-probe (ok (qcc/path-amp-ok p1 (len ppkt))))
  (via "lost-packets" "lib/acr_quic.aln" detect-loss (lost (lost-packets (below-largest-acked sp) la (fx- now (loss-delay (qconn-cc c))) nil)))
  (via "loss-delay" "lib/acr_quic.aln" detect-loss (fx- now (loss-delay (qconn-cc c))))
  (via "cubic-on-loss" "lib/acr_quic.aln" declare-lost (qconn-with-cc c (qcc/cubic-on-loss (qconn-cc c) latest now)))
  (via "cubic-rtt-update" "lib/acr_quic.aln" on-ack (if (null lp) _ (qcc/cubic-rtt-update (cdr af) (fx- now (qsent-time lp)))))
  (via "rtt-update" "lib/acr_quic_cc.aln" cubic-rtt-update (cc1 (w/rtt-update cc s)))
  (via "cubic-on-ack" "lib/acr_quic_tx.aln" ack-cc-fold (ack-cc-fold (qcc/cubic-on-ack cc (car ps) now) _ now))
  (via "pto-period" "lib/acr_quic_tx.aln" pto-deadline-val (w/fx-sat-mul-pos (w/pto-period cc i) _))
  (via "flow-consume-credit" "lib/acr_quic.aln" consume-credit (r (flow-consume-credit st _ w _ n)))
  (copy "lib/acr_quic_wire.aln" cc-on-ack ((fx<= (qsent-time p) (qcong-recovery cc)) bif))
  (copy "lib/acr_quic_wire.aln" cc-on-loss (if (fx<= sent-time (qcong-recovery cc)) cc _)))

("AcrCrdtExtracted"
  (root "acr_crdt/lww-merge"
    (call "lib/acr_crdt.aln" lww-set (def _ ((reg LWWRegister) (val str) (ts i64) (replica str)) -> _ (lww-merge reg (make-lwwregister val ts replica))))
    (call "lib/acr_crdt.aln" crdt-merge-same (CrdtLWW lww-merge)))
  (root "acr_crdt/fx-max"
    (call "lib/acr_crdt.aln" merge-i64-step (mv (fx-max sv dv))))
  (root "acr_crdt/sat-add"
    (call "lib/acr_crdt.aln" gcounter-inc (put _ _ (sat-add cur delta)))
    (call "lib/acr_crdt.aln" gcounter-value (lambda ((acc i64) (_k str) (v i64)) -> _ (sat-add acc v)))
    (call "lib/acr_crdt.aln" prep-vc-loop (prep-vc-loop _ _ _ _ _ (sat-add sum v) _ _)))
  (root "acr_crdt/merge-i64-step"
    (call "lib/acr_crdt.aln" merge-i64-maps ((fx>= (len a) (len b)) (map-fold merge-i64-step a b)))
    (call "lib/acr_crdt.aln" merge-i64-maps (t (map-fold merge-i64-step b a))))
  (root "acr_crdt/gcounter-inc"
    (call "lib/acr_crdt.aln" pncounter-inc (make-pncounter (gcounter-inc (pncounter-pos pn) replica delta) (pncounter-neg pn)))
    (call "lib/acr_crdt.aln" pncounter-dec (make-pncounter (pncounter-pos pn) (gcounter-inc (pncounter-neg pn) replica delta))))
  (root "acr_crdt/union-bool-step"
    (call "lib/acr_crdt.aln" union-bool-maps ((fx>= (len a) (len b)) (map-fold union-bool-step a b)))
    (call "lib/acr_crdt.aln" union-bool-maps (t (map-fold union-bool-step b a))))
  (copy "lib/acr_swim.aln" str-lt-at ((fx> _ _) nil)))

("AcrSupervisorExtracted"
  (root "sup-prune-ts"
    (call "lib/acr_supervisor.aln" sup-loop (cons _ (sup-prune-ts restart-ts now window-ns nil))))
  (root "sup-give-up-p"
    (call "lib/acr_supervisor.aln" sup-loop ((sup-give-up-p recent-count max-restarts) _)))
  (root "sup-window-ns"
    (call "lib/acr_supervisor.aln" sup-entry (window-ns (sup-window-ns max-seconds))))
  (copy "lib/acr_otp.aln" dsup-prune-ts ((fx<= (fx- now (car ts)) window-ns) _))
  (copy "lib/acr_otp.aln" dsup-loop (if (fx> (len recent) (dsupstate-max-restarts st)) _ _)))

("AcrSessionExtracted"
  (root "protocol-dual"
    (call "lib/web/proto.aln" proto-rpc-unary-server (def _ () -> _ (sess/protocol-dual (proto-rpc-unary-client))))
    (call "lib/web/proto.aln" proto-rpc-sstr-server (def _ () -> _ (sess/protocol-dual (proto-rpc-sstr-client))))
    (call "lib/web/proto.aln" proto-rpc-cstr-server (def _ () -> _ (sess/protocol-dual (proto-rpc-cstr-client))))
    (call "lib/web/proto.aln" proto-rpc-bidi-server (def _ () -> _ (sess/protocol-dual (proto-rpc-bidi-client))))
    (call "lib/web/proto.aln" proto-live-actor (def _ () -> _ (sess/protocol-dual (proto-live-transport))))
    (call "lib/web/proto.aln" proto-data-txn-server (def _ () -> _ (sess/protocol-dual (proto-data-txn-client))))
    (call "lib/web/proto.aln" proto-data-stream-server
      (def _ () -> _ (sess/protocol-dual (proto-data-stream-client))))
    (call "lib/web/proto.aln" web-protocol-safe-p (sess/protocol-compatible-p (sess/protocol-dual client) _))
    (call "lib/web/proto.aln" web-protocol-safe-p (sess/protocol-compatible-p _ (sess/protocol-dual server))))
  (root "credit-batch"
    (call "lib/acr_session.aln" bounded-chan-new (batch (credit-batch capacity)))))

("AcrHttpLineExtracted"
  (root "wire-atom-p"
    (call "lib/acr_http.aln" acr-https-connect-pinned
      (if (not (and (wire-atom-p host) (fx= (len expected-pub) 32))) _ _))
    (call "lib/acr_http.aln" https-session-request-impl
      (if (not (and (stringp method) (http-token-range-p method 0 (len method)) (wire-atom-p req-path))) _ _))
    (call "lib/acr_http.aln" pool-request-impl
      (if (or (not (__acr_rt_pid_alive pool)) (not (and (http-token-range-p method 0 (len method)) (wire-atom-p req-path) (wire-atom-p host) (or (null headers) (hc/pool-headers-safe-p headers (map-keys headers)))))) _ _))
    (call "lib/acr_http_client.aln" sanitize-wire-atom (if (wire-atom-p s) _ _))
    (call "lib/acr_http_client.aln" http-request-impl
      (if (not (and (stringp method) (http-token-range-p method 0 (len method)) (wire-atom-p req-path) (wire-atom-p host))) _ _))
    (call "lib/acr_http_client.aln" request-target-ok-p
      (def- _ ((method str) (req-path str)) -> _ (and (stringp method) (http-token-range-p method 0 (len method)) (wire-atom-p req-path))))
    (call "lib/acr_http_client.aln" https-fetch-pinned-impl
      (if (not (and (request-target-ok-p method req-path) (wire-atom-p host) (fx= (len expected-pub) 32))) _ _))
    (call "lib/acr_http_pool.aln" pool-dispatch
      ((not (and (hp/http-token-range-p method 0 (len method)) (hp/wire-atom-p req-path) (hp/wire-atom-p host) (fx> port 0))) _))
    (call "lib/acr_http_pool.aln" http-pool-request-pinned-ex
      ((not (and (hp/http-token-range-p method 0 (len method)) (not (equal method "CONNECT")) (hp/wire-atom-p req-path) (pool-h1-headers-safe-p headers (map-keys headers)))) _)))
  (copy "lib/acr_ws_wire.aln" wire-atom-loop ((let ((b (byte s i))) (or (fx<= b 32) (fx= b 127))) nil))
  (copy "lib/acr_tls_msg.aln" https-wire-atom-loop ((let ((b (byte s i))) (or (fx<= b 32) (fx= b 127))) nil))
  (copy "lib/acr_http_parse.aln" request-query-offset ((or (fx<= b 32) (fx= b 127)) -1)))

("AcrH3FrameExtracted"
  (root "message-frame-error"
    (call "lib/acr_h3.aln" message-loop (err (message-frame-error ft (and len-ok (fx<= n (fx- size p))) response)))
    (call "lib/acr_h3.aln" request-frame-code
      (err (message-frame-error ft (and (not (null l1)) (fx<= (car l1) (fx- (len s) (cdr l1)))) from-server))))
  (copy "lib/acr_h3.aln" scan-chunk-loop ((or (req-forbidden ty) (and (not len-ok) (fx>= (fx- (len b) lo) 8))) _)))

("web-header"
  (through "web.types/header-val-byte-ok-p" "web.types/header-val-loop")
  (through "web.types/header-val-loop" "web.types/valid-header-val-p")
  (root "web.types/valid-header-val-p"
    (call "lib/mvc/mail.aln" smtp-read-go
      ((or (fx< code 0) (and (fx>= expected 0) (not (fx= code expected))) (not (or (fx= sep 32) (fx= sep 45))) (and (fx> p 3) (not (wt/valid-header-val-p (sub buf 4 p))))) _ _))
    (call "lib/mvc/storage_core.aln" header-sort
      (if (or (not (wt/valid-header-name-p k)) (not (wt/valid-header-val-p v)) (fx> (len v) 8192) (has seen k) (signer-owned-header-p k)) _ _))
    (call "lib/mvc/telemetry_core.aln" safe-ascii-str-p (if _ (wt/valid-header-val-p s) _))
    (call "lib/web/cache_http.aln" collect-env-hdrs
      ((or (not (wt/valid-header-name-p k)) (not (wt/valid-header-val-p v))) _))
    (call "lib/web/cache_http.aln" decode-env-hdrs
      (if (or (not (wt/valid-header-name-p k)) (not (wt/valid-header-val-p v)) (forbidden-env-hdr-p (wt/ascii-lower k))) _ _))
    (call "lib/web/client_core.aln" validate-req-headers
      (if (or (not (wt/valid-header-name-p k)) (not (wt/valid-header-val-p v))) _ _))
    (call "lib/web/mw.aln" origins-valid-p ((or (fx= (len (car xs)) 0) (not (wt/valid-header-val-p (car xs)))) _))
    (call "lib/web/mw.aln" cors-cfg-build ((not (wt/valid-header-val-p methods)) _))
    (call "lib/web/mw.aln" cors-cfg-build ((not (wt/valid-header-val-p headers)) _))
    (call "lib/web/mw.aln" mw-cors
      (allowed (and (not unsafe-cfg) has-orig (wt/valid-header-val-p origin-s) (or wild (str-member-p origin-s origins)))))
    (call "lib/web/otel.aln" valid-tracestate-p
      (and (fx> n 0) (fx<= n 512) (wt/valid-header-val-p s) _))
    (call "lib/web/proxy.aln" fwd-param-val (if (wt/valid-header-val-p inner) _ _))
    (call "lib/web/proxy.aln" fwd-param-val (if (wt/valid-header-val-p v) _ _))
    (call "lib/web/proxy.aln" scan-upstream-hdrs
      ((or (not (wt/valid-header-name-p k)) (not (wt/valid-header-val-p v)) (equal lk "host") (equal lk "content-length") (equal lk "expect")) _))
    (call "lib/web/proxy.aln" prepare-upstream-inner (if (wt/valid-header-val-p raw-via) _ _))
    (call "lib/web/proxy.aln" prepare-upstream-inner ((wt/valid-header-val-p raw-xff) _))
    (call "lib/web/proxy.aln" resp-status-code
      (if (or (fx< eol 12) (not (or (string-eq-at raw 0 "HTTP/1.1 ") (string-eq-at raw 0 "HTTP/1.0 "))) (and (fx> eol 12) (not (fx= (byte raw 12) 32))) (and (fx> eol 13) (not (wt/valid-header-val-p (sub raw 13 eol))))) _ _))
    (call "lib/web/proxy.aln" parse-resp-hdrs
      ((or (not (wt/valid-header-name-p k)) (not (wt/valid-header-val-p v))) _))
    (call "lib/web/static_bundle.aln" static-bundle-with-sw-scope
      (if (and (fx> (len scope) 0) (not (wt/valid-header-val-p scope))) _ _))
    (call "lib/web/types.aln" verified-asset-create
      ((or (not (valid-header-val-p content-type)) (not (valid-media-type-p content-type))) _))
    (call "lib/web/types.aln" verified-asset-create ((or (fx= (len etag) 0) (not (valid-header-val-p etag))) _))
    (call "lib/web/types.aln" validate-hdrs-loop ((not (valid-header-val-p v)) _))
    (call "lib/web/upload.aln" parse-part-hdrs-loop
      ((not (wt/valid-header-val-p (sub line (fx+ col 1) (len line)))) _))
    (call "lib/web/webhook.aln" response-status
      (if (and (fx>= end 12) (or (string-eq-at raw 0 "HTTP/1.1 ") (string-eq-at raw 0 "HTTP/1.0 ")) (or (fx= end 12) (and (fx= (byte raw 12) 32) (wt/valid-header-val-p (sub raw 13 end))))) _ _))
    (call "lib/web/webhook.aln" response-fields
      (if (not (and (wt/valid-header-name-p k) (wt/valid-header-val-p v))) _ _))
    (call "lib/web/webhook.aln" chunk-size (if (wt/valid-header-val-p (sub s (fx+ i 1) end)) _ _))
    (call "lib/web/ws.aln" ws-upgrade-validate ((and (not (null orig0)) (not (wt/valid-header-val-p orig0))) _)))
  (via "validate-resp-headers" "lib/web/h3_server.aln" finalize-validated (match (wt/validate-resp-headers resp) _ _))
  (copy "lib/web/h1.aln" slice-hval-fast (and (or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)) _))
  (copy "lib/acr_h2_conn.aln" hdr-value-ok-loop (if (or (fx= c 9) (and (fx>= c 32) (fx<= c 126)) (fx>= c 128)) _ nil))
  (copy "lib/acr_h3.aln" value-byte (or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)))
  (copy "lib/web/h3_server.aln" field-value-ok
    ((let ((b (byte v i))) (or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128))) (field-value-ok v (fx+ i 1))))
  (copy "lib/dw/server_wire.aln" valid-http-val-p (if (or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)) _ nil))
  (copy "lib/web/h1.aln" slice-hval-loop (if (or (fx= b 9) (and (fx>= b 32) (fx<= b 126)) (fx>= b 128)) _ nil)))

("otel-raw"
  (root "otel.raw_guard/raw-hdr-ok-p"
    (call "lib/otel/proto_wire.aln" otel-raw-v1-decode ((not (rg/raw-hdr-ok-p fl rsv nlen ilen dlen n)) _)))
  (through "otel.raw_guard/raw-flags-ok-p" "otel.raw_guard/raw-hdr-ok-p")
  (through "otel.raw_guard/raw-extent-ok-p" "otel.raw_guard/raw-hdr-ok-p")
  (copy "lib/otel/proto_wire.aln" dec-inline-tlvs (if (or (not (fx= tag 4)) (fx> p2 end) (fx>= cnt 4)) _ _)))

("playground-guard"
  (helper "result/result" "wh_guard/checked-node-count")
  (helper "dw.aql/aqlsexp" "wh_guard/checked-node-count")
  (through "wh_guard/wh-max-aql-nodes" "wh_guard/checked-node-count")
  (through "wh_guard/append-list-rev" "wh_guard/count-sexp-nodes-wl")
  (through "wh_guard/count-sexp-nodes-wl" "wh_guard/checked-node-count")
  (root "wh_guard/checked-node-count"
    (call "examples/alienpic/playground/wh_guard.aln" guard-aql-sexp (match (checked-node-count sx) _ _)))
  (through "wh_guard/wh-max-mem-budget" "wh_guard/wh-budget-ok-p")
  (root "wh_guard/wh-budget-ok-p"
    (call "examples/alienpic/playground/wh_guard.aln" win-bounds-loop
      (if (not (wh-budget-ok-p work-acc in-rows unit)) _ _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-plan-setop
      ((not (wh-budget-ok-p (plansummary-cte-bytes ls) 1 (plansummary-cte-bytes rs))) _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-plan-setop
      (if (and dedup (not (wh-budget-ok-p 0 tot-r unit))) _ _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-plan-with
      ((not (wh-budget-ok-p (plansummary-cte-bytes cs) crows unit)) _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-plan-with
      ((not (wh-budget-ok-p (fx+ mat-b (plansummary-cte-bytes cs)) 1 (plansummary-cte-bytes bs))) _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-dw-plan-rec
      ((not (wh-budget-ok-p (plansummary-cte-bytes ls) 1 (plansummary-cte-bytes rs))) _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-dw-plan-rec
      ((not (wh-budget-ok-p 0 (plansummary-rows rs) (summary-row-bytes-loop (plansummary-slot-str-max rs) (plansummary-slot-is-str rs) 0 (pvec-len (plansummary-slot-str-max rs)) 64))) _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-dw-plan-rec
      (if (and (fx> ng 0) (not (wh-budget-ok-p 0 in-rows unit))) _ _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-dw-plan-rec
      (if (not (wh-budget-ok-p 0 (plansummary-rows s0) sb)) _ _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-dw-plan-rec
      (if (not (wh-budget-ok-p 0 (plansummary-rows s0) sb)) _ _))
    (call "examples/alienpic/playground/wh_guard.aln" guard-dw-plan-rec
      (if (not (wh-budget-ok-p 0 (plansummary-rows s0) unit)) _ _))))
