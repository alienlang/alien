# AlienOS Verified Boot & Package Inspector (`T3-Wasm` Lab)

Self-contained zero-import WebAssembly (`wasm32-web`) inspector executing the real compiled AlienOS `T3-Wasm` verified boot stack ([`examples/alien_os/bpk_wasm.aln`](../bpk_wasm.aln)) in the browser with zero JavaScript crypto fallback.

- **Build local bundle (`build/bpk-lab/`):**
  ```sh
  ./build/alien-run --lib-dir lib examples/alien_os/bpk_lab/build_bpk_lab.aln
  ```
- **Serve locally & open in desktop or Mobile Safari:**
  ```sh
  python3 -m http.server 8765 -d build/bpk-lab
  ```
- **Re-render & verify the Rule 14 showcase GIF (`docs/assets/alien-os-bpk-showcase.gif`):**
  ```sh
  ./build/alien-run --lib-dir lib examples/alien_os/bpk_lab/render_showcase_gif.aln --check
  ```
- **What it executes live inside 0-import Wasm32 (`108.0 KiB` gz9 / `260.4 KiB` raw):**
  - Full `AOSU1` + `SIG-HYBRID-1` (Ed25519 + FIPS 204 ML-DSA-65) + Root 3 admission + Section 6.4 companion pins + `BlobRef` Merkle + `AOSA1`/`AOSI1` join + Root 14 + `os_init` settlement, returning the live 64-hex `AOSV1-T3WASM` measurement digest.
  - All 5 Lean-verified scalar decision roots (`os_boot_access` Roots 5, 8, 14, 16, 17).
  - All 36 adversarial tamper, corruption, rollback, and capability-escalation attacks (36/36 fail closed).
