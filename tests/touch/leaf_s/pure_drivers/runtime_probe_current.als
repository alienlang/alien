;;; Symbols whose address the current-runtime driver passes to C. The Typed Alien-S runtime names its slab tiers in
;;; lower case, and only the current link may reference those names.

(extern-object slab-widget "am_slab_widget" u8 :linker)
(extern-object slab-compact "am_slab_compact" u8 :linker)
(extern-object ack-effects "am_app_ack_effects" u8 :linker)

;; The widget tier, the compact tier, or the acknowledgement entry point.
(def am_probe_symbol ((k i64)) -> i64
  (return (cond ((= k 0) (link-addr slab-widget)) ((= k 1) (link-addr slab-compact)) (t (link-addr ack-effects)))))
