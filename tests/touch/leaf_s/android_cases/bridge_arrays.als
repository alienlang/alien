;;; Delta and effect entries of the JNI bridge, staged through jni_arrays like the wrapper calls. Only the bridge program
;;; (programs.aln) links am_jni_bridge.c, so these live here separately from the shared staging helpers in jni_arrays.als.

;; Delta rebuild reads two arrays and returns a fresh byte array.
(extern-leaf raw_delta "Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdp" ((e i64) (k i64) (a i64) (b i64)) -> i64)
(extern-leaf raw_delta_unverified "Java_com_alien_touch_AlienJniBridge_nativeApplyDeltaAmdpUnverified"
  ((e i64) (k i64) (a i64) (b i64)) -> i64)
(def- t_delta ((e i64) (k i64) (a i64) (b i64)) -> i64
  (call-leaf jni-stage a 1 b 1 (call-leaf slot e 100) 2)
  (return (call-leaf jni-unstage (call-leaf raw_delta e k a b))))
(def- t_delta_unverified ((e i64) (k i64) (a i64) (b i64)) -> i64
  (call-leaf jni-stage a 1 b 1 (call-leaf slot e 100) 2)
  (return (call-leaf jni-unstage (call-leaf raw_delta_unverified e k a b))))

;; Effect reads publish either into the provided byte array or a fresh one, with a separate one-int length result.
(extern-leaf raw_effects "Java_com_alien_touch_AlienJniBridge_nativeReadEffectsInto" ((e i64) (k i64) (h i64) (b i64) (n i64)) -> i64)
(def- t_effects ((e i64) (k i64) (h i64) (b i64) (n i64)) -> i64
  (call-leaf jni-stage b 2 n 2 (call-leaf slot e 100) 2)
  (return (call-leaf jni-unstage (call-leaf raw_effects e k h b n))))
