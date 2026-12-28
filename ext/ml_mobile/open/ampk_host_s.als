;;; AMPK host FFI and worker-pool arithmetic.

;; Compact unified hex validator & decoder (stops immediately at NUL/bad char; 0 OOB traps):
;; mode 0 = check exact n=arg hex chars + trailing NUL (0=ok, 1=bad_char, 2=len_mismatch),
;; mode 1 = check 8*arg hex chars + NUL, then decode arg u32s into dst if len(dst) >= 4*arg (0/1/2),
;; mode 2 = decode 1 non-negative i32 token at hex[8*arg..8*arg+8) ([0..0x7FFFFFFF] or -1),
;; mode 3 = decode arg bytes from hex[0..2*arg) into dst[0..arg) (1=ok, 0=bad).
(def ampk_ffi_e3_hex_op ((hex (slice u8)) (dst (slice u8 mut)) (arg i64) (mode i64)) -> i64
  (let ((hn i64 (len hex)) (dn i64 (len dst))
        (bad i64 (if (= mode 2) -1 (if (= mode 3) 0 1))))
    (if (or (< arg 0) (> arg 134217728)) (return bad))
    (let ((start i64 (if (= mode 2) (shl arg 3) 0))
          (need i64 (if (= mode 0) arg (if (= mode 1) (shl arg 3) (if (= mode 2) 8 (shl arg 1))))))
      (if (or (and (<= mode 1) (< hn (+ need 1))) (and (>= mode 2) (< hn (+ start need))))
        (return bad))
      ;; Single shared pass: validates hex digits for all modes and decodes mode 2/3 in-flight.
      (let ((i i64 0) (v i64 0) (pos i64 start))
        (while (and (< i need) (>= pos 0) (< pos hn))
          (let ((c i64 (at hex pos)))
            (let ((lc i64 (bit-or c 32)))
              (let ((d i64 (if (and (>= c 48) (<= c 57)) (- c 48)
                             (if (and (>= lc 97) (<= lc 102)) (- lc 87) -1))))
                (if (< d 0) (return bad))
                (set! v (bit-or (shl v 4) d))
                (if (and (= mode 3) (= (bit-and i 1) 1))
                  (let ((bi i64 (shr i 1)))
                    (if (or (< bi 0) (>= bi dn)) (return 0))
                    (put! dst bi (bit-and v 255)))))))
          (set! pos (+ pos 1))
          (set! i (+ i 1)))
        (if (= mode 2) (return (if (> v 2147483647) -1 v)))
        (if (= mode 3) (return 1))
        (if (or (< need 0) (>= need hn)) (return 1))
        (if (!= (at hex need) 0) (return 2))
        (if (or (= mode 0) (< dn (shl arg 2))) (return 0))
        ;; Flat mode 1 decode pass (runs only after full input + trailing NUL validated).
        (let ((hp i64 0) (u i64 0) (dp i64 0))
          (while (and (< hp need) (< hp hn))
            (let ((c i64 (at hex hp)))
              (set! u (bit-or (shl u 4) (if (<= c 57) (- c 48) (- (bit-or c 32) 87)))))
            (if (= (bit-and hp 7) 7)
              (progn
                (if (and (>= dp 0) (< dp 536870912) (<= (+ dp 4) dn))
                  (put-u32! dst dp (bit-and u 4294967295)))
                (set! dp (+ dp 4))))
            (set! hp (+ hp 1)))
          (return 0))))))

;; Format "/sys/devices/system/cpu/cpu<id><sfx>" into out[0..cap) (cap >= 40).
(def ampk_pool_e3_fmt_sysfs ((out (slice u8 mut)) (sfx (slice u8)) (cpu i64)) -> i64
  (if (< (len out) 40) (return 0))
  (put-u64! out 0 8531335224086852399)  ;; "/sys/dev"
  (put-u64! out 8 8320808434180383593)  ;; "ices/sys"
  (put-u64! out 16 3419763063357531508) ;; "tem/cpu/"
  (put! out 24 99) (put! out 25 112) (put! out 26 117)
  (let ((v i64 (bit-and cpu 4294967295)) (nd i64 1) (t0 i64 (bit-and cpu 4294967295))
        (m10 i64 -3689348814741910323))
    (while (>= t0 10) (set! t0 (shr (umulh t0 m10) 3)) (set! nd (+ nd 1)))
    (let ((idx i64 (+ 26 nd)) (rem i64 nd))
      (while (and (> rem 0) (>= idx 0) (< idx (len out)))
        (let ((q i64 (shr (umulh v m10) 3)))
          (put! out idx (bit-and (+ 48 (- v (* q 10))) 255))
          (set! v q))
        (set! idx (- idx 1))
        (set! rem (- rem 1))))
    (let ((p i64 (+ 27 nd)) (i i64 0))
      (while (and (<= p (- (len out) 2)) (>= p 0) (< i (len sfx)))
        (let ((c i64 (at sfx i)))
          (if (= c 0) (break))
          (put! out p c)
          (set! p (+ p 1))
          (set! i (+ i 1))))
      (if (and (>= p 0) (< p (len out))) (put! out p 0))
      (return p))))

