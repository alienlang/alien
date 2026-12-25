-- Mechanically extracted from pure Alien by alien-lean (Lean 4 Init only)
import AlienPrelude

namespace BrowserRenderMathExtracted

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false

open AlienPrelude
variable [AValModel]

/-- Alien type: (iv : Int) -> (fv : Int) -> (neg : Bool) -> (ovf : Bool) -> (pos : Int) -> Int -/
def browser_render_math_pn17_pack (__xal_var_iv : AVal) (__xal_var_fv : AVal) (__xal_var_neg : AVal) (__xal_var_ovf : AVal) (__xal_var_pos : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_iv) (aGuard (aIn61 __xal_var_fv) (aGuard (aIn61 __xal_var_pos) (aRet61 (aFxOr __xal_var_pos (aFxOr (if aTruth __xal_var_ovf then (AVal.int 1024) else (AVal.int 0)) (aFxOr (if aTruth __xal_var_neg then (AVal.int 2048) else (AVal.int 0)) (aFxOr (aFxShl __xal_var_fv (AVal.int 12)) (aFxShl __xal_var_iv (AVal.int 29))))))))))

@[simp] def browser_render_math_pn17_pack_typed (__xal_var_iv : Int) (__xal_var_fv : Int) (__xal_var_neg : Bool) (__xal_var_ovf : Bool) (__xal_var_pos : Int) : Int :=
  (aFxOrInt __xal_var_pos (aFxOrInt (if _h : __xal_var_ovf then 1024 else 0) (aFxOrInt (if _h : __xal_var_neg then 2048 else 0) (aFxOrInt (aFxShlInt __xal_var_fv 12) (aFxShlInt __xal_var_iv 29)))))

/-- Alien type: (pn : Int) -> Int -/
def browser_render_math_pn17_pos (__xal_var_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pn) (aRet61 (aFxAnd __xal_var_pn (AVal.int 1023))))

def browser_render_math_pn17_pos_int (__xal_var_pn : Int) : Int :=
  (aFxAndInt __xal_var_pn 1023)

@[simp] def browser_render_math_pn17_pos_typed (__xal_var_pn : Int) : Int :=
  (aFxAndInt __xal_var_pn 1023)

/-- Alien type: (pn : Int) -> Int -/
def browser_render_math_pn17_ovf (__xal_var_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pn) (aRet61 (aFxAnd (aFxShr __xal_var_pn (AVal.int 10)) (AVal.int 1))))

def browser_render_math_pn17_ovf_int (__xal_var_pn : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_pn 10) 1)

@[simp] def browser_render_math_pn17_ovf_typed (__xal_var_pn : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_pn 10) 1)

/-- Alien type: (pn : Int) -> Int -/
def browser_render_math_pn17_neg (__xal_var_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pn) (aRet61 (aFxAnd (aFxShr __xal_var_pn (AVal.int 11)) (AVal.int 1))))

def browser_render_math_pn17_neg_int (__xal_var_pn : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_pn 11) 1)

@[simp] def browser_render_math_pn17_neg_typed (__xal_var_pn : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_pn 11) 1)

/-- Alien type: (pn : Int) -> Int -/
def browser_render_math_pn17_fv (__xal_var_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pn) (aRet61 (aFxAnd (aFxShr __xal_var_pn (AVal.int 12)) (AVal.int 131071))))

def browser_render_math_pn17_fv_int (__xal_var_pn : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_pn 12) 131071)

@[simp] def browser_render_math_pn17_fv_typed (__xal_var_pn : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_pn 12) 131071)

/-- Alien type: (pn : Int) -> Int -/
def browser_render_math_pn17_iv (__xal_var_pn : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_pn) (aRet61 (aFxShr __xal_var_pn (AVal.int 29))))

def browser_render_math_pn17_iv_int (__xal_var_pn : Int) : Int :=
  (aFxShrInt __xal_var_pn 29)

@[simp] def browser_render_math_pn17_iv_typed (__xal_var_pn : Int) : Int :=
  (aFxShrInt __xal_var_pn 29)

/-- Alien type: (q16 : Int) -> (dim : Int) -> (ops : Int) -> (pos : Int) -> Int -/
def browser_render_math_pe_pack (__xal_var_q16 : AVal) (__xal_var_dim : AVal) (__xal_var_ops : AVal) (__xal_var_pos : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_q16) (aGuard (aIn61 __xal_var_dim) (aGuard (aIn61 __xal_var_ops) (aGuard (aIn61 __xal_var_pos) (aRet61 (aFxOr __xal_var_pos (aFxOr (aFxShl __xal_var_ops (AVal.int 10)) (aFxOr (aFxShl __xal_var_dim (AVal.int 16)) (aFxShl (aFxAdd __xal_var_q16 (AVal.int 34359738368)) (AVal.int 17))))))))))

def browser_render_math_pe_pack_int (__xal_var_q16 : Int) (__xal_var_dim : Int) (__xal_var_ops : Int) (__xal_var_pos : Int) : Int :=
  (aFxOrInt __xal_var_pos (aFxOrInt (aFxShlInt __xal_var_ops 10) (aFxOrInt (aFxShlInt __xal_var_dim 16) (aFxShlInt (aFxAddInt __xal_var_q16 34359738368) 17))))

@[simp] def browser_render_math_pe_pack_typed (__xal_var_q16 : Int) (__xal_var_dim : Int) (__xal_var_ops : Int) (__xal_var_pos : Int) : Int :=
  (aFxOrInt __xal_var_pos (aFxOrInt (aFxShlInt __xal_var_ops 10) (aFxOrInt (aFxShlInt __xal_var_dim 16) (aFxShlInt (aFxAddInt __xal_var_q16 34359738368) 17))))

/-- Alien type: (e : Int) -> Int -/
def browser_render_math_pe_pos (__xal_var_e : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aRet61 (aFxAnd __xal_var_e (AVal.int 1023))))

def browser_render_math_pe_pos_int (__xal_var_e : Int) : Int :=
  (aFxAndInt __xal_var_e 1023)

@[simp] def browser_render_math_pe_pos_typed (__xal_var_e : Int) : Int :=
  (aFxAndInt __xal_var_e 1023)

/-- Alien type: (e : Int) -> Int -/
def browser_render_math_pe_ops (__xal_var_e : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aRet61 (aFxAnd (aFxShr __xal_var_e (AVal.int 10)) (AVal.int 63))))

def browser_render_math_pe_ops_int (__xal_var_e : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_e 10) 63)

@[simp] def browser_render_math_pe_ops_typed (__xal_var_e : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_e 10) 63)

/-- Alien type: (e : Int) -> Int -/
def browser_render_math_pe_dim (__xal_var_e : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aRet61 (aFxAnd (aFxShr __xal_var_e (AVal.int 16)) (AVal.int 1))))

def browser_render_math_pe_dim_int (__xal_var_e : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_e 16) 1)

@[simp] def browser_render_math_pe_dim_typed (__xal_var_e : Int) : Int :=
  (aFxAndInt (aFxShrInt __xal_var_e 16) 1)

/-- Alien type: (e : Int) -> Int -/
def browser_render_math_pe_q16 (__xal_var_e : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_e) (aRet61 (aFxSub (aFxShr __xal_var_e (AVal.int 17)) (AVal.int 34359738368))))

def browser_render_math_pe_q16_int (__xal_var_e : Int) : Int :=
  (aFxSubInt (aFxShrInt __xal_var_e 17) 34359738368)

@[simp] def browser_render_math_pe_q16_typed (__xal_var_e : Int) : Int :=
  (aFxSubInt (aFxShrInt __xal_var_e 17) 34359738368)

/-- Alien type: (iv : Int) -> (d : Int) -> (ovf : Bool) -> Bool -/
def browser_render_math_num_ovf_next (__xal_var_iv : AVal) (__xal_var_d : AVal) (__xal_var_ovf : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_iv) (aGuard (aIn61 __xal_var_d) (if aTruth __xal_var_ovf then aTrue else (if aTruth (aFxGt __xal_var_iv (AVal.int 100000000)) then aTrue else (if aTruth (aFxEq __xal_var_iv (AVal.int 100000000)) then (aFxGt __xal_var_d (AVal.int 0)) else AVal.nil)))))

