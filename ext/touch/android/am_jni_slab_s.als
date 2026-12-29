;;; ext/touch/android/am_jni_slab_s.als -- Slab preset addresses for the Touch Android JNI bridge.
;;;
;;; The engine copies *cfg at create (app->cfg = *cfg), so the bridge may pass its own copy
;;; of each preset. The four rows below are byte-exact copies of AM_SLAB_WIDGET/COMPACT/FEED/
;;; MAX from ext/touch/core/am_runtime.c ("Frozen: hosts and their recorded patches depend on
;;; every tier"). Validation alone wouldn't catch a plausible wrong tier, so the JNI leaf
;;; suite links the real runtime and compares all four rows byte for byte.
;;;
;;; Compile with --alien-s --hidden --allow-static-mut -O2 --verify-ir (no extern-c needed).

(static-data slab-widget (array u32 17)
  (32768 16384 32768 32768 32768 12288 24576 16384 128 64 16384 32768 32768 512 512 32768 4096))
(static-data slab-compact (array u32 17)
  (131072 65536 131072 131072 65536 16384 98304 65536 512 256 65536 131072 131072 2048 2048 262144 32768))
(static-data slab-feed (array u32 17)
  (262144 262144 524288 393216 196608 32768 393216 131072 2048 1024 131072 393216 262144 4096 4096 262144 32768))
(static-data slab-max (array u32 17)
  (4194304 4194304 16777216 8388608 4194304 262144 6291456 1048576 16384 8192 2097152 4194304 4194304 65536 65536 3145728 262144))
(const-ptr-table am_jni_slab_addrs ((static-addr slab-widget) (static-addr slab-compact)
                                    (static-addr slab-feed) (static-addr slab-max)))

;; Address of the slab preset for tiers 3 (widget), 1 (compact), 2 (feed), 0 (max).
(def am_jni_slab_widget () -> i64 (return (table-ref am_jni_slab_addrs 0)))
(def am_jni_slab_compact () -> i64 (return (table-ref am_jni_slab_addrs 1)))
(def am_jni_slab_feed () -> i64 (return (table-ref am_jni_slab_addrs 2)))
(def am_jni_slab_max () -> i64 (return (table-ref am_jni_slab_addrs 3)))
