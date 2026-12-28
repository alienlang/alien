;;; bench/touch/compile/pulse_feed_jni_s.als -- Matched Java+JNI native half of pulse_feed for the docs/TOUCH.md 7.2
;;; compile & iteration suite, paired with PulseFeedBench.java to measure a matched Java + JNI build and link.
;;;
;;; Both exports take the JNIEnv pointer and the class that every static native method receives, and use neither, so no JNI
;;; header is needed. Typed Alien-S lowercases exported names while JNI looks a method up by its exact class and method
;;; name, so the link gives each leaf its JNI name as an alias.
;;;
;;; Build (run_touch_bench.aln has the macOS spelling of the aliases):
;;;   build/alien --allow-static-mut --target x86-64-linux -O2 --verify-ir \
;;;     --file bench/touch/compile/pulse_feed_jni_s.als --out-obj pulse_feed_jni.o
;;;   P=Java_com_alien_touch_bench_PulseFeedBench
;;;   clang -shared -o libpulsefeed_bench.so pulse_feed_jni.o \
;;;     -Wl,--defsym,${P}_nativeBump=pulse_jni_bump -Wl,--defsym,${P}_nativeHash=pulse_jni_hash

(static-i64 bumped 0)

;; Fold one byte into the FNV-1a state `h`.
(def- fnv_byte ((h i64) (b i64)) -> i64
  (return (* (bit-xor h b) 1099511628211)))

;; static native void nativeBump(): count one like.
(def pulse_jni_bump ((env i64) (cls i64)) -> i64
  (static-set! bumped (+ (static-get bumped) 1))
  (return 0))

;; static native long nativeHash(): FNV-1a of the text "likes=<count>".
(def pulse_jni_hash ((env i64) (cls i64)) -> i64
  (let ((h i64 0xcbf29ce484222325) (v i64 (static-get bumped)) (d i64 1) (i i64 0))
    (while (< i 6)
      (set! h (call-leaf fnv_byte h (at (bytes "likes=") i)))
      (set! i (+ i 1)))
    (while (u<= 10 (udiv v d)) (set! d (* d 10)))
    (while (!= d 0)
      (set! h (call-leaf fnv_byte h (+ 48 (udiv v d))))
      (set! v (urem v d))
      (set! d (udiv d 10)))
    (return h)))
