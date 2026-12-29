;;; Freestanding Typed Alien-S AArch64 NEON 18-kernel differential oracle.
;;; Build with --target aarch64-linux --alien-s --hidden -O2 --verify-ir --allow-syscall
;;; and --embed-blob a64_neon_offs=<layout offsets>. The Alien entry emitter supplies the
;;; raw ABI observations in cmd[9..13]: callee-save difference, then actual and hostile FPCR/FPSR.

;; Check low 32 bits of return value `got` against `want`.
(def- rc_eq ((got i64) (want i64)) -> i64
  (return (if (= (bit-and got 4294967295) (bit-and want 4294967295)) 1 0)))

;; Pack high and low 32-bit words into a 64-bit IEEE double bit pattern.
(def- u64_hl ((hi i64) (lo i64)) -> i64
  (return (bit-or (shl hi 32) (bit-and lo 4294967295))))

;; Canonicalize 32-bit IEEE float bits (`NaN -> 0x7FC00000`).
(def- canon32 ((u i64)) -> i64
  (return (if (> (bit-and u 2147483647) 2139095040) 2143289344 (bit-and u 4294967295))))

;; Emit `digits` lowercase hex characters of `val` into `ws` at `pos`, returning `pos + digits`.
(def- fmt_hex ((ws (slice u8 mut)) (pos i64) (val i64) (digits i64)) -> i64
  (let ((i i64 (- digits 1)) (v i64 val))
    (while (>= i 0)
      (let* ((d i64 (bit-and v 15)) (ch i64 (if (< d 10) (+ 48 d) (+ 87 d))))
        (put! ws (+ pos i) ch) (set! v (shr v 4)) (set! i (- i 1))))
    (return (+ pos digits))))

;; Emit space + 8-hex word `u` into `ws` at `pos`.
(def- fmt_sp_h32 ((ws (slice u8 mut)) (pos i64) (u i64)) -> i64
  (put! ws pos 32) (return (call-leaf fmt_hex ws (+ pos 1) (bit-and u 4294967295) 8)))

;; Emit space + 16-hex word `v64` into `ws` at `pos`.
(def- fmt_sp_h64 ((ws (slice u8 mut)) (pos i64) (v64 i64)) -> i64
  (put! ws pos 32)
  (let ((p1 i64 (call-leaf fmt_hex ws (+ pos 1) (bit-and (shr v64 32) 4294967295) 8)))
    (return (call-leaf fmt_hex ws p1 (bit-and v64 4294967295) 8))))

;; Emit space + canonicalized 64-bit float hex from `sl[off..off+8)` into `ws` at `pos`.
(def- fmt_sp_c64 ((ws (slice u8 mut)) (pos i64) (sl (slice u8)) (off i64)) -> i64
  (let* ((lo i64 (load-u32 sl off)) (hi i64 (load-u32 sl (+ off 4)))
         (nan i64 (if (and (= (bit-and hi 2146435072) 2146435072)
                           (or (!= (bit-and hi 1048575) 0) (!= lo 0))) 1 0))
         (v i64 (call-leaf u64_hl (if (= nan 1) 2146959360 hi) (if (= nan 1) 0 lo))))
    (return (call-leaf fmt_sp_h64 ws pos v))))

;; Write little-endian ASCII tag bytes (`w0`, `w1`, length `tlen`) at `ws[pos..]`.
(def- put_tag ((ws (slice u8 mut)) (pos i64) (w0 i64) (w1 i64) (tlen i64)) -> i64
  (let ((i i64 0))
    (while (< i tlen)
      (let* ((w i64 (if (< i 8) w0 w1)) (sh i64 (shl (if (< i 8) i (- i 8)) 3)))
        (put! ws (+ pos i) (bit-and (shr w sh) 255)))
      (set! i (+ i 1)))
    (return (+ pos tlen))))

;; Format `"TAG h0 h1 ...\n"` for `n` f32 words at `ws[src_off..]` starting at `ws[pos..]`.
(def- fmt_f32_line ((ws (slice u8 mut)) (pos i64) (tag_w0 i64) (tlen_n i64) (src_off i64)) -> i64
  (let* ((tlen i64 (bit-and tlen_n 255)) (n i64 (shr tlen_n 8))
         (p i64 (call-leaf put_tag ws pos tag_w0 0 tlen)) (i i64 0))
    (while (< i n)
      (set! p (call-leaf fmt_sp_h32 ws p (load-u32 ws (+ src_off (shl i 2)))))
      (set! i (+ i 1)))
    (put! ws p 10)
    (return (+ p 1))))

;; Format 32-element chunked lines `"TAG0000 h0...\n"` for `n` f32 words at `ws[src_off..]` into `ws[32768..]`.
(def- fmt_f32_chunks ((ws (slice u8 mut)) (tag_w0 i64) (tlen i64) (src_off i64) (n i64)) -> i64
  (let ((p i64 32768) (off i64 0))
    (while (< off n)
      (let* ((rem i64 (- n off)) (cnt i64 (if (< rem 32) rem 32)) (i i64 0))
        (set! p (call-leaf put_tag ws p tag_w0 0 tlen))
        (set! p (call-leaf fmt_hex ws p off 4))
        (while (< i cnt)
          (set! p (call-leaf fmt_sp_h32 ws p (load-u32 ws (+ src_off (shl (+ off i) 2)))))
          (set! i (+ i 1)))
        (put! ws p 10) (set! p (+ p 1)) (set! off (+ off 32))))
    (return (- p 32768))))

;; Return exact f32 bit pattern for `((m % 16) - 7.5) * 0.1`.
(def- clean16_bits ((m i64)) -> i64
  (let ((k i64 (bit-and m 15)))
    (if (= k 0) (return 3208642560)) (if (= k 1) (return 3206964838))
    (if (= k 2) (return 3205287117)) (if (= k 3) (return 3202770534))
    (if (= k 4) (return 3199415091)) (if (= k 5) (return 3196059648))
    (if (= k 6) (return 3189348762)) (if (= k 7) (return 3175926989))
    (if (= k 8) (return 1028443341)) (if (= k 9) (return 1041865114))
    (if (= k 10) (return 1048576000)) (if (= k 11) (return 1051931443))
    (if (= k 12) (return 1055286886)) (if (= k 13) (return 1057803469))
    (if (= k 14) (return 1059481190)) (return 1061158912)))

;; Fill `n` deterministic `fill_clean` f32 values at `ws[dst_off..]` with seed `off`.
(def- fill_clean ((ws (slice u8 mut)) (dst_off i64) (n i64) (off i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (put-u32! ws (+ dst_off (shl i 2)) (call-leaf clean16_bits (+ (* (+ i off) 5) 1)))
      (set! i (+ i 1)))
    (return 0)))

