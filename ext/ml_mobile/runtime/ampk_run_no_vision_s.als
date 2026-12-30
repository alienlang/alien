
;;; A runtime without the vision encoder.
(def ampk_image_embed ((m word) (rgb word) (n word) (w i32) (h i32) (stride i32) (out word) (dim word) (e (ptr RunErrBytes mut))) -> u32
  (attrs (visibility default))
  (return (run-report e (if (= m 0) 7 41) 0)))
