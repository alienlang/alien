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

/-- Alien type: Int -/
def media_geom_max_dim_cap : AVal :=
  (aRet61 (AVal.int 1048576))

def media_geom_max_dim_cap_int : Int :=
  1048576

@[simp] def media_geom_max_dim_cap_typed : Int :=
  1048576

/-- Alien type: Int -/
def media_geom_max_px_cap : AVal :=
  (aRet61 (AVal.int 1073741824))

def media_geom_max_px_cap_int : Int :=
  1073741824

@[simp] def media_geom_max_px_cap_typed : Int :=
  1073741824

/-- Alien type: Int -/
def media_geom_max_byte_cap : AVal :=
  (aRet61 (AVal.int 8589934592))

def media_geom_max_byte_cap_int : Int :=
  8589934592

@[simp] def media_geom_max_byte_cap_typed : Int :=
  8589934592

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def media_geom_min2 (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def media_geom_min2_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def media_geom_min2_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def media_geom_max2 (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxGt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def media_geom_max2_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) > (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def media_geom_max2_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) > (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (w : Int) -> (h : Int) -> (ch : Int) -> (depth : Int) -> (max_w : Int) -> (max_h : Int) -> (max_px : Int) -> (max_bytes : Int) -> Int -/
def media_geom_check_dims_code (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_ch : AVal) (__xal_var_depth : AVal) (__xal_var_max_45_w : AVal) (__xal_var_max_45_h : AVal) (__xal_var_max_45_px : AVal) (__xal_var_max_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_ch) (aGuard (aIn61 __xal_var_depth) (aGuard (aIn61 __xal_var_max_45_w) (aGuard (aIn61 __xal_var_max_45_h) (aGuard (aIn61 __xal_var_max_45_px) (aGuard (aIn61 __xal_var_max_45_bytes) (aRet61 ((fun __xal_var_cw __xal_var_ch_45_lim __xal_var_cpx __xal_var_cb => (if aTruth (let __xal_or := (aFxLe __xal_var_w (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_h (AVal.int 0))) then (AVal.int (-1)) else (if aTruth (let __xal_or := (aFxLt __xal_var_ch (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_ch (AVal.int 4))) then (AVal.int (-2)) else (if aTruth (if aTruth (aNot (aFxEq __xal_var_depth (AVal.int 8))) then (aNot (aFxEq __xal_var_depth (AVal.int 16))) else AVal.nil) then (AVal.int (-3)) else (if aTruth (aFxGt __xal_var_w __xal_var_cw) then (AVal.int (-4)) else (if aTruth (aFxGt __xal_var_h __xal_var_ch_45_lim) then (AVal.int (-5)) else (let __xal_var_px := (aFxMul __xal_var_w __xal_var_h); (if aTruth (aFxGt __xal_var_px __xal_var_cpx) then (AVal.int (-6)) else (let __xal_var_bpp := (aFxMul __xal_var_ch (aFxShr __xal_var_depth (AVal.int 3))); (let __xal_var_tot := (aFxMul __xal_var_px __xal_var_bpp); (if aTruth (aFxGt __xal_var_tot __xal_var_cb) then (AVal.int (-7)) else __xal_var_tot))))))))))) (media_geom_min2 __xal_var_max_45_w media_geom_max_dim_cap) (media_geom_min2 __xal_var_max_45_h media_geom_max_dim_cap) (media_geom_min2 __xal_var_max_45_px media_geom_max_px_cap) (media_geom_min2 __xal_var_max_45_bytes media_geom_max_byte_cap)))))))))))

def media_geom_check_dims_code_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_ch : Int) (__xal_var_depth : Int) (__xal_var_max_45_w : Int) (__xal_var_max_45_h : Int) (__xal_var_max_45_px : Int) (__xal_var_max_45_bytes : Int) : Int :=
  (let __xal_pb_0 := (media_geom_min2_typed __xal_var_max_45_w media_geom_max_dim_cap_typed); (let __xal_pb_1 := (media_geom_min2_typed __xal_var_max_45_h media_geom_max_dim_cap_typed); (let __xal_pb_2 := (media_geom_min2_typed __xal_var_max_45_px media_geom_max_px_cap_typed); (let __xal_pb_3 := (media_geom_min2_typed __xal_var_max_45_bytes media_geom_max_byte_cap_typed); (let __xal_var_cw := __xal_pb_0; (let __xal_var_ch_45_lim := __xal_pb_1; (let __xal_var_cpx := __xal_pb_2; (let __xal_var_cb := __xal_pb_3; (if _h : ((decide ((aFxWrap __xal_var_w) <= (aFxWrap 0))) || (decide ((aFxWrap __xal_var_h) <= (aFxWrap 0)))) then (-1) else (if _h : ((decide ((aFxWrap __xal_var_ch) < (aFxWrap 1))) || (decide ((aFxWrap __xal_var_ch) > (aFxWrap 4)))) then (-2) else (if _h : ((!(decide ((aFxWrap __xal_var_depth) = (aFxWrap 8)))) && (!(decide ((aFxWrap __xal_var_depth) = (aFxWrap 16))))) then (-3) else (if _h : (aFxWrap __xal_var_w) > (aFxWrap __xal_var_cw) then (-4) else (if _h : (aFxWrap __xal_var_h) > (aFxWrap __xal_var_ch_45_lim) then (-5) else (let __xal_var_px := (aFxMulInt __xal_var_w __xal_var_h); (if _h : (aFxWrap __xal_var_px) > (aFxWrap __xal_var_cpx) then (-6) else (let __xal_var_bpp := (aFxMulInt __xal_var_ch (aFxShrInt __xal_var_depth 3)); (let __xal_var_tot := (aFxMulInt __xal_var_px __xal_var_bpp); (if _h : (aFxWrap __xal_var_tot) > (aFxWrap __xal_var_cb) then (-7) else __xal_var_tot))))))))))))))))))

/-- Alien type: (w : Int) -> (h : Int) -> (ch : Int) -> (depth : Int) -> (max_w : Int) -> (max_h : Int) -> (max_px : Int) -> (max_bytes : Int) -> Int -/
def media_geom_check_dims_bytes (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_ch : AVal) (__xal_var_depth : AVal) (__xal_var_max_45_w : AVal) (__xal_var_max_45_h : AVal) (__xal_var_max_45_px : AVal) (__xal_var_max_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_ch) (aGuard (aIn61 __xal_var_depth) (aGuard (aIn61 __xal_var_max_45_w) (aGuard (aIn61 __xal_var_max_45_h) (aGuard (aIn61 __xal_var_max_45_px) (aGuard (aIn61 __xal_var_max_45_bytes) (aRet61 (let __xal_var_rc := (media_geom_check_dims_code __xal_var_w __xal_var_h __xal_var_ch __xal_var_depth __xal_var_max_45_w __xal_var_max_45_h __xal_var_max_45_px __xal_var_max_45_bytes); (if aTruth (aFxLt __xal_var_rc (AVal.int 0)) then (AVal.int (-1)) else __xal_var_rc)))))))))))

@[simp] def media_geom_check_dims_bytes_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_ch : Int) (__xal_var_depth : Int) (__xal_var_max_45_w : Int) (__xal_var_max_45_h : Int) (__xal_var_max_45_px : Int) (__xal_var_max_45_bytes : Int) : Int :=
  (let __xal_var_rc := (media_geom_check_dims_code_typed __xal_var_w __xal_var_h __xal_var_ch __xal_var_depth __xal_var_max_45_w __xal_var_max_45_h __xal_var_max_45_px __xal_var_max_45_bytes); (if _h : (aFxWrap __xal_var_rc) < (aFxWrap 0) then (-1) else __xal_var_rc))

/-- Alien type: (w : Int) -> (h : Int) -> (max_w : Int) -> (max_h : Int) -> (max_px : Int) -> Int -/
def media_geom_check_frame_dims (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_max_45_w : AVal) (__xal_var_max_45_h : AVal) (__xal_var_max_45_px : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_max_45_w) (aGuard (aIn61 __xal_var_max_45_h) (aGuard (aIn61 __xal_var_max_45_px) (aRet61 ((fun __xal_var_cw __xal_var_ch_45_lim __xal_var_cpx => (if aTruth (let __xal_or := (aFxLe __xal_var_w (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_h (AVal.int 0))) then (AVal.int (-1)) else (if aTruth (aFxGt __xal_var_w __xal_var_cw) then (AVal.int (-4)) else (if aTruth (aFxGt __xal_var_h __xal_var_ch_45_lim) then (AVal.int (-5)) else (let __xal_var_px := (aFxMul __xal_var_w __xal_var_h); (if aTruth (aFxGt __xal_var_px __xal_var_cpx) then (AVal.int (-6)) else __xal_var_px)))))) (media_geom_min2 __xal_var_max_45_w media_geom_max_dim_cap) (media_geom_min2 __xal_var_max_45_h media_geom_max_dim_cap) (media_geom_min2 __xal_var_max_45_px media_geom_max_px_cap))))))))

def media_geom_check_frame_dims_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_max_45_w : Int) (__xal_var_max_45_h : Int) (__xal_var_max_45_px : Int) : Int :=
  (let __xal_pb_0 := (media_geom_min2_typed __xal_var_max_45_w media_geom_max_dim_cap_typed); (let __xal_pb_1 := (media_geom_min2_typed __xal_var_max_45_h media_geom_max_dim_cap_typed); (let __xal_pb_2 := (media_geom_min2_typed __xal_var_max_45_px media_geom_max_px_cap_typed); (let __xal_var_cw := __xal_pb_0; (let __xal_var_ch_45_lim := __xal_pb_1; (let __xal_var_cpx := __xal_pb_2; (if _h : ((decide ((aFxWrap __xal_var_w) <= (aFxWrap 0))) || (decide ((aFxWrap __xal_var_h) <= (aFxWrap 0)))) then (-1) else (if _h : (aFxWrap __xal_var_w) > (aFxWrap __xal_var_cw) then (-4) else (if _h : (aFxWrap __xal_var_h) > (aFxWrap __xal_var_ch_45_lim) then (-5) else (let __xal_var_px := (aFxMulInt __xal_var_w __xal_var_h); (if _h : (aFxWrap __xal_var_px) > (aFxWrap __xal_var_cpx) then (-6) else __xal_var_px)))))))))))

/-- Alien type: (d : Int) -> (n_src : Int) -> (n_dst : Int) -> Int -/
def media_geom_bilinear_x0 (__xal_var_d : AVal) (__xal_var_n_45_src : AVal) (__xal_var_n_45_dst : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_n_45_src) (aGuard (aIn61 __xal_var_n_45_dst) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_n_45_src (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_n_45_dst (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_d (AVal.int 0)))) then (AVal.int 0) else (let __xal_var_num := (aFxSub (aFxMul (aFxAdd (aFxMul (AVal.int 2) __xal_var_d) (AVal.int 1)) __xal_var_n_45_src) __xal_var_n_45_dst); (if aTruth (aFxLt __xal_var_num (AVal.int 0)) then (AVal.int 0) else (let __xal_var_x := (aFxDiv (aFxShr __xal_var_num (AVal.int 1)) __xal_var_n_45_dst); (if aTruth (aFxGe __xal_var_x (aFxSub __xal_var_n_45_src (AVal.int 1))) then (aFxSub __xal_var_n_45_src (AVal.int 1)) else __xal_var_x)))))))))

def media_geom_bilinear_x0_typed (__xal_var_d : Int) (__xal_var_n_45_src : Int) (__xal_var_n_45_dst : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_n_45_src) <= (aFxWrap 1))) || (decide ((aFxWrap __xal_var_n_45_dst) <= (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_d) < (aFxWrap 0)))) then 0 else (let __xal_var_num := (aFxSubInt (aFxMulInt (aFxAddInt (aFxMulInt 2 __xal_var_d) 1) __xal_var_n_45_src) __xal_var_n_45_dst); (if _h : (aFxWrap __xal_var_num) < (aFxWrap 0) then 0 else (let __xal_var_x := (aFxDivInt (aFxShrInt __xal_var_num 1) __xal_var_n_45_dst); (if _h : (aFxWrap __xal_var_x) >= (aFxWrap (aFxSubInt __xal_var_n_45_src 1)) then (aFxSubInt __xal_var_n_45_src 1) else __xal_var_x)))))

/-- Alien type: (d : Int) -> (n_src : Int) -> (n_dst : Int) -> Int -/
def media_geom_bilinear_x1 (__xal_var_d : AVal) (__xal_var_n_45_src : AVal) (__xal_var_n_45_dst : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_n_45_src) (aGuard (aIn61 __xal_var_n_45_dst) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_n_45_src (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_n_45_dst (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_d (AVal.int 0)))) then (AVal.int 0) else (let __xal_var_num := (aFxSub (aFxMul (aFxAdd (aFxMul (AVal.int 2) __xal_var_d) (AVal.int 1)) __xal_var_n_45_src) __xal_var_n_45_dst); (if aTruth (aFxLt __xal_var_num (AVal.int 0)) then (AVal.int 0) else (let __xal_var_x := (aFxDiv (aFxShr __xal_var_num (AVal.int 1)) __xal_var_n_45_dst); (if aTruth (aFxGe __xal_var_x (aFxSub __xal_var_n_45_src (AVal.int 1))) then (aFxSub __xal_var_n_45_src (AVal.int 1)) else (aFxAdd __xal_var_x (AVal.int 1)))))))))))

def media_geom_bilinear_x1_typed (__xal_var_d : Int) (__xal_var_n_45_src : Int) (__xal_var_n_45_dst : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_n_45_src) <= (aFxWrap 1))) || (decide ((aFxWrap __xal_var_n_45_dst) <= (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_d) < (aFxWrap 0)))) then 0 else (let __xal_var_num := (aFxSubInt (aFxMulInt (aFxAddInt (aFxMulInt 2 __xal_var_d) 1) __xal_var_n_45_src) __xal_var_n_45_dst); (if _h : (aFxWrap __xal_var_num) < (aFxWrap 0) then 0 else (let __xal_var_x := (aFxDivInt (aFxShrInt __xal_var_num 1) __xal_var_n_45_dst); (if _h : (aFxWrap __xal_var_x) >= (aFxWrap (aFxSubInt __xal_var_n_45_src 1)) then (aFxSubInt __xal_var_n_45_src 1) else (aFxAddInt __xal_var_x 1))))))

/-- Alien type: (d : Int) -> (n_src : Int) -> (n_dst : Int) -> Int -/
def media_geom_bilinear_w1 (__xal_var_d : AVal) (__xal_var_n_45_src : AVal) (__xal_var_n_45_dst : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_n_45_src) (aGuard (aIn61 __xal_var_n_45_dst) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_n_45_src (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_n_45_dst (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_d (AVal.int 0)))) then (AVal.int 0) else (let __xal_var_num := (aFxSub (aFxMul (aFxAdd (aFxMul (AVal.int 2) __xal_var_d) (AVal.int 1)) __xal_var_n_45_src) __xal_var_n_45_dst); (if aTruth (aFxLt __xal_var_num (AVal.int 0)) then (AVal.int 0) else (let __xal_var_x := (aFxDiv (aFxShr __xal_var_num (AVal.int 1)) __xal_var_n_45_dst); (if aTruth (aFxGe __xal_var_x (aFxSub __xal_var_n_45_src (AVal.int 1))) then (AVal.int 0) else (let __xal_var_r := (aFxSub __xal_var_num (aFxMul __xal_var_x (aFxMul (AVal.int 2) __xal_var_n_45_dst))); (aFxDiv (aFxShr (aFxAdd (aFxMul __xal_var_r (AVal.int 16384)) __xal_var_n_45_dst) (AVal.int 1)) __xal_var_n_45_dst)))))))))))

def media_geom_bilinear_w1_typed (__xal_var_d : Int) (__xal_var_n_45_src : Int) (__xal_var_n_45_dst : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_n_45_src) <= (aFxWrap 1))) || (decide ((aFxWrap __xal_var_n_45_dst) <= (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_d) < (aFxWrap 0)))) then 0 else (let __xal_var_num := (aFxSubInt (aFxMulInt (aFxAddInt (aFxMulInt 2 __xal_var_d) 1) __xal_var_n_45_src) __xal_var_n_45_dst); (if _h : (aFxWrap __xal_var_num) < (aFxWrap 0) then 0 else (let __xal_var_x := (aFxDivInt (aFxShrInt __xal_var_num 1) __xal_var_n_45_dst); (if _h : (aFxWrap __xal_var_x) >= (aFxWrap (aFxSubInt __xal_var_n_45_src 1)) then 0 else (let __xal_var_r := (aFxSubInt __xal_var_num (aFxMulInt __xal_var_x (aFxMulInt 2 __xal_var_n_45_dst))); (aFxDivInt (aFxShrInt (aFxAddInt (aFxMulInt __xal_var_r 16384) __xal_var_n_45_dst) 1) __xal_var_n_45_dst)))))))

/-- Alien type: (d : Int) -> (n_src : Int) -> (n_dst : Int) -> Int -/
def media_geom_bilinear_w0 (__xal_var_d : AVal) (__xal_var_n_45_src : AVal) (__xal_var_n_45_dst : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_n_45_src) (aGuard (aIn61 __xal_var_n_45_dst) (aRet61 (aFxSub (AVal.int 16384) (media_geom_bilinear_w1 __xal_var_d __xal_var_n_45_src __xal_var_n_45_dst))))))

@[simp] def media_geom_bilinear_w0_typed (__xal_var_d : Int) (__xal_var_n_45_src : Int) (__xal_var_n_45_dst : Int) : Int :=
  (aFxSubInt 16384 (media_geom_bilinear_w1_typed __xal_var_d __xal_var_n_45_src __xal_var_n_45_dst))

/-- Alien type: (w0 : Int) -> (v0 : Int) -> (w1 : Int) -> (v1 : Int) -> Int -/
def media_geom_bilinear_h_q8 (__xal_var_w0 : AVal) (__xal_var_v0 : AVal) (__xal_var_w1 : AVal) (__xal_var_v1 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w0) (aGuard (aIn61 __xal_var_v0) (aGuard (aIn61 __xal_var_w1) (aGuard (aIn61 __xal_var_v1) (aRet61 (aFxShr (aFxAdd (aFxAdd (aFxMul __xal_var_w0 __xal_var_v0) (aFxMul __xal_var_w1 __xal_var_v1)) (AVal.int 32)) (AVal.int 6)))))))

def media_geom_bilinear_h_q8_int (__xal_var_w0 : Int) (__xal_var_v0 : Int) (__xal_var_w1 : Int) (__xal_var_v1 : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_w0 __xal_var_v0) (aFxMulInt __xal_var_w1 __xal_var_v1)) 32) 6)

@[simp] def media_geom_bilinear_h_q8_typed (__xal_var_w0 : Int) (__xal_var_v0 : Int) (__xal_var_w1 : Int) (__xal_var_v1 : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_w0 __xal_var_v0) (aFxMulInt __xal_var_w1 __xal_var_v1)) 32) 6)

/-- Alien type: (w0 : Int) -> (h0 : Int) -> (w1 : Int) -> (h1 : Int) -> Int -/
def media_geom_bilinear_v_u8 (__xal_var_w0 : AVal) (__xal_var_h0 : AVal) (__xal_var_w1 : AVal) (__xal_var_h1 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w0) (aGuard (aIn61 __xal_var_h0) (aGuard (aIn61 __xal_var_w1) (aGuard (aIn61 __xal_var_h1) (aRet61 (aFxShr (aFxAdd (aFxAdd (aFxMul __xal_var_w0 __xal_var_h0) (aFxMul __xal_var_w1 __xal_var_h1)) (AVal.int 2097152)) (AVal.int 22)))))))

def media_geom_bilinear_v_u8_int (__xal_var_w0 : Int) (__xal_var_h0 : Int) (__xal_var_w1 : Int) (__xal_var_h1 : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_w0 __xal_var_h0) (aFxMulInt __xal_var_w1 __xal_var_h1)) 2097152) 22)

@[simp] def media_geom_bilinear_v_u8_typed (__xal_var_w0 : Int) (__xal_var_h0 : Int) (__xal_var_w1 : Int) (__xal_var_h1 : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_w0 __xal_var_h0) (aFxMulInt __xal_var_w1 __xal_var_h1)) 2097152) 22)

/-- Alien type: (d : Int) -> (n_src : Int) -> (n_dst : Int) -> Int -/
def media_geom_area_tap_start (__xal_var_d : AVal) (__xal_var_n_45_src : AVal) (__xal_var_n_45_dst : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_n_45_src) (aGuard (aIn61 __xal_var_n_45_dst) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_n_45_src (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_n_45_dst (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_d (AVal.int 0)))) then (AVal.int 0) else (let __xal_var_s := (aFxDiv (aFxMul __xal_var_d __xal_var_n_45_src) __xal_var_n_45_dst); (if aTruth (aFxGe __xal_var_s __xal_var_n_45_src) then (aFxSub __xal_var_n_45_src (AVal.int 1)) else __xal_var_s)))))))

@[simp] def media_geom_area_tap_start_typed (__xal_var_d : Int) (__xal_var_n_45_src : Int) (__xal_var_n_45_dst : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_n_45_src) <= (aFxWrap 1))) || (decide ((aFxWrap __xal_var_n_45_dst) <= (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_d) <= (aFxWrap 0)))) then 0 else (let __xal_var_s := (aFxDivInt (aFxMulInt __xal_var_d __xal_var_n_45_src) __xal_var_n_45_dst); (if _h : (aFxWrap __xal_var_s) >= (aFxWrap __xal_var_n_45_src) then (aFxSubInt __xal_var_n_45_src 1) else __xal_var_s)))

/-- Alien type: (d : Int) -> (n_src : Int) -> (n_dst : Int) -> Int -/
def media_geom_area_tap_end (__xal_var_d : AVal) (__xal_var_n_45_src : AVal) (__xal_var_n_45_dst : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_n_45_src) (aGuard (aIn61 __xal_var_n_45_dst) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_n_45_src (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_n_45_dst (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_d (AVal.int 0)))) then (AVal.int 0) else (let __xal_var_e := (aFxDiv (aFxSub (aFxMul (aFxAdd __xal_var_d (AVal.int 1)) __xal_var_n_45_src) (AVal.int 1)) __xal_var_n_45_dst); (if aTruth (aFxGe __xal_var_e __xal_var_n_45_src) then (aFxSub __xal_var_n_45_src (AVal.int 1)) else __xal_var_e)))))))

@[simp] def media_geom_area_tap_end_typed (__xal_var_d : Int) (__xal_var_n_45_src : Int) (__xal_var_n_45_dst : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_n_45_src) <= (aFxWrap 1))) || (decide ((aFxWrap __xal_var_n_45_dst) <= (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_d) < (aFxWrap 0)))) then 0 else (let __xal_var_e := (aFxDivInt (aFxSubInt (aFxMulInt (aFxAddInt __xal_var_d 1) __xal_var_n_45_src) 1) __xal_var_n_45_dst); (if _h : (aFxWrap __xal_var_e) >= (aFxWrap __xal_var_n_45_src) then (aFxSubInt __xal_var_n_45_src 1) else __xal_var_e)))

/-- Alien type: (d : Int) -> (i : Int) -> (n_src : Int) -> (n_dst : Int) -> Int -/
def media_geom_area_overlap (__xal_var_d : AVal) (__xal_var_i : AVal) (__xal_var_n_45_src : AVal) (__xal_var_n_45_dst : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_n_45_src) (aGuard (aIn61 __xal_var_n_45_dst) (aRet61 (let __xal_var_lo := (media_geom_max2 (aFxMul __xal_var_i __xal_var_n_45_dst) (aFxMul __xal_var_d __xal_var_n_45_src)); (let __xal_var_hi := (media_geom_min2 (aFxMul (aFxAdd __xal_var_i (AVal.int 1)) __xal_var_n_45_dst) (aFxMul (aFxAdd __xal_var_d (AVal.int 1)) __xal_var_n_45_src)); (if aTruth (aFxGt __xal_var_hi __xal_var_lo) then (aFxSub __xal_var_hi __xal_var_lo) else (AVal.int 0)))))))))

@[simp] def media_geom_area_overlap_typed (__xal_var_d : Int) (__xal_var_i : Int) (__xal_var_n_45_src : Int) (__xal_var_n_45_dst : Int) : Int :=
  (let __xal_var_lo := (media_geom_max2_typed (aFxMulInt __xal_var_i __xal_var_n_45_dst) (aFxMulInt __xal_var_d __xal_var_n_45_src)); (let __xal_var_hi := (media_geom_min2_typed (aFxMulInt (aFxAddInt __xal_var_i 1) __xal_var_n_45_dst) (aFxMulInt (aFxAddInt __xal_var_d 1) __xal_var_n_45_src)); (if _h : (aFxWrap __xal_var_hi) > (aFxWrap __xal_var_lo) then (aFxSubInt __xal_var_hi __xal_var_lo) else 0)))

/-- Alien type: (sum_ov_v : Int) -> (n_src : Int) -> Int -/
def media_geom_area_h_q8 (__xal_var_sum_45_ov_45_v : AVal) (__xal_var_n_45_src : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sum_45_ov_45_v) (aGuard (aIn61 __xal_var_n_45_src) (aRet61 (if aTruth (aFxLe __xal_var_n_45_src (AVal.int 0)) then (AVal.int 0) else (aFxDiv (aFxAdd (aFxMul __xal_var_sum_45_ov_45_v (AVal.int 256)) (aFxShr __xal_var_n_45_src (AVal.int 1))) __xal_var_n_45_src)))))

@[simp] def media_geom_area_h_q8_typed (__xal_var_sum_45_ov_45_v : Int) (__xal_var_n_45_src : Int) : Int :=
  (if _h : (aFxWrap __xal_var_n_45_src) <= (aFxWrap 0) then 0 else (aFxDivInt (aFxAddInt (aFxMulInt __xal_var_sum_45_ov_45_v 256) (aFxShrInt __xal_var_n_45_src 1)) __xal_var_n_45_src))

/-- Alien type: (sum_ov_h : Int) -> (n_src : Int) -> Int -/
def media_geom_area_v_u8 (__xal_var_sum_45_ov_45_h : AVal) (__xal_var_n_45_src : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sum_45_ov_45_h) (aGuard (aIn61 __xal_var_n_45_src) (aRet61 (if aTruth (aFxLe __xal_var_n_45_src (AVal.int 0)) then (AVal.int 0) else (aFxDiv (aFxShr (aFxAdd __xal_var_sum_45_ov_45_h (aFxMul (AVal.int 128) __xal_var_n_45_src)) (AVal.int 8)) __xal_var_n_45_src)))))

@[simp] def media_geom_area_v_u8_typed (__xal_var_sum_45_ov_45_h : Int) (__xal_var_n_45_src : Int) : Int :=
  (if _h : (aFxWrap __xal_var_n_45_src) <= (aFxWrap 0) then 0 else (aFxDivInt (aFxShrInt (aFxAddInt __xal_var_sum_45_ov_45_h (aFxMulInt 128 __xal_var_n_45_src)) 8) __xal_var_n_45_src))

/-- Alien type: (width : Int) -> (pixel_stride : Int) -> (sample_bytes : Int) -> Int -/
def media_geom_plane_row_span (__xal_var_width : AVal) (__xal_var_pixel_45_stride : AVal) (__xal_var_sample_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_width) (aGuard (aIn61 __xal_var_pixel_45_stride) (aGuard (aIn61 __xal_var_sample_45_bytes) (aRet61 (aFxAdd (aFxMul (aFxSub __xal_var_width (AVal.int 1)) __xal_var_pixel_45_stride) __xal_var_sample_45_bytes)))))

def media_geom_plane_row_span_int (__xal_var_width : Int) (__xal_var_pixel_45_stride : Int) (__xal_var_sample_45_bytes : Int) : Int :=
  (aFxAddInt (aFxMulInt (aFxSubInt __xal_var_width 1) __xal_var_pixel_45_stride) __xal_var_sample_45_bytes)

@[simp] def media_geom_plane_row_span_typed (__xal_var_width : Int) (__xal_var_pixel_45_stride : Int) (__xal_var_sample_45_bytes : Int) : Int :=
  (aFxAddInt (aFxMulInt (aFxSubInt __xal_var_width 1) __xal_var_pixel_45_stride) __xal_var_sample_45_bytes)

