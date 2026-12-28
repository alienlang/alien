;;; tests/touch/aot/r80_m4_mods/native_leaf.als -- What native_cases.aln needs from Typed Alien-S on AArch64.

;; Codec validators for native effects and props, which no op of the differential module can reach: fail if one does.
(def am_eff_native_validate_payload ((s i64) (n i64)) -> i64 (return (- (bit-and (+ s n) 0) 1)))
(def am_ascii_id_valid ((s i64) (n i64) (max i64)) -> i64 (return (bit-and (+ s (+ n max)) 0)))
(def am_bytes_have_nul ((s i64) (n i64)) -> i64 (return (+ (bit-and (+ s n) 0) 1)))

;; Make a page that holds instructions executable (mprotect with PROT_READ | PROT_EXEC).
(def r80_seal_code ((page i64) (n i64)) -> i64 (return (linux-syscall 226 page n 5)))

;; Next xorshift64 word of the seed at s, cut to a signed 59-bit integer.
(def r80_random_i59 ((s (slice u8 mut))) -> i64
  (let ((x i64 (load-u64 s 0)))
    (set! x (bit-xor x (shl x 13)))
    (set! x (bit-xor x (shr x 7)))
    (set! x (bit-xor x (shl x 17)))
    (put-u64! s 0 x)
    (return (- (bit-and x 0x7ffffffffffffff) 0x400000000000000))))
