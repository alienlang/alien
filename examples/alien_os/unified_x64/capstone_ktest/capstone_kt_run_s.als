;;; examples/alien_os/unified_x64/capstone_ktest/capstone_kt_run_s.als
;;; Freestanding MIR-verified Typed Alien-S runner for the Capstone kernel test tables. ktest_table_emit.aln compiles
;;; the declarative scripts capstone_kt_{w1,w2,afs_*}.aln into the position-independent step table `kt_tbl`; this
;;; module embeds it, resumes a script where its last action left off, and returns the next action to the C executor.
;;; Also holds the ticket, frame and pixel scan leaves that kcapstone_w{1,2}_tests.inc calls under its own locks.
;;; Linked strictly into k_kcapstone_test.o / k_kcapstone_pq_test.o (never release ELFs).
;;;
;;; Pointer word: access width << 28 | buffer << 24 | byte offset. Buffers 0..5 are the caller's slices, 6 is the
;;; script temporaries (which do not survive an action) and 7 the table.

;; Evaluation stack, bit mask of read-only buffers and `let` temporaries of the running step; overflowing the stack or
;; the temporaries traps. Only the boot CPU runs test scripts, one step at a time.
(static-buf kt_stack 256)
(static-buf kt_guard 8)
(static-buf kt_temps 256)

;; Stand-ins for the buffers 4 and 5 that a four-buffer machine does not have. Those two come first in every signature
;; because the MIR verifier only lets a static address travel in an argument register, not on the stack.
(static-buf kt_none4 1)
(static-buf kt_none5 1)

;; Loads the w-byte little-endian word at s[o], bounds-checked by the slice; any other width traps.
(def- kt_rd ((s (slice u8)) (o i64) (w i64)) -> i64
  (cond
    ((= w 8) (return (load-u64 s o)))
    ((= w 4) (return (load-u32 s o)))
    ((= w 2) (return (load-u16 s o)))
    (else (return (at s (if (= w 1) o -1))))))

;; Stores v as a w-byte word at s[o]; a value wider than w bytes traps instead of being truncated.
(def- kt_wr ((s (slice u8 mut)) (o i64) (w i64) (v i64)) -> i64
  (cond
    ((= w 8) (put-u64! s o v))
    ((= w 4) (put-u32! s o v))
    ((= w 2) (put-u16! s o v))
    (else (put! s (if (= w 1) o -1) v)))
  (return 0))

;; Loads the w-byte word at offset o of the embedded step table. Static storage is always read in place: a helper that
;; took its address would make the MIR verifier treat every loaded value as a possible address.
(def- kt_tb ((o i64) (w i64)) -> i64
  (cond
    ((= w 8) (return (load-u64 (extern-blob kt_tbl) o)))
    ((= w 4) (return (load-u32 (extern-blob kt_tbl) o)))
    ((= w 2) (return (load-u16 (extern-blob kt_tbl) o)))
    (else (return (at (extern-blob kt_tbl) o)))))

;; Loads through pointer word p.
(def- kt_ld ((b4 (slice u8 mut)) (b5 (slice u8 mut)) (b0 (slice u8 mut)) (b1 (slice u8 mut))
             (b2 (slice u8 mut)) (b3 (slice u8 mut)) (p i64)) -> i64
  (let ((b i64 (bit-and (shr p 24) 15))
        (o i64 (bit-and p 0xffffff))
        (w i64 (shr p 28)))
    (cond
      ((= b 0) (return (call-leaf kt_rd b0 o w)))
      ((= b 1) (return (call-leaf kt_rd b1 o w)))
      ((= b 2) (return (call-leaf kt_rd b2 o w)))
      ((= b 3) (return (call-leaf kt_rd b3 o w)))
      ((= b 4) (return (call-leaf kt_rd b4 o w)))
      ((= b 5) (return (call-leaf kt_rd b5 o w)))
      ((= b 6) (return (load-u64 kt_temps o)))
      (else (return (call-leaf kt_tb (if (= b 7) o -1) w))))))

