;;; Every shipped iOS leaf at, below and above its limits, over all rows of its tables, on NULL pointers, and on inputs cut short. The
;;; expected values are fixed. uk_checks of ios_uikit_cases.als runs these after its own groups; check ids go on from there. A NULL slice
;;; can't be written in Typed Alien-S, so ios_uikit_boundary.aln passes those.

;; 1 when element i of p is v thousandths.
(def- mi ((p (ptr f64)) (i i64) (v i64)) -> i64 (return (f64-lt (f64-abs (f64- (ptr-load-f64 p i) (f64/ (i64->f64 v) 1000.0))) 0.000000001)))
;; Four and more thousandths from element i on.
(def- mi4 ((p (ptr f64)) (i i64) (a i64) (b i64) (c i64) (d i64)) -> i64
  (return (if (and (= (call-leaf mi p i a) 1) (= (call-leaf mi p (+ i 1) b) 1) (= (call-leaf mi p (+ i 2) c) 1) (= (call-leaf mi p (+ i 3) d) 1)) 1 0)))
;; Set n doubles from element 0 to v.
(def- fillf ((p (ptr f64 mut)) (n i64) (v f64)) -> i64
  (let ((i i64 0)) (while (< i n) (ptr-put-f64! p i v) (set! i (+ i 1))) (return 0)))

;; ---- Numbers ----

;; Rows (input expected) of the font weight index.
(const-table WEIGHTS (array i64 28) (100 0 300 0 301 1 400 1 499 1 500 2 599 2 600 3 699 3 700 4 799 4 800 5 801 5 900 5))
;; Rows (color dark) on both sides of luma 0.28: gray, red, green and blue.
(const-table LUMAS (array i64 16) (0x474747FF 1 0x484848FF 0 0xEE0000FF 1 0xEF0000FF 0 0x007900FF 1 0x007A00FF 0 0x0000FFFF 1 0xFFFFFFFF 0))
(def- e_numbers ((m i64)) -> i64
  (let ((i i64 0) (inf f64 (f64/ 1.0 0.0)))
    (while (< i 28) (if (!= (call-leaf am_uikit_s_weight_idx (at WEIGHTS i)) (at WEIGHTS (+ i 1))) (return 189)) (set! i (+ i 2)))
    (set! i 0)
    (while (< i 16) (if (!= (call-leaf am_uikit_s_rgba_dark (at LUMAS i)) (at LUMAS (+ i 1))) (return 190)) (set! i (+ i 2)))
    (if (or (!= (call-leaf am_uikit_s_q4 0.03125) 1) (!= (call-leaf am_uikit_s_q4 0.03124) 0) (!= (call-leaf am_uikit_s_q4 134217727.875) 2147483646)
            (!= (call-leaf am_uikit_s_q4 134217727.9375) 2147483647) (!= (call-leaf am_uikit_s_q4 134217728.0) 2147483647) (!= (call-leaf am_uikit_s_q4 inf) 2147483647)
            (!= (call-leaf am_uikit_s_q4 -134217727.9375) -2147483647) (!= (call-leaf am_uikit_s_q4 -134217728.0) -2147483648)
            (!= (call-leaf am_uikit_s_q4 -134217728.0625) -2147483648)) (return 191))
    ;; ceil, the line limit, the width limit, and values that are not finite.
    (if (or (!= (call-leaf am_uikit_s_measure_pack 10.0 20.0 10.0 2 160) (bit-or (shl 160 32) 320)) (!= (call-leaf am_uikit_s_measure_pack 10.0 20.5 10.0 2 159) (bit-or (shl 159 32) 320))
            (!= (call-leaf am_uikit_s_measure_pack 10.001 19.5 10.0 2 161) (bit-or (shl 161 32) 320)) (!= (call-leaf am_uikit_s_measure_pack 10.001 20.5 10.0 0 1000) (bit-or (shl 176 32) 336))
            (!= (call-leaf am_uikit_s_measure_pack inf inf 10.0 0 2147483647) (bit-or (shl 2147483647 32) 2147483647))
            (!= (call-leaf am_uikit_s_measure_pack (f64/ 0.0 0.0) (f64/ 0.0 0.0) 10.0 0 100) 0) (!= (call-leaf am_uikit_s_measure_pack -0.5 -1.5 10.0 0 100) 4294967280)) (return 192))
    (if (or (!= (call-leaf am_uikit_s_img_cost 0.5 0.5 1.0) 1) (!= (call-leaf am_uikit_s_img_cost 0.5 1.0 1.0) 2) (!= (call-leaf am_uikit_s_img_cost 4096.0 4096.0 1.0) 67108864)
            (!= (call-leaf am_uikit_s_img_cost (f64/ 0.0 0.0) 1.0 1.0) 1) (!= (call-leaf am_uikit_s_img_cost inf 1.0 1.0) 9223372036854775807)) (return 193))
    ;; Rollover comes two short of the limit, lengths end at 65535, and every revision is even.
    (if (or (!= (call-leaf am_uikit_s_text_rev 4294967037 0 65535) 4294967038) (!= (call-leaf am_uikit_s_text_rev 4294967038 0 65535) -1) (!= (call-leaf am_uikit_s_text_rev 0 4294967039 0) -1)
            (!= (call-leaf am_uikit_s_text_rev 4 9 65535) 10) (!= (call-leaf am_uikit_s_text_rev 4 9 65536) 0) (!= (call-leaf am_uikit_s_text_rev 4 9 -1) 0) (!= (call-leaf am_uikit_s_text_rev 0 0 0) 2)
            (!= (call-leaf am_uikit_s_text_rev 5 5 1) 6)) (return 194))
    (if (or (!= (call-leaf am_uikit_s_delta_cap 1 1 1) 1) (!= (call-leaf am_uikit_s_delta_cap 1 1 4098) 4098) (!= (call-leaf am_uikit_s_delta_cap 1 1 4099) 4099) (!= (call-leaf am_uikit_s_delta_cap 1 1 4100) 4099)
            (!= (call-leaf am_uikit_s_delta_cap 1 1 1099511627776) 4099) (!= (call-leaf am_uikit_s_delta_cap 1000 1000 1000) 1000) (!= (call-leaf am_uikit_s_delta_cap 1001 1 1000) -1)
            (!= (call-leaf am_uikit_s_delta_cap 1 0 1000) -1) (!= (call-leaf am_uikit_s_delta_cap 1 1 0) -1)) (return 195))
    (if (or (!= (call-leaf am_uikit_s_map_cap 0 16) 0) (!= (call-leaf am_uikit_s_map_cap 9 16) 32) (!= (call-leaf am_uikit_s_map_cap 1 1) 2) (!= (call-leaf am_uikit_s_map_cap 1073741823 2147483648) 0)
            (!= (call-leaf am_uikit_s_map_cap 536870912 1073741824) 2147483648) (!= (call-leaf am_uikit_s_map_cap 4294967295 1073741824) 2147483648) (!= (call-leaf am_uikit_s_map_cap 4294967295 0) 16)
            (!= (call-leaf am_uikit_s_map_cap 0 -16) -1)) (return 196)))
  (return 0))

;; Rows (sel x value) for all UIKit enum plans.
(const-table ENUMS (array i64 114)
  (0 0 0 0 1 1 0 2 2 0 3 0 1 0 1 1 1 2 1 2 0 1 3 1 2 0 0 2 1 519 2 2 4 2 3 10 2 4 768 2 5 0 3 0 0 3 1 9 3 2 4 3 3 6 3 4 7 3 5 0
   4 0 1 4 1 0 4 2 1 4 3 2 4 4 3 4 5 3 4 6 1 5 1 262146 5 2 16515073 5 4 1082331758595 5 8 17179869188 6 0 2 6 1 1 6 2 7 6 3 2 -1 0 -1 7 0 -1
   7 1 -1))
;; Results of view_slot by kind 0..12, for modes 0 to 3 of a plain node and of an icon.
(const-table SLOTS (array u8 104)
  (0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 2 2 2 2 2 2 2 2 1 1 1 1 1 1 1 1 3 0 0 3 3 0 0 3
   0 6 5 0 4 4 4 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0))
;; Results of tint_step by class 0..3 and node flags 0..15: restore 0, then restore 1 for class 0. 255 is an error.
(const-table TINTS (array u8 80)
  (0 0 255 8 255 0 255 8 255 0 255 8 255 0 255 8   9 9 255 8 255 9 255 8 255 9 255 8 255 9 255 8
   2 0 255 8 255 2 255 8 255 0 255 8 255 2 255 8   3 3 255 8 255 3 255 8 255 3 255 8 255 3 255 8
   0 4 255 8 255 4 255 8 255 12 255 8 255 12 255 8))
;; Actions of focus by desired, direct, window and first responder, from bit 3 down.
(const-table FOCUS (array u8 16) (0 0 0 0 0 1 0 1 0 0 2 0 3 3 2 0))
(def- e_enums ((m i64)) -> i64
  (let ((i i64 0) (k i64 0) (r i64 0))
    (while (< i 114) (if (!= (call-leaf am_uikit_s_ui_enum (at ENUMS i) (at ENUMS (+ i 1))) (at ENUMS (+ i 2))) (return 197)) (set! i (+ i 3)))
    (set! i 0)
    (while (< i 104) (if (!= (call-leaf am_uikit_s_view_slot (shr i 3) (bit-and (shr i 2) 1) (bit-and i 3)) (at SLOTS i)) (return 198)) (set! i (+ i 1)))
    (if (or (!= (call-leaf am_uikit_s_view_slot 5 0 -1) -1) (!= (call-leaf am_uikit_s_view_slot 5 0 4) -1)) (return 198))
    (set! i 0)
    (while (< i 80)
      (set! r (call-leaf am_uikit_s_tint_step (if (< i 64) (shr i 4) 0) (bit-and i 15) (if (< i 64) 0 1)))
      (if (!= (if (< r 0) 255 r) (at TINTS i)) (return 199))
      (set! i (+ i 1)))
    (if (or (!= (call-leaf am_uikit_s_tint_step -1 0 0) -1) (!= (call-leaf am_uikit_s_tint_step 0 -1 0) -1) (!= (call-leaf am_uikit_s_tint_step 0 16 0) -1)
            (!= (call-leaf am_uikit_s_tint_step 0 17 0) -1) (!= (call-leaf am_uikit_s_tint_step 0 0 -1) -1) (!= (call-leaf am_uikit_s_tint_step 0 0 2) -1)) (return 199))
    (set! i 0)
    (while (< i 16)
      (if (!= (call-leaf am_uikit_s_focus (shr i 3) (bit-and (shr i 2) 1) (bit-and (shr i 1) 1) (bit-and i 1)) (at FOCUS i)) (return 200))
      (set! i (+ i 1)))
    ;; The label belongs to the node when it has one and to the view when it had been renamed; bit 0 marks a change of owner.
    (set! i 0)
    (while (< i 8)
      (set! k (bit-and (shr i 1) 1))
      (if (!= (call-leaf am_uikit_s_host_label (shr i 2) k (bit-and i 1)) (if (< i 4) 0 (+ (* 2 k) (if (= k (bit-and i 1)) 0 1)))) (return 201))
      (set! i (+ i 1)))
    ;; Bits 0 and 1 of the mask set traits 8 and 16; mode 1 also clears them.
    (set! i 0)
    (while (< i 8)
      (set! k (bit-or 5 (* 8 (bit-and i 3))))
      (if (or (!= (call-leaf am_uikit_s_a11y_traits 5 i 8 16 0) k) (!= (call-leaf am_uikit_s_a11y_traits 29 i 8 16 0) 29) (!= (call-leaf am_uikit_s_a11y_traits 29 i 8 16 1) k)) (return 202))
      (set! i (+ i 1))))
  (return 0))

;; ---- Text ----

