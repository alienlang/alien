-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace MediaExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (ct : Int) -> (bd : Int) -> Bool -/
def png_geom_valid_ct_bd_p (__xal_var_ct : AVal) (__xal_var_bd : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ct) (aGuard (aIn61 __xal_var_bd) (if aTruth (aFxEq __xal_var_ct (AVal.int 0)) then (let __xal_or := (aFxEq __xal_var_bd (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bd (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bd (AVal.int 4)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bd (AVal.int 8)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bd (AVal.int 16)))))) else (if aTruth (aFxEq __xal_var_ct (AVal.int 3)) then (let __xal_or := (aFxEq __xal_var_bd (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bd (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bd (AVal.int 4)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bd (AVal.int 8))))) else (if aTruth (let __xal_or := (aFxEq __xal_var_ct (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_ct (AVal.int 4)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_ct (AVal.int 6)))) then (let __xal_or := (aFxEq __xal_var_bd (AVal.int 8)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bd (AVal.int 16))) else AVal.nil)))))

def png_geom_valid_ct_bd_p_typed (__xal_var_ct : Int) (__xal_var_bd : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_ct) = (aFxWrap 0) then (((((decide ((aFxWrap __xal_var_bd) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_bd) = (aFxWrap 2)))) || (decide ((aFxWrap __xal_var_bd) = (aFxWrap 4)))) || (decide ((aFxWrap __xal_var_bd) = (aFxWrap 8)))) || (decide ((aFxWrap __xal_var_bd) = (aFxWrap 16)))) else (if _h : (aFxWrap __xal_var_ct) = (aFxWrap 3) then ((((decide ((aFxWrap __xal_var_bd) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_bd) = (aFxWrap 2)))) || (decide ((aFxWrap __xal_var_bd) = (aFxWrap 4)))) || (decide ((aFxWrap __xal_var_bd) = (aFxWrap 8)))) else (if _h : (((decide ((aFxWrap __xal_var_ct) = (aFxWrap 2))) || (decide ((aFxWrap __xal_var_ct) = (aFxWrap 4)))) || (decide ((aFxWrap __xal_var_ct) = (aFxWrap 6)))) then ((decide ((aFxWrap __xal_var_bd) = (aFxWrap 8))) || (decide ((aFxWrap __xal_var_bd) = (aFxWrap 16)))) else false)))

/-- Alien type: (ct : Int) -> Int -/
def png_geom_raw_channels (__xal_var_ct : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ct) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_ct (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_ct (AVal.int 3))) then (AVal.int 1) else (if aTruth (aFxEq __xal_var_ct (AVal.int 2)) then (AVal.int 3) else (if aTruth (aFxEq __xal_var_ct (AVal.int 4)) then (AVal.int 2) else (AVal.int 4))))))

@[simp] def png_geom_raw_channels_typed (__xal_var_ct : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_ct) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_ct) = (aFxWrap 3)))) then 1 else (if _h : (aFxWrap __xal_var_ct) = (aFxWrap 2) then 3 else (if _h : (aFxWrap __xal_var_ct) = (aFxWrap 4) then 2 else 4)))

/-- Alien type: (w : Int) -> (ct : Int) -> (bd : Int) -> Int -/
def png_geom_raw_row_bytes (__xal_var_w : AVal) (__xal_var_ct : AVal) (__xal_var_bd : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_ct) (aGuard (aIn61 __xal_var_bd) (aRet61 (aFxShr (aFxAdd (aFxMul (aFxMul __xal_var_w (png_geom_raw_channels __xal_var_ct)) __xal_var_bd) (AVal.int 7)) (AVal.int 3))))))

@[simp] def png_geom_raw_row_bytes_typed (__xal_var_w : Int) (__xal_var_ct : Int) (__xal_var_bd : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxMulInt (aFxMulInt __xal_var_w (png_geom_raw_channels_typed __xal_var_ct)) __xal_var_bd) 7) 3)

/-- Alien type: (ct : Int) -> (bd : Int) -> Int -/
def png_geom_filter_bpp (__xal_var_ct : AVal) (__xal_var_bd : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ct) (aGuard (aIn61 __xal_var_bd) (aRet61 (let __xal_var_b := (aFxShr (aFxAdd (aFxMul (png_geom_raw_channels __xal_var_ct) __xal_var_bd) (AVal.int 7)) (AVal.int 3)); (if aTruth (aFxLt __xal_var_b (AVal.int 1)) then (AVal.int 1) else __xal_var_b)))))

