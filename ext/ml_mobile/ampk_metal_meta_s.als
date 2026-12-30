;;; ext/ml_mobile/ampk_metal_meta_s.als -- Freestanding Typed Alien-S qualification, eligibility, plan gate, stats and
;;; emulated command leaves of the AMPK Metal backend (Section 8.4, Steps 4, 9 and 10).
;;; ext/ml/kernels/build_fs_leaf_obj.aln compiles this one file with --strict-unpriv --verify-ir --visibility hidden
;;; into metal_meta_native.o: 0 OOB traps, 0 relocs, 0 UND, 0 data/rodata/bss and 0 FP/SIMD across 7 targets.
;;; ampk_run.c holds the locks, the test hooks and the host probe, and calls these leaves with snapshots.
;;; tests/ml_mobile/mlm_abi_pins.aln pins every layout that is read here by word index, for Linux and, cross-compiled, for
;;; iOS and macOS. A (pointer, byte length) pair is one C slice argument; optional demand and limit outputs may be null with length 0.
;;; Leaves reject null pointers instead of trapping, and loops repeat the test so that no null trap is emitted.

;; Step 9 plan gate: META geometry, full-plan op scan, and 9-term envelope check in one leaf.
(def- xa-mlm-metal-gate-src ()
  '(;; Decide whether op range [s0, s0+sc) of plan runs on Metal inside env (0 call-leaf frames, 0 OOB traps).
    ;; Rejects in a fixed order: META (1, 10), op scan (1, 8, 9, 10, 17), then u32 demand and envelope (11..19). Writes the 48-byte demand when dem is present and the scan passed, even if the envelope then rejects.
    (def ampk_mtl_plan_gate ((meta (ptr u32)) (meta-len i64) (plan (ptr u32)) (plan-len i64)
                             (tens (ptr u32)) (tens-len i64) (env (ptr u64)) (env-len i64)
                             (dem (ptr u64 mut)) (dem-len i64) (eff i64) (s0 i64) (sc i64) (r4 i64) (r5 i64) (wsz i64)) -> i64
      (if (or (ptr-null? meta) (ptr-null? plan) (ptr-null? tens) (ptr-null? env)
              (< meta-len 512) (< plan-len 16) (< tens-len 16) (< env-len 48)) (return 1))
      (if (or (!= (ptr-load-u32 meta 0) 1) (u> s0 4294967295) (u> (- sc 1) 65535)) (return 1))
      (let ((hd i64 (ptr-load-u32 meta 15)))
        (if (or (> (ptr-load-u32 meta 11) 1048576) (= hd 0) (> hd 256) (!= (bit-and hd 15) 0)
                (and (= (ptr-load-u32 meta 19) 8) (!= (bit-and hd 31) 0)) (u> eff 1048576))
          (return 10)))
      (let* ((nops i64 (ptr-load-u32 plan 1)) (nv i64 (ptr-load-u32 plan 2)) (nt i64 (ptr-load-u32 tens 0))
             (pcap i64 (ptr-load-u32 meta 18)) (voc i64 (ptr-load-u32 meta 16)) (u32m i64 4294967295)
             (vbase i64 (+ 4 (shl (ptr-load-u32 plan 0) 2))) (obase i64 (+ vbase (shl nv 3)))
             (disp i64 0) (bind i64 0) (mgx i64 1) (idx i64 s0))
        (if (or (> (+ s0 sc) nops) (< plan-len (shl (+ obase (shl nops 4)) 2)) (< tens-len (+ 16 (shl nt 6))))
          (return 1))
        ;; The length and count checks cover all records, and each referenced index is checked before its load.
        ;; o, vo and to are u32 word indices; the 40-bit masks state the u32-derived range for the verifier.
        (while (< idx (+ s0 sc))
          (if (or (ptr-null? plan) (ptr-null? meta) (ptr-null? tens)) (break))
          (let* ((o i64 (bit-and (+ obase (shl idx 4)) 1099511627775))
                   (opf i64 (ptr-load-u32 plan o))
                   (op i64 (bit-and opf 65535)) (fl i64 (shr opf 16))
                   (i0 i64 (ptr-load-u32 plan (+ o 8))) (gx i64 pcap) (nb i64 2))
              (set! disp (+ disp 1))
              (cond
                ((or (= op 1) (= op 17)) (set! nb 3))
                ((or (= op 2) (= op 3))
                 (if (> i0 1048576) (return 10))
                 (set! nb (if (and (= op 3) (!= (bit-and fl 4) 0)) 4 3)))
                ((= op 4) (set! nb 3) (set! gx (* pcap i0)))
                ((= op 5) (if (> i0 1048576) (return 10)))
                ((or (= op 6) (= op 21))
                 (let* ((vid i64 (ptr-load-u32 plan (+ o (if (= op 6) 2 3))))
                        (vo i64 (bit-and (+ vbase (shl vid 3)) 1099511627775)))
                   (if (>= vid nv) (return 1))
                   (let* ((tid i64 (bit-and (ptr-load-u32 plan vo) 2147483647)) (to i64 (+ 4 (shl tid 4))))
                     (if (>= tid nt) (return 1))
                     (let ((dt i64 (bit-and (ptr-load-u32 tens (+ to 1)) 65535)))
                       (if (or (> dt 31) (= (bit-and 20740 (shl 1 dt)) 0)) (return 9))
                       (if (> (ptr-load-u32 tens (+ to 4)) 1048576) (return 10))))
                   (if (= op 6)
                     (progn (set! nb (if (!= (bit-and fl 4) 0) 4 3))
                       (set! gx (shr (+ (ptr-load-u32 plan (+ vo 6)) 15) 4)))
                     (progn (set! disp (+ disp 1)) (set! nb 5) (set! gx (shr (+ voc 15) 4))))))
                ((= op 18) (set! nb 4))
                ((= op 19) (if (!= (bit-and fl 8) 0) (set! nb 4)) (set! gx (* pcap (ptr-load-u32 meta 14))))
                ((= op 20)
                 (if (!= (ptr-load-u32 plan (+ o 9)) 0) (return 8))
                 (set! gx (* pcap (ptr-load-u32 meta 13))))
                (else (if (or (< op 7) (> op 11)) (return 8))))
              (set! bind (+ bind nb))
              (if (u> gx mgx) (set! mgx gx)))
          (set! idx (+ idx 1)))
        (if (ptr-null? tens) (return 1))
        (let ((cap48 i64 281474976710656) (wrapped i64 (+ r5 wsz)) (sp1 i64 (+ (ptr-load-u32 tens 1) 1)))
          (if (or (u>= r5 cap48) (u>= wsz cap48) (u>= wrapped cap48) (ptr-null? env)) (return 17))
          (if (and (>= dem-len 48) (not (ptr-null? dem)))
            (progn
              (ptr-put-u64! dem 0 (bit-or pcap (shl disp 32)))
              (ptr-put-u64! dem 1 (bit-or bind (shl (if (u> mgx u32m) u32m mgx) 32)))
              (ptr-put-u64! dem 2 r4)
              (ptr-put-u64! dem 3 (bit-and sp1 u32m))
              (ptr-put-u64! dem 4 wrapped)
              (ptr-put-u64! dem 5 (bit-or 12 (shl voc 32)))))
          (if (u> mgx u32m) (return 14))
          (let ((pcap-dispatch i64 (ptr-load-u64 env 0)) (bind-grid i64 (ptr-load-u64 env 1))
                (pipes-voc i64 (ptr-load-u64 env 5)))
            (if (> pcap (bit-and pcap-dispatch u32m)) (return 11))
            (if (> disp (shr pcap-dispatch 32)) (return 12))
            (if (> bind (bit-and bind-grid u32m)) (return 13))
            (if (> mgx (shr bind-grid 32)) (return 14))
            (if (u> r4 (ptr-load-u64 env 2)) (return 15))
            (if (> sp1 (bit-and (ptr-load-u64 env 3) u32m)) (return 16))
            (if (u> wrapped (ptr-load-u64 env 4)) (return 17))
            (if (> 12 (bit-and pipes-voc u32m)) (return 18))
            (return (if (> voc (shr pipes-voc 32)) 19 0))))))))

