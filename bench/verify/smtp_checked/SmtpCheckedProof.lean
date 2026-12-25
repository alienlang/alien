-- @alien-proof: extracted
-- SMTP commands, replies and message bodies. Regression theorems come first for isolated mutation checks.
import SmtpCheckedExtracted

namespace SmtpCheckedProof
open AlienPrelude SmtpCheckedExtracted
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

-- Wire literals are ASCII, so each character is one octet.
def text (s : String) : List Int := s.toList.map fun c => c.toNat

-- The full record of a one-shot validation with ample budgets, and its status alone.
def parse (s : String) (f : Int) : List Int := smtp_checked_smtp_validate_typed (text s) 0 (text s).length f 1000 99 9999 9

def status (f : Int) (s : String) : Int := smtp_checked_field_typed (parse s f) 0

-- Status with explicit line, frame, data and reply line budgets, at a nonzero offset inside a larger buffer.
def capped (s : String) (f lim mf limit ml : Int) : Int :=
  smtp_checked_field_typed (smtp_checked_smtp_validate_typed (text ("##" ++ s ++ "\r\n")) 2 (2 + (text s).length) f lim mf limit ml) 0

-- A string of `n` equal characters.
def rep (n : Nat) (c : Char) : String := String.ofList (List.replicate n c)

theorem line_edges :
    smtp_checked_line_typed [97,13,10] 0 3 3 256 = 1 ∧ smtp_checked_line_typed [97,13,10] 0 3 2 256 = -6 ∧
    smtp_checked_line_typed [97,13,10] 0 2 3 256 = -2 ∧ smtp_checked_line_typed [97,13,10] 0 1 3 256 = -2 ∧
    smtp_checked_line_typed [97,13,10] 0 3 1 256 = -6 ∧ smtp_checked_line_typed [97,10] 0 2 9 256 = -4 ∧
    smtp_checked_line_typed [97,13,13,10] 0 4 9 256 = -4 ∧ smtp_checked_line_typed [97,13,65] 0 3 9 256 = -4 ∧
    smtp_checked_line_typed [0,13,10] 0 3 9 256 = -11 ∧ smtp_checked_line_typed [31,13,10] 0 3 9 127 = -11 ∧
    smtp_checked_line_typed [9,32,126,13,10] 0 5 9 256 = 3 ∧ smtp_checked_line_typed [127,13,10] 0 3 9 128 = -11 ∧
    smtp_checked_line_typed [127,255,13,10] 0 4 9 127 = 2 ∧ smtp_checked_line_typed [255,13,10] 0 3 9 256 = -11 ∧
    smtp_checked_line_typed [13,10] 0 2 2 256 = 0 ∧ smtp_checked_line_typed [] 0 0 9 256 = -2 ∧
    smtp_checked_line_typed [13,10] 0 2 (-1) 256 = -2 ∧ smtp_checked_line_typed [13,10,13,10] 3 2 9 256 = -2 := by decide +kernel

theorem verb_words :
    ["EHLO a", "HELO a", "MAIL FROM:<>", "RCPT TO:<a@b>", "DATA\r\n.", "BDAT 0", "RSET", "NOOP", "QUIT", "STARTTLS", "VRFY a"].map
      (fun s => smtp_checked_field_typed (parse (s ++ "\r\n") 12) 3) = [1,2,3,4,5,6,7,8,9,10,11] ∧
    ["ehlo a", "hElO a", "mail from:<>", "rcpt To:<a@b>", "dATA\r\n.", "bdat 0", "rset", "noop", "quit", "StartTls", "vrfy a"].map
      (fun s => smtp_checked_field_typed (parse (s ++ "\r\n") 12) 3) = [1,2,3,4,5,6,7,8,9,10,11] ∧
    ["EHLOX a", "EHL a", "EHLO1 a", "DATAX", "RSETS", "QUI", "STARTTLSX", "STARTTL", "STARTTLSSTARTTLS", "HELP", "AUTH x", "", " RSET", "NOOP\t", "NOOP-a",
     "@HLO a", "[HLO a", "`HLO a", "RSE\\"].map (fun s => status 12 (s ++ "\r\n")) = List.replicate 19 (-3) := by decide +kernel

theorem literal_edges :
    ["1.2.3.4", "0.0.0.0", "255.249.199.100", "IPv6:::", "IPv6:::1", "ipV6:1::", "IPv6:1:2:3:4:5:6:7:8", "IPv6:1:2:3:4:5:6::", "IPv6:::1:2:3:4:5:6",
     "IPv6:1:2:3::4:5:6", "IPv6:aBcD:Ef01::", "IPv6:::ffff:1.2.3.4", "IPv6:1:2:3:4:5:6:1.2.3.4", "IPv6:1:2:3:4::1.2.3.4"].map
      (fun s => status 0 ("EHLO [" ++ s ++ "]\r\n")) = List.replicate 14 0 ∧
    ["", "1.2.3", "1.2.3.4.5", "1.2.3.", ".1.2.3", "1..2.3", "256.1.1.1", "1.2.3.300", "01.2.3.4", "1.2.3.00", "1.2.3.0004", "1.2.3.a", "1.2.3.4 ", "1:2:3:4",
     "IPv6", "IPv6:", "IPv6::", "IPv6::1", "IPv6:1:", "IPv6:1:2:3:4:5:6:7", "IPv6:1:2:3:4:5:6:7:8:9", "IPv6:1:2:3:4:5:6:7::", "IPv6:1::2:3:4:5:6:7", "IPv6:1::2::3",
     "IPv6:1:::2", "IPv6:12345::", "IPv6:g::", "IPv6:1:2:3:4:5:1.2.3.4", "IPv6:1:2:3:4:5:6:7:1.2.3.4", "IPv6:1:2:3:4:5::1.2.3.4", "IPv6:::1.2.3", "IPv6-::1",
     "IPv7:::1", "IPv6:1/2::", "IPv6:1;::", "IPv6:1;2:3:4:5:6:7:8", "x-tag:1", "1.2.3.4]"].map (fun s => status 0 ("EHLO [" ++ s ++ "]\r\n")) = List.replicate 38 (-5) ∧
    ["EHLO [1.2.3.4\r\n", "EHLO [1.2.3.4x\r\n", "HELO [1.2.3.4]\r\n", "EHLO [\r\n", "EHLO 1.2.3.4]\r\n"].map (status 0) = List.replicate 5 (-5) := by decide +kernel

theorem domain_edges :
    ["a", "9", "a-b", "a--b.c", "xn--p1ai", "Z.A.z.0.9", rep 63 'a'].map (fun s => status 0 ("EHLO " ++ s ++ "\r\n")) = List.replicate 7 0 ∧
    ["", "-a", "a-", "a.-b", "a-.b", ".a", "a.", "a..b", "a_b", "a b", "a/b", "a:b", "a@b", "a[b", "a`b", rep 64 'a'].map
      (fun s => status 0 ("EHLO " ++ s ++ "\r\n")) = List.replicate 16 (-5) ∧
    ["EHLO\r\n", "HELO\r\n", "EHLO  a\r\n", "HELO a \r\n"].map (status 0) = List.replicate 4 (-5) ∧
    smtp_checked_domain_p_typed [195,169,46,195,169] 0 5 0 true 256 = true ∧ smtp_checked_domain_p_typed [195,169] 0 2 0 false 256 = false ∧
    smtp_checked_domain_p_typed [128] 0 1 0 true 256 = false ∧ smtp_checked_domain_p_typed [97,46,169] 0 3 0 true 256 = false ∧
    smtp_checked_domain_p_typed ((List.replicate 63 [195,169]).flatten) 0 126 0 true 256 = true ∧
    smtp_checked_domain_p_typed ((List.replicate 64 [195,169]).flatten) 0 128 0 true 256 = false := by decide +kernel

theorem mailbox_edges :
    ["<>", "<a@b>", "<a.b+c@d.e>", "<!#$%&'*+-/=?^_`|~@x>", "<" ++ rep 64 'l' ++ "@b>", "<a@[1.2.3.4]>", "<a@[IPv6:::1]>"].map
      (fun s => status 0 ("MAIL FROM:" ++ s ++ "\r\n")) = List.replicate 7 0 ∧
    ["", "<", ">", "< >", "a@b", "<a@b", "a@b>", "<a@b>>", "<a@b><c@d>", "<a<b@c>", "<a>b@c>", "<a b@c>", "<a@b >", "<@b>", "<a@>", "<a>", "<.a@b>", "<a.@b>",
     "<a..b@c>", "<\"a\"@b>", "<a\\b@c>", "<@x:a@b>", "<a,b@c>", "<a;b@c>", "<a:b@c>", "<(a)@b>", "<(a@b>", "ab@c>", "<a@b  SIZE=1", "<a[@b>", "<a]@b>", "<a@b@c>", "<postmaster>", "<a@b>x",
     "<" ++ rep 65 'l' ++ "@b>", "<a@[1.2.3]>"].map
      (fun s => status 0 ("MAIL FROM:" ++ s ++ "\r\n")) = List.replicate 36 (-5) ∧
    ["<a@b>", "<postmaster>", "<PostMaster>", "<postmaster@a>", "<a@[1.2.3.4]>"].map (fun s => status 0 ("RCPT TO:" ++ s ++ "\r\n")) = List.replicate 5 0 ∧
    ["<>", "<postmaste>", "<postmasterx>", "<postmasterpostmaster>", "<postmaste1>", "<a@b> SIZE=1", "<a@b> ", "<a>"].map (fun s => status 0 ("RCPT TO:" ++ s ++ "\r\n")) = List.replicate 8 (-5) ∧
    ["MAIL\r\n", "MAIL <a@b>\r\n", "MAIL FROM <a@b>\r\n", "MAIL FROM: <a@b>\r\n", "MAIL  FROM:<a@b>\r\n", "MAIL TO:<a@b>\r\n", "MAIL FROMX:<a@b>\r\n", "RCPT\r\n",
     "RCPT FROM:<a@b>\r\n", "RCPT TO <a@b>\r\n", "RCPT TOO:<a@b>\r\n", "RCPT TO: <a@b>\r\n"].map (status 0) = List.replicate 12 (-5) := by decide +kernel

theorem parameter_edges :
    [" SIZE=0", " size=12345678901234567890", " BODY=7BIT", " body=8bitmime", " SIZE=1 BODY=7BIT", " BODY=8BITMIME SIZE=007"].map
      (fun s => status 0 ("MAIL FROM:<a@b>" ++ s ++ "\r\n")) = List.replicate 6 0 ∧
    [" ", "  SIZE=1", " SIZE=1 ", " SIZE", " SIZE=", " SIZE=x", " SIZE=1x", " SIZE=-1", " SIZE=123456789012345678901", " SIZE:1", " SIZES=1", " SIZF=1", " SIZE=1 SIZE=2", " BODY", " BODY=",
     " BODY=7", " BODY=8BIT", " BODY=7BITMIME", " BODY=8BITMIMES", " BODY=7BITS", " BODY=9BIT", " BODY=9BITMIME", " BODZ=7BIT", " BODY=7BIT8", " BODY=8BITMIME9",
     " BODY:7BIT", " BODY=7BIT BODY=7BIT", " X=1", " =1", "\tSIZE=1", " SIZE=1\tBODY=7BIT"].map
      (fun s => status 0 ("MAIL FROM:<a@b>" ++ s ++ "\r\n")) = List.replicate 31 (-5) ∧
    status 0 "MAIL FROM:<a@b> SMTPUTF8\r\n" = -10 ∧
    [" SMTPUTF8", " smtputf8 SIZE=1", " SIZE=1 BODY=7BIT SMTPUTF8"].map (fun s => parse ("MAIL FROM:<>" ++ s ++ "\r\n") 2) =
      [[0,1,23,3,3,0,0,2],[0,1,30,3,3,0,0,2],[0,1,40,3,3,0,0,2]] ∧ parse "MAIL FROM:<> SIZE=1\r\n" 2 = [0,1,21,3,3,0,0,0] ∧
    [" SMTPUTF", " SMTPUTF88", " SMTPUTF7", " SMTPUTE8", " SMTPUTF8=1", " SMTPUTF8 SMTPUTF8"].map (fun s => status 2 ("MAIL FROM:<>" ++ s ++ "\r\n")) = List.replicate 6 (-5) := by decide +kernel

theorem argument_edges :
    ["RSET\r\n", "NOOP\r\n", "NOOP x\r\n", "NOOP ~!\r\n", "QUIT\r\n", "VRFY a@b\r\n"].map (status 0) = List.replicate 6 0 ∧
    ["RSET x\r\n", "RSET \r\n", "QUIT 1\r\n", "DATA x\r\n.\r\n", "DATA \r\n.\r\n", "STARTTLS x\r\n", "STARTTLS \r\n", "NOOP \r\n", "NOOP a b\r\n", "NOOP a\tb\r\n",
     "NOOP  a\r\n", "NOOP a \r\n", "VRFY\r\n", "VRFY \r\n", "VRFY a b\r\n"].map (status 8) = List.replicate 15 (-5) := by decide +kernel

theorem bdat_edges :
    parse "BDAT 3\r\n\n\r.BDAT 0\r\nBDAT 2 LAST\r\nab" 4 = [0,3,34,6,6,5,0,4] ∧ parse "bdat 0 last\r\n" 4 = [0,1,13,6,6,0,0,4] ∧
    ["BDAT\r\n", "BDAT \r\n", "BDAT x\r\n", "BDAT -1\r\n", "BDAT +1\r\na", "BDAT 01\r\na", "BDAT 00\r\n", "BDAT 1x\r\na", "BDAT 1 \r\na", "BDAT 1 LASTS\r\na", "BDAT 1 LAS\r\na",
     "BDAT 1  LAST\r\na", "BDAT 1 LAST \r\na", "BDAT 1LAST\r\na", "BDAT 1\tLAST\r\na", "BDAT 0x1\r\na", "BDAT LAST\r\n", "BDAT :\r\n"].map (status 4) = List.replicate 18 (-5) ∧
    ["BDAT 10000\r\n", "BDAT 99999999999999999\r\n", "BDAT 100000000000000000\r\n", "BDAT 99999999999999999999999999\r\n"].map (status 4) = List.replicate 4 (-8) ∧
    ["BDAT 1\r\n", "BDAT 3\r\nab", "BDAT 9999\r\n", "BDAT 2 LAST\r\na"].map (status 4) = List.replicate 4 (-2) ∧
    ["BDAT 1 LAST\r\naBDAT 1\r\nb", "BDAT 1 LAST\r\naBDAT 0 LAST\r\n", "BDAT 0\r\nDATA\r\n.\r\n", "BDAT 0 LAST\r\nDATA\r\n.\r\n", "BDAT 0 LAST\r\nNOOP\r\nRCPT TO:<a@b>\r\nVRFY a\r\nBDAT 0\r\n"].map
      (status 4) = List.replicate 5 (-12) ∧
    ["RSET", "EHLO a", "HELO a", "MAIL FROM:<>", "QUIT", "STARTTLS"].map (fun s => status 12 ("BDAT 0 LAST\r\n" ++ s ++ "\r\nBDAT 0\r\nRSET\r\nDATA\r\n.\r\n")) = List.replicate 6 0 := by decide +kernel

theorem data_edges :
    parse "DATA\r\n.\r\n" 0 = [0,1,9,5,5,0,0,0] ∧ parse "DATA\r\nab\r\n\r\n..\r\n..c.\r\n.\r\nQUIT\r\n" 0 = [0,2,31,5,9,14,4,0] ∧
    ["DATA\r\n", "DATA\r\n.", "DATA\r\n.\r", "DATA\r\na\r\n", "DATA\r\na\r\n.", "DATA\r\na\r\n..\r\n", "DATA\r\na\r\n.\r"].map (status 0) = List.replicate 7 (-2) ∧
    ["DATA\r\na\n.\n", "DATA\r\na\r\n.\n", "DATA\r\na\n.\r\n", "DATA\r\na\r.\r\n.\r\n", "DATA\r\na\r\n.\r\r\n", "DATA\r\n\n.\r\n", "DATA\r\n\r.\r\n", "DATA\r\na\r\n\r\r\n.\r\n", "DATA\n.\r\n", "DATA\r.\r\n"].map
      (status 0) = List.replicate 10 (-4) ∧
    ["DATA\r\n.a\r\n.\r\n", "DATA\r\na\r\n.b\r\n.\r\n", "DATA\r\n. \r\n.\r\n"].map (status 0) = List.replicate 3 (-5) ∧
    smtp_checked_field_typed (smtp_checked_smtp_validate_typed (text "DATA\r\n" ++ [0,13,10,46,13,10]) 0 12 0 1000 9 99 9) 0 = -11 ∧
    smtp_checked_smtp_validate_typed (text "DATA\r\n" ++ [9,127,128,255,13,10,46,13,10]) 0 15 0 1000 9 99 9 = [0,1,15,5,5,6,1,0] := by decide +kernel

theorem reply_edges :
    parse "220 a b\r\n250-x\r\n250-\r\n250 y\r\n354\r\n" 1 = [0,3,34,220,354,5,5,0] ∧ parse "559 \r\n200\t\r\n" 1 = [-5,1,6,559,559,0,1,0] ∧
    ["200\r\n", "259 a\r\n", "559-a\r\n559\r\n", "300-\r\n300 \r\n", "250 a\tb\r\n"].map (status 1) = List.replicate 5 0 ∧
    ["", "2", "25", "2 0", "25a", "159 a", "199 a", "600 a", "260 a", "599 a", "2/0 a", "25: a", "25/ a", "a50 a"].map (fun s => status 1 (s ++ "\r\n")) = List.replicate 14 (-3) ∧
    ["250-a\r\n220 b\r\n", "250-a\r\n251-b\r\n250 c\r\n", "250-a\r\n250-b\r\n550 c\r\n"].map (status 1) = List.replicate 3 (-9) ∧
    ["250x\r\n", "2500\r\n", "250_a\r\n", "250.\r\n"].map (status 1) = List.replicate 4 (-5) ∧
    ["250-a\r\n", "250 a", "250 a\r", "250-a\r\n250-b\r\n"].map (status 1) = List.replicate 4 (-2) ∧
    ["250 a\n", "250 a\r\r\n", "250-a\n250 b\r\n", "250\n"].map (status 1) = List.replicate 4 (-4) ∧
    smtp_checked_field_typed (smtp_checked_smtp_validate_typed (text "250 " ++ [127,13,10]) 0 7 1 1000 9 9 9) 0 = -11 ∧
    smtp_checked_field_typed (smtp_checked_smtp_validate_typed (text "250 " ++ [1,13,10]) 0 7 3 1000 9 9 9) 0 = -11 := by decide +kernel

theorem starttls_edges :
    parse "STARTTLS\r\n" 24 = [0,1,10,10,10,0,0,8] ∧ parse "NOOP\r\nSTARTTLS\r\nX" 24 = [-10,1,6,8,8,0,0,0] ∧
    ["STARTTLS\r\nNOOP\r\n", "STARTTLS\r\n\r", "STARTTLS\r\n "].map (status 24) = List.replicate 3 (-10) ∧
    parse "STARTTLS\r\nNOOP\r\n" 8 = [0,2,16,10,8,0,0,8] ∧ status 0 "STARTTLS\r\n" = -10 ∧ status 16 "STARTTLS\r\n" = -10 := by decide +kernel

theorem policy_edges :
    [0,4,8,12].map (fun f => status f "BDAT 0\r\n") = [-10,0,-10,0] ∧ [0,32].map (fun f => status f "VRFY a\r\n") = [0,-10] ∧
    parse "VRFY a\r\nBDAT 0\r\nSTARTTLS\r\nNOOP\r\n" 12 = [0,4,32,11,8,0,0,44] ∧
    smtp_checked_smtp_validate_typed (text "NOOP " ++ [195,169,13,10]) 0 9 2 1000 9 9 9 = [0,1,9,8,8,0,0,2] ∧
    smtp_checked_smtp_validate_typed (text "NOOP " ++ [195,169,13,10]) 0 9 0 1000 9 9 9 = [-11,0,0,0,0,0,0,0] ∧
    smtp_checked_smtp_validate_typed (text "MAIL FROM:<" ++ [195,169,64,195,169,62,13,10]) 0 19 2 1000 9 9 9 = [0,1,19,3,3,0,0,2] ∧
    smtp_checked_smtp_validate_typed (text "RCPT TO:<" ++ [195,169,64,195,169,62,13,10]) 0 17 2 1000 9 9 9 = [0,1,17,4,4,0,0,2] ∧
    smtp_checked_smtp_validate_typed (text "EHLO " ++ [195,169,13,10]) 0 9 2 1000 9 9 9 = [-5,0,0,0,0,0,0,0] ∧
    smtp_checked_smtp_validate_typed (text "HELO " ++ [195,169,13,10]) 0 9 2 1000 9 9 9 = [-5,0,0,0,0,0,0,0] ∧
    smtp_checked_smtp_validate_typed (text "250-" ++ [195,169,13,10] ++ text "250 a\r\n") 0 15 3 1000 9 9 9 = [0,1,15,250,250,3,2,2] ∧
    smtp_checked_smtp_validate_typed (text "250 " ++ [195,40,13,10]) 0 8 3 1000 9 9 9 = [-11,0,0,0,0,0,0,0] := by decide +kernel

theorem utf8_edges :
    [[194,128],[223,191],[224,160,128],[237,159,191],[239,191,191],[240,144,128,128],[244,143,191,191],[65,195,169,66]].map
      (fun b => smtp_checked_utf8_p_typed (b ++ [13,10]) 0 b.length 512) = List.replicate 8 true ∧
    [[128],[193,191],[194],[194,65],[224,159,191],[237,160,128],[225,128],[225,128,65],[240,143,191,191],[244,144,128,128],[245,128,128,128],[241,128,128],[241,128,128,65],[255]].map
      (fun b => smtp_checked_utf8_p_typed (b ++ [13,10]) 0 b.length 512) = List.replicate 14 false := by decide +kernel

theorem budget_edges :
    capped "NOOP\r\n" 0 6 1 0 0 = 0 ∧ capped "NOOP\r\n" 0 5 1 0 0 = -6 ∧ capped "NOOP\r\nNOOP\r\n" 0 99 1 0 0 = -7 ∧ capped "NOOP\r\nNOOP\r\n" 0 99 2 0 0 = 0 ∧
    capped "" 0 0 0 0 0 = 0 ∧ capped "NOOP" 0 99 9 9 9 = -2 ∧ capped "NOOP" 0 4 9 9 9 = -2 ∧ capped "NOOP\r" 0 99 9 9 9 = -2 ∧
    capped "DATA\r\na\r\nb\r\n.\r\n" 0 99 1 6 0 = 0 ∧ capped "DATA\r\na\r\nb\r\n.\r\n" 0 99 1 5 0 = -8 ∧ capped "DATA\r\n.\r\n" 0 99 1 0 0 = 0 ∧
    capped "DATA\r\na\r\n.\r\nDATA\r\nb\r\n.\r\n" 0 99 9 5 0 = -8 ∧ capped "DATA\r\nabcdef\r\n.\r\n" 0 8 9 99 0 = 0 ∧ capped "DATA\r\nabcdefg\r\n.\r\n" 0 8 9 99 0 = -6 ∧
    capped "DATA\r\n..abcde\r\n.\r\n" 0 8 9 99 0 = 0 ∧ capped "BDAT 2\r\nabBDAT 1\r\nc" 4 99 9 3 0 = 0 ∧ capped "BDAT 2\r\nabBDAT 1\r\nc" 4 99 9 2 0 = -8 ∧
    capped "250-a\r\n250 b\r\n" 1 99 1 0 2 = 0 ∧ capped "250-a\r\n250 b\r\n" 1 99 1 0 1 = -7 ∧ capped "250 b\r\n" 1 99 1 0 0 = -7 ∧
    capped "NOOP\r\n" 0 6 0 0 0 = -7 := by decide +kernel