;; Emit one `struct adsp_event` (24B) at `ws[off..]`: `kfg = kind|(flags<<16)|(grp<<32)`, `tw = tgt|(when<<32)`.
(def- put_ev ((ws (slice u8 mut)) (off i64) (kfg i64) (tw i64) (v64 i64)) -> i64
  (put-u16! ws off (bit-and kfg 65535))
  (put-u16! ws (+ off 2) (bit-and (shr kfg 16) 65535))
  (put-u32! ws (+ off 4) (bit-and tw 4294967295))
  (put-u32! ws (+ off 8) (bit-and (shr tw 32) 4294967295))
  (put-u32! ws (+ off 12) (bit-and (shr kfg 32) 4294967295))
  (put-u64! ws (+ off 16) v64)
  (return 0))

;; Write 6-record `EV_BANK` header + 5 zeroed members at `ws[off..]` for `when` and `btgt=0`.
(def- init_bank6 ((ws (slice u8 mut)) (off i64) (when i64)) -> i64
  (let ((w32 i64 (shl (bit-and when 4294967295) 32)) (i i64 0) (d i64 0))
    (set! d (call-leaf put_ev ws off (bit-or 65539 (shl 6 32)) w32 0))
    (while (< i 5)
      (set! d (call-leaf put_ev ws (+ off (* (+ i 1) 24)) 131076 (bit-or i w32) 0))
      (set! i (+ i 1)))
    (return d)))

;; Emit a `CALL` command (`op_fn_code = op | (fn << 8) | (code << 24)`).
(def- emit_call ((cmd (ptr u64 mut)) (op_fn_code i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64)) -> i64
  (ptr-put-u64! cmd 1 (bit-and (shr op_fn_code 8) 65535))
  (ptr-put-u64! cmd 2 a0) (ptr-put-u64! cmd 3 a1)
  (ptr-put-u64! cmd 4 a2) (ptr-put-u64! cmd 5 a3)
  (ptr-put-u64! cmd 7 (shr op_fn_code 24))
  (ptr-put-u64! cmd 9 0) (ptr-put-u64! cmd 10 0) (ptr-put-u64! cmd 11 0)
  (ptr-put-u64! cmd 12 0) (ptr-put-u64! cmd 13 0)
  (return (bit-and op_fn_code 255)))

;; Emit a `WRITE` command for `ws[32768..32768+n)`.
(def- emit_write ((cmd (ptr u64 mut)) (base i64) (n i64)) -> i64
  (ptr-put-u64! cmd 1 (+ base 32768)) (ptr-put-u64! cmd 2 n) (return 1))

;; Emit a `FAIL` command formatting `"A64_NEON_FAIL <hex4>\n"` and exiting with `code`.
(def- emit_fail ((ws (slice u8 mut)) (cmd (ptr u64 mut)) (base i64) (code i64)) -> i64
  (let* ((p0 i64 (call-leaf put_tag ws 32768 5642805061025543745 35512018617951 14)) ;; "A64_NEON_FAIL "
         (p1 i64 (call-leaf fmt_hex ws p0 code 4)))
    (put! ws p1 10)
    (ptr-put-u64! cmd 1 (+ base 32768)) (ptr-put-u64! cmd 2 (- (+ p1 1) 32768)) (ptr-put-u64! cmd 3 code)
    (return -1)))

;; Initialize shared audio signals, pointer arrays, and static tables in `ws`.
(def- init_common ((ws (slice u8 mut)) (base i64)) -> i64
  (let ((d i64 0) (i i64 0))
    (set! d (call-leaf fill_clean ws 4096 64 0)) (set! d (call-leaf fill_clean ws 4352 64 5))
    (set! d (call-leaf fill_clean ws 4608 64 2)) (set! d (call-leaf fill_clean ws 4864 64 7))
    (put-u64! ws 3072 (+ base 4096)) (put-u64! ws 3080 (+ base 4352))
    (put-u64! ws 3088 (+ base 4608)) (put-u64! ws 3096 (+ base 4864))
    (put-u64! ws 3104 (+ base 5120)) (put-u64! ws 3112 (+ base 5376))
    (put-u64! ws 3120 (+ base 4096)) (put-u64! ws 3128 (+ base 4352))
    (put-u64! ws 3136 (+ base 4096)) (put-u64! ws 3144 (+ base 5120))
    ;; Interleaved 8 frames of 4 channels into iin@5760
    (while (< i 8)
      (let ((o i64 (+ 5760 (shl i 4))) (k i64 (shl i 2)))
        (put-u32! ws o (load-u32 ws (+ 4096 k))) (put-u32! ws (+ o 4) (load-u32 ws (+ 4352 k)))
        (put-u32! ws (+ o 8) (load-u32 ws (+ 4608 k))) (put-u32! ws (+ o 12) (load-u32 ws (+ 4864 k))))
      (set! i (+ i 1)))
    ;; Split pointers: si0@3152, so0@3184, si1@3200, so1@3232, si2@3248, so2@3280
    (put-u64! ws 3152 (+ base 4096)) (put-u64! ws 3160 (+ base 4352))
    (put-u64! ws 3168 (+ base 4608)) (put-u64! ws 3176 (+ base 4864))
    (put-u64! ws 3184 (+ base 5632)) (put-u64! ws 3192 (+ base 5696))
    (put-u64! ws 3200 (+ base 4116)) (put-u64! ws 3208 (+ base 4372))
    (put-u64! ws 3216 (+ base 4628)) (put-u64! ws 3224 (+ base 4884))
    (put-u64! ws 3232 (+ base 5652)) (put-u64! ws 3240 (+ base 5716))
    (put-u64! ws 3248 (+ base 4128)) (put-u64! ws 3256 (+ base 4384))
    (put-u64! ws 3264 (+ base 4640)) (put-u64! ws 3272 (+ base 4896))
    (put-u64! ws 3280 (+ base 5664)) (put-u64! ws 3288 (+ base 5728))
    ;; gmev(3)@512, bad_ev(1)@584, wrev(5)@608, fill8(8)@728
    (set! d (call-leaf put_ev ws 512 (bit-or 65538 (shl 3 32)) (shl 6 32) 0))
    (set! d (call-leaf put_ev ws 536 131073 (shl 6 32) (call-leaf u64_hl 1073217536 0)))
    (set! d (call-leaf put_ev ws 560 131073 (bit-or 1 (shl 6 32)) (call-leaf u64_hl 1070596096 0)))
    (set! d (call-leaf put_ev ws 584 2 0 0))
    (set! d (call-leaf put_ev ws 608 (bit-or 65538 (shl 3 32)) (shl 2 32) 0))
    (set! d (call-leaf put_ev ws 632 131073 (shl 2 32) (call-leaf u64_hl 1073217536 0)))
    (set! d (call-leaf put_ev ws 656 131073 (bit-or 1 (shl 2 32)) (call-leaf u64_hl 1070596096 0)))
    (set! d (call-leaf put_ev ws 680 1 (shl 2 32) (call-leaf u64_hl 1073217536 0)))
    (set! d (call-leaf put_ev ws 704 1 (bit-or 1 (shl 2 32)) (call-leaf u64_hl 1070596096 0)))
    (set! i 0)
    (while (< i 8)
      (set! d (call-leaf put_ev ws (+ 728 (* i 24)) 1 (shl (+ 100 i) 32) (call-leaf u64_hl 1072693248 0)))
      (set! i (+ i 1)))
    (return d)))

