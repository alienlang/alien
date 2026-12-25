-- @alien-proof: extracted
-- RESP2/RESP3. Standalone regression theorems first for isolated mutation checks.
import RespCheckedExtracted

namespace RespCheckedProof
open AlienPrelude RespCheckedExtracted

-- Wire literals are ASCII, so each character is one octet.
def wire (s : String) : List Int := s.toList.map fun c => c.toNat

-- The full record of a one-shot validation, under the budgets shared by the runtime fixtures.
def parse (s : String) (f : Int) : List Int :=
  resp_checked_resp_validate_typed (wire s) 0 (wire s).length f 4096 256 256 64

def status (s : String) (f : Int) : Int := resp_checked_field_typed (parse s f) 0

-- Status with explicit byte, frame, node and depth budgets, at a nonzero offset.
def capped (s : String) (mb mf mn md : Int) : Int :=
  resp_checked_field_typed (resp_checked_resp_validate_typed (wire ("##" ++ s)) 2 (2 + (wire s).length) 1 mb mf mn md) 0

-- Resume the walk of one frame as if `saved` sibling continuations were already live.
def resumed (s : String) (saved : Int) : Int :=
  resp_checked_field_typed (resp_checked_walk_typed (wire s) 0 (wire s).length 1 4096 256 64 0 1 saved true
    [0,0,0,0,0,0,0,0] (wire s).length) 0

theorem version_tags :
    [43,45,58,36,42].map (fun t => resp_checked_policy_typed t 0 0 true) = List.replicate 5 0 ∧
    [95,35,44,40,33,61,37,126,124,62].map (fun t => resp_checked_policy_typed t 1 0 true) = List.replicate 10 0 ∧
    resp_checked_policy_typed 62 0 0 true = -3 ∧ resp_checked_policy_typed 80 1 0 true = -3 := by decide +kernel

theorem policy_matrix :
    resp_checked_policy_typed 42 19 0 true = 0 ∧ resp_checked_policy_typed 36 19 1 false = 0 ∧
    resp_checked_policy_typed 36 2 0 true = -10 ∧ resp_checked_policy_typed 43 2 1 false = -10 ∧
    resp_checked_policy_typed 62 5 1 true = -10 ∧ resp_checked_policy_typed 45 8 0 true = -10 ∧
    resp_checked_policy_typed 33 9 0 true = -10 ∧ resp_checked_policy_typed 95 1 0 true = 0 ∧
    resp_checked_policy_typed 62 1 1 true = 0 ∧ resp_checked_policy_typed 62 1 1 false = -5 ∧
    resp_checked_policy_typed 62 5 1 false = -10 ∧ resp_checked_policy_typed 62 0 1 false = -3 ∧
    resp_checked_policy_typed 95 5 1 false = 0 ∧ resp_checked_policy_typed 95 9 0 true = 0 ∧
    (List.range 32).map (fun (f : Nat) => resp_checked_policy_typed 62 f 1 false) =
      (List.replicate 4 [-3,-5,-3,-10,-3,-10,-3,-10]).flatten := by decide +kernel

theorem utf8_edges :
    resp_checked_width_typed 9 0 0 0 = 1 ∧ resp_checked_width_typed 32 0 0 0 = 1 ∧
    resp_checked_width_typed 126 0 0 0 = 1 ∧ resp_checked_width_typed 194 128 0 0 = 2 ∧
    resp_checked_width_typed 223 191 0 0 = 2 ∧ resp_checked_width_typed 224 160 128 0 = 3 ∧
    resp_checked_width_typed 237 159 191 0 = 3 ∧ resp_checked_width_typed 239 191 191 0 = 3 ∧
    resp_checked_width_typed 240 144 128 128 = 4 ∧ resp_checked_width_typed 244 143 191 191 = 4 ∧
    resp_checked_width_typed 240 143 191 191 = 0 ∧ resp_checked_width_typed 244 144 128 128 = 0 ∧
    resp_checked_width_typed 224 159 191 0 = 0 ∧ resp_checked_width_typed 237 160 128 0 = 0 ∧
    resp_checked_width_typed 225 128 128 0 = 3 ∧ resp_checked_width_typed 225 191 191 0 = 3 ∧
    resp_checked_width_typed 225 127 128 0 = 0 ∧ resp_checked_width_typed 225 192 128 0 = 0 ∧
    resp_checked_width_typed 225 128 127 0 = 0 ∧ resp_checked_width_typed 225 128 192 0 = 0 ∧
    resp_checked_width_typed 241 128 128 128 = 4 ∧ resp_checked_width_typed 241 191 191 191 = 4 ∧
    resp_checked_width_typed 241 127 128 128 = 0 ∧ resp_checked_width_typed 241 192 128 128 = 0 ∧
    resp_checked_width_typed 244 128 127 128 = 0 ∧ resp_checked_width_typed 244 128 192 128 = 0 ∧
    resp_checked_width_typed 241 128 128 127 = 0 ∧ resp_checked_width_typed 241 128 128 192 = 0 ∧
    resp_checked_width_typed 193 128 128 0 = 0 ∧ resp_checked_width_typed 192 128 128 128 = 0 := by decide +kernel

theorem crlf_edges :
    resp_checked_delimiter_typed [13,10] 0 2 = 0 ∧ resp_checked_delimiter_typed [13,10] 0 1 = -2 ∧
    resp_checked_delimiter_typed [] 0 0 = -2 ∧ resp_checked_delimiter_typed [10,10] 0 2 = -5 ∧
    resp_checked_delimiter_typed [13,13] 0 2 = -5 := by decide +kernel

theorem scalar_tokens :
    resp_checked_scalar_typed [] 0 0 95 1 = 0 ∧ resp_checked_scalar_typed [65] 0 1 95 1 = -5 ∧
    resp_checked_scalar_typed [116] 0 1 35 1 = 0 ∧ resp_checked_scalar_typed [102] 0 1 35 1 = 0 ∧
    resp_checked_scalar_typed [116,116] 0 2 35 1 = -5 ∧ resp_checked_scalar_typed [84] 0 1 35 1 = -5 ∧
    resp_checked_scalar_typed [] 0 0 40 1 = -4 ∧ resp_checked_scalar_typed [] 0 0 58 0 = -4 ∧
    resp_checked_scalar_typed [] 0 0 44 1 = -4 ∧ resp_checked_scalar_typed [0] 0 1 43 17 = -11 := by decide +kernel

theorem double_tokens :
    resp_checked_double_p_typed [105,110,102] 0 3 = true ∧
    resp_checked_double_p_typed [45,105,110,102] 0 4 = true ∧
    resp_checked_double_p_typed [43,105,110,102] 0 4 = false ∧
    resp_checked_double_p_typed [110,97,110] 0 3 = true ∧
    resp_checked_double_p_typed [45,110,97,110] 0 4 = false ∧
    resp_checked_double_p_typed [49,46,50,69,45,50] 0 6 = true ∧
    resp_checked_double_p_typed [49,101,43,50] 0 4 = true := by decide +kernel

theorem length_tokens :
    resp_checked_length_code_typed [45,49] 0 2 36 = -1 ∧ resp_checked_length_code_typed [45,49] 0 2 42 = -1 ∧
    resp_checked_length_code_typed [45,49] 0 2 33 = -4 ∧ resp_checked_length_code_typed [] 0 0 36 = -4 ∧
    resp_checked_length_code_typed [49] 0 1 36 = 1 ∧ resp_checked_length_code_typed [45,50] 0 2 36 = -4 := by decide +kernel

