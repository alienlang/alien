#!/usr/bin/env python3
"""Generate ext/ml/diffusion/diff_unicode_tables.aln from Python's Unicode 16.0 database.

Note: Implemented in Python rather than Alien because it extracts tables directly from
Python's built-in Unicode Character Database (`unicodedata`, pinned to 16.0.0).

Produces exact sorted binary-searched tables covering all 1,114,112 scalar values
(U+0000..U+10FFFF) for:
  - Unicode General Categories: \\p{L}, \\p{N}, and exact Unicode White_Space (\\s)
  - Full UAX #29 Extended Grapheme Cluster Boundary Machine (`uni-next-grapheme`, GB3-GB13, official Unicode 16.0.0 UCD)
  - Full Unicode lowercase (.lower())
  - Full UAX #15 NFC and NFKC normalization (recursive NFD/NFKD decompositions,
    Canonical Combining Class (ccc), O(k log k) stable merge-sort canonical ordering,
    primary composite pairs, and algorithmic Hangul syllable decomposition/composition).
"""

import argparse
import pathlib
import unicodedata

EXPECTED_UNICODE_VERSION = "16.0.0"

# Exact Unicode 16.0 White_Space property (PropList.txt; excludes U+001C..U+001F)
UNICODE_WHITE_SPACE = frozenset({
    0x0009, 0x000A, 0x000B, 0x000C, 0x000D, 0x0020,
    0x0085, 0x00A0, 0x1680,
    0x2000, 0x2001, 0x2002, 0x2003, 0x2004, 0x2005, 0x2006, 0x2007, 0x2008, 0x2009, 0x200A,
    0x2028, 0x2029, 0x202F, 0x205F, 0x3000,
})