;; Verify `n` u32 words at `sl[off..]` are all zero; returns 1 if all zero else 0.
(def- all_zero_u32 ((sl (slice u8)) (off i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (if (!= (load-u32 sl (+ off (shl i 2))) 0) (return 0)) (set! i (+ i 1)))
    (return 1)))

;; Verify `n` u32 words at `ws[a..]` equal `ws[b..]`; returns 1 if equal else 0.
(def- eq_ws_u32 ((ws (slice u8)) (a i64) (b i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (if (!= (load-u32 ws (+ a (shl i 2))) (load-u32 ws (+ b (shl i 2)))) (return 0)) (set! i (+ i 1)))
    (return 1)))

;; Kernel 1 (`gain_mix`): steps 0..29 (metadata, error-path sentinels, hostile FPCR/FPSR, split, wrap, ring-full).
(def- step_gm_a ((ws (slice u8 mut)) (sl (slice u8 mut)) (cmd (ptr u64 mut)) (st i64)) -> i64
  (let ((base i64 (ptr-load-u64 cmd 0)) (last i64 (ptr-load-u64 cmd 8)) (s i64 (load-u64 ws 264)))
    (ptr-put-u64! cmd 6 0)
    (if (= st 0) (let ((d i64 (call-leaf init_common ws base))) (return (call-leaf emit_call cmd (bit-or 3 (shl 10 24)) (* d 0) 0 0 0))))
    (if (= st 1) (progn (if (= (call-leaf rc_eq last 1) 0) (return (call-leaf emit_fail ws cmd base 10)))
                        (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 1 8) (shl 11 24))) 0 0 0 0))))
    (if (= st 2) (progn (if (= (call-leaf rc_eq last 4) 0) (return (call-leaf emit_fail ws cmd base 11)))
                        (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 2 8) (shl 11 24))) 0 0 0 0))))
    (if (= st 3) (progn (if (= (call-leaf rc_eq last 2) 0) (return (call-leaf emit_fail ws cmd base 11)))
                        (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 3 8) (shl 12 24))) 0 0 0 0))))
    (if (= st 4) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 5) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 12))) (put-u64! ws 264 last)
                        (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 4 8) (shl 13 24))) (+ last 4) 48000 0 0))))
    (if (= st 6) (progn (if (= (call-leaf rc_eq last -1) 0) (return (call-leaf emit_fail ws cmd base 14)))
                        (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 4 8) (shl 15 24))) s 12345 0 0))))
    (if (= st 7) (progn (if (= (call-leaf rc_eq last -2) 0) (return (call-leaf emit_fail ws cmd base 16)))
                        (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 5 8) (shl 17 24))) s 0 0 0))))
    (if (= st 8) (progn (if (= (call-leaf rc_eq last -1) 0) (return (call-leaf emit_fail ws cmd base 18)))
                        (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 4 8) (shl 19 24))) s 48000 0 0))))
    (if (= st 9) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 20)))
                        (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 5 8) (shl 21 24))) s 0 0 0))))
    (if (= st 10) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 22)))
                         (ptr-put-u64! cmd 6 (call-leaf u64_hl 1072693248 0))
                         (return (call-leaf emit_call cmd (bit-or 4 (bit-or (shl 6 8) (shl 23 24))) s (call-leaf u64_hl 3735928559 99) 0 0))))
    (if (= st 11) (progn (if (= (call-leaf rc_eq last -2) 0) (return (call-leaf emit_fail ws cmd base 24)))
                         (ptr-put-u64! cmd 6 (call-leaf u64_hl 1072168960 0))
                         (return (call-leaf emit_call cmd (bit-or 4 (bit-or (shl 6 8) (shl 25 24))) s (call-leaf u64_hl 3735928559 0) 0 0))))
    (if (= st 12) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 26)))
                         (return (call-leaf emit_call cmd (bit-or 4 (bit-or (shl 10 8) (shl 27 24))) s (+ base 3072) (+ base 3104) 9999))))
    (if (= st 13) (progn (if (= (call-leaf rc_eq last -2) 0) (return (call-leaf emit_fail ws cmd base 28)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 9 8) (shl 29 24))) s (+ base 512) 3 0))))
    (if (= st 14) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 30)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 9 8) (shl 31 24))) s (+ base 584) 1 0))))
    (if (= st 15) (progn (if (= (call-leaf rc_eq last -4) 0) (return (call-leaf emit_fail ws cmd base 32)))
                         (return (call-leaf emit_call cmd (bit-or 4 (bit-or (shl 10 8) (shl 33 24))) s (+ base 3072) (+ base 3104) 16))))
    (if (= st 16) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 34)))
                         (if (!= (load-u64 sl (load-u64 ws 40)) 1) (return (call-leaf emit_fail ws cmd base 340)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 12 8) (shl 35 24))) s (+ base 260) 0 0))))
    (if (= st 17) (progn (if (or (= (call-leaf rc_eq last 0) 0) (!= (load-u32 ws 260) 16))
                           (return (call-leaf emit_fail ws cmd base 36)))
                         (let* ((p1 i64 (call-leaf fmt_f32_line ws 32768 1281314119 (bit-or 4 (shl 16 8)) 5120))
                                (p2 i64 (call-leaf fmt_f32_line ws p1 1381977415 (bit-or 4 (shl 16 8)) 5376)))
                           (return (call-leaf emit_write cmd base (- p2 32768))))))
    (if (= st 18) (return (call-leaf emit_call cmd (bit-or 4 (bit-or (shl 11 8) (shl 37 24))) s (+ base 5760) (+ base 5888) 8)))
    (if (= st 19) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 38)))
                         (let ((p1 i64 (call-leaf fmt_f32_line ws 32768 92695215164743 (bit-or 6 (shl 16 8)) 5888)))
                           (return (call-leaf emit_write cmd base (- p1 32768))))))
    (if (= st 20) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 4 8) (shl 101 24))) s 48000 0 0)))
    (if (= st 21) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 102)))
                         (ptr-put-u64! cmd 6 (call-leaf u64_hl 1072168960 0))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 6 8) (shl 103 24))) s 0 0 0))))
    (if (= st 22) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 104)))
                         (put-u32! sl 128 4294967292) (put-u32! sl 256 4294967292) (put-u32! sl 260 4294967292)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 9 8) (shl 105 24))) s (+ base 608) 5 0))))
    (if (= st 23) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 106)))
                         (if (!= (load-u32 sl 128) 1) (return (call-leaf emit_fail ws cmd base 1060)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 10 8) (shl 107 24))) s (+ base 3152) (+ base 3184) 5))))
    (if (= st 24) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 108)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 10 8) (shl 109 24))) s (+ base 3200) (+ base 3232) 3))))
    (if (= st 25) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 110)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 10 8) (shl 111 24))) s (+ base 3248) (+ base 3280) 8))))
    (if (= st 26) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 112)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 12 8) (shl 113 24))) s (+ base 260) 0 0))))
    (if (= st 27) (progn (if (or (= (call-leaf rc_eq last 0) 0) (!= (load-u32 ws 260) 12)) (return (call-leaf emit_fail ws cmd base 114)))
                         (if (!= (load-u32 sl 256) 1) (return (call-leaf emit_fail ws cmd base 1140)))
                         (if (or (= (call-leaf eq_ws_u32 ws 5632 5120 16) 0) (= (call-leaf eq_ws_u32 ws 5696 5376 16) 0))
                           (return (call-leaf emit_fail ws cmd base 115)))
                         (put-u32! ws 272 0)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 4 8) (shl 116 24))) s 48000 0 0))))
    (if (= st 28) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 119)))
                         (let ((sub i64 (load-u32 ws 272)))
                           (if (< sub 8)
                             (progn (put-u32! ws 272 (+ sub 1)) (put-u32! ws 256 28)
                                    (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 9 8) (shl 118 24))) s (+ base 728) 8 0)))
                             (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 9 8) (shl 120 24))) s (+ base 728) 1 0))))))
    (if (= (call-leaf rc_eq last -3) 0) (return (call-leaf emit_fail ws cmd base 121)))
    (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 16 8) (shl 40 24))) 0 0 0 0))))

