;;; examples/alien_os/unified_x64/capstone_fs/test_ufiles_script_s.als -- Scripted stand-ins of the six storage FSMs for
;;; test_capstone_ufiles.aln. Each step returns the next action of a script and writes the script's words into m[], so
;;; a test can hand the effect runners any action with any operand. An empty script finishes the run with result 1 and no
;;; flags (the V2.1 publication: with wire error 0).
;;;
;;; Script memory (fixed address 0x50420000): 6 queues of 4096 B, one per FSM. Word 0 counts the steps, word 1 is the
;;; read offset in words and word 2 the end offset; each record is {action, n, n * (m[] index, value)}.

;; Turn an address of the script area into a pointer.
(def- at-addr ((a i64)) -> (values (ptr u64 mut) i64)
  (return (values a 0)))

;; Play the next record of queue k into m (at byte offset mo of ctx); `res` is the m[] index of the run's result.
(def- play ((k i64) (ctx (slice u8 mut)) (mo i64) (res i64)) -> i64
  (let-mv ((q (ptr u64 mut)) (z i64)) (call-leaf at-addr (+ 0x50420000 (* k 4096)))
    (ptr-put-u64! q 0 (+ (ptr-load-u64 q 0) (+ z 1)))
    (let ((r i64 (ptr-load-u64 q 1)) (i i64 0))
      (if (>= r (ptr-load-u64 q 2))
        (progn
          (put-u64! ctx (+ mo (* res 8)) (if (= k 3) 0 1))
          (put-u64! ctx (+ mo (* (+ res 2) 8)) 0)
          (return (if (= k 3) 1 0))))
      (let ((act i64 (ptr-load-u64 q r)) (n i64 (ptr-load-u64 q (+ r 1))))
        (while (< i n)
          (put-u64! ctx (+ mo (* (ptr-load-u64 q (+ r (+ 2 (* i 2)))) 8)) (ptr-load-u64 q (+ r (+ 3 (* i 2)))))
          (set! i (+ i 1)))
        (ptr-put-u64! q 1 (+ r (+ 2 (* n 2))))
        (return act))))
  (return 0))

;; The six FSM entry points; their link signatures are those of the real modules.
(def ufs_st_step ((core (slice u8 mut)) (ctx (slice u8 mut)) (blk_rb (slice u8 mut)) (cache_buf (slice u8))
                  (pend (slice u8 mut)) (aux_in (slice u8)) (aux_out (slice u8 mut))) -> i64
  (return (call-leaf play 0 ctx 0 20)))
(def ufs_mt_step ((core (slice u8 mut)) (ctx (slice u8 mut)) (blk (slice u8)) (in (slice u8)) (out (slice u8 mut))) -> i64
  (return (call-leaf play 1 ctx 0 16)))
(def ufs_pub_step ((heap (slice u8 mut)) (core_addr i64) (ctx (slice u8 mut)) (blk (slice u8 mut))) -> i64
  (return (call-leaf play 2 ctx 0 37)))
(def ufs_v21_pub_step ((v21 (slice u8 mut)) (heap (slice u8 mut)) (core_addr i64) (pctx (slice u8)) (kb (slice u8 mut))
                       (pub (slice u8 mut))) -> i64
  (return (call-leaf play 3 pub 1320 13)))
(def ufs_v21_ops_step ((v21 (slice u8 mut)) (heap (slice u8 mut)) (kb (slice u8 mut)) (blk (slice u8)) (ops (slice u8 mut))
                       (aux (slice u8 mut))) -> i64
  (return (call-leaf play 4 ops 0 20)))
(def ufs_rpc_handle_step ((core (slice u8 mut)) (ctx (slice u8 mut)) (req_pg (slice u8)) (rep_pg (slice u8 mut))
                          (sp3_keys (slice u8)) (commit_pl (slice u8 mut))) -> i64
  (return (call-leaf play 5 ctx 0 20)))
