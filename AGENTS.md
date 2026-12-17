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
website/            # Docusaurus site that reads docs/, and the reference generator
MIGRATION.md        # breaking changes per major version, newest first (spec 010)
build.sh            # builds a release into dist/ (spec 011)
```

Release (spec 011): `./build.sh VERSION` writes the single file `shtuff-VERSION.sh`, the
tarball, and their `.sha256` files to `dist/`. The root file marks the parts the build
replaces with `# build: begin ...` and `# build: end ...` lines; keep them. CI is in
`.github/workflows/test.yml`; `release.yml` runs it, then builds and publishes on a `v*` tag.
`docs.yml` builds the website on every push.

Documentation (spec 012): the reference pages are generated from the header comments
by `website/generate-reference.sh`; `website/prepare-docs.sh` writes them, and
`docs/migration.md` from `MIGRATION.md`, into `docs/` (both git-ignored). Every ```` ```sh ````
block in `docs/` is a tested example: it runs from a folder where the framework is
`./shtuff.sh`, with `SHTUFF_DRY_RUN=on` and no input. A first line holding `# no-run`
makes it syntax-only, and `only: bash zsh` limits the shells. On a release, the release
workflow snapshots the docs as a website version and opens a pull request with it
(`website/snapshot-pr.sh`); merging that pull request deploys the website
(`docs-deploy.yml`). A change that breaks scripts adds a line to `MIGRATION.md` under
`## Unreleased`.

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

- 2.0.0 was built one step at a time, in this order:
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

- Parity tests: `tests/run.sh` (spec 009). A full run also checks the headers, the
  settings, and the documentation examples. Use `--shell NAME` to limit shells and
  `--built FILE` to test the single built file (build it first with `./build.sh 0.0.0`).
  `--install` runs real installs and is for CI containers only; the runner refuses a test
  in `tests/install/` without it.
- ShellCheck modes (spec 009): `dash` for the root file, `build.sh`, `lib/`,
  `flavors/ash.sh`, tests, and `website/*.sh`; `bash` for `flavors/bash.sh`. The zsh
  flavor gets `zsh -n` instead. Disable a rule only inline, with
  `# shellcheck disable=` and the reason.
- Website: `cd website && npm ci && npm run build` (fails on a broken link).