-- A 255 octet domain and a 256 octet path are the longest accepted.
theorem length_edges :
    smtp_checked_domain_p_typed ((List.replicate 127 [97,46]).flatten ++ [97]) 0 255 0 false 256 = true ∧
    smtp_checked_domain_p_typed ((List.replicate 127 [97,46]).flatten ++ [97,97]) 0 256 0 false 256 = false ∧
    smtp_checked_path_typed ([60,97,64] ++ (List.replicate 125 [97,46]).flatten ++ [97,97,62]) 0 true false = 256 ∧
    smtp_checked_path_typed ([60,97,64] ++ (List.replicate 126 [97,46]).flatten ++ [97,62]) 0 true false = -5 := by decide +kernel

theorem record_edges :
    parse "" 0 = [0,0,0,0,0,0,0,0] ∧ parse "EHLO a\r\nVRFY x\r\nDATA\r\n..\r\n.\r\nHELP\r\nRSET\r\n" 0 = [-3,3,29,1,5,3,1,32] ∧
    parse "EHLO a\r\nMAIL FROM:<>\r\nRCPT TO:<a@b>\r\nDATA\r\nx\r\ny\r\n" 0 = [-2,3,37,1,4,0,0,0] ∧
    parse "250-a\r\n250 b\r\n354 c\r\n250-d\r\n251 e\r\n" 1 = [-9,2,21,250,354,3,3,0] ∧
    smtp_checked_smtp_validate_into_typed (text "NOOP\r\n") 0 6 0 99 9 9 9 [7,7,7,7,7,7,7] = [-1,7,7,7,7,7,7] ∧
    smtp_checked_smtp_validate_into_typed (text "NOOP\r\n") 0 6 0 99 9 9 9 [] = [] ∧
    smtp_checked_smtp_validate_into_typed (text "NOOP\r\n") 0 6 0 99 9 9 9 [7,7,7,7,7,7,7,7,7] = [0,1,6,8,8,0,0,0,7] ∧
    smtp_checked_smtp_validate_into_typed (text "NOOP\r\n") 0 6 64 99 9 9 9 [7,7,7,7,7,7,7,7,7] = [-1,0,0,0,0,0,0,0,7] ∧
    [smtp_checked_smtp_meta_rc_typed, smtp_checked_smtp_meta_frames_typed, smtp_checked_smtp_meta_consumed_typed, smtp_checked_smtp_meta_first_kind_typed,
     smtp_checked_smtp_meta_last_kind_typed, smtp_checked_smtp_meta_data_bytes_typed, smtp_checked_smtp_meta_data_lines_typed, smtp_checked_smtp_meta_policy_typed].map
      (· [1,2,3,4,5,6,7,8]) = [1,2,3,4,5,6,7,8] ∧ smtp_checked_smtp_meta_rc_typed [0,0,0,0,0,0,0] = -1 := by decide +kernel

theorem encoder_edges :
    [text "a", text "[1.2.3.4]", text "", text "a b", text "[1.2.3]", text "a\r\nRSET", [195,169]].map smtp_checked_smtp_ehlo_size_typed = [8,16,-5,-5,-5,-5,-5] ∧
    [text "", text "a@b", text "postmaster", text "a", text "a@b>\r\nRSET", text "a@b> SIZE=1", [195,169,64,97]].map smtp_checked_smtp_mail_from_size_typed = [14,17,-5,-5,-5,-5,-5] ∧
    [text "", text "a@b", text "postmaster", text "a", text "a@b>", [195,169,64,97]].map smtp_checked_smtp_rcpt_to_size_typed = [-5,15,22,-5,-5,-5] ∧
    [[97,64] ++ (List.replicate 125 [97,46]).flatten ++ [97,97], [97,64] ++ (List.replicate 126 [97,46]).flatten ++ [97]].map
      (fun a => (smtp_checked_smtp_mail_from_size_typed a, smtp_checked_smtp_rcpt_to_size_typed a)) = [(268,266),(-5,-5)] ∧
    [0,1,4,5,6,7,8,9,10,11].map smtp_checked_smtp_simple_cmd_size_typed = [-3,-3,-3,6,-3,6,6,6,10,-3] ∧
    [text "", text "a\r\n", text ".\r\n", text "a", text "a\n", text "a\r", text "a\rb\r\n", text "\n.\r\n", [0,13,10]].map
      smtp_checked_smtp_data_body_size_typed = [3,6,7,-2,-4,-2,-4,-4,-11] ∧
    [159,199,200,250,259,260,559,560].map (fun c => smtp_checked_smtp_reply_size_typed c (text "ok")) = [-3,-3,8,8,8,-3,8,-3] ∧
    [text "", text "a\tb", text "a\n", text "a\r\n220 x", [127], [195,169]].map (smtp_checked_smtp_reply_size_typed 250) = [6,9,-11,-11,-11,-11] := by decide +kernel

theorem encoder_goldens :
    smtp_checked_smtp_encode_ehlo_typed (text "a.b") = text "EHLO a.b\r\n" ∧ smtp_checked_smtp_encode_mail_from_typed [] = text "MAIL FROM:<>\r\n" ∧
    smtp_checked_smtp_encode_mail_from_typed (text "a@b") = text "MAIL FROM:<a@b>\r\n" ∧ smtp_checked_smtp_encode_rcpt_to_typed (text "a@b") = text "RCPT TO:<a@b>\r\n" ∧
    [5,7,8,9,10,6].map smtp_checked_smtp_encode_simple_cmd_typed = [text "DATA\r\n", text "RSET\r\n", text "NOOP\r\n", text "QUIT\r\n", text "STARTTLS\r\n", []] ∧
    smtp_checked_smtp_encode_data_body_typed (text ".\r\na.\r\n..b\r\n") = text "..\r\na.\r\n...b\r\n.\r\n" ∧
    smtp_checked_smtp_encode_reply_typed 259 (text "ok") true = text "259 ok\r\n" ∧ smtp_checked_smtp_encode_reply_typed 503 [] false = text "503-\r\n" ∧
    smtp_checked_smtp_encode_data_body_into_typed (text ".\r\n") [1,1,1,1,1,1,1,1,1] 1 = [1,46,46,13,10,46,13,10,1] ∧
    smtp_checked_smtp_encode_data_body_into_typed (text ".\r\n") [1,1,1,1,1,1,1] 1 = [1,1,1,1,1,1,1] ∧
    smtp_checked_smtp_encode_simple_cmd_into_typed 9 [1,1,1,1,1,1,1] (-1) = [1,1,1,1,1,1,1] ∧
    smtp_checked_smtp_encode_ehlo_into_typed (text "-") (List.replicate 9 1) 0 = List.replicate 9 1 := by decide +kernel

-- The other builders on whole images, and the validator on what they build.
theorem encoder_accepted :
    [smtp_checked_smtp_encode_ehlo_typed (text "[IPv6:::1]"), smtp_checked_smtp_encode_mail_from_typed (text "a@b"), smtp_checked_smtp_encode_mail_from_typed [],
     smtp_checked_smtp_encode_rcpt_to_typed (text "Postmaster"), smtp_checked_smtp_encode_simple_cmd_typed 7, smtp_checked_smtp_encode_simple_cmd_typed 10,
     smtp_checked_smtp_encode_simple_cmd_typed 5 ++ smtp_checked_smtp_encode_data_body_typed (text ".\r\n")].map
      (fun b => smtp_checked_smtp_validate_typed b 0 b.length 24 1000 1 9 0) =
      [[0,1,17,1,1,0,0,0],[0,1,17,3,3,0,0,0],[0,1,14,3,3,0,0,0],[0,1,22,4,4,0,0,0],[0,1,6,7,7,0,0,0],[0,1,10,10,10,0,0,8],[0,1,13,5,5,3,1,0]] ∧
    (fun b => smtp_checked_smtp_validate_typed b 0 b.length 1 1000 1 9 2)
      (smtp_checked_smtp_encode_reply_typed 250 (text "a") false ++ smtp_checked_smtp_encode_reply_typed 250 [] true) = [0,1,13,250,250,1,2,0] := by decide +kernel

-- Octet `i`, or -1 outside the vector.
def oct (b : List Int) (i : Int) : Int := smtp_checked_load_typed b i

-- One line octet: a tab, printable ASCII, or anything from the class number up.
def Text (cls c : Int) : Prop := c = 9 ∨ (32 ≤ c ∧ c ≤ 126) ∨ cls ≤ c

private theorem text_class (c cls : Int) (h : 127 ≤ cls) : smtp_checked_in_p_typed c cls = true ↔ Text cls c := by
  unfold smtp_checked_in_p_typed Text
  rw [dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega), dite_eq_right (by omega)]
  simp

private theorem span_bounds (b : List Int) (p cls n : Int) (h : n ≥ 0) :
    p ≤ smtp_checked_span_typed b p cls n h ∧ smtp_checked_span_typed b p cls n h ≤ p + n ∧
    (∀ i, p ≤ i → i < smtp_checked_span_typed b p cls n h → smtp_checked_in_p_typed (oct b i) cls = true) ∧
    (smtp_checked_span_typed b p cls n h < p + n →
      smtp_checked_in_p_typed (oct b (smtp_checked_span_typed b p cls n h)) cls = false) := by
  fun_induction smtp_checked_span_typed b p cls n h with
  | case1 => refine ⟨by omega, by omega, ?_, ?_⟩ <;> intros <;> omega
  | case2 p n h h0 h1 ih =>
    obtain ⟨a, c, d, e⟩ := ih
    refine ⟨by omega, by omega, ?_, fun q => e (by omega)⟩
    intro i lo hi
    by_cases x : i = p
    · subst x; exact h1
    · exact d i (by omega) hi
  | case3 p n h h0 h1 => exact ⟨by omega, by omega, by intros; omega, fun _ => Bool.eq_false_iff.mpr h1⟩

private theorem span_eq (b : List Int) (p cls n r : Int) (h : n ≥ 0) (lo : p ≤ r) (hi : r < p + n)
    (all : ∀ i, p ≤ i → i < r → smtp_checked_in_p_typed (oct b i) cls = true)
    (stop : smtp_checked_in_p_typed (oct b r) cls = false) : smtp_checked_span_typed b p cls n h = r := by
  obtain ⟨a, c, d, e⟩ := span_bounds b p cls n h
  apply Int.le_antisymm
  · apply Int.not_lt.mp; intro x
    rw [d r lo x] at stop; contradiction
  · apply Int.not_lt.mp; intro x
    have := all _ a x
    rw [e (by omega)] at this; contradiction

-- An accepted line is exactly text up to a CR LF pair, inside the slice and the limit. Nothing else is accepted.
theorem line_exact (b : List Int) (p e cap cls q : Int) (c : 127 ≤ cls) (hq : 0 ≤ q) :
    smtp_checked_line_typed b p e cap cls = q ↔
      p ≤ q ∧ q + 2 ≤ e ∧ q + 2 ≤ p + cap ∧ (∀ i, p ≤ i → i < q → Text cls (oct b i)) ∧ oct b q = 13 ∧ oct b (q + 1) = 10 := by
  have t13 : smtp_checked_in_p_typed 13 cls = false := by
    rw [Bool.eq_false_iff, ne_eq, text_class _ _ c]; unfold Text; omega
  have key (n : Int) (hn : n ≥ 0) (short : Int) (neg : short < 0) (hp : p ≤ e) :
      (if _h : smtp_checked_span_typed b p cls n hn ≥ p + n then short
       else if _h : oct b (smtp_checked_span_typed b p cls n hn) = 10 then -4
       else if _h : (!decide (oct b (smtp_checked_span_typed b p cls n hn) = 13)) = true then -11
       else if _h : smtp_checked_span_typed b p cls n hn + 1 ≥ p + n then short
       else if _h : (!decide (oct b (smtp_checked_span_typed b p cls n hn + 1) = 10)) = true then -4
       else smtp_checked_span_typed b p cls n hn) = q ↔
      p ≤ q ∧ q + 2 ≤ p + n ∧ (∀ i, p ≤ i → i < q → Text cls (oct b i)) ∧ oct b q = 13 ∧ oct b (q + 1) = 10 := by
    obtain ⟨lo, hi, all, stop⟩ := span_bounds b p cls n hn
    constructor
    · intro h
      repeat' split at h
      all_goals try omega
      rename_i h1 h2 h3 h4 h5
      simp only [Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not] at h3 h5
      subst h
      exact ⟨lo, by omega, fun i a z => (text_class _ _ c).mp (all i a z), h3, h5⟩
    · intro ⟨a, z, txt, cr, lf⟩
      have x : smtp_checked_span_typed b p cls n hn = q :=
        span_eq b p cls n q hn a (by omega) (fun i u v => (text_class _ _ c).mpr (txt i u v)) (by rw [cr]; exact t13)
      simp only [x, cr, lf]
      rw [dite_eq_right (by omega), dite_eq_right (by decide), dite_eq_right (by decide), dite_eq_right (by omega), dite_eq_right (by decide)]
  unfold smtp_checked_line_typed
  by_cases bad : cap < 0 ∨ p > e
  · rw [dite_eq_left (by simpa using bad)]
    constructor
    · omega
    · intro ⟨_, _, _, _⟩; omega
  rw [dite_eq_right (by simpa using bad)]
  by_cases clip : cap < e - p
  · simp only [clip, decide_true, ↓reduceDIte]
    rw [show ∀ x, smtp_checked_load_typed b x = oct b x from fun _ => rfl] 
    refine (key cap (by omega) (-6) (by decide) (by omega)).trans ?_
    constructor
    · intro ⟨a, z, r⟩; exact ⟨a, by omega, z, r⟩
    · intro ⟨a, _, z, r⟩; exact ⟨a, z, r⟩
  · simp only [clip, decide_false, ↓reduceDIte]
    refine (key (e - p) (by omega) (-2) (by decide) (by omega)).trans ?_
    constructor
    · intro ⟨a, z, r⟩; exact ⟨a, by omega, by omega, r⟩
    · intro ⟨a, z, _, r⟩; exact ⟨a, by omega, r⟩

-- Every CR in [s, z) is followed by an LF in it, every LF follows a CR in it, and nothing else is a control but tab.
def Unbroken (b : List Int) (s z : Int) : Prop := ∀ i, s ≤ i → i < z →
  (oct b i = 10 → s < i ∧ oct b (i - 1) = 13) ∧ (oct b i = 13 → i + 1 < z ∧ oct b (i + 1) = 10) ∧
  (oct b i = 9 ∨ oct b i = 10 ∨ oct b i = 13 ∨ 32 ≤ oct b i)

private theorem unbroken_join {b : List Int} {s m z : Int} (x : Unbroken b s m) (y : Unbroken b m z) (h : s ≤ m) (k : m ≤ z) :
    Unbroken b s z := by
  intro i lo hi
  by_cases c : i < m
  · obtain ⟨u, v, w⟩ := x i lo c
    exact ⟨u, fun e => ⟨by have := v e; omega, (v e).2⟩, w⟩
  · obtain ⟨u, v, w⟩ := y i (by omega) hi
    exact ⟨fun e => ⟨by have := u e; omega, (u e).2⟩, v, w⟩

private theorem line_unbroken {b : List Int} {p q cls : Int} (c : 127 ≤ cls) (lo : p ≤ q)
    (txt : ∀ i, p ≤ i → i < q → Text cls (oct b i)) (cr : oct b q = 13) (lf : oct b (q + 1) = 10) :
    Unbroken b p (q + 2) := by
  intro i a z
  by_cases x : i < q
  · have := txt i a x
    unfold Text at this
    exact ⟨by omega, by omega, by omega⟩
  · by_cases y : i = q
    · subst y; rw [cr]; exact ⟨by omega, fun _ => ⟨by omega, lf⟩, by omega⟩
    · have e : i = q + 1 := by omega
      subst e; rw [lf]
      exact ⟨fun _ => ⟨by omega, by rw [Int.add_sub_cancel]; exact cr⟩, by omega, by omega⟩

private theorem cap_split (lim n : Int) : ∃ c, (if _h : lim < n then lim else n) = c ∧ c ≤ lim ∧ c ≤ n ∧ (c = lim ∨ c = n) := by
  refine ⟨_, rfl, ?_, ?_, ?_⟩ <;> split <;> omega

private theorem refuse {C : Prop} [Decidable C] {x v q : Int} (neg : v < 0) (hq : 0 ≤ q) (h : (if _h : C then v else x) = q) :
    ¬ C ∧ x = q := by
  split at h
  · omega
  · exact ⟨by assumption, h⟩

private theorem granted {C : Prop} [Decidable C] {x v q : Int} (neg : v < 0) (hq : 0 ≤ q) (h : (if _h : C then x else v) = q) :
    C ∧ x = q := by
  split at h
  · exact ⟨by assumption, h⟩
  · omega

-- An accepted command or reply line, exactly: limits, terminator, and ASCII unless SMTPUTF8 allows checked UTF-8.
theorem row_exact (b : List Int) (p e f lim q : Int) (hq : 0 ≤ q) : smtp_checked_row_typed b p e f lim = q ↔
    p ≤ q ∧ q + 2 ≤ e ∧ q + 2 ≤ p + 512 ∧ q + 2 ≤ p + lim ∧ oct b q = 13 ∧ oct b (q + 1) = 10 ∧
    (∀ i, p ≤ i → i < q → oct b i = 9 ∨ (32 ≤ oct b i ∧ oct b i ≤ 126) ∨ (smtp_checked_on_p_typed f 2 = true ∧ 128 ≤ oct b i)) ∧
    (smtp_checked_on_p_typed f 2 = true → smtp_checked_utf8_p_typed b p q 512 = true) := by
  have byte (i : Int) : oct b i ≤ 255 := by
    unfold oct smtp_checked_load_typed
    split
    · simp only [aU8VecRefTyped, aU8Wrap]; split <;> omega
    · decide
  obtain ⟨cap, hc, c1, c2, c3⟩ := cap_split lim 512
  simp only [smtp_checked_row_typed, hc]
  by_cases on : smtp_checked_on_p_typed f 2 = true
  · simp only [on, dite_eq_left]
    constructor
    · intro h
      obtain ⟨u, h⟩ := granted (by decide) hq h
      rw [h, dite_eq_right (by omega), dite_eq_right (by decide)] at u
      obtain ⟨a, d, l, txt, cr, lf⟩ := (line_exact _ _ _ _ _ _ (by decide) hq).mp h
      refine ⟨a, d, by omega, by omega, cr, lf, fun i x y => ?_, fun _ => u⟩
      rcases txt i x y with t | t | t
      · exact .inl t
      · exact .inr (.inl t)
      · exact .inr (.inr ⟨trivial, t⟩)
    · intro ⟨a, d, l1, l2, cr, lf, txt, u⟩
      have h := (line_exact b p e cap 128 q (by decide) hq).mpr ⟨a, d, by omega, fun i x y => (txt i x y).imp id (Or.imp id And.right), cr, lf⟩
      simp only [h]
      rw [dite_eq_left]
      rw [dite_eq_right (by omega), dite_eq_right (by decide)]
      exact u trivial
  · simp only [dite_eq_right on]
    constructor
    · intro h
      obtain ⟨_, h⟩ := granted (by decide) hq h
      obtain ⟨a, d, l, txt, cr, lf⟩ := (line_exact _ _ _ _ _ _ (by decide) hq).mp h
      refine ⟨a, d, by omega, by omega, cr, lf, fun i x y => ?_, fun x => absurd x on⟩
      have := txt i x y
      have := byte i
      unfold Text at *; omega
    · intro ⟨a, d, l1, l2, cr, lf, txt, _⟩
      have h := (line_exact b p e cap 256 q (by decide) hq).mpr
        ⟨a, d, by omega, fun i x y => (txt i x y).imp id fun t => .inl (t.resolve_right fun z => on z.1), cr, lf⟩
      simp only [h]
      rw [dite_eq_left]
      rw [dite_eq_right (by omega), dite_eq_left (by rw [Bool.eq_false_iff.mpr on]; rfl)]

private theorem row_unbroken {b : List Int} {p e f lim q : Int} (h : smtp_checked_row_typed b p e f lim = q) (hq : 0 ≤ q) :
    p ≤ q ∧ q + 2 ≤ e ∧ Unbroken b p (q + 2) ∧ ∀ i, p ≤ i → i < q → Text 128 (oct b i) := by
  obtain ⟨a, d, _, _, cr, lf, txt, _⟩ := (row_exact b p e f lim q hq).mp h
  have t : ∀ i, p ≤ i → i < q → Text 128 (oct b i) := fun i x y => by have := txt i x y; unfold Text; omega
  exact ⟨a, d, line_unbroken (by decide) a t cr lf, t⟩

