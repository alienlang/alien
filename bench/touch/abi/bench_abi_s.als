;;; bench/touch/abi/bench_abi_s.als -- Host data and function symbol addresses for Pure-Alien Touch bench drivers.

(extern-data slab-max "AM_SLAB_MAX")
(extern-data slab-feed "AM_SLAB_FEED")
(extern-data amev-header "am_amev_write_header")
(extern-data ammr-header "am_ammr_write_header")

;; Address of the engine's largest slab preset for app_host.aln.
(def app_abi_slab_max () -> c-ptr (return (extern-addr slab-max)))

;; Address of the feed slab preset.
(def app_abi_slab_feed () -> c-ptr (return (extern-addr slab-feed)))

;; Address of am_amev_write_header.
(def app_abi_amev_header () -> c-ptr (return (extern-addr amev-header)))

;; Address of am_ammr_write_header.
(def app_abi_ammr_header () -> c-ptr (return (extern-addr ammr-header)))
