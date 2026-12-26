-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace OsNetIpv6Extracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (x : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_flag_p (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (let __xal_or := (aFxEq __xal_var_x (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_x (AVal.int 1))))

@[simp] def os_net_ipv6_access_os_net_v6_flag_p_typed (__xal_var_x : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_x) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_x) = (aFxWrap 1))))

/-- Alien type: (x : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_hextet_p (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (if aTruth (aFxGe __xal_var_x (AVal.int 0)) then (aFxLe __xal_var_x (AVal.int 65535)) else AVal.nil))

@[simp] def os_net_ipv6_access_os_net_v6_hextet_p_typed (__xal_var_x : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_x) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_x) <= (aFxWrap 65535))))

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> (h5 : Int) -> (h6 : Int) -> (h7 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_addrs_valid_p (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) (__xal_var_h5 : AVal) (__xal_var_h6 : AVal) (__xal_var_h7 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_h5) (aGuard (aIn61 __xal_var_h6) (aGuard (aIn61 __xal_var_h7) (if aTruth (os_net_ipv6_access_os_net_v6_hextet_p __xal_var_h0) then (if aTruth (os_net_ipv6_access_os_net_v6_hextet_p __xal_var_h1) then (if aTruth (os_net_ipv6_access_os_net_v6_hextet_p __xal_var_h2) then (if aTruth (os_net_ipv6_access_os_net_v6_hextet_p __xal_var_h3) then (if aTruth (os_net_ipv6_access_os_net_v6_hextet_p __xal_var_h4) then (if aTruth (os_net_ipv6_access_os_net_v6_hextet_p __xal_var_h5) then (if aTruth (os_net_ipv6_access_os_net_v6_hextet_p __xal_var_h6) then (os_net_ipv6_access_os_net_v6_hextet_p __xal_var_h7) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))))

def os_net_ipv6_access_os_net_v6_addrs_valid_p_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) (__xal_var_h5 : Int) (__xal_var_h6 : Int) (__xal_var_h7 : Int) : Bool :=
  (if _h : (os_net_ipv6_access_os_net_v6_hextet_p_typed __xal_var_h0) then (if _h : (os_net_ipv6_access_os_net_v6_hextet_p_typed __xal_var_h1) then (if _h : (os_net_ipv6_access_os_net_v6_hextet_p_typed __xal_var_h2) then (if _h : (os_net_ipv6_access_os_net_v6_hextet_p_typed __xal_var_h3) then (if _h : (os_net_ipv6_access_os_net_v6_hextet_p_typed __xal_var_h4) then (if _h : (os_net_ipv6_access_os_net_v6_hextet_p_typed __xal_var_h5) then (if _h : (os_net_ipv6_access_os_net_v6_hextet_p_typed __xal_var_h6) then (os_net_ipv6_access_os_net_v6_hextet_p_typed __xal_var_h7) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_zero80_p (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (if aTruth (aFxEq __xal_var_h0 (AVal.int 0)) then (if aTruth (aFxEq __xal_var_h1 (AVal.int 0)) then (if aTruth (aFxEq __xal_var_h2 (AVal.int 0)) then (if aTruth (aFxEq __xal_var_h3 (AVal.int 0)) then (aFxEq __xal_var_h4 (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

@[simp] def os_net_ipv6_access_os_net_v6_zero80_p_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_h0) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_h1) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h2) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h3) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h4) = (aFxWrap 0))))

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> (h5 : Int) -> (h6 : Int) -> (h7 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_unspecified_p (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) (__xal_var_h5 : AVal) (__xal_var_h6 : AVal) (__xal_var_h7 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_h5) (aGuard (aIn61 __xal_var_h6) (aGuard (aIn61 __xal_var_h7) (if aTruth (os_net_ipv6_access_os_net_v6_zero80_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4) then (if aTruth (aFxEq __xal_var_h5 (AVal.int 0)) then (if aTruth (aFxEq __xal_var_h6 (AVal.int 0)) then (aFxEq __xal_var_h7 (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil)))))))))

@[simp] def os_net_ipv6_access_os_net_v6_unspecified_p_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) (__xal_var_h5 : Int) (__xal_var_h6 : Int) (__xal_var_h7 : Int) : Bool :=
  ((((os_net_ipv6_access_os_net_v6_zero80_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4) && (decide ((aFxWrap __xal_var_h5) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h6) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h7) = (aFxWrap 0))))

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> (h5 : Int) -> (h6 : Int) -> (h7 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_loopback_p (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) (__xal_var_h5 : AVal) (__xal_var_h6 : AVal) (__xal_var_h7 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_h5) (aGuard (aIn61 __xal_var_h6) (aGuard (aIn61 __xal_var_h7) (if aTruth (os_net_ipv6_access_os_net_v6_zero80_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4) then (if aTruth (aFxEq __xal_var_h5 (AVal.int 0)) then (if aTruth (aFxEq __xal_var_h6 (AVal.int 0)) then (aFxEq __xal_var_h7 (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil)))))))))

@[simp] def os_net_ipv6_access_os_net_v6_loopback_p_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) (__xal_var_h5 : Int) (__xal_var_h6 : Int) (__xal_var_h7 : Int) : Bool :=
  ((((os_net_ipv6_access_os_net_v6_zero80_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4) && (decide ((aFxWrap __xal_var_h5) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h6) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h7) = (aFxWrap 1))))

/-- Alien type: (h0 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_multicast_p (__xal_var_h0 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (if aTruth (aFxGe __xal_var_h0 (AVal.int 65280)) then (aFxLe __xal_var_h0 (AVal.int 65535)) else AVal.nil))

@[simp] def os_net_ipv6_access_os_net_v6_multicast_p_typed (__xal_var_h0 : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_h0) >= (aFxWrap 65280))) && (decide ((aFxWrap __xal_var_h0) <= (aFxWrap 65535))))

/-- Alien type: (h0 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_link_local_p (__xal_var_h0 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (if aTruth (aFxGe __xal_var_h0 (AVal.int 65152)) then (aFxLe __xal_var_h0 (AVal.int 65215)) else AVal.nil))

@[simp] def os_net_ipv6_access_os_net_v6_link_local_p_typed (__xal_var_h0 : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_h0) >= (aFxWrap 65152))) && (decide ((aFxWrap __xal_var_h0) <= (aFxWrap 65215))))

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> (h5 : Int) -> (h6 : Int) -> (h7 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_mapped_v4_p (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) (__xal_var_h5 : AVal) (__xal_var_h6 : AVal) (__xal_var_h7 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_h5) (aGuard (aIn61 __xal_var_h6) (aGuard (aIn61 __xal_var_h7) (if aTruth (os_net_ipv6_access_os_net_v6_addrs_valid_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (if aTruth (os_net_ipv6_access_os_net_v6_zero80_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4) then (aFxEq __xal_var_h5 (AVal.int 65535)) else AVal.nil) else AVal.nil)))))))))

