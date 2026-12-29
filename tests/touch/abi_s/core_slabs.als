;;; Preset identity is observable: return the actual engine objects, not copies.
(extern-data widget "AM_SLAB_WIDGET")
(extern-data compact "AM_SLAB_COMPACT")
(extern-data feed "AM_SLAB_FEED")
(extern-data maximal "AM_SLAB_MAX")

;; Every unrecognized index selects the max preset, including negative IDs.
(def am_t_slab_preset ((id i32)) -> c-ptr
  (return (cond ((= id 0) (extern-addr widget))
                ((= id 1) (extern-addr compact))
                ((= id 2) (extern-addr feed))
                (t (extern-addr maximal)))))
