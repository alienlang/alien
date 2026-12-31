;;; Symbols whose address the historical-runtime driver passes to C. The pinned C runtimes define their slab tiers
;;; under the C names, so this leaf references exactly those and nothing the port introduced.

(extern-object slab-widget "AM_SLAB_WIDGET" u8 :linker)
(extern-object slab-compact "AM_SLAB_COMPACT" u8 :linker)
(extern-object ack-effects "am_app_ack_effects" u8 :linker)

;; The widget tier, the compact tier, or the acknowledgement entry point.
(def am_probe_symbol ((k i64)) -> i64
  (return (cond ((= k 0) (link-addr slab-widget)) ((= k 1) (link-addr slab-compact)) (t (link-addr ack-effects)))))