@[simp] def browser_render_math_num_ovf_next_typed (__xal_var_iv : Int) (__xal_var_d : Int) (__xal_var_ovf : Bool) : Bool :=
  (if _h : __xal_var_ovf then true else (if _h : (aFxWrap __xal_var_iv) > (aFxWrap 100000000) then true else (if _h : (aFxWrap __xal_var_iv) = (aFxWrap 100000000) then (decide ((aFxWrap __xal_var_d) > (aFxWrap 0))) else false)))

/-- Alien type: (iv : Int) -> (d : Int) -> (ovf : Bool) -> Int -/
def browser_render_math_num_iv_next (__xal_var_iv : AVal) (__xal_var_d : AVal) (__xal_var_ovf : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_iv) (aGuard (aIn61 __xal_var_d) (aRet61 (if aTruth (browser_render_math_num_ovf_next __xal_var_iv __xal_var_d __xal_var_ovf) then (AVal.int 1000000000) else (aFxAdd (aFxMul __xal_var_iv (AVal.int 10)) __xal_var_d)))))

@[simp] def browser_render_math_num_iv_next_typed (__xal_var_iv : Int) (__xal_var_d : Int) (__xal_var_ovf : Bool) : Int :=
  (if _h : (browser_render_math_num_ovf_next_typed __xal_var_iv __xal_var_d __xal_var_ovf) then 1000000000 else (aFxAddInt (aFxMulInt __xal_var_iv 10) __xal_var_d))

/-- Alien type: (fv : Int) -> (d : Int) -> (sc : Int) -> Int -/
def browser_render_math_num_fv_next (__xal_var_fv : AVal) (__xal_var_d : AVal) (__xal_var_sc : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_fv) (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_sc) (aRet61 (if aTruth (aFxGt __xal_var_sc (AVal.int 0)) then (aFxAdd __xal_var_fv (aFxMul __xal_var_d __xal_var_sc)) else __xal_var_fv)))))

def browser_render_math_num_fv_next_int (__xal_var_fv : Int) (__xal_var_d : Int) (__xal_var_sc : Int) : Int :=
  (if (aFxWrap __xal_var_sc) > (aFxWrap 0) then (aFxAddInt __xal_var_fv (aFxMulInt __xal_var_d __xal_var_sc)) else __xal_var_fv)

@[simp] def browser_render_math_num_fv_next_typed (__xal_var_fv : Int) (__xal_var_d : Int) (__xal_var_sc : Int) : Int :=
  (if _h : (aFxWrap __xal_var_sc) > (aFxWrap 0) then (aFxAddInt __xal_var_fv (aFxMulInt __xal_var_d __xal_var_sc)) else __xal_var_fv)

/-- Alien type: (sc : Int) -> Int -/
def browser_render_math_num_sc_next (__xal_var_sc : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_sc) (aRet61 (if aTruth (aFxGt __xal_var_sc (AVal.int 0)) then (aFxDiv __xal_var_sc (AVal.int 10)) else (AVal.int 0))))

def browser_render_math_num_sc_next_int (__xal_var_sc : Int) : Int :=
  (if (aFxWrap __xal_var_sc) > (aFxWrap 0) then (aFxDivInt __xal_var_sc 10) else 0)

@[simp] def browser_render_math_num_sc_next_typed (__xal_var_sc : Int) : Int :=
  (if _h : (aFxWrap __xal_var_sc) > (aFxWrap 0) then (aFxDivInt __xal_var_sc 10) else 0)

/-- Alien type: (v : Int) -> Int -/
def browser_render_math_pos0 (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aRet61 (if aTruth (aFxGt __xal_var_v (AVal.int 0)) then __xal_var_v else (AVal.int 0))))

def browser_render_math_pos0_int (__xal_var_v : Int) : Int :=
  (if (aFxWrap __xal_var_v) > (aFxWrap 0) then __xal_var_v else 0)

@[simp] def browser_render_math_pos0_typed (__xal_var_v : Int) : Int :=
  (if _h : (aFxWrap __xal_var_v) > (aFxWrap 0) then __xal_var_v else 0)

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def browser_render_math_min2 (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxLt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def browser_render_math_min2_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def browser_render_math_min2_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) < (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (a : Int) -> (b : Int) -> Int -/
def browser_render_math_max2 (__xal_var_a : AVal) (__xal_var_b : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aRet61 (if aTruth (aFxGt __xal_var_a __xal_var_b) then __xal_var_a else __xal_var_b))))

def browser_render_math_max2_int (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if (aFxWrap __xal_var_a) > (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

@[simp] def browser_render_math_max2_typed (__xal_var_a : Int) (__xal_var_b : Int) : Int :=
  (if _h : (aFxWrap __xal_var_a) > (aFxWrap __xal_var_b) then __xal_var_a else __xal_var_b)

/-- Alien type: (bb : Bool) -> (x : Int) -> (pad : Int) -> Int -/
def browser_render_math_adj_box (__xal_var_bb : AVal) (__xal_var_x : AVal) (__xal_var_pad : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_pad) (aRet61 (if aTruth __xal_var_bb then (browser_render_math_pos0 (aFxSub __xal_var_x __xal_var_pad)) else __xal_var_x))))

@[simp] def browser_render_math_adj_box_typed (__xal_var_bb : Bool) (__xal_var_x : Int) (__xal_var_pad : Int) : Int :=
  (if _h : __xal_var_bb then (browser_render_math_pos0_typed (aFxSubInt __xal_var_x __xal_var_pad)) else __xal_var_x)

/-- Alien type: (bb : Bool) -> (x : Int) -> (pad : Int) -> Int -/
def browser_render_math_add_box (__xal_var_bb : AVal) (__xal_var_x : AVal) (__xal_var_pad : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_pad) (aRet61 (if aTruth __xal_var_bb then (browser_render_math_max2 __xal_var_pad __xal_var_x) else (aFxAdd __xal_var_x __xal_var_pad)))))

@[simp] def browser_render_math_add_box_typed (__xal_var_bb : Bool) (__xal_var_x : Int) (__xal_var_pad : Int) : Int :=
  (if _h : __xal_var_bb then (browser_render_math_max2_typed __xal_var_pad __xal_var_x) else (aFxAddInt __xal_var_x __xal_var_pad))

/-- Alien type: (a : Int) -> (p : Int) -> Int -/
def browser_render_math_pct (__xal_var_a : AVal) (__xal_var_p : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_p) (aRet61 (aFxDiv (aFxMul __xal_var_a __xal_var_p) (AVal.int 100)))))

def browser_render_math_pct_int (__xal_var_a : Int) (__xal_var_p : Int) : Int :=
  (aFxDivInt (aFxMulInt __xal_var_a __xal_var_p) 100)

@[simp] def browser_render_math_pct_typed (__xal_var_a : Int) (__xal_var_p : Int) : Int :=
  (aFxDivInt (aFxMulInt __xal_var_a __xal_var_p) 100)

/-- Alien type: (bb : Bool) -> (padh : Int) -> (cap : Int) -> (r : Int) -> (p : Int) -> (min_p : Bool) -> (w : Int) -> Int -/
def browser_render_math_clamp_b (__xal_var_bb : AVal) (__xal_var_padh : AVal) (__xal_var_cap : AVal) (__xal_var_r : AVal) (__xal_var_p : AVal) (__xal_var_min_63_ : AVal) (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_padh) (aGuard (aIn61 __xal_var_cap) (aGuard (aIn61 __xal_var_r) (aGuard (aIn61 __xal_var_p) (aGuard (aIn61 __xal_var_w) (aRet61 (let __xal_var_w1 := (if aTruth (aFxGe __xal_var_r (AVal.int 0)) then (if aTruth __xal_var_min_63_ then (browser_render_math_min2 __xal_var_w (browser_render_math_adj_box __xal_var_bb __xal_var_r __xal_var_padh)) else (browser_render_math_max2 __xal_var_w (browser_render_math_adj_box __xal_var_bb __xal_var_r __xal_var_padh))) else __xal_var_w); (if aTruth (aFxGt __xal_var_p (AVal.int 0)) then (let __xal_var_v := (browser_render_math_adj_box __xal_var_bb (browser_render_math_pct __xal_var_cap __xal_var_p) __xal_var_padh); (if aTruth __xal_var_min_63_ then (browser_render_math_min2 __xal_var_w1 __xal_var_v) else (browser_render_math_max2 __xal_var_w1 __xal_var_v))) else __xal_var_w1))))))))

