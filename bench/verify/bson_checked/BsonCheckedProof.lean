-- @alien-proof: proof-of-extracted
-- BSON 1.1. Definitions and closed boundary theorems first, then exact specifications, the grammar and round trips.
import BsonCheckedExtracted

namespace BsonCheckedProof
open AlienPrelude BsonCheckedExtracted

-- The wire image of a typed byte vector is its list of octets.
def bytes (a : List Int) := a.map aU8Wrap

def le32 (v : Int) : List Int := [v % 256, v / 256 % 256, v / 65536 % 256, v / 16777216 % 256]

def element (tag : Int) (key payload : List Int) : List Int := tag :: (bytes key ++ 0 :: payload)

def wrapped (list : List Int) : List Int := le32 (list.length + 5) ++ (bytes list ++ [0])

-- Hexadecimal wire literals, with spaces between fields.
def nibble (c : Char) : Int := if c.toNat < 58 then c.toNat - 48 else c.toNat - 87

def octets : List Char → List Int
  | a :: b :: rest => (16 * nibble a + nibble b) :: octets rest
  | _ => []

def hex (s : String) : List Int := octets (s.toList.filter (· ≠ ' '))

-- The full record of a raw slice behind one foreign octet.
def run (b : List Int) (f cap docs elems depth : Int) : List Int :=
  bson_checked_bson_validate_typed (255 :: b) 1 (1 + b.length) f cap docs elems depth

def raw (f : Int) (s : String) : Int := bson_checked_field_typed (run (hex s) f 4096 9 99 64) 0

-- Status of one element list wrapped as a document.
def status (f : Int) (s : String) : Int := bson_checked_field_typed (run (wrapped (hex s)) f 4096 9 99 64) 0

theorem framing_edges :
    ["", "0500000000", "0500000000 0500000000", "08000000 0a6100 00"].map (raw 0) = List.replicate 4 0 ∧
    ["05", "050000", "05000000", "06000000 00", "00100000 00"].map (raw 0) = List.replicate 5 (-2) ∧
    ["04000000", "0400000000", "0000000000", "ffffffff00", "0000008000"].map (raw 0) = List.replicate 5 (-4) ∧
    ["0500000001", "0600000000 00", "09000000 0a6100 00 00", "08000000 0a6100 01", "08000000 0a6100 7f"].map (raw 0) = List.replicate 5 (-5) ∧
    raw 0 "0110000000" = -6 ∧ run (hex "00000100") 0 65535 9 9 9 = [-6,0,0,0,0,0,0,0] ∧ run (hex "00000100") 0 65536 9 9 9 = [-2,0,0,0,0,0,0,0] ∧
    run (hex "00000001") 0 16777215 9 9 9 = [-6,0,0,0,0,0,0,0] ∧ run (hex "00000001") 0 16777216 9 9 9 = [-2,0,0,0,0,0,0,0] := by decide +kernel

-- Every fixed width: exact, one octet short, one octet long.
theorem width_edges :
    [(1, 8), (6, 0), (7, 12), (8, 1), (9, 8), (10, 0), (16, 4), (17, 8), (18, 8), (19, 16), (127, 0), (255, 0)].map (fun (t, n) =>
      let r (k : Nat) := bson_checked_field_typed (run (wrapped (t :: 0 :: List.replicate k 0)) 0 99 9 9 9) 0
      (r n, if n = 0 then -4 else r (n - 1), r (n + 1))) = List.replicate 12 (0, -4, -5) := by decide +kernel

theorem type_edges :
    [0, 1, 19, 20, 126, 127, 128, 254, 255].map (fun t => bson_checked_kind_typed t 0) = [-5, 0, 0, -3, -3, 0, -3, -3, 0] ∧
    [0, 1, 5, 6, 7, 11, 12, 13, 14, 15, 20, 255].map (fun t => bson_checked_kind_typed t 4) = [-5, 0, 0, -10, 0, 0, -10, 0, -10, 0, -3, 0] ∧
    [6, 12, 14].map (fun t => bson_checked_kind_typed t 27) = [0, 0, 0] := by decide +kernel

theorem boolean_edges :
    ["0800 00", "0800 01", "0800 02", "0800 ff", "0800"].map (status 31) = [0, 0, -13, -13, -4] ∧
    ["07000000 0800 02", "07000000 0800 01"].map (raw 0) = [-4, -4] := by decide +kernel

theorem double_edges :
    ["000000000000f07f", "010000000000f87f", "ffffffffffffffff", "ffffffffffffef7f", "000000000000f03f", "000000000000ff7e"].map
      (fun s => (status 8 ("0100" ++ s), status 23 ("0100" ++ s))) = [(-10, 0), (-10, 0), (-10, 0), (0, 0), (0, 0), (0, 0)] ∧
    status 8 "0100 000000000000f07f 0a00" = -10 ∧ status 8 "1100 000000000000f07f" = 0 ∧ raw 8 "0e000000 0100 ffffffffffffff 7f" = -4 := by
  decide +kernel

theorem text_edges :
    ["0200 01000000 00", "0200 04000000 610062 00", "0d00 02000000 ff00", "0e00 01000000 00", "0a61", "10ffffffff"].map (status 0) =
      [0, 0, 0, 0, -5, -5] ∧
    ["0200 00000000 00", "0200 ffffffff 00", "0200 02000000 00", "0200 01000000", "0200", "0200 fcffffff 00", "0200 05000000 00"].map (status 0) =
      List.replicate 7 (-4) ∧
    ["0200 01000000 01", "0200 02000000 0061", "0c00 01000000 01 000000000000000000000000"].map (status 0) = List.replicate 3 (-5) ∧
    ["0c00 01000000 00 0102030405060708090a0b0c", "0c00 01000000 00 0102030405060708090a0b"].map (status 0) = [0, -4] ∧
    ["0200 02000000 ff00", "0200 02000000 c200", "0ac200", "0200 0300000061ff 00"].map (status 1) = List.replicate 4 (-11) ∧
    ["0200 02000000 ff00", "0ac200"].map (status 30) = [0, 0] ∧ status 1 "0200 04000000 610062 00" = 0 := by decide +kernel

theorem utf8_edges :
    [[0], [127], [194, 128], [223, 191], [224, 160, 128], [237, 159, 191], [239, 191, 191], [240, 144, 128, 128], [244, 143, 191, 191],
      [225, 128, 128], [241, 191, 191, 191], [97, 194, 128, 98]].map (fun b => bson_checked_utf8_p_typed b 0 b.length) = List.replicate 12 true ∧
    [[128], [193, 191], [194], [194, 127], [194, 192], [224, 159, 191], [237, 160, 128], [225, 127, 128], [225, 192, 128], [225, 128, 127],
      [225, 128, 192], [240, 143, 191, 191], [244, 144, 128, 128], [241, 127, 128, 128], [241, 192, 128, 128], [241, 128, 127, 128],
      [241, 128, 192, 128], [241, 128, 128, 127], [241, 128, 128, 192], [241, 128, 128], [245, 128, 128, 128], [255], [97, 128]].map
      (fun b => bson_checked_utf8_p_typed b 0 b.length) = List.replicate 23 false := by decide +kernel

theorem binary_edges :
    [0, 1, 2, 3, 4, 5, 9, 10, 127, 128, 255].map (fun s =>
      let r (f : Int) (b : List Int) := bson_checked_field_typed (run (wrapped (5 :: 0 :: b)) f 99 9 9 9) 0
      (r 0 (le32 16 ++ s :: (le32 12 ++ List.replicate 12 1)), r 4 (le32 16 ++ s :: (le32 12 ++ List.replicate 12 1)), r 0 [0, 0, 0, 0, s])) =
      [(0,0,0), (0,0,0), (0,-10,-13), (0,0,-13), (0,0,-13), (0,0,0), (0,0,0), (-13,-13,-13), (-13,-13,-13), (0,0,0), (0,0,0)] ∧
    ["0500 04000000 02 00000000", "0500 05000000 02 01000000 ff", "0500 05000000 02 02000000 ff", "0500 04000000 02 04000000",
        "0500 03000000 02 ffffff ff00",
      "0500 0f000000 03 000102030405060708090a0b0c0d0e", "0500 11000000 04 000102030405060708090a0b0c0d0e0f10"].map (status 0) =
      [0, 0, -13, -13, -13, -13, -13] ∧
    ["0500 ffffffff 00", "0500 01000000 00", "0500 00000000", "0500", "0500 05000000 0a"].map (status 0) = List.replicate 5 (-4) ∧
    status 4 "0500 03000000 02 000000" = -10 := by decide +kernel

theorem regex_edges :
    ["00 00", "6100 696c6d73757800", "00 7800", "00 6900"].map (fun s => status 31 ("0b00" ++ s)) = List.replicate 4 0 ∧
    ["68", "6a", "6b", "6e", "72", "74", "76", "79", "6969", "6c69", "697873", "01"].map (fun s => (status 16 ("0b00 00" ++ s ++ "00"),
      status 15 ("0b00 00" ++ s ++ "00"))) = List.replicate 12 (-10, 0) ∧
    ["0b00", "0b00 61", "0b00 6100 61", "0b00 6100"].map (status 16) = List.replicate 4 (-5) ∧
    [status 1 "0b00 ff00 00", status 1 "0b00 00 ff00", status 17 "0b00 7a00 6900"] = [-11, -11, 0] := by decide +kernel

theorem scope_edges :
    ["0e000000 01000000 00 0500000000", "0f000000 02000000 6100 0500000000", "12000000 02000000 6100 08000000 0a6100 00"].map
      (fun s => status 31 ("0f00" ++ s)) = [0, 0, 0] ∧
    ["0d000000 01000000 00 0500000000", "0f000000 01000000 00 0500000000 0a00", "0e000000 01000000 00 0600000000",
        "0e000000 02000000 0000 0500000000",
      "0e000000 00000000 00 0500000000", "0d000000 01000000 00 04000000", "09000000 01000000 00", "ffffffff 01000000 00 0500000000",
      "10000000 01000000 00 0500000000", "0f000000 01000000 00 0600000000 00 0a00"].map (fun s => status 0 ("0f00" ++ s)) =
      [-4, -4, -4, -4, -4, -4, -4, -4, -4, -5] ∧
    status 1 "0f00 0f000000 02000000 ff00 0500000000" = -11 ∧ status 0 "0f00 0e000000 01000000 01 0500000000" = -5 := by decide +kernel

theorem container_edges :
    ["0300 0500000000", "0400 0500000000", "0300 08000000 0a6100 00", "0300 0500000000 0a00"].map (status 0) = List.replicate 4 0 ∧
    ["0300 0400000000", "0300 0600000000", "0300 050000", "0400", "0300 ffffffff00", "0400 0700000000",
        "0300 0c000000 0300 0600000000 00"].map (status 0) =
      List.replicate 7 (-4) ∧
    ["0300 0500000001", "0300 0600000000 00", "0400 05000000ff", "0300 0500000000 00"].map (status 0) = List.replicate 4 (-5) := by decide +kernel

-- Array fixtures hold nulls under the given keys.
def array (f : Int) (keys : List String) : Int :=
  bson_checked_field_typed (run (wrapped (4 :: 0 :: wrapped (keys.flatMap fun k => 10 :: (k.toList.map fun c => (c.toNat : Int)) ++ [0]))) f 4096 9 99 64) 0

theorem array_edges :
    [[], ["0"], ["0", "1", "2"], (List.range 12).map toString].map (array 2) = List.replicate 4 0 ∧
    [["1"], [""], ["00"], ["0", "01"], ["0", "0"], ["0", "2"], ["a"], ["/"], ["0", "1x"], ["-0"], (List.range 10).map toString ++ ["0"],
      (List.range 10).map toString ++ ["010"], (List.range 10).map toString ++ [":"], (List.range 11).map toString ++ ["12"]].map
      (fun k => (array 2 k, array 29 k)) = List.replicate 14 (-12, 0) ∧
    status 2 "0a7a00 0a7a00" = 0 ∧ status 2 "0300 08000000 0a7a00 00" = 0 ∧ status 2 "0400 0e000000 0a3000 0a3100 0a7a00 00" = -12 ∧ status 3 "0400 08000000 0aff00 00" = -11 ∧
    status 2 "0400 10000000 0330 00 0500000000 0a3100 00" = 0 ∧ status 2 "0400 10000000 0330 00 0500000000 0a3000 00" = -12 ∧
    status 2 "0400 16000000 0430 00 0b000000 0a3000 0a3100 00 0a3100 00" = 0 ∧ status 2 "0400 07000000 0a7a 00" = -5 := by decide +kernel

theorem depth_edges :
    run (hex "0c000000 0300 0500000000 00") 0 99 1 9 1 = [-9,0,0,0,0,0,0,0] ∧
        run (hex "0c000000 0300 0500000000 00") 0 99 1 9 2 = [0,1,12,1,2,3,0,1] ∧
    run (hex "13000000 0400 0c000000 0400 0500000000 00 00") 0 99 1 9 2 = [-9,0,0,0,0,0,0,0] ∧
    run (hex "19000000 0400 0f000000 0400 0500000000 0a6100 00 0a6200 00") 0 99 1 9 3 = [0,1,25,4,3,4,0,2] ∧
    run (hex "0500000000 13000000 0300 0c000000 0300 0500000000 00 00 0500000000") 0 99 9 9 3 = [0,3,29,2,3,3,0,1] ∧
    run (hex "15000000 0f00 0e000000 01000000 00 0500000000 00") 0 99 9 9 1 = [-9,0,0,0,0,0,0,0] := by decide +kernel

theorem budget_edges :
    let two := hex "0b000000 0a6100 0a6200 00 08000000 0a6300 00"
    run two 0 11 2 3 1 = [0,2,19,3,1,10,0,0] ∧ run two 0 10 2 3 1 = [-6,0,0,0,0,0,0,0] ∧ run two 0 11 1 3 1 = [-7,1,11,2,1,10,0,0] ∧
    run two 0 11 0 3 1 = [-7,0,0,0,0,0,0,0] ∧ run two 0 11 2 2 1 = [-8,1,11,2,1,10,0,0] ∧ run two 0 11 2 1 1 = [-8,0,0,0,0,0,0,0] ∧
    run [] 0 0 0 0 1 = [0,0,0,0,0,0,0,0] ∧ run (hex "0500000000") 0 5 1 0 1 = [0,1,5,0,1,0,0,0] ∧
    run (hex "07000000 1400 00") 0 9 1 0 1 = [-8,0,0,0,0,0,0,0] := by decide +kernel

-- A two-document prefix sets every counter; no failure of the third document may disturb it.
theorem prefix_edges :
    let good := "13000000 1000 01000000 0361 00 0500000000 00 11000000 0500 03000000 00 010203 ff00 00"
    let after := fun (s : String) (f cap docs elems depth : Int) => run (hex (good ++ s)) f cap docs elems depth
    after "" 0 31 20 9 9 = [0,2,36,4,2,16,3,97] ∧ after "05" 0 99 9 99 9 = [-2,2,36,4,2,16,3,97] ∧
        after "0500000001" 0 99 9 99 9 = [-5,2,36,4,2,16,3,97] ∧
    after "0500000000" 0 99 2 99 9 = [-7,2,36,4,2,16,3,97] ∧ after "15000000" 0 20 9 99 9 = [-6,2,36,4,2,16,3,97] ∧
    after "1f000000 056100 04000000 80 01020304 0300 0c000000 0b00 0000 0300 05 00 00" 0 99 9 99 9 = [-4,2,36,4,2,16,3,97] ∧
    after "13000000 0300 0c000000 0300 0500000000 00 00" 0 99 9 99 2 = [-9,2,36,4,2,16,3,97] ∧
    after "0f000000 0500 01000000 00 00 0600 00" 4 99 9 99 9 = [-10,2,36,4,2,16,3,97] := by decide +kernel

theorem feature_edges :
    [3, 4, 5, 6, 11, 12, 13, 14, 15, 127, 255, 1, 2, 7, 8, 9, 10, 16, 17, 18, 19].map bson_checked_feature_typed =
      [1, 2, 32, 4, 16, 4, 8, 4, 8, 64, 64, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] ∧
    run (wrapped (hex "0500 02000000 00 0102 0500 01000000 00 03 0d00 01000000 00 0d00 01000000 00 7f00")) 0 99 9 9 9 = [0,1,38,5,1,5,3,104] := by
  decide +kernel

theorem record_edges :
    let m : List Int := [10,11,12,13,14,15,16,17]
    [bson_checked_bson_meta_rc_typed m, bson_checked_bson_meta_docs_typed m, bson_checked_bson_meta_consumed_typed m,
        bson_checked_bson_meta_elems_typed m,
      bson_checked_bson_meta_depth_typed m, bson_checked_bson_meta_first_type_typed m, bson_checked_bson_meta_bin_bytes_typed m,
      bson_checked_bson_meta_flags_seen_typed m] = m ∧
    bson_checked_field_typed [1,2,3,4,5,6,7] 0 = -1 ∧
        bson_checked_bson_validate_into_typed [5,0,0,0,0] 0 5 0 9 1 1 1 [7,6,5,4,3,2,1] = [-1,6,5,4,3,2,1] ∧
    bson_checked_bson_validate_into_typed [5,0,0,0,0] 0 5 0 9 1 1 1 [] = [] ∧
    bson_checked_bson_validate_into_typed [5,0,0,0,0] 0 5 0 9 1 1 1 [9,9,9,9,9,9,9,9,8] = [0,1,5,0,1,0,0,0,8] ∧
    bson_checked_bson_validate_into_typed [5,0,0,0,0] 0 5 0 9 1 1 2 [9,9,9,9,9,9,9,9,8] = [-1,0,0,0,0,0,0,0,8] := by decide +kernel

theorem argument_edges :
    let v := fun (o e f cap docs elems : Int) => bson_checked_valid_p_typed 4 o e f cap docs elems
    [v 0 4 0 0 0 0, v 4 4 31 0 0 0, v (-1) 4 0 1 1 1, v 1 0 0 1 1 1, v 0 5 0 1 1 1, v 0 4 (-1) 1 1 1, v 0 4 32 1 1 1, v 0 4 0 (-1) 1 1,
        v 0 4 0 1 (-1) 1,
      v 0 4 0 1 1 (-1)] = [true, true, false, false, false, false, false, false, false, false] ∧
    [-1, 0, 1, 2, 1024, 1025].map bson_checked_slots_typed = [-1, -1, 8, 10, 2054, -1] := by decide +kernel

theorem limit_edges :
    [(0, 0), (3, 4), (-1, 4), (4, -1), (0, 268435454), (0, 268435455), (268435454, 0), (268435455, 0), (268435455, -1), (1, 268435453), (1,
        268435454)].map
      (fun (a, b) => bson_checked_bson_element_size_typed a b) = [2, 9, -1, -1, 268435456, -1, 268435456, -1, -1, 268435456, -1] ∧
    [-1, 0, 268435451, 268435452].map bson_checked_bson_doc_size_typed = [-1, 5, 268435456, -1] := by decide +kernel

theorem refusal_edges :
    [[0], [97, 0], [255], [97, 194]].map (fun k => [bson_checked_bson_kv_int32_size_typed k 1, bson_checked_bson_kv_int64_size_typed k 1 1,
      bson_checked_bson_kv_bool_size_typed k 1, bson_checked_bson_kv_str_size_typed k [], bson_checked_bson_kv_bin_size_typed k 0 [],
      bson_checked_bson_kv_null_size_typed k]) = List.replicate 4 (List.replicate 6 (-1)) ∧
    [-2147483649, -2147483648, 2147483647, 2147483648].map (bson_checked_bson_kv_int32_size_typed []) = [-1, 6, 6, -1] ∧
    [(-2147483649, 0), (-2147483648, 0), (2147483647, 4294967295), (2147483648, 0), (0, -1), (0, 4294967296)].map
      (fun (h, l) => bson_checked_bson_kv_int64_size_typed [] h l) = [-1, 10, 10, -1, -1, -1] ∧
    [-1, 0, 1, 2].map (bson_checked_bson_kv_bool_size_typed []) = [-1, 3, 3, -1] ∧
    [-1, 0, 1, 2, 3, 4, 5, 9, 10, 127, 128, 255, 256].map (fun s => (bson_checked_bson_kv_bin_size_typed [] s [],
        bson_checked_bson_kv_bin_size_typed [] s (List.replicate 16 1))) =
      [(-1,-1), (7,23), (7,23), (-1,-1), (-1,23), (-1,23), (7,23), (7,23), (-1,-1), (-1,-1), (7,23), (7,23), (-1,-1)] ∧
    [[128], [97, 128], [97, 0]].map (bson_checked_bson_kv_str_size_typed []) = [-1, -1, 9] ∧
    [[0], [9, 0, 255], [20, 0], [3, 0, 5, 0, 0, 0, 1]].map bson_checked_bson_encode_doc_wrap_typed = [[], [], [], []] ∧
    bson_checked_bson_encode_doc_wrap_into_typed [7, 7, 7, 7, 7, 7] 0 [0] = [7, 7, 7, 7, 7, 7] ∧
    bson_checked_bson_encode_doc_wrap_typed [10, 97, 0] = [8, 0, 0, 0, 10, 97, 0, 0] ∧
    bson_checked_bson_encode_doc_wrap_typed [3, 0, 5, 0, 0, 0, 0] = [12, 0, 0, 0, 3, 0, 5, 0, 0, 0, 0, 0] := by decide +kernel

