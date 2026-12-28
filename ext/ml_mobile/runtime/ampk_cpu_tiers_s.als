;;; Tier registry lookup and CPU feature policy for the host's compiled-in tier objects.

(def xa-mlm-cpu-tiers-src ()
  '(
    ;; Encode the two C unsigned feature fields in their little-endian ABI order.
    (def ampk_cpu_from_hwcap_s ((h1 i64) (h2 i64)) -> i64
      (return (bit-or (shr (bit-and h1 1048576) 20)
                      (shl (bit-and h2 8192) 19))))

    ;; Pointer-sized slots hold both the registry entries and each tier's name field.
    (def- address ((base i64) (off i64) (width i64)) -> i64
      (if (= width 4)
        (let-mv ((p (ptr u32)) (unused i64)) (call-leaf as_u32 base)
          (return (ptr-load-u32 p off))))
      (let-mv ((p (ptr u64)) (unused i64)) (call-leaf as_u64 base)
        (return (ptr-load-u64 p off))))
    (def- as_u32 ((base i64)) -> (values (ptr u32) i64) (return (values base 0)))
    (def- as_u64 ((base i64)) -> (values (ptr u64) i64) (return (values base 0)))
    (def- as_name ((base i64)) -> (values (ptr u8) i64) (return (values base 0)))

    ;; Compare C names without reading beyond either terminator.
    (def- name_equal ((name (ptr u8)) (candidate (ptr u8))) -> i64
      (let ((i i64 0))
        (while (= 1 1)
          (let ((c i64 (ptr-load-u8 name i)))
            (if (!= c (ptr-load-u8 candidate i)) (return 0))
            (if (= c 0) (return 1)))
          (set! i (+ i 1)))
        (return 0)))

    ;; Match the name field at offset zero of each compiled-in tier.
    (def ampk_find_tier_s ((name (ptr u8)) (registry i64) (count i64) (width i64)) -> i64
      (if (ptr-null? name) (return 0))
      (let ((i i64 0))
        (while (< i count)
          (let* ((tier i64 (call-leaf address registry i width))
                 (candidate i64 (call-leaf address tier 0 width)))
            (let-mv ((s (ptr u8)) (unused i64)) (call-leaf as_name candidate)
              (if (= (call-leaf name_equal name s) 1) (return tier))))
          (set! i (+ i 1)))
        (return 0)))

    ;; Select the last compiled tier on Wasm, or the best supported tier on AArch64.
    (def- selected ((features i64) (count i64)) -> i64
      (if (< count 4) (return (- count 1)))
      (if (= (bit-and features 4294967295) 0) (return 1))
      (return (if (= (shr features 32) 0) 2 3)))

    ;; AArch64 tiers form a prefix, with I8MM additionally requiring DotProd.
    (def ampk_tier_supported_s ((tier i64) (features i64) (registry i64) (count i64) (width i64)) -> i64
      (let ((i i64 (call-leaf selected features count)))
        (while (>= i 0)
          (if (= tier (call-leaf address registry i width)) (return 1))
          (set! i (- i 1)))
        (return 0)))

    ;; Return the canonical C tier object, including its kernel table.
    (def ampk_select_tier_s ((features i64) (registry i64) (count i64) (width i64)) -> i64
      (return (call-leaf address registry (call-leaf selected features count) width)))))