;; Step 9 init buffer-length and allowance leaf.
(def- xa-mlm-metal-init-src ()
  '(;; Step 9 buffer-length and optional allowance-overflow check, shared by the Apple and non-Apple init.
    ;; lio holds (allowance, mapped weights): length 16 checks the 48-bit sum and writes it to word 0,
    ;; and length 0 skips it (Apple mtl_check_buffer_limits).
    ;; Returns 0=ok, 21=slab maxBufferLength, -21=span maxBufferLength, 27=allowance overflow.
    (def ampk_mtl_init_check_bufs ((tens (ptr u64)) (tens-len i64) (lio (ptr u64 mut)) (lio-len i64)
                                   (r5 i64) (max-buf i64)) -> i64
      (if (or (ptr-null? tens) (< tens-len 16)) (return 21))
      (if (or (= r5 0) (and (!= max-buf 0) (u> r5 max-buf))) (return 21))
      (let* ((counts i64 (ptr-load-u64 tens 0)) (ns i64 (shr counts 32))
             (base i64 (+ 2 (* 8 (bit-and counts 4294967295)))) (i i64 0))
        (if (< tens-len (* 8 (+ base (* 2 ns)))) (return -21))
        (while (< i ns)
          (if (ptr-null? tens) (break))
          (let ((size i64 (ptr-load-u64 tens (+ (+ base (* i 2)) 1))))
            (if (or (= size 0) (and (!= max-buf 0) (u> size max-buf))) (return -21)))
          (set! i (+ i 1))))
      (if (and (>= lio-len 16) (not (ptr-null? lio)))
        (let* ((allow i64 (ptr-load-u64 lio 0)) (map-w i64 (ptr-load-u64 lio 1)) (sum i64 (+ allow map-w)))
          (if (u>= (bit-or (bit-or allow map-w) sum) 281474976710656) (return 27))
          (ptr-put-u64! lio 0 sum)))
      (return 0))))

