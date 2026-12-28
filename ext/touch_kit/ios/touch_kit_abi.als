;;; The Kit's process record. Messages, contexts, blocks and the C functions come from the UIKit host's sources: join_touch_kit.aln names them.

;; The same words as in the host's own Host, as far as those definitions use them. A prefix of TkRuntime.
(struct-layout Host
  (send i64) (send_f i64) (main_queue i64) (stack_block i64) (descriptor i64) (context_class i64)
  (class_nsthread i64) (is_main_thread i64) (six f64) (six_rest (array f64 5)))