def browser_render_math_clamp_b_typed (__xal_var_bb : Bool) (__xal_var_padh : Int) (__xal_var_cap : Int) (__xal_var_r : Int) (__xal_var_p : Int) (__xal_var_min_63_ : Bool) (__xal_var_w : Int) : Int :=
  (let __xal_var_w1 := (if _h : (aFxWrap __xal_var_r) >= (aFxWrap 0) then (if _h : __xal_var_min_63_ then (browser_render_math_min2_typed __xal_var_w (browser_render_math_adj_box_typed __xal_var_bb __xal_var_r __xal_var_padh)) else (browser_render_math_max2_typed __xal_var_w (browser_render_math_adj_box_typed __xal_var_bb __xal_var_r __xal_var_padh))) else __xal_var_w); (if _h : (aFxWrap __xal_var_p) > (aFxWrap 0) then (let __xal_var_v := (browser_render_math_adj_box_typed __xal_var_bb (browser_render_math_pct_typed __xal_var_cap __xal_var_p) __xal_var_padh); (if _h : __xal_var_min_63_ then (browser_render_math_min2_typed __xal_var_w1 __xal_var_v) else (browser_render_math_max2_typed __xal_var_w1 __xal_var_v))) else __xal_var_w1))

/-- Alien type: (bb : Bool) -> (padh : Int) -> (cap : Int) -> (mnw : Int) -> (mnp : Int) -> (mxw : Int) -> (mxp : Int) -> (w : Int) -> Int -/
def browser_render_math_clamp_content (__xal_var_bb : AVal) (__xal_var_padh : AVal) (__xal_var_cap : AVal) (__xal_var_mnw : AVal) (__xal_var_mnp : AVal) (__xal_var_mxw : AVal) (__xal_var_mxp : AVal) (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_padh) (aGuard (aIn61 __xal_var_cap) (aGuard (aIn61 __xal_var_mnw) (aGuard (aIn61 __xal_var_mnp) (aGuard (aIn61 __xal_var_mxw) (aGuard (aIn61 __xal_var_mxp) (aGuard (aIn61 __xal_var_w) (aRet61 (browser_render_math_clamp_b __xal_var_bb __xal_var_padh __xal_var_cap __xal_var_mnw __xal_var_mnp AVal.nil (browser_render_math_clamp_b __xal_var_bb __xal_var_padh __xal_var_cap __xal_var_mxw __xal_var_mxp aTrue __xal_var_w))))))))))

@[simp] def browser_render_math_clamp_content_typed (__xal_var_bb : Bool) (__xal_var_padh : Int) (__xal_var_cap : Int) (__xal_var_mnw : Int) (__xal_var_mnp : Int) (__xal_var_mxw : Int) (__xal_var_mxp : Int) (__xal_var_w : Int) : Int :=
  (browser_render_math_clamp_b_typed __xal_var_bb __xal_var_padh __xal_var_cap __xal_var_mnw __xal_var_mnp false (browser_render_math_clamp_b_typed __xal_var_bb __xal_var_padh __xal_var_cap __xal_var_mxw __xal_var_mxp true __xal_var_w))

/-- Alien type: (v : Int) -> Int -/
def browser_render_math_q4c (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aRet61 (if aTruth (aFxLt __xal_var_v (AVal.int (-536870912))) then (AVal.int (-536870912)) else (if aTruth (aFxGt __xal_var_v (AVal.int 536870911)) then (AVal.int 536870911) else __xal_var_v))))

@[simp] def browser_render_math_q4c_typed (__xal_var_v : Int) : Int :=
  (if _h : (aFxWrap __xal_var_v) < (aFxWrap (-536870912)) then (-536870912) else (if _h : (aFxWrap __xal_var_v) > (aFxWrap 536870911) then 536870911 else __xal_var_v))

/-- Alien type: (v : Int) -> (d : Int) -> Int -/
def browser_render_math_q4_end (__xal_var_v : AVal) (__xal_var_d : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_d) (aRet61 (if aTruth (if aTruth (aFxGe __xal_var_v (AVal.int 0)) then (aFxGe __xal_var_d (AVal.int 0)) else AVal.nil) then (if aTruth (let __xal_or := (aFxGt __xal_var_v (AVal.int 536870911)); if aTruth __xal_or then __xal_or else (aFxGt __xal_var_d (AVal.int 536870911))) then (AVal.int 536870911) else (browser_render_math_q4c (aFxAdd __xal_var_v __xal_var_d))) else (if aTruth (if aTruth (aFxLt __xal_var_v (AVal.int 0)) then (aFxLt __xal_var_d (AVal.int 0)) else AVal.nil) then (if aTruth (let __xal_or := (aFxLt __xal_var_v (AVal.int (-536870912))); if aTruth __xal_or then __xal_or else (aFxLt __xal_var_d (AVal.int (-536870912)))) then (AVal.int (-536870912)) else (browser_render_math_q4c (aFxAdd __xal_var_v __xal_var_d))) else (browser_render_math_q4c (aFxAdd __xal_var_v __xal_var_d)))))))

def browser_render_math_q4_end_typed (__xal_var_v : Int) (__xal_var_d : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_v) >= (aFxWrap 0))) && (decide ((aFxWrap __xal_var_d) >= (aFxWrap 0)))) then (if _h : ((decide ((aFxWrap __xal_var_v) > (aFxWrap 536870911))) || (decide ((aFxWrap __xal_var_d) > (aFxWrap 536870911)))) then 536870911 else (browser_render_math_q4c_typed (aFxAddInt __xal_var_v __xal_var_d))) else (if _h : ((decide ((aFxWrap __xal_var_v) < (aFxWrap 0))) && (decide ((aFxWrap __xal_var_d) < (aFxWrap 0)))) then (if _h : ((decide ((aFxWrap __xal_var_v) < (aFxWrap (-536870912)))) || (decide ((aFxWrap __xal_var_d) < (aFxWrap (-536870912))))) then (-536870912) else (browser_render_math_q4c_typed (aFxAddInt __xal_var_v __xal_var_d))) else (browser_render_math_q4c_typed (aFxAddInt __xal_var_v __xal_var_d))))

/-- Alien type: (v : Int) -> Int -/
def browser_render_math_px_floor (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aRet61 (aFxShr __xal_var_v (AVal.int 4))))

def browser_render_math_px_floor_int (__xal_var_v : Int) : Int :=
  (aFxShrInt __xal_var_v 4)

@[simp] def browser_render_math_px_floor_typed (__xal_var_v : Int) : Int :=
  (aFxShrInt __xal_var_v 4)

/-- Alien type: (v : Int) -> (lo : Int) -> (hi : Int) -> Int -/
def browser_render_math_clamp_px (__xal_var_v : AVal) (__xal_var_lo : AVal) (__xal_var_hi : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_hi) (aRet61 (if aTruth (aFxLt __xal_var_v __xal_var_lo) then __xal_var_lo else (if aTruth (aFxGt __xal_var_v __xal_var_hi) then __xal_var_hi else __xal_var_v))))))

@[simp] def browser_render_math_clamp_px_typed (__xal_var_v : Int) (__xal_var_lo : Int) (__xal_var_hi : Int) : Int :=
  (if _h : (aFxWrap __xal_var_v) < (aFxWrap __xal_var_lo) then __xal_var_lo else (if _h : (aFxWrap __xal_var_v) > (aFxWrap __xal_var_hi) then __xal_var_hi else __xal_var_v))

/-- Alien type: (x : Int) -> (c0 : Int) -> (c1 : Int) -> Int -/
def browser_render_math_clip_lo (__xal_var_x : AVal) (__xal_var_c0 : AVal) (__xal_var_c1 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_c0) (aGuard (aIn61 __xal_var_c1) (aRet61 (browser_render_math_clamp_px __xal_var_x __xal_var_c0 __xal_var_c1)))))

@[simp] def browser_render_math_clip_lo_typed (__xal_var_x : Int) (__xal_var_c0 : Int) (__xal_var_c1 : Int) : Int :=
  (browser_render_math_clamp_px_typed __xal_var_x __xal_var_c0 __xal_var_c1)

/-- Alien type: (x : Int) -> (d : Int) -> (c0 : Int) -> (c1 : Int) -> Int -/
def browser_render_math_clip_hi (__xal_var_x : AVal) (__xal_var_d : AVal) (__xal_var_c0 : AVal) (__xal_var_c1 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_d) (aGuard (aIn61 __xal_var_c0) (aGuard (aIn61 __xal_var_c1) (aRet61 (browser_render_math_clamp_px (browser_render_math_q4_end __xal_var_x __xal_var_d) (browser_render_math_clip_lo __xal_var_x __xal_var_c0 __xal_var_c1) __xal_var_c1))))))