theorem blob_edges :
    resp_checked_blob_typed [] 0 0 36 2 0 1 = -6 ∧ resp_checked_blob_typed [] 0 0 36 2 0 3 = -2 ∧
    resp_checked_blob_typed [116,120,116,58,13,10] 0 6 61 4 1 8 = 0 ∧
    resp_checked_blob_typed [116,120,116,46,13,10] 0 6 61 4 1 8 = -5 ∧
    resp_checked_blob_typed [116,9,116,58,13,10] 0 6 61 4 1 8 = -5 ∧
    resp_checked_blob_typed [0,13,10] 0 3 33 1 17 8 = -11 ∧
    resp_checked_blob_typed [0,13,10] 0 3 36 1 17 8 = 0 := by decide +kernel

theorem pair_edges :
    resp_checked_children_typed 37 1 2 = 2 ∧ resp_checked_children_typed 37 1 1 = -8 ∧
    resp_checked_children_typed 124 1 3 = 3 ∧ resp_checked_children_typed 124 0 1 = 1 ∧
    resp_checked_children_typed 124 128 255 = -8 ∧ resp_checked_children_typed 42 256 255 = -8 := by decide +kernel

theorem argument_edges :
    resp_checked_valid_p_typed 0 0 0 31 0 0 0 0 = true ∧
    resp_checked_valid_p_typed 4 0 4 31 0 0 0 0 = true ∧
    resp_checked_valid_p_typed 4 (-1) 4 0 4 1 1 1 = false ∧ resp_checked_valid_p_typed 4 1 0 0 4 1 1 1 = false ∧
    resp_checked_valid_p_typed 4 0 5 0 4 1 1 1 = false ∧ resp_checked_valid_p_typed 4 0 4 (-1) 4 1 1 1 = false ∧
    resp_checked_valid_p_typed 4 0 4 32 4 1 1 1 = false ∧ resp_checked_valid_p_typed 4 0 4 0 (-1) 1 1 1 = false ∧
    resp_checked_valid_p_typed 4 0 4 0 4 (-1) 1 1 = false ∧ resp_checked_valid_p_typed 4 0 4 0 4 1 (-1) 1 = false ∧
    resp_checked_valid_p_typed 4 0 4 0 4 1 1 (-1) = false := by decide +kernel

theorem rollback_edges :
    resp_checked_finish_typed [99,0,0,0,9,9,9,9] (-4) false 1 42 2 16 124 3 1 1 1 = [-4,2,16,124,3,1,1,1] ∧
    resp_checked_finish_typed [99,0,0,0,9,9,9,9] (-2) true 1 42 2 16 124 3 1 1 1 = [-6,2,16,124,3,1,1,1] := by decide +kernel

theorem wire_goldens :
    resp_checked_resp_encode_simple_string_typed [255] = [43,255,13,10] ∧
    resp_checked_resp_encode_error_typed [65] = [45,65,13,10] ∧
    resp_checked_resp_encode_int_typed (-1) = [58,45,49,13,10] ∧
    resp_checked_resp_encode_array_header_typed 2 = [42,50,13,10] ∧
    resp_checked_resp_encode_bulk_typed [0] = [36,49,13,10,0,13,10] ∧
    resp_checked_resp_encode_null_bulk_typed = [36,45,49,13,10] ∧
    resp_checked_resp_encode_resp3_null_typed = [95,13,10] ∧
    resp_checked_resp_encode_resp3_bool_typed true = [35,116,13,10] ∧
    resp_checked_resp_encode_resp3_bool_typed false = [35,102,13,10] ∧
    resp_checked_resp_encode_resp3_verbatim_typed [116,120,116] [] = [61,52,13,10,116,120,116,58,13,10] ∧
    resp_checked_resp_encode_resp3_verbatim_typed [116,120,116,116] [] = [] := by decide +kernel

-- A push is legal at the top level or as the final value of a chain of top-level attributes.
theorem push_context :
    ["*1\r\n>1\r\n+x\r\n", "*1\r\n>2\r\n+message\r\n+x\r\n", "%1\r\n+k\r\n>1\r\n+x\r\n", "%1\r\n>0\r\n+v\r\n",
     "~1\r\n>1\r\n+x\r\n", ">1\r\n>1\r\n+x\r\n", "*2\r\n>0\r\n_\r\n", "*2\r\n*1\r\n_\r\n>0\r\n",
     "|1\r\n+k\r\n>1\r\n+x\r\n_\r\n", "|1\r\n>0\r\n+v\r\n_\r\n", "*1\r\n|0\r\n>0\r\n",
     "|1\r\n|0\r\n>0\r\n+v\r\n_\r\n", "|0\r\n*1\r\n>0\r\n"].map (status · 1) = List.replicate 13 (-5) ∧
    [">0\r\n", "|0\r\n>1\r\n+x\r\n", "|0\r\n|0\r\n>1\r\n+x\r\n", "|1\r\n+k\r\n+v\r\n>1\r\n+x\r\n",
     "|1\r\n*1\r\n_\r\n+v\r\n>1\r\n+x\r\n", "_\r\n>0\r\n"].map (status · 1) = List.replicate 6 0 ∧
    status "*1\r\n>0\r\n" 0 = -3 ∧ status "|0\r\n>0\r\n" 5 = -10 ∧
    parse "+OK\r\n%1\r\n+k\r\n>1\r\n+x\r\n" 1 = [-5,1,5,43,1,0,0,0] := by decide +kernel

-- The 513th live continuation is refused, whether it is reached by descent, by a sibling or after a return.
theorem saved_edges :
    resumed "*2\r\n*1\r\n_\r\n_\r\n" 511 = 14 ∧ resumed "*2\r\n*1\r\n_\r\n_\r\n" 512 = -9 ∧
    resumed "*2\r\n*2\r\n*1\r\n_\r\n_\r\n_\r\n" 510 = 21 ∧ resumed "*2\r\n*2\r\n*1\r\n_\r\n_\r\n_\r\n" 511 = -9 ∧
    resumed "*2\r\n_\r\n*2\r\n*1\r\n_\r\n_\r\n" 511 = 21 ∧ resumed "*2\r\n_\r\n*2\r\n*1\r\n_\r\n_\r\n" 512 = -9 ∧
    resumed "*3\r\n*1\r\n_\r\n*2\r\n*1\r\n_\r\n_\r\n_\r\n" 510 = 28 ∧
    resumed "*3\r\n*1\r\n_\r\n*2\r\n*1\r\n_\r\n_\r\n_\r\n" 511 = -9 ∧
    resumed "*1\r\n*1\r\n*1\r\n_\r\n" 512 = 15 := by decide +kernel

theorem number_edges :
    [":\t8\r\n", ":,8\r\n", "(1:\r\n", "(/1\r\n", ",ixf\r\n", ",hnf\r\n", ",ine\r\n", ",xan\r\n", ",nxn\r\n", ",nam\r\n",
     ",1x5\r\n", ",1D2\r\n", ",1.\r\n", ",1e\r\n", ",1e5x\r\n", "$:\r\n0123456789\r\n", "$/\r\n", "$-19\r\n", "$-0\r\n", "*-1x\r\n", "*-0\r\n",
     ":9223372036854775808\r\n", ":+9223372036854775808\r\n", ":-9223372036854775809\r\n", ":9223372036854775810\r\n",
     ":-\r\n", ":1/\r\n", ":1:\r\n", ",infx\r\n"].map (status · 1) = List.replicate 29 (-4) ∧
    ["(0123456789\r\n", "(-1\r\n", "(+1\r\n", ",1.5\r\n", ",1E2\r\n", ",1e+2\r\n", "$09\r\n123456789\r\n", "$11\r\nhello world\r\n", "$-1\r\n",
     ":-9223372036854775808\r\n", ":9223372036854775807\r\n", ":9223372036854775799\r\n", ":+0\r\n"].map (status · 1) = List.replicate 13 0 := by decide +kernel