@[simp] def os_net_ipv6_access_os_net_v6_mapped_v4_p_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) (__xal_var_h5 : Int) (__xal_var_h6 : Int) (__xal_var_h7 : Int) : Bool :=
  (if _h : (os_net_ipv6_access_os_net_v6_addrs_valid_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (if _h : (os_net_ipv6_access_os_net_v6_zero80_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4) then (decide ((aFxWrap __xal_var_h5) = (aFxWrap 65535))) else false) else false)

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> (h5 : Int) -> (h6 : Int) -> (h7 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_nat64_p (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) (__xal_var_h5 : AVal) (__xal_var_h6 : AVal) (__xal_var_h7 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_h5) (aGuard (aIn61 __xal_var_h6) (aGuard (aIn61 __xal_var_h7) (if aTruth (os_net_ipv6_access_os_net_v6_addrs_valid_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (if aTruth (aFxEq __xal_var_h0 (AVal.int 100)) then (if aTruth (aFxEq __xal_var_h1 (AVal.int 65435)) then (if aTruth (aFxEq __xal_var_h2 (AVal.int 0)) then (if aTruth (aFxEq __xal_var_h3 (AVal.int 0)) then (if aTruth (aFxEq __xal_var_h4 (AVal.int 0)) then (aFxEq __xal_var_h5 (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))))

@[simp] def os_net_ipv6_access_os_net_v6_nat64_p_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) (__xal_var_h5 : Int) (__xal_var_h6 : Int) (__xal_var_h7 : Int) : Bool :=
  (((((((os_net_ipv6_access_os_net_v6_addrs_valid_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) && (decide ((aFxWrap __xal_var_h0) = (aFxWrap 100)))) && (decide ((aFxWrap __xal_var_h1) = (aFxWrap 65435)))) && (decide ((aFxWrap __xal_var_h2) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h3) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h4) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_h5) = (aFxWrap 0))))

/-- Alien type: (ver : Int) -> (next_hdr : Int) -> (hop_lim : Int) -> (udp_csum : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_hdr_ok (__xal_var_ver : AVal) (__xal_var_next_45_hdr : AVal) (__xal_var_hop_45_lim : AVal) (__xal_var_udp_45_csum : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ver) (aGuard (aIn61 __xal_var_next_45_hdr) (aGuard (aIn61 __xal_var_hop_45_lim) (aGuard (aIn61 __xal_var_udp_45_csum) (if aTruth (aFxEq __xal_var_ver (AVal.int 6)) then (if aTruth (let __xal_or := (aFxEq __xal_var_next_45_hdr (AVal.int 6)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_next_45_hdr (AVal.int 17)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_next_45_hdr (AVal.int 58)))) then (if aTruth (aFxGe __xal_var_hop_45_lim (AVal.int 1)) then (if aTruth (aFxLe __xal_var_hop_45_lim (AVal.int 255)) then (if aTruth (aFxGe __xal_var_udp_45_csum (AVal.int 0)) then (if aTruth (aFxLe __xal_var_udp_45_csum (AVal.int 65535)) then (let __xal_or := (aNot (aFxEq __xal_var_next_45_hdr (AVal.int 17))); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_udp_45_csum (AVal.int 1))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

def os_net_ipv6_access_os_net_v6_hdr_ok_typed (__xal_var_ver : Int) (__xal_var_next_45_hdr : Int) (__xal_var_hop_45_lim : Int) (__xal_var_udp_45_csum : Int) : Bool :=
  (((((((decide ((aFxWrap __xal_var_ver) = (aFxWrap 6))) && (((decide ((aFxWrap __xal_var_next_45_hdr) = (aFxWrap 6))) || (decide ((aFxWrap __xal_var_next_45_hdr) = (aFxWrap 17)))) || (decide ((aFxWrap __xal_var_next_45_hdr) = (aFxWrap 58))))) && (decide ((aFxWrap __xal_var_hop_45_lim) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_hop_45_lim) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_udp_45_csum) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_udp_45_csum) <= (aFxWrap 65535)))) && ((!(decide ((aFxWrap __xal_var_next_45_hdr) = (aFxWrap 17)))) || (decide ((aFxWrap __xal_var_udp_45_csum) >= (aFxWrap 1)))))

/-- Alien type: (icmp_type : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_icmp_type_ok (__xal_var_icmp_45_type : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_icmp_45_type) (let __xal_or := (aFxEq __xal_var_icmp_45_type (AVal.int 128)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_icmp_45_type (AVal.int 135)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_icmp_45_type (AVal.int 136)))))

@[simp] def os_net_ipv6_access_os_net_v6_icmp_type_ok_typed (__xal_var_icmp_45_type : Int) : Bool :=
  (((decide ((aFxWrap __xal_var_icmp_45_type) = (aFxWrap 128))) || (decide ((aFxWrap __xal_var_icmp_45_type) = (aFxWrap 135)))) || (decide ((aFxWrap __xal_var_icmp_45_type) = (aFxWrap 136))))

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> (h5 : Int) -> (h6 : Int) -> (h7 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_wire_addr_ok (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) (__xal_var_h5 : AVal) (__xal_var_h6 : AVal) (__xal_var_h7 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_h5) (aGuard (aIn61 __xal_var_h6) (aGuard (aIn61 __xal_var_h7) (if aTruth (os_net_ipv6_access_os_net_v6_addrs_valid_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (if aTruth (aNot (os_net_ipv6_access_os_net_v6_mapped_v4_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) then (aNot (os_net_ipv6_access_os_net_v6_nat64_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) else AVal.nil) else AVal.nil)))))))))

def os_net_ipv6_access_os_net_v6_wire_addr_ok_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) (__xal_var_h5 : Int) (__xal_var_h6 : Int) (__xal_var_h7 : Int) : Bool :=
  (if _h : (os_net_ipv6_access_os_net_v6_addrs_valid_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (if _h : (!(os_net_ipv6_access_os_net_v6_mapped_v4_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) then (!(os_net_ipv6_access_os_net_v6_nat64_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) else false) else false)

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> (h5 : Int) -> (h6 : Int) -> (h7 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_wire_admit_ok (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) (__xal_var_h5 : AVal) (__xal_var_h6 : AVal) (__xal_var_h7 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_h5) (aGuard (aIn61 __xal_var_h6) (aGuard (aIn61 __xal_var_h7) (os_net_ipv6_access_os_net_v6_wire_addr_ok __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)))))))))

@[simp] def os_net_ipv6_access_os_net_v6_wire_admit_ok_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) (__xal_var_h5 : Int) (__xal_var_h6 : Int) (__xal_var_h7 : Int) : Bool :=
  (os_net_ipv6_access_os_net_v6_wire_addr_ok_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> (h5 : Int) -> (h6 : Int) -> (h7 : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_wire_src_ok (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) (__xal_var_h5 : AVal) (__xal_var_h6 : AVal) (__xal_var_h7 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_h5) (aGuard (aIn61 __xal_var_h6) (aGuard (aIn61 __xal_var_h7) (if aTruth (os_net_ipv6_access_os_net_v6_wire_addr_ok __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (if aTruth (aNot (os_net_ipv6_access_os_net_v6_unspecified_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) then (if aTruth (aNot (os_net_ipv6_access_os_net_v6_loopback_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) then (aNot (os_net_ipv6_access_os_net_v6_multicast_p __xal_var_h0)) else AVal.nil) else AVal.nil) else AVal.nil)))))))))

def os_net_ipv6_access_os_net_v6_wire_src_ok_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) (__xal_var_h5 : Int) (__xal_var_h6 : Int) (__xal_var_h7 : Int) : Bool :=
  (if _h : (os_net_ipv6_access_os_net_v6_wire_addr_ok_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (if _h : (!(os_net_ipv6_access_os_net_v6_unspecified_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) then (if _h : (!(os_net_ipv6_access_os_net_v6_loopback_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) then (!(os_net_ipv6_access_os_net_v6_multicast_p_typed __xal_var_h0)) else false) else false) else false)

/-- Alien type: (h0 : Int) -> (h1 : Int) -> (h2 : Int) -> (h3 : Int) -> (h4 : Int) -> (h5 : Int) -> (h6 : Int) -> (h7 : Int) -> Int -/
def os_net_ipv6_access_os_net_v6_norm_family (__xal_var_h0 : AVal) (__xal_var_h1 : AVal) (__xal_var_h2 : AVal) (__xal_var_h3 : AVal) (__xal_var_h4 : AVal) (__xal_var_h5 : AVal) (__xal_var_h6 : AVal) (__xal_var_h7 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_h5) (aGuard (aIn61 __xal_var_h6) (aGuard (aIn61 __xal_var_h7) (aRet61 (if aTruth (aNot (os_net_ipv6_access_os_net_v6_addrs_valid_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) then (AVal.int (-1)) else (if aTruth (os_net_ipv6_access_os_net_v6_nat64_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (AVal.int (-1)) else (if aTruth (os_net_ipv6_access_os_net_v6_mapped_v4_p __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (AVal.int 4) else (AVal.int 6)))))))))))))

def os_net_ipv6_access_os_net_v6_norm_family_typed (__xal_var_h0 : Int) (__xal_var_h1 : Int) (__xal_var_h2 : Int) (__xal_var_h3 : Int) (__xal_var_h4 : Int) (__xal_var_h5 : Int) (__xal_var_h6 : Int) (__xal_var_h7 : Int) : Int :=
  (if _h : (!(os_net_ipv6_access_os_net_v6_addrs_valid_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7)) then (-1) else (if _h : (os_net_ipv6_access_os_net_v6_nat64_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then (-1) else (if _h : (os_net_ipv6_access_os_net_v6_mapped_v4_p_typed __xal_var_h0 __xal_var_h1 __xal_var_h2 __xal_var_h3 __xal_var_h4 __xal_var_h5 __xal_var_h6 __xal_var_h7) then 4 else 6)))

/-- Alien type: (raw_zone : Int) -> Int -/
def os_net_ipv6_access_os_net_v6_ifc_init (__xal_var_raw_45_zone : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_raw_45_zone) (aRet61 (if aTruth (aFxEq __xal_var_raw_45_zone (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxEq __xal_var_raw_45_zone (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxEq __xal_var_raw_45_zone (AVal.int 2)) then (AVal.int 4) else (if aTruth (aFxEq __xal_var_raw_45_zone (AVal.int 3)) then (AVal.int 3) else (AVal.int 0)))))))

@[simp] def os_net_ipv6_access_os_net_v6_ifc_init_typed (__xal_var_raw_45_zone : Int) : Int :=
  (if _h : (aFxWrap __xal_var_raw_45_zone) = (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_raw_45_zone) = (aFxWrap 1) then 1 else (if _h : (aFxWrap __xal_var_raw_45_zone) = (aFxWrap 2) then 4 else (if _h : (aFxWrap __xal_var_raw_45_zone) = (aFxWrap 3) then 3 else 0))))

/-- Alien type: (ifc_up : Int) -> (prefix_match : Int) -> (gw_present : Int) -> (cur_zone : Int) -> Int -/
def os_net_ipv6_access_os_net_v6_ifc_step (__xal_var_ifc_45_up : AVal) (__xal_var_prefix_45_match : AVal) (__xal_var_gw_45_present : AVal) (__xal_var_cur_45_zone : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ifc_45_up) (aGuard (aIn61 __xal_var_prefix_45_match) (aGuard (aIn61 __xal_var_gw_45_present) (aGuard (aIn61 __xal_var_cur_45_zone) (aRet61 (if aTruth (let __xal_or := (aNot (os_net_ipv6_access_os_net_v6_flag_p __xal_var_ifc_45_up)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_prefix_45_match (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_prefix_45_match (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNot (os_net_ipv6_access_os_net_v6_flag_p __xal_var_gw_45_present)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_cur_45_zone (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_cur_45_zone (AVal.int 4))))))) then (AVal.int 0) else (if aTruth (aFxEq __xal_var_cur_45_zone (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxEq __xal_var_prefix_45_match (AVal.int 2)) then (AVal.int 0) else (if aTruth (aFxEq __xal_var_cur_45_zone (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxEq __xal_var_cur_45_zone (AVal.int 2)) then (AVal.int 2) else (if aTruth (if aTruth (aFxEq __xal_var_ifc_45_up (AVal.int 1)) then (aFxEq __xal_var_prefix_45_match (AVal.int 1)) else AVal.nil) then (AVal.int 2) else (if aTruth (aFxEq __xal_var_cur_45_zone (AVal.int 3)) then (if aTruth (if aTruth (aFxEq __xal_var_ifc_45_up (AVal.int 1)) then (aFxEq __xal_var_gw_45_present (AVal.int 1)) else AVal.nil) then (AVal.int 3) else (AVal.int 0)) else __xal_var_cur_45_zone))))))))))))

def os_net_ipv6_access_os_net_v6_ifc_step_typed (__xal_var_ifc_45_up : Int) (__xal_var_prefix_45_match : Int) (__xal_var_gw_45_present : Int) (__xal_var_cur_45_zone : Int) : Int :=
  (if _h : (if _h : (!(os_net_ipv6_access_os_net_v6_flag_p_typed __xal_var_ifc_45_up)) then true else (if _h : (aFxWrap __xal_var_prefix_45_match) < (aFxWrap 0) then true else (if _h : (aFxWrap __xal_var_prefix_45_match) > (aFxWrap 2) then true else (if _h : (!(os_net_ipv6_access_os_net_v6_flag_p_typed __xal_var_gw_45_present)) then true else (if _h : (aFxWrap __xal_var_cur_45_zone) < (aFxWrap 0) then true else (decide ((aFxWrap __xal_var_cur_45_zone) > (aFxWrap 4)))))))) then 0 else (if _h : (aFxWrap __xal_var_cur_45_zone) = (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_prefix_45_match) = (aFxWrap 2) then 0 else (if _h : (aFxWrap __xal_var_cur_45_zone) = (aFxWrap 1) then 1 else (if _h : (aFxWrap __xal_var_cur_45_zone) = (aFxWrap 2) then 2 else (if _h : ((decide ((aFxWrap __xal_var_ifc_45_up) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_prefix_45_match) = (aFxWrap 1)))) then 2 else (if _h : (aFxWrap __xal_var_cur_45_zone) = (aFxWrap 3) then (if _h : ((decide ((aFxWrap __xal_var_ifc_45_up) = (aFxWrap 1))) && (decide ((aFxWrap __xal_var_gw_45_present) = (aFxWrap 1)))) then 3 else 0) else __xal_var_cur_45_zone)))))))

/-- Alien type: (acc_zone : Int) -> Int -/
def os_net_ipv6_access_os_net_v6_ifc_finalize (__xal_var_acc_45_zone : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_acc_45_zone) (aRet61 (if aTruth (aFxEq __xal_var_acc_45_zone (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxEq __xal_var_acc_45_zone (AVal.int 2)) then (AVal.int 2) else (if aTruth (aFxEq __xal_var_acc_45_zone (AVal.int 3)) then (AVal.int 3) else (AVal.int 0))))))

@[simp] def os_net_ipv6_access_os_net_v6_ifc_finalize_typed (__xal_var_acc_45_zone : Int) : Int :=
  (if _h : (aFxWrap __xal_var_acc_45_zone) = (aFxWrap 1) then 1 else (if _h : (aFxWrap __xal_var_acc_45_zone) = (aFxWrap 2) then 2 else (if _h : (aFxWrap __xal_var_acc_45_zone) = (aFxWrap 3) then 3 else 0)))

/-- Alien type: (ptb_mtu : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_ptb_admit_p (__xal_var_ptb_45_mtu : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ptb_45_mtu) (if aTruth (aFxLt __xal_var_ptb_45_mtu (AVal.int 0)) then (aFxGt __xal_var_ptb_45_mtu (AVal.int 0)) else AVal.nil))

@[simp] def os_net_ipv6_access_os_net_v6_ptb_admit_p_typed (__xal_var_ptb_45_mtu : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_ptb_45_mtu) < (aFxWrap 0))) && (decide ((aFxWrap __xal_var_ptb_45_mtu) > (aFxWrap 0))))

