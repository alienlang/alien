# Relocatable Alien Toolchains

Status: approved (v3) after independent three-way review.

## Package Contract

Distribute existing tools, not a new compiler backend. Require `alien-linux-x86_64.tar.gz`, `alien-linux-aarch64.tar.gz`, `alien-darwin-arm64.tar.gz` and `SHA256SUMS.txt`. Each archive has one `alien/` root with `bin/{alien,alien-compiler,alien-run,alien-fmt}`, `lib/`, `README.md`, `LICENSE-MIT`, `LICENSE-APACHE` and `VERSION` (one tag and a newline). No checkout or network access is needed to compile. macOS requires Apple command line tools to link.

- `alien --version` alone prints `alien <tag>` or `alien dev` outside a package. No JSON combination. A packaged Linux ARM64 CLI must default to ARM64. Preserve explicit targets, explicit library roots, module path checks and checkout behavior. Never use the working directory as an implicit install prefix.
- Resolve the executable through `/proc/self/exe` on Linux. On macOS trust the invoking shell's `argv[0]` and user's absolute PATH entries, as when selecting the command itself. Canonicalize paths including symlinks, searching only trusted absolute PATH entries for a bare command. Fail closed on unresolved package paths. These unprivileged tools do not defend against a malicious launcher that controls arguments or environment. Do not use a project-local executable or library as a fallback for a missing package component.
- Discover `../lib` for the CLI and runner separately from the runner's checkout cache. Installed scripts use a per-user cache, never the installation prefix. Hold the script-only language server until its stdio and sibling tool discovery work without checkout or current-directory probes.
- Reserve `darwin-x86_64` and `windows-x86_64` (zip with `.exe` tools). Intel macOS lacks a backend. Windows compiler builds currently require unavailable JIT capabilities. Isolate experimental probes; never ship assets, dependencies or formula branches until host verification promotes a target to required.

## Trust and Publication

Maintainers control tags and workflow write access. Accept only canonical numeric `vMAJOR.MINOR.PATCH` tags for stable releases and `vMAJOR.MINOR.PATCH-rc.N` for prereleases (decimal components, no leading zeroes). Both triggers derive prerelease status from the suffix. Dispatch from main targets an existing tag and must supply a matching prerelease flag. Never change an existing release's status on retry. Bind push events and builds to the tag's immutable commit, require ancestry on main and recheck the tag before publication. Only release reviewed commits. Build jobs are read-only. Separate the write job, limit optional credentials to their destinations and never evaluate input as shell code.

1. Cold-bootstrap on Linux x86-64, require exact Stage-2 == Stage-3, cross-build ARM64 Linux and cross-compile the Apple seed for native linking. Extract and exercise every required archive on its own host before publication. Missing, extra or corrupt assets block publication.
2. Serialize releases. Verify draft downloads against the complete local manifest before making a release public. Never overwrite public assets. On retry verify tag, release identity, exact inventory and downloaded bytes against the published manifest, not a fresh macOS build. Feed only those verified downloads to downstream jobs.
3. Never move a stable channel backward, even on initial publication or manual dispatch. Compare numeric versions under serialization, skip older versions, and reconcile equal versions without replacing published packages. Prereleases never update latest, npm, Homebrew or Pages. Missing credentials skip only the relevant channel.

## Distribution Boundaries

- Use Pure Alien to stage packages and render `alienlang/homebrew-tap`'s `Formula/alien.rb` from the verified stable manifest. Select exact URLs and hashes per OS and CPU, reject unsupported platforms, install into `libexec` and expose the commands.
- Publish public `@alienlang/{linux-x64,linux-arm64,darwin-arm64}` before `@alienlang/cli` with provenance, initially by token and optionally via npm trusted publishing. Pin optional dependencies exactly, with no lifecycle scripts. The npm adapter resolves and spawns only the matching platform and version, failing on missing or unsupported packages. Stage `alien`, `alien-run`, `alien-fmt` and the `cli` alias for npm exec from one thin launcher.
- Allow only the two pre-toolchain installers and one npm launcher through the script freeze. Retain text, symlink, size and three-reviewer gates. Use HTTPS from `https://github.com/alienlang/alien/releases/`. Require a unique exact filename and SHA-256 match before extraction; a latest redirect race must fail closed. This detects corruption, not a compromised repository or publisher. Trust only maintainer-built archives.
- Stage privately on the destination filesystem, smoke before switching, serialize upgrades, preserve unrelated data and recover on failure. Make profile updates optional, quoted and idempotent. Mirror only the newest stable reviewed `install.sh` to `https://alienlang.github.io/alien/install.sh` by a path-scoped fast-forward commit preserving the existing Pages tree. Mirror and advertise `install.ps1` only after Windows promotion.

## Validation Plan

1. In wave 1, test moved tools from outside the checkout. Check exact version and run a fresh program importing a library module with both `alien --file ... --bin ...` and `alien-run`. Exercise direct, bare PATH, absolute and relative symlink invocations, an unrelated working directory with decoys, and explicit roots. Test spoofed `argv[0]` on Linux and trusted PATH lookup on macOS.
2. In wave 2, test installer tampering, failed upgrades, repeated installs, shell syntax and lint, formula parsing, Node and offline npm tarball installation with scripts disabled. Run PowerShell on Windows before promotion. Check out-of-order versions, retries and prerelease isolation on both tag pushes and dispatch.
3. In wave 3, independently verify the live inventory and hashes, repeat installation from the published URL and test the tap on a supported host. Document only successful channels. No compiler, runtime, proof or performance claims change.
