-- @alien-proof: extracted
-- MySQL / MariaDB packets. Every claim is about the typed definitions extracted from lib/checked_mods/mysql_checked.aln.
import MysqlCheckedExtracted

namespace MysqlCheckedProof
open AlienPrelude MysqlCheckedExtracted

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

-- Little-endian notation of exactly `k` octets.
def le (v : Int) : Nat → List Int
  | 0 => []
  | k+1 => v % 256 :: le (v / 256) k

-- One whole packet.
def packet (seq : Int) (xs : List Int) : List Int := le xs.length 3 ++ [seq] ++ xs

def nibble (c : Char) : Int := if 90 < c.toNat then c.toNat - 87 else c.toNat - 48

def octets : List Char → List Int
  | a :: b :: rest => (16 * nibble a + nibble b) :: octets rest
  | _ => []

def hex (s : String) : List Int := octets s.toList

-- Status of a whole input with the standard chunk size and the budgets shared by the runtime fixtures.
def code (f : Int) (b : List Int) : Int := mysql_checked_field_typed (mysql_checked_mysql_validate_typed b 0 b.length f 16777215 64 4096) 0

-- Content status of framed payloads: whole server replies, client commands, and the two shared server bodies.
def replies (f : Int) (xs : List String) : List Int := xs.map fun s => mysql_checked_reply_typed (packet 1 (hex s)) 0 16777215 (hex s).length f

def commands (f : Int) (xs : List String) : List Int := xs.map fun s => mysql_checked_command_typed (packet 0 (hex s)) 0 16777215 (hex s).length f

def oks (f : Int) (xs : List String) : List Int := xs.map fun s => mysql_checked_ok_body_typed (packet 1 (hex s)) 0 16777215 (hex s).length f

def errs (f : Int) (xs : List String) : List Int := xs.map fun s => mysql_checked_err_body_typed (packet 1 (hex s)) 0 16777215 (hex s).length f

def greetings (f : Int) (xs : List String) : List Int := xs.map fun s => mysql_checked_handshake_typed (packet 0 (hex s)) 0 16777215 (hex s).length f

-- The full record at a nonzero offset, with explicit chunk size and budgets.
def record (b : List Int) (f c mp cap : Int) : List Int :=
  mysql_checked_mysql_validate_typed ([255,255,255] ++ b ++ [0]) 3 (3 + b.length) f c mp cap

def greet (version gap low high size filler tail : String) : String :=
  "0a" ++ version ++ "00010000004142434445464748" ++ gap ++ low ++ "ff0200" ++ high ++ size ++ filler ++ tail

def zeros : String := "00000000000000000000"

def salt : String := "4142434445464748494a4b4c00"

theorem command_edges :
    commands 0 ["01","0e","1f","0261","03","0361","1661","1901000000","17010000000001000000","17ffffffff0101000000","17010000000201000000",
      "17010000000401000000","17010000000801000000","17010000000901000000","170100000009010000000001","17010000000a01000000",
      "17010000000c01000000","1701000000000100000000ff"] = List.replicate 18 0 ∧
    mysql_checked_command_typed (packet 0 ([23,1,0,0,0,9,1,0,0,0,0,1] ++ List.replicate 36 254)) 0 16777215 48 0 = 0 ∧
    commands 4 ["01","0261","0361","037f0a09","1661","1901000000","170100000009010000000001"] = List.replicate 7 0 ∧
    commands 0 ["0100","0e00","1f00","02","16","19010000","190100000000","19","17","170100000000010000","17010000000301000000",
      "17010000000501000000","17010000000601000000","17010000000701000000","17010000000b01000000","17010000000d01000000",
      "17010000000e01000000","17010000000f01000000","17010000001001000000","1701000000ff01000000",
      "17010000000000000000","17010000000002000000","17010000000001010000","17010000000001000100","17010000000001000001"] = List.replicate 25 (-7) ∧
    commands 4 ["03","02","16"] = List.replicate 3 (-7) ∧ commands 0 ["026100","0300","03610062","036100","1600"] = List.replicate 5 (-10) ∧
    commands 4 ["0380","02ff","16c3","0361c3"] = List.replicate 4 (-10) ∧
    mysql_checked_command_typed (packet 0 (hex "170100000000010000") ++ [0]) 0 16777215 9 0 = -7 ∧ commands 0 ["00","0a","04","05","0d","0f","18","1a","1e","20","ff","fe","11","15"] = List.replicate 14 (-6) := by decide +kernel

theorem text_edges :
    commands 4 ["0301097f207e","03c280dfbf","03e0a080ed9fbf","03f0908080f48fbfbf","03f1808080efbfbf61","03f2808080"] = List.replicate 6 0 ∧
    commands 4 ["0361e1","03e180","03f18080","03c2","0380","03ff","0361c27f","03e18061","03f1808061"] = List.replicate 9 (-10) ∧
    [mysql_checked_command_typed (hex "02000000" ++ [3,194,128,0,0,0]) 0 16777215 2 4, mysql_checked_command_typed (hex "02000000" ++ [3,225,128,0,0,0]) 0 16777215 2 4,
      mysql_checked_command_typed (hex "03000000" ++ [3,225,128,128,0,0]) 0 16777215 3 4, mysql_checked_command_typed (hex "04000000" ++ [3,241,128,128,128]) 0 16777215 4 4] = List.replicate 4 (-10) ∧
    commands 0 ["0361e1","03ff80"] = [0,0] ∧ errs 3 ["ff010023343230303061c3"] = [0] ∧ errs 7 ["ff010023343230303061c3","ff010023343230303061c3a9"] = [-10,0] := by
  decide +kernel

theorem utf8_edges :
    [(194,128,0,0),(223,191,0,0)].map (fun x => mysql_checked_width_typed x.1 x.2.1 x.2.2.1 x.2.2.2) = [2,2] ∧
    [(224,160,128,0),(224,191,191,0),(225,128,128,0),(225,191,191,0),(237,159,191,0),(237,128,128,0),(238,128,128,0),(239,191,191,0)].map
      (fun x => mysql_checked_width_typed x.1 x.2.1 x.2.2.1 x.2.2.2) = List.replicate 8 3 ∧
    [(240,144,128,128),(240,191,191,191),(241,128,128,128),(242,128,128,128),(243,191,191,191),(244,128,128,128),(244,143,191,191)].map
      (fun x => mysql_checked_width_typed x.1 x.2.1 x.2.2.1 x.2.2.2) = List.replicate 7 4 ∧
    [(193,128,128,128),(192,128,128,0),(194,127,0,0),(194,192,0,0),(224,159,191,0),(225,127,128,0),(225,192,128,0),(225,128,127,0),(225,128,192,0),
      (237,160,128,0),(240,143,191,191),(241,127,128,128),(241,192,128,128),(241,128,127,128),(241,128,192,128),(241,128,128,127),(241,128,128,192),
      (244,144,128,128),(245,128,128,128),(128,128,128,128)].map (fun x => mysql_checked_width_typed x.1 x.2.1 x.2.2.1 x.2.2.2) = List.replicate 20 0 := by decide +kernel

theorem integer_edges :
    ["00","fa","fcfb00","fcffff","fc0001","fd000001","fd030201","fdffffff","fe0000000100000000","fe0807060504030201","feffffffffffffff0f","0163"].map
      (fun s => mysql_checked_mysql_decode_lenenc_typed ([170] ++ hex s) 1 (1 + (hex s).length) true) =
      [0,250,251,65535,256,65536,66051,16777215,16777216,72623859790382856,1152921504606846975,1] ∧
    ["fb","ff","fcfa00","fdffff00","feffffff0000000000","fe0000000000000010","feffffffffffffffff"].map
      (fun s => mysql_checked_mysql_decode_lenenc_typed (hex s) 0 (hex s).length true) = List.replicate 7 (-8) ∧
    ["fb","ff","fcfa00","fdffff00","feffffff0000000000","fe0000000000000010","fe0100000000000000"].map
      (fun s => mysql_checked_mysql_decode_lenenc_typed (hex s) 0 (hex s).length false) = [-8,-8,250,65535,16777215,-8,1] ∧
    ["","fc","fcfb","fd0000","fe00000001000000"].map (fun s => mysql_checked_mysql_decode_lenenc_typed (hex s) 0 (hex s).length true) = List.replicate 5 (-7) ∧
    mysql_checked_mysql_decode_lenenc_typed [3] (-1) 1 true = -1 ∧ mysql_checked_mysql_decode_lenenc_typed [3] 1 0 true = -1 ∧ mysql_checked_mysql_decode_lenenc_typed [3] 0 2 true = -1 := by decide +kernel

theorem string_edges :
    [(0,10),(0,4),(4,10)].map (fun x => mysql_checked_mysql_decode_lenenc_str_typed (hex "0361626304fcfb0001fb") x.1 x.2 true) = [4,4,9] ∧
    [(0,3),(4,8),(5,10),(10,10)].map (fun x => mysql_checked_mysql_decode_lenenc_str_typed (hex "0361626304fcfb0001fb") x.1 x.2 true) = List.replicate 4 (-7) ∧
    mysql_checked_mysql_decode_lenenc_str_typed [251] 0 1 true = -8 ∧ mysql_checked_mysql_decode_lenenc_str_typed (hex "fc02006162") 0 5 false = 5 ∧
    mysql_checked_mysql_decode_lenenc_str_typed (hex "fc02006162") 0 5 true = -8 ∧ mysql_checked_mysql_decode_lenenc_str_typed [0] 0 2 true = -1 := by decide +kernel

theorem ok_edges :
    oks 3 ["00000002000000","0001fcfb0002000000","00fafa0200000068656c6c6f","00fcfb00fd00000100000000","00fcfa000002000000"] = List.replicate 5 0 ∧
    oks 7 ["00000002000000","00feffffffffffffff0ffeffffffffffffff0f00000000","0000000200000000ff"] = List.replicate 3 0 ∧
    oks 7 ["00fcfa000002000000","0000fdffff0002000000","00fb0002000000","00ff0002000000","0000fb02000000"] = List.replicate 5 (-8) ∧
    oks 3 ["00fb0002000000","0000ff02000000","00fe00000000000000100002000000"] = List.replicate 3 (-8) ∧
    oks 3 ["00","0000","000000","000000020000","00fcfb","00fcfb00","0000fcfb","00fcfb0000020000","0000fcfb00020000"] = List.replicate 9 (-7) ∧
    oks 1 ["000000","00000002","0000006f6b"] = [0,0,0] ∧ oks 1 ["00","0000"] = [-7,-7] := by decide +kernel

theorem reply_edges :
    replies 3 ["fe00000200","fe","fe000002","fe0000020000","fe000002000000"] = [0,-7,-7,-7,-7] ∧ replies 1 ["fe","fe00000200","fe00"] = [0,-7,-7] ∧
    replies 19 ["fe000002000000","00000002000000","fe","fe00000200","fe0000020000","fefcfb0000000000"] = [0,0,-9,-9,-9,-7] ∧
    mysql_checked_reply_typed (packet 1 ([254,0,0,2,0,0,0] ++ List.replicate 49 97)) 0 16777215 56 19 = 0 ∧
    replies 17 ["fe","fe0000000000","fe000000000000"] = [-9,-9,0] ∧ replies 23 ["fefcfa000002000000"] = [-8] ∧
    mysql_checked_reply_typed [0,0,0,0,254,0,0,0,0,0,0] 0 16777215 16777214 19 = 0 ∧
    mysql_checked_reply_typed [0,0,0,0,254,0,0,0,0,0,0] 0 16777215 16777215 19 = -9 ∧
    replies 1 ["01","03","0e","02","16","17","19","1f","fb","fc","fd","09","0b","80"] = List.replicate 14 (-6) ∧
    replies 1 ["0a"] = [-9] ∧ replies 9 ["0a"] = [-7] ∧ replies 3 ["ff1504233238303030","ff15042332383030"] = [0,-7] := by decide +kernel

theorem err_edges :
    errs 3 ["ff1504233238303030","ffffff235a5a5a5a5a","ff000023303041394861"] = [0,0,0] ∧
    errs 3 ["ff1504243238303030","ff1504223238303030","ff1504233238303030610062","ff150423323830303000","ff1504232f38303030","ff1504233a38303030","ff1504234038303030",
      "ff1504235b38303030","ff15042332c0303030","ff1504233238613030","ff1504233238306130","ff1504233238303061","ff150423325f303030"] = List.replicate 13 (-10) ∧
    errs 3 ["ff","ff15","ff1504","ff150423","ff15042332383030"] = List.replicate 5 (-7) ∧
    errs 1 ["ff1004","ff1004546f6f","ff100423","ff1004c3"] = [0,0,0,0] ∧ errs 1 ["ff","ff10","ff100400"] = [-7,-7,-10] ∧ errs 5 ["ff1004c3"] = [-10] := by
  decide +kernel

theorem name_edges :
    let name := fun (s : String) (strict : Bool) => mysql_checked_string_end_typed (hex s) (-4) 99 0 strict (hex s).length
    ["00","3800","207e00","3800ff"].map (name · true) = [1,2,3,2] ∧ ["1f00","7f00","38c300","380900"].map (name · true) = List.replicate 4 (-10) ∧
    ["1f00","38c300"].map (name · false) = [2,3] ∧ ["","38","c3"].map (name · false) = [-7,-7,-7] ∧ name "3820" true = -7 := by decide +kernel

theorem filler_edges :
    [[0,0,0],[0,0,0,1]].map (fun b => mysql_checked_zeros_p_typed b (-4) 99 0 3) = [true,true] ∧
    [[1,0,0],[0,1,0],[0,0,1]].map (fun b => mysql_checked_zeros_p_typed b (-4) 99 0 3) = [false,false,false] := by decide +kernel

theorem scramble_edges :
    [(32768,0),(32768,8),(32768,21),(32768,22),(41472,255),(65535,29)].map (fun x => mysql_checked_scramble_typed x.1 x.2) = [13,13,13,14,247,21] ∧
    [(0,21),(32767,255)].map (fun x => mysql_checked_scramble_typed x.1 x.2) = [0,0] := by decide +kernel

theorem greeting_edges :
    greetings 9 [greet "" "00" "0080" "0800" "15" zeros (salt ++ "6d00"), greet "" "00" "ff7f" "0800" "15" zeros "00",
      greet "" "00" "0080" "f7ff" "16" zeros salt, greet "" "00" "0080" "0800" "16" zeros (salt ++ "5a00"),
      greet "" "00" "ff7f" "0800" "15" "00000000000000000001" "00"] = [0,0,0,0,0] ∧
    greetings 13 [greet "" "00" "0080" "0000" "00" zeros salt] = [0] ∧
    greetings 13 [greet "" "00" "ff7f" "0800" "15" "00000000000000000001" "00", greet "" "00" "ff7f" "0800" "15" "01000000000000000000" "00",
      greet "" "00" "ff7f" "0800" "15" zeros "0900", greet "3809" "00" "ff7f" "0800" "15" zeros "00",
      greet "" "00" "0080" "0000" "15" zeros salt, greet "" "00" "ff7f" "0000" "15" zeros ""] = List.replicate 6 (-10) ∧
    greetings 9 ["0a","0a00",greet "" "01" "ff7f" "0800" "15" zeros "00", greet "" "00" "ff7f" "0000" "15" zeros "00", greet "" "00" "ff7f" "0800" "15" zeros "",
      greet "" "00" "ff7f" "0000" "15" "000000000000000000" "", greet "" "00" "0080" "0000" "15" zeros "4142434445464748494a4b4c",
      greet "" "00" "0080" "f7ff" "16" zeros (salt ++ "5a")] = List.replicate 8 (-7) := by decide +kernel

theorem sequence_edges :
    [mysql_checked_start_p_typed false 14 0 0 (-1) (-1), mysql_checked_start_p_typed false 14 0 3 14 0, mysql_checked_start_p_typed true 10 0 0 (-1) (-1), mysql_checked_start_p_typed true 0 7 0 (-1) (-1), mysql_checked_start_p_typed true 0 0 0 (-1) (-1),
      mysql_checked_start_p_typed true 0 8 1 0 7, mysql_checked_start_p_typed true 0 1 1 0 7, mysql_checked_start_p_typed true 0 0 1 0 255, mysql_checked_start_p_typed true 0 2 1 10 0, mysql_checked_start_p_typed true 0 1 1 10 0, mysql_checked_start_p_typed true 0 1 2 10 2] =
      List.replicate 11 true ∧
    [mysql_checked_start_p_typed false 14 1 0 (-1) (-1), mysql_checked_start_p_typed false 14 1 1 14 0, mysql_checked_start_p_typed true 10 1 0 (-1) (-1), mysql_checked_start_p_typed true 10 0 1 10 0, mysql_checked_start_p_typed true 10 0 1 0 255,
      mysql_checked_start_p_typed true 0 7 1 0 7, mysql_checked_start_p_typed true 0 9 1 0 7, mysql_checked_start_p_typed true 0 0 1 0 7, mysql_checked_start_p_typed true 0 2 1 0 255, mysql_checked_start_p_typed true 0 2 1 0 0, mysql_checked_start_p_typed true 0 2 2 10 5,
      mysql_checked_start_p_typed true 0 3 1 10 0, mysql_checked_start_p_typed true 0 256 1 0 255] = List.replicate 13 false ∧
    [0,1,254,255].map mysql_checked_seq_next_typed = [1,2,255,0] := by decide +kernel

theorem chunk_edges :
    let a := hex "0400000003616263"
    let m := a ++ hex "0400000164656667"
    record (a ++ hex "00000001") 0 4 9 99 = [0,2,12,3,1,4,1,0] ∧ record (a ++ hex "0100000164") 4 4 9 99 = [0,2,13,3,1,5,1,0] ∧
    record (m ++ hex "0100000268010000000e") 0 4 9 99 = [0,4,26,3,0,9,2,0] ∧ record (m ++ hex "00000002") 0 4 3 8 = [0,3,20,3,2,8,1,0] ∧
    record (m ++ hex "00000002") 0 4 2 8 = [-4,0,0,-1,-1,0,0,2] ∧ record (m ++ hex "00000002") 0 4 3 7 = [-5,0,0,-1,-1,0,0,2] ∧
    record (a ++ hex "0100000164") 0 4 9 4 = [-5,0,0,-1,-1,0,0,2] ∧ record a 0 4 9 99 = [-2,0,0,-1,-1,0,0,3] ∧
    record (a ++ hex "000000") 0 4 9 99 = [-2,0,0,-1,-1,0,0,3] ∧ record (a ++ hex "00000000") 0 4 9 99 = [-3,0,0,-1,-1,0,0,2] ∧
    record (a ++ hex "00000002") 0 4 9 99 = [-3,0,0,-1,-1,0,0,2] ∧ record (a ++ hex "0200000164") 0 4 9 99 = [-2,0,0,-1,-1,0,0,3] ∧
    record (hex "05000000036162636465") 0 4 9 99 = [-5,0,0,-1,-1,0,0,0] ∧ record (a ++ hex "0500000164") 0 4 9 99 = [-5,0,0,-1,-1,0,0,2] ∧
    record (a ++ hex "0100000100") 0 4 9 99 = [-10,0,0,-1,-1,0,0,2] ∧ record (hex "040000ff00fcfb00040000000002000001000001ff") 3 4 9 99 = [0,3,21,0,1,9,1,0] ∧
    record (hex "0100000003010000016101000002620000000301000000") 0 1 9 99 = [-2,4,19,3,3,3,1,7] ∧
    record (hex "010000000e00000001010000000e00000001") 0 1 9 99 = [0,4,18,14,1,1,2,0] ∧
    mysql_checked_mysql_validate_typed [1,0,0] 0 1 0 1 9 99 = [-2,0,0,-1,-1,0,0,1] ∧
    record a 0 4 1 99 = [-4,0,0,-1,-1,0,0,2] := by decide +kernel

theorem budget_edges :
    let ping := packet 0 [14]
    let query := packet 0 [3,97]
    record [] 0 1 0 0 = [0,0,0,-1,-1,0,0,0] ∧ record ping 0 16777215 1 1 = [0,1,5,14,0,1,1,0] ∧ record ping 0 16777215 0 1 = [-4,0,0,-1,-1,0,0,0] ∧
    record ping 0 16777215 1 0 = [-5,0,0,-1,-1,0,0,0] ∧ record (ping ++ ping) 0 9 1 9 = [-4,1,5,14,0,1,1,4] ∧ record (ping ++ query) 0 9 2 1 = [-5,1,5,14,0,1,1,4] ∧
    record (query ++ ping) 0 9 2 9 = [0,2,11,3,0,2,2,0] ∧ record (ping ++ query) 0 9 9 9 = [0,2,11,14,0,2,2,0] ∧
    [hex "01",hex "010000",hex "01000000",hex "020000000e",ping ++ [1]].map (code 0) = List.replicate 5 (-2) ∧
    [hex "00000000",ping ++ hex "00000000"].map (code 0) = [-7,-7] ∧ code 0 (hex "010001000e") = -5 ∧ code 0 (hex "000100000e") = -2 ∧
    record (packet 0 (hex "0a3800010000004142434445464748000080ff0200080015" ++ hex zeros ++ hex salt ++ hex "6d00") ++ packet 2 (hex "00000002000000")) 11 16777215 9 99 =
      [0,2,64,10,2,49,2,0] ∧ code 3 (packet 255 (hex "fe00000200") ++ packet 0 (hex "fe00000200")) = 0 ∧ code 3 (packet 7 (hex "fe00000200") ++ packet 9 (hex "fe00000200")) = -3 := by
  decide +kernel

theorem argument_edges :
    [mysql_checked_valid_p_typed 5 0 5 0 1 0 0, mysql_checked_valid_p_typed 5 5 5 31 16777215 0 0] = [true,true] ∧
    [mysql_checked_valid_p_typed 5 (-1) 5 0 9 1 1, mysql_checked_valid_p_typed 5 3 2 0 9 1 1, mysql_checked_valid_p_typed 5 0 6 0 9 1 1, mysql_checked_valid_p_typed 5 0 5 (-1) 9 1 1, mysql_checked_valid_p_typed 5 0 5 32 9 1 1, mysql_checked_valid_p_typed 5 0 5 0 0 1 1,
      mysql_checked_valid_p_typed 5 0 5 0 16777216 1 1, mysql_checked_valid_p_typed 5 0 5 0 9 (-1) 1, mysql_checked_valid_p_typed 5 0 5 0 9 1 (-1)] = List.replicate 9 false ∧
    mysql_checked_mysql_validate_into_typed [0] 0 1 0 9 1 1 [5,5,5,5,5,5,5] = [-1,5,5,5,5,5,5] ∧ mysql_checked_mysql_validate_into_typed (packet 0 [14]) 0 5 0 9 1 1 [7,7,7,7,7,7,7,7,77] = [0,1,5,14,0,1,1,0,77] ∧
    mysql_checked_mysql_meta_new_typed = List.replicate 8 0 ∧ mysql_checked_field_typed [1,2,3,4,5,6,7] 1 = -1 ∧
    [mysql_checked_mysql_meta_rc_typed, mysql_checked_mysql_meta_packets_typed, mysql_checked_mysql_meta_consumed_typed, mysql_checked_mysql_meta_first_tag_typed, mysql_checked_mysql_meta_last_seq_typed, mysql_checked_mysql_meta_max_payload_typed,
      mysql_checked_mysql_meta_messages_typed, mysql_checked_mysql_meta_error_flags_typed].map (· [10,11,12,13,14,15,16,17]) = [10,11,12,13,14,15,16,17] := by decide +kernel

theorem rollback_edges :
    let good := packet 1 (hex "00000002000000") ++ packet 2 (hex "fe00000200")
    let after := fun (s : List Int) (mp cap : Int) => record (good ++ s) 3 16777215 mp cap
    let kept := fun (rc ctx : Int) => [rc,2,20,0,2,7,2,ctx]
    after [] 9 99 = kept 0 0 ∧ after (hex "0700000300") 9 99 = kept (-2) 5 ∧ after (packet 4 (hex "fe00000200")) 9 99 = kept (-3) 4 ∧
    after (packet 3 (hex "fe00000200")) 2 99 = kept (-4) 4 ∧ after (packet 3 (hex "0000000200000061")) 9 7 = kept (-5) 4 ∧ after (packet 3 [5]) 9 99 = kept (-6) 4 ∧
    after (packet 3 [0] ++ packet 4 (hex "fe00000200")) 9 99 = kept (-7) 4 ∧ after (packet 3 (hex "00fb0002000000")) 9 99 = kept (-8) 4 ∧
    after (packet 3 (hex "ff1504243238303030")) 9 99 = kept (-10) 4 ∧ after (hex "ffffff03") 9 99 = kept (-5) 6 ∧ after (hex "ffffff0300") 9 16777215 = kept (-2) 7 := by
  decide +kernel