@[simp] def browser_render_math_clip_hi_typed (__xal_var_x : Int) (__xal_var_d : Int) (__xal_var_c0 : Int) (__xal_var_c1 : Int) : Int :=
  (browser_render_math_clamp_px_typed (browser_render_math_q4_end_typed __xal_var_x __xal_var_d) (browser_render_math_clip_lo_typed __xal_var_x __xal_var_c0 __xal_var_c1) __xal_var_c1)

/-- Alien type: (x : Int) -> (y : Int) -> (w : Int) -> Int -/
def browser_render_math_px_off (__xal_var_x : AVal) (__xal_var_y : AVal) (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_w) (aRet61 (aFxShl (aFxAdd (aFxMul __xal_var_y __xal_var_w) __xal_var_x) (AVal.int 2))))))

def browser_render_math_px_off_int (__xal_var_x : Int) (__xal_var_y : Int) (__xal_var_w : Int) : Int :=
  (aFxShlInt (aFxAddInt (aFxMulInt __xal_var_y __xal_var_w) __xal_var_x) 2)

@[simp] def browser_render_math_px_off_typed (__xal_var_x : Int) (__xal_var_y : Int) (__xal_var_w : Int) : Int :=
  (aFxShlInt (aFxAddInt (aFxMulInt __xal_var_y __xal_var_w) __xal_var_x) 2)

/-- Alien type: (off : Int) -> (end_v : Int) -> Bool -/
def browser_render_math_u64_lane_p (__xal_var_off : AVal) (__xal_var_end : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_end) (aFxLe (aFxAdd __xal_var_off (AVal.int 8)) __xal_var_end)))

@[simp] def browser_render_math_u64_lane_p_typed (__xal_var_off : Int) (__xal_var_end : Int) : Bool :=
  (decide ((aFxWrap (aFxAddInt __xal_var_off 8)) <= (aFxWrap __xal_var_end)))

/-- Alien type: (blen : Int) -> (w : Int) -> (plen : Int) -> (min_p : Int) -> (tlen : Int) -> (i0 : Int) -> (i1 : Int) -> (x : Int) -> (y : Int) -> Int -/
def browser_render_math_pat_range_base (__xal_var_blen : AVal) (__xal_var_w : AVal) (__xal_var_plen : AVal) (__xal_var_min_45_p : AVal) (__xal_var_tlen : AVal) (__xal_var_i0 : AVal) (__xal_var_i1 : AVal) (__xal_var_x : AVal) (__xal_var_y : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_blen) (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_plen) (aGuard (aIn61 __xal_var_min_45_p) (aGuard (aIn61 __xal_var_tlen) (aGuard (aIn61 __xal_var_i0) (aGuard (aIn61 __xal_var_i1) (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_y) (aRet61 ((fun __xal_var_max_45_h __xal_var_cnt => (if aTruth (let __xal_or := (aFxLt __xal_var_i0 (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_cnt (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_i1 __xal_var_tlen); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_w (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_w (AVal.int 16384)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_x (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_x __xal_var_w); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_y (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_y __xal_var_max_45_h); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_plen __xal_var_min_45_p); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_cnt (AVal.int 16384)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt (aFxSub (aFxShl __xal_var_cnt (AVal.int 3)) (AVal.int 2)) (aFxSub __xal_var_w __xal_var_x)); if aTruth __xal_or then __xal_or else (aFxGt (AVal.int 10) (aFxSub __xal_var_max_45_h __xal_var_y)))))))))))))) then (AVal.int (-1)) else (aFxShl (aFxAdd (aFxMul __xal_var_y __xal_var_w) __xal_var_x) (AVal.int 2)))) (if aTruth (if aTruth (aFxGt __xal_var_w (AVal.int 0)) then (aFxLe __xal_var_w (AVal.int 16384)) else AVal.nil) then (aFxDiv (aFxShr __xal_var_blen (AVal.int 2)) __xal_var_w) else (AVal.int 0)) (aFxSub __xal_var_i1 __xal_var_i0))))))))))))

def browser_render_math_pat_range_base_typed (__xal_var_blen : Int) (__xal_var_w : Int) (__xal_var_plen : Int) (__xal_var_min_45_p : Int) (__xal_var_tlen : Int) (__xal_var_i0 : Int) (__xal_var_i1 : Int) (__xal_var_x : Int) (__xal_var_y : Int) : Int :=
  (let __xal_pb_0 := (if _h : ((decide ((aFxWrap __xal_var_w) > (aFxWrap 0))) && (decide ((aFxWrap __xal_var_w) <= (aFxWrap 16384)))) then (aFxDivInt (aFxShrInt __xal_var_blen 2) __xal_var_w) else 0); (let __xal_pb_1 := (aFxSubInt __xal_var_i1 __xal_var_i0); (let __xal_var_max_45_h := __xal_pb_0; (let __xal_var_cnt := __xal_pb_1; (if _h : (((((((((((((decide ((aFxWrap __xal_var_i0) < (aFxWrap 0))) || (decide ((aFxWrap __xal_var_cnt) <= (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_i1) > (aFxWrap __xal_var_tlen)))) || (decide ((aFxWrap __xal_var_w) <= (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_w) > (aFxWrap 16384)))) || (decide ((aFxWrap __xal_var_x) < (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_x) > (aFxWrap __xal_var_w)))) || (decide ((aFxWrap __xal_var_y) < (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_y) > (aFxWrap __xal_var_max_45_h)))) || (decide ((aFxWrap __xal_var_plen) < (aFxWrap __xal_var_min_45_p)))) || (decide ((aFxWrap __xal_var_cnt) > (aFxWrap 16384)))) || (decide ((aFxWrap (aFxSubInt (aFxShlInt __xal_var_cnt 3) 2)) > (aFxWrap (aFxSubInt __xal_var_w __xal_var_x))))) || (decide ((aFxWrap 10) > (aFxWrap (aFxSubInt __xal_var_max_45_h __xal_var_y))))) then (-1) else (aFxShlInt (aFxAddInt (aFxMulInt __xal_var_y __xal_var_w) __xal_var_x) 2))))))

/-- Alien type: (y0 : Int) -> (cy0 : Int) -> Int -/
def browser_render_math_band_lo (__xal_var_y0 : AVal) (__xal_var_cy0 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_y0) (aGuard (aIn61 __xal_var_cy0) (aRet61 (let __xal_var_v := (if aTruth (aFxGt __xal_var_y0 __xal_var_cy0) then __xal_var_y0 else __xal_var_cy0); (if aTruth (aFxLt __xal_var_v (AVal.int 0)) then (AVal.int 0) else __xal_var_v)))))

def browser_render_math_band_lo_int (__xal_var_y0 : Int) (__xal_var_cy0 : Int) : Int :=
  (let __xal_var_v := (if (aFxWrap __xal_var_y0) > (aFxWrap __xal_var_cy0) then __xal_var_y0 else __xal_var_cy0); (if (aFxWrap __xal_var_v) < (aFxWrap 0) then 0 else __xal_var_v))

@[simp] def browser_render_math_band_lo_typed (__xal_var_y0 : Int) (__xal_var_cy0 : Int) : Int :=
  (let __xal_var_v := (if _h : (aFxWrap __xal_var_y0) > (aFxWrap __xal_var_cy0) then __xal_var_y0 else __xal_var_cy0); (if _h : (aFxWrap __xal_var_v) < (aFxWrap 0) then 0 else __xal_var_v))

/-- Alien type: (y1 : Int) -> (cy1 : Int) -> Int -/
def browser_render_math_band_hi (__xal_var_y1 : AVal) (__xal_var_cy1 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_y1) (aGuard (aIn61 __xal_var_cy1) (aRet61 (if aTruth (aFxLt __xal_var_y1 __xal_var_cy1) then __xal_var_y1 else __xal_var_cy1))))

def browser_render_math_band_hi_int (__xal_var_y1 : Int) (__xal_var_cy1 : Int) : Int :=
  (if (aFxWrap __xal_var_y1) < (aFxWrap __xal_var_cy1) then __xal_var_y1 else __xal_var_cy1)

@[simp] def browser_render_math_band_hi_typed (__xal_var_y1 : Int) (__xal_var_cy1 : Int) : Int :=
  (if _h : (aFxWrap __xal_var_y1) < (aFxWrap __xal_var_cy1) then __xal_var_y1 else __xal_var_cy1)

/-- Alien type: (blen : Int) -> (w : Int) -> (tw : Int) -> (cx0 : Int) -> (cx1 : Int) -> (ay0 : Int) -> (ay1 : Int) -> (body_len : Int) -> Bool -/
def browser_render_math_band_guard_p (__xal_var_blen : AVal) (__xal_var_w : AVal) (__xal_var_tw : AVal) (__xal_var_cx0 : AVal) (__xal_var_cx1 : AVal) (__xal_var_ay0 : AVal) (__xal_var_ay1 : AVal) (__xal_var_body_45_len : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_blen) (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_tw) (aGuard (aIn61 __xal_var_cx0) (aGuard (aIn61 __xal_var_cx1) (aGuard (aIn61 __xal_var_ay0) (aGuard (aIn61 __xal_var_ay1) (aGuard (aIn61 __xal_var_body_45_len) (if aTruth (let __xal_or := (aFxGe __xal_var_ay0 __xal_var_ay1); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_cx1 __xal_var_cx0); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLe __xal_var_w (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aNot (aFxEq __xal_var_w __xal_var_tw)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxLt __xal_var_cx0 (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_cx1 __xal_var_w); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGt __xal_var_w (aFxShr __xal_var_blen (AVal.int 2))); if aTruth __xal_or then __xal_or else (aNot (aFxEq __xal_var_body_45_len (aFxShl (aFxSub __xal_var_cx1 __xal_var_cx0) (AVal.int 2))))))))))) then AVal.nil else (if aTruth (if aTruth (aFxLe __xal_var_w (AVal.int 65536)) then (aFxLe __xal_var_ay1 (AVal.int 65536)) else AVal.nil) then (aFxLe (aFxShl (aFxMul __xal_var_ay1 __xal_var_w) (AVal.int 2)) __xal_var_blen) else (let __xal_var_stride := (aFxShl __xal_var_w (AVal.int 2)); (if aTruth (aFxLe __xal_var_stride (AVal.int 0)) then AVal.nil else (aFxLe __xal_var_ay1 (aFxDiv __xal_var_blen __xal_var_stride))))))))))))))

