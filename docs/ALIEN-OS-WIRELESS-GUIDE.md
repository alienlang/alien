<p>
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/alien-os-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/alien-os-banner-light.svg">
    <img src="assets/alien-os-banner-light.svg" alt="AlienOS Wireless Networking User Guide" width="440">
  </picture>
</p>

# AlienOS Wireless Networking User Guide

**AlienOS Wireless Networking** (`lib/os_net_wl*.aln`, `lib/os_net_wpa3*.aln`, `lib/os_net_ble*.aln`, `lib/os_net_wpan*.aln`, `lib/os_net_wwan*.aln`) is a capability-isolated, modern-only wireless stack spanning four radio families: **FullMAC Wi-Fi (WPA3-SAE-H2E, AKM 24 Group 20 GCMP-256, 802.11r FT-SAE fast roam, IPv6/IPv4 OWE, 802.11w PMF)**, **Bluetooth Low Energy 5.x (up to 4 concurrent peripherals, LESC Numeric Comparison, AlienKey Vault persistent bonding seam, ATT/GATT Robust Caching)**, **IEEE 802.15.4 + 6LoWPAN (CCM* + RFC 6282)**, **Cellular LTE/5G WWAN (USB MBIM 1.0/2.0, NTB16/NTB32)**, and **Multi-Interface Wi-Fi <-> WWAN/OWE Failover (`DualStackIfcTable`)**.

Wired and browser profiles pay **0 B** of wireless code (`0` wireless modules in every wired and Wasm closure fixture), and every security decision is backed by **203 public (294 total)** Init-only Lean 4.36.0 theorems (`0 sorry`, `0 axiom`, spanning 23 v3 roots, 13 additive v4 roots, and 30 stateful broker theorems `WSM1..WSM20` + `WSM4_1..WSM4_10`).

<p align="center">
  <img src="assets/alien-os-wireless-showcase.gif" alt="AlienOS Wireless v3+v4 interactive Wasm32 lab showcase" width="640">
</p>

*Reproducible 10-frame native storyboard (`640x400`, rendered by [`render_showcase_gif.aln`](../examples/alien_os/wireless_lab/render_showcase_gif.aln)) executing the live pure `--caps none` AlienOS Wireless v3+v4 stack: WPA3-SAE-H2E/OWE downgrade & LAN rejection, BLE 5.x LESC odd->even `0x59` promotion + ATT `0x12` instant fence, 802.15.4 6LoWPAN 1,280 B reassembly + CCM* replay rejection, WWAN MBIM NTB32 deframing, v4 4-slot BLE / AKM 24 / FT-SAE / Wi-Fi <-> WWAN failover, and one-way terminal `RadioGateWord` RFKILL latch. Compiles to a **zero-import Wasm32** lab ([`examples/alien_os/wireless_lab/`](../examples/alien_os/wireless_lab/wireless_lab_wasm.aln), **61.0 KiB** gz9 / **156 KiB** raw with `--wasm-no-eh`) integrated into the `/desktop/` shell as a strictly lazy-loaded Wireless Control Panel ([`desktop_v2_shell.mjs`](../examples/alien_os/desktop/web/desktop_v2_shell.mjs) + [`desktop_wireless_bridge.mjs`](../examples/alien_os/desktop/web/desktop_wireless_bridge.mjs), zero cold-boot Wasm fetch).*

---

## Core Security Architecture

- **Zero SoftMAC, Zero Baseband RF in Kernel Space:**
  - AlienOS targets strictly hardware-MAC controllers (FullMAC Wi-Fi, standard BLE 5.x HCI, IEEE 802.15.4 hardware-MAC transceivers, and USB-IF MBIM cellular modems).
  - Every radio family splits into a **trusted, hardware-free policy broker** over pure `--caps none --strict-types` protocol modules and an **untrusted RX-only scheduling adapter** carrying zero `NetCap`, zero AlienFS caps, and zero `KeystoreCap` (`net_recv_ok = 0`).
- **Sole Trusted TX Authority & Immutable RX Snapshots:**
  - Outbound hardware writes flow strictly through trusted brokers via one-use, SHA-256-bound `WlTxTicket` tokens verified against `RadioGateWord` at `hal-checked-post`.
  - Inbound frames are snapshotted into immutable, generation-bound `WlRxCompletion` handles before parsing so untrusted RX adapters cannot forge controller security events or mutate bytes mid-validation.