-- One more digit on a larger accumulator would leave the 61-bit fixnum range at run time.
theorem overflow_guard :
    ["1152921504606846976", "1152921504606846980", "2305843009213693953", "99999999999999999999"].map
      (fun s => resp_checked_unsigned_typed (wire s) 0 0 (wire s).length) = List.replicate 4 (-4) ∧
    ["1152921504606846975", "1152921504606846970", "1152921504606846966"].map
      (fun s => resp_checked_unsigned_typed (wire s) 0 0 (wire s).length) =
      [1152921504606846975, 1152921504606846970, 1152921504606846966] := by decide +kernel

theorem text_edges :
    ["#F\r\n", "#z\r\n", "=4\r\n\txt:\r\n", "=4\r\nt\tt:\r\n", "=4\r\ntx\t:\r\n", "=3\r\nt", "=4\r\ntxt."].map (status · 1) =
      List.replicate 7 (-5) ∧
    ["=4\r\ntxt:\r\n", "=6\r\ntxt:a\t\r\n", "+\t\r\n", "$1\r\n\n\r\n"].map (status · 17) = List.replicate 4 0 ∧
    ["=5\r\ntxt:\n\r\n", "!1\r\n\n\r\n", "+a\u0001\r\n"].map (status · 17) = List.replicate 3 (-11) ∧
    ["=5\r\ntxt:\n\r\n", "!1\r\n\n\r\n", "+a\u0001\r\n"].map (status · 1) = List.replicate 3 0 ∧
    status "+\u0001\r\n" 16 = -11 ∧ status "-\u0001\r\n" 16 = -11 ∧ status "-\u0001\r\n" 17 = -11 ∧
    ["=4\r\ntx", "=4\r\ntxt:", "$2\r\na"].map (status · 1) = List.replicate 3 (-2) ∧
    resp_checked_text_p_typed [225,128,192] 0 3 3 = false ∧ resp_checked_text_p_typed [244,128,192,128] 0 4 4 = false ∧
    resp_checked_text_p_typed [241,128,128,192] 0 4 4 = false ∧ resp_checked_text_p_typed [194,128] 0 1 1 = false ∧ resp_checked_text_p_typed [65,194,128,224,160,128,240,144,128,128] 0 10 10 = true ∧
    [[31,32,32],[32,31,32],[32,32,31],[127,126,126],[126,127,126],[126,126,127]].map (resp_checked_format_p_typed · 0) =
      List.replicate 6 false ∧
    [[32,126,32],[126,32,126]].map (resp_checked_format_p_typed · 0) = [true,true] := by decide +kernel

theorem counter_edges :
    parse "*1\r\n*0\r\n*0\r\n" 1 = [0,2,12,42,3,2,0,0] ∧
    parse "*2\r\n*1\r\n_\r\n*0\r\n*1\r\n_\r\n" 1 = [0,2,22,42,6,2,0,0] ∧
    parse "$1\r\na\r\n$1\r\nb\r\n" 0 = [0,2,14,36,2,0,2,0] ∧ parse "|0\r\n|0\r\n_\r\n" 1 = [0,1,11,124,3,2,0,2] ∧
    parse "~0\r\n" 1 = [0,1,4,126,1,1,0,0] ∧ parse "*1\r\n$-1\r\n" 0 = [0,1,9,42,2,1,0,0] ∧
    parse "*1\r\n$-1\r\n" 1 = [0,1,9,42,2,1,0,0] ∧ parse "*1\r\n*1\r\n$-1\r\n" 1 = [0,1,13,42,3,2,0,0] ∧
    parse "$-1\r\n*2\r\n*0\r\n=5\r\ntxt:d\r\n!2\r\nef\r\n" 1 = [0,3,32,33,5,2,7,0] ∧
    parse "|1\r\n+k\r\n*1\r\n*0\r\n$7\r\nabcdefg\r\n*1\r\n#q\r\n" 1 = [-5,1,29,124,5,3,7,1] := by decide +kernel

theorem budget_edges :
    capped "~0\r\n_\r\n" 7 2 1 9 = -8 ∧ capped "~0\r\n_\r\n" 7 2 2 9 = 0 ∧ capped "~0\r\n_\r\n" 7 1 2 9 = -7 ∧
    capped "~0\r\n_\r\n" 6 2 2 9 = -6 ∧ capped "~0\r\n_\r\n" 4 2 2 9 = -6 ∧ capped "_\r\n?\r\n+x\r\n" 6 9 9 9 = -3 ∧
    capped "*2\r\n_\r\n_\r\n" 99 9 3 9 = 0 ∧ capped "*2\r\n" 99 9 2 9 = -8 ∧ capped "*2\r\n" 99 9 3 9 = -2 ∧
    capped "+a\r\n*1\r\n" 99 9 2 9 = -8 ∧ capped "|1\r\n" 99 9 3 9 = -8 ∧ capped "%1\r\n" 99 9 3 9 = -2 ∧
    capped "*1\r\n*0\r\n" 99 9 9 1 = -9 ∧ capped "*1\r\n*0\r\n" 99 9 9 2 = 0 ∧ capped "*1\r\n_\r\n" 99 9 9 1 = 0 ∧
    capped "$5\r\n" 4 9 9 9 = -6 ∧ capped "$4\r\n" 4 9 9 9 = -2 ∧ capped "_\r\n$8\r\n" 7 9 9 9 = -6 ∧
    capped "*1\r\n$9\r\n" 8 9 9 9 = -6 ∧ capped "*2\r\n_\r\n!13\r\n" 12 9 9 9 = -6 ∧
    capped "*2\r\n*1\r\n$14\r\n" 13 9 9 9 = -6 ∧ capped "*2\r\n*1\r\n_\r\n$17\r\n" 16 9 9 9 = -6 ∧
    status "*0\r\n" 2 = -10 ∧ status "*-1\r\n" 2 = -10 ∧ status "*1\r\n$-1\r\n" 2 = -10 ∧
    [2,3,6,7,10,11,14,15,18,19,22,23,26,27,30,31].map (status "*1\r\n$-1\r\n") = List.replicate 16 (-10) ∧
    status "*1\r\n$0\r\n\r\n" 2 = 0 ∧ status "~-1\r\n" 1 = -4 := by decide +kernel

theorem join_edges :
    resp_checked_join_typed [1,2] [3] = [1,2,3] ∧ resp_checked_join_typed [1] [2,3] = [1,2,3] ∧
    resp_checked_join_typed [] [1] = [] ∧ resp_checked_join_typed [1] [] = [] := by decide +kernel


set_option linter.unusedSimpArgs false

-- The wire image of an arbitrary typed byte vector is its list of octets.
def bytes (a : List Int) := a.map aU8Wrap

def splice (a b : List Int) :=
  if a.length > 0 ∧ b.length > 0 ∧ a.length + b.length ≤ 268435456 then bytes a ++ bytes b else []

private theorem load_head (a b : List Int) (x : Int) :
    resp_checked_load_typed (a ++ x :: b) a.length = aU8Wrap x := by
  simp [show ¬ (a.length : Int) < 0 by omega, show (a.length : Int) < a.length + ((b.length : Int) + 1) by omega,
    List.getElem?_append_right (Nat.le_refl a.length)]

private theorem write_head (a b : List Int) (x : Int) :
    resp_checked_write_byte_typed (a ++ 0 :: b) a.length (aU8Wrap x) = a ++ aU8Wrap x :: b := by
  have h : 0 ≤ x % 256 := by omega
  have k : x % 256 ≤ 255 := by omega
  simp [h, k, show ¬ (a.length : Int) < 0 by omega, show (a.length : Int) < a.length + ((b.length : Int) + 1) by omega,
    List.set_append]