/-- Alien type: (rows : Int) -> (row_stride : Int) -> (row_span : Int) -> Int -/
def media_geom_plane_total_span (__xal_var_rows : AVal) (__xal_var_row_45_stride : AVal) (__xal_var_row_45_span : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rows) (aGuard (aIn61 __xal_var_row_45_stride) (aGuard (aIn61 __xal_var_row_45_span) (aRet61 (aFxAdd (aFxMul (aFxSub __xal_var_rows (AVal.int 1)) __xal_var_row_45_stride) __xal_var_row_45_span)))))

def media_geom_plane_total_span_int (__xal_var_rows : Int) (__xal_var_row_45_stride : Int) (__xal_var_row_45_span : Int) : Int :=
  (aFxAddInt (aFxMulInt (aFxSubInt __xal_var_rows 1) __xal_var_row_45_stride) __xal_var_row_45_span)

@[simp] def media_geom_plane_total_span_typed (__xal_var_rows : Int) (__xal_var_row_45_stride : Int) (__xal_var_row_45_span : Int) : Int :=
  (aFxAddInt (aFxMulInt (aFxSubInt __xal_var_rows 1) __xal_var_row_45_stride) __xal_var_row_45_span)

/-- Alien type: (offset : Int) -> (row_stride : Int) -> (r : Int) -> Int -/
def media_geom_plane_row_offset (__xal_var_offset : AVal) (__xal_var_row_45_stride : AVal) (__xal_var_r : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_offset) (aGuard (aIn61 __xal_var_row_45_stride) (aGuard (aIn61 __xal_var_r) (aRet61 (aFxAdd __xal_var_offset (aFxMul __xal_var_r __xal_var_row_45_stride))))))

def media_geom_plane_row_offset_int (__xal_var_offset : Int) (__xal_var_row_45_stride : Int) (__xal_var_r : Int) : Int :=
  (aFxAddInt __xal_var_offset (aFxMulInt __xal_var_r __xal_var_row_45_stride))

@[simp] def media_geom_plane_row_offset_typed (__xal_var_offset : Int) (__xal_var_row_45_stride : Int) (__xal_var_r : Int) : Int :=
  (aFxAddInt __xal_var_offset (aFxMulInt __xal_var_r __xal_var_row_45_stride))

/-- Alien type: (buf_len : Int) -> (offset : Int) -> (rows : Int) -> (row_stride : Int) -> (row_span : Int) -> (max_bytes : Int) -> Bool -/
def media_geom_plane_in_bounds_p (__xal_var_buf_45_len : AVal) (__xal_var_offset : AVal) (__xal_var_rows : AVal) (__xal_var_row_45_stride : AVal) (__xal_var_row_45_span : AVal) (__xal_var_max_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_buf_45_len) (aGuard (aIn61 __xal_var_offset) (aGuard (aIn61 __xal_var_rows) (aGuard (aIn61 __xal_var_row_45_stride) (aGuard (aIn61 __xal_var_row_45_span) (aGuard (aIn61 __xal_var_max_45_bytes) (let __xal_var_cb := (media_geom_min2 __xal_var_max_45_bytes media_geom_max_byte_cap); (if aTruth (aFxGe __xal_var_rows (AVal.int 1)) then (if aTruth (aFxLe __xal_var_rows media_geom_max_dim_cap) then (if aTruth (aFxGe __xal_var_row_45_span (AVal.int 1)) then (if aTruth (aFxLe __xal_var_row_45_span __xal_var_row_45_stride) then (if aTruth (aFxLe __xal_var_row_45_stride __xal_var_cb) then (if aTruth (aFxGe __xal_var_buf_45_len (AVal.int 0)) then (if aTruth (aFxLe __xal_var_buf_45_len media_geom_max_byte_cap) then (if aTruth (aFxGe __xal_var_offset (AVal.int 0)) then (if aTruth (aFxLe __xal_var_offset __xal_var_buf_45_len) then (aFxLe (media_geom_plane_total_span __xal_var_rows __xal_var_row_45_stride __xal_var_row_45_span) (aFxSub __xal_var_buf_45_len __xal_var_offset)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))

def media_geom_plane_in_bounds_p_typed (__xal_var_buf_45_len : Int) (__xal_var_offset : Int) (__xal_var_rows : Int) (__xal_var_row_45_stride : Int) (__xal_var_row_45_span : Int) (__xal_var_max_45_bytes : Int) : Bool :=
  (let __xal_var_cb := (media_geom_min2_typed __xal_var_max_45_bytes media_geom_max_byte_cap_typed); (if _h : (aFxWrap __xal_var_rows) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_rows) <= (aFxWrap media_geom_max_dim_cap_typed) then (if _h : (aFxWrap __xal_var_row_45_span) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_row_45_span) <= (aFxWrap __xal_var_row_45_stride) then (if _h : (aFxWrap __xal_var_row_45_stride) <= (aFxWrap __xal_var_cb) then (if _h : (aFxWrap __xal_var_buf_45_len) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_buf_45_len) <= (aFxWrap media_geom_max_byte_cap_typed) then (if _h : (aFxWrap __xal_var_offset) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_offset) <= (aFxWrap __xal_var_buf_45_len) then (decide ((aFxWrap (media_geom_plane_total_span_typed __xal_var_rows __xal_var_row_45_stride __xal_var_row_45_span)) <= (aFxWrap (aFxSubInt __xal_var_buf_45_len __xal_var_offset)))) else false) else false) else false) else false) else false) else false) else false) else false) else false))

/-- Alien type: (s1 : Int) -> (e1 : Int) -> (s2 : Int) -> (e2 : Int) -> Bool -/
def media_geom_spans_disjoint_p (__xal_var_s1 : AVal) (__xal_var_e1 : AVal) (__xal_var_s2 : AVal) (__xal_var_e2 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_s1) (aGuard (aIn61 __xal_var_e1) (aGuard (aIn61 __xal_var_s2) (aGuard (aIn61 __xal_var_e2) (let __xal_or := (aFxLe __xal_var_e1 __xal_var_s2); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_e2 __xal_var_s1))))))

@[simp] def media_geom_spans_disjoint_p_typed (__xal_var_s1 : Int) (__xal_var_e1 : Int) (__xal_var_s2 : Int) (__xal_var_e2 : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_e1) <= (aFxWrap __xal_var_s2))) || (decide ((aFxWrap __xal_var_e2) <= (aFxWrap __xal_var_s1))))

/-- Alien type: (x : Int) -> Int -/
def media_geom_clamp_u8 (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (if aTruth (aFxLt __xal_var_x (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_x (AVal.int 255)) then (AVal.int 255) else __xal_var_x))))

@[simp] def media_geom_clamp_u8_typed (__xal_var_x : Int) : Int :=
  (if _h : (aFxWrap __xal_var_x) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_x) > (aFxWrap 255) then 255 else __xal_var_x))

/-- Alien type: (y : Int) -> (v : Int) -> (mode : Int) -> Int -/
def media_geom_yuv_ref_r (__xal_var_y : AVal) (__xal_var_v : AVal) (__xal_var_mode : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_mode) (aRet61 (if aTruth (aFxEq __xal_var_mode (AVal.int 0)) then (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxMul (AVal.int 19077) (aFxSub __xal_var_y (AVal.int 16))) (aFxMul (AVal.int 26149) (aFxSub __xal_var_v (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))) else (if aTruth (aFxEq __xal_var_mode (AVal.int 1)) then (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxMul (AVal.int 16384) __xal_var_y) (aFxMul (AVal.int 22970) (aFxSub __xal_var_v (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))) else (if aTruth (aFxEq __xal_var_mode (AVal.int 2)) then (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxMul (AVal.int 19077) (aFxSub __xal_var_y (AVal.int 16))) (aFxMul (AVal.int 29372) (aFxSub __xal_var_v (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))) else (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxMul (AVal.int 16384) __xal_var_y) (aFxMul (AVal.int 25802) (aFxSub __xal_var_v (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))))))))))

def media_geom_yuv_ref_r_typed (__xal_var_y : Int) (__xal_var_v : Int) (__xal_var_mode : Int) : Int :=
  (if _h : (aFxWrap __xal_var_mode) = (aFxWrap 0) then (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt 19077 (aFxSubInt __xal_var_y 16)) (aFxMulInt 26149 (aFxSubInt __xal_var_v 128))) 8192) 14)) else (if _h : (aFxWrap __xal_var_mode) = (aFxWrap 1) then (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt 16384 __xal_var_y) (aFxMulInt 22970 (aFxSubInt __xal_var_v 128))) 8192) 14)) else (if _h : (aFxWrap __xal_var_mode) = (aFxWrap 2) then (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt 19077 (aFxSubInt __xal_var_y 16)) (aFxMulInt 29372 (aFxSubInt __xal_var_v 128))) 8192) 14)) else (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt 16384 __xal_var_y) (aFxMulInt 25802 (aFxSubInt __xal_var_v 128))) 8192) 14)))))

/-- Alien type: (y : Int) -> (u : Int) -> (v : Int) -> (mode : Int) -> Int -/
def media_geom_yuv_ref_g (__xal_var_y : AVal) (__xal_var_u : AVal) (__xal_var_v : AVal) (__xal_var_mode : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_u) (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_mode) (aRet61 (if aTruth (aFxEq __xal_var_mode (AVal.int 0)) then (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxAdd (aFxMul (AVal.int 19077) (aFxSub __xal_var_y (AVal.int 16))) (aFxMul (AVal.int (-6419)) (aFxSub __xal_var_u (AVal.int 128)))) (aFxMul (AVal.int (-13320)) (aFxSub __xal_var_v (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))) else (if aTruth (aFxEq __xal_var_mode (AVal.int 1)) then (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxAdd (aFxMul (AVal.int 16384) __xal_var_y) (aFxMul (AVal.int (-5638)) (aFxSub __xal_var_u (AVal.int 128)))) (aFxMul (AVal.int (-11700)) (aFxSub __xal_var_v (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))) else (if aTruth (aFxEq __xal_var_mode (AVal.int 2)) then (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxAdd (aFxMul (AVal.int 19077) (aFxSub __xal_var_y (AVal.int 16))) (aFxMul (AVal.int (-3494)) (aFxSub __xal_var_u (AVal.int 128)))) (aFxMul (AVal.int (-8731)) (aFxSub __xal_var_v (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))) else (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxAdd (aFxMul (AVal.int 16384) __xal_var_y) (aFxMul (AVal.int (-3069)) (aFxSub __xal_var_u (AVal.int 128)))) (aFxMul (AVal.int (-7670)) (aFxSub __xal_var_v (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14)))))))))))

def media_geom_yuv_ref_g_typed (__xal_var_y : Int) (__xal_var_u : Int) (__xal_var_v : Int) (__xal_var_mode : Int) : Int :=
  (if _h : (aFxWrap __xal_var_mode) = (aFxWrap 0) then (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt 19077 (aFxSubInt __xal_var_y 16)) (aFxMulInt (-6419) (aFxSubInt __xal_var_u 128))) (aFxMulInt (-13320) (aFxSubInt __xal_var_v 128))) 8192) 14)) else (if _h : (aFxWrap __xal_var_mode) = (aFxWrap 1) then (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt 16384 __xal_var_y) (aFxMulInt (-5638) (aFxSubInt __xal_var_u 128))) (aFxMulInt (-11700) (aFxSubInt __xal_var_v 128))) 8192) 14)) else (if _h : (aFxWrap __xal_var_mode) = (aFxWrap 2) then (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt 19077 (aFxSubInt __xal_var_y 16)) (aFxMulInt (-3494) (aFxSubInt __xal_var_u 128))) (aFxMulInt (-8731) (aFxSubInt __xal_var_v 128))) 8192) 14)) else (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt 16384 __xal_var_y) (aFxMulInt (-3069) (aFxSubInt __xal_var_u 128))) (aFxMulInt (-7670) (aFxSubInt __xal_var_v 128))) 8192) 14)))))

/-- Alien type: (y : Int) -> (u : Int) -> (mode : Int) -> Int -/
def media_geom_yuv_ref_b (__xal_var_y : AVal) (__xal_var_u : AVal) (__xal_var_mode : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_u) (aGuard (aIn61 __xal_var_mode) (aRet61 (if aTruth (aFxEq __xal_var_mode (AVal.int 0)) then (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxMul (AVal.int 19077) (aFxSub __xal_var_y (AVal.int 16))) (aFxMul (AVal.int 33050) (aFxSub __xal_var_u (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))) else (if aTruth (aFxEq __xal_var_mode (AVal.int 1)) then (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxMul (AVal.int 16384) __xal_var_y) (aFxMul (AVal.int 29032) (aFxSub __xal_var_u (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))) else (if aTruth (aFxEq __xal_var_mode (AVal.int 2)) then (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxMul (AVal.int 19077) (aFxSub __xal_var_y (AVal.int 16))) (aFxMul (AVal.int 34610) (aFxSub __xal_var_u (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))) else (media_geom_clamp_u8 (aFxShr (aFxAdd (aFxAdd (aFxMul (AVal.int 16384) __xal_var_y) (aFxMul (AVal.int 30402) (aFxSub __xal_var_u (AVal.int 128)))) (AVal.int 8192)) (AVal.int 14))))))))))

def media_geom_yuv_ref_b_typed (__xal_var_y : Int) (__xal_var_u : Int) (__xal_var_mode : Int) : Int :=
  (if _h : (aFxWrap __xal_var_mode) = (aFxWrap 0) then (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt 19077 (aFxSubInt __xal_var_y 16)) (aFxMulInt 33050 (aFxSubInt __xal_var_u 128))) 8192) 14)) else (if _h : (aFxWrap __xal_var_mode) = (aFxWrap 1) then (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt 16384 __xal_var_y) (aFxMulInt 29032 (aFxSubInt __xal_var_u 128))) 8192) 14)) else (if _h : (aFxWrap __xal_var_mode) = (aFxWrap 2) then (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt 19077 (aFxSubInt __xal_var_y 16)) (aFxMulInt 34610 (aFxSubInt __xal_var_u 128))) 8192) 14)) else (media_geom_clamp_u8_typed (aFxShrInt (aFxAddInt (aFxAddInt (aFxMulInt 16384 __xal_var_y) (aFxMulInt 30402 (aFxSubInt __xal_var_u 128))) 8192) 14)))))

/-- Alien type: (v : Int) -> (n : Int) -> Int -/
def media_geom_lut_pos (__xal_var_v : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_n) (aRet61 (aFxShr (aFxMul (aFxAdd (aFxMul (aFxMul __xal_var_v (aFxSub __xal_var_n (AVal.int 1))) (AVal.int 256)) (AVal.int 127)) (AVal.int 16843010)) (AVal.int 32)))))

def media_geom_lut_pos_int (__xal_var_v : Int) (__xal_var_n : Int) : Int :=
  (aFxShrInt (aFxMulInt (aFxAddInt (aFxMulInt (aFxMulInt __xal_var_v (aFxSubInt __xal_var_n 1)) 256) 127) 16843010) 32)

@[simp] def media_geom_lut_pos_typed (__xal_var_v : Int) (__xal_var_n : Int) : Int :=
  (aFxShrInt (aFxMulInt (aFxAddInt (aFxMulInt (aFxMulInt __xal_var_v (aFxSubInt __xal_var_n 1)) 256) 127) 16843010) 32)

/-- Alien type: (p : Int) -> (n : Int) -> Int -/
def media_geom_lut_idx (__xal_var_p : AVal) (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_n) (aRet61 (media_geom_min2 (aFxShr __xal_var_p (AVal.int 8)) (aFxSub __xal_var_n (AVal.int 2))))))

@[simp] def media_geom_lut_idx_typed (__xal_var_p : Int) (__xal_var_n : Int) : Int :=
  (media_geom_min2_typed (aFxShrInt __xal_var_p 8) (aFxSubInt __xal_var_n 2))

/-- Alien type: (p : Int) -> (idx : Int) -> Int -/
def media_geom_lut_frac (__xal_var_p : AVal) (__xal_var_idx : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_idx) (aRet61 (aFxSub __xal_var_p (aFxShl __xal_var_idx (AVal.int 8))))))

def media_geom_lut_frac_int (__xal_var_p : Int) (__xal_var_idx : Int) : Int :=
  (aFxSubInt __xal_var_p (aFxShlInt __xal_var_idx 8))

@[simp] def media_geom_lut_frac_typed (__xal_var_p : Int) (__xal_var_idx : Int) : Int :=
  (aFxSubInt __xal_var_p (aFxShlInt __xal_var_idx 8))

/-- Alien type: (fr : Int) -> (fg : Int) -> (fb : Int) -> Int -/
def media_geom_lut_tet_w0 (__xal_var_fr : AVal) (__xal_var_fg : AVal) (__xal_var_fb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fr) (aGuard (aIn61 __xal_var_fg) (aGuard (aIn61 __xal_var_fb) (aRet61 (aFxSub (AVal.int 256) (media_geom_max2 __xal_var_fr (media_geom_max2 __xal_var_fg __xal_var_fb)))))))

@[simp] def media_geom_lut_tet_w0_typed (__xal_var_fr : Int) (__xal_var_fg : Int) (__xal_var_fb : Int) : Int :=
  (aFxSubInt 256 (media_geom_max2_typed __xal_var_fr (media_geom_max2_typed __xal_var_fg __xal_var_fb)))

/-- Alien type: (fr : Int) -> (fg : Int) -> (fb : Int) -> Int -/
def media_geom_lut_tet_w1 (__xal_var_fr : AVal) (__xal_var_fg : AVal) (__xal_var_fb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fr) (aGuard (aIn61 __xal_var_fg) (aGuard (aIn61 __xal_var_fb) (aRet61 (let __xal_var_hi := (media_geom_max2 __xal_var_fr (media_geom_max2 __xal_var_fg __xal_var_fb)); (let __xal_var_lo := (media_geom_min2 __xal_var_fr (media_geom_min2 __xal_var_fg __xal_var_fb)); (let __xal_var_mid := (aFxSub (aFxAdd (aFxAdd __xal_var_fr __xal_var_fg) __xal_var_fb) (aFxAdd __xal_var_hi __xal_var_lo)); (aFxSub __xal_var_hi __xal_var_mid))))))))

@[simp] def media_geom_lut_tet_w1_typed (__xal_var_fr : Int) (__xal_var_fg : Int) (__xal_var_fb : Int) : Int :=
  (let __xal_var_hi := (media_geom_max2_typed __xal_var_fr (media_geom_max2_typed __xal_var_fg __xal_var_fb)); (let __xal_var_lo := (media_geom_min2_typed __xal_var_fr (media_geom_min2_typed __xal_var_fg __xal_var_fb)); (let __xal_var_mid := (aFxSubInt (aFxAddInt (aFxAddInt __xal_var_fr __xal_var_fg) __xal_var_fb) (aFxAddInt __xal_var_hi __xal_var_lo)); (aFxSubInt __xal_var_hi __xal_var_mid))))

/-- Alien type: (fr : Int) -> (fg : Int) -> (fb : Int) -> Int -/
def media_geom_lut_tet_w2 (__xal_var_fr : AVal) (__xal_var_fg : AVal) (__xal_var_fb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fr) (aGuard (aIn61 __xal_var_fg) (aGuard (aIn61 __xal_var_fb) (aRet61 (let __xal_var_hi := (media_geom_max2 __xal_var_fr (media_geom_max2 __xal_var_fg __xal_var_fb)); (let __xal_var_lo := (media_geom_min2 __xal_var_fr (media_geom_min2 __xal_var_fg __xal_var_fb)); (let __xal_var_mid := (aFxSub (aFxAdd (aFxAdd __xal_var_fr __xal_var_fg) __xal_var_fb) (aFxAdd __xal_var_hi __xal_var_lo)); (aFxSub __xal_var_mid __xal_var_lo))))))))

@[simp] def media_geom_lut_tet_w2_typed (__xal_var_fr : Int) (__xal_var_fg : Int) (__xal_var_fb : Int) : Int :=
  (let __xal_var_hi := (media_geom_max2_typed __xal_var_fr (media_geom_max2_typed __xal_var_fg __xal_var_fb)); (let __xal_var_lo := (media_geom_min2_typed __xal_var_fr (media_geom_min2_typed __xal_var_fg __xal_var_fb)); (let __xal_var_mid := (aFxSubInt (aFxAddInt (aFxAddInt __xal_var_fr __xal_var_fg) __xal_var_fb) (aFxAddInt __xal_var_hi __xal_var_lo)); (aFxSubInt __xal_var_mid __xal_var_lo))))

/-- Alien type: (fr : Int) -> (fg : Int) -> (fb : Int) -> Int -/
def media_geom_lut_tet_w3 (__xal_var_fr : AVal) (__xal_var_fg : AVal) (__xal_var_fb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fr) (aGuard (aIn61 __xal_var_fg) (aGuard (aIn61 __xal_var_fb) (aRet61 (media_geom_min2 __xal_var_fr (media_geom_min2 __xal_var_fg __xal_var_fb))))))

@[simp] def media_geom_lut_tet_w3_typed (__xal_var_fr : Int) (__xal_var_fg : Int) (__xal_var_fb : Int) : Int :=
  (media_geom_min2_typed __xal_var_fr (media_geom_min2_typed __xal_var_fg __xal_var_fb))

/-- Alien type: (w0 : Int) -> (c0 : Int) -> (w1 : Int) -> (c1 : Int) -> (w2 : Int) -> (c2 : Int) -> (w3 : Int) -> (c3 : Int) -> Int -/
def media_geom_lut_tet_interp (__xal_var_w0 : AVal) (__xal_var_c0 : AVal) (__xal_var_w1 : AVal) (__xal_var_c1 : AVal) (__xal_var_w2 : AVal) (__xal_var_c2 : AVal) (__xal_var_w3 : AVal) (__xal_var_c3 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w0) (aGuard (aIn61 __xal_var_c0) (aGuard (aIn61 __xal_var_w1) (aGuard (aIn61 __xal_var_c1) (aGuard (aIn61 __xal_var_w2) (aGuard (aIn61 __xal_var_c2) (aGuard (aIn61 __xal_var_w3) (aGuard (aIn61 __xal_var_c3) (aRet61 (aFxShr (aFxAdd (aFxAdd (aFxAdd (aFxMul __xal_var_w0 __xal_var_c0) (aFxMul __xal_var_w1 __xal_var_c1)) (aFxAdd (aFxMul __xal_var_w2 __xal_var_c2) (aFxMul __xal_var_w3 __xal_var_c3))) (AVal.int 32768)) (AVal.int 16)))))))))))

def media_geom_lut_tet_interp_int (__xal_var_w0 : Int) (__xal_var_c0 : Int) (__xal_var_w1 : Int) (__xal_var_c1 : Int) (__xal_var_w2 : Int) (__xal_var_c2 : Int) (__xal_var_w3 : Int) (__xal_var_c3 : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_w0 __xal_var_c0) (aFxMulInt __xal_var_w1 __xal_var_c1)) (aFxAddInt (aFxMulInt __xal_var_w2 __xal_var_c2) (aFxMulInt __xal_var_w3 __xal_var_c3))) 32768) 16)

@[simp] def media_geom_lut_tet_interp_typed (__xal_var_w0 : Int) (__xal_var_c0 : Int) (__xal_var_w1 : Int) (__xal_var_c1 : Int) (__xal_var_w2 : Int) (__xal_var_c2 : Int) (__xal_var_w3 : Int) (__xal_var_c3 : Int) : Int :=
  (aFxShrInt (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_w0 __xal_var_c0) (aFxMulInt __xal_var_w1 __xal_var_c1)) (aFxAddInt (aFxMulInt __xal_var_w2 __xal_var_c2) (aFxMulInt __xal_var_w3 __xal_var_c3))) 32768) 16)

/-- Alien type: (c : Int) -> (a : Int) -> Int -/
def media_geom_premul_u8 (__xal_var_c : AVal) (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_c) (aGuard (aIn61 __xal_var_a) (aRet61 (aFxShr (aFxMul (aFxAdd (aFxMul __xal_var_c __xal_var_a) (AVal.int 127)) (AVal.int 16843010)) (AVal.int 32)))))

def media_geom_premul_u8_int (__xal_var_c : Int) (__xal_var_a : Int) : Int :=
  (aFxShrInt (aFxMulInt (aFxAddInt (aFxMulInt __xal_var_c __xal_var_a) 127) 16843010) 32)

@[simp] def media_geom_premul_u8_typed (__xal_var_c : Int) (__xal_var_a : Int) : Int :=
  (aFxShrInt (aFxMulInt (aFxAddInt (aFxMulInt __xal_var_c __xal_var_a) 127) 16843010) 32)

/-- Alien type: (w : Int) -> (h : Int) -> Int -/
def media_geom_vp8_mb_dims (__xal_var_w : AVal) (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_w (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_w (AVal.int 16383)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_h (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_h (AVal.int 16383))))) then (AVal.int (-1)) else (aFxAdd (aFxShl (aFxShr (aFxAdd __xal_var_w (AVal.int 15)) (AVal.int 4)) (AVal.int 16)) (aFxShr (aFxAdd __xal_var_h (AVal.int 15)) (AVal.int 4)))))))

@[simp] def media_geom_vp8_mb_dims_typed (__xal_var_w : Int) (__xal_var_h : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_w) < (aFxWrap 1))) || (decide ((aFxWrap __xal_var_w) > (aFxWrap 16383)))) || (decide ((aFxWrap __xal_var_h) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_h) > (aFxWrap 16383)))) then (-1) else (aFxAddInt (aFxShlInt (aFxShrInt (aFxAddInt __xal_var_w 15) 4) 16) (aFxShrInt (aFxAddInt __xal_var_h 15) 4)))

/-- Alien type: (cur : Int) -> (part_size : Int) -> (payload_len : Int) -> Int -/
def media_geom_vp8_next_part_end (__xal_var_cur : AVal) (__xal_var_part_45_size : AVal) (__xal_var_payload_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cur) (aGuard (aIn61 __xal_var_part_45_size) (aGuard (aIn61 __xal_var_payload_45_len) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_cur (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_part_45_size (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_payload_45_len (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_payload_45_len media_geom_max_byte_cap); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_cur __xal_var_payload_45_len); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_part_45_size (aFxSub __xal_var_payload_45_len __xal_var_cur))))))) then (AVal.int (-1)) else (aFxAdd __xal_var_cur __xal_var_part_45_size))))))

def media_geom_vp8_next_part_end_typed (__xal_var_cur : Int) (__xal_var_part_45_size : Int) (__xal_var_payload_45_len : Int) : Int :=
  (if _h : (if _h : (aFxWrap __xal_var_cur) < (aFxWrap 0) then true else (if _h : (aFxWrap __xal_var_part_45_size) < (aFxWrap 0) then true else (if _h : (aFxWrap __xal_var_payload_45_len) < (aFxWrap 0) then true else (if _h : (aFxWrap __xal_var_payload_45_len) > (aFxWrap media_geom_max_byte_cap_typed) then true else (if _h : (aFxWrap __xal_var_cur) > (aFxWrap __xal_var_payload_45_len) then true else (decide ((aFxWrap __xal_var_part_45_size) > (aFxWrap (aFxSubInt __xal_var_payload_45_len __xal_var_cur))))))))) then (-1) else (aFxAddInt __xal_var_cur __xal_var_part_45_size))

