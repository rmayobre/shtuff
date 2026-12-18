# 009 - Testing

Status: Draft

## Purpose
Keep the behavior of every public function the same on every interpreter. The flavors (spec 002) put some code in more than one place, so tests are how drift is caught.

## Parity test runner
- A small test runner runs the same test file under each installed interpreter: bash, zsh, and busybox ash or dash. It compares the outputs and exit codes, and fails if they differ. Confirmed by the user.
- Each test calls a public function with fixed inputs and prints what it returns (its output and its exit code), so the results can be compared across interpreters.
- Overrides (spec 002) get a direct comparison: the override and the shared version run on the same inputs in the same shell, and the results must match.
- In CI the interpreters are installed first. A developer can run the runner locally with whichever interpreters are installed, and it reports which ones it ran and which it skipped.
- The runner is a POSIX sh script, so it runs everywhere the framework does. Confirmed by the user.

## Test layout
- Tests live in a `tests/` folder, next to `lib/` and `flavors/`. Each test is a plain script with a file of expected output beside it, for example `tests/copy.sh` and `tests/copy.expected`. The runner compares the script's output to the expected file. No assertion library is needed, and the same expected file is used for every interpreter, except the few tests that have a per-shell file (see "Output that legitimately differs by shell"). Confirmed by the user. The file naming is my example.
- A test script sources the framework, calls public functions, and prints what it wants checked, including exit codes.
- Tests that need a terminal, such as the indicator animation and prompts, would run under a pseudo-terminal. Confirmed by the user. A pseudo-terminal is a pair of connected virtual endpoints from the operating system: the shell sees a real terminal, and the test types into the other end and reads what comes back. The tool is a small Python helper using the standard `pty` module, for example `tests/pty-run.py`, because Python 3 is already on the Linux and macOS runners and the same file works on both (`script` has different flags on Linux and macOS, and `expect` needs an install). It starts the shell in a pseudo-terminal, sends scripted keystrokes, and prints what came back. The parity runner itself stays POSIX `sh`. The `sudo` password check is tested with a fake `sudo` script that the test puts first on the `PATH`, so no test touches the real `sudo` or a real password. Confirmed by the user.

## Runner interface
Confirmed by the user.

```
tests/run.sh [--shell NAME]... [--install] [--built FILE] [--timeout SECONDS] [TEST...]
```

- **What counts as a test:** a top-level `tests/NAME.sh` with a `NAME.expected`, `NAME.expected.SHELL`, or `NAME.steps` file beside it. Other files in `tests/`, such as the runner, the helpers, and `ci/`, are not tests. Confirmed by the user.
- **A test's exit code counts:** a test that exits non-zero fails, even if its output matches. A test prints the exit codes it wants checked and ends with 0. Confirmed by the user.
- **Which tests:** with no test names, every test in `tests/`. Naming tests runs only those. `--install` adds the tests in `tests/install/`.
- **Which shells:** by default every installed interpreter (bash, zsh, dash, BusyBox ash). `--shell NAME`, which can be repeated, limits the run to those shells. The runner reports which shells it ran and which it skipped.
- **What is tested:** the source tree by default, or `--built FILE` for the single built file (spec 011). The runner gives each test the path to what it should load in `SHTUFF_ROOT`, and the test starts with `. "$SHTUFF_ROOT"`.
- **Isolation per test:** a fresh temporary directory as the working directory, with `HOME` and `TMPDIR` pointing inside it, so the per-user log folder and the file tests stay away from the real system.
- **Output:** one line per test and shell (`PASS`, `FAIL`, `SKIP`, or `TIMEOUT`), a diff of expected against actual (cleaned) output for each failure, and a final summary with counts.
- **Exit codes:** 0 if everything passed, 1 if any test or check failed (the output says which), and 64 for a usage error such as an unknown option, the same code the framework uses (spec 005).
- **Left out on purpose:** an option that rewrites expected files automatically, because it makes it too easy to accept a wrong result without looking.

