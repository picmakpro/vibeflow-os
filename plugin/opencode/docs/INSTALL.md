# Installing VibeFlow on OpenCode

> Français : [INSTALL.fr.md](INSTALL.fr.md)

This guide installs the OpenCode V2 edition of VibeFlow, sets up the model providers, measures how well a model is adopted
and describes the removal. It ends with the limits of the edition: read them before relying on it. Whatever has not been
measured is written as such.

## 1. OpenCode V2 first

The edition requires OpenCode 2.4 or later. Install V2 with the official line or with Homebrew:

```
curl -fsSL https://opencode.ai/v2/install | bash
```

```
brew install opencode
```

Check the version (2.4 or later):

```
opencode --version
```

A V1 installed through npm is removed first:

```
npm uninstall -g opencode-ai
```

V1 is not supported: the plugin refuses to load under a version older than 2.4.0.

## 2. One-command installation

As long as no release tag exists, the channel follows the edition's branch:

```
opencode plugin add 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'
```

After the first `vX.Y.Z` tag, the channel follows major version 2:

```
opencode plugin add 'github:picmakpro/vibeflow-os#semver:^2::path:plugin/opencode'
```

OpenCode rechecks the branch every 24 hours: a commit pushed to the branch reaches you without any action on your part.
`opencode plugin add` writes to the global configuration only (there is no project variant), keeps the string exactly as
typed, and returns 0 if it is already present. The branch must be pushed to the repository for this channel to work.

## 3. The install.sh bootstrap

`install.sh` performs the two previous steps (OpenCode V2, then the plugin), with your confirmation. It is downloaded to a
file, read, then run: never through a pipe.

```
curl -fsSL -o install.sh https://raw.githubusercontent.com/picmakpro/vibeflow-os/feat/opencode-edition/plugin/opencode/install.sh
```

```
less install.sh
```

```
bash install.sh --dry-run
```

```
bash install.sh
```

`--dry-run` prints the commands without running any. The other options: `--yes` (non-interactive consent), `--ref <ref>`
(repository reference: the branch, then `semver:^2`), `--uninstall` (section 9), `-h`. Exit codes: 0 done or nothing to do,
1 failure, 3 confirmation missing or state not verifiable (never a success), 64 usage.

The bootstrap installs OpenCode only after your confirmation: through Homebrew if it exists, otherwise by downloading the
installer to a file whose size and sha256 it prints, then running it after a second confirmation. A V1 installed through npm
is left alone: it prints the removal command (section 1) and exits with code 3. If the plugin is already in the global
configuration, it says so and calls nothing.

## 4. The first /vf-init

In OpenCode, run the native command:

```
/vf-init
```

It checks the OpenCode version and that the plugin is loaded, shows you in a dry run what installing the gsd-core engine
would do, then asks: global scope (recommended), project scope, or cancel. A refusal changes nothing. Once you confirm, it
installs the engine, then sets the subagent depth that VibeFlow requires:

```
{ "experimental": { "subagent_depth": 2 } }
```

A value already equal to or greater than 2 is left unchanged. `/vf-init` creates no lab agent or skill and touches no key.
It runs `gsd-new-project` only on your explicit request.

**Where to run it.** `/vf-init` is a native command: run it from the OpenCode TUI. Passed as the message of
`opencode run "/vf-init"`, it is not executed as a command (measured on 2.4.4: the model improvises the procedure). For a
scripted run, call the server API, `POST /api/session/<id>/command`, with a body such as `{"name":"vf-init","text":""}`
(measured with `{"name":"vf-models","text":"show"}`).

**What it writes.** In project scope, the engine lands in the `.opencode/` folder of the lab. Whatever the scope, gsd-core's
installer also writes `~/.gsd/defaults.json` in your home directory, outside the lab. The undo register of a project write
(`/vf-models` or the depth setting, section 7) is kept under `.opencode/` in the lab, never at its root. Finally, the
session-start guard creates `.claude/memory/` (and `.claude/.last-audit`) in the lab on the first turn of a session: an
OpenCode lab therefore contains a `.claude/` folder, because lab data keeps its `.claude/` paths (section 10).