;; Qualification and runtime entry points for the native LP64 C ABI.
(def- xa-mlm-metal-qual-src ()
  '(;; Recover the byte pointer stored in a C ABI record.
    (def- mtl-byte-ptr ((addr i64)) -> (values (ptr u8) i64)
      (return (values addr 0)))

    ;; Narrow a checked LP64 address to the ABI view used for row snapshots.
    (def- mtl-word-ptr ((addr i64)) -> (values (ptr u64) i64)
      (return (values addr 0)))

    ;; Recover an aligned model subrecord for native writes.
    (def- mtl-mut-word-ptr ((addr i64)) -> (values (ptr u64 mut) i64)
      (return (values addr 0)))

    ;; Access byte-aligned mutable data such as the stats strings.
    (def- mtl-mut-byte-ptr ((addr i64)) -> (values (ptr u8 mut) i64)
      (return (values addr 0)))

    ;; Read or write C fields that have four-byte alignment.
    (def- mtl-u32-ptr ((addr i64)) -> (values (ptr u32) i64)
      (return (values addr 0)))

    ;; Convert the word address for native stores of integer and float bit patterns.
    (def- mtl-mut-u32-ptr ((addr i64)) -> (values (ptr u32 mut) i64)
      (return (values addr 0)))

    ;; Read a string's first byte, treating a null string as absent.
    (def- mtl-first-byte ((addr i64)) -> i64
      (if (= addr 0) (return 0))
      (let-mv ((p (ptr u8)) (unused i64)) (call-leaf mtl-byte-ptr addr)
        (return (ptr-load-u8 p 0))))

    ;; Compare C strings, treating the host identity as a 63-byte NUL-terminated snapshot.
    ;; Other callers use the legacy C-string limit and reject a missing right operand.
    (def ampk_mtl_match ((left-addr i64) (right-addr i64) (prefix i64) (host-id i64)) -> i64
      (if (or (= left-addr 0) (and (= right-addr 0) (= host-id 0))) (return 0))
      (let-mv ((left (ptr u8)) (unused-a i64)) (call-leaf mtl-byte-ptr left-addr)
        (let-mv ((right (ptr u8)) (unused-b i64)) (call-leaf mtl-byte-ptr right-addr)
          (let ((i i64 0) (last i64 0))
            (while (< i 2147483647)
              (let ((a i64 (ptr-load-u8 left i))
                    (b i64 (if (or (and (!= host-id 0) (= i 63)) (ptr-null? right)) 0 (ptr-load-u8 right i))))
                (if (= a 0)
                  (progn
                    (if (= prefix 0) (return (if (= b 0) 1 0)))
                    (if (= last 44) (return (if (and (> i 1) (!= b 0)) 1 0)))
                    (return (if (and (> i 0) (= b 0)) 1 0))))
                (if (!= a b) (return 0))
                (set! last a))
              (set! i (+ i 1))))))
      (return 0))

    ;; Saturate the fixed-capacity string fields at a trailing NUL.
    (def- mtl-copy-stat-string ((st (ptr u8 mut)) (off i64) (addr i64)) -> i64
      (let-mv ((src (ptr u8)) (unused i64)) (call-leaf mtl-byte-ptr addr)
        (if (ptr-null? src) (return 0))
        (let ((i i64 0))
          (while (< i 31)
            (if (or (ptr-null? src) (ptr-null? st)) (break))
            (let ((c i64 (ptr-load-u8 src i)))
              (if (= c 0) (break))
              (ptr-put-u8! st (bit-and (+ off i) 127) c))
            (set! i (+ i 1)))))
      (return 0))

    ;; Reset and fill every scalar and inline string in the native stats record.
    (def ampk_metal_fill_stats ((st (ptr u64 mut)) (active i64) (reason i64)
                                (created i64) (residual i64) (row (ptr u64))) -> i64
      (set! active (bit-and active 4294967295))
      (if (ptr-null? st) (return 0))
      (let ((i i64 0) (profile i64 0))
        (while (< i 13)
          (ptr-put-u64! st i 0)
          (set! i (+ i 1)))
        (if (not (ptr-null? row))
          (progn
            (if (!= active 0) (set! profile (bit-and (ptr-load-u64 row 6) 4294967295)))
            (ptr-put-u64! st 12 (ptr-load-u64 row 5))
            (let-mv ((bytes (ptr u8 mut)) (unused i64)) (call-leaf mtl-mut-byte-ptr (ptr-addr st))
              (call-leaf mtl-copy-stat-string bytes 32 (ptr-load-u64 row 1))
              (call-leaf mtl-copy-stat-string bytes 64 (ptr-load-u64 row 2)))))
        (ptr-put-u64! st 0 (bit-or (bit-and active 4294967295) (shl profile 32)))
        (ptr-put-u64! st 1 (bit-or (bit-and reason 4294967295) (shl created 32)))
        (ptr-put-u64! st 2 residual))
      (return 0))

    ;; Copy the stats record tied to the LP64 ampk_model layout.
    (def ampk_metal_open_stats_get ((m (ptr u64)) (out (ptr u64 mut))) -> i64
      (if (or (ptr-null? m) (ptr-null? out)) (return 1))
      (let ((i i64 0))
        (while (< i 13)
          (if (or (ptr-null? m) (ptr-null? out)) (break))
          (ptr-put-u64! out i (ptr-load-u64 m (+ 459 i)))
          (set! i (+ i 1))))
      (return 0))

    ;; Inspect the two-character prefix convention and the active numeric profile.
    (def ampk_metal_qual_entry_valid ((row (ptr u64))) -> i64
      (if (ptr-null? row) (return 0))
      (if (or (= (call-leaf mtl-first-byte (ptr-load-u64 row 2)) 0)
              (= (call-leaf mtl-first-byte (ptr-load-u64 row 4)) 0)
              (= (call-leaf mtl-first-byte (ptr-load-u64 row 7)) 0))
        (return 0))
      (let* ((binding i64 (ptr-load-u64 row 6))
             (profile i64 (bit-and binding 4294967295)))
        (if (< (shr binding 32) 1001) (return 0))
        (let-mv ((prefix (ptr u8)) (unused i64)) (call-leaf mtl-byte-ptr (ptr-load-u64 row 0))
          (if (ptr-null? prefix) (return 0))
          (let ((c i64 (ptr-load-u8 prefix 0)))
            (if (or (= c 0) (and (= c 44) (= (ptr-load-u8 prefix 1) 0))) (return 0))))
        (if (= profile 1) (return 1))
        (if (!= profile 2) (return 0))
        (let* ((ftz i64 (ptr-load-u64 row 8))
               (input i64 (bit-and ftz 255))
               (tiny i64 (bit-and (shr ftz 8) 255))
               (compare i64 (bit-and (shr ftz 16) 255))
               (daz-sign i64 (bit-and (shr ftz 24) 255))
               (ftz-sign i64 (bit-and (shr ftz 32) 255)))
          (return (if (and (<= input 1) (<= tiny 2) (<= compare 1)
                           (if (= input 0) (= daz-sign 0) (u<= (- daz-sign 1) 1))
                           (u<= (- ftz-sign 1) 1)) 1 0)))))

    ;; How far a row gets in lookup order: 0 device, 1 OS, 2 MSL hash or compile tag, 4 entry check, 6 qualified.
    ;; An override row skips the host identity, and may leave its compile tag null.
    (def- mtl-row-stage ((row (ptr u64)) (env (ptr u64)) (hash i64) (tag i64)) -> i64
      (if (or (ptr-null? row) (ptr-null? env)) (return 0))
      (let ((override i64 (shr (ptr-load-u64 env 3) 32)) (compile-tag i64 (ptr-load-u64 row 4)))
        (if (= override 0)
          (progn
            (if (= (call-leaf ampk_mtl_match (ptr-load-u64 row 0) (ptr-load-u64 env 1) 1 1) 0) (return 0))
            (if (= (call-leaf ampk_mtl_match (ptr-load-u64 row 2) (ptr-load-u64 env 2) 0 1) 0) (return 1))))
        (if (= (bit-and (ptr-load-u64 env 4) 4294967295) 0)
          (if (or (!= hash (ptr-load-u64 row 3))
                  (and (or (= override 0) (!= compile-tag 0))
                       (= (call-leaf ampk_mtl_match compile-tag tag 0 0) 0)))
            (return 2))))
      (return (if (= (call-leaf ampk_metal_qual_entry_valid row) 0) 4 6)))

    ;; A strict/FTZ pair must describe the same device, including its highest family.
    (def- mtl-paired ((row (ptr u64)) (first (ptr u64))) -> i64
      (if (or (ptr-null? row) (ptr-null? first)) (return 0))
      (let ((binding i64 (ptr-load-u64 row 6)) (first-binding i64 (ptr-load-u64 first 6)))
        (return (if (and (= (shr binding 32) (shr first-binding 32))
                         (!= binding first-binding)
                         (!= (call-leaf ampk_mtl_match (ptr-load-u64 row 0) (ptr-load-u64 first 0) 0 0) 0)
                         (!= (call-leaf ampk_mtl_match (ptr-load-u64 row 7) (ptr-load-u64 first 7) 0 0) 0)) 1 0))))

    ;; Enforce the 48-bit Metal budget and publish outputs only after it fits.
    (def- mtl-budget ((cpu (ptr u64)) (out (ptr u64 mut)) (allow i64) (map-w i64) (margin i64)) -> i64
      (if (ptr-null? cpu) (return 0))
      (let* ((total i64 (ptr-load-u64 cpu 0)) (measured i64 (ptr-load-u64 cpu 2))
             (cap i64 281474976710656))
        (if (u>= (bit-or (bit-or allow map-w) (bit-or total measured)) cap) (return 0))
        (let* ((extra i64 (+ allow map-w)) (total-metal i64 (+ total extra)) (measured-metal i64 (+ measured extra)))
          (if (u>= (bit-or total-metal measured-metal) cap) (return 0))
          (if (not (ptr-null? out))
            (let ((i i64 0) (floor-margin i64 (udiv total-metal 20)))
              (while (< i 11)
                (if (or (ptr-null? cpu) (ptr-null? out)) (return 0))
                (ptr-put-u64! out i (ptr-load-u64 cpu i))
                (set! i (+ i 1)))
              (ptr-put-u64! out 0 total-metal)
              (ptr-put-u64! out 2 measured-metal)
              (ptr-put-u64! out 3 total-metal)
              (if (< floor-margin 33554432) (set! floor-margin 33554432))
              (ptr-put-u64! out 4 (if (u> margin floor-margin) margin floor-margin)))))
        (return 1)))

    ;; Search the env table. Return the picked row address, or 0 and the AMPK_MTL_REJ reason of the furthest stage.
    ;; Of a compatible STRICT/FTZ pair the strict row wins; any other second match makes the table ambiguous.
    (def- mtl-lookup ((env (ptr u64)) (policy i64) (hash i64) (tag i64)) -> (values i64 i64)
      (if (ptr-null? env) (return (values 0 3)))
      (let ((at i64 (ptr-load-u64 env 22)) (left i64 (ptr-load-u64 env 23))
            (seen i64 0) (first i64 0) (matches i64 0) (best i64 0))
        ;; An override entry, inline at byte 56, stands in for the whole table.
        (if (!= (shr (ptr-load-u64 env 3) 32) 0) (progn (set! at (+ (ptr-addr env) 56)) (set! left 1)))
        (if (= at 0) (return (values 0 3)))
        (if (u> left 76861433640456465) (return (values 0 29)))
        (while (> left 0)
          (let-mv ((row (ptr u64)) (unused i64)) (call-leaf mtl-word-ptr at)
            (let ((stage i64 (call-leaf mtl-row-stage row env hash tag)))
              (if (and (= stage 6) (not (ptr-null? row)))
                (let ((prof i64 (bit-and (ptr-load-u64 row 6) 4294967295)))
                  (if (= matches 0) (set! first at)
                    (let-mv ((prev (ptr u64)) (unused-first i64)) (call-leaf mtl-word-ptr first)
                      (if (or (= matches 2) (= (call-leaf mtl-paired row prev) 0)) (return (values 0 29)))))
                  (set! matches (+ matches 1))
                  (cond
                    ((= (ptr-load-u64 row 5) 0) (set! stage 3))
                    ((and (= policy 1) (!= prof 1)) (set! stage 5))
                    (t (if (or (= best 0) (= prof 1)) (set! best at))))))
              (if (> stage seen) (set! seen stage))))
          (set! at (+ at 120))
          (set! left (- left 1)))
        ;; Stages 0..5 map to DEVICE, OS, MSL, NO_ALLOWANCE, BAD_PROFILE, POLICY.
        (return (values best (bit-and (shr 0x1c1d06050403 (* seen 8)) 255)))))

    ;; Return 0 with the row and its budget, or an AMPK_MTL_REJ reason. env carries the resolved host identity and
    ;; the table to search.
    (def ampk_mtl_prefix_eligible ((pi (ptr u64)) (wmode i64) (ios-on-mac i64) (cpu (ptr u64)) (opts (ptr u64))
                                   (qe (ptr u64 mut)) (budget (ptr u64 mut)) (hash i64) (tag (ptr u8))
                                   (env (ptr u64))) -> i64
      (if (or (ptr-null? pi) (ptr-null? cpu) (ptr-null? qe) (ptr-null? env)) (return 1))
      (let ((meta i64 (ptr-load-u64 pi 71)) (policy i64 0) (margin i64 0))
        (if (not (ptr-null? opts))
          (progn (set! policy (bit-and (ptr-load-u64 opts 7) 4294967295)) (set! margin (ptr-load-u64 opts 3))))
        (let-mv ((mp (ptr u32)) (unused i64)) (call-leaf mtl-u32-ptr meta)
          (if (ptr-null? mp) (return 1))
          (if (> policy 1) (return 28))
          (if (!= (ptr-load-u32 mp 0) 1) (return 1)))
        (if (!= (bit-and (bit-or ios-on-mac (ptr-load-u64 env 3)) 4294967295) 0) (return 2))
        (let-mv ((best i64) (reason i64)) (call-leaf mtl-lookup env policy hash (ptr-addr tag))
          (let-mv ((row (ptr u64)) (unused i64)) (call-leaf mtl-word-ptr best)
            (if (ptr-null? row) (return reason))
            (if (= (call-leaf mtl-budget cpu budget (ptr-load-u64 row 5)
                     (if (= (bit-and wmode 4294967295) 1) (ptr-load-u64 cpu 7) 0) margin) 0)
              (return 7))
            (let ((i i64 0))
              (while (< i 15)
                (if (or (ptr-null? row) (ptr-null? qe)) (break))
                (ptr-put-u64! qe i (ptr-load-u64 row i))
                (set! i (+ i 1)))))))
      (return 0))))