theorem size_edges :
    [-1,0,250,251,65535,65536,16777215,16777216,1152921504606846975].map mysql_checked_mysql_lenenc_size_typed = [-1,1,1,3,3,4,4,9,9] ∧
    [(0,16777214),(255,0),(0,16777215),(0,-1),(256,0),(-1,0)].map (fun x => mysql_checked_mysql_packet_size_typed x.1 x.2) = [16777218,4,-1,-1,-1,-1] ∧
    [(1,2),(0,2),(1,0),(1,-1),(2,2),(-1,2),(4,1)].map (fun x => mysql_checked_mysql_com_query_size_typed [0,97,98] x.1 x.2) = [7,-1,-1,-1,-1,-1,-1] ∧
    [0,4294967295,4294967296,-1].map mysql_checked_mysql_com_stmt_close_size_typed = [9,9,-1,-1] ∧
    [mysql_checked_mysql_ok_size_typed 1 251 65536 2 3 [7,7], mysql_checked_mysql_ok_size_typed 1 (-1) 0 0 0 [], mysql_checked_mysql_ok_size_typed 1 0 (-1) 0 0 [], mysql_checked_mysql_ok_size_typed 1 0 0 65536 0 [],
      mysql_checked_mysql_ok_size_typed 1 0 0 0 65536 [], mysql_checked_mysql_ok_size_typed 1 0 0 (-1) 0 [], mysql_checked_mysql_ok_size_typed 1 0 0 0 (-1) [], mysql_checked_mysql_ok_size_typed 256 0 0 0 0 []] = [18,-1,-1,-1,-1,-1,-1,-1] ∧
    [mysql_checked_mysql_err_size_typed 1 65535 [52,50,83,48,50] [110,111], mysql_checked_mysql_err_size_typed 1 65536 [52,50,83,48,50] [], mysql_checked_mysql_err_size_typed 1 (-1) [52,50,83,48,50] [],
      mysql_checked_mysql_err_size_typed 1 1 [52,50,83,48] [], mysql_checked_mysql_err_size_typed 1 1 [52,50,83,48,50,50] [], mysql_checked_mysql_err_size_typed 1 1 [97,50,83,48,50] [], mysql_checked_mysql_err_size_typed 1 1 [52,97,83,48,50] [],
      mysql_checked_mysql_err_size_typed 1 1 [52,50,97,48,50] [], mysql_checked_mysql_err_size_typed 1 1 [52,50,83,97,50] [], mysql_checked_mysql_err_size_typed 1 1 [52,50,83,48,97] [], mysql_checked_mysql_err_size_typed 1 1 [52,50,83,48,50] [97,0,98],
      mysql_checked_mysql_err_size_typed 256 1 [52,50,83,48,50] []] = 15 :: List.replicate 11 (-1) ∧
    [mysql_checked_mysql_eof_size_typed 0 65535 65535, mysql_checked_mysql_eof_size_typed 1 65536 0, mysql_checked_mysql_eof_size_typed 1 0 65536, mysql_checked_mysql_eof_size_typed 1 (-1) 0, mysql_checked_mysql_eof_size_typed 1 0 (-1), mysql_checked_mysql_eof_size_typed 256 0 0] =
      [9,-1,-1,-1,-1,-1] := by decide +kernel

theorem greeting_size_edges :
    let s := List.replicate 20 65
    [mysql_checked_mysql_handshake_v10_size_typed [56] 4294967295 s 4294967295 255 65535 [109,121], mysql_checked_mysql_handshake_v10_size_typed [] 0 s 557056 0 0 []] = [54,51] ∧
    [mysql_checked_mysql_handshake_v10_size_typed [56] 4294967296 s 557056 0 0 [], mysql_checked_mysql_handshake_v10_size_typed [56] (-1) s 557056 0 0 [], mysql_checked_mysql_handshake_v10_size_typed [56] 0 [65] 557056 0 0 [],
      mysql_checked_mysql_handshake_v10_size_typed [56] 0 s 4295524352 0 0 [], mysql_checked_mysql_handshake_v10_size_typed [56] 0 s 32768 0 0 [], mysql_checked_mysql_handshake_v10_size_typed [56] 0 s 524288 0 0 [],
      mysql_checked_mysql_handshake_v10_size_typed [56] 0 s 557056 256 0 [], mysql_checked_mysql_handshake_v10_size_typed [56] 0 s 557056 (-1) 0 [], mysql_checked_mysql_handshake_v10_size_typed [56] 0 s 557056 0 65536 [],
      mysql_checked_mysql_handshake_v10_size_typed [56,0] 0 s 557056 0 0 [], mysql_checked_mysql_handshake_v10_size_typed [56] 0 s 557056 0 0 [127], mysql_checked_mysql_handshake_v10_size_typed [31] 0 s 557056 0 0 []] =
      List.replicate 12 (-1) := by decide +kernel

theorem encoder_goldens :
    let page := fun (n : Nat) => List.replicate n (170 : Int)
    mysql_checked_mysql_encode_lenenc_into_typed (page 5) 1 65535 = hex "aafcffffaa" ∧ mysql_checked_mysql_encode_lenenc_into_typed (page 3) 1 65535 = page 3 ∧ mysql_checked_mysql_encode_lenenc_into_typed (page 5) (-1) 65535 = page 5 ∧
    mysql_checked_mysql_encode_lenenc_into_typed (page 3) 3 1 = page 3 ∧ mysql_checked_mysql_encode_lenenc_into_typed (page 3) 2 7 = hex "aaaa07" ∧ mysql_checked_mysql_encode_lenenc_typed 66051 = hex "fd030201" ∧
    mysql_checked_mysql_encode_lenenc_typed 72623859790382856 = hex "fe0807060504030201" ∧ mysql_checked_mysql_encode_lenenc_typed (-1) = [] ∧
    mysql_checked_mysql_encode_packet_into_typed (page 7) 1 3 [0,115,101] 0 2 = hex "aa020000030073" ∧ mysql_checked_mysql_encode_packet_into_typed (page 6) 0 3 [0,115,101] 2 2 = page 6 ∧
    mysql_checked_mysql_encode_packet_typed 7 [0,49,255] 1 2 = hex "0200000731ff" ∧ mysql_checked_mysql_encode_com_query_typed [0,49,255] 1 2 = hex "030000000331ff" ∧
    mysql_checked_mysql_encode_com_query_into_typed (page 7) 1 [0,49] 1 1 = hex "aa020000000331" ∧ mysql_checked_mysql_encode_com_ping_into_typed (page 7) 1 = hex "aa010000000eaa" ∧
    mysql_checked_mysql_encode_com_quit_into_typed (page 7) 1 = hex "aa0100000001aa" ∧ mysql_checked_mysql_encode_com_stmt_close_into_typed (page 11) 1 67305985 = hex "aa050000001901020304aa" ∧
    mysql_checked_mysql_encode_ok_into_typed (page 17) 1 1 251 1 2 3 [104,105] = hex "aa0b00000100fcfb0001020003006869aa" ∧
    mysql_checked_mysql_encode_err_into_typed (page 17) 1 2 1146 [52,50,83,48,50] [110,111] = hex "aa0b000002ff7a042334325330326e6faa" ∧
    mysql_checked_mysql_encode_eof_into_typed (page 11) 1 3 1 2 = hex "aa05000003fe01000200aa" ∧
    mysql_checked_mysql_encode_handshake_v10_into_typed (page 58) 1 [56,46,48] 67305985 (hex "4142434445464748494a4b4c4d4e4f5051525354") 2148106752 45 2 [109,121] =
      hex "aa340000000a382e30000102030441424344454647480000822d020009801500000000000000000000494a4b4c4d4e4f5051525354006d7900aa" := by decide +kernel

theorem arguments_iff (n off e f c mp cap : Int) :
    mysql_checked_valid_p_typed n off e f c mp cap = true ↔
    0 ≤ off ∧ off ≤ e ∧ e ≤ n ∧ 0 ≤ f ∧ f ≤ 31 ∧ 1 ≤ c ∧ c ≤ 16777215 ∧ 0 ≤ mp ∧ 0 ≤ cap := by
  simp [and_assoc]

private theorem store_length (m : List Int) (i v : Int) : (mysql_checked_store_typed m i v).length = m.length := by
  simp only [mysql_checked_store_typed, aI64VecSetTyped, apply_dite List.length, apply_ite List.length, List.length_set, ite_self, dite_eq_ite]

private theorem record_exact (m : List Int) (len : m.length = 8) (rc k used first seq big msgs ctx : Int) :
    mysql_checked_record_typed m rc k used first seq big msgs ctx = [rc,k,used,first,seq,big,msgs,ctx] := by
  cases m with | nil => simp at len | cons a m =>
  cases m with | nil => simp at len | cons b m =>
  cases m with | nil => simp at len | cons c m =>
  cases m with | nil => simp at len | cons d m =>
  cases m with | nil => simp at len | cons e m =>
  cases m with | nil => simp at len | cons f m =>
  cases m with | nil => simp at len | cons g m =>
  cases m with | nil => simp at len | cons h m =>
  cases m with | nil => simp [mysql_checked_record_typed] | cons => simp at len

theorem invalid_arguments (b : List Int) (o e f c mp cap : Int)
    (h : mysql_checked_valid_p_typed b.length o e f c mp cap = false) :
    mysql_checked_mysql_validate_typed b o e f c mp cap = [-1,0,0,-1,-1,0,0,0] := by
  rw [mysql_checked_mysql_validate_typed, mysql_checked_mysql_validate_into_typed,
      dite_eq_right (by decide +kernel), dite_eq_left (by change (!mysql_checked_valid_p_typed b.length o e f c mp cap) = true; rw [h]; rfl)]
  rfl

-- A failure writes only the status and its context, so every committed counter survives.
theorem prefix_rollback (m : List Int) (len : m.length = 8) (rc msgs : Int) (chunked : Bool) :
    mysql_checked_reject_typed m rc chunked msgs =
      rc :: ((m.drop 1).take 6 ++ [(if rc = -2 then 1 else 0) + (if chunked then 2 else 0) + (if 0 < msgs then 4 else 0)]) := by
  cases m with | nil => simp at len | cons a m =>
  cases m with | nil => simp at len | cons b m =>
  cases m with | nil => simp at len | cons c m =>
  cases m with | nil => simp at len | cons d m =>
  cases m with | nil => simp at len | cons e m =>
  cases m with | nil => simp at len | cons f m =>
  cases m with | nil => simp at len | cons g m =>
  cases m with | nil => simp at len | cons h m =>
  cases m with | nil => simp [mysql_checked_reject_typed] | cons => simp at len

private theorem load_low (b : List Int) (i : Int) : -1 ≤ mysql_checked_load_typed b i ∧ mysql_checked_load_typed b i ≤ 255 := by
  unfold mysql_checked_load_typed
  split
  · simp only [aU8VecRefTyped, aU8Wrap]; split <;> omega
  · omega

private theorem load_ref (b : List Int) (i : Int) (h : 0 ≤ i) (k : i < b.length) :
    mysql_checked_load_typed b i = b[i.toNat]?.getD 0 % 256 := by
  simp [mysql_checked_load_typed, h, k, show ¬ i < 0 by omega]

private theorem load_in (b : List Int) (i : Int) (h : 0 ≤ i) (k : i < b.length) : 0 ≤ mysql_checked_load_typed b i := by
  rw [load_ref b i h k]; omega

private theorem u24_low (b : List Int) (p : Int) (h : 0 ≤ p) (k : p + 3 ≤ b.length) : 0 ≤ mysql_checked_u24_typed b p := by
  have := load_in b p h (by omega)
  have := load_in b (p+1) (by omega) (by omega)
  have := load_in b (p+2) (by omega) (by omega)
  unfold mysql_checked_u24_typed; omega

private theorem chunk_shift (d c : Int) (h : 0 < c) : d / c = (d - c) / c + 1 := by
  have e := Int.add_mul_ediv_right (d - c) 1 (show c ≠ 0 by omega)
  rwa [Int.one_mul, Int.sub_add_cancel] at e

private theorem chunk_rest (d c : Int) : (d - c) % c = d % c := by
  have e := Int.add_mul_emod_self_right (d - c) 1 c
  rw [Int.one_mul, Int.sub_add_cancel] at e; exact e.symm

-- An accepted run consists of full chunks and one shorter final chunk, all inside the slice and the budgets.
-- Every header has its own length, and the sequence id of chunk `j` is the first id plus `j`, modulo 256.
theorem framing_exact (b : List Int) (p e seq c cap n quota : Int) (hr : quota ≥ 0) (hp : 0 ≤ p) (he : e ≤ b.length)
    (hc : 1 ≤ c) (hs : 0 ≤ seq) (hs2 : seq ≤ 255) (hn : 0 ≤ n) (ok : 0 ≤ mysql_checked_chunks_typed b p e seq c cap n quota hr) :
    let d := mysql_checked_chunks_typed b p e seq c cap n quota hr - n
    0 ≤ d ∧ d / c + 1 ≤ quota ∧ n + d ≤ cap ∧ p + d + 4 * (d / c + 1) ≤ e ∧
    ∀ j, 0 ≤ j → j ≤ d / c → mysql_checked_load_typed b (p + (j * c + 4 * j) + 3) = (seq + j) % 256 ∧
      mysql_checked_u24_typed b (p + (j * c + 4 * j)) = if j = d / c then d % c else c := by
  fun_induction mysql_checked_chunks_typed b p e seq c cap n quota hr
  case case1 => omega
  case case2 => omega
  case case3 => omega
  case case4 => omega
  case case5 => omega
  case case6 =>
    rename_i p seq n quota req h1 h2 len h3 h4 h5 h6
    have low := u24_low b p hp (by omega)
    have d0 : mysql_checked_u24_typed b p / c = 0 := Int.ediv_eq_zero_of_lt low h6
    have m0 : mysql_checked_u24_typed b p % c = mysql_checked_u24_typed b p := Int.emod_eq_of_lt low h6
    simp only [Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not] at h3 h4
    dsimp only [len] at *
    simp only [show ∀ x y : Int, x + y - x = y by omega, d0, m0] at *
    refine ⟨low, by omega, by omega, by omega, ?_⟩
    intro j j0 j1
    have : j = 0 := by omega
    subst this
    simp only [Int.zero_mul, Int.mul_zero, Int.add_zero, h3, reduceIte, and_true]
    exact (Int.emod_eq_of_lt hs (by omega)).symm
  case case7 =>
    rename_i p seq n quota req h1 h2 len h3 h4 h5 h6 ih
    have low := u24_low b p hp (by omega)
    simp only [Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not] at h3 h4
    dsimp only [len] at *
    have full : mysql_checked_u24_typed b p = c := by omega
    have wrap : mysql_checked_seq_next_typed seq = (seq + 1) % 256 := by unfold mysql_checked_seq_next_typed; split <;> omega
    rw [full, wrap] at ih ok ⊢
    have t := ih (by omega) (by omega) (by omega) (by omega) ok
    generalize mysql_checked_chunks_typed b (p+4+c) e ((seq+1)%256) c cap (n+c) (quota-1) _ = r at *
    have sh := chunk_shift (r - n) c (by omega)
    have rs := chunk_rest (r - n) c
    rw [show r - n - c = r - (n + c) by omega] at sh rs
    obtain ⟨t1, t2, t3, t4, t5⟩ := t
    refine ⟨by omega, by omega, by omega, by omega, ?_⟩
    intro j j0 j1
    by_cases z : j = 0
    · subst z
      have q := Int.ediv_nonneg t1 (show 0 ≤ c by omega)
      simp only [Int.zero_mul, Int.mul_zero, Int.add_zero, h3]
      rw [ite_eq_right (by omega)]
      exact ⟨(Int.emod_eq_of_lt hs (by omega)).symm, full⟩
    · have s := t5 (j-1) (by omega) (by omega)
      have m := Int.sub_mul j 1 c
      rw [Int.one_mul] at m
      rw [m, show p + 4 + c + (j * c - c + 4 * (j - 1)) = p + (j * c + 4 * j) by omega] at s
      rw [s.1, s.2, sh, rs]
      refine ⟨by omega, ?_⟩
      by_cases l : j = (r - (n + c)) / c + 1
      · rw [ite_eq_left (by omega), ite_eq_left l]
      · rw [ite_eq_right (by omega), ite_eq_right l]

private theorem framing_total (b : List Int) (p e seq c cap quota : Int) (hr : quota ≥ 0) (hp : 0 ≤ p) (he : e ≤ b.length)
    (hc : 1 ≤ c) (hs : 0 ≤ seq) (hs2 : seq ≤ 255) (ok : 0 ≤ mysql_checked_chunks_typed b p e seq c cap 0 quota hr) :
    let n := mysql_checked_chunks_typed b p e seq c cap 0 quota hr
    n / c + 1 ≤ quota ∧ n ≤ cap ∧ p + n + 4 * (n / c + 1) ≤ e ∧
    ∀ j, 0 ≤ j → j ≤ n / c → mysql_checked_load_typed b (p + (j * c + 4 * j) + 3) = (seq + j) % 256 ∧
      mysql_checked_u24_typed b (p + (j * c + 4 * j)) = if j = n / c then n % c else c := by
  have t := framing_exact b p e seq c cap 0 quota hr hp he hc hs hs2 (by decide) ok
  dsimp only at t ⊢
  rw [Int.sub_zero] at t
  exact ⟨t.2.1, by omega, t.2.2.2.1, t.2.2.2.2⟩

-- Packet budget exhaustion takes precedence over truncation, even when fewer than 4 octets remain.
theorem chunks_quota_zero (b : List Int) (p e seq c cap n : Int) :
    mysql_checked_chunks_typed b p e seq c cap n 0 (by decide) = -4 := by
  rw [mysql_checked_chunks_typed]; simp

-- Commands restart at 0. A response continues, restarts at 1, or answers the client's reply to a greeting.
theorem start_iff (server : Bool) (tag seq msgs first prev : Int) :
    mysql_checked_start_p_typed server tag seq msgs first prev = true ↔
    if server then
      if tag = 10 then msgs = 0 ∧ seq = 0
      else msgs = 0 ∨ seq = 1 ∨ seq = (if prev = 255 then 0 else prev + 1) ∨ (msgs = 1 ∧ first = 10 ∧ seq = 2)
    else seq = 0 := by
  unfold mysql_checked_start_p_typed mysql_checked_seq_next_typed
  cases server <;> grind

private theorem oct_high (b : List Int) (p c i : Int) : -1 ≤ mysql_checked_oct_typed b p c i ∧ mysql_checked_oct_typed b p c i ≤ 255 := by
  unfold mysql_checked_oct_typed; exact load_low ..

-- Every octet of the logical payload lies inside the input.
def Mapped (b : List Int) (p c n : Int) := ∀ i, 0 ≤ i → i < n → 0 ≤ mysql_checked_oct_typed b p c i

private theorem floor_sound (v low : Int) (s : Bool) (h : 0 ≤ mysql_checked_floor_ok_typed v low s) :
    mysql_checked_floor_ok_typed v low s = v ∧ (s = true → low ≤ v) := by
  unfold mysql_checked_floor_ok_typed at *
  cases s <;> simp at * ; split at h <;> simp_all <;> omega

-- An accepted integer fits an Alien fixnum and its octets fit the payload. NULL and ERR leads never pass,
-- and strict mode accepts exactly the shortest width.
theorem lenenc_sound (b : List Int) (p c i n : Int) (strict : Bool) (hi : 0 ≤ i) (map : Mapped b p c n)
    (ok : 0 ≤ mysql_checked_lenenc_typed b p c i n strict) :
    let v := mysql_checked_lenenc_typed b p c i n strict
    let k := mysql_checked_int_size_typed (mysql_checked_oct_typed b p c i)
    v ≤ 1152921504606846975 ∧ 1 ≤ k ∧ i + k ≤ n ∧ mysql_checked_oct_typed b p c i ≠ 251 ∧ mysql_checked_oct_typed b p c i ≠ 255 ∧
    v = (if k = 1 then mysql_checked_oct_typed b p c i else if k = 3 then mysql_checked_le2_typed b p c (i+1)
      else if k = 4 then mysql_checked_le2_typed b p c (i+1) + 65536 * mysql_checked_oct_typed b p c (i+3)
      else mysql_checked_le4_typed b p c (i+1) + 4294967296 * mysql_checked_le4_typed b p c (i+5)) ∧
    (strict = true → mysql_checked_mysql_lenenc_size_typed v = k) := by
  have r := fun j => oct_high b p c j
  have k0 : ∀ a, mysql_checked_int_size_typed a = 0 ∨ mysql_checked_int_size_typed a = 1 ∧ 0 ≤ a ∧ a < 251 ∨ mysql_checked_int_size_typed a = 3 ∧ a = 252 ∨
      mysql_checked_int_size_typed a = 4 ∧ a = 253 ∨ mysql_checked_int_size_typed a = 9 ∧ a = 254 := by
    intro a; unfold mysql_checked_int_size_typed; grind
  have k1 := k0 (mysql_checked_oct_typed b p c i)
  dsimp only
  unfold mysql_checked_lenenc_typed at ok ⊢
  by_cases h : i ≥ n
  · rw [dite_eq_left h] at ok; omega
  rw [dite_eq_right h] at ok ⊢
  dsimp only at ok ⊢
  generalize mysql_checked_int_size_typed (mysql_checked_oct_typed b p c i) = k at *
  by_cases h1 : k = 0
  · rw [dite_eq_left h1] at ok; omega
  rw [dite_eq_right h1] at ok ⊢
  by_cases h2 : k > n - i
  · rw [dite_eq_left h2] at ok; omega
  rw [dite_eq_right h2] at ok ⊢
  by_cases h3 : k = 1
  · rw [dite_eq_left h3] at ok ⊢
    unfold mysql_checked_mysql_lenenc_size_typed
    grind
  rw [dite_eq_right h3] at ok ⊢
  have m := fun j (h : i ≤ j) (h' : j < i + k) => map j (by omega) (by omega)
  have m1 := m (i+1) (by omega) (by omega)
  have m2 := m (i+2) (by omega) (by omega)
  have r1 := r (i+1)
  have r2 := r (i+2)
  have r3 := r (i+3)
  by_cases h4 : k = 3
  · rw [dite_eq_left h4] at ok ⊢
    obtain ⟨e, s⟩ := floor_sound _ _ _ ok
    rw [e] at ok ⊢
    unfold mysql_checked_le2_typed at *
    simp only [show i + 1 + 1 = i + 2 by omega] at *
    refine ⟨by omega, by omega, by omega, by omega, by omega, by simp [h4], ?_⟩
    intro t; have := s t
    unfold mysql_checked_mysql_lenenc_size_typed; grind
  rw [dite_eq_right h4] at ok ⊢
  by_cases h5 : k = 4
  · have m3 := m (i+3) (by omega) (by omega)
    rw [dite_eq_left h5] at ok ⊢
    obtain ⟨e, s⟩ := floor_sound _ _ _ ok
    rw [e] at ok ⊢
    unfold mysql_checked_le2_typed at *
    simp only [show i + 1 + 1 = i + 2 by omega] at *
    refine ⟨by omega, by omega, by omega, by omega, by omega, by simp [h5], ?_⟩
    intro t; have := s t
    unfold mysql_checked_mysql_lenenc_size_typed; grind
  rw [dite_eq_right h5] at ok ⊢
  by_cases h6 : mysql_checked_oct_typed b p c (i+8) > 15
  · rw [dite_eq_left h6] at ok; omega
  rw [dite_eq_right h6] at ok ⊢
  have m3 := m (i+3) (by omega) (by omega)
  have m4 := m (i+4) (by omega) (by omega)
  have m5 := m (i+5) (by omega) (by omega)
  have m6 := m (i+6) (by omega) (by omega)
  have m7 := m (i+7) (by omega) (by omega)
  have m8 := m (i+8) (by omega) (by omega)
  have r4 := r (i+4)
  have r5 := r (i+5)
  have r6 := r (i+6)
  have r7 := r (i+7)
  obtain ⟨e, s⟩ := floor_sound _ _ _ ok
  rw [e] at ok ⊢
  clear e k0 r m
  unfold mysql_checked_le4_typed mysql_checked_le2_typed at *
  simp only [Int.add_assoc, Int.reduceAdd] at *
  refine ⟨by omega, by omega, by omega, by omega, by omega, by simp [h3, h4, h5], ?_⟩
  intro t; have := s t
  unfold mysql_checked_mysql_lenenc_size_typed
  rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega)]
  omega

private theorem fulls_eq (i c : Int) (h : 0 ≤ i) (k : 1 ≤ c) : mysql_checked_fulls_typed i c = i / c := by
  unfold mysql_checked_fulls_typed
  split <;> rename_i z <;> simp only [Bool.or_eq_true, decide_eq_true_eq] at z
  · exact (Int.ediv_eq_zero_of_lt h (by omega)).symm
  · exact Int.fdiv_eq_ediv_of_nonneg _ (by omega)

private theorem oct_flat (b : List Int) (p c i : Int) (h : i < c) : mysql_checked_oct_typed b p c i = mysql_checked_load_typed b (p + 4 + i) := by
  have : mysql_checked_fulls_typed i c = 0 := by unfold mysql_checked_fulls_typed; simp [h]
  unfold mysql_checked_oct_typed; rw [this, Int.mul_zero, Int.add_zero]

-- An accepted run maps every logical octet to an input octet, whatever headers lie between.
theorem framing_mapped (b : List Int) (p e seq c cap quota : Int) (hr : quota ≥ 0) (hp : 0 ≤ p) (he : e ≤ b.length)
    (hc : 1 ≤ c) (hs : 0 ≤ seq) (hs2 : seq ≤ 255) (ok : 0 ≤ mysql_checked_chunks_typed b p e seq c cap 0 quota hr) :
    Mapped b p c (mysql_checked_chunks_typed b p e seq c cap 0 quota hr) := by
  have t := framing_total b p e seq c cap quota hr hp he hc hs hs2 ok
  dsimp only at t
  generalize mysql_checked_chunks_typed b p e seq c cap 0 quota hr = n at *
  intro i i0 i1
  have q := fulls_eq i c i0 hc
  have m := Int.ediv_le_ediv (show 0 < c by omega) (show i ≤ n by omega)
  have q0 := Int.ediv_nonneg i0 (show 0 ≤ c by omega)
  unfold mysql_checked_oct_typed
  rw [q]
  exact load_in b _ (by omega) (by omega)

private theorem flat_mapped (b : List Int) (off e : Int) (h : 0 ≤ off) (k : e ≤ b.length) (small : e - off ≤ 1152921504606846975) :
    Mapped b (off - 4) 1152921504606846975 (e - off) := by
  intro i i0 i1
  rw [oct_flat _ _ _ _ (by omega)]
  exact load_in b _ (by omega) (by omega)