- **One-Way Terminal RFKILL & Lock-Free Closure (`RadioGateWord`):**
  - Every operational cut linearizes on the per-radio 64-bit `RadioGateWord` (`GATE_CLOSED`, `pending_closes`, sticky `GATE_DEAD`, monotonic `gate_epoch`, `active_cuts`) plus sticky `BIT59` `pub_commit_word` exhaustion.
  - Runtime RFKILL is strictly one-way terminal until reboot, immediately closing admission, fencing active handles, and powering off the radio rail.
- **Radio Scans Are Location Sensors (`AOSWLP1` + `CLS-SENSITIVE`):**
  - Scan results require an active, TCB-consented, time-bounded `AOSWLP1` permit (`88 B` canonical page) with a live top-strip indicator and expire-only renewal (`permit_gen++`, anti-revival).
  - Every published scan entry carries `CLS-SENSITIVE` provenance confinement so location-revealing BSSID/BLE advertisement lists cannot leak to untrusted sinks.
- **Zero Inline Cryptography (`CRYPTO_HITS = 0`):**
  - All wireless modules contain zero inline cryptographic primitives. Secret key material stays inside opaque, port-bound locked `SecretBuf` handles (`KeySlotId`) mediated by `lib/os_net_wl_crypto_port.aln`.
  - **Live `C-WL1..C-WL6` cryptography (`lib/crypto_wl.aln` + `lib/crypto_wl_ecc.aln`):** Pure `--caps none --strict-types` constant-time RFC 4493 AES-128-CMAC, Bluetooth Core 5.4 LESC (`f4`/`f5`/`f6`/`g2`/`ah`/RPA), RFC 3610 AES-128-CCM*, bitsliced inverse AES + RFC 3394 AES-128/256 Key Wrap, RFC 4231 HMAC-SHA-384 / HKDF-SHA-384, IEEE 802.11 KDF-SHA-256/384, NIST P-256 & P-384 ECDH, and IEEE 802.11 SAE-H2E Group 19 & Group 20 (`L=72 B`) wired into locked-`SecretBuf` `WlCryptoPort` (`lib/os_net_wl_crypto_port.aln`) and verified against official vectors + live OpenSSL (`tests/run_crypto_wl_test.aln`, `tests/run_os_net_wl_e2e_test.aln`, `tools/scripts/alien_wl_hwsim_interop.aln`).
  - **OS composition & hardware boundary:** Additive `PREREQ-BLE-BOND` (`VLT-KIND-OS-BLE-BOND = 12` in `lib/os_vault_ui_abi.aln` + `lib/os_vault_ble_bridge.aln`), `AOSW3` whole-OS wireless v4 roots (`lib/os_whole_wl_v4_access.aln`), and joint `AOSWL1` v2 + `AOSN1POL` v7 boot validation (`lib/os_boot_wl_v4_policy.aln`) are landed and verified (`tests/run_os_net_wl_v4_composition_test.aln`); live physical radio boot entrypoints fail closed (`ERR_NOSYS`) until `AOSH1` v6 hardware bindings and live `vaultd` IPC storage are attached.

---

## Four Radio Families

### 1. FullMAC Wi-Fi (`os_net_wpa3`, `os_net_wland`, `os_net_wlan_drv`)
- **Modern Auth Floor Only:** Admits strictly **WPA3-SAE-H2E** (`AKM 00-0F-AC:8`, status `126`, Group 19 P-256) or non-transition **IPv6 OWE** (`AKM 00-0F-AC:18`, RFC 8110) with mandatory `802.11w` PMF (`MFPR = 1`, `MFPC = 1`), `CCMP-128`, and `BIP-CMAC-128`. Unconditionally rejects WEP, TKIP, WPA1, WPA2-PSK, SAE hunting-and-pecking, open Wi-Fi, and OWE Transition Mode.
- **KRACK & Replay Defense:** Enforces strict 64-bit EAPOL-Key replay counter growth, verified M3/GTK-M1 install gates, separated `kdf-sha256-512` vs `kdf-sha256-384` slots, and index-independent `key_fp` duplicate-key rejection.
- **Unauthenticated OWE Isolation:** OWE links are confined by `route-unauth-link-ok` (exact 432-point parity with Lean Root 21) to host-map / literal `ZONE-PUBLIC` TLS (`tls_mode >= 1`) outbound traffic only, with zero UDP DNS, zero RFC-1918 LAN routing, and zero inbound `LISTEN`.
- **Profiles:** `T1-WLAN` (`examples/alien_os/embedded/embedded_net_t1_wlan.aln`, SAE-H2E only) and `T3-HW-WLAN` (`examples/alien_os/net/net_t3_hw_wlan.aln`).