set_option linter.unusedSimpArgs false

-- Record slots behave like a finite map.
private theorem slot_eq (m : List Int) (i : Int) :
    bson_checked_field_typed m i = if 8 ≤ m.length ∧ 0 ≤ i ∧ i < m.length then m[i.toNat]?.getD 0 else -1 := by
  by_cases h : 8 ≤ m.length ∧ 0 ≤ i ∧ i < m.length
  · have k : ¬ i < 0 := by omega
    simp [h, k]
    omega
  · simp [h]
    intro a c d
    exact absurd ⟨by omega, c, of_decide_eq_true d⟩ h

private theorem put_eq (m : List Int) (i v : Int) :
    bson_checked_store_typed m i v = if 0 ≤ i ∧ i < m.length then m.set i.toNat v else m := by
  by_cases h : 0 ≤ i ∧ i < m.length
  · have k : ¬ i < 0 := by omega
    simp [h, k]
  · simp [h]
    intro a d
    exact absurd ⟨a, of_decide_eq_true d⟩ h

private theorem put_length (m : List Int) (i v : Int) : (bson_checked_store_typed m i v).length = m.length := by
  rw [put_eq]; split <;> simp

private theorem slot_same (m : List Int) (i v : Int) (len : 8 ≤ m.length) (lo : 0 ≤ i) (hi : i < m.length) :
    bson_checked_field_typed (bson_checked_store_typed m i v) i = v := by
  have k : i.toNat < m.length := by omega
  rw [slot_eq, put_length, put_eq, ite_eq_left ⟨len, lo, hi⟩, ite_eq_left ⟨lo, hi⟩]
  simp [k]

private theorem slot_other (m : List Int) (i j v : Int)
    (ne : i ≠ j) : bson_checked_field_typed (bson_checked_store_typed m i v) j = bson_checked_field_typed m j := by
  rw [slot_eq, slot_eq, put_length, put_eq]
  split
  · split
    · rw [List.getElem?_set_ne (by omega)]
    · rfl
  · rfl

private theorem tally_length (m : List Int) (t d n : Int) : (bson_checked_tally_typed m t d n).length = m.length := by
  simp only [bson_checked_tally_typed, put_length]

private theorem tally_other (m : List Int) (t d n j : Int) (h : j < 3 ∨ 7 < j) :
    bson_checked_field_typed (bson_checked_tally_typed m t d n) j = bson_checked_field_typed m j := by
  simp only [bson_checked_tally_typed]
  rw [slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega),
    slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega)]

private theorem tally_count (m : List Int) (t d n : Int) (len : 8 ≤ m.length) :
    bson_checked_field_typed (bson_checked_tally_typed m t d n) 3 = bson_checked_field_typed m 3 + 1 := by
  simp only [bson_checked_tally_typed]
  rw [slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega),
    slot_other _ _ _ _ (by omega), slot_same _ _ _ len (by omega) (by omega)]

private theorem push_length (m : List Int) (d z i : Int) : (bson_checked_push_typed m d z i).length = m.length := by
  simp only [bson_checked_push_typed, put_length]

private theorem push_other (m : List Int) (d z i j : Int) (h : j < 6 + 2 * d ∨ 7 + 2 * d < j) :
    bson_checked_field_typed (bson_checked_push_typed m d z i) j = bson_checked_field_typed m j := by
  simp only [bson_checked_push_typed]
  rw [slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega)]

private theorem push_end (m : List Int) (d z i : Int) (len : 8 ≤ m.length) (hd : 1 ≤ d) (space : 8 + 2 * d ≤ m.length) :
    bson_checked_field_typed (bson_checked_push_typed m d z i) (6 + 2 * d) = z := by
  simp only [bson_checked_push_typed]
  rw [slot_other _ _ _ _ (by omega), slot_same _ _ _ len (by omega) (by omega)]

private theorem push_next (m : List Int) (d z i : Int) (len : 8 ≤ m.length) (hd : 1 ≤ d) (space : 8 + 2 * d ≤ m.length) :
    bson_checked_field_typed (bson_checked_push_typed m d z i) (7 + 2 * d) = i := by
  simp only [bson_checked_push_typed]
  rw [slot_same _ _ _ (by rw [put_length]; omega) (by omega) (by rw [put_length]; omega)]

-- An image lands only where it fits completely: before, exactly at, and past the last admissible position.
theorem placement_edges :
    [-1, 0, 1, 2, 3, 4].map (fun wp => bson_checked_bson_encode_kv_null_into_typed [7,7,7] wp []) = [[7,7,7], [10,0,7], [7,10,0], [7,7,7], [7,7,7],
        [7,7,7]] ∧
    [-1, 0, 1, 2, 5].map (fun wp => bson_checked_bson_encode_empty_doc_into_typed [7,7,7,7,7,7] wp) =
      [[7,7,7,7,7,7], [5,0,0,0,0,7], [7,5,0,0,0,0], [7,7,7,7,7,7], [7,7,7,7,7,7]] ∧
    bson_checked_bson_encode_kv_null_into_typed [7,7,7,7] 0 [0] = [7,7,7,7] ∧
        bson_checked_bson_encode_kv_bool_into_typed [7,7,7,7] 1 [] 2 = [7,7,7,7] := by decide +kernel

theorem size_exact (b : List Int) (p e cap : Int) :
    let n := bson_checked_int32_typed b p
    (0 ≤ bson_checked_size_typed b p e cap ↔ 5 ≤ n ∧ n ≤ cap ∧ p + n ≤ e) ∧
    (0 ≤ bson_checked_size_typed b p e cap → bson_checked_size_typed b p e cap = n) := by
  simp only [bson_checked_size_typed]
  generalize bson_checked_int32_typed b p = n
  grind

private theorem nul_bounds (b : List Int) (p e : Int) (h : p ≤ e) :
    p ≤ bson_checked_nul_typed b p e ∧ bson_checked_nul_typed b p e ≤ e := by
  fun_induction bson_checked_nul_typed b p e <;> grind

private theorem cstring_bounds (b : List Int) (p z f : Int) (h : p ≤ z) (ok : 0 ≤ bson_checked_cstring_typed b p z f) :
    p < bson_checked_cstring_typed b p z f ∧ bson_checked_cstring_typed b p z f ≤ z := by
  have := nul_bounds b p z h
  simp only [bson_checked_cstring_typed] at *
  grind

private theorem text_bounds (b : List Int) (p z f : Int) (ok : 0 ≤ bson_checked_text_typed b p z f) :
    p + 5 ≤ bson_checked_text_typed b p z f ∧ bson_checked_text_typed b p z f ≤ z := by
  simp only [bson_checked_text_typed] at *
  grind

theorem header_bounds (b : List Int) (p z i f : Int) (h : p < z) (ok : 0 ≤ bson_checked_header_typed b p z i f) :
    p + 2 ≤ bson_checked_header_typed b p z i f ∧ bson_checked_header_typed b p z i f ≤ z ∧
        0 ≤ bson_checked_kind_typed (bson_checked_load_typed b p) f := by
  have := cstring_bounds b (p + 1) z f (by omega)
  simp only [bson_checked_header_typed] at *
  grind

theorem scope_exact (b : List Int) (p z f : Int) (ok : 0 ≤ bson_checked_scoped_typed b p z f) :
    let q := bson_checked_scoped_typed b p z f
    let total := bson_checked_int32_typed b p
    14 ≤ total ∧ p + total ≤ z ∧ q + bson_checked_int32_typed b q = p + total ∧ 5 ≤ bson_checked_int32_typed b q ∧ p + 9 ≤ q := by
  have t := text_bounds b (p + 4) (p + bson_checked_int32_typed b p - 5) f
  simp only [bson_checked_scoped_typed] at *
  grind

private theorem binary_bounds (b : List Int) (p z f : Int) (ok : 0 ≤ bson_checked_binary_typed b p z f) :
    p + 5 ≤ bson_checked_binary_typed b p z f ∧ bson_checked_binary_typed b p z f ≤ z := by
  simp only [bson_checked_binary_typed] at *
  grind

private theorem regex_bounds (b : List Int) (p z f : Int) (h : p ≤ z) (ok : 0 ≤ bson_checked_regex_typed b p z f) :
    p + 2 ≤ bson_checked_regex_typed b p z f ∧ bson_checked_regex_typed b p z f ≤ z := by
  have a := cstring_bounds b p z f h
  have c := cstring_bounds b (bson_checked_cstring_typed b p z f) z f
  simp only [bson_checked_regex_typed] at *
  grind

private theorem skip_bounds (p n z : Int) (ok : 0 ≤ bson_checked_skip_typed p n z) :
    0 ≤ p ∧ bson_checked_skip_typed p n z = p + n ∧ p + n ≤ z := by
  simp only [bson_checked_skip_typed] at *
  grind

private theorem fixed_nonneg (t : Int) : 0 ≤ bson_checked_fixed_typed t := by
  simp only [bson_checked_fixed_typed]
  grind

def container (t : Int) : Prop := t = 3 ∨ t = 4 ∨ t = 15

-- An accepted value ends inside its document. For a container the cursor is a nested document that also does.
theorem value_contained (b : List Int) (t p z f : Int) (h : p ≤ z) (ok : 0 ≤ bson_checked_value_typed b t p z f) :
    p ≤ bson_checked_value_typed b t p z f ∧ bson_checked_value_typed b t p z f ≤ z ∧
    (container t → 5 ≤ bson_checked_int32_typed b (bson_checked_value_typed b t p z f) ∧ bson_checked_value_typed b t p z f + bson_checked_int32_typed b (bson_checked_value_typed b t p z f) ≤ z) := by
  have s := (size_exact b p z (z - p)).1
  have a := text_bounds b p z f
  have c := binary_bounds b p z f
  have d := regex_bounds b p z f h
  have g := skip_bounds (bson_checked_text_typed b p z f) 12 z
  have k := scope_exact b p z f
  have l := skip_bounds p (bson_checked_fixed_typed t) z
  have n := fixed_nonneg t
  unfold container
  unfold bson_checked_value_typed at *
  dsimp only at *
  generalize bson_checked_size_typed b p z (z - p) = x1 at *
  generalize bson_checked_text_typed b p z f = x2 at *
  generalize bson_checked_binary_typed b p z f = x3 at *
  generalize bson_checked_regex_typed b p z f = x4 at *
  generalize bson_checked_skip_typed x2 12 z = x5 at *
  generalize bson_checked_scoped_typed b p z f = x6 at *
  generalize bson_checked_skip_typed p (bson_checked_fixed_typed t) z = x7 at *
  split at ok <;> rename_i h1
  · grind
  rw [dite_eq_right h1]
  grind

-- Next array index. Documents keep their negative marker.
def bump (i : Int) : Int := if i < 0 then i else i + 1

-- The BSON grammar over checked keys and values: k elements lie between p and the terminator z of a document
-- at depth d, whose next array index is i. A container holds a complete document ending inside z.
inductive Body (b : List Int) (f md : Int) : Int → Int → Int → Int → Int → Prop where
  | stop {z i d} : bson_checked_load_typed b z = 0 → Body b f md z z i d 0
  | leaf {p z i d k} : p < z → 0 ≤ bson_checked_header_typed b p z i f → ¬ container (bson_checked_load_typed b p) →
      0 ≤ bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f →
      Body b f md (bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f) z (bump i) d k →
          Body b f md p z i d (k + 1)
  | nest {p z i d r j k} : p < z → 0 ≤ bson_checked_header_typed b p z i f → container (bson_checked_load_typed b p) →
      r = bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f → 0 ≤ r → d < md →
          5 ≤ bson_checked_int32_typed b r → r + bson_checked_int32_typed b r ≤ z →
      Body b f md (r + 4) (r + bson_checked_int32_typed b r - 1) (if bson_checked_load_typed b p = 4 then 0 else -1) (d + 1) j →
      Body b f md (r + bson_checked_int32_typed b r) z (bump i) d k → Body b f md p z i d (j + k + 1)

private theorem body_le {b : List Int} {f md p z i d k : Int} (h : Body b f md p z i d k) : p ≤ z ∧ 0 ≤ k ∧ bson_checked_load_typed b z = 0 := by
  induction h with
  | stop e => exact ⟨by omega, by omega, e⟩
  | leaf _ _ _ _ _ ih => exact ⟨by omega, by omega, ih.2.2⟩
  | nest _ _ _ _ _ _ _ _ _ _ ih jh => exact ⟨by omega, by omega, jh.2.2⟩

-- What the suspended ancestors still owe after the document ending at z: k elements up to the outermost terminator.
private def Rest (b : List Int) (f md : Int) (m : List Int) : Nat → Int → Int → Int → Prop
  | 0, z, k, root => k = 0 ∧ root = z
  | d + 1, z, k, root => ∃ j l, k = j + l ∧
      Body b f md (z + 1) (bson_checked_field_typed m (2 * d + 8)) (bson_checked_field_typed m (2 * d + 9)) (d + 1) j ∧
          Rest b f md m d (bson_checked_field_typed m (2 * d + 8)) l root

-- Every suspended ancestor ends after its child.
private def Chain (m : List Int) : Nat → Int → Prop
  | 0, _ => True
  | d + 1, z => z + 1 ≤ bson_checked_field_typed m (2 * d + 8) ∧ Chain m d (bson_checked_field_typed m (2 * d + 8))

private theorem rest_frame (b : List Int) (f md : Int) (m n : List Int) (d : Nat) (z k root : Int)
    (same : ∀ j : Int, 8 ≤ j → j < 2 * d + 8 → bson_checked_field_typed n j = bson_checked_field_typed m j) :
    Rest b f md n d z k root → Rest b f md m d z k root := by
  induction d generalizing z k root with
  | zero => exact id
  | succ d ih =>
    unfold Rest
    rw [same _ (by omega) (by omega), same _ (by omega) (by omega)]
    rintro ⟨j, l, e, h, r⟩
    exact ⟨j, l, e, h, ih _ _ _ (fun j a c => same j a (by omega)) r⟩

private theorem chain_frame (m n : List Int) (d : Nat) (z : Int)
    (same : ∀ j : Int, 8 ≤ j → j < 2 * d + 8 → bson_checked_field_typed n j = bson_checked_field_typed m j) : Chain m d z → Chain n d z := by
  induction d generalizing z with
  | zero => exact id
  | succ d ih =>
    unfold Chain
    rw [same _ (by omega) (by omega)]
    exact fun h => ⟨h.1, ih _ (fun j a c => same j a (by omega)) h.2⟩

private theorem failed (m : List Int) (v : Int) (h : v < 0) : bson_checked_field_typed (bson_checked_store_typed m 0 v) 0 < 0 := by
  rw [slot_eq, put_length, put_eq]
  split
  · rw [ite_eq_left (by omega)]
    cases m with | nil => simp at * | cons => simpa using h
  · omega

private theorem not_container {t : Int} (h : (!(((decide (t = 3)) || (decide (t = 4))) || (decide (t = 15)))) = true) :
    ¬ container t := by
  unfold container; grind

private theorem is_container {t : Int} (h : ¬ (!(((decide (t = 3)) || (decide (t = 4))) || (decide (t = 15)))) = true) :
    container t := by
  unfold container; grind

private theorem walk_sound (b m : List Int) (p z i f mx md fuel : Int) (hf : fuel ≥ 0) (dep : Int) (d : Nat)
    (hd : dep = d + 1) (deep : dep ≤ md) (len : 8 ≤ m.length) (space : 6 + 2 * md ≤ m.length) (hp : p ≤ z) (hz : 0 ≤ z)
    (chain : Chain m d z) (ok : 0 ≤ bson_checked_field_typed (bson_checked_walk_typed b p z i dep f mx md m fuel hf) 0) :
    ∃ j l root, Body b f md p z i dep j ∧ Rest b f md m d z l root ∧
      bson_checked_field_typed (bson_checked_walk_typed b p z i dep f mx md m fuel hf) 0 = root + 1 ∧
      bson_checked_field_typed (bson_checked_walk_typed b p z i dep f mx md m fuel hf) 3 = bson_checked_field_typed m 3 + j + l ∧
      (bson_checked_field_typed m 3 ≤ mx → bson_checked_field_typed m 3 + j + l ≤ mx) := by
  fun_induction bson_checked_walk_typed b p z i dep f mx md m fuel hf generalizing d
  case case1 => exact False.elim (Int.not_lt.mpr ok (failed _ _ (by decide)))
  case case2 => exact False.elim (Int.not_lt.mpr ok (failed _ _ (by decide)))
  case case3 =>
    rename_i late zero last
    have d0 : d = 0 := by omega
    subst d0
    have e := Int.le_antisymm hp late
    refine ⟨0, 0, _, ?_, ⟨rfl, rfl⟩, slot_same _ _ _ len (by omega) (by omega), ?_, by omega⟩
    · rw [e]; exact .stop (by simpa using zero)
    · rw [slot_other _ _ _ _ (by omega)]; omega
  case case4 =>
    rename_i p z i dep m fuel _ _ late zero last _ _ up next ih
    cases d with
    | zero => omega
    | succ d =>
      have e : up = bson_checked_field_typed m (2 * d + 8) := congrArg (bson_checked_field_typed m) (by omega)
      have g : next = bson_checked_field_typed m (2 * d + 9) := congrArg (bson_checked_field_typed m) (by omega)
      have k : z + 1 ≤ up := e ▸ chain.1
      obtain ⟨j, l, root, body, rest, cursor, count, cap⟩ := ih d (by omega) (by omega) len space k (by omega) (e ▸ chain.2) ok
      refine ⟨0, j + l, root, ?_, ⟨j, l, rfl, ?_, e ▸ rest⟩, cursor, by omega, by omega⟩
      · rw [Int.le_antisymm hp late]; exact .stop (by simpa using zero)
      · rw [← e, ← g, show ((d : Int) + 1) = dep - 1 from by omega]; exact body
  case case5 => exact False.elim (Int.not_lt.mpr ok (failed _ _ (by decide)))
  case case6 => rename_i h; exact False.elim (Int.not_lt.mpr ok (failed _ _ h))
  case case7 =>
    rename_i p z i dep m fuel _ _ late _ tag q r next hr hc ih
    have hq : 0 ≤ q := by
      apply Int.not_lt.mp; intro neg; apply hr; simp only [r]; rw [dite_eq_left neg]; exact neg
    have er : r = bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f := dite_eq_right (by omega)
    have en : next = bump i := dite_eq_ite ..
    have hh := header_bounds b p z i f (Int.not_le.mp late) hq
    have hv := value_contained b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f hh.2.1 (by omega)
    obtain ⟨j, l, root, body, rest, cursor, count, cap⟩ := ih d hd deep (by rw [tally_length]; exact len)
      (by rw [tally_length]; exact space) (by omega) hz (chain_frame _ _ _ _ (fun j a _ => tally_other _ _ _ _ _ (by omega)) chain) ok
    rw [tally_count _ _ _ _ len] at count cap
    refine ⟨j + 1, l, root, .leaf (Int.not_le.mp late) hq (not_container hc) (by omega) ?_,
      rest_frame _ _ _ _ _ _ _ _ _ (fun j a _ => tally_other _ _ _ _ _ (by omega)) rest, cursor, by omega, by omega⟩
    rw [← en]; rw [← er]; exact body
  case case8 => exact False.elim (Int.not_lt.mpr ok (failed _ _ (by decide)))
  case case9 =>
    rename_i p z i dep m fuel _ _ late _ tag q r next hr hc hd' ih
    have hq : 0 ≤ q := by
      apply Int.not_lt.mp; intro neg; apply hr; simp only [r]; rw [dite_eq_left neg]; exact neg
    have er : r = bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f := dite_eq_right (by omega)
    have en : next = bump i := dite_eq_ite ..
    have hh := header_bounds b p z i f (Int.not_le.mp late) hq
    have hv := value_contained b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f hh.2.1 (by omega)
    rw [← er] at hv
    have hn := hv.2.2 (is_container hc)
    generalize hw : bson_checked_push_typed (bson_checked_tally_typed m tag (dep + 1) 0) dep z next = w at *
    have tl : (bson_checked_tally_typed m tag (dep + 1) 0).length = m.length := tally_length ..
    have le : w.length = m.length := by rw [← hw, push_length, tl]
    have same : ∀ j : Int, 8 ≤ j → j < 2 * d + 8 → bson_checked_field_typed w j = bson_checked_field_typed m j :=
      fun j a c => by rw [← hw, push_other _ _ _ _ _ (by omega), tally_other _ _ _ _ _ (by omega)]
    have up : bson_checked_field_typed w (2 * d + 8) = z := by
      rw [← hw, show (2 * (d : Int) + 8) = 6 + 2 * dep from by omega]; exact push_end _ _ _ _ (by omega) (by omega) (by omega)
    have nx : bson_checked_field_typed w (2 * d + 9) = next := by
      rw [← hw, show (2 * (d : Int) + 9) = 7 + 2 * dep from by omega]; exact push_next _ _ _ _ (by omega) (by omega) (by omega)
    have three : bson_checked_field_typed w 3 = bson_checked_field_typed m 3 + 1 := by rw [← hw, push_other _ _ _ _ _ (by omega),
        tally_count _ _ _ _ len]
    obtain ⟨j, l, root, body, ⟨j2, l2, e2, body2, rest⟩, cursor, count, cap⟩ := ih (d + 1) (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega) ⟨by rw [up]; omega, by rw [up]; exact chain_frame _ _ _ _ same chain⟩ ok
    rw [three] at count cap
    rw [up] at body2 rest
    rw [nx, Int.sub_add_cancel, ← hd] at body2
    refine ⟨j + j2 + 1, l2, root, .nest (Int.not_le.mp late) hq (is_container hc) er (by omega) (by omega) hn.1 hn.2 body ?_,
      rest_frame _ _ _ _ _ _ _ _ _ same rest, cursor, by omega, by omega⟩
    rw [← en]; exact body2