;; Plan eligibility and state reset, shared by the Apple and emulated backends.
(def- xa-mlm-metal-state-src ()
  '(;; Index the section table using the slots validated during prefix open.
    (def- mtl-section-size ((m (ptr u64)) (index i64)) -> i64
      (if (or (ptr-null? m) (u>= index 16)) (return 0))
      (return (ptr-load-u64 m (+ 17 (* index 4)))))

    ;; Read the relevant model fields, then return the plan gate's reason.
    (def ampk_mtl_plan_reason ((m (ptr u64)) (env (ptr u64)) (dem (ptr u64 mut))) -> i64
      (let ((i i64 0) (dem-len i64 0))
        (if (not (ptr-null? dem))
          (progn
            (while (< i 6)
              (ptr-put-u64! dem i 0)
              (set! i (+ i 1)))
            (set! dem-len 48)))
        (if (or (ptr-null? m) (ptr-null? env)) (return 1))
        (let* ((meta i64 (ptr-load-u64 m 84))
               (plan i64 (ptr-load-u64 m 266))
               (tens i64 (ptr-load-u64 m 265))
               (plan-index i64 (bit-and (ptr-load-u64 m 81) 4294967295))
               (ten-index i64 (bit-and (ptr-load-u64 m 80) 4294967295)))
          (if (or (= meta 0) (= plan 0) (= tens 0) (= (ptr-load-u64 m 267) 0)
                  (u>= plan-index 16) (u>= ten-index 16))
            (return 1))
          (let-mv ((mp (ptr u32)) (mu i64)) (call-leaf mtl-u32-ptr meta)
            (let-mv ((tp (ptr u32)) (tu i64)) (call-leaf mtl-u32-ptr tens)
              (let-mv ((pp (ptr u32)) (pu i64)) (call-leaf mtl-u32-ptr plan)
                (let* ((step i64 (ptr-load-u64 m 305))
                       (status i64 (call-leaf ampk_mtl_plan_gate mp 512 pp (call-leaf mtl-section-size m plan-index)
                                     tp (call-leaf mtl-section-size m ten-index) env 48 dem dem-len
                                     (bit-and (ptr-load-u64 m 1) 4294967295)
                                     (bit-and step 4294967295) (shr step 32)
                                     (ptr-load-u64 m 95) (ptr-load-u64 m 96) (ptr-load-u64 m 7))))
                  (return status))))))))

    ;; Reset the model's portable Metal state.
    (def ampk_mtl_close ((m (ptr u64 mut))) -> i64
      (if (not (ptr-null? m))
        (let-mv ((active (ptr u32 mut)) (unused i64)) (call-leaf mtl-mut-u32-ptr (+ (ptr-addr m) 3664))
          (ptr-put-u64! m 457 0)
          (if (not (ptr-null? active)) (ptr-put-u32! active 0 0))
          (ptr-put-u64! m 459 0)))
      (return 0))

    ;; The test hooks over the state C keeps under its hook mutex: the 192-byte environment, the buffer limit,
    ;; the command-error mask and its one-shot flag, and the create and footprint callbacks with their contexts.
    ;; Operations 0 to 4 set them, 5 to 8 read or consume them, 9 copies callback a into out, 10 writes the
    ;; live device mock through a and b, 11 snapshots the environment into out and says whether the host
    ;; needs probing, 12 finishes a snapshot with that identity and the built-in table c, and 13 and 14 fill the
    ;; initialization record before and after creation.
    (def ampk_mtl_hook ((s (ptr u64 mut)) (op i64) (a i64) (b i64) (c i64) (out (ptr u64 mut))) -> i64
      (if (ptr-null? s) (return 0))
      (cond
        ((= op 0)
         (let ((i i64 0))
           (let-mv ((e (ptr u64)) (unused i64)) (call-leaf mtl-word-ptr a)
             (while (< i 24)
               (if (ptr-null? s) (break))
               (ptr-put-u64! s i (if (and (not (ptr-null? e)) (!= (bit-and (ptr-load-u64 e 0) 4294967295) 0)) (ptr-load-u64 e i) 0))
               (set! i (+ i 1))))))
        ((and (>= op 1) (<= op 4))
         (let ((at i64 (bit-and (if (>= op 3) (+ 20 (* 2 op)) (+ op 23)) 31)))
           (ptr-put-u64! s at (if (= op 2) (bit-or (bit-and a 4294967295) (shl b 32)) a))
           (if (>= op 3) (ptr-put-u64! s (+ at 1) b))))
        ((= op 5) (return (ptr-load-u64 s 24)))
        ((= op 6) (return (if (= (ptr-load-u64 s 28) 0) 0 1)))
        ((= op 7) (return (if (= (bit-and (ptr-load-u64 s 0) 4294967295) 0) 0 (bit-and (ptr-load-u64 s 4) 4294967295))))
        ((= op 8)
         (let* ((cmd i64 (ptr-load-u64 s 25)) (hit i64 (if (= (bit-and cmd a) 0) 0 1)))
           (if (and (!= hit 0) (!= (shr cmd 32) 0)) (ptr-put-u64! s 25 (bit-and cmd (bit-xor -1 a))))
           (return hit)))
        ((= op 9) (if (or (ptr-null? out) (and (!= a 26) (!= a 28))) (return 0)) (ptr-put-u64! out 0 (ptr-load-u64 s (bit-and a 31))) (ptr-put-u64! out 1 (ptr-load-u64 s (+ (bit-and a 31) 1))))
        ((= op 10)
         (if (or (= (bit-and (ptr-load-u64 s 0) 4294967295) 0) (= (shr (ptr-load-u64 s 4) 32) 0)) (return 0))
         (let-mv ((fam (ptr u32 mut)) (unused i64)) (call-leaf mtl-mut-u32-ptr a)
           (if (not (ptr-null? fam)) (ptr-put-u32! fam 0 (bit-and (ptr-load-u64 s 5) 4294967295))))
         (let-mv ((name (ptr u64 mut)) (unused-n i64)) (call-leaf mtl-mut-word-ptr b)
           (if (not (ptr-null? name)) (ptr-put-u64! name 0 (ptr-load-u64 s 6))))
         (return 1))
        ((= op 11)
         (if (ptr-null? out) (return 0))
         (let ((i i64 0))
           (while (< i 24)
             (if (or (ptr-null? s) (ptr-null? out)) (break))
             (ptr-put-u64! out i (ptr-load-u64 s i))
             (set! i (+ i 1))))
         (return (if (and (= (shr (ptr-load-u64 out 3) 32) 0) (= (ptr-load-u64 out 1) 0) (= (ptr-load-u64 out 2) 0)) 1 0)))
        ((= op 13)
         (if (ptr-null? out) (return 0))
         ;; mtl_init_io: the footprint and hash hooks at word 8 and 9, then the buffer limit and device mock.
         (ptr-put-u64! out 8 (shl (if (= (ptr-load-u64 s 28) 0) 0 1) 32))
         (ptr-put-u64! out 9 (if (= (bit-and (ptr-load-u64 s 0) 4294967295) 0) 0 (bit-and (ptr-load-u64 s 4) 4294967295))))
        ((= op 14)
         (if (ptr-null? out) (return 0))
         (ptr-put-u64! out 5 (ptr-load-u64 s 24))
         (if (and (!= (bit-and (ptr-load-u64 s 0) 4294967295) 0) (!= (shr (ptr-load-u64 s 4) 32) 0))
           (progn (ptr-put-u64! out 6 (ptr-load-u64 s 6))
                  (ptr-put-u64! out 7 (bit-or (bit-and (ptr-load-u64 s 5) 4294967295) 4294967296)))))
        (t
         (if (ptr-null? out) (return 0))
         (if (!= a 0) (progn (ptr-put-u64! out 1 a) (ptr-put-u64! out 2 b)))
         (if (= (ptr-load-u64 out 22) 0) (progn (ptr-put-u64! out 22 c) (ptr-put-u64! out 23 0)))))
      (return 0))

    ;; Report a reason through out, and say whether the model is eligible.
    (def- mtl-report ((out (ptr u32 mut)) (reason i64)) -> i64
      (if (not (ptr-null? out)) (ptr-put-u32! out 0 (bit-and reason 4294967295)))
      (return (if (= reason 0) 1 0)))
    (def ampk_metal_plan_eligible ((m (ptr u64)) (env (ptr u64)) (dem (ptr u64 mut)) (out (ptr u32 mut))) -> i64
      (return (call-leaf mtl-report out (call-leaf ampk_mtl_plan_reason m env dem))))
    (def ampk_mtl_prefix_report ((pi (ptr u64)) (w i64) (ios i64) (cpu (ptr u64)) (o (ptr u64)) (qe (ptr u64 mut))
                                 (b (ptr u64 mut)) (hash i64) (tag (ptr u8)) (env (ptr u64)) (out (ptr u32 mut))) -> i64
      (return (call-leaf mtl-report out (call-leaf ampk_mtl_prefix_eligible pi w ios cpu o qe b hash tag env))))))