### 2. Bluetooth Low Energy 5.x (`os_net_ble_hci`, `os_net_ble_lesc`, `os_net_ble_gatt`, `os_net_bled`, `os_net_ble_drv`)
- **Scoped LESC (Single-Slot v3, Multi-Peripheral `<= 4` v4):** Enforces `MAX_BLE_CONNS = 1` in v3 and up to `MAX_BLE_CONNS = 4` concurrent peripherals in v4 (`lib/os_net_ble_v4.aln`, gated on `WL-QUAL-HCI-NO-EARLY-REALLOC`) with mandatory **LESC Numeric Comparison** (`SC = 1`, `MITM = 1`, `128-bit` key size, P-256 ECDH with peer X-coordinate non-equality and non-zero DHKey, Bluetooth 5.3+ `HCI_Encryption_Change [v2]` `0x59`). Rejects Classic BR/EDR, Legacy Pairing, Just Works, and `0x08` v1 encryption events.
- **Monotonic Handle & Four Closed TX Lanes:** Tracks boot-monotonic odd/even `ble_handle_word` (`2k + 1` pre-encryption Lane A, `2k + 2` encrypted `live_sec_gen`), single-use `odd_enc_armed_once` promotion after a Bulk-IN pre-encryption drain barrier (`BleBulkDrainProof`), and four explicit outbound ACL lanes (`Lane A`, `Lane B-Boot`, `Lane B`, `Lane C`) behind sticky-exhaustion `ble_tx_gate_word`.
- **GATT Robust Caching & Request Correlation:** Performs trusted arrival-order L2CAP fixed-CID SDU reassembly with first-fragment `(live_att_req_gen, pending_att_opcode)` binding, 6-step Bluetooth 5.1+ Robust Caching verification before any write, and immediate `HANDLE_FENCING + TX_FENCED` on `ATT_ERROR_RSP 0x12 (Database Out Of Sync)` or `Service Changed (0x2A05)` indications.
- **Profile:** `T3-HW-BLE` (`examples/alien_os/net/net_t3_hw_ble.aln`).

### 3. IEEE 802.15.4 + 6LoWPAN (`os_net_wpan`, `os_net_wpand`, `os_net_wpan_drv`)
- **Pairwise CCM* & Crash-Ordered Counters:** Enforces exact per-peer `sec_level` in `{6, 7}` (`MIC-64` or `MIC-128`), 13-byte CCM* nonces, 125-byte PSDU limits, 256-wide durable TX counter block reservations (`wpan-peer-ctr-restore` skips unspent block nonces on reboot so nonces never repeat), and durable RX floor commits before L3 delivery.
- **Pure Stateless RFC 6282 & FRAG1-First Reassembly:** Decompresses stateless IPHC + UDP NHC frames (rejecting mesh headers, stateful CID/SAC/DAC, and elided UDP checksums) across up to 4 epoch-bound 1,280 B reassembly slots with 10 s TTL sweeps, strict non-overlap checking, and static peer `src_ipv6` verification into `os_net_hal_link/L3DeliveryQueue`.
- **Profile:** `T1-WPAN` (`examples/alien_os/embedded/embedded_net_t1_wpan.aln`).

