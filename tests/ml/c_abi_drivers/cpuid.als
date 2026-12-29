;; Stores EAX, EBX, ECX and EDX of CPUID leaf fn, subleaf sub, at regs. This is a module of its own because x64-cpuid needs the
;; bare-metal target; the instruction itself is unprivileged.
(def probe_cpuid ((fn i64) (sub i64) (regs (slice u8 mut))) -> i64
  (let-mv ((a i64) (b i64) (c i64) (d i64)) (x64-cpuid fn sub)
    (put-u32! regs 0 a)
    (put-u32! regs 4 b)
    (put-u32! regs 8 c)
    (put-u32! regs 12 d))
  (return 0))
