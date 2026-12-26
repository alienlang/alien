-- @alien-proof: extracted
-- RFC 9051 / 3501 IMAP4rev1/rev2 checked framing, prefix-completeness, literals, grammar, roles and encoders.
import ImapCheckedExtracted

namespace ImapCheckedProof
open AlienPrelude ImapCheckedExtracted

-- Wire literals are ASCII, so each character is one octet.
def wire (s : String) : List Int := s.toList.map fun c => c.toNat

-- Build `{s}` bytes without embedding brace characters inside Lean string literals.
def br (s : String) : List Int := [123] ++ wire s ++ [125]

-- Full eight-slot record over a raw byte list under standard test budgets.
def bparse (bs : List Int) (f : Int) : List Int :=
  imap_checked_imap_validate_typed bs 0 bs.length f 8192 65536 32 32 64

-- Full eight-slot record of a one-shot validation under standard test budgets.
def parse (s : String) (f : Int) : List Int := bparse (wire s) f

-- Status code of a one-shot validation over raw byte list.
def bstatus (bs : List Int) (f : Int) : Int := imap_checked_field_typed (bparse bs f) 0

-- Status code of a one-shot validation.
def status (s : String) (f : Int) : Int := bstatus (wire s) f

-- Status code with explicit budgets at a nonzero offset over raw bytes.
def bcapped (bs : List Int) (f ml mlit mlits md mm : Int) : Int :=
  imap_checked_field_typed
    (imap_checked_imap_validate_typed ([35, 35] ++ bs) 2 (2 + bs.length) f ml mlit mlits md mm) 0

-- Status code with explicit budgets at a nonzero offset.
def capped (s : String) (f ml mlit mlits md mm : Int) : Int :=
  bcapped (wire s) f ml mlit mlits md mm

-- True iff full message returns 0 and EVERY strict prefix 0 < k < bs.length returns -2 (incomplete).
def prefixOk (bs : List Int) (f : Int) : Bool :=
  (imap_checked_field_typed (imap_checked_imap_validate_typed bs 0 bs.length f 8192 65536 32 32 64) 0 == 0) &&
  (List.range (bs.length - 1)).all (fun i =>
    let k : Int := (i + 1 : Nat)
    imap_checked_field_typed (imap_checked_imap_validate_typed bs 0 k f 8192 65536 32 32 64) 0 == -2)

private theorem record_exact (m : List Int) (len : m.length = 8) (a b c d e f g h : Int) :
    imap_checked_record_typed m a b c d e f g h = [a, b, c, d, e, f, g, h] := by
  cases m with | nil => simp at len | cons x0 m =>
  cases m with | nil => simp at len | cons x1 m =>
  cases m with | nil => simp at len | cons x2 m =>
  cases m with | nil => simp at len | cons x3 m =>
  cases m with | nil => simp at len | cons x4 m =>
  cases m with | nil => simp at len | cons x5 m =>
  cases m with | nil => simp at len | cons x6 m =>
  cases m with | nil => simp at len | cons x7 m =>
  cases m with | nil => simp [imap_checked_record_typed] | cons => simp at len

private theorem store0_field0 (m : List Int) (len : m.length = 8) (v : Int) :
    imap_checked_field_typed (imap_checked_store_typed m 0 v) 0 = v := by
  cases m with | nil => simp at len | cons x0 m =>
  simp only [imap_checked_store_typed, imap_checked_field_typed, List.length_cons] at len ⊢
  simp [len]

-- ============================================================================
-- Universal Quantified Safety, Anti-Smuggling, Overflow & Rollback Theorems
-- ============================================================================