### 4. Cellular LTE / 5G WWAN (`os_net_wwan`, `os_net_wwand`, `os_net_wwan_drv`)
- **Closed MBIM 1.0/2.0 Basic Connect & NTB16/NTB32:** Restricts `REQUAL-INIT` to 6 non-RF init operations, validates full directional `GET_NTB_PARAMETERS` layout (`max_ntb_in`/`max_ntb_out <= 16,384 B`, alignment/divisor/remainder, `wNtbOutMaxDatagrams`), enforces strict NTB16 (`NCMH`/`IPS`) or NTB32 (`ncmh`/`ips`) single-format framing/deframing with non-overlapping region checks and `(0, 0)` terminators, and blocks boot-lifetime `session_id` reuse without `WL-QUAL-MBIM-SESSION-PURGE` + fresh `WwanPipeDrainProof`.
- **Dynamic IP & Point-to-Point Public Routing:** Settles `link_kind = 2` dynamic modem IP assignment via `net-ifc-update-dynamic-ip` (accepting PUBLIC IPv4/IPv6 or CGNAT `100.64.0.0/10` local source only inside `allowed_wwan_families`), installing a gateway-less p2p `ZONE-PUBLIC` default route with `/32`/`/128` own-address deny and `route-unauth-link-ok` enforcement (host-map TLS outbound only, zero LAN, zero plaintext, zero inbound `LISTEN`).
- **Profiles:** `T3-HW-WWAN` (`examples/alien_os/net/net_t3_hw_wwan.aln`) and multi-radio `T3-HW-Wireless` (`examples/alien_os/net/net_t3_hw_wireless.aln`).

---

## Certified Policies (`AOSWL1` & `AOSN1` v5)

- **`lib/os_net_wl_profiles.aln` (`AOSWL1`):** Canonical binary wireless policy codec and 12-rule fail-closed validator (`WV1..WV12`) joining `AOSWL1`, `AOSN1` v5, and `AOSH1` v6 device attachments. Five canonical demo policies are pinned byte-for-byte by SHA-256 digest in [`bench/verify/os/AlienOsWlCert.lean`](../bench/verify/os/AlienOsWlCert.lean).
- **`lib/os_net_profiles_v5.aln` (`AOSN1` v5):** Backwards-compatible v5 network policy extension adding `wl_ifc_flags` (`is_wireless`, `has_v4`, `has_v6`, `dynamic_wwan_ip`, `owe_unauth_ap`) and `V15` rules while keeping `0` wireless imports in wired `os_net_profiles`.
- **Whole-OS Composition (`AOSW2`):** All 23 frozen decision roots in `lib/os_net_wl_access.aln` compose directly into Whole-OS Proven Access V2 (`lib/os_whole_access.aln`, `bench/verify/whole_v2/OsWholeSystemSafetyV2.lean`).

---

## Performance & Formal Verification

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/bench-aliennet-wireless-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="assets/bench-aliennet-wireless-light.svg">
    <img src="assets/bench-aliennet-wireless-light.svg" alt="AlienOS Wireless v3 Native -O2 Benchmarks" width="390">
  </picture>
</p>

