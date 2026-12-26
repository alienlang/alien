;;; Compose with the actual platform and Capstone leaves, not external prototypes.
;;; The frame is either the 1288-byte floor context (CRC only) or the full 415936-byte
;;; Stage-1 workspace. Offsets in cmd[2..4] are relative to the selected context.

;; Break-before-make orchestration supplies only these three operations.
(def a64_mmu_pte_act ((act i64) (arg i64) (flags i64)) -> i64
  (if (= act 1) (return (call-leaf a64_pte_encode arg flags)))
  (if (= act 2) (return (call-leaf a64_pte_classify arg)))
  (if (= act 3) (return (call-leaf a64_pte_tombstone)))
  (return -22))

;; The independently verified ML-DSA object uses a separate 64 KiB scratch area.
;; kcore passes its raw status, never a truthy value: only zero means success.
(def a64_s1_cap_act ((s1 (slice u8 mut)) (workspace (slice u8 mut)) (digest (slice u8 mut))) -> i64
  (if (< (len s1) 1288) (return -14))
  ;; While dispatching, cmd[1] holds the action; the caller replaces it with the result.
  (let ((act i64 (load-u64 s1 560)) (a i64 (load-u64 s1 568)) (b i64 (load-u64 s1 576)) (c i64 (load-u64 s1 584)))
    (if (= act 4)
      (progn
        (slice-sub crc s1 a b)
        (return (call-leaf cap_crc32c crc b))))
    (if (or (!= (len s1) 415936) (!= (len workspace) 8192)) (return -14))
    (if (or (= act 5) (= act 6))
      (progn
        (slice-sub aosc s1 20656 8192)
        (slice-sub h aosc a 128)
        (if (= act 5) (return (call-leaf cap_aosc_valid h)))
        (return (call-leaf cap_aosc_check h))))
    (if (= act 7)
      (progn
        (slice-sub hdr s1 1704 20)
        (return (call-leaf cap_aosslot1_frame_check hdr a))))
    (if (and (>= act 8) (<= act 10))
      (let ((off i64 (if (= act 10) 10416 a)) (n i64 (if (= act 10) a b))
            (dst i64 (if (= act 10) b c)) (rc i64 -1))
        ;; Enforce disjointness even if an action changes: scratch occupies [12464,20656).
        (if (or (and (= act 10) (u> n 2048))
                (and (u< off 20656) (or (u> off 12464) (u> n (- 12464 off))))
                (and (u< dst 20656) (u> dst 12432))) (return -14))
        (slice-sub data s1 off n)
        (slice-sub scratch workspace 0 512)
        (if (!= (len digest) 32) (return -14))
        (cond ((= act 8) (set! rc (call-leaf cap_sha256 data digest scratch)))
              ((= act 9) (set! rc (call-leaf cap_aosb1_leaf data digest scratch)))
              (else (set! rc (call-leaf cap_aosb1_node data digest scratch))))
        (if (= rc 0) (slice-memcpy! s1 dst digest 0 32))
        (return rc)))
    (if (= act 11)
      (progn
        (slice-sub pksig s1 2200 96)
        (slice-sub stmt s1 2160 40)
        (put-u64! s1 2144 (if (= (call-leaf cap_ed25519_verify pksig stmt workspace) 1) 1 0))
        (put-u64! s1 2152 (if (= a 0) 1 0))
        (return 0)))
    (if (= act 12)
      (progn
        (slice-sub sig_args s1 5656 664)
        (slice-sub args sig_args 0 (load-u64 s1 2096))
        (return (call-leaf cap_hybrid_sig_count args))))
    (if (= act 13)
      (progn
        (slice-sub ba s1 1424 144)
        (return (call-leaf cap_ba_release_admit ba))))
    (if (= act 14)
      (progn
        (slice-sub img s1 a b)
        (return (call-leaf elf_hdr_check_a64 img))))
    (return -22)))