/-- Alien type: (x : Int) -> (y : Int) -> (fw : Int) -> (fh : Int) -> (cw : Int) -> (ch : Int) -> Bool -/
def media_geom_anmf_rect_in_canvas_p (__xal_var_x : AVal) (__xal_var_y : AVal) (__xal_var_fw : AVal) (__xal_var_fh : AVal) (__xal_var_cw : AVal) (__xal_var_ch : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_fw) (aGuard (aIn61 __xal_var_fh) (aGuard (aIn61 __xal_var_cw) (aGuard (aIn61 __xal_var_ch) (if aTruth (aFxGe __xal_var_x (AVal.int 0)) then (if aTruth (aFxGe __xal_var_y (AVal.int 0)) then (if aTruth (aFxGe __xal_var_fw (AVal.int 1)) then (if aTruth (aFxGe __xal_var_fh (AVal.int 1)) then (if aTruth (aFxGe __xal_var_cw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_cw (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_ch (AVal.int 1)) then (if aTruth (aFxLe __xal_var_ch (AVal.int 65535)) then (if aTruth (aFxLe __xal_var_fw __xal_var_cw) then (if aTruth (aFxLe __xal_var_fh __xal_var_ch) then (if aTruth (aFxLe __xal_var_x (aFxSub __xal_var_cw __xal_var_fw)) then (aFxLe __xal_var_y (aFxSub __xal_var_ch __xal_var_fh)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

def media_geom_anmf_rect_in_canvas_p_typed (__xal_var_x : Int) (__xal_var_y : Int) (__xal_var_fw : Int) (__xal_var_fh : Int) (__xal_var_cw : Int) (__xal_var_ch : Int) : Bool :=
  ((((((((((((decide ((aFxWrap __xal_var_x) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_y) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_fw) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_fh) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_cw) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_cw) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_ch) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ch) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_fw) <= (aFxWrap __xal_var_cw)))) && (decide ((aFxWrap __xal_var_fh) <= (aFxWrap __xal_var_ch)))) && (decide ((aFxWrap __xal_var_x) <= (aFxWrap (aFxSubInt __xal_var_cw __xal_var_fw))))) && (decide ((aFxWrap __xal_var_y) <= (aFxWrap (aFxSubInt __xal_var_ch __xal_var_fh)))))

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def media_geom_ceil_div (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLe __xal_var_b (AVal.int 0)) then (AVal.int 0) else (aFxDiv (aFxAdd __xal_var_a (aFxSub __xal_var_b (AVal.int 1))) __xal_var_b)))))

@[simp] def media_geom_ceil_div_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_b) <= (aFxWrap 0) then 0 else (aFxDivInt (aFxAddInt __xal_var_a (aFxSubInt __xal_var_b 1)) __xal_var_b))

/-- Alien type: (idx : Int) -> (ncomp : Int) -> (hi : Int) -> (vi : Int) -> Bool -/
def media_geom_jpeg_comp_hv_ok (__xal_var_idx : AVal) (__xal_var_ncomp : AVal) (__xal_var_hi : AVal) (__xal_var_vi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_idx) (aGuard (aIn61 __xal_var_ncomp) (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_vi) (if aTruth (aFxLt __xal_var_idx __xal_var_ncomp) then (if aTruth (aFxGe __xal_var_hi (AVal.int 1)) then (if aTruth (aFxLe __xal_var_hi (AVal.int 4)) then (if aTruth (aFxGe __xal_var_vi (AVal.int 1)) then (aFxLe __xal_var_vi (AVal.int 4)) else AVal.nil) else AVal.nil) else AVal.nil) else (if aTruth (aFxEq __xal_var_hi (AVal.int 0)) then (aFxEq __xal_var_vi (AVal.int 0)) else AVal.nil))))))

@[simp] def media_geom_jpeg_comp_hv_ok_typed (__xal_var_idx : Int) (__xal_var_ncomp : Int) (__xal_var_hi : Int) (__xal_var_vi : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_idx) < (aFxWrap __xal_var_ncomp) then ((((decide ((aFxWrap __xal_var_hi) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_hi) <= (aFxWrap 4)))) && (decide ((aFxWrap __xal_var_vi) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_vi) <= (aFxWrap 4)))) else ((decide ((aFxWrap __xal_var_hi) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_vi) = (aFxWrap 0)))))

/-- Alien type: (idx : Int) -> (ncomp : Int) -> (hi : Int) -> (vi : Int) -> (mcols : Int) -> (mrows : Int) -> (prog : Bool) -> Int -/
def media_geom_jpeg_comp_words (__xal_var_idx : AVal) (__xal_var_ncomp : AVal) (__xal_var_hi : AVal) (__xal_var_vi : AVal) (__xal_var_mcols : AVal) (__xal_var_mrows : AVal) (__xal_var_prog : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_idx) (aGuard (aIn61 __xal_var_ncomp) (aGuard (aIn61 __xal_var_hi) (aGuard (aIn61 __xal_var_vi) (aGuard (aIn61 __xal_var_mcols) (aGuard (aIn61 __xal_var_mrows) (aRet61 (if aTruth (aFxLt __xal_var_idx __xal_var_ncomp) then (let __xal_var_nblks := (aFxMul (aFxMul __xal_var_mcols __xal_var_hi) (aFxMul __xal_var_mrows __xal_var_vi)); (aFxAdd (aFxShl __xal_var_nblks (if aTruth __xal_var_prog then (AVal.int 5) else (AVal.int 4))) (AVal.int 4))) else (AVal.int 0)))))))))

@[simp] def media_geom_jpeg_comp_words_typed (__xal_var_idx : Int) (__xal_var_ncomp : Int) (__xal_var_hi : Int) (__xal_var_vi : Int) (__xal_var_mcols : Int) (__xal_var_mrows : Int) (__xal_var_prog : Bool) : Int :=
  (if _h : (aFxWrap __xal_var_idx) < (aFxWrap __xal_var_ncomp) then (let __xal_var_nblks := (aFxMulInt (aFxMulInt __xal_var_mcols __xal_var_hi) (aFxMulInt __xal_var_mrows __xal_var_vi)); (aFxAddInt (aFxShlInt __xal_var_nblks (if _h : __xal_var_prog then 5 else 4)) 4)) else 0)

/-- Alien type: (w : Int) -> (h : Int) -> (ncomp : Int) -> (h1 : Int) -> (v1 : Int) -> (h2 : Int) -> (v2 : Int) -> (h3 : Int) -> (v3 : Int) -> (h4 : Int) -> (v4 : Int) -> (prog : Bool) -> (max_bytes : Int) -> Bool -/
def media_geom_jpeg_mcu_bounds_ok (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_ncomp : AVal) (__xal_var_h1 : AVal) (__xal_var_v1 : AVal) (__xal_var_h2 : AVal) (__xal_var_v2 : AVal) (__xal_var_h3 : AVal) (__xal_var_v3 : AVal) (__xal_var_h4 : AVal) (__xal_var_v4 : AVal) (__xal_var_prog : AVal) (__xal_var_max_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_ncomp) (aGuard (aIn61 __xal_var_h1) (aGuard (aIn61 __xal_var_v1) (aGuard (aIn61 __xal_var_h2) (aGuard (aIn61 __xal_var_v2) (aGuard (aIn61 __xal_var_h3) (aGuard (aIn61 __xal_var_v3) (aGuard (aIn61 __xal_var_h4) (aGuard (aIn61 __xal_var_v4) (aGuard (aIn61 __xal_var_max_45_bytes) (if aTruth (if aTruth (aFxGe __xal_var_w (AVal.int 1)) then (if aTruth (aFxLe __xal_var_w (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_h (AVal.int 1)) then (if aTruth (aFxLe __xal_var_h (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_ncomp (AVal.int 1)) then (if aTruth (aFxLe __xal_var_ncomp (AVal.int 4)) then (if aTruth (aFxGe __xal_var_max_45_bytes (AVal.int 1)) then (if aTruth (media_geom_jpeg_comp_hv_ok (AVal.int 0) __xal_var_ncomp __xal_var_h1 __xal_var_v1) then (if aTruth (media_geom_jpeg_comp_hv_ok (AVal.int 1) __xal_var_ncomp __xal_var_h2 __xal_var_v2) then (if aTruth (media_geom_jpeg_comp_hv_ok (AVal.int 2) __xal_var_ncomp __xal_var_h3 __xal_var_v3) then (media_geom_jpeg_comp_hv_ok (AVal.int 3) __xal_var_ncomp __xal_var_h4 __xal_var_v4) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (let __xal_var_mh := (media_geom_max2 (media_geom_max2 __xal_var_h1 __xal_var_h2) (media_geom_max2 __xal_var_h3 __xal_var_h4)); (let __xal_var_mv := (media_geom_max2 (media_geom_max2 __xal_var_v1 __xal_var_v2) (media_geom_max2 __xal_var_v3 __xal_var_v4)); (let __xal_var_mcols := (media_geom_ceil_div __xal_var_w (aFxShl __xal_var_mh (AVal.int 3))); (let __xal_var_mrows := (media_geom_ceil_div __xal_var_h (aFxShl __xal_var_mv (AVal.int 3))); (let __xal_var_w1 := (media_geom_jpeg_comp_words (AVal.int 0) __xal_var_ncomp __xal_var_h1 __xal_var_v1 __xal_var_mcols __xal_var_mrows __xal_var_prog); (let __xal_var_w2 := (media_geom_jpeg_comp_words (AVal.int 1) __xal_var_ncomp __xal_var_h2 __xal_var_v2 __xal_var_mcols __xal_var_mrows __xal_var_prog); (let __xal_var_w3 := (media_geom_jpeg_comp_words (AVal.int 2) __xal_var_ncomp __xal_var_h3 __xal_var_v3 __xal_var_mcols __xal_var_mrows __xal_var_prog); (let __xal_var_w4 := (media_geom_jpeg_comp_words (AVal.int 3) __xal_var_ncomp __xal_var_h4 __xal_var_v4 __xal_var_mcols __xal_var_mrows __xal_var_prog); (let __xal_var_init_45_used := (if aTruth __xal_var_prog then (aFxMul (aFxMul __xal_var_w __xal_var_h) __xal_var_ncomp) else (AVal.int 0)); (let __xal_var_tot_45_bytes := (aFxAdd __xal_var_init_45_used (aFxShl (aFxAdd (aFxAdd __xal_var_w1 __xal_var_w2) (aFxAdd __xal_var_w3 __xal_var_w4)) (AVal.int 2))); (if aTruth (aFxLe __xal_var_w1 (AVal.int 134217724)) then (if aTruth (aFxLe __xal_var_w2 (AVal.int 134217724)) then (if aTruth (aFxLe __xal_var_w3 (AVal.int 134217724)) then (if aTruth (aFxLe __xal_var_w4 (AVal.int 134217724)) then (aFxLe __xal_var_tot_45_bytes __xal_var_max_45_bytes) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))))) else AVal.nil)))))))))))))

def media_geom_jpeg_mcu_bounds_ok_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_ncomp : Int) (__xal_var_h1 : Int) (__xal_var_v1 : Int) (__xal_var_h2 : Int) (__xal_var_v2 : Int) (__xal_var_h3 : Int) (__xal_var_v3 : Int) (__xal_var_h4 : Int) (__xal_var_v4 : Int) (__xal_var_prog : Bool) (__xal_var_max_45_bytes : Int) : Bool :=
  (if _h : (if _h : (aFxWrap __xal_var_w) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_w) <= (aFxWrap 65535) then (if _h : (aFxWrap __xal_var_h) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_h) <= (aFxWrap 65535) then (if _h : (aFxWrap __xal_var_ncomp) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_ncomp) <= (aFxWrap 4) then (if _h : (aFxWrap __xal_var_max_45_bytes) >= (aFxWrap 1) then (if _h : (media_geom_jpeg_comp_hv_ok_typed 0 __xal_var_ncomp __xal_var_h1 __xal_var_v1) then (if _h : (media_geom_jpeg_comp_hv_ok_typed 1 __xal_var_ncomp __xal_var_h2 __xal_var_v2) then (if _h : (media_geom_jpeg_comp_hv_ok_typed 2 __xal_var_ncomp __xal_var_h3 __xal_var_v3) then (media_geom_jpeg_comp_hv_ok_typed 3 __xal_var_ncomp __xal_var_h4 __xal_var_v4) else false) else false) else false) else false) else false) else false) else false) else false) else false) else false) then (let __xal_var_mh := (media_geom_max2_typed (media_geom_max2_typed __xal_var_h1 __xal_var_h2) (media_geom_max2_typed __xal_var_h3 __xal_var_h4)); (let __xal_var_mv := (media_geom_max2_typed (media_geom_max2_typed __xal_var_v1 __xal_var_v2) (media_geom_max2_typed __xal_var_v3 __xal_var_v4)); (let __xal_var_mcols := (media_geom_ceil_div_typed __xal_var_w (aFxShlInt __xal_var_mh 3)); (let __xal_var_mrows := (media_geom_ceil_div_typed __xal_var_h (aFxShlInt __xal_var_mv 3)); (let __xal_var_w1 := (media_geom_jpeg_comp_words_typed 0 __xal_var_ncomp __xal_var_h1 __xal_var_v1 __xal_var_mcols __xal_var_mrows __xal_var_prog); (let __xal_var_w2 := (media_geom_jpeg_comp_words_typed 1 __xal_var_ncomp __xal_var_h2 __xal_var_v2 __xal_var_mcols __xal_var_mrows __xal_var_prog); (let __xal_var_w3 := (media_geom_jpeg_comp_words_typed 2 __xal_var_ncomp __xal_var_h3 __xal_var_v3 __xal_var_mcols __xal_var_mrows __xal_var_prog); (let __xal_var_w4 := (media_geom_jpeg_comp_words_typed 3 __xal_var_ncomp __xal_var_h4 __xal_var_v4 __xal_var_mcols __xal_var_mrows __xal_var_prog); (let __xal_var_init_45_used := (if _h : __xal_var_prog then (aFxMulInt (aFxMulInt __xal_var_w __xal_var_h) __xal_var_ncomp) else 0); (let __xal_var_tot_45_bytes := (aFxAddInt __xal_var_init_45_used (aFxShlInt (aFxAddInt (aFxAddInt __xal_var_w1 __xal_var_w2) (aFxAddInt __xal_var_w3 __xal_var_w4)) 2)); (((((decide ((aFxWrap __xal_var_w1) <= (aFxWrap 134217724))) && (decide ((aFxWrap __xal_var_w2) <= (aFxWrap 134217724)))) && (decide ((aFxWrap __xal_var_w3) <= (aFxWrap 134217724)))) && (decide ((aFxWrap __xal_var_w4) <= (aFxWrap 134217724)))) && (decide ((aFxWrap __xal_var_tot_45_bytes) <= (aFxWrap __xal_var_max_45_bytes)))))))))))))) else false)

/-- Alien type: (prog : Bool) -> (ns : Int) -> (ss : Int) -> (se : Int) -> (ah : Int) -> (al : Int) -> (blk_sum : Int) -> Bool -/
def media_geom_jpeg_scan_spec_ok (__xal_var_prog : AVal) (__xal_var_ns : AVal) (__xal_var_ss : AVal) (__xal_var_se : AVal) (__xal_var_ah : AVal) (__xal_var_al : AVal) (__xal_var_blk_45_sum : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ns) (aGuard (aIn61 __xal_var_ss) (aGuard (aIn61 __xal_var_se) (aGuard (aIn61 __xal_var_ah) (aGuard (aIn61 __xal_var_al) (aGuard (aIn61 __xal_var_blk_45_sum) (if aTruth (aFxGe __xal_var_ns (AVal.int 1)) then (if aTruth (aFxLe __xal_var_ns (AVal.int 4)) then (if aTruth (let __xal_or := (aFxEq __xal_var_ns (AVal.int 1)); if aTruth __xal_or then __xal_or else (if aTruth (aFxGe __xal_var_blk_45_sum (AVal.int 1)) then (aFxLe __xal_var_blk_45_sum (AVal.int 10)) else AVal.nil)) then (if aTruth __xal_var_prog then (if aTruth (aFxGe __xal_var_ss (AVal.int 0)) then (if aTruth (aFxLe __xal_var_ss __xal_var_se) then (if aTruth (aFxLe __xal_var_se (AVal.int 63)) then (if aTruth (aFxGe __xal_var_ah (AVal.int 0)) then (if aTruth (aFxLe __xal_var_ah (AVal.int 13)) then (if aTruth (aFxGe __xal_var_al (AVal.int 0)) then (if aTruth (aFxLe __xal_var_al (AVal.int 13)) then (if aTruth (let __xal_or := (aFxEq __xal_var_ah (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_ah (aFxAdd __xal_var_al (AVal.int 1)))) then (let __xal_or := (if aTruth (aFxEq __xal_var_ss (AVal.int 0)) then (aFxEq __xal_var_se (AVal.int 0)) else AVal.nil); if aTruth __xal_or then __xal_or else (if aTruth (aFxGe __xal_var_ss (AVal.int 1)) then (aFxEq __xal_var_ns (AVal.int 1)) else AVal.nil)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else (if aTruth (aFxEq __xal_var_ss (AVal.int 0)) then (if aTruth (aFxEq __xal_var_se (AVal.int 63)) then (if aTruth (aFxEq __xal_var_ah (AVal.int 0)) then (aFxEq __xal_var_al (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil)) else AVal.nil) else AVal.nil) else AVal.nil)))))))

def media_geom_jpeg_scan_spec_ok_typed (__xal_var_prog : Bool) (__xal_var_ns : Int) (__xal_var_ss : Int) (__xal_var_se : Int) (__xal_var_ah : Int) (__xal_var_al : Int) (__xal_var_blk_45_sum : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_ns) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_ns) <= (aFxWrap 4)))) && ((decide ((aFxWrap __xal_var_ns) = (aFxWrap 1))) || ((decide ((aFxWrap __xal_var_blk_45_sum) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_blk_45_sum) <= (aFxWrap 10)))))) && (if _h : __xal_var_prog then (((((((((decide ((aFxWrap __xal_var_ss) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_ss) <= (aFxWrap __xal_var_se)))) && (decide ((aFxWrap __xal_var_se) <= (aFxWrap 63)))) && (decide ((aFxWrap __xal_var_ah) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ah) <= (aFxWrap 13)))) && (decide ((aFxWrap __xal_var_al) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_al) <= (aFxWrap 13)))) && ((decide ((aFxWrap __xal_var_ah) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_ah) = (aFxWrap (aFxAddInt __xal_var_al 1)))))) && (((decide ((aFxWrap __xal_var_ss) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_se) = (aFxWrap 0)))) || ((decide ((aFxWrap __xal_var_ss) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_ns) = (aFxWrap 1)))))) else ((((decide ((aFxWrap __xal_var_ss) = (aFxWrap 0))) && (decide ((aFxWrap __xal_var_se) = (aFxWrap 63)))) && (decide ((aFxWrap __xal_var_ah) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_al) = (aFxWrap 0))))))

/-- Alien type: (k : Int) -> (r : Int) -> (se : Int) -> (is_zrl : Bool) -> Bool -/
def media_geom_jpeg_ac_step_ok (__xal_var_k : AVal) (__xal_var_r : AVal) (__xal_var_se : AVal) (__xal_var_is_45_zrl : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_k) (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_se) (if aTruth (aFxGe __xal_var_k (AVal.int 1)) then (if aTruth (aFxLe __xal_var_k __xal_var_se) then (if aTruth (aFxLe __xal_var_se (AVal.int 63)) then (if aTruth __xal_var_is_45_zrl then (if aTruth (aFxEq __xal_var_r (AVal.int 16)) then (aFxLe (aFxAdd __xal_var_k (AVal.int 16)) (aFxAdd __xal_var_se (AVal.int 1))) else AVal.nil) else (if aTruth (aFxGe __xal_var_r (AVal.int 0)) then (if aTruth (aFxLe __xal_var_r (AVal.int 15)) then (aFxLe (aFxAdd __xal_var_k __xal_var_r) __xal_var_se) else AVal.nil) else AVal.nil)) else AVal.nil) else AVal.nil) else AVal.nil))))

def media_geom_jpeg_ac_step_ok_typed (__xal_var_k : Int) (__xal_var_r : Int) (__xal_var_se : Int) (__xal_var_is_45_zrl : Bool) : Bool :=
  ((((decide ((aFxWrap __xal_var_k) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_k) <= (aFxWrap __xal_var_se)))) && (decide ((aFxWrap __xal_var_se) <= (aFxWrap 63)))) && (if _h : __xal_var_is_45_zrl then ((decide ((aFxWrap __xal_var_r) = (aFxWrap 16))) && (decide ((aFxWrap (aFxAddInt __xal_var_k 16)) <= (aFxWrap (aFxAddInt __xal_var_se 1))))) else (((decide ((aFxWrap __xal_var_r) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_r) <= (aFxWrap 15)))) && (decide ((aFxWrap (aFxAddInt __xal_var_k __xal_var_r)) <= (aFxWrap __xal_var_se))))))

/-- Alien type: (base : Int) -> (q : Int) -> Int -/
def jpeg_enc_geom_jpeg_enc_qscale (__xal_var_base : AVal) (__xal_var_q : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_base) (aGuard (aIn61 __xal_var_q) (aRet61 (let __xal_var_qc := (if aTruth (aFxLt __xal_var_q (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxGt __xal_var_q (AVal.int 100)) then (AVal.int 100) else __xal_var_q)); (let __xal_var_scale := (if aTruth (aFxLt __xal_var_qc (AVal.int 50)) then (aFxDiv (AVal.int 5000) __xal_var_qc) else (aFxSub (AVal.int 200) (aFxMul (AVal.int 2) __xal_var_qc))); (let __xal_var_v := (aFxDiv (aFxAdd (aFxMul __xal_var_base __xal_var_scale) (AVal.int 50)) (AVal.int 100)); (if aTruth (aFxLt __xal_var_v (AVal.int 1)) then (AVal.int 1) else (if aTruth (aFxGt __xal_var_v (AVal.int 255)) then (AVal.int 255) else __xal_var_v))))))))

/-- Alien type: (b1 : Int) -> (b2 : Int) -> (b3 : Int) -> (b4 : Int) -> (b5 : Int) -> (b6 : Int) -> (b7 : Int) -> (b8 : Int) -> (b9 : Int) -> (b10 : Int) -> (b11 : Int) -> (b12 : Int) -> (b13 : Int) -> (b14 : Int) -> (b15 : Int) -> (b16 : Int) -> Bool -/
def jpeg_enc_geom_counts_byte_ok (__xal_var_b1 : AVal) (__xal_var_b2 : AVal) (__xal_var_b3 : AVal) (__xal_var_b4 : AVal) (__xal_var_b5 : AVal) (__xal_var_b6 : AVal) (__xal_var_b7 : AVal) (__xal_var_b8 : AVal) (__xal_var_b9 : AVal) (__xal_var_b10 : AVal) (__xal_var_b11 : AVal) (__xal_var_b12 : AVal) (__xal_var_b13 : AVal) (__xal_var_b14 : AVal) (__xal_var_b15 : AVal) (__xal_var_b16 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b1) (aGuard (aIn61 __xal_var_b2) (aGuard (aIn61 __xal_var_b3) (aGuard (aIn61 __xal_var_b4) (aGuard (aIn61 __xal_var_b5) (aGuard (aIn61 __xal_var_b6) (aGuard (aIn61 __xal_var_b7) (aGuard (aIn61 __xal_var_b8) (aGuard (aIn61 __xal_var_b9) (aGuard (aIn61 __xal_var_b10) (aGuard (aIn61 __xal_var_b11) (aGuard (aIn61 __xal_var_b12) (aGuard (aIn61 __xal_var_b13) (aGuard (aIn61 __xal_var_b14) (aGuard (aIn61 __xal_var_b15) (aGuard (aIn61 __xal_var_b16) (if aTruth (aFxGe __xal_var_b1 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b1 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b2 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b2 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b3 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b3 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b4 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b4 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b5 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b5 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b6 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b6 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b7 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b7 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b8 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b8 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b9 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b9 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b10 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b10 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b11 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b11 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b12 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b12 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b13 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b13 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b14 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b14 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b15 (AVal.int 0)) then (if aTruth (aFxLe __xal_var_b15 (AVal.int 255)) then (if aTruth (aFxGe __xal_var_b16 (AVal.int 0)) then (aFxLe __xal_var_b16 (AVal.int 255)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))))))))))))

def jpeg_enc_geom_counts_byte_ok_typed (__xal_var_b1 : Int) (__xal_var_b2 : Int) (__xal_var_b3 : Int) (__xal_var_b4 : Int) (__xal_var_b5 : Int) (__xal_var_b6 : Int) (__xal_var_b7 : Int) (__xal_var_b8 : Int) (__xal_var_b9 : Int) (__xal_var_b10 : Int) (__xal_var_b11 : Int) (__xal_var_b12 : Int) (__xal_var_b13 : Int) (__xal_var_b14 : Int) (__xal_var_b15 : Int) (__xal_var_b16 : Int) : Bool :=
  ((((((((((((((((((((((((((((((((decide ((aFxWrap __xal_var_b1) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_b1) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b2) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b2) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b3) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b3) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b4) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b4) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b5) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b5) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b6) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b6) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b7) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b7) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b8) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b8) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b9) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b9) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b10) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b10) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b11) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b11) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b12) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b12) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b13) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b13) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b14) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b14) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b15) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b15) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_b16) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_b16) <= (aFxWrap 255))))

/-- Alien type: (b1 : Int) -> (b2 : Int) -> (b3 : Int) -> (b4 : Int) -> (b5 : Int) -> (b6 : Int) -> (b7 : Int) -> (b8 : Int) -> (b9 : Int) -> (b10 : Int) -> (b11 : Int) -> (b12 : Int) -> (b13 : Int) -> (b14 : Int) -> (b15 : Int) -> (b16 : Int) -> Int -/
def jpeg_enc_geom_counts_sum (__xal_var_b1 : AVal) (__xal_var_b2 : AVal) (__xal_var_b3 : AVal) (__xal_var_b4 : AVal) (__xal_var_b5 : AVal) (__xal_var_b6 : AVal) (__xal_var_b7 : AVal) (__xal_var_b8 : AVal) (__xal_var_b9 : AVal) (__xal_var_b10 : AVal) (__xal_var_b11 : AVal) (__xal_var_b12 : AVal) (__xal_var_b13 : AVal) (__xal_var_b14 : AVal) (__xal_var_b15 : AVal) (__xal_var_b16 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b1) (aGuard (aIn61 __xal_var_b2) (aGuard (aIn61 __xal_var_b3) (aGuard (aIn61 __xal_var_b4) (aGuard (aIn61 __xal_var_b5) (aGuard (aIn61 __xal_var_b6) (aGuard (aIn61 __xal_var_b7) (aGuard (aIn61 __xal_var_b8) (aGuard (aIn61 __xal_var_b9) (aGuard (aIn61 __xal_var_b10) (aGuard (aIn61 __xal_var_b11) (aGuard (aIn61 __xal_var_b12) (aGuard (aIn61 __xal_var_b13) (aGuard (aIn61 __xal_var_b14) (aGuard (aIn61 __xal_var_b15) (aGuard (aIn61 __xal_var_b16) (aRet61 (aFxAdd (aFxAdd (aFxAdd (aFxAdd __xal_var_b1 __xal_var_b2) (aFxAdd __xal_var_b3 __xal_var_b4)) (aFxAdd (aFxAdd __xal_var_b5 __xal_var_b6) (aFxAdd __xal_var_b7 __xal_var_b8))) (aFxAdd (aFxAdd (aFxAdd __xal_var_b9 __xal_var_b10) (aFxAdd __xal_var_b11 __xal_var_b12)) (aFxAdd (aFxAdd __xal_var_b13 __xal_var_b14) (aFxAdd __xal_var_b15 __xal_var_b16)))))))))))))))))))))

def jpeg_enc_geom_counts_sum_int (__xal_var_b1 : Int) (__xal_var_b2 : Int) (__xal_var_b3 : Int) (__xal_var_b4 : Int) (__xal_var_b5 : Int) (__xal_var_b6 : Int) (__xal_var_b7 : Int) (__xal_var_b8 : Int) (__xal_var_b9 : Int) (__xal_var_b10 : Int) (__xal_var_b11 : Int) (__xal_var_b12 : Int) (__xal_var_b13 : Int) (__xal_var_b14 : Int) (__xal_var_b15 : Int) (__xal_var_b16 : Int) : Int :=
  (aFxAddInt (aFxAddInt (aFxAddInt (aFxAddInt __xal_var_b1 __xal_var_b2) (aFxAddInt __xal_var_b3 __xal_var_b4)) (aFxAddInt (aFxAddInt __xal_var_b5 __xal_var_b6) (aFxAddInt __xal_var_b7 __xal_var_b8))) (aFxAddInt (aFxAddInt (aFxAddInt __xal_var_b9 __xal_var_b10) (aFxAddInt __xal_var_b11 __xal_var_b12)) (aFxAddInt (aFxAddInt __xal_var_b13 __xal_var_b14) (aFxAddInt __xal_var_b15 __xal_var_b16))))

@[simp] def jpeg_enc_geom_counts_sum_typed (__xal_var_b1 : Int) (__xal_var_b2 : Int) (__xal_var_b3 : Int) (__xal_var_b4 : Int) (__xal_var_b5 : Int) (__xal_var_b6 : Int) (__xal_var_b7 : Int) (__xal_var_b8 : Int) (__xal_var_b9 : Int) (__xal_var_b10 : Int) (__xal_var_b11 : Int) (__xal_var_b12 : Int) (__xal_var_b13 : Int) (__xal_var_b14 : Int) (__xal_var_b15 : Int) (__xal_var_b16 : Int) : Int :=
  (aFxAddInt (aFxAddInt (aFxAddInt (aFxAddInt __xal_var_b1 __xal_var_b2) (aFxAddInt __xal_var_b3 __xal_var_b4)) (aFxAddInt (aFxAddInt __xal_var_b5 __xal_var_b6) (aFxAddInt __xal_var_b7 __xal_var_b8))) (aFxAddInt (aFxAddInt (aFxAddInt __xal_var_b9 __xal_var_b10) (aFxAddInt __xal_var_b11 __xal_var_b12)) (aFxAddInt (aFxAddInt __xal_var_b13 __xal_var_b14) (aFxAddInt __xal_var_b15 __xal_var_b16))))

/-- Alien type: (b1 : Int) -> (b2 : Int) -> (b3 : Int) -> (b4 : Int) -> (b5 : Int) -> (b6 : Int) -> (b7 : Int) -> (b8 : Int) -> (b9 : Int) -> (b10 : Int) -> (b11 : Int) -> (b12 : Int) -> (b13 : Int) -> (b14 : Int) -> (b15 : Int) -> (b16 : Int) -> Int -/
def jpeg_enc_geom_counts_kraft (__xal_var_b1 : AVal) (__xal_var_b2 : AVal) (__xal_var_b3 : AVal) (__xal_var_b4 : AVal) (__xal_var_b5 : AVal) (__xal_var_b6 : AVal) (__xal_var_b7 : AVal) (__xal_var_b8 : AVal) (__xal_var_b9 : AVal) (__xal_var_b10 : AVal) (__xal_var_b11 : AVal) (__xal_var_b12 : AVal) (__xal_var_b13 : AVal) (__xal_var_b14 : AVal) (__xal_var_b15 : AVal) (__xal_var_b16 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b1) (aGuard (aIn61 __xal_var_b2) (aGuard (aIn61 __xal_var_b3) (aGuard (aIn61 __xal_var_b4) (aGuard (aIn61 __xal_var_b5) (aGuard (aIn61 __xal_var_b6) (aGuard (aIn61 __xal_var_b7) (aGuard (aIn61 __xal_var_b8) (aGuard (aIn61 __xal_var_b9) (aGuard (aIn61 __xal_var_b10) (aGuard (aIn61 __xal_var_b11) (aGuard (aIn61 __xal_var_b12) (aGuard (aIn61 __xal_var_b13) (aGuard (aIn61 __xal_var_b14) (aGuard (aIn61 __xal_var_b15) (aGuard (aIn61 __xal_var_b16) (aRet61 ((fun __xal_var_hi __xal_var_lo => (aFxAdd __xal_var_hi __xal_var_lo)) (aFxAdd (aFxAdd (aFxAdd (aFxMul __xal_var_b1 (AVal.int 32768)) (aFxMul __xal_var_b2 (AVal.int 16384))) (aFxAdd (aFxMul __xal_var_b3 (AVal.int 8192)) (aFxMul __xal_var_b4 (AVal.int 4096)))) (aFxAdd (aFxAdd (aFxMul __xal_var_b5 (AVal.int 2048)) (aFxMul __xal_var_b6 (AVal.int 1024))) (aFxAdd (aFxMul __xal_var_b7 (AVal.int 512)) (aFxMul __xal_var_b8 (AVal.int 256))))) (aFxAdd (aFxAdd (aFxAdd (aFxMul __xal_var_b9 (AVal.int 128)) (aFxMul __xal_var_b10 (AVal.int 64))) (aFxAdd (aFxMul __xal_var_b11 (AVal.int 32)) (aFxMul __xal_var_b12 (AVal.int 16)))) (aFxAdd (aFxAdd (aFxMul __xal_var_b13 (AVal.int 8)) (aFxMul __xal_var_b14 (AVal.int 4))) (aFxAdd (aFxMul __xal_var_b15 (AVal.int 2)) __xal_var_b16)))))))))))))))))))))

def jpeg_enc_geom_counts_kraft_int (__xal_var_b1 : Int) (__xal_var_b2 : Int) (__xal_var_b3 : Int) (__xal_var_b4 : Int) (__xal_var_b5 : Int) (__xal_var_b6 : Int) (__xal_var_b7 : Int) (__xal_var_b8 : Int) (__xal_var_b9 : Int) (__xal_var_b10 : Int) (__xal_var_b11 : Int) (__xal_var_b12 : Int) (__xal_var_b13 : Int) (__xal_var_b14 : Int) (__xal_var_b15 : Int) (__xal_var_b16 : Int) : Int :=
  ((fun __xal_var_hi __xal_var_lo => (aFxAddInt __xal_var_hi __xal_var_lo)) (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_b1 32768) (aFxMulInt __xal_var_b2 16384)) (aFxAddInt (aFxMulInt __xal_var_b3 8192) (aFxMulInt __xal_var_b4 4096))) (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_b5 2048) (aFxMulInt __xal_var_b6 1024)) (aFxAddInt (aFxMulInt __xal_var_b7 512) (aFxMulInt __xal_var_b8 256)))) (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_b9 128) (aFxMulInt __xal_var_b10 64)) (aFxAddInt (aFxMulInt __xal_var_b11 32) (aFxMulInt __xal_var_b12 16))) (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_b13 8) (aFxMulInt __xal_var_b14 4)) (aFxAddInt (aFxMulInt __xal_var_b15 2) __xal_var_b16))))