/-- Alien type: (on_link : Int) -> (ifc_mtu : Int) -> (ptb_mtu : Int) -> Int -/
def os_net_ipv6_access_os_net_v6_pmtu_clamp (__xal_var_on_45_link : AVal) (__xal_var_ifc_45_mtu : AVal) (__xal_var_ptb_45_mtu : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_on_45_link) (aGuard (aIn61 __xal_var_ifc_45_mtu) (aGuard (aIn61 __xal_var_ptb_45_mtu) (aRet61 (if aTruth (aNot (aFxEq __xal_var_on_45_link (AVal.int 1))) then (AVal.int 1280) else (if aTruth (aFxLt __xal_var_ifc_45_mtu (AVal.int 1280)) then (AVal.int 1280) else (if aTruth (aFxGt __xal_var_ifc_45_mtu (AVal.int 1500)) then (if aTruth (if aTruth (aFxGe __xal_var_ptb_45_mtu (AVal.int 1280)) then (aFxLt __xal_var_ptb_45_mtu (AVal.int 1500)) else AVal.nil) then __xal_var_ptb_45_mtu else (AVal.int 1500)) else (if aTruth (if aTruth (aFxGe __xal_var_ptb_45_mtu (AVal.int 1280)) then (aFxLt __xal_var_ptb_45_mtu __xal_var_ifc_45_mtu) else AVal.nil) then __xal_var_ptb_45_mtu else __xal_var_ifc_45_mtu))))))))