;; Words one after the other, where each starts, and their result: 11 chrome roles, then the roles of the other table.
(const-bytes CHROME "chrome:rootchrome:navchrome:tabbarchrome:glass_pillchrome:tab_activechrome:chipchrome:chip_activechrome:action_btnchrome:fabchrome:cardchrome:heart_burst")
(const-table CHROME_AT (array i64 12) (0 11 21 34 51 68 79 97 114 124 135 153))
(const-table CHROME_IS (array i64 11) (2049 2306 2307 772 5381 4870 5895 4360 4361 522 11))
(const-bytes ROLES "buttonimageheaderlinktextprogressprogressbarsearch")
(const-table ROLES_AT (array i64 9) (0 6 11 17 21 25 33 44 50))
(const-table ROLES_ARE (array i64 8) (1 2 3 4 5 6 6 7))
;; Each word is known as it is, and as nothing with its last byte cut, one more byte, or any one byte changed.
(def- e_words ((m i64)) -> i64
  (local-buf b 32)
  (let ((w i64 0))
    (while (< w 11)
      (let* ((a i64 (at CHROME_AT w)) (n i64 (- (at CHROME_AT (+ w 1)) a)) (i i64 0))
        (slice-memset! b 0 120 32) (slice-memcpy! b 0 CHROME a n)
        (slice-sub whole b 0 n) (slice-sub cut b 0 (- n 1)) (slice-sub more b 0 (+ n 1))
        (if (or (!= (call-leaf am_uikit_s_chrome_bits whole) (at CHROME_IS w)) (!= (call-leaf am_uikit_s_chrome_bits cut) 0) (!= (call-leaf am_uikit_s_chrome_bits more) 0)) (return 203))
        (while (< i n)
          (put! b i (bit-xor (at b i) 1))
          (if (!= (call-leaf am_uikit_s_chrome_bits whole) 0) (return 203))
          (put! b i (bit-xor (at b i) 1))
          (set! i (+ i 1))))
      (set! w (+ w 1)))
    (set! w 0)
    (while (< w 8)
      (let* ((a i64 (at ROLES_AT w)) (n i64 (- (at ROLES_AT (+ w 1)) a)) (i i64 0))
        (slice-memset! b 0 120 32) (slice-memcpy! b 0 ROLES a n)
        (slice-sub whole b 0 n) (slice-sub cut b 0 (- n 1)) (slice-sub more b 0 (+ n 1))
        (if (or (!= (call-leaf am_uikit_s_a11y_role whole) (at ROLES_ARE w)) (!= (call-leaf am_uikit_s_a11y_role cut) 0) (!= (call-leaf am_uikit_s_a11y_role more) 0)) (return 204))
        (while (< i n)
          (put! b i (bit-xor (at b i) 1))
          (if (!= (call-leaf am_uikit_s_a11y_role whole) 0) (return 204))
          (put! b i (bit-xor (at b i) 1))
          (set! i (+ i 1))))
      (set! w (+ w 1))))
  (slice-sub none b 0 0)
  (if (or (!= (call-leaf am_uikit_s_chrome_bits none) 0) (!= (call-leaf am_uikit_s_a11y_role none) 0)) (return 204))
  (return 0))