@[simp] def png_geom_filter_bpp_typed (__xal_var_ct : Int) (__xal_var_bd : Int) : Int :=
  (let __xal_var_b := (aFxShrInt (aFxAddInt (aFxMulInt (png_geom_raw_channels_typed __xal_var_ct) __xal_var_bd) 7) 3); (if _h : (aFxWrap __xal_var_b) < (aFxWrap 1) then 1 else __xal_var_b))

/-- Alien type: (w : Int) -> (ct : Int) -> (bd : Int) -> Int -/
def png_geom_row_span (__xal_var_w : AVal) (__xal_var_ct : AVal) (__xal_var_bd : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_ct) (aGuard (aIn61 __xal_var_bd) (aRet61 (aFxAdd (AVal.int 1) (png_geom_raw_row_bytes __xal_var_w __xal_var_ct __xal_var_bd))))))

@[simp] def png_geom_row_span_typed (__xal_var_w : Int) (__xal_var_ct : Int) (__xal_var_bd : Int) : Int :=
  (aFxAddInt 1 (png_geom_raw_row_bytes_typed __xal_var_w __xal_var_ct __xal_var_bd))

/-- Alien type: (h : Int) -> (rb : Int) -> Int -/
def png_geom_capped_product (__xal_var_h : AVal) (__xal_var_rb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_rb) (aRet61 (if aTruth (aFxGt __xal_var_rb (AVal.int 2147483648)) then (AVal.int (-1)) else (if aTruth (aFxLe __xal_var_h (AVal.int 268435456)) then (if aTruth (aFxGt (aFxMul __xal_var_h __xal_var_rb) (AVal.int 2147483648)) then (AVal.int (-1)) else (aFxMul __xal_var_h __xal_var_rb)) else (if aTruth (aFxGe __xal_var_rb (AVal.int 8)) then (AVal.int (-1)) else (if aTruth (aFxGt (aFxMul __xal_var_h __xal_var_rb) (AVal.int 2147483648)) then (AVal.int (-1)) else (aFxMul __xal_var_h __xal_var_rb))))))))

@[simp] def png_geom_capped_product_typed (__xal_var_h : Int) (__xal_var_rb : Int) : Int :=
  (if _h : (aFxWrap __xal_var_rb) > (aFxWrap 2147483648) then (-1) else (if _h : (aFxWrap __xal_var_h) <= (aFxWrap 268435456) then (if _h : (aFxWrap (aFxMulInt __xal_var_h __xal_var_rb)) > (aFxWrap 2147483648) then (-1) else (aFxMulInt __xal_var_h __xal_var_rb)) else (if _h : (aFxWrap __xal_var_rb) >= (aFxWrap 8) then (-1) else (if _h : (aFxWrap (aFxMulInt __xal_var_h __xal_var_rb)) > (aFxWrap 2147483648) then (-1) else (aFxMulInt __xal_var_h __xal_var_rb)))))

/-- Alien type: (p : Int) -> Int -/
def png_geom_a7_x0 (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aRet61 (if aTruth (aFxEq __xal_var_p (AVal.int 1)) then (AVal.int 4) else (if aTruth (aFxEq __xal_var_p (AVal.int 3)) then (AVal.int 2) else (if aTruth (aFxEq __xal_var_p (AVal.int 5)) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def png_geom_a7_x0_typed (__xal_var_p : Int) : Int :=
  (if _h : (aFxWrap __xal_var_p) = (aFxWrap 1) then 4 else (if _h : (aFxWrap __xal_var_p) = (aFxWrap 3) then 2 else (if _h : (aFxWrap __xal_var_p) = (aFxWrap 5) then 1 else 0)))

/-- Alien type: (p : Int) -> Int -/
def png_geom_a7_y0 (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aRet61 (if aTruth (aFxEq __xal_var_p (AVal.int 2)) then (AVal.int 4) else (if aTruth (aFxEq __xal_var_p (AVal.int 4)) then (AVal.int 2) else (if aTruth (aFxEq __xal_var_p (AVal.int 6)) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def png_geom_a7_y0_typed (__xal_var_p : Int) : Int :=
  (if _h : (aFxWrap __xal_var_p) = (aFxWrap 2) then 4 else (if _h : (aFxWrap __xal_var_p) = (aFxWrap 4) then 2 else (if _h : (aFxWrap __xal_var_p) = (aFxWrap 6) then 1 else 0)))

/-- Alien type: (p : Int) -> Int -/
def png_geom_a7_dx (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 1))) then (AVal.int 8) else (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 2)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 3))) then (AVal.int 4) else (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 4)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 5))) then (AVal.int 2) else (AVal.int 1))))))