private theorem header_nonneg {t : Int} (h : container t) : ¬ (!(((decide (t = 3)) || (decide (t = 4))) || (decide (t = 15)))) = true := by
  unfold container at h; grind

private theorem step_leaf (b m : List Int) (p z i dep f mx md fuel : Int) (hf : fuel ≥ 0) (more : 0 < fuel) (hp : p < z)
    (space : bson_checked_field_typed m 3 < mx) (hq : 0 ≤ bson_checked_header_typed b p z i f) (hc : ¬ container (bson_checked_load_typed b p))
    (hr : 0 ≤ bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f) :
    bson_checked_walk_typed b p z i dep f mx md m fuel hf = bson_checked_walk_typed b (bson_checked_value_typed b (bson_checked_load_typed b p)
        (bson_checked_header_typed b p z i f) z f) z (bump i) dep f mx md
      (bson_checked_tally_typed m (bson_checked_load_typed b p) dep (if bson_checked_load_typed b p = 5 then bson_checked_int32_typed b (bson_checked_header_typed b p z i f) else 0)) (fuel - 1) (by omega) := by
  rw [bson_checked_walk_typed, dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega)]
  dsimp only
  have e : (if _h : bson_checked_header_typed b p z i f < 0 then bson_checked_header_typed b p z i f else bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f) =
      bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f := dite_eq_right (by omega)
  rw [e, dite_eq_right (by omega), dite_eq_left (by unfold container at hc; grind)]
  rfl

private theorem step_nest (b m : List Int) (p z i dep f mx md fuel : Int) (hf : fuel ≥ 0) (more : 0 < fuel) (hp : p < z)
    (space : bson_checked_field_typed m 3 < mx) (hq : 0 ≤ bson_checked_header_typed b p z i f) (hc : container (bson_checked_load_typed b p))
        (hd : dep < md)
    (hr : 0 ≤ bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f) :
    let r := bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f
    bson_checked_walk_typed b p z i dep f mx md m fuel hf = bson_checked_walk_typed b (r + 4) (r + bson_checked_int32_typed b r - 1)
        (if bson_checked_load_typed b p = 4 then 0 else -1) (dep + 1) f mx md
      (bson_checked_push_typed (bson_checked_tally_typed m (bson_checked_load_typed b p) (dep + 1) 0) dep z (bump i)) (fuel - 1) (by omega) := by
  dsimp only
  rw [bson_checked_walk_typed, dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega)]
  dsimp only
  have e : (if _h : bson_checked_header_typed b p z i f < 0 then bson_checked_header_typed b p z i f else bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f) =
      bson_checked_value_typed b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f := dite_eq_right (by omega)
  rw [e, dite_eq_right (by omega), dite_eq_right (header_nonneg hc), dite_eq_right (by omega)]
  rfl

private theorem step_pop (b m : List Int) (z i dep f mx md fuel : Int) (hf : fuel ≥ 0) (more : 0 < fuel)
    (zero : bson_checked_load_typed b z = 0) (hd : 1 < dep) :
    bson_checked_walk_typed b z z i dep f mx md m fuel hf = bson_checked_walk_typed b (z + 1) (bson_checked_field_typed m (4 + 2 * dep))
        (bson_checked_field_typed m (5 + 2 * dep)) (dep - 1) f mx md m
      (fuel - 1) (by omega) := by
  rw [bson_checked_walk_typed, dite_eq_right (by omega), dite_eq_left (by omega), dite_eq_right (by rw [zero]; decide), dite_eq_right (by omega)]

private theorem step_stop (b m : List Int) (z i f mx md fuel : Int) (hf : fuel ≥ 0) (more : 0 < fuel) (zero : bson_checked_load_typed b z = 0) :
    bson_checked_walk_typed b z z i 1 f mx md m fuel hf = bson_checked_store_typed m 0 (z + 1) := by
  rw [bson_checked_walk_typed, dite_eq_right (by omega), dite_eq_left (by omega), dite_eq_right (by rw [zero]; decide), dite_eq_left (by omega)]

private theorem body_run {b : List Int} {f md p z i dep k : Int} (body : Body b f md p z i dep k) :
    ∀ (m : List Int) (mx fuel : Int) (hf : fuel ≥ 0), 8 ≤ m.length → 6 + 2 * md ≤ m.length → 1 ≤ dep → dep ≤ md →
    bson_checked_field_typed m 3 + k ≤ mx → z - p < fuel → ∃ (n : List Int) (left e : Int) (hl : left ≥ 0),
      bson_checked_walk_typed b p z i dep f mx md m fuel hf = bson_checked_walk_typed b z z e dep f mx md n left hl ∧ n.length = m.length ∧
      (∀ j : Int, j < 3 ∨ 8 ≤ j → j < 6 + 2 * dep →
          bson_checked_field_typed n j = bson_checked_field_typed m j) ∧ bson_checked_field_typed n 3 = bson_checked_field_typed m 3 + k ∧
      0 < left ∧ fuel - left ≤ z - p := by
  induction body with
  | stop zero => exact fun m mx fuel hf _ _ _ _ _ _ => ⟨m, fuel, _, hf, rfl, rfl, fun _ _ _ => rfl, by omega, by omega, by omega⟩
  | @leaf p z i dep k hp hq hc hr body ih =>
    intro m mx fuel hf len space lo hi cap more
    have hb := body_le body
    have hh := header_bounds b p z i f hp hq
    have hv := value_contained b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f hh.2.1 hr
    rw [step_leaf b m p z i dep f mx md fuel hf (by omega) hp (by omega) hq hc hr]
    generalize (if bson_checked_load_typed b p = 5 then bson_checked_int32_typed b (bson_checked_header_typed b p z i f) else 0) = w
    obtain ⟨n, left, e, hl, eq, len2, same, count, pos, used⟩ := ih (bson_checked_tally_typed m (bson_checked_load_typed b p) dep w) mx (fuel - 1)
      (by omega) (by rw [tally_length]; exact len) (by rw [tally_length]; exact space) lo hi (by rw [tally_count _ _ _ _ len]; omega) (by omega)
    refine ⟨n, left, e, hl, eq, len2.trans (tally_length ..), ?_, ?_, pos, by omega⟩
    · exact fun j a c => (same j a c).trans (tally_other _ _ _ _ _ (by omega))
    · rw [count, tally_count _ _ _ _ len]; omega
  | @nest p z i dep r j k hp hq hc er hr hd h5 hn child body ih ih2 =>
    intro m mx fuel hf len space lo hi cap more
    have hb := body_le body
    have hj := body_le child
    have hh := header_bounds b p z i f hp hq
    have hv := value_contained b (bson_checked_load_typed b p) (bson_checked_header_typed b p z i f) z f hh.2.1 (er ▸ hr)
    rw [← er] at hv
    rw [step_nest b m p z i dep f mx md fuel hf (by omega) hp (by omega) hq hc hd (er ▸ hr)]
    simp only [← er]
    have tl : (bson_checked_tally_typed m (bson_checked_load_typed b p) (dep + 1) 0).length = m.length := tally_length ..
    have three : bson_checked_field_typed (bson_checked_push_typed (bson_checked_tally_typed m (bson_checked_load_typed b p)
        (dep + 1) 0) dep z (bump i)) 3 = bson_checked_field_typed m 3 + 1 := by
      rw [push_other _ _ _ _ _ (by omega), tally_count _ _ _ _ len]
    have up : bson_checked_field_typed (bson_checked_push_typed (bson_checked_tally_typed m (bson_checked_load_typed b p)
        (dep + 1) 0) dep z (bump i)) (6 + 2 * dep) = z :=
      push_end _ _ _ _ (by omega) (by omega) (by omega)
    have nx : bson_checked_field_typed (bson_checked_push_typed (bson_checked_tally_typed m (bson_checked_load_typed b p)
        (dep + 1) 0) dep z (bump i)) (7 + 2 * dep) = bump i :=
      push_next _ _ _ _ (by omega) (by omega) (by omega)
    have old : ∀ j : Int, j < 3 ∨ 8 ≤ j → j < 6 + 2 * dep →
        bson_checked_field_typed (bson_checked_push_typed (bson_checked_tally_typed m (bson_checked_load_typed b p)
            (dep + 1) 0) dep z (bump i)) j = bson_checked_field_typed m j :=
      fun j a c => by rw [push_other _ _ _ _ _ (by omega), tally_other _ _ _ _ _ (by omega)]
    have wl : (bson_checked_push_typed (bson_checked_tally_typed m (bson_checked_load_typed b p) (dep + 1) 0) dep z (bump i)).length = m.length :=
      (push_length ..).trans tl
    generalize bson_checked_push_typed (bson_checked_tally_typed m (bson_checked_load_typed b p) (dep + 1) 0) dep z (bump i) = w at *
    obtain ⟨n, left, e, hl, eq, len2, same, count, pos, used⟩ := ih w mx (fuel - 1) (by omega) (by omega) (by omega) (by omega) (by omega)
      (by omega) (by omega)
    rw [eq, step_pop b n _ e (dep + 1) f mx md left hl pos hj.2.2 (by omega)]
    rw [show 4 + 2 * (dep + 1) = 6 + 2 * dep from by omega, show 5 + 2 * (dep + 1) = 7 + 2 * dep from by omega,
      same _ (by omega) (by omega), same _ (by omega) (by omega), up, nx]
    simp only [Int.sub_add_cancel, Int.add_sub_cancel]
    obtain ⟨n2, left2, e2, hl2, eq2, len3, same2, count2, pos2, used2⟩ := ih2 n mx (left - 1) (by omega) (by omega) (by omega) (by omega)
      (by omega) (by omega) (by omega)
    refine ⟨n2, left2, e2, hl2, eq2, by omega, ?_, by omega, pos2, by omega⟩
    exact fun j a c => by rw [same2 j a c, same j a (by omega), old j a c]

private theorem record_slots (m : List Int) (len : 8 ≤ m.length) (rc a c d e g h i : Int) :
    let r := bson_checked_record_typed m rc a c d e g h i
    r.length = m.length ∧ bson_checked_field_typed r 0 = rc ∧ bson_checked_field_typed r 1 = a ∧ bson_checked_field_typed r 2 = c ∧
        bson_checked_field_typed r 3 = d ∧
    bson_checked_field_typed r 4 = e ∧ bson_checked_field_typed r 5 = g ∧ bson_checked_field_typed r 6 = h ∧ bson_checked_field_typed r 7 = i := by
  simp only [bson_checked_record_typed]
  refine ⟨by simp only [put_length], ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;>
    (repeat rw [slot_other _ _ _ _ (by omega)]) <;>
    exact slot_same _ _ _ (by (try simp only [put_length]); omega) (by omega) (by (try simp only [put_length]); omega)

private theorem walk_length (b m : List Int) (p z i dep f mx md fuel : Int) (hf : fuel ≥ 0) :
    (bson_checked_walk_typed b p z i dep f mx md m fuel hf).length = m.length := by
  fun_induction bson_checked_walk_typed b p z i dep f mx md m fuel hf <;>
    simp_all +zetaDelta only [put_length, push_length, tally_length]

-- One complete document of k elements in b[p, q), within the byte cap and the slice end.
def Document (b : List Int) (f md cap e p q k : Int) : Prop :=
  5 ≤ bson_checked_int32_typed b p ∧ bson_checked_int32_typed b p ≤ cap ∧ q = p + bson_checked_int32_typed b p ∧ q ≤ e ∧ Body b f md (p + 4) (q - 1)
      (-1) 1 k

-- Acceptance is exactly the grammar plus the element budget, and the commit is exact.
theorem document_exact (b m : List Int) (off p e f cap mx md : Int) (len : 8 ≤ m.length) (space : 6 + 2 * md ≤ m.length)
    (deep : 1 ≤ md) (hp : 0 ≤ p) (budget : bson_checked_field_typed m 3 ≤ mx) :
    let r := bson_checked_document_typed b off p e f cap mx md m
    (0 ≤ bson_checked_field_typed r 0 ↔ ∃ q k, Document b f md cap e p q k ∧ bson_checked_field_typed m 3 + k ≤ mx) ∧
    ∀ q k, Document b f md cap e p q k → bson_checked_field_typed m 3 + k ≤ mx →
      bson_checked_field_typed r 0 = 0 ∧ bson_checked_field_typed r 1 = bson_checked_field_typed m 1 + 1 ∧ bson_checked_field_typed r 2 = q - off ∧
          bson_checked_field_typed r 3 = bson_checked_field_typed m 3 + k := by
  have se := size_exact b p e cap
  dsimp only at se
  unfold bson_checked_document_typed
  dsimp only
  by_cases neg : (bson_checked_size_typed b p e cap) < 0
  · rw [dite_eq_left neg]
    have no : ∀ q k, ¬ Document b f md cap e p q k := by
      rintro q k ⟨a, c, d, g, _⟩
      have := se.1.mpr ⟨a, c, by omega⟩
      omega
    exact ⟨⟨fun h => absurd h (Int.not_le.mpr (failed _ _ neg)), fun ⟨q, k, h, _⟩ => absurd h (no q k)⟩,
      fun q k h => absurd h (no q k)⟩
  rw [dite_eq_right neg]
  have en := se.2 (by omega)
  have sz := se.1.mp (by omega)
  generalize hw : bson_checked_store_typed m 4 (if _h : bson_checked_field_typed m 4 < 1 then 1 else bson_checked_field_typed m 4) = w
  have wl : w.length = m.length := by rw [← hw, put_length]
  have ws : ∀ j : Int, j ≠ 4 → bson_checked_field_typed w j = bson_checked_field_typed m j := fun j a => by rw [← hw, slot_other _ _ _ _ (by omega)]
  have full : ∀ q k, Document b f md cap e p q k → bson_checked_field_typed m 3 + k ≤ mx →
      ∃ a : List Int, bson_checked_walk_typed b (p + 4) (p + (bson_checked_size_typed b p e cap) - 1)
          (-1) 1 f mx md w (bson_checked_size_typed b p e cap)
              (by omega) = bson_checked_store_typed a 0 (p + (bson_checked_size_typed b p e cap)) ∧ a.length = m.length ∧
        q = p + (bson_checked_size_typed b p e cap) ∧ bson_checked_field_typed a 3 = bson_checked_field_typed m 3 + k := by
    rintro q k ⟨a, c, d, g, body⟩ cap'
    rw [d, ← en] at body
    obtain ⟨a, left, i, hl, eq, al, _, count, pos, _⟩ := body_run body w mx (bson_checked_size_typed b p e cap) (by omega) (by omega) (by omega)
        (by omega) deep
      (by rw [ws _ (by omega)]; omega) (by omega)
    refine ⟨a, ?_, by omega, by omega, by rw [count, ws _ (by omega)]⟩
    rw [eq, step_stop _ _ _ _ _ _ _ _ hl pos (body_le body).2.2, Int.sub_add_cancel]
  constructor
  · constructor
    · intro h
      by_cases bad : bson_checked_field_typed (bson_checked_walk_typed b (p + 4) (p + (bson_checked_size_typed b p e cap) - 1)
          (-1) 1 f mx md w (bson_checked_size_typed b p e cap) (by omega)) 0 < 0
      · rw [dite_eq_left bad, (record_slots _ (by rw [walk_length]; omega) ..).2.1] at h
        omega
      · obtain ⟨j, l, root, body, ⟨l0, r0⟩, _, _, c⟩ := walk_sound b w (p + 4) (p + (bson_checked_size_typed b p e cap) - 1)
            (-1) f mx md (bson_checked_size_typed b p e cap) (by omega) 1 0 (by omega) deep
          (by omega) (by omega) (by omega) (by omega) trivial (Int.not_lt.mp bad)
        rw [ws _ (by omega)] at c
        exact ⟨p + (bson_checked_size_typed b p e cap), j, ⟨by omega, by omega, by rw [en], by omega, body⟩, by have := c budget; omega⟩
    · rintro ⟨q, k, h, c⟩
      obtain ⟨a, eq, al, hq, count⟩ := full q k h c
      rw [eq, slot_same _ _ _ (by omega) (by omega) (by omega), dite_eq_right (by omega), slot_other _ _ _ _ (by omega),
        slot_other _ _ _ _ (by omega), slot_same _ _ _ (by rw [put_length]; omega) (by omega) (by rw [put_length]; omega)]
      omega
  · intro q k h c
    obtain ⟨a, eq, al, hq, count⟩ := full q k h c
    rw [eq, slot_same _ _ _ (by omega) (by omega) (by omega), dite_eq_right (by omega)]
    refine ⟨?_, ?_, ?_, ?_⟩
    · rw [slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega), slot_same _ _ _ (by rw [put_length]; omega) (by omega)
          (by rw [put_length]; omega)]
    · rw [slot_other _ _ _ _ (by omega), slot_same _ _ _ (by simp only [put_length]; omega) (by omega) (by simp only [put_length]; omega)]
    · rw [slot_same _ _ _ (by simp only [put_length]; omega) (by omega) (by simp only [put_length]; omega), hq]
    · rw [slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega), count]

private theorem record_restores (a m : List Int) (len : 8 ≤ a.length) (v j : Int) (lo : 1 ≤ j) (hi : j ≤ 7) :
    bson_checked_field_typed (bson_checked_record_typed a v (bson_checked_field_typed m 1) (bson_checked_field_typed m 2)
        (bson_checked_field_typed m 3) (bson_checked_field_typed m 4) (bson_checked_field_typed m 5) (bson_checked_field_typed m 6)
            (bson_checked_field_typed m 7)) j = bson_checked_field_typed m j := by
  have h := record_slots a len v (bson_checked_field_typed m 1) (bson_checked_field_typed m 2) (bson_checked_field_typed m 3)
      (bson_checked_field_typed m 4) (bson_checked_field_typed m 5) (bson_checked_field_typed m 6) (bson_checked_field_typed m 7)
  dsimp only at h
  generalize bson_checked_record_typed a v (bson_checked_field_typed m 1) (bson_checked_field_typed m 2) (bson_checked_field_typed m 3)
      (bson_checked_field_typed m 4) (bson_checked_field_typed m 5) (bson_checked_field_typed m 6) (bson_checked_field_typed m 7) = r at h ⊢
  have e : j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 ∨ j = 6 ∨ j = 7 := by omega
  rcases e with rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> simp only [h]