-- The public decoder reads only its slice, and a decoded value is a nonnegative fixnum in its shortest strict form.
theorem decode_sound (b : List Int) (off e : Int) (strict : Bool) (small : b.length ≤ 1152921504606846975)
    (ok : 0 ≤ mysql_checked_mysql_decode_lenenc_typed b off e strict) :
    let v := mysql_checked_mysql_decode_lenenc_typed b off e strict
    0 ≤ off ∧ e ≤ b.length ∧ v ≤ 1152921504606846975 ∧ 1 ≤ mysql_checked_int_size_typed (mysql_checked_load_typed b off) ∧
    off + mysql_checked_int_size_typed (mysql_checked_load_typed b off) ≤ e ∧ mysql_checked_load_typed b off ≠ 251 ∧ mysql_checked_load_typed b off ≠ 255 ∧
    (strict = true → mysql_checked_mysql_lenenc_size_typed v = mysql_checked_int_size_typed (mysql_checked_load_typed b off)) := by
  unfold mysql_checked_mysql_decode_lenenc_typed at ok ⊢
  by_cases h : (decide (off ≥ 0) && decide (off ≤ e) && decide (e ≤ aU8VecLenTyped b)) = true
  · rw [dite_eq_left h] at ok ⊢
    simp only [Bool.and_eq_true, decide_eq_true_eq] at h
    simp only [aU8VecLenTyped, Int.ofNat_eq_natCast] at h
    have t := lenenc_sound b (off-4) 1152921504606846975 0 (e-off) strict (by decide)
      (flat_mapped b off e (by omega) (by omega) (by omega)) ok
    dsimp only at t ⊢
    have z : mysql_checked_oct_typed b (off-4) 1152921504606846975 0 = mysql_checked_load_typed b off := by
      rw [oct_flat _ _ _ _ (by decide)]; congr 1; omega
    rw [z] at t
    exact ⟨by omega, by omega, t.1, t.2.1, by omega, t.2.2.2.1, t.2.2.2.2.1, t.2.2.2.2.2.2⟩
  · rw [dite_eq_right h] at ok; omega

-- A string ends inside the slice, after its length prefix and exactly the declared number of octets.
theorem decode_string_sound (b : List Int) (off e : Int) (strict : Bool) (ok : 0 ≤ mysql_checked_mysql_decode_lenenc_str_typed b off e strict) :
    let n := mysql_checked_mysql_decode_lenenc_typed b off e strict
    0 ≤ n ∧ mysql_checked_mysql_decode_lenenc_str_typed b off e strict = off + mysql_checked_int_size_typed (mysql_checked_load_typed b off) + n ∧
    mysql_checked_mysql_decode_lenenc_str_typed b off e strict ≤ e := by
  unfold mysql_checked_mysql_decode_lenenc_str_typed at ok ⊢
  dsimp only at ok ⊢
  by_cases h : mysql_checked_mysql_decode_lenenc_typed b off e strict < 0
  · rw [dite_eq_left h] at ok; omega
  rw [dite_eq_right h] at ok ⊢
  split at ok
  · omega
  · rename_i g; rw [dite_eq_right g]; omega

-- RFC 3629: an accepted sequence is the shortest form of one scalar value and never a surrogate.
theorem utf8_scalar (a b c d : Int) :
    (mysql_checked_width_typed a b c d = 0 ∨ mysql_checked_width_typed a b c d = 2 ∨ mysql_checked_width_typed a b c d = 3 ∨ mysql_checked_width_typed a b c d = 4) ∧
    (mysql_checked_width_typed a b c d = 2 → 128 ≤ (a-192)*64 + (b-128) ∧ (a-192)*64 + (b-128) < 2048 ∧ 128 ≤ b ∧ b < 192) ∧
    (mysql_checked_width_typed a b c d = 3 → 2048 ≤ (a-224)*4096 + (b-128)*64 + (c-128) ∧ (a-224)*4096 + (b-128)*64 + (c-128) < 65536 ∧
      ((a-224)*4096 + (b-128)*64 + (c-128) < 55296 ∨ 57344 ≤ (a-224)*4096 + (b-128)*64 + (c-128)) ∧ 128 ≤ b ∧ b < 192 ∧ 128 ≤ c ∧ c < 192) ∧
    (mysql_checked_width_typed a b c d = 4 → 65536 ≤ (a-240)*262144 + (b-128)*4096 + (c-128)*64 + (d-128) ∧
      (a-240)*262144 + (b-128)*4096 + (c-128)*64 + (d-128) < 1114112 ∧ 128 ≤ b ∧ b < 192 ∧ 128 ≤ c ∧ c < 192 ∧ 128 ≤ d ∧ d < 192) := by
  unfold mysql_checked_width_typed mysql_checked_between_typed
  simp only [dite_eq_ite, Bool.and_eq_true, decide_eq_true_eq, Bool.ite_false_right]
  repeat' split
  all_goals refine ⟨by omega, ?_, ?_, ?_⟩ <;> intro h <;> first | omega | (refine ⟨?_, ?_, ?_⟩ <;> omega)

-- Bidirectional RFC 3629 UTF-8 width characterization across every valid lead-byte range
-- (0x00..0x7F via char-size, and 0xC2..0xDF, 0xE0..0xEF, 0xF0..0xF4 via width, including 0xF2).
theorem utf8_width_iff (b : List Int) (p c i n a x y z : Int) :
    (mysql_checked_oct_typed b p c i = a →
      (a = 0 → mysql_checked_char_size_typed b p c i n true = 0) ∧
      (1 ≤ a ∧ a ≤ 127 → mysql_checked_char_size_typed b p c i n true = 1)) ∧
    (mysql_checked_width_typed a x y z = 2 ↔
      194 ≤ a ∧ a ≤ 223 ∧ 128 ≤ x ∧ x ≤ 191) ∧
    (mysql_checked_width_typed a x y z = 3 ↔
      ((a = 224 ∧ 160 ≤ x ∧ x ≤ 191) ∨
       (225 ≤ a ∧ a ≤ 236 ∧ 128 ≤ x ∧ x ≤ 191) ∨
       (a = 237 ∧ 128 ≤ x ∧ x ≤ 159) ∨
       (238 ≤ a ∧ a ≤ 239 ∧ 128 ≤ x ∧ x ≤ 191)) ∧
      128 ≤ y ∧ y ≤ 191) ∧
    (mysql_checked_width_typed a x y z = 4 ↔
      ((a = 240 ∧ 144 ≤ x ∧ x ≤ 191) ∨
       (241 ≤ a ∧ a ≤ 243 ∧ 128 ≤ x ∧ x ≤ 191) ∨
       (a = 244 ∧ 128 ≤ x ∧ x ≤ 143)) ∧
      128 ≤ y ∧ y ≤ 191 ∧ 128 ≤ z ∧ z ≤ 191) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro ha
    unfold mysql_checked_char_size_typed
    rw [ha]
    refine ⟨?_, ?_⟩
    · intro h0; subst h0; simp only [Int.le_refl, reduceDIte]
    · intro h1
      rw [dite_eq_right (by omega), dite_eq_left (by simp only [Bool.not_true, Bool.false_or, decide_eq_true_eq]; omega)]
  all_goals
    unfold mysql_checked_width_typed mysql_checked_between_typed
    simp only [dite_eq_ite, Bool.and_eq_true, decide_eq_true_eq, Bool.ite_false_right]
    repeat' split
    all_goals grind

private theorem char_sound (b : List Int) (p c i n : Int) (utf : Bool) (h : 0 < mysql_checked_char_size_typed b p c i n utf) :
    ∀ j, i ≤ j → j < i + mysql_checked_char_size_typed b p c i n utf → j < n ∨ j = i → 0 < mysql_checked_oct_typed b p c j := by
  unfold mysql_checked_char_size_typed at h ⊢
  dsimp only at h ⊢
  by_cases h1 : mysql_checked_oct_typed b p c i ≤ 0
  · rw [dite_eq_left h1] at h; omega
  rw [dite_eq_right h1] at h ⊢
  by_cases h2 : (!utf || decide (mysql_checked_oct_typed b p c i < 128)) = true
  · rw [dite_eq_left h2]
    intro j j0 j1 _
    rw [show j = i by omega]; omega
  rw [dite_eq_right h2] at h ⊢
  have w := utf8_scalar (mysql_checked_oct_typed b p c i) (mysql_checked_peek_typed b p c (i+1) n) (mysql_checked_peek_typed b p c (i+2) n) (mysql_checked_peek_typed b p c (i+3) n)
  have k : ∀ j, j < n → mysql_checked_peek_typed b p c j n = mysql_checked_oct_typed b p c j := by intro j g; unfold mysql_checked_peek_typed; rw [dite_eq_left g]
  intro j j0 j1 j2
  generalize mysql_checked_width_typed _ _ _ _ = s at *
  by_cases z : j = i
  · rw [z]; omega
  have := k j (by omega)
  have o : j = i+1 ∨ j = i+2 ∨ j = i+3 := by omega
  rcases o with o | o | o <;> subst o <;> rw [← this] <;> omega

-- Accepted text has no NUL and no octet outside the payload, in either mode.
theorem text_sound (b : List Int) (p c i n : Int) (utf : Bool) (left : Int) (hl : left ≥ 0)
    (ok : mysql_checked_text_p_typed b p c i n utf left hl = true) : i ≤ n ∧ ∀ j, i ≤ j → j < n → 0 < mysql_checked_oct_typed b p c j := by
  fun_induction mysql_checked_text_p_typed b p c i n utf left hl
  case case1 => simp at ok; exact ⟨by omega, by intro j _ _; omega⟩
  case case2 => simp at ok
  case case3 =>
    rename_i i left req h1 h2 k h3 ih
    obtain ⟨t1, t2⟩ := ih ok
    refine ⟨by omega, ?_⟩
    intro j j0 j1
    by_cases g : j < i + k
    · exact char_sound b p c i n utf h3 j j0 g (Or.inl j1)
    · exact t2 j (by omega) j1
  case case4 => simp at ok

private theorem text_nul_free (b : List Int) (p c i n : Int) (s : Bool) (ok : 0 ≤ mysql_checked_text_typed b p c i n s) :
    i ≤ n ∧ ∀ j, i ≤ j → j < n → 0 < mysql_checked_oct_typed b p c j := by
  unfold mysql_checked_text_typed at ok
  by_cases h : i ≤ n
  · rw [dite_eq_left h] at ok
    split at ok
    · rename_i g; exact text_sound _ _ _ _ _ _ _ _ g
    · omega
  · rw [dite_eq_right h, dite_eq_right (by decide)] at ok; omega

-- The first NUL ends the string, and strict mode keeps the string printable ASCII.
theorem string_end_sound (b : List Int) (p c i : Int) (strict : Bool) (left : Int) (hl : left ≥ 0)
    (ok : 0 ≤ mysql_checked_string_end_typed b p c i strict left hl) (hi : 0 ≤ i) :
    let r := mysql_checked_string_end_typed b p c i strict left hl
    i < r ∧ r ≤ i + left ∧ mysql_checked_oct_typed b p c (r-1) = 0 ∧
    ∀ j, i ≤ j → j < r-1 → mysql_checked_oct_typed b p c j ≠ 0 ∧ (strict = true → 32 ≤ mysql_checked_oct_typed b p c j ∧ mysql_checked_oct_typed b p c j ≤ 126) := by
  fun_induction mysql_checked_string_end_typed b p c i strict left hl
  case case1 => omega
  case case2 =>
    rename_i i left req h1 a h2
    dsimp only
    refine ⟨by omega, by omega, by rw [Int.add_sub_cancel]; exact h2, by intro j _ _; omega⟩
  case case3 => omega
  case case4 =>
    rename_i i left req h1 a h2 h3 ih
    have t := ih ok (by omega)
    dsimp only at t ⊢
    obtain ⟨t1, t2, t3, t4⟩ := t
    refine ⟨by omega, by omega, t3, ?_⟩
    intro j j0 j1
    by_cases z : j = i
    · subst z
      refine ⟨h2, ?_⟩
      intro s
      have g : mysql_checked_between_typed (mysql_checked_oct_typed b p c j) 32 126 = true := by
        cases g : mysql_checked_between_typed (mysql_checked_oct_typed b p c j) 32 126 with
        | true => rfl
        | false => rw [dite_eq_left s, show mysql_checked_between_typed a 32 126 = false from g] at h3; exact absurd rfl h3
      simp only [mysql_checked_between_typed, Bool.and_eq_true, decide_eq_true_eq] at g; exact g
    · exact t4 j (by omega) j1

private theorem zeros_sound (b : List Int) (p c i left : Int) (hl : left ≥ 0) (ok : mysql_checked_zeros_p_typed b p c i left hl = true) :
    ∀ j, i ≤ j → j < i + left → mysql_checked_oct_typed b p c j = 0 := by
  fun_induction mysql_checked_zeros_p_typed b p c i left hl
  case case1 => intro j _ _; omega
  case case2 =>
    rename_i i left req h1 h2 ih
    intro j j0 j1
    by_cases z : j = i
    · rw [z]; exact h2
    · exact ih ok j (by omega) (by omega)
  case case3 => simp at ok

private theorem state_char (a : Int) (h : mysql_checked_state_char_p_typed a = true) : 48 ≤ a ∧ a ≤ 57 ∨ 65 ≤ a ∧ a ≤ 90 := by
  unfold mysql_checked_state_char_p_typed mysql_checked_between_typed at h
  simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, dite_eq_ite, Bool.ite_true_left] at h
  exact h

private theorem and_split {P : Prop} [Decidable P] {t : Bool} (h : (if _ : P then t else false) = true) : P ∧ t = true := by
  by_cases p : P
  · rw [dite_eq_left p] at h; exact ⟨p, h⟩
  · rw [dite_eq_right p] at h; exact absurd h (by decide)

private theorem sqlstate_sound (b : List Int) (p c i : Int) (h : mysql_checked_sqlstate_p_typed b p c i = true) :
    mysql_checked_oct_typed b p c i = 35 ∧ ∀ j, 1 ≤ j → j ≤ 5 →
      48 ≤ mysql_checked_oct_typed b p c (i+j) ∧ mysql_checked_oct_typed b p c (i+j) ≤ 57 ∨ 65 ≤ mysql_checked_oct_typed b p c (i+j) ∧ mysql_checked_oct_typed b p c (i+j) ≤ 90 := by
  unfold mysql_checked_sqlstate_p_typed at h
  obtain ⟨h0, h⟩ := and_split h
  obtain ⟨h1, h⟩ := and_split h
  obtain ⟨h2, h⟩ := and_split h
  obtain ⟨h3, h⟩ := and_split h
  obtain ⟨h4, h5⟩ := and_split h
  refine ⟨h0, ?_⟩
  intro j j0 j1
  have o : j = 1 ∨ j = 2 ∨ j = 3 ∨ j = 4 ∨ j = 5 := by omega
  rcases o with o | o | o | o | o <;> subst o <;> apply state_char <;> assumption

-- An OK body holds two valid integers, and under protocol 4.1 four more octets, so at least seven in all.
theorem ok_sound (b : List Int) (p c n f : Int) (map : Mapped b p c n) (ok : 0 ≤ mysql_checked_ok_body_typed b p c n f) :
    let strict := mysql_checked_on_p_typed f 4
    let i := 1 + mysql_checked_int_size_typed (mysql_checked_oct_typed b p c 1)
    let q := i + mysql_checked_int_size_typed (mysql_checked_oct_typed b p c i)
    0 ≤ mysql_checked_lenenc_typed b p c 1 n strict ∧ mysql_checked_lenenc_typed b p c 1 n strict ≤ 1152921504606846975 ∧
    0 ≤ mysql_checked_lenenc_typed b p c i n strict ∧ mysql_checked_lenenc_typed b p c i n strict ≤ 1152921504606846975 ∧
    2 ≤ i ∧ 3 ≤ q ∧ q ≤ n ∧ (mysql_checked_on_p_typed f 2 = true → q + 4 ≤ n ∧ 7 ≤ n) := by
  unfold mysql_checked_ok_body_typed at ok
  dsimp only at ok ⊢
  by_cases h1 : mysql_checked_lenenc_typed b p c 1 n (mysql_checked_on_p_typed f 4) < 0
  · rw [dite_eq_left h1] at ok; omega
  rw [dite_eq_right h1] at ok
  have t := lenenc_sound b p c 1 n (mysql_checked_on_p_typed f 4) (by decide) map (by omega)
  dsimp only at t
  generalize mysql_checked_int_size_typed (mysql_checked_oct_typed b p c 1) = k at *
  by_cases h2 : mysql_checked_lenenc_typed b p c (1+k) n (mysql_checked_on_p_typed f 4) < 0
  · rw [dite_eq_left h2] at ok; omega
  rw [dite_eq_right h2] at ok
  have s := lenenc_sound b p c (1+k) n (mysql_checked_on_p_typed f 4) (by omega) map (by omega)
  dsimp only at s
  generalize mysql_checked_int_size_typed (mysql_checked_oct_typed b p c (1+k)) = w at *
  refine ⟨by omega, t.1, by omega, s.1, by omega, by omega, by omega, ?_⟩
  intro four
  simp only [four, dite_eq_ite, ite_true, decide_eq_true_eq] at ok
  split at ok <;> omega