# Official Unicode 16.0.0 UCD GraphemeBreakProperty.txt, DerivedCoreProperties.txt & emoji-data.txt
UCD16_GCB_PREPEND_N = 16
UCD16_GCB_PREPEND_HEX = "0006000006050006dd0006dd00070f00070f0008900008910008e20008e2000d4e000d4e0110bd0110bd0110cd0110cd0111c20111c30113d10113d101193f01193f011941011941011a3a011a3a011a84011a89011d46011d46011f02011f02"
UCD16_GCB_EXTEND_N = 376
UCD16_GCB_EXTEND_HEX = "00030000036f0004830004890005910005bd0005bf0005bf0005c10005c20005c40005c50005c70005c700061000061a00064b00065f0006700006700006d60006dc0006df0006e40006e70006e80006ea0006ed00071100071100073000074a0007a60007b00007eb0007f30007fd0007fd00081600081900081b00082300082500082700082900082d00085900085b00089700089f0008ca0008e10008e300090200093a00093a00093c00093c00094100094800094d00094d0009510009570009620009630009810009810009bc0009bc0009be0009be0009c10009c40009cd0009cd0009d70009d70009e20009e30009fe0009fe000a01000a02000a3c000a3c000a41000a42000a47000a48000a4b000a4d000a51000a51000a70000a71000a75000a75000a81000a82000abc000abc000ac1000ac5000ac7000ac8000acd000acd000ae2000ae3000afa000aff000b01000b01000b3c000b3c000b3e000b3f000b41000b44000b4d000b4d000b55000b57000b62000b63000b82000b82000bbe000bbe000bc0000bc0000bcd000bcd000bd7000bd7000c00000c00000c04000c04000c3c000c3c000c3e000c40000c46000c48000c4a000c4d000c55000c56000c62000c63000c81000c81000cbc000cbc000cbf000cc0000cc2000cc2000cc6000cc8000cca000ccd000cd5000cd6000ce2000ce3000d00000d01000d3b000d3c000d3e000d3e000d41000d44000d4d000d4d000d57000d57000d62000d63000d81000d81000dca000dca000dcf000dcf000dd2000dd4000dd6000dd6000ddf000ddf000e31000e31000e34000e3a000e47000e4e000eb1000eb1000eb4000ebc000ec8000ece000f18000f19000f35000f35000f37000f37000f39000f39000f71000f7e000f80000f84000f86000f87000f8d000f97000f99000fbc000fc6000fc600102d00103000103200103700103900103a00103d00103e00105800105900105e00106000107100107400108200108200108500108600108d00108d00109d00109d00135d00135f0017120017150017320017340017520017530017720017730017b40017b50017b70017bd0017c60017c60017c90017d30017dd0017dd00180b00180d00180f00180f0018850018860018a90018a900192000192200192700192800193200193200193900193b001a17001a18001a1b001a1b001a56001a56001a58001a5e001a60001a60001a62001a62001a65001a6c001a73001a7c001a7f001a7f001ab0001ace001b00001b03001b34001b3d001b42001b44001b6b001b73001b80001b81001ba2001ba5001ba8001bad001be6001be6001be8001be9001bed001bed001bef001bf3001c2c001c33001c36001c37001cd0001cd2001cd4001ce0001ce2001ce8001ced001ced001cf4001cf4001cf8001cf9001dc0001dff00200c00200c0020d00020f0002cef002cf1002d7f002d7f002de0002dff00302a00302f00309900309a00a66f00a67200a67400a67d00a69e00a69f00a6f000a6f100a80200a80200a80600a80600a80b00a80b00a82500a82600a82c00a82c00a8c400a8c500a8e000a8f100a8ff00a8ff00a92600a92d00a94700a95100a95300a95300a98000a98200a9b300a9b300a9b600a9b900a9bc00a9bd00a9c000a9c000a9e500a9e500aa2900aa2e00aa3100aa3200aa3500aa3600aa4300aa4300aa4c00aa4c00aa7c00aa7c00aab000aab000aab200aab400aab700aab800aabe00aabf00aac100aac100aaec00aaed00aaf600aaf600abe500abe500abe800abe800abed00abed00fb1e00fb1e00fe0000fe0f00fe2000fe2f00ff9e00ff9f0101fd0101fd0102e00102e001037601037a010a01010a03010a05010a06010a0c010a0f010a38010a3a010a3f010a3f010ae5010ae6010d24010d27010d69010d6d010eab010eac010efc010eff010f46010f50010f82010f8501100101100101103801104601107001107001107301107401107f0110810110b30110b60110b90110ba0110c20110c201110001110201112701112b01112d0111340111730111730111800111810111b60111be0111c00111c00111c90111cc0111cf0111cf01122f01123101123401123701123e01123e0112410112410112df0112df0112e30112ea01130001130101133b01133c01133e01133e01134001134001134d01134d01135701135701136601136c0113700113740113b80113b80113bb0113c00113c20113c20113c50113c50113c70113c90113ce0113d00113d20113d20113e10113e201143801143f01144201144401144601144601145e01145e0114b00114b00114b30114b80114ba0114ba0114bd0114bd0114bf0114c00114c20114c30115af0115af0115b20115b50115bc0115bd0115bf0115c00115dc0115dd01163301163a01163d01163d01163f0116400116ab0116ab0116ad0116ad0116b00116b701171d01171d01171f01171f01172201172501172701172b01182f01183701183901183a01193001193001193b01193e0119430119430119d40119d70119da0119db0119e00119e0011a01011a0a011a33011a38011a3b011a3e011a47011a47011a51011a56011a59011a5b011a8a011a96011a98011a99011c30011c36011c38011c3d011c3f011c3f011c92011ca7011caa011cb0011cb2011cb3011cb5011cb6011d31011d36011d3a011d3a011d3c011d3d011d3f011d45011d47011d47011d90011d91011d95011d95011d97011d97011ef3011ef4011f00011f01011f36011f3a011f40011f42011f5a011f5a01344001344001344701345501611e01612901612d01612f016af0016af4016b30016b36016f4f016f4f016f8f016f92016fe4016fe4016ff0016ff101bc9d01bc9e01cf0001cf2d01cf3001cf4601d16501d16901d16d01d17201d17b01d18201d18501d18b01d1aa01d1ad01d24201d24401da0001da3601da3b01da6c01da7501da7501da8401da8401da9b01da9f01daa101daaf01e00001e00601e00801e01801e01b01e02101e02301e02401e02601e02a01e08f01e08f01e13001e13601e2ae01e2ae01e2ec01e2ef01e4ec01e4ef01e5ee01e5ef01e8d001e8d601e94401e94a01f3fb01f3ff0e00200e007f0e01000e01ef"
UCD16_GCB_SPACINGMARK_N = 155
UCD16_GCB_SPACINGMARK_HEX = "00090300090300093b00093b00093e00094000094900094c00094e00094f0009820009830009bf0009c00009c70009c80009cb0009cc000a03000a03000a3e000a40000a83000a83000abe000ac0000ac9000ac9000acb000acc000b02000b03000b40000b40000b47000b48000b4b000b4c000bbf000bbf000bc1000bc2000bc6000bc8000bca000bcc000c01000c03000c41000c44000c82000c83000cbe000cbe000cc1000cc1000cc3000cc4000cf3000cf3000d02000d03000d3f000d40000d46000d48000d4a000d4c000d82000d83000dd0000dd1000dd8000dde000df2000df3000e33000e33000eb3000eb3000f3e000f3f000f7f000f7f00103100103100103b00103c0010560010570010840010840017b60017b60017be0017c50017c70017c800192300192600192900192b001930001931001933001938001a19001a1a001a55001a55001a57001a57001a6d001a72001b04001b04001b3e001b41001b82001b82001ba1001ba1001ba6001ba7001be7001be7001bea001bec001bee001bee001c24001c2b001c34001c35001ce1001ce1001cf7001cf700a82300a82400a82700a82700a88000a88100a8b400a8c300a95200a95200a98300a98300a9b400a9b500a9ba00a9bb00a9be00a9bf00aa2f00aa3000aa3300aa3400aa4d00aa4d00aaeb00aaeb00aaee00aaef00aaf500aaf500abe300abe400abe600abe700abe900abea00abec00abec0110000110000110020110020110820110820110b00110b20110b70110b801112c01112c0111450111460111820111820111b30111b50111bf0111bf0111ce0111ce01122c01122e0112320112330112e00112e201130201130301133f01133f01134101134401134701134801134b01134c0113620113630113b90113ba0113ca0113ca0113cc0113cd0114350114370114400114410114450114450114b10114b20114b90114b90114bb0114bc0114be0114be0114c10114c10115b00115b10115b80115bb0115be0115be01163001163201163b01163c01163e01163e0116ac0116ac0116ae0116af01171e01171e01172601172601182c01182e0118380118380119310119350119370119380119400119400119420119420119d10119d30119dc0119df0119e40119e4011a39011a39011a57011a58011a97011a97011c2f011c2f011c3e011c3e011ca9011ca9011cb1011cb1011cb4011cb4011d8a011d8e011d93011d94011d96011d96011ef5011ef6011f03011f03011f34011f35011f3e011f3f01612a01612c016f51016f87"
UCD16_GCB_CONTROL_N = 19
UCD16_GCB_CONTROL_HEX = "00000000000900000b00000c00000e00001f00007f00009f0000ad0000ad00061c00061c00180e00180e00200b00200b00200e00200f00202800202e00206000206f00feff00feff00fff000fffb01343001343f01bca001bca301d17301d17a0e00000e001f0e00800e00ff0e01f00e0fff"
UCD16_EXT_PICT_N = 78
UCD16_EXT_PICT_HEX = "0000a90000a90000ae0000ae00203c00203c0020490020490021220021220021390021390021940021990021a90021aa00231a00231b0023280023280023880023880023cf0023cf0023e90023f30023f80023fa0024c20024c20025aa0025ab0025b60025b60025c00025c00025fb0025fe00260000260500260700261200261400268500269000270500270800271200271400271400271600271600271d00271d00272100272100272800272800273300273400274400274400274700274700274c00274c00274e00274e0027530027550027570027570027630027670027950027970027a10027a10027b00027b00027bf0027bf002934002935002b05002b07002b1b002b1c002b50002b50002b55002b5500303000303000303d00303d00329700329700329900329901f00001f0ff01f10d01f10f01f12f01f12f01f16c01f17101f17e01f17f01f18e01f18e01f19101f19a01f1ad01f1e501f20101f20f01f21a01f21a01f22f01f22f01f23201f23a01f23c01f23f01f24901f3fa01f40001f53d01f54601f64f01f68001f6ff01f77401f77f01f7d501f7ff01f80c01f80f01f84801f84f01f85a01f85f01f88801f88f01f8ae01f8ff01f90c01f93a01f93c01f94501f94701faff01fc0001fffd"
UCD16_INCB_CONSONANT_N = 26
UCD16_INCB_CONSONANT_HEX = "00091500093900095800095f00097800097f0009950009a80009aa0009b00009b20009b20009b60009b90009dc0009dd0009df0009df0009f00009f1000a95000aa8000aaa000ab0000ab2000ab3000ab5000ab9000af9000af9000b15000b28000b2a000b30000b32000b33000b35000b39000b5c000b5d000b5f000b5f000b71000b71000c15000c28000c2a000c39000c58000c5a000d15000d3a"
UCD16_INCB_EXTEND_N = 371
UCD16_INCB_EXTEND_HEX = "00030000036f0004830004890005910005bd0005bf0005bf0005c10005c20005c40005c50005c70005c700061000061a00064b00065f0006700006700006d60006dc0006df0006e40006e70006e80006ea0006ed00071100071100073000074a0007a60007b00007eb0007f30007fd0007fd00081600081900081b00082300082500082700082900082d00085900085b00089700089f0008ca0008e10008e300090200093a00093a00093c00093c0009410009480009510009570009620009630009810009810009bc0009bc0009be0009be0009c10009c40009d70009d70009e20009e30009fe0009fe000a01000a02000a3c000a3c000a41000a42000a47000a48000a4b000a4d000a51000a51000a70000a71000a75000a75000a81000a82000abc000abc000ac1000ac5000ac7000ac8000ae2000ae3000afa000aff000b01000b01000b3c000b3c000b3e000b3f000b41000b44000b55000b57000b62000b63000b82000b82000bbe000bbe000bc0000bc0000bcd000bcd000bd7000bd7000c00000c00000c04000c04000c3c000c3c000c3e000c40000c46000c48000c4a000c4c000c55000c56000c62000c63000c81000c81000cbc000cbc000cbf000cc0000cc2000cc2000cc6000cc8000cca000ccd000cd5000cd6000ce2000ce3000d00000d01000d3b000d3c000d3e000d3e000d41000d44000d57000d57000d62000d63000d81000d81000dca000dca000dcf000dcf000dd2000dd4000dd6000dd6000ddf000ddf000e31000e31000e34000e3a000e47000e4e000eb1000eb1000eb4000ebc000ec8000ece000f18000f19000f35000f35000f37000f37000f39000f39000f71000f7e000f80000f84000f86000f87000f8d000f97000f99000fbc000fc6000fc600102d00103000103200103700103900103a00103d00103e00105800105900105e00106000107100107400108200108200108500108600108d00108d00109d00109d00135d00135f0017120017150017320017340017520017530017720017730017b40017b50017b70017bd0017c60017c60017c90017d30017dd0017dd00180b00180d00180f00180f0018850018860018a90018a900192000192200192700192800193200193200193900193b001a17001a18001a1b001a1b001a56001a56001a58001a5e001a60001a60001a62001a62001a65001a6c001a73001a7c001a7f001a7f001ab0001ace001b00001b03001b34001b3d001b42001b44001b6b001b73001b80001b81001ba2001ba5001ba8001bad001be6001be6001be8001be9001bed001bed001bef001bf3001c2c001c33001c36001c37001cd0001cd2001cd4001ce0001ce2001ce8001ced001ced001cf4001cf4001cf8001cf9001dc0001dff00200d00200d0020d00020f0002cef002cf1002d7f002d7f002de0002dff00302a00302f00309900309a00a66f00a67200a67400a67d00a69e00a69f00a6f000a6f100a80200a80200a80600a80600a80b00a80b00a82500a82600a82c00a82c00a8c400a8c500a8e000a8f100a8ff00a8ff00a92600a92d00a94700a95100a95300a95300a98000a98200a9b300a9b300a9b600a9b900a9bc00a9bd00a9c000a9c000a9e500a9e500aa2900aa2e00aa3100aa3200aa3500aa3600aa4300aa4300aa4c00aa4c00aa7c00aa7c00aab000aab000aab200aab400aab700aab800aabe00aabf00aac100aac100aaec00aaed00aaf600aaf600abe500abe500abe800abe800abed00abed00fb1e00fb1e00fe0000fe0f00fe2000fe2f00ff9e00ff9f0101fd0101fd0102e00102e001037601037a010a01010a03010a05010a06010a0c010a0f010a38010a3a010a3f010a3f010ae5010ae6010d24010d27010d69010d6d010eab010eac010efc010eff010f46010f50010f82010f8501100101100101103801104601107001107001107301107401107f0110810110b30110b60110b90110ba0110c20110c201110001110201112701112b01112d0111340111730111730111800111810111b60111be0111c00111c00111c90111cc0111cf0111cf01122f01123101123401123701123e01123e0112410112410112df0112df0112e30112ea01130001130101133b01133c01133e01133e01134001134001134d01134d01135701135701136601136c0113700113740113b80113b80113bb0113c00113c20113c20113c50113c50113c70113c90113ce0113d00113d20113d20113e10113e201143801143f01144201144401144601144601145e01145e0114b00114b00114b30114b80114ba0114ba0114bd0114bd0114bf0114c00114c20114c30115af0115af0115b20115b50115bc0115bd0115bf0115c00115dc0115dd01163301163a01163d01163d01163f0116400116ab0116ab0116ad0116ad0116b00116b701171d01171d01171f01171f01172201172501172701172b01182f01183701183901183a01193001193001193b01193e0119430119430119d40119d70119da0119db0119e00119e0011a01011a0a011a33011a38011a3b011a3e011a47011a47011a51011a56011a59011a5b011a8a011a96011a98011a99011c30011c36011c38011c3d011c3f011c3f011c92011ca7011caa011cb0011cb2011cb3011cb5011cb6011d31011d36011d3a011d3a011d3c011d3d011d3f011d45011d47011d47011d90011d91011d95011d95011d97011d97011ef3011ef4011f00011f01011f36011f3a011f40011f42011f5a011f5a01344001344001344701345501611e01612901612d01612f016af0016af4016b30016b36016f4f016f4f016f8f016f92016fe4016fe4016ff0016ff101bc9d01bc9e01cf0001cf2d01cf3001cf4601d16501d16901d16d01d17201d17b01d18201d18501d18b01d1aa01d1ad01d24201d24401da0001da3601da3b01da6c01da7501da7501da8401da8401da9b01da9f01daa101daaf01e00001e00601e00801e01801e01b01e02101e02301e02401e02601e02a01e08f01e08f01e13001e13601e2ae01e2ae01e2ec01e2ef01e4ec01e4ef01e5ee01e5ef01e8d001e8d601e94401e94a01f3fb01f3ff0e00200e007f0e01000e01ef"
UCD16_INCB_LINKER_N = 6
UCD16_INCB_LINKER_HEX = "00094d00094d0009cd0009cd000acd000acd000b4d000b4d000c4d000c4d000d4d000d4d"


