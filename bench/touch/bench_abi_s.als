;;; Addresses of engine slab presets and the exact-width AMEV and AMMR header writer functions.

(extern-data slab-max "AM_SLAB_MAX")
(extern-data slab-feed "AM_SLAB_FEED")
(extern-data amev-header "am_amev_write_header")
(extern-data ammr-header "am_ammr_write_header")

;; Largest slab used by the frame and turn benchmarks.
(def app_abi_slab_max () -> c-ptr (return (extern-addr slab-max)))

;; Feed slab used by the live-edit benchmark.
(def app_abi_slab_feed () -> c-ptr (return (extern-addr slab-feed)))

;; Function addresses for the host's exact-width indirect codec calls.
(def app_abi_amev_header () -> c-ptr (return (extern-addr amev-header)))

;; AMMR uses the same checked address route for its uint16_t round field.
(def app_abi_ammr_header () -> c-ptr (return (extern-addr ammr-header)))