;; The 27 icon names with the SF Symbol of each.
(const-bytes ICONS
  "heart=heart
heart.fill=heart.fill
comment=bubble.right
share=square.and.arrow.up
send=paperplane
bookmark=bookmark
bookmark.fill=bookmark.fill
more=ellipsis
home=house
home.fill=house.fill
feed=photo.stack.fill
worlds=globe.americas
worlds.fill=globe.americas.fill
albums=square.grid.2x2
albums.fill=square.grid.2x2.fill
studio=slider.horizontal.3
search=magnifyingglass
add=plus.circle
bell=bell
camera=camera
verified=checkmark.seal.fill
sparkles=sparkles
pin=mappin.and.ellipse
refresh=arrow.clockwise
sun=sun.max.fill
moon=moon.stars.fill
expand=arrow.up.left.and.arrow.down.right
")
;; Every icon resolves to its own symbol, semibold only for `.fill`, in a key buffer that fits exactly and in none that is shorter.
(def- e_icons ((m i64)) -> i64
  (local-buf name 24)
  (local-buf out 64)
  (let ((i i64 0) (rows i64 0) (burst i64 0) (n i64 (len ICONS)))
    (while (< i n)
      (let ((k i64 0) (s i64 0) (fill i64 0))
        (while (!= (at ICONS (+ i k)) 61) (put! name k (at ICONS (+ i k))) (set! k (+ k 1)))
        (set! i (+ i (+ k 1)))
        (while (!= (at ICONS (+ i s)) 10) (set! s (+ s 1)))
        (if (> s 5) (if (= (slice-memcmp ICONS (+ i (- s 5)) (bytes ".fill") 0 5) 0) (set! fill 1)))
        (set! burst (bit-and rows 1))
        (slice-memset! out 0 0 64)
        (slice-sub nm name 0 k) (slice-sub fits out 0 (+ s 8)) (slice-sub short out 0 (+ s 7))
        (if (!= (call-leaf am_uikit_s_sf_symbol nm burst short) -1) (return 205))
        (if (!= (call-leaf am_uikit_s_sf_symbol nm burst fits) (+ (+ (+ s 8) (shl s 8)) (+ (shl (+ 5 fill) 16) (shl (if (= burst 1) 68 20) 24)))) (return 205))
        (if (or (!= (slice-memcmp out 0 (bytes "sf:") 0 3) 0) (!= (slice-memcmp out 3 ICONS i s) 0) (!= (at out (+ s 3)) 58) (!= (at out (+ s 4)) (if (= burst 1) 54 50))
                (!= (at out (+ s 5)) (if (= burst 1) 56 48)) (!= (at out (+ s 6)) 58) (!= (at out (+ s 7)) (+ 53 fill))) (return 205))
        (set! i (+ i (+ s 1))) (set! rows (+ rows 1))))
    (if (!= rows 27) (return 205)))
  (if (or (!= (call-leaf am_uikit_s_sf_symbol (bytes "x") -1 out) -1) (!= (call-leaf am_uikit_s_sf_symbol (bytes "x") 2 out) -1)
          (!= (call-leaf am_uikit_s_sf_symbol (bytes "") 0 out) (+ 8 (+ (shl 5 16) (shl 20 24))))) (return 206))
  (return 0))
;; The longest symbol that a key can hold has 247 bytes.
(def- e_long_symbol ((m i64)) -> i64
  (local-buf name 248)
  (local-buf out 256)
  (slice-memset! name 0 97 248)
  (slice-sub most name 0 247)
  (if (or (!= (call-leaf am_uikit_s_sf_symbol most 0 out) (+ (+ 255 (shl 247 8)) (+ (shl 5 16) (shl 20 24)))) (!= (call-leaf am_uikit_s_sf_symbol name 0 out) -1)) (return 206))
  (return 0))

;; Links: every forbidden byte, the prefix with each byte changed, and hosts of any length down to none.
(const-table FORBIDDEN (array u8 6) (63 35 37 64 58 92))
(def- e_links ((m i64)) -> i64
  (local-buf b 16)
  (slice-memcpy! b 0 (bytes "https://a.io/xyz") 0 16)
  (let ((i i64 0))
    (if (!= (call-leaf am_uikit_s_deep_link b) 12) (return 207))
    (while (< i 8)
      (put! b i (bit-xor (at b i) 1))
      (if (!= (call-leaf am_uikit_s_deep_link b) -1) (return 207))
      (put! b i (bit-xor (at b i) 1))
      (set! i (+ i 1)))
    (set! i 0)
    (while (< i 6)
      (put! b 8 (at FORBIDDEN i)) (if (!= (call-leaf am_uikit_s_deep_link b) -1) (return 208)) (put! b 8 97)
      (put! b 15 (at FORBIDDEN i)) (if (!= (call-leaf am_uikit_s_deep_link b) -1) (return 208)) (put! b 15 122)
      (set! i (+ i 1))))
  (slice-sub s7 b 0 7) (slice-sub s8 b 0 8) (slice-sub s9 b 0 9) (slice-sub s12 b 0 12) (slice-sub s13 b 0 13) (slice-sub none b 0 0)
  (if (or (!= (call-leaf am_uikit_s_deep_link s7) -1) (!= (call-leaf am_uikit_s_deep_link s8) 8) (!= (call-leaf am_uikit_s_deep_link s9) 9) (!= (call-leaf am_uikit_s_deep_link s12) 12)
          (!= (call-leaf am_uikit_s_deep_link s13) 12)) (return 207))
  (if (or (!= (call-leaf am_uikit_s_deep_route s8 none) 0) (!= (call-leaf am_uikit_s_deep_route (bytes "https:///x") none) 8) (!= (call-leaf am_uikit_s_deep_route s12 (bytes "a.i")) -1)
          (!= (call-leaf am_uikit_s_deep_route s12 (bytes "a.io")) 0) (!= (call-leaf am_uikit_s_deep_route s13 (bytes "a.io")) 12) (!= (call-leaf am_uikit_s_deep_route s13 (bytes "a.ip")) -1)
          (!= (call-leaf am_uikit_s_deep_route s13 (bytes "b.io")) -1) (!= (call-leaf am_uikit_s_deep_route s12 (bytes "a.iox")) -1) (!= (call-leaf am_uikit_s_deep_route s7 none) -1)) (return 209))
  (return 0))

;; Photo keys of one to nine digits, and the next key with its padding and carries.
(def- photo_is ((key (slice u8)) (off i64) (want (slice u8)) (room i64)) -> i64
  (local-buf b 24)
  (slice-memset! b 0 255 24)
  (slice-sub out b 0 room)
  (let ((n i64 (call-leaf am_uikit_s_photo_next (call-leaf am_uikit_s_photo_key key) off out)))
    (if (!= n (len want)) (return 0))
    (return (if (and (= (slice-memcmp b 0 want 0 n) 0) (= (at b n) 255)) 1 0))))
(def- e_photos ((m i64)) -> i64
  (local-buf b 16)
  (if (or (!= (call-leaf am_uikit_s_photo_key (bytes "photo_")) -1) (!= (call-leaf am_uikit_s_photo_key (bytes "photo_0")) 4294967296)
          (!= (call-leaf am_uikit_s_photo_key (bytes "photo_123456789")) (+ 123456789 (shl 9 32))) (!= (call-leaf am_uikit_s_photo_key (bytes "photo_1234567890")) -1)
          (!= (call-leaf am_uikit_s_photo_key (bytes "photo_1/")) -1) (!= (call-leaf am_uikit_s_photo_key (bytes "photo_1:")) -1)) (return 210))
  (slice-memcpy! b 0 (bytes "photo_12") 0 8) (slice-sub key b 0 8)
  (let ((i i64 0))
    (while (< i 6)
      (put! b i (bit-xor (at b i) 1)) (if (!= (call-leaf am_uikit_s_photo_key key) -1) (return 210)) (put! b i (bit-xor (at b i) 1))
      (set! i (+ i 1))))
  (if (or (= (call-leaf photo_is (bytes "photo_099") 1 (bytes "photo_100") 9) 0) (= (call-leaf photo_is (bytes "photo_999") 1 (bytes "photo_1000") 10) 0)
          (= (call-leaf photo_is (bytes "photo_9") 1 (bytes "photo_10") 8) 0) (= (call-leaf photo_is (bytes "photo_0000000") 1000 (bytes "photo_0001000") 13) 0)
          (= (call-leaf photo_is (bytes "photo_7") 0 (bytes "photo_7") 7) 0)) (return 211))
  (slice-sub six b 0 6)
  (if (or (!= (call-leaf am_uikit_s_photo_next 4294967303 0 six) -1) (!= (call-leaf am_uikit_s_photo_next -1 0 b) -1) (!= (call-leaf am_uikit_s_photo_next 4294967303 -1 b) -1)
          (!= (call-leaf am_uikit_s_photo_next 2199023255552 0 b) -1) (!= (call-leaf am_uikit_s_photo_next (+ 7 (+ (shl 16 32) (shl 1 40))) 0 b) -1)) (return 211))
  (return 0))

;; Image headers. Every signature byte counts, a PNG may have chunks before its data, and one that ends too soon is no image.
(def- e_images ((m i64)) -> i64
  (local-buf b 64)
  (local-buf big 320)
  (slice-sub s15 b 0 15) (slice-sub s16 b 0 16) (slice-sub s44 b 0 44) (slice-sub s45 b 0 45) (slice-sub s32 b 0 32) (slice-sub s33 b 0 33) (slice-sub none b 0 0)
  (let ((i i64 0))
    (slice-memset! b 0 0 64) (put-u32! b 0 0x00FFD8FF)
    (if (or (!= (call-leaf am_uikit_s_img_magic_ok s15) 0) (!= (call-leaf am_uikit_s_img_magic_ok s16) 1) (!= (call-leaf am_uikit_s_img_magic_ok none) 0)) (return 212))
    (while (< i 3)
      (put! b i (bit-xor (at b i) 1)) (if (!= (call-leaf am_uikit_s_img_magic_ok s16) 0) (return 212)) (put! b i (bit-xor (at b i) 1))
      (set! i (+ i 1)))
    ;; Signature, IHDR of 13 bytes, then a second chunk at 33.
    (put-u64! b 0 0x0A1A0A0D474E5089) (put! b 11 13) (slice-memcpy! b 12 (bytes "IHDR") 0 4) (slice-memcpy! b 37 (bytes "IDAT") 0 4)
    (if (or (!= (call-leaf am_uikit_s_img_magic_ok b) 1) (!= (call-leaf am_uikit_s_img_magic_ok s45) 1) (!= (call-leaf am_uikit_s_img_magic_ok s44) 0) (!= (call-leaf am_uikit_s_img_magic_ok s33) 0)
            (!= (call-leaf am_uikit_s_img_magic_ok s32) 0)) (return 213))
    (set! i 0)
    (while (< i 8)
      (put! b i (bit-xor (at b i) 1)) (if (!= (call-leaf am_uikit_s_img_magic_ok b) 0) (return 213)) (put! b i (bit-xor (at b i) 1))
      (set! i (+ i 1)))
    (slice-memcpy! b 37 (bytes "IEND") 0 4) (if (!= (call-leaf am_uikit_s_img_magic_ok b) 1) (return 213))
    (slice-memcpy! b 37 (bytes "acTL") 0 4) (if (!= (call-leaf am_uikit_s_img_magic_ok b) 0) (return 213))
    (slice-memcpy! b 37 (bytes "tEXt") 0 4) (put! b 33 255) (if (!= (call-leaf am_uikit_s_img_magic_ok b) 0) (return 213)))
  ;; A first chunk of 258 bytes needs the second length byte to find the next one.
  (slice-memset! big 0 0 320) (slice-memcpy! big 0 b 0 8) (put! big 10 1) (put! big 11 2) (slice-memcpy! big 282 (bytes "IEND") 0 4)
  (if (!= (call-leaf am_uikit_s_img_magic_ok big) 1) (return 213))
  (slice-memset! b 0 0 64) (put-u32! b 0 0x00FFD8FF)
  (if (or (!= (call-leaf am_uikit_s_img_gate b 0 200 0) 1) (!= (call-leaf am_uikit_s_img_gate b 0 199 0) 0) (!= (call-leaf am_uikit_s_img_gate b 0 201 0) 0) (!= (call-leaf am_uikit_s_img_gate none 0 200 0) 0)
          (!= (call-leaf am_uikit_s_img_gate b 2 200 0) 0) (!= (call-leaf am_uikit_s_img_gate b -1 200 0) 0) (!= (call-leaf am_uikit_s_img_gate b 1 1 1) 4) (!= (call-leaf am_uikit_s_img_gate b 1 0 1) 0)
          (!= (call-leaf am_uikit_s_img_gate b 1 1 0) 0) (!= (call-leaf am_uikit_s_img_gate b 1 1 4097) 0) (!= (call-leaf am_uikit_s_img_gate b 1 4095 4096) 67092480)) (return 214))
  (return 0))

;; Cut "ab" and characters of two, three and four bytes at every length.
(const-table CLAMPS (array u8 13) (0 1 2 2 4 4 4 7 7 7 7 11 11))
(def- e_clamp ((m i64)) -> i64
  (local-buf b 11)
  (slice-memcpy! b 0 (bytes "ab") 0 2) (put! b 2 194) (put! b 3 169) (put! b 4 226) (put! b 5 130) (put! b 6 172) (put! b 7 240) (put! b 8 159) (put! b 9 152) (put! b 10 128)
  (let ((i i64 0)) (while (< i 13) (if (!= (call-leaf am_uikit_s_utf8_clamp b i) (at CLAMPS i)) (return 215)) (set! i (+ i 1))))
  (slice-sub none b 0 0) (slice-sub tail b 5 2)
  (if (or (!= (call-leaf am_uikit_s_utf8_clamp b -1) 0) (!= (call-leaf am_uikit_s_utf8_clamp b 65535) 11) (!= (call-leaf am_uikit_s_utf8_clamp none 5) 0) (!= (call-leaf am_uikit_s_utf8_clamp tail 1) 0)) (return 215))
  (return 0))

;; ---- Geometry ----

;; Keyboard and scroll insets at the two-point tolerances and at the ends of 64-bit offsets, which saturate.
(def- e_insets ((m i64)) -> i64
  (if (or (= (f64-eq (call-leaf am_uikit_s_kb_inset 390.0 844.0 500.0 388.0 344.0) 344.0) 0) (= (f64-eq (call-leaf am_uikit_s_kb_inset 390.0 844.0 500.0 387.9 344.0) 0.0) 0)
          (= (f64-eq (call-leaf am_uikit_s_kb_inset 390.0 844.0 500.0 390.0 342.0) 344.0) 0) (= (f64-eq (call-leaf am_uikit_s_kb_inset 390.0 844.0 500.0 390.0 341.9) 0.0) 0)
          (= (f64-eq (call-leaf am_uikit_s_kb_inset 390.0 844.0 843.0 390.0 -5.0) 1.0) 0) (= (f64-eq (call-leaf am_uikit_s_kb_inset 390.0 844.0 900.0 390.0 10.0) 0.0) 0)) (return 216))
  (let ((top i64 9223372036854775807) (low i64 (- -9223372036854775807 1)))
    (if (or (= (f64-eq (call-leaf am_uikit_s_scroll_offset 1600 800 0 1000.0 500.0) 50.0) 0) (= (f64-eq (call-leaf am_uikit_s_scroll_offset 0 -1600 0 1000.0 500.0) 100.0) 0)
            (= (f64-eq (call-leaf am_uikit_s_scroll_offset 800 1600 0 1000.0 500.0) 0.0) 0) (= (f64-eq (call-leaf am_uikit_s_scroll_offset 8000 0 0 1000.0 500.0) 500.0) 0)
            (= (f64-eq (call-leaf am_uikit_s_scroll_offset 8016 0 0 1000.0 500.0) 500.0) 0) (= (f64-eq (call-leaf am_uikit_s_scroll_offset 1600 0 0 400.0 500.0) 0.0) 0)
            (= (f64-eq (call-leaf am_uikit_s_scroll_offset top -1 0 1000.0 500.0) 500.0) 0) (= (f64-eq (call-leaf am_uikit_s_scroll_offset (- top 1) -1 0 1000.0 500.0) 500.0) 0)
            (= (f64-eq (call-leaf am_uikit_s_scroll_offset low 1 0 1000.0 500.0) 0.0) 0) (= (f64-eq (call-leaf am_uikit_s_scroll_offset (+ low 1) 1 0 1000.0 500.0) 0.0) 0)
            (= (f64-eq (call-leaf am_uikit_s_scroll_offset top low 0 1000.0 500.0) 500.0) 0)) (return 217)))
  (return 0))

;; Card and child layouts, whose outputs are thousandths. The kinds are nav bar, sheet and alert.
(def- e_layouts ((m i64)) -> i64
  (let-mv ((f (ptr f64 mut)) (z i64)) (call-leaf pf m)
    (call-leaf fillf f 12 9.0) (ptr-put-f64! f 0 390.0) (ptr-put-f64! f 1 844.0)
    (if (or (!= (call-leaf am_uikit_s_pres_layout 2 f) 66066) (= (call-leaf mi4 f 7 340 1000 844000 0) 0) (= (f64-eq (ptr-load-f64 f 11) 9.0) 0)) (return 218))
    ;; A sheet that is one point too small in either direction has no frame; at the limit it is empty.
    (ptr-put-f64! f 0 39.0) (ptr-put-f64! f 1 844.0) (call-leaf am_uikit_s_pres_layout 2 f) (if (= (f64-gt (ptr-load-f64 f 0) 1.0e300) 0) (return 218))
    (ptr-put-f64! f 0 390.0) (ptr-put-f64! f 1 95.0) (call-leaf am_uikit_s_pres_layout 2 f) (if (= (f64-gt (ptr-load-f64 f 1) 1.0e300) 0) (return 218))
    (ptr-put-f64! f 0 40.0) (ptr-put-f64! f 1 96.0) (call-leaf am_uikit_s_pres_layout 2 f) (if (= (call-leaf mi4 f 0 20000 48000 0 0) 0) (return 218))
    ;; An alert is 48 points narrower than the screen, from 200 to 320.
    (ptr-put-f64! f 0 390.0) (ptr-put-f64! f 1 844.0)
    (if (or (!= (call-leaf am_uikit_s_pres_layout 3 f) 16777261) (= (call-leaf mi4 f 4 450 14000 860 240) 0) (= (call-leaf mi4 f 7 240 1080 0 320000) 0)) (return 219))
    (ptr-put-f64! f 0 367.0) (call-leaf am_uikit_s_pres_layout 3 f) (if (= (call-leaf mi f 10 319000) 0) (return 219))
    (ptr-put-f64! f 0 368.0) (call-leaf am_uikit_s_pres_layout 3 f) (if (= (call-leaf mi f 10 320000) 0) (return 219))
    (ptr-put-f64! f 0 369.0) (call-leaf am_uikit_s_pres_layout 3 f) (if (= (call-leaf mi f 10 320000) 0) (return 219))
    (ptr-put-f64! f 0 247.0) (call-leaf am_uikit_s_pres_layout 3 f) (if (= (call-leaf mi f 10 200000) 0) (return 219))
    (ptr-put-f64! f 0 249.0) (call-leaf am_uikit_s_pres_layout 3 f) (if (= (call-leaf mi f 10 201000) 0) (return 219))
    ;; The children of each.
    (ptr-put-f64! f 0 390.0) (ptr-put-f64! f 1 56.0) (ptr-put-f64! f 2 0.0)
    (if (or (!= (call-leaf am_uikit_s_pres_layout 17 f) 0) (= (call-leaf mi4 f 0 72000 0 246000 56000) 0) (= (call-leaf mi4 f 4 8000 8000 64000 40000) 0) (= (call-leaf mi4 f 8 0 56000 390000 0) 0)) (return 220))
    (ptr-put-f64! f 0 320.0) (ptr-put-f64! f 1 240.0) (ptr-put-f64! f 2 320.0)
    (if (or (!= (call-leaf am_uikit_s_pres_layout 19 f) 0) (= (call-leaf mi4 f 0 20000 12000 280000 44000) 0) (= (call-leaf mi4 f 4 20000 188000 280000 40000) 0) (= (call-leaf mi4 f 8 0 56000 320000 132000) 0)) (return 220))
    (ptr-put-f64! f 0 80.0) (ptr-put-f64! f 1 56.0) (ptr-put-f64! f 2 0.0)
    (call-leaf am_uikit_s_pres_layout 18 f) (if (or (= (call-leaf mi f 2 0) 0) (= (call-leaf mi f 4 0) 0) (= (call-leaf mi f 11 0) 0)) (return 220))
    (if (or (!= (call-leaf am_uikit_s_pres_layout 0 f) -1) (!= (call-leaf am_uikit_s_pres_layout 16 f) -1) (!= (call-leaf am_uikit_s_pres_layout 20 f) -1)) (return 220))
    ;; A tab bar floats from 200 by 44 points and rounds at most 26. A smaller one grows down.
    (call-leaf f4 f 0 0.0 0.0 200.0 44.0) (call-leaf f4 f 4 47.0 34.0 9.0 0.0)
    (if (or (!= (call-leaf am_uikit_s_chrome_frame_v2 3 f) 3) (= (call-leaf mi4 f 0 12000 4000 176000 36000) 0) (= (call-leaf mi f 4 18000) 0)) (return 221))
    (call-leaf f4 f 0 0.0 0.0 199.9 44.0) (if (or (!= (call-leaf am_uikit_s_chrome_frame_v2 3 f) 2) (= (call-leaf mi f 3 78000) 0)) (return 221))
    (call-leaf f4 f 0 0.0 0.0 200.0 43.9) (if (!= (call-leaf am_uikit_s_chrome_frame_v2 3 f) 2) (return 221))
    (call-leaf f4 f 0 0.0 0.0 200.0 59.0) (call-leaf am_uikit_s_chrome_frame_v2 3 f) (if (= (call-leaf mi f 4 25500) 0) (return 221))
    (call-leaf f4 f 0 0.0 0.0 200.0 60.0) (call-leaf am_uikit_s_chrome_frame_v2 3 f) (if (= (call-leaf mi f 4 26000) 0) (return 221))
    (call-leaf f4 f 0 0.0 0.0 200.0 61.0) (call-leaf am_uikit_s_chrome_frame_v2 3 f) (if (= (call-leaf mi f 4 26000) 0) (return 221))
    (call-leaf f4 f 0 1.0 2.0 3.0 4.0)
    (if (or (!= (call-leaf am_uikit_s_chrome_frame_v2 1 f) 0) (!= (call-leaf am_uikit_s_chrome_frame_v2 5 f) 0) (= (call-leaf mi4 f 0 1000 2000 3000 4000) 0)) (return 221))
    ;; Negative sizes keep the origin as the far edge, and an extent never goes below zero.
    (call-leaf f4 f 0 10.0 20.0 30.0 -4.0) (ptr-put-f64! f 4 0.03124) (call-leaf am_uikit_s_frame_geom f)
    (if (or (= (call-leaf mi4 f 0 30000 -4000 25000 18000) 0) (= (call-leaf mi f 4 40000) 0) (= (call-leaf mi f 5 20000) 0)) (return 222))
    (call-leaf f4 f 0 -50.0 -60.0 10.0 20.0) (ptr-put-f64! f 4 0.0) (call-leaf am_uikit_s_frame_geom f)
    (if (or (= (call-leaf mi f 4 0) 0) (= (call-leaf mi f 5 0) 0)) (return 222))
    (call-leaf am_uikit_s_xform -1 2147483647 -2880 256 f)
    (if (or (= (f64-eq (ptr-load-f64 f 0) -0.0625) 0) (= (f64-eq (ptr-load-f64 f 1) 134217727.9375) 0) (= (f64-lt (f64-abs (f64+ (ptr-load-f64 f 2) 3.141592653589793)) 0.000000001) 0)
            (= (call-leaf mi f 3 1000) 0)) (return 223)))
  (return 0))

;; Hero opacity and size outside their range, not a number, and at the limit.
(def- e_hero ((m i64)) -> i64
  (let-mv ((w (ptr u32 mut)) (z i64)) (call-leaf pw m)
    (let-mv ((g (ptr f32)) (y i64)) (call-leaf hero_rect m)
      (let-mv ((o (ptr f64 mut)) (x i64)) (call-leaf pf (+ m 64))
        (ptr-put-u32! w 2 0xC2C80000) (ptr-put-u32! w 3 0x7FC00000) (ptr-put-u32! w 4 0x40800000) (ptr-put-u32! w 5 0xBF800000)
        (call-leaf am_uikit_s_hero_geom g o) (if (or (= (call-leaf mi4 o 0 0 0 10000 20000) 0) (= (call-leaf mi o 4 4000) 0) (= (call-leaf mi o 5 0) 0)) (return 224))
        (ptr-put-u32! w 5 0x3F800000) (call-leaf am_uikit_s_hero_geom g o) (if (= (call-leaf mi o 5 1000) 0) (return 224))
        (ptr-put-u32! w 5 0x3F000000) (call-leaf am_uikit_s_hero_geom g o) (if (= (call-leaf mi o 5 500) 0) (return 224)))))
  (return 0))

;; Style of each role in light and dark: the returned word, then seven outputs in thousandths.
(const-table STYLES (array i64 96)
  (32768 1000 0 0 0 0 0 0   99329 1000 0 0 0 0 0 0   103297 1000 0 0 140 14000 4000 0   69153 1000 500 260 0 0 0 0
   24578 150 0 0 0 0 0 18000   18475 1000 500 220 0 0 0 0   18434 1000 0 0 0 0 0 0   16387 1000 0 0 0 0 0 0
   20610 1000 0 0 300 10000 4000 0   22912 1000 0 0 60 10000 3000 0   4480 1000 0 0 420 10000 4000 0   22560 1000 500 100 0 0 0 0))
(def- e_styles ((m i64)) -> i64
  (let-mv ((f (ptr f64 mut)) (z i64)) (call-leaf pf m)
    (let ((i i64 0))
      (while (< i 22)
        (let* ((id i64 (+ 1 (shr i 1))) (row i64 (* 8 (if (= i 19) 11 (- id 1)))))
          (call-leaf fillf f 8 9.0)
          (if (!= (call-leaf am_uikit_s_chrome_style id (bit-and i 1) f) (at STYLES row)) (return 225))
          (if (or (= (call-leaf mi4 f 0 (at STYLES (+ row 1)) (at STYLES (+ row 2)) (at STYLES (+ row 3)) (at STYLES (+ row 4))) 0)
                  (= (call-leaf mi4 f 4 (at STYLES (+ row 5)) (at STYLES (+ row 6)) (at STYLES (+ row 7)) 9000) 0)) (return 225)))
        (set! i (+ i 1))))
    (if (or (!= (call-leaf am_uikit_s_chrome_style 0 0 f) -1) (!= (call-leaf am_uikit_s_chrome_style 12 1 f) -1) (!= (call-leaf am_uikit_s_chrome_style 1 -1 f) -1)
            (!= (call-leaf am_uikit_s_chrome_style 1 2 f) -1)) (return 225)))
  (return 0))

;; What is visible: faded to one percent or a bit less is not, just above is. Flags end at 7.
(def- e_visible ((m i64)) -> i64
  (let-mv ((f (ptr f64 mut)) (z i64)) (call-leaf pf m)
    (let-mv ((a (ptr f64 mut)) (y i64)) (call-leaf pf (+ m 128))
      (call-leaf f4 f 0 0.0 0.0 10.0 10.0) (call-leaf f4 a 0 0.0 0.0 10.0 10.0)
      (ptr-put-f64! f 4 1.0) (if (!= (call-leaf am_uikit_s_visible_step f a 0.01 0) -1) (return 226))
      (ptr-put-f64! f 4 1.0) (if (!= (call-leaf am_uikit_s_visible_step f a 0.0095 0) -1) (return 226))
      (ptr-put-f64! f 4 1.0) (if (!= (call-leaf am_uikit_s_visible_step f a 0.0101 0) 0) (return 226))
      (ptr-put-f64! f 4 1.0) (if (or (!= (call-leaf am_uikit_s_visible_step f a 1.0 4) 1) (!= (call-leaf am_uikit_s_visible_step f a 1.0 -1) -2) (!= (call-leaf am_uikit_s_visible_step f a 1.0 7) -1)) (return 226))
      (call-leaf f4 a 0 2.0 3.0 4.0 20.0) (ptr-put-f64! f 4 1.0)
      (if (or (!= (call-leaf am_uikit_s_visible_step f a 1.0 2) 0) (= (call-leaf mi4 f 0 2000 3000 4000 7000) 0)) (return 226))
      (if (or (!= (call-leaf am_uikit_s_sort_samples a 0) 0) (!= (call-leaf am_uikit_s_sort_samples a 1) 0) (!= (call-leaf am_uikit_s_sort_samples a -1) -1) (= (call-leaf mi4 a 0 2000 3000 4000 20000) 0)) (return 227))
      ;; 64 samples in reverse.
      (let ((i i64 0))
        (while (< i 64) (ptr-put-f64! a i (i64->f64 (- 64 i))) (set! i (+ i 1)))
        (if (!= (call-leaf am_uikit_s_sort_samples a 64) 0) (return 227))
        (set! i 0)
        (while (< i 64) (if (= (f64-eq (ptr-load-f64 a i) (i64->f64 (+ i 1))) 0) (return 227)) (set! i (+ i 1)))))
    ;; A batch writes what it was asked for and nothing after it.
    (let-mv ((w (ptr u32 mut)) (x i64)) (call-leaf pw (+ m 1024))
      (call-leaf fillf f 64 0.5) (ptr-put-u32! w 0 77) (ptr-put-u32! w 63 77) (ptr-put-u32! w 64 77)
      (if (or (!= (call-leaf am_uikit_s_q4_vec f w 0) 0) (!= (ptr-load-u32 w 0) 77) (!= (call-leaf am_uikit_s_q4_vec f w -1) -1)) (return 228))
      (if (or (!= (call-leaf am_uikit_s_q4_vec f w 63) 63) (!= (ptr-load-u32 w 62) 8) (!= (ptr-load-u32 w 63) 77)) (return 228))
      (if (or (!= (call-leaf am_uikit_s_q4_vec f w 64) 64) (!= (ptr-load-u32 w 63) 8) (!= (ptr-load-u32 w 64) 77)) (return 228))
      (ptr-put-f64! f 0 (f64/ 0.0 0.0)) (ptr-put-f64! f 1 1.0e12) (ptr-put-f64! f 2 -1.0e12) (ptr-put-f64! f 3 -0.03124)
      (if (or (!= (call-leaf am_uikit_s_q4_vec f w 4) 4) (= (call-leaf iw4 w 0 0 2147483647 2147483648 0) 0)) (return 228))))
  (return 0))

;; ---- Motion ----

(def- e_motion ((m i64)) -> i64
  (let-mv ((f (ptr f64 mut)) (z i64))
    (call-leaf pf m)
    ;; Steps of 1/1024, 1/512, 1/32 and 17/512 s, then ones past a limit, back in time or without a start.
    (ptr-put-f64! f 0 1.0)
    (if (!= (call-leaf am_uikit_s_anim_dt_us 1.0009765625 f) 1000) (return 229))
    (ptr-put-f64! f 0 1.0)
    (if (!= (call-leaf am_uikit_s_anim_dt_us 1.001953125 f) 1953) (return 229))
    (ptr-put-f64! f 0 1.0)
    (if (!= (call-leaf am_uikit_s_anim_dt_us 1.033203125 f) 33203) (return 229))
    (ptr-put-f64! f 0 1.0)
    (if (!= (call-leaf am_uikit_s_anim_dt_us 1.03515625 f) 33333) (return 229))
    (ptr-put-f64! f 0 1.0)
    (if (or (!= (call-leaf am_uikit_s_anim_dt_us 1.0 f) 8333) (!= (call-leaf am_uikit_s_anim_dt_us (f64/ 0.0 0.0) f) 8333) (= (f64-eq (ptr-load-f64 f 0) 1.0) 0)) (return 229))
    (ptr-put-f64! f 0 0.0)
    (if (or (!= (call-leaf am_uikit_s_anim_dt_us 0.01 f) 8333) (= (f64-eq (ptr-load-f64 f 0) 0.01) 0)) (return 229))
    (ptr-put-f64! f 0 1.0)
    (if (or (!= (call-leaf am_uikit_s_anim_dt_us (f64/ 1.0 0.0) f) 8333) (= (f64-eq (ptr-load-f64 f 0) 1.0) 0)) (return 229))
    ;; Reduced motion caps color at 150 ms and drops the rest. A spring is never faster than 16 ms.
    (if (or (!= (call-leaf am_uikit_s_anim_plan 0 0 0 f) 0) (!= (call-leaf am_uikit_s_anim_plan -1 0 0 f) 0) (!= (call-leaf am_uikit_s_anim_plan 1 0 0 f) 2) (!= (call-leaf am_uikit_s_anim_plan 250 2 1 f) 0)
            (!= (call-leaf am_uikit_s_anim_plan 250 1 0 f) 3) (!= (call-leaf am_uikit_s_anim_plan 250 4 0 f) 3) (!= (call-leaf am_uikit_s_anim_plan 250 3 2 f) 3)) (return 230))
    (call-leaf am_uikit_s_anim_plan 149 0 6 f)
    (if (= (call-leaf mi f 0 149) 0) (return 230))
    (call-leaf am_uikit_s_anim_plan 151 0 6 f)
    (if (= (call-leaf mi f 0 150) 0) (return 230))
    (if (or (!= (call-leaf am_uikit_s_anim_plan 15 3 0 f) 1) (= (f64-lt (f64-abs (f64- (ptr-load-f64 f 1) 154212.5687670212)) 0.0001) 0)
            (= (f64-lt (f64-abs (f64- (ptr-load-f64 f 2) 486.9468613064179)) 0.000001) 0)) (return 230))
    (if (or (!= (call-leaf am_uikit_s_anim_plan 17 2 0 f) 1) (= (f64-lt (f64-abs (f64- (ptr-load-f64 f 1) 136603.521122344)) 0.0001) 0)) (return 230))
    ;; A pop fades or slides out, and only a slide of kind 2 shifts what is below first.
    (if (or (!= (call-leaf am_uikit_s_nav_anim 0 255 400.0 f) 205) (!= (call-leaf am_uikit_s_nav_anim 1 3 400.0 f) 193) (!= (call-leaf am_uikit_s_nav_anim 1 1 400.0 f) 161) (= (call-leaf mi4 f 0 1000 0 0 0) 0)
            (!= (call-leaf am_uikit_s_nav_anim 0 0 400.0 f) 0) (!= (call-leaf am_uikit_s_nav_anim 2 2 400.0 f) 0) (!= (call-leaf am_uikit_s_nav_anim 7 2 400.0 f) 0)) (return 231))
    (call-leaf am_uikit_s_nav_anim 0 2 400.0 f)
    (if (or (= (call-leaf mi4 f 6 340 920 320 16000) 0) (= (call-leaf mi f 10 -6000) 0)) (return 231))
    (call-leaf am_uikit_s_nav_anim 0 1 400.0 f)
    (if (or (= (call-leaf mi4 f 0 0 1000 0 0) 0) (= (call-leaf mi4 f 6 220 0 0 0) 0)) (return 231))
    (if (or (!= (call-leaf am_uikit_s_nav_anim -1 2 400.0 f) -1) (!= (call-leaf am_uikit_s_nav_anim 8 2 400.0 f) -1) (!= (call-leaf am_uikit_s_nav_anim 0 -1 400.0 f) -1)
            (!= (call-leaf am_uikit_s_nav_anim 0 256 400.0 f) -1)) (return 231))
    ;; Press plans for every flag set: 1 reduced motion, 2 app transform, 4 app opacity, 8 faded, 16 may pop.
    (let ((i i64 0)
          (k i64 0))
      (while (< i 96)
        (let* ((fl i64 (bit-and i 31))
               (ph i64 (shr i 5))
               (rm i64 (bit-and fl 1))
               (app i64 (bit-and fl 2))
               (own i64 (bit-and fl 4))
               (fade i64 (if (= (bit-and fl 12) 8) 1 0)))
          (set! k
            (cond
              ((= ph 0)
               (cond
                 ((= rm 1) (if (= own 0) 1 0))
                 ((= app 0) 4)
                 (t 0)))
              ((= ph 1) (+ fade (if (= app 0) (if (= rm 1) 2 4) 0)))
              ((or (= rm 1) (< fl 16)) 0)
              ((= app 0) 6)
              (t 0)))
          (if (!= (call-leaf am_uikit_s_press_plan ph fl f) k) (return 232)))
        (set! i (+ i 1))))
    (call-leaf am_uikit_s_press_plan 1 0 f)
    (if (or (= (call-leaf mi4 f 0 1000 1000 1000 240) 0) (= (call-leaf mi f 4 720) 0) (= (call-leaf mi f 5 400) 0)) (return 232))
    (call-leaf am_uikit_s_press_plan 2 16 f)
    (if (or (= (call-leaf mi4 f 0 1000 940 1000 240) 0) (= (call-leaf mi f 4 650) 0) (= (call-leaf mi f 5 500) 0)) (return 232))
    (if (or (!= (call-leaf am_uikit_s_press_plan -1 0 f) -1) (!= (call-leaf am_uikit_s_press_plan 3 0 f) -1)) (return 232)))
  (return 0))

;; Animation outputs and the slot table at slot 63, the last one, and 64, which is none.
(def- e_slots ((m i64)) -> i64
  (let-mv ((h (ptr u16 mut)) (z i64)) (call-leaf ph m)
    (let-mv ((st (ptr i64 mut)) (y i64)) (call-leaf pq (+ m 512))
      (let-mv ((one (ptr u16 mut)) (x i64)) (call-leaf ph (+ m 600))
        (let-mv ((r (ptr u32 mut)) (v i64)) (call-leaf pw (+ m 640))
          (let-mv ((xf (ptr u32 mut)) (u i64)) (call-leaf pw (+ m 704))
            (let-mv ((f (ptr f64 mut)) (t0 i64)) (call-leaf pf (+ m 768))
              (ptr-put-u16! h 128 77) (call-leaf am_uikit_s_anim_slot h st one 0)
              (if (or (!= (ptr-load-u16 h 126) 65535) (!= (ptr-load-u16 h 127) 0) (!= (ptr-load-u16 h 128) 77)) (return 233))
              (ptr-put-u16! one 0 64) (ptr-put-u16! one 1 9) (if (or (!= (call-leaf am_uikit_s_anim_slot h st one 1) 0) (!= (ptr-load-u16 h 128) 77)) (return 233))
              (ptr-put-u16! one 0 63) (if (or (!= (call-leaf am_uikit_s_anim_slot h st one 2) 1) (!= (ptr-load-i64 st 0) (shl 1 63)) (!= (ptr-load-u16 h 127) 9)) (return 233))
              (if (or (!= (call-leaf am_uikit_s_anim_slot h st one 1) 1) (!= (ptr-load-i64 st 0) 0)) (return 233))
              (ptr-put-u16! one 1 0) (if (or (!= (call-leaf am_uikit_s_anim_slot h st one 3) 1) (!= (ptr-load-u16 h 126) 65535)) (return 233))
              (if (or (!= (call-leaf am_uikit_s_anim_slot h st one -1) -1) (!= (call-leaf am_uikit_s_anim_slot h st one 4) -1)) (return 233))
              ;; Opacity 0 to 256, a radius that is never negative, and a scale of at least 1.
              (ptr-put-u32! r 1 8) (ptr-put-u32! r 2 4294967295) (call-leaf am_uikit_s_anim_out r h st xf f) (if (= (call-leaf mi f 0 0) 0) (return 234))
              (ptr-put-u32! r 2 128) (call-leaf am_uikit_s_anim_out r h st xf f) (if (= (call-leaf mi f 0 500) 0) (return 234))
              (ptr-put-u32! r 1 5) (if (or (!= (call-leaf am_uikit_s_anim_out r h st xf f) 2) (= (call-leaf mi f 0 8000) 0)) (return 234))
              (ptr-put-u32! r 2 4294967295) (call-leaf am_uikit_s_anim_out r h st xf f) (if (= (call-leaf mi f 0 0) 0) (return 234))
              (ptr-put-u32! r 1 23) (if (or (!= (call-leaf am_uikit_s_anim_out r h st xf f) 3) (!= (ptr-load-u32 xf 0) 1)) (return 234))
              (ptr-put-u32! r 2 1) (call-leaf am_uikit_s_anim_out r h st xf f) (if (!= (ptr-load-u32 xf 0) 1) (return 234))
              (ptr-put-u32! r 2 2) (call-leaf am_uikit_s_anim_out r h st xf f) (if (!= (ptr-load-u32 xf 0) 2) (return 234))
              (ptr-put-u32! r 1 24) (call-leaf am_uikit_s_anim_out r h st xf f) (ptr-put-u32! r 1 26) (ptr-put-u32! r 2 3) (call-leaf am_uikit_s_anim_out r h st xf f)
              (if (or (!= (ptr-load-u32 xf 1) 2) (!= (ptr-load-u32 xf 3) 3)) (return 234))
              (ptr-put-u32! r 1 22) (if (!= (call-leaf am_uikit_s_anim_out r h st xf f) 0) (return 234))
              (ptr-put-u32! r 1 27) (if (!= (call-leaf am_uikit_s_anim_out r h st xf f) 0) (return 234))
              ;; A settled slot 64 touches nothing, and slot 63 retires.
              (ptr-put-u16! one 1 9) (call-leaf am_uikit_s_anim_slot h st one 2)
              (ptr-put-u32! r 1 (bit-or 32 (bit-or 65536 (shl 64 24)))) (if (or (!= (call-leaf am_uikit_s_anim_out r h st xf f) 0) (!= (ptr-load-i64 st 1) 65535) (!= (ptr-load-u16 h 128) 77)) (return 235))
              (ptr-put-u32! r 1 (bit-or 32 (shl 63 24))) (ptr-put-u32! r 2 128) (if (or (!= (call-leaf am_uikit_s_anim_out r h st xf f) 4) (= (call-leaf mi f 0 500) 0) (!= (ptr-load-i64 st 0) (shl 1 63))) (return 235))
              (ptr-put-u32! r 1 (bit-or 32 (bit-or 65536 (shl 63 24))))
              (if (or (!= (call-leaf am_uikit_s_anim_out r h st xf f) 4) (!= (ptr-load-i64 st 1) (+ 63 (shl 9 16))) (!= (ptr-load-i64 st 0) 0) (!= (ptr-load-u16 h 126) 65535) (!= (ptr-load-u16 h 128) 77)) (return 235))))))))
  (return 0))

;; ---- Presentation ----

;; Fill n entries and ids 1..n, all nav screens.
(def- screens ((e (ptr u32 mut)) (ids (ptr u32 mut)) (n i64)) -> i64
  (let ((i i64 0)) (while (< i n) (call-leaf entry e i (+ i 1) 1) (ptr-put-u32! ids i (+ i 1)) (set! i (+ i 1))))
  (return 0))
(def- e_plans ((m i64)) -> i64
  (let-mv ((e (ptr u32 mut)) (z i64))
    (call-leaf pw m)
    (let-mv ((ids (ptr u32 mut)) (y i64))
      (call-leaf pw (+ m 8192))
      (let-mv ((rt (ptr u8 mut)) (x i64))
        (call-leaf pb (+ m 10240))
        (call-leaf screens e ids 256)
        (if (or (!= (call-leaf am_uikit_s_nav_plan e 255 ids 254 254 0) 1) (!= (call-leaf am_uikit_s_nav_plan e 256 ids 254 254 0) 0) (!= (call-leaf am_uikit_s_nav_plan e -1 ids 1 1 0) 0)
                (!= (call-leaf am_uikit_s_nav_plan e 1 ids -1 0 0) 0) (!= (call-leaf am_uikit_s_nav_plan e 1 ids 2 1 0) 0) (!= (call-leaf am_uikit_s_nav_plan e 1 ids 2 2 0) 2)
                (!= (call-leaf am_uikit_s_nav_plan e 0 ids 1 1 0) 2) (!= (call-leaf am_uikit_s_nav_plan e 0 ids 0 0 0) 0) (!= (call-leaf am_uikit_s_nav_plan e 2 ids 2 2 0) 1)) (return 236))
        ;; A screen that is no nav screen, or another screen, ends the prefix wherever it is.
        (call-leaf entry e 2 3 2)
        (if (or (!= (call-leaf am_uikit_s_nav_plan e 3 ids 2 2 0) 0) (!= (call-leaf am_uikit_s_nav_plan e 3 ids 3 3 0) 0) (!= (call-leaf am_uikit_s_nav_plan e 2 ids 3 3 0) 2)) (return 236))
        (call-leaf entry e 2 9 1)
        (if (or (!= (call-leaf am_uikit_s_nav_plan e 3 ids 3 3 0) 0) (!= (call-leaf am_uikit_s_nav_plan e 3 ids 2 2 0) 1)) (return 236))
        (call-leaf screens e ids 9)
        (let ((fi i64 0)) (while (< fi 256) (ptr-put-u8! rt fi 77) (set! fi (+ fi 1))))
        (if (or (!= (call-leaf am_uikit_s_pres_plan e 8 ids 1 1 rt) 257) (!= (ptr-load-u8 rt 0) 77) (!= (ptr-load-u8 rt 1) 5) (!= (ptr-load-u8 rt 7) 5)) (return 237))
        (let ((fi i64 8)) (while (< fi 256) (if (!= (ptr-load-u8 rt fi) 77) (return 237)) (set! fi (+ fi 1))))
        (if (or (!= (call-leaf am_uikit_s_pres_plan e 9 ids 8 0 rt) -1) (!= (call-leaf am_uikit_s_pres_plan e -1 ids 1 0 rt) -1) (!= (call-leaf am_uikit_s_pres_plan e 1 ids -1 0 rt) -1)
                (!= (call-leaf am_uikit_s_pres_plan e 7 ids 8 0 rt) 519) (!= (call-leaf am_uikit_s_pres_plan e 0 ids 0 0 rt) 1024)) (return 237))
        ;; Kinds 0 to 4 on a rebuild, without and with native sheets. The top one alone animates.
        (let ((k i64 0))
          (while (< k 5)
            (call-leaf entry e 0 50 k)
            (call-leaf entry e 1 51 k)
            (let ((fi i64 0)) (while (< fi 256) (ptr-put-u8! rt fi 77) (set! fi (+ fi 1))))
            (if (or
                  (!= (call-leaf am_uikit_s_pres_plan e 2 ids 0 1 rt) 1024)
                  (!= (ptr-load-u8 rt 0)
                    (cond
                      ((= k 1) 1)
                      ((or (= k 2) (= k 3)) 3)
                      (t 0)))
                  (!= (ptr-load-u8 rt 1) (+ 4 (ptr-load-u8 rt 0))))
              (return 237))
            (let ((fi i64 2)) (while (< fi 256) (if (!= (ptr-load-u8 rt fi) 77) (return 237)) (set! fi (+ fi 1))))
            (let ((fi i64 0)) (while (< fi 256) (ptr-put-u8! rt fi 77) (set! fi (+ fi 1))))
            (call-leaf am_uikit_s_pres_plan e 2 ids 0 2 rt)
            (if (or
                  (!= (ptr-load-u8 rt 0)
                    (cond
                      ((or (= k 1) (= k 2)) k)
                      ((= k 3) 3)
                      (t 0)))
                  (!= (ptr-load-u8 rt 1) (ptr-load-u8 rt 0)))
              (return 237))
            (let ((fi i64 2)) (while (< fi 256) (if (!= (ptr-load-u8 rt fi) 77) (return 237)) (set! fi (+ fi 1))))
            (set! k (+ k 1))))
        ;; Tags name a slot from one and its screen.
        (call-leaf screens e ids 9)
        (if (or (!= (call-leaf am_uikit_s_dismiss ids 8 (+ (* 16 8) 8)) 7) (!= (call-leaf am_uikit_s_dismiss ids 9 (+ (* 16 8) 8)) -1) (!= (call-leaf am_uikit_s_dismiss ids 7 (+ (* 16 8) 8)) -1)
                (!= (call-leaf am_uikit_s_dismiss ids 1 17) 0) (!= (call-leaf am_uikit_s_dismiss ids 1 16) -1) (!= (call-leaf am_uikit_s_dismiss ids 0 17) -1) (!= (call-leaf am_uikit_s_dismiss ids 1 33) -1)) (return 238))
        (if (or (!= (call-leaf am_ios_s_modal_tag ids 8) 136) (!= (call-leaf am_ios_s_modal_tag ids 9) 0) (!= (call-leaf am_ios_s_modal_tag ids 1) 17) (!= (call-leaf am_ios_s_modal_tag ids -1) 0)) (return 238)))))
  (return 0))

;; A present stack with no entry, with a title of 65535 bytes, and with one byte too many or too few. Slots after the last entry stay as
;; they were, and claiming a root that has a parent fails without a change.
(def- e_stack ((m i64)) -> i64
  (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf pb (+ m 8192))
    (let-mv ((r (ptr u32 mut)) (y i64)) (call-leaf pw m)
      (let-mv ((e (ptr u32 mut)) (x i64)) (call-leaf pw (+ m 512))
        (let ((i i64 0) (n i64 0))
          (while (< i 8) (ptr-put-u32! r i 77) (ptr-put-u32! e i 77) (ptr-put-u32! e (+ 8 i) 77) (set! i (+ i 1)))
          (ptr-put-u8! b 0 0)
          (if (or (!= (call-leaf am_ios_s_present b 1 r e) 0) (!= (call-leaf am_ios_s_present b 2 r e) -1) (!= (call-leaf am_ios_s_present b 0 r e) -1) (!= (ptr-load-u32 r 0) 77) (!= (ptr-load-u32 e 0) 77)) (return 239))
          (set! n (call-leaf stack_put b 1 0 65535))
          (if (!= n 65547) (return 239))
          (if (or (!= (call-leaf am_ios_s_present b n r e) 1) (!= (ptr-load-u32 e 6) 65535) (!= (ptr-load-u32 e 7) 0) (!= (ptr-load-u32 r 1) 77) (!= (ptr-load-u32 e 8) 77)) (return 239))
          (if (or (!= (call-leaf am_ios_s_present b (+ n 1) r e) -1) (!= (call-leaf am_ios_s_present b (- n 1) r e) -1)) (return 239))
          (set! n (call-leaf stack_put b 1 0 0))
          (if (or (!= (call-leaf am_ios_s_present b n r e) 1) (!= (call-leaf am_ios_s_present b (+ n 1) r e) -1) (!= (call-leaf am_ios_s_present b (- n 1) r e) -1)) (return 239))
          (set! i 0)
          (while (< i 25)
            (ptr-put-u32! r 1 1) (ptr-put-u32! r 4 (bit-or 0xffac0006 (shl (/ i 5) 8)))
            (if (or (!= (call-leaf am_ios_s_node_op r e (mod i 5) 7) -1) (!= (ptr-load-u32 r 4) (bit-or 0xffac0006 (shl (/ i 5) 8)))) (return 240))
            (set! i (+ i 1)))))))
  (return 0))