private theorem copy_image (xs pre dst rest : List Int) :
    resp_checked_copy_typed (pre ++ xs) (dst ++ (List.replicate xs.length 0 ++ rest))
      dst.length pre.length xs.length = dst ++ (bytes xs ++ rest) := by
  induction xs generalizing pre dst with
  | nil => rw [resp_checked_copy_typed]; simp [bytes]
  | cons x xs ih =>
    rw [resp_checked_copy_typed, dite_eq_right (by simp)]
    simp only [load_head, List.length_cons, List.replicate_succ, List.cons_append, write_head, Int.natCast_add, Int.natCast_one, Int.add_sub_cancel]
    simpa only [bytes, List.map_cons, List.cons_append, List.append_assoc, List.nil_append,
      List.length_append, List.length_singleton, Int.natCast_add, Int.natCast_one, Int.add_sub_cancel]
      using ih (pre ++ [x]) (dst ++ [aU8Wrap x])

-- This is an equality of entire vectors, not a length or endpoint canary.
theorem join_image (a b : List Int) : resp_checked_join_typed a b = splice a b := by
  unfold resp_checked_join_typed splice
  dsimp only
  split <;> rename_i h <;> simp only [Bool.and_eq_true, decide_eq_true_eq] at h <;>
    simp only [aU8VecLenTyped, Int.ofNat_eq_natCast] at *
  · rw [ite_eq_left (by omega)]
    have m : aU8VecMakeTyped (a.length + (b.length : Int)) 0 =
        List.replicate a.length 0 ++ List.replicate b.length 0 := by
      rw [← Int.natCast_add, aU8VecMakeTyped, ite_eq_right (by omega), Int.toNat_natCast]; simp [aU8Wrap]
    rw [m]
    have ha := copy_image a [] [] (List.replicate b.length 0)
    have hb := copy_image b [] (bytes a) []
    simp only [List.length_nil, Int.natCast_zero, List.nil_append, List.append_nil] at ha hb
    rw [ha]; simpa only [bytes, List.length_map] using hb
  · rw [ite_eq_right (by omega)]; rfl

private theorem digit_image (n : Int) (h : 0 ≤ n) (k : n < 10) :
    resp_checked_digit_typed n = [48 + n] := by
  have e : n = 0 ∨ n = 1 ∨ n = 2 ∨ n = 3 ∨ n = 4 ∨ n = 5 ∨ n = 6 ∨ n = 7 ∨ n = 8 ∨ n = 9 := by omega
  rcases e with rfl|rfl|rfl|rfl|rfl|rfl|rfl|rfl|rfl|rfl <;> decide +kernel

-- Independent unsigned decimal notation, without an implementation fuel limit.
def digits (n : Int) : List Int :=
  if n < 10 then [48 + n] else digits (n / 10) ++ [48 + n % 10]
termination_by n.toNat
decreasing_by omega

-- The emitted digits are that notation, are octets, fit the fuel and read back as the original number.
theorem integer_value (n : Int) (h : 0 ≤ n) (f : Nat) (hf : f ≤ 18) (bound : n < 10^(f+1)) :
    resp_checked_decimal_typed n f = digits n ∧ bytes (digits n) = digits n ∧
    0 < (digits n).length ∧ (digits n).length ≤ f+1 ∧
    (digits n).foldl (fun v c => v*10 + (c-48)) 0 = n := by
  by_cases small : n < 10
  · rw [resp_checked_decimal_typed, digits, ite_eq_left small]
    have d := digit_image n h small
    have eq : (48+n) % 256 = 48+n := Int.emod_eq_of_lt (by omega) (by omega)
    split <;> rw [d] <;> simp [bytes, eq] <;> omega
  · cases f with
    | zero => simp at bound; omega
    | succ f =>
      have bf : n / 10 < 10^(f+1) := by rw [Int.pow_succ] at bound; omega
      obtain ⟨recEq, norm, pos, len, val⟩ := integer_value (n/10) (by omega) f (by omega) bf
      rw [resp_checked_decimal_typed, dite_eq_right (by omega), dite_eq_right small,
          Int.fdiv_eq_ediv_of_nonneg _ (by decide), Int.fmod_eq_emod_of_nonneg _ (by decide)]
      simp only [show ((f+1 : Nat) : Int) - 1 = f by omega, recEq, digit_image (n%10) (by omega) (by omega), join_image]
      have normD : bytes [48+n%10] = [48+n%10] := by
        simp only [bytes, List.map_cons, List.map_nil, aU8Wrap, Int.emod_eq_of_lt (show 0 ≤ 48+n%10 by omega) (show 48+n%10 < 256 by omega)]
      unfold splice
      rw [ite_eq_left (by simp only [List.length_singleton]; omega), norm, normD]
      rw [digits.eq_1 n, ite_eq_right small]
      have app (a b : List Int) : bytes (a ++ b) = bytes a ++ bytes b := List.map_append
      rw [app, norm, normD, List.foldl_append, val]
      simp only [List.length_append, List.length_singleton, List.foldl_cons, List.foldl_nil]
      exact ⟨trivial, trivial, by omega, by omega, by omega⟩

def signedDigits (n : Int) := if n < 0 then 45 :: digits (-n) else digits n

def lineEnd (b : List Int) := if b = [] then [13,10] else splice b [13,10]

def frame (t : Int) (b : List Int) := splice [t] (lineEnd b)

def bulk (b : List Int) := splice (frame 36 (digits b.length)) (lineEnd b)

private theorem crlf_image : resp_checked_crlf_typed = [13,10] := by decide +kernel

private theorem octet_image (t : Int) (h : 0 ≤ t) (k : t ≤ 255) : resp_checked_octet_typed t = [t] := by
  simp [h, k, Int.emod_eq_of_lt h (show t < 256 by omega)]

private theorem terminated_image (b : List Int) : resp_checked_terminated_typed b = lineEnd b := by
  cases b <;> simp only [resp_checked_terminated_typed, aU8VecLenTyped, crlf_image, lineEnd, join_image] <;> simp <;> omega

private theorem frame_image (t : Int) (b : List Int) (h : 0 ≤ t) (k : t ≤ 255) :
    resp_checked_wrap_typed t b = frame t b := by
  rw [resp_checked_wrap_typed, octet_image _ h k, terminated_image, join_image]; rfl

private theorem header_image (t n : Int) (h : 0 ≤ t) (k : t ≤ 255)
    (lo : -9223372036854775808 ≤ n) (hi : n ≤ 9223372036854775807) :
    resp_checked_header_typed t n = frame t (signedDigits n) := by
  rw [resp_checked_header_typed, frame_image _ _ h k]
  unfold signedDigits
  by_cases neg : n < 0
  · obtain ⟨dec, norm, pos, len, _⟩ := integer_value (-n) (by omega) 18 (by decide) (by omega)
    rw [dite_eq_left neg, ite_eq_left neg, Int.zero_sub, octet_image _ (by decide) (by decide), join_image]
    change resp_checked_decimal_typed (-n) 18 = _ at dec
    rw [dec, splice, ite_eq_left (by simp only [List.length_singleton]; omega), norm]
    rfl
  · have dec := (integer_value n (by omega) 18 (by decide) (by omega)).1
    rw [dite_eq_right neg, ite_eq_right neg]; exact congrArg (frame t) dec

theorem integer_image (n : Int) : resp_checked_resp_encode_int_typed n =
    if -9223372036854775808 ≤ n ∧ n ≤ 9223372036854775807 then frame 58 (signedDigits n) else [] := by
  unfold resp_checked_resp_encode_int_typed
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  split <;> rename_i h
  · rw [ite_eq_right (by omega)]; rfl
  · rw [ite_eq_left (by omega), header_image _ _ (by decide) (by decide) (by omega) (by omega)]

