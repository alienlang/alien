;;; Preset identity is observable: return the actual engine objects, not copies.
(extern-data widget "am_slab_widget")
(extern-data compact "am_slab_compact")
(extern-data feed "am_slab_feed")
(extern-data maximal "am_slab_max")

;; Every unrecognized index selects the max preset, including negative IDs.
(def am_t_slab_preset ((id i32)) -> c-ptr
  (return (cond ((= id 0) (extern-addr widget))
                ((= id 1) (extern-addr compact))
                ((= id 2) (extern-addr feed))
                (t (extern-addr maximal)))))
