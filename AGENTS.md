# AGENTS.md — shtuff

The single place for agent guidance in this repository. `CLAUDE.md` only points here.

shtuff is a shell framework that makes scripts portable across bash 4.2+, zsh 5.0+, and
ash/dash (POSIX sh), with one API for logging, task monitoring, package management, file
operations, and prompts. Version 2.0.0 is a rewrite. It is a new major version with no
backward-compatibility promise for scripts written against v1 (spec 010).

---

## The specs are the contract

- Every design decision is in `specs/` (001 to 012). Read `specs/005-naming-conventions.md`
  first and follow it in every function. Spec 002 defines the architecture and the private
  primitives.
- **Precedence.** Where a spec conflicts with anything already in the repository (code,
  tests, examples, README, docs, workflows, naming, behavior, or this file), the spec wins.
  Do not keep old behavior for compatibility. Report every conflict you resolve this way.
- **Do not invent decisions.** If a spec is silent, unclear, or lists an open question,
  that is not a conflict: stop and ask the maintainer.
- **Do not change a spec yourself.** Propose the edit and wait.

## Layout

```
shtuff              # root file, plain POSIX sh: detects, then sources the rest (spec 002)
lib/                # shared modules, POSIX sh, loaded in this fixed order:
  logging.sh  task.sh  package.sh  file.sh  prompts.sh  util.sh
flavors/            # one file per interpreter, loaded after lib/
  bash.sh  zsh.sh  ash.sh
tests/              # parity tests and the runner (spec 009)
specs/              # the design record; not published on the website (spec 012)
docs/               # user documentation, source of the website (spec 012)
MIGRATION.md        # breaking changes per major version, newest first (spec 010)
```

The v1 code (`src/`, the `shtuff-*.sh` entry points, `examples/`, and the old docs)
stays in place until its replacement exists. See "Legacy v1 API".

Release (spec 011): `./build.sh VERSION` writes the single file `shtuff-VERSION.sh`, the
tarball, and their `.sha256` files to `dist/`. The root file marks the parts the build
replaces with `# build: begin ...` and `# build: end ...` lines; keep them. CI is in
`.github/workflows/test.yml`; `release.yml` runs it, then builds and publishes on a `v*` tag.

## Conventions (details in the specs)

- Shared code (`lib/*.sh` and the root file `shtuff`) is plain POSIX sh: no arrays, no
  `[[ ]]`, no `local -n`. `local` is allowed. Shell-specific code lives only in
  `flavors/`, behind the primitives in spec 002.
- Shared modules only define functions when loaded. All setup happens in the one
  initialization step in the root file, after the flavor has loaded.
- Every public shared function is followed by an `_export <name>` line (spec 002).
- A flavor overrides a whole shared function only as a justified exception. The override
  carries a comment naming the function it replaces and why, and has a parity test.
- Every public function has a header comment in the format of spec 012, with the fields
  Function, Description, Arguments, Flags, Settings, Globals, Returns, Examples.
- Names (spec 005): a leading underscore means private; a name with more than one word
  starts with a verb and uses underscores; yes/no checks start with `is_`. Environment
  variables start with `SHTUFF_`. The only exception is the prompt output `answer`.
- Flags (spec 005): long flags, a space before the value. `--` ends flag parsing. A list
  flag consumes values up to the next flag or `--`. Functions that take a command (`task`,
  `async`) take flags first and the command last; functions that take plain values accept
  flags on either side.
- Exit codes (spec 005): 0 success, 1 general failure, 64 usage error in every function.
  Codes 2 and up are defined per function in its spec.
- `--dry-run` exists only on functions that change the system. `SHTUFF_DRY_RUN=on` turns
  it on everywhere, and no single call can turn it off.
- All user-facing output from framework functions goes through the logging functions
  (spec 003). Log `error` before returning a non-zero code, so the caller sees why.

## How to work