def os_net_ipv6_access_os_net_v6_pmtu_clamp_typed (__xal_var_on_45_link : Int) (__xal_var_ifc_45_mtu : Int) (__xal_var_ptb_45_mtu : Int) : Int :=
  (if _h : (!(decide ((aFxWrap __xal_var_on_45_link) = (aFxWrap 1)))) then 1280 else (if _h : (aFxWrap __xal_var_ifc_45_mtu) < (aFxWrap 1280) then 1280 else (if _h : (aFxWrap __xal_var_ifc_45_mtu) > (aFxWrap 1500) then (if _h : ((decide ((aFxWrap __xal_var_ptb_45_mtu) >= (aFxWrap 1280))) && (decide ((aFxWrap __xal_var_ptb_45_mtu) < (aFxWrap 1500)))) then __xal_var_ptb_45_mtu else 1500) else (if _h : ((decide ((aFxWrap __xal_var_ptb_45_mtu) >= (aFxWrap 1280))) && (decide ((aFxWrap __xal_var_ptb_45_mtu) < (aFxWrap __xal_var_ifc_45_mtu)))) then __xal_var_ptb_45_mtu else __xal_var_ifc_45_mtu))))

/-- Alien type: (on_link : Int) -> (ifc_mtu : Int) -> Int -/
def os_net_ipv6_access_os_net_v6_pmtu_mss (__xal_var_on_45_link : AVal) (__xal_var_ifc_45_mtu : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_on_45_link) (aGuard (aIn61 __xal_var_ifc_45_mtu) (aRet61 (aFxSub (os_net_ipv6_access_os_net_v6_pmtu_clamp __xal_var_on_45_link __xal_var_ifc_45_mtu (AVal.int 0)) (AVal.int 60)))))