## Terminal tests
Confirmed by the user. A spinner prints a number of frames that depends on timing, so a full-output comparison would fail at random. Terminal tests pass or fail on a script of steps instead.
- **Two files per terminal test:** a normal test script, such as `tests/prompts-options.sh`, and a steps file beside it, `tests/prompts-options.steps`. The runner sees the steps file and runs the test through `python3 tests/pty-run.py`.
- **Steps, one per line:**
  - `expect TEXT` waits until the text appears in the output, after the previous match.
  - `send TEXT` types the text followed by Enter.
  - `send-raw TEXT` types without Enter, with `^D` for Ctrl-D and `^C` for Ctrl-C.
  - `wait-hidden` waits up to 5 seconds until the terminal stops echoing, so the next key reaches a hidden read that is fully set up. Added at the step 5 review: without it, a Ctrl-C could arrive before the read had started, and the result depended on timing.
  - `exit CODE` checks that the shell finishes with that exit code.
- **Matching uses cleaned text:** the helper removes ANSI escape codes and treats carriage returns as line breaks before it looks for text, so a redrawn spinner line does not hide a message.
- **Fixed terminal size:** 80 columns by 24 rows.
- **Time limits:** each `expect` waits up to 5 seconds, and the whole test is under the runner's time limit.
- **Failure output:** the helper prints the cleaned transcript and the step that failed. The transcript is not compared with an expected file.
- The same steps file runs under every shell, so each shell must pass the same checks. That tests parity for the behavior that matters without depending on the number of spinner frames.

## Cleaning test output
Confirmed by the user. The runner passes each test's output through a fixed set of replacements before it compares the output with the expected file, so one expected file works for every interpreter and the framework carries no test-only code (no fixed clock, no fixed process ID).

| What changes | Replaced with |
| --- | --- |
| A log timestamp, such as `2026-12-11 08:05:00 -0500` (spec 003) | `<TIME>` |
| The per-test temporary directory path | `<TMP>` |
| The log file path, including its timestamp and process ID name | `<LOG>` |
| Any other process ID a test prints on purpose, written as `pid=1234` (only that form is replaced) | `pid=<PID>` |
| The flavor name the framework picked (`bash`, `zsh`, or `ash`; dash and BusyBox are both `ash`, spec 001) | `<SHELL>` |

- This list is the complete set. The expected files contain the placeholders. A test that prints something else that varies, such as a duration, is rewritten so it does not print it. The runner does not gain a rule for one test.
- The replacements are plain `sed` expressions in the runner, so they behave the same in every shell.

## Output that legitimately differs by shell
Confirmed by the user.
- **Per-shell expected files.** If `tests/NAME.expected.SHELL` exists, the runner compares that shell's output with it and ignores `NAME.expected`. The shell names are `bash`, `zsh`, `dash`, and `busybox`.
- **They are allowed only where the difference is the point of the test:** detection and fallback tests (spec 001) and the justified overrides of spec 002. The runner's summary lists every test that uses one, so a reviewer sees them.
- **The flavor name is replaced as a whole word everywhere,** so a message such as `use a newer bash` also reads `use a newer <SHELL>` under bash. Expected files are written that way. Confirmed by the user.
- **`<SHELL>` stands for the flavor name, not the shell name** (see the table above), so a test that prints `SHTUFF_INTERPRETER` needs no per-shell file. The bash 3.2 fallback test runs only in its own CI job, so it has a plain expected file that says `ash`.

## Time limit per test
Confirmed by the user. A test that never finishes, such as an `await` that waits forever, must not stall the whole CI job.
- **The runner enforces the limit itself,** in plain POSIX `sh`, because macOS has no `timeout` command by default. It starts each test in the background and checks it once a second. When the limit passes, it ends the test with a terminate signal, then a force kill after a short grace period, reports that test as failed with "timed out" along with the output it had so far, and carries on with the next test. A test can overrun by up to a second.
- **Default limits:** 30 seconds for ordinary tests and 600 seconds for the real-install tests in `tests/install/`, since package installs are slow.
- **`--timeout SECONDS`** on the runner sets one limit for the whole run, overriding both defaults.

