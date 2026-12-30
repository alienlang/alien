;;; The engine's smallest slab preset. An exported Alien-S static is hidden, so the studio
;;; host cannot find it by name at run time and takes its address from this leaf instead.
(extern-data widget "am_slab_widget")

(def studio_slab_widget () -> c-ptr (return (extern-addr widget)))