theorem arguments_iff (n o e f ml mlit mlits md mm : Int) :
    imap_checked_valid_p_typed n o e f ml mlit mlits md mm = true ↔
      0 ≤ o ∧ o ≤ e ∧ e ≤ n ∧ 0 ≤ f ∧ f ≤ 31 ∧ 0 ≤ ml ∧ 0 ≤ mlit ∧ 0 ≤ mlits ∧ 0 ≤ md ∧ 0 ≤ mm := by
  simp only [imap_checked_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  omega

theorem invalid_arguments_fail (b : List Int) (o e f ml mlit mlits md mm : Int)
    (h : imap_checked_valid_p_typed b.length o e f ml mlit mlits md mm = false) :
    imap_checked_imap_validate_typed b o e f ml mlit mlits md mm = [-1, 0, 0, 0, 0, 0, 0, 0] := by
  rw [imap_checked_imap_validate_typed, imap_checked_imap_validate_into_typed,
      dite_eq_right (by decide +kernel),
      dite_eq_left (by change (!imap_checked_valid_p_typed b.length o e f ml mlit mlits md mm) = true; rw [h]; decide)]
  rw [record_exact imap_checked_imap_meta_new_typed (by decide +kernel)]

theorem short_meta_rejected (b : List Int) (o e f ml mlit mlits md mm : Int) (m : List Int)
    (h1 : 1 ≤ m.length) (h2 : m.length < 8) :
    (imap_checked_imap_validate_into_typed b o e f ml mlit mlits md mm m)[0]?.getD 0 = -1 := by
  rw [imap_checked_imap_validate_into_typed,
      dite_eq_left (by simp only [aI64VecLenTyped, Int.ofNat_eq_natCast]; omega),
      dite_eq_right (by simp only [aI64VecLenTyped, Int.ofNat_eq_natCast]; omega)]
  cases m with
  | nil => simp at h1
  | cons x xs =>
    simp [imap_checked_store_typed, aI64VecLenTyped, aI64VecSetTyped]

theorem empty_slice_ok (b : List Int) (o f ml mlit mlits md mm : Int)
    (ho : 0 ≤ o) (hle : o ≤ b.length) (hf0 : 0 ≤ f) (hf1 : f ≤ 31)
    (hml : 0 ≤ ml) (hmlit : 0 ≤ mlit) (hmlits : 0 ≤ mlits) (hmd : 0 ≤ md) (hmm : 0 ≤ mm) :
    imap_checked_imap_validate_typed b o o f ml mlit mlits md mm = [0, 0, 0, 0, 0, 0, 0, 0] := by
  have hv : imap_checked_valid_p_typed b.length o o f ml mlit mlits md mm = true := by
    simp only [imap_checked_valid_p_typed, Bool.and_eq_true, decide_eq_true_eq]
    omega
  rw [imap_checked_imap_validate_typed, imap_checked_imap_validate_into_typed,
      dite_eq_right (by decide +kernel),
      dite_eq_right (by change ¬ (!imap_checked_valid_p_typed b.length o o f ml mlit mlits md mm) = true; rw [hv]; decide)]
  have hrec : imap_checked_record_typed imap_checked_imap_meta_new_typed 0 0 0 0 0 0 0 0 =
      [0, 0, 0, 0, 0, 0, 0, 0] := record_exact _ (by decide +kernel) ..
  rw [hrec, imap_checked_pipeline_typed, dite_eq_left (by omega)]

theorem crlf_sound (b : List Int) (p e : Int) :
    imap_checked_check_crlf_typed b p e = 0 ↔
      p + 2 ≤ e ∧ imap_checked_load_typed b p = 13 ∧ imap_checked_load_typed b (p + 1) = 10 := by
  unfold imap_checked_check_crlf_typed
  grind

theorem text_char_iff (c : Int) :
    imap_checked_imap_text_char_p_typed c = true ↔ 32 ≤ c ∧ c ≤ 126 := by
  simp [imap_checked_imap_text_char_p_typed, imap_checked_between_typed]

theorem tag_char_sound (c : Int) :
    imap_checked_imap_tag_char_p_typed c = true ↔
      33 ≤ c ∧ c ≤ 126 ∧ c ≠ 34 ∧ c ≠ 37 ∧ c ≠ 40 ∧ c ≠ 41 ∧ c ≠ 42 ∧ c ≠ 43 ∧ c ≠ 92 ∧ c ≠ 123 := by
  unfold imap_checked_imap_tag_char_p_typed imap_checked_between_typed
  grind

theorem astring_char_sound (c : Int) :
    imap_checked_astring_char_p_typed c = true ↔
      33 ≤ c ∧ c ≤ 126 ∧ c ≠ 34 ∧ c ≠ 37 ∧ c ≠ 40 ∧ c ≠ 41 ∧ c ≠ 42 ∧ c ≠ 92 ∧ c ≠ 123 := by
  unfold imap_checked_astring_char_p_typed imap_checked_between_typed
  grind

theorem expect_sp_sound (b : List Int) (p e err : Int) (herr : err < 0) :
    imap_checked_expect_sp_typed b p e err = 0 ↔ p < e ∧ imap_checked_load_typed b p = 32 := by
  unfold imap_checked_expect_sp_typed imap_checked_bad_char_typed imap_checked_check_crlf_typed
  grind

theorem post_delim_sound (b : List Int) (p e : Int) :
    imap_checked_post_delim_typed b p e = 0 ↔
      p < e ∧ (imap_checked_load_typed b p = 13 ∨ imap_checked_load_typed b p = 32 ∨ imap_checked_load_typed b p = 41) := by
  unfold imap_checked_post_delim_typed imap_checked_bad_char_typed
  grind

theorem prefix_rollback (m : List Int) (len : m.length = 8)
    (rc off msgs used kind lits lbytes peak mline : Int) (herr : rc < 0) :
    imap_checked_finish_typed m rc off msgs used kind lits lbytes peak mline =
      [rc, msgs, used, kind, lits, lbytes, peak, mline] := by
  unfold imap_checked_finish_typed
  rw [dite_eq_left herr, record_exact m len]

theorem prefix_commit (m : List Int) (len : m.length = 8)
    (rc off msgs used kind lits lbytes peak mline : Int) (hok : 0 ≤ rc) :
    imap_checked_finish_typed m rc off msgs used kind lits lbytes peak mline =
      [0, msgs + 1, rc - off, imap_checked_field_typed m 3, imap_checked_field_typed m 4,
       imap_checked_field_typed m 5, imap_checked_field_typed m 6, imap_checked_field_typed m 7] := by
  unfold imap_checked_finish_typed
  have hnlt : ¬ (rc < 0) := by omega
  rw [dite_eq_right hnlt]
  dsimp only
  rw [record_exact m len]

theorem nonsync_literal_policy (b : List Int) (pay e n seg f mlit mlits : Int) (bin : Bool)
    (m : List Int) (len : m.length = 8) (hn : 0 ≤ n) (hdis : imap_checked_enabled_p_typed f 2 = false) :
    imap_checked_field_typed
      (imap_checked_finish_literal_typed b pay e n true bin seg f mlit mlits m) 0 = -10 := by
  unfold imap_checked_finish_literal_typed
  dsimp only
  rw [dite_eq_right (by omega), dite_eq_left (by rw [hdis, dite_eq_left rfl]; split <;> rfl), store0_field0 m len]

theorem server_nonsync_literal_forbidden (b : List Int) (pay e n seg f mlit mlits : Int) (bin : Bool)
    (m : List Int) (len : m.length = 8) (hn : 0 ≤ n) (hsrv : imap_checked_enabled_p_typed f 1 = true) :
    imap_checked_field_typed
      (imap_checked_finish_literal_typed b pay e n true bin seg f mlit mlits m) 0 = -10 := by
  unfold imap_checked_finish_literal_typed
  dsimp only
  rw [dite_eq_right (by omega), dite_eq_left (by rw [hsrv]; rfl), store0_field0 m len]

theorem literal_minus_cap (b : List Int) (pay e n seg f mlit mlits : Int) (bin : Bool)
    (m : List Int) (len : m.length = 8) (hbig : 4096 < n)
    (hcli : imap_checked_enabled_p_typed f 1 = false)
    (hns : imap_checked_enabled_p_typed f 2 = true) (hlm : imap_checked_enabled_p_typed f 4 = true) :
    imap_checked_field_typed
      (imap_checked_finish_literal_typed b pay e n true bin seg f mlit mlits m) 0 = -10 := by
  unfold imap_checked_finish_literal_typed
  dsimp only
  rw [dite_eq_right (by omega),
      dite_eq_right (by rw [hcli, hns]; decide),
      dite_eq_left (by rw [hlm]; simp only [dite_eq_left, decide_eq_true_eq]; omega),
      store0_field0 m len]

theorem binary_literal_policy (b : List Int) (brace e lstart f ml mlit mlits : Int)
    (m : List Int) (len : m.length = 8) (hdis : imap_checked_enabled_p_typed f 8 = false) :
    imap_checked_field_typed
      (imap_checked_scan_literal_typed b brace e true lstart f ml mlit mlits m) 0 = -10 := by
  unfold imap_checked_scan_literal_typed
  rw [dite_eq_left (by rw [hdis]; decide), store0_field0 m len]

theorem parse_dec_bounds (b : List Int) (p acc left : Int) (h : left ≥ 0)
    (h0 : 0 ≤ acc) (h1 : acc ≤ 1152921504606846975) :
    let v := imap_checked_parse_dec_typed b p acc left h
    v = -4 ∨ (0 ≤ v ∧ v ≤ 1152921504606846975) := by
  fun_induction imap_checked_parse_dec_typed b p acc left h with
  | case1 => exact Or.inr ⟨h0, h1⟩
  | case2 => exact Or.inl rfl
  | case3 _ _ _ _ _ _ hbad ih =>
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, not_or, not_and] at hbad
    apply ih <;> omega