@[simp] def png_geom_a7_dx_typed (__xal_var_p : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_p) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 1)))) then 8 else (if _h : ((decide ((aFxWrap __xal_var_p) = (aFxWrap 2))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 3)))) then 4 else (if _h : ((decide ((aFxWrap __xal_var_p) = (aFxWrap 4))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 5)))) then 2 else 1)))

/-- Alien type: (p : Int) -> Int -/
def png_geom_a7_dy (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_p (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 2)))) then (AVal.int 8) else (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 3)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 4))) then (AVal.int 4) else (AVal.int 2)))))

@[simp] def png_geom_a7_dy_typed (__xal_var_p : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_p) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 2)))) then 8 else (if _h : ((decide ((aFxWrap __xal_var_p) = (aFxWrap 3))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 4)))) then 4 else 2))

/-- Alien type: (p : Int) -> Int -/
def png_geom_a7_kx (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 1))) then (AVal.int 3) else (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 2)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 3))) then (AVal.int 2) else (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 4)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 5))) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def png_geom_a7_kx_typed (__xal_var_p : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_p) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 1)))) then 3 else (if _h : ((decide ((aFxWrap __xal_var_p) = (aFxWrap 2))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 3)))) then 2 else (if _h : ((decide ((aFxWrap __xal_var_p) = (aFxWrap 4))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 5)))) then 1 else 0)))

/-- Alien type: (p : Int) -> Int -/
def png_geom_a7_ky (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_p (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 2)))) then (AVal.int 3) else (if aTruth (let __xal_or := (aFxEq __xal_var_p (AVal.int 3)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_p (AVal.int 4))) then (AVal.int 2) else (AVal.int 1)))))

@[simp] def png_geom_a7_ky_typed (__xal_var_p : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_p) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 2)))) then 3 else (if _h : ((decide ((aFxWrap __xal_var_p) = (aFxWrap 3))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 4)))) then 2 else 1))

/-- Alien type: (n : Int) -> (start : Int) -> (k : Int) -> (add : Int) -> Int -/
def png_geom_dim (__xal_var_n : AVal) (__xal_var_start : AVal) (__xal_var_k : AVal) (__xal_var_add : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_start) (aGuard (aIn61 __xal_var_k) (aGuard (aIn61 __xal_var_add) (aRet61 (if aTruth (aFxLe __xal_var_n __xal_var_start) then (AVal.int 0) else (aFxShr (aFxAdd (aFxSub __xal_var_n __xal_var_start) __xal_var_add) __xal_var_k)))))))

def png_geom_dim_int (__xal_var_n : Int) (__xal_var_start : Int) (__xal_var_k : Int) (__xal_var_add : Int) : Int :=
  (if (aFxWrap __xal_var_n) <= (aFxWrap __xal_var_start) then 0 else (aFxShrInt (aFxAddInt (aFxSubInt __xal_var_n __xal_var_start) __xal_var_add) __xal_var_k))

@[simp] def png_geom_dim_typed (__xal_var_n : Int) (__xal_var_start : Int) (__xal_var_k : Int) (__xal_var_add : Int) : Int :=
  (if _h : (aFxWrap __xal_var_n) <= (aFxWrap __xal_var_start) then 0 else (aFxShrInt (aFxAddInt (aFxSubInt __xal_var_n __xal_var_start) __xal_var_add) __xal_var_k))

/-- Alien type: (w : Int) -> (p : Int) -> Int -/
def png_geom_a7_pass_w (__xal_var_w : AVal) (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_p) (aRet61 (png_geom_dim __xal_var_w (png_geom_a7_x0 __xal_var_p) (png_geom_a7_kx __xal_var_p) (aFxSub (png_geom_a7_dx __xal_var_p) (AVal.int 1))))))

