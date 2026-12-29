;;; tests/ml/ffi/host_leaves/w103_pure_drivers/c8b_shlib_probe.als
;;; Pure Typed Alien-S shared-library probe for Wave C8B Gate 2b (zero embedded C).
;;; Exports probe_public calling one hidden leaf from each C8B object.

(extern-leaf c8b_c1d_smem_bk "c8b_c1d_smem_bk" ((a i64) (b i64) (c i64) (d i64)) -> i64)
(extern-leaf c8b_tts_mega_table_plan "c8b_tts_mega_table_plan" ((a i64) (b i64) (c i64)) -> i64)
(extern-leaf c8b_om_audio_pos_ninc "c8b_om_audio_pos_ninc" ((a i64)) -> i64)

;; Public probe entrypoint verifying hidden C8B leaves resolve internally without leaking.
(def probe_public ((x i64)) -> i64
  (let ((a i64 (call-leaf c8b_c1d_smem_bk 0 1 1 16))
        (b i64 (call-leaf c8b_tts_mega_table_plan 4 0 8))
        (c i64 (call-leaf c8b_om_audio_pos_ninc x)))
    (return (+ (+ a b) c))))