;; Extract set CPU IDs from cpu_set_t bitmask bytes[0..limit/8) into cpus_out (u32 array when non-empty).
;; Returns count, or -1 if > max-c while writing.
(def ampk_pool_e3_collect_cpus ((bits (slice u8)) (cpus-out (slice u8 mut)) (lim i64) (max-c i64)) -> i64
  (let ((bn i64 (len bits)) (cn i64 (len cpus-out)) (c i64 0) (n i64 0) (coff i64 0))
    (while (< c lim)
      (let ((bi i64 (shr c 3)))
        (if (or (< bi 0) (>= bi bn)) (break))
        (if (!= (bit-and (shr (at bits bi) (bit-and c 7)) 1) 0)
          (progn
            (if (> cn 0)
              (progn
                (if (or (>= n max-c) (< coff 0) (> coff (- (len cpus-out) 4))) (return -1))
                (put-u32! cpus-out coff (bit-and c 4294967295))
                (set! coff (+ coff 4))))
            (set! n (+ n 1)))))
      (set! c (+ c 1)))
    (return n)))

;; Select big cores in O(n) by MSB threshold search, skipping 0 and UINT64_MAX; 1 iff need <= picked < n.
(def ampk_pool_e3_select_big_tiers ((cpus (slice u8)) (freqs (slice u8))
                                    (out-mask (slice u8 mut)) (need i64)) -> i64
  (if (or (> (len freqs) 32768) (> (len cpus) 32768) (> (len out-mask) 1024)) (return 0))
  (let ((n i64 (shr (len freqs) 3)))
    (if (or (< (len out-mask) 8) (< (len cpus) (shl n 2)) (> n 4096)) (return 0))
    (let ((need i64 (bit-and need 4294967295)))
      (if (or (<= n need) (<= need 0)) (return 0))
      (let ((z i64 0)) (while (< z (len out-mask)) (put! out-mask z 0) (set! z (+ z 1))))
      (let ((thresh i64 0) (bit i64 63))
        (while (>= bit 0)
          (let ((cand i64 (bit-or thresh (shl 1 bit))) (ge i64 0) (i i64 0) (fi8 i64 0))
            (while (and (< i n) (< fi8 32768))
              (if (and (>= fi8 0) (<= (+ fi8 8) (len freqs)))
                (let ((f i64 (load-u64 freqs fi8)))
                  (if (and (!= f -1) (not (u< f cand))) (set! ge (+ ge 1)))))
              (set! i (+ i 1)) (set! fi8 (+ fi8 8)))
            (if (>= ge need) (set! thresh cand)))
          (set! bit (- bit 1)))
        (if (= thresh 0) (set! thresh 1))
        (let ((picked i64 0) (i i64 0) (fi8 i64 0) (ci4 i64 0))
          (while (and (< i n) (< fi8 32768) (< ci4 32768))
            (if (and (>= fi8 0) (<= (+ fi8 8) (len freqs)) (>= ci4 0) (<= (+ ci4 4) (len cpus)))
              (let ((f i64 (load-u64 freqs fi8)))
                (if (and (!= f -1) (not (u< f thresh)))
                  (let ((cid i64 (load-u32 cpus ci4)))
                    (let ((bi i64 (shr cid 3)))
                      (if (and (>= bi 0) (< bi (len out-mask)))
                        (put! out-mask bi (bit-and (bit-or (at out-mask bi) (shl 1 (bit-and cid 7))) 255))))
                    (set! picked (+ picked 1))))))
            (set! i (+ i 1)) (set! fi8 (+ fi8 8)) (set! ci4 (+ ci4 4)))
          (return (if (and (>= picked need) (< picked n)) 1 0)))))))

;; Pack the validated pool spin budget, letting huge stack sizes reach pthread; 0 rejects the arguments.
(def ampk_pool_e4_init_cfg ((mem-addr i64) (eff-t i64) (stack-b i64) (avail-cpus i64)) -> i64
  (if (or (= mem-addr 0) (> eff-t 64) (!= (bit-and mem-addr 63) 0)
          (and (>= stack-b 0) (< stack-b 65536)))
    (return 0))
  (return (if (> eff-t avail-cpus) 32 (bit-or 2048 (shl 250000 32)))))

;; Widen four binary32 sampling fields into LP64 ampk_sampling with integer arithmetic only. Fields sit at
;; in28 offsets 0, 8, 12, 16 and land at twice that offset; top_k (4 -> 8) and the seed (20 -> 40) copy through.
(def ampk_ffi_e4_sampling_bits ((in28 (slice u8)) (out48 (slice u8 mut))) -> i64
  (if (or (< (len in28) 28) (< (len out48) 48)) (return 0))
  (put-u64! out48 8 (load-u32 in28 4))
  (put-u64! out48 40 (load-u64 in28 20))
  (let ((off i64 0))
    (while (and (>= off 0) (<= off 16))
      (let ((u i64 (load-u32 in28 off)))
        (let ((exp i64 (bit-and (shr u 23) 255)) (frac i64 (bit-and u 8388607)))
          (let ((e i64 (+ exp 896)))
            (if (= exp 0)
              (if (= frac 0) (set! e 0)
                (let ((sh i64 (- (clz frac) 40)))
                  (set! e (- 897 sh))
                  (set! frac (bit-and (shl frac sh) 8388607)))))
            (if (= exp 255)
              (progn (set! e 2047) (if (!= frac 0) (set! frac (bit-or frac 4194304)))))
            (put-u64! out48 (shl off 1)
              (bit-or (shl (shr u 31) 63) (bit-or (shl e 52) (shl frac 29)))))))
      (set! off (+ off (if (= off 0) 8 4)))))
  (return 1))