;; Stores v through pointer word p. A store to a read-only buffer or to the table (buffer 7) traps.
(def- kt_st ((b4 (slice u8 mut)) (b5 (slice u8 mut)) (b0 (slice u8 mut)) (b1 (slice u8 mut))
             (b2 (slice u8 mut)) (b3 (slice u8 mut)) (p i64) (v i64)) -> i64
  (let ((b i64 (bit-and (shr p 24) 15))
        (o i64 (bit-and p 0xffffff))
        (w i64 (shr p 28)))
    (if (!= (bit-and (shr (load-u64 kt_guard 0) b) 1) 0) (return (load-u64 kt_stack -8)))
    (cond
      ((= b 0) (return (call-leaf kt_wr b0 o w v)))
      ((= b 1) (return (call-leaf kt_wr b1 o w v)))
      ((= b 2) (return (call-leaf kt_wr b2 o w v)))
      ((= b 3) (return (call-leaf kt_wr b3 o w v)))
      ((= b 4) (return (call-leaf kt_wr b4 o w v)))
      ((= b 5) (return (call-leaf kt_wr b5 o w v)))
      (else (put-u64! kt_temps (if (= b 6) o -1) v) (return 0)))))

;; Pointer p advanced by o bytes; traps on a negative offset or one that would leave the 24-bit offset field and so
;; name another buffer.
(def- kt_idx ((p i64) (o i64)) -> i64
  (if (or (u<= 0x1000000 o) (< 0xffffff (+ (bit-and p 0xffffff) o))) (return (load-u64 kt_stack -8)))
  (return (+ p o)))

;; Binary operators 32..49 of the table; comparisons yield 0 or 1. Any other opcode traps on a negative index.
(def- kt_bin ((op i64) (a i64) (b i64)) -> i64
  (cond
    ((= op 32) (return (+ a b)))
    ((= op 33) (return (- a b)))
    ((= op 34) (return (* a b)))
    ((= op 35) (return (/ a b)))
    ((= op 36) (return (urem a b)))
    ((= op 37) (return (bit-and a b)))
    ((= op 38) (return (bit-or a b)))
    ((= op 39) (return (bit-xor a b)))
    ((= op 40) (return (shl a b)))
    ((= op 41) (return (shr a b)))
    ((= op 42) (return (if (= a b) 1 0)))
    ((= op 43) (return (if (!= a b) 1 0)))
    ((= op 44) (return (if (< a b) 1 0)))
    ((= op 45) (return (if (<= a b) 1 0)))
    ((= op 46) (return (if (> a b) 1 0)))
    ((= op 47) (return (if (>= a b) 1 0)))
    ((= op 48) (return (if (u< a b) 1 0)))
    ((= op 49) (return (if (u<= a b) 1 0)))
    (else (return (load-u64 kt_stack (- 0 op))))))

;; Byte-range operators: 10 zero(p n), 11 copy(p q n) -> p+n, 12 equal(p q n), 13 pattern(p n seed),
;; 14 pattern-equal(p n seed).
(def- kt_bulk ((b4 (slice u8 mut)) (b5 (slice u8 mut)) (b0 (slice u8 mut)) (b1 (slice u8 mut))
               (b2 (slice u8 mut)) (b3 (slice u8 mut)) (op i64) (dst i64) (x i64) (y i64)) -> i64
  (let ((p i64 (bit-or (bit-and dst 0xfffffff) 0x10000000))
        (n i64 (if (or (= op 11) (= op 12)) y x))
        (i i64 0))
    (if (< n 0) (return (load-u64 kt_stack n)))
    (while (< i n)
      (let ((v i64 (cond
                     ((= op 10) 0)
                     ((< op 13)
                      (call-leaf kt_ld b4 b5 b0 b1 b2 b3
                        (+ (bit-or (bit-and x 0xfffffff) 0x10000000) i)))
                     (else (bit-and (+ (+ (* i 7) (* y 13)) 1) 0xff)))))
        (if (or (= op 12) (= op 14))
          (if (!= (call-leaf kt_ld b4 b5 b0 b1 b2 b3 (+ p i)) v) (return 0))
          (call-leaf kt_st b4 b5 b0 b1 b2 b3 (+ p i) v)))
      (set! i (+ i 1)))
    (return (if (= op 11) (+ p n) 1))))

