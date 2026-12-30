# Alien Repository Template

Starter template for new and sibling Alien repositories, synced from
`alienlang/alien/tools/repo-template/`.

## Quick Start

1. Clone this template and point `origin` at your repository.
2. Check out `alienlang/alien` at the commit SHA recorded in `ALIEN_REV`.
3. Build the Alien toolchain in your `alien` checkout (`alien`,
   `alien-compiler`, `alien-fmt`, `alien-run`, `alien-test`).
4. Install the immutable trusted Git hooks and run the gate:

```sh
make ALIEN_DIR=../alien install-hooks
make ALIEN_DIR=../alien check
make ALIEN_DIR=../alien test
```

## First-Commit Bootstrap

When initializing a brand-new repository before `refs/remotes/origin/main`
exists (zero `refs/remotes/origin/*` refs), the installed hooks run in
strict `--bootstrap` mode using the verified snapshot's own gate script,
Git's empty tree (`4b825dc642cb6eb9a060e54bf8d69288fbee4904`), and an empty
non-`.aln` allowlist so every initial file and commit is still audited
fail-closed. Once any `refs/remotes/origin/*` ref exists, the hooks require
`refs/remotes/origin/main` to resolve to an exact 40-hex commit SHA.

## Included Guardrails

- `AGENTS.md`: Links upstream Alien agent instructions, role playbooks,
  repo-specific boundaries, and the mandatory upstreaming policy.
- `.githooks/pre-commit` and `.githooks/pre-push`: `PATH`-hardened POSIX
  hooks pinned to a read-only, manifest-verified snapshot under
  `<git-common-dir>/alien-trusted-hooks.d/v-<sha256-16>` and
  `refs/remotes/origin/main`.
- `tools/scripts/check_pre_push.aln`: Pure-Alien gate enforcing OSS/IP/email
  and secret hygiene, canonical commit identity, no public review
  trailers on any commit, `alien-fmt --check`, `<= 3,000` LOC per file,
  `<= 50` direct files per directory (with a no-growth ratchet for pre-existing legacy directories
  and strict `<= 50` on `--bootstrap`), clean ASCII with zero dashes or tables,
  and non-`.aln`/`.als` drift protection across final and intermediate commits
  plus annotated tags.
- `.alien-repo.sexp`: Optional declarative allowlist for unavoidable
  non-`.aln` ecosystem files (for example `Formula/*.rb`). Active patterns
  are loaded strictly from the trusted base ref (`origin/main` or PR
  `base.sha`), never from unmerged staged or PR candidate changes.
- `.github/workflows/pre-push-gate.yml` (mirrored byte-identically at
  `tools/ci/pre-push-gate.yml`): Active trusted-base `pull_request_target`
  workflow that validates PR commits strictly from base-branch scripts
  without checking out or executing untrusted PR code.
- `.github/workflows/ci.yml`: Starter CI workflow checking out
  `alienlang/alien` at `ALIEN_REV`, installing hooks, and running `make check`
  and `make test`.
- `ALIEN_REV`: Exact 40-hex `alienlang/alien` commit SHA pinned by this repo.