-- ============================================================================
-- Exact Boundary, Prefix-Completeness, Anti-Smuggling, Grammar & Encoder Theorems
-- ============================================================================

theorem flag_constants :
    imap_checked_imap_flag_server_typed = 1 ∧
    imap_checked_imap_flag_allow_nonsync_typed = 2 ∧
    imap_checked_imap_flag_literal_minus_typed = 4 ∧
    imap_checked_imap_flag_allow_binary_typed = 8 ∧
    imap_checked_imap_flag_strict_typed = 16 ∧
    imap_checked_enabled_p_typed 21 1 = true ∧
    imap_checked_enabled_p_typed 21 2 = false ∧
    imap_checked_enabled_p_typed 21 4 = true ∧
    imap_checked_enabled_p_typed 21 8 = false ∧
    imap_checked_enabled_p_typed 21 16 = true := by decide +kernel

theorem prefix_completeness :
    ["A1 NOOP\r\n", "A1 UNSELECT\r\n", "A1 LOGIN alice secret\r\n", "A1 FETCH 1:5,* (FLAGS)\r\n",
     "A1 FETCH $ FLAGS\r\n", "A1 UID EXPUNGE 1:5\r\n", "A1 SUBSCRIBE INBOX\r\n"].all
      (fun s => prefixOk (wire s) 16) = true ∧
    prefixOk (wire "A1 LOGIN " ++ br "5" ++ wire "\r\nalice secret\r\n") 16 = true ∧
    prefixOk (wire "A1 LOGIN " ++ br "5+" ++ wire "\r\nalice secret\r\n") 18 = true ∧
    prefixOk [65,49,32,83,69,76,69,67,84,32,34,66,111,195,174,116,101,34,13,10] 16 = true ∧
    ["* OK [PERMANENTFLAGS (a[b)] ok\r\n", "* 23 EXISTS\r\n", "* 1 EXPUNGE\r\n",
     "* ESEARCH\r\n", "* ENABLED\r\n", "+ Ready\r\n", "A1 OK done\r\n"].all
      (fun s => prefixOk (wire s) 17) = true ∧
    prefixOk (wire "* 1 FETCH (BODY[] " ++ br "5" ++ wire "\r\nhello)\r\n") 17 = true ∧
    ["A1 NOO", "A1 FETCH 1:", "A1 LOGIN user", "A1 UID FETC"].map (status · 16) = List.replicate 4 (-2) ∧
    ["* O", "* 23 EXIS", "* 1 FETC", "A1 O", "+"].map (status · 17) = List.replicate 5 (-2) := by decide +kernel

theorem max_line_hardening :
    bcapped (wire "A1 LOGIN " ++ [123] ++ wire "12345678901234567890") 16 16 64 4 4 4 = -6 ∧
    bcapped (wire "A1 LOGIN " ++ br "5") 16 11 64 4 4 4 = -6 ∧
    bcapped (wire "A1 LOGIN " ++ [123] ++ wire "5+") 18 11 64 4 4 4 = -6 ∧
    capped "A1 SELECT \"abcdefghij" 16 14 64 4 4 4 = -6 ∧
    capped "A1 SELECT \"a\\" 16 12 64 4 4 4 = -6 ∧
    capped "* OK [ABCDEFGHIJ" 17 12 64 4 4 4 = -6 ∧
    capped "* OK [A] bcdefgh" 17 12 64 4 4 4 = -6 ∧
    capped "* OK [ABCDEF]" 17 12 64 4 4 4 = -6 ∧
    capped "A1 SEARCH abcdefghij" 16 14 64 4 4 4 = -6 ∧
    capped "A1 FETCH 123456789" 16 12 64 4 4 4 = -6 := by decide +kernel