@[simp] def png_geom_a7_pass_w_typed (__xal_var_w : Int) (__xal_var_p : Int) : Int :=
  (png_geom_dim_typed __xal_var_w (png_geom_a7_x0_typed __xal_var_p) (png_geom_a7_kx_typed __xal_var_p) (aFxSubInt (png_geom_a7_dx_typed __xal_var_p) 1))

/-- Alien type: (h : Int) -> (p : Int) -> Int -/
def png_geom_a7_pass_h (__xal_var_h : AVal) (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_p) (aRet61 (png_geom_dim __xal_var_h (png_geom_a7_y0 __xal_var_p) (png_geom_a7_ky __xal_var_p) (aFxSub (png_geom_a7_dy __xal_var_p) (AVal.int 1))))))

@[simp] def png_geom_a7_pass_h_typed (__xal_var_h : Int) (__xal_var_p : Int) : Int :=
  (png_geom_dim_typed __xal_var_h (png_geom_a7_y0_typed __xal_var_p) (png_geom_a7_ky_typed __xal_var_p) (aFxSubInt (png_geom_a7_dy_typed __xal_var_p) 1))

/-- Alien type: (p : Int) -> (px : Int) -> Int -/
def png_geom_a7_dst_x (__xal_var_p : AVal) (__xal_var_px : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_px) (aRet61 (aFxAdd (png_geom_a7_x0 __xal_var_p) (aFxMul __xal_var_px (png_geom_a7_dx __xal_var_p))))))

@[simp] def png_geom_a7_dst_x_typed (__xal_var_p : Int) (__xal_var_px : Int) : Int :=
  (aFxAddInt (png_geom_a7_x0_typed __xal_var_p) (aFxMulInt __xal_var_px (png_geom_a7_dx_typed __xal_var_p)))

/-- Alien type: (p : Int) -> (py : Int) -> Int -/
def png_geom_a7_dst_y (__xal_var_p : AVal) (__xal_var_py : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_py) (aRet61 (aFxAdd (png_geom_a7_y0 __xal_var_p) (aFxMul __xal_var_py (png_geom_a7_dy __xal_var_p))))))

@[simp] def png_geom_a7_dst_y_typed (__xal_var_p : Int) (__xal_var_py : Int) : Int :=
  (aFxAddInt (png_geom_a7_y0_typed __xal_var_p) (aFxMulInt __xal_var_py (png_geom_a7_dy_typed __xal_var_p)))

/-- Alien type: (w : Int) -> (out_bpp : Int) -> (p : Int) -> (px : Int) -> (py : Int) -> Int -/
def png_geom_a7_scatter_offset (__xal_var_w : AVal) (__xal_var_out_45_bpp : AVal) (__xal_var_p : AVal) (__xal_var_px : AVal) (__xal_var_py : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_out_45_bpp) (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_px) (aGuard (aIn61 __xal_var_py) (aRet61 (aFxMul (aFxAdd (aFxMul (png_geom_a7_dst_y __xal_var_p __xal_var_py) __xal_var_w) (png_geom_a7_dst_x __xal_var_p __xal_var_px)) __xal_var_out_45_bpp)))))))

@[simp] def png_geom_a7_scatter_offset_typed (__xal_var_w : Int) (__xal_var_out_45_bpp : Int) (__xal_var_p : Int) (__xal_var_px : Int) (__xal_var_py : Int) : Int :=
  (aFxMulInt (aFxAddInt (aFxMulInt (png_geom_a7_dst_y_typed __xal_var_p __xal_var_py) __xal_var_w) (png_geom_a7_dst_x_typed __xal_var_p __xal_var_px)) __xal_var_out_45_bpp)

/-- Alien type: (w : Int) -> (out_bpp : Int) -> (p : Int) -> (py : Int) -> Int -/
def png_geom_a7_pass_row_start (__xal_var_w : AVal) (__xal_var_out_45_bpp : AVal) (__xal_var_p : AVal) (__xal_var_py : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_out_45_bpp) (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_py) (aRet61 (png_geom_a7_scatter_offset __xal_var_w __xal_var_out_45_bpp __xal_var_p (AVal.int 0) __xal_var_py))))))

