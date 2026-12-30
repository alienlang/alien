;;; A scripted operating system for the AArch64 CPU probes of runtime/ampk_cpu_s.als, on any host. cpu_probe.aln renames
;;; the probes' getauxval and sysctlbyname to the leaves below, and cpu_probe_driver.aln writes the script.

(const-cstr dotprod_key "hw.optional.arm.FEAT_DotProd")
(const-cstr i8mm_key "hw.optional.arm.FEAT_I8MM")
;; 0 and 1 are AT_HWCAP and AT_HWCAP2. 2 to 5 are what sysctlbyname returns and writes for DotProd, then for I8MM.
(static-buf script 48 :align 8)
;; 0 counts the queries, 1 those that no operating system would answer.
(static-buf log 16 :align 8)

(def ampk_test_os_set ((slot u64) (value u64)) -> void
  (if (u< slot 6) (put-u64! script (* slot 8) value))
  (return))

(def ampk_test_os_reset () -> void
  (put-u64! log 0 0)
  (put-u64! log 8 0)
  (return))

(def ampk_test_os_count ((slot u64)) -> u64
  (return (if (u< slot 2) (load-u64 log (* slot 8)) 0)))

(def ampk_test_getauxval ((type u64)) -> u64
  (put-u64! log 0 (+ (load-u64 log 0) 1))
  (if (= type 16) (return (load-u64 script 0)))
  (if (= type 26) (return (load-u64 script 8)))
  (put-u64! log 8 (+ (load-u64 log 8) 1))
  (return 0))

(def- same ((name (ptr u8)) (key (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len key))
      (let ((c i64 (ptr-load-u8 name i)))
        (if (!= c (at key i)) (return 0))
        (if (= c 0) (return 1)))
      (set! i (+ i 1)))
    (return (if (= (ptr-load-u8 name i) 0) 1 0))))

;; The value is written even when the call fails, so a probe that ignores the result reports a feature that is not there.
(def ampk_test_sysctlbyname ((name (ptr u8)) (old (ptr u32 mut)) (size (ptr u64 mut)) (new c-ptr) (new_size u64)) -> i32
  (put-u64! log 0 (+ (load-u64 log 0) 1))
  (let ((slot i64 -1))
    (if (= (call-leaf same name dotprod_key) 1) (set! slot 16))
    (if (= (call-leaf same name i8mm_key) 1) (set! slot 32))
    (if (or (< slot 0) (!= (ptr-load-u64 size 0) 4) (!= new 0) (!= new_size 0))
      (progn
        (put-u64! log 8 (+ (load-u64 log 8) 1))
        (return -1)))
    (ptr-put-u32! old 0 (load-u64 script (+ slot 8)))
    (return (if (= (load-u64 script slot) 0) 0 -1))))