theorem crlf_and_ctl_edges :
    imap_checked_check_crlf_typed [13, 10] 0 2 = 0 ∧
    imap_checked_check_crlf_typed [13, 10] 0 1 = -2 ∧
    imap_checked_check_crlf_typed [] 0 0 = -2 ∧
    imap_checked_check_crlf_typed [10, 10] 0 2 = -3 ∧
    imap_checked_check_crlf_typed [13, 13] 0 2 = -3 ∧
    ["\n", "\r\n", "A1 NOOP\n", "A1 NOOP\r ", "A1\tNOOP\r\n", "A1 LOGIN a\nb c\r\n",
     "A1 LOGIN a\rb c\r\n", "A1 LOGIN \"a\nb\" c\r\n"].map (status · 16) = List.replicate 8 (-3) ∧
    ["\n", "\r\n", "* OK hi\n", "* OK hi\r!", "+ hi\n", "+\n", "A1 OK hi\n"].map (status · 17) = List.replicate 7 (-3) ∧
    ["A1 NOOP", "A1 NOOP\r", "* OK hi\r"].map
      (fun s => status s (if s.startsWith "*" then 17 else 16)) = List.replicate 3 (-2) ∧
    bstatus (wire "A1 LOGIN " ++ br "3" ++ wire "\r\nab") 16 = -2 ∧
    imap_checked_field_typed (imap_checked_imap_validate_typed [65,49,32,78,79,79,80,0,13,10] 0 10 16 64 64 4 4 4) 0 = -3 ∧
    imap_checked_field_typed (imap_checked_imap_validate_typed [65,49,32,76,79,71,73,78,32,127,32,98,13,10] 0 14 16 64 64 4 4 4) 0 = -3 ∧
    imap_checked_field_typed (imap_checked_imap_validate_typed [65,49,32,76,79,71,73,78,32,128,32,98,13,10] 0 14 16 64 64 4 4 4) 0 = -3 := by decide +kernel

theorem tag_matrix :
    (List.range 256).all (fun c =>
      let ci : Int := c
      imap_checked_imap_tag_char_p_typed ci ==
        (decide (33 ≤ ci ∧ ci ≤ 126) &&
         !(decide (ci = 34 || ci = 37 || ci = 40 || ci = 41 || ci = 42 || ci = 43 || ci = 92 || ci = 123)))) = true ∧
    [" NOOP\r\n", "* NOOP\r\n", "+ NOOP\r\n", "(A NOOP\r\n", ")A NOOP\r\n",
     "%A NOOP\r\n", "\"A NOOP\r\n", "\\A NOOP\r\n", "A+1 NOOP\r\n",
     "A*1 NOOP\r\n"].map (status · 16) = List.replicate 10 (-4) ∧
    bstatus (123 :: wire "A NOOP\r\n") 16 = -4 ∧
    ["A1 NOOP\r\n", "tag-0_1.2] NOOP\r\n"].map (status · 16) = [0, 0] := by decide +kernel

theorem literal_overflow_and_syntax :
    ["1152921504606846976", "1152921504606846980", "99999999999999999999"].map
      (fun s => imap_checked_parse_dec_typed (wire s) 0 0 (wire s).length) = List.replicate 3 (-4) ∧
    imap_checked_parse_dec_typed (wire "1152921504606846975") 0 0 19 = 1152921504606846975 ∧
    [wire "A1 LOGIN " ++ br "" ++ wire "\r\n", wire "A1 LOGIN " ++ br "+" ++ wire "\r\n",
     wire "A1 LOGIN " ++ br "+1" ++ wire "\r\na b\r\n", wire "A1 LOGIN " ++ br "-1" ++ wire "\r\n",
     wire "A1 LOGIN " ++ br " 1" ++ wire "\r\na b\r\n", wire "A1 LOGIN " ++ br "1 " ++ wire "\r\na b\r\n",
     wire "A1 LOGIN " ++ br "1a" ++ wire "\r\na b\r\n", wire "A1 LOGIN " ++ br "01" ++ wire "\r\na b\r\n",
     wire "A1 LOGIN " ++ br "00" ++ wire "\r\n b\r\n",
     wire "A1 LOGIN " ++ br "99999999999999999999" ++ wire "\r\n"].map (bstatus · 16) = List.replicate 10 (-4) ∧
    bstatus (wire "A1 LOGIN " ++ [123, 53, 13, 10]) 16 = -4 ∧
    bstatus (wire "A1 LOGIN " ++ br "01" ++ wire "\r\na b\r\n") 0 = 0 ∧
    bstatus (wire "A1 LOGIN " ++ br "0" ++ wire "\r\n " ++ br "0" ++ wire "\r\n\r\n") 16 = 0 ∧
    bstatus (wire "A1 LOGIN " ++ br "1" ++ wire "x\r\na b\r\n") 16 = -3 ∧
    [wire "A1 LOGIN " ++ br "3" ++ wire "\r\nabcDEF p\r\n", wire "A1 LOGIN foo" ++ br "3" ++ wire "\r\nabc p\r\n",
     wire "A1 LOGIN a~" ++ br "3" ++ wire "\r\nabc p\r\n"].map (bstatus · 16) = List.replicate 3 (-5) := by decide +kernel