## 5. Providers

- **Venice** (main): `venice` profile, `VENICE_API_KEY` variable. Its orchestrator is an uncensored Venice model; no judge
  uses one.
- **OpenRouter**: `openrouter` profile, `OPENROUTER_API_KEY` variable.
- **Direct**: `direct` profile, Z.ai, DeepSeek and Moonshot providers, `ZHIPU_API_KEY`, `DEEPSEEK_API_KEY` and
  `MOONSHOT_API_KEY` variables.
- **Local**: Ollama and LM Studio are discovered on their own by OpenCode V2, with no key and no network. You need a model
  that can call tools and a large enough `num_ctx`. No VibeFlow profile covers them: you set each agent's model by hand
  (section 7).

OpenCode's free models need no key, but several may retain the data sent to improve the model, and they are temporary: send
nothing sensitive to them.

## 6. Keys

Two ways, your choice. OpenCode's `/connect` command stores the key in its own authentication file. Otherwise, export the
provider's variable in the environment of the OpenCode process, with no value written in any file:

```
export VENICE_API_KEY=<key>
```

The five references accepted in a configuration are `{env:VENICE_API_KEY}`, `{env:OPENROUTER_API_KEY}`,
`{env:ZHIPU_API_KEY}`, `{env:DEEPSEEK_API_KEY}` and `{env:MOONSHOT_API_KEY}`. No VibeFlow tool writes a key value, and the
repository is scanned by a gate that rejects any key pattern. `{env:X}` is an empty string when `X` is not defined: `show`
(section 7) and the probe (section 8) report a missing variable.

Not measured: the priority between the `/connect` authentication file and the environment variable. It is read from V1
code (the file would win) and has not been verified on V2 (R19, Phase 93). Do not rely on it: register a key through one
way only.

## 7. Profiles and /vf-models

A profile sets the model of each role; the agents of a role inherit from it. Three profiles:

```
/vf-models venice
```

```
/vf-models openrouter
```

```
/vf-models direct
```

The command asks for the target (global by default, or project), shows the diff, then writes only after your confirmation.
The starting models, recorded on 2026-12-03:

| Role | venice | openrouter | direct |
|---|---|---|---|
| orchestrator | `venice/glm-5-3-flash-uncensored` | `openrouter/z-ai/glm-5.3` | `zai/glm-5.3` |
| coder | `venice/z-ai-glm-5-3` | `openrouter/z-ai/glm-5.3` | `zai/glm-5.3` |
| judges | `venice/deepseek-v4-pro-0813` | `openrouter/deepseek/deepseek-v4-pro-0813` | `deepseek/deepseek-v4-pro` |
| workers | `venice/deepseek-v4-1-flash-1017` | `openrouter/deepseek/deepseek-v4.1-flash-1017` | `deepseek/deepseek-flash` |
| title | `venice/mistral-small-3-2-24b-instruct` | `openrouter/openai/gpt-oss-120b` | `deepseek/deepseek-flash` |

An identifier can disappear from a provider's catalogue: the table is only a starting point.

**One-line override.** For a single agent:

```
/vf-models venice --set vf-coder=venice/z-ai-glm-5-3
```

Or by hand, with one line under `agents` in the configuration:

```
"vf-coder": { "model": "venice/z-ai-glm-5-3" }
```

The tool writes only for known agents: an unknown identifier is listed as "NON ÉCRIT" and refused by `--set`, because
OpenCode would otherwise create a phantom agent in primary mode.

**Fallback.** A role that misbehaves switches to its fallback model:

```
/vf-models venice --fallback coder
```

**Undo.** Each write records its previous values in a register next to the file (for the project target, under `.opencode/`
in the lab, never at its root), and the same call with `--undo` restores the previous state exactly (same target):

```
/vf-models venice --undo
```

**Read only.** `node "$VF_OPENCODE_ROOT/tools/vf-config.mjs" show venice` lists the models and the missing environment
variables, and writes nothing.