;; ---- Nodes ----

;; Every kind, trait mask, label and binding, as a leaf and over passive, active and mixed children.
(def- e_element ((m i64)) -> i64
  (let ((k i64 0) (mask i64 0) (label i64 0) (bind i64 0) (count i64 0) (quiet i64 8589934592))
    (while (<= k 12)
      (let ((host i64 (if (or (= k 8) (= k 9) (= k 12)) 1 0)) (control i64 (if (or (= k 5) (= k 6) (= k 10)) 1 0)))
        (set! mask 0)
        (while (< mask 8)
          (set! label 0)
          (while (< label 4)
            (set! bind 0)
            (while (<= bind 8)
              (let* ((shown i64 (if (< mask 4) 1 0)) (protect i64 (if (or (= host 1) (= control 1) (!= bind 0) (>= label 2) (!= (bit-and mask 3) 0)) 1 0))
                     (one i64 (if (and (= host 0) (or (= control 1) (= bind 4) (= k 4) (!= label 0))) 1 0))
                     (group i64 (if (and (= host 0) (or (= control 1) (and (= bind 4) (or (= label 1) (= label 2))))) 1 0))
                     (alone i64 (if (or (= group 1) (and (= host 0) (!= bind 4) (= label 2))) 1 0)))
                (if (!= (call-leaf am_uikit_s_element k mask 0 0 label bind) (* shown (+ (if (= protect 1) 2 (* one quiet)) one))) (return 241))
                (if (or (!= (call-leaf am_uikit_s_element k mask 2 1 label bind) (* shown 2)) (!= (call-leaf am_uikit_s_element k mask 2 4294967297 label bind) (* shown 2))) (return 241))
                (set! count 1)
                (while (<= count 3)
                  (if (!= (call-leaf am_uikit_s_element k mask count 0 label bind) (* shown (+ (if (= protect 1) 2 (* alone quiet)) alone))) (return 241))
                  (if (!= (call-leaf am_uikit_s_element k mask count (shl count 32) label bind) (* shown (+ (if (= protect 1) 2 quiet) group))) (return 241))
                  (set! count (+ count 1))))
              (set! bind (+ bind 4)))
            (set! label (+ label 1)))
          (set! mask (+ mask 1))))
      (set! k (+ k 1))))
  (return 0))