private theorem document_length (b m : List Int) (off p e f cap mx md : Int) :
    (bson_checked_document_typed b off p e f cap mx md m).length = m.length := by
  unfold bson_checked_document_typed
  dsimp only
  by_cases neg : bson_checked_size_typed b p e cap < 0
  · rw [dite_eq_left neg]; exact put_length ..
  · rw [dite_eq_right neg]
    generalize (if _h : bson_checked_field_typed m 4 < 1 then 1 else bson_checked_field_typed m 4) = v
    have al : (bson_checked_walk_typed b (p + 4) (p + bson_checked_size_typed b p e cap - 1) (-1) 1 f mx md (bson_checked_store_typed m 4 v)
        (bson_checked_size_typed b p e cap) (by omega)).length = m.length :=
      (walk_length ..).trans (put_length ..)
    by_cases h : bson_checked_field_typed (bson_checked_walk_typed b (p + 4) (p + bson_checked_size_typed b p e cap - 1)
        (-1) 1 f mx md (bson_checked_store_typed m 4 v) (bson_checked_size_typed b p e cap) (by omega)) 0 < 0
    · rw [dite_eq_left h]; simp only [bson_checked_record_typed, put_length]; exact al
    · rw [dite_eq_right h]; simp only [put_length]; exact al

-- A rejected document changes nothing in the record but the status, whatever it counted before failing.
theorem document_rollback (b m : List Int) (off p e f cap mx md : Int) (len : 8 ≤ m.length)
    (bad : bson_checked_field_typed (bson_checked_document_typed b off p e f cap mx md m) 0 < 0) :
    ∀ j : Int, 1 ≤ j → j ≤ 7 → bson_checked_field_typed (bson_checked_document_typed b off p e f cap mx md m) j = bson_checked_field_typed m j := by
  intro j lo hi
  unfold bson_checked_document_typed at bad ⊢
  dsimp only at bad ⊢
  by_cases neg : bson_checked_size_typed b p e cap < 0
  · rw [dite_eq_left neg]; exact slot_other _ _ _ _ (by omega)
  · rw [dite_eq_right neg] at bad ⊢
    generalize (if _h : bson_checked_field_typed m 4 < 1 then 1 else bson_checked_field_typed m 4) = v at bad ⊢
    have al : (bson_checked_walk_typed b (p + 4) (p + bson_checked_size_typed b p e cap - 1) (-1) 1 f mx md (bson_checked_store_typed m 4 v)
        (bson_checked_size_typed b p e cap) (by omega)).length = m.length :=
      (walk_length ..).trans (put_length ..)
    generalize bson_checked_walk_typed b (p + 4) (p + bson_checked_size_typed b p e cap - 1) (-1) 1 f mx md (bson_checked_store_typed m 4 v)
        (bson_checked_size_typed b p e cap) (by omega) = a at al bad ⊢
    by_cases h : bson_checked_field_typed a 0 < 0
    · rw [dite_eq_left h, record_restores a m (by omega) (bson_checked_field_typed a 0) j lo hi]
    · rw [dite_eq_right h, slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega), slot_same _ _ _ (by omega) (by omega) (by omega)] at bad
      omega

-- The stream consumes the longest run of complete valid documents. It stops early only at a document boundary,
-- and only because the document cap is reached or no valid document within the element budget starts there.
inductive Prefix (b : List Int) (off e f cap mx mdocs md : Int) : Int → Int → Int → Int → Int → Int → Int → Prop where
  | done {d k} : Prefix b off e f cap mx mdocs md e d k 0 d (e - off) k
  | stop {p d k rc} : p < e → rc < 0 → (mdocs ≤ d ∨ ¬ ∃ q j, Document b f md cap e p q j ∧ k + j ≤ mx) →
      Prefix b off e f cap mx mdocs md p d k rc d (p - off) k
  | commit {p q d k j rc d2 used k2} : d < mdocs → Document b f md cap e p q j → k + j ≤ mx →
      Prefix b off e f cap mx mdocs md q (d + 1) (k + j) rc d2 used k2 → Prefix b off e f cap mx mdocs md p d k rc d2 used k2

private theorem stream_exact (b m : List Int) (off p e f cap mx mdocs md fuel : Int) (hf : fuel ≥ 0) (len : 8 ≤ m.length)
    (space : 6 + 2 * md ≤ m.length) (deep : 1 ≤ md) (hp : 0 ≤ p) (he : p ≤ e) (more : e - p ≤ fuel)
    (rc : bson_checked_field_typed m 0 = 0) (used : bson_checked_field_typed m 2 = p - off) (budget : bson_checked_field_typed m 3 ≤ mx) :
    let r := bson_checked_stream_typed b off p e f cap mdocs mx md m fuel hf
    Prefix b off e f cap mx mdocs md p (bson_checked_field_typed m 1) (bson_checked_field_typed m 3) (bson_checked_field_typed r 0)
        (bson_checked_field_typed r 1) (bson_checked_field_typed r 2) (bson_checked_field_typed r 3) ∧ r.length = m.length := by
  dsimp only
  fun_induction bson_checked_stream_typed b off p e f cap mdocs mx md m fuel hf
  case case1 =>
    rename_i h
    rw [rc, used, Int.le_antisymm he h]
    exact ⟨.done, rfl⟩
  case case2 =>
    rename_i h cap'
    rw [slot_same _ _ _ len (by omega) (by omega), slot_other _ _ _ _ (by omega), slot_other _ _ _ _ (by omega),
      slot_other _ _ _ _ (by omega), used]
    exact ⟨.stop (by omega) (by decide) (.inl cap'), put_length ..⟩
  case case3 => omega
  case case4 =>
    rename_i p m fuel _ h cap' _ a st bad
    have ex := document_exact b m off p e f cap mx md len space deep hp budget
    have rb := document_rollback b m off p e f cap mx md len bad
    dsimp only at ex
    rw [show bson_checked_document_typed b off p e f cap mx md m = a from rfl] at ex
    rw [show bson_checked_field_typed a 1 = bson_checked_field_typed m 1 from rb 1 (by omega) (by omega),
        show bson_checked_field_typed a 2 = bson_checked_field_typed m 2 from rb 2 (by omega) (by omega),
      show bson_checked_field_typed a 3 = bson_checked_field_typed m 3 from rb 3 (by omega) (by omega), used]
    exact ⟨.stop (by omega) bad (.inr (fun h => by have := ex.1.mpr h; omega)), document_length ..⟩
  case case5 =>
    rename_i p m fuel _ h cap' _ a st q ok ih
    have ex := document_exact b m off p e f cap mx md len space deep hp budget
    dsimp only at ex
    rw [show bson_checked_document_typed b off p e f cap mx md m = a from rfl] at ex
    obtain ⟨r, k, doc, c⟩ := ex.1.mp (by omega)
    obtain ⟨h0, h1, h2, h3⟩ := ex.2 r k doc c
    have al : a.length = m.length := document_length ..
    have eq : off + q = r := by show off + bson_checked_field_typed a 2 = r; omega
    have hr := doc.2.2
    have h5 := doc.1
    obtain ⟨tail, tl⟩ := ih (by omega) (by omega) (by omega) (by omega) (by omega) h0 (by omega) (by omega)
    refine ⟨.commit (by omega) doc c ?_, tl.trans al⟩
    rw [← h1, ← h3, ← eq]
    exact tail

def Arguments (n off e f cap mdocs mx md : Int) : Prop :=
  0 ≤ off ∧ off ≤ e ∧ e ≤ n ∧ 0 ≤ f ∧ f ≤ 31 ∧ 0 ≤ cap ∧ 0 ≤ mdocs ∧ 0 ≤ mx ∧ 1 ≤ md ∧ md ≤ 1024

private theorem slots_exact (md : Int) : bson_checked_slots_typed md = if 1 ≤ md ∧ md ≤ 1024 then 6 + 2 * md else -1 := by
  simp only [bson_checked_slots_typed, bson_checked_between_typed]
  grind

private theorem valid_exact (n off e f cap mdocs mx : Int) : bson_checked_valid_p_typed n off e f cap mdocs mx = true ↔
    0 ≤ off ∧ off ≤ e ∧ e ≤ n ∧ 0 ≤ f ∧ f ≤ 31 ∧ 0 ≤ cap ∧ 0 ≤ mdocs ∧ 0 ≤ mx := by
  simp [and_assoc]

-- Any caller-owned record of sufficient size, whatever it held, reports exactly that prefix.
theorem validate_into_exact (b m : List Int) (off e f cap mdocs mx md : Int) (args : Arguments b.length off e f cap mdocs mx md)
    (space : 6 + 2 * md ≤ m.length) :
    let r := bson_checked_bson_validate_into_typed b off e f cap mdocs mx md m
    Prefix b off e f cap mx mdocs md off 0 0 (bson_checked_field_typed r 0) (bson_checked_field_typed r 1) (bson_checked_field_typed r 2)
        (bson_checked_field_typed r 3) ∧ r.length = m.length := by
  unfold Arguments at args
  dsimp only
  unfold bson_checked_bson_validate_into_typed
  dsimp only
  have len : 8 ≤ m.length := by omega
  have v := (valid_exact b.length off e f cap mdocs mx).mpr (by omega)
  have s := (slots_exact md).trans (ite_eq_left (by omega))
  rw [dite_eq_right (by simp only [aI64VecLenTyped, Int.ofNat_eq_natCast]; omega), dite_eq_right (by rw [s]; simp only [aI64VecLenTyped, aU8VecLenTyped, Int.ofNat_eq_natCast, v]; grind)]
  obtain ⟨rl, h0, h1, h2, h3, _⟩ := record_slots m len 0 0 0 0 0 0 0 0
  obtain ⟨z, hz⟩ : ∃ z, bson_checked_record_typed m 0 0 0 0 0 0 0 0 = z := ⟨_, rfl⟩
  rw [hz] at rl h0 h1 h2 h3 ⊢
  have := stream_exact b z off off e f cap mx mdocs md (e - off) (by omega) (by omega)
    (by omega) (by omega) (by omega) (by omega) (by omega) h0 (by omega) (by omega)
  dsimp only at this
  rw [h1, h3] at this
  exact ⟨this.1, this.2.trans rl⟩

-- Every argument outside its domain clears a full record.
theorem invalid_arguments (b m : List Int) (off e f cap mdocs mx md : Int) (len : 8 ≤ m.length)
    (bad : ¬ Arguments b.length off e f cap mdocs mx md ∨ (m.length : Int) < 6 + 2 * md) :
    bson_checked_bson_validate_into_typed b off e f cap mdocs mx md m = bson_checked_record_typed m (-1) 0 0 0 0 0 0 0 := by
  unfold bson_checked_bson_validate_into_typed
  dsimp only
  rw [dite_eq_right (by simp only [aI64VecLenTyped, Int.ofNat_eq_natCast]; omega)]
  rw [dite_eq_left (by
    have v := valid_exact b.length off e f cap mdocs mx
    rw [slots_exact]
    simp only [aI64VecLenTyped, aU8VecLenTyped, Int.ofNat_eq_natCast]
    unfold Arguments at bad
    grind)]

private theorem record_eight (m : List Int) (len : m.length = 8) (rc a c d e g h i : Int) :
    bson_checked_record_typed m rc a c d e g h i = [rc, a, c, d, e, g, h, i] := by
  cases m with | nil => simp at len | cons _ m =>
  cases m with | nil => simp at len | cons _ m =>
  cases m with | nil => simp at len | cons _ m =>
  cases m with | nil => simp at len | cons _ m =>
  cases m with | nil => simp at len | cons _ m =>
  cases m with | nil => simp at len | cons _ m =>
  cases m with | nil => simp at len | cons _ m =>
  cases m with | nil => simp at len | cons _ m =>
  cases m with | nil => simp [bson_checked_record_typed, put_eq] | cons => simp at len

-- The one-shot form returns a separate record of exactly eight slots with the same contents.
theorem validate_fresh (b : List Int) (off e f cap mdocs mx md : Int) :
    let r := bson_checked_bson_validate_typed b off e f cap mdocs mx md
    let w := bson_checked_bson_validate_into_typed b off e f cap mdocs mx md (bson_checked_bson_meta_new_typed md)
    r = [bson_checked_field_typed w 0, bson_checked_field_typed w 1, bson_checked_field_typed w 2, bson_checked_field_typed w 3,
        bson_checked_field_typed w 4, bson_checked_field_typed w 5, bson_checked_field_typed w 6, bson_checked_field_typed w 7] := by
  dsimp only
  unfold bson_checked_bson_validate_typed
  dsimp only
  rw [record_eight (aI64VecMakeTyped 8 0) (by decide +kernel)]

theorem meta_new_exact (md : Int) :
    bson_checked_bson_meta_new_typed md = List.replicate (if 1 ≤ md ∧ md ≤ 1024 then 6 + 2 * md else 8).toNat 0 := by
  unfold bson_checked_bson_meta_new_typed
  dsimp only
  rw [slots_exact]
  by_cases h : 1 ≤ md ∧ md ≤ 1024
  · rw [ite_eq_left h, ite_eq_left h, dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega), aI64VecMakeTyped,
        ite_eq_right (by omega)]
  · rw [ite_eq_right h, ite_eq_right h]; rfl

-- A slice has one parse, so an element count is well defined.
private theorem body_count {b : List Int} {f md p z i d j k : Int} (x : Body b f md p z i d j) (y : Body b f md p z i d k) : j = k := by
  induction x generalizing k with
  | stop => cases y <;> omega
  | leaf _ _ c _ _ ih =>
    cases y with
    | stop => omega
    | leaf _ _ _ _ t => rw [ih t]
    | nest _ _ g => exact absurd g c
  | nest _ _ c er _ _ _ _ _ _ ih ih2 =>
    cases y with
    | stop => omega
    | leaf _ _ g => exact absurd c g
    | nest _ _ _ er2 _ _ _ _ s t => rw [← er] at er2; subst er2; rw [ih s, ih2 t]

-- One document that fills a slice is accepted with its exact counts.
private theorem single_document (b m : List Int) (off e f cap mdocs mx md k : Int) (args : Arguments b.length off e f cap mdocs mx md)
    (space : 6 + 2 * md ≤ m.length) (one : 1 ≤ mdocs) (budget : k ≤ mx) (doc : Document b f md cap e off e k) :
    let r := bson_checked_bson_validate_into_typed b off e f cap mdocs mx md m
    bson_checked_field_typed r 0 = 0 ∧ bson_checked_field_typed r 1 = 1 ∧ bson_checked_field_typed r 2 = e - off ∧
        bson_checked_field_typed r 3 = k := by
  have a := (validate_into_exact b m off e f cap mdocs mx md args space).1
  dsimp only at *
  have b5 := doc.1
  have be := doc.2.2.1
  generalize bson_checked_field_typed (bson_checked_bson_validate_into_typed b off e f cap mdocs mx md m) 0 = r0 at *
  generalize bson_checked_field_typed (bson_checked_bson_validate_into_typed b off e f cap mdocs mx md m) 1 = r1 at *
  generalize bson_checked_field_typed (bson_checked_bson_validate_into_typed b off e f cap mdocs mx md m) 2 = r2 at *
  generalize bson_checked_field_typed (bson_checked_bson_validate_into_typed b off e f cap mdocs mx md m) 3 = r3 at *
  cases a with
  | done => omega
  | stop _ _ why => exact False.elim (why.elim (by omega) (fun no => no ⟨e, k, doc, by omega⟩))
  | @commit _ q _ _ j _ _ _ _ _ other _ tail =>
    have eq : q = e := by have := other.2.2.1; omega
    subst eq
    have same : j = k := body_count other.2.2.2.2 doc.2.2.2.2
    cases tail with
    | done => omega
    | stop h => omega
    | commit _ h _ _ => have := h.2.2.1; have := h.2.2.2.1; have := h.1; omega

-- Obsolete types are refused exactly under policy bit 4, and unknown types under every policy.
theorem admitted_types (t f : Int) :
    (0 ≤ bson_checked_kind_typed t f ↔ (1 ≤ t ∧ t ≤ 19 ∨ t = 127 ∨ t = 255) ∧ (bson_checked_enabled_p_typed f 4 → t ≠ 6 ∧ t ≠ 12 ∧ t ≠ 14)) ∧
    (t = 6 ∨ t = 12 ∨ t = 14 → bson_checked_kind_typed t f = if bson_checked_enabled_p_typed f 4 then -10 else 0) := by
  simp only [bson_checked_kind_typed, bson_checked_deprecated_p_typed, bson_checked_between_typed]
  generalize bson_checked_enabled_p_typed f 4 = v
  grind

private theorem octet_inside (b : List Int) (i : Int) (lo : 0 ≤ i) (hi : i < b.length) :
    bson_checked_load_typed b i = b[i.toNat]?.getD 0 % 256 := by
  have k : ¬ i < 0 := by omega
  simp [lo, hi, k]

theorem boolean_exact (b : List Int) (p z f : Int) (lo : 0 ≤ p) (hi : z ≤ b.length) :
    bson_checked_value_typed b 8 p z f = if p < z then (if bson_checked_load_typed b p = 0 ∨ bson_checked_load_typed b p = 1 then p + 1 else -13) else -4 := by
  have r : p < z → 0 ≤ bson_checked_load_typed b p := fun h => by rw [octet_inside b p lo (by omega)]; omega
  unfold bson_checked_value_typed
  simp only [bson_checked_skip_typed, bson_checked_fixed_typed]
  generalize bson_checked_load_typed b p = v at *
  grind

private theorem low_bits : ∀ x : Fin 256, aFxAndInt (x.val : Int) 127 = (x.val : Int) % 128 := by decide +kernel

-- The biased exponent is taken from the wire arithmetically, independent of the masks in the codec.
theorem double_exact (b : List Int) (p z f : Int) (lo : 0 ≤ p) (hi : z ≤ b.length) :
    0 ≤ bson_checked_value_typed b 1 p z f ↔ p + 8 ≤ z ∧ (bson_checked_enabled_p_typed f 8 →
        bson_checked_load_typed b (p + 7) % 128 * 16 + bson_checked_load_typed b (p + 6) / 16 ≠ 2047) := by
  by_cases h : p + 8 ≤ z
  · have r7 : 0 ≤ bson_checked_load_typed b (p + 7) ∧ bson_checked_load_typed b (p + 7) < 256 := by rw [octet_inside b _ (by omega) (by omega)]; omega
    have r6 : 0 ≤ bson_checked_load_typed b (p + 6) ∧ bson_checked_load_typed b (p + 6) < 256 := by rw [octet_inside b _ (by omega) (by omega)]; omega
    have m := low_bits ⟨(bson_checked_load_typed b (p + 7)).toNat, by omega⟩
    simp only [Int.toNat_of_nonneg r7.1] at m
    unfold bson_checked_value_typed
    simp only [bson_checked_skip_typed, bson_checked_fixed_typed, bson_checked_nonfinite_p_typed, m]
    generalize bson_checked_load_typed b (p + 7) = x at *
    generalize bson_checked_load_typed b (p + 6) = y at *
    generalize bson_checked_enabled_p_typed f 8 = v
    grind
  · unfold bson_checked_value_typed
    simp only [bson_checked_skip_typed, bson_checked_fixed_typed]
    grind

theorem string_exact (b : List Int) (p z f : Int) (lo : 0 ≤ p) :
    let n := bson_checked_int32_typed b p
    let r := bson_checked_text_typed b p z f
    (0 ≤ r ↔ 1 ≤ n ∧ p + 4 + n ≤ z ∧ bson_checked_load_typed b (p + 3 + n) = 0 ∧ (bson_checked_enabled_p_typed f 1 →
        bson_checked_utf8_p_typed b (p + 4) (p + 3 + n))) ∧
    (0 ≤ r → r = p + 4 + n) := by
  simp only [bson_checked_text_typed]
  generalize bson_checked_int32_typed b p = n
  generalize bson_checked_load_typed b (p + 3 + n) = x
  generalize bson_checked_enabled_p_typed f 1 = v
  generalize bson_checked_utf8_p_typed b (p + 4) (p + 3 + n) = u
  grind

theorem binary_exact (b : List Int) (p z f : Int) (lo : 0 ≤ p) :
    let n := bson_checked_int32_typed b p
    let s := bson_checked_load_typed b (p + 4)
    let r := bson_checked_binary_typed b p z f
    (0 ≤ r ↔ 0 ≤ n ∧ p + 5 + n ≤ z ∧ ¬ (10 ≤ s ∧ s ≤ 127) ∧ (s = 3 ∨ s = 4 → n = 16) ∧
      (s = 2 → ¬ bson_checked_enabled_p_typed f 4 ∧ 4 ≤ n ∧ bson_checked_int32_typed b (p + 5) = n - 4)) ∧
    (0 ≤ r → r = p + 5 + n) := by
  simp only [bson_checked_binary_typed, bson_checked_between_typed]
  generalize bson_checked_int32_typed b p = n
  generalize bson_checked_int32_typed b (p + 5) = i
  generalize bson_checked_load_typed b (p + 4) = s
  generalize bson_checked_enabled_p_typed f 4 = v
  grind