@[simp] def os_net_ipv6_access_os_net_v6_pmtu_mss_typed (__xal_var_on_45_link : Int) (__xal_var_ifc_45_mtu : Int) : Int :=
  (aFxSubInt (os_net_ipv6_access_os_net_v6_pmtu_clamp_typed __xal_var_on_45_link __xal_var_ifc_45_mtu 0) 60)

/-- Alien type: (on_link : Int) -> (ifc_mtu : Int) -> (peer_mss : Int) -> Int -/
def os_net_ipv6_access_os_net_v6_mss_clamp (__xal_var_on_45_link : AVal) (__xal_var_ifc_45_mtu : AVal) (__xal_var_peer_45_mss : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_on_45_link) (aGuard (aIn61 __xal_var_ifc_45_mtu) (aGuard (aIn61 __xal_var_peer_45_mss) (aRet61 (let __xal_var_local_45_mss := (os_net_ipv6_access_os_net_v6_pmtu_mss __xal_var_on_45_link __xal_var_ifc_45_mtu); (if aTruth (aFxLe __xal_var_peer_45_mss (AVal.int 1220)) then (AVal.int 1220) else (if aTruth (aFxGt __xal_var_peer_45_mss __xal_var_local_45_mss) then __xal_var_local_45_mss else __xal_var_peer_45_mss)))))))