@[simp] def png_geom_a7_pass_row_start_typed (__xal_var_w : Int) (__xal_var_out_45_bpp : Int) (__xal_var_p : Int) (__xal_var_py : Int) : Int :=
  (png_geom_a7_scatter_offset_typed __xal_var_w __xal_var_out_45_bpp __xal_var_p 0 __xal_var_py)

/-- Alien type: (out_bpp : Int) -> (p : Int) -> Int -/
def png_geom_a7_pixel_step (__xal_var_out_45_bpp : AVal) (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_out_45_bpp) (aGuard (aIn61 __xal_var_p) (aRet61 (aFxMul (png_geom_a7_dx __xal_var_p) __xal_var_out_45_bpp))))

@[simp] def png_geom_a7_pixel_step_typed (__xal_var_out_45_bpp : Int) (__xal_var_p : Int) : Int :=
  (aFxMulInt (png_geom_a7_dx_typed __xal_var_p) __xal_var_out_45_bpp)

/-- Alien type: (w : Int) -> (h : Int) -> (ct : Int) -> (bd : Int) -> (x0 : Int) -> (kx : Int) -> (ax : Int) -> (y0 : Int) -> (ky : Int) -> (ay : Int) -> Int -/
def png_geom_a7_term (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_ct : AVal) (__xal_var_bd : AVal) (__xal_var_x0 : AVal) (__xal_var_kx : AVal) (__xal_var_ax : AVal) (__xal_var_y0 : AVal) (__xal_var_ky : AVal) (__xal_var_ay : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_ct) (aGuard (aIn61 __xal_var_bd) (aGuard (aIn61 __xal_var_x0) (aGuard (aIn61 __xal_var_kx) (aGuard (aIn61 __xal_var_ax) (aGuard (aIn61 __xal_var_y0) (aGuard (aIn61 __xal_var_ky) (aGuard (aIn61 __xal_var_ay) (aRet61 (if aTruth (let __xal_or := (aFxEq (png_geom_dim __xal_var_w __xal_var_x0 __xal_var_kx __xal_var_ax) (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq (png_geom_dim __xal_var_h __xal_var_y0 __xal_var_ky __xal_var_ay) (AVal.int 0))) then (AVal.int 0) else (png_geom_capped_product (png_geom_dim __xal_var_h __xal_var_y0 __xal_var_ky __xal_var_ay) (png_geom_row_span (png_geom_dim __xal_var_w __xal_var_x0 __xal_var_kx __xal_var_ax) __xal_var_ct __xal_var_bd))))))))))))))

@[simp] def png_geom_a7_term_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_ct : Int) (__xal_var_bd : Int) (__xal_var_x0 : Int) (__xal_var_kx : Int) (__xal_var_ax : Int) (__xal_var_y0 : Int) (__xal_var_ky : Int) (__xal_var_ay : Int) : Int :=
  (if _h : (if _h : (aFxWrap (png_geom_dim_typed __xal_var_w __xal_var_x0 __xal_var_kx __xal_var_ax)) = (aFxWrap 0) then true else (decide ((aFxWrap (png_geom_dim_typed __xal_var_h __xal_var_y0 __xal_var_ky __xal_var_ay)) = (aFxWrap 0)))) then 0 else (png_geom_capped_product_typed (png_geom_dim_typed __xal_var_h __xal_var_y0 __xal_var_ky __xal_var_ay) (png_geom_row_span_typed (png_geom_dim_typed __xal_var_w __xal_var_x0 __xal_var_kx __xal_var_ax) __xal_var_ct __xal_var_bd)))

/-- Alien type: (acc : Int) -> (term : Int) -> Int -/
def png_geom_acc_step (__xal_var_acc : AVal) (__xal_var_term : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_acc) (aGuard (aIn61 __xal_var_term) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_acc (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_term (AVal.int 0))) then (AVal.int (-1)) else (if aTruth (aFxGt (aFxAdd __xal_var_acc __xal_var_term) (AVal.int 2147483648)) then (AVal.int (-1)) else (aFxAdd __xal_var_acc __xal_var_term))))))

@[simp] def png_geom_acc_step_typed (__xal_var_acc : Int) (__xal_var_term : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_acc) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_term) < (aFxWrap 0)))) then (-1) else (if _h : (aFxWrap (aFxAddInt __xal_var_acc __xal_var_term)) > (aFxWrap 2147483648) then (-1) else (aFxAddInt __xal_var_acc __xal_var_term)))

