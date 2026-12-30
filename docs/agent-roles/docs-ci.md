# Documentation, CI and Contributors

Follow [root rules](../../AGENTS.md), the [writing guide](../writing-style-guide.md) and the [topic map and hygiene checks](../agents/docs.md). Use ASCII English, no em or en dashes, no Markdown or HTML tables. Use nested bullets with one result per line.

## Write for Developers

- Keep code examples at 78 columns or fewer. Wrap long signatures and put `where` clauses on their own lines. Put each `let` or `let_par` binding on a separate line. Indent nested UI trees and long calls vertically. Apply the same rule to Alien-H, canonical Alien and rendered examples. Preserve strings, syntax and behavior; label rewrapped output and check it against its source.

- Start reports with **At a Glance**: relative gains only, then absolute measurements, matched baselines and limitations below. Link every cited commit to its GitHub commit page, never a bare hash. Keep README and user guides timeless: no hashes, sprint dates, wave or round labels. Put history in the [changelog](../CHANGELOG.md) and `docs/changelog/YYYY-MM-DD.md`.
- Put tested quickstarts, API workflows, real examples and deployment steps first. Show headline benchmarks, Light/Dark visuals and real demos near the top. Link first mentions to exact sources or anchors. Move ABI, bytecode, wire details and proof inventories into bidirectionally linked `docs/internals/<pillar>-internals.md` appendices. Avoid single-rival sections, opcode lists and bug lists in README.
- Keep public specs, proposals, roadmaps, benchmark analyses and audits canonical in GitHub. Use `docs/designs/<domain>/<kebab>.md` or `docs/reports/<kebab>.md`, indexed from the [docs directory](../README.md). Keep review notes concise in private review tracking, PR reviews or docs, and never in public commit trailers. Update the style guide when preferences change.
- [AlienDB](../db.md) uses AlienQL (AQL) only. Show native AQL, not a second SQL front end. Document optional modules separately and keep heavy features out of default imports.
- Test examples and flags live. Check links, anchors, symbol lines, counts, guides and generated blocks together. Regenerate, never hand-edit charts or benchmark markers. Use `make sync-doc-links` after source moves. Run both doc freshness checks in the [verification checklist](reviewer.md).

## New and Sibling Repositories

- Create new repositories from the [canonical template](../../tools/repo-template/README.md), not from a blank repository. Use the published `alienlang/alien-repo-template` mirror when available; `tools/repo-template/` is the source of truth.
- Keep root `AGENTS.md`, `README.md`, `LICENSE`, `.gitignore` and the exact upstream `ALIEN_REV` pin. In `AGENTS.md`, link to the [upstream instructions](https://github.com/alienlang/alien/blob/main/AGENTS.md) and relevant role playbooks. Document only repo-specific rules locally. Send general Alien improvements upstream instead of carrying a local fork.
- Retain `.githooks/pre-commit`, `.githooks/pre-push`, and `Makefile`'s `install-hooks` target. Install the manifest-verified read-only snapshot against the pinned toolchain and run `make check` and `make test` before publishing. Never use `--no-verify` to bypass a failing gate.
- Retain the Pure-Alien `tools/scripts/check_pre_push.aln` and its helper, and keep the active `.github/workflows/pre-push-gate.yml` identical to `tools/ci/pre-push-gate.yml`. The PR gate uses trusted-base scripts and policy, not the candidate's. Test template changes with `make test-repo-template` in the upstream repository.

## Verify What Ships

- Reserve SVGs for branding, icons and numeric charts. Keep architecture and scorecards selectable. Use theme-aware `picture` elements and equal-height reflowing panels. On a 390px phone compute `font_size * min(1, 358 / viewBox_width)`. Require at least 12px for notes, 13px for body and 15px for titles. Check both themes for clipping.
- Follow the [mobile and showcase gates](../agents/mobile-embedded.md). Capture real iOS and Android widget screenshots. On mobile performance or capture changes, record live timings and pinch zoom on both platforms. Rebuild iOS, Android and combined AlienTouch iteration GIFs. Verify `--check`, inspect keyframes for alignment and 2.4x zoom, sync [Touch](../touch.md) and coordinate README updates. Refresh every changed interactive demo's live Pure Alien showcase GIF in the README and owning guide.
- Use one pure gesture arbiter for taps and vertical, horizontal or chrome scrolling. Allow 8-10px slop before interception. Property-test that taps with up to 8px jitter fire once, chrome and feed never move together and upward scroll away from the top never reveals chrome.
- Replay noisy taps, drags, flings, nested swipes and modal flows in touch-enabled WebKit and Mobile Safari on iOS Simulator. Mirror on native iOS and Android. Check real state transitions, clean Wasm boot, hit testing, targets at least 40px, no overflow, overlap or unexpected layout changes. If unavailable, report `[SKIP]` with reason and run local Node, Chromium and Wasm checks. Never claim Safari passed or publish an unverified interaction.

## Respond and Give Credit

- Reply promptly and warmly. Thank authors, explain the plan before work, then post verified before/after results and clickable fixes or design links on the originating issue or PR. Fix clear bugs, regressions, flakes and docs gaps autonomously. Answer usage questions. Close completed issues inviting follow-ups. Escalate large or potentially bloating proposals before committing to them.
- Verify every new or updated external PR locally in isolation and follow the [review gates](reviewer.md). Fix straightforward guards, formatting, tests and wiring directly. Summarize changes at merge. Ask the author for major redesign, scope splits or decisions requiring their intent.
- Preserve authorship and co-authors. Credit every issue and PR contributor by public GitHub handle and linked contribution in daily and summary changelogs, without a cap. Credit inspiring open-source projects with repository links in commits and changelogs. Implement independently, never copy verbatim.
- Use `alienlang-bot[bot]` for project GitHub automation and include its `Co-authored-by:` trailer on agent commits, following the [commit rules](../agents/review.md#5-public-commit-hygiene--mechanical-git-hooks). The root gate requires the exact line once on every checked commit from the maintainer's author address, merges included, and skips that check only under `--skip-review-trailer`. Outside contributors don't need it. The bot identity discloses automation. Do not repeat an AI disclaimer when posting as the bot.