def browser_render_math_band_guard_p_typed (__xal_var_blen : Int) (__xal_var_w : Int) (__xal_var_tw : Int) (__xal_var_cx0 : Int) (__xal_var_cx1 : Int) (__xal_var_ay0 : Int) (__xal_var_ay1 : Int) (__xal_var_body_45_len : Int) : Bool :=
  (if _h : ((((((((decide ((aFxWrap __xal_var_ay0) >= (aFxWrap __xal_var_ay1))) || (decide ((aFxWrap __xal_var_cx1) <= (aFxWrap __xal_var_cx0)))) || (decide ((aFxWrap __xal_var_w) <= (aFxWrap 0)))) || (!(decide ((aFxWrap __xal_var_w) = (aFxWrap __xal_var_tw))))) || (decide ((aFxWrap __xal_var_cx0) < (aFxWrap 0)))) || (decide ((aFxWrap __xal_var_cx1) > (aFxWrap __xal_var_w)))) || (decide ((aFxWrap __xal_var_w) > (aFxWrap (aFxShrInt __xal_var_blen 2))))) || (!(decide ((aFxWrap __xal_var_body_45_len) = (aFxWrap (aFxShlInt (aFxSubInt __xal_var_cx1 __xal_var_cx0) 2)))))) then false else (if _h : ((decide ((aFxWrap __xal_var_w) <= (aFxWrap 65536))) && (decide ((aFxWrap __xal_var_ay1) <= (aFxWrap 65536)))) then (decide ((aFxWrap (aFxShlInt (aFxMulInt __xal_var_ay1 __xal_var_w) 2)) <= (aFxWrap __xal_var_blen))) else (let __xal_var_stride := (aFxShlInt __xal_var_w 2); (if _h : (aFxWrap __xal_var_stride) <= (aFxWrap 0) then false else (decide ((aFxWrap __xal_var_ay1) <= (aFxWrap (aFxDivInt __xal_var_blen __xal_var_stride))))))))

/-- Alien type: (x : Int) -> Int -/
def browser_render_math_div255_raw (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (let __xal_var_t0 := (aFxAdd __xal_var_x (AVal.int 128)); (aFxShr (aFxAdd __xal_var_t0 (aFxShr __xal_var_t0 (AVal.int 8))) (AVal.int 8)))))

def browser_render_math_div255_raw_int (__xal_var_x : Int) : Int :=
  (let __xal_var_t0 := (aFxAddInt __xal_var_x 128); (aFxShrInt (aFxAddInt __xal_var_t0 (aFxShrInt __xal_var_t0 8)) 8))

@[simp] def browser_render_math_div255_raw_typed (__xal_var_x : Int) : Int :=
  (let __xal_var_t0 := (aFxAddInt __xal_var_x 128); (aFxShrInt (aFxAddInt __xal_var_t0 (aFxShrInt __xal_var_t0 8)) 8))

/-- Alien type: (x : Int) -> Int -/
def browser_render_math_div255_exact (__xal_var_x : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aRet61 (browser_render_math_div255_raw (browser_render_math_clamp_px __xal_var_x (AVal.int 0) (AVal.int 65025)))))

@[simp] def browser_render_math_div255_exact_typed (__xal_var_x : Int) : Int :=
  (browser_render_math_div255_raw_typed (browser_render_math_clamp_px_typed __xal_var_x 0 65025))

/-- Alien type: (src : Int) -> (dst : Int) -> (a : Int) -> Int -/
def browser_render_math_blend_chan (__xal_var_src : AVal) (__xal_var_dst : AVal) (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_src) (aGuard (aIn61 __xal_var_dst) (aGuard (aIn61 __xal_var_a) (aRet61 ((fun __xal_var_s __xal_var_d __xal_var_ac => (if aTruth (aFxEq __xal_var_ac (AVal.int 0)) then __xal_var_d else (if aTruth (aFxEq __xal_var_ac (AVal.int 255)) then __xal_var_s else (browser_render_math_div255_exact (aFxAdd (aFxMul __xal_var_s __xal_var_ac) (aFxMul __xal_var_d (aFxSub (AVal.int 255) __xal_var_ac))))))) (browser_render_math_clamp_px __xal_var_src (AVal.int 0) (AVal.int 255)) (browser_render_math_clamp_px __xal_var_dst (AVal.int 0) (AVal.int 255)) (browser_render_math_clamp_px __xal_var_a (AVal.int 0) (AVal.int 255)))))))

def browser_render_math_blend_chan_typed (__xal_var_src : Int) (__xal_var_dst : Int) (__xal_var_a : Int) : Int :=
  (let __xal_pb_0 := (browser_render_math_clamp_px_typed __xal_var_src 0 255); (let __xal_pb_1 := (browser_render_math_clamp_px_typed __xal_var_dst 0 255); (let __xal_pb_2 := (browser_render_math_clamp_px_typed __xal_var_a 0 255); (let __xal_var_s := __xal_pb_0; (let __xal_var_d := __xal_pb_1; (let __xal_var_ac := __xal_pb_2; (if _h : (aFxWrap __xal_var_ac) = (aFxWrap 0) then __xal_var_d else (if _h : (aFxWrap __xal_var_ac) = (aFxWrap 255) then __xal_var_s else (browser_render_math_div255_exact_typed (aFxAddInt (aFxMulInt __xal_var_s __xal_var_ac) (aFxMulInt __xal_var_d (aFxSubInt 255 __xal_var_ac))))))))))))

/-- Alien type: (a : Int) -> (b : Int) -> (num : Int) -> (den : Int) -> Int -/
def browser_render_math_lerp_chan (__xal_var_a : AVal) (__xal_var_b : AVal) (__xal_var_num : AVal) (__xal_var_den : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aGuard (aIn61 __xal_var_num) (aGuard (aIn61 __xal_var_den) (aRet61 (if aTruth (aFxLe __xal_var_den (AVal.int 0)) then __xal_var_a else (aFxAdd __xal_var_a (aFxDiv (aFxMul (aFxSub __xal_var_b __xal_var_a) __xal_var_num) __xal_var_den))))))))