- **Measured Native `-O2` x86-64 Latency ([`aliennet_wireless_results.json`](../bench/alien_os/aliennet_wireless_results.json) & [`aliennet_wireless_v4_results.json`](../bench/alien_os/aliennet_wireless_v4_results.json)):**
  - **Proven access roots (100k ops, p50):** v4 `os-wl-v4-failover-route-ok` **0.67 ns** accept / **1.00 ns** reject (**8.12x / 4.92x faster** than GCC `-O3` `5.44 / 4.92 ns`, **2.64x / 1.77x faster** than Rust `-O3` `1.77 / 1.77 ns`); v3 roots (`os-wl-wifi-auth-ok` **2.37 / 2.70 ns**, `os-wl-wpan-rx-ok` **3.05 / 2.71 ns**, `os-wl-wwan-pdn-ok` **3.72 / 3.39 ns**, `os-wl-tx-emit-ok` **8.06 / 7.74 ns**, `os-wl-eapol-rx-ok` **11.29 / 11.40 ns**, `os-wl-ble-att-ok` **12.72 / 11.50 ns**, vs C11 `0.22-1.37 ns` and Rust `1.70-2.04 ns`).
  - **Zero-alloc affine `!u8-vec` sans-I/O v3 codecs (10k ops, p50):** BLE GATT 256 B 10-frag+reasm **31.45 ns** (**1.38x** faster than C11 `43.27 ns`, **2.75x** faster than Rust `86.43 ns`), 6LoWPAN IPHC 1280 B 12-frag reassembly **123.30 ns** (1 slot, beating C11 `123.68 ns` & Rust `172.26 ns`) / **129.89 ns** (4 slots, **1.08x** C11 `139.81 ns` & **1.59x** Rust `205.91 ns`), WPA3 EAPOL-M3 parse+classify (123 B) **14.92 ns** (C11 `12.73 ns`, Rust `12.62 ns`), WWAN NTB16 4x1500 B deframe **73.71 ns** (**1.41x** Rust `103.96 ns`, C11 `68.81 ns`), and WWAN NTB32 4x1500 B deframe **77.31 ns** (**1.32x** Rust `102.26 ns`, C11 `63.20 ns`).
  - **Zero-alloc affine `!u8-vec` v4 codecs (`GC_COLLECTIONS=0`):** 4-slot 40-fragment interleaved BLE reassembly **187.38 ns** (**1.96x** faster than C11 `367.34 ns`, **1.37x** faster than Rust `256.67 ns`) and single-pass `AOSWL1` v2 encode+structural-validate (243 B, full width/canonical precheck) **269.57 ns** (C11 `45.83 ns`, Rust `61.39 ns`).
  - **Live pure CT `C-WL1..C-WL6` crypto (`bench/alien_os/aliennet_wl_crypto_results.json`, 6/6 OpenSSL 3.5.9 checksums matched):** `HMAC-SHA-384` (64 B) **2.67 us** (**1.26x faster** than OpenSSL 3.5.9 `3.36 us`), `AES-128-CMAC` (64 B, pure bitsliced) **11.32 us** (OpenSSL AES-NI `1.56 us`), `AES-128-CCM*` (128 B seal+open) **77.41 us** (`2.43 us`), `AES-256-KW` (32 B wrap+unwrap) **113.17 us** (`16.09 us`), `SAE-H2E G19 PT` **158.19 us**, `P-256 ECDH` **1,601.78 us** (OpenSSL x86-64 ADX/BMI2 asm `113.06 us`), `SAE-H2E G20 PT` **5,578.47 us**, `P-384 ECDH` **27,487.37 us** (`808.14 us`).
  - **Reference baselines:** Wire-compatible C11 `-O3` ([`aliennet_wireless_c_ref.c`](../bench/alien_os/aliennet_wireless_c_ref.c), [`aliennet_wireless_v4_c_ref.c`](../bench/alien_os/aliennet_wireless_v4_c_ref.c)) and Rust `-C opt-level=3` ([`aliennet_wireless_rs_ref.rs`](../bench/alien_os/aliennet_wireless_rs_ref.rs), [`aliennet_wireless_v4_rs_ref.rs`](../bench/alien_os/aliennet_wireless_v4_rs_ref.rs)) recorded in both JSONs match all v3 (18/18) and v4 (4/4) checksums with identical workspace reuse (`12.73 / 12.62 ns` EAPOL-M3; `43.27 / 86.43 ns` BLE 10-frag; `123.68 / 172.26 ns` 6LoWPAN 1-slot; `139.81 / 205.91 ns` 4-slot; `68.81 / 103.96 ns` WWAN NTB16; `63.20 / 102.26 ns` WWAN NTB32).
  - **Zero wired leakage:** `0` wireless modules in `t1`, `t1_tls`, `t2_host`, and `t3_wasm_prod` closure fixtures (`326/326` modularity checks passing, `CRYPTO_HITS = 0`).
  - **Formal verification (`203` public / `294` total Init-only Lean 4.36.0 theorems, `0 sorry`):** Covers v3 23-root decision kernel + `WSM1..WSM20`, v4 13-root decision kernel + `WSM4_1..WSM4_10`, and v4 OS-composition proofs (`OsNetWlV4CompSafety.lean`, **47** public / **78** total) over all 6 `AOSW3` roots, `os_vault_ble_bridge` monotonic `WlVaultGateLock` & `VLT-KIND-OS-BLE-BOND=12`, and `os_boot_wl_v4_policy` joint `AOSWL1` v2 + `AOSN1POL` v7 validation.
  - **Constant-time & multi-target parity:** **20/20** x86-64 (`-O1` and `-O2`, Level A AIR-L + Level B post-RA MIR) `--ct-check-all` checks passing on `lib/crypto_wl.aln` (wired into `make verify-aliennet`), plus **12/12** multi-target parity runs passing across x86-64 `-O1`, `-O2`, `-O2 GC64K`, and AArch64 `-O2` (`qemu-aarch64`) in `tests/run_os_net_wl_parity_test.aln`.