## Testing package operations
- Two levels, as the user agreed:
  - **Dry-run tests** run everywhere, including a developer's machine. They check the decision: which installer was picked, which package names were resolved, and which messages were logged, with no change to the machine. They sit in the main `tests/` folder and run by default.
  - **Real-install tests** check the effect: the exit code, and whether the package is present afterward. They sit in their own subfolder, `tests/install/`, and the runner touches it only when told to. CI does that inside containers, and a developer cannot run an install on their own machine by accident.
- Real-install output differs by distribution, so those tests check results (exit code, package present), not full output. The subfolder `tests/install/` and the option `--install` that enables it are confirmed by the user.
- The user expected a separate file for the non-dry-run tests because the expected output differs. That is why the two levels are separate tests in separate folders, not one test with a flag.

## Continuous integration (GitHub Actions)
This is a fresh design. The existing shtuff repository has one workflow, `release.yml`, which builds a tarball when a tag starting with `v` is pushed. It has no ShellCheck, test, or cross-platform workflow. (A statement earlier in the session that it did was wrong.) The release step is reused where it still fits, and the rest is new. The user is open to rewriting any of it.
Five jobs. The first four were agreed to be recorded, and the fifth was added with spec 012:
1. **Fast job on every push:** ShellCheck, and the dry-run parity tests under bash, zsh, and ash.
2. **Container jobs on pull requests:** the real-install tests, one container per distribution: Ubuntu, Debian, Fedora, Rocky, and Arch.
3. **macOS job:** zsh and Homebrew are the Mac path, and GitHub offers macOS runners.
4. **Failure reporting:** a parity difference fails the build and shows the diff in the log.
5. **Documentation job:** on each release, a job builds the Docusaurus website from `docs/` and deploys it to GitHub Pages (spec 012). It also runs on every pull request, but deploys only on a release, and it fails on a broken link, a public function with no header, or a broken example (spec 012).
6. **FreeBSD job (added in 2.1):** GitHub has no FreeBSD runner, so an Ubuntu job boots a FreeBSD VM (the `vmactions/freebsd-vm` action) and runs the parity tests under bash, zsh, and dash from `pkg`, then the real-install tests with `--install` as root. The VM is thrown away after the job, so it counts as a disposable container for the install and `delete /` tests. Confirmed by the user.
### Triggers, release workflow, setup, and caching
Confirmed by the user.
- **Fast job:** every push and every pull request. It runs ShellCheck, the `zsh -n` check, the parity tests under the shells on the Ubuntu runner (bash, zsh, dash, and BusyBox from `apt`), the built single file, and the documentation build.
- **Container jobs, the macOS job, and the FreeBSD job:** pull requests and pushes to `main`, and they can be started by hand with `workflow_dispatch`. Each container job runs the real-install tests with `--install` and skips any shell the image does not have, which the runner already does.
- **Documentation deploy:** only on a release.
- **Release workflow:** starts when a tag matching `v*` is pushed. It reuses the same test jobs through `workflow_call`, so a release cannot ship if a test fails. After the tests pass, it builds the tarball and the single file, computes the checksums, creates the GitHub release with the matching `MIGRATION.md` section (spec 011), and deploys the documentation.
- **Setting up a container:** one script, `tests/ci/install-deps.sh`, installs what the tests need (zsh, Python 3, and so on) using whichever of `apt`, `dnf`, or `pacman` the image has.
- **Caching:** none at first, because the installs are small. The one exception is the Node package cache for the Docusaurus build, which `actions/setup-node` provides with one setting. Caching is added only if the jobs turn out slow.
- **Cost:** standard GitHub-hosted runners are free in public repositories, so these jobs cost nothing while the repository is public and uses no larger runners. In a private repository the jobs use the plan's included minutes, and macOS minutes count ten times, so the macOS job would then run only on pushes to `main`. Concurrent job limits on a free plan (20 jobs, 5 of them macOS) are above what these workflows use.