-- An error always carries its code and NUL-free text; under protocol 4.1 also the marker and an uppercase SQLSTATE.
theorem err_sound (b : List Int) (p c n f : Int) (ok : 0 ≤ mysql_checked_err_body_typed b p c n f) :
    3 ≤ n ∧ (mysql_checked_on_p_typed f 2 = false → ∀ j, 3 ≤ j → j < n → 0 < mysql_checked_oct_typed b p c j) ∧
    (mysql_checked_on_p_typed f 2 = true → 9 ≤ n ∧ mysql_checked_oct_typed b p c 3 = 35 ∧
      (∀ j, 1 ≤ j → j ≤ 5 → 48 ≤ mysql_checked_oct_typed b p c (3+j) ∧ mysql_checked_oct_typed b p c (3+j) ≤ 57 ∨ 65 ≤ mysql_checked_oct_typed b p c (3+j) ∧ mysql_checked_oct_typed b p c (3+j) ≤ 90) ∧
      ∀ j, 9 ≤ j → j < n → 0 < mysql_checked_oct_typed b p c j) := by
  unfold mysql_checked_err_body_typed at ok
  cases four : mysql_checked_on_p_typed f 2 <;> rw [four] at ok
  · simp only [dite_eq_ite, Bool.false_eq_true, ite_false] at ok
    split at ok
    · omega
    · refine ⟨by omega, fun _ => (text_nul_free _ _ _ _ _ _ ok).2, by simp⟩
  · simp only [dite_eq_ite, ite_true] at ok
    split at ok
    · omega
    split at ok
    · omega
    · rename_i h1 h2
      simp only [Bool.not_eq_true', Bool.not_eq_false] at h2
      have s := sqlstate_sound b p c 3 h2
      exact ⟨by omega, by simp, fun _ => ⟨by omega, s.1, s.2, (text_nul_free _ _ _ _ _ _ ok).2⟩⟩

-- Second scramble part: nothing without CLIENT_SECURE_CONNECTION, otherwise max(13, length - 8).
theorem scramble_length (low len : Int) :
    mysql_checked_scramble_typed low len = if mysql_checked_on_p_typed low 32768 = true then max 13 (len - 8) else 0 := by
  unfold mysql_checked_scramble_typed
  cases mysql_checked_on_p_typed low 32768 <;> simp <;> omega

private theorem plugin_sound (b : List Int) (p c q n : Int) (plug strict : Bool) (hq : 0 ≤ q)
    (ok : 0 ≤ (let e := if h : q > n then -7 else if _h : plug = true then mysql_checked_string_end_typed b p c q strict (n-q) (by omega) else q
      if _h : e < 0 then e else if _h : e = n then 0 else -7)) :
    if plug = true then
      q < n ∧ mysql_checked_oct_typed b p c (n-1) = 0 ∧
      ∀ j, q ≤ j → j < n-1 → mysql_checked_oct_typed b p c j ≠ 0 ∧ (strict = true → 32 ≤ mysql_checked_oct_typed b p c j ∧ mysql_checked_oct_typed b p c j ≤ 126)
    else q = n := by
  dsimp only at ok
  by_cases h5 : q > n
  · rw [dite_eq_left h5] at ok; simp at ok
  rw [dite_eq_right h5] at ok
  cases plug
  · simp only [dite_eq_ite, Bool.false_eq_true, ite_false] at ok ⊢
    split at ok
    · omega
    split at ok <;> omega
  · simp only [dite_eq_ite, ite_true] at ok ⊢
    by_cases h6 : mysql_checked_string_end_typed b p c q strict (n-q) (by omega) < 0
    · rw [ite_eq_left h6] at ok; omega
    rw [ite_eq_right h6] at ok
    by_cases h7 : mysql_checked_string_end_typed b p c q strict (n-q) (by omega) = n
    · have t := string_end_sound b p c q strict (n-q) (by omega) (by omega) (by omega)
      dsimp only at t
      rw [h7] at t
      exact ⟨t.1, t.2.2.1, t.2.2.2⟩
    · rw [ite_eq_right h7] at ok; omega

-- A greeting is laid out exactly: version, 31 fixed octets with a zero filler, reserved auth_len = 0 in strict mode
-- when CLIENT_PLUGIN_AUTH is clear, the scramble tail its capability bits call for (fixed 13 when CLIENT_PLUGIN_AUTH
-- is clear), then either the end of the payload or one NUL-terminated plugin name that ends there.
theorem handshake_sound (b : List Int) (p c n f : Int) (ok : 0 ≤ mysql_checked_handshake_typed b p c n f) :
    let strict := mysql_checked_on_p_typed f 4
    ∃ z, 2 ≤ z ∧ mysql_checked_oct_typed b p c (z-1) = 0 ∧
      (∀ j, 1 ≤ j → j < z-1 → mysql_checked_oct_typed b p c j ≠ 0 ∧ (strict = true → 32 ≤ mysql_checked_oct_typed b p c j ∧ mysql_checked_oct_typed b p c j ≤ 126)) ∧
      mysql_checked_oct_typed b p c (z+12) = 0 ∧ (strict = true → ∀ j, z+21 ≤ j → j < z+31 → mysql_checked_oct_typed b p c j = 0) ∧
      let plug := mysql_checked_on_p_typed (mysql_checked_le2_typed b p c (z+18)) 8
      (strict = true → plug = false → mysql_checked_oct_typed b p c (z+20) = 0) ∧
      let q := z + 31 + (if mysql_checked_on_p_typed (mysql_checked_le2_typed b p c (z+13)) 32768 = true then
        if plug = true then max 13 (mysql_checked_oct_typed b p c (z+20) - 8) else 13 else 0)
      if plug = true then
        q < n ∧ mysql_checked_oct_typed b p c (n-1) = 0 ∧
        ∀ j, q ≤ j → j < n-1 → mysql_checked_oct_typed b p c j ≠ 0 ∧ (strict = true → 32 ≤ mysql_checked_oct_typed b p c j ∧ mysql_checked_oct_typed b p c j ≤ 126)
      else q = n := by
  unfold mysql_checked_handshake_typed at ok
  dsimp only at ok ⊢
  by_cases h0 : n < 1
  · rw [dite_eq_left h0] at ok; omega
  rw [dite_eq_right h0] at ok
  by_cases h1 : mysql_checked_string_end_typed b p c 1 (mysql_checked_on_p_typed f 4) (n-1) < 0
  · rw [dite_eq_left h1] at ok; omega
  rw [dite_eq_right h1] at ok
  have s := string_end_sound b p c 1 (mysql_checked_on_p_typed f 4) (n-1) (by omega) (by omega) (by decide)
  dsimp only at s
  generalize mysql_checked_string_end_typed b p c 1 (mysql_checked_on_p_typed f 4) (n-1) = z at *
  obtain ⟨s1, s2, s3, s4⟩ := s
  refine ⟨z, by omega, s3, s4, ?_⟩
  unfold mysql_checked_handshake_tail_typed at ok
  by_cases h2 : n - z < 31
  · rw [dite_eq_left h2] at ok; omega
  rw [dite_eq_right h2] at ok
  by_cases h3 : mysql_checked_oct_typed b p c (z+12) = 0
  · rw [dite_eq_right (by simp only [h3]; decide)] at ok
    refine ⟨h3, ?_⟩
    by_cases h4 : (if _h : mysql_checked_on_p_typed f 4 = true then !mysql_checked_zeros_p_typed b p c (z+21) 10 (by decide) else false) = true
    · rw [dite_eq_left h4] at ok; omega
    rw [dite_eq_right h4] at ok
    dsimp only at ok ⊢
    by_cases h4b : (((mysql_checked_on_p_typed f 4) && (!(mysql_checked_on_p_typed (mysql_checked_le2_typed b p c (z+18)) 8))) && (!(decide (mysql_checked_oct_typed b p c (z+20) = 0)))) = true
    · rw [dite_eq_left h4b] at ok; omega
    rw [dite_eq_right h4b] at ok
    refine ⟨?_, ?_, ?_⟩
    · intro st j j0 j1
      rw [dite_eq_left st] at h4
      have g : mysql_checked_zeros_p_typed b p c (z+21) 10 (by decide) = true := by
        cases g : mysql_checked_zeros_p_typed b p c (z+21) 10 (by decide) with
        | true => rfl
        | false => rw [g] at h4; exact absurd rfl h4
      exact zeros_sound _ _ _ _ _ _ g j j0 (by omega)
    · intro st np
      simp only [st, np, Bool.not_false, Bool.and_true, Bool.true_and, Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not] at h4b
      exact h4b
    · have sc_eq : (if mysql_checked_on_p_typed (mysql_checked_le2_typed b p c (z+13)) 32768 = true then
          if mysql_checked_on_p_typed (mysql_checked_le2_typed b p c (z+18)) 8 = true then max 13 (mysql_checked_oct_typed b p c (z+20) - 8) else 13 else 0) =
          mysql_checked_scramble_typed (mysql_checked_le2_typed b p c (z+13))
            (if _h : mysql_checked_on_p_typed (mysql_checked_le2_typed b p c (z+18)) 8 = true then mysql_checked_oct_typed b p c (z+20) else 0) := by
        rw [scramble_length]
        cases mysql_checked_on_p_typed (mysql_checked_le2_typed b p c (z+13)) 32768 <;>
          cases mysql_checked_on_p_typed (mysql_checked_le2_typed b p c (z+18)) 8 <;> simp <;> omega
      rw [sc_eq]
      have low : 0 ≤ mysql_checked_scramble_typed (mysql_checked_le2_typed b p c (z+13))
          (if _h : mysql_checked_on_p_typed (mysql_checked_le2_typed b p c (z+18)) 8 = true then mysql_checked_oct_typed b p c (z+20) else 0) := by
        rw [scramble_length]; split <;> omega
      exact plugin_sound b p c _ n _ _ (by omega) ok
  · rw [dite_eq_left (by simp only [h3, decide_false]; decide)] at ok; omega

private theorem execute_sound (b : List Int) (p c n : Int) (ok : 0 ≤ mysql_checked_execute_typed b p c n) :
    10 ≤ n ∧ mysql_checked_oct_typed b p c 5 ∈ [0,1,2,4,8,9,10,12] ∧ mysql_checked_le4_typed b p c 6 = 1 := by
  unfold mysql_checked_execute_typed mysql_checked_between_typed at ok
  simp only [dite_eq_ite, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, List.mem_cons, List.not_mem_nil, or_false] at ok ⊢
  split at ok
  · omega
  · split at ok
    · rename_i h1 h2
      have hf : Int.fmod (mysql_checked_oct_typed b p c 5) 8 = mysql_checked_oct_typed b p c 5 % 8 :=
        Int.fmod_eq_emod_of_nonneg _ (by decide)
      rw [hf] at ok
      grind
    · simp only [Bool.false_eq_true, reduceIte] at ok; omega

-- Accepted client payloads, one line per supported command.
theorem command_sound (b : List Int) (p c n f : Int) (ok : 0 ≤ mysql_checked_command_typed b p c n f) :
    let tag := mysql_checked_oct_typed b p c 0
    let text := ∀ j, 1 ≤ j → j < n → 0 < mysql_checked_oct_typed b p c j
    (tag ∈ [1,14,31] ∧ n = 1) ∨ (tag ∈ [2,22] ∧ 2 ≤ n ∧ text) ∨
    (tag = 3 ∧ 1 ≤ n ∧ (mysql_checked_on_p_typed f 4 = true → 2 ≤ n) ∧ text) ∨
    (tag = 23 ∧ 10 ≤ n ∧ mysql_checked_oct_typed b p c 5 ∈ [0,1,2,4,8,9,10,12] ∧ mysql_checked_le4_typed b p c 6 = 1) ∨ (tag = 25 ∧ n = 5) := by
  unfold mysql_checked_command_typed at ok
  dsimp only at ok ⊢
  have ex := execute_sound b p c n
  have tx := text_nul_free b p c 1 n (mysql_checked_on_p_typed f 4)
  simp only [dite_eq_ite, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, List.mem_cons, List.not_mem_nil, or_false] at ok ex ⊢
  split at ok
  · split at ok <;> grind
  split at ok
  · split at ok
    · omega
    · have := tx ok; exact Or.inr (Or.inl ⟨by assumption, by omega, this.2⟩)
  split at ok
  · split at ok
    · omega
    · rename_i h
      have := tx ok
      refine Or.inr (Or.inr (Or.inl ⟨by assumption, this.1, ?_, this.2⟩))
      intro s; rw [s] at h; simp at h; omega
  split at ok
  · exact Or.inr (Or.inr (Or.inr (Or.inl ⟨by assumption, ex ok⟩)))
  split at ok
  · split at ok <;> grind
  · omega

-- Accepted server payloads. Tag 254 is EOF or OK according to CLIENT_DEPRECATE_EOF, never both (and 0xFE OK requires 7 <= n < 0xFFFFFF), and a greeting needs its flag.
theorem reply_sound (b : List Int) (p c n f : Int) (ok : 0 ≤ mysql_checked_reply_typed b p c n f) :
    let tag := mysql_checked_oct_typed b p c 0
    (tag = 0 ∧ 0 ≤ mysql_checked_ok_body_typed b p c n f) ∨ (tag = 255 ∧ 0 ≤ mysql_checked_err_body_typed b p c n f) ∨
    (tag = 254 ∧ mysql_checked_on_p_typed f 16 = false ∧ n = if mysql_checked_on_p_typed f 2 = true then 5 else 1) ∨
    (tag = 254 ∧ mysql_checked_on_p_typed f 16 = true ∧ 7 ≤ n ∧ n < 16777215 ∧ 0 ≤ mysql_checked_ok_body_typed b p c n f) ∨
    (tag = 10 ∧ mysql_checked_on_p_typed f 8 = true ∧ 0 ≤ mysql_checked_handshake_typed b p c n f) := by
  unfold mysql_checked_reply_typed at ok
  dsimp only at ok ⊢
  simp only [dite_eq_ite, Bool.not_eq_true', Bool.or_eq_true, decide_eq_true_eq] at ok
  cases h16 : mysql_checked_on_p_typed f 16 <;> cases h8 : mysql_checked_on_p_typed f 8 <;> rw [h16, h8] at ok <;> simp only [reduceIte, Bool.true_eq_false, Bool.false_eq_true] at ok <;> grind

-- A committed message: a complete chunk run with a nonempty payload, a legal first id and an accepted body.
def Message (b : List Int) (p e f c cap msgs first prev quota n : Int) : Prop :=
  ∃ hr : quota ≥ 0, n = mysql_checked_chunks_typed b p e (mysql_checked_load_typed b (p+3)) c cap 0 quota hr ∧ 0 < n ∧
    mysql_checked_start_p_typed (mysql_checked_on_p_typed f 1) (mysql_checked_oct_typed b p c 0) (mysql_checked_load_typed b (p+3)) msgs first prev = true ∧
    0 ≤ (if mysql_checked_on_p_typed f 1 = true then mysql_checked_reply_typed b p c n f else mysql_checked_command_typed b p c n f)

theorem message_sound (b : List Int) (p e f c cap msgs first prev quota : Int) (hr : quota ≥ 0)
    (ok : 0 ≤ mysql_checked_message_typed b p e f c cap msgs first prev quota hr) :
    Message b p e f c cap msgs first prev quota (mysql_checked_message_typed b p e f c cap msgs first prev quota hr) := by
  unfold mysql_checked_message_typed at ok ⊢
  dsimp only at ok ⊢
  by_cases h1 : mysql_checked_chunks_typed b p e (mysql_checked_load_typed b (p+3)) c cap 0 quota hr < 0
  · rw [dite_eq_left h1] at ok; omega
  rw [dite_eq_right h1] at ok ⊢
  by_cases h2 : mysql_checked_chunks_typed b p e (mysql_checked_load_typed b (p+3)) c cap 0 quota hr = 0
  · rw [dite_eq_left h2] at ok; omega
  rw [dite_eq_right h2] at ok ⊢
  by_cases h3 : (!mysql_checked_start_p_typed (mysql_checked_on_p_typed f 1) (mysql_checked_oct_typed b p c 0) (mysql_checked_load_typed b (p+3)) msgs first prev) = true
  · rw [dite_eq_left h3] at ok; omega
  rw [dite_eq_right h3] at ok ⊢
  simp only [dite_eq_ite] at ok ⊢
  by_cases h4 : (if mysql_checked_on_p_typed f 1 = true then mysql_checked_reply_typed b p c (mysql_checked_chunks_typed b p e (mysql_checked_load_typed b (p+3)) c cap 0 quota hr) f
      else mysql_checked_command_typed b p c (mysql_checked_chunks_typed b p e (mysql_checked_load_typed b (p+3)) c cap 0 quota hr) f) < 0
  · rw [ite_eq_left h4] at ok; omega
  rw [ite_eq_right h4]
  exact ⟨hr, rfl, by omega, by simpa only [Bool.not_eq_true', Bool.not_eq_false] using h3, Int.not_lt.mp h4⟩

-- Every state the validator can reach: whole messages are committed one at a time, each inside the slice and the packet
-- budget. A failure replaces only the status and its exact error-flags context.
inductive Commits (b : List Int) (off e f c mp cap : Int) : Int → List Int → List Int → Prop where
  | done {m} : Commits b off e f c mp cap e m m
  | fail {p k used first seq big msgs rc chunked} : p < e → rc < 0 →
      (chunked = true → 4 ≤ e - p ∧ mysql_checked_u24_typed b p = c) →
      (∀ (hk : k < mp), rc = mysql_checked_message_typed b p e f c cap msgs first seq (mp - k) (by omega) ∧
        (chunked = true ↔ 4 ≤ e - p ∧ mysql_checked_u24_typed b p = c)) →
      (mp ≤ k → rc = -4 ∧ chunked = false) →
      Commits b off e f c mp cap p [0,k,used,first,seq,big,msgs,0]
        [rc,k,used,first,seq,big,msgs,(if rc = -2 then 1 else 0) + (if chunked then 2 else 0) + (if 0 < msgs then 4 else 0)]
  | commit {p k used first seq big msgs n out} : Message b p e f c cap msgs first seq (mp-k) n →
      k + (n / c + 1) ≤ mp → n ≤ cap → p + n + 4 * (n / c + 1) ≤ e →
      Commits b off e f c mp cap (p + n + 4 * (n / c + 1))
        [0, k + (n / c + 1), p + n + 4 * (n / c + 1) - off, if msgs = 0 then mysql_checked_oct_typed b p c 0 else first,
          (mysql_checked_load_typed b (p+3) + n / c) % 256, max big n, msgs + 1, 0] out →
      Commits b off e f c mp cap p [0,k,used,first,seq,big,msgs,0] out

private theorem reject_fail (b : List Int) (off e f c mp cap p k used first seq big msgs rc : Int) (chunked : Bool)
    (hpe : p < e) (h : rc < 0)
    (hc : chunked = true → 4 ≤ e - p ∧ mysql_checked_u24_typed b p = c)
    (hkm : ∀ (hk : k < mp), rc = mysql_checked_message_typed b p e f c cap msgs first seq (mp - k) (by omega) ∧
      (chunked = true ↔ 4 ≤ e - p ∧ mysql_checked_u24_typed b p = c))
    (hmk : mp ≤ k → rc = -4 ∧ chunked = false) :
    Commits b off e f c mp cap p [0,k,used,first,seq,big,msgs,0] (mysql_checked_reject_typed [0,k,used,first,seq,big,msgs,0] rc chunked msgs) := by
  rw [prefix_rollback _ rfl]; exact .fail hpe h hc hkm hmk

theorem stream_sound (b : List Int) (off p e f c mp cap k used first seq big msgs fuel : Int) (hf : fuel ≥ 0)
    (hp : 0 ≤ p) (hpe : p ≤ e) (he : e ≤ b.length) (hc : 1 ≤ c) (hfk : mp - k ≤ fuel) :
    Commits b off e f c mp cap p [0,k,used,first,seq,big,msgs,0]
      (mysql_checked_stream_typed b off p e f c mp cap [0,k,used,first,seq,big,msgs,0] fuel hf) := by
  rw [mysql_checked_stream_typed]
  simp only [show mysql_checked_field_typed [0,k,used,first,seq,big,msgs,0] 1 = k from rfl, show mysql_checked_field_typed [0,k,used,first,seq,big,msgs,0] 3 = first from rfl,
    show mysql_checked_field_typed [0,k,used,first,seq,big,msgs,0] 4 = seq from rfl, show mysql_checked_field_typed [0,k,used,first,seq,big,msgs,0] 5 = big from rfl,
    show mysql_checked_field_typed [0,k,used,first,seq,big,msgs,0] 6 = msgs from rfl]
  by_cases h1 : p ≥ e
  · rw [dite_eq_left h1, show p = e by omega]; exact .done
  rw [dite_eq_right h1]
  by_cases h2 : k ≥ mp
  · rw [dite_eq_left h2]
    exact reject_fail b off e f c mp cap p k used first seq big msgs (-4) false (by omega) (by decide) (by simp) (by intro; omega) (fun _ => ⟨rfl, rfl⟩)
  rw [dite_eq_right h2]
  have h3 : ¬ fuel ≤ 0 := by omega
  rw [dite_eq_right h3]
  by_cases h4 : mysql_checked_message_typed b p e f c cap msgs first seq (mp-k) (by omega) < 0
  · rw [dite_eq_left h4]
    refine reject_fail b off e f c mp cap p k used first seq big msgs _ _ (by omega) h4 ?_ ?_ (by intro; omega)
    · intro hch
      simp only [dite_eq_ite, Bool.ite_false_right, Bool.and_eq_true, decide_eq_true_eq] at hch
      grind
    · intro _
      refine ⟨rfl, ?_⟩
      simp only [dite_eq_ite, Bool.ite_false_right, Bool.and_eq_true, decide_eq_true_eq]
  rw [dite_eq_right h4]
  have t := message_sound b p e f c cap msgs first seq (mp-k) (by omega) (by omega)
  generalize mysql_checked_message_typed b p e f c cap msgs first seq (mp-k) (by omega) = n at *
  have quota : 4 ≤ e - p := by
    obtain ⟨hr, eq, pos, _⟩ := t
    rw [mysql_checked_chunks_typed] at eq
    apply Int.not_lt.mp; intro short
    split at eq
    · omega
    · omega
  have s := t
  obtain ⟨hr, eq, pos, _⟩ := s
  have g := framing_total b p e (mysql_checked_load_typed b (p+3)) c cap (mp-k) hr hp he hc (load_in b _ (by omega) (by omega)) (load_low b _).2 (by omega)
  dsimp only at g
  rw [← eq] at g
  have q := fulls_eq n c (by omega) hc
  have q0 := Int.ediv_nonneg (show 0 ≤ n by omega) (show 0 ≤ c by omega)
  rw [q, record_exact _ rfl, show mysql_checked_load_typed b (p+3) + (n / c + 1 - 1) = mysql_checked_load_typed b (p+3) + n / c by omega,
    Int.fmod_eq_emod_of_nonneg _ (by decide),
    show (if _h : n > big then n else big) = max big n by simp only [dite_eq_ite]; split <;> omega]
  simp only [dite_eq_ite]
  exact .commit t (by omega) g.2.1 g.2.2.1 (stream_sound _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) he hc (by omega))
termination_by fuel.toNat
decreasing_by omega

-- For any valid slice and budgets, the public result is reached from the empty record by whole-message commits alone.
theorem validate_sound (b : List Int) (o e f c mp cap : Int) (h : mysql_checked_valid_p_typed b.length o e f c mp cap = true) :
    Commits b o e f c mp cap o [0,0,0,-1,-1,0,0,0] (mysql_checked_mysql_validate_typed b o e f c mp cap) := by
  have a := (arguments_iff ..).mp h
  have good : mysql_checked_valid_p_typed (aU8VecLenTyped b) o e f c mp cap = true := h
  rw [mysql_checked_mysql_validate_typed, mysql_checked_mysql_validate_into_typed, dite_eq_right (by decide +kernel), dite_eq_right (by rw [good]; decide)]
  have init : mysql_checked_record_typed mysql_checked_mysql_meta_new_typed 0 0 0 (-1) (-1) 0 0 0 = [0,0,0,-1,-1,0,0,0] :=
    record_exact _ (by decide +kernel) ..
  simp only [init]
  exact stream_sound _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ _ (by omega) (by omega) (by omega) (by omega) (by omega)

private theorem stream_bounds {b off e f c mp cap p m out} (t : Commits b off e f c mp cap p m out) (hc : 1 ≤ c) :
    ∀ k used first seq big msgs, m = [0,k,used,first,seq,big,msgs,0] → 0 ≤ msgs → msgs ≤ k → k ≤ mp → 0 ≤ used → used = p - off →
      p ≤ e → 0 ≤ big → big ≤ cap →
    ∃ rc k' used' first' seq' big' msgs' ctx, out = [rc,k',used',first',seq',big',msgs',ctx] ∧ rc ≤ 0 ∧
      msgs ≤ msgs' ∧ msgs' ≤ k' ∧ k' ≤ mp ∧ used ≤ used' ∧ used' ≤ e - off ∧ big ≤ big' ∧ big' ≤ cap ∧
      (rc = 0 → used' = e - off ∧ ctx = 0) := by
  induction t with
  | done =>
    intro k used first seq big msgs eq a1 a2 a3 a4 a5 a6 a7 a8
    exact ⟨0,k,used,first,seq,big,msgs,0,eq,by omega,by omega,by omega,by omega,by omega,by omega,by omega,by omega,by omega⟩
  | fail _ neg _ _ _ =>
    intro k used first seq big msgs eq a1 a2 a3 a4 a5 a6 a7 a8
    simp only [List.cons.injEq, and_true, true_and] at eq
    obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩ := eq
    exact ⟨_,_,_,_,_,_,_,_,rfl,by omega,by omega,by omega,by omega,by omega,by omega,by omega,by omega,by omega⟩
  | commit msg fit small inside _ ih =>
    intro k used first seq big msgs eq a1 a2 a3 a4 a5 a6 a7 a8
    simp only [List.cons.injEq, and_true, true_and] at eq
    obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩ := eq
    obtain ⟨_, _, pos, _⟩ := msg
    have q := Int.ediv_nonneg (Int.le_of_lt pos) (show 0 ≤ c by omega)
    obtain ⟨rc,k',u',f',s',g',m',x,h0,h1,h2,h3,h4,h5,h6,h7,h8,h9⟩ :=
      ih _ _ _ _ _ _ rfl (by omega) (by omega) fit (by omega) rfl inside (by omega) (by omega)
    exact ⟨rc,k',u',f',s',g',m',x,h0,h1,by omega,h3,h4,by omega,h6,by omega,h8,h9⟩

-- The record is always eight slots within the caller's budgets, and success means the whole slice was consumed.
theorem validate_bounds (b : List Int) (o e f c mp cap : Int) (h : mysql_checked_valid_p_typed b.length o e f c mp cap = true) :
    ∃ rc k used first seq big msgs ctx, mysql_checked_mysql_validate_typed b o e f c mp cap = [rc,k,used,first,seq,big,msgs,ctx] ∧ rc ≤ 0 ∧
      0 ≤ msgs ∧ msgs ≤ k ∧ k ≤ mp ∧ 0 ≤ used ∧ used ≤ e - o ∧ 0 ≤ big ∧ big ≤ cap ∧ (rc = 0 → used = e - o ∧ ctx = 0) := by
  have a := (arguments_iff ..).mp h
  have good : mysql_checked_valid_p_typed (aU8VecLenTyped b) o e f c mp cap = true := h
  rw [mysql_checked_mysql_validate_typed, mysql_checked_mysql_validate_into_typed, dite_eq_right (by decide +kernel), dite_eq_right (by rw [good]; decide)]
  have init : mysql_checked_record_typed mysql_checked_mysql_meta_new_typed 0 0 0 (-1) (-1) 0 0 0 = [0,0,0,-1,-1,0,0,0] :=
    record_exact _ (by decide +kernel) ..
  simp only [init]
  have t := stream_sound b o o e f c mp cap 0 0 (-1) (-1) 0 0 mp (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
  exact stream_bounds t (by omega) _ _ _ _ _ _ rfl (by decide) (by decide) (by omega) (by decide) (by omega) (by omega) (by decide) (by omega)

-- The octets of `out` with `xs` written at `wp`.
def splice (out : List Int) (wp : Int) (xs : List Int) : List Int :=
  out.take wp.toNat ++ xs ++ out.drop (wp.toNat + xs.length)

-- Octets `[p, p + n)` of a source vector.
def window (b : List Int) (p n : Int) : List Int := ((b.drop p.toNat).take n.toNat).map aU8Wrap

private theorem le_length (v : Int) (k : Nat) : (le v k).length = k := by
  induction k generalizing v with
  | zero => rfl
  | succ k ih => simp [le, ih]

private theorem window_length (b : List Int) (p n : Int) (hp : 0 ≤ p) (hn : 0 ≤ n) (h : p + n ≤ b.length) :
    ((window b p n).length : Int) = n := by
  unfold window; rw [List.length_map, List.length_take, List.length_drop]; omega

private theorem splice_length (out : List Int) (wp : Int) (xs : List Int) (h : 0 ≤ wp) (k : wp + xs.length ≤ out.length) :
    (splice out wp xs).length = out.length := by
  unfold splice; simp only [List.length_append, List.length_take, List.length_drop]; omega

private theorem splice_nil (out : List Int) (wp : Int) : splice out wp [] = out := by
  unfold splice; simp

private theorem splice_splice (out : List Int) (wp : Int) (xs ys : List Int) (h : 0 ≤ wp)
    (k : wp + xs.length + ys.length ≤ out.length) :
    splice (splice out wp xs) (wp + xs.length) ys = splice out wp (xs ++ ys) := by
  have a : (out.take wp.toNat ++ xs).length = (wp + xs.length).toNat := by
    rw [List.length_append, List.length_take]; omega
  unfold splice
  rw [List.take_left' a, ← List.append_assoc (out.take wp.toNat) xs ys]
  congr 1
  rw [← List.drop_drop, List.drop_left' a, List.drop_drop, List.length_append]
  congr 1; omega

private theorem put_splice (out : List Int) (i v : Int) (h : 0 ≤ i) (k : i < out.length) (a : 0 ≤ v) (z : v ≤ 255) :
    mysql_checked_put_typed out i v = splice out i [v] := by
  have w : v % 256 = v := Int.emod_eq_of_lt a (by omega)
  have e : mysql_checked_put_typed out i v = out.set i.toNat v := by
    simp [mysql_checked_put_typed, h, k, a, z, w, show ¬ i < 0 by omega]
  rw [e, List.set_eq_take_append_cons_drop, ite_eq_left (by omega)]
  unfold splice; simp

private theorem put_le_splice (out : List Int) (p v : Int) (k : Nat) (h : 0 ≤ p) (r : p + k ≤ out.length) (hk : (k : Int) ≥ 0) :
    mysql_checked_put_le_typed out p v k hk = splice out p (le v k) := by
  induction k generalizing out p v with
  | zero => rw [mysql_checked_put_le_typed, dite_eq_left (by omega)]; exact (splice_nil ..).symm
  | succ k ih =>
    rw [mysql_checked_put_le_typed, dite_eq_right (by omega)]
    simp only [show ((k+1 : Nat) : Int) - 1 = k by omega]
    have q := put_splice out p (v % 256) h (by omega) (by omega) (by omega)
    rw [Int.fmod_eq_emod_of_nonneg _ (by decide), Int.fdiv_eq_ediv_of_nonneg _ (by decide), q,
      ih _ _ _ (by omega) (by rw [splice_length _ _ _ h (by simp; omega)]; omega) (by omega)]
    have s := splice_splice out p [v % 256] (le (v/256) k) h (by rw [le_length]; simp; omega)
    exact s

private theorem copy_splice (out b : List Int) (p i : Int) (n : Nat) (h : 0 ≤ p) (r : p + n ≤ out.length) (hi : 0 ≤ i)
    (s : i + n ≤ b.length) (hn : (n : Int) ≥ 0) :
    mysql_checked_copy_typed out p b i n hn = splice out p (window b i n) := by
  induction n generalizing out p i with
  | zero => rw [mysql_checked_copy_typed, dite_eq_left (by omega)]; simp [window, splice_nil]
  | succ n ih =>
    rw [mysql_checked_copy_typed, dite_eq_right (by omega)]
    simp only [show ((n+1 : Nat) : Int) - 1 = n by omega]
    have l := load_low b i
    have q := put_splice out p (mysql_checked_load_typed b i) h (by omega) (load_in b i hi (by omega)) l.2
    have w : window b i ((n+1 : Nat) : Int) = mysql_checked_load_typed b i :: window b (i+1) n := by
      have t : i.toNat < b.length := by omega
      unfold window
      rw [show ((n+1 : Nat) : Int).toNat = n + 1 by omega, List.drop_eq_getElem_cons t, List.take_succ_cons, List.map_cons,
        load_ref b i hi (by omega), List.getElem?_eq_getElem t, show (i+1).toNat = i.toNat + 1 by omega]
      rfl
    rw [q, ih _ _ _ (by omega) (by rw [splice_length _ _ _ h (by simp; omega)]; omega) (by omega) (by omega) (by omega), w]
    exact splice_splice out p [mysql_checked_load_typed b i] (window b (i+1) n) h (by rw [window_length _ _ _ (by omega) (by omega) (by omega)]; simp; omega)

private theorem holds_iff (out : List Int) (wp n : Int) :
    mysql_checked_holds_p_typed out wp n = true ↔ 0 < n ∧ 0 ≤ wp ∧ wp + n ≤ out.length := by
  simp only [mysql_checked_holds_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]; omega

private theorem fresh_length (n : Int) (h : 0 ≤ n) (k : n ≤ 268435456) : mysql_checked_fresh_typed n = List.replicate n.toNat 0 := by
  unfold mysql_checked_fresh_typed; simp [h, k, show ¬ n < 0 by omega]

-- A frame that fills a fresh vector is that vector.
private theorem splice_fresh (n : Int) (xs : List Int) (h : (xs.length : Int) = n) (k : n ≤ 268435456) :
    splice (mysql_checked_fresh_typed n) 0 xs = xs := by
  rw [fresh_length n (by omega) k]; unfold splice; simp [show n.toNat ≤ xs.length by omega]

private theorem fresh_length' (n : Int) (h : 0 ≤ n) (k : n ≤ 268435456) : ((mysql_checked_fresh_typed n).length : Int) = n := by
  rw [fresh_length n h k, List.length_replicate]; omega

private theorem then_put (out xs : List Int) (wp q v : Int) (h : 0 ≤ wp) (hq : q = wp + xs.length) (r : wp + xs.length + 1 ≤ out.length)
    (a : 0 ≤ v) (z : v ≤ 255) : mysql_checked_put_typed (splice out wp xs) q v = splice out wp (xs ++ [v]) := by
  rw [hq, put_splice _ _ _ (by omega) (by rw [splice_length _ _ _ h (by omega)]; omega) a z]
  exact splice_splice out wp xs [v] h (by simp; omega)

private theorem then_le (out xs : List Int) (wp q v : Int) (k : Nat) (hk : (k : Int) ≥ 0) (h : 0 ≤ wp) (hq : q = wp + xs.length)
    (r : wp + xs.length + k ≤ out.length) : mysql_checked_put_le_typed (splice out wp xs) q v k hk = splice out wp (xs ++ le v k) := by
  rw [hq, put_le_splice _ _ _ _ (by omega) (by rw [splice_length _ _ _ h (by omega)]; omega)]
  exact splice_splice out wp xs (le v k) h (by rw [le_length]; omega)

private theorem then_le2 (out xs : List Int) (wp q v : Int) (hk : (2 : Int) ≥ 0) (h : 0 ≤ wp) (hq : q = wp + xs.length)
    (r : wp + xs.length + 2 ≤ out.length) : mysql_checked_put_le_typed (splice out wp xs) q v 2 hk = splice out wp (xs ++ le v 2) :=
  then_le out xs wp q v 2 hk h hq r

private theorem then_le4 (out xs : List Int) (wp q v : Int) (hk : (4 : Int) ≥ 0) (h : 0 ≤ wp) (hq : q = wp + xs.length)
    (r : wp + xs.length + 4 ≤ out.length) : mysql_checked_put_le_typed (splice out wp xs) q v 4 hk = splice out wp (xs ++ le v 4) :=
  then_le out xs wp q v 4 hk h hq r

private theorem then_le10 (out xs : List Int) (wp q v : Int) (hk : (10 : Int) ≥ 0) (h : 0 ≤ wp) (hq : q = wp + xs.length)
    (r : wp + xs.length + 10 ≤ out.length) : mysql_checked_put_le_typed (splice out wp xs) q v 10 hk = splice out wp (xs ++ le v 10) :=
  then_le out xs wp q v 10 hk h hq r

private theorem then_copy (out xs b : List Int) (wp q i n : Int) (hn : n ≥ 0) (h : 0 ≤ wp) (hq : q = wp + xs.length)
    (r : wp + xs.length + n ≤ out.length) (hi : 0 ≤ i) (s : i + n ≤ b.length) :
    mysql_checked_copy_typed (splice out wp xs) q b i n hn = splice out wp (xs ++ window b i n) := by
  obtain ⟨k, rfl⟩ := Int.eq_ofNat_of_zero_le hn
  rw [hq, copy_splice _ _ _ _ _ (by omega) (by rw [splice_length _ _ _ h (by omega)]; omega) hi s]
  exact splice_splice out wp xs _ h (by rw [window_length _ _ _ hi hn s]; omega)

private theorem head_splice (out : List Int) (wp n seq : Int) (h : 0 ≤ wp) (r : wp + 4 ≤ out.length) (a : 0 ≤ seq) (z : seq ≤ 255) :
    mysql_checked_head_typed out wp n seq = splice out wp (le n 3 ++ [seq]) := by
  unfold mysql_checked_head_typed
  rw [show mysql_checked_put_le_typed out wp n 3 = splice out wp (le n 3) from put_le_splice out wp n 3 h (by omega) (by decide)]
  exact then_put out (le n 3) wp (wp+3) seq h (by rw [le_length]; rfl) (by rw [le_length]; omega) a z

-- Shortest integer notation, independent of the decoder.
def integer (v : Int) : List Int :=
  if v < 251 then [v] else if v < 65536 then 252 :: le v 2 else if v < 16777216 then 253 :: le v 3 else 254 :: le v 8

private theorem integer_length (v : Int) (h : 0 ≤ v) : ((integer v).length : Int) = mysql_checked_mysql_lenenc_size_typed v := by
  unfold integer mysql_checked_mysql_lenenc_size_typed
  rw [dite_eq_right (by omega)]
  repeat' split
  all_goals simp [le_length]

private theorem size_low (v : Int) (h : 0 ≤ v) : 1 ≤ mysql_checked_mysql_lenenc_size_typed v ∧ mysql_checked_mysql_lenenc_size_typed v ≤ 9 := by
  unfold mysql_checked_mysql_lenenc_size_typed; repeat' split
  all_goals omega

private theorem put_integer (out : List Int) (p v : Int) (a : 0 ≤ v) (h : 0 ≤ p) (r : p + mysql_checked_mysql_lenenc_size_typed v ≤ out.length) :
    mysql_checked_put_lenenc_typed out p v = splice out p (integer v) := by
  unfold mysql_checked_put_lenenc_typed integer
  have n0 : ¬ v < 0 := by omega
  by_cases h1 : v < 251
  · have k : mysql_checked_mysql_lenenc_size_typed v = 1 := by unfold mysql_checked_mysql_lenenc_size_typed; simp only [n0, h1, reduceDIte]
    rw [k] at r
    simp only [k, ite_eq_left h1, Int.reduceLE, reduceDIte]
    exact put_splice out p v h (by omega) a (by omega)
  by_cases h2 : v < 65536
  · have k : mysql_checked_mysql_lenenc_size_typed v = 3 := by unfold mysql_checked_mysql_lenenc_size_typed; simp only [n0, h1, h2, reduceDIte]
    rw [k] at r
    simp only [k, ite_eq_right h1, ite_eq_left h2, Int.reduceLE, Int.reduceEq, Int.reduceSub, reduceDIte]
    rw [put_splice out p 252 h (by omega) (by decide) (by decide)]
    exact then_le out [252] p (p+1) v 2 (by decide) h rfl (by simp; omega)
  by_cases h3 : v < 16777216
  · have k : mysql_checked_mysql_lenenc_size_typed v = 4 := by unfold mysql_checked_mysql_lenenc_size_typed; simp only [n0, h1, h2, h3, reduceDIte]
    rw [k] at r
    simp only [k, ite_eq_right h1, ite_eq_right h2, ite_eq_left h3, Int.reduceLE, Int.reduceEq, Int.reduceSub, reduceDIte]
    rw [put_splice out p 253 h (by omega) (by decide) (by decide)]
    exact then_le out [253] p (p+1) v 3 (by decide) h rfl (by simp; omega)
  · have k : mysql_checked_mysql_lenenc_size_typed v = 9 := by unfold mysql_checked_mysql_lenenc_size_typed; simp only [n0, h1, h2, h3, reduceDIte]
    rw [k] at r
    simp only [k, ite_eq_right h1, ite_eq_right h2, ite_eq_right h3, Int.reduceLE, Int.reduceEq, Int.reduceSub, reduceDIte]
    rw [put_splice out p 254 h (by omega) (by decide) (by decide)]
    exact then_le out [254] p (p+1) v 8 (by decide) h rfl (by simp; omega)

private theorem then_integer (out xs : List Int) (wp q v : Int) (a : 0 ≤ v) (h : 0 ≤ wp) (hq : q = wp + xs.length)
    (r : wp + xs.length + mysql_checked_mysql_lenenc_size_typed v ≤ out.length) :
    mysql_checked_put_lenenc_typed (splice out wp xs) q v = splice out wp (xs ++ integer v) := by
  have := size_low v a
  rw [hq, put_integer _ _ _ a (by omega) (by rw [splice_length _ _ _ h (by omega)]; omega)]
  exact splice_splice out wp xs _ h (by rw [integer_length v a]; omega)

-- The integer encoder writes the shortest notation inside the output, or nothing at all.
theorem lenenc_image (out : List Int) (wp v : Int) :
    mysql_checked_mysql_encode_lenenc_into_typed out wp v =
      if 0 ≤ v ∧ 0 ≤ wp ∧ wp + mysql_checked_mysql_lenenc_size_typed v ≤ out.length then splice out wp (integer v) else out := by
  unfold mysql_checked_mysql_encode_lenenc_into_typed
  have r := holds_iff out wp (mysql_checked_mysql_lenenc_size_typed v)
  by_cases a : 0 ≤ v
  · have := size_low v a
    by_cases g : 0 ≤ wp ∧ wp + mysql_checked_mysql_lenenc_size_typed v ≤ out.length
    · rw [dite_eq_left (r.mpr ⟨by omega, g.1, g.2⟩), ite_eq_left ⟨a, g⟩]; exact put_integer out wp v a g.1 g.2
    · rw [dite_eq_right (fun x => g (r.mp x).2), ite_eq_right (fun x => g x.2)]
  · have : mysql_checked_mysql_lenenc_size_typed v = -1 := by unfold mysql_checked_mysql_lenenc_size_typed; rw [dite_eq_left (by omega)]
    rw [dite_eq_right (fun x => by have := (r.mp x).1; omega), ite_eq_right (fun x => a x.1)]

private theorem span_iff (b : List Int) (p n : Int) : mysql_checked_span_p_typed b p n = true ↔ 0 ≤ p ∧ 0 ≤ n ∧ p + n ≤ b.length := by
  simp only [mysql_checked_span_p_typed, Bool.and_eq_true, decide_eq_true_eq]
  simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]; omega

private theorem fits_iff (v limit : Int) : mysql_checked_fits_p_typed v limit = true ↔ 0 ≤ v ∧ v ≤ limit := by
  simp only [mysql_checked_fits_p_typed, Bool.and_eq_true, decide_eq_true_eq]

private theorem packet_size (seq n : Int) :
    mysql_checked_mysql_packet_size_typed seq n = if 0 ≤ seq ∧ seq ≤ 255 ∧ 0 ≤ n ∧ n ≤ 16777214 then n + 4 else -1 := by
  have a := fits_iff seq 255
  have b := fits_iff n 16777214
  unfold mysql_checked_mysql_packet_size_typed
  cases h1 : mysql_checked_fits_p_typed seq 255 <;> cases h2 : mysql_checked_fits_p_typed n 16777214 <;> rw [h1] at a <;> rw [h2] at b <;>
    simp only [reduceDIte, Bool.false_eq_true, true_iff, false_iff] at a b ⊢ <;> split <;> omega

private theorem frame_iff (out : List Int) (wp seq n : Int) : mysql_checked_holds_p_typed out wp (mysql_checked_mysql_packet_size_typed seq n) = true ↔
    0 ≤ seq ∧ seq ≤ 255 ∧ 0 ≤ n ∧ n ≤ 16777214 ∧ 0 ≤ wp ∧ wp + n + 4 ≤ out.length := by
  rw [holds_iff, packet_size]; split <;> omega

private theorem branch {c : Bool} {P : Prop} [Decidable P] {α : Type} {x : c = true → α} {y out : α} (iff : c = true ↔ P)
    (eq : ∀ h, P → x h = y) : (if h : c = true then x h else out) = if P then y else out := by
  by_cases p : P
  · rw [dite_eq_left (iff.mpr p), ite_eq_left p, eq _ p]
  · rw [dite_eq_right (fun h => p (iff.mp h)), ite_eq_right p]

private theorem both {P : Prop} [Decidable P] {t : Bool} : (if _ : P then t else false) = true ↔ P ∧ t = true := by
  by_cases p : P <;> simp [p]

-- A single packet carries exactly the requested span. Anything that would need a continuation is refused.
theorem packet_image (out b : List Int) (wp seq p n : Int) :
    mysql_checked_mysql_encode_packet_into_typed out wp seq b p n =
      if (0 ≤ p ∧ 0 ≤ n ∧ p + n ≤ b.length) ∧ 0 ≤ seq ∧ seq ≤ 255 ∧ 0 ≤ n ∧ n ≤ 16777214 ∧ 0 ≤ wp ∧ wp + n + 4 ≤ out.length then
        splice out wp (le n 3 ++ [seq] ++ window b p n) else out := by
  unfold mysql_checked_mysql_encode_packet_into_typed
  apply branch
  · rw [both, span_iff, frame_iff]
  · intro _ g
    rw [head_splice out wp n seq (by omega) (by omega) (by omega) (by omega)]
    exact then_copy out _ b wp (wp+4) p n _ (by omega) (by simp [le_length]) (by simp [le_length]; omega) (by omega) (by omega)

private theorem window_get (b : List Int) (p n : Int) (i : Nat) (hp : 0 ≤ p) (h : p + n ≤ b.length) (k : (i : Int) < n) :
    (window b p n)[i]? = some (mysql_checked_load_typed b (p+i)) := by
  unfold window
  rw [List.getElem?_map, List.getElem?_take, ite_eq_left (by omega), List.getElem?_drop, load_ref b _ (by omega) (by omega),
    show (p + (i:Int)).toNat = p.toNat + i by omega, List.getElem?_eq_getElem (by omega)]
  rfl

private theorem window_all (b : List Int) (p n : Int) (P : Int → Prop) (hp : 0 ≤ p) (hn : 0 ≤ n) (h : p + n ≤ b.length) :
    (∀ x ∈ window b p n, P x) ↔ ∀ i, 0 ≤ i → i < n → P (mysql_checked_load_typed b (p+i)) := by
  constructor
  · intro a i i0 i1
    have g := window_get b p n i.toNat hp h (by omega)
    rw [show ((i.toNat : Nat) : Int) = i by omega] at g
    exact a _ (List.mem_of_getElem? g)
  · intro a x m
    obtain ⟨i, lt, e⟩ := List.mem_iff_getElem.mp m
    have w := window_length b p n hp hn h
    have g := window_get b p n i hp h (by omega)
    rw [List.getElem?_eq_getElem lt, e] at g
    injection g with g; rw [g]; exact a i (by omega) (by omega)

private theorem loose_text (b : List Int) (p c i n left : Int) (hl : left ≥ 0) (hi : i ≤ n) (r : n - i ≤ left)
    (a : ∀ j, i ≤ j → j < n → 0 < mysql_checked_oct_typed b p c j) : mysql_checked_text_p_typed b p c i n false left hl = true := by
  fun_induction mysql_checked_text_p_typed b p c i n false left hl
  case case1 => simp; omega
  case case2 => omega
  case case3 =>
    rename_i i left req h1 h2 k h3 ih
    have one : k = 1 := by
      have := a i (by omega) (by omega)
      show mysql_checked_char_size_typed b p c i n false = 1
      unfold mysql_checked_char_size_typed; dsimp only
      rw [dite_eq_right (by omega), dite_eq_left (by rfl)]
    simp only [one] at ih ⊢
    exact ih (by omega) (by omega) (fun j j0 j1 => a j (by omega) j1)
  case case4 =>
    rename_i i left req h1 h2 k h3
    have one : k = 1 := by
      have := a i (by omega) (by omega)
      show mysql_checked_char_size_typed b p c i n false = 1
      unfold mysql_checked_char_size_typed; dsimp only
      rw [dite_eq_right (by omega), dite_eq_left (by rfl)]
    omega

private theorem loose_zero (b : List Int) (p c i n : Int) (hi : i ≤ n) :
    mysql_checked_text_typed b p c i n false = 0 ↔ ∀ j, i ≤ j → j < n → 0 < mysql_checked_oct_typed b p c j := by
  constructor
  · intro h; exact (text_nul_free b p c i n false (by omega)).2
  · intro a
    unfold mysql_checked_text_typed
    rw [dite_eq_left hi, dite_eq_left (loose_text b p c i n (n-i) (by omega) hi (by omega) a)]

private theorem loose_window (b : List Int) (p n : Int) (hp : 0 ≤ p) (hn : 0 ≤ n) (h : p + n ≤ b.length) (small : n ≤ 1152921504606846975) :
    mysql_checked_text_typed b (p-4) 1152921504606846975 0 n false = 0 ↔ ∀ x ∈ window b p n, x ≠ 0 := by
  rw [loose_zero _ _ _ _ _ hn, window_all b p n (· ≠ 0) hp hn h]
  constructor <;> intro a i i0 i1 <;> have g := a i i0 i1 <;> rw [oct_flat _ _ _ _ (by omega), show p - 4 + 4 + i = p + i by omega] at * <;>
    have := load_in b (p+i) (by omega) (by omega) <;> omega

private theorem text_two (b : List Int) (p c i n : Int) (s : Bool) : mysql_checked_text_typed b p c i n s = 0 ∨ mysql_checked_text_typed b p c i n s = -10 := by
  unfold mysql_checked_text_typed; split
  · split
    · exact Or.inl rfl
    · exact Or.inr rfl
  · exact Or.inr rfl

-- A statement the client may send: a nonempty span without NUL that fits one packet after its command octet.
abbrev Statement (b : List Int) (p n : Int) : Prop :=
  0 ≤ p ∧ 0 < n ∧ n ≤ 16777213 ∧ p + n ≤ b.length ∧ ∀ x ∈ window b p n, x ≠ 0

private theorem query_size (b : List Int) (p n : Int) :
    mysql_checked_mysql_com_query_size_typed b p n = if Statement b p n then n + 5 else -1 := by
  unfold mysql_checked_mysql_com_query_size_typed Statement
  have s := span_iff b p n
  by_cases g : 0 ≤ p ∧ 0 ≤ n ∧ p + n ≤ b.length
  · rw [packet_size]
    by_cases big : n ≤ 1152921504606846975
    · have w := loose_window b p n g.1 g.2.1 g.2.2 big
      simp only [s.mpr g, dite_eq_ite, reduceIte, Bool.ite_false_right, Bool.and_eq_true, decide_eq_true_eq, w]
      grind
    · grind
  · have z : mysql_checked_span_p_typed b p n = false := by
      cases e : mysql_checked_span_p_typed b p n with
      | false => rfl
      | true => exact absurd (s.mp e) g
    simp only [z, dite_eq_ite, Bool.false_eq_true, reduceIte]
    rw [ite_eq_right (by omega)]

-- COM_QUERY always starts at sequence id 0 and copies the statement unchanged.
theorem query_image (out b : List Int) (wp p n : Int) :
    mysql_checked_mysql_encode_com_query_into_typed out wp b p n =
      if Statement b p n ∧ 0 ≤ wp ∧ wp + n + 5 ≤ out.length then
        splice out wp (le (n+1) 3 ++ [0, 3] ++ window b p n) else out := by
  unfold mysql_checked_mysql_encode_com_query_into_typed
  apply branch
  · rw [holds_iff, query_size]
    by_cases h : Statement b p n
    · have := h.2.1
      rw [ite_eq_left h]
      exact ⟨fun x => ⟨h, by omega, by omega⟩, fun x => by have := x.2; omega⟩
    · rw [ite_eq_right h]
      exact ⟨fun x => by omega, fun x => absurd x.1 h⟩
  · intro _ ⟨g, _, _⟩
    unfold Statement at g
    rw [head_splice out wp (n+1) 0 (by omega) (by omega) (by omega) (by omega),
      then_put _ _ _ _ _ (by omega) (by simp [le_length]) (by simp [le_length]; omega) (by omega) (by omega),
      then_copy out _ b wp (wp+5) p n _ (by omega) (by simp [le_length]) (by simp [le_length]; omega) (by omega) (by omega)]
    simp only [List.append_assoc, List.cons_append, List.nil_append]

-- Fixed-size commands: five octets for COM_PING and COM_QUIT, nine for COM_STMT_CLOSE with a 32-bit id.
theorem command_images (out : List Int) (wp id : Int) :
    mysql_checked_mysql_encode_com_ping_into_typed out wp = (if 0 ≤ wp ∧ wp + 5 ≤ out.length then splice out wp [1,0,0,0,14] else out) ∧
    mysql_checked_mysql_encode_com_quit_into_typed out wp = (if 0 ≤ wp ∧ wp + 5 ≤ out.length then splice out wp [1,0,0,0,1] else out) ∧
    mysql_checked_mysql_encode_com_stmt_close_into_typed out wp id =
      (if (0 ≤ id ∧ id ≤ 4294967295) ∧ 0 ≤ wp ∧ wp + 9 ≤ out.length then splice out wp ([5,0,0,0,25] ++ le id 4) else out) := by
  refine ⟨?_, ?_, ?_⟩
  · unfold mysql_checked_mysql_encode_com_ping_into_typed
    apply branch
    · rw [holds_iff]; omega
    · intro _ g
      rw [head_splice out wp 1 0 (by omega) (by omega) (by omega) (by omega),
        then_put _ _ _ _ _ (by omega) (by simp [le_length]) (by simp [le_length]; omega) (by omega) (by omega)]
      rfl
  · unfold mysql_checked_mysql_encode_com_quit_into_typed
    apply branch
    · rw [holds_iff]; omega
    · intro _ g
      rw [head_splice out wp 1 0 (by omega) (by omega) (by omega) (by omega),
        then_put _ _ _ _ _ (by omega) (by simp [le_length]) (by simp [le_length]; omega) (by omega) (by omega)]
      rfl
  · unfold mysql_checked_mysql_encode_com_stmt_close_into_typed
    apply branch
    · have f := fits_iff id 4294967295
      rw [holds_iff]; unfold mysql_checked_mysql_com_stmt_close_size_typed
      by_cases h : mysql_checked_fits_p_typed id 4294967295 = true
      · have := f.mp h
        rw [dite_eq_left h]; omega
      · rw [dite_eq_right h]
        have : ¬ (0 ≤ id ∧ id ≤ 4294967295) := fun x => h (f.mpr x)
        omega
    · intro _ g
      rw [head_splice out wp 5 0 (by omega) (by omega) (by omega) (by omega),
        then_put _ _ _ _ _ (by omega) (by simp [le_length]) (by simp [le_length]; omega) (by omega) (by omega),
        show mysql_checked_put_le_typed (splice out wp (le 5 3 ++ [0] ++ [25])) (wp+5) id 4 = _ from
          then_le _ _ _ _ _ 4 (by decide) (by omega) (by simp [le_length]) (by simp [le_length]; omega)]
      rfl

private theorem len_append (a b : List Int) : ((a ++ b).length : Int) = a.length + b.length := by simp

private theorem len_single (a : Int) : (([a] : List Int).length : Int) = 1 := rfl

private theorem ok_size (seq rows id status warnings : Int) (info : List Int) :
    mysql_checked_mysql_ok_size_typed seq rows id status warnings info =
      if (0 ≤ rows ∧ 0 ≤ id ∧ 0 ≤ status ∧ status ≤ 65535 ∧ 0 ≤ warnings ∧ warnings ≤ 65535) ∧ 0 ≤ seq ∧ seq ≤ 255 ∧
          5 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id ≤ 16777214 then
        9 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id else -1 := by
  have a := fits_iff status 65535
  have b := fits_iff warnings 65535
  have c := size_low rows
  have d := size_low id
  unfold mysql_checked_mysql_ok_size_typed
  rw [packet_size]
  simp only [aU8VecLenTyped, Int.ofNat_eq_natCast, dite_eq_ite, Bool.ite_false_right, Bool.and_eq_true, decide_eq_true_eq, a, b]
  generalize mysql_checked_mysql_lenenc_size_typed rows = r at *
  generalize mysql_checked_mysql_lenenc_size_typed id = s at *
  grind

-- Protocol 4.1 OK: tag, both shortest integers, status, warnings, then the caller's octets.
theorem ok_image (out : List Int) (wp seq rows id status warnings : Int) (info : List Int) :
    let n := 5 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id
    mysql_checked_mysql_encode_ok_into_typed out wp seq rows id status warnings info =
      if ((0 ≤ rows ∧ 0 ≤ id ∧ 0 ≤ status ∧ status ≤ 65535 ∧ 0 ≤ warnings ∧ warnings ≤ 65535) ∧ 0 ≤ seq ∧ seq ≤ 255 ∧ n ≤ 16777214) ∧
          0 ≤ wp ∧ wp + n + 4 ≤ out.length then
        splice out wp (le n 3 ++ [seq, 0] ++ integer rows ++ integer id ++ le status 2 ++ le warnings 2 ++ window info 0 info.length)
      else out := by
  dsimp only
  unfold mysql_checked_mysql_encode_ok_into_typed
  apply branch
  · rw [holds_iff, ok_size]
    have c := size_low rows
    have d := size_low id
    split <;> omega
  · intro _ g
    have c := size_low rows (by omega)
    have d := size_low id (by omega)
    have c' := integer_length rows (by omega)
    have d' := integer_length id (by omega)
    have sz : mysql_checked_mysql_ok_size_typed seq rows id status warnings info - 4 = 5 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id := by
      rw [ok_size, ite_eq_left g.1]; omega
    simp only [sz, aU8VecLenTyped, Int.ofNat_eq_natCast]
    have l3 : ∀ v, ((le v 3).length : Int) = 3 := fun v => by rw [le_length]; rfl
    have l2 : ∀ v, ((le v 2).length : Int) = 2 := fun v => by rw [le_length]; rfl
    rw [head_splice out wp _ seq (by omega) (by omega) (by omega) (by omega),
      then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3]; omega) (by simp only [len_append, len_single, l3]; omega) (by decide) (by decide),
      then_integer _ _ _ _ rows (by omega) (by omega) (by simp only [len_append, len_single, l3]; omega) (by simp only [len_append, len_single, l3]; omega),
      then_integer _ _ _ _ id (by omega) (by omega) (by simp only [len_append, len_single, l3, c']; omega) (by simp only [len_append, len_single, l3, c']; omega),
      then_le2 _ _ _ _ status _ (by omega) (by simp only [len_append, len_single, l3, c', d']; omega) (by simp only [len_append, len_single, l3, c', d']; omega),
      then_le2 _ _ _ _ warnings _ (by omega) (by simp only [len_append, len_single, l3, l2, c', d']; omega) (by simp only [len_append, len_single, l3, l2, c', d']; omega),
      then_copy _ _ info _ _ 0 info.length _ (by omega) (by simp only [len_append, len_single, l3, l2, c', d']; omega) (by simp only [len_append, len_single, l3, l2, c', d']; omega) (by decide) (by omega)]
    simp only [List.append_assoc, List.cons_append, List.nil_append]

-- The five characters of an SQLSTATE.
abbrev State (s : List Int) : Prop := s.length = 5 ∧ ∀ x ∈ window s 0 5, 48 ≤ x ∧ x ≤ 57 ∨ 65 ≤ x ∧ x ≤ 90

private theorem state_iff (s : List Int) : mysql_checked_state_p_typed s = true ↔ State s := by
  have ch : ∀ a, mysql_checked_state_char_p_typed a = true ↔ (48 ≤ a ∧ a ≤ 57 ∨ 65 ≤ a ∧ a ≤ 90) := by
    intro a; unfold mysql_checked_state_char_p_typed mysql_checked_between_typed
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, dite_eq_ite, Bool.ite_true_left]
  unfold mysql_checked_state_p_typed State
  by_cases l : s.length = 5
  · have w := window_all s 0 5 (fun x => 48 ≤ x ∧ x ≤ 57 ∨ 65 ≤ x ∧ x ≤ 90) (by decide) (by decide) (by omega)
    simp only [Int.zero_add] at w
    rw [w]
    simp only [aU8VecLenTyped, Int.ofNat_eq_natCast, dite_eq_ite, Bool.ite_false_right, Bool.and_eq_true, decide_eq_true_eq, ch]
    constructor
    · intro h
      refine ⟨l, ?_⟩
      intro i i0 i1
      have o : i = 0 ∨ i = 1 ∨ i = 2 ∨ i = 3 ∨ i = 4 := by omega
      rcases o with o | o | o | o | o <;> subst o
      · exact h.2.1
      · exact h.2.2.1
      · exact h.2.2.2.1
      · exact h.2.2.2.2.1
      · exact h.2.2.2.2.2
    · intro h
      exact ⟨by omega, h.2 0 (by decide) (by decide), h.2 1 (by decide) (by decide), h.2 2 (by decide) (by decide),
        h.2 3 (by decide) (by decide), h.2 4 (by decide) (by decide)⟩
  · constructor
    · intro h
      have := (both.mp h).1
      simp only [aU8VecLenTyped, Int.ofNat_eq_natCast] at this; omega
    · intro h; exact absurd h.1 l

private theorem sized {c : Bool} {A B C : Prop} [Decidable B] [Decidable C] {x y : Int} (h : c = true ↔ A) (k : (A ∧ B) ↔ C)
    (e : C → x = y) : (if _h : c = true then (if B then x else -1) else -1) = if C then y else -1 := by
  by_cases z : C
  · have t := k.mpr z
    rw [dite_eq_left (h.mpr t.1), ite_eq_left t.2, ite_eq_left z, e z]
  · rw [ite_eq_right z]
    by_cases a : c = true
    · rw [dite_eq_left a]
      exact ite_eq_right (fun b => z (k.mp ⟨h.mp a, b⟩))
    · rw [dite_eq_right a]

private theorem err_size (seq code : Int) (state msg : List Int) (small : msg.length ≤ 1152921504606846975) :
    mysql_checked_mysql_err_size_typed seq code state msg =
      if (0 ≤ code ∧ code ≤ 65535 ∧ State state ∧ ∀ x ∈ window msg 0 msg.length, x ≠ 0) ∧ 0 ≤ seq ∧ seq ≤ 255 ∧ 9 + msg.length ≤ 16777214 then
        (13 + msg.length : Int) else -1 := by
  have w := loose_window msg 0 msg.length (by decide) (by omega) (by omega) (by omega)
  rw [show (0 - 4 : Int) = -4 from rfl] at w
  unfold mysql_checked_mysql_err_size_typed
  rw [packet_size]
  apply sized (A := (0 ≤ code ∧ code ≤ 65535) ∧ State state ∧ ∀ x ∈ window msg 0 msg.length, x ≠ 0)
  · rw [both, both, fits_iff, state_iff, decide_eq_true_eq]
    exact and_congr_right fun _ => and_congr_right fun _ => w
  · simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]
    exact ⟨fun ⟨⟨a, b, c⟩, d⟩ => ⟨⟨a.1, a.2, b, c⟩, by omega⟩, fun ⟨⟨a, a', b, c⟩, d⟩ => ⟨⟨⟨a, a'⟩, b, c⟩, by omega⟩⟩
  · intro _; simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]; omega