def jpeg_enc_geom_counts_kraft_typed (__xal_var_b1 : Int) (__xal_var_b2 : Int) (__xal_var_b3 : Int) (__xal_var_b4 : Int) (__xal_var_b5 : Int) (__xal_var_b6 : Int) (__xal_var_b7 : Int) (__xal_var_b8 : Int) (__xal_var_b9 : Int) (__xal_var_b10 : Int) (__xal_var_b11 : Int) (__xal_var_b12 : Int) (__xal_var_b13 : Int) (__xal_var_b14 : Int) (__xal_var_b15 : Int) (__xal_var_b16 : Int) : Int :=
  (let __xal_pb_0 := (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_b1 32768) (aFxMulInt __xal_var_b2 16384)) (aFxAddInt (aFxMulInt __xal_var_b3 8192) (aFxMulInt __xal_var_b4 4096))) (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_b5 2048) (aFxMulInt __xal_var_b6 1024)) (aFxAddInt (aFxMulInt __xal_var_b7 512) (aFxMulInt __xal_var_b8 256)))); (let __xal_pb_1 := (aFxAddInt (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_b9 128) (aFxMulInt __xal_var_b10 64)) (aFxAddInt (aFxMulInt __xal_var_b11 32) (aFxMulInt __xal_var_b12 16))) (aFxAddInt (aFxAddInt (aFxMulInt __xal_var_b13 8) (aFxMulInt __xal_var_b14 4)) (aFxAddInt (aFxMulInt __xal_var_b15 2) __xal_var_b16))); (let __xal_var_hi := __xal_pb_0; (let __xal_var_lo := __xal_pb_1; (aFxAddInt __xal_var_hi __xal_var_lo)))))

/-- Alien type: (b1 : Int) -> (b2 : Int) -> (b3 : Int) -> (b4 : Int) -> (b5 : Int) -> (b6 : Int) -> (b7 : Int) -> (b8 : Int) -> (b9 : Int) -> (b10 : Int) -> (b11 : Int) -> (b12 : Int) -> (b13 : Int) -> (b14 : Int) -> (b15 : Int) -> (b16 : Int) -> Bool -/
def jpeg_enc_geom_jpeg_enc_huff_kraft_ok (__xal_var_b1 : AVal) (__xal_var_b2 : AVal) (__xal_var_b3 : AVal) (__xal_var_b4 : AVal) (__xal_var_b5 : AVal) (__xal_var_b6 : AVal) (__xal_var_b7 : AVal) (__xal_var_b8 : AVal) (__xal_var_b9 : AVal) (__xal_var_b10 : AVal) (__xal_var_b11 : AVal) (__xal_var_b12 : AVal) (__xal_var_b13 : AVal) (__xal_var_b14 : AVal) (__xal_var_b15 : AVal) (__xal_var_b16 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_b1) (aGuard (aIn61 __xal_var_b2) (aGuard (aIn61 __xal_var_b3) (aGuard (aIn61 __xal_var_b4) (aGuard (aIn61 __xal_var_b5) (aGuard (aIn61 __xal_var_b6) (aGuard (aIn61 __xal_var_b7) (aGuard (aIn61 __xal_var_b8) (aGuard (aIn61 __xal_var_b9) (aGuard (aIn61 __xal_var_b10) (aGuard (aIn61 __xal_var_b11) (aGuard (aIn61 __xal_var_b12) (aGuard (aIn61 __xal_var_b13) (aGuard (aIn61 __xal_var_b14) (aGuard (aIn61 __xal_var_b15) (aGuard (aIn61 __xal_var_b16) (if aTruth (aNot (jpeg_enc_geom_counts_byte_ok __xal_var_b1 __xal_var_b2 __xal_var_b3 __xal_var_b4 __xal_var_b5 __xal_var_b6 __xal_var_b7 __xal_var_b8 __xal_var_b9 __xal_var_b10 __xal_var_b11 __xal_var_b12 __xal_var_b13 __xal_var_b14 __xal_var_b15 __xal_var_b16)) then AVal.nil else ((fun __xal_var_s __xal_var_k => (if aTruth (aFxGe __xal_var_s (AVal.int 1)) then (if aTruth (aFxLe __xal_var_s (AVal.int 256)) then (aFxLt __xal_var_k (AVal.int 65536)) else AVal.nil) else AVal.nil)) (jpeg_enc_geom_counts_sum __xal_var_b1 __xal_var_b2 __xal_var_b3 __xal_var_b4 __xal_var_b5 __xal_var_b6 __xal_var_b7 __xal_var_b8 __xal_var_b9 __xal_var_b10 __xal_var_b11 __xal_var_b12 __xal_var_b13 __xal_var_b14 __xal_var_b15 __xal_var_b16) (jpeg_enc_geom_counts_kraft __xal_var_b1 __xal_var_b2 __xal_var_b3 __xal_var_b4 __xal_var_b5 __xal_var_b6 __xal_var_b7 __xal_var_b8 __xal_var_b9 __xal_var_b10 __xal_var_b11 __xal_var_b12 __xal_var_b13 __xal_var_b14 __xal_var_b15 __xal_var_b16)))))))))))))))))))

def jpeg_enc_geom_jpeg_enc_huff_kraft_ok_typed (__xal_var_b1 : Int) (__xal_var_b2 : Int) (__xal_var_b3 : Int) (__xal_var_b4 : Int) (__xal_var_b5 : Int) (__xal_var_b6 : Int) (__xal_var_b7 : Int) (__xal_var_b8 : Int) (__xal_var_b9 : Int) (__xal_var_b10 : Int) (__xal_var_b11 : Int) (__xal_var_b12 : Int) (__xal_var_b13 : Int) (__xal_var_b14 : Int) (__xal_var_b15 : Int) (__xal_var_b16 : Int) : Bool :=
  (if _h : (!(jpeg_enc_geom_counts_byte_ok_typed __xal_var_b1 __xal_var_b2 __xal_var_b3 __xal_var_b4 __xal_var_b5 __xal_var_b6 __xal_var_b7 __xal_var_b8 __xal_var_b9 __xal_var_b10 __xal_var_b11 __xal_var_b12 __xal_var_b13 __xal_var_b14 __xal_var_b15 __xal_var_b16)) then false else (let __xal_pb_0 := (jpeg_enc_geom_counts_sum_typed __xal_var_b1 __xal_var_b2 __xal_var_b3 __xal_var_b4 __xal_var_b5 __xal_var_b6 __xal_var_b7 __xal_var_b8 __xal_var_b9 __xal_var_b10 __xal_var_b11 __xal_var_b12 __xal_var_b13 __xal_var_b14 __xal_var_b15 __xal_var_b16); (let __xal_pb_1 := (jpeg_enc_geom_counts_kraft_typed __xal_var_b1 __xal_var_b2 __xal_var_b3 __xal_var_b4 __xal_var_b5 __xal_var_b6 __xal_var_b7 __xal_var_b8 __xal_var_b9 __xal_var_b10 __xal_var_b11 __xal_var_b12 __xal_var_b13 __xal_var_b14 __xal_var_b15 __xal_var_b16); (let __xal_var_s := __xal_pb_0; (let __xal_var_k := __xal_pb_1; (((decide ((aFxWrap __xal_var_s) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_s) <= (aFxWrap 256)))) && (decide ((aFxWrap __xal_var_k) < (aFxWrap 65536)))))))))

/-- Alien type: (buf_len : Int) -> (off : Int) -> (len : Int) -> Bool -/
def media_exif_geom_exif_tiff_slice_ok (__xal_var_buf_45_len : AVal) (__xal_var_off : AVal) (__xal_var_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_buf_45_len) (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_len) (if aTruth (aFxGe __xal_var_buf_45_len (AVal.int 0)) then (if aTruth (aFxGe __xal_var_off (AVal.int 0)) then (if aTruth (aFxLe __xal_var_off __xal_var_buf_45_len) then (if aTruth (aFxGe __xal_var_len (AVal.int 8)) then (aFxLe __xal_var_len (aFxSub __xal_var_buf_45_len __xal_var_off)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def media_exif_geom_exif_tiff_slice_ok_typed (__xal_var_buf_45_len : Int) (__xal_var_off : Int) (__xal_var_len : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_buf_45_len) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_off) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_off) <= (aFxWrap __xal_var_buf_45_len)))) && (decide ((aFxWrap __xal_var_len) >= (aFxWrap 8)))) && (decide ((aFxWrap __xal_var_len) <= (aFxWrap (aFxSubInt __xal_var_buf_45_len __xal_var_off)))))

/-- Alien type: (buf_len : Int) -> (off : Int) -> (eff_len : Int) -> (ifd0_off : Int) -> Bool -/
def media_exif_geom_exif_ifd_hdr_ok (__xal_var_buf_45_len : AVal) (__xal_var_off : AVal) (__xal_var_eff_45_len : AVal) (__xal_var_ifd0_45_off : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_buf_45_len) (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_eff_45_len) (aGuard (aIn61 __xal_var_ifd0_45_off) (if aTruth (aFxGe __xal_var_buf_45_len (AVal.int 0)) then (if aTruth (aFxGe __xal_var_off (AVal.int 0)) then (if aTruth (aFxLe __xal_var_off __xal_var_buf_45_len) then (if aTruth (aFxGe __xal_var_eff_45_len (AVal.int 8)) then (if aTruth (aFxLe __xal_var_eff_45_len (AVal.int 65536)) then (if aTruth (aFxLe __xal_var_eff_45_len (aFxSub __xal_var_buf_45_len __xal_var_off)) then (if aTruth (aFxGe __xal_var_ifd0_45_off (AVal.int 8)) then (aFxLe __xal_var_ifd0_45_off (aFxSub __xal_var_eff_45_len (AVal.int 2))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

def media_exif_geom_exif_ifd_hdr_ok_typed (__xal_var_buf_45_len : Int) (__xal_var_off : Int) (__xal_var_eff_45_len : Int) (__xal_var_ifd0_45_off : Int) : Bool :=
  ((((((((decide ((aFxWrap __xal_var_buf_45_len) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_off) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_off) <= (aFxWrap __xal_var_buf_45_len)))) && (decide ((aFxWrap __xal_var_eff_45_len) >= (aFxWrap 8)))) && (decide ((aFxWrap __xal_var_eff_45_len) <= (aFxWrap 65536)))) && (decide ((aFxWrap __xal_var_eff_45_len) <= (aFxWrap (aFxSubInt __xal_var_buf_45_len __xal_var_off))))) && (decide ((aFxWrap __xal_var_ifd0_45_off) >= (aFxWrap 8)))) && (decide ((aFxWrap __xal_var_ifd0_45_off) <= (aFxWrap (aFxSubInt __xal_var_eff_45_len 2)))))

/-- Alien type: (buf_len : Int) -> (off : Int) -> (eff_len : Int) -> (ifd0_off : Int) -> (count : Int) -> Bool -/
def media_exif_geom_exif_ifd_entries_ok (__xal_var_buf_45_len : AVal) (__xal_var_off : AVal) (__xal_var_eff_45_len : AVal) (__xal_var_ifd0_45_off : AVal) (__xal_var_count : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_buf_45_len) (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_eff_45_len) (aGuard (aIn61 __xal_var_ifd0_45_off) (aGuard (aIn61 __xal_var_count) (if aTruth (media_exif_geom_exif_ifd_hdr_ok __xal_var_buf_45_len __xal_var_off __xal_var_eff_45_len __xal_var_ifd0_45_off) then (if aTruth (aFxGe __xal_var_count (AVal.int 0)) then (if aTruth (aFxLe __xal_var_count (AVal.int 256)) then (aFxLe (aFxAdd (aFxAdd __xal_var_ifd0_45_off (AVal.int 6)) (aFxMul (AVal.int 12) __xal_var_count)) __xal_var_eff_45_len) else AVal.nil) else AVal.nil) else AVal.nil))))))

@[simp] def media_exif_geom_exif_ifd_entries_ok_typed (__xal_var_buf_45_len : Int) (__xal_var_off : Int) (__xal_var_eff_45_len : Int) (__xal_var_ifd0_45_off : Int) (__xal_var_count : Int) : Bool :=
  ((((media_exif_geom_exif_ifd_hdr_ok_typed __xal_var_buf_45_len __xal_var_off __xal_var_eff_45_len __xal_var_ifd0_45_off) && (decide ((aFxWrap __xal_var_count) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_count) <= (aFxWrap 256)))) && (decide ((aFxWrap (aFxAddInt (aFxAddInt __xal_var_ifd0_45_off 6) (aFxMulInt 12 __xal_var_count))) <= (aFxWrap __xal_var_eff_45_len))))

/-- Alien type: (w : Int) -> (h : Int) -> (o : Int) -> Int -/
def media_exif_geom_d4_dst_w (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_o : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_o) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_o (AVal.int 5)) then (aFxLe __xal_var_o (AVal.int 8)) else AVal.nil) then __xal_var_h else __xal_var_w)))))

@[simp] def media_exif_geom_d4_dst_w_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_o : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_o) >= (aFxWrap 5))) && (decide ((aFxWrap __xal_var_o) <= (aFxWrap 8)))) then __xal_var_h else __xal_var_w)

/-- Alien type: (w : Int) -> (h : Int) -> (o : Int) -> Int -/
def media_exif_geom_d4_dst_h (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_o : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_o) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_o (AVal.int 5)) then (aFxLe __xal_var_o (AVal.int 8)) else AVal.nil) then __xal_var_w else __xal_var_h)))))

@[simp] def media_exif_geom_d4_dst_h_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_o : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_o) >= (aFxWrap 5))) && (decide ((aFxWrap __xal_var_o) <= (aFxWrap 8)))) then __xal_var_w else __xal_var_h)

/-- Alien type: (w : Int) -> (h : Int) -> (o : Int) -> (dx : Int) -> (dy : Int) -> Int -/
def media_exif_geom_d4_map_x (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_o : AVal) (__xal_var_dx : AVal) (__xal_var_dy : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_o) (aGuard (aIn61 __xal_var_dx) (aGuard (aIn61 __xal_var_dy) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_o (AVal.int 2)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_o (AVal.int 3))) then (aFxSub (aFxSub __xal_var_w (AVal.int 1)) __xal_var_dx) else (if aTruth (let __xal_or := (aFxEq __xal_var_o (AVal.int 5)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_o (AVal.int 6))) then __xal_var_dy else (if aTruth (let __xal_or := (aFxEq __xal_var_o (AVal.int 7)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_o (AVal.int 8))) then (aFxSub (aFxSub __xal_var_w (AVal.int 1)) __xal_var_dy) else __xal_var_dx)))))))))

@[simp] def media_exif_geom_d4_map_x_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_o : Int) (__xal_var_dx : Int) (__xal_var_dy : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_o) = (aFxWrap 2))) || (decide ((aFxWrap __xal_var_o) = (aFxWrap 3)))) then (aFxSubInt (aFxSubInt __xal_var_w 1) __xal_var_dx) else (if _h : ((decide ((aFxWrap __xal_var_o) = (aFxWrap 5))) || (decide ((aFxWrap __xal_var_o) = (aFxWrap 6)))) then __xal_var_dy else (if _h : ((decide ((aFxWrap __xal_var_o) = (aFxWrap 7))) || (decide ((aFxWrap __xal_var_o) = (aFxWrap 8)))) then (aFxSubInt (aFxSubInt __xal_var_w 1) __xal_var_dy) else __xal_var_dx)))

/-- Alien type: (w : Int) -> (h : Int) -> (o : Int) -> (dx : Int) -> (dy : Int) -> Int -/
def media_exif_geom_d4_map_y (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_o : AVal) (__xal_var_dx : AVal) (__xal_var_dy : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_o) (aGuard (aIn61 __xal_var_dx) (aGuard (aIn61 __xal_var_dy) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_o (AVal.int 3)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_o (AVal.int 4))) then (aFxSub (aFxSub __xal_var_h (AVal.int 1)) __xal_var_dy) else (if aTruth (let __xal_or := (aFxEq __xal_var_o (AVal.int 5)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_o (AVal.int 8))) then __xal_var_dx else (if aTruth (let __xal_or := (aFxEq __xal_var_o (AVal.int 6)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_o (AVal.int 7))) then (aFxSub (aFxSub __xal_var_h (AVal.int 1)) __xal_var_dx) else __xal_var_dy)))))))))

@[simp] def media_exif_geom_d4_map_y_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_o : Int) (__xal_var_dx : Int) (__xal_var_dy : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_o) = (aFxWrap 3))) || (decide ((aFxWrap __xal_var_o) = (aFxWrap 4)))) then (aFxSubInt (aFxSubInt __xal_var_h 1) __xal_var_dy) else (if _h : ((decide ((aFxWrap __xal_var_o) = (aFxWrap 5))) || (decide ((aFxWrap __xal_var_o) = (aFxWrap 8)))) then __xal_var_dx else (if _h : ((decide ((aFxWrap __xal_var_o) = (aFxWrap 6))) || (decide ((aFxWrap __xal_var_o) = (aFxWrap 7)))) then (aFxSubInt (aFxSubInt __xal_var_h 1) __xal_var_dx) else __xal_var_dy)))

/-- Alien type: (o : Int) -> Int -/
def media_exif_geom_d4_inv (__xal_var_o : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_o) (aRet61 (if aTruth (aFxEq __xal_var_o (AVal.int 6)) then (AVal.int 8) else (if aTruth (aFxEq __xal_var_o (AVal.int 8)) then (AVal.int 6) else __xal_var_o))))

@[simp] def media_exif_geom_d4_inv_typed (__xal_var_o : Int) : Int :=
  (if _h : (aFxWrap __xal_var_o) = (aFxWrap 6) then 8 else (if _h : (aFxWrap __xal_var_o) = (aFxWrap 8) then 6 else __xal_var_o))

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def webp_vp8_enc_geom_min2 (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def webp_vp8_enc_geom_min2_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def webp_vp8_enc_geom_min2_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def webp_vp8_enc_geom_max2 (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxGt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def webp_vp8_enc_geom_max2_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) > (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def webp_vp8_enc_geom_max2_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) > (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (w : Int) -> (h : Int) -> Bool -/
def webp_vp8_enc_geom_vp8_enc_dims_ok (__xal_var_w : AVal) (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (if aTruth (aFxGe __xal_var_w (AVal.int 1)) then (if aTruth (aFxLe __xal_var_w (AVal.int 16383)) then (if aTruth (aFxGe __xal_var_h (AVal.int 1)) then (aFxLe __xal_var_h (AVal.int 16383)) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def webp_vp8_enc_geom_vp8_enc_dims_ok_typed (__xal_var_w : Int) (__xal_var_h : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_w) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_w) <= (aFxWrap 16383)))) && (decide ((aFxWrap __xal_var_h) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_h) <= (aFxWrap 16383))))

/-- Alien type: (q : Int) -> Int -/
def webp_vp8_enc_geom_vp8_enc_quality_to_qindex (__xal_var_q : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_q) (aRet61 (let __xal_var_cq := (if aTruth (aFxLt __xal_var_q (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxGt __xal_var_q (AVal.int 100)) then (AVal.int 100) else __xal_var_q)); (if aTruth (aFxGe __xal_var_cq (AVal.int 50)) then (aFxDiv (aFxMul (aFxSub (AVal.int 100) __xal_var_cq) (AVal.int 64)) (AVal.int 50)) else (aFxSub (AVal.int 127) (aFxDiv (aFxMul __xal_var_cq (AVal.int 63)) (AVal.int 50)))))))

/-- Alien type: (rng : Int) -> (prob : Int) -> Int -/
def webp_vp8_enc_geom_vp8_enc_bool_split (__xal_var_rng : AVal) (__xal_var_prob : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rng) (aGuard (aIn61 __xal_var_prob) (aRet61 (aFxAdd (AVal.int 1) (aFxShr (aFxMul (aFxSub __xal_var_rng (AVal.int 1)) __xal_var_prob) (AVal.int 8))))))

def webp_vp8_enc_geom_vp8_enc_bool_split_int (__xal_var_rng : Int) (__xal_var_prob : Int) : Int :=
  (aFxAddInt 1 (aFxShrInt (aFxMulInt (aFxSubInt __xal_var_rng 1) __xal_var_prob) 8))

@[simp] def webp_vp8_enc_geom_vp8_enc_bool_split_typed (__xal_var_rng : Int) (__xal_var_prob : Int) : Int :=
  (aFxAddInt 1 (aFxShrInt (aFxMulInt (aFxSubInt __xal_var_rng 1) __xal_var_prob) 8))

/-- Alien type: (rng : Int) -> (prob : Int) -> (bit : Int) -> Int -/
def webp_vp8_enc_geom_vp8_enc_bool_step_range (__xal_var_rng : AVal) (__xal_var_prob : AVal) (__xal_var_bit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rng) (aGuard (aIn61 __xal_var_prob) (aGuard (aIn61 __xal_var_bit) (aRet61 (let __xal_var_sp := (webp_vp8_enc_geom_vp8_enc_bool_split __xal_var_rng __xal_var_prob); (if aTruth (aFxEq __xal_var_bit (AVal.int 0)) then __xal_var_sp else (aFxSub __xal_var_rng __xal_var_sp)))))))

@[simp] def webp_vp8_enc_geom_vp8_enc_bool_step_range_typed (__xal_var_rng : Int) (__xal_var_prob : Int) (__xal_var_bit : Int) : Int :=
  (let __xal_var_sp := (webp_vp8_enc_geom_vp8_enc_bool_split_typed __xal_var_rng __xal_var_prob); (if _h : (aFxWrap __xal_var_bit) = (aFxWrap 0) then __xal_var_sp else (aFxSubInt __xal_var_rng __xal_var_sp)))

/-- Alien type: (vp8_payload_len : Int) -> Int -/
def webp_vp8_enc_geom_vp8_enc_riff_padded_len (__xal_var_vp8_45_payload_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_vp8_45_payload_45_len) (aRet61 (if aTruth (aFxLt __xal_var_vp8_45_payload_45_len (AVal.int 0)) then (AVal.int (-1)) else (aFxAdd __xal_var_vp8_45_payload_45_len (aFxAnd __xal_var_vp8_45_payload_45_len (AVal.int 1))))))