/-- Alien type: (w : Int) -> (h : Int) -> (ct : Int) -> (bd : Int) -> Int -/
def png_geom_adam7_bytes (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_ct : AVal) (__xal_var_bd : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_ct) (aGuard (aIn61 __xal_var_bd) (aRet61 (png_geom_acc_step (png_geom_acc_step (png_geom_acc_step (png_geom_acc_step (png_geom_acc_step (png_geom_acc_step (png_geom_a7_term __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd (AVal.int 0) (AVal.int 3) (AVal.int 7) (AVal.int 0) (AVal.int 3) (AVal.int 7)) (png_geom_a7_term __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd (AVal.int 4) (AVal.int 3) (AVal.int 7) (AVal.int 0) (AVal.int 3) (AVal.int 7))) (png_geom_a7_term __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd (AVal.int 0) (AVal.int 2) (AVal.int 3) (AVal.int 4) (AVal.int 3) (AVal.int 7))) (png_geom_a7_term __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd (AVal.int 2) (AVal.int 2) (AVal.int 3) (AVal.int 0) (AVal.int 2) (AVal.int 3))) (png_geom_a7_term __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 2) (AVal.int 2) (AVal.int 3))) (png_geom_a7_term __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd (AVal.int 1) (AVal.int 1) (AVal.int 1) (AVal.int 0) (AVal.int 1) (AVal.int 1))) (png_geom_a7_term __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd (AVal.int 0) (AVal.int 0) (AVal.int 0) (AVal.int 1) (AVal.int 1) (AVal.int 1))))))))

def png_geom_adam7_bytes_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_ct : Int) (__xal_var_bd : Int) : Int :=
  (png_geom_acc_step_typed (png_geom_acc_step_typed (png_geom_acc_step_typed (png_geom_acc_step_typed (png_geom_acc_step_typed (png_geom_acc_step_typed (png_geom_a7_term_typed __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd 0 3 7 0 3 7) (png_geom_a7_term_typed __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd 4 3 7 0 3 7)) (png_geom_a7_term_typed __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd 0 2 3 4 3 7)) (png_geom_a7_term_typed __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd 2 2 3 0 2 3)) (png_geom_a7_term_typed __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd 0 1 1 2 2 3)) (png_geom_a7_term_typed __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd 1 1 1 0 1 1)) (png_geom_a7_term_typed __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd 0 0 0 1 1 1))

/-- Alien type: (w : Int) -> (h : Int) -> (ct : Int) -> (bd : Int) -> (interlace : Int) -> Int -/
def png_geom_png_expected_bytes (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_ct : AVal) (__xal_var_bd : AVal) (__xal_var_interlace : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_ct) (aGuard (aIn61 __xal_var_bd) (aGuard (aIn61 __xal_var_interlace) (aRet61 (if aTruth (if aTruth (png_geom_valid_ct_bd_p __xal_var_ct __xal_var_bd) then (if aTruth (aFxGe __xal_var_w (AVal.int 1)) then (if aTruth (aFxLe __xal_var_w (AVal.int 2147483647)) then (if aTruth (aFxGe __xal_var_h (AVal.int 1)) then (aFxLe __xal_var_h (AVal.int 2147483647)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (if aTruth (aFxEq __xal_var_interlace (AVal.int 0)) then (png_geom_capped_product __xal_var_h (png_geom_row_span __xal_var_w __xal_var_ct __xal_var_bd)) else (if aTruth (aFxEq __xal_var_interlace (AVal.int 1)) then (png_geom_adam7_bytes __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd) else (AVal.int (-1)))) else (AVal.int (-1)))))))))

def png_geom_png_expected_bytes_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_ct : Int) (__xal_var_bd : Int) (__xal_var_interlace : Int) : Int :=
  (if _h : (((((png_geom_valid_ct_bd_p_typed __xal_var_ct __xal_var_bd) && (decide ((aFxWrap __xal_var_w) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_w) <= (aFxWrap 2147483647)))) && (decide ((aFxWrap __xal_var_h) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_h) <= (aFxWrap 2147483647)))) then (if _h : (aFxWrap __xal_var_interlace) = (aFxWrap 0) then (png_geom_capped_product_typed __xal_var_h (png_geom_row_span_typed __xal_var_w __xal_var_ct __xal_var_bd)) else (if _h : (aFxWrap __xal_var_interlace) = (aFxWrap 1) then (png_geom_adam7_bytes_typed __xal_var_w __xal_var_h __xal_var_ct __xal_var_bd) else (-1))) else (-1))

/-- Alien type: (a : Int) -> (b : Int) -> (c : Int) -> Int -/
def png_geom_paeth (__xal_var_a : AVal) (__xal_var_b : AVal) (__xal_var_c : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aGuard (aIn61 __xal_var_c) (aRet61 (let __xal_var_d := (aFxSub __xal_var_a __xal_var_b); (let __xal_var_dm := (aFxAnd __xal_var_d (aFxShr __xal_var_d (AVal.int 60))); (let __xal_var_lo := (aFxAdd __xal_var_b __xal_var_dm); (let __xal_var_hi := (aFxSub __xal_var_a __xal_var_dm); (let __xal_var_t3 := (aFxSub (aFxMul __xal_var_c (AVal.int 3)) (aFxAdd __xal_var_a __xal_var_b)); (let __xal_var_mlo := (aFxShr (aFxSub (aFxSub __xal_var_t3 __xal_var_lo) (AVal.int 1)) (AVal.int 60)); (let __xal_var_mhi := (aFxShr (aFxSub (aFxSub __xal_var_hi __xal_var_t3) (AVal.int 1)) (AVal.int 60)); (let __xal_var_r1 := (aFxAdd __xal_var_c (aFxAnd (aFxSub __xal_var_lo __xal_var_c) __xal_var_mhi)); (aFxAdd __xal_var_r1 (aFxAnd (aFxSub __xal_var_hi __xal_var_r1) __xal_var_mlo))))))))))))))