;; Prepare `biquad8` events, bad_bk, 140-frame inputs, and pointer arrays in `ws`.
(def- prep_bq_and_w1 ((ws (slice u8 mut)) (base i64)) -> i64
  (let ((i i64 0) (d i64 0))
    (while (< i 40) (put-u64! ws (+ 1024 (shl i 3)) 0) (set! i (+ i 1)))
    (put-u64! ws 1024 (call-leaf u64_hl 1071644672 0)) (put-u64! ws 1056 (call-leaf u64_hl 1073217536 0))
    (set! d (call-leaf init_bank6 ws 512 10))
    (put-u64! ws 552 (call-leaf u64_hl 1071644672 0)) (put-u64! ws 648 (call-leaf u64_hl 1073217536 0))
    (set! d (call-leaf init_bank6 ws 656 70)) (put-u64! ws 696 (call-leaf u64_hl 1071644672 0))
    (set! d (call-leaf init_bank6 ws 800 80)) (put-u64! ws 840 (call-leaf u64_hl 1070596096 0))
    (set! d (call-leaf fill_clean ws 6144 140 1)) (set! d (call-leaf fill_clean ws 6720 140 9))
    (put-u64! ws 3296 (+ base 6144)) (put-u64! ws 3304 (+ base 6720))
    (put-u64! ws 3312 (+ base 7296)) (put-u64! ws 3320 (+ base 7872))
    (put-u64! ws 3328 (+ base 6424)) (put-u64! ws 3336 (+ base 7000))
    (put-u64! ws 3344 (+ base 7576)) (put-u64! ws 3352 (+ base 8152))
    ;; svev @ 944, xfev @ 1504, lhev @ 1648, xfs_ev @ 1672
    (set! d (call-leaf put_ev ws 944 1 (shl 10 32) (call-leaf u64_hl 1071015526 1717986918)))
    (set! d (call-leaf init_bank6 ws 1504 6))
    (put-u64! ws 1544 (call-leaf u64_hl 1070596096 0)) (put-u64! ws 1568 (call-leaf u64_hl 1070596096 0))
    (put-u64! ws 1616 (call-leaf u64_hl 3218289459 858993459)) (put-u64! ws 1640 (call-leaf u64_hl 1069128089 2576980378))
    (set! d (call-leaf put_ev ws 1648 1 (bit-or 1 (shl 6 32)) (call-leaf u64_hl 1072955392 0)))
    (set! d (call-leaf put_ev ws 1672 (bit-or 65539 (shl 2 32)) (shl 2 32) 0))
    (set! d (call-leaf put_ev ws 1696 131076 (shl 2 32) 0))
    ;; tbl8 @ 1408, ed_bk @ 1440
    (put-u32! ws 1408 1048576000) (put-u32! ws 1412 1056964608) (put-u32! ws 1416 1061158912) (put-u32! ws 1420 1065353216)
    (put-u32! ws 1424 1067450368) (put-u32! ws 1428 1069547520) (put-u32! ws 1432 1071644672) (put-u32! ws 1436 1073741824)
    (put-u64! ws 1440 (call-leaf u64_hl 1072168960 0)) (put-u64! ws 1448 (call-leaf u64_hl 1070596096 0))
    (return d)))