@[simp] def browser_render_math_lerp_chan_typed (__xal_var_a : Int) (__xal_var_b : Int) (__xal_var_num : Int) (__xal_var_den : Int) : Int :=
  (if _h : (aFxWrap __xal_var_den) <= (aFxWrap 0) then __xal_var_a else (aFxAddInt __xal_var_a (aFxDivInt (aFxMulInt (aFxSubInt __xal_var_b __xal_var_a) __xal_var_num) __xal_var_den)))

/-- Alien type: (x : Int) -> (p0 : Int) -> (p1 : Int) -> Int -/
def browser_render_math_grad_frac (__xal_var_x : AVal) (__xal_var_p0 : AVal) (__xal_var_p1 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_x) (aGuard (aIn61 __xal_var_p0) (aGuard (aIn61 __xal_var_p1) (aRet61 (let __xal_var_span := (aFxSub __xal_var_p1 __xal_var_p0); (if aTruth (aFxLe __xal_var_span (AVal.int 0)) then (AVal.int 65536) else (browser_render_math_clamp_px (aFxDiv (aFxShl (aFxSub __xal_var_x __xal_var_p0) (AVal.int 16)) __xal_var_span) (AVal.int 0) (AVal.int 65536))))))))

@[simp] def browser_render_math_grad_frac_typed (__xal_var_x : Int) (__xal_var_p0 : Int) (__xal_var_p1 : Int) : Int :=
  (let __xal_var_span := (aFxSubInt __xal_var_p1 __xal_var_p0); (if _h : (aFxWrap __xal_var_span) <= (aFxWrap 0) then 65536 else (browser_render_math_clamp_px_typed (aFxDivInt (aFxShlInt (aFxSubInt __xal_var_x __xal_var_p0) 16) __xal_var_span) 0 65536)))

/-- Alien type: (a : Int) -> (b : Int) -> (t_q16 : Int) -> Int -/
def browser_render_math_lerp_q16 (__xal_var_a : AVal) (__xal_var_b : AVal) (__xal_var_t_45_q16 : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aGuard (aIn61 __xal_var_b) (aGuard (aIn61 __xal_var_t_45_q16) (aRet61 (browser_render_math_clamp_px (aFxAdd __xal_var_a (aFxShr (aFxMul (aFxSub __xal_var_b __xal_var_a) __xal_var_t_45_q16) (AVal.int 16))) (AVal.int 0) (AVal.int 255))))))

@[simp] def browser_render_math_lerp_q16_typed (__xal_var_a : Int) (__xal_var_b : Int) (__xal_var_t_45_q16 : Int) : Int :=
  (browser_render_math_clamp_px_typed (aFxAddInt __xal_var_a (aFxShrInt (aFxMulInt (aFxSubInt __xal_var_b __xal_var_a) __xal_var_t_45_q16) 16)) 0 255)

/-- Alien type: (own : Int) -> (v : Int) -> Int -/
def browser_render_math_ctr_pack (__xal_var_own : AVal) (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_own) (aGuard (aIn61 __xal_var_v) (aRet61 (aFxAdd __xal_var_v (aFxOr (aFxShl __xal_var_own (AVal.int 33)) (AVal.int 4294967296))))))

def browser_render_math_ctr_pack_int (__xal_var_own : Int) (__xal_var_v : Int) : Int :=
  (aFxAddInt __xal_var_v (aFxOrInt (aFxShlInt __xal_var_own 33) 4294967296))

@[simp] def browser_render_math_ctr_pack_typed (__xal_var_own : Int) (__xal_var_v : Int) : Int :=
  (aFxAddInt __xal_var_v (aFxOrInt (aFxShlInt __xal_var_own 33) 4294967296))

/-- Alien type: (w : Int) -> Int -/
def browser_render_math_ctr_own (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aRet61 (aFxShr __xal_var_w (AVal.int 33))))

def browser_render_math_ctr_own_int (__xal_var_w : Int) : Int :=
  (aFxShrInt __xal_var_w 33)

@[simp] def browser_render_math_ctr_own_typed (__xal_var_w : Int) : Int :=
  (aFxShrInt __xal_var_w 33)

/-- Alien type: (w : Int) -> Int -/
def browser_render_math_ctr_val (__xal_var_w : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aRet61 (aFxSub (aFxAnd __xal_var_w (AVal.int 8589934591)) (AVal.int 4294967296))))

def browser_render_math_ctr_val_int (__xal_var_w : Int) : Int :=
  (aFxSubInt (aFxAndInt __xal_var_w 8589934591) 4294967296)

@[simp] def browser_render_math_ctr_val_typed (__xal_var_w : Int) : Int :=
  (aFxSubInt (aFxAndInt __xal_var_w 8589934591) 4294967296)

/-- Alien type: (w : Int) -> (cur : Int) -> (nv : Int) -> Int -/
def browser_render_math_ctr_set (__xal_var_w : AVal) (__xal_var_cur : AVal) (__xal_var_nv : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_w) (aGuard (aIn61 __xal_var_cur) (aGuard (aIn61 __xal_var_nv) (aRet61 (aFxAdd (aFxSub __xal_var_w __xal_var_cur) __xal_var_nv)))))

def browser_render_math_ctr_set_int (__xal_var_w : Int) (__xal_var_cur : Int) (__xal_var_nv : Int) : Int :=
  (aFxAddInt (aFxSubInt __xal_var_w __xal_var_cur) __xal_var_nv)

@[simp] def browser_render_math_ctr_set_typed (__xal_var_w : Int) (__xal_var_cur : Int) (__xal_var_nv : Int) : Int :=
  (aFxAddInt (aFxSubInt __xal_var_w __xal_var_cur) __xal_var_nv)

/-- Alien type: (k : Int) -> (cc : Int) -> Int -/
def browser_render_math_aux_step (__xal_var_k : AVal) (__xal_var_cc : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_k) (aGuard (aIn61 __xal_var_cc) (aRet61 (if aTruth (aFxGt __xal_var_k (AVal.int 2)) then (aFxAdd __xal_var_cc __xal_var_k) else (if aTruth (aFxGt __xal_var_k (AVal.int 0)) then (aFxAdd __xal_var_cc (AVal.int 1)) else __xal_var_cc)))))

@[simp] def browser_render_math_aux_step_typed (__xal_var_k : Int) (__xal_var_cc : Int) : Int :=
  (if _h : (aFxWrap __xal_var_k) > (aFxWrap 2) then (aFxAddInt __xal_var_cc __xal_var_k) else (if _h : (aFxWrap __xal_var_k) > (aFxWrap 0) then (aFxAddInt __xal_var_cc 1) else __xal_var_cc))

/-- Alien type: (cc : Int) -> Int -/
def browser_render_math_aux_cnt (__xal_var_cc : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cc) (aRet61 (aFxAnd __xal_var_cc (AVal.int 65535))))

def browser_render_math_aux_cnt_int (__xal_var_cc : Int) : Int :=
  (aFxAndInt __xal_var_cc 65535)

@[simp] def browser_render_math_aux_cnt_typed (__xal_var_cc : Int) : Int :=
  (aFxAndInt __xal_var_cc 65535)

/-- Alien type: (cc : Int) -> Bool -/
def browser_render_math_aux_full_p (__xal_var_cc : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cc) (aFxGt (aFxAnd __xal_var_cc (AVal.int 4194304)) (AVal.int 0)))

@[simp] def browser_render_math_aux_full_p_typed (__xal_var_cc : Int) : Bool :=
  (decide ((aFxWrap (aFxAndInt __xal_var_cc 4194304)) > (aFxWrap 0)))

/-- Alien type: (cc : Int) -> Bool -/
def browser_render_math_vars_full_p (__xal_var_cc : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_cc) (aFxGt (aFxAnd __xal_var_cc (AVal.int 2147483648)) (AVal.int 0)))

@[simp] def browser_render_math_vars_full_p_typed (__xal_var_cc : Int) : Bool :=
  (decide ((aFxWrap (aFxAndInt __xal_var_cc 2147483648)) > (aFxWrap 0)))