**Providers (opt-in).** `--with-providers` also declares provider settings: pinning the origin provider on OpenRouter, and
the request to cut Venice's own system prompt. Never by default. Not measured: that Venice actually cuts this prompt (R11,
P92-H-02) and that OpenRouter honours the pinning (R20, P92-H-04). Accepted by OpenCode does not mean effective. Also not
measured: that the model set through `agents.<id>.model` applies to agents registered by the plugin (P92-H-03). These three
points will be measured in Phase 93.

## 8. The probe

A model is adopted only after measurement:

```
/vf-model-probe --profile venice
```

For each role, the probe plays a recipe of at least twenty operations (`read`, `edit`, `write`, `shell`, subagents) over
two turns in a throwaway folder, and verifies each operation on disk, not on the model's word. It counts six kinds of
anomaly. Verdicts: `garder` (keep: every counter at 0, with the note "n = 1"), `basculer sur le repli` (switch to the
fallback: anomalies on two passes), `instable (non reproductible)`. Codes: 0 all measured and kept, 1 switch or unstable, 3
at least one model not measured or inconclusive (never 0), 64 usage.

Without a key for a provider, its models are reported **NON MESURÉ** (not measured), with the exact name of the missing
variable, and no verdict. The probe then plays the recipe on a free OpenCode model as a witness of the harness, labelled as
not valid for the targeted model: this witness is never a green light.

The throwaway folder is entirely synthetic (random tokens, a generated large file), but **its content and the instructions
are sent to the provider of the model being probed**, or to the free service for the witness, which may retain them. Run
the probe from a machine where you accept that.

## 9. Removal

Remove the plugin with the exact string found in your global configuration (OpenCode returns 0 even if the string is
absent), or let `install.sh` find it:

```
opencode plugin remove 'github:picmakpro/vibeflow-os#feat/opencode-edition::path:plugin/opencode'
```

```
bash install.sh --uninstall
```

Then remove the gsd-core engine:

```
npx -y @opengsd/gsd-core@^1 --opencode --global --uninstall
```

`install.sh --uninstall` prints that last command without running it. The package cache stays in place after removal.

## 10. Limits of the edition

<!-- limite: profondeur-2 -->
**Depth 2.** The topology is flattened to two levels (a `vibeflow` primary, then leaf subagents that do not delegate), set
by `experimental.subagent_depth: 2`, where the Claude edition goes deeper.

<!-- limite: fin-de-tour-non-bloquante -->
**Non-blocking end of turn.** OpenCode offers no way to block the end of a turn. An end-of-turn guard in violation causes a
single retry per root session, never two.

<!-- limite: memoire-200-lignes -->
**Bounded agent memory.** Only the first 200 lines, and at most 20000 characters, of an agent's memory are injected; a line
declares the loss.

<!-- limite: sans-statusline -->
**No statusline.** It is dropped. The `notify.sh` notifications are kept by decision, but have not been measured under
OpenCode.

<!-- limite: sans-taskstop -->
**No `TaskStop` equivalent.** A background task cannot be stopped on command; the number of steps per agent and loop
detection bound it.

<!-- limite: question-interdite-workers -->
**`question` forbidden to workers.** No human is in a subagent's loop: the tool is refused to every subagent.

<!-- limite: v1-refusee -->
**OpenCode V1 refused.** The plugin refuses to load under a version older than 2.4.0 and says how to migrate.

<!-- limite: cohabitation-claude -->
**Coexistence with Claude Code.** Lab data keeps its `.claude/` paths (memory, registers), which the copied scripts keep
reading. A `claude` started from an OpenCode shell inherits the OpenCode identity and is treated as an OpenCode session;
start it outside an OpenCode shell.

<!-- limite: canal-branche-mobile -->
**Moving-branch channel.** Before the first tag, the installation follows a branch that moves: the same command may install
different code from one day to the next. Pinning a tag or a hash freezes the version.

<!-- limite: index-gsd-non-construit -->
**`gsd-*` index not built.** `/vf-init` does not build the `gsd-*` skill and capability indexes; `vf-coder` reads the
`gsd-*` skills directly. To be measured in Phase 93.