;; Kernels 2..6 (`biquad8`, `svf16`, `delay`, `ops_f`, `synth64`): steps 30..56.
(def- step_k2_k6 ((ws (slice u8 mut)) (sl (slice u8 mut)) (cmd (ptr u64 mut)) (st i64)) -> i64
  (let ((base i64 (ptr-load-u64 cmd 0)) (last i64 (ptr-load-u64 cmd 8)) (s i64 (load-u64 ws 264)))
    (ptr-put-u64! cmd 6 0)
    (if (= st 30) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 31) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 41))) (put-u64! ws 264 last)
                         (let ((d i64 (call-leaf prep_bq_and_w1 ws base)))
                           (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 17 8) (shl 40 24))) last (+ 48000 (* d 0)) 0 0)))))
    (if (= st 32) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 41)))
                         (return (call-leaf emit_call cmd (bit-or 4 (bit-or (shl 21 8) (shl 42 24))) s 0 (+ base 1024) 40))))
    (if (= st 33) (progn (if (= (call-leaf rc_eq last -5) 0) (return (call-leaf emit_fail ws cmd base 43)))
                         (if (= (call-leaf all_zero_u32 sl (load-u64 ws 56) 40) 0) (return (call-leaf emit_fail ws cmd base 430)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 22 8) (shl 431 24))) s (+ base 512) 6 0))))
    (if (= st 34) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 432)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 22 8) (shl 44 24))) s (+ base 656) 6 0))))
    (if (= st 35) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 45)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 22 8) (shl 46 24))) s (+ base 800) 6 0))))
    (if (= st 36) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 47)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 23 8) (shl 48 24))) s (+ base 3296) (+ base 3312) 70))))
    (if (= st 37) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 49)))
                         (if (!= (load-u64 sl (+ (load-u64 ws 48) 24)) 1) (return (call-leaf emit_fail ws cmd base 490)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 23 8) (shl 50 24))) s (+ base 3328) (+ base 3344) 70))))
    (if (= st 38) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 51)))
                         (let* ((p1 i64 (call-leaf fmt_f32_line ws 32768 1281315138 (bit-or 4 (shl 32 8)) 7728))
                                (p2 i64 (call-leaf fmt_f32_line ws p1 1381978434 (bit-or 4 (shl 32 8)) 8304)))
                           (return (call-leaf emit_write cmd base (- p2 32768))))))
    (if (= st 39) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 29 8) (shl 52 24))) 0 0 0 0)))
    (if (= st 40) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 41) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 53))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 30 8) (shl 52 24))) last 48000 0 0))))
    (if (= st 42) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 53)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 35 8) (shl 54 24))) s (+ base 944) 1 0))))
    (if (= st 43) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 55)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 36 8) (shl 56 24))) s (+ base 3136) (+ base 3144) 32))))
    (if (= st 44) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 57)))
                         (let ((p1 i64 (call-leaf fmt_f32_line ws 32768 1331648083 (bit-or 4 (shl 32 8)) 5120)))
                           (return (call-leaf emit_write cmd base (- p1 32768))))))
    (if (= st 45) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 42 8) (shl 58 24))) 0 0 0 0)))
    (if (= st 46) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 47) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 59))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 43 8) (shl 58 24))) last 48000 0 0))))
    (if (= st 48) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 59)))
                         (ptr-put-u64! cmd 6 (call-leaf u64_hl 1075183616 0))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 45 8) (shl 59 24))) s 0 0 0))))
    (if (= st 49) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 59)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 49 8) (shl 60 24))) s (+ base 3120) (+ base 3104) 32))))
    (if (= st 50) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 61)))
                         (let* ((p1 i64 (call-leaf fmt_f32_line ws 32768 1281313860 (bit-or 4 (shl 32 8)) 5120))
                                (p2 i64 (call-leaf fmt_f32_line ws p1 1381977156 (bit-or 4 (shl 32 8)) 5376)))
                           (return (call-leaf emit_write cmd base (- p2 32768))))))
    (if (= st 51) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 55 8) (shl 62 24))) 0 0 0 0)))
    (if (= st 52) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 53) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 63))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 56 8) (shl 62 24))) last 48000 0 0))))
    (if (= st 54) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 63)))
                         (let ((d i64 (call-leaf fill_clean ws 5632 16 2)))
                           (put-u32! ws 5644 2143363909) (put-u32! ws 5648 2139095040) (put-u32! ws 5652 1)
                           (put-u64! ws 3152 (+ base 5632))
                           (return (call-leaf emit_call cmd (bit-or 4 (bit-or (shl 62 8) (shl 64 24))) s (+ base 3152) (+ base 3144) (+ 16 (* d 0)))))))
    (if (= st 55) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 65)))
                         (let* ((p1 i64 (call-leaf fmt_f32_line ws 32768 340901711951 (bit-or 5 (shl 16 8)) 5120))
                                (p2 i64 (call-leaf put_tag ws p1 92717058314319 0 6)) ;; "OPS_ST"
                                (p3 i64 (call-leaf fmt_sp_h32 ws p2 (call-leaf canon32 (load-u32 sl (load-u64 ws 0)))))
                                (p4 i64 (call-leaf fmt_sp_c64 ws p3 sl (load-u64 ws 8)))
                                (p5 i64 (call-leaf fmt_sp_h32 ws p4 (load-u32 sl (load-u64 ws 16))))
                                (p6 i64 (call-leaf fmt_sp_h32 ws p5 (load-u32 sl (+ (load-u64 ws 16) 12))))
                                (p7 i64 (call-leaf fmt_sp_h64 ws p6 (load-u64 sl (load-u64 ws 24))))
                                (p8 i64 (call-leaf fmt_sp_h32 ws p7 (load-u32 sl (load-u64 ws 32))))
                               (p9 i64 (call-leaf fmt_sp_h32 ws p8 (load-u32 sl (load-u64 ws 112))))
                               (p10 i64 (call-leaf fmt_sp_h64 ws p9 (load-u64 sl (+ (load-u64 ws 120) 8)))))
                           (let ((p i64 p10) (i i64 1))
                             ;; Raw bits of every remaining mx_fv lane, then every mx_dv lane but 1.
                             (while (< i 32)
                               (set! p (call-leaf fmt_sp_h32 ws p (load-u32 sl (+ (load-u64 ws 112) (shl i 2)))))
                               (set! i (+ i 1)))
                             (set! p (call-leaf fmt_sp_h64 ws p (load-u64 sl (load-u64 ws 120))))
                             (set! i 2)
                             (while (< i 16)
                               (set! p (call-leaf fmt_sp_h64 ws p (load-u64 sl (+ (load-u64 ws 120) (shl i 3)))))
                               (set! i (+ i 1)))
                             (put! ws p 10) (return (call-leaf emit_write cmd base (- (+ p 1) 32768)))))))
    (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 68 8) (shl 66 24))) 0 0 0 0))))