def webp_vp8_enc_geom_vp8_enc_riff_padded_len_int (__xal_var_vp8_45_payload_45_len : Int) : Int :=
  (if (aFxWrap __xal_var_vp8_45_payload_45_len) < (aFxWrap 0) then (-1) else (aFxAddInt __xal_var_vp8_45_payload_45_len (aFxAndInt __xal_var_vp8_45_payload_45_len 1)))

@[simp] def webp_vp8_enc_geom_vp8_enc_riff_padded_len_typed (__xal_var_vp8_45_payload_45_len : Int) : Int :=
  (if _h : (aFxWrap __xal_var_vp8_45_payload_45_len) < (aFxWrap 0) then (-1) else (aFxAddInt __xal_var_vp8_45_payload_45_len (aFxAndInt __xal_var_vp8_45_payload_45_len 1)))

/-- Alien type: (w : Int) -> (h : Int) -> (part0_len : Int) -> (part1_len : Int) -> (max_out : Int) -> Bool -/
def webp_vp8_enc_geom_vp8_enc_final_caps_ok (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_part0_45_len : AVal) (__xal_var_part1_45_len : AVal) (__xal_var_max_45_out : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_part0_45_len) (aGuard (aIn61 __xal_var_part1_45_len) (aGuard (aIn61 __xal_var_max_45_out) (if aTruth (if aTruth (webp_vp8_enc_geom_vp8_enc_dims_ok __xal_var_w __xal_var_h) then (if aTruth (aFxGe __xal_var_part0_45_len (AVal.int 0)) then (if aTruth (aFxLe __xal_var_part0_45_len (AVal.int 524287)) then (if aTruth (aFxGe __xal_var_part1_45_len (AVal.int 0)) then (if aTruth (aFxGe __xal_var_max_45_out (AVal.int 1024)) then (if aTruth (aFxLe __xal_var_max_45_out (AVal.int 67108864)) then (aFxLe __xal_var_part1_45_len __xal_var_max_45_out) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) then (let __xal_var_payload := (aFxAdd (AVal.int 10) (aFxAdd __xal_var_part0_45_len __xal_var_part1_45_len)); (let __xal_var_padded := (webp_vp8_enc_geom_vp8_enc_riff_padded_len __xal_var_payload); (if aTruth (aFxGe __xal_var_padded (AVal.int 10)) then (aFxLe (aFxAdd (AVal.int 20) __xal_var_padded) __xal_var_max_45_out) else AVal.nil))) else AVal.nil))))))

def webp_vp8_enc_geom_vp8_enc_final_caps_ok_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_part0_45_len : Int) (__xal_var_part1_45_len : Int) (__xal_var_max_45_out : Int) : Bool :=
  (if _h : (((((((webp_vp8_enc_geom_vp8_enc_dims_ok_typed __xal_var_w __xal_var_h) && (decide ((aFxWrap __xal_var_part0_45_len) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_part0_45_len) <= (aFxWrap 524287)))) && (decide ((aFxWrap __xal_var_part1_45_len) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_max_45_out) >= (aFxWrap 1024)))) && (decide ((aFxWrap __xal_var_max_45_out) <= (aFxWrap 67108864)))) && (decide ((aFxWrap __xal_var_part1_45_len) <= (aFxWrap __xal_var_max_45_out)))) then (let __xal_var_payload := (aFxAddInt 10 (aFxAddInt __xal_var_part0_45_len __xal_var_part1_45_len)); (let __xal_var_padded := (webp_vp8_enc_geom_vp8_enc_riff_padded_len_typed __xal_var_payload); ((decide ((aFxWrap __xal_var_padded) >= (aFxWrap 10))) && (decide ((aFxWrap (aFxAddInt 20 __xal_var_padded)) <= (aFxWrap __xal_var_max_45_out)))))) else false)

/-- Alien type: (n : Int) -> Int -/
def webp_vp8_enc_geom_vp8_enc_cap_align (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (aFxLe __xal_var_n (AVal.int 0)) then (AVal.int 0) else (aFxAdd (aFxMul (aFxDiv (aFxAdd __xal_var_n (AVal.int 63)) (AVal.int 64)) (AVal.int 64)) (AVal.int 64)))))

def webp_vp8_enc_geom_vp8_enc_cap_align_int (__xal_var_n : Int) : Int :=
  (if (aFxWrap __xal_var_n) <= (aFxWrap 0) then 0 else (aFxAddInt (aFxMulInt (aFxDivInt (aFxAddInt __xal_var_n 63) 64) 64) 64))

@[simp] def webp_vp8_enc_geom_vp8_enc_cap_align_typed (__xal_var_n : Int) : Int :=
  (if _h : (aFxWrap __xal_var_n) <= (aFxWrap 0) then 0 else (aFxAddInt (aFxMulInt (aFxDivInt (aFxAddInt __xal_var_n 63) 64) 64) 64))

/-- Alien type: (w : Int) -> (max_out : Int) -> Int -/
def webp_vp8_enc_geom_vp8_enc_working_peak (__xal_var_w : AVal) (__xal_var_max_45_out : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_max_45_out) (aRet61 (let __xal_var_mb_45_w := (aFxShr (aFxAdd __xal_var_w (AVal.int 15)) (AVal.int 4)); (let __xal_var_strip_45_bytes := (aFxAdd (aFxMul (AVal.int 512) __xal_var_mb_45_w) (AVal.int 16384)); (let __xal_var_p0_45_cap := (webp_vp8_enc_geom_min2 (AVal.int 524287) __xal_var_max_45_out); (let __xal_var_ca_45_p0 := (webp_vp8_enc_geom_vp8_enc_cap_align __xal_var_p0_45_cap); (let __xal_var_ca_45_p1 := (webp_vp8_enc_geom_vp8_enc_cap_align __xal_var_max_45_out); (let __xal_var_growth_45_peak := (aFxAdd __xal_var_strip_45_bytes (aFxAdd (aFxMul (AVal.int 2) __xal_var_ca_45_p0) (aFxMul (AVal.int 2) __xal_var_ca_45_p1))); (let __xal_var_final_45_peak := (aFxAdd __xal_var_strip_45_bytes (aFxAdd __xal_var_ca_45_p0 (aFxMul (AVal.int 3) __xal_var_ca_45_p1))); (webp_vp8_enc_geom_max2 __xal_var_growth_45_peak __xal_var_final_45_peak)))))))))))

def webp_vp8_enc_geom_vp8_enc_working_peak_typed (__xal_var_w : Int) (__xal_var_max_45_out : Int) : Int :=
  (let __xal_var_mb_45_w := (aFxShrInt (aFxAddInt __xal_var_w 15) 4); (let __xal_var_strip_45_bytes := (aFxAddInt (aFxMulInt 512 __xal_var_mb_45_w) 16384); (let __xal_var_p0_45_cap := (webp_vp8_enc_geom_min2_typed 524287 __xal_var_max_45_out); (let __xal_var_ca_45_p0 := (webp_vp8_enc_geom_vp8_enc_cap_align_typed __xal_var_p0_45_cap); (let __xal_var_ca_45_p1 := (webp_vp8_enc_geom_vp8_enc_cap_align_typed __xal_var_max_45_out); (let __xal_var_growth_45_peak := (aFxAddInt __xal_var_strip_45_bytes (aFxAddInt (aFxMulInt 2 __xal_var_ca_45_p0) (aFxMulInt 2 __xal_var_ca_45_p1))); (let __xal_var_final_45_peak := (aFxAddInt __xal_var_strip_45_bytes (aFxAddInt __xal_var_ca_45_p0 (aFxMulInt 3 __xal_var_ca_45_p1))); (webp_vp8_enc_geom_max2_typed __xal_var_growth_45_peak __xal_var_final_45_peak))))))))

