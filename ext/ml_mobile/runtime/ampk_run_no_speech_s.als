
;;; A runtime without the speech encoder. No Whisper package gets past ampk_whisper_parse_meta.
(def- ampk_exec_speech ((m (ptr RunModelBytes)) (vad i64)) -> i64 (return 4))
(def ampk_whisper_parse_meta ((m word) (tail word) (n u64) (e (ptr RunErrBytes mut))) -> u32 (return (run-report e 40 0)))
(def ampk_exec_logit_rules ((m word) (n u32)) -> u32 (return 4))
