# 010 - Scope and Migration

Status: Draft

## Purpose
Record how the new framework relates to the existing shtuff repository, so nothing that exists today is dropped by accident. The user is open to rewriting everything, or some things, based on the existing framework. These are inventory and options, not decisions.

## What the existing shtuff is
Read from the public repo rmayobre/shtuff:
- A Bash-only library. Scripts source `shtuff.sh` locally or `shtuff-remote.sh` over the network, which fetches each module with curl or wget.
- Modules under `src/`: `containers` (LXC and Proxmox `pct` helpers, with prompts), `gpu`, `graphics` (colors and a loading indicator), `logging`, `networking` (bridge, forward, network, poll, scan), `packaging` (install, uninstall, update, clean, dependencies), `prompts` (confirm, options, question, selections), `system` (locale), `systemd` (service, timer), and `utils` (copy, delete, download, monitor, move, progress, stop).
- A global `IS_DRY_RUN` variable that turns on dry run for every function that supports `--dry-run`.
- One workflow, `release.yml`, which builds a tarball on a `v*` tag.

## Where the old modules land in the new specs
| Old | New |
| --- | --- |
| `logging/log.sh` | Spec 003 |
| `packaging/*` | Spec 006 |
| `utils/copy`, `delete`, `move` | Spec 007 (`copy`, `remove`, `move`) |
| `utils/monitor`, `progress`, `stop`, `graphics/draw_loading_indicator` | Spec 004 (`task`, `async`, `await`) |
| `prompts/*` | Spec 008 (same four names) |
| `utils/download` | Parked: a separate network spec |
| `graphics/colors` | Used by logging colors (spec 003). No separate spec yet. |

## Not covered by any spec yet
- `containers`, `gpu`, `networking`, `systemd`, and `system/locale` (all out of scope here, see the decision below).
- Distribution: how scripts get the framework (local source, remote fetch with curl or wget, a release tarball), and how a release is checked for integrity. Spec 002 describes the root file but not how it is delivered.
- Backward compatibility: whether existing scripts that use the old bash-only functions, such as the `--choice` flag on `options`, keep working or are migrated.

## Decision: a new major version in the same repository
- The new framework is a new major version of the existing shtuff repository. Confirmed by the user.
- The old bash-only modules stay available until their replacements exist.
- There is no backward-compatibility guarantee for scripts written for the old version. Each change that breaks old scripts is listed in a migration note, for example the `--choice` flag on `options` becoming plain values (spec 008).
- The migration note is the file `MIGRATION.md` in the repository root, a living file that grows with each major release. Confirmed by the user. Each new major version adds a section at the top, newest first, so someone upgrading across several majors reads them in one place. Each breaking change is a line in the form "old → new" with a short example. A pull request that breaks scripts adds its line under an "Unreleased" heading in the same pull request, and at release time that heading becomes the version number. Only breaking changes are listed, which under semantic versioning (spec 011) means major releases. The release workflow copies the section for that version into the release page, and the documentation build (spec 012) publishes the file as a page, so the file in the repository is the single source.
- Items already known for the migration note: the `--choice` flag on `options` and `selections` becomes plain values (spec 008), `selections` returns newline-separated text in the answer variable instead of filling the `answers` array (spec 008), `IS_DRY_RUN` becomes `SHTUFF_DRY_RUN` (spec 005), and `locale` becomes `set_locale` in the later effort.

## Decision: hardware and containerization are a separate effort
- `containers` (LXC and Proxmox `pct`), `gpu`, and `networking` are out of scope for this framework, and so are `systemd` and `system/locale`. The user said they belong to another effort: functions and tooling around hardware and containerization. That effort builds on this framework and gets its own specs later. Confirmed by the user.
- Whether it is a separate package in this repository or a separate repository is not decided.
- `systemd` (services and timers) goes in the later effort too. Confirmed by the user ("it could be part of the new intent").
- `system/locale` goes in the later effort too, and the new function is named `set_locale`, because the old name `locale` is also a standard Unix command that prints the current settings and would hide it. Confirmed by the user.

## Decision: a global dry-run setting
- The new framework keeps a global dry-run switch, named `SHTUFF_DRY_RUN` (`on` or `off`, default `off`), defined in spec 005. The old `IS_DRY_RUN` variable goes away, and the migration note says so. Confirmed by the user.
- Dry run applies only to functions that change the system. Logging, detection, and the `is_` checks ignore it.

## Open questions
- Where does the hardware and containerization effort live: a package in this repository or a separate repository? The user decided to leave this open until that effort is being worked on. My recommendation, for then: a separate repository that uses shtuff through a documented import method, because it keeps the core small and portable, needs different testing (real systems), and can release on its own schedule.
- Distribution is specified in spec 011.

## Building it with Claude Code: example prompt
For reference when the specs are complete. The specs are the contract, and the agent builds one spec at a time. Put the specs in the repository (for example in a `specs/` folder) and add a short `CLAUDE.md` that points to them and states the conventions (spec 005). Then use a prompt like this one:

```
Build the shtuff framework from the specs in specs/, one spec at a time, in this order:
001 interpreter detection, 002 root file and flavors, 003 logging, 004 task, 005 conventions
(apply to everything), then 006 packages, 007 files, 008 prompts, and 009 testing.

Rules:
- The specs are the contract. Read spec 005 first and follow it in every function.
- Shared code is plain POSIX sh. Only the flavor files may use shell-specific features,
  through the primitives listed in spec 002.
- Do not invent decisions. Anything marked "not yet confirmed" or listed under Open
  questions: stop and ask me before building it.
- For each spec: write its tests first (spec 009 layout), then the code, then run the
  parity runner under every interpreter installed here (bash, zsh, ash or dash) and show me
  the result. Run ShellCheck on shared code.
- After each spec, stop. Summarize what you built, what you could not test, and any spec
  text that turned out wrong or unclear, then wait for my review before the next spec.
- Do not change a spec yourself. If a spec needs to change, propose the edit and wait.
- Do not run package installs on this machine. Use dry run here; real installs run only in
  the CI containers.
- Commit each spec's work separately.

Start with spec 001 and 002 only.
```

Notes on the prompt:
- Specs 001 and 002 are built together because detection and the root file cannot be tested apart.
- The "not yet confirmed" items must be settled first, or the agent will stop on each of them.
- Real-install tests, the CI jobs, and the modules listed under "Not covered by any spec yet" come later, after the core is built.