theorem literal_policy_and_nul :
    bstatus (wire "A1 LOGIN " ++ br "5+" ++ wire "\r\nalice p\r\n") 16 = -10 ∧
    bstatus (wire "A1 LOGIN " ++ br "5+" ++ wire "\r\nalice p\r\n") 18 = 0 ∧
    [3, 19, 23, 31].map (fun fl => bstatus (wire "* 1 FETCH (BODY[] " ++ br "5+" ++ wire "\r\nhello)\r\n") fl) =
      List.replicate 4 (-10) ∧
    imap_checked_field_typed (imap_checked_finish_literal_typed [] 0 4095 4096 true false 20 22 65536 8 [0,0,0,0,0,0,0,0]) 0 = -2 ∧
    imap_checked_field_typed (imap_checked_finish_literal_typed [] 0 5000 4097 true false 20 22 65536 8 [0,0,0,0,0,0,0,0]) 0 = -10 ∧
    imap_checked_field_typed (imap_checked_imap_validate_typed
      [65,49,32,76,79,71,73,78,32,123,52,125,13,10,97,0,98,99,32,112,13,10] 0 22 16 64 64 4 4 4) 0 = -10 ∧
    imap_checked_field_typed (imap_checked_imap_validate_typed
      [65,49,32,76,79,71,73,78,32,123,52,125,13,10,97,0,98,99,32,112,13,10] 0 22 0 64 64 4 4 4) 0 = 0 ∧
    imap_checked_field_typed (imap_checked_imap_validate_typed
      [65,49,32,65,80,80,69,78,68,32,73,78,66,79,88,32,126,123,52,125,13,10,0,1,2,3,13,10] 0 28 16 64 64 4 4 4) 0 = -10 ∧
    imap_checked_field_typed (imap_checked_imap_validate_typed
      [65,49,32,65,80,80,69,78,68,32,73,78,66,79,88,32,126,123,52,125,13,10,0,1,2,3,13,10] 0 28 24 64 64 4 4 4) 0 = 0 ∧
    bparse (wire "A1 LOGIN " ++ br "5" ++ wire "\r\nalice " ++ br "6" ++ wire "\r\nsecret\r\n") 16 =
      [0, 1, 33, 11, 2, 11, 0, 12] := by decide +kernel

theorem quoted_string_edges :
    ["A1 LOGIN \"\" \"\"\r\n", "A1 LOGIN \"a\\\"b\\\\c\" \"ok\"\r\n"].map (status · 16) = [0, 0] ∧
    ["A1 LOGIN \"abc", "A1 LOGIN \"abc\\"].map (status · 16) = [-2, -2] ∧
    ["A1 LOGIN \"a\\nb\" x\r\n", "A1 LOGIN \"a\\ab\" x\r\n", "A1 LOGIN \"a\"b x\r\n",
     "A1 LOGIN a\"b\" x\r\n", "A1 SEARCH a\"b\"\r\n"].map (status · 16) = List.replicate 5 (-5) ∧
    [ [65,49,32,83,69,76,69,67,84,32,34,66,111,195,174,116,101,34,13,10],
      [65,49,32,83,69,76,69,67,84,32,34,229,143,151,228,191,161,34,13,10],
      [65,49,32,67,82,69,65,84,69,32,34,240,159,147,129,34,13,10] ].map (bstatus · 16) = [0, 0, 0] ∧
    [ [65,49,32,83,69,76,69,67,84,32,34,128,34,13,10],
      [65,49,32,83,69,76,69,67,84,32,34,192,175,34,13,10],
      [65,49,32,83,69,76,69,67,84,32,34,224,128,128,34,13,10],
      [65,49,32,83,69,76,69,67,84,32,34,237,160,128,34,13,10],
      [65,49,32,83,69,76,69,67,84,32,34,240,128,128,128,34,13,10],
      [65,49,32,83,69,76,69,67,84,32,34,244,144,128,128,34,13,10] ].map (bstatus · 16) =
      List.replicate 6 (-3) := by decide +kernel

theorem paren_depth_edges :
    parse "A1 SEARCH (((a)))\r\n" 16 = [0, 1, 19, 20, 0, 0, 3, 17] ∧
    capped "A1 SEARCH (((a)))\r\n" 16 64 64 4 2 4 = -9 ∧
    capped "A1 SEARCH (((a)))\r\n" 16 64 64 4 3 4 = 0 ∧
    ["A1 SEARCH (A\r\n", "A1 SEARCH A)\r\n", "A1 SEARCH )(\r\n", "A1 SEARCH ((A)\r\n", "A1 SEARCH (A))\r\n"].map (status · 16) =
      List.replicate 5 (-5) ∧
    bstatus (wire "A1 SEARCH " ++ [125, 13, 10]) 16 = 0 ∧
    bstatus (wire "A1 CREATE box" ++ [125] ++ wire "name\r\n") 16 = 0 := by decide +kernel