def png_geom_paeth_int (__xal_var_a : Int) (__xal_var_b : Int) (__xal_var_c : Int) : Int :=
  (let __xal_var_d := (aFxSubInt __xal_var_a __xal_var_b); (let __xal_var_dm := (aFxAndInt __xal_var_d (aFxShrInt __xal_var_d 60)); (let __xal_var_lo := (aFxAddInt __xal_var_b __xal_var_dm); (let __xal_var_hi := (aFxSubInt __xal_var_a __xal_var_dm); (let __xal_var_t3 := (aFxSubInt (aFxMulInt __xal_var_c 3) (aFxAddInt __xal_var_a __xal_var_b)); (let __xal_var_mlo := (aFxShrInt (aFxSubInt (aFxSubInt __xal_var_t3 __xal_var_lo) 1) 60); (let __xal_var_mhi := (aFxShrInt (aFxSubInt (aFxSubInt __xal_var_hi __xal_var_t3) 1) 60); (let __xal_var_r1 := (aFxAddInt __xal_var_c (aFxAndInt (aFxSubInt __xal_var_lo __xal_var_c) __xal_var_mhi)); (aFxAddInt __xal_var_r1 (aFxAndInt (aFxSubInt __xal_var_hi __xal_var_r1) __xal_var_mlo))))))))))

def png_geom_paeth_typed (__xal_var_a : Int) (__xal_var_b : Int) (__xal_var_c : Int) : Int :=
  (let __xal_var_d := (aFxSubInt __xal_var_a __xal_var_b); (let __xal_var_dm := (aFxAndInt __xal_var_d (aFxShrInt __xal_var_d 60)); (let __xal_var_lo := (aFxAddInt __xal_var_b __xal_var_dm); (let __xal_var_hi := (aFxSubInt __xal_var_a __xal_var_dm); (let __xal_var_t3 := (aFxSubInt (aFxMulInt __xal_var_c 3) (aFxAddInt __xal_var_a __xal_var_b)); (let __xal_var_mlo := (aFxShrInt (aFxSubInt (aFxSubInt __xal_var_t3 __xal_var_lo) 1) 60); (let __xal_var_mhi := (aFxShrInt (aFxSubInt (aFxSubInt __xal_var_hi __xal_var_t3) 1) 60); (let __xal_var_r1 := (aFxAddInt __xal_var_c (aFxAndInt (aFxSubInt __xal_var_lo __xal_var_c) __xal_var_mhi)); (aFxAddInt __xal_var_r1 (aFxAndInt (aFxSubInt __xal_var_hi __xal_var_r1) __xal_var_mlo))))))))))

end MediaExtracted