;; Property state: defaults, the ends of the id range, and each way to drop a value.
(def- e_props ((m i64)) -> i64
  (let-mv ((s (ptr u32 mut)) (z i64)) (call-leaf pw m)
    (let-mv ((f (ptr f64 mut)) (y i64)) (call-leaf pf (+ m 256))
      (let ((i i64 0))
        (ptr-put-u32! s 33 77) (call-leaf am_uikit_s_prop_state s 1 0 0)
        (while (< i 33)
          (if (!= (ptr-load-u32 s i) (cond ((or (= i 2) (= i 8)) 255) ((= i 3) 224) ((= i 4) 400) ((= i 11) 1) ((= i 21) 2) ((= i 23) 256) (t 0))) (return 242))
          (set! i (+ i 1)))
        (if (!= (ptr-load-u32 s 33) 77) (return 242))
        (if (or (!= (call-leaf am_uikit_s_prop_state s 0 0 5) 1) (!= (call-leaf am_uikit_s_prop_state s 0 33 5) 1) (!= (ptr-load-u32 s 0) 0) (!= (ptr-load-u32 s 33) 77)) (return 242))
        (if (or (!= (call-leaf am_uikit_s_prop_state s 0 32 5) 1) (!= (ptr-load-u32 s 0) 2147483648) (!= (ptr-load-u32 s 32) 5)) (return 242))
        (if (or (!= (call-leaf am_uikit_s_prop_state s 0 1 7) 1) (!= (call-leaf am_uikit_s_prop_state s 0 1 7) 2) (!= (call-leaf am_uikit_s_prop_state s 2 1 0) 0) (!= (call-leaf am_uikit_s_prop_state s 0 1 7) 1)) (return 243))
        (if (or (!= (call-leaf am_uikit_s_prop_state s 2 0 0) -1) (!= (call-leaf am_uikit_s_prop_state s 2 33 0) -1) (!= (call-leaf am_uikit_s_prop_state s 2 32 0) 0) (!= (call-leaf am_uikit_s_prop_state s -1 1 0) -1)
                (!= (call-leaf am_uikit_s_prop_state s 5 1 0) -1)) (return 243))
        (ptr-put-u32! s 0 4294967295) (call-leaf am_uikit_s_prop_state s 4 3 0) (if (!= (ptr-load-u32 s 0) 4294967295) (return 243))
        (call-leaf am_uikit_s_prop_state s 4 1 0) (if (!= (ptr-load-u32 s 0) 4294967167) (return 243))
        (ptr-put-u32! s 0 4294967295) (call-leaf am_uikit_s_prop_state s 4 2 0) (if (!= (ptr-load-u32 s 0) 4294967279) (return 243))
        ;; Any transform word off its identity counts.
        (call-leaf am_uikit_s_prop_state s 1 0 0) (set! i 23)
        (while (< i 27)
          (let ((was i64 (ptr-load-u32 s i))) (ptr-put-u32! s i 1) (if (!= (call-leaf am_uikit_s_prop_state s 3 0 0) 1) (return 243)) (ptr-put-u32! s i was))
          (set! i (+ i 1)))
        (if (or (!= (call-leaf am_uikit_s_prop_state s 3 0 0) 0) (!= (call-leaf am_uikit_s_feedback 0 s 0 0 16 f) -1) (!= (call-leaf am_uikit_s_feedback 0 s 0 0 -1 f) -1) (!= (call-leaf am_uikit_s_feedback 0 s 0 0 1 f) 1)
                (!= (call-leaf am_uikit_s_feedback 2 s 7 0 2 f) 0) (!= (call-leaf am_uikit_s_feedback 3 s 7 0 0 f) -1)) (return 243))
        ;; Text revisions: no other op, and equal revisions only commit.
        (ptr-put-u32! s 0 4) (ptr-put-u32! s 1 6) (ptr-put-u32! s 2 6) (ptr-put-u32! s 3 77)
        (if (or (!= (call-leaf am_uikit_s_text_state s -1 0) -1) (!= (call-leaf am_uikit_s_text_state s 3 0) -1) (!= (call-leaf am_uikit_s_text_state s 1 0) 2)) (return 244))
        (call-leaf am_uikit_s_text_state s 2 1) (if (!= (ptr-load-u32 s 2) 6) (return 244))
        (call-leaf am_uikit_s_text_state s 2 2) (if (or (!= (ptr-load-u32 s 2) 0) (!= (ptr-load-u32 s 1) 6) (!= (ptr-load-u32 s 3) 77)) (return 244))
        ;; Property ids 0 and 33 and flags -1, 511 and 512.
        (if (or (!= (call-leaf am_uikit_s_prop_route 0 1 6 0 1) 0) (!= (call-leaf am_uikit_s_prop_route 33 1 6 0 1) 0) (!= (call-leaf am_uikit_s_prop_route 2 0 0 0 511) 1) (!= (call-leaf am_uikit_s_prop_route 2 0 0 0 512) -1)
                (!= (call-leaf am_uikit_s_prop_route 2 0 0 0 -1) -1) (!= (call-leaf am_uikit_s_prop_write 0 1 6 0 1) 0) (!= (call-leaf am_uikit_s_prop_write 2 0 0 0 512) -1)
                (!= (call-leaf am_uikit_s_prop_write 9 0 0 0 1) 65545) (!= (call-leaf am_uikit_s_prop_write 9 0 0 0 9) 9)) (return 245)))))
  (return 0))