;; Appends unsigned decimal v at p and returns the pointer past the last digit.
(def- kt_dec ((b4 (slice u8 mut)) (b5 (slice u8 mut)) (b0 (slice u8 mut)) (b1 (slice u8 mut))
              (b2 (slice u8 mut)) (b3 (slice u8 mut)) (p i64) (v i64)) -> i64
  (let ((div i64 1))
    (while (u<= 10 (udiv v div))
      (set! div (* div 10)))
    (while (!= div 0)
      (call-leaf kt_st b4 b5 b0 b1 b2 b3 p (+ 48 (urem (udiv v div) 10)))
      (set! p (+ p 1))
      (set! div (udiv div 10)))
    (return p)))

;; Runs machine m from its saved resume offset (0 = first call) to the next action and returns the action code.
;; The table header holds per machine a u32 pointer word of the resume cell, a u24 entry offset and the u8 mask of
;; read-only buffers.
(def- kt_run ((b4 (slice u8 mut)) (b5 (slice u8 mut)) (b0 (slice u8 mut)) (b1 (slice u8 mut))
              (b2 (slice u8 mut)) (b3 (slice u8 mut)) (m i64)) -> i64
  (let* ((cell i64 (call-leaf kt_tb (* m 8) 4))
         (pc i64 (call-leaf kt_ld b4 b5 b0 b1 b2 b3 cell))
         (sp i64 0))
    (put-u64! kt_guard 0 (call-leaf kt_tb (+ (* m 8) 7) 1))
    (if (= pc 0) (set! pc (bit-and (call-leaf kt_tb (+ (* m 8) 4) 4) 0xffffff)))
    (while (= 1 1)
      (let ((op i64 (call-leaf kt_tb pc 1)))
        (set! pc (+ pc 1))
        (cond
          ((>= op 32)
           (set! sp (- sp 8))
           (put-u64! kt_stack (- sp 8) (call-leaf kt_bin op (load-u64 kt_stack (- sp 8)) (load-u64 kt_stack sp))))
          ((<= op 1)
           (let ((v i64 (call-leaf kt_tb pc 4)))
             (put-u64! kt_stack sp (if (= op 0) v (- v 0x100000000))))
           (set! sp (+ sp 8))
           (set! pc (+ pc 4)))
          ((= op 16)
           (put-u64! kt_stack sp (call-leaf kt_tb pc 1))
           (set! sp (+ sp 8))
           (set! pc (+ pc 1)))
          ((= op 2)
           (put-u64! kt_stack sp (call-leaf kt_tb pc 8))
           (set! sp (+ sp 8))
           (set! pc (+ pc 8)))
          ((= op 3)
           (put-u64! kt_stack sp (+ 0x17000000 (+ pc 2)))
           (set! sp (+ sp 8))
           (set! pc (+ pc (+ 2 (call-leaf kt_tb pc 2)))))
          ((= op 4) (put-u64! kt_stack (- sp 8) (call-leaf kt_ld b4 b5 b0 b1 b2 b3 (load-u64 kt_stack (- sp 8)))))
          ((= op 5)
           (set! sp (- sp 16))
           (call-leaf kt_st b4 b5 b0 b1 b2 b3 (load-u64 kt_stack sp) (load-u64 kt_stack (+ sp 8))))
          ((= op 6)
           (set! sp (- sp 8))
           (set! pc (+ pc (if (= (load-u64 kt_stack sp) 0) (+ 4 (call-leaf kt_tb pc 4)) 4))))
          ((= op 7) (set! pc (- (+ pc (+ 4 (call-leaf kt_tb pc 4))) 0x800000)))
          ((= op 8)
           (call-leaf kt_st b4 b5 b0 b1 b2 b3 cell pc)
           (return (load-u64 kt_stack (- sp 8))))
          ((= op 9) (set! sp (- sp 8)))
          ((= op 10)
           (set! sp (- sp 16))
           (call-leaf kt_bulk b4 b5 b0 b1 b2 b3 op (load-u64 kt_stack sp) (load-u64 kt_stack (+ sp 8)) 0))
          ((= op 15)
           (set! sp (- sp 8))
           (put-u64! kt_stack (- sp 8) (call-leaf kt_dec b4 b5 b0 b1 b2 b3 (load-u64 kt_stack (- sp 8)) (load-u64 kt_stack sp))))
          ((= op 17)
           (set! sp (- sp 8))
           (put-u64! kt_stack (- sp 8) (call-leaf kt_idx (load-u64 kt_stack (- sp 8)) (load-u64 kt_stack sp))))
          (else
           (set! sp (- sp 16))
           (if (> op 14) (return (load-u64 kt_stack (- 0 op))))
           (put-u64! kt_stack (- sp 8)
             (call-leaf kt_bulk b4 b5 b0 b1 b2 b3 op (load-u64 kt_stack (- sp 8)) (load-u64 kt_stack sp)
               (load-u64 kt_stack (+ sp 8))))))))
    (return 1)))

