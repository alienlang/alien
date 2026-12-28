;;; residue_driver.aln calls a function through this AArch64 code, since no Alien-S leaf can see what another one leaves
;;; in registers. As a C function, (leaf, args, save) passes ten words, and then stores the registers that a call may
;;; change and the 2 KiB below the stack pointer. Those 2 KiB and the registers that a callee has to preserve are zero
;;; before the call, so whatever differs between two calls comes from the function.

(const-table Code (array u32 55)
  (;; Save x19 to x30.
   0xa9ba7bfd 0xa90153f3 0xa9025bf5 0xa90363f7 0xa9046bf9 0xa90573fb
   ;; x19 = save, x16 = leaf, x17 = args.
   0xaa0203f3 0xaa0003f0 0xaa0103f1
   ;; Zero 2 KiB below the stack pointer of the call.
   0xd12043e9 0xd280200a 0xf800853f 0xf100054a 0x54ffffc1
   ;; Zero x20 to x29.
   0xd2800014 0xd2800015 0xd2800016 0xd2800017 0xd2800018 0xd2800019 0xd280001a 0xd280001b 0xd280001c
   0xd280001d
   ;; Pass args[8..9] on the stack and args[0..7] in registers.
   0xa9442628 0xa9bf27e8 0xa9431e26 0xa9421624 0xa9410e22 0xa9400620
   ;; Call the leaf.
   0xd63f0200
   ;; save[0..17] = x0 to x17.
   0xa9000660 0xa9010e62 0xa9021664 0xa9031e66 0xa9042668 0xa9052e6a 0xa906366c 0xa9073e6e 0xa9084670
   ;; save[18..273] = 2 KiB below the stack pointer.
   0xd12003e1 0x91024262 0xd2802003 0xf8408424 0xf8008444 0xf1000463 0x54ffffa1
   ;; Restore the saved registers and return.
   0x910043ff 0xa94153f3 0xa9425bf5 0xa94363f7 0xa9446bf9 0xa94573fb 0xa8c67bfd 0xd65f03c0))

(extern-data sha256 "am_codec_s_sha256")
(extern-data digest "am_codec_s_digest")
(extern-data mac "am_reload_host_mac")

;; Write the code to a page, and return the address of a function: 0 for am_codec_s_sha256, 1 for am_codec_s_digest and
;; 2 for am_reload_host_mac, which is C.
(def am_probe_look_code ((page (slice u8 mut))) -> i64
  (let ((i i64 0))
    (while (< i 55)
      (put-u32! page (* i 4) (table-ref Code i))
      (set! i (+ i 1)))
    (return 0)))
(def am_probe_look_leaf ((k i64)) -> i64
  (return (cond ((= k 0) (extern-addr sha256)) ((= k 1) (extern-addr digest)) (t (extern-addr mac)))))