private theorem nul_exact (b : List Int) (p e : Int) (h : p ≤ e) :
    let q := bson_checked_nul_typed b p e
    (∀ i, p ≤ i → i < q → bson_checked_load_typed b i ≠ 0) ∧ (q < e → bson_checked_load_typed b q = 0) := by
  fun_induction bson_checked_nul_typed b p e with
  | case1 => exact ⟨fun i _ _ => by omega, fun _ => by omega⟩
  | case2 _ _ z => exact ⟨fun i _ _ => by omega, fun _ => z⟩
  | case3 p _ n ih =>
    obtain ⟨a, c⟩ := ih (by omega)
    refine ⟨fun i lo hi => ?_, c⟩
    by_cases e : i = p
    · subst e; exact n
    · exact a i (by omega) hi

-- A key or regex part ends at its first NUL, strictly before the document terminator.
theorem cstring_sound (b : List Int) (p z f : Int) (h : p ≤ z) (ok : 0 ≤ bson_checked_cstring_typed b p z f) :
    let q := bson_checked_cstring_typed b p z f - 1
    p ≤ q ∧ q < z ∧ bson_checked_load_typed b q = 0 ∧ (∀ i, p ≤ i → i < q → bson_checked_load_typed b i ≠ 0) ∧ (bson_checked_enabled_p_typed f 1 →
        bson_checked_utf8_p_typed b p q) := by
  have a := nul_bounds b p z h
  have c := nul_exact b p z h
  dsimp only at c
  have key : bson_checked_nul_typed b p z < z ∧ (bson_checked_enabled_p_typed f 1 → bson_checked_utf8_p_typed b p (bson_checked_nul_typed b p z)) ∧
      bson_checked_cstring_typed b p z f = bson_checked_nul_typed b p z + 1 := by
    simp only [bson_checked_cstring_typed] at *
    generalize bson_checked_utf8_p_typed b p (bson_checked_nul_typed b p z) = u at *
    generalize bson_checked_enabled_p_typed f 1 = v at *
    generalize bson_checked_nul_typed b p z = q at *
    clear a c
    grind
  dsimp only
  rw [key.2.2, Int.add_sub_cancel]
  exact ⟨a.1, key.1, c.2 key.1, c.1, key.2.1⟩

-- Accepted options are distinct, sorted letters of ilmsux.
theorem options_sound (b : List Int) (p e last : Int) (ok : bson_checked_options_p_typed b p e last = true) :
    (∀ i, p ≤ i → i < e → last < bson_checked_load_typed b i ∧ bson_checked_load_typed b i ∈ [105, 108, 109, 115, 117, 120]) ∧
    ∀ i j, p ≤ i → i < j → j < e → bson_checked_load_typed b i < bson_checked_load_typed b j := by
  fun_induction bson_checked_options_p_typed b p e last with
  | case1 => exact ⟨fun _ _ _ => by omega, fun _ _ _ _ _ => by omega⟩
  | case2 p last _ c up one ih =>
    obtain ⟨a, d⟩ := ih ok
    have hc : c = bson_checked_load_typed b p := rfl
    constructor
    · intro i lo hi
      by_cases e : i = p
      · subst e; exact ⟨up, by simp only [hc] at one; simpa [or_assoc] using one⟩
      · have := a i (by omega) hi; exact ⟨by omega, this.2⟩
    · intro i j lo h hi
      by_cases e : i = p
      · subst e; exact (a j (by omega) hi).1
      · exact d i j (by omega) h hi
  | case3 => contradiction
  | case4 => contradiction

-- Independent decimal notation: quotient digits, then the units digit.
def digits (n : Nat) : List Int :=
  if n < 10 then [48 + (n : Int)] else digits (n / 10) ++ [48 + ((n % 10 : Nat) : Int)]
termination_by n

def slice (b : List Int) (p : Int) (n : Nat) : List Int := (List.range n).map fun (i : Nat) => bson_checked_load_typed b (p + i)

private theorem digits_pos (n : Nat) : 0 < (digits n).length := by
  rw [digits]; split <;> simp

-- An array key is accepted exactly when it is the decimal notation of the running index.
theorem index_exact (b : List Int) (p : Int) (len n : Nat) :
    bson_checked_index_p_typed b p (p + len) n = true ↔ slice b p len = digits n := by
  induction len generalizing n with
  | zero =>
    rw [bson_checked_index_p_typed, dite_eq_right (by omega)]
    have := digits_pos n
    constructor
    · intro h; contradiction
    · intro h; rw [← h] at this; simp [slice] at this
  | succ len ih =>
    have cut : slice b p (len + 1) = slice b p len ++ [bson_checked_load_typed b (p + len)] := by simp only [slice, List.range_succ, List.map_append,
        List.map_cons, List.map_nil]
    rw [bson_checked_index_p_typed, dite_eq_left (by omega), cut, digits, show p + ((len + 1 : Nat) : Int) - 1 = p + len from by omega,
      Int.fmod_eq_emod_of_nonneg _ (by decide), Int.fdiv_eq_ediv_of_nonneg _ (by decide)]
    by_cases small : n < 10
    · rw [ite_eq_left small]
      constructor
      · intro h
        split at h
        · rename_i unit
          rw [dite_eq_left (by omega)] at h
          have : len = 0 := by have := of_decide_eq_true h; omega
          subst this
          rw [unit]; simp [slice]; omega
        · contradiction
      · intro h
        have e : slice b p len = [] := List.eq_nil_of_length_eq_zero (by have := congrArg List.length h; simp at this; simp [this])
        rw [e, List.nil_append] at h
        have z : len = 0 := by simpa [slice] using congrArg List.length e
        rw [dite_eq_left (by have := List.cons.inj h; omega), dite_eq_left (by omega)]
        exact decide_eq_true (by omega)
    · rw [ite_eq_right small]
      constructor
      · intro h
        split at h
        · rename_i unit
          rw [dite_eq_right (by omega), show ((n : Int) / 10) = ((n / 10 : Nat) : Int) from by omega] at h
          rw [(ih (n / 10)).mp h, unit]; congr 1
        · contradiction
      · intro h
        obtain ⟨front, back⟩ := List.append_inj' h rfl
        rw [dite_eq_left (by have := List.cons.inj back; omega), dite_eq_right (by omega),
            show ((n : Int) / 10) = ((n / 10 : Nat) : Int) from by omega]
        exact (ih (n / 10)).mpr front

-- Unicode scalar values and their RFC 3629 octets, independent of the codec's byte ranges.
def scalar (c : Nat) : Prop := c < 0xD800 ∨ 0xE000 ≤ c ∧ c < 0x110000

def encode (c : Nat) : List Int :=
  if c < 0x80 then [(c : Int)] else if c < 0x800 then [192 + (c : Int) / 64, 128 + (c : Int) % 64]
  else if c < 0x10000 then [224 + (c : Int) / 4096, 128 + (c : Int) / 64 % 64, 128 + (c : Int) % 64]
  else [240 + (c : Int) / 262144, 128 + (c : Int) / 4096 % 64, 128 + (c : Int) / 64 % 64, 128 + (c : Int) % 64]

-- The byte-range table accepts exactly the shortest encodings of scalar values.
theorem width_exact (a b c d : Int) :
    (0 < bson_checked_width_typed a b c d → ∃ n, scalar n ∧ encode n = [a, b, c, d].take (bson_checked_width_typed a b c d).toNat) ∧
    ∀ n k, scalar n → encode n = [a, b, c, d].take k → bson_checked_width_typed a b c d = (encode n).length := by
  have table : bson_checked_width_typed a b c d =
    if 0 ≤ a ∧ a ≤ 127 then 1 else if 194 ≤ a ∧ a ≤ 223 ∧ 128 ≤ b ∧ b ≤ 191 then 2
    else if 224 ≤ a ∧ a ≤ 239 ∧ 128 ≤ b ∧ b ≤ 191 ∧ (a = 224 → 160 ≤ b) ∧ (a = 237 → b ≤ 159) ∧ 128 ≤ c ∧ c ≤ 191 then 3
    else if 240 ≤ a ∧ a ≤ 244 ∧ 128 ≤ b ∧ b ≤ 191 ∧ (a = 240 → 144 ≤ b) ∧ (a = 244 → b ≤ 143) ∧ 128 ≤ c ∧ c ≤ 191 ∧ 128 ≤ d ∧ d ≤ 191 then 4
    else 0 := by
    simp only [bson_checked_width_typed, bson_checked_between_typed]
    grind
  rw [table]
  constructor
  · intro ok
    split
    · refine ⟨a.toNat, by unfold scalar; omega, ?_⟩
      rw [encode, ite_eq_left (by omega)]; simp; omega
    split
    · refine ⟨((a - 192) * 64 + (b - 128)).toNat, by unfold scalar; omega, ?_⟩
      rw [encode, ite_eq_right (by omega), ite_eq_left (by omega)]; simp; omega
    split
    · refine ⟨((a - 224) * 4096 + (b - 128) * 64 + (c - 128)).toNat, by unfold scalar; omega, ?_⟩
      rw [encode, ite_eq_right (by omega), ite_eq_right (by omega), ite_eq_left (by omega)]; simp; omega
    split
    · refine ⟨((a - 240) * 262144 + (b - 128) * 4096 + (c - 128) * 64 + (d - 128)).toNat, by unfold scalar; omega, ?_⟩
      rw [encode, ite_eq_right (by omega), ite_eq_right (by omega), ite_eq_right (by omega)]; simp; omega
    · omega
  · intro n k s e
    unfold scalar at s
    rw [encode] at e ⊢
    have few : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ 4 ≤ k := by omega
    have all : 4 ≤ k → [a, b, c, d].take k = [a, b, c, d] := fun h => List.take_of_length_le h
    by_cases h1 : n < 0x80
    · rw [ite_eq_left h1] at e ⊢
      rcases few with rfl | rfl | rfl | rfl | h <;> simp_all <;> omega
    rw [ite_eq_right h1] at e ⊢
    by_cases h2 : n < 0x800
    · rw [ite_eq_left h2] at e ⊢
      rcases few with rfl | rfl | rfl | rfl | h <;> simp_all <;> omega
    rw [ite_eq_right h2] at e ⊢
    by_cases h3 : n < 0x10000
    · rw [ite_eq_left h3] at e ⊢
      rcases few with rfl | rfl | rfl | rfl | h <;> simp_all <;> omega
    rw [ite_eq_right h3] at e ⊢
    rcases few with rfl | rfl | rfl | rfl | h <;> simp_all <;> omega

-- A span that is a sequence of encoded scalar values.
inductive Text (b : List Int) : Int → Int → Prop where
  | nil {p} : Text b p p
  | char {p e n} : scalar n → slice b p (encode n).length = encode n → Text b (p + (encode n).length) e → Text b p e

private theorem encode_length (n : Nat) : 1 ≤ (encode n).length ∧ (encode n).length ≤ 4 := by
  rw [encode]; split <;> (try split) <;> (try split) <;> simp

private theorem slice_four (b : List Int) (p : Int) (k : Nat) (h : k ≤ 4) :
    slice b p k = [bson_checked_load_typed b p, bson_checked_load_typed b (p + 1), bson_checked_load_typed b (p + 2),
        bson_checked_load_typed b (p + 3)].take k := by
  have few : k = 0 ∨ k = 1 ∨ k = 2 ∨ k = 3 ∨ k = 4 := by omega
  unfold slice
  generalize bson_checked_load_typed b = g
  rcases few with rfl | rfl | rfl | rfl | rfl <;> simp [List.range_succ]

private theorem text_le {b : List Int} {p e : Int} (h : Text b p e) : p ≤ e := by
  induction h with
  | nil => omega
  | char _ _ _ ih => omega

private theorem slice_get (b : List Int) (p : Int) (k i : Nat) (h : i < k) : (slice b p k)[i]?.getD 0 = bson_checked_load_typed b (p + i) := by
  unfold slice
  generalize bson_checked_load_typed b = g
  simp [h]

private theorem encode_tail (n i : Nat) (lo : 0 < i) (hi : i < (encode n).length) : 128 ≤ (encode n)[i]?.getD 0 := by
  have few : i = 1 ∨ i = 2 ∨ i = 3 := by have := encode_length n; omega
  rw [encode] at hi ⊢
  split at hi
  · simp at hi; omega
  split at hi
  · rw [ite_eq_right (by assumption), ite_eq_left (by assumption)]; rcases few with rfl | rfl | rfl <;> simp at hi ⊢ <;> omega
  split at hi
  · rw [ite_eq_right (by assumption), ite_eq_right (by assumption), ite_eq_left (by assumption)]
    rcases few with rfl | rfl | rfl <;> simp at hi ⊢ <;> omega
  · rw [ite_eq_right (by assumption), ite_eq_right (by assumption), ite_eq_right (by assumption)]
    rcases few with rfl | rfl | rfl <;> simp at hi ⊢ <;> omega

private theorem encoded_inside (b : List Int) (p e : Int) (n : Nat) (sl : slice b p (encode n).length = encode n) (h : p < e)
    (stop : bson_checked_load_typed b e < 128) : p + (encode n).length ≤ e := by
  apply Int.not_lt.mp
  intro over
  have a := encode_tail n (e - p).toNat (by omega) (by omega)
  rw [← sl, slice_get _ _ _ _ (by omega), show p + ((e - p).toNat : Int) = e from by omega] at a
  omega

private theorem text_step {b : List Int} {p e : Int} {n : Nat} (t : Text b p e) (sc : scalar n)
    (sl : slice b p (encode n).length = encode n) (h : p < e) : Text b (p + (encode n).length) e := by
  cases t with
  | nil => omega
  | @char _ _ k sk sm rest =>
    have x := width_exact (bson_checked_load_typed b p) (bson_checked_load_typed b (p + 1)) (bson_checked_load_typed b (p + 2))
        (bson_checked_load_typed b (p + 3))
    have a := x.2 n _ sc ((slice_four b p _ (encode_length n).2).symm.trans sl).symm
    have c := x.2 k _ sk ((slice_four b p _ (encode_length k).2).symm.trans sm).symm
    rw [show ((encode n).length : Int) = (encode k).length from by omega]
    exact rest

private theorem chars_exact (b : List Int) (p e left : Int) (hl : left ≥ 0) (h : p ≤ e) (enough : e - p ≤ left)
    (stop : bson_checked_load_typed b e < 128) :
    bson_checked_chars_p_typed b p e left hl = true ↔ Text b p e := by
  fun_induction bson_checked_chars_p_typed b p e left hl with
  | case1 p left _ done =>
    rw [Int.le_antisymm h done]; exact ⟨fun _ => .nil, fun _ => rfl⟩
  | case2 => omega
  | case3 p left _ more _ w pos ih =>
    obtain ⟨n, sc, en⟩ := (width_exact (bson_checked_load_typed b p) (bson_checked_load_typed b (p + 1)) (bson_checked_load_typed b (p + 2))
        (bson_checked_load_typed b (p + 3))).1 pos
    have wn := (width_exact (bson_checked_load_typed b p) (bson_checked_load_typed b (p + 1)) (bson_checked_load_typed b (p + 2))
        (bson_checked_load_typed b (p + 3))).2 n _ sc en
    have el := encode_length n
    have hw : w = (encode n).length := wn
    have sl : slice b p (encode n).length = encode n := by
      rw [slice_four b p _ el.2, show (encode n).length = w.toNat from by omega, en]
    have fit : p + w ≤ e := by rw [hw]; exact encoded_inside b p e n sl (by omega) stop
    rw [ih fit (by omega)]
    constructor
    · intro t; exact .char sc sl (hw ▸ t)
    · intro t; rw [hw]; exact text_step t sc sl (by omega)
  | case4 p left _ more _ w neg =>
    constructor
    · intro h; contradiction
    · intro t
      cases t with
      | nil => omega
      | @char _ _ n sc sl rest =>
        have el := encode_length n
        rw [slice_four b p _ el.2] at sl
        have := (width_exact (bson_checked_load_typed b p) (bson_checked_load_typed b (p + 1)) (bson_checked_load_typed b (p + 2))
            (bson_checked_load_typed b (p + 3))).2 n _ sc sl.symm
        exact absurd (show w > 0 by show bson_checked_width_typed _ _ _ _ > 0; omega) neg

-- The UTF-8 check accepts exactly the encoded scalar sequences on any span followed by a NUL or ASCII octet.
theorem utf8_exact (b : List Int) (p e : Int) (lo : 0 ≤ p) (h : p ≤ e) (hi : e ≤ b.length) (stop : bson_checked_load_typed b e < 128) :
    bson_checked_utf8_p_typed b p e = true ↔ Text b p e := by
  exact chars_exact b p e b.length (by omega) h (by omega) stop

-- Overwrite exactly the image's octets at a position.
def splice (out : List Int) (at_ : Int) (image : List Int) : List Int :=
  out.take at_.toNat ++ (image ++ out.drop (at_.toNat + image.length))

private theorem bytes_length (a : List Int) : (bytes a).length = a.length := List.length_map _

private theorem write_head (a b : List Int) (x v : Int) (lo : 0 ≤ v) (hi : v ≤ 255) :
    bson_checked_write_byte_typed (a ++ x :: b) a.length v = a ++ v :: b := by
  simp [lo, hi, show ¬ (a.length : Int) < 0 by omega, show (a.length : Int) < a.length + ((b.length : Int) + 1) by omega,
    List.set_append, Int.emod_eq_of_lt lo (show v < 256 by omega)]

private theorem load_head (a b : List Int) (x : Int) : bson_checked_load_typed (a ++ x :: b) a.length = aU8Wrap x := by
  simp [show ¬ (a.length : Int) < 0 by omega, show (a.length : Int) < a.length + ((b.length : Int) + 1) by omega,
    List.getElem?_append_right (Nat.le_refl a.length)]

private theorem copy_image (xs pre dst mid rest : List Int) (h : mid.length = xs.length) (hl : (xs.length : Int) ≥ 0) :
    bson_checked_copy_typed (pre ++ xs) (dst ++ (mid ++ rest)) dst.length pre.length xs.length hl = dst ++ (bytes xs ++ rest) := by
  induction xs generalizing pre dst mid with
  | nil => rw [bson_checked_copy_typed, dite_eq_left (by simp)]; simp [bytes, List.eq_nil_of_length_eq_zero h]
  | cons x xs ih =>
    cases mid with
    | nil => simp at h
    | cons y mid =>
      rw [bson_checked_copy_typed, dite_eq_right (by simp)]
      simp only [load_head, List.cons_append]
      rw [write_head _ _ _ _ (by simp only [aU8Wrap]; omega) (by simp only [aU8Wrap]; omega)]
      have := ih (pre ++ [x]) (dst ++ [aU8Wrap x]) mid (by simpa using h) (by omega)
      simpa only [bytes, List.map_cons, List.cons_append, List.append_assoc, List.nil_append, List.length_append, List.length_singleton,
        List.length_cons, List.length_nil, Nat.zero_add, Int.natCast_add, Int.natCast_one, Int.add_sub_cancel] using this

private theorem copy_whole (xs dst mid rest : List Int) (h : mid.length = xs.length) (hl : (xs.length : Int) ≥ 0) :
    bson_checked_copy_typed xs (dst ++ (mid ++ rest)) dst.length 0 xs.length hl = dst ++ (bytes xs ++ rest) :=
  copy_image xs [] dst mid rest h hl

private theorem word_image (a mid b : List Int) (v : Int) (h : mid.length = 4) :
    bson_checked_word_typed (a ++ (mid ++ b)) a.length v = a ++ (le32 v ++ b) := by
  match mid, h with
  | [x0, x1, x2, x3], _ =>
    simp only [bson_checked_word_typed, Int.fmod_eq_emod_of_nonneg _ (show (0 : Int) ≤ 256 by decide),
      Int.fdiv_eq_ediv_of_nonneg _ (show (0 : Int) ≤ 256 by decide), Int.fdiv_eq_ediv_of_nonneg _ (show (0 : Int) ≤ 65536 by decide),
      Int.fdiv_eq_ediv_of_nonneg _ (show (0 : Int) ≤ 16777216 by decide)]
    generalize h0 : v % 256 = v0
    generalize h1 : v / 256 % 256 = v1
    generalize h2 : v / 65536 % 256 = v2
    generalize h3 : v / 16777216 % 256 = v3
    have w0 := write_head a (x1 :: x2 :: x3 :: b) x0 v0 (by omega) (by omega)
    have w1 := write_head (a ++ [v0]) (x2 :: x3 :: b) x1 v1 (by omega) (by omega)
    have w2 := write_head (a ++ [v0, v1]) (x3 :: b) x2 v2 (by omega) (by omega)
    have w3 := write_head (a ++ [v0, v1, v2]) b x3 v3 (by omega) (by omega)
    simp only [List.length_append, List.length_cons, List.length_nil, List.append_assoc, List.cons_append, List.nil_append, Int.natCast_add,
      Nat.zero_add, Nat.reduceAdd, Int.natCast_one, Int.cast_ofNat_Int] at w0 w1 w2 w3
    simp only [List.cons_append, List.nil_append, w0, w1, w2, w3, le32, h0, h1, h2, h3]

