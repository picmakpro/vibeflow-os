<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/readme/logo-dark.svg">
  <img alt="VibeFlow" src="docs/readme/logo-light.svg" width="72">
</picture>

# VibeFlow OS

**English** · [Français](./README.fr.md)

### You talk. The team ships. You validate.

A Claude Code plugin for spec-driven agentic development. One agent reads your intent, a team
of agents challenges, plans, builds and proves the work, and machine gates check it.
Nothing is done without proof, nothing merges without you.

[![Version](https://img.shields.io/badge/version-2.77.0-2563eb)](./VERSION)
[![Runtimes](https://img.shields.io/badge/runtimes-Claude%20Code%20%7C%20Codex%20%7C%20kimi--code-7c3aed)](#other-runtimes)
[![Modules](https://img.shields.io/badge/modules-19-16a34a)](#modules)
[![License](https://img.shields.io/badge/license-source--available-64748b)](./LICENSE)

[How it works](#how-it-works) · [Proof](#done-means-proven) · [Team](#a-team-not-a-chatbot) · [Memory](#memory-that-holds) · [Labs](#a-lab-for-any-domain) · [Install](#install) · [Manual](./manual/README.md)

</div>

https://github.com/user-attachments/assets/31709de8-a2c0-4e7c-b78e-8328f57e3f43

## Install

```bash
claude plugin marketplace add picmakpro/vibeflow-os
claude plugin install vibeflow
```

Then, inside Claude Code, run `/vibeflow-install`: it detects the scope, lets you pick modules,
and recaps every dependency before writing anything. Update with `/vf-update`. Codex and
kimi-code are covered [below](#other-runtimes); details in [INSTALL.md](./INSTALL.md).

New here? The [User Manual](./manual/README.md) walks you through installing, understanding and
running VibeFlow, without ever opening `.planning/` or `docs/`.

## How it works

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/readme/cycle-dark.svg">
  <img alt="The VibeFlow cycle: you ask in plain words; the team challenges the request, writes the spec, plans, builds and proves it, leaving a file on disk at each step; a fresh judge can send the work back; nothing merges until you validate." src="docs/readme/cycle-light.svg" width="100%">
</picture>

Say *"add Google sign-in"*. `vibeflow-head` reads the intent and launches the team. The request
is challenged with questions until it is clear, then it becomes a spec, a plan with tests first,
atomic commits, and a verdict from a judge that did not write the code. Every step leaves a file
on disk, so a session can die without the project losing ground. The last step is yours.

→ [The cycle, step by step](./manual/en/04-development-cycle/the-cycle-at-a-glance.md)

## Done means proven

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/readme/gates-dark.svg">
  <img alt="Machine gates: a claim of done goes through tests, machine gates and a fresh judge; the first test fails, the fix makes it pass, then every gate exits 0." src="docs/readme/gates-light.svg" width="100%">
</picture>

A green that cannot turn red proves nothing. Tests are written red first, `check-*.sh` gates run
in CI, and the judge is never the author. The repo holds itself to the same rule: 282 suites run
on every push to main (a pull request plays those of the areas it touches, ADR-078), and a "fresh lab" job installs the baseline into an empty lab that must pass its
own gates with zero intervention.

→ [The machine gates](./manual/en/07-under-the-hood/the-machine-gates.md)

## A team, not a chatbot

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/readme/team-dark.svg">
  <img alt="The team: vibeflow-head launches a mission manager; workers run in parallel and send back typed reports; the reviewer never reviews its own work; a node that touches security freezes until you decide." src="docs/readme/team-light.svg" width="100%">
</picture>

*"Do steps 3 to 5, I'm back tomorrow."* Past a threshold, a mission manager takes over on the
team-kernel: it plans the battle as a graph, runs workers in parallel and reads typed reports
instead of prose. Anything that challenges intent or security freezes the node until you
decide, even at 3 AM.

→ [How a long mission holds together](./manual/en/05-agent-team/a-long-mission.md)

## Memory that holds

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/readme/memory-dark.svg">
  <img alt="Memory: session 1 writes PROJECT.md, ROADMAP.md, STATE.md and agent memory to disk, then its context is gone; session 2 restarts from disk, nothing lost." src="docs/readme/memory-light.svg" width="100%">
</picture>

The context window fills and degrades; the disk does not. `PROJECT.md`, `ROADMAP.md`,
`STATE.md`, indexed registries and agent memory carry the project from one session to the
next. Every session restarts from a fresh disk, never from a compacted context, and every token
has a job: sonnet workers, digests, on-demand loading.

→ [Anatomy of an installed lab](./manual/en/07-under-the-hood/anatomy-of-an-installed-lab.md)

## A lab for any domain

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/readme/labs-dark.svg">
  <img alt="Labs: one baseline, conductor with the team-kernel and machine gates, carries dev, design, mobile, content, growth and business teams, plus the lab you create with /vf-new-lab." src="docs/readme/labs-light.svg" width="100%">
</picture>

VibeFlow is not dev-only. It builds labs, governed workspaces for design, content, growth,
business or your own domain, on the same kernel and the same gates. `/vf-new-lab` creates one,
and its skills are built by `skill-creator` with an eval loop.

→ [What is a lab?](./manual/en/02-concepts/what-is-a-lab.md)

## Modules

19 modules, each versioned with its own `CHANGELOG.md`. `conductor` is the mandatory baseline;
then you pick a dev lab from a preset (`dev`, `dev-mobile`, `dev-audite`, dependencies resolved
for you) or a tailor-made domain lab. Each module's README is its full documentation, with the
same structure everywhere. The `cockpit` module has two surfaces on the same read-only core: a local
web page (`/vf-cockpit`) and a terminal pane in the Claude Code session (`/vf-signal`), shown only
when `cockpit` is installed.

→ [Module catalog](./manual/en/03-modules/catalog.md) ·
[commands](./manual/en/06-reference/commands.md) ·
[skills](./manual/en/06-reference/skills.md) ·
[agents](./manual/en/06-reference/agents.md)

## Other runtimes

Claude Code is the reference. Install **and** usage are also measured end to end on two others:

| Runtime | Install | What you give up |
|---|---|---|
| Codex | `codex plugin marketplace add picmakpro/vibeflow-os`<br>`codex plugin add vibeflow@vibeflow-os` | Hooks. Needs `multi_agent_v2` and a trusted repository, both fail silently otherwise; set `VF_RUNTIME=codex` if `claude` is also installed. |
| kimi-code | No install channel: load an agent with `kimi --agent-file <path>` | Hooks. |

Every loss is declared at install time rather than hidden. Full list:
[Installing outside Claude Code](./manual/en/01-get-started/other-runtimes.md).

## Trust

- **Source-available**: public code and history, see [LICENSE](./LICENSE).
- **Auditable**: bash + `jq`, every script covered by its suite, **idempotent** install with a
  backup before any overwrite.
- **Zero plugin-level hooks**: nothing runs until you invoke it. Module governance hooks are
  written by `/vibeflow-install`, in plain sight.
- **Anti-hallucination by design**: routing relies on a factual index generated from disk;
  incomplete modules are flagged `proposable:false`, never sold.

## Releases

Semver per module, and a tagged root version on every release (`check-release-tag` is a gate).
The three latest are below; the full history lives in **[CHANGELOG.md](./CHANGELOG.md)**.

| Version | Date | Change |
|---------|------|--------|
| `v2.77.0` | 2026-12-05 | **Cockpit audited and extended (minor).** `cockpit` v1.5.0: one collector, one stream, one state route (Phase 79), team control room, timeline, agent card and cost (Phases 73, 74), traceability (Phase 76), activity laid on the code (Phase 75), security and robustness fixes from the cockpit audit, user-panel feedback; on phones the page appears in its final state and loads its scripts in parallel; the Code tab reads nested repositories. Workers end their mandate cleanly (#223, eight modules). Selective CI (ADR-078). Takes effect on a workstation after `/vf-update`. **282 suites.** |
| `v2.76.0` | 2026-11-06 | **Cockpit: work tracking, embedded terminal, Git and launch from cards (minor).** `cockpit` v1.4.0: work tracking and Team tab (Phase 69), embedded `vf-signal` mod (68), interface finishing in French (70), integrated terminal behind `--terminal` (71), closed spacing grid and "pastel" palette (71.5), launch work from the cards with a double gesture (72), read-only Git drawer and header (78), and a Project tab that reads varied planning formats (`**Depends on :**`, `Phase N — name`, `[X]`, CRLF) and reports the lines it did not understand; hardened `PATH` of child processes, phases run in worktrees seen, PTY guardian, Safari. `conductor` v1.53.2: one driver lock per phase, `/vf-update` offers the catalogue's new modules, `check-agents.sh` requires `TaskStop` (no orphan workers); `dev-orchestrator` v2.31.1 and the other modules take the `TaskStop` patch. Takes effect on a workstation after `/vf-update`. **190 suites.** |
| `v2.75.1` | 2026-11-03 | **French-style ROADMAP read by the cockpit (patch).** The Project tab reads `Phase N : name` (space before the colon, non-breaking included), `## Jalons`, `**Objectif**`, `**Dépend de**`; `Depends on` stops at the next field on the same line. New `vf-cockpit-drift.mjs`: format drift measured before reading, shown in the overview panel, with a unified patch towards the GSD template that is never written to disk (`cockpit` v1.0.1). **142 suites.** |
| `v2.75.0` | 2026-11-03 | **Cockpit (minor).** New module `cockpit` v1.0.0: local web cockpit of the lab, read-only on `127.0.0.1`, in French and live — Project tab (plan of the lab: milestones, phases, plans, requirements, missions, who is at work) and Code tab, local questions or to a confined `claude -p` agent; opened by `/vf-cockpit`. `dag.sh save()` now writes atomically (`conductor` v1.52.1, CKPT-11). The `CPV-GSD-IDS` test is compatible with gsd-core 1.20.0 (PR #190). Takes effect on a workstation after `/vf-update`. **142 suites.** |
| `v2.74.0` | 2026-10-29 | **Architecture gate and proposed phases (minor).** `check-phase-validation.sh`, `check-architecture.sh` and `vf-validation.sh` (`conductor` v1.52.0): a phase added outside the `solo` role is born "proposed" until a dev validates it, `vf-coder` and `vf-auto` refuse a proposed step (only a step missing from the ROADMAP lets them continue, any other indeterminate result stops), the head asks for a validated `ARCHITECTURE.md` before splitting into phases. `dev-orchestrator` v2.30.0, `planning-core` v2.10.0, `product-team-bundle` v1.1.0 (`vf-product-architect` worker). Phase 61, two humans on one repo: `vf-divergence-hook.sh` arms the divergence net (`post-merge` and `post-rewrite` hooks, never replacing a user hook, journal in the git dir) on the `product` and `dev` workstations, the installer arms, refreshes and removes it, and registry entries may carry a `Role` field (`consolidator` v1.12.0, `reference` v2.6.0). Takes effect on a workstation after `/vf-update`. **123 suites.** |
| `v2.73.1` | 2026-10-29 | **Lock guard judged in the worktree, `gsd-run.sh` rc 64 (patch).** `guard-driver-lock.sh` resolves the directory a `cd <worktree> && git commit …` lands in and judges that checkout's index instead of the main tree's untracked files (same-repository checkouts only; `;`, subshell, variable, `||`, `-C` fall back to the previous judgement); `gsd-run.sh` returns 64, not 1, when `HOME` and `CLAUDE_CONFIG_DIR` are both absent (`conductor` v1.50.4, `dev-orchestrator` v2.29.1). Advances #166. Takes effect on a workstation after `/vf-update`. **116 suites.** |
| `v2.73.0` | 2026-10-29 | **Product bundle (minor).** New module `product-team-bundle` v1.0.0: product team (manager, BRIEF analyst, PRD PM, `prd-gate` judge with threshold 80, `check-prd.sh` gate), `vibeflow-product` front door and `/vf-product` skill, visible to the `product` and `solo` roles. Stays `proposable: false` until a real run. `planning-core` v2.9.0 (product template), `dev-orchestrator` v2.29.0 (the head points to `/vf-product` at the `product` role). |
| `v2.72.0` | 2026-10-29 | **GitHub issues closure (minor).** `driver-lock` works under uutils coreutils (Ubuntu 26 runner: `ln -sn`, `mv -T` before the BSD fallback); `framework-version.sh drift` compares the lab to the plugin cache instead of to itself; `vf-optional-agents` frontmatter key for agents of optional modules; `gsd-run.sh` launches gsd-tools by path (rc 64 without an engine) and `ensure-deps.sh` derives the project scope from `./.claude/gsd-core`; managers no longer busy-wait on workers; `reindex.sh` keeps the registry mode; sourced libs are no longer counted as non-executable; persistent design-plugin exclusion (`VF_DESIGN_SKIP`, `.vf-design-skip`); the install engine backs up and reports overwritten local patches and announces the `settings.local.json` routing (`conductor` v1.50.3, `dev-orchestrator` v2.28.5, `consolidator` v1.11.4, `infrastructure-audit` v1.3.7, `design-orchestrator` v1.5.16, `mobile-test` v1.0.5, 10 doc patches). Closes #47, #52, #81, #165, #167. **114 suites.** |
| `v2.71.2` | 2026-10-23 | **Audit, duplicates and doc fixes (patch).** `infrastructure-audit` no longer returns INDETERMINATE under `--strict --no-tests` when no suite exists; `detect-duplicates.sh` passes titles to Python on standard input and reports failures (`errors` field, exit code 2); the start-up signals table of the `dev-orchestrator` agent follows the real hook text; `driver-lock` comments describe the guard outside the root (`conductor` v1.50.2, `consolidator` v1.11.3, `dev-orchestrator` v2.28.4, `infrastructure-audit` v1.3.6). |
| `v2.71.1` | 2026-10-23 | **Windows fixes, audit and bootstrap (patch).** UTF-8 mode is now unconditional under `-I` and the two large hook programs no longer go through the command line (Windows caps it at 32,767 characters); `infrastructure-audit` gains `--no-tests` and returns INDETERMINATE under `--strict` when suites are skipped; `driver-lock` refuses a sub-folder with no `.planning/` of its own; the session bootstrap points to `/vf-dev`; `check-gsd-config` spares VibeFlow's own keys (`conductor` v1.50.1, `consolidator` v1.11.2, `design-orchestrator` v1.5.15, `dev-orchestrator` v2.28.3, `infrastructure-audit` v1.3.5, `planning-core` v2.8.3). |

<details>
<summary><strong>Methodology references (ADR / LRN)</strong></summary>

- **ADR-032** — 4-pillar memory consolidation system
- **ADR-035** — AI-Safe software architecture doctrine
- **ADR-053** — Swarm layer: driver lock + DAG + typed reports
- **ADR-055** — Altitude boundary lab planning ↔ dev engine
- **ADR-056** — Runtime support vigilance
- **ADR-057** — Tooled boundaries with third-party bricks
- **LRN-101** — "Minimal agent + composable skills" pattern
- **LRN-106** — Audit before fix

Main lab (private): [vibeflow-lab](https://github.com/picmakpro/vibeflow-lab) — structural changes are tested there before release.

</details>

---

## Authors

- **[@picmakpro](https://github.com/picmakpro)** — creator of the VibeFlow methodology and repo owner. Laid the project's foundations and remains the guardian of its doctrine: the governance backbone (`conductor`, `planning-core`, `consolidator`), the scriptural hooks and guards that keep every lab honest. VibeFlow's identity — governance enforced by tools, not by prose — is his.
- **Samuel Neveu — [@samuel-neveugall](https://github.com/samuel-neveugall)** — the project's driving force day to day: main contributor and release driver. Built the entire development side (`dev-orchestrator`, `design-orchestrator`, `mobile-test-team`), led the agentic pivot and the team-kernel, and steers the framework's evolution — including its migration onto the `@opengsd/gsd-core` engine.

## Contributing

Contributions are welcome — no need to be a collaborator: fork, branch, open a pull request.
Read [CONTRIBUTING.md](./CONTRIBUTING.md) (workflow, tests, licensing of contributions), the
[Code of Conduct](./CODE_OF_CONDUCT.md), and report vulnerabilities privately as described in
[SECURITY.md](./SECURITY.md).

## License

Source-available under a proprietary license — see [LICENSE](./LICENSE). Public code and
history; training students get a private-reuse right; redistribution and resale prohibited.
The `skill-creator` module reuses original Anthropic content under the MIT license.