theorem array_image (n : Int) (h : n ≤ 1152921504606846975) :
    resp_checked_resp_encode_array_header_typed n = if n < -1 then [] else frame 42 (signedDigits n) := by
  unfold resp_checked_resp_encode_array_header_typed
  split <;> rename_i e
  · rfl
  · rw [header_image _ _ (by decide) (by decide) (by omega) (by omega)]

theorem simple_images (b : List Int) :
    resp_checked_resp_encode_simple_string_typed b =
      (if resp_checked_line_typed b 0 b.length = b.length then frame 43 b else []) ∧
    resp_checked_resp_encode_error_typed b =
      (if resp_checked_line_typed b 0 b.length = b.length then frame 45 b else []) := by
  simp only [resp_checked_resp_encode_simple_string_typed, resp_checked_resp_encode_error_typed,
    resp_checked_simple_typed, aU8VecLenTyped, Int.ofNat_eq_natCast,
    frame_image 43 b (by decide) (by decide), frame_image 45 b (by decide) (by decide)]
  split <;> simp

theorem bulk_image (b : List Int) (h : b.length ≤ 268435456) : resp_checked_resp_encode_bulk_typed b = bulk b := by
  rw [resp_checked_resp_encode_bulk_typed, terminated_image, join_image, aU8VecLenTyped, Int.ofNat_eq_natCast,
      header_image _ _ (by decide) (by decide) (by omega) (by omega), signedDigits, ite_eq_right (by omega)]
  rfl

theorem command_images (a b c : List Int) (ha : a.length ≤ 268435456) (hb : b.length ≤ 268435456)
    (hc : c.length ≤ 268435456) :
    resp_checked_resp_encode_cmd_1_typed a = splice [42,49,13,10] (bulk a) ∧
    resp_checked_resp_encode_cmd_2_typed a b = splice [42,50,13,10] (splice (bulk a) (bulk b)) ∧
    resp_checked_resp_encode_cmd_3_typed a b c = splice [42,51,13,10] (splice (bulk a) (splice (bulk b) (bulk c))) := by
  have h1 : resp_checked_header_typed 42 1 = [42,49,13,10] := by decide +kernel
  have h2 : resp_checked_header_typed 42 2 = [42,50,13,10] := by decide +kernel
  have h3 : resp_checked_header_typed 42 3 = [42,51,13,10] := by decide +kernel
  simp only [resp_checked_resp_encode_cmd_1_typed, resp_checked_resp_encode_cmd_2_typed,
    resp_checked_resp_encode_cmd_3_typed, bulk_image a ha, bulk_image b hb, bulk_image c hc,
    h1, h2, h3, join_image, and_self]

theorem null_and_boolean_images (v : Bool) :
    resp_checked_resp_encode_null_bulk_typed = [36,45,49,13,10] ∧
    resp_checked_resp_encode_resp3_null_typed = [95,13,10] ∧
    resp_checked_resp_encode_resp3_bool_typed v = [35, if v then 116 else 102,13,10] := by
  cases v <;> decide +kernel

theorem verbatim_image (fmt b : List Int) (h : b.length ≤ 268435456) :
    resp_checked_resp_encode_resp3_verbatim_typed fmt b =
    if fmt.length = 3 ∧ resp_checked_format_p_typed fmt 0 then
      splice (frame 61 (digits (4+b.length))) (splice fmt (frame 58 b)) else [] := by
  unfold resp_checked_resp_encode_resp3_verbatim_typed
  by_cases e : aU8VecLenTyped fmt = 3
  · rw [dite_eq_left e]
    simp only [aU8VecLenTyped, Int.ofNat_eq_natCast] at e ⊢
    by_cases f : resp_checked_format_p_typed fmt 0 = true
    · rw [dite_eq_left f, ite_eq_left ⟨by omega, f⟩, join_image, join_image, frame_image _ _ (by decide) (by decide),
          header_image _ _ (by decide) (by decide) (by omega) (by omega), signedDigits, ite_eq_right (by omega)]
    · rw [dite_eq_right f, ite_eq_right (fun z => f z.2)]; rfl
  · rw [dite_eq_right e]
    simp only [aU8VecLenTyped, Int.ofNat_eq_natCast] at e
    rw [ite_eq_right (by simp [show fmt.length ≠ 3 by omega])]; rfl


-- A complete parser transition must pass the version, every applicable policy and the push position.
theorem policy_sound (tag f dep : Int) (top : Bool) (h : 0 ≤ resp_checked_policy_typed tag f dep top) :
    (tag ∈ [43,45,58,36,42] ∨
      (tag ∈ [95,35,44,40,33,61,37,126,124,62] ∧ resp_checked_enabled_p_typed f 1)) ∧
    (resp_checked_enabled_p_typed f 2 → tag = if dep = 0 then 42 else 36) ∧
    (resp_checked_enabled_p_typed f 4 → tag ≠ 62) ∧
    (resp_checked_enabled_p_typed f 8 → tag ≠ 45 ∧ tag ≠ 33) ∧ (tag = 62 → top) := by
  unfold resp_checked_policy_typed at h
  simp only [dite_eq_ite, Bool.not_eq_true', Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
    decide_eq_false_iff_not] at h
  simp only [List.mem_cons, List.not_mem_nil, or_false]
  grind (splits := 30)

theorem arguments_iff (n off e f mb mf mn md : Int) :
    resp_checked_valid_p_typed n off e f mb mf mn md = true ↔
    0 ≤ off ∧ off ≤ e ∧ e ≤ n ∧ 0 ≤ f ∧ f ≤ 31 ∧ 0 ≤ mb ∧ 0 ≤ mf ∧ 0 ≤ mn ∧ 0 ≤ md := by
  simp [and_assoc]

theorem invalid_arguments (b : List Int) (o e f mb mf mn md : Int)
    (h : resp_checked_valid_p_typed b.length o e f mb mf mn md = false) :
    resp_checked_resp_validate_typed b o e f mb mf mn md = [-1,0,0,0,0,0,0,0] := by
  rw [resp_checked_resp_validate_typed, resp_checked_resp_validate_into_typed,
      dite_eq_right (by decide +kernel), dite_eq_left (by change (!resp_checked_valid_p_typed b.length o e f mb mf mn md) = true; rw [h]; rfl)]
  rfl