def build_ranges(pred):
    out = []
    start = None
    for cp in range(0x110000):
        ok = pred(chr(cp), cp)
        if ok and start is None:
            start = cp
        elif not ok and start is not None:
            out.append((start, cp - 1))
            start = None
    if start is not None:
        out.append((start, 0x10FFFF))
    return out


def pack_ranges_hex(rs):
    return "".join(f"{lo:06x}{hi:06x}" for lo, hi in rs)


def pack_cp_blob(entries):
    return "".join(f"{cp:06x}{off:06x}{ln:02x}" for cp, off, ln in entries)


def pack_decomp(mode: str):
    """Build sorted table of (cp -> list[cp]) for NFD or NFKD (excluding Hangul SBase..SEnd)."""
    entries = []
    seq_hex = []
    off = 0
    for cp in range(0x110000):
        if 0xAC00 <= cp <= 0xD7A3:
            continue
        c = chr(cp)
        d = unicodedata.normalize(mode, c)
        if d != c:
            cps = [ord(ch) for ch in d]
            entries.append((cp, off, len(cps)))
            seq_hex.append("".join(f"{x:06x}" for x in cps))
            off += len(cps)
    return entries, "".join(seq_hex)


def main(argv=None) -> int:
    ap = argparse.ArgumentParser(description="Generate diff_unicode_tables.aln from Unicode 16.0.0.")
    ap.add_argument("--allow-unicode-version", action="store_true",
                    help="Allow generating tables when unicodedata.unidata_version != 16.0.0")
    args = ap.parse_args(argv)
    if not args.allow_unicode_version and unicodedata.unidata_version != EXPECTED_UNICODE_VERSION:
        raise SystemExit(
            f"Refusing to regenerate diff_unicode_tables.aln: expected Unicode {EXPECTED_UNICODE_VERSION}, "
            f"got {unicodedata.unidata_version} (pass --allow-unicode-version to override)"
        )

    r_L = build_ranges(lambda c, cp: unicodedata.category(c).startswith("L"))
    r_N = build_ranges(lambda c, cp: unicodedata.category(c).startswith("N"))
    r_S = build_ranges(lambda c, cp: cp in UNICODE_WHITE_SPACE)

    # Full Unicode lowercase (UTF-8 blob)
    lower_entries = []
    lower_blob = bytearray()
    for cp in range(0x110000):
        c = chr(cp)
        lo = c.lower()
        if lo != c:
            b = lo.encode("utf-8")
            lower_entries.append((cp, len(lower_blob), len(b)))
            lower_blob.extend(b)

    # Canonical Combining Class (ccc > 0)
    ccc_entries = []
    for cp in range(0x110000):
        cc = unicodedata.combining(chr(cp))
        if cc > 0:
            ccc_entries.append((cp, cc))
    ccc_hex = "".join(f"{cp:06x}{cc:02x}" for cp, cc in ccc_entries)

    # Recursive NFD & NFKD decompositions (codepoint sequences)
    nfd_entries, nfd_seq_hex = pack_decomp("NFD")
    nfkd_entries, nfkd_seq_hex = pack_decomp("NFKD")

    # Canonical primary composite pairs (excluding Hangul L+V/LV+T which are algorithmic)
    comp_pairs = []
    for cp in range(0x110000):
        if 0xAC00 <= cp <= 0xD7A3:
            continue
        c = chr(cp)
        decomp = unicodedata.decomposition(c)
        if not decomp or decomp.startswith("<"):
            continue
        parts = [int(x, 16) for x in decomp.split()]
        if len(parts) == 2:
            a, b = parts
            if unicodedata.normalize("NFC", chr(a) + chr(b)) == c:
                comp_pairs.append((a, b, cp))
    comp_pairs.sort()
    comp_hex = "".join(f"{a:06x}{b:06x}{c:06x}" for a, b, c in comp_pairs)

    out = []
    out.append(f";; Generated by ext/ml/diffusion/gen_unicode_tables.py (Unicode {unicodedata.unidata_version})\n")
    out.append(";; Complete UAX #15 NFC/NFKC + General Categories (\\p{L}, \\p{N}, \\s) + .lower()\n")
    out.append(";; covering all 1,114,112 scalar values U+0000..U+10FFFF with zero approximations.\n")
    out.append("(module diff_unicode_tables\n")
    out.append("  (export uni-utf8-len uni-utf8-next uni-utf8-cp uni-is-letter uni-is-number uni-is-space\n")
    out.append("          uni-next-grapheme uni-ccc uni-push-cp! uni-push-lower! uni-compose-pair\n")
    out.append("          uni-nfc-str uni-nfkc-str uni-nfc-with-offs uni-nfkc-with-offs)\n\n")
    out.append(f'  (def- tbl-L () -> str "{pack_ranges_hex(r_L)}")\n')
    out.append(f"  (def- tbl-L-n () -> i64 {len(r_L)})\n")
    out.append(f'  (def- tbl-N () -> str "{pack_ranges_hex(r_N)}")\n')
    out.append(f"  (def- tbl-N-n () -> i64 {len(r_N)})\n")
    out.append(f'  (def- tbl-S () -> str "{pack_ranges_hex(r_S)}")\n')
    out.append(f"  (def- tbl-S-n () -> i64 {len(r_S)})\n")
    out.append(f'  (def- tbl-E () -> str "{UCD16_GCB_EXTEND_HEX}")\n')
    out.append(f"  (def- tbl-E-n () -> i64 {UCD16_GCB_EXTEND_N})\n")
    out.append(f'  (def- tbl-SM () -> str "{UCD16_GCB_SPACINGMARK_HEX}")\n')
    out.append(f"  (def- tbl-SM-n () -> i64 {UCD16_GCB_SPACINGMARK_N})\n")
    out.append(f'  (def- tbl-P () -> str "{UCD16_GCB_PREPEND_HEX}")\n')
    out.append(f"  (def- tbl-P-n () -> i64 {UCD16_GCB_PREPEND_N})\n")
    out.append(f'  (def- tbl-C () -> str "{UCD16_GCB_CONTROL_HEX}")\n')
    out.append(f"  (def- tbl-C-n () -> i64 {UCD16_GCB_CONTROL_N})\n")
    out.append(f'  (def- tbl-EP () -> str "{UCD16_EXT_PICT_HEX}")\n')
    out.append(f"  (def- tbl-EP-n () -> i64 {UCD16_EXT_PICT_N})\n")
    out.append(f'  (def- tbl-IC () -> str "{UCD16_INCB_CONSONANT_HEX}")\n')
    out.append(f"  (def- tbl-IC-n () -> i64 {UCD16_INCB_CONSONANT_N})\n")
    out.append(f'  (def- tbl-IE () -> str "{UCD16_INCB_EXTEND_HEX}")\n')
    out.append(f"  (def- tbl-IE-n () -> i64 {UCD16_INCB_EXTEND_N})\n")
    out.append(f'  (def- tbl-IL () -> str "{UCD16_INCB_LINKER_HEX}")\n')
    out.append(f"  (def- tbl-IL-n () -> i64 {UCD16_INCB_LINKER_N})\n")
    out.append(f'  (def- tbl-lo-idx () -> str "{pack_cp_blob(lower_entries)}")\n')
    out.append(f"  (def- tbl-lo-n () -> i64 {len(lower_entries)})\n")
    out.append(f'  (def- tbl-lo-blob () -> str "{lower_blob.hex()}")\n')
    out.append(f'  (def- tbl-ccc () -> str "{ccc_hex}")\n')
    out.append(f"  (def- tbl-ccc-n () -> i64 {len(ccc_entries)})\n")
    out.append(f'  (def- tbl-nfd-idx () -> str "{pack_cp_blob(nfd_entries)}")\n')
    out.append(f"  (def- tbl-nfd-n () -> i64 {len(nfd_entries)})\n")
    out.append(f'  (def- tbl-nfd-seq () -> str "{nfd_seq_hex}")\n')
    out.append(f'  (def- tbl-nfkd-idx () -> str "{pack_cp_blob(nfkd_entries)}")\n')
    out.append(f"  (def- tbl-nfkd-n () -> i64 {len(nfkd_entries)})\n")
    out.append(f'  (def- tbl-nfkd-seq () -> str "{nfkd_seq_hex}")\n')
    out.append(f'  (def- tbl-comp-idx () -> str "{comp_hex}")\n')
    out.append(f"  (def- tbl-comp-n () -> i64 {len(comp_pairs)})\n\n")

    out.append("""  (def- hex-nib ((c i64)) -> i64
    (cond
      ((and (fx>= c 48) (fx<= c 57)) (fx- c 48))
      ((and (fx>= c 97) (fx<= c 102)) (fx+ (fx- c 97) 10))
      ((and (fx>= c 65) (fx<= c 70)) (fx+ (fx- c 65) 10))
      (t 0)))

  (def- hex2 ((s str) (off i64)) -> i64
    (fx+ (fx* (hex-nib (byte s off)) 16) (hex-nib (byte s (fx+ off 1)))))

  (def- hex6 ((s str) (off i64)) -> i64
    (fx+ (fx* (hex2 s off) 65536)
         (fx+ (fx* (hex2 s (fx+ off 2)) 256)
              (hex2 s (fx+ off 4)))))

  (def- is-cont ((b i64)) -> bool
    (fx= (fxand b 192) 128))

  (def uni-utf8-len ((b i64)) -> i64
    (cond
      ((fx< b 128) 1)
      ((fx< b 194) 1)
      ((fx< b 224) 2)
      ((fx< b 240) 3)
      ((fx< b 245) 4)
      (t 1)))

  (def- utf8-valid-len ((s str) (i i64) (n i64)) -> i64
    (if (fx>= i n) 0
      (let ((b0 (byte s i)))
        (cond
          ((fx< b0 128) 1)
          ((fx< b0 194) 0)
          ((fx< b0 224)
            (if (and (fx< (fx+ i 1) n) (is-cont (byte s (fx+ i 1)))) 2 0))
          ((fx< b0 240)
            (if (fx< (fx+ i 2) n)
              (let ((b1 (byte s (fx+ i 1))) (b2 (byte s (fx+ i 2))))
                (if (and (is-cont b1) (is-cont b2)
                         (or (not (fx= b0 224)) (fx>= b1 160))
                         (or (not (fx= b0 237)) (fx<= b1 159)))
                  3 0))
              0))
          ((fx< b0 245)
            (if (fx< (fx+ i 3) n)
              (let ((b1 (byte s (fx+ i 1))) (b2 (byte s (fx+ i 2))) (b3 (byte s (fx+ i 3))))
                (if (and (is-cont b1) (is-cont b2) (is-cont b3)
                         (or (not (fx= b0 240)) (fx>= b1 144))
                         (or (not (fx= b0 244)) (fx<= b1 143)))
                  4 0))
              0))
          (t 0)))))

  (def uni-utf8-next ((s str) (i i64) (n i64)) -> i64
    (if (fx>= i n) n
      (let ((vl (utf8-valid-len s i n)))
        (fx+ i (if (fx> vl 0) vl 1)))))

  (def uni-utf8-cp ((s str) (i i64) (n i64)) -> i64
    (if (fx>= i n) 65533
      (let ((vl (utf8-valid-len s i n))
            (b0 (byte s i)))
        (cond
          ((fx= vl 1) b0)
          ((fx= vl 2)
            (fx+ (fx* (fxand b0 31) 64) (fxand (byte s (fx+ i 1)) 63)))
          ((fx= vl 3)
            (fx+ (fx* (fxand b0 15) 4096)
                 (fx+ (fx* (fxand (byte s (fx+ i 1)) 63) 64)
                      (fxand (byte s (fx+ i 2)) 63))))
          ((fx= vl 4)
            (fx+ (fx* (fxand b0 7) 262144)
                 (fx+ (fx* (fxand (byte s (fx+ i 1)) 63) 4096)
                      (fx+ (fx* (fxand (byte s (fx+ i 2)) 63) 64)
                           (fxand (byte s (fx+ i 3)) 63)))))
          (t 65533)))))

  (def- in-ranges-go ((tbl str) (cp i64) (lo i64) (hi i64)) -> bool
    (if (fx> lo hi) nil
      (let* ((mid (fx/ (fx+ lo hi) 2))
             (base (fx* mid 12))
             (rlo (hex6 tbl base))
             (rhi (hex6 tbl (fx+ base 6))))
        (cond
          ((fx< cp rlo) (in-ranges-go tbl cp lo (fx- mid 1)))
          ((fx> cp rhi) (in-ranges-go tbl cp (fx+ mid 1) hi))
          (t t)))))

  (def uni-is-letter ((cp i64)) -> bool
    (in-ranges-go (tbl-L) cp 0 (fx- (tbl-L-n) 1)))

  (def uni-is-number ((cp i64)) -> bool
    (in-ranges-go (tbl-N) cp 0 (fx- (tbl-N-n) 1)))

  (def uni-is-space ((cp i64)) -> bool
    (in-ranges-go (tbl-S) cp 0 (fx- (tbl-S-n) 1)))

  ;; Complete Official Unicode 16.0.0 UAX #29 Extended Grapheme Cluster Boundary Machine (GB3-GB13, GB999)
  (def- gcb-cat ((cp i64)) -> i64
    (cond
      ((fx= cp 13) 1)
      ((fx= cp 10) 2)
      ((fx= cp 8205) 5)
      ((and (fx>= cp 127462) (fx<= cp 127487)) 6)
      ((or (and (fx>= cp 4352) (fx<= cp 4447)) (and (fx>= cp 43360) (fx<= cp 43388))) 9)
      ((or (and (fx>= cp 4448) (fx<= cp 4519))
           (and (fx>= cp 55216) (fx<= cp 55238))
           (fx= cp 93539)
           (and (fx>= cp 93543) (fx<= cp 93546))) 10)
      ((or (and (fx>= cp 4520) (fx<= cp 4607)) (and (fx>= cp 55243) (fx<= cp 55291))) 11)
      ((and (fx>= cp 44032) (fx<= cp 55203))
        (if (fx= (fxmod (fx- cp 44032) 28) 0) 12 13))
      ((in-ranges-go (tbl-C) cp 0 (fx- (tbl-C-n) 1)) 3)
      ((in-ranges-go (tbl-E) cp 0 (fx- (tbl-E-n) 1)) 4)
      ((in-ranges-go (tbl-SM) cp 0 (fx- (tbl-SM-n) 1)) 8)
      ((in-ranges-go (tbl-P) cp 0 (fx- (tbl-P-n) 1)) 7)
      (t 0)))

  (def- is-ext-pict ((cp i64)) -> bool (in-ranges-go (tbl-EP) cp 0 (fx- (tbl-EP-n) 1)))
  (def- is-incb-c ((cp i64)) -> bool (in-ranges-go (tbl-IC) cp 0 (fx- (tbl-IC-n) 1)))
  (def- is-incb-e ((cp i64)) -> bool (in-ranges-go (tbl-IE) cp 0 (fx- (tbl-IE-n) 1)))
  (def- is-incb-l ((cp i64)) -> bool (in-ranges-go (tbl-IL) cp 0 (fx- (tbl-IL-n) 1)))

  (def- ep-step ((st i64) (cp i64) (cat i64)) -> i64
    (cond
      ((is-ext-pict cp) 1)
      ((and (fx= st 1) (fx= cat 4)) 1)
      ((and (fx= st 1) (fx= cat 5)) 2)
      (t 0)))

  (def- incb-step ((st i64) (cp i64)) -> i64
    (cond
      ((is-incb-c cp) 1)
      ((and (fx>= st 1) (is-incb-l cp)) 2)
      ((and (fx>= st 1) (is-incb-e cp)) st)
      (t 0)))

  (def- gcb-join-p ((pcat i64) (ccat i64) (ep i64) (incb i64) (ri-odd bool) (ccp i64)) -> bool
    (cond
      ((and (fx= pcat 1) (fx= ccat 2)) t)                                        ;; GB3: CR x LF
      ((or (fx= pcat 1) (fx= pcat 2) (fx= pcat 3)) nil)                          ;; GB4: (Ctrl|CR|LF) break
      ((or (fx= ccat 1) (fx= ccat 2) (fx= ccat 3)) nil)                          ;; GB5: break (Ctrl|CR|LF)
      ((and (fx= pcat 9) (or (fx= ccat 9) (fx= ccat 10) (fx= ccat 12) (fx= ccat 13))) t) ;; GB6
      ((and (or (fx= pcat 12) (fx= pcat 10)) (or (fx= ccat 10) (fx= ccat 11))) t)        ;; GB7
      ((and (or (fx= pcat 13) (fx= pcat 11)) (fx= ccat 11)) t)                           ;; GB8
      ((or (fx= ccat 4) (fx= ccat 5)) t)                                         ;; GB9: x (Extend|ZWJ)
      ((fx= ccat 8) t)                                                           ;; GB9a: x SpacingMark
      ((fx= pcat 7) t)                                                           ;; GB9b: Prepend x
      ((and (fx= incb 2) (is-incb-c ccp)) t)                                     ;; GB9c: Indic Conjunct
      ((and (fx= ep 2) (is-ext-pict ccp)) t)                                     ;; GB11: ExtPict Extend* ZWJ x ExtPict
      ((and (fx= pcat 6) (fx= ccat 6) ri-odd) t)                                 ;; GB12/13: RI pairs
      (t nil)))

  (def- next-grapheme-go ((s str) (j i64) (n i64) (pcat i64) (ep i64) (incb i64) (ri-odd bool)) -> i64
    (if (fx>= j n) n
      (let* ((cp (uni-utf8-cp s j n))
             (nxt (uni-utf8-next s j n))
             (ccat (gcb-cat cp)))
        (if (not (gcb-join-p pcat ccat ep incb ri-odd cp))
          j
          (let ((ri2 (if (fx= ccat 6) (not ri-odd) nil)))
            (next-grapheme-go s nxt n ccat (ep-step ep cp ccat) (incb-step incb cp) ri2))))))

  (def uni-next-grapheme ((s str) (i i64) (n i64)) -> i64
    (if (fx>= i n) n
      (let* ((cp (uni-utf8-cp s i n))
             (nxt (uni-utf8-next s i n))
             (cat (gcb-cat cp)))
        (next-grapheme-go s nxt n cat (ep-step 0 cp cat) (incb-step 0 cp) (fx= cat 6)))))

  (def- ccc-find-go ((cp i64) (lo i64) (hi i64)) -> i64
    (if (fx> lo hi) 0
      (let* ((mid (fx/ (fx+ lo hi) 2))
             (base (fx* mid 8))
             (k (hex6 (tbl-ccc) base)))
        (cond
          ((fx< cp k) (ccc-find-go cp lo (fx- mid 1)))
          ((fx> cp k) (ccc-find-go cp (fx+ mid 1) hi))
          (t (hex2 (tbl-ccc) (fx+ base 6)))))))

  (def uni-ccc ((cp i64)) -> i64
    (if (fx< cp 768) 0
      (ccc-find-go cp 0 (fx- (tbl-ccc-n) 1))))

  (def- map-find-go ((idx str) (cp i64) (lo i64) (hi i64)) -> i64
    (if (fx> lo hi) -1
      (let* ((mid (fx/ (fx+ lo hi) 2))
             (k (hex6 idx (fx* mid 14))))
        (cond
          ((fx< cp k) (map-find-go idx cp lo (fx- mid 1)))
          ((fx> cp k) (map-find-go idx cp (fx+ mid 1) hi))
          (t mid)))))

  (def- push-hex-blob-go ((sb strbuf) (blob str) (off i64) (ln i64) (j i64)) -> strbuf
    (if (fx>= j ln) sb
      (push-hex-blob-go (strbuf-push-byte! sb (hex2 blob (fx* (fx+ off j) 2))) blob off ln (fx+ j 1))))

  (def- push-slice-go ((sb strbuf) (s str) (i i64) (end i64)) -> strbuf
    (if (fx>= i end) sb
      (push-slice-go (strbuf-push-byte! sb (byte s i)) s (fx+ i 1) end)))

  (def uni-push-cp! ((sb strbuf) (cp i64)) -> strbuf
    (let ((c (if (or (fx< cp 0) (fx> cp 1114111) (and (fx>= cp 55296) (fx<= cp 57343))) 65533 cp)))
      (cond
        ((fx< c 128) (strbuf-push-byte! sb c))
        ((fx< c 2048)
          (let* ((sb1 (strbuf-push-byte! sb (fx+ 192 (fx/ c 64))))
                 (sb2 (strbuf-push-byte! sb1 (fx+ 128 (fxand c 63)))))
            sb2))
        ((fx< c 65536)
          (let* ((sb1 (strbuf-push-byte! sb (fx+ 224 (fx/ c 4096))))
                 (sb2 (strbuf-push-byte! sb1 (fx+ 128 (fxand (fx/ c 64) 63))))
                 (sb3 (strbuf-push-byte! sb2 (fx+ 128 (fxand c 63)))))
            sb3))
        (t
          (let* ((sb1 (strbuf-push-byte! sb (fx+ 240 (fx/ c 262144))))
                 (sb2 (strbuf-push-byte! sb1 (fx+ 128 (fxand (fx/ c 4096) 63))))
                 (sb3 (strbuf-push-byte! sb2 (fx+ 128 (fxand (fx/ c 64) 63))))
                 (sb4 (strbuf-push-byte! sb3 (fx+ 128 (fxand c 63)))))
            sb4)))))

  (def uni-push-lower! ((sb strbuf) (cp i64) (s str) (i i64) (end i64)) -> strbuf
    (let ((hit (map-find-go (tbl-lo-idx) cp 0 (fx- (tbl-lo-n) 1))))
      (if (fx< hit 0)
        (push-slice-go sb s i end)
        (let* ((base (fx* hit 14))
               (off (hex6 (tbl-lo-idx) (fx+ base 6)))
               (ln  (hex2 (tbl-lo-idx) (fx+ base 12))))
          (push-hex-blob-go sb (tbl-lo-blob) off ln 0)))))

  (def- comp-find-go ((a i64) (b i64) (lo i64) (hi i64)) -> i64
    (if (fx> lo hi) -1
      (let* ((mid (fx/ (fx+ lo hi) 2))
             (base (fx* mid 18))
             (ka (hex6 (tbl-comp-idx) base))
             (kb (hex6 (tbl-comp-idx) (fx+ base 6))))
        (cond
          ((or (fx< a ka) (and (fx= a ka) (fx< b kb))) (comp-find-go a b lo (fx- mid 1)))
          ((or (fx> a ka) (and (fx= a ka) (fx> b kb))) (comp-find-go a b (fx+ mid 1) hi))
          (t (hex6 (tbl-comp-idx) (fx+ base 12)))))))

  ;; Primary composite including algorithmic Hangul L+V->LV and LV+T->LVT (UAX #15)
  (def uni-compose-pair ((a i64) (b i64)) -> i64
    (cond
      ;; Hangul L (0x1100..0x1112) + V (0x1161..0x1175) -> LV syllable
      ((and (fx>= a 4352) (fx<= a 4370) (fx>= b 4449) (fx<= b 4469))
        (fx+ 44032 (fx+ (fx* (fx- a 4352) 588) (fx* (fx- b 4449) 28))))
      ;; Hangul LV (0xAC00 + 28*k) + T (0x11A8..0x11C2) -> LVT syllable
      ((and (fx>= a 44032) (fx<= a 55203) (fx= (fxmod (fx- a 44032) 28) 0)
            (fx>= b 4520) (fx<= b 4546))
        (fx+ a (fx- b 4519)))
      (t (comp-find-go a b 0 (fx- (tbl-comp-n) 1)))))

  ;; Push decomposed codepoints for one scalar value into pvec (with algorithmic Hangul NFD)
  (def- push-seq-go ((seq str) (off i64) (ln i64) (j i64) (acc (pvec i64))) -> (pvec i64)
    (if (fx>= j ln) acc
      (push-seq-go seq off ln (fx+ j 1) (pvec-push acc (hex6 seq (fx* (fx+ off j) 6))))))

  (def- push-decomp-cp ((cp i64) (compat bool) (acc (pvec i64))) -> (pvec i64)
    (if (and (fx>= cp 44032) (fx<= cp 55203))
      (let* ((sidx (fx- cp 44032))
             (l (fx+ 4352 (fx/ sidx 588)))
             (v (fx+ 4449 (fx/ (fxmod sidx 588) 28)))
             (tidx (fxmod sidx 28))
             (a1 (pvec-push (pvec-push acc l) v)))
        (if (fx> tidx 0) (pvec-push a1 (fx+ 4519 tidx)) a1))
      (let* ((idx (if compat (tbl-nfkd-idx) (tbl-nfd-idx)))
             (n   (if compat (tbl-nfkd-n)   (tbl-nfd-n)))
             (seq (if compat (tbl-nfkd-seq) (tbl-nfd-seq)))
             (hit (map-find-go idx cp 0 (fx- n 1))))
        (if (fx< hit 0)
          (pvec-push acc cp)
          (let* ((base (fx* hit 14))
                 (off (hex6 idx (fx+ base 6)))
                 (ln  (hex2 idx (fx+ base 12))))
            (push-seq-go seq off ln 0 acc))))))

  (def- decomp-str-go ((s str) (i i64) (n i64) (compat bool) (acc (pvec i64))) -> (pvec i64)
    (if (fx>= i n) acc
      (let* ((cp (uni-utf8-cp s i n))
             (nxt (uni-utf8-next s i n)))
        (decomp-str-go s nxt n compat (push-decomp-cp cp compat acc)))))

  ;; UAX #15 Canonical Ordering: O(n + k log k) stable merge sort over contiguous ccc > 0 runs
  (def- ccc-rev-go ((xs (list (pair i64 i64))) (acc (list (pair i64 i64)))) -> (list (pair i64 i64))
    (if (null xs) acc (ccc-rev-go (cdr xs) (cons (car xs) acc))))

  (def- ccc-split-go ((xs (list (pair i64 i64))) (k i64) (acc (list (pair i64 i64)))) -> (pair (list (pair i64 i64)) (list (pair i64 i64)))
    (if (or (fx<= k 0) (null xs)) (cons (ccc-rev-go acc '()) xs)
      (ccc-split-go (cdr xs) (fx- k 1) (cons (car xs) acc))))

  (def- ccc-merge-go ((a (list (pair i64 i64))) (b (list (pair i64 i64))) (acc (list (pair i64 i64)))) -> (list (pair i64 i64))
    (cond
      ((null a) (ccc-rev-go acc b))
      ((null b) (ccc-rev-go acc a))
      ((fx<= (cdr (car a)) (cdr (car b))) (ccc-merge-go (cdr a) b (cons (car a) acc)))
      (t (ccc-merge-go a (cdr b) (cons (car b) acc)))))

  (def- ccc-msort ((xs (list (pair i64 i64))) (n i64)) -> (list (pair i64 i64))
    (if (fx<= n 1) xs
      (let* ((half (fx/ n 2))
             (sp (ccc-split-go xs half '()))
             (ls (ccc-msort (car sp) half))
             (rs (ccc-msort (cdr sp) (fx- n half))))
        (ccc-merge-go ls rs '()))))

  (def- ccc-scan-run-end ((v (pvec i64)) (i i64) (n i64)) -> i64
    (cond
      ((fx>= i n) i)
      ((fx> (uni-ccc (pvec-ref v i)) 0) (ccc-scan-run-end v (fx+ i 1) n))
      (t i)))

  (def- ccc-collect-run ((v (pvec i64)) (i i64) (end i64) (acc (list (pair i64 i64)))) -> (list (pair i64 i64))
    (if (fx>= i end) (ccc-rev-go acc '())
      (let ((cp (pvec-ref v i)))
        (ccc-collect-run v (fx+ i 1) end (cons (cons cp (uni-ccc cp)) acc)))))

  (def- ccc-push-sorted ((xs (list (pair i64 i64))) (out (pvec i64))) -> (pvec i64)
    (if (null xs) out
      (ccc-push-sorted (cdr xs) (pvec-push out (car (car xs))))))

  (def- reorder-ccc-go ((v (pvec i64)) (i i64) (n i64) (out (pvec i64))) -> (pvec i64)
    (if (fx>= i n) out
      (let* ((cp (pvec-ref v i))
             (cc (uni-ccc cp)))
        (if (fx= cc 0)
          (reorder-ccc-go v (fx+ i 1) n (pvec-push out cp))
          (let* ((end (ccc-scan-run-end v (fx+ i 1) n))
                 (rlen (fx- end i)))
            (if (fx= rlen 1)
              (reorder-ccc-go v end n (pvec-push out cp))
              (let* ((run (ccc-collect-run v i end '()))
                     (srt (ccc-msort run rlen)))
                (reorder-ccc-go v end n (ccc-push-sorted srt out)))))))))

  ;; UAX #15 Canonical Composition (blocked-starter rule D117)
  (def- compose-go ((src (pvec i64)) (i i64) (n i64) (out (pvec i64))
                    (starter-idx i64) (last-ccc i64)) -> (pvec i64)
    (if (fx>= i n) out
      (let* ((ch (pvec-ref src i))
             (cc (uni-ccc ch))
             (unblocked (and (fx>= starter-idx 0)
                             (or (fx< last-ccc 0) (fx< last-ccc cc))))
             (comp (if unblocked (uni-compose-pair (pvec-ref out starter-idx) ch) -1)))
        (if (fx>= comp 0)
          (compose-go src (fx+ i 1) n (pvec-set out starter-idx comp) starter-idx last-ccc)
          (let ((new-idx (pvec-len out))
                (out1 (pvec-push out ch)))
            (if (fx= cc 0)
              (compose-go src (fx+ i 1) n out1 new-idx -1)
              (compose-go src (fx+ i 1) n out1 starter-idx cc)))))))

  (def- encode-cps-go ((v (pvec i64)) (i i64) (n i64) (sb strbuf)) -> str
    (if (fx>= i n) (strbuf-to-str sb)
      (encode-cps-go v (fx+ i 1) n (uni-push-cp! sb (pvec-ref v i)))))

  (def- normalize-uax15 ((s str) (compat bool)) -> str
    (let* ((dec (decomp-str-go s 0 (len s) compat (pvec-empty)))
           (ord (reorder-ccc-go dec 0 (pvec-len dec) (pvec-empty)))
           (cmp (compose-go ord 0 (pvec-len ord) (pvec-empty) -1 -1)))
      (encode-cps-go cmp 0 (pvec-len cmp) (strbuf-new (fx+ (len s) 16)))))

  ;; Exact HuggingFace tokenizers (normalizer.rs:345 + unicode-normalization-alignments) offset-preserving NFC/NFKC:
  ;;   1. Decompose each input char into (cp, change): change=0 for first decomposed cp, change=+1 for expansions.
  ;;   2. Stable-sort contiguous ccc > 0 runs by ccc(cp), keeping (cp, change) pairs intact.
  ;;   3. Recompose starter (k.cp, k.chg) + (ch, chg) -> (comp, k.chg + chg - 1).
  ;;   4. Apply transform_range to per-character original alignment slots.
  (def- chg-rev-go ((xs (list (pair (pair i64 i64) i64))) (acc (list (pair (pair i64 i64) i64)))) -> (list (pair (pair i64 i64) i64))
    (if (null xs) acc (chg-rev-go (cdr xs) (cons (car xs) acc))))

  (def- chg-split-go ((xs (list (pair (pair i64 i64) i64))) (k i64) (acc (list (pair (pair i64 i64) i64)))) -> (pair (list (pair (pair i64 i64) i64)) (list (pair (pair i64 i64) i64)))
    (if (or (fx<= k 0) (null xs)) (cons (chg-rev-go acc '()) xs)
      (chg-split-go (cdr xs) (fx- k 1) (cons (car xs) acc))))

  (def- chg-merge-go ((a (list (pair (pair i64 i64) i64))) (b (list (pair (pair i64 i64) i64))) (acc (list (pair (pair i64 i64) i64)))) -> (list (pair (pair i64 i64) i64))
    (cond
      ((null a) (chg-rev-go acc b))
      ((null b) (chg-rev-go acc a))
      ((fx<= (cdr (car a)) (cdr (car b))) (chg-merge-go (cdr a) b (cons (car a) acc)))
      (t (chg-merge-go a (cdr b) (cons (car b) acc)))))

  (def- chg-msort ((xs (list (pair (pair i64 i64) i64))) (n i64)) -> (list (pair (pair i64 i64) i64))
    (if (fx<= n 1) xs
      (let* ((half (fx/ n 2))
             (sp (chg-split-go xs half '()))
             (ls (chg-msort (car sp) half))
             (rs (chg-msort (cdr sp) (fx- n half))))
        (chg-merge-go ls rs '()))))

  (def- push-seq-chg-go ((seq str) (off i64) (ln i64) (j i64)
                         (acc (pvec (pair i64 i64)))) -> (pvec (pair i64 i64))
    (if (fx>= j ln) acc
      (push-seq-chg-go seq off ln (fx+ j 1)
                       (pvec-push acc (cons (hex6 seq (fx* (fx+ off j) 6)) (if (fx= j 0) 0 1))))))

  (def- push-decomp-cp-chg ((cp i64) (compat bool)
                            (acc (pvec (pair i64 i64)))) -> (pvec (pair i64 i64))
    (if (and (fx>= cp 44032) (fx<= cp 55203))
      (let* ((sidx (fx- cp 44032))
             (l (fx+ 4352 (fx/ sidx 588)))
             (v (fx+ 4449 (fx/ (fxmod sidx 588) 28)))
             (tidx (fxmod sidx 28))
             (a1 (pvec-push (pvec-push acc (cons l 0)) (cons v 1))))
        (if (fx> tidx 0) (pvec-push a1 (cons (fx+ 4519 tidx) 1)) a1))
      (let* ((idx (if compat (tbl-nfkd-idx) (tbl-nfd-idx)))
             (n   (if compat (tbl-nfkd-n)   (tbl-nfd-n)))
             (seq (if compat (tbl-nfkd-seq) (tbl-nfd-seq)))
             (hit (map-find-go idx cp 0 (fx- n 1))))
        (if (fx< hit 0)
          (pvec-push acc (cons cp 0))
          (let* ((base (fx* hit 14))
                 (off (hex6 idx (fx+ base 6)))
                 (ln  (hex2 idx (fx+ base 12))))
            (push-seq-chg-go seq off ln 0 acc))))))

  (def- collect-char-offs-go ((s str) (offs (pvec i64)) (i i64) (n i64) (acc (pvec i64))) -> (pvec i64)
    (if (fx>= i n) acc
      (let ((nxt (uni-utf8-next s i n)))
        (collect-char-offs-go s offs nxt n (pvec-push acc (pvec-ref offs i))))))

  (def- decomp-str-chg-go ((s str) (i i64) (n i64) (compat bool)
                           (acc (pvec (pair i64 i64)))) -> (pvec (pair i64 i64))
    (if (fx>= i n) acc
      (let* ((cp (uni-utf8-cp s i n))
             (nxt (uni-utf8-next s i n)))
        (decomp-str-chg-go s nxt n compat (push-decomp-cp-chg cp compat acc)))))

  (def- chg-scan-run-end ((v (pvec (pair i64 i64))) (i i64) (n i64)) -> i64
    (cond
      ((fx>= i n) i)
      ((fx> (uni-ccc (car (pvec-ref v i))) 0)
       (chg-scan-run-end v (fx+ i 1) n))
      (t i)))

  (def- chg-collect-run ((v (pvec (pair i64 i64))) (i i64) (end i64)
                         (acc (list (pair (pair i64 i64) i64)))) -> (list (pair (pair i64 i64) i64))
    (if (fx>= i end) (chg-rev-go acc '())
      (let ((item (pvec-ref v i)))
        (chg-collect-run v (fx+ i 1) end (cons (cons item (uni-ccc (car item))) acc)))))

  (def- chg-push-sorted ((xs (list (pair (pair i64 i64) i64)))
                         (out (pvec (pair i64 i64)))) -> (pvec (pair i64 i64))
    (if (null xs) out
      (chg-push-sorted (cdr xs) (pvec-push out (car (car xs))))))

  (def- reorder-ccc-chg-go ((v (pvec (pair i64 i64))) (i i64) (n i64)
                            (out (pvec (pair i64 i64)))) -> (pvec (pair i64 i64))
    (if (fx>= i n) out
      (let* ((item (pvec-ref v i))
             (cc (uni-ccc (car item))))
        (if (fx= cc 0)
          (reorder-ccc-chg-go v (fx+ i 1) n (pvec-push out item))
          (let* ((end (chg-scan-run-end v (fx+ i 1) n))
                 (rlen (fx- end i)))
            (if (fx= rlen 1)
              (reorder-ccc-chg-go v end n (pvec-push out item))
              (let* ((run (chg-collect-run v i end '()))
                     (srt (chg-msort run rlen)))
                (reorder-ccc-chg-go v end n (chg-push-sorted srt out)))))))))

  (def- compose-chg-go ((src (pvec (pair i64 i64))) (i i64) (n i64)
                        (out (pvec (pair i64 i64))) (starter-idx i64) (last-ccc i64)) -> (pvec (pair i64 i64))
    (if (fx>= i n) out
      (let* ((item (pvec-ref src i))
             (ch (car item))
             (chg (cdr item))
             (cc (uni-ccc ch))
             (unblocked (and (fx>= starter-idx 0)
                             (or (fx< last-ccc 0) (fx< last-ccc cc))))
             (st-item (if unblocked (pvec-ref out starter-idx) (cons 0 0)))
             (comp (if unblocked (uni-compose-pair (car st-item) ch) -1)))
        (if (fx>= comp 0)
          (compose-chg-go src (fx+ i 1) n
                          (pvec-set out starter-idx (cons comp (fx- (fx+ (cdr st-item) chg) 1)))
                          starter-idx last-ccc)
          (let ((new-idx (pvec-len out))
                (out1 (pvec-push out item)))
            (if (fx= cc 0)
              (compose-chg-go src (fx+ i 1) n out1 new-idx -1)
              (compose-chg-go src (fx+ i 1) n out1 starter-idx cc)))))))

  (def- cp-utf8-len ((cp i64)) -> i64
    (cond
      ((or (fx< cp 0) (fx> cp 1114111) (and (fx>= cp 55296) (fx<= cp 57343)))
       3)
      ((fx< cp 128) 1)
      ((fx< cp 2048) 2)
      ((fx< cp 65536) 3)
      (t 4)))

  (def- push-n-offs ((v i64) (k i64) (acc (pvec i64))) -> (pvec i64)
    (if (fx<= k 0) acc (push-n-offs v (fx- k 1) (pvec-push acc v))))

  (def- apply-chg-offs-go ((v (pvec (pair i64 i64))) (i i64) (n i64)
                           (coffs (pvec i64)) (nc i64) (cidx i64)
                           (sb strbuf) (oacc (pvec i64))) -> (pair str (pvec i64))
    (if (fx>= i n)
      (cons (strbuf-to-str sb) oacc)
      (let* ((item (pvec-ref v i))
             (cp (car item))
             (chg (cdr item))
             (align
               (cond
                 ((fx> chg 0)
                  (if (fx< cidx 1) 0 (pvec-ref coffs (fx- cidx 1))))
                 ((fx< cidx nc) (pvec-ref coffs cidx))
                 (t 0)))
             (nxt-cidx (if (fx> chg 0) cidx (fx- (fx+ cidx 1) chg))))
        (apply-chg-offs-go v (fx+ i 1) n coffs nc nxt-cidx
                           (uni-push-cp! sb cp)
                           (push-n-offs align (cp-utf8-len cp) oacc)))))

  (def- normalize-uax15-offs ((s str) (offs (pvec i64)) (compat bool)) -> (pair str (pvec i64))
    (let* ((n (len s))
           (coffs (collect-char-offs-go s offs 0 n (pvec-empty)))
           (dec (decomp-str-chg-go s 0 n compat (pvec-empty)))
           (ord (reorder-ccc-chg-go dec 0 (pvec-len dec) (pvec-empty)))
           (cmp (compose-chg-go ord 0 (pvec-len ord) (pvec-empty) -1 -1)))
      (apply-chg-offs-go cmp 0 (pvec-len cmp) coffs (pvec-len coffs) 0
                         (strbuf-new (fx+ n 16)) (pvec-empty))))

  (def uni-nfc-with-offs ((s str) (offs (pvec i64))) -> (pair str (pvec i64))
    (normalize-uax15-offs s offs nil))

  (def uni-nfkc-with-offs ((s str) (offs (pvec i64))) -> (pair str (pvec i64))
    (normalize-uax15-offs s offs t))

  (def uni-nfc-str ((s str)) -> str
    (normalize-uax15 s nil))

  (def uni-nfkc-str ((s str)) -> str
    (normalize-uax15 s t)))
""")

    out_path = pathlib.Path(__file__).resolve().parent / "diff_unicode_tables.aln"
    content = "".join(out)
    out_path.write_text(content, encoding="ascii")
    print(
        f"[OK] Generated {out_path} ({len(content)} bytes): "
        f"L={len(r_L)} N={len(r_N)} S={len(r_S)} lo={len(lower_entries)} "
        f"ccc={len(ccc_entries)} nfd={len(nfd_entries)} nfkd={len(nfkd_entries)} comp={len(comp_pairs)}"
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
