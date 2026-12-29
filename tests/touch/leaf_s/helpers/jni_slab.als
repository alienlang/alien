;;; tests/touch/leaf_s/helpers/jni_slab.als -- Byte comparison of the JNI bridge's
;;; four slab presets against the real runtime constants. The program links the
;;; actual am_runtime object, so a plausible but wrong tier in am_jni_slab_s.als
;;; fails here even though it would pass validation. Exit 1 to 4 names the tier
;;; that drifted (widget, compact, feed, max); the suite also runs a doubled
;;; compact tier and requires exit 2.
;;;
;;; Compile with --alien-s --allow-extern-c -O2 --verify-ir and
;;; --allow-extern-object "AM_SLAB_WIDGET:1:1:linker,..." for the four constants.

(extern-object slab-widget "AM_SLAB_WIDGET" u8 :linker)
(extern-object slab-compact "AM_SLAB_COMPACT" u8 :linker)
(extern-object slab-feed "AM_SLAB_FEED" u8 :linker)
(extern-object slab-max "AM_SLAB_MAX" u8 :linker)
(extern-c b_widget "am_jni_slab_widget" () -> i64)
(extern-c b_compact "am_jni_slab_compact" () -> i64)
(extern-c b_feed "am_jni_slab_feed" () -> i64)
(extern-c b_max "am_jni_slab_max" () -> i64)
(extern-c c_write "write" ((fd i64) (pp (ptr u8)) (nn i64)) -> i64)

;; One byte of an address.
(def- bytes-at ((aa i64)) -> (values (ptr u8) i64) (return (values aa 0)))
(def- byte ((aa i64)) -> i64
  (let-mv ((pp (ptr u8)) (zz i64)) (call-leaf bytes-at aa) (return (ptr-load-u8 pp zz))))

;; 1 when the 68 bytes of one AmSlabConfig (17 u32 fields) match exactly.
(def- same ((aa i64) (bb i64)) -> i64
  (let ((ii i64 0))
    (while (< ii 68)
      (if (!= (call-leaf byte (+ aa ii)) (call-leaf byte (+ bb ii))) (return 0))
      (set! ii (+ ii 1)))
    (return 1)))

;; An address from the pointer table, so no leaf mixes static addresses with calls.
(def- runtime-addr ((kk i64)) -> i64 (return (table-ref runtime-slabs kk)))
(const-ptr-table runtime-slabs
  ((link-addr slab-widget) (link-addr slab-compact) (link-addr slab-feed) (link-addr slab-max)))

;; The success line.
(def- say-ok () -> i64 (c_write 1 (bytes "JNI_SLAB_OK\n") 12) (return 0))

;; Compare every preset, naming the first tier that drifted.
(def jni_slab_main ((argc i64) (argv i64)) -> i32
  (if (= (call-leaf same (b_widget) (call-leaf runtime-addr 0)) 0) (return 1))
  (if (= (call-leaf same (b_compact) (call-leaf runtime-addr 1)) 0) (return 2))
  (if (= (call-leaf same (b_feed) (call-leaf runtime-addr 2)) 0) (return 3))
  (if (= (call-leaf same (b_max) (call-leaf runtime-addr 3)) 0) (return 4))
  (return (call-leaf say-ok)))
