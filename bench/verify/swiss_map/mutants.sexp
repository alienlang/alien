(suite
  (name "swiss_map")
  (source "lib/algorithms_mods/swiss_map.aln")
  (roots-file "bench/verify/swiss_map/swiss_roots.txt")
  (roots-module "SwissMapExtracted")
  (extracted-mod "SwissMapExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/swiss_map/SwissMapProof.lean")
  (mutants (
    ("M01_hash_even_mul" "swiss_hash_bijective" "861740826845236827" "861740826845236826")
    ("M02_hash_sign_leak" "swiss_hash_bijective" "(fxand (fxshr x# 31) 1073741823)" "(fxshr x# 31)")
    ("M03_h2_sentinel_coll" "h2_disjoint_from_sentinels"
      "(defmacro sw-h2-expr (h) `(fxand ,h 127))" "(defmacro sw-h2-expr (h) `(fxand ,h 255))")
    ("M04_h1_mask_oob" "h1_in_group_bounds"
      "(defmacro sw-h1-expr (h gmask) `(fxand (fxshr ,h 7) ,gmask))"
      "(defmacro sw-h1-expr (h gmask) `(fxand (fxshr ,h 7) (fx+ ,gmask 1)))")
    ("M05_ctrl_empty_wrong" "ctrl_states_disjoint_partition"
      "(def swiss-ctrl-empty? ((b i64)) -> bool (fx= b (sw-empty-tag-expr)))"
      "(def swiss-ctrl-empty? ((b i64)) -> bool (fx= b (sw-deleted-tag-expr)))")
    ("M06_ctrl_msb_thresh" "ctrl_msb_iff_avail" "(fx>= (fxand b 255) 128)" "(fx> (fxand b 255) 128)")
    ("M07_ctrl_msb_mask127" "ctrl_msb_iff_avail" "(fx>= (fxand b 255) 128)" "(fx>= (fxand b 127) 128)")
    ("M08_clear_lsb_sub2" "mask16_clear_lsb_exact" "(fxand m# (fx- m# 1))" "(fxand m# (fx- m# 2))")
    ("M09_clear_lsb_noop" "mask16_clear_lsb_exact" "(fxand m# (fx- m# 1))" "m#")
    ("M10_del16_and_bug" "simd16_deleted_mask_exact"
      "(defmacro sw-del16-expr (av em) `(fxxor ,av ,em))" "(defmacro sw-del16-expr (av em) `(fxand ,av ,em))")
    ("M11_full16_mask_bug" "simd16_full_mask_exact"
      "(defmacro sw-full16-expr (av) `(fxxor ,av 65535))" "(defmacro sw-full16-expr (av) `(fxxor ,av 32767))")
    ("M12_h2s_pack_shift6" "h2s_pack_roundtrip_and_inc"
      "(defmacro sw-h2s-pack-expr (h2 step) `(fxor ,h2 (fxshl ,step 7)))"
      "(defmacro sw-h2s-pack-expr (h2 step) `(fxor ,h2 (fxshl ,step 6)))")
    ("M13_h2s_inc_64" "h2s_pack_roundtrip_and_inc"
      "(defmacro sw-h2s-inc-expr (h2s) `(fx+ ,h2s 128))" "(defmacro sw-h2s-inc-expr (h2s) `(fx+ ,h2s 64))")
    ("M14_next_group_linear" "triangular_probe_step_closed_form"
      "(defmacro sw-next-group-expr (g step gmask) `(fxand (fx+ ,g ,step) ,gmask))"
      "(defmacro sw-next-group-expr (g step gmask) `(fxand (fx+ ,g 1) ,gmask))")
    ("M15_max_load_100pct" "load_factor_leaves_empty" "(- cap (/ cap 8))" "cap")
    ("M16_pow2_cap_no_ceiling" "pow2_cap_valid" "((fx> need 7340032) 0)" "((fx> need 7340032) 8388608)")
    ("M17_rehash_cap_m23_ovf" "rehash_cap_leaves_growth"
      "((and (fx= cap 8388608) (fx< nlen 7340032)) 8388608)" "((and (fx= cap 8388608) (fx< nlen 7340032)) 16777216)")
    ("M18_group_base_shift5" "ctrl_group_in_bounds"
      "(defmacro sw-group-base-expr (g) `(fxshl ,g 4))" "(defmacro sw-group-base-expr (g) `(fxshl ,g 5))")
    ("M19_kv_off_plus1" "kv_off_in_bounds"
      "(defmacro sw-kv-off-expr (gmask slot) `(fxshl (fx+ (fx+ ,gmask 2) ,slot) 4))"
      "(defmacro sw-kv-off-expr (gmask slot) `(fxshl (fx+ (fx+ ,gmask 1) ,slot) 4))")
    ("M20_i64_from_u32s_shift31" "i64_u32_roundtrip"
      "(defmacro sw-i64-from-u32s-expr (lo hi) `(fxor ,lo (fxshl ,hi 32)))"
      "(defmacro sw-i64-from-u32s-expr (lo hi) `(fxor ,lo (fxshl ,hi 31)))")
    ("M21_empty_tag_129" "ctrl_sentinels_pinned" "(defmacro sw-empty-tag-expr () `128)" "(defmacro sw-empty-tag-expr () `129)")
    ("M22_ctrl_empty_200" "ctrl_sentinels_pinned" "(def CTRL-EMPTY () -> i64 (sw-empty-tag-expr))" "(def CTRL-EMPTY () -> i64 200)")
    ("M23_deleted_tag_255" "ctrl_sentinels_pinned"
      "(defmacro sw-deleted-tag-expr () `254)" "(defmacro sw-deleted-tag-expr () `255)")
    ("M24_ctrl_deleted_255" "ctrl_sentinels_pinned"
      "(def CTRL-DELETED () -> i64 (sw-deleted-tag-expr))" "(def CTRL-DELETED () -> i64 255)")
    ("M25_ctrl_off_hdr32" "ctrl_group_in_bounds" "(defmacro sw-hdr-bytes-expr () `16)" "(defmacro sw-hdr-bytes-expr () `32)")
    ("M26_val_off_4" "kv_off_in_bounds"
      "(defmacro sw-kv-val-off-expr (off) `(fx+ ,off 8))" "(defmacro sw-kv-val-off-expr (off) `(fx+ ,off 4))")
    ("M27_ctrl_msb_thresh_129" "simd16_msb_mask_exact" "(fx>= (fxand b 255) 128)" "(fx>= (fxand b 255) 129)")
    ("M28_native_val_off_12" "native_slot_layout"
      "(defmacro sw-kv-val-off-expr (off) `(fx+ ,off 8))" "(defmacro sw-kv-val-off-expr (off) `(fx+ ,off 12))"))))
