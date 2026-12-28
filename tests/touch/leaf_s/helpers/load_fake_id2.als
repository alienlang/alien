;; Stand-in JNI leaf returning packed id 2; the unused jint op occupies the same integer ABI slot as i64.
(def fake_leaf_scalar ((e i64) (k i64) (op i64) (a i64) (b i64) (c i64) (d i64) (f i64) (g i64) (h i64)) -> i64
  (attrs (link-name "Java_com_alien_touch_AlienJniBridge_nativeLeafScalar"))
  (return 2))