;; ---- Events ----

;; A bound event for each kind of view and event, and what each recognizer sends at the ends of its range.
(def- e_events ((m i64)) -> i64
  (let-mv ((g (ptr f64 mut)) (z i64)) (call-leaf pf m)
    (let-mv ((q (ptr u32 mut)) (y i64)) (call-leaf pw (+ m 256))
      (let-mv ((s (ptr u32 mut)) (x i64)) (call-leaf pw (+ m 512))
        (let ((ev i64 0) (k i64 0) (w i64 0))
          (while (< ev 20)
            (set! k 0)
            (while (< k 13)
              (set! w (cond ((= ev 2) (if (or (<= k 4) (= k 7)) 8464 0)) ((= ev 3) 1044) ((= ev 11) 1349) ((= ev 15) 530) ((= ev 16) 787) ((= ev 17) 69905) (t 0)))
              (if (!= (call-leaf am_uikit_s_gesture_bind ev k g) w) (return 246))
              (set! k (+ k 1)))
            (set! ev (+ ev 1)))
          (if (or (= (call-leaf mi4 g 0 1000 500 8000 2000) 0) (= (call-leaf mi4 g 3 2000 1000 4000 8000) 0)) (return 246))
          (call-leaf am_uikit_s_prop_state s 1 0 0)
          (if (or (!= (call-leaf am_uikit_s_bind -1 0 1 s 0 g) -1) (!= (call-leaf am_uikit_s_bind 19 0 1 s 0 g) -1) (!= (call-leaf am_uikit_s_bind 18 12 1 s 0 g) 0) (!= (call-leaf am_uikit_s_bind 0 0 1 s 0 g) 0)
                  (!= (call-leaf am_uikit_s_bind 2 5 0 s 0 g) 2) (!= (call-leaf am_uikit_s_bind 4 6 0 s 0 g) 4) (!= (call-leaf am_uikit_s_bind 12 8 0 s 0 g) 0) (!= (call-leaf am_uikit_s_bind 12 7 1 s 0 g) 0)) (return 246))
          (ptr-put-u32! s 11 0) (if (!= (call-leaf am_uikit_s_bind 4 6 1 s 0 g) 4) (return 246))
          ;; Slots -1 and 11 leave q alone. A failed or cancelled gesture is a cancel.
          (call-leaf fillf g 8 1.0) (ptr-put-u32! q 0 77)
          (if (or (!= (call-leaf am_uikit_s_gesture_fire_v2 -1 1 g q) -1) (!= (call-leaf am_uikit_s_gesture_fire_v2 11 1 g q) -1) (!= (ptr-load-u32 q 0) 77)) (return 247))
          (call-leaf am_uikit_s_gesture_fire_v2 3 5 g q) (if (= (call-leaf iw4 q 0 16 0 16 3) 0) (return 247))
          (call-leaf am_uikit_s_gesture_fire_v2 3 3 g q) (if (= (call-leaf iw4 q 0 16 65537 16 2) 0) (return 247))
          ;; Velocity ends at 32767 points per second and rounds half away from zero.
          (ptr-put-f64! g 4 32767.4) (ptr-put-f64! g 5 -32767.6) (call-leaf am_uikit_s_gesture_fire_v2 3 2 g q) (if (!= (ptr-load-u32 q 1) (bit-or (shl 32767 16) 32769)) (return 247))
          (ptr-put-f64! g 4 0.5) (ptr-put-f64! g 5 -0.5) (call-leaf am_uikit_s_gesture_fire_v2 3 2 g q) (if (!= (ptr-load-u32 q 1) (bit-or (shl 1 16) 65535)) (return 247))
          (ptr-put-f64! g 4 (f64/ 0.0 0.0)) (ptr-put-f64! g 5 0.49) (call-leaf am_uikit_s_gesture_fire_v2 3 2 g q) (if (!= (ptr-load-u32 q 1) 0) (return 247))
          ;; A pinch reports 1/16 to 16 times its start, which is 0.01 to 1000.
          (ptr-put-f64! g 7 1.0) (ptr-put-f64! g 6 0.0625) (call-leaf am_uikit_s_gesture_fire_v2 2 2 g q) (if (!= (ptr-load-u32 q 0) 16) (return 248))
          (ptr-put-f64! g 6 0.06) (call-leaf am_uikit_s_gesture_fire_v2 2 2 g q) (if (!= (ptr-load-u32 q 0) 16) (return 248))
          (ptr-put-f64! g 6 16.0) (call-leaf am_uikit_s_gesture_fire_v2 2 2 g q) (if (!= (ptr-load-u32 q 0) 4096) (return 248))
          (ptr-put-f64! g 6 17.0) (call-leaf am_uikit_s_gesture_fire_v2 2 2 g q) (if (!= (ptr-load-u32 q 0) 4096) (return 248))
          (ptr-put-f64! g 6 (f64/ 0.0 0.0)) (call-leaf am_uikit_s_gesture_fire_v2 2 2 g q) (if (!= (ptr-load-u32 q 0) 256) (return 248))
          (ptr-put-f64! g 6 0.005) (call-leaf am_uikit_s_gesture_fire_v2 2 1 g q) (if (= (call-leaf mi g 7 10) 0) (return 248))
          (ptr-put-f64! g 6 2000.0) (call-leaf am_uikit_s_gesture_fire_v2 2 1 g q) (if (= (call-leaf mi g 7 1000000) 0) (return 248))
          (ptr-put-f64! g 6 (f64/ 0.0 0.0)) (call-leaf am_uikit_s_gesture_fire_v2 2 1 g q) (if (= (call-leaf mi g 7 1000) 0) (return 248))))))
  (return 0))