;; 1 when s is present and at least n bytes long.
(def- kt_has ((s (slice u8)) (n i64)) -> i64
  (return (if (or (slice-null? s) (< (len s) n)) 0 1)))

;; Runs four-buffer machine m, or fails (1) before any action when a buffer is missing or shorter than n0..n3;
;; ktest_table_emit.aln rejects a script that names buffer 4 or 5.
(def- kt_run4 ((b0 (slice u8 mut)) (b1 (slice u8 mut)) (b2 (slice u8 mut)) (b3 (slice u8 mut)) (m i64)
               (n0 i64) (n1 i64) (n2 i64) (n3 i64)) -> i64
  (if (or (= (call-leaf kt_has b0 n0) 0) (= (call-leaf kt_has b1 n1) 0) (= (call-leaf kt_has b2 n2) 0)
          (= (call-leaf kt_has b3 n3) 0))
    (return 1))
  (return (call-leaf kt_run kt_none4 kt_none5 b0 b1 b2 b3 m)))

;; Wave-1 script machine 0 over struct kt_w1_ctx, doms, scheduler state and struct kcap_state.
(def kt_w1_step ((ctx (slice u8 mut)) (doms (slice u8 mut)) (st (slice u8 mut)) (kcs (slice u8 mut))) -> i64
  (return (call-leaf kt_run4 ctx doms st kcs 0 1168 20096 8192 336)))

;; Wave-2 script machine 1 over struct kt_w2_ctx, the RPC page, doms, Cap32 table, CapTables and struct kcap_state.
(def kt_w2_step ((ctx (slice u8 mut)) (pg (slice u8 mut)) (doms (slice u8 mut)) (cap32 (slice u8 mut))
                 (caps (slice u8 mut)) (kcs (slice u8 mut))) -> i64
  (if (or (= (call-leaf kt_has ctx 2200) 0) (= (call-leaf kt_has pg 4096) 0) (= (call-leaf kt_has doms 20096) 0)
          (= (call-leaf kt_has cap32 1024) 0) (= (call-leaf kt_has caps 16384) 0) (= (call-leaf kt_has kcs 336) 0))
    (return 1))
  (return (call-leaf kt_run caps kcs ctx pg doms cap32 1)))

;; AlienFS mode driver machine 2 over its frame, action block, payload page and reply page.
(def kt_afs_drv_step ((st (slice u8 mut)) (act (slice u8 mut)) (pl (slice u8 mut)) (rep (slice u8 mut))) -> i64
  (return (call-leaf kt_run4 st act pl rep 2 256 128 4096 4096)))

;; V1 AlienFS RPC suite machine 3.
(def kt_afs_ops_fsm_step ((st (slice u8 mut)) (act (slice u8 mut)) (pl (slice u8 mut)) (rep (slice u8 mut))) -> i64
  (return (call-leaf kt_run4 st act pl rep 3 256 128 4096 4096)))