<!-- limite: skills-creation-lab-hors-perimetre -->
**Lab creation out of scope.** The skills `vf-new-lab`, `vf-calibrate`, `vibeflow-install`, `vf-update` and `skill-creator`
carry an "engine" banner: only their conceptual parts apply. Creating lab agents or skills under `.opencode/` is not covered
in this version. The same banner applies to `infrastructure-audit`. Some Claude agent fields (`effort`, `omitClaudeMd`,
`model`) are lost: the model goes through the profiles.

<!-- limite: outils-liste-blanche -->
**Tool allowlist.** The plugin refuses any unknown tool. Only named read tools pass without a write guard (including
`webfetch` and `websearch`, which have no guard at all: the address is a possible leak channel); `shell`, `write`, `edit`
and `patch` go through the guards. The `execute` tool (Code Mode), image and video generation and every MCP tool are refused
by default. They are opened through the explicit `VF_ALLOW_TOOLS` list, in the environment of the OpenCode process, exact
names separated by commas or spaces, no wildcard; a tool opened this way has no guard and the plugin says so at startup.

<!-- limite: hooks-non-pontes -->
**Hooks not bridged.** The PostToolUse hook `post-edit-reindex.sh`, the UserPromptSubmit hook `planning-task-context.sh` and
the SessionEnd hook `archive.sh` are not wired: reindexing, task context and archiving are degraded. The blocking guards
stay active.

<!-- limite: shell-contourne-edit-deny -->
**The shell bypasses `edit deny`.** A judge keeps `shell` in order to delegate the review: a redirection (`> file`, `tee`,
`sed -i`) writes despite the edit refusal. The limit is identical to the Claude edition's.

<!-- limite: chemins-non-normalises -->
**Paths not normalized.** The agent memory glob is compared with the path as written; how OpenCode normalizes paths
(relative paths, `..`, symbolic links, case) before that comparison has not been measured (Phase 93).

<!-- limite: id-session-enfant -->
**Child session identifier.** Only `driver-lock.sh` knows how to go back up to the root session. Any other script that reads
`$OPENCODE_SESSION_ID` gets the identifier of its own session, that of a child.

<!-- limite: agents-lab-claude-invisibles -->
**Lab agents under `.claude/agents` are invisible.** OpenCode never reads that folder (measured on 2.4.4 through the server
API): an agent the lab creation skills write there is inert. Lab agents must be declared in the OpenCode configuration;
creating them from the skills is not covered in this version (v1 limit).

<!-- limite: skill-lab-masque-plugin -->
**A lab skill hides the plugin's skill of the same id.** Unless the `OPENCODE_DISABLE_CLAUDE_CODE=1` flag is set in the
OpenCode process environment, OpenCode reads `.claude/skills` of the lab, and a skill with the same id as a plugin skill wins
over it (measured on 2.4.4). With the flag, lab skills under `.claude/skills` disappear instead. Avoid reusing a plugin
skill name (v1 limit).

<!-- limite: gardes-chemins-claude -->
**Guards copied as they are.** The guards are copied byte for byte from the Claude edition: they target `.claude/` paths
(for example `.claude/agents/` and `.claude/memory/`), and their per-runtime parametrization has not been done.

### Recipe status

The recipe of Phase 93 (R1 to R26) was played on OpenCode 2.4.4 with the free model that needs no key.
**Measured**: OpenCode V2 and the channel (R1), depth 2 (R2), background results (R3 to R5), hooks in child sessions and
blocking by `throw` (R6, R7), the `vf-coder` named dispatch (R9, R16), session identifier (R17), service environment (R18),
rule order (R23), `/vf-init` refusal then acceptance, gsd-core under V2 (R15), Code Mode refused (R25), end-of-turn guard
(R22). **Partly measured**: `question` in a child (R10), the NUL byte (R14, the plugin now filters it; its effect on Venice
is not measured), commands through the API (R24), lab artifacts under `.claude/` (R26).
**Not measurable without a key**: Venice's system prompt (R11), the model × role tool recipe on the target models (R12), the
empty response of the uncensored Venice model (R13), the priority between `/connect` and the environment variable (R19) and
OpenRouter pinning (R20). The probe reports them **NON MESURÉ**, never a green light.
