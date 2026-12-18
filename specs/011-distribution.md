# 011 - Distribution

Status: Draft

## Purpose
Define how scripts get the framework, and how a release is verified. The old shtuff was sourced from a local copy, or from `shtuff-remote.sh`, which fetched each module over the network with curl or wget.

## Two release artifacts
- **A release tarball.** A versioned archive holding the root file, `lib/`, and `flavors/`. The user downloads it and sources the root file from the unpacked folder. Confirmed by the user.
- **A single built file.** A build step joins the root file, the shared modules, and the flavors into one file. It is one file to download and one checksum to check. It can be sourced from a path or a URL. Confirmed by the user.
- **A published checksum for each**, published with the release. Confirmed by the user.
- The single file is a build output of the same release, so the two always match. This is the reason given for offering both, and it is my reasoning, not the user's.

## Building the single file
- The single file is a build output from the same sources as the tarball. The tarball keeps the full layout, with a separate file for each flavor. The single file joins the root file, the shared modules, and all three flavors. Confirmed by the user.
- **Flavors are embedded as text, and only the matching one is evaluated.** A shell parses a file as it reads it, so bash-only syntax sitting in the same file could break ash even in a part it never runs. The build wraps each flavor as quoted text that is not parsed as code. The root detects the interpreter (spec 001) and evaluates only that flavor's text, after the shared modules (spec 002 load order). Confirmed by the user.
- Considered and not chosen: a loader that downloads only the needed flavor. It keeps each shell parsing only its own file, but it needs two downloads and two checksums, a base URL that must match the release version, and it is harder offline. The user chose the fully embedded file, with the tarball as the alternative for anyone who wants clean traces.
- The cost: errors in flavor code show less useful line numbers, and the build must quote flavors safely. Flavors are small and mostly primitives, so this is accepted.
- **The built file is tested like everything else.** The parity runner (spec 009) runs the tests against the built single file under bash, zsh, and ash, in addition to the source tree. Confirmed by the user. Neither the embedding nor the test has been tried in real shells yet.

## Fetch tool
- The documentation uses `curl` first, with `wget` as the alternative, as the old docs did, because many minimal systems have one and not the other. Confirmed by the user.
- Examples: `eval "$(curl -fsSL URL)"` and `eval "$(wget -qO- URL)"`.
- A documented setup that fetches would use whichever tool is installed, preferring `curl`.

## Confirmed: checksums, names, signatures, and publishing
- **Checksum algorithm and format:** SHA-256, in a `.sha256` file next to each artifact. Confirmed by the user. A script checks it with `sha256sum` on Linux or `shasum -a 256` on macOS.
- **File names:** `shtuff-<version>.tar.gz` and `shtuff-<version>.sh`, as the old release step named its tarball. Each checksum file adds `.sha256`, for example `shtuff-2.0.0.sh.sha256`. Confirmed by the user. The version in the names has no `v` (`shtuff-2.0.0.sh`), while the tag keeps it (`v2.0.0`). Confirmed by the user.
- **Signatures:** none to start. Checksums only. Confirmed by the user. A checksum next to a download catches corruption, not a replaced release page. If signatures are wanted later, the planned option is keyless signing from the release workflow (Sigstore `cosign` or GitHub build attestations), because it has no long-lived key to protect. Adding it later would not break any script.
- **Where the artifacts are published:** GitHub releases, built by a workflow that runs when a version tag such as `v2.0.0` is pushed, as the old `release.yml` does for the tarball. The workflow builds the single file, runs the parity tests on it, computes the checksums, and attaches the tarball, the built file, and a checksum for each. Confirmed by the user.