## Testing the built single file
- The parity runner also runs its tests against the built single file (spec 011), under bash, zsh, and ash, as well as against the source tree. The user agreed to this. In CI the build runs first, so a mistake in embedding a flavor fails before a release.

## Checks
These fail the run, not just a single test:
- An override in a flavor with no matching parity test (spec 002).
- A shared public function with no `_export` line after it (spec 002).
- Both checks look at the files themselves, so they need no interpreter other than the one running the runner.

## Notes from other specs that tests must cover
- A user-defined zsh function run through `task` and `async` sees the user's own shell settings, not sh emulation (spec 002).
- Exit codes follow spec 005: 0, 1, per-spec codes from 2 up, and 64 for a usage error.
- Prompts with no terminal use their defaults, or return 2 without one (spec 008).
- **A finished background job is noticed promptly.** A test starts a job that exits at once (`async`), then calls `await` on it and checks that `await` returns the job's exit code well within its time limit, under every shell. This watches the risk recorded in spec 004: a shell that reports a finished child as still alive until it reaps it would delay or hang `await`. If it fails in any shell, the status-file safeguard described in spec 004 is added. Confirmed by the user.

## Interpreters in CI
Confirmed by the user:
- **bash, newest:** the runner's own bash (5.x) in the fast job on every push.
- **bash 4.2, the minimum (spec 001):** the official `bash` image on Docker Hub, which is meant for testing scripts against different bash versions. Its tag list was not checked for 4.2, so if the tag is gone the workflow builds bash 4.2 from source.
- **bash 3.2, which must fall back:** the same image. The test checks that the framework selects the ash flavor and prints the warning (spec 001).
- **zsh:** installed from the package manager on the Ubuntu runner, plus the system zsh on the macOS job. The 5.0 minimum is a documented promise that is not tested on that exact version.
- **dash and BusyBox ash:** dash from the package manager, and BusyBox ash from the `busybox` package or an Alpine container, because they differ in small ways.

## Testing file operations safely
Confirmed by the user:
- **Every file test runs in a fresh temporary directory.** The runner creates it, runs the test inside it, and removes it afterwards. A test never touches anything outside it.
- **Protected paths are tested with `SHTUFF_DELETE_PROTECTED` (spec 007),** and with the built-in rules for the home and current folders, which point into the temporary directory. A test adds a path inside the temporary directory, then checks that `delete --recursive` on that path, and on its parent, is refused with exit code 2 and that nothing was deleted. In that test `rm` is replaced by a function that only prints, and `PATH` holds no `rm`, so a bug cannot delete anything.
- **Real-install tests run only with `--install`.** The runner refuses to run a test in `tests/install/` by name without it.
- **The home rule is tested with `HOME` pointed at the temporary directory,** so the built-in "home is protected" rule runs against a safe stand-in.
- **The real `/` is tested only in the disposable CI containers,** never on a developer machine. A test that `delete --recursive /` is refused would be destructive if the rule had a bug, and a throwaway container makes that harmless.

## ShellCheck
Confirmed by the user:
- **ShellCheck is one of the checks,** in the fast CI job. Any finding fails the job.
- **The mode depends on the file.** The shared modules, the root file, and the tests use the `dash` mode, which flags bash-only syntax such as `[[ ]]`, arrays, and `local -n` but accepts `local`, which spec 002 allows. The bash flavor uses the `bash` mode. The ash flavor uses the `dash` mode. ShellCheck does not support zsh, so the zsh flavor is skipped and gets a `zsh -n` syntax check instead.
- **A rule is turned off only with an inline `# shellcheck disable=` comment that gives the reason,** so exceptions are visible in the code. The expected case is the root file's `source` of files whose paths are only known at run time.

## Open questions
- None remaining for testing.
