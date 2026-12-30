# Repository Agent Instructions

This repository follows the canonical Alien engineering standards defined in
`alienlang/alien`. Read the upstream instructions and relevant role playbooks
before making changes:

- [Alien AGENTS.md](https://github.com/alienlang/alien/blob/main/AGENTS.md)
- [Zero-C Rule (mandatory)](https://github.com/alienlang/alien/blob/main/AGENTS.md#zero-c-rule)
- [Performance playbook](https://github.com/alienlang/alien/blob/main/docs/agent-roles/perf.md)
- [Compiler playbook](https://github.com/alienlang/alien/blob/main/docs/agent-roles/compiler.md)
- [Reviewer playbook](https://github.com/alienlang/alien/blob/main/docs/agent-roles/reviewer.md)
- [Language migration playbook](https://github.com/alienlang/alien/blob/main/docs/agent-roles/burndown.md)
- [Docs and CI playbook](https://github.com/alienlang/alien/blob/main/docs/agent-roles/docs-ci.md)

## Repository-Specific Boundaries

- Replace this section with the exact scope, ownership boundaries, and
  domain-specific verification commands for this repository.
- Keep all source code, scripts, bridges, and tests in Pure Alien (`.aln` or
  Typed Alien-S `.als`). Follow the mandatory
  [Zero-C Rule](https://github.com/alienlang/alien/blob/main/AGENTS.md#zero-c-rule):
  zero new C or C++ (including generated `.c` shims or new C-compiler
  production or bridge compilation pipelines) outside language comparisons and
  bootstraps without explicit maintainer approval; pre-existing C/C++ may only
  be maintained, shrunk, or deleted, and linker or verification harnesses over
  pre-existing C/C++ (introducing zero new C/C++) remain allowed per the root
  rule. Any unavoidable non-C ecosystem-specific exception (for example
  `Formula/*.rb` in a Homebrew tap) must be explicitly declared in
  `.alien-repo.sexp`.

## Mandatory Upstreaming Policy

- General-purpose improvements to the Alien language, compiler, standard
  library, runtime, or shared developer tooling MUST be upstreamed to
  `https://github.com/alienlang/alien`.
- Do not fork or keep private copies of general Alien compiler, stdlib, or
  runtime fixes in this repository. Pin the upstream commit SHA in `ALIEN_REV`
  and update it once the upstream fix lands on `alienlang/alien` `main`.

## Hooks, Checks, and Commit Discipline

- Run `make ALIEN_DIR=/path/to/alien install-hooks` once per clone or worktree
  to install the immutable trusted hook snapshot and Alien toolchain outside
  the working tree.
- Run `make ALIEN_DIR=/path/to/alien check` and `make test` before pushing.
- NEVER pass `--no-verify` or bypass `pre-commit` / `pre-push` checks.
- Use clean 7-bit ASCII English everywhere: zero em dashes, zero en dashes,
  and zero Markdown or HTML tables.
- Keep every source file at or below 3,000 physical lines, every function at
  or below 150 lines (target 80-100) with a 1-2 line `;;` docblock directly
  above it, and every directory at or below 50 direct tracked files (with a
  no-growth ratchet for pre-existing legacy directories and strict `<= 50` on
  `--bootstrap`).
- Format all `.aln` and `.als` files with `alien-fmt --check`.

## Canonical Commit Identity and Private Review

- Author and Committer identity:
  `Yariv Sadan <12111+yariv@users.noreply.github.com>`
  (or an email explicitly allowlisted via `ALIEN_ALLOWED_AUTHOR_EMAILS`).
- Bot-authored commits must include:
  `Co-authored-by: alienlang-bot[bot] <373006809+alienlang-bot[bot]@users.noreply.github.com>`
- Independent review still gates every push, but the record stays in
  private review tracking. Public commits must not include
  `Reviewed-By:`, `Author-Families:`, or `Provider-Block-Fallback:`
  trailers, and they must not name review models or providers. The gate
  rejects those trailer keys fail-closed in any spacing or case.
- Pin the exact upstream `alienlang/alien` commit SHA in `ALIEN_REV` so local
  development and CI build against the same verified toolchain revision.