theorem seq_set_edges :
    ["1", "4294967295", "*", "$", "1:5", "1:*", "*:1", "1,2", "1:5,7", "1,3:7,*"].map
      (fun s => imap_checked_imap_seq_set_p_typed (wire s) 0 (wire s).length) = List.replicate 10 true ∧
    ["", "0", "01", "0:5", "1:0", "4294967296", "99999999999999999999", "1:2:3",
     ",1", "1,", "1,,2", "1:", ":1", "1a", "1;2", "1:2;3", "$$", "1:$", "$:1", "1,$"].map
      (fun s => imap_checked_imap_seq_set_p_typed (wire s) 0 (wire s).length) = List.replicate 20 false ∧
    imap_checked_imap_seq_set_p_typed (wire "x1:5y") 1 4 = true ∧
    imap_checked_imap_seq_set_p_typed (wire "1") (-1) 1 = false ∧
    imap_checked_imap_seq_set_p_typed (wire "1") 0 2 = false ∧
    ["A1 FETCH $ FLAGS\r\n", "A1 COPY $ Archive\r\n"].map (status · 16) = [0, 0] ∧
    ["A1 FETCH 0 FLAGS\r\n", "A1 STORE 1:0 +FLAGS (\\Seen)\r\n", "A1 COPY 4294967296 A\r\n",
     "A1 MOVE 1, Trash\r\n", "A1 FETCH 1:$ FLAGS\r\n", "A1 FETCH 1;2 FLAGS\r\n"].map (status · 16) =
      List.replicate 6 (-4) := by decide +kernel

theorem client_verb_dispatch :
    ["a1 CAPABILITY\r\n", "a2 noop\r\n", "a3 LoGoUt\r\n", "a4 STARTTLS\r\n", "a5 CHECK\r\n",
     "a6 CLOSE\r\n", "a7 EXPUNGE\r\n", "a8 IDLE\r\n", "a9 NAMESPACE\r\n",
     "b1 AUTHENTICATE PLAIN\r\n", "b2 LOGIN u p\r\n", "b3 SELECT INBOX\r\n", "b4 EXAMINE INBOX\r\n",
     "b5 CREATE Sent\r\n", "b6 DELETE Old\r\n", "b7 RENAME A B\r\n", "b8 LIST \"\" \"*\"\r\n",
     "b9 STATUS INBOX (MESSAGES)\r\n", "c1 APPEND INBOX x\r\n", "c2 SEARCH ALL\r\n",
     "c3 ENABLE IMAP4rev2\r\n", "c4 ID NIL\r\n", "d1 FETCH 1 FLAGS\r\n", "d2 STORE 1 +FLAGS (\\Seen)\r\n",
     "d3 COPY 1:2 A\r\n", "d4 MOVE 1:* B\r\n", "d5 UID SEARCH ALL\r\n",
     "e1 UNSELECT\r\n", "e2 SUBSCRIBE INBOX\r\n", "e3 UNSUBSCRIBE INBOX\r\n", "e4 LSUB \"\" \"*\"\r\n"].map
      (fun s => (imap_checked_field_typed (parse s 16) 0, imap_checked_field_typed (parse s 16) 3)) =
      (List.range 31).map (fun (i : Nat) => (0, ((i : Int) + 1))) ∧
    status "x1 XCUSTOM\r\n" 16 = -10 ∧
    parse "x1 XCUSTOM arg\r\n" 0 = [0, 1, 16, 99, 0, 0, 0, 14] := by decide +kernel

theorem client_arity_and_uid :
    ["a1 CAPABILITY x\r\n", "a2 NOOP x\r\n", "a3 LOGOUT x\r\n", "a4 STARTTLS x\r\n",
     "a5 CHECK x\r\n", "a6 CLOSE x\r\n", "a7 EXPUNGE x\r\n", "a8 IDLE x\r\n", "a9 NAMESPACE x\r\n",
     "a0 UNSELECT x\r\n",
     "b1 LOGIN\r\n", "b2 LOGIN \r\n", "b3 LOGIN user\r\n", "b4 LOGIN u p extra\r\n", "b5 LOGIN (u) p\r\n",
     "b6 SUBSCRIBE\r\n", "b7 UNSUBSCRIBE\r\n", "b8 LSUB\r\n",
     "f1 FETCH 1:5\r\n", "f2 FETCH 1 ()\r\n", "f3 FETCH 1 ( )\r\n", "f4 UID FETCH 1 ()\r\n",
     "d1 UID\r\n", "d2 UID NOOP\r\n", "d3 UID NOOP 1\r\n", "d4 UID EXPUNGE 1 extra\r\n", "d5 UID SEARCH\r\n"].map (status · 16) =
      List.replicate 27 (-5) ∧
    ["d1 UID COPY 1:5 A\r\n", "d2 UID MOVE 1:* B\r\n", "d3 UID FETCH 1,3:7,* (UID FLAGS)\r\n",
     "d4 UID STORE 1 +FLAGS (\\Seen)\r\n", "d5 UID SEARCH UNSEEN\r\n", "d6 UID EXPUNGE 1:10\r\n"].map (status · 16) =
      List.replicate 6 0 := by decide +kernel

theorem server_untagged_and_brackets :
    ["* OK [CAPABILITY IMAP4rev2 STARTTLS] ready\r\n", "* OK [PERMANENTFLAGS (a[b)] ok\r\n",
     "* OK [READ-WRITE]\r\n", "* NO [ALERT] low\r\n", "* BAD err\r\n", "* PREAUTH hi\r\n", "* BYE bye\r\n",
     "* CAPABILITY\r\n", "* CAPABILITY IMAP4rev2\r\n", "* FLAGS (\\Seen)\r\n",
     "* LIST () \"/\" \"INBOX\"\r\n", "* SEARCH\r\n", "* SEARCH 1 5\r\n",
     "* ESEARCH\r\n", "* ESEARCH (TAG \"A1\") UID ALL 1:5\r\n",
     "* STATUS INBOX (MESSAGES 1)\r\n", "* NAMESPACE NIL NIL NIL\r\n",
     "* LSUB () \"/\" \"INBOX\"\r\n", "* ENABLED\r\n", "* ENABLED IMAP4rev2\r\n", "* ID NIL\r\n"].map (status · 17) =
      List.replicate 21 0 ∧
    ["*OK\r\n", "* OK\r\n", "* OK [] bad\r\n", "* OK [UNCLOSED\r\n", "* OK [A[B]] x\r\n",
     "* OK [PERMANENTFLAGS (a] x\r\n", "* OK [CODE]glued\r\n",
     "* FLAGS\r\n", "* LIST\r\n", "* STATUS\r\n", "* NAMESPACE\r\n"].map (status · 17) =
      List.replicate 11 (-5) ∧
    capped "* OK [(((a)))] ok\r\n" 17 64 64 4 2 4 = -9 ∧
    status "* XFOO bar\r\n" 17 = -10 ∧
    status "* XFOO bar\r\n" 1 = 0 := by decide +kernel