/-- Alien type: (y : Int) -> (y0 : Int) -> (lo : Int) -> (rad : Int) -> Int -/
def browser_render_math_cap_off (__xal_var_y : AVal) (__xal_var_y0 : AVal) (__xal_var_lo : AVal) (__xal_var_rad : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_y) (aGuard (aIn61 __xal_var_y0) (aGuard (aIn61 __xal_var_lo) (aGuard (aIn61 __xal_var_rad) (aRet61 (if aTruth (aFxLe __xal_var_y __xal_var_y0) then __xal_var_lo else (let __xal_var_d := (aFxSub __xal_var_y __xal_var_y0); (if aTruth (aFxLt __xal_var_d (AVal.int 0)) then __xal_var_rad else (browser_render_math_clamp_px __xal_var_d __xal_var_lo __xal_var_rad)))))))))

@[simp] def browser_render_math_cap_off_typed (__xal_var_y : Int) (__xal_var_y0 : Int) (__xal_var_lo : Int) (__xal_var_rad : Int) : Int :=
  (if _h : (aFxWrap __xal_var_y) <= (aFxWrap __xal_var_y0) then __xal_var_lo else (let __xal_var_d := (aFxSubInt __xal_var_y __xal_var_y0); (if _h : (aFxWrap __xal_var_d) < (aFxWrap 0) then __xal_var_rad else (browser_render_math_clamp_px_typed __xal_var_d __xal_var_lo __xal_var_rad))))

/-- Alien type: (v : Int) -> Bool -/
def browser_render_math_ipv4_private_p (__xal_var_v : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_v) ((fun __xal_var_a __xal_var_p __xal_var_c => (let __xal_or := (aFxEq __xal_var_a (AVal.int 0)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_a (AVal.int 10)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_a (AVal.int 127)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxGe __xal_var_a (AVal.int 224)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq (aFxShr __xal_var_v (AVal.int 22)) (AVal.int 401)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq (aFxShr __xal_var_v (AVal.int 20)) (AVal.int 2753)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq (aFxShr __xal_var_v (AVal.int 17)) (AVal.int 25353)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_p (AVal.int 43518)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_p (AVal.int 49320)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_v (AVal.int 2822734096)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_c (AVal.int 12582912)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_c (AVal.int 12582914)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_c (AVal.int 12605539)); if aTruth __xal_or then __xal_or else (let __xal_or := (aFxEq __xal_var_c (AVal.int 12989284)); if aTruth __xal_or then __xal_or else (aFxEq __xal_var_c (AVal.int 13303921))))))))))))))))) (aFxShr __xal_var_v (AVal.int 24)) (aFxShr __xal_var_v (AVal.int 16)) (aFxShr __xal_var_v (AVal.int 8))))

def browser_render_math_ipv4_private_p_typed (__xal_var_v : Int) : Bool :=
  (let __xal_pb_0 := (aFxShrInt __xal_var_v 24); (let __xal_pb_1 := (aFxShrInt __xal_var_v 16); (let __xal_pb_2 := (aFxShrInt __xal_var_v 8); (let __xal_var_a := __xal_pb_0; (let __xal_var_p := __xal_pb_1; (let __xal_var_c := __xal_pb_2; (((((((((((((((decide ((aFxWrap __xal_var_a) = (aFxWrap 0))) || (decide ((aFxWrap __xal_var_a) = (aFxWrap 10)))) || (decide ((aFxWrap __xal_var_a) = (aFxWrap 127)))) || (decide ((aFxWrap __xal_var_a) >= (aFxWrap 224)))) || (decide ((aFxWrap (aFxShrInt __xal_var_v 22)) = (aFxWrap 401)))) || (decide ((aFxWrap (aFxShrInt __xal_var_v 20)) = (aFxWrap 2753)))) || (decide ((aFxWrap (aFxShrInt __xal_var_v 17)) = (aFxWrap 25353)))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 43518)))) || (decide ((aFxWrap __xal_var_p) = (aFxWrap 49320)))) || (decide ((aFxWrap __xal_var_v) = (aFxWrap 2822734096)))) || (decide ((aFxWrap __xal_var_c) = (aFxWrap 12582912)))) || (decide ((aFxWrap __xal_var_c) = (aFxWrap 12582914)))) || (decide ((aFxWrap __xal_var_c) = (aFxWrap 12605539)))) || (decide ((aFxWrap __xal_var_c) = (aFxWrap 12989284)))) || (decide ((aFxWrap __xal_var_c) = (aFxWrap 13303921))))))))))

/-- Alien type: (acc : Int) -> (cur : Int) -> Int -/
def browser_render_math_v4_push (__xal_var_acc : AVal) (__xal_var_cur : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_acc) (aGuard (aIn61 __xal_var_cur) (aRet61 (aFxAdd (aFxShl __xal_var_acc (AVal.int 8)) __xal_var_cur))))

def browser_render_math_v4_push_int (__xal_var_acc : Int) (__xal_var_cur : Int) : Int :=
  (aFxAddInt (aFxShlInt __xal_var_acc 8) __xal_var_cur)

@[simp] def browser_render_math_v4_push_typed (__xal_var_acc : Int) (__xal_var_cur : Int) : Int :=
  (aFxAddInt (aFxShlInt __xal_var_acc 8) __xal_var_cur)

/-- Alien type: (a : Int) -> Int -/
def browser_render_math_v4_done (__xal_var_a : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_a) (aRet61 (if aTruth (aFxEq (aFxShr __xal_var_a (AVal.int 32)) (AVal.int 1)) then (aFxAnd __xal_var_a (AVal.int 4294967295)) else (AVal.int (-1)))))

@[simp] def browser_render_math_v4_done_typed (__xal_var_a : Int) : Int :=
  (if _h : (aFxWrap (aFxShrInt __xal_var_a 32)) = (aFxWrap 1) then (aFxAndInt __xal_var_a 4294967295) else (-1))

mutual
/-- Alien type: (off : Int) -> (rem : Int) -> Int -/
def browser_render_math_fill_end (fuel : Nat) (__xal_var_off : AVal) (__xal_var_rem : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuard (aIn61 __xal_var_off) (aGuard (aIn61 __xal_var_rem) (aRet61 (if aTruth (aGe __xal_var_rem (AVal.int 2)) then (browser_render_math_fill_end fuel (aAdd __xal_var_off (AVal.int 8)) (aSub __xal_var_rem (AVal.int 2))) else (if aTruth (aGe __xal_var_rem (AVal.int 1)) then (aAdd __xal_var_off (AVal.int 4)) else __xal_var_off)))))

/-- Alien type: (dc : Int) -> (num : Int) -> (den : Int) -> (i : Int) -> (q : Int) -> (r : Int) -> Int -/
def browser_render_math_mul_div_go (fuel : Nat) (__xal_var_dc : AVal) (__xal_var_num : AVal) (__xal_var_den : AVal) (__xal_var_i : AVal) (__xal_var_q : AVal) (__xal_var_r : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuard (aIn61 __xal_var_dc) (aGuard (aIn61 __xal_var_num) (aGuard (aIn61 __xal_var_den) (aGuard (aIn61 __xal_var_i) (aGuard (aIn61 __xal_var_q) (aGuard (aIn61 __xal_var_r) (aRet61 (if aTruth (aLt __xal_var_i (AVal.int 0)) then __xal_var_q else (let __xal_var_s := (aFxSub __xal_var_den __xal_var_r); (let __xal_var_c1_63_ := (aFxGe (aFxXor __xal_var_r (AVal.int (-1152921504606846976))) (aFxXor __xal_var_s (AVal.int (-1152921504606846976)))); (let __xal_var_r1 := (if aTruth __xal_var_c1_63_ then (aFxSub __xal_var_r __xal_var_s) else (aFxAdd __xal_var_r __xal_var_r)); (let __xal_var_a := (if aTruth (aFxEq (aFxAnd (aFxShr __xal_var_dc __xal_var_i) (AVal.int 1)) (AVal.int 0)) then (AVal.int 0) else __xal_var_num); (let __xal_var_u := (aFxSub __xal_var_den __xal_var_a); (let __xal_var_c2_63_ := (aFxGe (aFxXor __xal_var_r1 (AVal.int (-1152921504606846976))) (aFxXor __xal_var_u (AVal.int (-1152921504606846976)))); (browser_render_math_mul_div_go fuel __xal_var_dc __xal_var_num __xal_var_den (aSub __xal_var_i (AVal.int 1)) (aFxAdd (aFxAdd __xal_var_q __xal_var_q) (aFxAdd (if aTruth __xal_var_c1_63_ then (AVal.int 1) else (AVal.int 0)) (if aTruth __xal_var_c2_63_ then (AVal.int 1) else (AVal.int 0)))) (if aTruth __xal_var_c2_63_ then (aFxSub __xal_var_r1 __xal_var_u) else (aFxAdd __xal_var_r1 __xal_var_a)))))))))))))))))