/-- Alien type: (w : Int) -> (h : Int) -> (max_out : Int) -> (max_work : Int) -> Bool -/
def webp_vp8_enc_geom_vp8_enc_working_bytes_ok (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_max_45_out : AVal) (__xal_var_max_45_work : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_max_45_out) (aGuard (aIn61 __xal_var_max_45_work) (if aTruth (webp_vp8_enc_geom_vp8_enc_dims_ok __xal_var_w __xal_var_h) then (if aTruth (aFxGe __xal_var_max_45_out (AVal.int 1024)) then (if aTruth (aFxLe __xal_var_max_45_out (AVal.int 67108864)) then (if aTruth (aFxGe __xal_var_max_45_work (AVal.int 65536)) then (if aTruth (aFxLe __xal_var_max_45_work (AVal.int 268435456)) then (aFxLe (webp_vp8_enc_geom_vp8_enc_working_peak __xal_var_w __xal_var_max_45_out) __xal_var_max_45_work) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

def webp_vp8_enc_geom_vp8_enc_working_bytes_ok_typed (__xal_var_w : Int) (__xal_var_h : Int) (__xal_var_max_45_out : Int) (__xal_var_max_45_work : Int) : Bool :=
  (if _h : (webp_vp8_enc_geom_vp8_enc_dims_ok_typed __xal_var_w __xal_var_h) then (if _h : (aFxWrap __xal_var_max_45_out) >= (aFxWrap 1024) then (if _h : (aFxWrap __xal_var_max_45_out) <= (aFxWrap 67108864) then (if _h : (aFxWrap __xal_var_max_45_work) >= (aFxWrap 65536) then (if _h : (aFxWrap __xal_var_max_45_work) <= (aFxWrap 268435456) then (decide ((aFxWrap (webp_vp8_enc_geom_vp8_enc_working_peak_typed __xal_var_w __xal_var_max_45_out)) <= (aFxWrap __xal_var_max_45_work))) else false) else false) else false) else false) else false)

/-- Alien type: (cw : Int) -> (ch : Int) -> (mw : Int) -> (mh : Int) -> (mpx : Int) -> Bool -/
def webp_anim_enc_geom_anim_dims_ok_p (__xal_var_cw : AVal) (__xal_var_ch : AVal) (__xal_var_mw : AVal) (__xal_var_mh : AVal) (__xal_var_mpx : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cw) (aGuard (aIn61 __xal_var_ch) (aGuard (aIn61 __xal_var_mw) (aGuard (aIn61 __xal_var_mh) (aGuard (aIn61 __xal_var_mpx) (if aTruth (aFxGe __xal_var_mw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mw (AVal.int 16383)) then (if aTruth (aFxGe __xal_var_mh (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mh (AVal.int 16383)) then (if aTruth (aFxGe __xal_var_mpx (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mpx (AVal.int 268435456)) then (if aTruth (aFxGe __xal_var_cw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_cw __xal_var_mw) then (if aTruth (aFxGe __xal_var_ch (AVal.int 1)) then (if aTruth (aFxLe __xal_var_ch __xal_var_mh) then (aFxLe __xal_var_cw (aFxDiv __xal_var_mpx __xal_var_ch)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

/-- Alien type: (cw : Int) -> (ch : Int) -> (x : Int) -> (y : Int) -> (w : Int) -> (h : Int) -> Bool -/
def webp_anim_enc_geom_anim_rect_ok_p (__xal_var_cw : AVal) (__xal_var_ch : AVal) (__xal_var_x : AVal) (__xal_var_y : AVal) (__xal_var_w : AVal) (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cw) (aGuard (aIn61 __xal_var_ch) (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (if aTruth (aFxGe __xal_var_cw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_cw (AVal.int 16383)) then (if aTruth (aFxGe __xal_var_ch (AVal.int 1)) then (if aTruth (aFxLe __xal_var_ch (AVal.int 16383)) then (if aTruth (aFxGe __xal_var_x (AVal.int 0)) then (if aTruth (aFxLe __xal_var_x (aFxSub __xal_var_cw (AVal.int 1))) then (if aTruth (aFxGe __xal_var_y (AVal.int 0)) then (if aTruth (aFxLe __xal_var_y (aFxSub __xal_var_ch (AVal.int 1))) then (if aTruth (aFxEq (aFxAnd __xal_var_x (AVal.int 1)) (AVal.int 0)) then (if aTruth (aFxEq (aFxAnd __xal_var_y (AVal.int 1)) (AVal.int 0)) then (if aTruth (aFxGe __xal_var_w (AVal.int 1)) then (if aTruth (aFxLe __xal_var_w (aFxSub __xal_var_cw __xal_var_x)) then (if aTruth (aFxGe __xal_var_h (AVal.int 1)) then (aFxLe __xal_var_h (aFxSub __xal_var_ch __xal_var_y)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

def webp_anim_enc_geom_anim_rect_ok_p_typed (__xal_var_cw : Int) (__xal_var_ch : Int) (__xal_var_x : Int) (__xal_var_y : Int) (__xal_var_w : Int) (__xal_var_h : Int) : Bool :=
  ((((((((((((((decide ((aFxWrap __xal_var_cw) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_cw) <= (aFxWrap 16383)))) && (decide ((aFxWrap __xal_var_ch) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ch) <= (aFxWrap 16383)))) && (decide ((aFxWrap __xal_var_x) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_x) <= (aFxWrap (aFxSubInt __xal_var_cw 1))))) && (decide ((aFxWrap __xal_var_y) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_y) <= (aFxWrap (aFxSubInt __xal_var_ch 1))))) && (decide ((aFxWrap (aFxAndInt __xal_var_x 1)) = (aFxWrap 0)))) && (decide ((aFxWrap (aFxAndInt __xal_var_y 1)) = (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_w) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_w) <= (aFxWrap (aFxSubInt __xal_var_cw __xal_var_x))))) && (decide ((aFxWrap __xal_var_h) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_h) <= (aFxWrap (aFxSubInt __xal_var_ch __xal_var_y)))))

/-- Alien type: (dur : Int) -> Bool -/
def webp_anim_enc_geom_anim_duration_ok_p (__xal_var_dur : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dur) (if aTruth (aFxGe __xal_var_dur (AVal.int 0)) then (aFxLe __xal_var_dur (AVal.int 16777215)) else AVal.nil))

@[simp] def webp_anim_enc_geom_anim_duration_ok_p_typed (__xal_var_dur : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_dur) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_dur) <= (aFxWrap 16777215))))

/-- Alien type: (cum_dur : Int) -> (dur : Int) -> Bool -/
def webp_anim_enc_geom_anim_cum_dur_ok_p (__xal_var_cum_45_dur : AVal) (__xal_var_dur : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cum_45_dur) (aGuard (aIn61 __xal_var_dur) (if aTruth (aFxGe __xal_var_cum_45_dur (AVal.int 0)) then (if aTruth (aFxLe __xal_var_cum_45_dur (AVal.int 2147483647)) then (if aTruth (aFxGe __xal_var_dur (AVal.int 0)) then (if aTruth (aFxLe __xal_var_dur (AVal.int 16777215)) then (aFxLe __xal_var_dur (aFxSub (AVal.int 2147483647) __xal_var_cum_45_dur)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def webp_anim_enc_geom_anim_cum_dur_ok_p_typed (__xal_var_cum_45_dur : Int) (__xal_var_dur : Int) : Bool :=
  (((((decide ((aFxWrap __xal_var_cum_45_dur) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_cum_45_dur) <= (aFxWrap 2147483647)))) && (decide ((aFxWrap __xal_var_dur) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_dur) <= (aFxWrap 16777215)))) && (decide ((aFxWrap __xal_var_dur) <= (aFxWrap (aFxSubInt 2147483647 __xal_var_cum_45_dur)))))

/-- Alien type: (idx : Int) -> (mf : Int) -> (cpx : Int) -> (fpx : Int) -> (mcpx : Int) -> (cbytes : Int) -> (fbytes : Int) -> (mob : Int) -> Bool -/
def webp_anim_enc_geom_anim_frame_budget_ok_p (__xal_var_idx : AVal) (__xal_var_mf : AVal) (__xal_var_cpx : AVal) (__xal_var_fpx : AVal) (__xal_var_mcpx : AVal) (__xal_var_cbytes : AVal) (__xal_var_fbytes : AVal) (__xal_var_mob : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_idx) (aGuard (aIn61 __xal_var_mf) (aGuard (aIn61 __xal_var_cpx) (aGuard (aIn61 __xal_var_fpx) (aGuard (aIn61 __xal_var_mcpx) (aGuard (aIn61 __xal_var_cbytes) (aGuard (aIn61 __xal_var_fbytes) (aGuard (aIn61 __xal_var_mob) (if aTruth (aFxGe __xal_var_mf (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mf (AVal.int 65536)) then (if aTruth (aFxGe __xal_var_idx (AVal.int 0)) then (if aTruth (aFxLt __xal_var_idx __xal_var_mf) then (if aTruth (aFxGe __xal_var_mcpx (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mcpx (AVal.int 268435456)) then (if aTruth (aFxGe __xal_var_cpx (AVal.int 0)) then (if aTruth (aFxLe __xal_var_cpx __xal_var_mcpx) then (if aTruth (aFxGe __xal_var_fpx (AVal.int 1)) then (if aTruth (aFxLe __xal_var_fpx (aFxSub __xal_var_mcpx __xal_var_cpx)) then (if aTruth (aFxGe __xal_var_mob (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mob (AVal.int 67108864)) then (if aTruth (aFxGe __xal_var_cbytes (AVal.int 0)) then (if aTruth (aFxLe __xal_var_cbytes __xal_var_mob) then (if aTruth (aFxGe __xal_var_fbytes (AVal.int 0)) then (aFxLe __xal_var_fbytes (aFxSub __xal_var_mob __xal_var_cbytes)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))))

def webp_anim_enc_geom_anim_frame_budget_ok_p_typed (__xal_var_idx : Int) (__xal_var_mf : Int) (__xal_var_cpx : Int) (__xal_var_fpx : Int) (__xal_var_mcpx : Int) (__xal_var_cbytes : Int) (__xal_var_fbytes : Int) (__xal_var_mob : Int) : Bool :=
  ((((((((((((((((decide ((aFxWrap __xal_var_mf) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_mf) <= (aFxWrap 65536)))) && (decide ((aFxWrap __xal_var_idx) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_idx) < (aFxWrap __xal_var_mf)))) && (decide ((aFxWrap __xal_var_mcpx) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_mcpx) <= (aFxWrap 268435456)))) && (decide ((aFxWrap __xal_var_cpx) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_cpx) <= (aFxWrap __xal_var_mcpx)))) && (decide ((aFxWrap __xal_var_fpx) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_fpx) <= (aFxWrap (aFxSubInt __xal_var_mcpx __xal_var_cpx))))) && (decide ((aFxWrap __xal_var_mob) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_mob) <= (aFxWrap 67108864)))) && (decide ((aFxWrap __xal_var_cbytes) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_cbytes) <= (aFxWrap __xal_var_mob)))) && (decide ((aFxWrap __xal_var_fbytes) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_fbytes) <= (aFxWrap (aFxSubInt __xal_var_mob __xal_var_cbytes)))))

/-- Alien type: (payload_len : Int) -> Int -/
def webp_anim_enc_geom_anim_riff_chunk_size (__xal_var_payload_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_payload_45_len) (aRet61 (aFxAdd (AVal.int 8) (aFxAdd __xal_var_payload_45_len (aFxAnd __xal_var_payload_45_len (AVal.int 1))))))

def webp_anim_enc_geom_anim_riff_chunk_size_int (__xal_var_payload_45_len : Int) : Int :=
  (aFxAddInt 8 (aFxAddInt __xal_var_payload_45_len (aFxAndInt __xal_var_payload_45_len 1)))

@[simp] def webp_anim_enc_geom_anim_riff_chunk_size_typed (__xal_var_payload_45_len : Int) : Int :=
  (aFxAddInt 8 (aFxAddInt __xal_var_payload_45_len (aFxAndInt __xal_var_payload_45_len 1)))

/-- Alien type: (seq : Int) -> (cnt : Int) -> Bool -/
def media_meta_geom_meta_icc_seq_ok_p (__xal_var_seq : AVal) (__xal_var_cnt : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_seq) (aGuard (aIn61 __xal_var_cnt) (if aTruth (aFxGe __xal_var_cnt (AVal.int 1)) then (if aTruth (aFxLe __xal_var_cnt (AVal.int 255)) then (if aTruth (aFxGe __xal_var_seq (AVal.int 1)) then (aFxLe __xal_var_seq __xal_var_cnt) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def media_meta_geom_meta_icc_seq_ok_p_typed (__xal_var_seq : Int) (__xal_var_cnt : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_cnt) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_cnt) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_seq) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_seq) <= (aFxWrap __xal_var_cnt))))

/-- Alien type: (total : Int) -> (seg_len : Int) -> (max_icc : Int) -> Bool -/
def media_meta_geom_meta_icc_total_ok_p (__xal_var_total : AVal) (__xal_var_seg_45_len : AVal) (__xal_var_max_45_icc : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_total) (aGuard (aIn61 __xal_var_seg_45_len) (aGuard (aIn61 __xal_var_max_45_icc) (if aTruth (aFxGe __xal_var_max_45_icc (AVal.int 0)) then (if aTruth (aFxLe __xal_var_max_45_icc (AVal.int 16777216)) then (if aTruth (aFxGe __xal_var_total (AVal.int 0)) then (if aTruth (aFxLe __xal_var_total __xal_var_max_45_icc) then (if aTruth (aFxGe __xal_var_seg_45_len (AVal.int 0)) then (aFxLe __xal_var_seg_45_len (aFxSub __xal_var_max_45_icc __xal_var_total)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def media_meta_geom_meta_icc_total_ok_p_typed (__xal_var_total : Int) (__xal_var_seg_45_len : Int) (__xal_var_max_45_icc : Int) : Bool :=
  ((((((decide ((aFxWrap __xal_var_max_45_icc) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_max_45_icc) <= (aFxWrap 16777216)))) && (decide ((aFxWrap __xal_var_total) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_total) <= (aFxWrap __xal_var_max_45_icc)))) && (decide ((aFxWrap __xal_var_seg_45_len) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_seg_45_len) <= (aFxWrap (aFxSubInt __xal_var_max_45_icc __xal_var_total)))))

/-- Alien type: (plen : Int) -> (max_bytes : Int) -> Bool -/
def media_meta_geom_meta_chunk_len_ok_p (__xal_var_plen : AVal) (__xal_var_max_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_plen) (aGuard (aIn61 __xal_var_max_45_bytes) (if aTruth (aFxGe __xal_var_max_45_bytes (AVal.int 0)) then (if aTruth (aFxLe __xal_var_max_45_bytes (AVal.int 16777216)) then (if aTruth (aFxGe __xal_var_plen (AVal.int 0)) then (aFxLe __xal_var_plen __xal_var_max_45_bytes) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def media_meta_geom_meta_chunk_len_ok_p_typed (__xal_var_plen : Int) (__xal_var_max_45_bytes : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_max_45_bytes) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_max_45_bytes) <= (aFxWrap 16777216)))) && (decide ((aFxWrap __xal_var_plen) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_plen) <= (aFxWrap __xal_var_max_45_bytes))))

/-- Alien type: (plen : Int) -> (hlen : Int) -> Bool -/
def media_meta_geom_meta_jpeg_seg_len_ok_p (__xal_var_plen : AVal) (__xal_var_hlen : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_plen) (aGuard (aIn61 __xal_var_hlen) (if aTruth (aFxGe __xal_var_hlen (AVal.int 0)) then (if aTruth (aFxLe __xal_var_hlen (AVal.int 256)) then (if aTruth (aFxGe __xal_var_plen (AVal.int 0)) then (aFxLe __xal_var_plen (aFxSub (AVal.int 65533) __xal_var_hlen)) else AVal.nil) else AVal.nil) else AVal.nil)))

@[simp] def media_meta_geom_meta_jpeg_seg_len_ok_p_typed (__xal_var_plen : Int) (__xal_var_hlen : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_hlen) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_hlen) <= (aFxWrap 256)))) && (decide ((aFxWrap __xal_var_plen) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_plen) <= (aFxWrap (aFxSubInt 65533 __xal_var_hlen)))))

/-- Alien type: (iw : Int) -> (ih : Int) -> (rx : Int) -> (ry : Int) -> (rw : Int) -> (rh : Int) -> Bool -/
def media_tile_geom_roi_valid_p (__xal_var_iw : AVal) (__xal_var_ih : AVal) (__xal_var_rx : AVal) (__xal_var_ry : AVal) (__xal_var_rw : AVal) (__xal_var_rh : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_iw) (aGuard (aIn61 __xal_var_ih) (aGuard (aIn61 __xal_var_rx) (aGuard (aIn61 __xal_var_ry) (aGuard (aIn61 __xal_var_rw) (aGuard (aIn61 __xal_var_rh) (if aTruth (aFxGe __xal_var_iw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_iw (AVal.int 32768)) then (if aTruth (aFxGe __xal_var_ih (AVal.int 1)) then (if aTruth (aFxLe __xal_var_ih (AVal.int 32768)) then (if aTruth (aFxGe __xal_var_rx (AVal.int 0)) then (if aTruth (aFxLe __xal_var_rx (aFxSub __xal_var_iw (AVal.int 1))) then (if aTruth (aFxGe __xal_var_ry (AVal.int 0)) then (if aTruth (aFxLe __xal_var_ry (aFxSub __xal_var_ih (AVal.int 1))) then (if aTruth (aFxGe __xal_var_rw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_rw (aFxSub __xal_var_iw __xal_var_rx)) then (if aTruth (aFxGe __xal_var_rh (AVal.int 1)) then (aFxLe __xal_var_rh (aFxSub __xal_var_ih __xal_var_ry)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

def media_tile_geom_roi_valid_p_typed (__xal_var_iw : Int) (__xal_var_ih : Int) (__xal_var_rx : Int) (__xal_var_ry : Int) (__xal_var_rw : Int) (__xal_var_rh : Int) : Bool :=
  ((((((((((((decide ((aFxWrap __xal_var_iw) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_iw) <= (aFxWrap 32768)))) && (decide ((aFxWrap __xal_var_ih) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_ih) <= (aFxWrap 32768)))) && (decide ((aFxWrap __xal_var_rx) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_rx) <= (aFxWrap (aFxSubInt __xal_var_iw 1))))) && (decide ((aFxWrap __xal_var_ry) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_ry) <= (aFxWrap (aFxSubInt __xal_var_ih 1))))) && (decide ((aFxWrap __xal_var_rw) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rw) <= (aFxWrap (aFxSubInt __xal_var_iw __xal_var_rx))))) && (decide ((aFxWrap __xal_var_rh) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rh) <= (aFxWrap (aFxSubInt __xal_var_ih __xal_var_ry)))))

/-- Alien type: (rw : Int) -> (rh : Int) -> (bpp : Int) -> (mpx : Int) -> (mbytes : Int) -> Bool -/
def media_tile_geom_roi_admit_p (__xal_var_rw : AVal) (__xal_var_rh : AVal) (__xal_var_bpp : AVal) (__xal_var_mpx : AVal) (__xal_var_mbytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rw) (aGuard (aIn61 __xal_var_rh) (aGuard (aIn61 __xal_var_bpp) (aGuard (aIn61 __xal_var_mpx) (aGuard (aIn61 __xal_var_mbytes) (if aTruth (aFxGe __xal_var_rw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_rw (AVal.int 32768)) then (if aTruth (aFxGe __xal_var_rh (AVal.int 1)) then (if aTruth (aFxLe __xal_var_rh (AVal.int 32768)) then (if aTruth (let __xal_or := (aFxEq __xal_var_bpp (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bpp (AVal.int 3)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bpp (AVal.int 4)))) then (if aTruth (aFxGe __xal_var_mpx (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mpx (AVal.int 67108864)) then (if aTruth (aFxGe __xal_var_mbytes (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mbytes (AVal.int 67108864)) then (if aTruth (aFxLe __xal_var_rw (aFxDiv __xal_var_mpx __xal_var_rh)) then (aFxLe (aFxMul __xal_var_rw __xal_var_rh) (aFxDiv __xal_var_mbytes __xal_var_bpp)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

/-- Alien type: (rw : Int) -> (rh : Int) -> (bpp : Int) -> (x : Int) -> (y : Int) -> Bool -/
def media_tile_geom_roi_pixel_offset_ok_p (__xal_var_rw : AVal) (__xal_var_rh : AVal) (__xal_var_bpp : AVal) (__xal_var_x : AVal) (__xal_var_y : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_rw) (aGuard (aIn61 __xal_var_rh) (aGuard (aIn61 __xal_var_bpp) (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (if aTruth (aFxGe __xal_var_rw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_rw (AVal.int 32768)) then (if aTruth (aFxGe __xal_var_rh (AVal.int 1)) then (if aTruth (aFxLe __xal_var_rh (AVal.int 32768)) then (if aTruth (let __xal_or := (aFxEq __xal_var_bpp (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bpp (AVal.int 3)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bpp (AVal.int 4)))) then (if aTruth (aFxGe __xal_var_x (AVal.int 0)) then (if aTruth (aFxLt __xal_var_x __xal_var_rw) then (if aTruth (aFxGe __xal_var_y (AVal.int 0)) then (aFxLt __xal_var_y __xal_var_rh) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

def media_tile_geom_roi_pixel_offset_ok_p_typed (__xal_var_rw : Int) (__xal_var_rh : Int) (__xal_var_bpp : Int) (__xal_var_x : Int) (__xal_var_y : Int) : Bool :=
  (((((((((decide ((aFxWrap __xal_var_rw) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_rw) <= (aFxWrap 32768)))) && (decide ((aFxWrap __xal_var_rh) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_rh) <= (aFxWrap 32768)))) && (((decide ((aFxWrap __xal_var_bpp) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_bpp) = (aFxWrap 3)))) || (decide ((aFxWrap __xal_var_bpp) = (aFxWrap 4))))) && (decide ((aFxWrap __xal_var_x) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_x) < (aFxWrap __xal_var_rw)))) && (decide ((aFxWrap __xal_var_y) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_y) < (aFxWrap __xal_var_rh))))

/-- Alien type: (ih : Int) -> (y : Int) -> (sh : Int) -> Int -/
def media_tile_geom_strip_height_for (__xal_var_ih : AVal) (__xal_var_y : AVal) (__xal_var_sh : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_ih) (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_sh) (aRet61 (if aTruth (aFxLt __xal_var_sh (aFxSub __xal_var_ih __xal_var_y)) then __xal_var_sh else (aFxSub __xal_var_ih __xal_var_y))))))

def media_tile_geom_strip_height_for_int (__xal_var_ih : Int) (__xal_var_y : Int) (__xal_var_sh : Int) : Int :=
  (if (aFxWrap __xal_var_sh) < (aFxWrap (aFxSubInt __xal_var_ih __xal_var_y)) then __xal_var_sh else (aFxSubInt __xal_var_ih __xal_var_y))

@[simp] def media_tile_geom_strip_height_for_typed (__xal_var_ih : Int) (__xal_var_y : Int) (__xal_var_sh : Int) : Int :=
  (if _h : (aFxWrap __xal_var_sh) < (aFxWrap (aFxSubInt __xal_var_ih __xal_var_y)) then __xal_var_sh else (aFxSubInt __xal_var_ih __xal_var_y))

/-- Alien type: (iw : Int) -> (store_bpp : Int) -> (span_cnt : Int) -> (mwb : Int) -> Bool -/
def media_tile_geom_tile_png_work_mem_ok_p (__xal_var_iw : AVal) (__xal_var_store_45_bpp : AVal) (__xal_var_span_45_cnt : AVal) (__xal_var_mwb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_iw) (aGuard (aIn61 __xal_var_store_45_bpp) (aGuard (aIn61 __xal_var_span_45_cnt) (aGuard (aIn61 __xal_var_mwb) (if aTruth (aFxGe __xal_var_iw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_iw (AVal.int 32768)) then (if aTruth (aFxGe __xal_var_store_45_bpp (AVal.int 1)) then (if aTruth (aFxLe __xal_var_store_45_bpp (AVal.int 4)) then (if aTruth (aFxGe __xal_var_span_45_cnt (AVal.int 1)) then (if aTruth (aFxLe __xal_var_span_45_cnt (AVal.int 16384)) then (if aTruth (aFxGe __xal_var_mwb (AVal.int 0)) then (if aTruth (aFxLe __xal_var_mwb (AVal.int 67108864)) then (aFxLe (aFxAdd (aFxAdd (aFxMul (AVal.int 2) (aFxAdd (aFxMul __xal_var_iw __xal_var_store_45_bpp) (AVal.int 1))) (aFxMul __xal_var_span_45_cnt (AVal.int 64))) (AVal.int 262144)) __xal_var_mwb) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))

def media_tile_geom_tile_png_work_mem_ok_p_typed (__xal_var_iw : Int) (__xal_var_store_45_bpp : Int) (__xal_var_span_45_cnt : Int) (__xal_var_mwb : Int) : Bool :=
  (((((((((decide ((aFxWrap __xal_var_iw) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_iw) <= (aFxWrap 32768)))) && (decide ((aFxWrap __xal_var_store_45_bpp) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_store_45_bpp) <= (aFxWrap 4)))) && (decide ((aFxWrap __xal_var_span_45_cnt) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_span_45_cnt) <= (aFxWrap 16384)))) && (decide ((aFxWrap __xal_var_mwb) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_mwb) <= (aFxWrap 67108864)))) && (decide ((aFxWrap (aFxAddInt (aFxAddInt (aFxMulInt 2 (aFxAddInt (aFxMulInt __xal_var_iw __xal_var_store_45_bpp) 1)) (aFxMulInt __xal_var_span_45_cnt 64)) 262144)) <= (aFxWrap __xal_var_mwb))))

/-- Alien type: (iw : Int) -> (max_v : Int) -> (mwb : Int) -> Bool -/
def media_tile_geom_tile_jpeg_work_mem_ok_p (__xal_var_iw : AVal) (__xal_var_max_45_v : AVal) (__xal_var_mwb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_iw) (aGuard (aIn61 __xal_var_max_45_v) (aGuard (aIn61 __xal_var_mwb) (if aTruth (aFxGe __xal_var_iw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_iw (AVal.int 32768)) then (if aTruth (aFxGe __xal_var_max_45_v (AVal.int 1)) then (if aTruth (aFxLe __xal_var_max_45_v (AVal.int 4)) then (if aTruth (aFxGe __xal_var_mwb (AVal.int 0)) then (if aTruth (aFxLe __xal_var_mwb (AVal.int 67108864)) then (aFxLe (aFxAdd (aFxMul (aFxAdd __xal_var_iw (AVal.int 32)) (aFxMul (AVal.int 12) (aFxAdd (aFxMul (AVal.int 8) __xal_var_max_45_v) (AVal.int 4)))) (AVal.int 393216)) __xal_var_mwb) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

def media_tile_geom_tile_jpeg_work_mem_ok_p_typed (__xal_var_iw : Int) (__xal_var_max_45_v : Int) (__xal_var_mwb : Int) : Bool :=
  (((((((decide ((aFxWrap __xal_var_iw) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_iw) <= (aFxWrap 32768)))) && (decide ((aFxWrap __xal_var_max_45_v) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_max_45_v) <= (aFxWrap 4)))) && (decide ((aFxWrap __xal_var_mwb) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_mwb) <= (aFxWrap 67108864)))) && (decide ((aFxWrap (aFxAddInt (aFxMulInt (aFxAddInt __xal_var_iw 32) (aFxMulInt 12 (aFxAddInt (aFxMulInt 8 __xal_var_max_45_v) 4))) 393216)) <= (aFxWrap __xal_var_mwb))))

/-- Alien type: (h : Int) -> (y1 : Int) -> Int -/
def media_tile_geom_tile_vp8_mb_end (__xal_var_h : AVal) (__xal_var_y1 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_y1) (aRet61 ((fun __xal_var_mb_45_h __xal_var_need => (if aTruth (aFxLt __xal_var_need __xal_var_mb_45_h) then __xal_var_need else __xal_var_mb_45_h)) (aFxDiv (aFxAdd __xal_var_h (AVal.int 15)) (AVal.int 16)) (aFxDiv (aFxAdd __xal_var_y1 (AVal.int 22)) (AVal.int 16))))))

def media_tile_geom_tile_vp8_mb_end_int (__xal_var_h : Int) (__xal_var_y1 : Int) : Int :=
  ((fun __xal_var_mb_45_h __xal_var_need => (if (aFxWrap __xal_var_need) < (aFxWrap __xal_var_mb_45_h) then __xal_var_need else __xal_var_mb_45_h)) (aFxDivInt (aFxAddInt __xal_var_h 15) 16) (aFxDivInt (aFxAddInt __xal_var_y1 22) 16))

@[simp] def media_tile_geom_tile_vp8_mb_end_typed (__xal_var_h : Int) (__xal_var_y1 : Int) : Int :=
  (let __xal_pb_0 := (aFxDivInt (aFxAddInt __xal_var_h 15) 16); (let __xal_pb_1 := (aFxDivInt (aFxAddInt __xal_var_y1 22) 16); (let __xal_var_mb_45_h := __xal_pb_0; (let __xal_var_need := __xal_pb_1; (if _h : (aFxWrap __xal_var_need) < (aFxWrap __xal_var_mb_45_h) then __xal_var_need else __xal_var_mb_45_h)))))

/-- Alien type: (mb_w : Int) -> (mb_end : Int) -> (mwb : Int) -> Bool -/
def media_tile_geom_tile_vp8_work_ok_p (__xal_var_mb_45_w : AVal) (__xal_var_mb_45_end : AVal) (__xal_var_mwb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mb_45_w) (aGuard (aIn61 __xal_var_mb_45_end) (aGuard (aIn61 __xal_var_mwb) (if aTruth (aFxGe __xal_var_mb_45_w (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mb_45_w (AVal.int 1024)) then (if aTruth (aFxGe __xal_var_mb_45_end (AVal.int 1)) then (if aTruth (aFxLe __xal_var_mb_45_end (AVal.int 1024)) then (if aTruth (aFxGe __xal_var_mwb (AVal.int 65536)) then (if aTruth (aFxLe __xal_var_mwb (AVal.int 67108864)) then (let __xal_var_per_45_col := (aFxAdd (aFxMul __xal_var_mb_45_end (AVal.int 388)) (AVal.int 408)); (aFxLe __xal_var_mb_45_w (aFxDiv (aFxSub __xal_var_mwb (AVal.int 65536)) __xal_var_per_45_col))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

/-- Alien type: (w : Int) -> (h : Int) -> (may_unbundle : Bool) -> (mwb : Int) -> Bool -/
def media_tile_geom_tile_vp8l_work_ok_p (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_may_45_unbundle : AVal) (__xal_var_mwb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_mwb) (if aTruth (aFxGe __xal_var_w (AVal.int 1)) then (if aTruth (aFxLe __xal_var_w (AVal.int 16384)) then (if aTruth (aFxGe __xal_var_h (AVal.int 1)) then (if aTruth (aFxLe __xal_var_h (AVal.int 16384)) then (if aTruth (aFxGe __xal_var_mwb (AVal.int 655360)) then (if aTruth (aFxLe __xal_var_mwb (AVal.int 67108864)) then (let __xal_var_sub_45_w := (aFxDiv (aFxAdd __xal_var_w (AVal.int 3)) (AVal.int 4)); (let __xal_var_sub_45_h := (aFxDiv (aFxAdd __xal_var_h (AVal.int 3)) (AVal.int 4)); (let __xal_var_sub_45_bytes := (aFxMul (AVal.int 12) (aFxMul __xal_var_sub_45_w __xal_var_sub_45_h)); (let __xal_var_fixed := (aFxAdd __xal_var_sub_45_bytes (AVal.int 655360)); (let __xal_var_bpp := (if aTruth __xal_var_may_45_unbundle then (AVal.int 8) else (AVal.int 4)); (if aTruth (aFxLe __xal_var_fixed __xal_var_mwb) then (aFxLe __xal_var_w (aFxDiv (aFxDiv (aFxSub __xal_var_mwb __xal_var_fixed) __xal_var_bpp) __xal_var_h)) else AVal.nil)))))) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

/-- Alien type: (scale : Int) -> Bool -/
def jpeg_thumb_geom_jpeg_scale_ok_p (__xal_var_scale : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_scale) (let __xal_or := (aFxEq __xal_var_scale (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_scale (AVal.int 2)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_scale (AVal.int 4)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_scale (AVal.int 8))))))

@[simp] def jpeg_thumb_geom_jpeg_scale_ok_p_typed (__xal_var_scale : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_scale) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_scale) = (aFxWrap 2)))) || (decide ((aFxWrap __xal_var_scale) = (aFxWrap 4)))) || (decide ((aFxWrap __xal_var_scale) = (aFxWrap 8))))

/-- Alien type: (dim : Int) -> (scale : Int) -> Int -/
def jpeg_thumb_geom_jpeg_scaled_dim (__xal_var_dim : AVal) (__xal_var_scale : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dim) (aGuard (aIn61 __xal_var_scale) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_dim (AVal.int 1)); if aTruth __xal_or then __xal_or else (aNot (jpeg_thumb_geom_jpeg_scale_ok_p __xal_var_scale))) then (AVal.int 0) else (aFxDiv (aFxAdd __xal_var_dim (aFxSub __xal_var_scale (AVal.int 1))) __xal_var_scale)))))

/-- Alien type: (disp_w : Int) -> (disp_h : Int) -> (max_w : Int) -> (max_h : Int) -> Int -/
def jpeg_thumb_geom_jpeg_thumb_fit_w (__xal_var_disp_45_w : AVal) (__xal_var_disp_45_h : AVal) (__xal_var_max_45_w : AVal) (__xal_var_max_45_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_disp_45_w) (aGuard (aIn61 __xal_var_disp_45_h) (aGuard (aIn61 __xal_var_max_45_w) (aGuard (aIn61 __xal_var_max_45_h) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_disp_45_w (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_disp_45_h (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_max_45_w (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_max_45_h (AVal.int 1))))) then (AVal.int 1) else (if aTruth (if aTruth (aFxLe __xal_var_disp_45_w __xal_var_max_45_w) then (aFxLe __xal_var_disp_45_h __xal_var_max_45_h) else AVal.nil) then __xal_var_disp_45_w else (if aTruth (aFxGe (aFxMul __xal_var_disp_45_w __xal_var_max_45_h) (aFxMul __xal_var_max_45_w __xal_var_disp_45_h)) then __xal_var_max_45_w else (let __xal_var_w0 := (aFxDiv (aFxMul __xal_var_disp_45_w __xal_var_max_45_h) __xal_var_disp_45_h); (if aTruth (aFxLt __xal_var_w0 (AVal.int 1)) then (AVal.int 1) else __xal_var_w0))))))))))

def jpeg_thumb_geom_jpeg_thumb_fit_w_typed (__xal_var_disp_45_w : Int) (__xal_var_disp_45_h : Int) (__xal_var_max_45_w : Int) (__xal_var_max_45_h : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_disp_45_w) < (aFxWrap 1))) || (decide ((aFxWrap __xal_var_disp_45_h) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_max_45_w) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_max_45_h) < (aFxWrap 1)))) then 1 else (if _h : ((decide ((aFxWrap __xal_var_disp_45_w) <= (aFxWrap __xal_var_max_45_w))) && (decide ((aFxWrap __xal_var_disp_45_h) <= (aFxWrap __xal_var_max_45_h)))) then __xal_var_disp_45_w else (if _h : (aFxWrap (aFxMulInt __xal_var_disp_45_w __xal_var_max_45_h)) >= (aFxWrap (aFxMulInt __xal_var_max_45_w __xal_var_disp_45_h)) then __xal_var_max_45_w else (let __xal_var_w0 := (aFxDivInt (aFxMulInt __xal_var_disp_45_w __xal_var_max_45_h) __xal_var_disp_45_h); (if _h : (aFxWrap __xal_var_w0) < (aFxWrap 1) then 1 else __xal_var_w0)))))

/-- Alien type: (disp_w : Int) -> (disp_h : Int) -> (max_w : Int) -> (max_h : Int) -> Int -/
def jpeg_thumb_geom_jpeg_thumb_fit_h (__xal_var_disp_45_w : AVal) (__xal_var_disp_45_h : AVal) (__xal_var_max_45_w : AVal) (__xal_var_max_45_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_disp_45_w) (aGuard (aIn61 __xal_var_disp_45_h) (aGuard (aIn61 __xal_var_max_45_w) (aGuard (aIn61 __xal_var_max_45_h) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_disp_45_w (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_disp_45_h (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_max_45_w (AVal.int 1)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_max_45_h (AVal.int 1))))) then (AVal.int 1) else (if aTruth (if aTruth (aFxLe __xal_var_disp_45_w __xal_var_max_45_w) then (aFxLe __xal_var_disp_45_h __xal_var_max_45_h) else AVal.nil) then __xal_var_disp_45_h else (if aTruth (aFxGe (aFxMul __xal_var_disp_45_w __xal_var_max_45_h) (aFxMul __xal_var_max_45_w __xal_var_disp_45_h)) then (let __xal_var_h0 := (aFxDiv (aFxMul __xal_var_disp_45_h __xal_var_max_45_w) __xal_var_disp_45_w); (if aTruth (aFxLt __xal_var_h0 (AVal.int 1)) then (AVal.int 1) else __xal_var_h0)) else __xal_var_max_45_h))))))))

def jpeg_thumb_geom_jpeg_thumb_fit_h_typed (__xal_var_disp_45_w : Int) (__xal_var_disp_45_h : Int) (__xal_var_max_45_w : Int) (__xal_var_max_45_h : Int) : Int :=
  (if _h : ((((decide ((aFxWrap __xal_var_disp_45_w) < (aFxWrap 1))) || (decide ((aFxWrap __xal_var_disp_45_h) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_max_45_w) < (aFxWrap 1)))) || (decide ((aFxWrap __xal_var_max_45_h) < (aFxWrap 1)))) then 1 else (if _h : ((decide ((aFxWrap __xal_var_disp_45_w) <= (aFxWrap __xal_var_max_45_w))) && (decide ((aFxWrap __xal_var_disp_45_h) <= (aFxWrap __xal_var_max_45_h)))) then __xal_var_disp_45_h else (if _h : (aFxWrap (aFxMulInt __xal_var_disp_45_w __xal_var_max_45_h)) >= (aFxWrap (aFxMulInt __xal_var_max_45_w __xal_var_disp_45_h)) then (let __xal_var_h0 := (aFxDivInt (aFxMulInt __xal_var_disp_45_h __xal_var_max_45_w) __xal_var_disp_45_w); (if _h : (aFxWrap __xal_var_h0) < (aFxWrap 1) then 1 else __xal_var_h0)) else __xal_var_max_45_h)))

/-- Alien type: (stored_w : Int) -> (stored_h : Int) -> (orient : Int) -> (auto_orient : Bool) -> (max_w : Int) -> (max_h : Int) -> Int -/
def jpeg_thumb_geom_jpeg_choose_scale (__xal_var_stored_45_w : AVal) (__xal_var_stored_45_h : AVal) (__xal_var_orient : AVal) (__xal_var_auto_45_orient : AVal) (__xal_var_max_45_w : AVal) (__xal_var_max_45_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_stored_45_w) (aGuard (aIn61 __xal_var_stored_45_h) (aGuard (aIn61 __xal_var_orient) (aGuard (aIn61 __xal_var_max_45_w) (aGuard (aIn61 __xal_var_max_45_h) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_stored_45_w (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_stored_45_h (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_max_45_w (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_max_45_h (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_stored_45_w (AVal.int 65535)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_stored_45_h (AVal.int 65535)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_max_45_w (AVal.int 65535)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_max_45_h (AVal.int 65535))))))))) then (AVal.int 1) else (let __xal_var_swap := (if aTruth __xal_var_auto_45_orient then (if aTruth (aFxGe __xal_var_orient (AVal.int 5)) then (aFxLe __xal_var_orient (AVal.int 8)) else AVal.nil) else AVal.nil); (let __xal_var_dw := (if aTruth __xal_var_swap then __xal_var_stored_45_h else __xal_var_stored_45_w); (let __xal_var_dh := (if aTruth __xal_var_swap then __xal_var_stored_45_w else __xal_var_stored_45_h); (let __xal_var_tw := (jpeg_thumb_geom_jpeg_thumb_fit_w __xal_var_dw __xal_var_dh __xal_var_max_45_w __xal_var_max_45_h); (let __xal_var_th := (jpeg_thumb_geom_jpeg_thumb_fit_h __xal_var_dw __xal_var_dh __xal_var_max_45_w __xal_var_max_45_h); (if aTruth (if aTruth (aFxGe (jpeg_thumb_geom_jpeg_scaled_dim __xal_var_dw (AVal.int 8)) __xal_var_tw) then (aFxGe (jpeg_thumb_geom_jpeg_scaled_dim __xal_var_dh (AVal.int 8)) __xal_var_th) else AVal.nil) then (AVal.int 8) else (if aTruth (if aTruth (aFxGe (jpeg_thumb_geom_jpeg_scaled_dim __xal_var_dw (AVal.int 4)) __xal_var_tw) then (aFxGe (jpeg_thumb_geom_jpeg_scaled_dim __xal_var_dh (AVal.int 4)) __xal_var_th) else AVal.nil) then (AVal.int 4) else (if aTruth (if aTruth (aFxGe (jpeg_thumb_geom_jpeg_scaled_dim __xal_var_dw (AVal.int 2)) __xal_var_tw) then (aFxGe (jpeg_thumb_geom_jpeg_scaled_dim __xal_var_dh (AVal.int 2)) __xal_var_th) else AVal.nil) then (AVal.int 2) else (AVal.int 1))))))))))))))))

/-- Alien type: (iw : Int) -> (max_v : Int) -> Int -/
def jpeg_thumb_geom_tile_jpeg_scratch_bytes (__xal_var_iw : AVal) (__xal_var_max_45_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_iw) (aGuard (aIn61 __xal_var_max_45_v) (aRet61 (aFxAdd (aFxMul (aFxAdd __xal_var_iw (AVal.int 32)) (aFxMul (AVal.int 12) (aFxAdd (aFxMul (AVal.int 8) __xal_var_max_45_v) (AVal.int 4)))) (AVal.int 393216)))))

def jpeg_thumb_geom_tile_jpeg_scratch_bytes_int (__xal_var_iw : Int) (__xal_var_max_45_v : Int) : Int :=
  (aFxAddInt (aFxMulInt (aFxAddInt __xal_var_iw 32) (aFxMulInt 12 (aFxAddInt (aFxMulInt 8 __xal_var_max_45_v) 4))) 393216)

@[simp] def jpeg_thumb_geom_tile_jpeg_scratch_bytes_typed (__xal_var_iw : Int) (__xal_var_max_45_v : Int) : Int :=
  (aFxAddInt (aFxMulInt (aFxAddInt __xal_var_iw 32) (aFxMulInt 12 (aFxAddInt (aFxMulInt 8 __xal_var_max_45_v) 4))) 393216)

/-- Alien type: (iw : Int) -> (max_v : Int) -> (total_blocks : Int) -> (nf : Int) -> (mwb : Int) -> Bool -/
def jpeg_thumb_geom_tile_prog_work_ok_p (__xal_var_iw : AVal) (__xal_var_max_45_v : AVal) (__xal_var_total_45_blocks : AVal) (__xal_var_nf : AVal) (__xal_var_mwb : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_iw) (aGuard (aIn61 __xal_var_max_45_v) (aGuard (aIn61 __xal_var_total_45_blocks) (aGuard (aIn61 __xal_var_nf) (aGuard (aIn61 __xal_var_mwb) (if aTruth (aFxGe __xal_var_iw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_iw (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_max_45_v (AVal.int 1)) then (if aTruth (aFxLe __xal_var_max_45_v (AVal.int 4)) then (if aTruth (aFxGe __xal_var_total_45_blocks (AVal.int 1)) then (if aTruth (aFxLe __xal_var_total_45_blocks (AVal.int 16777212)) then (if aTruth (let __xal_or := (aFxEq __xal_var_nf (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_nf (AVal.int 3)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_nf (AVal.int 4)))) then (if aTruth (aFxGe __xal_var_mwb (AVal.int 0)) then (if aTruth (aFxLe __xal_var_mwb (AVal.int 1073741824)) then (let __xal_var_base := (aFxAdd (jpeg_thumb_geom_tile_jpeg_scratch_bytes __xal_var_iw __xal_var_max_45_v) (aFxMul (AVal.int 16) __xal_var_nf)); (if aTruth (aFxLe __xal_var_base __xal_var_mwb) then (aFxLe __xal_var_total_45_blocks (aFxDiv (aFxSub __xal_var_mwb __xal_var_base) (AVal.int 132))) else AVal.nil)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

def jpeg_thumb_geom_tile_prog_work_ok_p_typed (__xal_var_iw : Int) (__xal_var_max_45_v : Int) (__xal_var_total_45_blocks : Int) (__xal_var_nf : Int) (__xal_var_mwb : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_iw) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_iw) <= (aFxWrap 65535) then (if _h : (aFxWrap __xal_var_max_45_v) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_max_45_v) <= (aFxWrap 4) then (if _h : (aFxWrap __xal_var_total_45_blocks) >= (aFxWrap 1) then (if _h : (aFxWrap __xal_var_total_45_blocks) <= (aFxWrap 16777212) then (if _h : (((decide ((aFxWrap __xal_var_nf) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_nf) = (aFxWrap 3)))) || (decide ((aFxWrap __xal_var_nf) = (aFxWrap 4)))) then (if _h : (aFxWrap __xal_var_mwb) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_mwb) <= (aFxWrap 1073741824) then (let __xal_var_base := (aFxAddInt (jpeg_thumb_geom_tile_jpeg_scratch_bytes_typed __xal_var_iw __xal_var_max_45_v) (aFxMulInt 16 __xal_var_nf)); ((decide ((aFxWrap __xal_var_base) <= (aFxWrap __xal_var_mwb))) && (decide ((aFxWrap __xal_var_total_45_blocks) <= (aFxWrap (aFxDivInt (aFxSubInt __xal_var_mwb __xal_var_base) 132)))))) else false) else false) else false) else false) else false) else false) else false) else false) else false)

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def gif_geom_min2 (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def gif_geom_min2_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def gif_geom_min2_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (flags : Int) -> Int -/
def gif_geom_gif_palette_size (__xal_var_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_flags) (aRet61 (if aTruth (aFxEq (aFxAnd __xal_var_flags (AVal.int 128)) (AVal.int 0)) then (AVal.int 0) else (aFxShl (AVal.int 2) (aFxAnd __xal_var_flags (AVal.int 7))))))

def gif_geom_gif_palette_size_int (__xal_var_flags : Int) : Int :=
  (if (aFxWrap (aFxAndInt __xal_var_flags 128)) = (aFxWrap 0) then 0 else (aFxShlInt 2 (aFxAndInt __xal_var_flags 7)))

@[simp] def gif_geom_gif_palette_size_typed (__xal_var_flags : Int) : Int :=
  (if _h : (aFxWrap (aFxAndInt __xal_var_flags 128)) = (aFxWrap 0) then 0 else (aFxShlInt 2 (aFxAndInt __xal_var_flags 7)))

/-- Alien type: (sw : Int) -> (sh : Int) -> (max_w : Int) -> (max_h : Int) -> (max_px : Int) -> (max_bytes : Int) -> Bool -/
def gif_geom_gif_screen_dims_ok_p (__xal_var_sw : AVal) (__xal_var_sh : AVal) (__xal_var_max_45_w : AVal) (__xal_var_max_45_h : AVal) (__xal_var_max_45_px : AVal) (__xal_var_max_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sw) (aGuard (aIn61 __xal_var_sh) (aGuard (aIn61 __xal_var_max_45_w) (aGuard (aIn61 __xal_var_max_45_h) (aGuard (aIn61 __xal_var_max_45_px) (aGuard (aIn61 __xal_var_max_45_bytes) ((fun __xal_var_cw __xal_var_ch __xal_var_cpx __xal_var_cb => (if aTruth (aFxGe __xal_var_sw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_sw __xal_var_cw) then (if aTruth (aFxGe __xal_var_sh (AVal.int 1)) then (if aTruth (aFxLe __xal_var_sh __xal_var_ch) then (if aTruth (aFxLe (aFxMul __xal_var_sw __xal_var_sh) __xal_var_cpx) then (aFxLe (aFxMul (aFxMul __xal_var_sw __xal_var_sh) (AVal.int 4)) __xal_var_cb) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)) (gif_geom_min2 __xal_var_max_45_w (AVal.int 65535)) (gif_geom_min2 __xal_var_max_45_h (AVal.int 65535)) (gif_geom_min2 __xal_var_max_45_px (AVal.int 8388608)) (gif_geom_min2 __xal_var_max_45_bytes (AVal.int 33554432)))))))))

def gif_geom_gif_screen_dims_ok_p_typed (__xal_var_sw : Int) (__xal_var_sh : Int) (__xal_var_max_45_w : Int) (__xal_var_max_45_h : Int) (__xal_var_max_45_px : Int) (__xal_var_max_45_bytes : Int) : Bool :=
  (let __xal_pb_0 := (gif_geom_min2_typed __xal_var_max_45_w 65535); (let __xal_pb_1 := (gif_geom_min2_typed __xal_var_max_45_h 65535); (let __xal_pb_2 := (gif_geom_min2_typed __xal_var_max_45_px 8388608); (let __xal_pb_3 := (gif_geom_min2_typed __xal_var_max_45_bytes 33554432); (let __xal_var_cw := __xal_pb_0; (let __xal_var_ch := __xal_pb_1; (let __xal_var_cpx := __xal_pb_2; (let __xal_var_cb := __xal_pb_3; ((((((decide ((aFxWrap __xal_var_sw) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_sw) <= (aFxWrap __xal_var_cw)))) && (decide ((aFxWrap __xal_var_sh) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_sh) <= (aFxWrap __xal_var_ch)))) && (decide ((aFxWrap (aFxMulInt __xal_var_sw __xal_var_sh)) <= (aFxWrap __xal_var_cpx)))) && (decide ((aFxWrap (aFxMulInt (aFxMulInt __xal_var_sw __xal_var_sh) 4)) <= (aFxWrap __xal_var_cb))))))))))))

/-- Alien type: (sw : Int) -> (sh : Int) -> (left : Int) -> (top : Int) -> (fw : Int) -> (fh : Int) -> Bool -/
def gif_geom_gif_rect_in_screen_p (__xal_var_sw : AVal) (__xal_var_sh : AVal) (__xal_var_left : AVal) (__xal_var_top : AVal) (__xal_var_fw : AVal) (__xal_var_fh : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sw) (aGuard (aIn61 __xal_var_sh) (aGuard (aIn61 __xal_var_left) (aGuard (aIn61 __xal_var_top) (aGuard (aIn61 __xal_var_fw) (aGuard (aIn61 __xal_var_fh) (if aTruth (aFxGe __xal_var_sw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_sw (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_sh (AVal.int 1)) then (if aTruth (aFxLe __xal_var_sh (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_left (AVal.int 0)) then (if aTruth (aFxLe __xal_var_left (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_top (AVal.int 0)) then (if aTruth (aFxLe __xal_var_top (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_fw (AVal.int 1)) then (if aTruth (aFxLe __xal_var_fw __xal_var_sw) then (if aTruth (aFxGe __xal_var_fh (AVal.int 1)) then (if aTruth (aFxLe __xal_var_fh __xal_var_sh) then (if aTruth (aFxLe (aFxAdd __xal_var_left __xal_var_fw) __xal_var_sw) then (aFxLe (aFxAdd __xal_var_top __xal_var_fh) __xal_var_sh) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

def gif_geom_gif_rect_in_screen_p_typed (__xal_var_sw : Int) (__xal_var_sh : Int) (__xal_var_left : Int) (__xal_var_top : Int) (__xal_var_fw : Int) (__xal_var_fh : Int) : Bool :=
  ((((((((((((((decide ((aFxWrap __xal_var_sw) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_sw) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_sh) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_sh) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_left) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_left) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_top) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_top) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_fw) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_fw) <= (aFxWrap __xal_var_sw)))) && (decide ((aFxWrap __xal_var_fh) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_fh) <= (aFxWrap __xal_var_sh)))) && (decide ((aFxWrap (aFxAddInt __xal_var_left __xal_var_fw)) <= (aFxWrap __xal_var_sw)))) && (decide ((aFxWrap (aFxAddInt __xal_var_top __xal_var_fh)) <= (aFxWrap __xal_var_sh))))

/-- Alien type: (sw : Int) -> (left : Int) -> (top : Int) -> (x : Int) -> (y : Int) -> Int -/
def gif_geom_gif_pixel_offset (__xal_var_sw : AVal) (__xal_var_left : AVal) (__xal_var_top : AVal) (__xal_var_x : AVal) (__xal_var_y : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sw) (aGuard (aIn61 __xal_var_left) (aGuard (aIn61 __xal_var_top) (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (aRet61 (aFxShl (aFxAdd (aFxMul (aFxAdd __xal_var_top __xal_var_y) __xal_var_sw) (aFxAdd __xal_var_left __xal_var_x)) (AVal.int 2))))))))

def gif_geom_gif_pixel_offset_int (__xal_var_sw : Int) (__xal_var_left : Int) (__xal_var_top : Int) (__xal_var_x : Int) (__xal_var_y : Int) : Int :=
  (aFxShlInt (aFxAddInt (aFxMulInt (aFxAddInt __xal_var_top __xal_var_y) __xal_var_sw) (aFxAddInt __xal_var_left __xal_var_x)) 2)

@[simp] def gif_geom_gif_pixel_offset_typed (__xal_var_sw : Int) (__xal_var_left : Int) (__xal_var_top : Int) (__xal_var_x : Int) (__xal_var_y : Int) : Int :=
  (aFxShlInt (aFxAddInt (aFxMulInt (aFxAddInt __xal_var_top __xal_var_y) __xal_var_sw) (aFxAddInt __xal_var_left __xal_var_x)) 2)

/-- Alien type: (min_bits : Int) -> Bool -/
def gif_geom_gif_lzw_min_bits_ok_p (__xal_var_min_45_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_min_45_bits) (if aTruth (aFxGe __xal_var_min_45_bits (AVal.int 2)) then (aFxLe __xal_var_min_45_bits (AVal.int 8)) else AVal.nil))

@[simp] def gif_geom_gif_lzw_min_bits_ok_p_typed (__xal_var_min_45_bits : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_min_45_bits) >= (aFxWrap 2))) && (decide ((aFxWrap __xal_var_min_45_bits) <= (aFxWrap 8))))

/-- Alien type: (min_bits : Int) -> Int -/
def gif_geom_gif_lzw_clear (__xal_var_min_45_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_min_45_bits) (aRet61 (if aTruth (gif_geom_gif_lzw_min_bits_ok_p __xal_var_min_45_bits) then (aFxShl (AVal.int 1) __xal_var_min_45_bits) else (AVal.int 0))))

@[simp] def gif_geom_gif_lzw_clear_typed (__xal_var_min_45_bits : Int) : Int :=
  (if _h : (gif_geom_gif_lzw_min_bits_ok_p_typed __xal_var_min_45_bits) then (aFxShlInt 1 __xal_var_min_45_bits) else 0)

/-- Alien type: (min_bits : Int) -> Int -/
def gif_geom_gif_lzw_eoi (__xal_var_min_45_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_min_45_bits) (aRet61 (if aTruth (gif_geom_gif_lzw_min_bits_ok_p __xal_var_min_45_bits) then (aFxAdd (aFxShl (AVal.int 1) __xal_var_min_45_bits) (AVal.int 1)) else (AVal.int 0))))

@[simp] def gif_geom_gif_lzw_eoi_typed (__xal_var_min_45_bits : Int) : Int :=
  (if _h : (gif_geom_gif_lzw_min_bits_ok_p_typed __xal_var_min_45_bits) then (aFxAddInt (aFxShlInt 1 __xal_var_min_45_bits) 1) else 0)

/-- Alien type: (width : Int) -> (next : Int) -> Int -/
def gif_geom_gif_lzw_next_width (__xal_var_width : AVal) (__xal_var_next : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_width) (aGuard (aIn61 __xal_var_next) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_width (AVal.int 3)) then (if aTruth (aFxLt __xal_var_width (AVal.int 12)) then (aFxEq __xal_var_next (aFxShl (AVal.int 1) __xal_var_width)) else AVal.nil) else AVal.nil) then (aFxAdd __xal_var_width (AVal.int 1)) else __xal_var_width))))

@[simp] def gif_geom_gif_lzw_next_width_typed (__xal_var_width : Int) (__xal_var_next : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_width) >= (aFxWrap 3))) && (decide ((aFxWrap __xal_var_width) < (aFxWrap 12)))) && (decide ((aFxWrap __xal_var_next) = (aFxWrap (aFxShlInt 1 __xal_var_width))))) then (aFxAddInt __xal_var_width 1) else __xal_var_width)

/-- Alien type: (pass : Int) -> Int -/
def gif_geom_gif_interlace_start (__xal_var_pass : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pass) (aRet61 (if aTruth (aFxEq __xal_var_pass (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxEq __xal_var_pass (AVal.int 1)) then (AVal.int 4) else (if aTruth (aFxEq __xal_var_pass (AVal.int 2)) then (AVal.int 2) else (AVal.int 1))))))

@[simp] def gif_geom_gif_interlace_start_typed (__xal_var_pass : Int) : Int :=
  (if _h : (aFxWrap __xal_var_pass) = (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_pass) = (aFxWrap 1) then 4 else (if _h : (aFxWrap __xal_var_pass) = (aFxWrap 2) then 2 else 1)))

/-- Alien type: (pass : Int) -> Int -/
def gif_geom_gif_interlace_step (__xal_var_pass : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pass) (aRet61 (if aTruth (let __xal_or := (aFxEq __xal_var_pass (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_pass (AVal.int 1))) then (AVal.int 8) else (if aTruth (aFxEq __xal_var_pass (AVal.int 2)) then (AVal.int 4) else (AVal.int 2)))))

@[simp] def gif_geom_gif_interlace_step_typed (__xal_var_pass : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_pass) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_pass) = (aFxWrap 1)))) then 8 else (if _h : (aFxWrap __xal_var_pass) = (aFxWrap 2) then 4 else 2))

/-- Alien type: (fh : Int) -> (pass : Int) -> Int -/
def gif_geom_gif_interlace_pass_rows (__xal_var_fh : AVal) (__xal_var_pass : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fh) (aGuard (aIn61 __xal_var_pass) (aRet61 (if aTruth (aFxEq __xal_var_pass (AVal.int 0)) then (if aTruth (aFxLe __xal_var_fh (AVal.int 0)) then (AVal.int 0) else (aFxShr (aFxAdd __xal_var_fh (AVal.int 7)) (AVal.int 3))) else (if aTruth (aFxEq __xal_var_pass (AVal.int 1)) then (if aTruth (aFxLe __xal_var_fh (AVal.int 4)) then (AVal.int 0) else (aFxShr (aFxAdd (aFxSub __xal_var_fh (AVal.int 4)) (AVal.int 7)) (AVal.int 3))) else (if aTruth (aFxEq __xal_var_pass (AVal.int 2)) then (if aTruth (aFxLe __xal_var_fh (AVal.int 2)) then (AVal.int 0) else (aFxShr (aFxAdd (aFxSub __xal_var_fh (AVal.int 2)) (AVal.int 3)) (AVal.int 2))) else (if aTruth (aFxLe __xal_var_fh (AVal.int 1)) then (AVal.int 0) else (aFxShr __xal_var_fh (AVal.int 1)))))))))

def gif_geom_gif_interlace_pass_rows_typed (__xal_var_fh : Int) (__xal_var_pass : Int) : Int :=
  (if _h : (aFxWrap __xal_var_pass) = (aFxWrap 0) then (if _h : (aFxWrap __xal_var_fh) <= (aFxWrap 0) then 0 else (aFxShrInt (aFxAddInt __xal_var_fh 7) 3)) else (if _h : (aFxWrap __xal_var_pass) = (aFxWrap 1) then (if _h : (aFxWrap __xal_var_fh) <= (aFxWrap 4) then 0 else (aFxShrInt (aFxAddInt (aFxSubInt __xal_var_fh 4) 7) 3)) else (if _h : (aFxWrap __xal_var_pass) = (aFxWrap 2) then (if _h : (aFxWrap __xal_var_fh) <= (aFxWrap 2) then 0 else (aFxShrInt (aFxAddInt (aFxSubInt __xal_var_fh 2) 3) 2)) else (if _h : (aFxWrap __xal_var_fh) <= (aFxWrap 1) then 0 else (aFxShrInt __xal_var_fh 1)))))

/-- Alien type: (pass : Int) -> (py : Int) -> Int -/
def gif_geom_gif_interlace_dst_y (__xal_var_pass : AVal) (__xal_var_py : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pass) (aGuard (aIn61 __xal_var_py) (aRet61 (aFxAdd (gif_geom_gif_interlace_start __xal_var_pass) (aFxMul __xal_var_py (gif_geom_gif_interlace_step __xal_var_pass))))))

@[simp] def gif_geom_gif_interlace_dst_y_typed (__xal_var_pass : Int) (__xal_var_py : Int) : Int :=
  (aFxAddInt (gif_geom_gif_interlace_start_typed __xal_var_pass) (aFxMulInt __xal_var_py (gif_geom_gif_interlace_step_typed __xal_var_pass)))

/-- Alien type: (flags : Int) -> Int -/
def gif_geom_gif_disposal_from_flags (__xal_var_flags : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_flags) (aRet61 (aFxAnd (aFxShr __xal_var_flags (AVal.int 2)) (AVal.int 7))))

def gif_geom_gif_disposal_from_flags_int (__xal_var_flags : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_flags 2) 7)

@[simp] def gif_geom_gif_disposal_from_flags_typed (__xal_var_flags : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_flags 2) 7)

/-- Alien type: (dib : Int) -> Bool -/
def bmp_geom_bmp_dib_size_ok_p (__xal_var_dib : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dib) (let __xal_or := (aFxEq __xal_var_dib (AVal.int 12)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_dib (AVal.int 40)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_dib (AVal.int 52)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_dib (AVal.int 56)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_dib (AVal.int 108)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_dib (AVal.int 124))))))))

@[simp] def bmp_geom_bmp_dib_size_ok_p_typed (__xal_var_dib : Int) : Bool :=
  ((((((decide ((aFxWrap __xal_var_dib) = (aFxWrap 12))) || (decide ((aFxWrap __xal_var_dib) = (aFxWrap 40)))) || (decide ((aFxWrap __xal_var_dib) = (aFxWrap 52)))) || (decide ((aFxWrap __xal_var_dib) = (aFxWrap 56)))) || (decide ((aFxWrap __xal_var_dib) = (aFxWrap 108)))) || (decide ((aFxWrap __xal_var_dib) = (aFxWrap 124))))

/-- Alien type: (bits : Int) -> (codec : Int) -> (top : Bool) -> Bool -/
def bmp_geom_bmp_supported_p (__xal_var_bits : AVal) (__xal_var_codec : AVal) (__xal_var_top : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_bits) (aGuard (aIn61 __xal_var_codec) (if aTruth (aFxEq __xal_var_codec (AVal.int 0)) then (let __xal_or := (aFxEq __xal_var_bits (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bits (AVal.int 4)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bits (AVal.int 8)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bits (AVal.int 16)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bits (AVal.int 24)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bits (AVal.int 32))))))) else (if aTruth (aFxEq __xal_var_codec (AVal.int 1)) then (if aTruth (aNot __xal_var_top) then (aFxEq __xal_var_bits (AVal.int 8)) else AVal.nil) else (if aTruth (aFxEq __xal_var_codec (AVal.int 2)) then (if aTruth (aNot __xal_var_top) then (aFxEq __xal_var_bits (AVal.int 4)) else AVal.nil) else (if aTruth (let __xal_or := (aFxEq __xal_var_codec (AVal.int 3)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_codec (AVal.int 6))) then (let __xal_or := (aFxEq __xal_var_bits (AVal.int 16)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bits (AVal.int 32))) else AVal.nil))))))

def bmp_geom_bmp_supported_p_typed (__xal_var_bits : Int) (__xal_var_codec : Int) (__xal_var_top : Bool) : Bool :=
  (if _h : (aFxWrap __xal_var_codec) = (aFxWrap 0) then ((((((decide ((aFxWrap __xal_var_bits) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 4)))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 8)))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 16)))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 24)))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 32)))) else (if _h : (aFxWrap __xal_var_codec) = (aFxWrap 1) then ((!__xal_var_top) && (decide ((aFxWrap __xal_var_bits) = (aFxWrap 8)))) else (if _h : (aFxWrap __xal_var_codec) = (aFxWrap 2) then ((!__xal_var_top) && (decide ((aFxWrap __xal_var_bits) = (aFxWrap 4)))) else (if _h : ((decide ((aFxWrap __xal_var_codec) = (aFxWrap 3))) || (decide ((aFxWrap __xal_var_codec) = (aFxWrap 6)))) then ((decide ((aFxWrap __xal_var_bits) = (aFxWrap 16))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 32)))) else false))))

/-- Alien type: (bits : Int) -> (used : Int) -> Int -/
def bmp_geom_bmp_palette_colors (__xal_var_bits : AVal) (__xal_var_used : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_bits) (aGuard (aIn61 __xal_var_used) (aRet61 (if aTruth (aNot (let __xal_or := (aFxEq __xal_var_bits (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bits (AVal.int 4)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bits (AVal.int 8))))) then (AVal.int 0) else (let __xal_var_cap := (aFxShl (AVal.int 1) __xal_var_bits); (if aTruth (aFxLt __xal_var_used (AVal.int 0)) then (AVal.int 0) else (if aTruth (aFxEq __xal_var_used (AVal.int 0)) then __xal_var_cap else (if aTruth (aFxGt __xal_var_used __xal_var_cap) then (AVal.int 0) else __xal_var_used))))))))

@[simp] def bmp_geom_bmp_palette_colors_typed (__xal_var_bits : Int) (__xal_var_used : Int) : Int :=
  (if _h : (!(((decide ((aFxWrap __xal_var_bits) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 4)))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 8))))) then 0 else (let __xal_var_cap := (aFxShlInt 1 __xal_var_bits); (if _h : (aFxWrap __xal_var_used) < (aFxWrap 0) then 0 else (if _h : (aFxWrap __xal_var_used) = (aFxWrap 0) then __xal_var_cap else (if _h : (aFxWrap __xal_var_used) > (aFxWrap __xal_var_cap) then 0 else __xal_var_used)))))

/-- Alien type: (raw_h : Int) -> Int -/
def bmp_geom_bmp_abs_height (__xal_var_raw_45_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_raw_45_h) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_raw_45_h (AVal.int (-2147483647))); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_raw_45_h (AVal.int 2147483647)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_raw_45_h (AVal.int 0)))) then (AVal.int (-1)) else (if aTruth (aFxLt __xal_var_raw_45_h (AVal.int 0)) then (aFxSub (AVal.int 0) __xal_var_raw_45_h) else __xal_var_raw_45_h))))

@[simp] def bmp_geom_bmp_abs_height_typed (__xal_var_raw_45_h : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_raw_45_h) < (aFxWrap (-2147483647)))) || (decide ((aFxWrap __xal_var_raw_45_h) > (aFxWrap 2147483647)))) || (decide ((aFxWrap __xal_var_raw_45_h) = (aFxWrap 0)))) then (-1) else (if _h : (aFxWrap __xal_var_raw_45_h) < (aFxWrap 0) then (aFxSubInt 0 __xal_var_raw_45_h) else __xal_var_raw_45_h))

/-- Alien type: (h : Int) -> (top : Bool) -> (y : Int) -> Int -/
def bmp_geom_bmp_source_row (__xal_var_h : AVal) (__xal_var_top : AVal) (__xal_var_y : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_y) (aRet61 (if aTruth __xal_var_top then __xal_var_y else (aFxSub (aFxSub __xal_var_h (AVal.int 1)) __xal_var_y)))))

@[simp] def bmp_geom_bmp_source_row_typed (__xal_var_h : Int) (__xal_var_top : Bool) (__xal_var_y : Int) : Int :=
  (if _h : __xal_var_top then __xal_var_y else (aFxSubInt (aFxSubInt __xal_var_h 1) __xal_var_y))

/-- Alien type: (w : Int) -> (bits : Int) -> Int -/
def bmp_geom_bmp_row_stride (__xal_var_w : AVal) (__xal_var_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_bits) (aRet61 (if aTruth (let __xal_or := (aFxLt __xal_var_w (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_w (AVal.int 65535)); if aTruth __xal_or then __xal_or else (aNot (let __xal_or := (aFxEq __xal_var_bits (AVal.int 1)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bits (AVal.int 4)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bits (AVal.int 8)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bits (AVal.int 16)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_bits (AVal.int 24)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bits (AVal.int 32)))))))))) then (AVal.int (-1)) else (aFxShl (aFxShr (aFxAdd (aFxMul __xal_var_bits __xal_var_w) (AVal.int 31)) (AVal.int 5)) (AVal.int 2))))))

def bmp_geom_bmp_row_stride_typed (__xal_var_w : Int) (__xal_var_bits : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_w) < (aFxWrap 1))) || (decide ((aFxWrap __xal_var_w) > (aFxWrap 65535)))) || (!((((((decide ((aFxWrap __xal_var_bits) = (aFxWrap 1))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 4)))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 8)))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 16)))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 24)))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 32)))))) then (-1) else (aFxShlInt (aFxShrInt (aFxAddInt (aFxMulInt __xal_var_bits __xal_var_w) 31) 5) 2))

/-- Alien type: (off : Int) -> (stop : Int) -> (end_v : Int) -> (w : Int) -> (h : Int) -> (bits : Int) -> Bool -/
def bmp_geom_bmp_pixel_span_ok_p (__xal_var_off : AVal) (__xal_var_stop : AVal) (__xal_var_end : AVal) (__xal_var_w : AVal) (__xal_var_h : AVal) (__xal_var_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_stop) (aGuard (aIn61 __xal_var_end) (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (aGuard (aIn61 __xal_var_bits) (let __xal_var_stride := (bmp_geom_bmp_row_stride __xal_var_w __xal_var_bits); (if aTruth (aFxGe __xal_var_off (AVal.int 0)) then (if aTruth (aFxLe __xal_var_off __xal_var_stop) then (if aTruth (aFxLe __xal_var_stop __xal_var_end) then (if aTruth (aFxGe __xal_var_h (AVal.int 1)) then (if aTruth (aFxLe __xal_var_h (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_stride (AVal.int 4)) then (aFxLe __xal_var_stride (aFxDiv (aFxSub __xal_var_stop __xal_var_off) __xal_var_h)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))))

/-- Alien type: (mask : Int) -> Int -/
def bmp_geom_bmp_ctz32 (__xal_var_mask : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mask) (aRet61 (if aTruth (aFxLe __xal_var_mask (AVal.int 0)) then (AVal.int 0) else (let __xal_var_n0 := (if aTruth (aFxEq (aFxAnd __xal_var_mask (AVal.int 65535)) (AVal.int 0)) then (AVal.int 16) else (AVal.int 0)); (let __xal_var_x0 := (aFxShr __xal_var_mask __xal_var_n0); (let __xal_var_n1 := (if aTruth (aFxEq (aFxAnd __xal_var_x0 (AVal.int 255)) (AVal.int 0)) then (aFxAdd __xal_var_n0 (AVal.int 8)) else __xal_var_n0); (let __xal_var_x1 := (if aTruth (aFxEq (aFxAnd __xal_var_x0 (AVal.int 255)) (AVal.int 0)) then (aFxShr __xal_var_x0 (AVal.int 8)) else __xal_var_x0); (let __xal_var_n2 := (if aTruth (aFxEq (aFxAnd __xal_var_x1 (AVal.int 15)) (AVal.int 0)) then (aFxAdd __xal_var_n1 (AVal.int 4)) else __xal_var_n1); (let __xal_var_x2 := (if aTruth (aFxEq (aFxAnd __xal_var_x1 (AVal.int 15)) (AVal.int 0)) then (aFxShr __xal_var_x1 (AVal.int 4)) else __xal_var_x1); (let __xal_var_n3 := (if aTruth (aFxEq (aFxAnd __xal_var_x2 (AVal.int 3)) (AVal.int 0)) then (aFxAdd __xal_var_n2 (AVal.int 2)) else __xal_var_n2); (let __xal_var_x3 := (if aTruth (aFxEq (aFxAnd __xal_var_x2 (AVal.int 3)) (AVal.int 0)) then (aFxShr __xal_var_x2 (AVal.int 2)) else __xal_var_x2); (if aTruth (aFxEq (aFxAnd __xal_var_x3 (AVal.int 1)) (AVal.int 0)) then (aFxAdd __xal_var_n3 (AVal.int 1)) else __xal_var_n3))))))))))))

def bmp_geom_bmp_ctz32_int (__xal_var_mask : Int) : Int :=
  (if (aFxWrap __xal_var_mask) <= (aFxWrap 0) then 0 else (let __xal_var_n0 := (if (aFxWrap (aFxAndInt __xal_var_mask 65535)) = (aFxWrap 0) then 16 else 0); (let __xal_var_x0 := (aFxShrInt __xal_var_mask __xal_var_n0); (let __xal_var_n1 := (if (aFxWrap (aFxAndInt __xal_var_x0 255)) = (aFxWrap 0) then (aFxAddInt __xal_var_n0 8) else __xal_var_n0); (let __xal_var_x1 := (if (aFxWrap (aFxAndInt __xal_var_x0 255)) = (aFxWrap 0) then (aFxShrInt __xal_var_x0 8) else __xal_var_x0); (let __xal_var_n2 := (if (aFxWrap (aFxAndInt __xal_var_x1 15)) = (aFxWrap 0) then (aFxAddInt __xal_var_n1 4) else __xal_var_n1); (let __xal_var_x2 := (if (aFxWrap (aFxAndInt __xal_var_x1 15)) = (aFxWrap 0) then (aFxShrInt __xal_var_x1 4) else __xal_var_x1); (let __xal_var_n3 := (if (aFxWrap (aFxAndInt __xal_var_x2 3)) = (aFxWrap 0) then (aFxAddInt __xal_var_n2 2) else __xal_var_n2); (let __xal_var_x3 := (if (aFxWrap (aFxAndInt __xal_var_x2 3)) = (aFxWrap 0) then (aFxShrInt __xal_var_x2 2) else __xal_var_x2); (if (aFxWrap (aFxAndInt __xal_var_x3 1)) = (aFxWrap 0) then (aFxAddInt __xal_var_n3 1) else __xal_var_n3))))))))))

def bmp_geom_bmp_ctz32_typed (__xal_var_mask : Int) : Int :=
  (if _h : (aFxWrap __xal_var_mask) <= (aFxWrap 0) then 0 else (let __xal_var_n0 := (if _h : (aFxWrap (aFxAndInt __xal_var_mask 65535)) = (aFxWrap 0) then 16 else 0); (let __xal_var_x0 := (aFxShrInt __xal_var_mask __xal_var_n0); (let __xal_var_n1 := (if _h : (aFxWrap (aFxAndInt __xal_var_x0 255)) = (aFxWrap 0) then (aFxAddInt __xal_var_n0 8) else __xal_var_n0); (let __xal_var_x1 := (if _h : (aFxWrap (aFxAndInt __xal_var_x0 255)) = (aFxWrap 0) then (aFxShrInt __xal_var_x0 8) else __xal_var_x0); (let __xal_var_n2 := (if _h : (aFxWrap (aFxAndInt __xal_var_x1 15)) = (aFxWrap 0) then (aFxAddInt __xal_var_n1 4) else __xal_var_n1); (let __xal_var_x2 := (if _h : (aFxWrap (aFxAndInt __xal_var_x1 15)) = (aFxWrap 0) then (aFxShrInt __xal_var_x1 4) else __xal_var_x1); (let __xal_var_n3 := (if _h : (aFxWrap (aFxAndInt __xal_var_x2 3)) = (aFxWrap 0) then (aFxAddInt __xal_var_n2 2) else __xal_var_n2); (let __xal_var_x3 := (if _h : (aFxWrap (aFxAndInt __xal_var_x2 3)) = (aFxWrap 0) then (aFxShrInt __xal_var_x2 2) else __xal_var_x2); (if _h : (aFxWrap (aFxAndInt __xal_var_x3 1)) = (aFxWrap 0) then (aFxAddInt __xal_var_n3 1) else __xal_var_n3))))))))))

/-- Alien type: (mask : Int) -> (bits : Int) -> Int -/
def bmp_geom_bmp_mask_max (__xal_var_mask : AVal) (__xal_var_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_mask) (aGuard (aIn61 __xal_var_bits) (aRet61 (if aTruth (aNot (let __xal_or := (aFxEq __xal_var_bits (AVal.int 16)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_bits (AVal.int 32)))) then (AVal.int 0) else (if aTruth (let __xal_or := (aFxLe __xal_var_mask (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGe __xal_var_mask (aFxShl (AVal.int 1) __xal_var_bits))) then (AVal.int 0) else (let __xal_var_sh := (bmp_geom_bmp_ctz32 __xal_var_mask); (let __xal_var_v := (aFxShr __xal_var_mask __xal_var_sh); (if aTruth (aFxEq (aFxAnd __xal_var_v (aFxAdd __xal_var_v (AVal.int 1))) (AVal.int 0)) then __xal_var_v else (AVal.int 0)))))))))

def bmp_geom_bmp_mask_max_typed (__xal_var_mask : Int) (__xal_var_bits : Int) : Int :=
  (if _h : (!((decide ((aFxWrap __xal_var_bits) = (aFxWrap 16))) || (decide ((aFxWrap __xal_var_bits) = (aFxWrap 32))))) then 0 else (if _h : ((decide ((aFxWrap __xal_var_mask) <= (aFxWrap 0))) || (decide ((aFxWrap __xal_var_mask) >= (aFxWrap (aFxShlInt 1 __xal_var_bits))))) then 0 else (let __xal_var_sh := (bmp_geom_bmp_ctz32_typed __xal_var_mask); (let __xal_var_v := (aFxShrInt __xal_var_mask __xal_var_sh); (if _h : (aFxWrap (aFxAndInt __xal_var_v (aFxAddInt __xal_var_v 1))) = (aFxWrap 0) then __xal_var_v else 0)))))

/-- Alien type: (r : Int) -> (g : Int) -> (b : Int) -> (a : Int) -> (bits : Int) -> Bool -/
def bmp_geom_bmp_masks_ok_p (__xal_var_r : AVal) (__xal_var_g : AVal) (__xal_var_b : AVal) (__xal_var_a : AVal) (__xal_var_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_g) (aGuard (aIn61 __xal_var_b) (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_bits) (if aTruth (aFxGt (bmp_geom_bmp_mask_max __xal_var_r __xal_var_bits) (AVal.int 0)) then (if aTruth (aFxGt (bmp_geom_bmp_mask_max __xal_var_g __xal_var_bits) (AVal.int 0)) then (if aTruth (aFxGt (bmp_geom_bmp_mask_max __xal_var_b __xal_var_bits) (AVal.int 0)) then (if aTruth (let __xal_or := (aFxEq __xal_var_a (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt (bmp_geom_bmp_mask_max __xal_var_a __xal_var_bits) (AVal.int 0))) then (if aTruth (aFxEq (aFxAnd __xal_var_r __xal_var_g) (AVal.int 0)) then (if aTruth (aFxEq (aFxAnd (aFxOr __xal_var_r __xal_var_g) __xal_var_b) (AVal.int 0)) then (aFxEq (aFxAnd (aFxOr (aFxOr __xal_var_r __xal_var_g) __xal_var_b) __xal_var_a) (AVal.int 0)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

def bmp_geom_bmp_masks_ok_p_typed (__xal_var_r : Int) (__xal_var_g : Int) (__xal_var_b : Int) (__xal_var_a : Int) (__xal_var_bits : Int) : Bool :=
  (if _h : (aFxWrap (bmp_geom_bmp_mask_max_typed __xal_var_r __xal_var_bits)) > (aFxWrap 0) then (if _h : (aFxWrap (bmp_geom_bmp_mask_max_typed __xal_var_g __xal_var_bits)) > (aFxWrap 0) then (if _h : (aFxWrap (bmp_geom_bmp_mask_max_typed __xal_var_b __xal_var_bits)) > (aFxWrap 0) then (if _h : (if _h : (aFxWrap __xal_var_a) = (aFxWrap 0) then true else (decide ((aFxWrap (bmp_geom_bmp_mask_max_typed __xal_var_a __xal_var_bits)) > (aFxWrap 0)))) then (if _h : (aFxWrap (aFxAndInt __xal_var_r __xal_var_g)) = (aFxWrap 0) then (if _h : (aFxWrap (aFxAndInt (aFxOrInt __xal_var_r __xal_var_g) __xal_var_b)) = (aFxWrap 0) then (decide ((aFxWrap (aFxAndInt (aFxOrInt (aFxOrInt __xal_var_r __xal_var_g) __xal_var_b) __xal_var_a)) = (aFxWrap 0))) else false) else false) else false) else false) else false) else false)

/-- Alien type: (v : Int) -> (max_val : Int) -> (default_val : Int) -> Int -/
def bmp_geom_bmp_scale_channel (__xal_var_v : AVal) (__xal_var_max_45_val : AVal) (__xal_var_default_45_val : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_max_45_val) (aGuard (aIn61 __xal_var_default_45_val) (aRet61 (if aTruth (aFxLe __xal_var_max_45_val (AVal.int 0)) then __xal_var_default_45_val else (if aTruth (aFxEq __xal_var_max_45_val (AVal.int 255)) then __xal_var_v else (aFxDiv (aFxAdd (aFxMul __xal_var_v (AVal.int 255)) (aFxShr __xal_var_max_45_val (AVal.int 1))) __xal_var_max_45_val)))))))

@[simp] def bmp_geom_bmp_scale_channel_typed (__xal_var_v : Int) (__xal_var_max_45_val : Int) (__xal_var_default_45_val : Int) : Int :=
  (if _h : (aFxWrap __xal_var_max_45_val) <= (aFxWrap 0) then __xal_var_default_45_val else (if _h : (aFxWrap __xal_var_max_45_val) = (aFxWrap 255) then __xal_var_v else (aFxDivInt (aFxAddInt (aFxMulInt __xal_var_v 255) (aFxShrInt __xal_var_max_45_val 1)) __xal_var_max_45_val)))

/-- Alien type: (x : Int) -> (y : Int) -> (n : Int) -> (w : Int) -> (h : Int) -> Bool -/
def bmp_geom_bmp_rle_run_ok_p (__xal_var_x : AVal) (__xal_var_y : AVal) (__xal_var_n : AVal) (__xal_var_w : AVal) (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_n) (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (if aTruth (aFxGe __xal_var_w (AVal.int 1)) then (if aTruth (aFxLe __xal_var_w (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_h (AVal.int 1)) then (if aTruth (aFxLe __xal_var_h (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_x (AVal.int 0)) then (if aTruth (aFxLe __xal_var_x __xal_var_w) then (if aTruth (aFxGe __xal_var_y (AVal.int 0)) then (if aTruth (aFxLt __xal_var_y __xal_var_h) then (if aTruth (aFxGe __xal_var_n (AVal.int 1)) then (aFxLe __xal_var_n (aFxSub __xal_var_w __xal_var_x)) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))))

def bmp_geom_bmp_rle_run_ok_p_typed (__xal_var_x : Int) (__xal_var_y : Int) (__xal_var_n : Int) (__xal_var_w : Int) (__xal_var_h : Int) : Bool :=
  ((((((((((decide ((aFxWrap __xal_var_w) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_w) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_h) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_h) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_x) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_x) <= (aFxWrap __xal_var_w)))) && (decide ((aFxWrap __xal_var_y) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_y) < (aFxWrap __xal_var_h)))) && (decide ((aFxWrap __xal_var_n) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_n) <= (aFxWrap (aFxSubInt __xal_var_w __xal_var_x)))))

/-- Alien type: (x : Int) -> (y : Int) -> (dx : Int) -> (dy : Int) -> (w : Int) -> (h : Int) -> Bool -/
def bmp_geom_bmp_rle_delta_ok_p (__xal_var_x : AVal) (__xal_var_y : AVal) (__xal_var_dx : AVal) (__xal_var_dy : AVal) (__xal_var_w : AVal) (__xal_var_h : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_dx) (aGuard (aIn61 __xal_var_dy) (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_h) (if aTruth (aFxGe __xal_var_w (AVal.int 1)) then (if aTruth (aFxLe __xal_var_w (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_h (AVal.int 1)) then (if aTruth (aFxLe __xal_var_h (AVal.int 65535)) then (if aTruth (aFxGe __xal_var_x (AVal.int 0)) then (if aTruth (aFxLe __xal_var_x __xal_var_w) then (if aTruth (aFxGe __xal_var_y (AVal.int 0)) then (if aTruth (aFxLt __xal_var_y __xal_var_h) then (if aTruth (aFxGe __xal_var_dx (AVal.int 0)) then (if aTruth (aFxLe __xal_var_dx (AVal.int 255)) then (if aTruth (aFxGe __xal_var_dy (AVal.int 0)) then (if aTruth (aFxLe __xal_var_dy (AVal.int 255)) then (if aTruth (aFxLe (aFxAdd __xal_var_x __xal_var_dx) __xal_var_w) then (aFxLt (aFxAdd __xal_var_y __xal_var_dy) __xal_var_h) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))

def bmp_geom_bmp_rle_delta_ok_p_typed (__xal_var_x : Int) (__xal_var_y : Int) (__xal_var_dx : Int) (__xal_var_dy : Int) (__xal_var_w : Int) (__xal_var_h : Int) : Bool :=
  ((((((((((((((decide ((aFxWrap __xal_var_w) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_w) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_h) >= (aFxWrap 1)))) && (decide ((aFxWrap __xal_var_h) <= (aFxWrap 65535)))) && (decide ((aFxWrap __xal_var_x) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_x) <= (aFxWrap __xal_var_w)))) && (decide ((aFxWrap __xal_var_y) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_y) < (aFxWrap __xal_var_h)))) && (decide ((aFxWrap __xal_var_dx) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_dx) <= (aFxWrap 255)))) && (decide ((aFxWrap __xal_var_dy) >= (aFxWrap 0)))) && (decide ((aFxWrap __xal_var_dy) <= (aFxWrap 255)))) && (decide ((aFxWrap (aFxAddInt __xal_var_x __xal_var_dx)) <= (aFxWrap __xal_var_w)))) && (decide ((aFxWrap (aFxAddInt __xal_var_y __xal_var_dy)) < (aFxWrap __xal_var_h))))

/-- Alien type: (pos : Int) -> (payload : Int) -> Int -/
def webp_riff_geom_riff_chunk_next (__xal_var_pos : AVal) (__xal_var_payload : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pos) (aGuard (aIn61 __xal_var_payload) (aRet61 (aFxAdd (aFxAdd __xal_var_pos (AVal.int 8)) (aFxAdd __xal_var_payload (aFxAnd __xal_var_payload (AVal.int 1)))))))

def webp_riff_geom_riff_chunk_next_int (__xal_var_pos : Int) (__xal_var_payload : Int) : Int :=
  (aFxAddInt (aFxAddInt __xal_var_pos 8) (aFxAddInt __xal_var_payload (aFxAndInt __xal_var_payload 1)))

@[simp] def webp_riff_geom_riff_chunk_next_typed (__xal_var_pos : Int) (__xal_var_payload : Int) : Int :=
  (aFxAddInt (aFxAddInt __xal_var_pos 8) (aFxAddInt __xal_var_payload (aFxAndInt __xal_var_payload 1)))

/-- Alien type: (pos : Int) -> (payload : Int) -> (riff_end : Int) -> Bool -/
def webp_riff_geom_riff_chunk_step_ok_p (__xal_var_pos : AVal) (__xal_var_payload : AVal) (__xal_var_riff_45_end : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pos) (aGuard (aIn61 __xal_var_payload) (aGuard (aIn61 __xal_var_riff_45_end) (if aTruth (aFxGe __xal_var_pos (AVal.int 0)) then (if aTruth (aFxGe __xal_var_payload (AVal.int 0)) then (if aTruth (aFxLe __xal_var_payload (AVal.int 2147483647)) then (if aTruth (aFxGe __xal_var_riff_45_end (AVal.int 0)) then (if aTruth (aFxLe __xal_var_riff_45_end (AVal.int 4294967295)) then (if aTruth (aFxLe __xal_var_pos __xal_var_riff_45_end) then (aFxLe (webp_riff_geom_riff_chunk_next __xal_var_pos __xal_var_payload) __xal_var_riff_45_end) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil))))

def webp_riff_geom_riff_chunk_step_ok_p_typed (__xal_var_pos : Int) (__xal_var_payload : Int) (__xal_var_riff_45_end : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_pos) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_payload) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_payload) <= (aFxWrap 2147483647) then (if _h : (aFxWrap __xal_var_riff_45_end) >= (aFxWrap 0) then (if _h : (aFxWrap __xal_var_riff_45_end) <= (aFxWrap 4294967295) then (if _h : (aFxWrap __xal_var_pos) <= (aFxWrap __xal_var_riff_45_end) then (decide ((aFxWrap (webp_riff_geom_riff_chunk_next_typed __xal_var_pos __xal_var_payload)) <= (aFxWrap __xal_var_riff_45_end))) else false) else false) else false) else false) else false) else false)

/-- Alien type: (raw_w_minus1 : Int) -> (raw_h_minus1 : Int) -> (max_w : Int) -> (max_h : Int) -> (max_px : Int) -> (max_bytes : Int) -> Bool -/
def webp_riff_geom_vp8x_canvas_ok_p (__xal_var_raw_45_w_45_minus1 : AVal) (__xal_var_raw_45_h_45_minus1 : AVal) (__xal_var_max_45_w : AVal) (__xal_var_max_45_h : AVal) (__xal_var_max_45_px : AVal) (__xal_var_max_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_raw_45_w_45_minus1) (aGuard (aIn61 __xal_var_raw_45_h_45_minus1) (aGuard (aIn61 __xal_var_max_45_w) (aGuard (aIn61 __xal_var_max_45_h) (aGuard (aIn61 __xal_var_max_45_px) (aGuard (aIn61 __xal_var_max_45_bytes) (if aTruth (let __xal_or := (aFxLt __xal_var_raw_45_w_45_minus1 (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_raw_45_w_45_minus1 (AVal.int 16777215)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_raw_45_h_45_minus1 (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_raw_45_h_45_minus1 (AVal.int 16777215))))) then AVal.nil else (let __xal_var_cw := (aFxAdd __xal_var_raw_45_w_45_minus1 (AVal.int 1)); (let __xal_var_ch := (aFxAdd __xal_var_raw_45_h_45_minus1 (AVal.int 1)); (let __xal_var_px := (aFxMul __xal_var_cw __xal_var_ch); (if aTruth (aFxLe __xal_var_cw __xal_var_max_45_w) then (if aTruth (aFxLe __xal_var_ch __xal_var_max_45_h) then (if aTruth (aFxLe __xal_var_px (AVal.int 4294967295)) then (if aTruth (aFxLe __xal_var_px __xal_var_max_45_px) then (aFxLe (aFxMul __xal_var_px (AVal.int 4)) __xal_var_max_45_bytes) else AVal.nil) else AVal.nil) else AVal.nil) else AVal.nil)))))))))))

def webp_riff_geom_vp8x_canvas_ok_p_typed (__xal_var_raw_45_w_45_minus1 : Int) (__xal_var_raw_45_h_45_minus1 : Int) (__xal_var_max_45_w : Int) (__xal_var_max_45_h : Int) (__xal_var_max_45_px : Int) (__xal_var_max_45_bytes : Int) : Bool :=
  (if _h : ((((decide ((aFxWrap __xal_var_raw_45_w_45_minus1) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_raw_45_w_45_minus1) > (aFxWrap 16777215)))) || (decide ((aFxWrap __xal_var_raw_45_h_45_minus1) < (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_raw_45_h_45_minus1) > (aFxWrap 16777215)))) then false else (let __xal_var_cw := (aFxAddInt __xal_var_raw_45_w_45_minus1 1); (let __xal_var_ch := (aFxAddInt __xal_var_raw_45_h_45_minus1 1); (let __xal_var_px := (aFxMulInt __xal_var_cw __xal_var_ch); (((((decide ((aFxWrap __xal_var_cw) <= (aFxWrap __xal_var_max_45_w))) && (decide ((aFxWrap __xal_var_ch) <= (aFxWrap __xal_var_max_45_h)))) && (decide ((aFxWrap __xal_var_px) <= (aFxWrap 4294967295)))) && (decide ((aFxWrap __xal_var_px) <= (aFxWrap __xal_var_max_45_px)))) && (decide ((aFxWrap (aFxMulInt __xal_var_px 4)) <= (aFxWrap __xal_var_max_45_bytes))))))))

/-- Alien type: (payload : Int) -> (anmf_cnt : Int) -> (max_frames : Int) -> Bool -/
def webp_riff_geom_anmf_chunk_ok_p (__xal_var_payload : AVal) (__xal_var_anmf_45_cnt : AVal) (__xal_var_max_45_frames : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_payload) (aGuard (aIn61 __xal_var_anmf_45_cnt) (aGuard (aIn61 __xal_var_max_45_frames) (if aTruth (aFxGe __xal_var_payload (AVal.int 16)) then (if aTruth (aFxLe __xal_var_payload (AVal.int 2147483647)) then (if aTruth (aFxGe __xal_var_anmf_45_cnt (AVal.int 0)) then (let __xal_or := (aFxLt __xal_var_max_45_frames (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_anmf_45_cnt __xal_var_max_45_frames)) else AVal.nil) else AVal.nil) else AVal.nil))))

@[simp] def webp_riff_geom_anmf_chunk_ok_p_typed (__xal_var_payload : Int) (__xal_var_anmf_45_cnt : Int) (__xal_var_max_45_frames : Int) : Bool :=
  ((((decide ((aFxWrap __xal_var_payload) >= (aFxWrap 16))) && (decide ((aFxWrap __xal_var_payload) <= (aFxWrap 2147483647)))) && (decide ((aFxWrap __xal_var_anmf_45_cnt) >= (aFxWrap 0)))) && ((decide ((aFxWrap __xal_var_max_45_frames) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_anmf_45_cnt) < (aFxWrap __xal_var_max_45_frames)))))

/-- Alien type: (raw_w : Int) -> (raw_h : Int) -> (max_w : Int) -> (max_h : Int) -> (max_px : Int) -> (max_bytes : Int) -> Bool -/
def webp_lossless_geom_vp8l_dims_ok_p (__xal_var_raw_45_w : AVal) (__xal_var_raw_45_h : AVal) (__xal_var_max_45_w : AVal) (__xal_var_max_45_h : AVal) (__xal_var_max_45_px : AVal) (__xal_var_max_45_bytes : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_raw_45_w) (aGuard (aIn61 __xal_var_raw_45_h) (aGuard (aIn61 __xal_var_max_45_w) (aGuard (aIn61 __xal_var_max_45_h) (aGuard (aIn61 __xal_var_max_45_px) (aGuard (aIn61 __xal_var_max_45_bytes) (if aTruth (let __xal_or := (aFxLt __xal_var_raw_45_w (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_raw_45_w (AVal.int 16383)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_raw_45_h (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_raw_45_h (AVal.int 16383))))) then AVal.nil else (let __xal_var_w := (aFxAdd __xal_var_raw_45_w (AVal.int 1)); (let __xal_var_h := (aFxAdd __xal_var_raw_45_h (AVal.int 1)); (let __xal_var_px := (aFxMul __xal_var_w __xal_var_h); (if aTruth (aFxLe __xal_var_w __xal_var_max_45_w) then (if aTruth (aFxLe __xal_var_h __xal_var_max_45_h) then (if aTruth (aFxLe __xal_var_px __xal_var_max_45_px) then (aFxLe (aFxMul __xal_var_px (AVal.int 4)) __xal_var_max_45_bytes) else AVal.nil) else AVal.nil) else AVal.nil)))))))))))

def webp_lossless_geom_vp8l_dims_ok_p_typed (__xal_var_raw_45_w : Int) (__xal_var_raw_45_h : Int) (__xal_var_max_45_w : Int) (__xal_var_max_45_h : Int) (__xal_var_max_45_px : Int) (__xal_var_max_45_bytes : Int) : Bool :=
  (if _h : ((((decide ((aFxWrap __xal_var_raw_45_w) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_raw_45_w) > (aFxWrap 16383)))) || (decide ((aFxWrap __xal_var_raw_45_h) < (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_raw_45_h) > (aFxWrap 16383)))) then false else (let __xal_var_w := (aFxAddInt __xal_var_raw_45_w 1); (let __xal_var_h := (aFxAddInt __xal_var_raw_45_h 1); (let __xal_var_px := (aFxMulInt __xal_var_w __xal_var_h); ((((decide ((aFxWrap __xal_var_w) <= (aFxWrap __xal_var_max_45_w))) && (decide ((aFxWrap __xal_var_h) <= (aFxWrap __xal_var_max_45_h)))) && (decide ((aFxWrap __xal_var_px) <= (aFxWrap __xal_var_max_45_px)))) && (decide ((aFxWrap (aFxMulInt __xal_var_px 4)) <= (aFxWrap __xal_var_max_45_bytes))))))))

/-- Alien type: (dim : Int) -> (bits : Int) -> Int -/
def webp_lossless_geom_vp8l_subsample_size (__xal_var_dim : AVal) (__xal_var_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dim) (aGuard (aIn61 __xal_var_bits) (aRet61 (if aTruth (let __xal_or := (aFxLe __xal_var_dim (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_bits (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_bits (AVal.int 15)))) then (AVal.int 0) else (aFxAdd (aFxShr (aFxSub __xal_var_dim (AVal.int 1)) __xal_var_bits) (AVal.int 1))))))

@[simp] def webp_lossless_geom_vp8l_subsample_size_typed (__xal_var_dim : Int) (__xal_var_bits : Int) : Int :=
  (if _h : (((decide ((aFxWrap __xal_var_dim) <= (aFxWrap 0))) || (decide ((aFxWrap __xal_var_bits) < (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_bits) > (aFxWrap 15)))) then 0 else (aFxAddInt (aFxShrInt (aFxSubInt __xal_var_dim 1) __xal_var_bits) 1))

/-- Alien type: (x : Int) -> (y : Int) -> (bits : Int) -> (tw : Int) -> Int -/
def webp_lossless_geom_vp8l_tile_index (__xal_var_x : AVal) (__xal_var_y : AVal) (__xal_var_bits : AVal) (__xal_var_tw : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_bits) (aGuard (aIn61 __xal_var_tw) (aRet61 (aFxAdd (aFxMul (aFxShr __xal_var_y __xal_var_bits) __xal_var_tw) (aFxShr __xal_var_x __xal_var_bits)))))))

def webp_lossless_geom_vp8l_tile_index_int (__xal_var_x : Int) (__xal_var_y : Int) (__xal_var_bits : Int) (__xal_var_tw : Int) : Int :=
  (aFxAddInt (aFxMulInt (aFxShrInt __xal_var_y __xal_var_bits) __xal_var_tw) (aFxShrInt __xal_var_x __xal_var_bits))

@[simp] def webp_lossless_geom_vp8l_tile_index_typed (__xal_var_x : Int) (__xal_var_y : Int) (__xal_var_bits : Int) (__xal_var_tw : Int) : Int :=
  (aFxAddInt (aFxMulInt (aFxShrInt __xal_var_y __xal_var_bits) __xal_var_tw) (aFxShrInt __xal_var_x __xal_var_bits))

/-- Alien type: (bits : Int) -> Bool -/
def webp_lossless_geom_vp8l_color_cache_bits_ok_p (__xal_var_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_bits) (if aTruth (aFxGe __xal_var_bits (AVal.int 1)) then (aFxLe __xal_var_bits (AVal.int 11)) else AVal.nil))

@[simp] def webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed (__xal_var_bits : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_bits) >= (aFxWrap 1))) && (decide ((aFxWrap __xal_var_bits) <= (aFxWrap 11))))

/-- Alien type: (bits : Int) -> Int -/
def webp_lossless_geom_vp8l_color_cache_size (__xal_var_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_bits) (aRet61 (if aTruth (webp_lossless_geom_vp8l_color_cache_bits_ok_p __xal_var_bits) then (aFxShl (AVal.int 1) __xal_var_bits) else (AVal.int 0))))

@[simp] def webp_lossless_geom_vp8l_color_cache_size_typed (__xal_var_bits : Int) : Int :=
  (if _h : (webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed __xal_var_bits) then (aFxShlInt 1 __xal_var_bits) else 0)

/-- Alien type: (argb : Int) -> (bits : Int) -> Int -/
def webp_lossless_geom_vp8l_color_cache_hash (__xal_var_argb : AVal) (__xal_var_bits : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_argb) (aGuard (aIn61 __xal_var_bits) (aRet61 (if aTruth (aNot (webp_lossless_geom_vp8l_color_cache_bits_ok_p __xal_var_bits)) then (AVal.int 0) else (let __xal_var_lo := (aFxMul (aFxAnd __xal_var_argb (AVal.int 65535)) (AVal.int 506832829)); (let __xal_var_hi := (aFxShl (aFxAnd (aFxMul (aFxAnd (aFxShr __xal_var_argb (AVal.int 16)) (AVal.int 65535)) (AVal.int 506832829)) (AVal.int 65535)) (AVal.int 16)); (aFxShr (aFxAnd (aFxAdd __xal_var_lo __xal_var_hi) (AVal.int 4294967295)) (aFxSub (AVal.int 32) __xal_var_bits))))))))

@[simp] def webp_lossless_geom_vp8l_color_cache_hash_typed (__xal_var_argb : Int) (__xal_var_bits : Int) : Int :=
  (if _h : (!(webp_lossless_geom_vp8l_color_cache_bits_ok_p_typed __xal_var_bits)) then 0 else (let __xal_var_lo := (aFxMulInt (aFxAndInt __xal_var_argb 65535) 506832829); (let __xal_var_hi := (aFxShlInt (aFxAndInt (aFxMulInt (aFxAndInt (aFxShrInt __xal_var_argb 16) 65535) 506832829) 65535) 16); (aFxShrInt (aFxAndInt (aFxAddInt __xal_var_lo __xal_var_hi) 4294967295) (aFxSubInt 32 __xal_var_bits)))))

/-- Alien type: (raw_n : Int) -> Bool -/
def webp_lossless_geom_vp8l_palette_size_ok_p (__xal_var_raw_45_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_raw_45_n) (if aTruth (aFxGe __xal_var_raw_45_n (AVal.int 0)) then (aFxLe __xal_var_raw_45_n (AVal.int 255)) else AVal.nil))

@[simp] def webp_lossless_geom_vp8l_palette_size_ok_p_typed (__xal_var_raw_45_n : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_raw_45_n) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_raw_45_n) <= (aFxWrap 255))))

/-- Alien type: (n : Int) -> Int -/
def webp_lossless_geom_vp8l_palette_xbits (__xal_var_n : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_n) (aRet61 (if aTruth (aFxLe __xal_var_n (AVal.int 2)) then (AVal.int 3) else (if aTruth (aFxLe __xal_var_n (AVal.int 4)) then (AVal.int 2) else (if aTruth (aFxLe __xal_var_n (AVal.int 16)) then (AVal.int 1) else (AVal.int 0))))))

@[simp] def webp_lossless_geom_vp8l_palette_xbits_typed (__xal_var_n : Int) : Int :=
  (if _h : (aFxWrap __xal_var_n) <= (aFxWrap 2) then 3 else (if _h : (aFxWrap __xal_var_n) <= (aFxWrap 4) then 2 else (if _h : (aFxWrap __xal_var_n) <= (aFxWrap 16) then 1 else 0)))

/-- Alien type: (code_len : Int) -> Bool -/
def webp_lossless_geom_vp8l_huff_len_ok_p (__xal_var_code_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_code_45_len) (if aTruth (aFxGe __xal_var_code_45_len (AVal.int 0)) then (aFxLe __xal_var_code_45_len (AVal.int 15)) else AVal.nil))

@[simp] def webp_lossless_geom_vp8l_huff_len_ok_p_typed (__xal_var_code_45_len : Int) : Bool :=
  ((decide ((aFxWrap __xal_var_code_45_len) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_code_45_len) <= (aFxWrap 15))))

end MediaExtracted