theorem server_numeric_cont_tagged :
    ["* 0 EXISTS\r\n", "* 4294967295 RECENT\r\n", "* 1 EXPUNGE\r\n", "* 1 FETCH (FLAGS ())\r\n",
     "+ \r\n", "+ Ready\r\n",
     "A1 OK [PERMANENTFLAGS (a[b)] ok\r\n", "A1 OK [READ-WRITE] ok\r\n", "A2 NO fail\r\n", "A3 BAD err\r\n"].map (status · 17) =
      List.replicate 10 0 ∧
    ["* 0 EXPUNGE\r\n", "* 0 FETCH (FLAGS ())\r\n", "* 01 EXISTS\r\n",
     "* 4294967296 EXISTS\r\n", "* 99999999999999999999 EXISTS\r\n"].map (status · 17) =
      List.replicate 5 (-4) ∧
    ["* 1 EXISTS extra\r\n", "* 1 EXPUNGE extra\r\n", "* 1 FETCH bad\r\n", "* 1 BOGUS\r\n",
     "* 1 FETCH ()\r\n", "* 1 FETCH (FLAGS (\\Seen)) garbage\r\n", "* 1 FETCH (FLAGS (\\Seen)) (X)\r\n",
     "+\r\n", "+bad\r\n", "A1 OK\r\n", "A1 PREAUTH x\r\n", "A1 BYE x\r\n", "A1 BOGUS x\r\n"].map (status · 17) =
      List.replicate 13 (-5) ∧
    bparse (wire "* 1 FETCH (BODY[] " ++ br "5" ++ wire "\r\nhello)\r\n") 17 = [0, 1, 31, 1, 1, 5, 1, 21] ∧
    parse "+ Ready\r\n" 17 = [0, 1, 9, 2, 0, 0, 0, 7] ∧
    parse "A1 OK done\r\n" 17 = [0, 1, 12, 3, 0, 0, 0, 10] := by decide +kernel

theorem budgets_and_pipeline_rollback :
    capped "A1 NOOP\r\n" 16 7 64 4 4 4 = 0 ∧
    capped "A1 NOOP\r\n" 16 6 64 4 4 4 = -6 ∧
    capped "A1 NOOP\r\nA2 LOGOUT\r\n" 16 64 64 4 4 1 = -7 ∧
    bcapped (wire "A1 LOGIN " ++ br "5" ++ wire "\r\nalice p\r\n") 16 64 4 4 4 4 = -8 ∧
    bcapped (wire "A1 LOGIN " ++ br "1" ++ wire "\r\na " ++ br "1" ++ wire "\r\nb\r\n") 16 64 5 1 4 4 = -8 ∧
    bparse (wire "A1 LOGIN " ++ br "5" ++ wire "\r\nalice " ++ br "3" ++ wire "\r\npwd\r\nA2 FETCH 1:5 (FLAGS)\r\nA3 APPEND INBOX ((((" ++ br "4" ++ wire "\r\n1234\r\n") 16 =
      [-5, 2, 52, 23, 2, 8, 1, 20] ∧
    bparse (wire "* OK ready\r\n* 1 FETCH (BODY[] " ++ br "3" ++ wire "\r\nabc)\r\nA1 OK [UNCLOSED\r\n") 17 =
      [-5, 2, 41, 1, 1, 3, 1, 21] := by decide +kernel