;; Command dispatch and the checked parts of the initialization that emulate the Metal backend on non-Apple hosts.
(def- xa-mlm-metal-emulated-src ()
  '(;; Clear the command control block of an initialized model. Return its address, or 0 when the slab cannot hold it.
    (def ampk_mtl_begin_cmd ((m (ptr u64))) -> i64
      (if (or (ptr-null? m) (= (ptr-load-u64 m 457) 0)) (return 0))
      (let* ((slab i64 (ptr-load-u64 m 4)) (size i64 (ptr-load-u64 m 5))
             (off i64 (ptr-load-u64 m 87)) (addr i64 (+ slab off)))
        (if (or (= slab 0) (u< size 64) (u> off (- size 64))) (return 0))
        (let-mv ((ctrl (ptr u32 mut)) (unused i64)) (call-leaf mtl-mut-u32-ptr addr)
          (let ((i i64 0))
            (while (< i 16)
              (if (ptr-null? ctrl) (break))
              (ptr-put-u32! ctrl i 0)
              (set! i (+ i 1))))
          (return addr))))

    ;; Pick the first largest logit by its order-preserving IEEE-754 integer key, with -0 equal to +0. Write the index
    ;; and value to the control block and the token. Return AMPK_OK, ERR_NONFINITE or ERR_BACKEND.
    (def ampk_mtl_sample_argmax ((m (ptr u64)) (ctrl (ptr u32 mut)) (token (ptr u32 mut))) -> i64
      (if (ptr-null? m) (return 8))
      (let-mv ((meta (ptr u32)) (mu i64)) (call-leaf mtl-u32-ptr (ptr-load-u64 m 84))
        (let-mv ((logits (ptr u32)) (lu i64)) (call-leaf mtl-u32-ptr (ptr-load-u64 m 276))
          (if (or (ptr-null? meta) (ptr-null? logits)) (return 8))
          (let ((vocab i64 (ptr-load-u32 meta 16)) (best i64 0) (bits i64 0) (best-key i64 0) (index i64 0))
            (if (or (= vocab 0) (> vocab 134217728) (u> (* vocab 4) (ptr-load-u64 m 290))) (return 8))
            (while (< index vocab)
              (if (ptr-null? logits) (break))
              (let ((word i64 (ptr-load-u32 logits index)))
                (if (= (bit-and word 2139095040) 2139095040) (return 5))
                (let* ((value i64 (if (= word 2147483648) 0 word))
                       (key i64 (bit-xor value (if (= (bit-and value 2147483648) 0) 2147483648 4294967295))))
                  (if (> key best-key)
                    (progn (set! best-key key) (set! best index) (set! bits word)))))
              (set! index (+ index 1)))
            (if (or (ptr-null? ctrl) (ptr-null? token)) (return 8))
            (ptr-put-u32! ctrl 1 (bit-and best 4294967295))
            (ptr-put-u32! ctrl 2 (bit-and bits 4294967295))
            (ptr-put-u32! token 0 (bit-and best 4294967295)))))
      (return 0))

    ;; Check the row, plan and compile identity before any object exists.
    ;; The init checks and steps return 0, or the AMPK_MTL_REJ reason in bits 8.. with the ampk_run.c message number below it.
    (def ampk_mtl_init_check ((m (ptr u64)) (qe (ptr u64)) (hash i64) (tag (ptr u8)) (skip-hash i64)) -> i64
      (if (or (= (call-leaf ampk_metal_qual_entry_valid qe) 0) (ptr-null? qe)) (return 7425))
      (let-mv ((env (ptr u64)) (unused i64)) (call-leaf mtl-word-ptr (+ (ptr-addr qe) 72))
        (let-mv ((none (ptr u64 mut)) (ignored i64)) (call-leaf mtl-mut-word-ptr 0)
          (let ((reason i64 (call-leaf ampk_mtl_plan_reason m env none)))
            (if (!= reason 0) (return (+ 2 (shl reason 8)))))))
      (if (and (= (bit-and skip-hash 4294967295) 0)
               (or (!= (ptr-load-u64 qe 3) hash)
                   (= (call-leaf ampk_mtl_match (ptr-load-u64 qe 4) (ptr-addr tag) 0 0) 0)))
        (return 1283))
      (return 0))

    ;; Compare the hooked device identity in io with the row, then check the buffer limits and keep them in io.
    (def- mtl-init-created ((m (ptr u64)) (qe (ptr u64)) (io (ptr u64 mut))) -> i64
      (if (or (ptr-null? m) (ptr-null? qe) (ptr-null? io)) (return 5384))
      (let ((device i64 (ptr-load-u64 io 7)))
        (if (!= (shr device 32) 0)
          (if (or (!= (bit-and device 4294967295) (shr (ptr-load-u64 qe 6) 32))
                  (= (call-leaf ampk_mtl_match (ptr-load-u64 io 6) (ptr-load-u64 qe 7) 0 0) 0)) (return 7685))))
      (ptr-put-u64! io 3 (ptr-load-u64 qe 5))
      (ptr-put-u64! io 4 (if (= (bit-and (ptr-load-u64 m 2) 4294967295) 1) (ptr-load-u64 m 7) 0))
      (let-mv ((tens (ptr u64)) (unused i64)) (call-leaf mtl-word-ptr (ptr-load-u64 m 265))
        (let-mv ((limits (ptr u64 mut)) (unused-l i64)) (call-leaf mtl-mut-word-ptr (+ (ptr-addr io) 24))
          (let ((rc i64 (call-leaf ampk_mtl_init_check_bufs tens
                          (call-leaf mtl-section-size m (bit-and (ptr-load-u64 m 80) 4294967295)) limits 16
                          (ptr-load-u64 m 96) (ptr-load-u64 io 5))))
            (if (= rc 27) (return 6918))
            (if (= rc 21) (return 5384))
            (return (if (= rc 0) 0 5383))))))

    ;; Advance the init of m on the row qe. Returns -1 to have C measure the footprint, -2 to have it create the object,
    ;; and otherwise the result, with the model's stats and context set. io is mtl_init_io of ampk_run.c: the step, the
    ;; measured bytes, those before the object existed, the two limits, the buffer limit hook, the device name, then the
    ;; int words family, mock, ok (the last measurement succeeded), fp (there is a footprint hook) and skip.
    (def ampk_mtl_init_next ((m (ptr u64 mut)) (qe (ptr u64)) (io (ptr u64 mut)) (hash i64) (tag (ptr u8))) -> i64
      (if (or (ptr-null? m) (ptr-null? qe) (ptr-null? io)) (return 7425))
      (let ((step i64 (ptr-load-u64 io 0)) (hook i64 (ptr-load-u64 io 8)) (bytes i64 (ptr-load-u64 io 1)) (rc i64 0))
        (ptr-put-u64! io 0 (+ step 1))
        (cond
          ((= step 0)
           (set! rc (call-leaf ampk_mtl_init_check m qe hash tag (ptr-load-u64 io 9)))
           (if (= rc 0) (if (!= (shr hook 32) 0) (return -1) (progn (ptr-put-u64! io 0 2) (return -2)))))
          ((= step 1)
           (ptr-put-u64! io 2 bytes)
           (if (!= (bit-and hook 4294967295) 0) (return -2))
           (set! rc 6916))
          ((= step 2)
           (set! rc (call-leaf mtl-init-created m qe io))
           (if (and (= rc 0) (!= (shr hook 32) 0)) (return -1)))
          (t
           ;; A second measurement may still find the footprint within the allowance.
           (let ((before i64 (ptr-load-u64 io 2)))
             (if (or (= (bit-and hook 4294967295) 0) (and (u> bytes before) (u> (- bytes before) (ptr-load-u64 io 3))))
               (if (= step 3) (return -1) (set! rc 6921))))))
        (if (= rc 0) (ptr-put-u64! m 457 1))
        (let-mv ((stats (ptr u64 mut)) (unused i64)) (call-leaf mtl-mut-word-ptr (+ (ptr-addr m) 3672))
          (call-leaf ampk_metal_fill_stats stats (if (= rc 0) 1 0) (shr rc 8) (if (>= step 2) 1 0) 0 qe))
        (return rc)))

    ;; The emulated backend has no object to release.
    (def ampk_metal_close ((m (ptr u64 mut))) -> i64 (return (call-leaf ampk_mtl_close m)))))

;; metal_meta_native.o of an Apple image: ampk_metal_host_s.als brings the real commands.
(def xa-mlm-metal-apple-src ()
  (append (xa-mlm-metal-gate-src) (xa-mlm-metal-init-src) (xa-mlm-metal-qual-src) (xa-mlm-metal-state-src)))

;; metal_meta_native.o of every other native target, with the emulated commands.
(def xa-mlm-metal-meta-src ()
  (append (xa-mlm-metal-apple-src) (xa-mlm-metal-emulated-src)))