;; V2.1 AlienFS RPC suite machine 4.
(def kt_afs_v21_fsm_step ((st (slice u8 mut)) (act (slice u8 mut)) (pl (slice u8 mut)) (rep (slice u8 mut))) -> i64
  (return (call-leaf kt_run4 st act pl rep 4 256 128 4096 4096)))

;; Two-vCPU Cut-1 suite machine 5.
(def kt_afs_smp_step ((st (slice u8 mut)) (act (slice u8 mut)) (pl (slice u8 mut)) (rep (slice u8 mut))) -> i64
  (return (call-leaf kt_run4 st act pl rep 5 256 128 4096 4096)))

;; Section 2.2 kernel authority suite machine 6 over the struct kt_afs_kb snapshot, tickets and doms.
(def kt_afs_auth_step ((st (slice u8 mut)) (act (slice u8 mut)) (pl (slice u8 mut)) (kb (slice u8 mut))
                       (tickets (slice u8 mut)) (doms (slice u8 mut))) -> i64
  (if (or (= (call-leaf kt_has st 256) 0) (= (call-leaf kt_has act 128) 0) (= (call-leaf kt_has pl 4096) 0)
          (= (call-leaf kt_has kb 2032) 0) (= (call-leaf kt_has tickets 13312) 0) (= (call-leaf kt_has doms 20096) 0))
    (return 1))
  (return (call-leaf kt_run tickets doms st act pl kb 6)))

;; Shared Wave-1 test FSM context header (96 B; r[24]@96, str_buf@288, ring@448, ent@976, out_ent@1008, buf@1040).
(struct-layout W1Ctx
  (pc u64)
  (mode u64)
  (rc u64)
  (out1 u64)
  (out2 u64)
  (out3 u64)
  (a0 u64)
  (a1 u64)
  (a2 u64)
  (a3 u64)
  (a4 u64)
  (a5 u64))

;; Counts zero bytes in buf[0..n) for pool/DMA free-frame accounting.
(def- w1_count_zero_u8 ((buf (slice u8)) (n i64)) -> i64
  (if (or (< n 0) (< (len buf) n))
    (return 0))
  (let ((i i64 0)
        (cnt i64 0))
    (while (< i n)
      (if (= (at buf i) 0)
        (set! cnt (+ cnt 1)))
      (set! i (+ i 1)))
    (return cnt)))

;; Counts free shared reply tickets (state == 0) across slots 0..55 of g_tickets.
(def- w1_count_free_tickets ((tickets (slice u8))) -> i64
  (if (< (len tickets) 11648)
    (return 0))
  (let ((i i64 0)
        (cnt i64 0))
    (while (< i 56)
      (if (= (at tickets (* i 208)) 0)
        (set! cnt (+ cnt 1)))
      (set! i (+ i 1)))
    (return cnt)))

;; Shortens expires_ns on live shared tickets matching reply_tok (by_req=0) or req_dom_id (by_req=1).
(def- w1_shorten_tickets ((tickets (slice u8 mut)) (by_req i64) (key i64) (new_exp i64)) -> i64
  (if (< (len tickets) 11648)
    (return 0))
  (let ((i i64 0)
        (n i64 0))
    (while (< i 56)
      (let ((o i64 (* i 208)))
        (if (= (at tickets o) 1)
          (if (or (and (= by_req 0) (= (load-u64 tickets (+ o 40)) key))
                  (and (!= by_req 0) (= (load-u32 tickets (+ o 8)) key)))
            (progn
              (put-u64! tickets (+ o 56) new_exp)
              (set! n (+ n 1))))))
      (set! i (+ i 1)))
    (return n)))

;; Marks the first free shared reply ticket with dirty provenance fields and returns its index, or -1.
(def- w1_dirty_free_ticket ((tickets (slice u8 mut))) -> i64
  (if (< (len tickets) 11648)
    (return -1))
  (let ((i i64 0))
    (while (< i 56)
      (let ((o i64 (* i 208)))
        (if (= (at tickets o) 0)
          (progn
            (put! tickets (+ o 72) 0xff)
            (put! tickets (+ o 73) 3)
            (return i))))
      (set! i (+ i 1)))
    (return -1)))