theorem client_encoder_roundtrips :
    let t1 := wire "A1"
    let badt := wire "A*1"
    let noop := imap_checked_imap_encode_noop_typed t1
    let logout := imap_checked_imap_encode_logout_typed t1
    let login := imap_checked_imap_encode_login_typed t1 (wire "alice") (wire "secret")
    let sel := imap_checked_imap_encode_select_typed t1 (wire "INBOX")
    let selu := imap_checked_imap_encode_select_typed t1 [66,111,195,174,116,101]
    let f1 := imap_checked_imap_encode_fetch_typed t1 (wire "1:5") (wire "FLAGS") false
    let f2 := imap_checked_imap_encode_fetch_typed t1 (wire "1,3:7,*") (wire "(UID FLAGS)") true
    let f3 := imap_checked_imap_encode_fetch_typed t1 (wire "$") (wire "FLAGS") false
    imap_checked_imap_encode_literal_typed (wire "") false = br "0" ++ wire "\r\n" ∧
    imap_checked_imap_encode_literal_typed (wire "hi") true = br "2+" ++ wire "\r\nhi" ∧
    imap_checked_imap_encode_literal_typed [97, 0, 98] false = [] ∧
    imap_checked_imap_encode_literal_typed [97, 0, 98] true = [] ∧
    noop = wire "A1 NOOP\r\n" ∧
    logout = wire "A1 LOGOUT\r\n" ∧
    login = wire "A1 LOGIN \"alice\" \"secret\"\r\n" ∧
    sel = wire "A1 SELECT \"INBOX\"\r\n" ∧
    f1 = wire "A1 FETCH 1:5 FLAGS\r\n" ∧
    f2 = wire "A1 UID FETCH 1,3:7,* (UID FLAGS)\r\n" ∧
    f3 = wire "A1 FETCH $ FLAGS\r\n" ∧
    [noop, logout, login, sel, selu, f1, f2, f3].all (fun v =>
      imap_checked_field_typed (imap_checked_imap_validate_typed v 0 v.length 16 1024 1024 4 4 4) 0 == 0) = true ∧
    imap_checked_imap_encode_noop_typed badt = [] ∧
    imap_checked_imap_encode_logout_typed (wire "") = [] ∧
    imap_checked_imap_encode_login_typed badt (wire "a") (wire "b") = [] ∧
    imap_checked_imap_encode_login_typed t1 (wire "a\r\nb") (wire "x") = [] ∧
    imap_checked_imap_encode_login_typed t1 (wire "x") (wire "a\"b") = [] ∧
    imap_checked_imap_encode_login_typed t1 (wire "a\\b") (wire "x") = [] ∧
    imap_checked_imap_encode_select_typed badt (wire "INBOX") = [] ∧
    imap_checked_imap_encode_select_typed t1 (wire "") = [] ∧
    imap_checked_imap_encode_select_typed t1 (wire "a\\b") = [] ∧
    imap_checked_imap_encode_select_typed t1 [66,111,237,160,128] = [] ∧
    imap_checked_imap_encode_fetch_typed badt (wire "1") (wire "FLAGS") false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "0") (wire "FLAGS") false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "1") (wire "(FLAGS") false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "1") (wire "FLAGS)") false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "1") (wire "()") false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "1") (wire "( )") false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "1") (wire " FLAGS") false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "1") (wire "FLAGS ") false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "1") (wire "FLAGS\"") false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "1") (wire "FLAGS" ++ [123]) false = [] ∧
    imap_checked_imap_encode_fetch_typed t1 (wire "1") (wire "FLAGS" ++ [125]) false = [] := by decide +kernel

theorem server_encoder_roundtrips :
    let t1 := wire "A1"
    let badt := wire "A*1"
    let r0 := imap_checked_imap_encode_tagged_resp_typed t1 0 (wire "done")
    let r1 := imap_checked_imap_encode_tagged_resp_typed t1 1 (wire "nope")
    let r2 := imap_checked_imap_encode_tagged_resp_typed t1 2 (wire "")
    let u0 := imap_checked_imap_encode_untagged_status_typed 0 (wire "ready")
    let u3 := imap_checked_imap_encode_untagged_status_typed 3 (wire "user")
    let u4 := imap_checked_imap_encode_untagged_status_typed 4 (wire "bye")
    let c1 := imap_checked_imap_encode_continuation_typed (wire "Ready")
    r0 = wire "A1 OK done\r\n" ∧
    r1 = wire "A1 NO nope\r\n" ∧
    r2 = wire "A1 BAD \r\n" ∧
    u0 = wire "* OK ready\r\n" ∧
    u3 = wire "* PREAUTH user\r\n" ∧
    u4 = wire "* BYE bye\r\n" ∧
    c1 = wire "+ Ready\r\n" ∧
    [r0, r1, r2, u0, u3, u4, c1].all (fun v =>
      imap_checked_field_typed (imap_checked_imap_validate_typed v 0 v.length 17 1024 1024 4 4 4) 0 == 0) = true ∧
    imap_checked_imap_encode_tagged_resp_typed badt 0 (wire "ok") = [] ∧
    imap_checked_imap_encode_tagged_resp_typed t1 3 (wire "x") = [] ∧
    imap_checked_imap_encode_tagged_resp_typed t1 0 (wire "[BROKEN") = [] ∧
    imap_checked_imap_encode_tagged_resp_typed t1 0 (wire "a\r\nb") = [] ∧
    imap_checked_imap_encode_untagged_status_typed 5 (wire "x") = [] ∧
    imap_checked_imap_encode_untagged_status_typed 0 (wire "[BROKEN") = [] ∧
    imap_checked_imap_encode_continuation_typed (wire "") = [] ∧
    imap_checked_imap_encode_continuation_typed (wire "a\nb") = [] := by decide +kernel

#print axioms arguments_iff
#print axioms invalid_arguments_fail
#print axioms short_meta_rejected
#print axioms empty_slice_ok
#print axioms crlf_sound
#print axioms text_char_iff
#print axioms tag_char_sound
#print axioms astring_char_sound
#print axioms expect_sp_sound
#print axioms post_delim_sound
#print axioms prefix_rollback
#print axioms prefix_commit
#print axioms nonsync_literal_policy
#print axioms server_nonsync_literal_forbidden
#print axioms literal_minus_cap
#print axioms binary_literal_policy
#print axioms parse_dec_bounds
#print axioms flag_constants
#print axioms prefix_completeness
#print axioms max_line_hardening
#print axioms crlf_and_ctl_edges
#print axioms tag_matrix
#print axioms literal_overflow_and_syntax
#print axioms literal_policy_and_nul
#print axioms quoted_string_edges
#print axioms paren_depth_edges
#print axioms seq_set_edges
#print axioms client_verb_dispatch
#print axioms client_arity_and_uid
#print axioms server_untagged_and_brackets
#print axioms server_numeric_cont_tagged
#print axioms budgets_and_pipeline_rollback
#print axioms client_encoder_roundtrips
#print axioms server_encoder_roundtrips

end ImapCheckedProof