;; Scroll samples at the last sequence number and at saturating heights, list states and z order at their ends, and color cache slots.
(def- e_scroll ((m i64)) -> i64
  (let-mv ((st (ptr i64 mut)) (z i64)) (call-leaf pq m)
   (let-mv ((row (ptr i64)) (z1 i64)) (call-leaf pq (+ m 128))
    (let ((top i64 9223372036854775807) (low i64 (- -9223372036854775807 1)) (i i64 0))
      (ptr-put-i64! st 0 3) (ptr-put-i64! st 1 4294967038) (ptr-put-i64! st 3 77)
      (if (or (!= (call-leaf am_uikit_s_scroll_sample st 3 1 10 5) 4294967039) (!= (call-leaf am_uikit_s_scroll_sample st 3 1 10 5) -1) (!= (ptr-load-i64 st 1) 4294967039)) (return 249))
      (if (or (!= (call-leaf am_uikit_s_scroll_sample st 4 5 10 5) 1) (!= (ptr-load-i64 st 2) 5)) (return 249))
      (call-leaf am_uikit_s_scroll_sample st 4 6 10 5) (if (!= (ptr-load-i64 st 2) 5) (return 249))
      (call-leaf am_uikit_s_scroll_sample st 4 -1 10 5) (if (!= (ptr-load-i64 st 2) 0) (return 249))
      (call-leaf am_uikit_s_scroll_sample st 4 6 5 5) (if (!= (ptr-load-i64 st 2) 0) (return 249))
      (call-leaf am_uikit_s_scroll_sample st 4 top top -1) (if (!= (ptr-load-i64 st 2) top) (return 249))
      (call-leaf am_uikit_s_scroll_sample st 4 top low 1) (if (or (!= (ptr-load-i64 st 2) 0) (!= (ptr-load-i64 st 3) 77)) (return 249))
      ;; List state 0 parks, 4 parks on bit 32, 5 clamps and 6 adds, both saturating.
      (ptr-put-i64! st 9 77) (call-leaf am_uikit_s_list_state st 0 row 5 0 0)
      (if (or (!= (ptr-load-i64 st 0) 1) (!= (ptr-load-i64 st 8) 0) (!= (ptr-load-i64 st 9) 77) (!= (call-leaf am_uikit_s_list_state st 5 row 1 1 0) 0)) (return 250))
      (call-leaf am_uikit_s_list_state st 0 row 0 0 0) (call-leaf am_uikit_s_list_state st 1 row 11 4294967301 4294967302)
      (if (or (!= (ptr-load-i64 st 4) 11) (!= (ptr-load-i64 st 5) 5) (!= (ptr-load-i64 st 6) 6)) (return 250))
      (call-leaf am_uikit_s_list_state st 4 row 21 (+ 7 4294967296) 31)
      (if (or (!= (ptr-load-i64 st 8) 21) (!= (ptr-load-i64 st 6) 7) (!= (ptr-load-i64 st 4) 31) (!= (ptr-load-i64 st 0) 1)) (return 250))
      (ptr-put-i64! st 0 0) (ptr-put-i64! st 1 top) (ptr-put-i64! st 2 top)
      (if (or (!= (call-leaf am_uikit_s_list_state st 6 row 1 0 0) top) (!= (call-leaf am_uikit_s_list_state st 5 row 1 -1 0) 1) (!= (ptr-load-i64 st 8) top)) (return 250))
      (ptr-put-i64! st 1 low) (if (or (!= (call-leaf am_uikit_s_list_state st 6 row -1 0 0) low) (!= (call-leaf am_uikit_s_list_state st 5 row -1 0 0) 1) (!= (ptr-load-i64 st 8) 0)) (return 250))
      (if (or (!= (call-leaf am_uikit_s_list_state st -1 row 0 0 0) -1) (!= (call-leaf am_uikit_s_list_state st 7 row 0 0 0) -1)) (return 250))
      ;; Neighbours of the first, the last and the only child, and siblings that are out of range.
      (call-leaf am_uikit_s_z_place st 0 -1 0 2) (if (or (!= (ptr-load-i64 st 0) -1) (!= (ptr-load-i64 st 2) 1)) (return 251))
      (call-leaf am_uikit_s_z_place st 1 -1 0 2) (if (or (!= (ptr-load-i64 st 0) 0) (!= (ptr-load-i64 st 2) -1)) (return 251))
      (call-leaf am_uikit_s_z_place st 0 -1 0 1) (if (or (!= (ptr-load-i64 st 0) -1) (!= (ptr-load-i64 st 2) -1)) (return 251))
      (call-leaf am_uikit_s_z_place st 3 -1 0 2) (if (or (!= (ptr-load-i64 st 0) -1) (!= (ptr-load-i64 st 2) -1)) (return 251))
      (if (or (!= (call-leaf am_uikit_s_z_place st 1 1 0 3) 0) (!= (call-leaf am_uikit_s_z_place st -1 0 0 3) 0) (!= (call-leaf am_uikit_s_z_place st 3 0 0 3) 0) (!= (call-leaf am_uikit_s_z_place st 0 3 0 3) 0)
              (!= (call-leaf am_uikit_s_z_place st 1 2 0 3) 1)) (return 251)))
    ;; Cache slots of the color channels, which a missing output skips.
    (let-mv ((f (ptr f64 mut)) (y i64)) (call-leaf pf (+ m 256))
      (let-mv ((none (ptr f64 mut)) (x i64)) (call-leaf pf 0)
        (if (or (!= (call-leaf am_uikit_s_rgba_unit 0 none) 0) (!= (call-leaf am_uikit_s_rgba_unit 0x01020408 none) 15) (!= (call-leaf am_uikit_s_rgba_unit -1 none) 0) (!= (call-leaf am_uikit_s_rgba_unit 0x3F000000 none) 63)) (return 252))
        (ptr-put-f64! f 4 9.0) (if (or (!= (call-leaf am_uikit_s_rgba_unit 0x00336699 f) (bit-and (bit-xor 0x33 (bit-xor 0x66 0x99)) 63)) (= (call-leaf mi4 f 0 0 200 400 600) 0) (= (call-leaf mi f 4 9000) 0)) (return 252))))))
  (return 0))

;; Node index: keys 1 and 2^32 - 1, holes at both ends, and a full table that has every key but the one asked for.
(def- e_index ((m i64)) -> i64
  (local-buf e 272)
  (slice-memset! e 0 0 272)
  (let ((i i64 0))
    (if (or (< (call-leaf am_uikit_s_node_index e 16 16 4294967295 0) 0) (!= (call-leaf am_uikit_s_node_index e 16 16 0 0) -1) (!= (call-leaf am_uikit_s_node_index e 16 16 -1 0) -1)
            (!= (call-leaf am_uikit_s_node_index e 16 16 4294967296 0) -1) (!= (call-leaf am_uikit_s_node_index e 0 16 1 0) -1) (!= (call-leaf am_uikit_s_node_index e -16 16 1 0) -1)
            (!= (call-leaf am_uikit_s_node_index e 4294967296 16 1 0) -1) (!= (call-leaf am_uikit_s_node_index e 16 16 -1 1) -1) (!= (call-leaf am_uikit_s_node_index e 16 16 16 1) -1)
            (!= (call-leaf am_uikit_s_node_index e 16 16 -1 2) -1) (!= (call-leaf am_uikit_s_node_index e 16 16 16 2) -1) (!= (call-leaf am_uikit_s_node_index e 16 16 17 2) -1)
            (!= (call-leaf am_uikit_s_node_index e 16 16 1 3) -1) (!= (call-leaf am_uikit_s_node_index e 16 16 1 -1) -1)) (return 253))
    (put-u32! e (shl (call-leaf am_uikit_s_node_index e 16 16 4294967295 0) 4) 4294967295)
    (if (!= (load-u32 e (shl (call-leaf am_uikit_s_node_index e 16 16 4294967295 0) 4)) 4294967295) (return 253))
    (while (< i 16) (put-u32! e (shl i 4) (+ i 100)) (set! i (+ i 1)))
    (if (or (!= (call-leaf am_uikit_s_node_index e 16 16 1 0) -1) (!= (call-leaf am_uikit_s_node_index e 16 16 15 2) 15)) (return 253))
    (put-u32! e 240 0)
    (if (or (!= (call-leaf am_uikit_s_node_index e 16 16 1 0) 15) (!= (call-leaf am_uikit_s_node_index e 16 16 15 2) -1)) (return 253)))
  (return 0))

;; ---- Effects ----

;; Records of one packet: kind, length, route, argument. Their data follow each other in EFFECT_DATA.
(const-table EFFECTS (array i64 80)
  (1 3 2 500   4 3 4 0   3 9 3 3   5 0 4 0   2 0 0 0   6 6 1 3   1 7 2 42   3 5 3 2   1 8 2 86400000   3 6 3 1
   1 0 2 0   1 3 2 0   1 9 2 0   3 5 3 0   3 9 3 0   1 3 2 0   3 0 3 0   1 8 2 12345678   6 2 1 1   3 6 3 0))