-- An accepted body line, exactly. Its content starts behind a leading dot, which must be doubled or stand alone.
theorem body_line_exact (b : List Int) (p e lim q : Int) (hq : 0 ≤ q) :
    let s := smtp_checked_content_typed b p
    smtp_checked_body_line_typed b p e lim = q ↔
      (s = p ∧ oct b p ≠ 46 ∨ s = p + 1 ∧ oct b p = 46 ∧ (q = s ∨ oct b s = 46)) ∧ s ≤ q ∧ q + 2 ≤ e ∧ q + 2 ≤ s + 1000 ∧ q + 2 ≤ s + lim ∧
      (∀ i, s ≤ i → i < q → Text 127 (oct b i)) ∧ oct b q = 13 ∧ oct b (q + 1) = 10 := by
  obtain ⟨cap, hc, c1, c2, c3⟩ := cap_split lim 1000
  have start : smtp_checked_content_typed b p = p ∧ oct b p ≠ 46 ∨ smtp_checked_content_typed b p = p + 1 ∧ oct b p = 46 := by
    unfold smtp_checked_content_typed oct
    by_cases x : smtp_checked_load_typed b p = 46
    · exact .inr ⟨dite_eq_left x, x⟩
    · exact .inl ⟨dite_eq_right x, x⟩
  simp only [smtp_checked_body_line_typed, hc]
  generalize smtp_checked_content_typed b p = s at start ⊢
  have guard (q : Int) : (if _h : s > p then (if _h : q > s then !decide (smtp_checked_load_typed b s = 46) else false) else false) = true ↔
      s > p ∧ q > s ∧ oct b s ≠ 46 := by
    unfold oct
    by_cases x : s > p
    · by_cases y : q > s
      · rw [dite_eq_left x, dite_eq_left y]; simp only [Bool.not_eq_true', decide_eq_false_iff_not, x, y, true_and, ne_eq]
      · rw [dite_eq_left x, dite_eq_right y]; simp only [y, false_and, and_false, Bool.false_eq_true]
    · rw [dite_eq_right x]; simp only [x, false_and, Bool.false_eq_true]
  constructor
  · intro h
    obtain ⟨dot, h⟩ := refuse (by decide) hq h
    rw [h, guard] at dot
    obtain ⟨a, d, l, txt, cr, lf⟩ := (line_exact _ _ _ _ _ _ (by decide) hq).mp h
    exact ⟨by omega, a, d, by omega, by omega, txt, cr, lf⟩
  · intro ⟨shape, a, d, l1, l2, txt, cr, lf⟩
    have h := (line_exact b s e cap 127 q (by decide) hq).mpr ⟨a, d, by omega, txt, cr, lf⟩
    simp only [h]
    rw [dite_eq_right (by rw [guard]; omega)]

-- Octets of [p, p + n) that belong to the message, where `p` starts a line: all but a dot that opens a line.
def octets (b : List Int) (p : Int) : Nat → Int
  | 0 => 0
  | n + 1 => octets b p n + if oct b (p + n) = 46 ∧ (n = 0 ∨ oct b (p + n - 1) = 10) then 0 else 1

-- Line feeds in [p, p + n).
def feeds (b : List Int) (p : Int) : Nat → Int
  | 0 => 0
  | n + 1 => feeds b p n + if oct b (p + n) = 10 then 1 else 0

private theorem counts_join (b : List Int) (p : Int) (n k : Nat) (hn : 0 < n) (lf : oct b (p + n - 1) = 10) :
    octets b p (n + k) = octets b p n + octets b (p + n) k ∧ feeds b p (n + k) = feeds b p n + feeds b (p + n) k := by
  induction k with
  | zero => simp [octets, feeds]
  | succ k ih =>
    rw [← Nat.add_assoc]
    simp only [octets, feeds, ih.1, ih.2, Int.natCast_add, ← Int.add_assoc]
    refine ⟨?_, trivial⟩
    by_cases z : k = 0
    · subst z; simp [lf, show n ≠ 0 by omega]
    · simp only [show ¬ n + k = 0 by omega, z, false_or]

private theorem line_counts (b : List Int) (p s q : Int) (h : s = p ∧ oct b p ≠ 46 ∨ s = p + 1 ∧ oct b p = 46) (sq : s ≤ q)
    (txt : ∀ i, s ≤ i → i < q → oct b i ≠ 10) (cr : oct b q = 13) (lf : oct b (q + 1) = 10) :
    octets b p (q + 2 - p).toNat = q + 2 - s ∧ feeds b p (q + 2 - p).toNat = 1 := by
  have go (n : Nat) (hn : p + n + 1 ≤ q) : octets b p (n + 1) = p + n + 1 - s ∧ feeds b p (n + 1) = 0 := by
    induction n with
    | zero =>
      simp only [octets, feeds, Int.natCast_zero, Int.add_zero, true_or, and_true]
      rcases h with ⟨x, y⟩ | ⟨x, y⟩
      · have := txt p (by omega) (by omega)
        simp only [y, this, ↓reduceIte]; omega
      · simp only [y, ↓reduceIte]; exact ⟨by omega, by decide⟩
    | succ n ih =>
      obtain ⟨x, y⟩ := ih (by omega)
      rw [octets, feeds, x, y]
      have u : oct b (p + (n + 1 : Nat)) ≠ 10 := txt _ (by omega) (by omega)
      have v : oct b (p + (n + 1 : Nat) - 1) ≠ 10 := by
        rcases h with ⟨h1, h2⟩ | ⟨h1, h2⟩
        · exact txt _ (by omega) (by omega)
        · by_cases w : n = 0
          · subst w; simp only [Nat.zero_add, Int.natCast_one, Int.add_sub_cancel, h2]; decide
          · exact txt _ (by omega) (by omega)
      simp only [u, v, show ¬ n + 1 = 0 by omega, or_false, and_false, ↓reduceIte]
      omega
  obtain ⟨m, hm⟩ : ∃ m : Nat, q = p + m := ⟨(q - p).toNat, by omega⟩
  subst hm
  have base : octets b p m = p + m - s ∧ feeds b p m = 0 := by
    cases m with
    | zero => exact ⟨by rw [octets]; omega, rfl⟩
    | succ m => have := go m (by omega); omega
  rw [show (p + (m : Int) + 2 - p).toNat = m + 1 + 1 by omega]
  have back : p + ((m + 1 : Nat) : Int) - 1 = p + m := by omega
  have next : p + ((m + 1 : Nat) : Int) = p + m + 1 := by omega
  simp only [octets, feeds, base, back]
  simp only [next, cr, lf]
  simp
  omega

private theorem fields (a b c d e f g h : Int) :
    smtp_checked_field_typed [a,b,c,d,e,f,g,h] 0 = a ∧ smtp_checked_field_typed [a,b,c,d,e,f,g,h] 1 = b ∧
    smtp_checked_field_typed [a,b,c,d,e,f,g,h] 2 = c ∧ smtp_checked_field_typed [a,b,c,d,e,f,g,h] 3 = d ∧
    smtp_checked_field_typed [a,b,c,d,e,f,g,h] 4 = e ∧ smtp_checked_field_typed [a,b,c,d,e,f,g,h] 5 = f ∧
    smtp_checked_field_typed [a,b,c,d,e,f,g,h] 6 = g ∧ smtp_checked_field_typed [a,b,c,d,e,f,g,h] 7 = h :=
  ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

private theorem stores (a b c d e f g h v : Int) :
    smtp_checked_store_typed [a,b,c,d,e,f,g,h] 0 v = [v,b,c,d,e,f,g,h] ∧
    smtp_checked_store_typed [a,b,c,d,e,f,g,h] 1 v = [a,v,c,d,e,f,g,h] ∧
    smtp_checked_store_typed [a,b,c,d,e,f,g,h] 2 v = [a,b,v,d,e,f,g,h] ∧
    smtp_checked_store_typed [a,b,c,d,e,f,g,h] 3 v = [a,b,c,v,e,f,g,h] ∧
    smtp_checked_store_typed [a,b,c,d,e,f,g,h] 4 v = [a,b,c,d,v,f,g,h] ∧
    smtp_checked_store_typed [a,b,c,d,e,f,g,h] 5 v = [a,b,c,d,e,v,g,h] ∧
    smtp_checked_store_typed [a,b,c,d,e,f,g,h] 6 v = [a,b,c,d,e,f,v,h] ∧
    smtp_checked_store_typed [a,b,c,d,e,f,g,h] 7 v = [a,b,c,d,e,f,g,v] :=
  ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩

-- Structure of an accepted body [p, z) whose first line starts at `p`, and the exact counter updates.
def BodyAt (b : List Int) (p e z : Int) (n : Nat) : Prop :=
  z = p + n + 3 ∧ z ≤ e ∧ Unbroken b p z ∧ oct b (p + n) = 46 ∧ oct b (p + n + 1) = 13 ∧ oct b (p + n + 2) = 10 ∧
  (n = 0 ∨ oct b (p + n - 1) = 10) ∧
  ∀ i, p ≤ i → i < p + n → oct b i = 46 → (i = p ∨ oct b (i - 1) = 10) → oct b (i + 1) = 46

-- One accepted body line: either the final dot, or a line whose octets, less a doubled dot, are added to the counters.
theorem body_step_sound (b : List Int) (p e lim limit r k u f l d n s : Int) :
    let a := smtp_checked_body_step_typed b p e lim limit [r,k,u,f,l,d,n,s]
    let w := (smtp_checked_field_typed a 0 - p).toNat
    0 ≤ smtp_checked_field_typed a 0 →
    (a = [p + 3,k,u,5,l,d,n,s] ∧ BodyAt b p e (p + 3) 0) ∨
    0 < w ∧ a = [p + w,k,u,0,l,d + octets b p w,n + feeds b p w,s] ∧ p + w ≤ e ∧ Unbroken b p (p + w) ∧
      oct b (p + w - 1) = 10 ∧ d + octets b p w ≤ limit ∧ (∀ i, p ≤ i → i < p + w - 1 → oct b i ≠ 10) ∧
      (oct b p = 46 → oct b (p + 1) = 46) := by
  dsimp only
  generalize hq : smtp_checked_body_line_typed b p e lim = q
  simp only [smtp_checked_body_step_typed, hq, fields, stores]
  by_cases neg : q < 0
  · rw [dite_eq_left neg, (fields ..).1]; omega
  rw [dite_eq_right neg]
  have bl := (body_line_exact b p e lim q (by omega)).mp hq
  generalize smtp_checked_content_typed b p = t at bl ⊢
  obtain ⟨shape, sq, qe, _, _, txt, cr, lf⟩ := bl
  by_cases fin : t > p ∧ q = t
  · obtain ⟨dot, rfl⟩ : t = p + 1 ∧ q = t := by omega
    subst dot
    rw [dite_eq_left (by simp; omega)]
    intro _
    have h46 : oct b p = 46 := by omega
    rw [Int.add_assoc p 1 2]
    refine .inl ⟨rfl, by simp, by omega, ?_, by simpa using h46, by simpa using cr, by rw [← lf]; congr 1; simp; omega, .inl rfl, by simp; omega⟩
    intro i a z
    have cases : i = p ∨ i = p + 1 ∨ i = p + 1 + 1 := by omega
    rcases cases with rfl | rfl | rfl
    · rw [h46]; omega
    · rw [cr]; exact ⟨by omega, fun _ => ⟨by omega, lf⟩, by omega⟩
    · rw [lf]; exact ⟨fun _ => ⟨by omega, by rw [Int.add_sub_cancel]; exact cr⟩, by omega, by omega⟩
  · rw [dite_eq_right (by simpa using fin)]
    by_cases big : d + (q + 2 - t) > limit
    · rw [dite_eq_left big, (fields ..).1]; omega
    rw [dite_eq_right big]
    intro _
    have nolf : ∀ i, t ≤ i → i < q → oct b i ≠ 10 := fun i x y => by have := txt i x y; unfold Text at this; omega
    obtain ⟨c1, c2⟩ := line_counts b p t q (by omega) sq nolf cr lf
    have hw : p + ((q + 2 - p).toNat : Int) = q + 2 := by omega
    simp only [fields]
    refine .inr ⟨by omega, by rw [c1, c2, hw], by omega, ?_, by rw [hw, ← lf]; congr 1; omega, by rw [c1]; omega, ?_, fun x => ?_⟩
    · rw [hw]
      have body := line_unbroken (p := t) (by decide) sq txt cr lf
      rcases shape with ⟨rfl, _⟩ | ⟨rfl, h46, _⟩
      · exact body
      · refine unbroken_join ?_ body (by omega) (by omega)
        intro i x y
        have : i = p := by omega
        subst this; rw [h46]; omega
    · intro i x y
      by_cases z : i < t
      · have : i = p := by omega
        subst this; omega
      · by_cases c : i = q
        · subst c; rw [cr]; decide
        · exact nolf i (by omega) (by omega)
    · rcases shape with ⟨_, y⟩ | ⟨rfl, _, y⟩
      · exact absurd x y
      · exact y.resolve_left fun z => fin ⟨by omega, z⟩

-- An accepted body ends right behind its only undoubled dot line. Every other line breaks at CR LF, and the counters
-- grow by exactly the message octets and lines.
theorem body_sound (b : List Int) (p e lim limit r k u f l d n s : Int) (left : Nat) (h : (left : Int) ≥ 0) :
    let a := smtp_checked_body_typed b p e lim limit [r,k,u,f,l,d,n,s] left h
    let z := smtp_checked_field_typed a 0
    let w := (z - 3 - p).toNat
    0 ≤ z → a = [z,k,u,5,l,d + octets b p w,n + feeds b p w,s] ∧ BodyAt b p e z w ∧ (w = 0 ∨ d + octets b p w ≤ limit) := by
  have run (left : Nat) (h : (left : Int) ≥ 0) (p r f d n : Int) :
      0 ≤ smtp_checked_field_typed (smtp_checked_body_typed b p e lim limit [r,k,u,f,l,d,n,s] left h) 0 →
      ∃ z w, smtp_checked_body_typed b p e lim limit [r,k,u,f,l,d,n,s] left h = [z,k,u,5,l,d + octets b p w,n + feeds b p w,s] ∧
        BodyAt b p e z w ∧ (w = 0 ∨ d + octets b p w ≤ limit) := by
    induction left generalizing p r f d n with
    | zero => rw [smtp_checked_body_typed, dite_eq_left (by decide)]; simp only [stores, fields]; omega
    | succ left ih =>
      rw [smtp_checked_body_typed, dite_eq_right (by omega)]
      dsimp only
      have st := body_step_sound b p e lim limit r k u f l d n s
      dsimp only at st
      generalize smtp_checked_body_step_typed b p e lim limit [r,k,u,f,l,d,n,s] = a at st ⊢
      by_cases neg : smtp_checked_field_typed a 0 < 0
      · rw [dite_eq_left neg]; omega
      rw [dite_eq_right neg]
      rcases st (by omega) with ⟨rfl, at0⟩ | ⟨pos, eq, we, un, lf, cap, nolf, dd⟩
      · intro _
        exact ⟨p + 3, 0, by simp [fields, octets, feeds], at0, .inl rfl⟩
      · generalize (smtp_checked_field_typed a 0 - p).toNat = w at pos eq we un lf cap nolf dd
        subst eq
        simp only [fields, show ((left + 1 : Nat) : Int) - 1 = left by omega]
        rw [dite_eq_right (by decide)]
        intro ok
        obtain ⟨z, v, eq, ⟨hz, ze, un2, d0, d1, d2, st0, dots⟩, cap2⟩ := ih (by omega) (p + w) _ _ _ _ ok
        obtain ⟨o, g⟩ := counts_join b p w v pos lf
        refine ⟨z, w + v, by rw [eq, o, g, Int.add_assoc, Int.add_assoc], ⟨by omega, ze, unbroken_join un un2 (by omega) (by omega), ?_, ?_, ?_, ?_, ?_⟩, ?_⟩
        · rw [← d0]; congr 1; omega
        · rw [← d1]; congr 1; omega
        · rw [← d2]; congr 1; omega
        · right
          rcases st0 with rfl | x
          · rw [← lf]; congr 1
          · rw [← x]; congr 1; omega
        · intro i a c hd hs
          by_cases x : i < p + w
          · by_cases y : i = p
            · subst y; exact dd hd
            · rcases hs with hs | hs
              · exact absurd hs y
              · exact absurd hs (nolf _ (by omega) (by omega))
          · refine dots i (by omega) (by omega) hd ?_
            by_cases y : i = p + w
            · exact .inl y
            · exact hs.imp (fun q => by omega) id
        · right
          rw [o]
          rcases cap2 with rfl | x
          · simp only [octets]; omega
          · omega
  dsimp only
  intro hz
  obtain ⟨z, w, eq, at1, cap⟩ := run left h p r f d n hz
  simp only [eq, fields, show (z - 3 - p).toNat = w by have := at1.1; omega]
  exact ⟨trivial, at1, cap⟩

-- Lines of an accepted reply [p, z): all carry code `c`, and exactly the lines before the last have a hyphen.
def ReplyAt (b : List Int) (p z c : Int) : Prop := ∀ i, p ≤ i → i < z → (i = p ∨ oct b (i - 1) = 10) →
  smtp_checked_code_typed b i = c ∧ (oct b (i + 3) = 45 ↔ ∃ j, i < j ∧ j < z ∧ oct b (j - 1) = 10)

-- Reply codes, exactly: three digits 200..599 whose middle digit is at most 5.
theorem code_exact (b : List Int) (p c : Int) (hc : 0 ≤ c) : smtp_checked_code_typed b p = c ↔
    c = 100 * (oct b p - 48) + 10 * (oct b (p + 1) - 48) + (oct b (p + 2) - 48) ∧ 50 ≤ oct b p ∧ oct b p ≤ 53 ∧
    48 ≤ oct b (p + 1) ∧ oct b (p + 1) ≤ 53 ∧ 48 ≤ oct b (p + 2) ∧ oct b (p + 2) ≤ 57 := by
  unfold smtp_checked_code_typed oct
  generalize smtp_checked_load_typed b p = x
  generalize smtp_checked_load_typed b (p + 1) = y
  generalize smtp_checked_load_typed b (p + 2) = z
  have cond : (if _h : smtp_checked_between_typed x 50 53 = true then
      (if _h : smtp_checked_between_typed y 48 53 = true then smtp_checked_between_typed z 48 57 else false) else false) = true ↔
      (50 ≤ x ∧ x ≤ 53) ∧ (48 ≤ y ∧ y ≤ 53) ∧ 48 ≤ z ∧ z ≤ 57 := by
    have bt (c lo hi : Int) : smtp_checked_between_typed c lo hi = true ↔ lo ≤ c ∧ c ≤ hi := by
      simp only [smtp_checked_between_typed, Bool.and_eq_true, decide_eq_true_eq, ge_iff_le]
    rw [← bt x, ← bt y, ← bt z]
    generalize smtp_checked_between_typed x 50 53 = u
    generalize smtp_checked_between_typed y 48 53 = v
    cases u <;> cases v <;> simp
  dsimp only
  constructor
  · intro h
    obtain ⟨u, h⟩ := granted (by decide) hc h
    have := cond.mp u
    omega
  · intro h
    rw [dite_eq_left (cond.mpr ⟨by omega, by omega, by omega⟩)]
    omega

-- One accepted reply line: its code repeats `want` unless that is zero, and slot 4 tells whether a hyphen asks for more.
theorem reply_step_sound (b : List Int) (p e f lim want r k u g l d n s : Int) (hw : 0 ≤ want) :
    let a := smtp_checked_reply_step_typed b p e f lim want [r,k,u,g,l,d,n,s]
    let q := smtp_checked_field_typed a 0 - 2
    let c := smtp_checked_field_typed a 3
    let st := smtp_checked_field_typed a 4
    let v := smtp_checked_field_typed a 7
    0 ≤ smtp_checked_field_typed a 0 → a = [q + 2,k,u,c,st,d + (if q = p + 3 then 0 else q - p - 4),n + 1,v] ∧
      p + 3 ≤ q ∧ q + 2 ≤ e ∧ Unbroken b p (q + 2) ∧ oct b (q + 1) = 10 ∧
      (∀ i, p ≤ i → i < q + 1 → oct b i ≠ 10) ∧ smtp_checked_code_typed b p = c ∧ 200 ≤ c ∧ c ≤ 599 ∧ (want ≠ 0 → c = want) ∧
      (st = 1 ∧ oct b (p + 3) = 45 ∨ st = 0 ∧ oct b (p + 3) ≠ 45) ∧
      v = aFxOrInt (if want = 0 then 0 else s) (smtp_checked_high_typed b p q) := by
  dsimp only
  generalize hq : smtp_checked_row_typed b p e f lim = q
  generalize hc : smtp_checked_code_typed b p = c
  simp only [smtp_checked_reply_step_typed, hq, hc, fields, stores, smtp_checked_settle_typed]
  by_cases h1 : q < 0
  · rw [dite_eq_left h1, (fields ..).1]; omega
  rw [dite_eq_right h1]
  by_cases h2 : c < 0
  · rw [dite_eq_left h2, (fields ..).1]; omega
  rw [dite_eq_right h2]
  by_cases h3 : want > 0 ∧ c ≠ want
  · rw [dite_eq_left (by simpa using h3), (fields ..).1]; omega
  rw [dite_eq_right (by simpa using h3)]
  obtain ⟨pq, qe, un, txt⟩ := row_unbroken hq (by omega)
  obtain ⟨_, _, _, _, cr, lf, _, _⟩ := (row_exact b p e f lim q (by omega)).mp hq
  have cd := (code_exact b p c (by omega)).mp hc
  have q3 : p + 3 ≤ q := by
    by_cases a0 : q = p
    · subst a0; omega
    by_cases a1 : q = p + 1
    · subst a1; omega
    by_cases a2 : q = p + 2
    · subst a2; omega
    omega
  have nolf : ∀ i, p ≤ i → i < q + 1 → oct b i ≠ 10 := fun i x y => by
    by_cases z : i = q
    · subst z; omega
    · have := txt i x (by omega); unfold Text at this; omega
  by_cases h4 : q = p + 3
  · subst h4
    simp only [↓reduceDIte, decide_true, Bool.true_or, Bool.not_true, Bool.false_eq_true, fields, Int.add_sub_cancel, ite_true]
    intro _
    exact ⟨trivial, q3, qe, un, lf, nolf, trivial, by omega, by omega, by omega, .inr ⟨rfl, by omega⟩, by simp only [dite_eq_ite]⟩
  · simp only [h4, ↓reduceDIte, show smtp_checked_load_typed b (p + 3) = oct b (p + 3) from rfl]
    by_cases h5 : oct b (p + 3) = 32
    · simp only [h5, decide_true, Bool.true_or, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, fields, Int.add_sub_cancel, ite_false]
      intro _
      exact ⟨by rw [ite_eq_right h4, show q - (p + 3) - 1 = q - p - 4 by omega], q3, qe, un, lf, nolf, trivial, by omega, by omega, by omega,
        .inr ⟨rfl, by omega⟩, by simp only [dite_eq_ite]⟩
    by_cases h6 : oct b (p + 3) = 45
    · simp only [h6, decide_true, Bool.or_true, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, fields, Int.add_sub_cancel, ite_false]
      intro _
      exact ⟨by rw [ite_eq_right h4, show q - (p + 3) - 1 = q - p - 4 by omega], q3, qe, un, lf, nolf, trivial, by omega, by omega, by omega,
        .inl ⟨trivial, trivial⟩, by simp only [dite_eq_ite]⟩
    · rw [dite_eq_left (by simp only [h5, h6]; decide), (fields ..).1]; omega

-- An accepted reply repeats one code on all of its lines, and stops at the first line without a hyphen.
theorem reply_sound (b : List Int) (p e f lim want r k u g l d n s : Int) (left : Nat) (h : (left : Int) ≥ 0) (hw : 0 ≤ want) :
    let a := smtp_checked_reply_typed b p e f lim want [r,k,u,g,l,d,n,s] left h
    let z := smtp_checked_field_typed a 0
    let c := smtp_checked_field_typed a 3
    let v := smtp_checked_field_typed a 7
    0 ≤ z → a = [z,k,u,c,0,smtp_checked_field_typed a 5,n + feeds b p (z - p).toNat,v] ∧ p + 5 ≤ z ∧ z ≤ e ∧ Unbroken b p z ∧
      ReplyAt b p z c ∧ 200 ≤ c ∧ c ≤ 599 ∧ (want ≠ 0 → c = want) ∧ feeds b p (z - p).toNat ≤ left ∧
      ((want = 0 ∨ s = 0 ∨ s = 2) → v = 0 ∨ v = 2) := by
  have run (left : Nat) (h : (left : Int) ≥ 0) (p want r g l d n s : Int) (hw : 0 ≤ want) :
      0 ≤ smtp_checked_field_typed (smtp_checked_reply_typed b p e f lim want [r,k,u,g,l,d,n,s] left h) 0 →
      ∃ z c x v, smtp_checked_reply_typed b p e f lim want [r,k,u,g,l,d,n,s] left h = [z,k,u,c,0,x,n + feeds b p (z - p).toNat,v] ∧
        p + 5 ≤ z ∧ z ≤ e ∧ Unbroken b p z ∧ ReplyAt b p z c ∧ 200 ≤ c ∧ c ≤ 599 ∧ (want ≠ 0 → c = want) ∧
        feeds b p (z - p).toNat ≤ left ∧ ((want = 0 ∨ s = 0 ∨ s = 2) → v = 0 ∨ v = 2) := by
    induction left generalizing p r g l d n s want with
    | zero => rw [smtp_checked_reply_typed, dite_eq_left (by decide)]; simp only [stores, fields]; omega
    | succ left ih =>
      rw [smtp_checked_reply_typed, dite_eq_right (by omega)]
      dsimp only
      have st := reply_step_sound b p e f lim want r k u g l d n s hw
      dsimp only at st
      generalize smtp_checked_reply_step_typed b p e f lim want [r,k,u,g,l,d,n,s] = a at st ⊢
      by_cases neg : smtp_checked_field_typed a 0 < 0
      · rw [dite_eq_left neg]; omega
      rw [dite_eq_right neg]
      replace st := st (by omega)
      generalize smtp_checked_field_typed a 0 - 2 = q at st
      generalize smtp_checked_field_typed a 3 = c at st
      generalize smtp_checked_field_typed a 4 = t at st
      generalize smtp_checked_field_typed a 7 = v at st
      obtain ⟨rfl, pq, qe, un, lf, nolf, cd, c1, c2, cw, shape, hv⟩ := st
      have bits : (want = 0 ∨ s = 0 ∨ s = 2) → v = 0 ∨ v = 2 := by
        intro hs
        rw [hv]
        unfold smtp_checked_high_typed
        by_cases w0 : want = 0
        · rw [ite_eq_left w0]; split <;> decide
        · rw [ite_eq_right w0]; rcases hs.resolve_left w0 with rfl | rfl <;> split <;> decide
      have one : feeds b p (q + 2 - p).toNat = 1 := by
        have go (m : Nat) (hm : p + m ≤ q + 1) : feeds b p m = 0 := by
          induction m with
          | zero => rfl
          | succ m im => rw [feeds, im (by omega), ite_eq_right (nolf _ (by omega) (by omega))]; rfl
        rw [show (q + 2 - p).toNat = (q + 1 - p).toNat + 1 by omega, feeds, go _ (by omega),
          show p + ((q + 1 - p).toNat : Int) = q + 1 by omega, lf]
        rfl
      simp only [fields, show ((left + 1 : Nat) : Int) - 1 = left by omega]
      rcases shape with ⟨rfl, hy⟩ | ⟨rfl, hy⟩
      · rw [dite_eq_right (by decide)]
        intro ok
        obtain ⟨z, c', x', v', eq, z1, z2, un2, at2, d1, d2, dw, fl, vb⟩ := ih (by omega) (q + 2) c _ _ _ _ _ _ (by omega) ok
        have cc := dw (by omega)
        subst cc
        have j := (counts_join b p (q + 2 - p).toNat (z - (q + 2)).toNat (by omega) (by rw [← lf]; congr 1; omega)).2
        rw [show (q + 2 - p).toNat + (z - (q + 2)).toNat = (z - p).toNat by omega, one, show p + ((q + 2 - p).toNat : Int) = q + 2 by omega] at j
        refine ⟨z, c', x', v', by rw [eq, j, Int.add_assoc], by omega, z2, unbroken_join un un2 (by omega) (by omega), ?_, d1, d2, cw, by omega,
          fun hs => vb (.inr (bits hs))⟩
        intro i lo hi hs
        by_cases y : i < q + 2
        · have : i = p := by
            rcases hs with hs | hs
            · exact hs
            · by_cases w : i = p
              · exact w
              · exact absurd hs (nolf _ (by omega) (by omega))
          subst this
          exact ⟨cd, fun _ => ⟨q + 2, by omega, by omega, by rw [← lf]; congr 1; omega⟩, fun _ => hy⟩
        · refine at2 i (by omega) hi ?_
          by_cases w : i = q + 2
          · exact .inl w
          · exact hs.imp (fun t => by omega) id
      · rw [dite_eq_left rfl]
        intro _
        refine ⟨q + 2, c, _, v, by rw [one], by omega, qe, un, ?_, c1, c2, cw, by omega, bits⟩
        intro i lo hi hs
        have : i = p := by
          rcases hs with hs | hs
          · exact hs
          · by_cases w : i = p
            · exact w
            · exact absurd hs (nolf _ (by omega) (by omega))
        subst this
        refine ⟨cd, fun t => absurd t hy, fun ⟨j, j1, j2, j3⟩ => absurd j3 (nolf _ (by omega) (by omega))⟩
  dsimp only
  intro hz
  obtain ⟨z, c, x, v, eq, rest⟩ := run left h p want r g l d n s hw hz
  simp only [eq, fields]
  exact ⟨trivial, rest⟩

private theorem settles (a b c d e f g h k t v : Int) :
    smtp_checked_settle_typed [a,b,c,d,e,f,g,h] k t v = [a,b,c,k,t,f,g,v] := rfl

private theorem store_first (m : List Int) (i v : Int) (h : 0 < i) :
    smtp_checked_field_typed (smtp_checked_store_typed m i v) 0 = smtp_checked_field_typed m 0 := by
  unfold smtp_checked_store_typed
  split
  · simp only [smtp_checked_field_typed, aI64VecLenTyped, aI64VecRefTyped, aI64VecSetTyped, List.length_set,
      show ¬ i < 0 by omega, show i.toNat ≠ 0 by omega, ite_false, List.getElem?_set, Int.toNat_zero, Int.lt_irrefl]
    rfl
  · rfl

private theorem verb_range (w : Int) (k : Nat) (h : (k : Int) ≥ 0) :
    0 ≤ smtp_checked_verb_typed w k h ∧ smtp_checked_verb_typed w k h ≤ k := by
  induction k with
  | zero => rw [smtp_checked_verb_typed, dite_eq_left (by decide)]; decide
  | succ k ih =>
    rw [smtp_checked_verb_typed, dite_eq_right (by omega)]
    split
    · omega
    · have := ih (by omega)
      simp only [show ((k + 1 : Nat) : Int) - 1 = k by omega]; omega

private theorem bits_or (x : Int) (k : Int) (hx : x = 0 ∨ x = 2) (r : Int) :
    ∃ w, (w = 0 ∨ w = 2) ∧ aFxOrInt (aFxOrInt (smtp_checked_gate_typed k) x) (if _h : r ≥ 4 then 2 else 0) =
      aFxOrInt (smtp_checked_gate_typed k) w := by
  have g : smtp_checked_gate_typed k = 0 ∨ smtp_checked_gate_typed k = 4 ∨ smtp_checked_gate_typed k = 8 ∨ smtp_checked_gate_typed k = 32 := by
    unfold smtp_checked_gate_typed; repeat' split
    all_goals simp
  by_cases c : r ≥ 4
  · refine ⟨2, .inr rfl, ?_⟩
    rw [dite_eq_left c]; rcases hx with rfl | rfl <;> rcases g with g | g | g | g <;> rw [g] <;> decide
  · refine ⟨x, hx, ?_⟩
    rw [dite_eq_right c]; rcases hx with rfl | rfl <;> rcases g with g | g | g | g <;> rw [g] <;> decide

-- A chunk is accepted exactly if its declared size fits the data budget and the slice; its octets are skipped unread.
theorem bdat_sound (n z e limit state r k u g l d t s : Int) :
    let a := smtp_checked_bdat_typed n z e limit state [r,k,u,g,l,d,t,s]
    0 ≤ smtp_checked_field_typed a 0 →
    a = [z + n / 2,k,u,6,1 + n % 2,d + n / 2,t,4] ∧ 0 ≤ n ∧ state ≠ 2 ∧ n / 2 ≤ limit - d ∧ z + n / 2 ≤ e := by
  dsimp only
  simp only [smtp_checked_bdat_typed, fields, stores, smtp_checked_settle_typed,
    Int.fdiv_eq_ediv_of_nonneg n (show (0 : Int) ≤ 2 by decide), Int.fmod_eq_emod_of_nonneg n (show (0 : Int) ≤ 2 by decide)]
  by_cases h1 : n < 0
  · rw [dite_eq_left h1, (fields ..).1]; omega
  rw [dite_eq_right h1]
  by_cases h2 : state = 2
  · rw [dite_eq_left h2, (fields ..).1]; omega
  rw [dite_eq_right h2]
  by_cases h3 : n / 2 > limit - d
  · rw [dite_eq_left h3, (fields ..).1]; omega
  rw [dite_eq_right h3]
  by_cases h4 : n / 2 > e - z
  · rw [dite_eq_left h4, (fields ..).1]; omega
  rw [dite_eq_right h4]
  exact fun _ => ⟨rfl, by omega, h2, by omega, by omega⟩

-- The verbs behind policy bits: BDAT and STARTTLS need theirs, VRFY needs its bit clear.
theorem policy_gate (k f : Int) : smtp_checked_refused_p_typed k f = true ↔
    (k = 6 ∧ smtp_checked_on_p_typed f 4 = false) ∨ (k = 10 ∧ smtp_checked_on_p_typed f 8 = false) ∨
    (k = 11 ∧ smtp_checked_on_p_typed f 32 = true) := by
  unfold smtp_checked_refused_p_typed smtp_checked_gate_typed
  generalize smtp_checked_on_p_typed f = on
  by_cases h1 : k = 11
  · subst h1; simp
  by_cases h2 : k = 6
  · subst h2; cases h : on 4 <;> simp [h]
  by_cases h3 : k = 10
  · subst h3; cases h : on 8 <;> simp [h]
  simp [h1, h2, h3]

-- One accepted command: it advances, breaks lines only at CR LF (outside BDAT octets), respects its policy bits, stays
-- within the data budget and, for STARTTLS in strict mode, ends the slice. Slot 7 is its policy bit, plus 2 for SMTPUTF8.
theorem command_sound (b : List Int) (p e f lim limit state r k u g l d n s : Int) (fuel : Nat) (h : (fuel : Int) ≥ 0) :
    let a := smtp_checked_command_typed b p e f lim limit state [r,k,u,g,l,d,n,s] fuel h
    let z := smtp_checked_field_typed a 0
    let c := smtp_checked_field_typed a 3
    let v := smtp_checked_field_typed a 7
    0 ≤ z → a = [z,k,u,c,smtp_checked_field_typed a 4,smtp_checked_field_typed a 5,smtp_checked_field_typed a 6,v] ∧
      (v = aFxOrInt (smtp_checked_gate_typed c) 0 ∨ v = aFxOrInt (smtp_checked_gate_typed c) 2) ∧ p < z ∧ z ≤ e ∧ 1 ≤ c ∧ c ≤ 11 ∧
      (c ≠ 6 → Unbroken b p z) ∧ smtp_checked_refused_p_typed c f = false ∧ (c = 10 → smtp_checked_on_p_typed f 16 = true → z = e) ∧
      (d ≤ limit → smtp_checked_field_typed a 5 ≤ limit) := by
  have run : 0 ≤ smtp_checked_field_typed (smtp_checked_command_typed b p e f lim limit state [r,k,u,g,l,d,n,s] fuel h) 0 →
      ∃ z c t x y w, smtp_checked_command_typed b p e f lim limit state [r,k,u,g,l,d,n,s] fuel h =
          [z,k,u,c,t,x,y,aFxOrInt (smtp_checked_gate_typed c) w] ∧
        (w = 0 ∨ w = 2) ∧ p < z ∧ z ≤ e ∧ 1 ≤ c ∧ c ≤ 11 ∧ (c ≠ 6 → Unbroken b p z) ∧ smtp_checked_refused_p_typed c f = false ∧
        (c = 10 → smtp_checked_on_p_typed f 16 = true → z = e) ∧ (d ≤ limit → x ≤ limit) := by
    generalize hq : smtp_checked_row_typed b p e f lim = q
    have vr := verb_range (smtp_checked_word_typed b p 0 11 (by decide)) 11 (by decide)
    rw [smtp_checked_command_typed]
    rw [hq]
    generalize smtp_checked_verb_typed (smtp_checked_word_typed b p 0 11 _) 11 _ = c at vr ⊢
    extract_lets v bits
    generalize p + (if _h : c = 10 then (8 : Int) else 4) = a
    by_cases h1 : q < 0
    · rw [dite_eq_left h1, (stores ..).1, (fields ..).1]; omega
    rw [dite_eq_right h1]
    obtain ⟨pq, qe, un, _⟩ := row_unbroken hq (by omega)
    by_cases h0 : (if _h : c = 0 then true else !(if _h : a = q then true else decide (smtp_checked_load_typed b a = 32))) = true
    · rw [dite_eq_left h0, (stores ..).1, (fields ..).1]; omega
    rw [dite_eq_right h0]
    have h2 : c ≠ 0 := fun x => h0 (dite_eq_left x)
    by_cases h3 : smtp_checked_refused_p_typed c f = true
    · rw [dite_eq_left h3, (stores ..).1, (fields ..).1]; omega
    rw [dite_eq_right h3]
    have ref : smtp_checked_refused_p_typed c f = false := Bool.eq_false_iff.mpr h3
    by_cases h4 : c = 6
    · subst h4
      rw [dite_eq_left rfl]
      intro ok
      obtain ⟨eq, n0, _, cap, ze⟩ := bdat_sound _ _ _ _ _ _ _ _ _ _ _ _ _ ok
      exact ⟨_, 6, _, _, _, 0, by rw [eq]; rfl, .inl rfl, by omega, ze, by omega, by omega, fun x => absurd rfl x, ref, by omega, by omega⟩
    rw [dite_eq_right h4]
    obtain ⟨w, hw, hb⟩ := bits_or (smtp_checked_high_typed b p q) c (by unfold smtp_checked_high_typed; split <;> simp) v
    rw [show bits = _ from hb]
    clear_value v
    by_cases h5 : v < 0
    · rw [dite_eq_left h5, (stores ..).1, (fields ..).1]; omega
    rw [dite_eq_right h5]
    by_cases strict : (if _h : c = 10 then (if _h : smtp_checked_on_p_typed f 16 = true then decide (q + 2 < e) else false) else false) = true
    · rw [dite_eq_left strict, (stores ..).1, (fields ..).1]; omega
    rw [dite_eq_right strict]
    by_cases h6 : c = 5
    · subst h6
      rw [dite_eq_right (by decide)]
      by_cases h7 : (!decide (state = 0)) = true
      · rw [dite_eq_left h7, (stores ..).1, (fields ..).1]; omega
      rw [dite_eq_right h7]
      intro ok
      have br := body_sound b (q + 2) e lim limit r k u g l d n s fuel h
      dsimp only at br
      generalize smtp_checked_body_typed b (q + 2) e lim limit [r,k,u,g,l,d,n,s] fuel h = m at ok br
      have len : 0 ≤ smtp_checked_field_typed m 0 := by
        rw [smtp_checked_settle_typed, store_first _ _ _ (by decide), store_first _ _ _ (by decide), store_first _ _ _ (by decide)] at ok
        exact ok
      replace br := br len
      generalize smtp_checked_field_typed m 0 = z at br
      generalize (z - 3 - (q + 2)).toNat = y at br
      obtain ⟨rfl, at1, cap⟩ := br
      exact ⟨z, 5, 0, _, _, 0, rfl, .inl rfl, by have := at1.1; omega, at1.2.1, by omega, by omega,
        fun _ => unbroken_join un at1.2.2.1 (by omega) (by have := at1.1; omega), ref, by omega,
        fun x => by rcases cap with rfl | y; simp only [octets]; omega; exact y⟩
    · rw [dite_eq_left (show (!decide (c = 5)) = true by rw [decide_eq_false h6]; rfl), (stores ..).1, settles]
      intro _
      refine ⟨q + 2, c, _, _, _, w, rfl, hw, by omega, qe, by omega, by omega, fun _ => un, ref, fun x y => ?_, fun x => x⟩
      subst x
      rw [dite_eq_left rfl, dite_eq_left y] at strict
      simp only [decide_eq_true_eq] at strict
      omega
  dsimp only
  intro hz
  obtain ⟨z, c, t, x, y, w, eq, hw, rest⟩ := run hz
  simp only [eq, fields]
  exact ⟨trivial, by rcases hw with rfl | rfl <;> simp only [true_or, or_true], rest⟩

private theorem store_length (m : List Int) (i v : Int) : (smtp_checked_store_typed m i v).length = m.length := by
  simp only [smtp_checked_store_typed, aI64VecSetTyped, apply_dite List.length, apply_ite List.length, List.length_set, ite_self, dite_eq_ite]

private theorem settle_length (m : List Int) (k t v : Int) : (smtp_checked_settle_typed m k t v).length = m.length := by
  simp only [smtp_checked_settle_typed, store_length]

private theorem body_step_length (b m : List Int) (p e lim limit : Int) :
    (smtp_checked_body_step_typed b p e lim limit m).length = m.length := by
  simp only [smtp_checked_body_step_typed, apply_dite List.length, apply_ite List.length, store_length, dite_eq_ite, ite_self]

private theorem body_length (b m : List Int) (p e lim limit n : Int) (h : n ≥ 0) :
    (smtp_checked_body_typed b p e lim limit m n h).length = m.length := by
  fun_induction smtp_checked_body_typed b p e lim limit m n h <;> simp_all +zetaDelta only [store_length, body_step_length]

private theorem reply_step_length (b m : List Int) (p e f lim want : Int) :
    (smtp_checked_reply_step_typed b p e f lim want m).length = m.length := by
  simp only [smtp_checked_reply_step_typed, apply_dite List.length, apply_ite List.length, store_length, settle_length, dite_eq_ite, ite_self]

private theorem reply_length (b m : List Int) (p e f lim want n : Int) (h : n ≥ 0) :
    (smtp_checked_reply_typed b p e f lim want m n h).length = m.length := by
  fun_induction smtp_checked_reply_typed b p e f lim want m n h <;> simp_all +zetaDelta only [store_length, reply_step_length]

private theorem bdat_length (n z e limit state : Int) (m : List Int) : (smtp_checked_bdat_typed n z e limit state m).length = m.length := by
  simp only [smtp_checked_bdat_typed, apply_dite List.length, apply_ite List.length, store_length, settle_length, dite_eq_ite, ite_self]

private theorem cond_length {C : Prop} [Decidable C] {x y : List Int} {n : Nat} (hx : x.length = n) (hy : y.length = n) :
    (if _h : C then x else y).length = n := by split <;> assumption

private theorem command_length (b m : List Int) (p e f lim limit state n : Int) (h : n ≥ 0) :
    (smtp_checked_command_typed b p e f lim limit state m n h).length = m.length := by
  rw [smtp_checked_command_typed]
  generalize smtp_checked_row_typed b p e f lim = q
  generalize smtp_checked_verb_typed (smtp_checked_word_typed b p 0 11 _) 11 _ = c
  extract_lets v bits
  clear_value v bits
  repeat' with_reducible first
    | exact store_length ..
    | exact bdat_length ..
    | exact (settle_length ..).trans (store_length ..)
    | exact (settle_length ..).trans (body_length ..)
    | apply cond_length

-- Caller-owned eight-slot records never leak speculative counters.
private theorem record_exact (m : List Int) (len : m.length = 8) (rc k u g l d n s : Int) :
    smtp_checked_record_typed m rc k u g l d n s = [rc,k,u,g,l,d,n,s] := by
  match m, len with
  | [_,_,_,_,_,_,_,_], _ => simp only [smtp_checked_record_typed, stores]

-- A failed frame changes the status only; every counter of the accepted prefix is restored.
theorem rollback (m : List Int) (len : m.length = 8) (off k u g l d n s : Int) (bad : smtp_checked_field_typed m 0 < 0) :
    smtp_checked_finish_typed m off k u g l d n s = [smtp_checked_field_typed m 0,k,u,g,l,d,n,s] := by
  rw [smtp_checked_finish_typed, dite_eq_left bad, record_exact m len]

-- One frame of either role, as the pipeline runs it on the record of the accepted prefix.
def frame (b : List Int) (p e f lim limit ml state : Int) (m : List Int) (fuel : Nat) : List Int :=
  if smtp_checked_on_p_typed f 1 = true then
    if h : ml ≥ 0 then smtp_checked_reply_typed b p e f lim 0 m ml h else []
  else smtp_checked_command_typed b p e f lim limit state m fuel (Int.natCast_nonneg fuel)

-- A record is reached only by committing whole frames in order, then possibly replacing the status.
inductive Prefix (b : List Int) (off e f lim mf limit ml : Int) : Int → Int → Nat → List Int → List Int → Prop where
  | done {p t n m} : e ≤ p → Prefix b off e f lim mf limit ml p t n m m
  | fail {p t n rc rest} : p < e → rc < 0 → Prefix b off e f lim mf limit ml p t n (0 :: rest) (rc :: rest)
  | commit {p t n k u g l d i s z k' u' c t' x y v out} : p < e → k < mf → 0 ≤ z →
      frame b p e f lim limit ml t [0,k,u,g,l,d,i,s] (n + 1) = [z,k',u',c,t',x,y,v] →
      Prefix b off e f lim mf limit ml z t' n [0,k + 1,z - off,if k = 0 then c else g,c,x,y,aFxOrInt s v] out →
      Prefix b off e f lim mf limit ml p t (n + 1) [0,k,u,g,l,d,i,s] out

-- The pipeline commits whole frames in order. Nothing of a frame that fails, or of what follows it, is reported.
theorem pipeline_sound (b : List Int) (off p e f lim mf limit ml t k u g l d i s : Int) (n : Nat) (h0 : ml ≥ 0) (h : (n : Int) ≥ 0) :
    Prefix b off e f lim mf limit ml p t n [0,k,u,g,l,d,i,s]
      (smtp_checked_pipeline_typed b off p e f lim mf limit ml t [0,k,u,g,l,d,i,s] n h0 h) := by
  induction n generalizing p t k u g l d i s with
  | zero =>
    rw [smtp_checked_pipeline_typed]
    by_cases fin : p ≥ e
    · rw [dite_eq_left fin]; exact .done fin
    rw [dite_eq_right fin]
    split
    · exact .fail (rc := -7) (by omega) (by decide)
    · rw [dite_eq_left (by decide)]; exact .fail (rc := -2) (by omega) (by decide)
  | succ n ih =>
    rw [smtp_checked_pipeline_typed]
    by_cases fin : p ≥ e
    · rw [dite_eq_left fin]; exact .done fin
    rw [dite_eq_right fin, show smtp_checked_field_typed [0,k,u,g,l,d,i,s] 1 = k from rfl]
    by_cases cap : k ≥ mf
    · rw [dite_eq_left cap]; exact .fail (rc := -7) (by omega) (by decide)
    rw [dite_eq_right cap, dite_eq_right (by omega)]
    dsimp only
    generalize ha : (if _h : smtp_checked_on_p_typed f 1 = true then smtp_checked_reply_typed b p e f lim 0 [0,k,u,g,l,d,i,s] ml h0
      else smtp_checked_command_typed b p e f lim limit t [0,k,u,g,l,d,i,s] ((n + 1 : Nat) : Int) h) = a
    have ha' : frame b p e f lim limit ml t [0,k,u,g,l,d,i,s] (n + 1) = a := by
      rw [← ha, frame, dite_eq_left h0]; simp only [dite_eq_ite]
    have len : a.length = 8 := by rw [← ha]; split <;> simp [reply_length, command_length]
    match a, len with
    | [z,k',u',c,t',x,y,v], _ =>
      simp only [fields]
      by_cases neg : z < 0
      · rw [dite_eq_left neg, rollback [z,k',u',c,t',x,y,v] rfl _ _ _ _ _ _ _ _ neg]
        exact .fail (by omega) neg
      · rw [dite_eq_right neg]
        refine .commit (by omega) (by omega) (by omega) ha' ?_
        have fr : smtp_checked_finish_typed [z,k',u',c,t',x,y,v] off k u g l d i s =
            [0,k + 1,z - off,if k = 0 then c else g,c,x,y,aFxOrInt s v] := by
          rw [smtp_checked_finish_typed]
          simp only [fields, neg, ↓reduceDIte, record_exact _ (show [z,k',u',c,t',x,y,v].length = 8 from rfl)]
          rfl
        rw [fr]
        simp only [show ((n + 1 : Nat) : Int) - 1 = n by omega]
        exact ih ..

-- Exactly these arguments are accepted.
theorem arguments_iff (n off e f lim mf limit ml : Int) :
    smtp_checked_valid_p_typed n off e f lim mf limit ml = true ↔
    0 ≤ off ∧ off ≤ e ∧ e ≤ n ∧ 0 ≤ f ∧ f ≤ 63 ∧ 0 ≤ lim ∧ 0 ≤ mf ∧ 0 ≤ limit ∧ 0 ≤ ml := by
  simp [and_assoc]

theorem invalid_arguments (b : List Int) (o e f lim mf limit ml : Int)
    (h : smtp_checked_valid_p_typed b.length o e f lim mf limit ml = false) :
    smtp_checked_smtp_validate_typed b o e f lim mf limit ml = [-1,0,0,0,0,0,0,0] := by
  rw [smtp_checked_smtp_validate_typed, smtp_checked_smtp_validate_into_typed,
      dite_eq_right (by decide +kernel), dite_eq_left (by change (!smtp_checked_valid_p_typed b.length o e f lim mf limit ml) = true; rw [h]; rfl)]
  rfl

-- For every valid slice the reported record is reached by committing whole frames only.
theorem validate_sound (b : List Int) (o e f lim mf limit ml : Int)
    (h : smtp_checked_valid_p_typed b.length o e f lim mf limit ml = true) :
    Prefix b o e f lim mf limit ml o 0 (e - o).toNat [0,0,0,0,0,0,0,0] (smtp_checked_smtp_validate_typed b o e f lim mf limit ml) := by
  have args := (arguments_iff ..).mp h
  have h' : smtp_checked_valid_p_typed (aU8VecLenTyped b) o e f lim mf limit ml = true := h
  rw [smtp_checked_smtp_validate_typed, smtp_checked_smtp_validate_into_typed,
      dite_eq_right (by decide +kernel), dite_eq_right (by rw [h']; decide)]
  have init : smtp_checked_record_typed smtp_checked_smtp_meta_new_typed 0 0 0 0 0 0 0 0 = [0,0,0,0,0,0,0,0] :=
    record_exact _ (by decide +kernel) ..
  rw [init]
  have run := pipeline_sound b o o e f lim mf limit ml 0 0 0 0 0 0 0 0 (e - o).toNat (by omega) (by omega)
  simp only [show ((e - o).toNat : Int) = e - o by omega] at run
  exact run

-- Facts about one committed frame, whatever its role.
private theorem frame_run {b : List Int} {p e f lim limit ml t k u g l d i s z k' u' c t' x y v : Int} {n : Nat}
    (h : frame b p e f lim limit ml t [0,k,u,g,l,d,i,s] n = [z,k',u',c,t',x,y,v]) (hz : 0 ≤ z) :
    p < z ∧ z ≤ e ∧ (c ≠ 6 → Unbroken b p z) ∧
    ((smtp_checked_on_p_typed f 1 = true ∧ (v = 0 ∨ v = 2) ∧ 200 ≤ c ∧ c ≤ 599 ∧ ReplyAt b p z c ∧ y - i ≤ ml) ∨
     (smtp_checked_on_p_typed f 1 = false ∧ 1 ≤ c ∧ c ≤ 11 ∧ (∃ w, (w = 0 ∨ w = 2) ∧ v = aFxOrInt (smtp_checked_gate_typed c) w) ∧
      smtp_checked_refused_p_typed c f = false ∧ (c = 10 → smtp_checked_on_p_typed f 16 = true → z = e) ∧ (d ≤ limit → x ≤ limit))) := by
  unfold frame at h
  by_cases role : smtp_checked_on_p_typed f 1 = true
  · rw [ite_eq_left role] at h
    split at h
    · rename_i m0
      have run := reply_sound b p e f lim 0 0 k u g l d i s ml.toNat (by omega) (by decide)
      simp only [show (ml.toNat : Int) = ml by omega, h, fields] at run
      obtain ⟨eq, z1, z2, un, at1, c1, c2, _, cap, bits⟩ := run hz
      simp only [List.cons.injEq, and_true] at eq
      obtain ⟨_, _, _, _, _, _, rfl, _⟩ := eq
      exact ⟨by omega, z2, fun _ => un, .inl ⟨role, bits (.inl trivial), c1, c2, at1, by omega⟩⟩
    · cases h
  · rw [ite_eq_right role] at h
    have run := command_sound b p e f lim limit t 0 k u g l d i s n (by omega)
    simp only [h, fields] at run
    obtain ⟨_, hw, z1, z2, c1, c2, un, ref, tls, cap⟩ := run hz
    exact ⟨z1, z2, un, .inr ⟨Bool.eq_false_iff.mpr role, c1, c2, hw.elim (fun x => ⟨0, .inl rfl, x⟩) (fun x => ⟨2, .inr rfl, x⟩), ref, tls, cap⟩⟩

private theorem or_small (s v m : Int) (hs : 0 ≤ s ∧ s ≤ 63) (hv : v = 0 ∨ v = 2 ∨ v = 4 ∨ v = 6 ∨ v = 8 ∨ v = 10 ∨ v = 32 ∨ v = 34)
    (hm : m = 4 ∨ m = 8 ∨ m = 32) :
    0 ≤ aFxOrInt s v ∧ aFxOrInt s v ≤ 63 ∧
    (smtp_checked_on_p_typed (aFxOrInt s v) m = true ↔ smtp_checked_on_p_typed s m = true ∨ smtp_checked_on_p_typed v m = true) := by
  have all : ∀ s : Fin 64, ∀ v ∈ ([0,2,4,6,8,10,32,34] : List Int), ∀ m ∈ ([4,8,32] : List Int),
      0 ≤ aFxOrInt s.val v ∧ aFxOrInt s.val v ≤ 63 ∧ (smtp_checked_on_p_typed (aFxOrInt s.val v) m = true ↔
        smtp_checked_on_p_typed s.val m = true ∨ smtp_checked_on_p_typed v m = true) := by decide +kernel
  have := all ⟨s.toNat, by omega⟩ v (by simp only [List.mem_cons, List.not_mem_nil, or_false]; omega) m (by simp only [List.mem_cons, List.not_mem_nil, or_false]; omega)
  simpa only [show ((s.toNat : Nat) : Int) = s by omega] using this

private theorem gate_bits (c w : Int) (hc : 1 ≤ c ∧ c ≤ 11) (hw : w = 0 ∨ w = 2) :
    let v := aFxOrInt (smtp_checked_gate_typed c) w
    (v = 0 ∨ v = 2 ∨ v = 4 ∨ v = 6 ∨ v = 8 ∨ v = 10 ∨ v = 32 ∨ v = 34) ∧ (smtp_checked_on_p_typed v 4 = true ↔ c = 6) ∧
    (smtp_checked_on_p_typed v 8 = true ↔ c = 10) ∧ (smtp_checked_on_p_typed v 32 = true ↔ c = 11) := by
  have all : ∀ c : Fin 12, ∀ w ∈ ([0,2] : List Int), let v := aFxOrInt (smtp_checked_gate_typed c.val) w
      (v = 0 ∨ v = 2 ∨ v = 4 ∨ v = 6 ∨ v = 8 ∨ v = 10 ∨ v = 32 ∨ v = 34) ∧ (smtp_checked_on_p_typed v 4 = true ↔ (c.val : Int) = 6) ∧
      (smtp_checked_on_p_typed v 8 = true ↔ (c.val : Int) = 10) ∧ (smtp_checked_on_p_typed v 32 = true ↔ (c.val : Int) = 11) := by decide +kernel
  have := all ⟨c.toNat, by omega⟩ w (by simp only [List.mem_cons, List.not_mem_nil, or_false]; exact hw)
  simpa only [show ((c.toNat : Nat) : Int) = c by omega] using this

-- What every accepted prefix satisfies, stated on the slots of its record.
private def Sound (b : List Int) (o e f mf limit p k u g l d s : Int) : Prop :=
  o ≤ p ∧ p ≤ e ∧ u = p - o ∧ 0 ≤ k ∧ k ≤ mf ∧ 0 ≤ s ∧ s ≤ 63 ∧ (smtp_checked_on_p_typed f 4 = false → Unbroken b o p) ∧
  (smtp_checked_on_p_typed s 4 = true → smtp_checked_on_p_typed f 4 = true) ∧
  (smtp_checked_on_p_typed s 8 = true → smtp_checked_on_p_typed f 8 = true) ∧
  (smtp_checked_on_p_typed s 32 = true → smtp_checked_on_p_typed f 32 = false) ∧
  (smtp_checked_on_p_typed s 8 = true → smtp_checked_on_p_typed f 16 = true → p = e ∧ l = 10) ∧
  (smtp_checked_on_p_typed f 1 = false → d ≤ limit) ∧
  (0 < k → if smtp_checked_on_p_typed f 1 = true then 200 ≤ g ∧ g ≤ 599 ∧ 200 ≤ l ∧ l ≤ 599 else 1 ≤ g ∧ g ≤ 11 ∧ 1 ≤ l ∧ l ≤ 11)

private theorem prefix_sound {b : List Int} {o e f lim mf limit ml p t : Int} {n : Nat} {m out : List Int}
    (run : Prefix b o e f lim mf limit ml p t n m out) : ∀ k u g l d i s, m = [0,k,u,g,l,d,i,s] → Sound b o e f mf limit p k u g l d s →
    ∃ q rc k u g l d i s, out = [rc,k,u,g,l,d,i,s] ∧ Sound b o e f mf limit q k u g l d s ∧ (rc = 0 ∧ q = e ∨ rc < 0 ∧ q < e) := by
  induction run with
  | done pe =>
    intro k u g l d i s eq st
    exact ⟨_, 0, k, u, g, l, d, i, s, eq, st, .inl ⟨rfl, by have := st.2.1; omega⟩⟩
  | fail pe neg =>
    intro k u g l d i s eq st
    simp only [List.cons.injEq, true_and] at eq
    exact ⟨_, _, k, u, g, l, d, i, s, by rw [eq], st, .inr ⟨neg, pe⟩⟩
  | @commit p t n k u g l d i s z k' u' c t' x y v out pe cap hz fr _ ih =>
    intro k0 u0 g0 l0 d0 i0 s0 eq st
    simp only [List.cons.injEq, true_and, and_true] at eq
    obtain ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩ := eq
    refine ih _ _ _ _ _ _ _ rfl ?_
    obtain ⟨s1, s2, s3, s4, s5, s6, s7, un, p4, p8, p32, tls, dat, kinds⟩ := st
    obtain ⟨z1, z2, un2, role⟩ := frame_run fr hz
    have off8 : smtp_checked_on_p_typed f 16 = true → smtp_checked_on_p_typed s 8 = false := by
      intro x; cases y : smtp_checked_on_p_typed s 8 with
      | false => rfl
      | true => have := (tls y x).1; omega
    rcases role with ⟨r1, hv, c1, c2, _, _⟩ | ⟨r0, c1, c2, ⟨w, hw, rfl⟩, ref, fin, cap2⟩
    · have o4 := or_small s v 4 ⟨s6, s7⟩ (by omega) (by omega)
      have o8 := or_small s v 8 ⟨s6, s7⟩ (by omega) (by omega)
      have o32 := or_small s v 32 ⟨s6, s7⟩ (by omega) (by omega)
      have v0 (m : Int) (hm : m = 4 ∨ m = 8 ∨ m = 32) : smtp_checked_on_p_typed v m = false := by
        rcases hv with rfl | rfl <;> rcases hm with rfl | rfl | rfl <;> decide
      rw [v0 _ (by omega)] at o4 o8 o32
      simp only [Bool.false_eq_true, or_false] at o4 o8 o32
      refine ⟨by omega, z2, rfl, by omega, by omega, o4.1, o4.2.1, fun x => unbroken_join (un x) (un2 (by omega)) (by omega) (by omega),
        fun x => p4 (o4.2.2.mp x), fun x => p8 (o8.2.2.mp x), fun x => p32 (o32.2.2.mp x), fun x y => ?_, fun x => ?_, fun _ => ?_⟩
      · rw [off8 y] at o8; exact absurd (o8.2.2.mp x) (by decide)
      · rw [r1] at x; cases x
      · rw [ite_eq_left r1] at kinds ⊢
        by_cases k0 : k = 0
        · rw [ite_eq_left k0]; exact ⟨c1, c2, c1, c2⟩
        · rw [ite_eq_right k0]; exact ⟨(kinds (by omega)).1, (kinds (by omega)).2.1, c1, c2⟩
    · obtain ⟨small, b4, b8, b32⟩ := gate_bits c w ⟨c1, c2⟩ hw
      have rf := policy_gate c f
      rw [ref] at rf
      generalize aFxOrInt (smtp_checked_gate_typed c) w = v at small b4 b8 b32 ⊢
      have o4 := or_small s v 4 ⟨s6, s7⟩ small (by omega)
      have o8 := or_small s v 8 ⟨s6, s7⟩ small (by omega)
      have o32 := or_small s v 32 ⟨s6, s7⟩ small (by omega)
      rw [b4] at o4
      rw [b8] at o8
      rw [b32] at o32
      simp only [Bool.false_eq_true, false_iff, not_or, not_and] at rf
      refine ⟨by omega, z2, rfl, by omega, by omega, o4.1, o4.2.1, fun x => unbroken_join (un x) (un2 fun y => rf.1 y x) (by omega) (by omega),
        fun x => ?_, fun x => ?_, fun x => ?_, fun x y => ?_, fun _ => cap2 (dat r0), fun _ => ?_⟩
      · rcases o4.2.2.mp x with x | x
        · exact p4 x
        · simpa only [Bool.not_eq_false] using rf.1 x
      · rcases o8.2.2.mp x with x | x
        · exact p8 x
        · simpa only [Bool.not_eq_false] using rf.2.1 x
      · rcases o32.2.2.mp x with x | x
        · exact p32 x
        · simpa only [Bool.not_eq_true] using rf.2.2 x
      · rcases o8.2.2.mp x with x | x
        · rw [off8 y] at x; cases x
        · exact ⟨fin x y, x⟩
      · rw [ite_eq_right (by rw [r0]; decide)] at kinds ⊢
        by_cases k0 : k = 0
        · rw [ite_eq_left k0]; exact ⟨c1, c2, c1, c2⟩
        · rw [ite_eq_right k0]; exact ⟨(kinds (by omega)).1, (kinds (by omega)).2.1, c1, c2⟩

-- The whole record of a valid call, from the pipeline over the caller's own slice, flags and budgets.
private theorem sound_start (b : List Int) (o e f mf limit : Int) (h : o ≤ e) (m : 0 ≤ mf) (l : 0 ≤ limit) :
    Sound b o e f mf limit o 0 0 0 0 0 0 :=
  ⟨by omega, h, by omega, by omega, m, by omega, by omega, fun _ i x y => by omega, fun x => absurd x (by decide), fun x => absurd x (by decide),
    fun x => absurd x (by decide), fun x => absurd x (by decide), fun _ => l, by omega⟩

-- Without CHUNKING no accepted stream, of either role, has a bare CR, a bare LF or another control but tab in it.
theorem stream_unbroken (b : List Int) (o e f lim mf limit ml : Int) (h : smtp_checked_valid_p_typed b.length o e f lim mf limit ml = true)
    (raw : smtp_checked_on_p_typed f 4 = false) :
    Unbroken b o (o + smtp_checked_smtp_meta_consumed_typed (smtp_checked_smtp_validate_typed b o e f lim mf limit ml)) := by
  have args := (arguments_iff ..).mp h
  have h' : smtp_checked_valid_p_typed (aU8VecLenTyped b) o e f lim mf limit ml = true := h
  rw [smtp_checked_smtp_validate_typed, smtp_checked_smtp_validate_into_typed, dite_eq_right (by decide +kernel),
    dite_eq_right (by rw [h']; decide), record_exact _ (by decide +kernel)]
  have run := pipeline_sound b o o e f lim mf limit ml 0 0 0 0 0 0 0 0 (e - o).toNat (by omega) (by omega)
  simp only [show ((e - o).toNat : Int) = e - o by omega] at run
  obtain ⟨q, rc, k, u, g, l, d, i, s, eq, st, _⟩ := prefix_sound run _ _ _ _ _ _ _ rfl (sound_start b o e f mf limit (by omega) (by omega) (by omega))
  rw [eq, smtp_checked_smtp_meta_consumed_typed, (fields ..).2.2.1, st.2.2.1, show o + (q - o) = q by omega]
  exact st.2.2.2.2.2.2.2.1 raw

-- In strict mode an accepted STARTTLS is the last thing in the slice: whatever followed it was refused with it.
theorem starttls_ends_stream (b : List Int) (o e f lim mf limit ml : Int) (h : smtp_checked_valid_p_typed b.length o e f lim mf limit ml = true)
    (strict : smtp_checked_on_p_typed f 16 = true) :
    let m := smtp_checked_smtp_validate_typed b o e f lim mf limit ml
    smtp_checked_on_p_typed (smtp_checked_smtp_meta_policy_typed m) 8 = true →
    smtp_checked_smtp_meta_consumed_typed m = e - o ∧ smtp_checked_smtp_meta_last_kind_typed m = 10 ∧ smtp_checked_smtp_meta_rc_typed m = 0 := by
  have args := (arguments_iff ..).mp h
  have h' : smtp_checked_valid_p_typed (aU8VecLenTyped b) o e f lim mf limit ml = true := h
  dsimp only
  rw [smtp_checked_smtp_validate_typed, smtp_checked_smtp_validate_into_typed, dite_eq_right (by decide +kernel),
    dite_eq_right (by rw [h']; decide), record_exact _ (by decide +kernel)]
  have run := pipeline_sound b o o e f lim mf limit ml 0 0 0 0 0 0 0 0 (e - o).toNat (by omega) (by omega)
  simp only [show ((e - o).toNat : Int) = e - o by omega] at run
  obtain ⟨q, rc, k, u, g, l, d, i, s, eq, st, fin⟩ := prefix_sound run _ _ _ _ _ _ _ rfl (sound_start b o e f mf limit (by omega) (by omega) (by omega))
  simp only [eq, smtp_checked_smtp_meta_policy_typed, smtp_checked_smtp_meta_consumed_typed, smtp_checked_smtp_meta_last_kind_typed,
    smtp_checked_smtp_meta_rc_typed, fields]
  intro seen
  obtain ⟨_, _, pos, _, _, _, _, _, _, _, _, tls, _⟩ := st
  obtain ⟨rfl, rfl⟩ := tls seen strict
  exact ⟨pos, rfl, by omega⟩

-- The policy slot never shows an extension or verb that the flags refuse.
theorem stream_policy (b : List Int) (o e f lim mf limit ml : Int) (h : smtp_checked_valid_p_typed b.length o e f lim mf limit ml = true) :
    let v := smtp_checked_smtp_meta_policy_typed (smtp_checked_smtp_validate_typed b o e f lim mf limit ml)
    (smtp_checked_on_p_typed v 4 = true → smtp_checked_on_p_typed f 4 = true) ∧ (smtp_checked_on_p_typed v 8 = true → smtp_checked_on_p_typed f 8 = true) ∧
    (smtp_checked_on_p_typed v 32 = true → smtp_checked_on_p_typed f 32 = false) := by
  have args := (arguments_iff ..).mp h
  have h' : smtp_checked_valid_p_typed (aU8VecLenTyped b) o e f lim mf limit ml = true := h
  dsimp only
  rw [smtp_checked_smtp_validate_typed, smtp_checked_smtp_validate_into_typed, dite_eq_right (by decide +kernel),
    dite_eq_right (by rw [h']; decide), record_exact _ (by decide +kernel)]
  have run := pipeline_sound b o o e f lim mf limit ml 0 0 0 0 0 0 0 0 (e - o).toNat (by omega) (by omega)
  simp only [show ((e - o).toNat : Int) = e - o by omega] at run
  obtain ⟨q, rc, k, u, g, l, d, i, s, eq, st, fin⟩ := prefix_sound run _ _ _ _ _ _ _ rfl (sound_start b o e f mf limit (by omega) (by omega) (by omega))
  simp only [eq, smtp_checked_smtp_meta_policy_typed, fields]
  obtain ⟨_, _, _, _, _, _, _, _, p4, p8, p32, _⟩ := st
  exact ⟨p4, p8, p32⟩

-- Success means the whole slice was accepted. The budgets hold for every prefix, and kinds are verbs or reply codes.
theorem stream_totals (b : List Int) (o e f lim mf limit ml : Int) (h : smtp_checked_valid_p_typed b.length o e f lim mf limit ml = true) :
    let m := smtp_checked_smtp_validate_typed b o e f lim mf limit ml
    let k := smtp_checked_smtp_meta_frames_typed m
    let u := smtp_checked_smtp_meta_consumed_typed m
    let l := smtp_checked_smtp_meta_last_kind_typed m
    smtp_checked_smtp_meta_rc_typed m ≤ 0 ∧ (smtp_checked_smtp_meta_rc_typed m = 0 ↔ u = e - o) ∧ 0 ≤ u ∧ u ≤ e - o ∧ 0 ≤ k ∧ k ≤ mf ∧
    (smtp_checked_on_p_typed f 1 = false → smtp_checked_smtp_meta_data_bytes_typed m ≤ limit) ∧
    (0 < k → if smtp_checked_on_p_typed f 1 = true then 200 ≤ l ∧ l ≤ 599 else 1 ≤ l ∧ l ≤ 11) := by
  have args := (arguments_iff ..).mp h
  have h' : smtp_checked_valid_p_typed (aU8VecLenTyped b) o e f lim mf limit ml = true := h
  dsimp only
  rw [smtp_checked_smtp_validate_typed, smtp_checked_smtp_validate_into_typed, dite_eq_right (by decide +kernel),
    dite_eq_right (by rw [h']; decide), record_exact _ (by decide +kernel)]
  have run := pipeline_sound b o o e f lim mf limit ml 0 0 0 0 0 0 0 0 (e - o).toNat (by omega) (by omega)
  simp only [show ((e - o).toNat : Int) = e - o by omega] at run
  obtain ⟨q, rc, k, u, g, l, d, i, s, eq, st, fin⟩ := prefix_sound run _ _ _ _ _ _ _ rfl (sound_start b o e f mf limit (by omega) (by omega) (by omega))
  simp only [eq, smtp_checked_smtp_meta_frames_typed, smtp_checked_smtp_meta_consumed_typed, smtp_checked_smtp_meta_last_kind_typed,
    smtp_checked_smtp_meta_data_bytes_typed, smtp_checked_smtp_meta_rc_typed, fields]
  obtain ⟨s1, s2, s3, s4, s5, _, _, _, _, _, _, _, dat, kinds⟩ := st
  refine ⟨by omega, by omega, by omega, by omega, s4, s5, dat, fun x => ?_⟩
  have := kinds x
  split at this <;> rename_i c
  · rw [ite_eq_left c]; exact ⟨this.2.2.1, this.2.2.2⟩
  · rw [ite_eq_right c]; exact ⟨this.2.2.1, this.2.2.2⟩

-- The output after writing `xs` over index `p` onward, with everything around it unchanged.
def place (d : List Int) (p : Nat) (xs : List Int) : List Int := d.take p ++ (xs ++ d.drop (p + xs.length))

-- A caller's vector holds octets; the typed model reads them modulo 256.
def bytes (a : List Int) := a.map aU8Wrap

private theorem place_nil (d : List Int) (p : Nat) : place d p [] = d := by simp [place]

private theorem place_length (d xs : List Int) (p : Nat) (h : p + xs.length ≤ d.length) : (place d p xs).length = d.length := by
  simp only [place, List.length_append, List.length_take, List.length_drop]; omega

private theorem put_place (d xs : List Int) (p : Nat) (v : Int) (h : p + xs.length < d.length) (lo : 0 ≤ v) (hi : v ≤ 255) (i : Int)
    (hi' : i = p + xs.length) : smtp_checked_put_typed (place d p xs) i v = place d p (xs ++ [v]) := by
  subst hi'
  have len := place_length d xs p (by omega)
  have cell : d.drop (p + xs.length) = d[p + xs.length] :: d.drop (p + xs.length + 1) := List.drop_eq_getElem_cons h
  unfold smtp_checked_put_typed
  rw [dite_eq_left (by simp only [aU8VecLenTyped, len, Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega)]
  simp only [aU8VecSetTyped, show ¬ ((p : Int) + (xs.length : Int) < 0) by omega, ite_false,
    show ((p : Int) + (xs.length : Int)).toNat = p + xs.length by omega, aU8Wrap, Int.emod_eq_of_lt lo (show v < 256 by omega)]
  have tk : (d.take p).length = p := by simp; omega
  rw [place, List.set_append, tk, ite_eq_right (by omega), Nat.add_sub_cancel_left, List.set_append, ite_eq_right (by omega), Nat.sub_self, cell]
  simp [place, Nat.add_assoc]

-- The letters of a packed word.
def letters (w : Int) : Nat → List Int
  | 0 => []
  | n + 1 => letters (w / 32) n ++ [64 + w % 32]

private theorem letters_length (w : Int) (n : Nat) : (letters w n).length = n := by
  induction n generalizing w with
  | zero => rfl
  | succ n ih => simp [letters, ih]

private theorem word_place (d xs : List Int) (p n : Nat) (w i : Int) (h : p + xs.length + n ≤ d.length) (hi : i = p + xs.length) (hn : (n : Int) ≥ 0) :
    smtp_checked_put_word_typed (place d p xs) i w n hn = place d p (xs ++ letters w n) := by
  induction n generalizing w with
  | zero => rw [smtp_checked_put_word_typed, dite_eq_left (by decide)]; simp [letters]
  | succ n ih =>
    rw [smtp_checked_put_word_typed, dite_eq_right (by omega), Int.fdiv_eq_ediv_of_nonneg _ (by decide), Int.fmod_eq_emod_of_nonneg _ (by decide)]
    simp only [show ((n + 1 : Nat) : Int) - 1 = n by omega]
    rw [ih _ (by omega) (by omega), put_place _ _ _ _ (by simp [letters_length]; omega) (by omega) (by omega) _ (by simp [letters_length]; omega),
      List.append_assoc, letters]

private theorem load_index (b : List Int) (i : Nat) (h : i < b.length) : smtp_checked_load_typed b i = aU8Wrap b[i] := by
  unfold smtp_checked_load_typed
  rw [dite_eq_left (by simp [aU8VecLenTyped]; omega)]
  simp [aU8VecRefTyped, h, show ¬ (i : Int) < 0 by omega]

private theorem copy_place (b d xs : List Int) (p i n : Nat) (q : Int) (hq : q = p + xs.length) (hb : i + n ≤ b.length)
    (h : p + xs.length + n ≤ d.length) (hn : (n : Int) ≥ 0) :
    smtp_checked_copy_typed b (place d p xs) q i n hn = place d p (xs ++ bytes ((b.drop i).take n)) := by
  induction n generalizing xs i q with
  | zero => rw [smtp_checked_copy_typed, dite_eq_left (by decide)]; simp [bytes]
  | succ n ih =>
    rw [smtp_checked_copy_typed, dite_eq_right (by omega), load_index b i (by omega)]
    have wrap : 0 ≤ aU8Wrap b[i] ∧ aU8Wrap b[i] ≤ 255 := by simp only [aU8Wrap]; omega
    rw [put_place _ _ _ _ (by omega) wrap.1 wrap.2 _ hq]
    simp only [show ((n + 1 : Nat) : Int) - 1 = n by omega, show (i : Int) + 1 = ((i + 1 : Nat) : Int) by omega]
    rw [ih _ (i + 1) _ (by simp; omega) (by omega) (by simp; omega)]
    rw [List.drop_eq_getElem_cons (show i < b.length by omega), List.take_succ_cons]
    simp [bytes]

private theorem copy_all (b d xs : List Int) (p : Nat) (q z : Int) (hq : q = p + xs.length) (hz : z = b.length)
    (h : p + xs.length + b.length ≤ d.length) (hn : z ≥ 0) :
    smtp_checked_copy_typed b (place d p xs) q 0 z hn = place d p (xs ++ bytes b) := by
  subst hz
  have := copy_place b d xs p 0 b.length q hq (by omega) h (by omega)
  simpa using this

private theorem crlf_place (d xs : List Int) (p : Nat) (q : Int) (hq : q = p + xs.length) (h : p + xs.length + 2 ≤ d.length) :
    smtp_checked_crlf_typed (place d p xs) q = place d p (xs ++ [13,10]) := by
  rw [smtp_checked_crlf_typed, put_place _ _ _ _ (by omega) (by decide) (by decide) _ hq,
    put_place _ _ _ _ (by simp; omega) (by decide) (by decide) _ (by simp; omega), List.append_assoc]
  rfl

-- What an encoder does with an image of size `n`: write it at `p` if it fits, else nothing at all.
def written (d : List Int) (p n : Int) (xs : List Int) : List Int :=
  if 0 < n ∧ 0 ≤ p ∧ n ≤ d.length - p then place d p.toNat xs else d

-- What its allocating form returns.
def built (n : Int) (xs : List Int) : List Int := if 0 < n ∧ n ≤ 268435456 then xs else []

private theorem fits_iff (d : List Int) (p n : Int) : smtp_checked_fits_p_typed d p n = true ↔ 0 < n ∧ 0 ≤ p ∧ n ≤ d.length - p := by
  unfold smtp_checked_fits_p_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq, and_assoc]
  simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]

private theorem positive {C : Prop} [Decidable C] {x v : Int} (neg : v < 0) (h : 0 < (if _h : C then x else v)) :
    C ∧ (if _h : C then x else v) = x := by
  by_cases c : C
  · exact ⟨c, dite_eq_left c⟩
  · rw [dite_eq_right c] at h; omega

private theorem fresh_built (n : Int) (xs : List Int) (h : 0 < n → n = xs.length) :
    written (smtp_checked_fresh_typed n) 0 n xs = built n xs := by
  unfold smtp_checked_fresh_typed written built
  by_cases c : 0 < n ∧ n ≤ 268435456
  · have := h c.1
    rw [dite_eq_left (by simpa using c), ite_eq_left c]
    have m : aU8VecMakeTyped n 0 = List.replicate xs.length 0 := by
      rw [this, aU8VecMakeTyped, ite_eq_right (by omega), Int.toNat_natCast, show aU8Wrap 0 = 0 from rfl]
    rw [m, ite_eq_left ⟨by omega, by omega, by simp; omega⟩]
    simp [place]
  · rw [dite_eq_right (by simpa using c), ite_eq_right c]
    have m : aU8VecMakeTyped 0 0 = [] := by decide
    rw [m, ite_eq_right (by simp only [List.length_nil]; omega)]

theorem ehlo_image (host d : List Int) (p : Int) :
    let image := [69,72,76,79,32] ++ bytes host ++ [13,10]
    smtp_checked_smtp_encode_ehlo_into_typed host d p = written d p (smtp_checked_smtp_ehlo_size_typed host) image ∧
    smtp_checked_smtp_encode_ehlo_typed host = built (smtp_checked_smtp_ehlo_size_typed host) image := by
  dsimp only
  have size : 0 < smtp_checked_smtp_ehlo_size_typed host → smtp_checked_smtp_ehlo_size_typed host = host.length + 7 := by
    unfold smtp_checked_smtp_ehlo_size_typed
    exact fun x => (positive (by decide) x).2
  have into (d : List Int) (p : Int) : smtp_checked_smtp_encode_ehlo_into_typed host d p =
      written d p (smtp_checked_smtp_ehlo_size_typed host) ([69,72,76,79,32] ++ bytes host ++ [13,10]) := by
    unfold smtp_checked_smtp_encode_ehlo_into_typed written
    by_cases c : 0 < smtp_checked_smtp_ehlo_size_typed host ∧ 0 ≤ p ∧ smtp_checked_smtp_ehlo_size_typed host ≤ d.length - p
    · have n := size c.1
      dsimp only
      rw [dite_eq_left ((fits_iff ..).mpr c), ite_eq_left c]
      obtain ⟨q, rfl⟩ : ∃ q : Nat, p = q := ⟨p.toNat, by omega⟩
      have w := word_place d [] q 4 172431 q (by simp; omega) (by simp) (by decide)
      rw [place_nil] at w
      rw [show smtp_checked_name_typed 1 = 172431 by decide]
      simp only [show ((4 : Nat) : Int) = 4 from rfl] at w
      rw [w, show [] ++ letters 172431 4 = [69,72,76,79] by decide, put_place _ _ _ _ (by simp; omega) (by decide) (by decide) _ (by simp),
        copy_all _ _ _ _ _ (aU8VecLenTyped host) (by simp) rfl (by simp; omega), crlf_place _ _ _ _ (by simp [bytes, aU8VecLenTyped]; omega) (by simp [bytes]; omega)]
      simp
    · dsimp only
      rw [dite_eq_right (fun x => c ((fits_iff ..).mp x)), ite_eq_right c]
  exact ⟨into d p, by rw [smtp_checked_smtp_encode_ehlo_typed, into, fresh_built _ _ fun x => by rw [size x]; simp [bytes]; omega]⟩

private theorem path_place (d addr : List Int) (q n : Nat) (k w : Int) (h : q + 10 + n + addr.length ≤ d.length) (hn : (n : Int) ≥ 0) :
    smtp_checked_put_path_typed d q k w n addr hn =
      place d q (letters (smtp_checked_name_typed k) 4 ++ [32] ++ letters w n ++ [58,60] ++ bytes addr ++ [62,13,10]) := by
  have v := word_place d [] q 4 (smtp_checked_name_typed k) q (by simp; omega) (by simp) (by decide)
  rw [place_nil] at v
  simp only [show ((4 : Nat) : Int) = 4 from rfl] at v
  rw [smtp_checked_put_path_typed]
  have l4 := letters_length (smtp_checked_name_typed k) 4
  have ln := letters_length w n
  rw [v, put_place _ _ _ _ (by simp [l4]; omega) (by decide) (by decide) _ (by simp [l4]), word_place _ _ _ _ _ _ (by simp [l4]; omega) (by simp [l4]),
    put_place _ _ _ _ (by simp [l4, ln]; omega) (by decide) (by decide) _ (by simp [l4, ln]; omega),
    put_place _ _ _ _ (by simp [l4, ln]; omega) (by decide) (by decide) _ (by simp [l4, ln]; omega),
    copy_all _ _ _ _ _ (aU8VecLenTyped addr) (by simp [l4, ln]; omega) rfl (by simp [l4, ln]; omega),
    put_place _ _ _ _ (by simp [l4, ln, bytes]; omega) (by decide) (by decide) _ (by simp [l4, ln, bytes, aU8VecLenTyped]; omega),
    crlf_place _ _ _ _ (by simp [l4, ln, bytes, aU8VecLenTyped]; omega) (by simp [l4, ln, bytes]; omega)]
  simp

private theorem into_built {enc : List Int → Int → List Int} {n : Int} {xs : List Int} (len : 0 < n → n = xs.length)
    (go : ∀ d (q : Nat), 0 < n → n ≤ (d.length : Int) - q → enc d q = place d q xs)
    (no : ∀ d p, smtp_checked_fits_p_typed d p n = false → enc d p = d) (d : List Int) (p : Int) :
    enc d p = written d p n xs ∧ enc (smtp_checked_fresh_typed n) 0 = built n xs := by
  have into (d : List Int) (p : Int) : enc d p = written d p n xs := by
    unfold written
    by_cases c : 0 < n ∧ 0 ≤ p ∧ n ≤ d.length - p
    · obtain ⟨q, rfl⟩ : ∃ q : Nat, p = q := ⟨p.toNat, by omega⟩
      rw [ite_eq_left c, go d q c.1 c.2.2, Int.toNat_natCast]
    · rw [ite_eq_right c, no d p (Bool.eq_false_iff.mpr fun x => c ((fits_iff ..).mp x))]
  exact ⟨into d p, by rw [into, fresh_built _ _ len]⟩

theorem mail_from_image (addr d : List Int) (p : Int) :
    let image := [77,65,73,76,32,70,82,79,77,58,60] ++ bytes addr ++ [62,13,10]
    smtp_checked_smtp_encode_mail_from_into_typed addr d p = written d p (smtp_checked_smtp_mail_from_size_typed addr) image ∧
    smtp_checked_smtp_encode_mail_from_typed addr = built (smtp_checked_smtp_mail_from_size_typed addr) image := by
  dsimp only
  have size : 0 < smtp_checked_smtp_mail_from_size_typed addr → smtp_checked_smtp_mail_from_size_typed addr = addr.length + 14 := by
    unfold smtp_checked_smtp_mail_from_size_typed
    exact fun x => (positive (by decide) x).2
  refine into_built (enc := smtp_checked_smtp_encode_mail_from_into_typed addr) (fun x => by rw [size x]; simp [bytes]; omega) (fun d q c1 c2 => ?_)
    (fun d p no => ?_) d p
  · have n := size c1
    unfold smtp_checked_smtp_encode_mail_from_into_typed
    rw [dite_eq_left ((fits_iff ..).mpr ⟨c1, by omega, c2⟩)]
    have v := path_place d addr q 4 3 215533 (by omega) (by decide)
    simp only [show ((4 : Nat) : Int) = 4 from rfl] at v
    rw [v, show letters (smtp_checked_name_typed 3) 4 = [77,65,73,76] by decide, show letters 215533 4 = [70,82,79,77] by decide]
    simp
  · unfold smtp_checked_smtp_encode_mail_from_into_typed
    rw [no]; rfl

theorem rcpt_to_image (addr d : List Int) (p : Int) :
    let image := [82,67,80,84,32,84,79,58,60] ++ bytes addr ++ [62,13,10]
    smtp_checked_smtp_encode_rcpt_to_into_typed addr d p = written d p (smtp_checked_smtp_rcpt_to_size_typed addr) image ∧
    smtp_checked_smtp_encode_rcpt_to_typed addr = built (smtp_checked_smtp_rcpt_to_size_typed addr) image := by
  dsimp only
  have size : 0 < smtp_checked_smtp_rcpt_to_size_typed addr → smtp_checked_smtp_rcpt_to_size_typed addr = addr.length + 12 := by
    unfold smtp_checked_smtp_rcpt_to_size_typed
    exact fun x => (positive (by decide) x).2
  refine into_built (enc := smtp_checked_smtp_encode_rcpt_to_into_typed addr) (fun x => by rw [size x]; simp [bytes]; omega) (fun d q c1 c2 => ?_)
    (fun d p no => ?_) d p
  · have n := size c1
    unfold smtp_checked_smtp_encode_rcpt_to_into_typed
    rw [dite_eq_left ((fits_iff ..).mpr ⟨c1, by omega, c2⟩)]
    have v := path_place d addr q 2 4 655 (by omega) (by decide)
    simp only [show ((2 : Nat) : Int) = 2 from rfl] at v
    rw [v, show letters (smtp_checked_name_typed 4) 4 = [82,67,80,84] by decide, show letters 655 2 = [84,79] by decide]
    simp
  · unfold smtp_checked_smtp_encode_rcpt_to_into_typed
    rw [no]; rfl

theorem simple_cmd_image (k p : Int) (d : List Int) :
    let word := if k = 5 then [68,65,84,65] else if k = 7 then [82,83,69,84] else if k = 8 then [78,79,79,80]
      else if k = 9 then [81,85,73,84] else if k = 10 then [83,84,65,82,84,84,76,83] else []
    let n := if word = [] then -3 else (word.length : Int) + 2
    smtp_checked_smtp_simple_cmd_size_typed k = n ∧
    smtp_checked_smtp_encode_simple_cmd_into_typed k d p = written d p n (word ++ [13,10]) ∧
    smtp_checked_smtp_encode_simple_cmd_typed k = built n (word ++ [13,10]) := by
  have wrong (h : smtp_checked_smtp_simple_cmd_size_typed k = -3) (xs : List Int) :
      smtp_checked_smtp_encode_simple_cmd_into_typed k d p = written d p (-3) xs ∧
      smtp_checked_smtp_encode_simple_cmd_typed k = built (-3) xs := by
    have no (d : List Int) (p : Int) : smtp_checked_smtp_encode_simple_cmd_into_typed k d p = d := by
      unfold smtp_checked_smtp_encode_simple_cmd_into_typed
      rw [h]
      exact dite_eq_right (fun x => absurd ((fits_iff ..).mp x).1 (by decide))
    refine ⟨by rw [no, written, ite_eq_right (by omega)], ?_⟩
    rw [smtp_checked_smtp_encode_simple_cmd_typed, no, h, built, ite_eq_right (by omega)]
    decide
  have right (m : Nat) (xs : List Int) (h : smtp_checked_smtp_simple_cmd_size_typed k = m + 2) (hm : (if _h : k = 10 then (8 : Int) else 4) = m)
      (w : letters (smtp_checked_name_typed k) m = xs) (len : xs.length = m) :
      smtp_checked_smtp_encode_simple_cmd_into_typed k d p = written d p (m + 2) (xs ++ [13,10]) ∧
      smtp_checked_smtp_encode_simple_cmd_typed k = built (m + 2) (xs ++ [13,10]) := by
    rw [smtp_checked_smtp_encode_simple_cmd_typed, h]
    refine into_built (enc := smtp_checked_smtp_encode_simple_cmd_into_typed k) (fun _ => by simp [len]) (fun d q c1 c2 => ?_) (fun d p no => ?_) d p
    · unfold smtp_checked_smtp_encode_simple_cmd_into_typed
      rw [h, dite_eq_left ((fits_iff ..).mpr ⟨c1, by omega, c2⟩)]
      have v := word_place d [] q m (smtp_checked_name_typed k) q (by simp; omega) (by simp) (by omega)
      rw [place_nil, w] at v
      simp only [hm]
      rw [v, crlf_place _ _ _ _ (by simp [len]) (by simp [len]; omega)]
      rfl
    · unfold smtp_checked_smtp_encode_simple_cmd_into_typed
      rw [h]
      dsimp only
      rw [no]; rfl
  dsimp only
  by_cases h5 : k = 5
  · subst h5; exact ⟨by decide, right 4 _ (by decide) (by decide) (by decide) (by decide)⟩
  by_cases h7 : k = 7
  · subst h7; exact ⟨by decide, right 4 _ (by decide) (by decide) (by decide) (by decide)⟩
  by_cases h8 : k = 8
  · subst h8; exact ⟨by decide, right 4 _ (by decide) (by decide) (by decide) (by decide)⟩
  by_cases h9 : k = 9
  · subst h9; exact ⟨by decide, right 4 _ (by decide) (by decide) (by decide) (by decide)⟩
  by_cases h10 : k = 10
  · subst h10; exact ⟨by decide, right 8 _ (by decide) (by decide) (by decide) (by decide)⟩
  simp only [h5, h7, h8, h9, h10, ite_false, ite_true]
  have s : smtp_checked_smtp_simple_cmd_size_typed k = -3 := by
    unfold smtp_checked_smtp_simple_cmd_size_typed smtp_checked_between_typed
    rw [dite_eq_right h10, dite_eq_right (by simp; omega)]
  exact ⟨s, wrong s _⟩

-- A reply line is encodable exactly if its code is legal, its text is printable ASCII or tab, and the line fits in 512 octets.
theorem reply_size_exact (st : Int) (text : List Int) : 0 < smtp_checked_smtp_reply_size_typed st text ↔
    200 ≤ st ∧ st ≤ 599 ∧ st % 100 < 60 ∧ text.length ≤ 506 ∧ ∀ i : Int, 0 ≤ i → i < text.length → oct text i = 9 ∨ (32 ≤ oct text i ∧ oct text i ≤ 126) := by
  have byte (i : Int) : oct text i ≤ 255 := by
    unfold oct smtp_checked_load_typed
    split
    · simp only [aU8VecRefTyped, aU8Wrap]; split <;> omega
    · decide
  unfold smtp_checked_smtp_reply_size_typed
  dsimp only
  rw [Int.fmod_eq_emod_of_nonneg st (show (0 : Int) ≤ 100 by decide)]
  by_cases a : 200 ≤ st ∧ st ≤ 599 ∧ st % 100 < 60
  · rw [dite_eq_right (by simp only [smtp_checked_between_typed, Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega)]
    by_cases c : (text.length : Int) > 506
    · rw [dite_eq_left (by exact c)]; omega
    · rw [dite_eq_right (by exact c)]
      obtain ⟨lo, hi, all, stop⟩ := span_bounds text 0 256 506 (by decide)
      constructor
      · intro ok
        have full := (positive (by decide) ok).1
        refine ⟨a.1, a.2.1, a.2.2, by omega, fun i x y => ?_⟩
        have := (text_class _ _ (by decide)).mp (all i x (by rw [full]; exact y))
        have := byte i
        unfold Text at *; omega
      · intro ⟨_, _, _, _, txt⟩
        have full : smtp_checked_span_typed text 0 256 506 (by decide) = aU8VecLenTyped text := by
          have out : smtp_checked_in_p_typed (oct text text.length) 256 = false := by
            rw [oct, smtp_checked_load_typed, dite_eq_right (by simp [aU8VecLenTyped])]; decide
          have good : ∀ i, 0 ≤ i → i < (text.length : Int) → smtp_checked_in_p_typed (oct text i) 256 = true :=
            fun i x y => (text_class _ _ (by decide)).mpr ((txt i x y).imp id .inl)
          show _ = (text.length : Int)
          apply Int.le_antisymm
          · apply Int.not_lt.mp; intro x
            have := all _ (by omega) x
            rw [out] at this; cases this
          · apply Int.not_lt.mp; intro x
            have := good _ lo x
            rw [stop (by omega)] at this; cases this
        rw [dite_eq_left full]
        have : 0 ≤ aU8VecLenTyped text := Int.natCast_nonneg _
        omega
  · rw [dite_eq_left (by simp only [smtp_checked_between_typed, Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega)]
    omega

theorem reply_image (st p : Int) (text d : List Int) (last : Bool) :
    let n := smtp_checked_smtp_reply_size_typed st text
    let image := [48 + st / 100, 48 + st % 100 / 10, 48 + st % 10, if last then 32 else 45] ++ bytes text ++ [13,10]
    smtp_checked_smtp_encode_reply_into_typed st text last d p = written d p n image ∧
    smtp_checked_smtp_encode_reply_typed st text last = built n image := by
  dsimp only
  have size : 0 < smtp_checked_smtp_reply_size_typed st text →
      200 ≤ st ∧ st ≤ 599 ∧ smtp_checked_smtp_reply_size_typed st text = text.length + 6 := by
    unfold smtp_checked_smtp_reply_size_typed
    dsimp only
    by_cases a : (!(smtp_checked_between_typed st 200 599 && decide (Int.fmod st 100 < 60))) = true
    · rw [dite_eq_left a]; omega
    rw [dite_eq_right a]
    simp only [Bool.not_eq_true, Bool.not_eq_false', Bool.and_eq_true, smtp_checked_between_typed, decide_eq_true_eq] at a
    by_cases b : aU8VecLenTyped text > 506
    · rw [dite_eq_left b]; omega
    rw [dite_eq_right b]
    exact fun x => ⟨a.1.1, a.1.2, (positive (by decide) x).2⟩
  refine into_built (enc := smtp_checked_smtp_encode_reply_into_typed st text last) (fun x => by rw [(size x).2.2]; simp [bytes]; omega)
    (fun d q c1 c2 => ?_) (fun d p no => ?_) d p
  · obtain ⟨lo, hi, n⟩ := size c1
    unfold smtp_checked_smtp_encode_reply_into_typed
    simp only [Int.fdiv_eq_ediv_of_nonneg _ (show (0 : Int) ≤ 100 by decide), Int.fdiv_eq_ediv_of_nonneg _ (show (0 : Int) ≤ 10 by decide),
      Int.fmod_eq_emod_of_nonneg _ (show (0 : Int) ≤ 100 by decide), Int.fmod_eq_emod_of_nonneg _ (show (0 : Int) ≤ 10 by decide)]
    rw [dite_eq_left ((fits_iff ..).mpr ⟨c1, by omega, c2⟩)]
    have v := put_place d [] q (48 + st / 100) (by simp; omega) (by omega) (by omega) q (by simp)
    rw [place_nil] at v
    have sep : (if _h : last = true then (32 : Int) else 45) = if last then 32 else 45 := by cases last <;> rfl
    rw [v, sep, put_place _ _ _ _ (by simp; omega) (by omega) (by omega) _ (by simp), put_place _ _ _ _ (by simp; omega) (by omega) (by omega) _ (by simp),
      put_place _ _ _ _ (by simp; omega) (by split <;> decide) (by split <;> decide) _ (by simp),
      copy_all _ _ _ _ _ (aU8VecLenTyped text) (by simp) rfl (by simp; omega),
      crlf_place _ _ _ _ (by simp [bytes, aU8VecLenTyped]; omega) (by simp [bytes]; omega)]
    simp
  · unfold smtp_checked_smtp_encode_reply_into_typed
    dsimp only
    rw [no]; rfl

-- RFC 5321 section 4.5.2 on octets: double a dot that opens a line. `start` says whether one opens here.
def stuffed (start : Bool) : List Int → List Int
  | [] => []
  | c :: cs => (if start = true ∧ c = 46 then [46] else []) ++ c :: stuffed (decide (c = 10)) cs

-- The receiver's inverse: drop a dot that opens a line.
def unstuffed (start : Bool) : List Int → List Int
  | [] => []
  | c :: cs => if start = true ∧ c = 46 then unstuffed false cs else c :: unstuffed (decide (c = 10)) cs

private theorem unstuff_stuffed (start : Bool) (xs : List Int) : unstuffed start (stuffed start xs) = xs := by
  induction xs generalizing start with
  | nil => rfl
  | cons c cs ih =>
    by_cases h : start = true ∧ c = 46
    · obtain ⟨rfl, rfl⟩ := h
      simp [stuffed, unstuffed, ih]
    · simp only [stuffed, h, ite_false, List.nil_append, unstuffed, ih]

private theorem stuff_place (b d xs : List Int) (p i n : Nat) (q : Int) (start : Bool) (hq : q = p + xs.length) (hb : i + n = b.length)
    (h : p + xs.length + (stuffed start (bytes (b.drop i))).length ≤ d.length) (hn : (n : Int) ≥ 0) :
    smtp_checked_stuff_typed b (place d p xs) q i start n hn = place d p (xs ++ stuffed start (bytes (b.drop i))) := by
  induction n generalizing xs i q start with
  | zero =>
    rw [smtp_checked_stuff_typed, dite_eq_left (by decide), List.drop_eq_nil_of_le (by omega)]; simp [bytes, stuffed]
  | succ n ih =>
    have cell : bytes (b.drop i) = aU8Wrap b[i] :: bytes (b.drop (i + 1)) := by
      rw [List.drop_eq_getElem_cons (show i < b.length by omega)]; rfl
    rw [cell] at h ⊢
    have wrap : 0 ≤ aU8Wrap b[i] ∧ aU8Wrap b[i] ≤ 255 := by simp only [aU8Wrap]; omega
    rw [smtp_checked_stuff_typed, dite_eq_right (by omega), load_index b i (by omega)]
    generalize aU8Wrap b[i] = c at *
    simp only [show ((n + 1 : Nat) : Int) - 1 = n by omega, show (i : Int) + 1 = ((i + 1 : Nat) : Int) by omega]
    by_cases dot : start = true ∧ c = 46
    · obtain ⟨rfl, rfl⟩ := dot
      simp only [stuffed, List.length_append, List.length_cons, List.length_nil, and_self, ite_true, show decide ((46 : Int) = 10) = false from rfl] at h
      simp only [decide_true, Bool.and_self, ↓reduceDIte]
      rw [put_place _ _ _ _ (by omega) (by decide) (by decide) _ hq, put_place _ _ _ _ (by simp; omega) (by decide) (by decide) _ (by simp; omega),
        ih _ (i + 1) _ _ (by simp; omega) (by omega) (by simp; omega)]
      simp [stuffed]
    · have nd : (start && decide (c = 46)) = false := by
        cases start <;> simp_all
      simp only [stuffed, dot, ite_false, List.nil_append, List.length_cons] at h
      simp only [nd, Bool.false_eq_true, ↓reduceDIte]
      rw [put_place _ _ _ _ (by omega) wrap.1 wrap.2 _ hq, ih _ (i + 1) _ _ (by simp; omega) (by omega) (by simp; omega)]
      simp [stuffed, dot]

-- A message as its lines, each without its CR LF, and the lines as they are sent.
def wire (ls : List (List Int)) : List Int := (ls.map (· ++ [13,10])).flatten

private theorem stuffed_line (l rest : List Int) (nolf : ∀ x ∈ l, x ≠ 10) :
    stuffed true ((l ++ [13,10]) ++ rest) = ((if l.head? = some 46 then 46 :: l else l) ++ [13,10]) ++ stuffed true rest := by
  have tail (l : List Int) (nolf : ∀ x ∈ l, x ≠ 10) : stuffed false ((l ++ [13,10]) ++ rest) = (l ++ [13,10]) ++ stuffed true rest := by
    induction l with
    | nil => simp [stuffed]
    | cons c cs ih =>
      have := nolf c (by simp)
      simp only [List.cons_append, stuffed, Bool.false_eq_true, false_and, ite_false, List.nil_append, decide_eq_false this]
      rw [← ih fun x hx => nolf x (by simp [hx])]
  cases l with
  | nil => simp [stuffed]
  | cons c cs =>
    have n0 := nolf c (by simp)
    have t := tail cs fun x hx => nolf x (by simp [hx])
    simp only [List.cons_append, stuffed, decide_eq_false n0, List.head?_cons, Option.some.injEq, true_and]
    simp only [List.cons_append, List.append_assoc] at t ⊢
    rw [t]
    split <;> simp

private theorem line_split (b : List Int) (i q : Nat) (iq : i ≤ q) (hq : q + 2 ≤ b.length)
    (cr : oct b q = 13) (lf : oct b ((q : Int) + 1) = 10) :
    bytes (b.drop i) = (bytes ((b.drop i).take (q - i)) ++ [13,10]) ++ bytes (b.drop (q + 2)) := by
  have c1 : aU8Wrap b[q] = 13 := by rw [← load_index b q (by omega)]; exact cr
  have c2 : aU8Wrap b[q + 1] = 10 := by rw [← load_index b (q + 1) (by omega)]; exact lf
  have s : b.drop i = (b.drop i).take (q - i) ++ b[q] :: b[q + 1] :: b.drop (q + 2) := by
    conv => lhs; rw [← List.take_append_drop (q - i) (b.drop i)]
    rw [List.drop_drop, show i + (q - i) = q by omega, List.drop_eq_getElem_cons (show q < b.length by omega),
      List.drop_eq_getElem_cons (show q + 1 < b.length by omega)]
  conv => lhs; rw [s]
  simp only [bytes, List.map_append, List.map_cons, c1, c2, List.append_assoc, List.cons_append, List.nil_append]

private theorem segment_text (b : List Int) (i q : Nat) (hq : q ≤ b.length) (txt : ∀ j : Int, i ≤ j → j < q → Text 127 (oct b j)) :
    ∀ x ∈ bytes ((b.drop i).take (q - i)), Text 127 x := by
  intro x hx
  simp only [bytes, List.mem_map] at hx
  obtain ⟨y, hy, rfl⟩ := hx
  obtain ⟨j, hj, rfl⟩ := List.mem_iff_getElem.mp hy
  simp only [List.length_take, List.length_drop] at hj
  have := txt ((i + j : Nat) : Int) (by omega) (by omega)
  rw [oct, load_index b (i + j) (by omega)] at this
  simpa using this

private theorem segment_head (b : List Int) (i q : Nat) (iq : i ≤ q) (hq : q < b.length) (cr : oct b q = 13) :
    (bytes ((b.drop i).take (q - i))).head? = some 46 ↔ oct b i = 46 := by
  by_cases e : i = q
  · subst e; simp [bytes, cr]
  · rw [List.drop_eq_getElem_cons (show i < b.length by omega), show q - i = (q - i - 1) + 1 by omega, List.take_succ_cons]
    rw [oct, load_index b i (by omega)]
    simp [bytes]

-- A size is granted only to a message of strict lines, and is then the length of the dot-stuffed image.
theorem body_size_sound (b : List Int) (i total : Int) (n : Nat) (h : (n : Int) ≥ 0) (lo : 0 ≤ i) (hi : i ≤ b.length) (pos : 0 ≤ total)
    (ok : 0 < smtp_checked_body_size_typed b i b.length total n h) :
    ∃ ls, bytes (b.drop i.toNat) = wire ls ∧ (∀ l ∈ ls, l.length ≤ 998 ∧ ∀ x ∈ l, Text 127 x) ∧
      smtp_checked_body_size_typed b i b.length total n h = total + 3 + (stuffed true (bytes (b.drop i.toNat))).length := by
  have fin (i : Int) (e : i ≥ b.length) (total : Int) : ∃ ls, bytes (b.drop i.toNat) = wire ls ∧ (∀ l ∈ ls, l.length ≤ 998 ∧ ∀ x ∈ l, Text 127 x) ∧
      total + 3 = total + 3 + (stuffed true (bytes (b.drop i.toNat))).length := by
    rw [List.drop_eq_nil_of_le (by omega)]
    exact ⟨[], rfl, by simp, by simp [bytes, stuffed]⟩
  induction n generalizing i total with
  | zero =>
    rw [smtp_checked_body_size_typed] at ok ⊢
    by_cases e : i ≥ b.length
    · rw [dite_eq_left e]; exact fin i e total
    · rw [dite_eq_right e, dite_eq_left (by decide)] at ok; omega
  | succ n ih =>
    rw [smtp_checked_body_size_typed] at ok ⊢
    generalize hq : smtp_checked_line_typed b i b.length 1000 127 = q at ok ⊢
    by_cases e : i ≥ b.length
    · rw [dite_eq_left e]; exact fin i e total
    rw [dite_eq_right e, dite_eq_right (by omega)] at ok ⊢
    by_cases neg : q < 0
    · rw [dite_eq_left neg] at ok; omega
    rw [dite_eq_right neg] at ok ⊢
    simp only [show ((n + 1 : Nat) : Int) - 1 = n by omega] at ok ⊢
    obtain ⟨iq, qe, cap, txt, cr, lf⟩ := (line_exact _ _ _ _ _ _ (by decide) (by omega)).mp hq
    have grow : 0 ≤ total + (q + 2 - if _h : smtp_checked_load_typed b i = 46 then i - 1 else i) := by split <;> omega
    obtain ⟨ls, w, all, size⟩ := ih (q + 2) _ (by omega) (by omega) (by omega) grow ok
    obtain ⟨i, rfl⟩ : ∃ k : Nat, i = k := ⟨i.toNat, by omega⟩
    obtain ⟨q, rfl⟩ : ∃ k : Nat, q = k := ⟨q.toNat, by omega⟩
    simp only [show ((q : Int) + 2).toNat = q + 2 by omega, Int.toNat_natCast] at w size ⊢
    have split := line_split b i q (by omega) (by omega) cr lf
    have text := segment_text b i q (by omega) txt
    have head := segment_head b i q (by omega) (by omega) cr
    have len : (bytes ((b.drop i).take (q - i))).length = q - i := by simp [bytes]; omega
    refine ⟨bytes ((b.drop i).take (q - i)) :: ls, by rw [split, w]; simp [wire], ?_, ?_⟩
    · intro l hl
      rcases List.mem_cons.mp hl with rfl | hl
      · exact ⟨by omega, text⟩
      · exact all l hl
    · rw [size, split, stuffed_line _ _ fun x hx => by have := text x hx; unfold Text at this; omega]
      simp only [List.length_append, List.length_cons, List.length_nil]
      unfold oct at head
      by_cases d : smtp_checked_load_typed b i = 46
      · rw [dite_eq_left d, ite_eq_left (head.mpr d)]; simp only [List.length_cons, len]; omega
      · rw [dite_eq_right d, ite_eq_right (fun x => d (head.mp x))]; simp only [len]; omega

private theorem oct_at (pre post : List Int) (x i : Int) (hi : i = pre.length) (hx : 0 ≤ x ∧ x ≤ 255) : oct (pre ++ x :: post) i = x := by
  subst hi
  rw [oct, load_index _ pre.length (by simp)]
  simp only [List.getElem_append_right (Nat.le_refl _), Nat.sub_self, List.getElem_cons_zero, aU8Wrap]
  exact Int.emod_eq_of_lt hx.1 (by omega)

private theorem line_accept (pre l post : List Int) (s e : Int) (hs : s = pre.length) (he : s + l.length + 2 ≤ e) (len : l.length ≤ 998)
    (txt : ∀ x ∈ l, Text 127 x ∧ 0 ≤ x ∧ x ≤ 255) :
    smtp_checked_line_typed (pre ++ (l ++ 13 :: 10 :: post)) s e 1000 127 = s + l.length := by
  refine (line_exact _ _ _ _ _ _ (by decide) (by omega)).mpr ⟨by omega, by omega, by omega, fun i lo hi => ?_, ?_, ?_⟩
  · obtain ⟨j, rfl⟩ : ∃ j : Nat, i = s + j := ⟨(i - s).toNat, by omega⟩
    have hj : j < l.length := by omega
    have t := txt l[j] (List.getElem_mem hj)
    have d : l.take j ++ l[j] :: l.drop (j + 1) = l := by rw [← List.drop_eq_getElem_cons hj, List.take_append_drop]
    have cut : pre ++ (l ++ 13 :: 10 :: post) = (pre ++ l.take j) ++ l[j] :: (l.drop (j + 1) ++ 13 :: 10 :: post) := by
      rw [show (pre ++ l.take j) ++ l[j] :: (l.drop (j + 1) ++ 13 :: 10 :: post) = pre ++ ((l.take j ++ l[j] :: l.drop (j + 1)) ++ 13 :: 10 :: post)
        by simp only [List.append_assoc, List.cons_append], d]
    rw [cut, oct_at _ _ _ _ (by simp; omega) t.2]
    exact t.1
  · rw [← List.append_assoc, oct_at _ _ _ _ (by simp; omega) (by decide)]
  · rw [show pre ++ (l ++ 13 :: 10 :: post) = (pre ++ l ++ [13]) ++ 10 :: post by simp, oct_at _ _ _ _ (by simp; omega) (by decide)]

private theorem step_accept (pre l post : List Int) (e lim limit r k u g v c n s : Int) (he : pre.length + (l.length : Int) + 3 ≤ e)
    (len : l.length ≤ 998) (txt : ∀ x ∈ l, Text 127 x ∧ 0 ≤ x ∧ x ≤ 255) (hl : 1000 ≤ lim) (cap : c + l.length + 2 ≤ limit) :
    let sent := if l.head? = some 46 then 46 :: l else l
    smtp_checked_body_step_typed (pre ++ (sent ++ 13 :: 10 :: post)) pre.length e lim limit [r,k,u,g,v,c,n,s] =
      [pre.length + (sent.length : Int) + 2,k,u,0,v,c + l.length + 2,n + 1,s] := by
  dsimp only
  have l1000 : (if _h : lim < 1000 then lim else 1000) = 1000 := by split <;> omega
  by_cases dot : l.head? = some 46
  · rw [ite_eq_left dot]
    have shape : pre ++ (46 :: l ++ 13 :: 10 :: post) = (pre ++ [46]) ++ (l ++ 13 :: 10 :: post) := by simp
    obtain ⟨m, rfl⟩ : ∃ m, l = 46 :: m := by
      cases l with | nil => simp at dot | cons a m => exact ⟨m, by simp at dot; rw [dot]⟩
    have at0 : smtp_checked_load_typed (pre ++ (46 :: (46 :: m) ++ 13 :: 10 :: post)) pre.length = 46 := oct_at pre _ 46 _ rfl (by decide)
    have at1 : smtp_checked_load_typed (pre ++ (46 :: (46 :: m) ++ 13 :: 10 :: post)) (pre.length + 1) = 46 := by
      rw [shape]; exact oct_at (pre ++ [46]) _ 46 _ (by simp) (by decide)
    have q := line_accept (pre ++ [46]) (46 :: m) post (pre.length + 1) e (by simp) (by omega) len txt
    rw [← shape] at q
    have ct : smtp_checked_content_typed (pre ++ (46 :: (46 :: m) ++ 13 :: 10 :: post)) pre.length = pre.length + 1 := dite_eq_left at0
    have bl : smtp_checked_body_line_typed (pre ++ (46 :: (46 :: m) ++ 13 :: 10 :: post)) pre.length e lim = pre.length + 1 + ((46 :: m).length : Int) := by
      simp only [smtp_checked_body_line_typed, l1000, ct, q, at1, decide_true, Bool.not_true, dite_eq_ite, ite_self, Bool.false_eq_true, ite_false]
    simp only [List.length_cons, Int.natCast_add, Int.natCast_one] at *
    simp only [smtp_checked_body_step_typed, bl, ct, fields, stores]
    rw [dite_eq_right (by omega), dite_eq_right (by simp; omega), dite_eq_right (by omega)]
    simp only [List.cons.injEq, true_and, and_true]
    omega
  · rw [ite_eq_right dot]
    have at0 : smtp_checked_load_typed (pre ++ (l ++ 13 :: 10 :: post)) pre.length ≠ 46 := by
      cases l with
      | nil => rw [show smtp_checked_load_typed (pre ++ ([] ++ 13 :: 10 :: post)) pre.length = 13 from oct_at pre _ 13 _ rfl (by decide)]; decide
      | cons a m =>
        rw [show smtp_checked_load_typed (pre ++ (a :: m ++ 13 :: 10 :: post)) pre.length = a from oct_at pre _ a _ rfl (txt a (by simp)).2]
        simpa using dot
    have q := line_accept pre l post pre.length e rfl (by omega) len txt
    have ct : smtp_checked_content_typed (pre ++ (l ++ 13 :: 10 :: post)) pre.length = pre.length := dite_eq_right at0
    have bl : smtp_checked_body_line_typed (pre ++ (l ++ 13 :: 10 :: post)) pre.length e lim = pre.length + (l.length : Int) := by
      simp only [smtp_checked_body_line_typed, l1000, ct, q]
      rw [dite_eq_right (show ¬ ((pre.length : Int) > pre.length) by omega)]; rfl
    simp only [smtp_checked_body_step_typed, bl, ct, fields, stores]
    rw [dite_eq_right (by omega), dite_eq_right (by simp), dite_eq_right (by omega)]
    simp only [List.cons.injEq, true_and, and_true]
    omega

private theorem data_size (b : List Int) (ok : 0 < smtp_checked_smtp_data_body_size_typed b) :
    ∃ ls, bytes b = wire ls ∧ (∀ l ∈ ls, l.length ≤ 998 ∧ ∀ x ∈ l, Text 127 x ∧ 0 ≤ x ∧ x ≤ 255) ∧
      smtp_checked_smtp_data_body_size_typed b = (stuffed true (bytes b)).length + 3 := by
  obtain ⟨ls, w, good, size⟩ := body_size_sound b 0 0 b.length (by omega) (by decide) (by omega) (by decide) ok
  simp only [show (0 : Int).toNat = 0 from rfl, List.drop_zero] at w size
  refine ⟨ls, w, fun l hl => ⟨(good l hl).1, fun x hx => ⟨(good l hl).2 x hx, ?_⟩⟩, by
    rw [show smtp_checked_smtp_data_body_size_typed b = smtp_checked_body_size_typed b 0 b.length 0 b.length (by omega) from rfl, size]; omega⟩
  have : x ∈ bytes b := by rw [w]; exact List.mem_flatten.mpr ⟨l ++ [13,10], List.mem_map.mpr ⟨l, hl, rfl⟩, by simp [hx]⟩
  obtain ⟨y, _, rfl⟩ := List.mem_map.mp this
  simp only [aU8Wrap]; omega

-- The emitted body is the dot-stuffed message and the final dot line; removing the dots restores the message.
theorem data_body_image (b d : List Int) (p : Int) :
    let n := smtp_checked_smtp_data_body_size_typed b
    let image := stuffed true (bytes b) ++ [46,13,10]
    smtp_checked_smtp_encode_data_body_into_typed b d p = written d p n image ∧
    smtp_checked_smtp_encode_data_body_typed b = built n image ∧ unstuffed true (stuffed true (bytes b)) = bytes b := by
  dsimp only
  have size : 0 < smtp_checked_smtp_data_body_size_typed b →
      smtp_checked_smtp_data_body_size_typed b = (stuffed true (bytes b)).length + 3 := fun x => (data_size b x).choose_spec.2.2
  have both := into_built (enc := smtp_checked_smtp_encode_data_body_into_typed b) (n := smtp_checked_smtp_data_body_size_typed b)
    (xs := stuffed true (bytes b) ++ [46,13,10]) (fun x => by rw [size x]; simp) (fun d q c1 c2 => ?_) (fun d p no => ?_) d p
  · exact ⟨both.1, both.2, unstuff_stuffed true _⟩
  · have n := size c1
    unfold smtp_checked_smtp_encode_data_body_into_typed
    rw [dite_eq_left ((fits_iff ..).mpr ⟨c1, by omega, c2⟩)]
    have v := stuff_place b d [] q 0 b.length q true (by simp) (by omega) (by simp only [List.length_nil, List.drop_zero]; omega) (by omega)
    rw [place_nil, List.drop_zero, List.nil_append] at v
    simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]
    simp only [Int.natCast_zero] at v
    rw [v, put_place _ _ _ _ (by omega) (by decide) (by decide) _ (by omega),
      crlf_place _ _ _ _ (by simp only [List.length_append, List.length_cons, List.length_nil]; omega) (by simp; omega)]
    simp
  · unfold smtp_checked_smtp_encode_data_body_into_typed
    dsimp only
    rw [no]; rfl

-- The strict body validator accepts the encoder's output, ends exactly behind it and recovers the message size and line count.
theorem data_round_trip (b d : List Int) (p lim limit r k u g v c n s : Int) (left : Nat) (h : (left : Int) ≥ 0)
    (ok : 0 < smtp_checked_smtp_data_body_size_typed b) (lo : 0 ≤ p) (space : smtp_checked_smtp_data_body_size_typed b ≤ d.length - p)
    (hl : 1000 ≤ lim) (cap : c + b.length ≤ limit) (steps : b.length < left) :
    let e := p + smtp_checked_smtp_data_body_size_typed b
    smtp_checked_body_typed (smtp_checked_smtp_encode_data_body_into_typed b d p) p e lim limit [r,k,u,g,v,c,n,s] left h =
      [e,k,u,5,v,c + b.length,n + ((bytes b).count 10 : Nat),s] := by
  have accept (ls : List (List Int)) (pre post : List Int) (p e r g c n : Int) (left : Nat) (h : (left : Int) ≥ 0) (hp : p = pre.length)
      (he : e = p + (stuffed true (wire ls)).length + 3) (cap : c + (wire ls).length ≤ limit)
      (good : ∀ l ∈ ls, l.length ≤ 998 ∧ ∀ x ∈ l, Text 127 x ∧ 0 ≤ x ∧ x ≤ 255) (steps : ls.length < left) :
      smtp_checked_body_typed (pre ++ (stuffed true (wire ls) ++ 46 :: 13 :: 10 :: post)) p e lim limit [r,k,u,g,v,c,n,s] left h =
        [e,k,u,5,v,c + (wire ls).length,n + ls.length,s] := by
    induction ls generalizing pre p r g c n left with
    | nil =>
      simp only [wire, List.map_nil, List.flatten_nil, stuffed, List.nil_append, List.length_nil] at *
      subst hp
      rw [smtp_checked_body_typed, dite_eq_right (by omega)]
      have l1000 : (if _h : lim < 1000 then lim else 1000) = 1000 := by split <;> omega
      have ct : smtp_checked_content_typed (pre ++ 46 :: 13 :: 10 :: post) pre.length = pre.length + 1 := dite_eq_left (oct_at pre _ 46 _ rfl (by decide))
      have q := line_accept (pre ++ [46]) [] post (pre.length + 1) e (by simp) (by simp; omega) (by simp) (by simp)
      simp only [List.nil_append, List.append_assoc, List.cons_append, List.length_nil, Int.natCast_zero, Int.add_zero] at q
      have bl : smtp_checked_body_line_typed (pre ++ 46 :: 13 :: 10 :: post) pre.length e lim = pre.length + 1 := by
        simp only [smtp_checked_body_line_typed, l1000, ct, q]
        rw [dite_eq_right]
        rw [dite_eq_left (by omega), dite_eq_right (by omega)]; decide
      have st : smtp_checked_body_step_typed (pre ++ 46 :: 13 :: 10 :: post) pre.length e lim limit [r,k,u,g,v,c,n,s] = [e,k,u,5,v,c,n,s] := by
        simp only [smtp_checked_body_step_typed, bl, ct, fields, stores]
        rw [dite_eq_right (by omega), dite_eq_left (by simp; omega)]
        simp only [List.cons.injEq, true_and, and_true]; omega
      simp only [st, fields]
      rw [dite_eq_right (by omega)]
      simp
    | cons l ls ih =>
      obtain ⟨left, rfl⟩ : ∃ m, left = m + 1 := ⟨left - 1, by omega⟩
      have gl := good l (by simp)
      have nolf : ∀ x ∈ l, x ≠ 10 := fun x hx => by have := (gl.2 x hx).1; unfold Text at this; omega
      have w : wire (l :: ls) = (l ++ [13,10]) ++ wire ls := by simp [wire]
      rw [w, stuffed_line _ _ nolf] at he ⊢
      rw [w] at cap
      generalize hs : (if l.head? = some 46 then 46 :: l else l) = sent at he ⊢
      simp only [List.length_append, List.length_cons, List.length_nil] at he cap steps ⊢
      subst hp
      have st := step_accept pre l (stuffed true (wire ls) ++ 46 :: 13 :: 10 :: post) e lim limit r k u g v c n s
        (by have : l.length ≤ sent.length := by rw [← hs]; split <;> simp
            omega) gl.1 gl.2 hl (by omega)
      dsimp only at st
      rw [hs] at st
      rw [smtp_checked_body_typed, dite_eq_right (by omega)]
      rw [show pre ++ (sent ++ [13,10] ++ stuffed true (wire ls) ++ 46 :: 13 :: 10 :: post) =
        pre ++ (sent ++ 13 :: 10 :: (stuffed true (wire ls) ++ 46 :: 13 :: 10 :: post)) by simp]
      simp only [st, fields]
      rw [dite_eq_right (by omega), dite_eq_right (by decide)]
      simp only [show ((left + 1 : Nat) : Int) - 1 = left by omega]
      have next := ih (pre ++ sent ++ [13,10]) (pre.length + (sent.length : Int) + 2) (pre.length + (sent.length : Int) + 2) 0
        (c + l.length + 2) (n + 1) left (by omega) (by simp; omega) (by omega) (by omega) (fun x hx => good x (by simp [hx])) (by omega)
      simp only [List.append_assoc, List.cons_append, List.nil_append] at next ⊢
      rw [next]
      simp only [List.cons.injEq, true_and, and_true]
      omega
  dsimp only
  obtain ⟨ls, w, good, size⟩ := data_size b ok
  have len : (wire ls).length = b.length := by rw [← w]; simp [bytes]
  have lines (ls : List (List Int)) (good : ∀ l ∈ ls, ∀ x ∈ l, Text 127 x) : (wire ls).count 10 = ls.length ∧ ls.length ≤ (wire ls).length := by
    induction ls with
    | nil => exact ⟨rfl, Nat.zero_le _⟩
    | cons l ls ih =>
      obtain ⟨x, y⟩ := ih fun l hl => good l (by simp [hl])
      have z : l.count 10 = 0 := List.count_eq_zero.mpr fun hx => by have := good l (by simp) 10 hx; unfold Text at this; omega
      rw [show wire (l :: ls) = (l ++ [13,10]) ++ wire ls by simp [wire]]
      simp only [List.count_append, List.length_append, x, z, List.length_cons, List.length_nil]
      exact ⟨by simp [Nat.add_comm], by omega⟩
  obtain ⟨c1, c2⟩ := lines ls fun l hl x hx => ((good l hl).2 x hx).1
  rw [(data_body_image b d p).1, written, ite_eq_left ⟨ok, lo, space⟩, w, c1, place]
  have := accept ls (d.take p.toNat) (d.drop (p.toNat + (stuffed true (wire ls) ++ [46,13,10]).length)) p
    (p + smtp_checked_smtp_data_body_size_typed b) r g c n left h (by simp; omega) (by rw [size, w]; omega) (by omega) good (by omega)
  simp only [List.append_assoc, List.cons_append, List.nil_append, len] at this ⊢
  exact this

-- The complete RFC 5321 atext set.
theorem atext_table (c : Int) (wide : Bool) : smtp_checked_atext_p_typed c wide = true ↔
    (wide = true ∧ 128 ≤ c) ∨ (33 ≤ c ∧ c ≤ 126 ∧ c ∉ [34,40,41,44,46,58,59,60,62,64,91,92,93]) := by
  unfold smtp_checked_atext_p_typed
  cases wide <;> simp <;> omega

-- An accepted local part ends at the first at sign, stays within 64 octets and is a dot-separated list of nonempty atoms.
theorem local_part_sound (b : List Int) (p : Int) (wide : Bool) (a : Int) (h : smtp_checked_local_end_typed b p true wide 65 = a) (ha : 0 ≤ a) :
    p < a ∧ a ≤ p + 64 ∧ oct b a = 64 ∧ oct b (a - 1) ≠ 46 ∧
    ∀ i, p ≤ i → i < a → oct b i = 46 ∧ p < i ∧ oct b (i - 1) ≠ 46 ∨ smtp_checked_atext_p_typed (oct b i) wide = true := by
  have run (n : Nat) (hn : (n : Int) ≥ 0) (dot : Bool) (p : Int) (h : smtp_checked_local_end_typed b p dot wide n hn = a) :
      p ≤ a ∧ a < p + n ∧ oct b a = 64 ∧ (dot = true → p < a) ∧ (p < a → oct b (a - 1) ≠ 46) ∧
      ∀ i, p ≤ i → i < a → oct b i = 46 ∧ (i = p → dot = false) ∧ (p < i → oct b (i - 1) ≠ 46) ∨ smtp_checked_atext_p_typed (oct b i) wide = true := by
    induction n generalizing p dot with
    | zero => rw [smtp_checked_local_end_typed, dite_eq_left (by decide)] at h; omega
    | succ n ih =>
      rw [smtp_checked_local_end_typed] at h
      simp only [show smtp_checked_load_typed b p = oct b p from rfl, show ((n + 1 : Nat) : Int) - 1 = n by omega] at h
      rw [dite_eq_right (by omega)] at h
      by_cases h1 : oct b p = 64
      · rw [dite_eq_left h1] at h
        cases dot with
        | true => simp only [↓reduceDIte] at h; omega
        | false =>
          simp only [Bool.false_eq_true, ↓reduceDIte] at h
          subst h
          exact ⟨by omega, by omega, h1, by simp, by omega, by omega⟩
      rw [dite_eq_right h1] at h
      by_cases h2 : (dot && decide (oct b p = 46)) = true
      · rw [dite_eq_left h2] at h; omega
      rw [dite_eq_right h2] at h
      by_cases h3 : (if _h : oct b p = 46 then true else smtp_checked_atext_p_typed (oct b p) wide) = true
      · rw [dite_eq_left h3] at h
        obtain ⟨a1, a2, a3, a4, a5, a6⟩ := ih (by omega) _ _ h
        have pa : p < a := by
          by_cases e : p = a
          · subst e; exact absurd a3 h1
          · omega
        refine ⟨by omega, by omega, a3, fun _ => pa, fun _ => ?_, fun i lo hi => ?_⟩
        · by_cases e : p + 1 < a
          · exact a5 e
          · rw [show a - 1 = p by omega]
            intro x
            have := a4 (by simp [x]); omega
        · by_cases e : i = p
          · subst e
            by_cases x : oct b i = 46
            · exact .inl ⟨x, fun _ => by simpa [x] using h2, by omega⟩
            · rw [dite_eq_right x] at h3; exact .inr h3
          · rcases a6 i (by omega) hi with ⟨x, y, z⟩ | x
            · refine .inl ⟨x, by omega, fun _ => ?_⟩
              by_cases f : i = p + 1
              · subst f; rw [Int.add_sub_cancel]; simpa using y rfl
              · exact z (by omega)
            · exact .inr x
      · rw [dite_eq_right h3] at h; omega
  obtain ⟨a1, a2, a3, a4, a5, a6⟩ := run 65 (by decide) true p h
  refine ⟨a4 rfl, by omega, a3, a5 (a4 rfl), fun i lo hi => ?_⟩
  rcases a6 i lo hi with ⟨x, y, z⟩ | x
  · have : i ≠ p := fun e => by simp at y; exact y e
    exact .inl ⟨x, by omega, z (by omega)⟩
  · exact .inr x

-- An accepted path is one bracketed run without space, control or a second right angle; a recipient is never empty.
theorem path_sound (b : List Int) (p z : Int) (sender wide : Bool) (h : smtp_checked_path_typed b p sender wide = z) (hz : 0 ≤ z) :
    p + 2 ≤ z ∧ z ≤ p + 256 ∧ oct b p = 60 ∧ oct b (z - 1) = 62 ∧ (∀ i, p < i → i < z - 1 → 32 < oct b i ∧ oct b i ≠ 62) ∧
    (sender = false → p + 2 < z) := by
  unfold smtp_checked_path_typed at h
  obtain ⟨lo, hi, all, _⟩ := span_bounds b (p + 1) 62 254 (by decide)
  have mail (x : Int) (m : smtp_checked_mailbox_p_typed b (p + 1) x wide = true) : p + 1 < x := by
    unfold smtp_checked_mailbox_p_typed at m
    dsimp only at m
    by_cases a0 : smtp_checked_local_end_typed b (p + 1) true wide 65 ≥ 0
    · rw [dite_eq_left a0] at m
      have := (local_part_sound b (p + 1) wide _ rfl a0).1
      by_cases az : smtp_checked_local_end_typed b (p + 1) true wide 65 < x
      · omega
      · rw [dite_eq_right az] at m; cases m
    · rw [dite_eq_right a0] at m; cases m
  dsimp only at h
  generalize smtp_checked_span_typed b (p + 1) 62 254 _ = q at *
  obtain ⟨ends, h⟩ := refuse (by decide) hz h
  obtain ⟨body, h⟩ := granted (by decide) hz h
  subst h
  have e1 : oct b p = 60 := by
    apply Decidable.not_not.mp; intro x
    exact ends (by rw [dite_eq_right (show ¬ smtp_checked_load_typed b p = 60 from x)]; rfl)
  have e2 : oct b q = 62 := by
    rw [dite_eq_left (show smtp_checked_load_typed b p = 60 from e1)] at ends
    have : smtp_checked_load_typed b q = 62 := by
      simpa only [Bool.not_eq_true', decide_eq_false_iff_not, Decidable.not_not] using ends
    exact this
  refine ⟨by omega, by omega, e1, by rw [Int.add_sub_cancel]; exact e2, fun i x y => ?_, fun s => ?_⟩
  · have := all i (by omega) (by omega)
    unfold smtp_checked_in_p_typed at this
    simp only [show ¬ ((62 : Int) = 10) by decide, show ¬ ((62 : Int) = 16) by decide, show ¬ ((62 : Int) = 33) by decide, ↓reduceDIte,
      Bool.and_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at this
    exact this
  · subst s
    simp only [Bool.false_eq_true, ↓reduceDIte] at body
    by_cases pm : smtp_checked_postmaster_p_typed b (p + 1) q = true
    · unfold smtp_checked_postmaster_p_typed at pm
      by_cases x : q = p + 1 + 10
      · omega
      · rw [dite_eq_right x] at pm; cases pm
    · rw [dite_eq_right pm] at body
      have := mail q body; omega

-- Label steps, exactly: the length after one more octet, or -1 at a hyphen on an edge or a 64th character.
theorem label_table (c prev run : Int) (wide : Bool) : smtp_checked_label_typed c prev run wide =
    if c = 46 then (if run = 0 ∨ prev = 45 then -1 else 0)
    else if 128 ≤ c ∧ c ≤ 191 then (if wide = true ∧ 0 < run then run else -1)
    else if run < 63 ∧ ((65 ≤ c ∧ c ≤ 90) ∨ (97 ≤ c ∧ c ≤ 122) ∨ (48 ≤ c ∧ c ≤ 57) ∨ (wide = true ∧ 128 ≤ c) ∨ (c = 45 ∧ 0 < run)) then run + 1
    else -1 := by
  unfold smtp_checked_label_typed smtp_checked_alnum_p_typed smtp_checked_letter_typed smtp_checked_between_typed
  cases wide <;> grind (splits := 40)

private theorem label_step (c prev r : Int) (wide : Bool) (h0 : 0 ≤ r) (h : 0 ≤ smtp_checked_label_typed c prev r wide) :
    (c = 46 ↔ smtp_checked_label_typed c prev r wide = 0) ∧ (c = 46 → r ≠ 0 ∧ prev ≠ 45) ∧ (c = 45 → r ≠ 0) ∧
    (c = 46 ∨ c = 45 ∨ (48 ≤ c ∧ c ≤ 57) ∨ (65 ≤ c ∧ c ≤ 90) ∨ (97 ≤ c ∧ c ≤ 122) ∨ (wide = true ∧ 128 ≤ c)) := by
  rw [label_table] at *
  by_cases d : c = 46
  · rw [ite_eq_left d] at *
    by_cases e : r = 0 ∨ prev = 45
    · rw [ite_eq_left e] at h; omega
    · rw [ite_eq_right e]; omega
  rw [ite_eq_right d] at *
  by_cases e : 128 ≤ c ∧ c ≤ 191
  · rw [ite_eq_left e] at *
    by_cases g : wide = true ∧ 0 < r
    · rw [ite_eq_left g]; exact ⟨by omega, by omega, by omega, .inr (.inr (.inr (.inr (.inr ⟨g.1, e.1⟩))))⟩
    · rw [ite_eq_right g] at h; omega
  rw [ite_eq_right e] at *
  split at h
  · rename_i g
    rw [ite_eq_left g]
    exact ⟨by omega, by omega, by omega, by rcases g.2 with x | x | x | x | x <;> simp [x]⟩
  · omega

-- An accepted domain is made of letters, digits, hyphens and dots (or wide octets); no label is empty or has a hyphen at an edge.
theorem domain_sound (b : List Int) (p e : Int) (wide : Bool) (h : smtp_checked_domain_p_typed b p e 0 wide 256 = true) :
    p < e ∧ e ≤ p + 255 ∧ oct b p ≠ 45 ∧ oct b p ≠ 46 ∧ oct b (e - 1) ≠ 45 ∧ oct b (e - 1) ≠ 46 ∧ ∀ i, p ≤ i → i < e →
      (oct b i = 46 ∨ oct b i = 45 ∨ (48 ≤ oct b i ∧ oct b i ≤ 57) ∨ (65 ≤ oct b i ∧ oct b i ≤ 90) ∨ (97 ≤ oct b i ∧ oct b i ≤ 122) ∨
        (wide = true ∧ 128 ≤ oct b i)) ∧
      (p < i → oct b (i - 1) = 46 → oct b i ≠ 46 ∧ oct b i ≠ 45) ∧ (p < i → oct b (i - 1) = 45 → oct b i ≠ 46) := by
  have run (n : Nat) (hn : (n : Int) ≥ 0) (p r : Int) (h : smtp_checked_domain_p_typed b p e r wide n hn = true) :
      0 ≤ r ∧ e < p + n ∧ (r = 0 → p < e) ∧ (p < e → oct b p = 46 → r ≠ 0 ∧ oct b (p - 1) ≠ 45) ∧ (p < e → oct b p = 45 → r ≠ 0) ∧
      (e ≤ p → oct b (p - 1) ≠ 45) ∧ (p < e → oct b (e - 1) ≠ 45 ∧ oct b (e - 1) ≠ 46) ∧
      ∀ i, p ≤ i → i < e → (oct b i = 46 ∨ oct b i = 45 ∨ (48 ≤ oct b i ∧ oct b i ≤ 57) ∨ (65 ≤ oct b i ∧ oct b i ≤ 90) ∨ (97 ≤ oct b i ∧ oct b i ≤ 122) ∨
        (wide = true ∧ 128 ≤ oct b i)) ∧
        (p < i → oct b (i - 1) = 46 → oct b i ≠ 46 ∧ oct b i ≠ 45) ∧ (p < i → oct b (i - 1) = 45 → oct b i ≠ 46) := by
    induction n generalizing p r with
    | zero => rw [smtp_checked_domain_p_typed, dite_eq_left (by decide)] at h; cases h
    | succ n ih =>
      rw [smtp_checked_domain_p_typed, dite_eq_right (by omega)] at h
      by_cases h1 : r < 0
      · rw [dite_eq_left h1] at h; cases h
      rw [dite_eq_right h1] at h
      simp only [show ∀ i, smtp_checked_load_typed b i = oct b i from fun _ => rfl, show ((n + 1 : Nat) : Int) - 1 = n by omega] at h
      by_cases h2 : p ≥ e
      · rw [dite_eq_left h2] at h
        simp only [label_table, ite_true, decide_eq_true_eq] at h
        have : ¬ (r = 0 ∨ oct b (p - 1) = 45) := fun x => by rw [ite_eq_left x] at h; omega
        exact ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega⟩
      rw [dite_eq_right h2] at h
      have key := label_step (oct b p) (oct b (p - 1)) r wide (by omega)
      generalize smtp_checked_label_typed (oct b p) (oct b (p - 1)) r wide = r' at h key
      obtain ⟨a1, a2, a3, a4, a5, a6, a7, a8⟩ := ih (by omega) _ _ h
      rw [Int.add_sub_cancel] at a4 a6
      have key := key a1
      refine ⟨by omega, by omega, fun _ => by omega, fun _ => key.2.1, fun _ => key.2.2.1, by omega, fun _ => ?_, fun i lo hi => ?_⟩
      · by_cases x : p + 1 < e
        · exact a7 x
        · rw [show e - 1 = p by omega]
          exact ⟨a6 (by omega), fun y => by have := a3 (key.1.mp y); omega⟩
      · by_cases x : i = p
        · subst x; exact ⟨key.2.2.2, by omega, by omega⟩
        · obtain ⟨c1, c2, c3⟩ := a8 i (by omega) hi
          refine ⟨c1, fun _ => ?_, fun _ => ?_⟩
          · by_cases y : i = p + 1
            · subst y
              rw [Int.add_sub_cancel]
              exact fun z => ⟨fun w => (a4 hi w).1 (key.1.mp z), fun w => a5 hi w (key.1.mp z)⟩
            · exact c2 (by omega)
          · by_cases y : i = p + 1
            · subst y
              rw [Int.add_sub_cancel]
              exact fun z w => (a4 hi w).2 z
            · exact c3 (by omega)
  obtain ⟨_, a2, a3, a4, a5, _, a7, a8⟩ := run 256 (by decide) p 0 h
  have lt := a3 rfl
  exact ⟨lt, by omega, fun x => a5 lt x rfl, fun x => (a4 lt x).1 rfl, (a7 lt).1, (a7 lt).2, a8⟩

-- RFC 3629: exact widths of every four-octet window, for octet values.
theorem width_table (a b c d : Int) : smtp_checked_width_typed a b c d =
    if a < 128 then 1
    else if 194 ≤ a ∧ a ≤ 223 ∧ 128 ≤ b ∧ b ≤ 191 then 2
    else if 224 ≤ a ∧ a ≤ 239 ∧ 128 ≤ b ∧ b ≤ 191 ∧ (a = 224 → 160 ≤ b) ∧ (a = 237 → b ≤ 159) ∧ 128 ≤ c ∧ c ≤ 191 then 3
    else if 240 ≤ a ∧ a ≤ 244 ∧ 128 ≤ b ∧ b ≤ 191 ∧ (a = 240 → 144 ≤ b) ∧ (a = 244 → b ≤ 143) ∧ 128 ≤ c ∧ c ≤ 191 ∧ 128 ≤ d ∧ d ≤ 191 then 4
    else 0 := by
  unfold smtp_checked_width_typed smtp_checked_between_typed
  grind (splits := 40)

-- MAIL parameters: only a known one, once, and SMTPUTF8 only under its policy bit.
theorem parameter_table (bit seen f : Int) : smtp_checked_accept_typed bit seen f =
    if bit = 0 ∨ smtp_checked_on_p_typed seen bit = true then -5
    else if bit = 4 ∧ smtp_checked_on_p_typed f 2 = false then -10 else seen + bit := by
  unfold smtp_checked_accept_typed
  generalize smtp_checked_on_p_typed seen bit = x
  generalize smtp_checked_on_p_typed f 2 = y
  cases x <;> cases y <;> grind

#print axioms line_edges
#print axioms verb_words
#print axioms literal_edges
#print axioms domain_edges
#print axioms mailbox_edges
#print axioms parameter_edges
#print axioms argument_edges
#print axioms bdat_edges
#print axioms data_edges
#print axioms reply_edges
#print axioms starttls_edges
#print axioms policy_edges
#print axioms utf8_edges
#print axioms budget_edges
#print axioms length_edges
#print axioms record_edges
#print axioms encoder_edges
#print axioms encoder_goldens
#print axioms encoder_accepted
#print axioms line_exact
#print axioms row_exact
#print axioms body_line_exact
#print axioms body_step_sound
#print axioms body_sound
#print axioms code_exact
#print axioms reply_step_sound
#print axioms reply_sound
#print axioms bdat_sound
#print axioms policy_gate
#print axioms command_sound
#print axioms rollback
#print axioms pipeline_sound
#print axioms arguments_iff
#print axioms invalid_arguments
#print axioms validate_sound
#print axioms stream_unbroken
#print axioms starttls_ends_stream
#print axioms stream_policy
#print axioms stream_totals
#print axioms ehlo_image
#print axioms mail_from_image
#print axioms rcpt_to_image
#print axioms simple_cmd_image
#print axioms reply_size_exact
#print axioms reply_image
#print axioms body_size_sound
#print axioms data_body_image
#print axioms data_round_trip
#print axioms atext_table
#print axioms local_part_sound
#print axioms path_sound
#print axioms label_table
#print axioms domain_sound
#print axioms width_table
#print axioms parameter_table

end SmtpCheckedProof
