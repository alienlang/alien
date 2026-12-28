# Relocatable Alien Toolchains

Status: approved (v3) after independent three-way review.

## Package Contract

Distribute existing tools, not a new compiler backend. Require `alien-linux-x86_64.tar.gz`, `alien-linux-aarch64.tar.gz`, `alien-darwin-arm64.tar.gz` and `SHA256SUMS.txt`. Each archive has one `alien/` root with `bin/{alien,alien-compiler,alien-run,alien-fmt}`, `lib/`, `README.md`, `LICENSE-MIT`, `LICENSE-APACHE` and `VERSION` (one tag and a newline). No checkout or network access is needed to compile. macOS requires Apple command line tools to link.

- `alien --version` alone prints `alien <tag>` or `alien dev` outside a package. No JSON combination. A packaged Linux ARM64 CLI must default to ARM64. Preserve explicit targets, explicit library roots, module path checks and checkout behavior. Never use the working directory as an implicit install prefix.
- Resolve the executable through `/proc/self/exe` on Linux. On macOS trust the invoking shell's `argv[0]` and user's absolute PATH entries, as when selecting the command itself. Canonicalize paths including symlinks, searching only trusted absolute PATH entries for a bare command. Fail closed on unresolved package paths. These unprivileged tools do not defend against a malicious launcher that controls arguments or environment. Do not use a project-local executable or library as a fallback for a missing package component.
- Discover `../lib` for the CLI and runner separately from the runner's checkout cache. Installed scripts use a per-user cache, never the installation prefix. Hold the script-only language server until its stdio and sibling tool discovery work without checkout or current-directory probes.
- Reserve `darwin-x86_64` and `windows-x86_64` (zip with `.exe` tools). Intel macOS lacks a backend. The [Windows host build](../../multi-target.md#native-windows-x64-host-build) runs without a JIT but has run only under Wine. Isolate experimental probes; never ship assets, dependencies or formula branches until host verification promotes a target to required.

## Trust and Publication

Maintainers control tags and workflow write access. Accept only canonical numeric `vMAJOR.MINOR.PATCH` tags for stable releases and `vMAJOR.MINOR.PATCH-rc.N` for prereleases (decimal components, no leading zeroes). Both triggers derive prerelease status from the suffix. Dispatch from main targets an existing tag and must supply a matching prerelease flag. Never change an existing release's status on retry. Bind push events and builds to the tag's immutable commit, require ancestry on main and recheck the tag before publication. Only release reviewed commits. Build jobs are read-only. Separate the write job, limit optional credentials to their destinations and never evaluate input as shell code.

1. Cold-bootstrap on Linux x86-64, require exact Stage-2 == Stage-3, cross-build ARM64 Linux and cross-compile the Apple seed for native linking. Extract and exercise every required archive on its own host before publication. Missing, extra or corrupt assets block publication.
2. Serialize releases. Verify draft downloads against the complete local manifest before making a release public. Never overwrite public assets. On retry verify tag, release identity, exact inventory and downloaded bytes against the published manifest, not a fresh macOS build. Feed only those verified downloads to downstream jobs.
3. Never move a stable channel backward, even on initial publication or manual dispatch. Compare numeric versions under serialization, skip older versions, and reconcile equal versions without replacing published packages. Prereleases never update latest, npm, Homebrew or Pages. Missing credentials skip only the relevant channel.

### Dual-Workflow Exact-SHA Release Gate

`release.yml` (`resolve` job, least-privilege `contents: read` + `actions: read`) fails closed unless the most recent completed eligible (`push`, `schedule`, or `workflow_dispatch` inside `alienlang/alien`, never a `pull_request` or fork run) runs of BOTH `multi-target.yml` (requiring green `ci-summary`, `core-and-mt`, and `lean-provenance-gate`, rejecting docs-only runs) and `lean-verify.yml` (requiring green `lean-summary` and all 30/30 Lean shards) succeeded on the exact release commit SHA.

- **Releasing a commit without complete runs yet:** Pushing a `v*` tag automatically triggers both `multi-target.yml` and `lean-verify.yml` on that exact tag ref without cancelling any in-progress `main` run (or a maintainer may manually `workflow_dispatch` both workflows on that exact ref/tag). Wait for both workflows to finish green on the exact SHA, then dispatch or re-run `release.yml` **on the tag ref itself** (for example `gh workflow run release.yml --ref vX.Y.Z -f tag=vX.Y.Z -f prerelease=false`), NOT on `main` (`publish-npm` requires `refs/tags/v*` and is skipped when `release.yml` is dispatched from `main`).
- **Pre-split tags:** GitHub Actions evaluates `release.yml` from the tagged commit when triggered by tag push, so historical commits predating the split are not gated by this workflow unless protected by a repository tag ruleset.

## Distribution Boundaries

- Use Pure Alien to stage packages and render `alienlang/homebrew-tap`'s `Formula/alien.rb` from the verified stable manifest. Select exact URLs and hashes per OS and CPU, reject unsupported platforms, install into `libexec` and expose the commands.
- Publish public `@alienlang/{linux-x64,linux-arm64,darwin-arm64}` before `@alienlang/cli` with provenance, initially by token and optionally via npm trusted publishing. Pin optional dependencies exactly, with no lifecycle scripts. The npm adapter resolves and spawns only the matching platform and version, failing on missing or unsupported packages. Stage `alien`, `alien-run`, `alien-fmt` and the `cli` alias for npm exec from one thin launcher.
- Allow only the two pre-toolchain installers and one npm launcher through the script freeze. Retain text, symlink, size and three-reviewer gates. Use HTTPS from `https://github.com/alienlang/alien/releases/`. Require a unique exact filename and SHA-256 match before extraction; a latest redirect race must fail closed. This detects corruption, not a compromised repository or publisher. Trust only maintainer-built archives.
- Stage privately on the destination filesystem, smoke before switching, serialize upgrades, preserve unrelated data and recover on failure. Make profile updates optional, quoted and idempotent. Mirror only the newest stable reviewed `install.sh` to `https://alienlang.github.io/alien/install.sh` by a path-scoped fast-forward commit preserving the existing Pages tree. Mirror and advertise `install.ps1` only after Windows promotion.

## Windows Promotion Checklist

Windows is not a release target yet. The `windows-x64-stock` job of [multi-target CI](../../../.github/workflows/multi-target.yml) links and runs stock COFF programs and tests an enabled copy of [`install.ps1`](../../../install.ps1) against a local mirror. [`test_release_install.aln`](../../../tools/scripts/release/test_release_install.aln) runs in the same workflow and fails if the installer, `release.yml` and the npm stager do not publish `alien-windows-x86_64.zip` together. Promote in this order.

The offline check also holds the installer and the release workflow to rules that need no Windows host. `verify` and `publish` must give every script explicit Bash, because the check reads their brace lists as Bash. Every job may run only actions from the repositories the check knows, each written with a full commit SHA, and may call no reusable workflow, while a checksum or asset list may appear only in the known commands of its own job. A native Windows job can therefore use PowerShell, but it cannot hide asset selection in a composite action. The list holds repositories rather than reviewed revisions, so widen it only after reviewing what the new action can do to a release, and review a new revision of a listed action on its own. For `install.ps1`, the check pins cleanup order and ownership, rollback of only the junction moves a run completed, the order in which PATH changes, a request and read timeout on downloads rather than a total deadline (a download that keeps making progress can take longer), an installer step that runs unconditionally, and a denylist of PowerShell 7 syntax that Windows PowerShell 5.1 cannot parse.

Only a real Windows run proves the rest:

- Both PowerShell versions parsing and running the script, including .NET Framework zip entries, junctions, the registry, an open-handle lock, and a native smoke test. The job uses stub tools and a local mirror, so it says nothing about the real compiler, the shipped library, TLS, redirects, proxies or a socket that dies part-way. Step 9 below covers the public download.
- Recovery from the states a killed run can leave, and refusal while another process holds the lock. The job builds those states directly and holds the lock itself, which doesn't exercise a power cut or a race between two installers for different roots editing the same user PATH.
- Paths as Windows really stores them. The job covers a space, an apostrophe and a letter outside ASCII, while junctions still need a local drive that supports them. Long paths, mapped network drives and other filesystems stay untested, and a successful PATH broadcast doesn't show that a running terminal picked the change up.

### Green Actors

Do this in the change that opens the public `--acr --target x86-64-pc-windows-msvc` route, not after it. The [design](alien-acr-win64-design.md) requires the native suite in CI first.

1. Move the two jobs of [`windows-acr.yml`](../../../.github/workflows/windows-acr.yml) into both copies of `multi-target.yml` and delete the draft. The concurrency group and manual dispatch of that workflow then apply. The provenance check in `bench/verify/rv_provenance.aln` sets limits:
   - Leave `bootstrap-and-crossbuild` as it is. Its text is pinned.
   - Do not call a reusable workflow. Only known actions may run.
   - Give artifacts literal names and drop `overwrite:`. The matrix legs cannot share one name, so print child output to the log after a failure instead of uploading it.
2. Replace the cold bootstrap in the Linux job with the `linux-x64-build` artifact, as `win64-stock-crossbuild` does. This needs no cache and tests the compiler that every other job tests.
3. Add both jobs to the `needs` list and the result loop of `ci-summary`. Point the workflow path in `check-test-hygiene.aln` and its fault tests at the new location, and keep the `sources=(...)` list and the live runner's build line that it reads.
4. Use `windows-2025` instead of `windows-latest`, so that a new Windows version arrives in a reviewed commit. The label selects only the Windows version. GitHub still updates the tools on that image, so log the resolved SDK, MSVC and LLVM versions, as `windows-x64-stock` does.
5. Do not hard-code the number of passing cases in the workflow. Let the runner print its registered total and compare against that, or every new case breaks the job. Allow only the exact `fiber-abi/strict-cet` skip.
6. Report that skip as a `::warning` annotation as well as in the summary. A green hosted run without shadow stacks is not CET evidence. Before enablement and every release, record a passing `--require-cet` run on hardware with strict shadow stacks, with OS, CPU, SDK and linker versions.

### Release Archive

Start only when the native Windows `alien.exe`, `alien-compiler.exe`, `alien-run.exe` and `alien-fmt.exe` build from the assembled compiler.

A dispatch from `main` runs the current workflow on an older tag. After promotion, such a retry of an earlier tag would demand a zip that its source cannot build and its published release does not have. Either let `resolve` read the promotion state from the tag's own `install.ps1` and derive the asset list from it, or refuse that case and retry earlier tags from their exact tag ref. Test a tag from each side of the change.

1. **`bootstrap`:** Cross-build the four hosts as COFF objects into `seeds/win/`.
2. **New `native-windows` job on `windows-2025`:** Do not add a matrix row, because the Unix steps rely on `tar`, symlinks and execute bits. Set `core.autocrlf` to `false` before checkout so that `lib/` matches the other archives byte for byte. Link with the SDK, write `VERSION` with one LF and use the layout of the package contract with `.exe` tools.
3. **Zip format:** Create it with `[IO.Compression.ZipFile]` in PowerShell 7. `Compress-Archive` in Windows PowerShell 5.1 can write backslashes, which `install.ps1` refuses.
4. **Relocation:** Unpack into a path with a space and a non-ASCII letter, outside the checkout. Repeat the version, import, decoy library, `--bin`, `alien-run` and `alien-fmt` checks of the Unix job. Upload `archive-windows-x86_64`.
5. **`verify`:** Add the new job to `needs` and the zip to the exact inventory. The `alien-*.tar.gz` glob that writes `SHA256SUMS.txt` would omit it. Then run the enabled `install.ps1` on Windows under both PowerShell versions against the verified files, and make `publish` depend on that job.
6. **`publish`:** Add the zip to the asset name list, both `sha256sum | cmp` lists and the release notes. Keep the order identical to `SHA256SUMS.txt`. Write literal names or flat brace lists, because the release state check refuses operands it cannot evaluate, such as variables.
7. **`stage_release_packages.aln`:** It requires exactly three archives and three checksums, so an unexpected zip stops both npm and Homebrew. Accept and verify the zip without adding a formula branch. Keep the npm `win32-x64` package a separate decision.
8. **`install.ps1`:** Replace the last line with `Install-Alien (-not $NoModifyPath)` and update the header. In `windows-x64-stock`, remove the refusal check and expect the call instead of the `throw`.
9. **After the first release:** Install it from the public URL under both PowerShell versions, which also tests TLS and redirects. Only then mirror `install.ps1` to Pages and document it in the [install guide](../../install.md).

## Validation Plan

1. In wave 1, test moved tools from outside the checkout. Check exact version and run a fresh program importing a library module with both `alien --file ... --bin ...` and `alien-run`. Exercise direct, bare PATH, absolute and relative symlink invocations, an unrelated working directory with decoys, and explicit roots. Test spoofed `argv[0]` on Linux and trusted PATH lookup on macOS.
2. In wave 2, test installer tampering, failed upgrades, repeated installs, shell syntax and lint, formula parsing, Node and offline npm tarball installation with scripts disabled. Run PowerShell on Windows before promotion. Check out-of-order versions, retries and prerelease isolation on both tag pushes and dispatch.
3. In wave 3, independently verify the live inventory and hashes, repeat installation from the published URL and test the tap on a supported host. Document only successful channels. No compiler, runtime, proof or performance claims change.