- **Lean 4.36.0 Formal Proofs (`203` public / `294` total, `0 sorry`, `0 axiom`):**
  - [`OsNetWlExtracted.lean`](../bench/verify/os/OsNetWlExtracted.lean): mechanical `alien-lean` extraction of all 23 v3 roots of `lib/os_net_wl_access.aln`.
  - [`OsNetWlSafety.lean`](../bench/verify/os/OsNetWlSafety.lean) & [`OsNetWlObligations.lean`](../bench/verify/os/OsNetWlObligations.lean): universal `WL1..WL12` safety theorems + 46 executable root witnesses + 14 killed core mutants.
  - [`OsNetWlSmSafety.lean`](../bench/verify/os/OsNetWlSmSafety.lean): 20 v3 broker state-machine safety theorems (`WSM1..WSM20`).
  - [`AlienOsWlCert.lean`](../bench/verify/os/AlienOsWlCert.lean): byte-exact SHA-256 pins for all 5 canonical `AOSWL1` v1 demo policies and OWE/WWAN isolation certificates.
  - [`OsNetWlV4Extracted.lean`](../bench/verify/os/OsNetWlV4Extracted.lean), [`OsNetWlV4Safety.lean`](../bench/verify/os/OsNetWlV4Safety.lean), [`OsNetWlV4SmSafety.lean`](../bench/verify/os/OsNetWlV4SmSafety.lean) & [`OsNetWlV4CompSafety.lean`](../bench/verify/os/OsNetWlV4CompSafety.lean): mechanical extraction of all 13 additive v4 roots of `lib/os_net_wl_v4_access.aln`, `WL4_S1..WL4_S13b` + 4 v3 refinement theorems (`WL4_REF_R11/R12/R13/R15`) + 26 witnesses + 10 v4 stateful proofs (`WSM4_1..WSM4_10`) + 47 public (78 total) OS-composition proofs + 13 killed real source-code mutants.

---

## Quickstart: Run Tests, Proofs & Benchmarks

```bash
# Run all wireless unit, adversarial & 1,000-trial property fuzz suites
./build/alien-run --lib-dir lib tests/run_os_net_wl_access_test.aln --require-lean
./build/alien-run --lib-dir lib tests/run_os_net_wpa3_test.aln
./build/alien-run --lib-dir lib tests/run_os_net_ble_test.aln
./build/alien-run --lib-dir lib tests/run_os_net_wpan_test.aln
./build/alien-run --lib-dir lib tests/run_os_net_wwan_test.aln
./build/alien-run --lib-dir lib tests/run_os_net_wl_fuzz_test.aln
./build/alien-run --lib-dir lib tests/run_os_net_wl_lab_test.aln

# Verify 0 B wireless closure across wired/Wasm profiles and CRYPTO_HITS = 0
./build/alien-run --lib-dir lib tests/run_os_net_modularity_test.aln

# Run the compiled -O2 wireless benchmark and check Light/Dark SVG freshness
./build/alien -O2 --lib-dir lib --file bench/alien_os/aliennet_wireless_bench.aln --bin /tmp/aliennet_wl_bench
/tmp/aliennet_wl_bench --check
./build/alien-run --lib-dir lib bench/alien_os/gen_wireless_svgs.aln --check
```

---

## Related Documentation

- **[AlienOS Wireless Networking Specification (v3)](ALIEN-OS-WIRELESS-DESIGN.md):** Full architectural contract, lock ordering, hardware qualification flags, and `AOSWL1` wire layout.
- **[AlienOS Networking & Proven Egress Specification](ALIEN-OS-NETWORKING-DESIGN.md):** Base `AOSN1`, `NetBroker` S0..S9 pipeline, and provenance lattice.
- **[AlienOS App API & SDK](ALIEN-OS-API.md):** Capability-injected application and driver interfaces.
- **[Verification & Security](verification-and-security.md):** Complete Lean 4 verification inventory and compiler security gates.
