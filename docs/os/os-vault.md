<a id="alienkey-credential-vault-os_vault_"></a>
# AlienKey Credential Vault (`os.vault_*`)

> **Related docs:** [AlienOS Guide](../os.md) · [AlienOS Desktop](os-desktop.md) · [Cryptography](../cryptography.md) · [Verification & Security](../verification-and-security.md) · [Historical Design Specs](../designs/os/alien-os-vault-v2-pq-design.md)

AlienKey (`vaultd` domain `18`, `alien-key` domain `19`, TCB consent overlays domain `14`) is AlienOS's capability-isolated credential vault and blind agent authorization service. It isolates raw secrets from application domains, enforces explicit user consent for autofill and agent grants, supports hardware `UV = 1` unlock (qualified in desktop synthetic/harness mode), and implements post-quantum hybrid multi-device sync (`AOSVLTSYNC2`, qualified in lab/harness suites).

## Core Architecture

- **Strict Isolation & Device-Local Boundary:**
  - `vaultd` (`dom = 18`) has zero ambient network authority (`SINK-LOCAL`) and consumes cryptographic primitives read-only through [`lib/crypto.aln`](../../lib/crypto.aln), [`lib/crypto_safe.aln`](../../lib/crypto_safe.aln), [`lib/secret_mods/crypto_p256.aln`](../../lib/secret_mods/crypto_p256.aln), [`lib/crypto_mlkem.aln`](../../lib/crypto_mlkem.aln), [`lib/crypto_mldsa.aln`](../../lib/crypto_mldsa.aln), [`lib/argon2.aln`](../../lib/argon2.aln), and [`lib/secret_mods/webauth.aln`](../../lib/secret_mods/webauth.aln) (`CRYPTO_HITS = 0`).
  - OS secrets (`CAT-OS`), SSH private keys, and device-bound `BE = 0` passkeys remain strictly device-local and are never exported or synced. Portable kinds (app logins and tokens, site passwords, TOTP seeds, API keys) are eligible only for AEAD-encrypted backup (`AOSVLTBK1`) and sync (`AOSVLTSYNC1`/`AOSVLTSYNC2`).
  - TOTP seeds are never revealed in plaintext via `VLT-OP-REVEAL` (returning only the current-step code).
- **Container Formats (`AOSVLT1` / `AOSVLT2`) & Desktop Footprint:**
  - `AOSVLT2` separates pre-unlock hardware factor metadata (`v2_hdr_unwrapped`), core encrypted records, and post-unlock sync state (`v2_ext_ct`), authenticated atomically with a trailing `header_tag` and digest-bound A/B CAS persistence.
  - Supports COSE-verified hardware `UV = 1` unlock (`lib/os/vault_hw_uv.aln`, tested via synthetic CTAP fixtures on desktop), emergency recovery kits (`AOSVLT-RK1`), and compact Wasm32 desktop bundles (`vaultd.wasm` `115.6 KiB` gz9, PQ variant `126.6 KiB` gz9, `alien_key.wasm` `6.1 KiB` gz9 per [`bench/alien_os/alienvault_results.json`](../../bench/alien_os/alienvault_results.json)).
- **Post-Quantum Hybrid Multi-Device Sync (`AOSVLTSYNC2`):**
  - Combines ephemeral `X25519` and FIPS 203 `ML-KEM-768` via dual-PRF HKDF + `AES-256-GCM-SIV` epoch wrapping, plus dual-signed `Ed25519 + ML-DSA-65` membership quorum finality.
  - Fresh v2.1 vaults start at `MIG-2` (`pq_enforced = 1`) from genesis; transitioning v2.0 vaults use a single-epoch classical-signed Step A bridge (`MIG-0 -> MIG-1`) before latching `pq_enforced = 1` (`MIG-2`) irreversibly.
  - Under non-equivocating honest majority members (`f = 0`), strict-majority quorum certificates provide unique finality; under `f >= 1` Byzantine equivocators, observing two conflicting valid certificates within the retained checkpoint window rejects the fork (`ERR_FORK`) and persists fail-closed `sync_halted = 1` until explicit user-authorized fresh-vault rotation (`PQ-6`).

## Store File Permissions (`tools/alienkey.aln`)

The command-line tool checks who can reach its files and stops with `ERR_PERM` when that is wrong:

- **Files it writes:** slots, `anchor.txt` and backups are created with mode `0600`. Mode and owner of each new file are read back before anything is written to it. A umask that takes owner bits, such as `0277`, is refused.
- **Directories it makes:** a new store directory gets `0700`. Missing directories above it get the mode that the umask gives, such as `0755`, but you can always write and search them: with umask `0277` they get `0700`, not `0500`.
- **Directories above a store or backup:** they are not checked. Someone who owns or can write any of them, all the way up to `/`, can swap the whole store or backup, for example for an older copy. The secrets stay encrypted and authenticated, so this doesn't let anyone read or forge them. Every directory on the path should belong to you or root and be writable by nobody else. A sticky directory such as `/tmp` is an exception: others can write to it, but they can't rename or remove a directory that is yours.
- **Access control lists (ACLs):** they are not checked, only the POSIX mode and the owner are. On macOS and NFSv4 an ACL can still open a file with mode `0600` to others. A file can also inherit such an ACL from its directory. On macOS, `ls -le` shows it.
- **Owner:** the store directory, `anchor.txt` and the slots must belong to the effective user (`id -u`). Root can't open the store of another user without changing its owner.
- **Slots it reads:** they hold the encrypted secrets, so group and others must have no access at all, as with an SSH private key.
- **`anchor.txt` and the store directory:** they hold no secret. Others may read them but must not be able to write them, so a store in a directory with mode `0775` or `0777` is refused.
- **Input files of `import` and `restore`:** they are read whatever their mode or owner. A CSV export from another password manager holds plain passwords, so delete it after the import.
- **To fix a store:** run `chmod 700` on the directory and `chmod 600` on the files in it. First make sure that nobody else has changed them. Do this only for a directory that holds nothing but the store, never for a shared one such as `/tmp`. Move the store to its own directory instead.
- **FAT mounts** store no modes. The system makes them up from the mount options, and with some options, such as `showexec`, also from the file name. Unless a new file gets `0600`, no store or backup can be made there. A new store directory can be left behind empty.
- **Windows:** every command that uses a store or a backup stops with one `ERR_PERM` message before it reads a password, starts a process or touches a file. Windows has no POSIX modes, and the tool can't set an owner-only access list. Only `gen` is not refused. We test this by simulating a Windows current directory on Linux, not on Windows.
- **Unreadable current directory:** the tool recognizes Windows by its current directory. When it can't read that, for example because the directory was deleted or unmounted or its path is too long, it refuses the same commands, also for a store with an absolute path. Run it from another directory.

**Old stores:** `init` and `restore` refuse a directory that has an anchor or a slot, also a slot without an anchor. With `--force` they replace the store and remove its old slot before they report success. Freed disk blocks are not erased, and backups stay.

**Backups:** keep them outside the store directory. `backup` and `restore` refuse a backup file in that directory or below it, also through a link, because a change of the store could overwrite it. This check walks up the parent directories through `..`, which makes the path longer at each level, so a backup file whose real path is near the path length limit of the system (4,096 bytes on Linux), or shorter but very deeply nested, can be refused with `ERR_IO`, which changes nothing on disk.

**Crashes and power failures:** each file is synced before it is renamed into place, and its directory after that. A change goes to the slot that `anchor.txt` on disk does not name, and that slot is complete before `anchor.txt` names it, so an interrupted change leaves the old or the new store, as far as the disk honors a sync. It can also leave a `0600` file with `.tmp.` in its name, which is never read and can be deleted. Two cases are not covered: `--force`, which can leave no usable store when it is interrupted or a write or sync fails (run the same command again), and the directory entries of a new store directory and its parents, which are not synced.

**Two changes at once:** the tool doesn't lock the store. A command that finds another change on disk since it read the store stops with `ERR_CONFLICT` and writes nothing. Two that write at the same moment can still damage the store, so run one at a time.

## Verification & Quickstart

```sh
export PATH="$PWD/build:$PATH"
make test-os-vault       # Vault core, blind agent auth, hardware UV & sync suites
make verify-alienvault   # Init-only Lean 4.36.0 access & PQ sync proofs (0 sorry)
```

## Architecture & Historical Design Docs

- [AlienKey v2.1 Post-Quantum Hybrid Amendment (`AOSVLTSYNC2`)](../designs/os/alien-os-vault-v2-pq-design.md): Mandatory `X25519 + ML-KEM-768` epoch wrapping, `Ed25519 + ML-DSA-65` quorum finality, and anti-downgrade ratchet.
- [AlienKey v2 Design Amendment (`AOSVLT2`)](../designs/os/alien-os-vault-v2-design.md): Zero-leakage import/export, emergency recovery (`AOSVLT-RK1`), COSE hardware `UV = 1` unlock, and E2E multi-device delta sync.
- [AlienKey v1 Core Vault Design (`AOSVLT1`)](../designs/os/alien-os-vault-design.md): Original domain isolation, blind agent authorization, and v1 container specification.
