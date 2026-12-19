import DiffusionProofs

open AlienDiffusion.Proofs

/-! Non-audited `#eval` differential driver comparing Lean 4 `planSlab`
    against compiled Pure-Alien `ext/ml/diffusion/diff_slab.aln` and
    C `ad_validate_slab_plan` in `ad_safetensors.cuh`. -/

def buildSpecs (isFlux : Bool) (hasTe : Bool) (isDpm : Bool)
    (B H W txtLen D NH HD : Nat) :
    List RegionSpec × List RegionSpec × List RegionSpec × List RegionSpec :=
  let H_lat := H / 8
  let W_lat := W / 8
  let S_vae := H_lat * W_lat
  let Br_eff := Nat.min 256 S_vae
  let C_lat := if isFlux then 16 else 4
  let B_eff := if isFlux then B else 2 * B
  let S_img := (H_lat / 2) * (W_lat / 2)
  let S_txt := if isFlux then txtLen else 0
  let S_tot := S_img + S_txt
  let FF_D := 4 * D
  let lat_elems := B * C_lat * H_lat * W_lat
  let persist : List RegionSpec := [
    { regionId := 0,  phaseMask := PHASE_ALL, size := lat_elems * 4 },
    { regionId := 1,  phaseMask := PHASE_ALL, size := lat_elems * 4 },
    { regionId := 2,  phaseMask := PHASE_ALL, size := lat_elems * 2 },
    { regionId := 3,  phaseMask := PHASE_ALL, size := if isFlux then B * S_txt * 4096 * 2 else 0 },
    { regionId := 4,  phaseMask := PHASE_ALL, size := if isFlux then B * 768 * 2 else 0 },
    { regionId := 5,  phaseMask := PHASE_ALL, size := if isFlux then 0 else B_eff * 4 },
    { regionId := 6,  phaseMask := PHASE_ALL, size := if isFlux then S_tot * 64 * 4 else 0 },
    { regionId := 7,  phaseMask := PHASE_ALL, size := if isFlux then S_tot * 64 * 4 else 0 },
    { regionId := 8,  phaseMask := PHASE_ALL, size := if isFlux then 0 else S_img * D * 2 },
    { regionId := 9,  phaseMask := PHASE_ALL, size := 15384 },
    { regionId := 10, phaseMask := PHASE_ALL, size := 256 },
    { regionId := 11, phaseMask := PHASE_ALL, size := 32 * 1024 * 1024 },
    { regionId := 12, phaseMask := PHASE_ALL, size := 16 * 1024 * 1024 },
    { regionId := 13, phaseMask := PHASE_ALL, size := B * H * W * 3 },
    { regionId := 14, phaseMask := PHASE_ALL, size := if isFlux then lat_elems * 4 else B_eff * 8 * H_lat * W_lat * 4 },
    { regionId := 15, phaseMask := PHASE_ALL, size := if isFlux then 0 else lat_elems * 4 },
    { regionId := 16, phaseMask := PHASE_ALL, size := if (!isFlux) && isDpm then lat_elems * 4 else 0 }
  ]
  let S_te := Nat.max 77 S_txt
  let text : List RegionSpec :=
    if isFlux && hasTe then [
      { regionId := 17, phaseMask := PHASE_TEXT, size := B * (77 + S_txt) * 4 },
      { regionId := 18, phaseMask := PHASE_TEXT, size := B * S_te * 4096 * 2 },
      { regionId := 19, phaseMask := PHASE_TEXT, size := B * S_te * (3 * 4096) * 2 },
      { regionId := 20, phaseMask := PHASE_TEXT, size := B * S_te * 4096 * 2 },
      { regionId := 21, phaseMask := PHASE_TEXT, size := B * S_te * 10240 * 2 },
      { regionId := 22, phaseMask := PHASE_TEXT, size := B * S_te * 10240 * 2 },
      { regionId := 23, phaseMask := PHASE_TEXT, size := 2 * S_txt }
    ] else [
      { regionId := 17, phaseMask := PHASE_TEXT, size := 0 },
      { regionId := 18, phaseMask := PHASE_TEXT, size := 0 },
      { regionId := 19, phaseMask := PHASE_TEXT, size := 0 },
      { regionId := 20, phaseMask := PHASE_TEXT, size := 0 },
      { regionId := 21, phaseMask := PHASE_TEXT, size := 0 },
      { regionId := 22, phaseMask := PHASE_TEXT, size := 0 },
      { regionId := 23, phaseMask := PHASE_TEXT, size := 0 }
    ]
  let xform : List RegionSpec := [
    { regionId := 24, phaseMask := PHASE_XFORM, size := if isFlux then B * S_txt * D * 2 else 0 },
    { regionId := 25, phaseMask := PHASE_XFORM, size := B_eff * S_img * D * 2 },
    { regionId := 26, phaseMask := PHASE_XFORM, size := B_eff * S_tot * D * 2 },
    { regionId := 27, phaseMask := PHASE_XFORM, size := B_eff * S_tot * D * 2 },
    { regionId := 28, phaseMask := PHASE_XFORM, size := if isFlux then B_eff * S_tot * (3 * D) * 2 else B_eff * S_img * (3 * D) * 2 },
    { regionId := 29, phaseMask := PHASE_XFORM, size := B_eff * S_tot * NH * HD * 2 },
    { regionId := 30, phaseMask := PHASE_XFORM, size := B_eff * S_tot * NH * HD * 2 },
    { regionId := 31, phaseMask := PHASE_XFORM, size := B_eff * S_tot * NH * HD * 2 },
    { regionId := 32, phaseMask := PHASE_XFORM, size := if isFlux then B_eff * S_tot * (3 * D) * 2 else B_eff * S_img * D * 2 },
    { regionId := 33, phaseMask := PHASE_XFORM, size := B_eff * S_tot * FF_D * 2 },
    { regionId := 34, phaseMask := PHASE_XFORM, size := if isFlux then B_eff * 12 * D * 2 else B_eff * 6 * D * 2 },
    { regionId := 35, phaseMask := PHASE_XFORM, size := B_eff * D * 2 }
  ]
  let pong := Nat.max (B * (H / 2) * (W / 2) * 512 * 2) (B * H * W * 128 * 2)
  let vae : List RegionSpec := [
    { regionId := 36, phaseMask := PHASE_VAE, size := B * H * W * 256 * 2 },
    { regionId := 37, phaseMask := PHASE_VAE, size := pong },
    { regionId := 38, phaseMask := PHASE_VAE, size := pong },
    { regionId := 39, phaseMask := PHASE_VAE, size := vaeIm2colBytes S_vae },
    { regionId := 40, phaseMask := PHASE_VAE, size := Br_eff * S_vae * 6 },
    { regionId := 41, phaseMask := PHASE_VAE, size := 4 * 1024 * 1024 },
    { regionId := 42, phaseMask := PHASE_VAE, size := B * H * W * 3 * 2 }
  ]
  (persist, text, xform, vae)

def dumpCase (name : String) (isFlux hasTe isDpm : Bool) (B H W txtLen D NH HD : Nat) : String :=
  let (p, t, x, v) := buildSpecs isFlux hasTe isDpm B H W txtLen D NH HD
  let plan := planSlab p t x v
  let lines := plan.regions.map (fun r => s!"{r.regionId},{r.phaseMask},{r.offset},{r.size}")
  s!"CASE {name} total={plan.totalBytes}\n" ++ String.intercalate "\n" lines

#eval IO.println (dumpCase "FLUX_512_B1"       true  true  false 1 512  512  512 3072 24 128)
#eval IO.println (dumpCase "FLUX_1024_B1"      true  true  false 1 1024 1024 512 3072 24 128)
#eval IO.println (dumpCase "FLUX_1024x1536_B1" true  true  false 1 1024 1536 512 3072 24 128)
#eval IO.println (dumpCase "FLUX_2048_B1"      true  true  false 1 2048 2048 512 3072 24 128)
#eval IO.println (dumpCase "DIT_256_B1"        false false false 1 256  256  0   1152 16 72)
#eval IO.println (dumpCase "DIT_256_B4"        false false true  4 256  256  0   1152 16 72)
