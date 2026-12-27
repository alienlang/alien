(suite
  (name "http2_checked")
  (source "lib/checked_net_mods/http2_checked.aln")
  (roots-file "bench/verify/http2_checked/http2_roots.txt")
  (roots-module "Http2CheckedExtracted")
  (extracted-mod "Http2CheckedExtracted")
  (proof-file "bench/verify/http2_checked/Http2CheckedProof.lean")
  (extract-args ("--typed" "--import-prelude"))
  (mutants (
    ("H01_preface_byte_19" "http2_preface_byte_exact" "((= idx 19) 77)" "((= idx 19) 78)")
    ("H02_preface_len_23" "http2_preface_exact"
      "(if (and (>= n 24) (check-span (u8-vec-len buf) off n))" "(if (and (>= n 23) (check-span (u8-vec-len buf) off n))")
    ("H03_mfs_lo_16383" "http2_valid_max_frame_size_exact"
      "(and (>= mfs 16384) (<= mfs 16777215))" "(and (>= mfs 16383) (<= mfs 16777215))")
    ("H04_mfs_hi_16777216" "http2_valid_max_frame_size_exact"
      "(and (>= mfs 16384) (<= mfs 16777215))" "(and (>= mfs 16384) (<= mfs 16777216))")
    ("H05_data_sid0" "http2_data_frame_exact"
      "((= sid 0) -3)\n        ((not padded) 0)" "((= sid -1) -3)\n        ((not padded) 0)")
    ("H06_data_pad_ge_len" "http2_data_frame_exact" "((>= (get-u8 buf pos) flen) -3)" "((> (get-u8 buf pos) flen) -3)")
    ("H07_data_pad_empty" "http2_data_frame_exact" "((< flen 1) -2)" "((< flen 0) -2)")
    ("H08_headers_sid0" "http2_headers_frame_exact"
      "((= sid 0) -3)\n        ((< flen lead) -2)\n        ((and padded (> (+ lead (get-u8 buf pos)) flen)) -3)\n        ((and prio"
      "((= sid -1) -3)\n        ((< flen lead) -2)\n        ((and padded (> (+ lead (get-u8 buf pos)) flen)) -3)\n        ((and prio")
    ("H09_headers_self_dep" "http2_headers_frame_exact"
      "((and prio (= (get-u31be buf (+ pos pad-hdr)) sid)) -3)" "((and (not t) prio (= (get-u31be buf (+ pos pad-hdr)) sid)) -3)")
    ("H10_headers_pad_overflow" "http2_headers_frame_exact"
      "((and padded (> (+ lead (get-u8 buf pos)) flen)) -3)\n        ((and prio"
      "((and padded (> (+ lead (get-u8 buf pos)) (+ flen 1))) -3)\n        ((and prio")
    ("H11_headers_end_headers_cont" "http2_headers_frame_exact"
      "((or (= ftype 1) (= ftype 5)) (if end-hdrs 0 sid))" "((or (= ftype 1) (= ftype 5)) 0)")
    ("H12_priority_sid0" "http2_priority_frame_exact"
      "((= ftype 2)\n       (cond\n         ((= sid 0) -3)" "((= ftype 2)\n       (cond\n         ((= sid -1) -3)")
    ("H13_priority_len5" "http2_priority_frame_exact" "((not (= flen 5)) -2)" "((< flen 5) -2)")
    ("H14_priority_self_dep" "http2_priority_frame_exact" "((= (get-u31be buf pos) sid) -3)" "((= (get-u31be buf pos) -1) -3)")
    ("H15_rst_stream_sid0" "http2_rst_stream_frame_exact"
      "((= ftype 3)\n       (cond\n         ((= sid 0) -3)" "((= ftype 3)\n       (cond\n         ((= sid -1) -3)")
    ("H16_rst_stream_len4" "http2_rst_stream_frame_exact"
      "((= ftype 3)\n       (cond\n         ((= sid 0) -3)\n         ((not (= flen 4)) -2)"
      "((= ftype 3)\n       (cond\n         ((= sid 0) -3)\n         ((< flen 4) -2)")
    ("H17_settings_sid_nonzero" "http2_settings_frame_exact"
      "((= ftype 4)\n       (cond\n         ((not (= sid 0)) -3)" "((= ftype 4)\n       (cond\n         ((= sid -1) -3)")
    ("H18_settings_ack_len" "http2_settings_frame_exact" "((= (mod flags 2) 1) (if (= flen 0) 0 -2))" "((= (mod flags 2) 1) 0)")
    ("H19_settings_mod6" "http2_settings_rejects_bad_mod6" "((not (= (mod flen 6) 0)) -2)" "((not (= (mod flen 2) 0)) -2)")
    ("H20_settings_enable_push" "http2_settings_rejects_enable_push"
      "((= id 2) (if (or (< val 0) (> val 1)) -3 0))" "((= id 2) (if (or (< val 0) (> val 2)) -3 0))")
    ("H21_settings_initial_window" "http2_settings_rejects_initial_window"
      "((= id 4) (if (or (< val 0) (> val 2147483647)) -4 0))" "((= id 4) (if (or (< val 0) (> val 2147483648)) -4 0))")
    ("H22_settings_max_frame_lo" "http2_settings_rejects_max_frame_size"
      "((= id 5) (if (or (< val 16384) (> val 16777215)) -3 0))" "((= id 5) (if (or (< val 16383) (> val 16777215)) -3 0))")
    ("H23_settings_max_frame_hi" "http2_settings_rejects_max_frame_size"
      "((= id 5) (if (or (< val 16384) (> val 16777215)) -3 0))" "((= id 5) (if (or (< val 16384) (> val 16777216)) -3 0))")
    ("H24_push_promise_sid0" "http2_push_promise_frame_exact"
      "(lead (+ pad-hdr 4)))\n      (cond\n        ((= (mod sid 2) 0) -3)" "(lead (+ pad-hdr 4)))\n      (cond\n        ((= sid -1) -3)")
    ("H25_push_promise_odd" "http2_push_promise_frame_exact"
      "(if (or (= prom 0) (not (= (mod prom 2) 0))) -3 0)" "(if (= prom 0) -3 0)")
    ("H26_push_promise_zero" "http2_push_promise_frame_exact"
      "(if (or (= prom 0) (not (= (mod prom 2) 0))) -3 0)" "(if (not (= (mod prom 2) 0)) -3 0)")
    ("H27_ping_sid_nonzero" "http2_ping_frame_exact"
      "((= ftype 6)\n       (cond\n         ((not (= sid 0)) -3)" "((= ftype 6)\n       (cond\n         ((= sid -1) -3)")
    ("H28_ping_len8" "http2_ping_frame_exact" "((not (= flen 8)) -2)" "((< flen 8) -2)")
    ("H29_goaway_sid_nonzero" "http2_goaway_frame_exact"
      "((= ftype 7)\n       (cond\n         ((not (= sid 0)) -3)" "((= ftype 7)\n       (cond\n         ((= sid -1) -3)")
    ("H30_goaway_len8" "http2_goaway_frame_exact"
      "((= ftype 7)\n       (cond\n         ((not (= sid 0)) -3)\n         ((< flen 8) -2)"
      "((= ftype 7)\n       (cond\n         ((not (= sid 0)) -3)\n         ((< flen 4) -2)")
    ("H31_window_update_len4" "http2_window_update_frame_exact"
      "((= ftype 8)\n       (cond\n         ((not (= flen 4)) -2)" "((= ftype 8)\n       (cond\n         ((< flen 4) -2)")
    ("H32_window_update_inc0" "http2_window_update_frame_exact" "((= (get-u31be buf pos) 0) -3)" "((= (get-u31be buf pos) -1) -3)")
    ("H33_cont_unexpected" "http2_continuation_lockout_exact" "((= ftype 9) -3)" "((= ftype 9) 0)")
    ("H34_cont_mismatched_sid" "http2_continuation_lockout_exact"
      "(if (and (= ftype 9) (= sid expect-cont-sid)) 0 -3)" "(if (= ftype 9) 0 -3)")
    ("H35_cont_end_headers_clear" "http2_continuation_lockout_exact"
      "((= ftype 9) (if end-hdrs 0 expect-cont-sid))" "((= ftype 9) expect-cont-sid)")
    ("H36_cont_dangling_eof" "http2_stream_rejects_dangling_cont_at_eof"
      "((= pos end) (if (= expect-cont-sid 0) pos -3))" "((= pos end) pos)")
    ("H37_unknown_strict" "http2_unknown_frame_policy_exact" "(t (if strict-known -3 0))" "(t 0)")
    ("H38_neg_bounds_guard" "http2_valid_rejects_negative_bounds"
      "(if (and (>= off 0) (>= n 0) (<= off blen) (<= n (- blen off)))"
      "(if (and (>= off -1) (>= n 0) (<= off blen) (<= n (- blen off)))")
    ("H39_encode_hdr_sid_guard" "http2_encode_frame_hdr_checked_sound"
      "(< sid 0) (> sid 2147483647))\n      (res/Err -1)" "(< sid 0) (> sid 2147483648))\n      (res/Err -1)")
    ("H40_encode_wu_inc_guard" "http2_encode_window_update_checked_roundtrip"
      "(if (or (< sid 0) (> sid 2147483647) (< inc 1) (> inc 2147483647))"
      "(if (or (< sid 0) (> sid 2147483647) (< inc 0) (> inc 2147483647))")
    ("H41_encode_rst_sid_guard" "http2_encode_rst_stream_checked_roundtrip"
      "(if (or (< sid 1) (> sid 2147483647) (< err-code 0) (> err-code 4294967295))"
      "(if (or (< sid 0) (> sid 2147483647) (< err-code 0) (> err-code 4294967295))")
    ("H42_encode_ping_len_guard" "http2_encode_ping_checked_roundtrip"
      "(if (not (= (u8-vec-len opaque) 8))" "(if (< (u8-vec-len opaque) 8)")
    ("H43_payload_flen_24bit" "http2_validate_frame_payload_rejects_oversize_flen"
      "((> flen 16777215) -2)" "((> flen 16777216) -2)")
    ("H44_payload_flen_err_code" "http2_validate_frame_payload_rejects_oversize_flen"
      "((> flen 16777215) -2)" "((> flen 16777215) -3)")
    ("H45_payload_oob_span" "http2_validate_frame_payload_rejects_oob"
      "((> flen (- (u8-vec-len buf) pos)) -1)" "((> flen (+ (- (u8-vec-len buf) pos) 1)) -1)")
    ("H46_push_promise_even_sid" "http2_push_promise_frame_exact" "((= (mod sid 2) 0) -3)" "((= sid 0) -3)")
    ("H47_encode_wu_corrupt_sid" "http2_encode_window_update_checked_roundtrip"
      "(http2-write-frame-hdr (u8-vec-make 13 0) 0 4 8 0 sid)" "(http2-write-frame-hdr (u8-vec-make 13 0) 0 4 8 0 0)")
    ("H48_encode_wu_corrupt_inc" "http2_encode_window_update_checked_roundtrip"
      "(res/Ok (put-u32be o0 9 inc))" "(res/Ok (put-u32be o0 9 1))")
    ("H49_encode_rst_corrupt_sid" "http2_encode_rst_stream_checked_roundtrip"
      "(http2-write-frame-hdr (u8-vec-make 13 0) 0 4 3 0 sid)" "(http2-write-frame-hdr (u8-vec-make 13 0) 0 4 3 0 1)")
    ("H50_encode_rst_corrupt_err" "http2_encode_rst_stream_checked_roundtrip"
      "(res/Ok (put-u32be o0 9 err-code))" "(res/Ok (put-u32be o0 9 0))")
    ("H51_encode_settings_ack_hdr" "http2_encode_settings_ack_valid"
      "(http2-write-frame-hdr (u8-vec-make 9 0) 0 0 4 1 0)" "(http2-write-frame-hdr (u8-vec-make 9 0) 0 0 4 0 0)")
    ("H52_err_ping_len_code" "http2_err_ping_bad_len" "((not (= flen 8)) -2)" "((not (= flen 8)) -3)")
    ("H53_err_rst_len_code" "http2_err_rst_stream_bad_len"
      "((= ftype 3)\n       (cond\n         ((= sid 0) -3)\n         ((not (= flen 4)) -2)"
      "((= ftype 3)\n       (cond\n         ((= sid 0) -3)\n         ((not (= flen 4)) -3)")
    ("H54_err_goaway_len_code" "http2_err_goaway_bad_len"
      "((= ftype 7)\n       (cond\n         ((not (= sid 0)) -3)\n         ((< flen 8) -2)"
      "((= ftype 7)\n       (cond\n         ((not (= sid 0)) -3)\n         ((< flen 8) -3)")
    ("H55_err_settings_ack_len_code" "http2_err_settings_ack_nonempty"
      "((= (mod flags 2) 1) (if (= flen 0) 0 -2))" "((= (mod flags 2) 1) (if (= flen 0) 0 -3))")
    ("H56_err_cont_lockout_code" "http2_err_continuation_lockout"
      "(if (and (= ftype 9) (= sid expect-cont-sid)) 0 -3)" "(if (and (= ftype 9) (= sid expect-cont-sid)) 0 -2)")
    ("H57_err_wu_inc0_code" "http2_err_window_update_zero_inc" "((= (get-u31be buf pos) 0) -3)" "((= (get-u31be buf pos) 0) -2)")
    ("H58_err_pp_prom_code" "http2_err_push_promise_bad_sids"
      "(if (or (= prom 0) (not (= (mod prom 2) 0))) -3 0)" "(if (or (= prom 0) (not (= (mod prom 2) 0))) -2 0)")
    ("H59_err_pp_even_sid_code" "http2_err_push_promise_bad_sids" "((= (mod sid 2) 0) -3)" "((= (mod sid 2) 0) -2)")
    ("H60_err_data_sid0_code" "http2_err_data_exact"
      "((= sid 0) -3)\n        ((not padded) 0)" "((= sid 0) -2)\n        ((not padded) 0)")
    ("H61_err_data_pad_empty_code" "http2_err_data_exact" "((< flen 1) -2)" "((< flen 1) -3)")
    ("H62_err_data_pad_ge_code" "http2_err_data_exact" "((>= (get-u8 buf pos) flen) -3)" "((>= (get-u8 buf pos) flen) -2)")
    ("H63_err_headers_sid0_code" "http2_err_headers_exact"
      "((= sid 0) -3)\n        ((< flen lead) -2)\n        ((and padded (> (+ lead (get-u8 buf pos)) flen)) -3)\n        ((and prio"
      "((= sid 0) -2)\n        ((< flen lead) -2)\n        ((and padded (> (+ lead (get-u8 buf pos)) flen)) -3)\n        ((and prio")
    ("H64_err_headers_short_code" "http2_err_headers_exact"
      "((= sid 0) -3)\n        ((< flen lead) -2)\n        ((and padded (> (+ lead (get-u8 buf pos)) flen)) -3)\n        ((and prio"
      "((= sid 0) -3)\n        ((< flen lead) -3)\n        ((and padded (> (+ lead (get-u8 buf pos)) flen)) -3)\n        ((and prio")
    ("H65_err_priority_sid0_code" "http2_err_priority_exact"
      "((= ftype 2)\n       (cond\n         ((= sid 0) -3)" "((= ftype 2)\n       (cond\n         ((= sid 0) -2)")
    ("H66_err_priority_len5_code" "http2_err_priority_exact" "((not (= flen 5)) -2)" "((not (= flen 5)) -3)")
    ("H67_err_priority_self_dep_code" "http2_err_priority_exact"
      "((= (get-u31be buf pos) sid) -3)" "((= (get-u31be buf pos) sid) -2)")
    ("H68_err_pp_short_code" "http2_err_push_promise_len_pad_exact"
      "((= (mod sid 2) 0) -3)\n        ((< flen lead) -2)" "((= (mod sid 2) 0) -3)\n        ((< flen lead) -3)")
    ("H69_err_headers_pad_code" "http2_err_headers_exact"
      "((and padded (> (+ lead (get-u8 buf pos)) flen)) -3)\n        ((and prio"
      "((and padded (> (+ lead (get-u8 buf pos)) flen)) -2)\n        ((and prio")
    ("H70_err_headers_self_dep_code" "http2_err_headers_exact"
      "((and prio (= (get-u31be buf (+ pos pad-hdr)) sid)) -3)" "((and prio (= (get-u31be buf (+ pos pad-hdr)) sid)) -2)")
    ("H71_err_pp_pad_code" "http2_err_push_promise_len_pad_exact"
      "((and padded (> (+ lead (get-u8 buf pos)) flen)) -3)\n        (t\n         (let ((prom"
      "((and padded (> (+ lead (get-u8 buf pos)) flen)) -2)\n        (t\n         (let ((prom")
    ("H72_err_rst_sid0_code" "http2_err_stream_zero_and_fixed_frames_exact"
      "((= ftype 3)\n       (cond\n         ((= sid 0) -3)" "((= ftype 3)\n       (cond\n         ((= sid 0) -2)")
    ("H73_err_settings_sid_code" "http2_err_stream_zero_and_fixed_frames_exact"
      "((= ftype 4)\n       (cond\n         ((not (= sid 0)) -3)" "((= ftype 4)\n       (cond\n         ((not (= sid 0)) -2)")
    ("H74_err_ping_sid_code" "http2_err_stream_zero_and_fixed_frames_exact"
      "((= ftype 6)\n       (cond\n         ((not (= sid 0)) -3)" "((= ftype 6)\n       (cond\n         ((not (= sid 0)) -2)")
    ("H75_err_goaway_sid_code" "http2_err_stream_zero_and_fixed_frames_exact"
      "((= ftype 7)\n       (cond\n         ((not (= sid 0)) -3)" "((= ftype 7)\n       (cond\n         ((not (= sid 0)) -2)")
    ("H76_err_wu_len4_code" "http2_err_stream_zero_and_fixed_frames_exact"
      "((= ftype 8)\n       (cond\n         ((not (= flen 4)) -2)" "((= ftype 8)\n       (cond\n         ((not (= flen 4)) -3)")
    ("H77_err_unknown_strict_code" "http2_err_stream_zero_and_fixed_frames_exact"
      "(t (if strict-known -3 0))" "(t (if strict-known -2 0))")
    ("H78_err_settings_oob_code" "http2_err_settings_payload_oob"
      "((or (< flen 0) (not (check-span (u8-vec-len buf) pos flen))) -1)"
      "((or (< flen 0) (not (check-span (u8-vec-len buf) pos flen))) -2)")
    ("H79_err_settings_mod6_code" "http2_settings_rejects_bad_mod6" "((not (= (mod flen 6) 0)) -2)" "((not (= (mod flen 6) 0)) -3)")
    ("H80_err_frame_over_mfs_code" "http2_err_validate_frame_exact"
      "(cond\n             ((> flen max-frame-size) -2)\n             ((> flen (- end pay-pos)) -1)"
      "(cond\n             ((> flen max-frame-size) -3)\n             ((> flen (- end pay-pos)) -1)")
    ("H81_err_stream_budget_code" "http2_err_validate_stream_exact" "((<= rem-frames 0) -5)" "((<= rem-frames 0) -1)")
    ("H82_err_stream_over_mfs_code" "http2_err_validate_stream_exact"
      "(cond\n           ((> flen max-frame-size) -2)\n           ((> flen (- end pay-pos)) -1)"
      "(cond\n           ((> flen max-frame-size) -3)\n           ((> flen (- end pay-pos)) -1)")
    ("H83_err_stream_dangling_code" "http2_stream_rejects_dangling_cont_at_eof"
      "((= pos end) (if (= expect-cont-sid 0) pos -3))" "((= pos end) (if (= expect-cont-sid 0) pos -2))")
    ("H84_err_setting_ep_code" "http2_settings_rejects_enable_push"
      "((= id 2) (if (or (< val 0) (> val 1)) -3 0))" "((= id 2) (if (or (< val 0) (> val 1)) -4 0))")
    ("H85_err_setting_win_code" "http2_settings_rejects_initial_window"
      "((= id 4) (if (or (< val 0) (> val 2147483647)) -4 0))" "((= id 4) (if (or (< val 0) (> val 2147483647)) -3 0))")
    ("H86_err_setting_mfs_code" "http2_settings_rejects_max_frame_size"
      "((= id 5) (if (or (< val 16384) (> val 16777215)) -3 0))" "((= id 5) (if (or (< val 16384) (> val 16777215)) -4 0))")
    ("H87_err_cont_unexp_code" "http2_continuation_lockout_exact" "((= ftype 9) -3)" "((= ftype 9) -2)")
    ("H88_frame_coerce_payload_err" "http2_err_frame_and_stream_propagate_payload_err"
      "(if (< err 0) err (+ pay-pos flen))" "(if (< err 0) -3 (+ pay-pos flen))")
    ("H89_stream_coerce_frame_err" "http2_err_frame_and_stream_propagate_payload_err"
      "(if (< err 0)\n                err\n                (let ((next-cont"
      "(if (< err 0)\n                -3\n                (let ((next-cont")
    ("H90_preface_extra_byte" "http2_encode_preface_valid"
      "(write-preface-loop (u8-vec-make 24 0) 0))" "(write-preface-loop (u8-vec-make 25 0) 0))")
    ("H91_setting_unknown_positive" "http2_setting_err_exact" "-3 0))\n      (t 0)))" "-3 0))\n      (t 1)))")
    ("H92_settings_payload_bad_len_ok" "http2_validate_settings_payload_iff"
      "((not (= (mod flen 6) 0)) -2)" "((not (= (mod flen 6) 0)) 0)")
    ("H93_payload_bad_args_ok" "http2_validate_frame_payload_iff"
      "(< expect-cont-sid 0) (> expect-cont-sid 2147483647))\n       -1)"
      "(< expect-cont-sid 0) (> expect-cont-sid 2147483647))\n       0)")
    ("H94_frame_truncated_hdr_ok" "http2_validate_frame_sound_and_complete"
      "((< (- end pos) 9) -1)" "((< (- end pos) 9) 0)")
    ("H95_stream_neg_budget_ok" "http2_validate_stream_iff" "((< max-frames 0) -1)" "((< max-frames 0) (+ off n))")
    ("H96_valid_p_bad_bounds_true" "http2_valid_iff"
      "(= r (+ off n)))\n        nil)))" "(= r (+ off n)))\n        t)))")
    ("H97_write_hdr_len_mid_byte" "http2_write_frame_hdr_roundtrip" "(mod (/ flen 256) 256)" "(mod (/ flen 128) 256)")
    ("H98_check_span_len_unbounded" "aval_check_span_no_wrap" "(<= n (- blen pos))" "(<= 0 (- blen pos))")
    ("H99_max_frame_size_i61_escape" "aval_valid_max_frame_size_correspondence"
      "(and (>= mfs 16384) (<= mfs 16777215))"
      "(and (>= mfs 16384) (or (<= mfs 16777215) (check-span (+ mfs 1152921504606846975) 0 0)))")
    ("H100_setting_err_overflows_ret" "aval_setting_err_ret61_correspondence"
      "(if (or (< val 0) (> val 1)) -3 0)" "(if (or (< val 0) (> val 1)) (- (- 0 val) 1152921504606846975) 0)")
    ("H101_next_cont_sid_overflows_ret" "aval_next_cont_sid_ret61_correspondence"
      "((or (= ftype 1) (= ftype 5)) (if end-hdrs 0 sid))"
      "((or (= ftype 1) (= ftype 5)) (if end-hdrs 0 (+ sid 1152921504606846975)))"))))