@[simp] def os_net_ipv6_access_os_net_v6_mss_clamp_typed (__xal_var_on_45_link : Int) (__xal_var_ifc_45_mtu : Int) (__xal_var_peer_45_mss : Int) : Int :=
  (let __xal_var_local_45_mss := (os_net_ipv6_access_os_net_v6_pmtu_mss_typed __xal_var_on_45_link __xal_var_ifc_45_mtu); (if _h : (aFxWrap __xal_var_peer_45_mss) <= (aFxWrap 1220) then 1220 else (if _h : (aFxWrap __xal_var_peer_45_mss) > (aFxWrap __xal_var_local_45_mss) then __xal_var_local_45_mss else __xal_var_peer_45_mss)))

/-- Alien type: (hop_lim : Int) -> (solicited : Int) -> (tlla_eq_eth : Int) -> (entry_pending : Int) -> (ifc_ep_match : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_ndp_na_ok (__xal_var_hop_45_lim : AVal) (__xal_var_solicited : AVal) (__xal_var_tlla_45_eq_45_eth : AVal) (__xal_var_entry_45_pending : AVal) (__xal_var_ifc_45_ep_45_match : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hop_45_lim) (aGuard (aIn61 __xal_var_solicited) (aGuard (aIn61 __xal_var_tlla_45_eq_45_eth) (aGuard (aIn61 __xal_var_entry_45_pending) (aGuard (aIn61 __xal_var_ifc_45_ep_45_match) (if aTruth (aFxEq __xal_var_hop_45_lim (AVal.int 255)) then (if aTruth (aFxEq __xal_var_solicited (AVal.int 1)) then (if aTruth (aFxEq __xal_var_tlla_45_eq_45_eth (AVal.int 1)) then (if aTruth (aFxEq __xal_var_entry_45_pending (AVal.int 1)) then (aFxEq __xal_var_ifc_45_ep_45_match (AVal.int 1)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

@[simp] def os_net_ipv6_access_os_net_v6_ndp_na_ok_typed (__xal_var_hop_45_lim : Int) (__xal_var_solicited : Int) (__xal_var_tlla_45_eq_45_eth : Int) (__xal_var_entry_45_pending : Int) (__xal_var_ifc_45_ep_45_match : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_hop_45_lim) = (aFxWrap 255))) && (decide ((aFxWrap __xal_var_solicited) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_tlla_45_eq_45_eth) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_entry_45_pending) = (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ifc_45_ep_45_match) = (aFxWrap 1))))

/-- Alien type: (hop_lim : Int) -> (solicited : Int) -> (tlla_eq_eth : Int) -> (entry_pending : Int) -> (ifc_ep_match : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_ndp_pending_ok (__xal_var_hop_45_lim : AVal) (__xal_var_solicited : AVal) (__xal_var_tlla_45_eq_45_eth : AVal) (__xal_var_entry_45_pending : AVal) (__xal_var_ifc_45_ep_45_match : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_hop_45_lim) (aGuard (aIn61 __xal_var_solicited) (aGuard (aIn61 __xal_var_tlla_45_eq_45_eth) (aGuard (aIn61 __xal_var_entry_45_pending) (aGuard (aIn61 __xal_var_ifc_45_ep_45_match) (os_net_ipv6_access_os_net_v6_ndp_na_ok __xal_var_hop_45_lim __xal_var_solicited __xal_var_tlla_45_eq_45_eth __xal_var_entry_45_pending __xal_var_ifc_45_ep_45_match))))))

@[simp] def os_net_ipv6_access_os_net_v6_ndp_pending_ok_typed (__xal_var_hop_45_lim : Int) (__xal_var_solicited : Int) (__xal_var_tlla_45_eq_45_eth : Int) (__xal_var_entry_45_pending : Int) (__xal_var_ifc_45_ep_45_match : Int) : Bool :=
  (os_net_ipv6_access_os_net_v6_ndp_na_ok_typed __xal_var_hop_45_lim __xal_var_solicited __xal_var_tlla_45_eq_45_eth __xal_var_entry_45_pending __xal_var_ifc_45_ep_45_match)

/-- Alien type: (cache_cnt : Int) -> (max_entries : Int) -> (pending_cnt : Int) -> (max_pending : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_ndp_cache_ok (__xal_var_cache_45_cnt : AVal) (__xal_var_max_45_entries : AVal) (__xal_var_pending_45_cnt : AVal) (__xal_var_max_45_pending : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cache_45_cnt) (aGuard (aIn61 __xal_var_max_45_entries) (aGuard (aIn61 __xal_var_pending_45_cnt) (aGuard (aIn61 __xal_var_max_45_pending) (if aTruth (aFxGe __xal_var_max_45_entries (AVal.int 1)) then (if aTruth (aFxLe __xal_var_max_45_entries (AVal.int 256)) then (if aTruth (aFxGe __xal_var_max_45_pending (AVal.int 1)) then (if aTruth (aFxLe __xal_var_max_45_pending (AVal.int 32)) then (if aTruth (aFxLe __xal_var_max_45_pending __xal_var_max_45_entries) then (if aTruth (aFxGe __xal_var_cache_45_cnt (AVal.int 0)) then (if aTruth (aFxLe __xal_var_cache_45_cnt __xal_var_max_45_entries) then (if aTruth (aFxGe __xal_var_pending_45_cnt (AVal.int 0)) then (if aTruth (aFxLe __xal_var_pending_45_cnt __xal_var_max_45_pending) then (aFxLe __xal_var_pending_45_cnt __xal_var_cache_45_cnt) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

def os_net_ipv6_access_os_net_v6_ndp_cache_ok_typed (__xal_var_cache_45_cnt : Int) (__xal_var_max_45_entries : Int) (__xal_var_pending_45_cnt : Int) (__xal_var_max_45_pending : Int) : Bool :=
  ((((((((((decide ((aFxWrap __xal_var_max_45_entries) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_max_45_entries) <= (aFxWrap 256)))) && (decide ((aFxWrap __xal_var_max_45_pending) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_max_45_pending) <= (aFxWrap 32)))) && (decide ((aFxWrap __xal_var_max_45_pending) <= (aFxWrap __xal_var_max_45_entries)))) && (decide ((aFxWrap __xal_var_cache_45_cnt) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_cache_45_cnt) <= (aFxWrap __xal_var_max_45_entries)))) && (decide ((aFxWrap __xal_var_pending_45_cnt) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_pending_45_cnt) <= (aFxWrap __xal_var_max_45_pending)))) && (decide ((aFxWrap __xal_var_pending_45_cnt) <= (aFxWrap __xal_var_cache_45_cnt))))

/-- Alien type: (cache_cnt : Int) -> (quarantined : Int) -> (ifc_fenced : Int) -> Bool -/
def os_net_ipv6_access_os_net_v6_ndp_tx_ok (__xal_var_cache_45_cnt : AVal) (__xal_var_quarantined : AVal) (__xal_var_ifc_45_fenced : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cache_45_cnt) (aGuard (aIn61 __xal_var_quarantined) (aGuard (aIn61 __xal_var_ifc_45_fenced) (if aTruth (aFxGe __xal_var_cache_45_cnt (AVal.int 0)) then (if aTruth (aFxLe __xal_var_cache_45_cnt (AVal.int 256)) then (if aTruth (aFxEq __xal_var_quarantined (AVal.int 0)) then (aFxEq __xal_var_ifc_45_fenced (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def os_net_ipv6_access_os_net_v6_ndp_tx_ok_typed (__xal_var_cache_45_cnt : Int) (__xal_var_quarantined : Int) (__xal_var_ifc_45_fenced : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_cache_45_cnt) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_cache_45_cnt) <= (aFxWrap 256)))) && (decide ((aFxWrap __xal_var_quarantined) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ifc_45_fenced) = (aFxWrap 0))))

end OsNetIpv6Extracted