;; Saturates the first 8 shared reply tickets for DOM_FILES -> DOM_BLK_DRV and returns updated tok counter.
(def- w1_saturate_tickets ((tickets (slice u8 mut)) (files_gen i64) (exp_ns i64) (tok_base i64)) -> i64
  (if (< (len tickets) 1664)
    (return tok_base))
  (let ((i i64 0)
        (tok i64 tok_base))
    (while (< i 8)
      (let ((o i64 (* i 208)))
        (set! tok (+ tok 1))
        (put! tickets o 1)
        (put-u32! tickets (+ o 8) 3)
        (put-u64! tickets (+ o 24) files_gen)
        (put-u32! tickets (+ o 12) 40)
        (put-u64! tickets (+ o 32) 1)
        (put-u64! tickets (+ o 40) tok)
        (put-u64! tickets (+ o 56) exp_ns))
      (set! i (+ i 1)))
    (return tok)))

;; Fills all bytes of buf with (val & 0xff) (check=0) or returns first mismatching index / -1 (check=1).
(def- w1_byte_scan ((buf (slice u8 mut)) (val i64) (is_check i64)) -> i64
  (let ((b i64 (bit-and val 0xff))
        (n i64 (len buf))
        (i i64 0))
    (while (< i n)
      (if (= is_check 0)
        (put! buf i b)
        (if (!= (at buf i) b)
          (return i)))
      (set! i (+ i 1)))
    (return (if (= is_check 0) n -1))))

;; Appends unsigned decimal val followed by newline to dst[off..cap) and NUL-terminates.
(def- w1_append_u64_nl ((dst (slice u8 mut)) (off i64) (cap i64) (val i64)) -> i64
  (let ((n i64 0)
        (v i64 val)
        (start i64 off))
    (if (= v 0)
      (progn
        (if (< off (- cap 2))
          (progn (put! dst off 48) (set! off (+ off 1)))))
      (progn
        (while (and (!= v 0) (< off (- cap 2)))
          (put! dst off (+ 48 (urem v 10)))
          (set! off (+ off 1))
          (set! v (udiv v 10)))
        (let ((lo i64 start)
              (hi i64 (- off 1)))
          (while (< lo hi)
            (let ((tmp i64 (at dst lo)))
              (put! dst lo (at dst hi))
              (put! dst hi tmp))
            (set! lo (+ lo 1))
            (set! hi (- hi 1))))))
    (if (< off (- cap 1))
      (progn (put! dst off 10) (set! off (+ off 1))))
    (put! dst off 0)
    (return off)))

;; Unified Wave-1 buffer helper (op 0=count_zero, 1=count_free_tkt, 6=fill_u8, 7=check_u8, 8=append_u64_nl).
(def kt_w1_mem_op ((op i64) (buf (slice u8 mut)) (a0 i64)) -> i64
  (if (slice-null? buf)
    (return 0))
  (cond
    ((= op 0) (return (call-leaf w1_count_zero_u8 buf a0)))
    ((= op 1) (return (call-leaf w1_count_free_tickets buf)))
    ((= op 6) (return (call-leaf w1_byte_scan buf a0 0)))
    ((= op 8)
     (let ((n i64 (len buf))
           (i i64 0))
       (while (and (< i n) (!= (at buf i) 0))
         (set! i (+ i 1)))
       (return (call-leaf w1_append_u64_nl buf i n a0))))
    (else (return (call-leaf w1_byte_scan buf a0 1)))))