end

/-- Alien type: (dc : Int) -> (num : Int) -> (den : Int) -> Int -/
def browser_render_math_mul_div_u8 (fuel : Nat) (__xal_var_dc : AVal) (__xal_var_num : AVal) (__xal_var_den : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_dc) (aGuard (aIn61 __xal_var_num) (aGuard (aIn61 __xal_var_den) (aRet61 (if aTruth (if aTruth (aFxGt __xal_var_den (AVal.int 0)) then (aFxLe __xal_var_num (AVal.int 4503599627370495)) else AVal.nil) then (aFxDiv (aFxMul __xal_var_dc __xal_var_num) __xal_var_den) else (browser_render_math_mul_div_go fuel __xal_var_dc __xal_var_num __xal_var_den (AVal.int 7) (AVal.int 0) (AVal.int 0)))))))

def browser_render_math_fill_end_typed (__xal_var_off : Int) (__xal_var_rem : Int) (_h_req0 : (((__xal_var_off ≥ (-1152921504606846976) ∧ __xal_var_rem ≥ 0) ∧ __xal_var_rem ≤ 1152921504606846975) ∧ (__xal_var_off + (__xal_var_rem * 4)) ≤ 1152921504606846967) := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  (if _h : __xal_var_rem >= 2 then (browser_render_math_fill_end_typed (__xal_var_off + 8) (__xal_var_rem - 2)) else (if _h : __xal_var_rem >= 1 then (__xal_var_off + 4) else __xal_var_off))
termination_by __xal_var_rem.toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem browser_render_math_fill_end_spec (__xal_var_off : Int) (__xal_var_rem : Int) (_h_req0 : (((__xal_var_off ≥ (-1152921504606846976) ∧ __xal_var_rem ≥ 0) ∧ __xal_var_rem ≤ 1152921504606846975) ∧ (__xal_var_off + (__xal_var_rem * 4)) ≤ 1152921504606846967)) :
    let __xal_result := browser_render_math_fill_end_typed __xal_var_off __xal_var_rem _h_req0
    (__xal_result = (__xal_var_off + (__xal_var_rem * 4)) ∧ __xal_var_rem ≥ 0) := by
  fun_induction browser_render_math_fill_end_typed __xal_var_off __xal_var_rem _h_req0 <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms browser_render_math_fill_end_spec

def browser_render_math_mul_div_go_typed (__xal_var_dc : Int) (__xal_var_num : Int) (__xal_var_den : Int) (__xal_var_i : Int) (__xal_var_q : Int) (__xal_var_r : Int) (_h_req0 : __xal_var_i ≥ (-1) := by first | rfl | decide | omega | (simp_all; done) | (simp_all; omega) | (grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]) | (simp_all [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega)) : Int :=
  (if _h : __xal_var_i < 0 then __xal_var_q else (let __xal_var_s := (aFxSubInt __xal_var_den __xal_var_r); (let __xal_var_c1_63_ := (decide ((aFxWrap (aFxXorInt __xal_var_r (-1152921504606846976))) >= (aFxWrap (aFxXorInt __xal_var_s (-1152921504606846976))))); (let __xal_var_r1 := (if _h : __xal_var_c1_63_ then (aFxSubInt __xal_var_r __xal_var_s) else (aFxAddInt __xal_var_r __xal_var_r)); (let __xal_var_a := (if _h : (aFxWrap (aFxAndInt (aFxShrInt __xal_var_dc __xal_var_i) 1)) = (aFxWrap 0) then 0 else __xal_var_num); (let __xal_var_u := (aFxSubInt __xal_var_den __xal_var_a); (let __xal_var_c2_63_ := (decide ((aFxWrap (aFxXorInt __xal_var_r1 (-1152921504606846976))) >= (aFxWrap (aFxXorInt __xal_var_u (-1152921504606846976))))); (browser_render_math_mul_div_go_typed __xal_var_dc __xal_var_num __xal_var_den (__xal_var_i - 1) (aFxAddInt (aFxAddInt __xal_var_q __xal_var_q) (aFxAddInt (if _h : __xal_var_c1_63_ then 1 else 0) (if _h : __xal_var_c2_63_ then 1 else 0))) (if _h : __xal_var_c2_63_ then (aFxSubInt __xal_var_r1 __xal_var_u) else (aFxAddInt __xal_var_r1 __xal_var_a))))))))))
termination_by (__xal_var_i + 1).toNat
decreasing_by all_goals (try simp_wf); first | omega | simp_all | (simp_all; omega)

set_option linter.unusedSimpArgs false in
theorem browser_render_math_mul_div_go_spec (__xal_var_dc : Int) (__xal_var_num : Int) (__xal_var_den : Int) (__xal_var_i : Int) (__xal_var_q : Int) (__xal_var_r : Int) (_h_req0 : __xal_var_i ≥ (-1)) :
    let _ := browser_render_math_mul_div_go_typed __xal_var_dc __xal_var_num __xal_var_den __xal_var_i __xal_var_q __xal_var_r _h_req0
    (__xal_var_i + 1) ≥ 0 := by
  fun_induction browser_render_math_mul_div_go_typed __xal_var_dc __xal_var_num __xal_var_den __xal_var_i __xal_var_q __xal_var_r _h_req0 <;> (try simp_all +zetaDelta) <;>
    (repeat (first | rfl | omega | apply And.intro | (split <;> try dsimp only) | simp_all +zetaDelta | (simp only [Int.fdiv_eq_ediv, Int.fmod_eq_emod]; omega) | (apply Int.mul_pos <;> omega) | (apply Int.mul_nonneg <;> omega) | decide | grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc]));
    all_goals (try omega); all_goals (try (simp_all +zetaDelta; omega)); all_goals (try decide); all_goals (try grind [aAllList_car, aAllList_cdr, aAllList_cons, aAllList_headOr, aAllList_nth, aAllList_append, aAllList_reverse, aAllVec_ref, aAllVec_getOr, aAllVec_set, aVecLen_set_vec, aVecSetChecked_eq, aMapPutChecked_eq, aAllMapVals_get_str, aAllMapVals_get_sym, aAllMapVals_get_isSym, aAllMapVals_getOr_str, aAllMapVals_getOr_sym, aAllMapVals_getOr_isSym, aAllMapVals_put_str, aAllMapVals_put_sym, aAllMapVals_put_isSym, aAllMapVals_del_str, aAllMapVals_del_sym, aAllMapVals_del_isSym, aIsMap_put_sym, aIsMap_del_sym, aMapNoDup_put_sym, aMapNoDup_del_sym, aMapHasB_put_sym_same, aMapHasB_put_sym_ne, aMapGet_put_sym_same, aMapGet_put_sym_ne, aMapHasB_del_sym_same, aMapHasB_del_sym_ne, aMapGet_del_sym_ne, aMapLenN_put_sym, aMapLenN_del_sym, aMapGetOr_sym_of_has, aMapGetOr_sym_of_not_has, aFix61Pred, aFix61Pred_unbox, aFix61Pred_in61, aFix61Pred_noErr, aIntPred, aIntPred_unbox, aIntPred_noErr, aStrPred, aStrPred_unbox, aStrPred_noErr, aSymPred, aSymPred_val, aSymPred_noErr, aIn61, aIsInt, aIsStr, aIsSym, aIsMap, aIsErr, aUnboxInt, aUnboxStr, aUnboxBool, aLenAcc])
#print axioms browser_render_math_mul_div_go_spec

@[simp] def browser_render_math_mul_div_u8_typed (__xal_var_dc : Int) (__xal_var_num : Int) (__xal_var_den : Int) : Int :=
  (if _h : ((decide ((aFxWrap __xal_var_den) > (aFxWrap 0))) && (decide ((aFxWrap __xal_var_num) <= (aFxWrap 4503599627370495)))) then (aFxDivInt (aFxMulInt __xal_var_dc __xal_var_num) __xal_var_den) else (browser_render_math_mul_div_go_typed __xal_var_dc __xal_var_num __xal_var_den 7 0 0))

end BrowserRenderMathExtracted