-- Protocol 4.1 ERR: tag, code, marker, five SQLSTATE characters, then the message unchanged.
theorem err_image (out : List Int) (wp seq code : Int) (state msg : List Int) (small : msg.length ≤ 1152921504606846975) :
    mysql_checked_mysql_encode_err_into_typed out wp seq code state msg =
      if ((0 ≤ code ∧ code ≤ 65535 ∧ State state ∧ ∀ x ∈ window msg 0 msg.length, x ≠ 0) ∧ 0 ≤ seq ∧ seq ≤ 255 ∧ 9 + msg.length ≤ 16777214) ∧
          0 ≤ wp ∧ wp + msg.length + 13 ≤ out.length then
        splice out wp (le (9 + msg.length) 3 ++ [seq, 255] ++ le code 2 ++ [35] ++ window state 0 5 ++ window msg 0 msg.length)
      else out := by
  unfold mysql_checked_mysql_encode_err_into_typed
  apply branch
  · rw [holds_iff, err_size _ _ _ _ small]
    by_cases h : (0 ≤ code ∧ code ≤ 65535 ∧ State state ∧ ∀ x ∈ window msg 0 msg.length, x ≠ 0) ∧ 0 ≤ seq ∧ seq ≤ 255 ∧ 9 + msg.length ≤ 16777214
    · rw [ite_eq_left h]; exact ⟨fun x => ⟨h, by omega, by omega⟩, fun x => by have := x.2; omega⟩
    · rw [ite_eq_right h]; exact ⟨fun x => by omega, fun x => absurd x.1 h⟩
  · intro _ g
    have sl := g.1.1.2.2.1.1
    have r := g.1.2
    have r' := g.2
    have cd := g.1.1.2.1
    have sz : mysql_checked_mysql_err_size_typed seq code state msg - 4 = 9 + msg.length := by rw [err_size _ _ _ _ small, ite_eq_left g.1]; omega
    simp only [sz, aU8VecLenTyped, Int.ofNat_eq_natCast]
    have l3 : ∀ v, ((le v 3).length : Int) = 3 := fun v => by rw [le_length]; rfl
    have l2 : ∀ v, ((le v 2).length : Int) = 2 := fun v => by rw [le_length]; rfl
    have ls := window_length state 0 5 (by decide) (by decide) (by omega)
    rw [head_splice out wp _ seq (by omega) (by omega) (by omega) (by omega),
      then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3]; omega) (by simp only [len_append, len_single, l3]; omega) (by decide) (by decide),
      then_le2 _ _ _ _ code _ (by omega) (by simp only [len_append, len_single, l3]; omega) (by simp only [len_append, len_single, l3]; omega),
      then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3, l2]; omega) (by simp only [len_append, len_single, l3, l2]; omega) (by decide) (by decide),
      then_copy _ _ state _ _ 0 5 _ (by omega) (by simp only [len_append, len_single, l3, l2]; omega) (by simp only [len_append, len_single, l3, l2]; omega) (by decide) (by omega),
      then_copy _ _ msg _ _ 0 msg.length _ (by omega) (by simp only [len_append, len_single, l3, l2, ls]; omega) (by simp only [len_append, len_single, l3, l2, ls]; omega) (by decide) (by omega)]
    simp only [List.append_assoc, List.cons_append, List.nil_append]

