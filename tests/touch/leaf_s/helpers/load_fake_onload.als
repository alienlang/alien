;; JNI_OnLoad refuses the load: the low 32 bits of i64 -1 are the jint JNI_ERR value on both Linux targets.
(def fake_jni_onload ((vm i64) (r i64)) -> i64
  (attrs (link-name "JNI_OnLoad"))
  (return -1))