private theorem open_image (a mid b key : List Int) (tag : Int) (h : mid.length = key.length + 2) (lo : 0 ≤ tag) (hi : tag ≤ 255) :
    bson_checked_open_typed (a ++ (mid ++ b)) a.length tag key = (a ++ (tag :: (bytes key ++ [0]))) ++ b := by
  match mid, h with
  | x :: rest, h =>
    have hr : rest.length = key.length + 1 := by simpa using h
    obtain ⟨m, y, e, hm⟩ : ∃ m y, rest = m ++ [y] ∧ m.length = key.length := by
      refine ⟨rest.dropLast, rest.getLast (by intro e; simp [e] at hr), (List.dropLast_concat_getLast _).symm, by simp [hr]⟩
    subst e
    have w := write_head a (m ++ [y] ++ b) x tag lo hi
    have c := copy_whole key (a ++ [tag]) m (y :: b) hm (by omega)
    have k := write_head (a ++ (tag :: bytes key)) b y 0 (by decide) (by decide)
    simp only [List.length_append, List.length_cons, List.length_nil, bytes_length, List.append_assoc, List.cons_append, List.nil_append,
      Int.natCast_add, Nat.zero_add, Int.natCast_one] at w c k
    simp only [bson_checked_open_typed, aU8VecLenTyped, Int.ofNat_eq_natCast, List.append_assoc, List.cons_append, List.nil_append]
    rw [w, c, show (a.length : Int) + 1 + key.length = a.length + (key.length + 1) from by omega, k]

private theorem carve (out : List Int) (wp n : Int) (lo : 0 ≤ wp) (hn : 0 ≤ n) (fit : wp + n ≤ out.length) :
    ∃ a mid b, out = a ++ (mid ++ b) ∧ wp = a.length ∧ n = mid.length := by
  refine ⟨out.take wp.toNat, (out.drop wp.toNat).take n.toNat, (out.drop wp.toNat).drop n.toNat, ?_, by simp; omega, by simp; omega⟩
  rw [List.take_append_drop, List.take_append_drop]

private theorem splice_parts (a mid b image : List Int) (h : mid.length = image.length) :
    splice (a ++ (mid ++ b)) a.length image = a ++ (image ++ b) := by
  simp [splice, ← h, List.drop_append]

private theorem fits_exact (out : List Int) (wp n : Int) : bson_checked_fits_p_typed out wp n = true ↔ 0 ≤ wp ∧ 0 ≤ n ∧ wp + n ≤ out.length := by
  simp only [bson_checked_fits_p_typed, aU8VecLenTyped, Int.ofNat_eq_natCast]
  grind

-- A key an encoder accepts: UTF-8 without NUL.
def Key (key : List Int) : Prop := (∀ i : Int, 0 ≤ i → i < key.length → bson_checked_load_typed key i ≠ 0) ∧ Text key 0 key.length

private theorem octet_end (b : List Int) : bson_checked_load_typed b b.length < 128 := by simp

private theorem key_exact (key : List Int) :
    bson_checked_nul_typed key 0 key.length = key.length ∧ bson_checked_utf8_p_typed key 0 key.length = true ↔ Key key := by
  have a := nul_bounds key 0 key.length (by omega)
  have c := nul_exact key 0 key.length (by omega)
  dsimp only at c
  rw [utf8_exact key 0 key.length (by omega) (by omega) (by omega) (octet_end key)]
  constructor
  · rintro ⟨e, t⟩; rw [e] at c; exact ⟨c.1, t⟩
  · rintro ⟨h, t⟩
    refine ⟨?_, t⟩
    apply Int.le_antisymm a.2
    apply Int.not_lt.mp
    intro early
    exact h _ a.1 early (c.2 early)

private theorem keyed_exact (key : List Int) (n : Int) :
    (0 ≤ bson_checked_keyed_typed key n ↔ Key key ∧ 0 ≤ n ∧ key.length + n + 2 ≤ 268435456) ∧
    (0 ≤ bson_checked_keyed_typed key n → bson_checked_keyed_typed key n = key.length + n + 2) := by
  simp only [bson_checked_keyed_typed, bson_checked_bson_element_size_typed, bson_checked_between_typed, aU8VecLenTyped, Int.ofNat_eq_natCast]
  rw [← key_exact key]
  grind

private theorem split_at (mid : List Int) (j k : Nat) (h : mid.length = j + k) : ∃ x y, mid = x ++ y ∧ x.length = j ∧ y.length = k :=
  ⟨mid.take j, mid.drop j, (List.take_append_drop ..).symm, by simp; omega, by simp; omega⟩

private theorem open_split (a mid b key : List Int) (tag : Int) (k : Nat) (h : mid.length = key.length + 2 + k) (lo : 0 ≤ tag) (hi : tag ≤ 255) :
    ∃ c m, m.length = k ∧ c = a ++ (tag :: (bytes key ++ [0])) ∧ bson_checked_after_typed a.length key = c.length ∧
      bson_checked_open_typed (a ++ (mid ++ b)) a.length tag key = c ++ (m ++ b) := by
  obtain ⟨x, y, e, hx, hy⟩ := split_at mid _ _ h
  subst e
  refine ⟨_, y, hy, rfl, ?_, ?_⟩
  · simp [bson_checked_after_typed, bytes_length]; omega
  · rw [List.append_assoc x y b]; exact open_image a x (y ++ b) key tag hx lo hi

-- An encoder states its exact admission rule, its exact size and its exact effect on any output.
def Encodes (admitted : Prop) (n : Int) (image : List Int) (into : List Int → Int → List Int) : Prop :=
  (0 ≤ n ↔ admitted ∧ (image.length : Int) ≤ 268435456) ∧ (0 ≤ n → n = image.length) ∧
  ∀ out wp, into out wp = if 0 ≤ wp ∧ 0 ≤ n ∧ wp + n ≤ out.length then splice out wp image else out

private theorem encodes {admitted : Prop} {n : Int} {image : List Int} {into write : List Int → Int → List Int} {length : Int}
    (len : (image.length : Int) = length) (rule : 0 ≤ n ↔ admitted ∧ length ≤ 268435456) (exact_ : 0 ≤ n → n = length)
    (shape : ∀ out wp, into out wp = if bson_checked_fits_p_typed out wp n = true then write out wp else out)
    (image_at : 0 ≤ n → ∀ a mid b : List Int, mid.length = image.length → write (a ++ (mid ++ b)) a.length = a ++ (image ++ b)) :
    Encodes admitted n image into := by
  refine ⟨by rw [len]; exact rule, by rw [len]; exact exact_, fun out wp => ?_⟩
  rw [shape]
  by_cases f : 0 ≤ wp ∧ 0 ≤ n ∧ wp + n ≤ out.length
  · rw [ite_eq_left f, ite_eq_left ((fits_exact ..).mpr f)]
    have e := exact_ f.2.1
    obtain ⟨a, mid, b, ho, hw, hm⟩ := carve out wp n f.1 f.2.1 f.2.2
    subst ho hw
    rw [splice_parts _ _ _ _ (by omega), image_at f.2.1 a mid b (by omega)]
  · rw [ite_eq_right f, ite_eq_right (fun h => f ((fits_exact ..).mp h))]

private theorem element_length (tag : Int) (key payload : List Int) : ((element tag key payload).length : Int) = key.length + payload.length + 2 := by
  simp [element, bytes_length]; omega

theorem int32_encoder (key : List Int) (v : Int) :
    Encodes (Key key ∧ -2147483648 ≤ v ∧ v ≤ 2147483647) (bson_checked_bson_kv_int32_size_typed key v) (element 16 key (le32 v))
      (fun out wp => bson_checked_bson_encode_kv_int32_into_typed out wp key v) := by
  have k := keyed_exact key 4
  apply encodes (length := key.length + 4 + 2) (element_length ..) (shape := fun _ _ => dite_eq_ite ..)
  · simp only [bson_checked_bson_kv_int32_size_typed, bson_checked_between_typed]
    generalize bson_checked_keyed_typed key 4 = x at *
    grind
  · simp only [bson_checked_bson_kv_int32_size_typed, bson_checked_between_typed]
    generalize bson_checked_keyed_typed key 4 = x at *
    grind
  · intro _ a mid b h
    obtain ⟨c, m, hm, hc, ha, ho⟩ := open_split a mid b key 16 4 (by have := element_length 16 key (le32 v); have : (le32 v).length = 4 := rfl; omega) (by decide) (by decide)
    rw [ho, ha, word_image c m b v hm, hc]
    simp [element]

theorem int64_encoder (key : List Int) (hi lo : Int) :
    Encodes (Key key ∧ -2147483648 ≤ hi ∧ hi ≤ 2147483647 ∧ 0 ≤ lo ∧ lo ≤ 4294967295) (bson_checked_bson_kv_int64_size_typed key hi lo)
      (element 18 key (le32 lo ++ le32 hi)) (fun out wp => bson_checked_bson_encode_kv_int64_into_typed out wp key hi lo) := by
  have k := keyed_exact key 8
  apply encodes (length := key.length + 8 + 2) (element_length ..) (shape := fun _ _ => dite_eq_ite ..)
  · simp only [bson_checked_bson_kv_int64_size_typed, bson_checked_between_typed]
    generalize bson_checked_keyed_typed key 8 = x at *
    grind
  · simp only [bson_checked_bson_kv_int64_size_typed, bson_checked_between_typed]
    generalize bson_checked_keyed_typed key 8 = x at *
    grind
  · intro _ a mid b h
    have el := element_length 18 key (le32 lo ++ le32 hi)
    have : (le32 lo ++ le32 hi).length = 8 := rfl
    obtain ⟨c, m, hm, hc, ha, ho⟩ := open_split a mid b key 18 8 (by omega) (by decide) (by decide)
    obtain ⟨x, y, e, hx, hy⟩ := split_at m 4 4 hm
    subst e
    have w := word_image (c ++ le32 lo) y b hi hy
    rw [show ((c ++ le32 lo).length : Int) = c.length + 4 from by simp [le32]] at w
    rw [ho, ha, List.append_assoc x y b, word_image c x (y ++ b) lo hx, ← List.append_assoc c, w, hc]
    simp [element]

theorem bool_encoder (key : List Int) (v : Int) :
    Encodes (Key key ∧ (v = 0 ∨ v = 1)) (bson_checked_bson_kv_bool_size_typed key v) (element 8 key [v])
      (fun out wp => bson_checked_bson_encode_kv_bool_into_typed out wp key v) := by
  have k := keyed_exact key 1
  have rule : 0 ≤ bson_checked_bson_kv_bool_size_typed key v ↔ (Key key ∧ (v = 0 ∨ v = 1)) ∧ (key.length + 1 + 2 : Int) ≤ 268435456 := by
    simp only [bson_checked_bson_kv_bool_size_typed, bson_checked_between_typed]
    generalize bson_checked_keyed_typed key 1 = x at *
    grind
  apply encodes (length := key.length + 1 + 2) (element_length ..) rule (shape := fun _ _ => dite_eq_ite ..)
  · simp only [bson_checked_bson_kv_bool_size_typed, bson_checked_between_typed]
    generalize bson_checked_keyed_typed key 1 = x at *
    grind
  · intro ok a mid b h
    have el := element_length 8 key [v]
    have : [v].length = 1 := rfl
    obtain ⟨c, m, hm, hc, ha, ho⟩ := open_split a mid b key 8 1 (by omega) (by decide) (by decide)
    match m, hm with
    | [y], _ =>
      have bit := (rule.mp ok).1.2
      rw [ho, ha, List.singleton_append, write_head c b y v (by omega) (by omega), hc]
      simp [element]

theorem null_encoder (key : List Int) :
    Encodes (Key key) (bson_checked_bson_kv_null_size_typed key) (element 10 key [])
      (fun out wp => bson_checked_bson_encode_kv_null_into_typed out wp key) := by
  have k := keyed_exact key 0
  apply encodes (length := key.length + 0 + 2) (element_length ..) (shape := fun _ _ => dite_eq_ite ..)
  · simp only [bson_checked_bson_kv_null_size_typed]; grind
  · exact k.2
  · intro _ a mid b h
    have el := element_length 10 key []
    have : ([] : List Int).length = 0 := rfl
    obtain ⟨c, m, hm, hc, ha, ho⟩ := open_split a mid b key 10 0 (by omega) (by decide) (by decide)
    rw [ho, List.eq_nil_of_length_eq_zero hm, hc]
    simp [element]

theorem string_encoder (key s : List Int) :
    Encodes (Key key ∧ Text s 0 s.length) (bson_checked_bson_kv_str_size_typed key s) (element 2 key (le32 (s.length + 1) ++ (bytes s ++ [0])))
      (fun out wp => bson_checked_bson_encode_kv_str_into_typed out wp key s) := by
  have k := keyed_exact key (s.length + 5)
  have t := utf8_exact s 0 s.length (by omega) (by omega) (by omega) (octet_end s)
  have pl : ((le32 (s.length + 1) ++ (bytes s ++ [0])).length : Int) = s.length + 5 := by simp [le32, bytes_length]; omega
  apply encodes (length := key.length + (s.length + 5) + 2) (by rw [element_length, pl]) (shape := fun _ _ => dite_eq_ite ..)
  · simp only [bson_checked_bson_kv_str_size_typed, aU8VecLenTyped, Int.ofNat_eq_natCast]
    rw [← t]
    generalize bson_checked_keyed_typed key (s.length + 5) = x at *
    grind
  · simp only [bson_checked_bson_kv_str_size_typed, aU8VecLenTyped, Int.ofNat_eq_natCast]
    generalize bson_checked_keyed_typed key (s.length + 5) = x at *
    grind
  · intro _ a mid b h
    have el := element_length 2 key (le32 (s.length + 1) ++ (bytes s ++ [0]))
    obtain ⟨c, m, hm, hc, ha, ho⟩ := open_split a mid b key 2 (s.length + 5) (by omega) (by decide) (by decide)
    obtain ⟨x, r, e, hx, hr⟩ := split_at m 4 (s.length + 1) (by omega)
    obtain ⟨y, z, e2, hy, hz⟩ := split_at r s.length 1 hr
    subst e e2
    match z, hz with
    | [q], _ =>
      have w := word_image c x (y ++ (q :: b)) (s.length + 1) hx
      have p := copy_whole s (c ++ le32 (s.length + 1)) y (q :: b) hy (by omega)
      have v := write_head (c ++ (le32 (s.length + 1) ++ bytes s)) b q 0 (by decide) (by decide)
      have cl : ((c ++ le32 (s.length + 1)).length : Int) = c.length + 4 := by simp [le32]
      have vl : ((c ++ (le32 (s.length + 1) ++ bytes s)).length : Int) = c.length + 4 + s.length := by simp [le32, bytes_length]; omega
      rw [cl] at p; rw [vl] at v
      simp only [List.append_assoc, List.cons_append, List.nil_append] at w p v ho ⊢
      simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]
      rw [ho, ha, w, p, v, hc]
      simp [element]

theorem binary_encoder (key d : List Int) (sub : Int) :
    Encodes (Key key ∧ (0 ≤ sub ∧ sub ≤ 9 ∨ 128 ≤ sub ∧ sub ≤ 255) ∧ sub ≠ 2 ∧ (sub = 3 ∨ sub = 4 → d.length = 16))
      (bson_checked_bson_kv_bin_size_typed key sub d) (element 5 key (le32 d.length ++ (sub :: bytes d)))
      (fun out wp => bson_checked_bson_encode_kv_bin_into_typed out wp key sub d) := by
  have k := keyed_exact key (d.length + 5)
  have pl : ((le32 d.length ++ (sub :: bytes d)).length : Int) = d.length + 5 := by simp [le32, bytes_length]; omega
  have rule : 0 ≤ bson_checked_bson_kv_bin_size_typed key sub d ↔ (Key key ∧ (0 ≤ sub ∧ sub ≤ 9 ∨ 128 ≤ sub ∧ sub ≤ 255) ∧ sub ≠ 2 ∧
      (sub = 3 ∨ sub = 4 → d.length = 16)) ∧ (key.length + (d.length + 5) + 2 : Int) ≤ 268435456 := by
    simp only [bson_checked_bson_kv_bin_size_typed, bson_checked_between_typed, aU8VecLenTyped, Int.ofNat_eq_natCast]
    generalize bson_checked_keyed_typed key (d.length + 5) = x at *
    grind
  apply encodes (length := key.length + (d.length + 5) + 2) (by rw [element_length, pl]) rule (shape := fun _ _ => dite_eq_ite ..)
  · simp only [bson_checked_bson_kv_bin_size_typed, bson_checked_between_typed, aU8VecLenTyped, Int.ofNat_eq_natCast]
    generalize bson_checked_keyed_typed key (d.length + 5) = x at *
    grind
  · intro ok a mid b h
    have el := element_length 5 key (le32 d.length ++ (sub :: bytes d))
    obtain ⟨c, m, hm, hc, ha, ho⟩ := open_split a mid b key 5 (d.length + 5) (by omega) (by decide) (by decide)
    obtain ⟨x, r, e, hx, hr⟩ := split_at m 4 (d.length + 1) (by omega)
    subst e
    match r, hr with
    | q :: y, hr =>
      have hy : y.length = d.length := by simpa using hr
      have range := (rule.mp ok).1.2.1
      have w := word_image c x (q :: (y ++ b)) d.length hx
      have v := write_head (c ++ le32 d.length) (y ++ b) q sub (by omega) (by omega)
      have p := copy_whole d (c ++ (le32 d.length ++ [sub])) y b hy (by omega)
      have cl : ((c ++ le32 d.length).length : Int) = c.length + 4 := by simp [le32]
      have vl : ((c ++ (le32 d.length ++ [sub])).length : Int) = c.length + 5 := by simp [le32]
      rw [cl] at v; rw [vl] at p
      simp only [List.append_assoc, List.cons_append, List.nil_append] at w p v ho ⊢
      simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]
      rw [ho, ha, w, v, p, hc]
      simp [element]

theorem wrap_encoder (list : List Int) :
    Encodes (bson_checked_flat_ok_typed list 0 list.length 31 list.length = 1 ∨
        bson_checked_flat_ok_typed list 0 list.length 31 list.length = 2 ∧
          bson_checked_nested_ok_p_typed list (list.length + 5) = true)
      (bson_checked_wrap_size_typed list) (wrapped list)
      (fun out wp => bson_checked_bson_encode_doc_wrap_into_typed out wp list) := by
  have wl : ((wrapped list).length : Int) = list.length + 5 := by
      simp [wrapped, le32, bytes_length]; omega
  have hd : bson_checked_bson_doc_size_typed list.length =
      if list.length ≤ 268435451 then (list.length : Int) + 5 else -1 := by
    simp only [bson_checked_bson_doc_size_typed, bson_checked_between_typed]; grind
  apply encodes wl (shape := fun _ _ => dite_eq_ite ..)
  · simp only [bson_checked_wrap_size_typed, aU8VecLenTyped, Int.ofNat_eq_natCast, hd]
    by_cases h : list.length ≤ 268435451
    · rw [ite_eq_left h, dite_eq_right (by omega)]; grind
    · rw [ite_eq_right h, dite_eq_left (by omega)]; omega
  · simp only [bson_checked_wrap_size_typed, aU8VecLenTyped, Int.ofNat_eq_natCast, hd]
    by_cases h : list.length ≤ 268435451
    · rw [ite_eq_left h, dite_eq_right (by omega)]; grind
    · rw [ite_eq_right h, dite_eq_left (by omega)]; omega
  · intro ok a mid b h
    have total : bson_checked_wrap_size_typed list = list.length + 5 := by
      simp only [bson_checked_wrap_size_typed, aU8VecLenTyped, Int.ofNat_eq_natCast, hd] at ok ⊢
      by_cases h0 : list.length ≤ 268435451
      · rw [ite_eq_left h0, dite_eq_right (by omega)] at ok ⊢; grind
      · rw [ite_eq_right h0, dite_eq_left (by omega)] at ok; omega
    obtain ⟨x, r, e, hx, hr⟩ := split_at mid 4 (list.length + 1) (by omega)
    obtain ⟨y, z, e2, hy, hz⟩ := split_at r list.length 1 hr
    subst e e2
    match z, hz with
    | [q], _ =>
      have w := word_image a x (y ++ (q :: b)) (list.length + 5) hx
      have p := copy_whole list (a ++ le32 (list.length + 5)) y (q :: b) hy (by omega)
      have v := write_head (a ++ (le32 (list.length + 5) ++ bytes list)) b q 0 (by decide) (by decide)
      have cl : ((a ++ le32 (list.length + 5)).length : Int) = a.length + 4 := by simp [le32]
      have vl : ((a ++ (le32 (list.length + 5) ++ bytes list)).length : Int) = a.length + 4 + list.length := by simp [le32, bytes_length]; omega
      rw [cl] at p; rw [vl] at v
      simp only [List.append_assoc, List.cons_append, List.nil_append] at w p v ⊢
      simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]
      rw [total, w, p, v]
      simp [wrapped]

