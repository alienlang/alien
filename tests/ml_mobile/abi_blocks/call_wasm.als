;;; tests/ml_mobile/abi_blocks/call_wasm.als -- The Wasm32 SIMD128 tier over the known-answer blocks.
;;; The blob, its regions and its output slots come from abi_blocks/block_data.aln, which builds every
;;; buffer from the block records. The Node driver beside this file copies the blob into memory and copies
;;; it back out; this leaf fills in the token pointers and calls the shipping entries linked beside it.

(extern-c quant32 ((x0 u32) (x1 u32) (x2 u32)) -> u32 "ampk_quant_a8_32_wasm")
(extern-c quant256 ((x0 u32) (x1 u32) (x2 u32)) -> u32 "ampk_quant_a8_256_wasm")
(extern-c dot-q8 ((x0 u32) (x1 u32) (x2 u32)) -> f32 "ampk_dot_q8_0_a8_32_wasm")
(extern-c dot-q4 ((x0 u32) (x1 u32) (x2 u32)) -> f32 "ampk_dot_q4_0_a8_32_wasm")
(extern-c dot-q4k ((x0 u32) (x1 u32) (x2 u32)) -> f32 "ampk_dot_q4_k_a8_256_wasm")
(extern-c dot-q6k ((x0 u32) (x1 u32) (x2 u32)) -> f32 "ampk_dot_q6_k_a8_256_wasm")
(extern-c dot-q4k-l3 ((x0 u32) (x1 u32) (x2 u32) (x3 u32)) -> f32 "ampk_dot_q4_k_l3_a8_256_wasm")
(extern-c dot-q6k-l3 ((x0 u32) (x1 u32) (x2 u32) (x3 u32)) -> f32 "ampk_dot_q6_k_l3_a8_256_wasm")
(extern-c dot-q8-l1 ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32)) -> u32 "ampk_dot_q8_0_l1_a8_32_wasm")
(extern-c dot-q4-l1 ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32)) -> u32 "ampk_dot_q4_0_l1_a8_32_wasm")
(extern-c dot-q8-l1-mt ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32) (x5 u32)) -> u32 "ampk_dot_q8_0_l1_mt_a8_32_wasm")
(extern-c dot-q4-l1-mt ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32) (x5 u32)) -> u32 "ampk_dot_q4_0_l1_mt_a8_32_wasm")
(extern-c dot-q8-l2 ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32) (x5 u32)) -> u32 "ampk_dot_q8_0_l2_a8_32_wasm")
(extern-c dot-q4-l2 ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32) (x5 u32)) -> u32 "ampk_dot_q4_0_l2_a8_32_wasm")
(extern-c dot-q4k-mt ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32) (x5 u32) (x6 u32) (x7 u32)) -> u32 "ampk_dot_q4_k_mt_a8_256_wasm")
(extern-c dot-q6k-mt ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32) (x5 u32) (x6 u32) (x7 u32)) -> u32 "ampk_dot_q6_k_mt_a8_256_wasm")
(extern-c dot-q8-4r ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32)) -> void "ampk_dot_q8_0_4r_a8_32_wasm")
(extern-c dot-q4k-4r ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32) (x5 u32) (x6 u32) (x7 u32) (x8 u32) (x9 u32) (x10 u32)) -> void "ampk_dot_q4_k_4r_a8_256_wasm")
(extern-c dot-q6k-4r ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32) (x5 u32) (x6 u32) (x7 u32) (x8 u32) (x9 u32) (x10 u32)) -> void "ampk_dot_q6_k_4r_a8_256_wasm")
(extern-c dot-q8-l2-rg ((x0 u32) (x1 u32) (x2 u32) (x3 u32) (x4 u32) (x5 u32) (x6 u32) (x7 u32) (x8 u32)) -> void "ampk_dot_q8_0_l2_rg_a8_32_wasm")

;; A typed view of an address, for the words this leaf writes itself.
(def- at32 ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))

;; Stride word i of the blob's header.
(def- par ((b i64) (i i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf at32 b)
    (return (ptr-load-u32 p i))))

;; One word at an address.
(def- put ((a i64) (x i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf at32 a)
    (ptr-put-u32! p 0 x)
    (return 0)))

;; Point the token arrays at the activation slots, five tokens of each width.
(def- tokens ((b i64)) -> i64
  (let ((i i64 0))
    (while (< i 5)
      (call-leaf put (+ b (+ 128 (* i 4))) (+ b (+ (* 3 8192) (* i 512))))
      (call-leaf put (+ b (+ 192 (* i 4))) (+ b (+ (* 4 8192) (* i 1536))))
      (set! i (+ i 1)))
    (return 0)))