- Work one step at a time in the order the maintainer gave for 2.0.0:
  1. spec 009: the test runner and its output cleaning, with one trivial test;
  2. specs 001 and 002: detection, the root file, the flavors, the private primitives;
  3. spec 003 (logging), then 004 (task and async);
  4. specs 006 (packages), 007 (files), 008 (prompts and `for_each` in `lib/util.sh`);
  5. specs 011 (build and release) and 012 (documentation and CI).
- Tests first, in the spec 009 layout, then the code. Run the parity runner under every
  interpreter installed here and ShellCheck with the modes in spec 009. Show the results.
- After each step, stop and report: what was built, what could not be tested and why,
  which interpreters it actually ran under, conflicts between the specs and existing code,
  and any spec text that was wrong or unclear. Wait for review.
- Commit once per spec, on the working branch, with a clear message. Do not push or open
  pull requests unless the maintainer asks.
- Never run real package installs or destructive file tests on a development machine. Use
  dry run. Real installs and the `delete /` test run only in disposable CI containers.
- Out of scope for 2.0.0: `containers`, `gpu`, `networking`, `systemd`, and `set_locale`.
  They belong to a later effort (spec 010).

## Checking your work

- Parity tests: `tests/run.sh` (spec 009). Use `--shell NAME` to limit shells and
  `--built FILE` to test the single built file (build it first with `./build.sh 0.0.0`).
  `--install` runs real installs and is for CI containers only; the runner refuses a test
  in `tests/install/` without it.
- ShellCheck modes (spec 009): `dash` for the root file, `lib/`, `flavors/ash.sh`, and
  tests; `bash` for `flavors/bash.sh`. The zsh flavor gets `zsh -n` instead. Disable a rule
  only inline, with `# shellcheck disable=` and the reason.

---

## Legacy v1 API

This section is not design guidance. It describes only what still exists, so an edit to
these files does not break them. Remove each item when the new framework replaces it.

- **Entry points.** `shtuff-core.sh`, `shtuff-linux.sh`, `shtuff-mac.sh` source modules
  from `src/` through `src/loader.sh`. The `-remote` variants fetch them through
  `src/loader-remote.sh`. Both loaders read the ordered list in `src/manifest.txt`; a new
  v1 module must be added there. They set `SHTUFF_DIR`, `SHTUFF_PLATFORMS`, and
  `SHTUFF_INTERP`, which are v1 names and unrelated to the v2 settings, and the v1 global
  `IS_DRY_RUN`.
- **Modules.** `src/core/` (graphics, logging, networking, packaging, prompts, utils),
  `src/linux/` (containers, gpu, networking, system, systemd), and `src/mac/launchd/`
  (placeholders that always fail). A module may ship `<name>_bash.sh`, `_zsh.sh`, `_ash.sh`
  variants or one `<name>_posix.sh`. Keep `src/core/` free of bash-4-only syntax.
- **v1 functions in use by `examples/`.** `info`, `warn`, `error`, `debug` (controlled by
  `LOG_LEVEL`, with output captured to `VERBOSE_FILE`); `update`, `install`, `uninstall`,
  `clean`, `dependencies`; `monitor` with the `*_LOADING_STYLE` variables and the
  `--message`, `--success_msg`, `--error_msg` flags; `copy SRC DEST`, `move SRC DEST`,
  `delete PATH`; `service`, `timer`; `question`, `options`/`selections` with `--choice`,
  `confirm`. Never call a `_`-prefixed v1 function from a script.
- **Headers.** v1 functions use the header fields Function, Description, Arguments,
  Globals, Returns, Examples. `docs/generate-reference.sh` builds `docs/reference/` from
  them; rerun it after changing a v1 header.
- **Examples.** `examples/*.sh` are bash scripts that source the v1 entry points. Check
  them with `bash -n`, and with `shellcheck` when available.
- **Tests.** v1 has no tests left. Its old tests were removed with the 2.0.0 runner.