;; Kernels 6..12 (`synth64`, `comp_lim`, `xf_fb`, `ping_pong`, `core_chain`, `licm_hyg`, `edge_f`): steps 57..93.
(def- step_k6_k12 ((ws (slice u8 mut)) (sl (slice u8 mut)) (cmd (ptr u64 mut)) (st i64)) -> i64
  (let ((base i64 (ptr-load-u64 cmd 0)) (last i64 (ptr-load-u64 cmd 8)) (s i64 (load-u64 ws 264)))
    (ptr-put-u64! cmd 6 0)
    (if (= st 57) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 58) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 67))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 69 8) (shl 66 24))) last 48000 0 0))))
    (if (= st 59) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 67)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 75 8) (shl 68 24))) s 0 (+ base 3104) 32))))
    (if (= st 60) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 69)))
                         (let* ((p1 i64 (call-leaf fmt_f32_line ws 32768 1281307479 (bit-or 4 (shl 32 8)) 5120))
                                (p2 i64 (call-leaf fmt_f32_line ws p1 1381970775 (bit-or 4 (shl 32 8)) 5376)))
                           (return (call-leaf emit_write cmd base (- p2 32768))))))
    (if (= st 61) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 81 8) (shl 70 24))) 0 0 0 0)))
    (if (= st 62) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 63) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 71))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 82 8) (shl 70 24))) last 48000 0 0))))
    (if (= st 64) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 71)))
                         (let ((d i64 (call-leaf fill_clean ws 6144 64 0)) (d2 i64 (call-leaf fill_clean ws 6400 64 3)))
                           (put-u32! ws 6176 2139095039) (put-u32! ws 6436 2139095040)
                           (put-u64! ws 3152 (+ base 6144)) (put-u64! ws 3160 (+ base 6400))
                           (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 88 8) (shl 72 24))) s (+ base 3152) (+ base 3104) (+ 64 (* (+ d d2) 0)))))))
    (if (= st 65) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 73)))
                         (let* ((p1 i64 (call-leaf fmt_f32_line ws 32768 1281308247 (bit-or 4 (shl 32 8)) 5248))
                                (p2 i64 (call-leaf fmt_f32_line ws p1 1381971543 (bit-or 4 (shl 32 8)) 5504)))
                           (return (call-leaf emit_write cmd base (- p2 32768))))))
    (if (= st 66) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 94 8) (shl 74 24))) 0 0 0 0)))
    (if (= st 67) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 68) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 75))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 95 8) (shl 74 24))) last 48000 0 0))))
    (if (= st 69) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 75)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 100 8) (shl 76 24))) s (+ base 1504) 6 0))))
    (if (= st 70) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 77)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 101 8) (shl 78 24))) s (+ base 3136) (+ base 3144) 24))))
    (if (= st 71) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 79)))
                         (let ((p1 i64 (call-leaf fmt_f32_line ws 32768 1331643992 (bit-or 4 (shl 24 8)) 5120)))
                           (return (call-leaf emit_write cmd base (- p1 32768))))))
    (if (= st 72) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 107 8) (shl 80 24))) 0 0 0 0)))
    (if (= st 73) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 74) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 81))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 108 8) (shl 80 24))) last 48000 0 0))))
    (if (= st 75) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 81)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 114 8) (shl 82 24))) s (+ base 3120) (+ base 3104) 24))))
    (if (= st 76) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 83)))
                         (let* ((p1 i64 (call-leaf fmt_f32_line ws 32768 1281314896 (bit-or 4 (shl 24 8)) 5120))
                                (p2 i64 (call-leaf fmt_f32_line ws p1 1381978192 (bit-or 4 (shl 24 8)) 5376)))
                           (return (call-leaf emit_write cmd base (- p2 32768))))))
    (if (= st 77) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 120 8) (shl 84 24))) 0 0 0 0)))
    (if (= st 78) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 79) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 85))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 4 (bit-or (shl 121 8) (shl 84 24))) last 48000 0 0))))
    (if (= st 80) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 85)))
                         (if (!= (load-u32 sl (load-u64 ws 64)) 1036831949) (return (call-leaf emit_fail ws cmd base 850)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 124 8) (shl 86 24))) s 0 (+ base 1408) 8))))
    (if (= st 81) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 87)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 127 8) (shl 88 24))) s (+ base 3136) (+ base 3144) 21))))
    (if (= st 82) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 89)))
                         (let* ((p1 i64 (call-leaf fmt_f32_line ws 32768 1331643203 (bit-or 4 (shl 21 8)) 5120))
                                (p2 i64 (call-leaf put_tag ws p1 362176004931 0 5)) ;; "CC_ST"
                                (p3 i64 (call-leaf fmt_sp_h32 ws p2 (call-leaf canon32 (load-u32 sl (load-u64 ws 72)))))
                                (p4 i64 (call-leaf fmt_sp_h32 ws p3 (call-leaf canon32 (load-u32 sl (load-u64 ws 80)))))
                                (p5 i64 (call-leaf fmt_sp_h32 ws p4 (load-u32 sl (+ (load-u64 ws 88) 4))))
                                (p6 i64 (call-leaf fmt_sp_h32 ws p5 (load-u32 sl (+ (load-u64 ws 88) 8)))))
                           (put! ws p6 10) (return (call-leaf emit_write cmd base (- (+ p6 1) 32768))))))
    (if (= st 83) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 133 8) (shl 90 24))) 0 0 0 0)))
    (if (= st 84) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 85) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 91))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 134 8) (shl 90 24))) last 48000 0 0))))
    (if (= st 86) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 91)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 139 8) (shl 92 24))) s (+ base 1648) 1 0))))
    (if (= st 87) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 93)))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 140 8) (shl 94 24))) s (+ base 3136) (+ base 3144) 16))))
    (if (= st 88) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 95)))
                         (let ((p1 i64 (call-leaf fmt_f32_line ws 32768 1331644492 (bit-or 4 (shl 16 8)) 5120)))
                           (return (call-leaf emit_write cmd base (- p1 32768))))))
    (if (= st 89) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 146 8) (shl 130 24))) 0 0 0 0)))
    (if (= st 90) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 91) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 131))) (put-u64! ws 264 last)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 147 8) (shl 130 24))) last 48000 0 0))))
    (if (= st 92) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 131)))
                         (return (call-leaf emit_call cmd (bit-or 4 (bit-or (shl 151 8) (shl 132 24))) s 0 (+ base 1440) 2))))
    (if (= st 93) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 133)))
                         (if (= (call-leaf all_zero_u32 sl (load-u64 ws 96) 2) 0) (return (call-leaf emit_fail ws cmd base 134)))
                         (put-u32! sl (+ (load-u64 ws 104) 4) 1073741824)
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 153 8) (shl 135 24))) s (+ base 3136) (+ base 3144) 16))))
    (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 136)))
    (if (!= (load-u32 sl (+ (load-u64 ws 104) 4)) 0) (return (call-leaf emit_fail ws cmd base 137)))
    (let ((p1 i64 (call-leaf fmt_f32_line ws 32768 1331643461 (bit-or 4 (shl 16 8)) 5120)))
      (put-u32! ws 272 0)
      (return (call-leaf emit_write cmd base (- p1 32768))))))

;; Fill `n` f32s at `ws[off..]` with `-999.0f` (`0xC479C000 = 3296313344`).
(def- fill_m999 ((ws (slice u8 mut)) (off i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (put-u32! ws (+ off (shl i 2)) 3296313344) (set! i (+ i 1)))
    (return 0)))