-- Protocol 4.1 EOF: warnings come before status, the reverse of OK.
theorem eof_image (out : List Int) (wp seq warnings status : Int) :
    mysql_checked_mysql_encode_eof_into_typed out wp seq warnings status =
      if (0 ≤ warnings ∧ warnings ≤ 65535 ∧ 0 ≤ status ∧ status ≤ 65535 ∧ 0 ≤ seq ∧ seq ≤ 255) ∧ 0 ≤ wp ∧ wp + 9 ≤ out.length then
        splice out wp ([5,0,0,seq,254] ++ le warnings 2 ++ le status 2) else out := by
  unfold mysql_checked_mysql_encode_eof_into_typed
  apply branch
  · have a := fits_iff warnings 65535
    have b := fits_iff status 65535
    rw [holds_iff]; unfold mysql_checked_mysql_eof_size_typed
    rw [packet_size]
    simp only [dite_eq_ite, Bool.and_eq_true, decide_eq_true_eq, Bool.ite_false_right, a, b]
    grind
  · intro _ g
    have l3 : ∀ v, ((le v 3).length : Int) = 3 := fun v => by rw [le_length]; rfl
    have l2 : ∀ v, ((le v 2).length : Int) = 2 := fun v => by rw [le_length]; rfl
    rw [head_splice out wp _ seq (by omega) (by omega) (by omega) (by omega),
      then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3]; omega) (by simp only [len_append, len_single, l3]; omega) (by decide) (by decide),
      then_le2 _ _ _ _ warnings _ (by omega) (by simp only [len_append, len_single, l3]; omega) (by simp only [len_append, len_single, l3]; omega),
      then_le2 _ _ _ _ status _ (by omega) (by simp only [len_append, len_single, l3, l2]; omega) (by simp only [len_append, len_single, l3, l2]; omega)]
    rfl

private theorem and_bit (x k : Nat) : x &&& 2^k = if x.testBit k then 2^k else 0 := by
  apply Nat.eq_of_testBit_eq
  intro i
  rw [Nat.testBit_and, Nat.testBit_two_pow]
  by_cases e : k = i
  · subst e; cases h : x.testBit k <;> simp
  · cases h : x.testBit k <;> simp [Nat.testBit_two_pow, e]

-- One capability bit, read as a bit test.
private theorem mask (x k : Nat) (m : Int) (hm : m = ((2^k : Nat) : Int)) (h : x < 1152921504606846976) (g : k < 60) :
    mysql_checked_on_p_typed (x : Int) m = x.testBit k := by
  have p : (2:Nat)^k < 2^60 := Nat.pow_lt_pow_right (by decide) g
  have pos : 0 < (2:Nat)^k := Nat.two_pow_pos k
  have half : aFxHalf = 1152921504606846976 := rfl
  have a := and_bit x k
  subst hm
  unfold mysql_checked_on_p_typed aFxAndInt
  rw [show Int.emod (x : Int) aFxModVal = (x : Int) from Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega),
    show Int.emod ((2^k : Nat) : Int) aFxModVal = ((2^k : Nat) : Int) from Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega),
    Int.toNat_natCast, Int.toNat_natCast, a]
  cases x.testBit k
  · simp only [Bool.false_eq_true, reduceIte]; decide +kernel
  · simp only [reduceIte]
    have w : aFxWrap (Int.ofNat (2^k)) = ((2^k : Nat) : Int) := by
      unfold aFxWrap
      rw [show Int.emod (Int.ofNat (2^k)) aFxModVal = ((2^k : Nat) : Int) from Int.emod_eq_of_lt (Int.natCast_nonneg _) (by unfold aFxModVal; rw [Int.ofNat_eq_natCast]; omega)]
      dsimp only; rw [ite_eq_right (by rw [half]; omega)]
    rw [w, decide_eq_false (by omega)]; rfl

private theorem cap_low (caps : Int) (h : 0 ≤ caps) (k : caps ≤ 4294967295) : mysql_checked_on_p_typed (caps % 65536) 32768 = mysql_checked_on_p_typed caps 32768 := by
  obtain ⟨x, rfl⟩ := Int.eq_ofNat_of_zero_le h
  have a := mask (x % 65536) 15 32768 rfl (by omega) (by decide)
  have b := mask x 15 32768 rfl (by omega) (by decide)
  rw [show ((x : Int) % 65536) = ((x % 65536 : Nat) : Int) by omega, a, b, show (65536 : Nat) = 2^16 from rfl, Nat.testBit_mod_two_pow]
  rfl

private theorem cap_high (caps : Int) (h : 0 ≤ caps) (k : caps ≤ 4294967295) : mysql_checked_on_p_typed (caps / 65536) 8 = mysql_checked_on_p_typed caps 524288 := by
  obtain ⟨x, rfl⟩ := Int.eq_ofNat_of_zero_le h
  have a := mask (x / 65536) 3 8 rfl (by omega) (by decide)
  have b := mask x 19 524288 rfl (by omega) (by decide)
  rw [show ((x : Int) / 65536) = ((x / 65536 : Nat) : Int) by omega, a, b, show (65536 : Nat) = 2^16 from rfl, Nat.testBit_div_two_pow]

private theorem name_sound (b : List Int) (i left : Int) (hl : left ≥ 0) :
    mysql_checked_name_p_typed b i left hl = true ↔ ∀ j, i ≤ j → j < i + left → 32 ≤ mysql_checked_load_typed b j ∧ mysql_checked_load_typed b j ≤ 126 := by
  fun_induction mysql_checked_name_p_typed b i left hl
  case case1 => simp; intro j _ _; omega
  case case2 =>
    rename_i i left req h1 h2 ih
    rw [ih]
    simp only [mysql_checked_between_typed, Bool.and_eq_true, decide_eq_true_eq] at h2
    constructor
    · intro a j j0 j1
      by_cases z : j = i
      · rw [z]; exact h2
      · exact a j (by omega) (by omega)
    · intro a j j0 j1; exact a j (by omega) (by omega)
  case case3 =>
    rename_i i left req h1 h2
    simp only [mysql_checked_between_typed, Bool.and_eq_true, decide_eq_true_eq] at h2
    constructor
    · intro x; exact absurd x (by decide)
    · intro a; exact absurd (a i (by omega) (by omega)) h2

-- Printable ASCII octets, the only characters a greeting's names may hold.
abbrev Printable (b : List Int) : Prop := ∀ x ∈ window b 0 b.length, 32 ≤ x ∧ x ≤ 126

private theorem name_iff (b : List Int) : mysql_checked_name_p_typed b 0 b.length (by omega) = true ↔ Printable b := by
  rw [name_sound]; unfold Printable
  rw [window_all b 0 b.length (fun x => 32 ≤ x ∧ x ≤ 126) (by decide) (by omega) (by omega)]
  simp only [Int.zero_add]

abbrev Greeting (version salt plugin : List Int) (conn caps charset status : Int) : Prop :=
  (0 ≤ conn ∧ conn ≤ 4294967295) ∧ salt.length = 20 ∧ (0 ≤ caps ∧ caps ≤ 4294967295) ∧ mysql_checked_on_p_typed caps 32768 = true ∧ mysql_checked_on_p_typed caps 524288 = true ∧
  (0 ≤ charset ∧ charset ≤ 255) ∧ (0 ≤ status ∧ status ≤ 65535) ∧ Printable version ∧ Printable plugin ∧
  47 + version.length + plugin.length ≤ 16777214

private theorem greeting_size (version salt plugin : List Int) (conn caps charset status : Int) :
    mysql_checked_mysql_handshake_v10_size_typed version conn salt caps charset status plugin =
      if Greeting version salt plugin conn caps charset status then (51 + version.length + plugin.length : Int) else -1 := by
  unfold mysql_checked_mysql_handshake_v10_size_typed Greeting
  rw [packet_size]
  apply sized (A := (0 ≤ conn ∧ conn ≤ 4294967295) ∧ salt.length = 20 ∧ (0 ≤ caps ∧ caps ≤ 4294967295) ∧ mysql_checked_on_p_typed caps 32768 = true ∧
    mysql_checked_on_p_typed caps 524288 = true ∧ (0 ≤ charset ∧ charset ≤ 255) ∧ (0 ≤ status ∧ status ≤ 65535) ∧ Printable version ∧ Printable plugin)
  · simp only [both, fits_iff]
    refine and_congr_right fun _ => and_congr (by simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]; omega) ?_
    refine and_congr_right fun _ => and_congr_right fun _ => and_congr_right fun _ => and_congr_right fun _ => and_congr_right fun _ => ?_
    exact and_congr (name_iff version) (name_iff plugin)
  · simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]
    exact ⟨fun ⟨⟨a, b, c, d, e, f, g, h, i⟩, j⟩ => ⟨a, b, c, d, e, f, g, h, i, by omega⟩,
      fun ⟨a, b, c, d, e, f, g, h, i, j⟩ => ⟨⟨a, b, c, d, e, f, g, h, i⟩, by omega⟩⟩
  · intro _; simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]; omega

-- The greeting: version, connection id, the first eight scramble octets, capabilities split around charset and status,
-- length 21, ten zeros, the other twelve scramble octets with their NUL, and the plugin name.
def greeting (version salt plugin : List Int) (conn caps charset status : Int) : List Int :=
  [10] ++ window version 0 version.length ++ [0] ++ le conn 4 ++ window salt 0 8 ++ [0] ++ le (caps % 65536) 2 ++ [charset] ++
  le status 2 ++ le (caps / 65536) 2 ++ [21] ++ le 0 10 ++ window salt 8 12 ++ [0] ++ window plugin 0 plugin.length ++ [0]

theorem handshake_image (out version salt plugin : List Int) (wp conn caps charset status : Int) :
    mysql_checked_mysql_encode_handshake_v10_into_typed out wp version conn salt caps charset status plugin =
      if Greeting version salt plugin conn caps charset status ∧ 0 ≤ wp ∧ wp + version.length + plugin.length + 51 ≤ out.length then
        splice out wp (le (47 + version.length + plugin.length) 3 ++ [0] ++ greeting version salt plugin conn caps charset status) else out := by
  unfold mysql_checked_mysql_encode_handshake_v10_into_typed
  apply branch
  · rw [holds_iff, greeting_size]
    by_cases h : Greeting version salt plugin conn caps charset status
    · rw [ite_eq_left h]; exact ⟨fun x => ⟨h, by omega, by omega⟩, fun x => by have := x.2; omega⟩
    · rw [ite_eq_right h]; exact ⟨fun x => by omega, fun x => absurd x.1 h⟩
  · intro _ g
    have g0 := g.1
    have r := g.2
    obtain ⟨g1, g2, g3, _, _, g6, g7, _, _, g10⟩ := g0
    have sz : mysql_checked_mysql_handshake_v10_size_typed version conn salt caps charset status plugin - 4 = 47 + version.length + plugin.length := by
      rw [greeting_size, ite_eq_left g.1]; omega
    simp only [sz, aU8VecLenTyped, Int.ofNat_eq_natCast, Int.fmod_eq_emod_of_nonneg _ (show (0:Int) ≤ 65536 by decide),
      Int.fdiv_eq_ediv_of_nonneg _ (show (0:Int) ≤ 65536 by decide)]
    have l3 : ∀ v, ((le v 3).length : Int) = 3 := fun v => by rw [le_length]; rfl
    have l2 : ∀ v, ((le v 2).length : Int) = 2 := fun v => by rw [le_length]; rfl
    have l4 : ∀ v, ((le v 4).length : Int) = 4 := fun v => by rw [le_length]; rfl
    have l10 : ∀ v, ((le v 10).length : Int) = 10 := fun v => by rw [le_length]; rfl
    have lv := window_length version 0 version.length (by decide) (by omega) (by omega)
    have s1 := window_length salt 0 8 (by decide) (by decide) (by omega)
    have s2 := window_length salt 8 12 (by decide) (by decide) (by omega)
    have lp := window_length plugin 0 plugin.length (by decide) (by omega) (by omega)
    rw [head_splice out wp _ 0 (by omega) (by omega) (by decide) (by decide)]
    rw [then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3]; omega) (by simp only [len_append, len_single, l3]; omega) (by decide) (by decide)]
    rw [then_copy _ _ version _ _ 0 version.length _ (by omega) (by simp only [len_append, len_single, l3]; omega) (by simp only [len_append, len_single, l3]; omega) (by decide) (by omega)]
    rw [then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3, lv]; omega) (by simp only [len_append, len_single, l3, lv]; omega) (by decide) (by decide)]
    rw [then_le4 _ _ _ _ conn _ (by omega) (by simp only [len_append, len_single, l3, lv]; omega) (by simp only [len_append, len_single, l3, lv]; omega)]
    rw [then_copy _ _ salt _ _ 0 8 _ (by omega) (by simp only [len_append, len_single, l3, l4, lv]; omega) (by simp only [len_append, len_single, l3, l4, lv]; omega) (by decide) (by omega)]
    rw [then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3, l4, lv, s1]; omega) (by simp only [len_append, len_single, l3, l4, lv, s1]; omega) (by decide) (by decide)]
    rw [then_le2 _ _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3, l4, lv, s1]; omega) (by simp only [len_append, len_single, l3, l4, lv, s1]; omega)]
    rw [then_put _ _ _ _ charset (by omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega) (by omega) (by omega)]
    rw [then_le2 _ _ _ _ status _ (by omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega)]
    rw [then_le2 _ _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega)]
    rw [then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega) (by decide) (by decide)]
    rw [then_le10 _ _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega) (by simp only [len_append, len_single, l3, l4, l2, lv, s1]; omega)]
    rw [then_copy _ _ salt _ _ 8 12 _ (by omega) (by simp only [len_append, len_single, l3, l4, l2, l10, lv, s1]; omega) (by simp only [len_append, len_single, l3, l4, l2, l10, lv, s1]; omega) (by decide) (by omega)]
    rw [then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3, l4, l2, l10, lv, s1, s2]; omega) (by simp only [len_append, len_single, l3, l4, l2, l10, lv, s1, s2]; omega) (by decide) (by decide)]
    rw [then_copy _ _ plugin _ _ 0 plugin.length _ (by omega) (by simp only [len_append, len_single, l3, l4, l2, l10, lv, s1, s2]; omega) (by simp only [len_append, len_single, l3, l4, l2, l10, lv, s1, s2]; omega) (by decide) (by omega)]
    rw [then_put _ _ _ _ _ (by omega) (by simp only [len_append, len_single, l3, l4, l2, l10, lv, s1, s2, lp]; omega) (by simp only [len_append, len_single, l3, l4, l2, l10, lv, s1, s2, lp]; omega) (by decide) (by decide)]
    unfold greeting
    simp only [List.append_assoc, List.cons_append, List.nil_append]