theorem empty_encoder : Encodes True 5 [5, 0, 0, 0, 0] (fun out wp => bson_checked_bson_encode_empty_doc_into_typed out wp) := by
  apply encodes (length := 5) rfl (by simp) (fun _ => rfl) (shape := fun _ _ => dite_eq_ite ..)
  intro _ a mid b h
  obtain ⟨x, r, e, hx, hr⟩ := split_at mid 4 1 h
  subst e
  match r, hr with
  | [q], _ =>
    have w := word_image a x (q :: b) 5 hx
    have v := write_head (a ++ le32 5) b q 0 (by decide) (by decide)
    rw [show ((a ++ le32 5).length : Int) = a.length + 4 from by simp [le32]] at v
    simp only [List.append_assoc, List.cons_append, List.nil_append] at w v ⊢
    rw [w, v]
    simp [le32]

private theorem fresh {admitted : Prop} {n : Int} {image : List Int} {into : List Int → Int → List Int} (h : Encodes admitted n image into) :
    into (bson_checked_zeroed_typed n) 0 = if 0 ≤ n then image else [] := by
  obtain ⟨rule, len, eq⟩ := h
  rw [eq]
  by_cases ok : 0 ≤ n
  · have l := len ok
    have cap := (rule.mp ok).2
    have r : bson_checked_zeroed_typed n = List.replicate n.toNat 0 := by
      simp only [bson_checked_zeroed_typed]
      rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega), aU8VecMakeTyped, ite_eq_right (by omega)]; rfl
    rw [r, ite_eq_left ⟨by omega, ok, by simp; omega⟩, ite_eq_left ok]
    simp [splice, List.drop_eq_nil_of_le, show n.toNat ≤ image.length from by omega]
  · have r : bson_checked_zeroed_typed n = [] := by
      simp only [bson_checked_zeroed_typed]
      rw [dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]; rfl
    rw [r, ite_eq_right (fun h => ok h.2.1), ite_eq_right ok]

-- Each builder returns the full image of its encoder, or an empty vector exactly when the preflight refuses.
theorem fresh_images (key s d list : List Int) (v hi lo bit sub : Int) :
    bson_checked_bson_encode_kv_int32_typed key v = (if 0 ≤ bson_checked_bson_kv_int32_size_typed key v then element 16 key (le32 v) else []) ∧
    bson_checked_bson_encode_kv_int64_typed key hi lo =
      (if 0 ≤ bson_checked_bson_kv_int64_size_typed key hi lo then element 18 key (le32 lo ++ le32 hi) else []) ∧
    bson_checked_bson_encode_kv_bool_typed key bit = (if 0 ≤ bson_checked_bson_kv_bool_size_typed key bit then element 8 key [bit] else []) ∧
    bson_checked_bson_encode_kv_str_typed key s =
      (if 0 ≤ bson_checked_bson_kv_str_size_typed key s then element 2 key (le32 (s.length + 1) ++ (bytes s ++ [0])) else []) ∧
    bson_checked_bson_encode_kv_bin_typed key sub d =
      (if 0 ≤ bson_checked_bson_kv_bin_size_typed key sub d then element 5 key (le32 d.length ++ (sub :: bytes d)) else []) ∧
    bson_checked_bson_encode_kv_null_typed key = (if 0 ≤ bson_checked_bson_kv_null_size_typed key then element 10 key [] else []) ∧
    bson_checked_bson_encode_doc_wrap_typed list = (if 0 ≤ bson_checked_wrap_size_typed list then wrapped list else []) ∧
    bson_checked_bson_encode_empty_doc_typed = [5, 0, 0, 0, 0] := by
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · have h := fresh (int32_encoder key v)
    rw [bson_checked_bson_encode_kv_int32_typed, h]
  · have h := fresh (int64_encoder key hi lo)
    rw [bson_checked_bson_encode_kv_int64_typed, h]
  · have h := fresh (bool_encoder key bit)
    rw [bson_checked_bson_encode_kv_bool_typed, h]
  · have h := fresh (string_encoder key s)
    rw [bson_checked_bson_encode_kv_str_typed, h]
  · have h := fresh (binary_encoder key d sub)
    rw [bson_checked_bson_encode_kv_bin_typed, h]
  · have h := fresh (null_encoder key)
    rw [bson_checked_bson_encode_kv_null_typed, h]
  · have h := fresh (wrap_encoder list)
    rw [bson_checked_bson_encode_doc_wrap_typed, h]
  · have h := fresh empty_encoder
    rw [bson_checked_bson_encode_empty_doc_typed, h]; rfl

-- Reading a written word returns the original signed value.
theorem word_roundtrip (a b : List Int) (v : Int) (lo : -2147483648 ≤ v) (hi : v ≤ 2147483647) :
    bson_checked_int32_typed (a ++ (le32 v ++ b)) a.length = v := by
  have o0 := load_head a (v / 256 % 256 :: v / 65536 % 256 :: v / 16777216 % 256 :: b) (v % 256)
  have o1 := load_head (a ++ [v % 256]) (v / 65536 % 256 :: v / 16777216 % 256 :: b) (v / 256 % 256)
  have o2 := load_head (a ++ [v % 256, v / 256 % 256]) (v / 16777216 % 256 :: b) (v / 65536 % 256)
  have o3 := load_head (a ++ [v % 256, v / 256 % 256, v / 65536 % 256]) b (v / 16777216 % 256)
  simp only [List.length_append, List.length_cons, List.length_nil, List.append_assoc, List.cons_append, List.nil_append, Int.natCast_add,
    Nat.zero_add, Nat.reduceAdd, Int.natCast_one, Int.cast_ofNat_Int, aU8Wrap] at o0 o1 o2 o3
  simp only [le32, List.cons_append, List.nil_append, bson_checked_int32_typed, o0, o1, o2, o3]
  split <;> omega

private theorem word_unsigned (a b : List Int) (v : Int) (lo : 0 ≤ v) (hi : v ≤ 4294967295) :
    bson_checked_int32_typed (a ++ (le32 v ++ b)) a.length % 4294967296 = v := by
  by_cases small : v ≤ 2147483647
  · rw [word_roundtrip a b v (by omega) small]; omega
  · have e : le32 v = le32 (v - 4294967296) := by simp only [le32]; congr 1; omega; congr 1; omega; congr 1; omega; congr 1; omega
    rw [e, word_roundtrip a b _ (by omega) (by omega)]; omega

private theorem slice_image (xs pre rest : List Int) : slice (pre ++ (bytes xs ++ rest)) pre.length xs.length = bytes xs := by
  induction xs generalizing pre with
  | nil => rfl
  | cons x xs ih =>
    have h := ih (pre ++ [aU8Wrap x])
    have o := load_head pre (bytes xs ++ rest) (aU8Wrap x)
    simp only [List.append_assoc, List.cons_append, List.nil_append, List.length_append, List.length_cons, List.length_nil, bytes, List.map_cons,
      slice, List.range_succ_eq_map, List.map_map] at h o ⊢
    rw [List.cons.injEq]
    constructor
    · rw [show (pre.length : Int) + (0 : Nat) = pre.length from by omega, o]; simp only [aU8Wrap]; omega
    · refine Eq.trans (List.map_congr_left fun i _ => ?_) h
      have e : (pre.length : Int) + ((i + 1 : Nat) : Int) = ((pre.length + (0 + 1) : Nat) : Int) + i := by omega
      exact congrArg (bson_checked_load_typed (pre ++ aU8Wrap x :: (List.map aU8Wrap xs ++ rest))) e

private theorem slice_octet (b c : List Int) (p q : Int) (n : Nat) (h : slice b p n = slice c q n) (i : Int) (lo : 0 ≤ i) (hi : i < n) :
    bson_checked_load_typed b (p + i) = bson_checked_load_typed c (q + i) := by
  have a := slice_get b p n i.toNat (by omega)
  have d := slice_get c q n i.toNat (by omega)
  rw [h, d, show ((i.toNat : Nat) : Int) = i from by omega] at a
  exact a.symm

private theorem slice_whole (xs : List Int) : slice xs 0 xs.length = bytes xs := by
  apply List.ext_getElem?
  intro i
  by_cases h : i < xs.length
  · have k : ¬ (i : Int) < 0 := by omega
    simp [slice, bytes, h, k]
  · simp [slice, bytes, h]

private theorem text_shift {b c : List Int} {s : Int} {p e : Int} (t : Text b p e) (lo : 0 ≤ p)
    (same : ∀ i, 0 ≤ i → i < e → bson_checked_load_typed c (s + i) = bson_checked_load_typed b i) : Text c (s + p) (s + e) := by
  induction t with
  | nil => exact .nil
  | @char p e n sc sl rest ih =>
    have le := text_le rest
    refine .char sc ?_ ?_
    · refine Eq.trans (List.map_congr_left fun i hi => ?_) sl
      have := List.mem_range.mp hi
      rw [Int.add_assoc]
      exact same _ (by omega) (by omega)
    · rw [Int.add_assoc]; exact ih (by omega) same

private theorem one_element (L key : List Int) (tag f md cap : Int) (P : Nat) (hk : Key key) (admitted : 0 ≤ bson_checked_kind_typed tag f)
    (leaf : ¬ container tag) (len : L.length = key.length + P + 7) (fits : (key.length + P + 7 : Int) ≤ cap)
    (w : bson_checked_int32_typed L 0 = key.length + P + 7) (ot : bson_checked_load_typed L 4 = tag)
        (oq : bson_checked_load_typed L (key.length + 5) = 0) (oz : bson_checked_load_typed L (key.length + P + 6) = 0)
    (sk : slice L 5 key.length = slice key 0 key.length) (acc : bson_checked_value_typed L tag (key.length + 6)
        (key.length + P + 6) f = key.length + P + 6) :
    Document L f md cap (key.length + P + 7) 0 (key.length + P + 7) 1 := by
  have same := fun i lo hi => slice_octet L key 5 0 key.length sk i lo hi
  have nb := nul_bounds L 5 (key.length + P + 6) (by omega)
  have ne := nul_exact L 5 (key.length + P + 6) (by omega)
  dsimp only at ne
  have hn : bson_checked_nul_typed L 5 (key.length + P + 6) = key.length + 5 := by
    apply Int.le_antisymm
    · exact Int.not_lt.mp (fun late => ne.1 _ (by omega) late oq)
    · apply Int.not_lt.mp
      intro early
      have z := ne.2 (by omega)
      have k := same (bson_checked_nul_typed L 5 (key.length + P + 6) - 5) (by omega) (by omega)
      rw [show 5 + (bson_checked_nul_typed L 5 (key.length + P + 6) - 5) = bson_checked_nul_typed L 5 (key.length + P + 6) from by omega, z,
        Int.zero_add] at k
      exact hk.1 _ (by omega) (by omega) k.symm
  have ut : bson_checked_utf8_p_typed L 5 (key.length + 5) = true :=
    (utf8_exact L 5 _ (by omega) (by omega) (by omega) (by omega)).mpr (by
      have t := text_shift (s := 5) hk.2 (by omega) (fun i lo hi => (same i lo hi).trans (by rw [Int.zero_add]))
      rw [show (5 : Int) + key.length = key.length + 5 from by omega] at t
      exact t)
  have hh : bson_checked_header_typed L 4 (key.length + P + 6) (-1) f = key.length + 6 := by
    have hc : bson_checked_cstring_typed L 5 (key.length + P + 6) f = key.length + 6 := by
      simp only [bson_checked_cstring_typed]
      rw [hn, ut]
      grind
    unfold bson_checked_header_typed
    dsimp only
    rw [ot, dite_eq_right (by omega), show (4 : Int) + 1 = 5 from rfl, dite_eq_right (by grind)]
    exact hc
  refine ⟨by omega, by omega, by omega, by omega, ?_⟩
  rw [show (0 : Int) + 4 = 4 from rfl, show (key.length + P + 7 - 1 : Int) = key.length + P + 6 from by omega]
  refine .leaf (k := 0) (by omega) (by omega) (ot ▸ leaf) ?_ ?_
  · rw [hh, ot, acc]; omega
  · rw [hh, ot, acc]; exact .stop oz

-- A one-element document is accepted for every key, policy and sufficient budget once its value is.
private theorem element_document (tag : Int) (key payload : List Int) (f md cap : Int) (hk : Key key) (admitted : 0 ≤ bson_checked_kind_typed tag f)
    (leaf : ¬ container tag) (tb : 0 ≤ tag ∧ tag ≤ 255) (pb : bytes payload = payload)
    (small : ((element tag key payload).length : Int) + 5 ≤ 268435456) (fits : ((element tag key payload).length : Int) + 5 ≤ cap)
    (accepted : ∀ pre : List Int, bson_checked_value_typed (pre ++ (payload ++
        [0])) tag pre.length (pre.length + payload.length) f = pre.length + payload.length) :
    let d := wrapped (element tag key payload)
    Document d f md cap d.length 0 d.length 1 ∧ d = (le32 (key.length + payload.length + 7) ++ (tag :: (bytes key ++ [0]))) ++ (payload ++ [0]) := by
  have el := element_length tag key payload
  have be : bytes (element tag key payload) = element tag key payload := by
    have bk : bytes (bytes key) = bytes key := by simp [bytes, aU8Wrap]
    simp only [element, bytes, List.map_cons, List.map_append] at pb bk ⊢
    rw [pb, bk]
    simp only [aU8Wrap, Int.emod_eq_of_lt tb.1 (show tag < 256 by omega)]; rfl
  have parts : wrapped (element tag key payload) =
      (le32 (key.length + payload.length + 7) ++ (tag :: (bytes key ++ [0]))) ++ (payload ++ [0]) := by
    rw [wrapped, be, el, show (key.length + payload.length + 2 + 5 : Int) = key.length + payload.length + 7 from by omega]
    simp [element]
  dsimp only
  refine ⟨?_, parts⟩
  rw [parts]
  have ll := congrArg List.length parts
  have w := word_roundtrip [] ((tag :: (bytes key ++ [0])) ++ (payload ++ [0])) (key.length + payload.length + 7) (by omega) (by omega)
  have ot := load_head (le32 (key.length + payload.length + 7)) (bytes key ++ [0] ++ (payload ++ [0])) tag
  have oq := load_head (le32 (key.length + payload.length + 7) ++ (tag :: bytes key)) (payload ++ [0]) 0
  have oz := load_head (le32 (key.length + payload.length + 7) ++ (tag :: (bytes key ++ [0])) ++ payload) [] 0
  have sk := slice_image key (le32 (key.length + payload.length + 7) ++ [tag]) (0 :: (payload ++ [0]))
  have acc := accepted (le32 (key.length + payload.length + 7) ++ (tag :: (bytes key ++ [0])))
  have len : (le32 (key.length + payload.length + 7) ++ (tag :: (bytes key ++ [0])) ++ (payload ++ [0])).length = key.length + payload.length + 7 :=
      by
    simp [le32, bytes_length]; omega
  have len2 : (le32 (key.length + payload.length + 7) ++ tag :: (bytes key ++ 0 :: (payload ++ [0]))).length = key.length + payload.length + 7 := by
    simp [le32, bytes_length]; omega
  have hl : (le32 (key.length + payload.length + 7)).length = 4 := rfl
  have li : ((le32 (key.length + payload.length + 7) ++ (tag :: (bytes key ++ [0])) ++ (payload ++ [0])).length : Int) =
      key.length + payload.length + 7 := by omega
  rw [li]
  simp only [List.length_append, List.length_cons, List.length_nil, List.append_assoc, List.cons_append, List.nil_append, bytes_length, hl,
    aU8Wrap, Int.natCast_zero, Int.zero_emod, Int.emod_eq_of_lt tb.1 (show tag < 256 by omega)] at w ot oq oz sk acc ⊢
  generalize le32 (key.length + payload.length + 7) ++ tag :: (bytes key ++ 0 :: (payload ++ [0])) = L at *
  refine one_element L key tag f md cap payload.length hk admitted leaf len2 (by omega) w ot ?_ ?_ (sk.trans (slice_whole key).symm) ?_
  · rw [← oq]; congr 1; omega
  · rw [← oz]; congr 1; omega
  · have e : ((4 + (key.length + (0 + 1) + 1) : Nat) : Int) = key.length + 6 := by omega
    rw [e, show (key.length + 6 + payload.length : Int) = key.length + payload.length + 6 from by omega] at acc
    exact acc

-- A document of one element passes the public validator under every policy word and any sufficient budget.
def Accepted (d : List Int) : Prop :=
  ∀ (m : List Int) (f cap mdocs mx md : Int), 0 ≤ f → f ≤ 31 → d.length ≤ cap → 1 ≤ mdocs → 1 ≤ mx → 1 ≤ md → md ≤ 1024 →
    6 + 2 * md ≤ m.length →
    let r := bson_checked_bson_validate_into_typed d 0 d.length f cap mdocs mx md m
    bson_checked_field_typed r 0 = 0 ∧ bson_checked_field_typed r 1 = 1 ∧ bson_checked_field_typed r 2 = d.length ∧ bson_checked_field_typed r 3 = 1

private theorem kind_free (tag f : Int) (h : tag = 2 ∨ tag = 5 ∨ tag = 8 ∨ tag = 10 ∨ tag = 16 ∨ tag = 18) :
    0 ≤ bson_checked_kind_typed tag f ∧ ¬ container tag ∧ 0 ≤ tag ∧ tag ≤ 255 := by
  refine ⟨(admitted_types tag f).1.mpr ⟨by omega, fun _ => by omega⟩, by unfold container; omega, by omega, by omega⟩

