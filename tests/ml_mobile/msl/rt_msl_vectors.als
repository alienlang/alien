;;; Standalone trace-normal FTZ KV rows for the host and MSL emulator tests.

;; Fill one trace-normal KV row: K = +-(2 + (7*pos + 3*j + q8)%16)/32 and V = -+(2 + (5*pos + 11*j + 1)%16)/32,
;; both signed by the parity of pos + j, or return 0 on short slices.
(def ampk_mtl_e11_ftz_kv_row ((pos i64) (q8 i64) (kv (slice u8 mut)) (vv (slice u8 mut))) -> i64
  (if (or (< (len kv) 128) (< (len vv) 128)) (return 0))
  (let ((j i64 0) (off i64 0))
    (while (and (< j 32) (>= off 0) (< off 128) (<= (+ off 4) (len kv)) (<= (+ off 4) (len vv)))
      (let* ((odd i64 (+ pos j))
             (a i64 (+ 2 (bit-and (+ (+ (* pos 7) (* j 3)) q8) 15))) (za i64 (clz a))
             (b i64 (+ 2 (bit-and (+ (+ (* pos 5) (* j 11)) 1) 15))) (zb i64 (clz b)))
        (put-u32! kv off (bit-and 4294967295
                           (bit-or (shl odd 31) (+ (shl (- 184 za) 23) (shl a (- za 40))))))
        (put-u32! vv off (bit-and 4294967295
                           (bit-or (shl (+ odd 1) 31) (+ (shl (- 184 zb) 23) (shl b (- zb 40)))))))
      (set! j (+ j 1)) (set! off (+ off 4))))
  (return 1))