;; Executes Wave-1 act==11 ticket/free-count ops under frame_lock and returns updated g_next_reply_tok.
(def kt_w1_ticket_op ((ctx (slice u8 mut)) (tickets (slice u8 mut))
                      (fown (slice u8)) (down (slice u8))
                      (now_ns i64) (next_tok i64)) -> i64
  (if (or (slice-null? ctx) (< (len ctx) 1168) (slice-null? tickets) (< (len tickets) 11648))
    (return next_tok))
  (let ((a0 i64 (field-get W1Ctx a0 ctx 0))
        (a1 i64 (field-get W1Ctx a1 ctx 0))
        (a2 i64 (field-get W1Ctx a2 ctx 0)))
    (cond
      ((= a0 0)
       (field-put! W1Ctx rc ctx 0 (call-leaf w1_count_zero_u8 fown 4096))
       (field-put! W1Ctx out1 ctx 0 (call-leaf w1_count_zero_u8 down 768))
       (field-put! W1Ctx out2 ctx 0 (call-leaf w1_count_free_tickets tickets))
       (return next_tok))
      ((or (= a0 1) (= a0 2))
       (field-put! W1Ctx rc ctx 0
         (call-leaf w1_shorten_tickets tickets (if (= a0 2) 1 0) a1 (+ now_ns a2)))
       (return next_tok))
      ((= a0 3)
       (field-put! W1Ctx rc ctx 0 (call-leaf w1_dirty_free_ticket tickets))
       (return next_tok))
      ((= a0 4)
       (let ((o i64 (* a1 208)))
         (field-put! W1Ctx rc ctx 0
           (if (or (< a1 0) (>= a1 56) (!= (at tickets (+ o 72)) 0) (!= (at tickets (+ o 73)) 0)) 1 0)))
       (return next_tok))
      ((= a0 5)
       (return (call-leaf w1_saturate_tickets tickets a1 (+ now_ns 5000000000) next_tok)))
      (else (return next_tok)))))

;; Fills a 4-byte-aligned pixel buffer with ARGB u32 val (check=0) or returns first mismatch / -1 (check=1).
(def- w2_u32_scan ((buf (slice u8 mut)) (val i64) (is_check i64)) -> i64
  (let ((v i64 (bit-and val 0xffffffff))
        (n i64 (bit-and (len buf) (bit-not 3)))
        (o i64 0))
    (while (< o n)
      (if (= is_check 0)
        (put-u32! buf o v)
        (if (!= (load-u32 buf o) v)
          (return (shr o 2))))
      (set! o (+ o 4)))
    (return (if (= is_check 0) (shr n 2) -1))))

;; Sets owner_dom_id on the ARMED consent_ticket matching tid; returns 1 if found, else 0.
(def- w2_set_cticket_owner ((tickets (slice u8 mut)) (tid i64) (owner_dom_id i64)) -> i64
  (if (< (len tickets) 2560)
    (return 0))
  (let ((i i64 0))
    (while (< i 16)
      (let ((o i64 (* i 160)))
        (if (and (= (at tickets o) 1) (= (load-u64 tickets (+ o 8)) tid))
          (progn
            (put-u32! tickets (+ o 28) (bit-and owner_dom_id 0xffffffff))
            (return 1))))
      (set! i (+ i 1)))
    (return 0)))

;; Marks all slots active with expiry_ms = 1 across count entries of stride bytes at exp_off.
(def- w2_expire_table ((tbl (slice u8 mut)) (cnt i64) (stride i64) (exp_off i64)) -> i64
  (if (< (len tbl) (* cnt stride))
    (return 0))
  (let ((i i64 0))
    (while (< i cnt)
      (let ((o i64 (* i stride)))
        (put! tbl o 1)
        (put-u64! tbl (+ o exp_off) 1))
      (set! i (+ i 1)))
    (return cnt)))

;; Unified Wave-2 pixel/consent-table memory helper (op 0=fill32, 1=check32, 2=set_owner, 3=exp_tkt, 4=exp_bind).
(def kt_w2_mem_op ((op i64) (buf (slice u8 mut)) (a0 i64) (a1 i64)) -> i64
  (if (slice-null? buf)
    (return 0))
  (cond
    ((= op 0) (return (call-leaf w2_u32_scan buf a0 0)))
    ((= op 1) (return (call-leaf w2_u32_scan buf a0 1)))
    ((= op 2) (return (call-leaf w2_set_cticket_owner buf a0 a1)))
    ((= op 3) (return (call-leaf w2_expire_table buf 16 160 80)))
    (else (return (call-leaf w2_expire_table buf 32 112 48)))))