(const-bytes EFFECT_DATA "500urlselectionsvc\n{} \t042\r\nheavy99999999medium1 2123456789lightselectiox5x112345678x\nmediuX")
;; The packet cut after every byte: whole records come out as they are, and the first one that is cut ends the packet.
(def- e_effects ((m i64)) -> i64
  (local-buf b 288)
  (let-mv ((c (ptr i64 mut)) (z i64)) (call-leaf pq m)
    (let ((i i64 0) (p i64 16) (d i64 0) (cut i64 0) (end i64 0) (n i64 0))
      (slice-memset! b 0 0 288) (put-u32! b 8 0x01020304) (put! b 12 20)
      (while (< i 20)
        (set! n (at EFFECTS (+ (* 4 i) 1)))
        (put! b p (+ i 1)) (put! b (+ p 3) 128) (put! b (+ p 4) (at EFFECTS (* 4 i))) (put! b (+ p 6) n)
        (slice-memcpy! b (+ p 8) EFFECT_DATA d n)
        (set! p (+ p (+ 8 n))) (set! d (+ d n)) (set! i (+ i 1)))
      (set! end p)
      (if (!= d (len EFFECT_DATA)) (return 104))
      (while (<= cut end)
        (let ((left i64 19))
        (slice-sub part b 0 cut)
        (set! i 0) (set! p 16)
        (while (< i 7) (ptr-put-i64! c i 0) (set! i (+ i 1)))
        (set! i 0)
        (while (< i 20)
          (set! n (at EFFECTS (+ (* 4 i) 1)))
          (if (> (+ p (+ 8 n)) cut) (break))
          (if (!= (call-leaf am_uikit_s_amef_next part c) (at EFFECTS (+ (* 4 i) 2))) (return 104))
          (if (or (!= (ptr-load-i64 c 0) (+ p (+ 8 n))) (!= (ptr-load-i64 c 1) (+ 2147483649 i)) (!= (ptr-load-i64 c 2) (+ p 8))) (return 104))
          (if (and (!= (at EFFECTS (+ (* 4 i) 2)) 0) (!= (ptr-load-i64 c 3) (at EFFECTS (+ (* 4 i) 3)))) (return 104))
          (if (or (!= (ptr-load-i64 c 4) n) (!= (ptr-load-i64 c 5) (- left i)) (!= (ptr-load-i64 c 6) 0x01020304)) (return 104))
          (set! p (+ p (+ 8 n))) (set! i (+ i 1)))
        (if (!= (call-leaf am_uikit_s_amef_next part c) -1) (return 104)))
        (set! cut (+ cut 1)))
      ;; A position inside the header or past the end, and a packet that ends in the middle of a line.
      (ptr-put-i64! c 0 15) (ptr-put-i64! c 5 1) (if (!= (call-leaf am_uikit_s_amef_next b c) -1) (return 104))
      (ptr-put-i64! c 0 289) (ptr-put-i64! c 5 1) (if (!= (call-leaf am_uikit_s_amef_next b c) -1) (return 104))
      (if (!= (call-leaf effect_arg b c 6 (bytes "svc") 0) 3) (return 104))
      (if (!= (call-leaf effect_arg b c 6 (bytes "\n") 1) 0) (return 104))
      (if (or (!= (call-leaf effect_arg b c 1 (bytes "86400000") 2) 86400000) (!= (call-leaf effect_arg b c 1 (bytes "86400001") 2) 86400000) (!= (call-leaf effect_arg b c 1 (bytes "86399999") 2) 86399999)
              (!= (call-leaf effect_arg b c 1 (bytes "/") 2) 0) (!= (call-leaf effect_arg b c 1 (bytes ":") 2) 0)) (return 104))))
  (return 0))

;; ---- NULL pointers ----

;; Each leaf that takes a pointer refuses address 0, with the answer that it documents.
(def- e_null ((m i64)) -> i64
  (local-buf b 32)
  (slice-memset! b 0 0 32)
  (let-mv ((nf (ptr f64 mut)) (z0 i64)) (call-leaf pf 0)
    (let-mv ((nw (ptr u32 mut)) (z1 i64)) (call-leaf pw 0)
      (let-mv ((nq (ptr i64 mut)) (z2 i64)) (call-leaf pq 0)
        (let-mv ((nh (ptr u16 mut)) (z3 i64)) (call-leaf ph 0)
          (let-mv ((nb (ptr u8 mut)) (z4 i64)) (call-leaf pb 0)
            (let-mv ((f (ptr f64 mut)) (z5 i64)) (call-leaf pf m)
              (let-mv ((w (ptr u32 mut)) (z6 i64)) (call-leaf pw (+ m 256))
              (let-mv ((r2 (ptr u32)) (z9 i64)) (call-leaf pw (+ m 384))
              (let-mv ((h2 (ptr u16)) (za i64)) (call-leaf ph (+ m 1536))
                (let-mv ((q (ptr i64 mut)) (z7 i64)) (call-leaf pq (+ m 512))
                  (let-mv ((h (ptr u16 mut)) (z8 i64)) (call-leaf ph (+ m 1024))
                    (if (or (!= (call-leaf am_uikit_s_anim_dt_us 1.0 nf) -1) (!= (call-leaf am_uikit_s_anim_plan 250 0 0 nf) -1) (!= (call-leaf am_uikit_s_pres_layout 1 nf) -1) (!= (call-leaf am_uikit_s_pres_layout 17 nf) -1)
                            (!= (call-leaf am_uikit_s_chrome_frame_v2 2 nf) -1) (!= (call-leaf am_uikit_s_frame_geom nf) -1) (!= (call-leaf am_uikit_s_xform 1 1 1 1 nf) -1)
                            (!= (call-leaf am_uikit_s_chrome_style 1 0 nf) -1) (!= (call-leaf am_uikit_s_press_plan 0 0 nf) -1) (!= (call-leaf am_uikit_s_gesture_bind 2 4 nf) -1) (!= (call-leaf am_uikit_s_nav_anim 0 2 1.0 nf) -1)
                            (!= (call-leaf am_uikit_s_sort_samples nf 1) -1)) (return 105))
                    (if (or (!= (call-leaf am_uikit_s_visible_step nf f 1.0 0) -2) (!= (call-leaf am_uikit_s_visible_step f nf 1.0 0) -2) (!= (call-leaf am_uikit_s_q4_vec nf w 1) -1) (!= (call-leaf am_uikit_s_q4_vec f nw 1) -1)
                            (!= (call-leaf am_uikit_s_q4_vec nf nw 0) 0)) (return 105))
                    (if (or (!= (call-leaf am_uikit_s_nav_plan nw 1 w 1 1 0) 0) (!= (call-leaf am_uikit_s_nav_plan w 1 nw 1 1 0) 0) (!= (call-leaf am_uikit_s_nav_plan nw 0 w 0 0 0) 0) (!= (call-leaf am_uikit_s_nav_plan nw 0 w 1 1 0) 2)) (return 105))
                    (if (or (!= (call-leaf am_uikit_s_dismiss nw 1 17) -1) (!= (call-leaf am_ios_s_modal_tag nw 1) 0) (!= (call-leaf am_uikit_s_prop_state nw 1 0 0) -1) (!= (call-leaf am_uikit_s_text_state nw 0 1) -1)
                            (!= (call-leaf am_uikit_s_feedback 0 nw 0 0 0 f) -1) (!= (call-leaf am_uikit_s_feedback 0 w 0 0 0 nf) -1)
                            (!= (call-leaf am_uikit_s_bind 2 4 1 nw 0 f) -1) (!= (call-leaf am_uikit_s_bind 2 4 1 w 0 nf) -1)) (return 105))
                    (if (or (!= (call-leaf am_uikit_s_gesture_fire_v2 0 1 nf w) -1) (!= (call-leaf am_uikit_s_gesture_fire_v2 0 1 f nw) -1) (!= (call-leaf am_uikit_s_bound_fire 0 1 f w nw) 0) (!= (call-leaf am_uikit_s_bound_fire 0 1 nf w nw) 0)) (return 105))
                    (if (or (!= (call-leaf am_uikit_s_scroll_sample nq 1 1 1 1) -1) (!= (call-leaf am_uikit_s_list_state nq 0 q 0 0 0) -1) (!= (call-leaf am_uikit_s_list_state q 2 nq 0 0 0) -1) (!= (call-leaf am_uikit_s_list_state q 0 nq 0 0 0) 0)
                            (!= (call-leaf am_uikit_s_list_window nq q 48 f) -1) (!= (call-leaf am_uikit_s_list_window q nq 48 f) -1) (!= (call-leaf am_uikit_s_list_window q nq 48 nf) -1) (!= (call-leaf am_uikit_s_z_place nq 0 0 0 0) -1)
                            (!= (call-leaf am_uikit_s_amef_next b nq) -1)) (return 105))
                    (if (or (!= (call-leaf am_uikit_s_anim_slot nh q h2 0) -1) (!= (call-leaf am_uikit_s_anim_slot h nq h2 0) -1) (!= (call-leaf am_uikit_s_anim_slot h q nh 0) 0) (!= (call-leaf am_uikit_s_anim_slot h q nh 1) -1)
                            (!= (call-leaf am_uikit_s_anim_out nw h q w f) -1) (!= (call-leaf am_uikit_s_anim_out r2 nh q w f) -1) (!= (call-leaf am_uikit_s_anim_out r2 h nq w f) -1) (!= (call-leaf am_uikit_s_anim_out r2 h q nw f) -1)
                            (!= (call-leaf am_uikit_s_anim_out r2 h q w nf) -1)) (return 105))
                    (let-mv ((r (ptr u32 mut)) (y0 i64)) (call-leaf pw (+ m 2048))
                      (let-mv ((e (ptr u32 mut)) (y1 i64)) (call-leaf pw (+ m 2304))
                        (let-mv ((buf (ptr u8 mut)) (y2 i64)) (call-leaf pb (+ m 3072))
                          (ptr-put-u8! buf 0 0)
                          (if (or (!= (call-leaf am_ios_s_present nb 1 r e) -1) (!= (call-leaf am_ios_s_present buf 1 nw e) -1) (!= (call-leaf am_ios_s_present buf 1 r nw) -1)) (return 106))
                          (if (or (!= (call-leaf am_uikit_s_pres_plan w 1 r2 0 0 nb) -1) (!= (call-leaf am_uikit_s_pres_plan nw 1 w 0 0 buf) -1) (!= (call-leaf am_uikit_s_pres_plan nw 0 w 0 0 buf) 1024)) (return 106)))))
                    (let-mv ((g (ptr f32)) (y3 i64)) (call-leaf as_f32 0)
                      (let-mv ((some (ptr f32)) (y4 i64)) (call-leaf as_f32 m)
                        (if (or (!= (call-leaf am_uikit_s_hero_geom g f) -1) (!= (call-leaf am_uikit_s_hero_geom some nf) -1)) (return 105)))))))))))))))
  (return 0))
(def- as_f32 ((a i64)) -> (values (ptr f32) i64) (return (values a 0)))

;; Run every group.
(def- t_edges ((m i64)) -> i64
  (let ((r i64 (call-leaf e_numbers m)))
    (if (= r 0) (set! r (call-leaf e_enums m)))
    (if (= r 0) (set! r (call-leaf e_words m)))
    (if (= r 0) (set! r (call-leaf e_icons m)))
    (if (= r 0) (set! r (call-leaf e_long_symbol m)))
    (if (= r 0) (set! r (call-leaf e_links m)))
    (if (= r 0) (set! r (call-leaf e_photos m)))
    (if (= r 0) (set! r (call-leaf e_images m)))
    (if (= r 0) (set! r (call-leaf e_clamp m)))
    (if (= r 0) (set! r (call-leaf e_insets m)))
    (if (= r 0) (set! r (call-leaf e_layouts m)))
    (if (= r 0) (set! r (call-leaf e_hero m)))
    (if (= r 0) (set! r (call-leaf e_styles m)))
    (if (= r 0) (set! r (call-leaf e_visible m)))
    (if (= r 0) (set! r (call-leaf e_motion m)))
    (if (= r 0) (set! r (call-leaf e_slots m)))
    (if (= r 0) (set! r (call-leaf e_plans m)))
    (if (= r 0) (set! r (call-leaf e_stack m)))
    (if (= r 0) (set! r (call-leaf e_element m)))
    (if (= r 0) (set! r (call-leaf e_props m)))
    (if (= r 0) (set! r (call-leaf e_events m)))
    (if (= r 0) (set! r (call-leaf e_scroll m)))
    (if (= r 0) (set! r (call-leaf e_index m)))
    (if (= r 0) (set! r (call-leaf e_effects m)))
    (if (= r 0) (set! r (call-leaf e_null m)))
    (return r)))