;; FFI bounds-checked token/f32-bits slice query (0 OOB traps, 0 FP/SIMD):
;; mode 0 = ffi_token_query(buf=tok_bytes, a=idx, b=want_byte, c=rc): len (b==0) or byte (b!=0), else -1.
;; mode 1 = bounds-checked u32 load (ffi_read_f32_bits & ampk_ffi_tok_out): buf[4*a..4*a+4) for 0<=a<b, else -1.
;; unknown modes return -1.
(def ampk_ffi_e5_tok_slice ((buf (slice u8)) (a i64) (b i64) (c i64) (mode i64)) -> i64
  (let ((bn i64 (len buf)))
    (if (= mode 0)
      (progn
        (if (or (!= c 0) (u< 2147483647 bn)) (return -1))
        (if (= b 0) (return bn))
        (return (if (and (>= a 0) (< a bn)) (at buf a) -1))))
    (if (= mode 1)
      (progn
        (if (or (<= b 0) (> b 536870912) (< a 0) (>= a b)) (return -1))
        (let ((off i64 (shl a 2)))
          (return (if (<= (+ off 4) bn) (load-u32 buf off) -1)))))
    (return -1)))

;; Two-phase bounded spin-budget check:
;; now_ns==0 -> 0 (keep spinning), 1 (expired), or 2 (sample monotonic clock and re-call with now_ns!=0).
;; now_ns!=0 -> records initial *t0 when 0, returns 1 iff now_ns < *t0 or (now_ns - *t0) >= budget_ns (unsigned).
(def ampk_pool_e7_spin_expired ((spins i64) (fast-spins i64) (budget-ns i64) (now-ns i64)
                                (t0-buf (slice u8 mut))) -> i64
  (if (< (len t0-buf) 8) (return 1))
  (if (= now-ns 0)
    (return
      (cond
        ((u< spins fast-spins) 0)
        ((or (= budget-ns 0) (not (u< spins 2097152))) 1)
        ((!= (bit-and spins 1023) 0) 0)
        (t 2))))
  (let ((t0 i64 (load-u64 t0-buf 0)))
    (if (= t0 0) (progn (put-u64! t0-buf 0 now-ns) (return 0)))
    (return (if (or (u< now-ns t0) (not (u< (- now-ns t0) budget-ns))) 1 0))))

;; Validate media capability & argument bounds (0=OK, 1=UNSUPPORTED, 2=ARG; 0 divisions):
;; mode 0 = Whisper (kind==2, flag1=pcm_in, ptr_nz=hex, 1<=n<=lim),
;; mode 1 = VAD (kind==3, ptr_nz=hex),
;; mode 2 = Vision (kind==4, flag1=vis_ready, ptr_nz=buf, 1<=n<=4096, 1<=lim<=4096).
(def ampk_ffi_e8_media_arg ((mode i64) (kind i64) (flag1 i64) (ptr-nz i64) (n i64) (lim i64)) -> i64
  (if (u< 2 mode) (return 2))
  (if (or (!= kind (+ mode 2)) (and (!= mode 1) (= flag1 0))) (return 1))
  (if (= ptr-nz 0) (return 2))
  (if (= mode 1) (return 0))
  (let ((bad i64 (if (= mode 0)
                   (if (or (<= n 0) (> n lim)) 1 0)
                   (if (or (u< 4095 (- n 1)) (u< 4095 (- lim 1))) 1 0))))
    (return (shl bad 1))))

;; Plan pool work for u32 total/nt. dyn=0 packs tid's balanced [begin, end) as begin | end << 32, or 0 when
;; tid >= nt. dyn=1 packs guided static items per worker (half the work) | ceil(rest / (3 * nt)) << 32.
(def ampk_pool_e11_plan ((total i64) (nt i64) (tid i64) (dyn i64)) -> i64
  (if (or (= nt 0) (u< 1 dyn)) (return 0))
  (let* ((q i64 (udiv (shr total dyn) nt)) (r i64 (- total (* q nt))))
    (if (= dyn 1)
      (return (bit-or q (shl (udiv (+ (udiv (+ r 2) 3) (- nt 1)) nt) 32))))
    (if (not (u< tid nt)) (return 0))
    (let ((b i64 (+ (* tid q) (if (< tid r) tid r))))
      (return (bit-or b (shl (+ (+ b q) (if (< tid r) 1 0)) 32))))))