;; Every SIMD128 quantizer and dot entry over the same blocks, one slot each. A void entry has no result
;; code, so this leaf writes zero where the others put theirs.
(def mlm_block_run ((b i64)) -> i64
  (call-leaf tokens b)
  (call-leaf put (+ b 266044) (quant32 (+ b 8192) 160 (+ b 262144)))
  (call-leaf put (+ b 266048) (quant32 (+ b 8832) 64 (+ b 264192)))
  (call-leaf put (+ b 270140) (quant256 (+ b 16384) 1280 (+ b 266240)))
  (call-leaf put (+ b 270144) (quant256 (+ b 21504) 512 (+ b 268288)))
  (call-leaf put (+ b 270336) (f32->bits (dot-q8 (+ b 40960) (+ b 24576) 5)))
  (call-leaf put (+ b 274236) 0)
  (call-leaf put (+ b 274432) (f32->bits (dot-q4 (+ b 49152) (+ b 24576) 5)))
  (call-leaf put (+ b 278332) 0)
  (call-leaf put (+ b 278528) (f32->bits (dot-q4k (+ b 122880) (+ b 32768) 5)))
  (call-leaf put (+ b 282428) 0)
  (call-leaf put (+ b 282624) (f32->bits (dot-q6k (+ b 131072) (+ b 32768) 5)))
  (call-leaf put (+ b 286524) 0)
  (call-leaf put (+ b 286720) (f32->bits (dot-q4k-l3 (+ b 147456) (+ b 139264) (+ b 32768) 5)))
  (call-leaf put (+ b 290620) 0)
  (call-leaf put (+ b 290816) (f32->bits (dot-q6k-l3 (+ b 163840) (+ b 155648) (+ b 32768) 5)))
  (call-leaf put (+ b 294716) 0)
  (call-leaf put (+ b 298812) (dot-q8-l1 (+ b 57344) (+ b 65536) (+ b 24576) 5 (+ b 294912)))
  (call-leaf put (+ b 302908) (dot-q4-l1 (+ b 73728) (+ b 81920) (+ b 24576) 5 (+ b 299008)))
  (call-leaf put (+ b 307004) (dot-q8-l1-mt (+ b 57344) (+ b 65536) (+ b 128) 5 5 (+ b 303104)))
  (call-leaf put (+ b 311100) (dot-q4-l1-mt (+ b 73728) (+ b 81920) (+ b 128) 5 5 (+ b 307200)))
  (call-leaf put (+ b 315196) (dot-q8-l2 (+ b 90112) (+ b 98304) (+ b 128) 5 5 (+ b 311296)))
  (call-leaf put (+ b 319292) (dot-q4-l2 (+ b 106496) (+ b 114688) (+ b 128) 5 5 (+ b 315392)))
  (call-leaf put (+ b 323388) (dot-q4k-mt (+ b 139264) (call-leaf par b 1) (+ b 147456) (call-leaf par b 2) (+ b 192) 5 5 (+ b 319488)))
  (call-leaf put (+ b 327484) (dot-q6k-mt (+ b 155648) (call-leaf par b 5) (+ b 163840) (call-leaf par b 6) (+ b 192) 5 5 (+ b 323584)))
  (dot-q8-4r (+ b 40960) (call-leaf par b 0) (+ b 24576) 5 (+ b 327680))
  (call-leaf put (+ b 331580) 0)
  (dot-q4k-4r (+ b 139264) (call-leaf par b 1) (call-leaf par b 3) (+ b 147456) (call-leaf par b 2) (call-leaf par b 4) 2 (+ b 192) 5 5 (+ b 331776))
  (call-leaf put (+ b 335676) 0)
  (dot-q6k-4r (+ b 155648) (call-leaf par b 5) (call-leaf par b 7) (+ b 163840) (call-leaf par b 6) (call-leaf par b 8) 2 (+ b 192) 5 5 (+ b 335872))
  (call-leaf put (+ b 339772) 0)
  (dot-q8-l2-rg (+ b 90112) (+ b 98304) (call-leaf par b 9) (call-leaf par b 10) 2 (+ b 128) 5 5 (+ b 339968))
  (call-leaf put (+ b 343868) 0)
  (return 0))
