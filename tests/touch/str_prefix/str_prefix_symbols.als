;;; Address-only linker imports. The Alien caller uses the live header's inspected narrow C ABI.
(extern-data wrap "am_layout_flags_wrap")
(extern-data align_content "am_layout_flags_align_content")
(extern-data rtl "am_layout_flags_rtl")
(extern-data pack "am_layout_flags_pack")

;; Return the actual compiled public helper's address, never a copied implementation.
(def sp_layout_fn ((kind i64)) -> i64
  (return (cond ((= kind 0) (extern-addr wrap))
                ((= kind 1) (extern-addr align_content))
                ((= kind 2) (extern-addr rtl))
                ((= kind 3) (extern-addr pack))
                (t 0))))