theorem delimiter_sound (b : List Int) (p e : Int) (h : 0 ≤ resp_checked_delimiter_typed b p e) :
    p+2 ≤ e ∧ resp_checked_load_typed b p = 13 ∧ resp_checked_load_typed b (p+1) = 10 := by
  unfold resp_checked_delimiter_typed at h
  simp only [dite_eq_ite, Bool.not_eq_true', decide_eq_false_iff_not] at h
  grind

private theorem nonneg_branch {P : Prop} [Decidable P] {v : Int} {g : ¬P → Int}
    (hv : v < 0) (h : 0 ≤ dite P (fun _ => v) g) : ∃ e : ¬ P, 0 ≤ g e := by
  split at h
  · omega
  · exact ⟨by assumption, h⟩

theorem blob_sound (b : List Int) (p e t n f limit : Int)
    (h : 0 ≤ resp_checked_blob_typed b p e t n f limit) :
    0 ≤ n ∧ n ≤ limit ∧ p+n+2 ≤ e ∧ resp_checked_load_typed b (p+n) = 13 ∧
    resp_checked_load_typed b (p+n+1) = 10 ∧
    (t = 61 → 4 ≤ n ∧ resp_checked_format_p_typed b p ∧ resp_checked_load_typed b (p+3) = 58) := by
  unfold resp_checked_blob_typed at h
  obtain ⟨h1,h⟩ := nonneg_branch (by decide) h
  obtain ⟨h2,h⟩ := nonneg_branch (by decide) h
  obtain ⟨h3,h⟩ := nonneg_branch (by decide) h
  obtain ⟨_,h⟩ := nonneg_branch (by decide) h
  obtain ⟨h5,h⟩ := nonneg_branch (by decide) h
  obtain ⟨_,h⟩ := nonneg_branch (by decide) h
  obtain ⟨endOk,cr,lf⟩ := delimiter_sound _ _ _ h
  refine ⟨by omega,by omega,endOk,cr,lf,?_⟩
  intro ht
  rw [dite_eq_left ht] at h5
  simp only [Bool.and_eq_true, decide_eq_true_eq] at h3
  have hn : 4 ≤ n := Int.not_lt.mp (fun e => h3 ⟨ht,e⟩)
  cases hf : resp_checked_format_p_typed b p with
  | false => rw [hf] at h5; contradiction
  | true =>
    rw [hf, dite_eq_right (by decide)] at h5
    simp only [Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not] at h5
    exact ⟨hn,rfl,h5⟩

-- Map and attribute counters cannot wrap through an unchecked doubling.
theorem child_budget (t n left : Int) (hn : 0 ≤ n) (hr : 0 ≤ left) :
    let need := if t = 124 then 2*n+1 else if t = 37 then 2*n else n
    resp_checked_children_typed t n left = if need ≤ left then need else -8 := by
  unfold resp_checked_children_typed
  simp only [Bool.or_eq_true, decide_eq_true_eq, Int.fdiv_eq_ediv_of_nonneg _ (show (0:Int) ≤ 2 by decide)]
  grind

private theorem store_length (m : List Int) (i v : Int) : (resp_checked_store_typed m i v).length = m.length := by
  simp only [resp_checked_store_typed, aI64VecSetTyped, apply_dite List.length, apply_ite List.length, List.length_set, ite_self, dite_eq_ite]

private theorem failed_store (m : List Int) (v : Int) (h : v < 0) :
    resp_checked_field_typed (resp_checked_store_typed m 0 v) 0 < 0 := by
  cases m <;> simp [resp_checked_store_typed, resp_checked_field_typed] <;> split <;> simp_all <;> omega

private theorem advance_length (m : List Int) (q k d n t : Int) :
    (resp_checked_advance_typed m q k d n t).length = m.length := by
  simp only [resp_checked_advance_typed, resp_checked_record_typed, store_length]

private theorem counted_length (b m : List Int) (q e t n f mb room d md : Int) :
    (resp_checked_counted_typed b q e t n f mb room d md m).length = m.length := by
  simp only [resp_checked_counted_typed, apply_dite List.length, apply_ite List.length, store_length, advance_length, dite_eq_ite, ite_self]

private theorem node_length (b m : List Int) (p e f mb mn md d : Int) (top : Bool) :
    (resp_checked_node_typed b p e f mb mn md d top m).length = m.length := by
  simp only [resp_checked_node_typed, apply_dite List.length, apply_ite List.length, store_length, advance_length, counted_length, dite_eq_ite, ite_self]

theorem node_sound (b m : List Int) (p e f mb mn md d : Int) (top : Bool)
    (ok : 0 ≤ resp_checked_field_typed (resp_checked_node_typed b p e f mb mn md d top m) 0) :
    p < e ∧ resp_checked_field_typed m 4 < mn ∧ 0 ≤ resp_checked_policy_typed (resp_checked_load_typed b p) f d top := by
  unfold resp_checked_node_typed at ok
  split at ok
  · exact False.elim (Int.not_lt.mpr ok (failed_store _ _ (by decide)))
  split at ok
  · exact False.elim (Int.not_lt.mpr ok (failed_store _ _ (by decide)))
  dsimp only at ok
  split at ok
  · rename_i h; exact False.elim (Int.not_lt.mpr ok (failed_store _ _ h))
  · omega

private theorem walk_length (b m : List Int) (p e f mb mn md d k s fuel : Int) (top : Bool) (hf : fuel ≥ 0) :
    (resp_checked_walk_typed b p e f mb mn md d k s top m fuel hf).length = m.length := by
  fun_induction resp_checked_walk_typed b p e f mb mn md d k s top m fuel hf <;>
    simp_all +zetaDelta only [store_length, node_length]

-- The grammar is a forest of accepted, policy-checked headers: position, depth, pending siblings, live
-- continuations and whether the last sibling is a top-level frame. Each aggregate accounts for its whole
-- child forest before the next sibling. Only a non-final child holds a continuation, and at most 512 are live.
inductive Forest (b : List Int) (e f mb mn md : Int) :
    Int → Int → Int → Int → Bool → List Int → List Int → Prop where
  | leaf {p d s top m a} : a = resp_checked_node_typed b p e f mb mn md d top m →
      0 ≤ resp_checked_field_typed a 0 → resp_checked_field_typed a 3 = 0 → Forest b e f mb mn md p d 1 s top m a
  | last {p d s top m a z} : a = resp_checked_node_typed b p e f mb mn md d top m →
      0 ≤ resp_checked_field_typed a 0 → resp_checked_field_typed a 3 ≠ 0 →
      Forest b e f mb mn md (resp_checked_field_typed a 0) (d+1) (resp_checked_field_typed a 3) s
        (if top then decide (resp_checked_load_typed b p = 124) else false) a z →
      Forest b e f mb mn md p d 1 s top m z
  | next {p d k s top m a z} : k ≠ 1 → a = resp_checked_node_typed b p e f mb mn md d false m →
      0 ≤ resp_checked_field_typed a 0 → resp_checked_field_typed a 3 = 0 →
      Forest b e f mb mn md (resp_checked_field_typed a 0) d (k-1) s top a z → Forest b e f mb mn md p d k s top m z
  | nest {p d k s top m a y z} : k ≠ 1 → a = resp_checked_node_typed b p e f mb mn md d false m →
      0 ≤ resp_checked_field_typed a 0 → resp_checked_field_typed a 3 ≠ 0 → s + 1 ≤ 512 →
      Forest b e f mb mn md (resp_checked_field_typed a 0) (d+1) (resp_checked_field_typed a 3) (s+1) false a y →
      Forest b e f mb mn md (resp_checked_field_typed y 0) d (k-1) s top y z → Forest b e f mb mn md p d k s top m z

private theorem at_root (t : Bool) : (t && decide ((1 : Int) = 1)) = t := by simp

private theorem beside (t : Bool) {k : Int} (h : k ≠ 1) : (t && decide (k = 1)) = false := by simp [h]

theorem walk_sound (b m : List Int) (p e f mb mn md d k s fuel : Int) (top : Bool) (hf : fuel ≥ 0) (hp : 0 ≤ p)
    (ok : 0 ≤ resp_checked_field_typed (resp_checked_walk_typed b p e f mb mn md d k s top m fuel hf) 0) :
    Forest b e f mb mn md p d k s top m (resp_checked_walk_typed b p e f mb mn md d k s top m fuel hf) := by
  fun_induction resp_checked_walk_typed b p e f mb mn md d k s top m fuel hf
  case case1 => omega
  case case2 => exact False.elim (Int.not_lt.mpr ok (failed_store _ _ (by decide)))
  case case3 => rename_i h; exact False.elim (Int.not_lt.mpr ok h)
  case case4 =>
    exact .leaf (congrArg (resp_checked_node_typed b _ e f mb mn md _ · _) (at_root _)) ok (by assumption)
  case case5 =>
    rename_i hq hk hn ih
    exact .next hn (congrArg (resp_checked_node_typed b _ e f mb mn md _ · _) (beside _ hn)) (Int.not_lt.mp hq) hk (ih (Int.not_lt.mp hq) ok)
  case case6 =>
    rename_i hq hk ih
    exact .last (congrArg (resp_checked_node_typed b _ e f mb mn md _ · _) (at_root _)) (Int.not_lt.mp hq) hk (ih (Int.not_lt.mp hq) ok)
  case case7 => exact False.elim (Int.not_lt.mpr ok (failed_store _ _ (by decide)))
  case case8 =>
    rename_i hq hk hn hs z r ihc _ ihs
    have hr : 0 ≤ r := by
      apply Int.not_lt.mp; intro neg
      rw [resp_checked_walk_typed, dite_eq_left neg] at ok
      exact Int.not_lt.mpr ok neg
    exact .nest hn (congrArg (resp_checked_node_typed b _ e f mb mn md _ · _) (beside _ hn)) (Int.not_lt.mp hq) hk (by omega) (ihc (Int.not_lt.mp hq) hr) (ihs hr ok)

-- The exact step at an accepted non-final aggregate, for every input, budget and state: the child runs with one
-- more live continuation, the remaining siblings with the original count, and a 513th continuation is refused.
theorem continuation_step (b m : List Int) (p e f mb mn md d k s fuel : Int) (top : Bool) (hf : fuel ≥ 0) (hp : 0 ≤ p)
    (more : 0 < fuel) (hk : k ≠ 1) :
    let a := resp_checked_node_typed b p e f mb mn md d false m
    0 ≤ resp_checked_field_typed a 0 → resp_checked_field_typed a 3 ≠ 0 →
    resp_checked_walk_typed b p e f mb mn md d k s top m fuel hf =
      if s ≤ 511 then
        let z := resp_checked_walk_typed b (resp_checked_field_typed a 0) e f mb mn md (d+1)
          (resp_checked_field_typed a 3) (s+1) false a (fuel-1) (by omega)
        resp_checked_walk_typed b (resp_checked_field_typed z 0) e f mb mn md d (k-1) s top z (fuel-1) (by omega)
      else resp_checked_store_typed a 0 (-9) := by
  dsimp only
  intro hq kids
  rw [resp_checked_walk_typed, dite_eq_right (by omega), dite_eq_right (by omega), beside top hk]
  dsimp only
  rw [dite_eq_right (by omega), dite_eq_right kids, dite_eq_right hk]
  by_cases h : s ≤ 511
  · rw [dite_eq_right (by omega), ite_eq_left h]
  · rw [dite_eq_left (by omega), ite_eq_right h]

-- No aggregate element, key, value or attribute entry can be a push, whatever the flags and budgets.
theorem inner_push_rejected (b m : List Int) (p e f mb mn md d k s fuel : Int) (top : Bool) (hf : fuel ≥ 0)
    (push : resp_checked_load_typed b p = 62) (inner : top = false ∨ k ≠ 1) :
    resp_checked_field_typed (resp_checked_walk_typed b p e f mb mn md d k s top m fuel hf) 0 < 0 := by
  have hp : 0 ≤ p := by
    apply Int.not_lt.mp; intro neg
    rw [resp_checked_load_typed, dite_eq_right (by simp; omega)] at push
    omega
  have shut : (top && decide (k = 1)) = false := by cases inner <;> simp [*]
  have refused : resp_checked_policy_typed 62 f d false < 0 := by
    simp only [resp_checked_policy_typed, dite_eq_ite]
    grind
  have neg : resp_checked_field_typed (resp_checked_node_typed b p e f mb mn md d false m) 0 < 0 := by
    unfold resp_checked_node_typed
    split
    · exact failed_store _ _ (by decide)
    split
    · exact failed_store _ _ (by decide)
    dsimp only
    rw [push, dite_eq_left refused]
    exact failed_store _ _ refused
  rw [resp_checked_walk_typed, dite_eq_right (by omega)]
  split
  · exact failed_store _ _ (by decide)
  · dsimp only
    rw [shut, dite_eq_left neg]
    exact neg

-- Caller-owned eight-slot records never leak speculative counters.
private theorem record_exact (m : List Int) (len : m.length = 8) (rc k used tag nodes depth size attrs : Int) :
    resp_checked_record_typed m rc k used tag nodes depth size attrs = [rc,k,used,tag,nodes,depth,size,attrs] := by
  cases m with | nil => simp at len | cons a m =>
  cases m with | nil => simp at len | cons b m =>
  cases m with | nil => simp at len | cons c m =>
  cases m with | nil => simp at len | cons d m =>
  cases m with | nil => simp at len | cons e m =>
  cases m with | nil => simp at len | cons f m =>
  cases m with | nil => simp at len | cons g m =>
  cases m with | nil => simp at len | cons h m =>
  cases m with | nil => simp [resp_checked_record_typed] | cons => simp at len


private def bounded (e : Int) (m : List Int) := m.length = 8 ∧ resp_checked_field_typed m 0 ≤ e

private theorem rejected {e v : Int} {m : List Int} (he : 0 ≤ e) (len : m.length = 8) (hv : v < 0) :
    bounded e (resp_checked_store_typed m 0 v) := by
  have := failed_store m v hv
  exact ⟨(store_length ..).trans len, by omega⟩

private theorem advanced {m : List Int} {e q k dep size tag : Int} (len : m.length = 8) (hq : q ≤ e) :
    bounded e (resp_checked_advance_typed m q k dep size tag) := by
  simp only [resp_checked_advance_typed, record_exact m len]
  exact ⟨rfl,hq⟩

private theorem counted_bound (b m : List Int) (q e tag n f mb room dep md : Int)
    (he : 0 ≤ e) (hq : q ≤ e) (len : m.length = 8) :
    bounded e (resp_checked_counted_typed b q e tag n f mb room dep md m) := by
  unfold resp_checked_counted_typed
  split
  · exact rejected he len (by decide)
  split
  · exact rejected he len (by decide)
  split
  · exact advanced len hq
  split
  · dsimp only
    split
    · exact rejected he len (by assumption)
    · rename_i h; exact advanced len (blob_sound _ _ _ _ _ _ _ (Int.not_lt.mp h)).2.2.1
  split
  · exact rejected he len (by decide)
  dsimp only
  split
  · exact rejected he len (by assumption)
  · exact advanced len hq

private theorem node_bound (b m : List Int) (p e f mb mn md dep : Int) (top : Bool) (he : 0 ≤ e) (len : m.length = 8) :
    bounded e (resp_checked_node_typed b p e f mb mn md dep top m) := by
  unfold resp_checked_node_typed
  split
  · exact rejected he len (by decide)
  split
  · exact rejected he len (by decide)
  dsimp only
  split
  · exact rejected he len (by assumption)
  split
  · exact rejected he len (by assumption)
  rename_i h
  have hq := (delimiter_sound _ _ _ (Int.not_lt.mp h)).1
  split
  · exact counted_bound _ _ _ _ _ _ _ _ _ _ _ he hq len
  split
  · exact rejected he len (by assumption)
  · exact advanced len hq

private theorem forest_end {b m z : List Int} {p e f mb mn md dep k s : Int} {top : Bool}
    (tree : Forest b e f mb mn md p dep k s top m z) (he : 0 ≤ e) (len : m.length = 8) : bounded e z := by
  induction tree with
  | leaf ha _ _ => rw [ha]; exact node_bound _ _ _ _ _ _ _ _ _ _ he len
  | last ha _ _ _ ih => exact ih (by rw [ha]; exact (node_length ..).trans len)
  | next _ ha _ _ _ ih => exact ih (by rw [ha]; exact (node_length ..).trans len)
  | nest _ ha _ _ _ _ _ ih1 ih2 => exact ih2 (ih1 (by rw [ha]; exact (node_length ..).trans len)).1

theorem prefix_rollback (m : List Int) (len : m.length = 8) (rc off tag k used last n d s a : Int)
    (clipped : Bool) (err : rc < 0) :
    resp_checked_finish_typed m rc clipped off tag k used last n d s a =
    [if clipped && decide (rc = -2) then -6 else rc,k,used,last,n,d,s,a] := by
  rw [resp_checked_finish_typed, dite_eq_left err, record_exact m len]
  rfl

-- A successful transition commits exactly one whole forest of arity one.
-- Failure can only substitute the status of the most recent committed prefix.
inductive Prefix (b : List Int) (off e f mb mf mn md : Int) : Int → List Int → List Int → Prop where
  | done {m} : Prefix b off e f mb mf mn md e m m
  | fail {p tail rc} : rc < 0 → Prefix b off e f mb mf mn md p (0::tail) (rc::tail)
  | commit {p k used last n d s a z out} : k < mf →
      Forest b e f mb mn md p 0 1 0 true [0,k,used,last,n,d,s,a] z →
      Prefix b off e f mb mf mn md (resp_checked_field_typed z 0)
        [0,k+1,resp_checked_field_typed z 0-off,resp_checked_load_typed b p,
          resp_checked_field_typed z 4,resp_checked_field_typed z 5,resp_checked_field_typed z 6,
          resp_checked_field_typed z 7] out →
      Prefix b off e f mb mf mn md p [0,k,used,last,n,d,s,a] out

private theorem pipeline_sound (b : List Int) (off p e f mb mf mn md : Int) (clip : Bool)
    (k used last n d s a fuel : Int) (hf : fuel ≥ 0) (hp : p ≥ 0) (he : p ≤ e) :
    Prefix b off e f mb mf mn md p [0,k,used,last,n,d,s,a]
      (resp_checked_pipeline_typed b off p e clip f mb mf mn md [0,k,used,last,n,d,s,a] fuel hf) := by
  rw [resp_checked_pipeline_typed]
  by_cases atEnd : p ≥ e
  · rw [dite_eq_left atEnd]
    have eq : p = e := by omega
    subst p
    cases clip
    · exact .done
    · exact .fail (rc := -6) (by decide)
  rw [dite_eq_right atEnd]
  rw [show resp_checked_field_typed [0,k,used,last,n,d,s,a] 1 = k by rfl]
  by_cases cap : k ≥ mf
  · rw [dite_eq_left cap]; exact .fail (rc := -7) (by decide)
  rw [dite_eq_right cap]
  by_cases empty : fuel ≤ 0
  · rw [dite_eq_left empty]; exact .fail (rc := -2) (by decide)
  rw [dite_eq_right empty]
  dsimp only
  let z := resp_checked_walk_typed b p e f mb mn md 0 1 0 true [0,k,used,last,n,d,s,a] fuel hf
  have len : z.length = 8 := walk_length b _ p e f mb mn md 0 1 0 fuel true hf
  by_cases fail : resp_checked_field_typed z 0 < 0
  · rw [dite_eq_left fail, prefix_rollback z len _ _ _ _ _ _ _ _ _ _ _ fail]
    exact .fail (by split <;> omega)
  rw [dite_eq_right fail, resp_checked_finish_typed, dite_eq_right fail, record_exact z len]
  apply Prefix.commit (z := z) (by omega) (walk_sound _ _ _ _ _ _ _ _ _ _ _ _ _ hf hp (Int.not_lt.mp fail))
  apply pipeline_sound
  · exact Int.not_lt.mp fail
  · exact (forest_end (walk_sound b [0,k,used,last,n,d,s,a] p e f mb mn md 0 1 0 fuel true hf hp (Int.not_lt.mp fail)) (by omega) rfl).2
termination_by fuel.toNat
decreasing_by omega

-- For any valid slice, the reported record is obtained exclusively by commits
-- of complete top-level forests, then optionally one status-only substitution.
theorem validate_sound (b : List Int) (o e f mb mf mn md : Int)
    (h : resp_checked_valid_p_typed b.length o e f mb mf mn md = true) :
    Prefix b o (if mb < e-o then o+mb else e) f mb mf mn md o [0,0,0,0,0,0,0,0]
      (resp_checked_resp_validate_typed b o e f mb mf mn md) := by
  have args := (arguments_iff ..).mp h
  rw [resp_checked_resp_validate_typed, resp_checked_resp_validate_into_typed,
      dite_eq_right (by decide +kernel), dite_eq_right (by
        change ¬ (!resp_checked_valid_p_typed b.length o e f mb mf mn md) = true; rw [h]; decide)]
  have init : resp_checked_record_typed resp_checked_resp_meta_new_typed 0 0 0 0 0 0 0 0 = [0,0,0,0,0,0,0,0] :=
    record_exact _ (by decide +kernel) ..
  simp only [init, dite_eq_ite, decide_eq_true_eq]
  apply pipeline_sound <;> first | omega | (split <;> omega)

-- The split magnitude is equivalent to a signed 64-bit range check, without
-- constructing the large magnitude in the runtime validator.
theorem integer_range (b : List Int) (p e : Int) (nonempty : resp_checked_signed_start_typed b p e < e) :
    let q := resp_checked_signed_start_typed b p e
    let hi := resp_checked_unsigned_typed b q 0 (e-q-1) (by omega)
    let d := resp_checked_load_typed b (e-1) - 48
    let value := if resp_checked_load_typed b p = 45 then -(hi*10+d) else hi*10+d
    resp_checked_integer_p_typed b p e = true ↔
      0 ≤ hi ∧ 0 ≤ d ∧ d ≤ 9 ∧ -9223372036854775808 ≤ value ∧ value ≤ 9223372036854775807 := by
  simp only [resp_checked_integer_p_typed, nonempty, ↓reduceDIte, resp_checked_between_typed,
    dite_eq_ite, Bool.and_eq_true, decide_eq_true_eq]
  grind

-- Check the wrapper itself on a frame failing after a previously valid prefix.
theorem late_truncation :
    resp_checked_resp_validate_typed [43,65,13,10,42,50,13,10,95,13,10,35,116,13] 0 14 17 14 2 4 1 =
      [-2,1,4,43,1,0,0,0] := by decide +kernel

#print axioms version_tags
#print axioms policy_matrix
#print axioms utf8_edges
#print axioms crlf_edges
#print axioms scalar_tokens
#print axioms double_tokens
#print axioms length_tokens
#print axioms blob_edges
#print axioms pair_edges
#print axioms argument_edges
#print axioms rollback_edges
#print axioms wire_goldens
#print axioms push_context
#print axioms saved_edges
#print axioms number_edges
#print axioms overflow_guard
#print axioms text_edges
#print axioms counter_edges
#print axioms budget_edges
#print axioms join_edges
#print axioms join_image
#print axioms integer_image
#print axioms integer_value
#print axioms array_image
#print axioms simple_images
#print axioms bulk_image
#print axioms command_images
#print axioms null_and_boolean_images
#print axioms verbatim_image
#print axioms policy_sound
#print axioms arguments_iff
#print axioms invalid_arguments
#print axioms delimiter_sound
#print axioms blob_sound
#print axioms child_budget
#print axioms node_sound
#print axioms walk_sound
#print axioms continuation_step
#print axioms inner_push_rejected
#print axioms prefix_rollback
#print axioms validate_sound
#print axioms integer_range
#print axioms late_truncation

end RespCheckedProof