;; Return 1 iff at least one f32 at `ws[off..off+4*n)` has non-zero magnitude.
(def- has_nonzero_f32 ((ws (slice u8)) (off i64) (n i64)) -> i64
  (let ((i i64 0))
    (while (< i n)
      (if (!= (bit-and (load-u32 ws (+ off (shl i 2))) 2147483647) 0) (return 1))
      (set! i (+ i 1)))
    (return 0)))

;; Kernels 13..16 (Opus 2-period + `7+(N-7)` split + chunked emit): steps 95..100 (looped 4x via `ws[272]`).
(def- step_opus ((ws (slice u8 mut)) (cmd (ptr u64 mut)) (st i64)) -> i64
  (let* ((base i64 (ptr-load-u64 cmd 0)) (last i64 (ptr-load-u64 cmd 8))
         (s i64 (load-u64 ws 264)) (idx i64 (load-u32 ws 272))
         (fk i64 (+ 156 (* idx 13)))
         (n i64 (if (< idx 2) 960 (if (= idx 2) 480 256)))
         (sd i64 (if (= idx 0) 5 (if (= idx 1) 7 (if (= idx 2) 11 3))))
         (tw i64 (if (= idx 0) 6859041852157284431 (if (= idx 1) 6859041852224393295 (if (= idx 2) 26799708250787919 104832910184527))))
         (tl i64 (if (< idx 2) 8 (if (= idx 2) 7 6))))
    (ptr-put-u64! cmd 6 0)
    (if (= st 95) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl (+ fk 3) 8) (shl (+ 140 (* idx 4)) 24))) 0 0 0 0)))
    (if (= st 96) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 97) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base (+ 141 (* idx 4))))) (put-u64! ws 264 last)
                         (let ((d i64 (call-leaf fill_clean ws 8448 n sd)))
                           (if (= idx 3) (set! d (call-leaf fill_clean ws 12288 256 13)))
                           (put-u64! ws 3360 (+ base 8448)) (put-u64! ws 3368 (+ base 12288))
                           (put-u64! ws 3376 (+ base 13312))
                           (put-u64! ws 3392 (+ base 8476)) (put-u64! ws 3400 (+ base 12316))
                           (put-u64! ws 3408 (+ base 13340))
                           (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl (+ fk 4) 8) (shl (+ 140 (* idx 4)) 24))) last (+ 48000 (* d 0)) 0 0)))))
    (if (= st 98) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base (+ 141 (* idx 4)))))
                         (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl (+ fk 10) 8) (shl (+ 142 (* idx 4)) 24))) s (+ base 3360) (+ base 3376) n))))
    (if (= st 99) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base (+ 143 (* idx 4)))))
                         (let ((d i64 (call-leaf fill_m999 ws 13312 n)))
                           (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl (+ fk 10) 8) (shl (+ 160 (* idx 4)) 24))) s (+ base 3360) (+ base 3376) (+ 7 (* d 0)))))))
    (if (= st 100) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base (+ 161 (* idx 4)))))
                          (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl (+ fk 10) 8) (shl (+ 162 (* idx 4)) 24))) s (+ base 3392) (+ base 3408) (- n 7)))))
    (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base (+ 163 (* idx 4)))))
    (if (= (call-leaf has_nonzero_f32 ws 13312 n) 0) (return (call-leaf emit_fail ws cmd base (+ 156 idx))))
    (let ((nb i64 (call-leaf fmt_f32_chunks ws tw tl 13312 n)))
      (if (< idx 3) (progn (put-u32! ws 272 (+ idx 1)) (put-u32! ws 256 95)))
      (return (call-leaf emit_write cmd base nb)))))

;; Format 16 channels `"R1A_0".."R1A_15"` (`ch_a = 65` for A, `66` for B) of 6 f32s at `ws[17216..]`.
(def- fmt_r1_16 ((ws (slice u8 mut)) (ch_a i64)) -> i64
  (let ((p i64 32768) (c i64 0))
    (while (< c 16)
      (put! ws p 82) (put! ws (+ p 1) 49) (put! ws (+ p 2) ch_a) (put! ws (+ p 3) 95)
      (if (< c 10)
        (progn (put! ws (+ p 4) (+ 48 c)) (set! p (+ p 5)))
        (progn (put! ws (+ p 4) 49) (put! ws (+ p 5) (+ 38 c)) (set! p (+ p 6))))
      (let ((k i64 0) (bo i64 (+ 17216 (* c 24))))
        (while (< k 6)
          (set! p (call-leaf fmt_sp_h32 ws p (load-u32 ws (+ bo (shl k 2)))))
          (set! k (+ k 1))))
      (put! ws p 10) (set! p (+ p 1)) (set! c (+ c 1)))
    (return (- p 32768))))

;; Kernels 17..18 (`r1_sound` + `xf_safe` + `"A64_NEON_DONE\n"`): steps 102..114.
(def- step_r1_xfs ((ws (slice u8 mut)) (cmd (ptr u64 mut)) (st i64)) -> i64
  (let ((base i64 (ptr-load-u64 cmd 0)) (last i64 (ptr-load-u64 cmd 8)) (s i64 (load-u64 ws 264)))
    (ptr-put-u64! cmd 6 0)
    (if (= st 102) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 211 8) (shl 176 24))) 0 0 0 0)))
    (if (= st 103) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 104) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 177))) (put-u64! ws 264 last)
                          (put-u32! ws 17152 2143289344) (put-u32! ws 17156 2147483648) (put-u32! ws 17160 0)
                          (put-u32! ws 17164 4286578688) (put-u32! ws 17168 2139095040) (put-u32! ws 17172 1056964608)
                          (put-u32! ws 17184 3204448256) (put-u32! ws 17188 1) (put-u32! ws 17192 1065353216)
                          (put-u32! ws 17196 3212836864) (put-u32! ws 17200 1048576000) (put-u32! ws 17204 3196059648)
                          (put-u64! ws 3584 (+ base 17152)) (put-u64! ws 3592 (+ base 17184))
                          (let ((c i64 0)) (while (< c 16) (put-u64! ws (+ 3456 (shl c 3)) (+ base (+ 17216 (* c 24)))) (set! c (+ c 1))))
                          (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 212 8) (shl 176 24))) last 48000 0 0))))
    (if (= st 105) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 177)))
                          (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 218 8) (shl 178 24))) s (+ base 3584) (+ base 3456) 6))))
    (if (= st 106) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 179)))
                          (return (call-leaf emit_write cmd base (call-leaf fmt_r1_16 ws 65)))))
    (if (= st 107) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 218 8) (shl 180 24))) s (+ base 3592) (+ base 3456) 6)))
    (if (= st 108) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 181)))
                          (return (call-leaf emit_write cmd base (call-leaf fmt_r1_16 ws 66)))))
    (if (= st 109) (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 224 8) (shl 182 24))) 0 0 0 0)))
    (if (= st 110) (progn (ptr-put-u64! cmd 1 last) (return 2)))
    (if (= st 111) (progn (if (= last 0) (return (call-leaf emit_fail ws cmd base 183))) (put-u64! ws 264 last)
                          (let ((i i64 0)) (while (< i 6) (put-u32! ws (+ 17600 (shl i 2)) 0) (put-u32! ws (+ 17632 (shl i 2)) 0) (set! i (+ i 1))))
                          (put-u64! ws 3584 (+ base 17600)) (put-u64! ws 3592 (+ base 17632))
                          (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 225 8) (shl 182 24))) last 48000 0 0))))
    (if (= st 112) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 183)))
                          (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 230 8) (shl 184 24))) s (+ base 1672) 2 0))))
    (if (= st 113) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 185)))
                          (return (call-leaf emit_call cmd (bit-or 3 (bit-or (shl 231 8) (shl 186 24))) s (+ base 3584) (+ base 3592) 6))))
    (if (= st 114) (progn (if (= (call-leaf rc_eq last 0) 0) (return (call-leaf emit_fail ws cmd base 187)))
                          (let* ((p1 i64 (call-leaf fmt_f32_line ws 32768 19499019778606680 (bit-or 7 (shl 6 8)) 17632))
                                 (p2 i64 (call-leaf put_tag ws p1 5642805061025543745 11292782838879 14))) ;; "A64_NEON_DONE\n"
                            (return (call-leaf emit_write cmd base (- p2 32768))))))
    (return 0)))