-- The three one-shot builders return the bare frame, or the empty vector for any refused input.
theorem fresh_images (b : List Int) (v seq p n : Int) :
    mysql_checked_mysql_encode_lenenc_typed v = (if 0 ≤ v then integer v else []) ∧
    mysql_checked_mysql_encode_packet_typed seq b p n =
      (if (0 ≤ p ∧ 0 ≤ n ∧ p + n ≤ b.length) ∧ 0 ≤ seq ∧ seq ≤ 255 ∧ n ≤ 16777214 then le n 3 ++ [seq] ++ window b p n else []) ∧
    mysql_checked_mysql_encode_com_query_typed b p n = (if Statement b p n then le (n+1) 3 ++ [0, 3] ++ window b p n else []) := by
  have none : mysql_checked_fresh_typed (-1) = [] := by decide +kernel
  have l3 : ∀ v, ((le v 3).length : Int) = 3 := fun v => by rw [le_length]; rfl
  refine ⟨?_, ?_, ?_⟩
  · unfold mysql_checked_mysql_encode_lenenc_typed
    rw [lenenc_image]
    by_cases h : 0 ≤ v
    · have s := size_low v h
      rw [ite_eq_left h, ite_eq_left ⟨h, by decide, by rw [fresh_length' _ (by omega) (by omega)]; omega⟩]
      exact splice_fresh _ _ (integer_length v h) (by omega)
    · rw [ite_eq_right h, ite_eq_right (fun x => h x.1), show mysql_checked_mysql_lenenc_size_typed v = -1 by unfold mysql_checked_mysql_lenenc_size_typed; rw [dite_eq_left (by omega)], none]
  · unfold mysql_checked_mysql_encode_packet_typed
    have s := span_iff b p n
    have z := packet_size seq n
    rw [packet_image]
    by_cases h : (0 ≤ p ∧ 0 ≤ n ∧ p + n ≤ b.length) ∧ 0 ≤ seq ∧ seq ≤ 255 ∧ n ≤ 16777214
    · have w := window_length b p n (by omega) (by omega) (by omega)
      have y : mysql_checked_mysql_packet_size_typed seq n = n + 4 := by rw [z, ite_eq_left (by omega)]
      simp only [s.mpr h.1, reduceDIte, y]
      rw [ite_eq_left h, ite_eq_left ⟨h.1, by omega, by omega, by omega, by omega, by decide, by rw [fresh_length' _ (by omega) (by omega)]; omega⟩]
      exact splice_fresh _ _ (by simp only [len_append, len_single, l3, w]; omega) (by omega)
    · rw [ite_eq_right h, ite_eq_right (fun x => h ⟨x.1, by omega, by omega, by omega⟩)]
      by_cases g : 0 ≤ p ∧ 0 ≤ n ∧ p + n ≤ b.length
      · simp only [s.mpr g, reduceDIte]
        rw [z, ite_eq_right (by omega), none]
      · rw [dite_eq_right (fun x => g (s.mp x)), none]
  · unfold mysql_checked_mysql_encode_com_query_typed
    rw [query_image, query_size]
    by_cases h : Statement b p n
    · have h' := h
      obtain ⟨h1, h2, h3, h4, _⟩ := h'
      have w := window_length b p n (by omega) (by omega) (by omega)
      rw [ite_eq_left h, ite_eq_left h, ite_eq_left ⟨h, by decide, by rw [fresh_length' _ (by omega) (by omega)]; omega⟩]
      refine splice_fresh _ _ ?_ (by omega)
      rw [len_append, len_append, l3, w]
      show 3 + 2 + n = n + 5
      omega
    · rw [ite_eq_right h, ite_eq_right h, ite_eq_right (fun x => h x.1), none]

-- Logical octets of the message at `p`, from index `i` on.
private def Reads (b : List Int) (p c i : Int) (ys : List Int) : Prop :=
  ∀ (j : Nat) y, ys[j]? = some y → mysql_checked_oct_typed b p c (i + j) = y

private theorem reads_append {b : List Int} {p c i : Int} {xs ys : List Int} (h : Reads b p c i (xs ++ ys)) :
    Reads b p c i xs ∧ Reads b p c (i + xs.length) ys := by
  constructor
  · intro j y e
    have lt : j < xs.length := (List.getElem?_eq_some_iff.mp e).1
    exact h j y (by rw [List.getElem?_append_left lt]; exact e)
  · intro j y e
    have t := h (xs.length + j) y (by rw [List.getElem?_append_right (by omega), show xs.length + j - xs.length = j by omega]; exact e)
    rwa [show i + (xs.length : Int) + j = i + ((xs.length + j : Nat) : Int) by omega]

private theorem reads_cons {b : List Int} {p c i x : Int} {ys : List Int} (h : Reads b p c i (x :: ys)) :
    mysql_checked_oct_typed b p c i = x ∧ Reads b p c (i+1) ys := by
  have t := reads_append (xs := [x]) (ys := ys) h
  exact ⟨by have := t.1 0 x rfl; simpa only [Int.natCast_zero, Int.add_zero, Int.ofNat_zero] using this, t.2⟩

private theorem reads_two {b : List Int} {p c i v : Int} (h : Reads b p c i (le v 2)) : mysql_checked_le2_typed b p c i = v % 65536 := by
  obtain ⟨a, h⟩ := reads_cons h
  obtain ⟨a', _⟩ := reads_cons h
  unfold mysql_checked_le2_typed; rw [a, a']; omega

private theorem reads_four {b : List Int} {p c i v : Int} (h : Reads b p c i (le v 4)) : mysql_checked_le4_typed b p c i = v % 4294967296 := by
  obtain ⟨a, h⟩ := reads_cons h
  obtain ⟨a1, h⟩ := reads_cons h
  obtain ⟨a2, h⟩ := reads_cons h
  obtain ⟨a3, _⟩ := reads_cons h
  unfold mysql_checked_le4_typed mysql_checked_le2_typed
  rw [a, a1, show i + 2 = i + 1 + 1 by omega, a2, a3]; omega

private theorem reads_integer {b : List Int} {p c i n v : Int} (s : Bool) (h : Reads b p c i (integer v)) (h0 : 0 ≤ v) (hv : v ≤ 1152921504606846975)
    (quota : i + mysql_checked_mysql_lenenc_size_typed v ≤ n) : mysql_checked_lenenc_typed b p c i n s = v ∧ mysql_checked_int_size_typed (mysql_checked_oct_typed b p c i) = mysql_checked_mysql_lenenc_size_typed v := by
  have low := size_low v h0
  have n0 : ¬ v < 0 := by omega
  have fl : ∀ low, low ≤ v → mysql_checked_floor_ok_typed v low s = v := by
    intro low g; unfold mysql_checked_floor_ok_typed; cases s <;> simp; omega
  unfold integer at h
  unfold mysql_checked_lenenc_typed
  rw [dite_eq_right (by omega)]
  dsimp only
  by_cases h1 : v < 251
  · rw [ite_eq_left h1] at h
    have a := (reads_cons h).1
    have k : mysql_checked_mysql_lenenc_size_typed v = 1 := by unfold mysql_checked_mysql_lenenc_size_typed; simp only [n0, h1, reduceDIte]
    have z : mysql_checked_int_size_typed v = 1 := by unfold mysql_checked_int_size_typed; simp only [n0, h1, reduceDIte]
    rw [k] at quota
    simp only [a, z, k, Int.reduceEq, reduceDIte]
    rw [dite_eq_right (by omega)]; exact ⟨rfl, trivial⟩
  rw [ite_eq_right h1] at h
  by_cases h2 : v < 65536
  · rw [ite_eq_left h2] at h
    obtain ⟨a, h⟩ := reads_cons h
    have t := reads_two h
    have k : mysql_checked_mysql_lenenc_size_typed v = 3 := by unfold mysql_checked_mysql_lenenc_size_typed; simp only [n0, h1, h2, reduceDIte]
    rw [k] at quota
    have z : mysql_checked_int_size_typed 252 = 3 := by decide +kernel
    simp only [a, z, k, t, Int.reduceEq, reduceDIte, and_true]
    rw [dite_eq_right (by omega), show v % 65536 = v by omega]; exact fl _ (by omega)
  rw [ite_eq_right h2] at h
  by_cases h3 : v < 16777216
  · rw [ite_eq_left h3] at h
    obtain ⟨a, h⟩ := reads_cons h
    obtain ⟨a1, h⟩ := reads_cons h
    obtain ⟨a2, h⟩ := reads_cons h
    obtain ⟨a3, _⟩ := reads_cons h
    have k : mysql_checked_mysql_lenenc_size_typed v = 4 := by unfold mysql_checked_mysql_lenenc_size_typed; simp only [n0, h1, h2, h3, reduceDIte]
    rw [k] at quota
    have z : mysql_checked_int_size_typed 253 = 4 := by decide +kernel
    rw [show i + 1 + 1 + 1 = i + 3 by omega] at a3
    simp only [a, z, k, a3, mysql_checked_le2_typed, a1, a2, Int.reduceEq, reduceDIte, and_true]
    rw [dite_eq_right (by omega), show v % 256 + 256 * (v / 256 % 256) + 65536 * (v / 256 / 256 % 256) = v by omega]; exact fl _ (by omega)
  · rw [ite_eq_right h3] at h
    obtain ⟨a, h⟩ := reads_cons h
    obtain ⟨a1, h⟩ := reads_cons h
    obtain ⟨a2, h⟩ := reads_cons h
    obtain ⟨a3, h⟩ := reads_cons h
    obtain ⟨a4, h⟩ := reads_cons h
    obtain ⟨a5, h⟩ := reads_cons h
    obtain ⟨a6, h⟩ := reads_cons h
    obtain ⟨a7, h⟩ := reads_cons h
    obtain ⟨a8, _⟩ := reads_cons h
    have k : mysql_checked_mysql_lenenc_size_typed v = 9 := by unfold mysql_checked_mysql_lenenc_size_typed; simp only [n0, h1, h2, h3, reduceDIte]
    rw [k] at quota
    have z : mysql_checked_int_size_typed 254 = 9 := by decide +kernel
    simp only [Int.add_assoc, Int.reduceAdd] at a1 a2 a3 a4 a5 a6 a7 a8
    simp only [a, z, k, a8, mysql_checked_le4_typed, mysql_checked_le2_typed, Int.add_assoc, Int.reduceAdd, a1, a2, a3, a4, a5, a6, a7, Int.reduceEq, reduceDIte, and_true]
    rw [dite_eq_right (by omega), dite_eq_right (by omega)]
    have sum : v % 256 + (256 * (v / 256 % 256) + (65536 * (v / 256 / 256 % 256 + 256 * (v / 256 / 256 / 256 % 256)) +
        4294967296 * (v / 256 / 256 / 256 / 256 % 256 + (256 * (v / 256 / 256 / 256 / 256 / 256 % 256) +
          65536 * (v / 256 / 256 / 256 / 256 / 256 / 256 % 256 + 256 * (v / 256 / 256 / 256 / 256 / 256 / 256 / 256 % 256)))))) = v := by omega
    rw [sum]; exact fl _ (by omega)

private theorem list_load (xs : List Int) (i : Nat) (y : Int) (h : xs[i]? = some y) (a : 0 ≤ y) (z : y ≤ 255) : mysql_checked_load_typed xs i = y := by
  have lt : i < xs.length := (List.getElem?_eq_some_iff.mp h).1
  rw [load_ref _ _ (by omega) (by omega), Int.toNat_natCast, h, Option.getD_some]
  exact Int.emod_eq_of_lt a (by omega)

private theorem le_byte (v : Int) (k : Nat) : ∀ x ∈ le v k, 0 ≤ x ∧ x ≤ 255 := by
  induction k generalizing v with
  | zero => intro x m; simp [le] at m
  | succ k ih =>
    intro x m
    simp only [le, List.mem_cons] at m
    rcases m with rfl | m
    · omega
    · exact ih _ x m

private theorem integer_byte (v : Int) (h : 0 ≤ v) : ∀ x ∈ integer v, 0 ≤ x ∧ x ≤ 255 := by
  intro x m
  unfold integer at m
  repeat' split at m
  all_goals simp only [List.mem_cons, List.not_mem_nil, or_false] at m
  · omega
  all_goals
    rcases m with rfl | m
    · decide
    · exact le_byte _ _ x m

private theorem window_byte (b : List Int) (p n : Int) : ∀ x ∈ window b p n, 0 ≤ x ∧ x ≤ 255 := by
  intro x m
  unfold window at m
  obtain ⟨y, _, rfl⟩ := List.mem_map.mp m
  unfold aU8Wrap; omega

-- Encoding then decoding returns the same integer, in strict mode too, for every nonnegative fixnum.
theorem lenenc_round_trip (v : Int) (strict : Bool) (h : 0 ≤ v) (k : v ≤ 1152921504606846975) :
    mysql_checked_mysql_decode_lenenc_typed (mysql_checked_mysql_encode_lenenc_typed v) 0 (mysql_checked_mysql_lenenc_size_typed v) strict = v := by
  have s := size_low v h
  have l := integer_length v h
  rw [(fresh_images [] v 0 0 0).1, ite_eq_left h]
  unfold mysql_checked_mysql_decode_lenenc_typed
  rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]; omega)]
  refine (reads_integer strict ?_ h k (by omega)).1
  intro j y e
  have b := integer_byte v h y (List.mem_of_getElem? e)
  have lt : j < (integer v).length := (List.getElem?_eq_some_iff.mp e).1
  rw [oct_flat _ _ _ _ (by omega), show (0 - 4 + 4 + (0 + (j:Int)) : Int) = j by omega]
  exact list_load _ j y e b.1 b.2

abbrev Bytes (xs : List Int) : Prop := ∀ x ∈ xs, 0 ≤ x ∧ x ≤ 255

private theorem packet_length (seq : Int) (xs : List Int) : ((packet seq xs).length : Int) = xs.length + 4 := by
  unfold packet; rw [len_append, len_append, len_single, le_length]; omega

private theorem packet_reads (seq : Int) (xs : List Int) (small : (xs.length : Int) ≤ 16777215) (b : Bytes xs) :
    Reads (packet seq xs) 0 16777215 0 xs := by
  intro j y e
  have lt : j < xs.length := (List.getElem?_eq_some_iff.mp e).1
  have r := b y (List.mem_of_getElem? e)
  rw [oct_flat _ _ _ _ (by omega), show (0 + 4 + (0 + (j:Int)) : Int) = ((4 + j : Nat) : Int) by omega]
  refine list_load _ _ y ?_ r.1 r.2
  unfold packet
  rw [List.getElem?_append_right (by simp [le_length])]
  simpa [le_length] using e

private theorem packet_header (seq : Int) (xs : List Int) (small : (xs.length : Int) < 16777216) (a : 0 ≤ seq) (z : seq ≤ 255) :
    mysql_checked_u24_typed (packet seq xs) 0 = xs.length ∧ mysql_checked_load_typed (packet seq xs) 3 = seq := by
  have g : ∀ (i : Nat) y, (le xs.length 3 ++ [seq])[i]? = some y → 0 ≤ y → y ≤ 255 → mysql_checked_load_typed (packet seq xs) i = y := by
    intro i y e p q
    refine list_load _ _ y ?_ p q
    unfold packet
    rw [List.getElem?_append_left (List.getElem?_eq_some_iff.mp e).1]; exact e
  have g0 := g 0 _ rfl (by omega) (by omega)
  have g1 := g 1 _ rfl (by omega) (by omega)
  have g2 := g 2 _ rfl (by omega) (by omega)
  have g3 := g 3 seq rfl a z
  refine ⟨?_, g3⟩
  unfold mysql_checked_u24_typed
  rw [show mysql_checked_load_typed (packet seq xs) 0 = _ from g0, show mysql_checked_load_typed (packet seq xs) (0+1) = _ from g1, show mysql_checked_load_typed (packet seq xs) (0+2) = _ from g2]
  omega

-- A single well-formed packet with an accepted body is committed exactly, under every sufficient budget.
theorem packet_commit (seq : Int) (xs : List Int) (tag f mp cap : Int) (head : xs[0]? = some tag) (b : Bytes xs) (small : (xs.length : Int) ≤ 16777214)
    (s0 : 0 ≤ seq) (s1 : seq ≤ 255) (f0 : 0 ≤ f) (f1 : f ≤ 31) (packets : 1 ≤ mp) (payload : xs.length ≤ cap)
    (start : if mysql_checked_on_p_typed f 1 = true then tag = 10 → seq = 0 else seq = 0)
    (body : 0 ≤ if mysql_checked_on_p_typed f 1 = true then mysql_checked_reply_typed (packet seq xs) 0 16777215 xs.length f else mysql_checked_command_typed (packet seq xs) 0 16777215 xs.length f) :
    mysql_checked_mysql_validate_typed (packet seq xs) 0 (xs.length + 4) f 16777215 mp cap = [0, 1, (xs.length : Int) + 4, tag, seq, (xs.length : Int), 1, 0] := by
  have l := packet_length seq xs
  have pos : 0 < xs.length := (List.getElem?_eq_some_iff.mp head).1
  obtain ⟨h1, h2⟩ := packet_header seq xs (by omega) s0 s1
  have h3 : mysql_checked_oct_typed (packet seq xs) 0 16777215 0 = tag := packet_reads seq xs (by omega) b 0 tag head
  have run : mysql_checked_chunks_typed (packet seq xs) 0 (xs.length + 4) seq 16777215 cap 0 (mp - 0) (by omega) = xs.length := by
    rw [mysql_checked_chunks_typed, dite_eq_right (by omega), dite_eq_right (by omega)]
    dsimp only
    rw [h1, dite_eq_right (by rw [show mysql_checked_load_typed (packet seq xs) (0+3) = seq from h2]; simp),
      dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega), dite_eq_right (by omega), dite_eq_left (by omega)]
    omega
  have st : mysql_checked_start_p_typed (mysql_checked_on_p_typed f 1) tag seq 0 (-1) (-1) = true := by
    rw [start_iff]
    cases o : mysql_checked_on_p_typed f 1 <;> rw [o] at start
    · simpa using start
    · simp only [reduceIte] at start ⊢
      by_cases t : tag = 10
      · rw [ite_eq_left t]; exact ⟨trivial, start t⟩
      · rw [ite_eq_right t]; exact Or.inl trivial
  have msg : mysql_checked_message_typed (packet seq xs) 0 (xs.length + 4) f 16777215 cap 0 (-1) (-1) (mp - 0) (by omega) = xs.length := by
    unfold mysql_checked_message_typed
    simp only [show mysql_checked_load_typed (packet seq xs) (0+3) = seq from h2, run, h3, st, dite_eq_ite]
    rw [ite_eq_right (by omega), ite_eq_right (by omega), ite_eq_right (by decide)]
    cases o : mysql_checked_on_p_typed f 1 <;> rw [o] at body <;> simp only [Bool.false_eq_true, reduceIte] at body ⊢ <;> exact ite_eq_right (by omega)
  unfold mysql_checked_mysql_validate_typed mysql_checked_mysql_validate_into_typed
  rw [dite_eq_right (by decide +kernel), dite_eq_right (by
    change ¬ (!mysql_checked_valid_p_typed (packet seq xs).length 0 (xs.length + 4) f 16777215 mp cap) = true
    rw [(arguments_iff ..).mpr ⟨by decide, by omega, by omega, f0, f1, by decide, by decide, by omega, by omega⟩]; decide)]
  rw [show mysql_checked_record_typed mysql_checked_mysql_meta_new_typed 0 0 0 (-1) (-1) 0 0 0 = [0,0,0,-1,-1,0,0,0] from record_exact _ (by decide +kernel) ..]
  rw [mysql_checked_stream_typed]
  simp only [show mysql_checked_field_typed [0,0,0,-1,-1,0,0,0] 1 = 0 from rfl, show mysql_checked_field_typed [0,0,0,-1,-1,0,0,0] 3 = -1 from rfl,
    show mysql_checked_field_typed [0,0,0,-1,-1,0,0,0] 4 = -1 from rfl, show mysql_checked_field_typed [0,0,0,-1,-1,0,0,0] 5 = 0 from rfl,
    show mysql_checked_field_typed [0,0,0,-1,-1,0,0,0] 6 = 0 from rfl]
  rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega)]
  simp only [msg]
  rw [dite_eq_right (by omega), mysql_checked_stream_typed]
  dsimp only
  have q : mysql_checked_fulls_typed xs.length 16777215 = 0 := by unfold mysql_checked_fulls_typed; rw [dite_eq_left (by simp; omega)]
  rw [q, dite_eq_left (by omega), record_exact _ rfl, h3, show mysql_checked_load_typed (packet seq xs) (0+3) = seq from h2]
  simp only [reduceDIte, show ((xs.length : Int) > 0) from by omega]
  rw [show Int.fmod (seq + (0 + 1 - 1)) 256 = seq by rw [Int.fmod_eq_emod_of_nonneg _ (by decide)]; omega,
    show (0 + (xs.length : Int) + 4 * (0 + 1) - 0) = xs.length + 4 by omega]
  rfl

private theorem char_shift (b b' : List Int) (p p' c c' i n d : Int) (s : Bool) (h : i < n)
    (same : ∀ j, i ≤ j → j < n → mysql_checked_oct_typed b p c j = mysql_checked_oct_typed b' p' c' (j+d)) :
    mysql_checked_char_size_typed b p c i n s = mysql_checked_char_size_typed b' p' c' (i+d) (n+d) s := by
  have pk : ∀ k, 0 ≤ k → mysql_checked_peek_typed b p c (i+k) n = mysql_checked_peek_typed b' p' c' (i+d+k) (n+d) := by
    intro k k0
    unfold mysql_checked_peek_typed
    by_cases r : i + k < n
    · rw [dite_eq_left r, dite_eq_left (by omega), same (i+k) (by omega) r, show i + k + d = i + d + k by omega]
    · rw [dite_eq_right r, dite_eq_right (by omega)]
  unfold mysql_checked_char_size_typed
  rw [same i (by omega) h, pk 1 (by decide), pk 2 (by decide), pk 3 (by decide)]

private theorem text_shift (b b' : List Int) (p p' c c' i n d : Int) (s : Bool) (left : Int) (hl : left ≥ 0)
    (same : ∀ j, i ≤ j → j < n → mysql_checked_oct_typed b p c j = mysql_checked_oct_typed b' p' c' (j+d)) :
    mysql_checked_text_p_typed b p c i n s left hl = mysql_checked_text_p_typed b' p' c' (i+d) (n+d) s left hl := by
  fun_induction mysql_checked_text_p_typed b p c i n s left hl
  case case1 =>
    rename_i i left req h1
    rw [mysql_checked_text_p_typed, dite_eq_left (by omega)]
    by_cases e : i = n
    · rw [decide_eq_true e, decide_eq_true (by omega)]
    · rw [decide_eq_false e, decide_eq_false (by omega)]
  case case2 => rw [mysql_checked_text_p_typed, dite_eq_right (by omega), dite_eq_left (by omega)]
  case case3 =>
    rename_i i left req h1 h2 k h3 ih
    have e := char_shift b b' p p' c c' i n d s (by omega) same
    conv => rhs; rw [mysql_checked_text_p_typed, dite_eq_right (by omega), dite_eq_right (by omega)]
    dsimp only
    simp only [← e, show ∀ x : Int, i + d + x = i + x + d from fun x => by omega]
    rw [dite_eq_left h3]
    exact ih (fun j j0 j1 => same j (by omega) j1)
  case case4 =>
    rename_i i left req h1 h2 k h3
    have e := char_shift b b' p p' c c' i n d s (by omega) same
    rw [mysql_checked_text_p_typed, dite_eq_right (by omega), dite_eq_right (by omega)]
    dsimp only
    rw [dite_eq_right (by rw [← e]; exact h3)]

private theorem text_move (b b' : List Int) (p p' c c' i n i' n' : Int) (s : Bool) (e : i' - i = n' - n)
    (same : ∀ j, i ≤ j → j < n → mysql_checked_oct_typed b p c j = mysql_checked_oct_typed b' p' c' (j + (i' - i))) :
    mysql_checked_text_typed b p c i n s = mysql_checked_text_typed b' p' c' i' n' s := by
  unfold mysql_checked_text_typed
  by_cases h : i ≤ n
  · have t := text_shift b b' p p' c c' i n (i'-i) s (n-i) (by omega) same
    simp only [h, show i' ≤ n' by omega, reduceDIte, t]
    simp only [show i + (i' - i) = i' by omega, show n + (i' - i) = n' by omega, show n' - i' = n - i by omega]
  · simp only [h, show ¬ i' ≤ n' by omega, reduceDIte]

-- A source span and its copy inside a packet get the same verdict, UTF-8 included.
private theorem text_copied {b src : List Int} {i p k : Int} (s : Bool) (h : Reads b 0 16777215 i (window src p k)) (hp : 0 ≤ p) (hk : 0 ≤ k)
    (r : p + k ≤ src.length) (small : k ≤ 16777215) :
    mysql_checked_text_typed b 0 16777215 i (i+k) s = mysql_checked_text_typed src (p-4) 1152921504606846975 0 k s := by
  refine (text_move src b (p-4) 0 1152921504606846975 16777215 0 k i (i+k) s (by omega) ?_).symm
  intro j j0 j1
  have w := window_get src p k j.toNat hp r (by omega)
  have t := h j.toNat _ w
  rw [oct_flat _ _ _ _ (by omega), show p - 4 + 4 + j = p + j by omega, show j + (i - 0) = i + (j.toNat : Int) by omega, t]
  congr 1; omega

private theorem name_end {b : List Int} {c : Int} (s : Bool) (ys : List Int) :
    ∀ (i left : Int) (hl : left ≥ 0), Reads b 0 c i (ys ++ [0]) → (∀ x ∈ ys, 32 ≤ x ∧ x ≤ 126) → (ys.length : Int) < left →
      mysql_checked_string_end_typed b 0 c i s left hl = i + ys.length + 1 := by
  induction ys with
  | nil =>
    intro i left hl h _ r
    rw [mysql_checked_string_end_typed, dite_eq_right (by simp at r; omega)]
    simp only [(reads_cons h).1, reduceDIte]; simp
  | cons y ys ih =>
    intro i left hl h a r
    simp only [List.length_cons] at r
    have t := reads_cons (ys := ys ++ [0]) h
    have y1 := a y (List.mem_cons_self ..)
    rw [mysql_checked_string_end_typed, dite_eq_right (by omega)]
    dsimp only
    have bt : mysql_checked_between_typed y 32 126 = true := by unfold mysql_checked_between_typed; simp only [Bool.and_eq_true, decide_eq_true_eq]; exact y1
    rw [t.1, dite_eq_right (by omega), dite_eq_right (by rw [bt]; cases s <;> decide),
      ih (i+1) (left-1) (by omega) t.2 (fun x m => a x (List.mem_cons_of_mem _ m)) (by omega)]
    simp only [List.length_cons]; omega

private theorem zeros_clear (b : List Int) (p c i left : Int) (hl : left ≥ 0) (a : ∀ j, i ≤ j → j < i + left → mysql_checked_oct_typed b p c j = 0) :
    mysql_checked_zeros_p_typed b p c i left hl = true := by
  fun_induction mysql_checked_zeros_p_typed b p c i left hl
  case case1 => rfl
  case case2 =>
    rename_i i left req h1 h2 ih
    exact ih (fun j j0 j1 => a j (by omega) (by omega))
  case case3 =>
    rename_i i left req h1 h2
    exact absurd (a i (by omega) (by omega)) h2

private theorem bytes_append {xs ys : List Int} (a : Bytes xs) (b : Bytes ys) : Bytes (xs ++ ys) := by
  intro x m; rcases List.mem_append.mp m with m | m
  · exact a x m
  · exact b x m

private theorem bytes_cons {x : Int} {ys : List Int} (a : 0 ≤ x) (z : x ≤ 255) (b : Bytes ys) : Bytes (x :: ys) := by
  intro y m; rcases List.mem_cons.mp m with rfl | m
  · exact ⟨a, z⟩
  · exact b y m

private theorem fresh_splice (n : Int) (seq : Int) (xs : List Int) (h : (xs.length : Int) + 4 = n) (k : n ≤ 268435456) :
    splice (mysql_checked_fresh_typed n) 0 (packet seq xs) = packet seq xs := splice_fresh _ _ (by rw [packet_length]; exact h) k

private theorem packet_eq (seq : Int) (xs : List Int) (n : Int) (h : (xs.length : Int) = n) : packet seq xs = le n 3 ++ [seq] ++ xs := by
  unfold packet; rw [h]

-- A query the encoder accepts is committed whole by the client-side validator, in strict mode whenever it is UTF-8.
theorem query_round_trip (b : List Int) (p n f mp cap : Int) (st : Statement b p n) (f0 : 0 ≤ f) (f1 : f ≤ 31) (client : mysql_checked_on_p_typed f 1 = false)
    (utf : mysql_checked_on_p_typed f 4 = true → mysql_checked_text_typed b (p-4) 1152921504606846975 0 n true = 0) (packets : 1 ≤ mp) (payload : n + 1 ≤ cap) :
    mysql_checked_mysql_validate_typed (mysql_checked_mysql_encode_com_query_typed b p n) 0 (n+5) f 16777215 mp cap = [0,1,n+5,3,0,n+1,1,0] := by
  have st' := st
  obtain ⟨h1, h2, h3, h4, h5⟩ := st'
  have w := window_length b p n h1 (by omega) h4
  have len : ((3 :: window b p n).length : Int) = n + 1 := by rw [List.length_cons]; omega
  have im : le (n+1) 3 ++ [0, 3] ++ window b p n = packet 0 (3 :: window b p n) := by
    unfold packet; rw [len, List.append_assoc, List.append_assoc]; rfl
  have by' : Bytes (3 :: window b p n) := bytes_cons (by decide) (by decide) (window_byte b p n)
  have rd := reads_cons (packet_reads 0 _ (by omega) by')
  have tx : ∀ s, (s = true → mysql_checked_on_p_typed f 4 = true) → mysql_checked_text_typed (packet 0 (3 :: window b p n)) 0 16777215 1 (n+1) s = 0 := by
    intro s hs
    have c := text_copied s rd.2 h1 (by omega) h4 (by omega)
    rw [show (0 : Int) + 1 + n = n + 1 by omega] at c
    refine c.trans ?_
    cases s
    · exact (loose_window b p n h1 (by omega) h4 (by omega)).mpr h5
    · exact utf (hs rfl)
  have t := packet_commit 0 (3 :: window b p n) 3 f mp cap rfl by' (by omega) (by decide) (by decide) f0 f1 packets (by omega)
    (by rw [client]; rfl) (by
      rw [client, len]
      show 0 ≤ mysql_checked_command_typed _ 0 16777215 (n+1) f
      unfold mysql_checked_command_typed
      simp only [rd.1, tx (mysql_checked_on_p_typed f 4) id, dite_eq_ite, Int.reduceEq, decide_false, Bool.or_self, Bool.false_eq_true, reduceIte]
      rw [ite_eq_right]
      · decide
      · intro x; simp only [Bool.and_eq_true, decide_eq_true_eq] at x; omega)
  rw [len, show n + 1 + 4 = n + 5 by omega] at t
  rw [(fresh_images b 0 0 p n).2.2, ite_eq_left st, im]
  exact t

-- The fixed commands are accepted under every client flag word.
theorem command_round_trip (id f mp cap : Int) (h : 0 ≤ id) (k : id ≤ 4294967295) (f0 : 0 ≤ f) (f1 : f ≤ 31) (client : mysql_checked_on_p_typed f 1 = false)
    (packets : 1 ≤ mp) (payload : 5 ≤ cap) :
    mysql_checked_mysql_validate_typed (mysql_checked_mysql_encode_com_ping_into_typed (mysql_checked_fresh_typed 5) 0) 0 5 f 16777215 mp cap = [0,1,5,14,0,1,1,0] ∧
    mysql_checked_mysql_validate_typed (mysql_checked_mysql_encode_com_quit_into_typed (mysql_checked_fresh_typed 5) 0) 0 5 f 16777215 mp cap = [0,1,5,1,0,1,1,0] ∧
    mysql_checked_mysql_validate_typed (mysql_checked_mysql_encode_com_stmt_close_into_typed (mysql_checked_fresh_typed 9) 0 id) 0 9 f 16777215 mp cap = [0,1,9,25,0,5,1,0] := by
  have im := command_images (mysql_checked_fresh_typed 5) 0 id
  have im9 := (command_images (mysql_checked_fresh_typed 9) 0 id).2.2
  have l5 := fresh_length' 5 (by decide) (by decide)
  have l9 := fresh_length' 9 (by decide) (by decide)
  refine ⟨?_, ?_, ?_⟩
  · rw [im.1, ite_eq_left ⟨by decide, by omega⟩, show ([1,0,0,0,14] : List Int) = packet 0 [14] from rfl, fresh_splice 5 0 [14] rfl (by decide)]
    refine packet_commit 0 [14] 14 f mp cap rfl (by decide) (by decide) (by decide) (by decide) f0 f1 packets (by simp; omega) (by rw [client]; rfl) ?_
    rw [client]; show 0 ≤ mysql_checked_command_typed [1,0,0,0,14] 0 16777215 1 f
    unfold mysql_checked_command_typed; rw [show mysql_checked_oct_typed [1,0,0,0,14] 0 16777215 0 = 14 by decide +kernel]
    simp only [Int.reduceEq, decide_false, decide_true, Bool.false_or, Bool.or_false, Bool.or_true, Bool.true_or, reduceDIte, Int.le_refl]
  · rw [im.2.1, ite_eq_left ⟨by decide, by omega⟩, show ([1,0,0,0,1] : List Int) = packet 0 [1] from rfl, fresh_splice 5 0 [1] rfl (by decide)]
    refine packet_commit 0 [1] 1 f mp cap rfl (by decide) (by decide) (by decide) (by decide) f0 f1 packets (by simp; omega) (by rw [client]; rfl) ?_
    rw [client]; show 0 ≤ mysql_checked_command_typed [1,0,0,0,1] 0 16777215 1 f
    unfold mysql_checked_command_typed; rw [show mysql_checked_oct_typed [1,0,0,0,1] 0 16777215 0 = 1 by decide +kernel]
    simp only [Int.reduceEq, decide_false, decide_true, Bool.false_or, Bool.or_false, Bool.or_true, Bool.true_or, reduceDIte, Int.le_refl]
  · have by' : Bytes (25 :: le id 4) := bytes_cons (by decide) (by decide) (le_byte id 4)
    rw [im9, ite_eq_left ⟨⟨h, k⟩, by decide, by omega⟩, show [5,0,0,0,25] ++ le id 4 = packet 0 (25 :: le id 4) from (packet_eq 0 _ 5 (by simp [le_length])).symm,
      fresh_splice 9 0 (25 :: le id 4) rfl (by decide)]
    refine packet_commit 0 (25 :: le id 4) 25 f mp cap rfl by' (by simp [le_length]) (by decide) (by decide) f0 f1 packets
      (by simp [le_length]; omega) (by rw [client]; rfl) ?_
    have rd := (reads_cons (packet_reads 0 _ (by simp [le_length]) by')).1
    rw [client]; show 0 ≤ mysql_checked_command_typed (packet 0 (25 :: le id 4)) 0 16777215 5 f
    unfold mysql_checked_command_typed; rw [rd]
    simp only [dite_eq_ite, Int.reduceEq, decide_false, Bool.or_self, Bool.false_eq_true, reduceIte, Int.le_refl]

-- Every OK the encoder can produce is accepted by a server-side validator, strict or not, before and after CLIENT_DEPRECATE_EOF.
theorem ok_round_trip (seq rows id status warnings f mp cap : Int) (info : List Int)
    (args : 0 ≤ rows ∧ 0 ≤ id ∧ 0 ≤ status ∧ status ≤ 65535 ∧ 0 ≤ warnings ∧ warnings ≤ 65535) (fix : rows ≤ 1152921504606846975 ∧ id ≤ 1152921504606846975)
    (s0 : 0 ≤ seq) (s1 : seq ≤ 255) (f0 : 0 ≤ f) (f1 : f ≤ 31) (server : mysql_checked_on_p_typed f 1 = true) (packets : 1 ≤ mp)
    (small : 5 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id ≤ 16777214)
    (payload : 5 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id ≤ cap) :
    let size := mysql_checked_mysql_ok_size_typed seq rows id status warnings info
    mysql_checked_mysql_validate_typed (mysql_checked_mysql_encode_ok_into_typed (mysql_checked_fresh_typed size) 0 seq rows id status warnings info) 0 size f 16777215 mp cap =
      [0,1,size,0,seq,size-4,1,0] := by
  have c := size_low rows args.1
  have d := size_low id args.2.1
  have c' := integer_length rows args.1
  have d' := integer_length id args.2.1
  have l2 : ∀ v, ((le v 2).length : Int) = 2 := fun v => by rw [le_length]; rfl
  have li := window_length info 0 info.length (by decide) (by omega) (by omega)
  have sz := ok_size seq rows id status warnings info
  rw [ite_eq_left ⟨args, s0, s1, small⟩] at sz
  dsimp only; rw [sz]
  let xs := 0 :: (integer rows ++ (integer id ++ (le status 2 ++ (le warnings 2 ++ window info 0 info.length))))
  have len : (xs.length : Int) = 5 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id := by
    show ((_ :: _ : List Int).length : Int) = _
    rw [List.length_cons, Int.natCast_add, len_append, len_append, len_append, len_append, c', d', l2, l2, li]; omega
  have by' : Bytes xs := bytes_cons (by decide) (by decide) (bytes_append (integer_byte rows args.1) (bytes_append (integer_byte id args.2.1)
    (bytes_append (le_byte _ _) (bytes_append (le_byte _ _) (window_byte _ _ _)))))
  have g := ok_image (mysql_checked_fresh_typed (9 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id)) 0 seq rows id status warnings info
  dsimp only at g
  rw [ite_eq_left ⟨⟨args, s0, s1, small⟩, by decide, by rw [fresh_length' _ (by omega) (by omega)]; omega⟩] at g
  have im : le (5 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id) 3 ++ [seq, 0] ++ integer rows ++ integer id ++ le status 2 ++
      le warnings 2 ++ window info 0 info.length = packet seq xs := by
    unfold packet; rw [len]; simp only [xs, List.append_assoc, List.cons_append, List.nil_append]
  rw [g, im, fresh_splice _ seq xs (by omega) (by omega)]
  have rd := reads_cons (packet_reads seq xs (by omega) by')
  have r1 := reads_append rd.2
  have r2 := reads_append r1.2
  have t := packet_commit seq xs 0 f mp cap rfl by' (by omega) s0 s1 f0 f1 packets (by omega) (by rw [server]; intro x; exact absurd x (by decide)) (by
    rw [server]
    show 0 ≤ mysql_checked_reply_typed _ 0 16777215 xs.length f
    unfold mysql_checked_reply_typed
    simp only [rd.1, reduceDIte]
    unfold mysql_checked_ok_body_typed
    have i1 := reads_integer (n := xs.length) (mysql_checked_on_p_typed f 4) r1.1 args.1 fix.1 (by omega)
    have i2 := reads_integer (n := xs.length) (mysql_checked_on_p_typed f 4) r2.1 args.2.1 fix.2 (by omega)
    rw [show (0 : Int) + 1 = 1 from rfl, c'] at i2
    rw [show (0 : Int) + 1 = 1 from rfl] at i1
    simp only [i1.1, i1.2, i2.1, i2.2, dite_eq_ite]
    rw [ite_eq_right (by omega), ite_eq_right (by omega), ite_eq_right]
    · decide
    · intro x; simp only [Bool.and_eq_true, decide_eq_true_eq, Bool.ite_false_right] at x; omega)
  rw [len] at t
  rw [show 9 + (info.length : Int) + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id = 5 + info.length + mysql_checked_mysql_lenenc_size_typed rows + mysql_checked_mysql_lenenc_size_typed id + 4 by omega]
  rw [t, Int.add_sub_cancel]

-- The same for EOF, which only exists without CLIENT_DEPRECATE_EOF.
theorem eof_round_trip (seq warnings status f mp cap : Int) (args : 0 ≤ warnings ∧ warnings ≤ 65535 ∧ 0 ≤ status ∧ status ≤ 65535 ∧ 0 ≤ seq ∧ seq ≤ 255)
    (f0 : 0 ≤ f) (f1 : f ≤ 31) (server : mysql_checked_on_p_typed f 1 = true) (four : mysql_checked_on_p_typed f 2 = true) (old : mysql_checked_on_p_typed f 16 = false) (packets : 1 ≤ mp) (payload : 5 ≤ cap) :
    mysql_checked_mysql_validate_typed (mysql_checked_mysql_encode_eof_into_typed (mysql_checked_fresh_typed 9) 0 seq warnings status) 0 9 f 16777215 mp cap = [0,1,9,254,seq,5,1,0] := by
  have l9 := fresh_length' 9 (by decide) (by decide)
  have by' : Bytes (254 :: (le warnings 2 ++ le status 2)) := bytes_cons (by decide) (by decide) (bytes_append (le_byte _ _) (le_byte _ _))
  rw [eof_image, ite_eq_left ⟨args, by decide, by omega⟩, show [5,0,0,seq,254] ++ le warnings 2 ++ le status 2 = packet seq (254 :: (le warnings 2 ++ le status 2)) from (packet_eq seq _ 5 (by simp [le_length])).symm,
    fresh_splice 9 seq _ rfl (by decide)]
  refine packet_commit seq _ 254 f mp cap rfl by' (by simp [le_length]) (by omega) (by omega) f0 f1 packets (by simp [le_length]; omega)
    (by rw [server]; intro x; exact absurd x (by decide)) ?_
  have rd := (reads_cons (packet_reads seq _ (by simp [le_length]) by')).1
  rw [server]; show 0 ≤ mysql_checked_reply_typed (packet seq (254 :: (le warnings 2 ++ le status 2))) 0 16777215 5 f
  unfold mysql_checked_reply_typed; rw [rd]
  simp only [old, four, Int.reduceEq, Bool.not_false, reduceDIte, Int.le_refl]

-- The same for ERR. Strict mode additionally needs a UTF-8 message.
theorem err_round_trip (seq code f mp cap : Int) (state msg : List Int) (h : 0 ≤ code ∧ code ≤ 65535) (st : State state)
    (clean : ∀ x ∈ window msg 0 msg.length, x ≠ 0) (utf : mysql_checked_on_p_typed f 4 = true → mysql_checked_text_typed msg (0-4) 1152921504606846975 0 msg.length true = 0)
    (s0 : 0 ≤ seq) (s1 : seq ≤ 255) (f0 : 0 ≤ f) (f1 : f ≤ 31) (server : mysql_checked_on_p_typed f 1 = true) (four : mysql_checked_on_p_typed f 2 = true) (packets : 1 ≤ mp)
    (small : 9 + msg.length ≤ 16777214) (payload : 9 + (msg.length : Int) ≤ cap) :
    mysql_checked_mysql_validate_typed (mysql_checked_mysql_encode_err_into_typed (mysql_checked_fresh_typed (13 + msg.length)) 0 seq code state msg) 0 (13 + msg.length) f 16777215 mp cap =
      [0,1,13 + (msg.length : Int),255,seq,9 + (msg.length : Int),1,0] := by
  have l2 : ∀ v, ((le v 2).length : Int) = 2 := fun v => by rw [le_length]; rfl
  have li := window_length msg 0 msg.length (by decide) (by omega) (by omega)
  have ls := window_length state 0 5 (by decide) (by decide) (by have := st.1; omega)
  let xs := 255 :: (le code 2 ++ (35 :: (window state 0 5 ++ window msg 0 msg.length)))
  have len : (xs.length : Int) = 9 + msg.length := by
    show ((_ :: _ : List Int).length : Int) = _
    rw [List.length_cons, Int.natCast_add, len_append, List.length_cons, Int.natCast_add, len_append, l2, ls, li]; omega
  have by' : Bytes xs := bytes_cons (by decide) (by decide) (bytes_append (le_byte _ _) (bytes_cons (by decide) (by decide)
    (bytes_append (window_byte _ _ _) (window_byte _ _ _))))
  have im : le (9 + msg.length) 3 ++ [seq, 255] ++ le code 2 ++ [35] ++ window state 0 5 ++ window msg 0 msg.length = packet seq xs := by
    unfold packet; rw [len]; simp only [xs, List.append_assoc, List.cons_append, List.nil_append]
  rw [err_image _ _ _ _ _ _ (by omega), ite_eq_left ⟨⟨⟨h.1, h.2, st, clean⟩, s0, s1, small⟩, by decide, by rw [fresh_length' _ (by omega) (by omega)]; omega⟩,
    im, fresh_splice _ seq xs (by omega) (by omega)]
  have rd := reads_cons (packet_reads seq xs (by omega) by')
  have r1 := reads_append rd.2
  rw [l2] at r1
  have r2 := reads_cons r1.2
  have r3 := reads_append r2.2
  rw [ls] at r3
  simp only [Int.reduceAdd] at r2 r3
  have ch : ∀ k : Int, 4 ≤ k → k ≤ 8 → mysql_checked_state_char_p_typed (mysql_checked_oct_typed (packet seq xs) 0 16777215 k) = true := by
    intro k k0 k1
    have w := window_get state 0 5 (k-4).toNat (by decide) (by have := st.1; omega) (by omega)
    have m := st.2 _ (List.mem_of_getElem? w)
    rw [show k = 4 + ((k-4).toNat : Int) by omega, r3.1 _ _ w]
    unfold mysql_checked_state_char_p_typed mysql_checked_between_typed
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, dite_eq_ite, Bool.ite_true_left]
    exact m
  have sq : mysql_checked_sqlstate_p_typed (packet seq xs) 0 16777215 3 = true := by
    unfold mysql_checked_sqlstate_p_typed
    rw [dite_eq_left r2.1]
    iterate 4 rw [dite_eq_left (ch _ (by decide) (by decide))]
    exact ch 8 (by decide) (by decide)
  have tx : mysql_checked_text_typed (packet seq xs) 0 16777215 9 xs.length (mysql_checked_on_p_typed f 4) = 0 := by
    rw [len, text_copied (mysql_checked_on_p_typed f 4) r3.2 (by decide) (by omega) (by omega) (by omega)]
    cases s : mysql_checked_on_p_typed f 4
    · exact (loose_window msg 0 msg.length (by decide) (by omega) (by omega) (by omega)).mpr clean
    · exact utf s
  have t := packet_commit seq xs 255 f mp cap rfl by' (by omega) s0 s1 f0 f1 packets (by omega) (by rw [server]; intro x; exact absurd x (by decide)) (by
    rw [server]
    show 0 ≤ mysql_checked_reply_typed _ 0 16777215 xs.length f
    unfold mysql_checked_reply_typed
    simp only [rd.1, Int.reduceEq, reduceDIte]
    unfold mysql_checked_err_body_typed
    simp only [four, sq, reduceDIte, tx]
    rw [dite_eq_right (by omega)]; decide)
  rw [len] at t
  rw [show (13 : Int) + msg.length = 9 + msg.length + 4 by omega]
  exact t

private theorem low_word (x : Int) : x % 65536 % 65536 = x % 65536 := by omega

private theorem high_word (x : Int) (h : 0 ≤ x) (k : x ≤ 4294967295) : x / 65536 % 65536 = x / 65536 := by omega

private theorem greeting_body (b : List Int) (n z f low high : Int)
    (z0 : 0 ≤ z) (long : z + 31 + 13 < n)
    (v1 : ∀ s, mysql_checked_string_end_typed b 0 16777215 1 s (n - 1) (by omega) = z) (fill : mysql_checked_oct_typed b 0 16777215 (z + 12) = 0)
    (zs : mysql_checked_zeros_p_typed b 0 16777215 (z + 21) 10 (by decide) = true) (l : mysql_checked_le2_typed b 0 16777215 (z + 13) = low) (alen : mysql_checked_oct_typed b 0 16777215 (z + 20) = 21)
    (sc : mysql_checked_scramble_typed low 21 = 13) (h : mysql_checked_le2_typed b 0 16777215 (z + 18) = high) (pl : mysql_checked_on_p_typed high 8 = true)
    (v2 : ∀ s, mysql_checked_string_end_typed b 0 16777215 (z + 31 + 13) s (n - (z + 31 + 13)) (by omega) = n) : 0 ≤ mysql_checked_handshake_typed b 0 16777215 n f := by
  have n0 : ¬ n < 0 := by omega
  have q0 : ¬ z + 31 + 13 > n := by omega
  unfold mysql_checked_handshake_typed
  dsimp only
  rw [dite_eq_right (by omega), v1, dite_eq_right (by omega)]
  unfold mysql_checked_handshake_tail_typed
  dsimp only
  rw [dite_eq_right (by omega), dite_eq_right (by rw [fill]; decide), dite_eq_right (by rw [zs]; cases mysql_checked_on_p_typed f 4 <;> decide)]
  simp only [l, h, alen, pl, Bool.not_true, Bool.and_false, Bool.false_and, Bool.false_eq_true, sc, v2, q0, n0, reduceDIte, Int.le_refl]

-- The same for the greeting, which opens the stream at sequence id 0 and needs its flag.
theorem handshake_round_trip (version salt plugin : List Int) (conn caps charset status f mp cap : Int)
    (g : Greeting version salt plugin conn caps charset status) (f0 : 0 ≤ f) (f1 : f ≤ 31) (server : mysql_checked_on_p_typed f 1 = true) (allowed : mysql_checked_on_p_typed f 8 = true)
    (packets : 1 ≤ mp) (payload : 47 + (version.length : Int) + plugin.length ≤ cap) :
    let size : Int := 51 + version.length + plugin.length
    mysql_checked_mysql_validate_typed (mysql_checked_mysql_encode_handshake_v10_into_typed (mysql_checked_fresh_typed size) 0 version conn salt caps charset status plugin) 0 size f 16777215 mp cap =
      [0,1,size,10,0,size-4,1,0] := by
  have g' := g
  obtain ⟨g1, g2, g3, g4, g5, g6, g7, g8, g9, g10⟩ := g'
  have l2 : ∀ v, ((le v 2).length : Int) = 2 := fun v => by rw [le_length]; rfl
  have l4 : ∀ v, ((le v 4).length : Int) = 4 := fun v => by rw [le_length]; rfl
  have l10 : ∀ v, ((le v 10).length : Int) = 10 := fun v => by rw [le_length]; rfl
  have lv := window_length version 0 version.length (by decide) (by omega) (by omega)
  have q1 := window_length salt 0 8 (by decide) (by decide) (by omega)
  have q2 := window_length salt 8 12 (by decide) (by decide) (by omega)
  have lp := window_length plugin 0 plugin.length (by decide) (by omega) (by omega)
  obtain ⟨xs, form⟩ : ∃ xs, xs = greeting version salt plugin conn caps charset status := ⟨_, rfl⟩
  have len : (xs.length : Int) = 47 + version.length + plugin.length := by
    rw [form]; unfold greeting; simp only [len_append, len_single, l2, l4, l10, lv, q1, q2, lp]; omega
  have one : ∀ x : Int, 0 ≤ x → x ≤ 255 → Bytes [x] := fun x a z => bytes_cons a z (fun _ m => by simp at m)
  have by' : Bytes xs := by
    rw [form]; unfold greeting
    repeat' apply bytes_append
    all_goals first | exact window_byte _ _ _ | exact le_byte _ _ | exact one _ (by omega) (by omega)
  dsimp only
  rw [handshake_image, ite_eq_left ⟨g, by decide, by rw [fresh_length' _ (by omega) (by omega)]; omega⟩,
    show le (47 + version.length + plugin.length) 3 ++ [0] ++ greeting version salt plugin conn caps charset status = packet 0 xs by unfold packet; rw [len, form],
    fresh_splice _ 0 xs (by omega) (by omega)]
  have rd := packet_reads 0 xs (by omega) by'
  have rd' : Reads (packet 0 xs) 0 16777215 0 (10 :: ((window version 0 version.length ++ [0]) ++ (le conn 4 ++ (window salt 0 8 ++ (0 :: (le (caps % 65536) 2 ++ (charset ::
      (le status 2 ++ (le (caps / 65536) 2 ++ (21 :: (le 0 10 ++ (window salt 8 12 ++ (0 :: (window plugin 0 plugin.length ++ [0])))))))))))))) := by
    have e := form
    unfold greeting at e
    simp only [List.append_assoc, List.cons_append, List.nil_append] at e ⊢
    rw [← e]; exact rd
  have r0 := reads_cons rd'
  have r1 := reads_append r0.2
  have r2 := reads_append r1.2
  have r3 := reads_append r2.2
  have r4 := reads_cons r3.2
  have r5 := reads_append r4.2
  have r6 := reads_cons r5.2
  have r7 := reads_append r6.2
  have r8 := reads_append r7.2
  have r9 := reads_cons r8.2
  have r10 := reads_append r9.2
  have r11 := reads_append r10.2
  have r12 := reads_cons r11.2
  simp only [len_append, len_single, l2, l4, l10, lv, q1, q2] at r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11 r12
  have go : ∀ {i j : Int} {ys : List Int}, Reads (packet 0 xs) 0 16777215 i ys → i = j → Reads (packet 0 xs) 0 16777215 j ys := by
    intro i j ys h e; rw [← e]; exact h
  have at' : ∀ {i j v : Int}, mysql_checked_oct_typed (packet 0 xs) 0 16777215 i = v → i = j → mysql_checked_oct_typed (packet 0 xs) 0 16777215 j = v := by
    intro i j v h e; rw [← e]; exact h
  have v1 : ∀ s, mysql_checked_string_end_typed (packet 0 xs) 0 16777215 1 s (xs.length - 1) (by omega) = version.length + 2 := by
    intro s
    rw [name_end s (window version 0 version.length) 1 _ (by omega) (go r1.1 (by decide)) g8 (by omega), lv]; omega
  have v2 : ∀ s, mysql_checked_string_end_typed (packet 0 xs) 0 16777215 (version.length + 2 + 31 + 13) s (xs.length - (version.length + 2 + 31 + 13)) (by omega) = xs.length := by
    intro s
    rw [name_end s (window plugin 0 plugin.length) _ _ (by omega) (go r12.2 (by omega)) g9 (by omega), lp]; omega
  have fill := at' (j := version.length + 2 + 12) r4.1 (by omega)
  have low := reads_two (go (j := version.length + 2 + 13) r5.1 (by omega))
  have high := reads_two (go (j := version.length + 2 + 18) r8.1 (by omega))
  have alen := at' (j := version.length + 2 + 20) r9.1 (by omega)
  have zs : mysql_checked_zeros_p_typed (packet 0 xs) 0 16777215 (version.length + 2 + 21) 10 (by decide) = true := by
    apply zeros_clear
    intro j j0 j1
    have t := go (j := version.length + 2 + 21) r10.1 (by omega) (j - (version.length + 2 + 21)).toNat 0
    rw [show (version.length : Int) + 2 + 21 + ((j - (version.length + 2 + 21)).toNat : Int) = j by omega] at t
    apply t
    have ten : ∀ k : Nat, k < 10 → (le 0 10)[k]? = some 0 := by decide +kernel
    exact ten _ (by omega)
  have sc : mysql_checked_scramble_typed (caps % 65536 % 65536) 21 = 13 := by
    rw [scramble_length, low_word caps, cap_low caps g3.1 g3.2, g4]; rfl
  have pl : mysql_checked_on_p_typed (caps / 65536 % 65536) 8 = true := by
    rw [high_word caps g3.1 g3.2, cap_high caps g3.1 g3.2, g5]
  have hd : xs[0]? = some 10 := by
    rw [form]; unfold greeting; simp only [List.append_assoc, List.cons_append, List.getElem?_cons_zero]
  have body := greeting_body (packet 0 xs) xs.length (version.length + 2) f _ _ (by omega) (by omega) v1 fill zs low alen sc high pl v2
  have t := packet_commit 0 xs 10 f mp cap hd by' (by omega) (by decide) (by decide) f0 f1 packets (by omega) (by rw [server]; intro _; rfl)
    (by
      rw [server]
      show 0 ≤ mysql_checked_reply_typed _ 0 16777215 xs.length f
      unfold mysql_checked_reply_typed
      dsimp only
      rw [r0.1, dite_eq_right (by decide), dite_eq_right (by decide), dite_eq_right (by decide), dite_eq_left rfl, dite_eq_left allowed]
      exact body)
  rw [len] at t
  rw [show (51 : Int) + version.length + plugin.length = 47 + version.length + plugin.length + 4 by omega, t, Int.add_sub_cancel]

#print axioms command_edges
#print axioms text_edges
#print axioms utf8_edges
#print axioms integer_edges
#print axioms string_edges
#print axioms ok_edges
#print axioms reply_edges
#print axioms err_edges
#print axioms name_edges
#print axioms filler_edges
#print axioms scramble_edges
#print axioms greeting_edges
#print axioms sequence_edges
#print axioms chunk_edges
#print axioms budget_edges
#print axioms argument_edges
#print axioms rollback_edges
#print axioms size_edges
#print axioms greeting_size_edges
#print axioms encoder_goldens
#print axioms arguments_iff
#print axioms invalid_arguments
#print axioms prefix_rollback
#print axioms framing_exact
#print axioms chunks_quota_zero
#print axioms start_iff
#print axioms lenenc_sound
#print axioms framing_mapped
#print axioms decode_sound
#print axioms decode_string_sound
#print axioms utf8_scalar
#print axioms utf8_width_iff
#print axioms text_sound
#print axioms string_end_sound
#print axioms ok_sound
#print axioms err_sound
#print axioms scramble_length
#print axioms handshake_sound
#print axioms command_sound
#print axioms reply_sound
#print axioms message_sound
#print axioms stream_sound
#print axioms validate_sound
#print axioms validate_bounds
#print axioms lenenc_image
#print axioms packet_image
#print axioms query_image
#print axioms command_images
#print axioms ok_image
#print axioms err_image
#print axioms eof_image
#print axioms handshake_image
#print axioms fresh_images
#print axioms lenenc_round_trip
#print axioms packet_commit
#print axioms query_round_trip
#print axioms command_round_trip
#print axioms ok_round_trip
#print axioms eof_round_trip
#print axioms err_round_trip
#print axioms handshake_round_trip

end MysqlCheckedProof
