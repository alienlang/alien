;;; Stand-ins for the sanitizer runtimes in the AArch64 attention stack build, which has no libc. attn_stack.aln binds each
;;; __asan_ and __ubsan_ symbol that the instrumented code needs to one of these leaves, and rt_attn_stack.aln maps the shadow.

;; __asan_option_detect_stack_use_after_return: a fake stack would take the scratch off the real one.
(static-u32 asan_fake_stack 0 :export)

;; Set n shadow bytes.
(def- fill ((p (ptr u8 mut)) (n i64) (value i64)) -> i64
  (let ((i i64 0))
    (while (< i n) (ptr-put-u8! p i value) (set! i (+ i 1)))
    (return 0)))

;; void __asan_set_shadow_00(uptr, uptr) and __asan_set_shadow_f8: make stack addressable, and end its scope.
(def asan_shadow_00 ((p (ptr u8 mut)) (n i64)) -> i64 (return (call-leaf fill p n 0)))
(def asan_shadow_f8 ((p (ptr u8 mut)) (n i64)) -> i64 (return (call-leaf fill p n 0xf8)))

;; Every registration and report. No check may fail here, so any of them ends the run with exit status 97.
(def asan_report () -> i64 (return (linux-syscall 94 97)))
