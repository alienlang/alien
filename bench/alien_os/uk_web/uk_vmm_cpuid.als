;; CPUID leaf 1 ECX << 32 | leaf 0x80000007 EDX, where a leaf above the processor's maximum counts as 0. This is a module
;; of its own because x64-cpuid needs the bare-metal target; the instruction itself is unprivileged.
(def uk_vmm_cpuid () -> i64
  (let ((hi i64 0) (lo i64 0))
    (let-mv ((m i64) (_b i64) (_c i64) (_d i64)) (x64-cpuid 0 0)
      (if (>= m 1)
        (let-mv ((_a1 i64) (_b1 i64) (c1 i64) (_d1 i64)) (x64-cpuid 1 0)
          (set! hi c1))))
    (let-mv ((x i64) (_b2 i64) (_c2 i64) (_d2 i64)) (x64-cpuid 0x80000000 0)
      (if (>= x 0x80000007)
        (let-mv ((_a3 i64) (_b3 i64) (_c3 i64) (d3 i64)) (x64-cpuid 0x80000007 0)
          (set! lo d3))))
    (return (bit-or (shl hi 32) lo))))