## Import methods
The goal, from the user's original design, is to give a script several ways to bring the framework in, not one. Confirmed by the user:
1. **Local source.** The script sources a local copy: the root file from an unpacked tarball, or the single built file, with the `.` command.
2. **Evaluate the download directly.** `eval "$(curl -fsSL URL)"`, with wget as the alternative. This is plain POSIX and works in bash, zsh, ash, and dash. The user first thought this form was limited to bash and zsh. It is not, because only process substitution (method 4) is.
3. **Download to a file, then source it.** The script downloads the single built file into a per-user folder in the temp directory (see below), and sources it. Every install script that follows sources the same file, as long as it is still there, and downloads it again if it is gone. The framework never deletes the file. The operating system or the user decides what to do with it, as with the logs (spec 003). Confirmed by the user, who meant a literal file in the temp directory.
4. **Process substitution.** `source <(curl -sL URL)`. It works in bash and zsh only, because ash and dash report a syntax error. It stays available as a convenience and is marked not portable. It is not the documented path.

### Verifying a download
- **A predictable, per-user folder, shared with the logs (spec 003).** The download goes in `${TMPDIR:-/tmp}/shtuff-<uid>/`, where `<uid>` is the user's ID (from `id -u`), created with owner-only permissions (mode 700). A random name from `mktemp` is private, but a later script could not find it, which defeats reuse. Confirmed by the user.
- **Checked before it is trusted.** Before using a file in that folder, the script checks that the folder exists, belongs to the current user, and is not open to others. If the check fails, the script does not source from it and stops with an error that says which folder failed and why. It does not download into a fresh folder, because a folder that someone else owns or can write to may have been tampered with, and the user should know. Confirmed by the user. The exit code and how this behaves in an interactive shell follow the logging rules (spec 003): exit 1 in a script, and return 1 in an interactive shell. The code and the interactive behavior are confirmed by the user.
- **A checksum check on every reuse.** The file's checksum is compared with the published one each time a script reuses it. Confirmed by the user.
- How the ownership and permission check is done differs between Linux and macOS (GNU and BSD `stat`), so it is a platform shim (spec 002). `test -O` is not in POSIX, so it is not used. This is my note.
- A script that wants verification of a first download downloads the file and its checksum, checks them, and only then sources the file.
- The framework offers no function for this. Each import method gets a documented setup with the code to use, and script authors copy it (spec 012). Confirmed by the user.

## Versioning and the migration note
- **Semantic versioning, MAJOR.MINOR.PATCH.** Confirmed by the user. MAJOR for changes that break scripts (a renamed function, a changed return code), MINOR for new functions or options that break nothing, PATCH for bug fixes. The new framework starts at 2.0.0 because it replaces the old Bash-only one. The documentation versions in spec 012 follow the minor line (for example `2.1`).
- **The migration note is attached to each release.** It lists only the changes that break scripts, and it is a file shipped with the release and shown on the release page. For 2.0.0 it covers: `--choice` becomes plain values, the `answers` array becomes a newline-separated list, `IS_DRY_RUN` becomes `SHTUFF_DRY_RUN`, and `locale` becomes `set_locale` (in the later effort). The file is `MIGRATION.md` in the repository root (spec 010).

## Build details
Confirmed by the user at the step 5 review:
- **The version comes from the git tag only.** The release workflow strips the `v` from the tag and passes the rest to the build. No file in the repository holds the version.
- **`./build.sh VERSION` writes to `dist/`** (ignored by git): `shtuff-VERSION.sh`, `shtuff-VERSION.tar.gz`, and a `.sha256` file for each, in the format `sha256sum -c` and `shasum -a 256 -c` read. The tarball unpacks to a folder `shtuff-VERSION` holding the root file, `lib/`, `flavors/`, `MIGRATION.md`, and `README.md`.
- The root file marks what the build replaces with `# build: begin NAME` and `# build: end NAME` lines: finding `SHTUFF_HOME` and loading the modules and flavors.
- **The release notes are the `MIGRATION.md` section for the version**, or a line saying the release breaks nothing.
- **The v1 code is deleted in 2.0.0**: `src/`, the `shtuff-*.sh` entry points, `examples/`, and the old `docs/`. Its replacement is the new documentation, whose examples are tested (spec 012).

## Open questions
- None remaining for distribution.