;; Write `n` bytes at integer address `addr` to stdout, ignoring the result as the old harness did.
(def- sys_write ((addr i64) (n i64)) -> i64
  (return (linux-syscall 64 1 addr n)))

;; Exit the process with `code`. The kernel doesn't return from this call.
(def- sys_exit ((code i64)) -> i64
  (return (linux-syscall 94 code)))

;; Print `"A64_NEON_FAIL <decimal4>\n"` for a trampoline failure and exit with `code`.
(def- fail_dec ((ws (slice u8 mut)) (base i64) (code i64)) -> i64
  (let ((p0 i64 (call-leaf put_tag ws 32768 5642805061025543745 35512018617951 14))
        (u i64 (mod code 10000))
        (i i64 3))
    (while (>= i 0)
      (put! ws (+ p0 i) (+ 48 (mod u 10)))
      (set! u (/ u 10))
      (set! i (- i 1)))
    (put! ws (+ p0 4) 10)
    (let ((r i64 (call-leaf sys_write (+ base 32768) 19)))
      (return (+ (call-leaf sys_exit code) (* r 0))))))

;; Anonymous read/write mapping. Zero denotes a Linux mmap error to the launcher.
(def a64_neon_mmap ((size i64)) -> i64
  (let ((ret i64 (linux-syscall 222 0 size 3 34 -1 0)))
    (return (if (and (< ret 0) (>= ret -4095)) 0 ret))))

;; Exit on an invalid command or an unsuccessful workspace mapping.
(def a64_neon_exit ((code i64)) -> i64
  (return (call-leaf sys_exit code)))

;; Decide what the trampoline's raw observations in `cmd[9..13]` mean.
;; A register difference fails with the call's code, a changed FPCR adds 1000, and a changed FPSR adds 2000.
(def- call_fail_code ((cmd (ptr u64 mut))) -> i64
  (if (!= (ptr-load-u64 cmd 9) 0) (return (ptr-load-u64 cmd 7)))
  (if (!= (ptr-load-u64 cmd 10) (ptr-load-u64 cmd 11)) (return (+ (ptr-load-u64 cmd 7) 1000)))
  (if (!= (ptr-load-u64 cmd 12) (ptr-load-u64 cmd 13)) (return (+ (ptr-load-u64 cmd 7) 2000)))
  (return 0))

;; Copy the 16 certified layout offsets that the runner embedded into `ws[0..128)`.
(def- init_offsets ((ws (slice u8 mut))) -> i64
  (if (!= (len (extern-blob a64_neon_offs)) 128) (return -1))
  (let ((i i64 0))
    (while (< i 16)
      (put-u64! ws (shl i 3) (load-u64 (extern-blob a64_neon_offs) (shl i 3)))
      (set! i (+ i 1)))
    (return 0)))

;; Advance the oracle state machine by one state, returning its next command.
(def- step_once ((ws (slice u8 mut)) (slab (slice u8 mut)) (cmd (ptr u64 mut))) -> i64
  (let ((st i64 (load-u32 ws 256)))
    (put-u32! ws 256 (+ st 1))
    (if (< st 30) (return (call-leaf step_gm_a ws slab cmd st)))
    (if (< st 57) (return (call-leaf step_k2_k6 ws slab cmd st)))
    (if (< st 95) (return (call-leaf step_k6_k12 ws slab cmd st)))
    (if (< st 102) (return (call-leaf step_opus ws cmd st)))
    (return (call-leaf step_r1_xfs ws cmd st))))

;; Check the previous kernel call, then run states until the trampoline must map memory or call a kernel.
;; Writes, failures and completion happen here, so the launcher only sees commands 2, 3 and 4.
(def a64_neon_step ((ws (slice u8 mut)) (slab (slice u8 mut)) (cmd (ptr u64 mut))) -> i64
  (if (or (< (len ws) 65536) (ptr-null? cmd)) (return -1))
  (if (= (load-u32 ws 256) 0)
    (if (!= (call-leaf init_offsets ws) 0) (return -1)))
  (let ((bad i64 (call-leaf call_fail_code cmd)))
    (if (!= bad 0) (return (call-leaf fail_dec ws (ptr-load-u64 cmd 0) bad))))
  (while (= 1 1)
    (ptr-put-u64! cmd 4 0)
    (let ((op i64 (call-leaf step_once ws slab cmd)))
      (if (= op 1)
        (progn
          (let ((r i64 (call-leaf sys_write (ptr-load-u64 cmd 1) (ptr-load-u64 cmd 2))))
            (ptr-put-u64! cmd 8 (* r 0)))))
      (if (= op 0) (return (call-leaf sys_exit 0)))
      (if (< op 0)
        (let ((r i64 (call-leaf sys_write (ptr-load-u64 cmd 1) (ptr-load-u64 cmd 2))))
          (return (+ (call-leaf sys_exit (ptr-load-u64 cmd 3)) (* r 0)))))
      (if (!= op 1) (return op))))
  (return -1))
