# 012 - Documentation

Status: Draft

## Purpose
Define the user documentation the project ships. The framework is meant to be used by script authors, so the documentation is part of the product, not an afterthought.

## What the documentation covers
Confirmed by the user:
- **A documented setup for every way of consuming the framework.** Each import method in spec 011 needs some code, so each gets its own setup guide with the code to use. The user picks the path that suits the script:
  1. Local source from the tarball or the single file.
  2. Evaluating the download directly.
  3. Downloading to the per-user temp folder, verifying, and sourcing it, which other scripts can reuse.
  4. Process substitution, marked as bash and zsh only.
- **No framework function for fetching and verifying.** The setup code is documented, and script authors copy it. This replaces my suggestion of a single snippet, because the user wants a documented setup for each use case. A framework function cannot do it anyway, since a script has no framework before it has fetched it.
- **User documentation for the framework's capabilities.** Each capability has a reference: logging, tasks, packages, files, and prompts, with every function, its flags, its settings and environment variables, and its exit codes.
- **Best practices.** Guidance on using the framework well, for example using `set -euo pipefail`, handling the exit codes, using dry run before a real run, and keeping a script's own functions from clashing with the framework's plain names (spec 005).

## Where it lives and the website
- The documentation is Markdown in a `docs/` folder in the repository, linked from the README. Confirmed by the user.
- **A documentation website is generated from the `docs/` content.** Confirmed by the user.
- **The website records versions.** Users can read the documentation for older releases and look up functions as they were in those versions. Confirmed by the user.
- Each release publishes its documentation as a new version of the website, so the documentation for a release matches that release's functions, settings, and exit codes.
- **The generator is Docusaurus.** Confirmed by the user, who chose it over MkDocs Material with `mike`.
- Docusaurus versions documentation itself. When a release is cut, a command snapshots the current `docs/` content as that version. The snapshots are kept in the repository, in a `versioned_docs` folder with a `versions.json` list, and the website shows a version selector. This is from my memory of Docusaurus and needs checking against its current documentation before relying on it.
- The Markdown stays plain. Docusaurus is configured to read the `docs/` folder, so the source does not depend on the generator.
- Docusaurus needs Node, but only to build the website. The framework and its tests do not need Node. This is my note.
- Cost to accept: each snapshot adds a copy of the docs to the repository, so it grows with each release. This is my note, not yet discussed.
- **The website is hosted on GitHub Pages**, deployed by a CI job on each release. Confirmed by the user. The job is added to the CI jobs in spec 009 (below).
- **Versions are named by minor line**, such as `2.1`, and a patch release updates the documentation of its line. The development branch is published as `Next`, which Docusaurus provides by default. Confirmed by the user. Patch releases change no functions, so the docs for `2.1.0` and `2.1.3` should be the same. The selector stays short.

## Function reference
- **The function reference is generated from the header comments in the code.** The other pages, such as the setup guides and best practices, are written by hand. Confirmed by the user ("okay" to my proposal). Documentation and code cannot drift apart.
- The header format is the one the old shtuff uses: `# Function:`, `# Description:`, `# Arguments:`, `# Globals:`, `# Returns:`, and `# Examples:`. I tested extracting it with a short `awk` script on the old repository. 56 of its 58 source files have the header.
- A small POSIX `awk` script writes one Markdown page per capability, and runs in CI before the Docusaurus build. Confirmed by the user.
- A check fails the build when a public function has no header. Public functions are the ones with an `_export` line (spec 002). Confirmed by the user. Together with the `_export` check in spec 009, every public function is registered for zsh and documented.
- **The header gains two fields: `Flags:` and `Settings:`.** Confirmed by the user. The old fields stay.
  - `Flags:` lists each long flag with a short description, including `--dry-run` where the function offers it.
  - `Settings:` lists each `SHTUFF_` variable the function reads, with its values and default.
  - `Arguments:` still covers the positional values.
- **The generator adds the line about exit code 64 to every page.** Spec 005 says every function returns 64 for a usage error, so it is not written in each header. Confirmed by the user.
- Example, my illustration of the format:

```sh
# Function: copy
# Description: Copies files.
# Arguments:
#   $@ - source files (required) and the destination
# Flags:
#   --to PATH   Destination (required)
#   --force     Overwrite an existing destination
#   --dry-run   Log what would be copied, change nothing
# Settings:
#   SHTUFF_DRY_RUN (on|off, default off)
# Returns:
#   0 - Success
#   1 - General failure
#   2 - Refused by a safety rule
```
- **Layout of a flag entry.** Confirmed by the user. Each flag takes one line in the `Flags:` field: the flag exactly as typed, a capitalised placeholder if it takes a value, and `...` after the placeholder for a list flag (the list rule in spec 005). The description follows after two or more spaces, and the generator splits each line at the first run of two or more spaces to fill the flag and description columns. A required flag says `(required)` in its description. For example:

```sh
#   --to PATH      Destination (required)
#   --apt NAME...  Packages to install with APT (a list, ends at the next flag or --)
#   --dry-run      Log what would be done, change nothing
```
- **The `Settings:` entries are checked against the code, not the specs.** Confirmed by the user. The specs are prose, so reading settings out of them would break whenever a sentence is reworded. The build fails if the code in `lib/`, `flavors/`, or the root file mentions a `SHTUFF_` variable that no header lists under `Settings:`, and it fails if a header lists a variable the code never mentions. That keeps the settings page in step with the code. Checking that a header matches its spec stays a human job at review time.
- **The check also counts the `Globals:` field.** Confirmed by the user at the step 5 review. Variables the framework writes for the script to read, such as `SHTUFF_LOG_PATH`, `SHTUFF_INTERPRETER`, and `SHTUFF_PLATFORM`, are listed under `Globals:` rather than `Settings:`, and the check accepts either field.

## Settings and exit code pages
- The settings reference (every `SHTUFF_` variable) and the exit codes reference are generated from the headers, using the `Settings:` and `Returns:` fields. Each variable and code is listed in one place only. The hand-written pages hold explanations, not lists. Confirmed by the user.
- A setting shared by several functions, such as `SHTUFF_DRY_RUN` or `SHTUFF_INTERACTIVE`, appears once in the settings page, with links to the functions that read it. Settings that no single function reads, such as the logging settings (spec 003), are documented in the headers of `error`, `warn`, `info`, and `debug`, and in a header on the initialization step in the root file, where `SHTUFF_LOG_FILE` and `SHTUFF_LOG_PATH` are resolved. Confirmed by the user. The same approach applies to the other settings that are read outside one function, such as `SHTUFF_PLATFORM` and `SHTUFF_INTERPRETER` (spec 001), which belong in the initialization header. Confirmed by the user for these two as well.
- Exit codes have different meanings per function (spec 005), so the exit code page is organised by function, with the shared codes 0, 1, and 64 stated once at the top.

## Documentation in CI
- The documentation build runs on every pull request, and the site is deployed only on a release. Confirmed by the user.
- Four checks fail the build: a broken link (Docusaurus can fail on them), a public function with no header comment, a broken example (run or syntax-checked, as described under Examples), and a mismatch between the `SHTUFF_` variables in the code and the `Settings:` entries in the headers.
- The cost is longer pull request runs, since the site build needs Node. Accepted.
- Examples that need a real system change, such as an install, are marked `# no-run` and only checked for syntax (see Examples above). Confirmed by the user.

## Specs and documentation
- The specs live in the repository, in a `specs/` folder, as the design record. They are separate from the user documentation in `docs/`, and they are not published on the website. Confirmed by the user.
- The specs are the contract for building the framework. The generated reference and the hand-written pages are what users read.
- When a spec decision changes a function, its header comment changes in the same pull request. The build catches a missing header but cannot catch a wrong one. Nothing automatic checks that a header matches its spec. This is my note, and how to close that gap is not decided.

## Pages
- **The site has these pages.** Confirmed by the user: getting started (one page per import method), one function reference page per capability (generated), a settings reference listing every `SHTUFF_` variable (generated), an exit codes reference (generated), a best practices page, and a migration page published from `MIGRATION.md` (spec 010).

## Examples
- **Examples are tested, in two kinds.** Confirmed by the user. A runnable example, the default, is executed by the parity runner (spec 009) under every installed interpreter with `SHTUFF_DRY_RUN=on`, so nothing changes on the machine, and its exit code is checked. An example marked as not runnable, with a `# no-run` comment on its first line, is only parsed by each shell with `sh -n`, `bash -n`, and `zsh -n`. Not-runnable examples cover downloads, real installs, and anything that needs a person to answer. An example that fails either check fails the build.
- **The examples in the generated reference are only syntax-checked.** Confirmed by the user at the step 5 review. They come from the `Examples:` field of the header comments and are fragments, such as `copy notes.txt --to backup/`, that need files a run would not have. The hand-written pages hold the runnable examples.
- **An example limited to some shells says so on its first line with `only: SHELL...`**, for example `# no-run: downloads a release; only: bash zsh` on the process substitution page, which dash and ash cannot parse. Confirmed by the user at the step 5 review.

## Layout
Confirmed by the user at the step 5 review:
- **The Docusaurus site lives in `website/`** and reads `../docs`. The generated pages (the reference in `docs/reference/` and `docs/migration.md` from `MIGRATION.md`) are written by `website/prepare-docs.sh` before each build and are ignored by git.
- **A release proposes its documentation version as a pull request.** Chosen by the user at the step 5 review, over a manual snapshot committed before tagging. After the release is published, the release workflow takes the versions already recorded on the default branch, snapshots the tag's `docs/` as the release's minor line (`website/snapshot-version.sh`), and opens a pull request into the default branch that holds only the recorded version files (`website/versions.json`, `versioned_docs/`, `versioned_sidebars/`). The workflow never pushes to the default branch itself. A patch release replaces the snapshot of its line; if nothing changed, no pull request is opened. A release no longer fails for a missing snapshot.
- **The website deploys when the snapshot pull request is merged**: a push to the default branch that changes the recorded versions starts the deployment to GitHub Pages, and it can also be started by hand. So the website never shows a version before its snapshot is merged, and "Next" shows the default branch as it is at that moment. My reading of the deploy order, not yet confirmed by the user.
- **Documentation examples are the `sh` code blocks in the `docs/` pages.** A runnable example sources the framework as `./shtuff.sh`, the single file saved next to the script.

## Open questions
- None remaining for documentation.