private theorem flat_ok_element (tag : Int) (key payload : List Int) (hk : Key key)
    (tk : tag = 2 ∨ tag = 5 ∨ tag = 8 ∨ tag = 10 ∨ tag = 16 ∨ tag = 18)
    (accepted : ∀ (pre rest : List Int) (f : Int), bson_checked_value_typed (pre ++ (payload ++
        rest)) tag pre.length (pre.length + payload.length) f = pre.length + payload.length) :
    let e := element tag key payload
    bson_checked_flat_ok_typed e 0 e.length 31 e.length = 1 := by
  have kf := kind_free tag 31 tk
  have el := element_length tag key payload
  have e_eq : element tag key payload = (tag :: (bytes key ++ [0])) ++ (payload ++ []) := by
    simp [element]
  have ot : bson_checked_load_typed (element tag key payload) 0 = tag := by
    have h := load_head [] (bytes key ++ 0 :: payload) tag
    simpa [element, aU8Wrap, Int.emod_eq_of_lt kf.2.2.1 (show tag < 256 by omega)] using h
  have oq' : bson_checked_load_typed (element tag key payload) (key.length + 1) = 0 := by
    have h := load_head (tag :: bytes key) payload 0
    have h' : bson_checked_load_typed (element tag key payload) ((key.length + 1 : Nat) : Int) = 0 := by
      simpa [element, bytes_length] using h
    simpa [Int.natCast_add] using h'
  have sk := slice_image key [tag] (0 :: payload)
  have acc := accepted (tag :: (bytes key ++ [0])) [] 31
  rw [← e_eq] at acc
  simp only [List.length_append, List.length_cons, List.length_nil, List.append_assoc, List.cons_append, List.nil_append, bytes_length,
    aU8Wrap, Int.natCast_zero, Int.zero_emod, Int.emod_eq_of_lt kf.2.2.1 (show tag < 256 by omega)] at sk acc
  have Llen : (element tag key payload).length = key.length + payload.length + 2 := by omega
  have same : ∀ i : Int, 0 ≤ i → i < key.length → bson_checked_load_typed (element tag key payload) (1 + i) = bson_checked_load_typed key i :=
    fun i lo hi => (slice_octet (element tag key payload) key 1 0 key.length (sk.trans (slice_whole key).symm) i lo hi).trans (by rw [Int.zero_add])
  have ne := nul_exact (element tag key payload) 1 (element tag key payload).length (by omega)
  have nb := nul_bounds (element tag key payload) 1 (element tag key payload).length (by omega)
  dsimp only at ne
  have hn : bson_checked_nul_typed (element tag key payload) 1 (element tag key payload).length = key.length + 1 := by
    apply Int.le_antisymm
    · exact Int.not_lt.mp (fun late => ne.1 _ (by omega) late oq')
    · apply Int.not_lt.mp
      intro early
      have z := ne.2 (by omega)
      have k := same (bson_checked_nul_typed (element tag key payload) 1 (element tag key payload).length - 1) (by omega) (by omega)
      rw [show 1 + (bson_checked_nul_typed (element tag key payload) 1 (element tag key payload).length - 1) =
        bson_checked_nul_typed (element tag key payload) 1 (element tag key payload).length from by omega, z] at k
      exact hk.1 _ (by omega) (by omega) k.symm
  have ut : bson_checked_utf8_p_typed (element tag key payload) 1 (key.length + 1) = true :=
    (utf8_exact (element tag key payload) 1 _ (by omega) (by omega) (by omega) (by rw [oq']; omega)).mpr (by
      have t := text_shift (s := 1) hk.2 (by omega) (fun i lo hi => same i lo hi)
      rw [show (1 : Int) + key.length = key.length + 1 from by omega] at t
      exact t)
  have hh : bson_checked_header_typed (element tag key payload) 0 (element tag key payload).length (-1) 31 = key.length + 2 := by
    have hc : bson_checked_cstring_typed (element tag key payload) 1 (element tag key payload).length 31 = key.length + 2 := by
      simp only [bson_checked_cstring_typed]
      rw [hn, ut]
      grind
    unfold bson_checked_header_typed
    dsimp only
    rw [ot, dite_eq_right (by have := kf.1; omega), show (0 : Int) + 1 = 1 from rfl, dite_eq_right (by grind)]
    exact hc
  have hv : bson_checked_value_typed (element tag key payload) tag (key.length + 2) (element tag key payload).length 31 =
      (element tag key payload).length := by
    have e1 : ((key.length + (0 + 1) + 1 : Nat) : Int) = key.length + 2 := by omega
    have e2 : (key.length : Int) + 2 + payload.length = (element tag key payload).length := by omega
    rw [e1, e2] at acc
    exact acc
  dsimp only
  unfold bson_checked_flat_ok_typed
  rw [dite_eq_right (show ¬ ((0 : Int) ≥ (element tag key payload).length) by omega),
      dite_eq_right (show ¬ (((element tag key payload).length : Int) ≤ 0) by omega)]
  dsimp only
  rw [ot, hh, dite_eq_right (show ¬ ((key.length : Int) + 2 < 0) by omega), hv,
      dite_eq_right (show ¬ (((element tag key payload).length : Int) < 0) by omega)]
  have nc : ¬ ((((decide (tag = 3)) || (decide (tag = 4))) || (decide (tag = 15))) = true) := by
    rcases tk with rfl | rfl | rfl | rfl | rfl | rfl <;> decide
  rw [dite_eq_right nc]
  unfold bson_checked_flat_ok_typed
  rw [dite_eq_left (by omega)]

private theorem round (tag : Int) (key payload image : List Int) (hk : Key key)
    (tk : tag = 2 ∨ tag = 5 ∨ tag = 8 ∨ tag = 10 ∨ tag = 16 ∨ tag = 18) (pb : bytes payload = payload)
    (small : ((element tag key payload).length : Int) + 5 ≤ 268435456) (made : image = element tag key payload)
    (accepted : ∀ (pre rest : List Int) (f : Int), bson_checked_value_typed (pre ++ (payload ++
        rest)) tag pre.length (pre.length + payload.length) f = pre.length + payload.length) :
    Accepted (bson_checked_bson_encode_doc_wrap_typed image) ∧ ∃ head : List Int, head.length = key.length + 6 ∧
      bson_checked_bson_encode_doc_wrap_typed image = head ++ (payload ++ [0]) := by
  have w := (fresh_images [] [] [] image 0 0 0 0 0).2.2.2.2.2.2.1
  have bok : bson_checked_flat_ok_typed image 0 image.length 31 image.length = 1 := by
    rw [made]
    exact flat_ok_element tag key payload hk tk accepted
  have fits : 0 ≤ bson_checked_wrap_size_typed image := (wrap_encoder image).1.mpr ⟨Or.inl bok, by
    simp [wrapped, le32, bytes_length, made]; omega⟩
  rw [w, ite_eq_left fits, made]
  have parts := (element_document tag key payload 0 1 268435456 hk (kind_free tag 0 tk).1 (kind_free tag 0 tk).2.1 (kind_free tag 0 tk).2.2 pb small small
    (fun pre => accepted pre [0] 0)).2
  constructor
  · intro m f cap mdocs mx md f0 f1 hc hd hx d0 d1 space
    have dl : ((wrapped (element tag key payload)).length : Int) = (element tag key payload).length + 5 := by simp [wrapped, le32, bytes_length]; omega
    have doc := (element_document tag key payload f md cap hk (kind_free tag f tk).1 (kind_free tag f tk).2.1 (kind_free tag f tk).2.2 pb small (by omega)
      (fun pre => accepted pre [0] f)).1
    have s := single_document _ m 0 _ f cap mdocs mx md 1 ⟨by omega, by omega, by omega, f0, f1, by omega, by omega, by omega, d0, d1⟩ space hd hx doc
    rw [Int.sub_zero] at s
    exact s
  · exact ⟨_, by simp [le32, bytes_length], parts⟩

private theorem le32_octets (v : Int) : bytes (le32 v) = le32 v := by
  simp [bytes, le32, aU8Wrap]

private theorem bytes_append (a b : List Int) : bytes (a ++ b) = bytes a ++ bytes b := List.map_append

private theorem bytes_twice (a : List Int) : bytes (bytes a) = bytes a := by simp [bytes, aU8Wrap]

theorem int32_roundtrip (key : List Int) (v : Int) (ok : 0 ≤ bson_checked_bson_kv_int32_size_typed key v)
    (small : (key.length : Int) + 11 ≤ 268435456) :
    let d := bson_checked_bson_encode_doc_wrap_typed (bson_checked_bson_encode_kv_int32_typed key v)
    Accepted d ∧ bson_checked_int32_typed d (key.length + 6) = v := by
  have made := (fresh_images key [] [] [] v 0 0 0 0).1
  rw [ite_eq_left ok] at made
  have rule := ((int32_encoder key v).1.mp ok).1
  obtain ⟨acc, head, hl, eq⟩ := round 16 key (le32 v) _ rule.1 (by omega) (le32_octets v) (by rw [element_length]; simp [le32]; omega) made
    (fun pre rest f => by
      rw [bson_checked_value_typed]
      simp only [bson_checked_skip_typed, bson_checked_fixed_typed]
      simp [le32]; omega)
  dsimp only
  refine ⟨acc, ?_⟩
  rw [eq, show (key.length : Int) + 6 = head.length from by omega]
  exact word_roundtrip head [0] v rule.2.1 rule.2.2

-- The low word is stored unsigned, so it reads back modulo 2^32.
theorem int64_roundtrip (key : List Int) (hi lo : Int) (ok : 0 ≤ bson_checked_bson_kv_int64_size_typed key hi lo)
    (small : (key.length : Int) + 15 ≤ 268435456) :
    let d := bson_checked_bson_encode_doc_wrap_typed (bson_checked_bson_encode_kv_int64_typed key hi lo)
    Accepted d ∧ bson_checked_int32_typed d (key.length + 6) % 4294967296 = lo ∧ bson_checked_int32_typed d (key.length + 10) = hi := by
  have made := (fresh_images key [] [] [] 0 hi lo 0 0).2.1
  rw [ite_eq_left ok] at made
  have rule := ((int64_encoder key hi lo).1.mp ok).1
  obtain ⟨acc, head, hl, eq⟩ := round 18 key (le32 lo ++ le32 hi) _ rule.1 (by omega) (by rw [bytes_append, le32_octets, le32_octets])
    (by rw [element_length]; simp [le32]; omega) made
    (fun pre rest f => by
      rw [bson_checked_value_typed]
      simp only [bson_checked_skip_typed, bson_checked_fixed_typed]
      simp [le32]; omega)
  dsimp only
  have a := word_unsigned head (le32 hi ++ [0]) lo (by omega) (by omega)
  have b := word_roundtrip (head ++ le32 lo) [0] hi (by omega) (by omega)
  rw [show ((head ++ le32 lo).length : Int) = head.length + 4 from by simp [le32]] at b
  rw [List.append_assoc] at b eq
  refine ⟨acc, ?_⟩
  rw [eq, show (key.length : Int) + 6 = head.length from by omega, show (key.length : Int) + 10 = head.length + 4 from by omega]
  exact ⟨a, b⟩

theorem bool_roundtrip (key : List Int) (v : Int) (ok : 0 ≤ bson_checked_bson_kv_bool_size_typed key v) (small : (key.length : Int) + 8 ≤ 268435456) :
    let d := bson_checked_bson_encode_doc_wrap_typed (bson_checked_bson_encode_kv_bool_typed key v)
    Accepted d ∧ bson_checked_load_typed d (key.length + 6) = v := by
  have made := (fresh_images key [] [] [] 0 0 0 v 0).2.2.1
  rw [ite_eq_left ok] at made
  have rule := ((bool_encoder key v).1.mp ok).1
  have small_ : v % 256 = v := by omega
  obtain ⟨acc, head, hl, eq⟩ := round 8 key [v] _ rule.1 (by omega) (by simp [bytes, aU8Wrap, small_]) (by rw [element_length]; simp; omega) made
    (fun pre rest f => by
      have o := load_head pre rest v
      rw [bson_checked_value_typed]
      simp only [bson_checked_skip_typed, bson_checked_fixed_typed, List.cons_append, List.nil_append, o, aU8Wrap, small_, List.length_cons,
          List.length_nil]
      grind)
  dsimp only
  refine ⟨acc, ?_⟩
  rw [eq, show (key.length : Int) + 6 = head.length from by omega]
  exact (load_head head [0] v).trans small_

theorem null_roundtrip (key : List Int) (ok : 0 ≤ bson_checked_bson_kv_null_size_typed key) (small : (key.length : Int) + 7 ≤ 268435456) :
    Accepted (bson_checked_bson_encode_doc_wrap_typed (bson_checked_bson_encode_kv_null_typed key)) := by
  have made := (fresh_images key [] [] [] 0 0 0 0 0).2.2.2.2.2.1
  rw [ite_eq_left ok] at made
  exact (round 10 key [] _ ((null_encoder key).1.mp ok).1 (by omega) rfl (by rw [element_length]; simp; omega) made
    (fun pre rest f => by
      rw [bson_checked_value_typed]
      simp only [bson_checked_skip_typed, bson_checked_fixed_typed]
      simp)).1

theorem string_roundtrip (key s : List Int) (ok : 0 ≤ bson_checked_bson_kv_str_size_typed key s)
    (small : (key.length : Int) + s.length + 12 ≤ 268435456) :
    let d := bson_checked_bson_encode_doc_wrap_typed (bson_checked_bson_encode_kv_str_typed key s)
    Accepted d ∧ bson_checked_int32_typed d (key.length + 6) = s.length + 1 ∧ slice d (key.length + 10) s.length = bytes s := by
  have made := (fresh_images key s [] [] 0 0 0 0 0).2.2.2.1
  rw [ite_eq_left ok] at made
  have rule := ((string_encoder key s).1.mp ok).1
  have pl : ((le32 (s.length + 1) ++ (bytes s ++ [0])).length : Int) = s.length + 5 := by simp [le32, bytes_length]; omega
  have reads : ∀ pre rest : List Int, bson_checked_int32_typed (pre ++ (le32 (s.length + 1) ++ (bytes s ++ (0 :: rest)))) pre.length = s.length + 1 ∧
      bson_checked_load_typed (pre ++ (le32 (s.length + 1) ++ (bytes s ++ (0 :: rest)))) (pre.length + 4 + s.length) = 0 ∧
      slice (pre ++ (le32 (s.length + 1) ++ (bytes s ++ (0 :: rest)))) (pre.length + 4) s.length = bytes s := by
    intro pre rest
    have a := load_head (pre ++ (le32 (s.length + 1) ++ bytes s)) rest 0
    have b := slice_image s (pre ++ le32 (s.length + 1)) (0 :: rest)
    rw [show ((pre ++ le32 (s.length + 1)).length : Int) = pre.length + 4 from by simp [le32]] at b
    rw [show ((pre ++ (le32 (s.length + 1) ++ bytes s)).length : Int) = pre.length + 4 + s.length from by simp [le32, bytes_length]; omega] at a
    simp only [List.append_assoc] at a b
    exact ⟨word_roundtrip _ _ _ (by omega) (by omega), a, b⟩
  obtain ⟨acc, head, hl, eq⟩ := round 2 key (le32 (s.length + 1) ++ (bytes s ++ [0])) _ rule.1 (by omega)
    (by rw [bytes_append, bytes_append, le32_octets, bytes_twice]; rfl) (by rw [element_length, pl]; omega) made
    (fun pre rest f => by
      obtain ⟨w, z, sl⟩ := reads pre rest
      rw [pl]
      simp only [List.append_assoc, List.cons_append, List.nil_append] at w z sl ⊢
      generalize hL : pre ++ (le32 (s.length + 1) ++ (bytes s ++ (0 :: rest))) = L at *
      have ll : L.length = pre.length + s.length + 5 + rest.length := by rw [← hL]; simp [le32, bytes_length]; omega
      have u : bson_checked_utf8_p_typed L (pre.length + 4) (pre.length + 4 + s.length) = true :=
        (utf8_exact L _ _ (by omega) (by omega) (by omega) (by omega)).mpr (by
          have t := text_shift (c := L) (s := pre.length + 4) rule.2 (by omega) (fun i lo hi =>
            (slice_octet L s _ 0 s.length (sl.trans (slice_whole s).symm) i lo hi).trans (by rw [Int.zero_add]))
          rw [Int.add_zero] at t
          exact t)
      have x := (string_exact L pre.length (pre.length + (s.length + 5)) f (by omega))
      dsimp only at x
      rw [w, show (pre.length : Int) + 3 + (s.length + 1) = pre.length + 4 + s.length from by omega, z, u] at x
      rw [bson_checked_value_typed, dite_eq_right (by decide), dite_eq_left (by decide), x.2 (x.1.mpr ⟨by omega, by omega, rfl, fun _ => rfl⟩)]
      omega)
  dsimp only
  obtain ⟨w, _, sl⟩ := reads head [0]
  refine ⟨acc, ?_⟩
  rw [eq, show (key.length : Int) + 6 = head.length from by omega, show (key.length : Int) + 10 = head.length + 4 from by omega]
  simp only [List.append_assoc, List.cons_append, List.nil_append]
  exact ⟨w, sl⟩

theorem binary_roundtrip (key d : List Int) (sub : Int) (ok : 0 ≤ bson_checked_bson_kv_bin_size_typed key sub d)
    (small : (key.length : Int) + d.length + 12 ≤ 268435456) :
    let r := bson_checked_bson_encode_doc_wrap_typed (bson_checked_bson_encode_kv_bin_typed key sub d)
    Accepted r ∧ bson_checked_int32_typed r (key.length + 6) = d.length ∧ bson_checked_load_typed r (key.length + 10) = sub ∧
        slice r (key.length + 11) d.length = bytes d := by
  have made := (fresh_images key [] d [] 0 0 0 0 sub).2.2.2.2.1
  rw [ite_eq_left ok] at made
  have rule := ((binary_encoder key d sub).1.mp ok).1
  have small_ : sub % 256 = sub := by omega
  have pl : ((le32 d.length ++ (sub :: bytes d)).length : Int) = d.length + 5 := by simp [le32, bytes_length]; omega
  have reads : ∀ pre rest : List Int, bson_checked_int32_typed (pre ++ (le32 d.length ++ (sub :: (bytes d ++ rest)))) pre.length = d.length ∧
      bson_checked_load_typed (pre ++ (le32 d.length ++ (sub :: (bytes d ++ rest)))) (pre.length + 4) = sub ∧
      slice (pre ++ (le32 d.length ++ (sub :: (bytes d ++ rest)))) (pre.length + 5) d.length = bytes d := by
    intro pre rest
    have a := load_head (pre ++ le32 d.length) (bytes d ++ rest) sub
    have b := slice_image d (pre ++ (le32 d.length ++ [sub])) rest
    rw [show ((pre ++ le32 d.length).length : Int) = pre.length + 4 from by simp [le32], aU8Wrap, small_] at a
    rw [show ((pre ++ (le32 d.length ++ [sub])).length : Int) = pre.length + 5 from by simp [le32]] at b
    simp only [List.append_assoc, List.cons_append, List.nil_append] at a b
    exact ⟨word_roundtrip _ _ _ (by omega) (by omega), a, b⟩
  obtain ⟨acc, head, hl, eq⟩ := round 5 key (le32 d.length ++ (sub :: bytes d)) _ rule.1 (by omega)
    (by rw [bytes_append, le32_octets]; simp only [bytes, List.map_cons, aU8Wrap, small_]; congr 2; exact bytes_twice d)
    (by rw [element_length, pl]; omega) made
    (fun pre rest f => by
      obtain ⟨w, o, _⟩ := reads pre rest
      rw [pl]
      simp only [List.append_assoc, List.cons_append] at w o ⊢
      generalize pre ++ (le32 d.length ++ sub :: (bytes d ++ rest)) = L at *
      have x := binary_exact L pre.length (pre.length + (d.length + 5)) f (by omega)
      dsimp only at x
      rw [w, o] at x
      rw [bson_checked_value_typed, dite_eq_right (by decide), dite_eq_right (by decide), dite_eq_left rfl,
        x.2 (x.1.mpr ⟨by omega, by omega, by omega, fun h => by have := rule.2.2.2 h; omega, fun h => absurd h rule.2.2.1⟩)]
      omega)
  dsimp only
  obtain ⟨w, o, sl⟩ := reads head [0]
  refine ⟨acc, ?_⟩
  rw [eq, show (key.length : Int) + 6 = head.length from by omega, show (key.length : Int) + 10 = head.length + 4 from by omega,
    show (key.length : Int) + 11 = head.length + 5 from by omega]
  simp only [List.append_assoc, List.cons_append]
  exact ⟨w, o, sl⟩

#print axioms framing_edges
#print axioms width_edges
#print axioms type_edges
#print axioms boolean_edges
#print axioms double_edges
#print axioms text_edges
#print axioms utf8_edges
#print axioms binary_edges
#print axioms regex_edges
#print axioms scope_edges
#print axioms container_edges
#print axioms array_edges
#print axioms depth_edges
#print axioms budget_edges
#print axioms prefix_edges
#print axioms feature_edges
#print axioms record_edges
#print axioms argument_edges
#print axioms limit_edges
#print axioms refusal_edges
#print axioms placement_edges
#print axioms size_exact
#print axioms header_bounds
#print axioms scope_exact
#print axioms value_contained
#print axioms document_exact
#print axioms document_rollback
#print axioms validate_into_exact
#print axioms invalid_arguments
#print axioms validate_fresh
#print axioms meta_new_exact
#print axioms admitted_types
#print axioms boolean_exact
#print axioms double_exact
#print axioms string_exact
#print axioms binary_exact
#print axioms cstring_sound
#print axioms options_sound
#print axioms index_exact
#print axioms width_exact
#print axioms utf8_exact
#print axioms int32_encoder
#print axioms int64_encoder
#print axioms bool_encoder
#print axioms null_encoder
#print axioms string_encoder
#print axioms binary_encoder
#print axioms wrap_encoder
#print axioms empty_encoder
#print axioms fresh_images
#print axioms word_roundtrip
#print axioms int32_roundtrip
#print axioms int64_roundtrip
#print axioms bool_roundtrip
#print axioms null_roundtrip
#print axioms string_roundtrip
#print axioms binary_roundtrip

end BsonCheckedProof
