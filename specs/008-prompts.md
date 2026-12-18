# 008 - Prompts

## Purpose
Prompt functions ask the user questions while a script runs, based on the context of the question. They are part of the framework's scope, so scripts can ask without writing their own reading and validation code.

## Functions
The names are the original shtuff names, chosen by the user because they read well in a script and are already familiar.
- `confirm` asks a yes or no question. It reads naturally as a condition: `if confirm "Continue?"; then`.
- `options` asks a question with several choices and returns the one the user picks.
- `question` reads one line of free-form text.
- `selections` lets the user pick several items.

Only environment variables carry the `SHTUFF_` prefix (spec 005).

## Numbered selection
- `options` shows the choices as a numbered list in the order given, and the user selects one by typing its number. The user confirmed this matches how the original worked: everything is indexed by its position, and the number selects the option.
- Invalid input asks again (as in the original).
- Arrow-key selection is left out, because raw key reads differ between shells.

## Defaults and no terminal
- Each prompt may take a default answer with `--default`, for example `confirm --default yes "Continue?"`. Confirmed by the user.
- When there is no terminal to ask, such as in CI or with stdin closed, the prompt uses its default and returns as if the user had chosen it. If no default was given, it fails with a non-zero exit code. Confirmed by the user.
- There is no global way to supply answers from outside the script, such as an assume-yes variable or an answers file, because that needs names for every prompt. It may be added later if it proves necessary. The user agreed to start with the default argument only.

## Returning the answer
- `confirm`, `options`, `question`, and `selections` store their result in a variable. By default it is `answer`, as in the original, so existing scripts keep working. The caller may name another variable with `--into NAME`, for example `options --into editor "Which editor?" ...` sets `$editor`. This follows the `--handle` pattern for `async` in spec 004. Confirmed by the user.
- The variable name is checked to be a valid name (letters, digits, underscores, not starting with a digit) before it is used. A bad name fails with exit code 64 (spec 005) and logs an error that says what was wrong. Without the check, a name such as `x; rm -rf ~` could run as a command, because setting a variable by name needs `eval`. Confirmed by the user.
- `options` stores the chosen text, not the number.
- `selections` stores a newline-separated list, one chosen item per line, in the order the choices were listed, because shared code has no arrays (spec 002). A choice that contains a newline is rejected as a usage error (64). Confirmed by the user, who asked that the design be intuitive for script writers. The old `answers` array goes away (spec 010).
- `confirm` takes `--into NAME` like the other prompts and stores the text `yes` or `no` in the variable (`answer` by default), and also answers through its exit code (see Exit codes), so `if confirm ...; then` still works. On a cancel, the variable is left unset. Confirmed by the user. The text `yes`/`no`, instead of 1/0, was proposed because 0 already means yes in the exit code, and the user agreed.
- `answer` is the one framework variable without the `SHTUFF_` prefix. It is an output the caller reads, not a setting, and it is kept for continuity with the original.

## Giving the choices
- `options` and `selections` take the choices as plain values after the prompt, for example `options "Which editor?" nano vim code`. The original used a repeated `--choice` flag for each option. The user chose plain values ("clean values"), so existing scripts need their `--choice` flags removed.
- Following spec 005, the flags (`--default`, `--into`) may go before or after the values. A choice that starts with a dash is given after `--`, which ends flag parsing. A choice with spaces is quoted.
- With `--default`, the value must be one of the choices, as written. A default that is not among them is a usage error: it fails with exit code 64 and logs an error naming the missing default, so the mistake shows up the first time the script runs. Confirmed by the user.

## Flavor needs
- Prompts need one flavor primitive, `_read_secret`, for hidden input (spec 002). Everything else is plain line input, `printf`, and POSIX `read`, so nothing else comes from the flavors. Single key presses are not used.

## Terminal only
- Prompts print their question, menu, and hints to stderr, so a script's stdout stays clean. Confirmed by the user.
- `confirm` shows `[y/n]` and accepts `y`, `yes`, `n`, and `no` in any letter case. Confirmed by the user.
- Prompts use plain terminal input and output only. There is no whiptail, `dialog`, `zenity`, or other dialog tool, so there is one code path that behaves the same in bash, zsh, and ash, over SSH, and in containers. Confirmed by the user.
- A style setting (like `auto` in the task style, spec 004) that uses whiptail when it is installed may be added later. Prompt functions would not need to change.

## Cancelling
- Ctrl-D (end of input) cancels the prompt. The prompt returns a non-zero exit code and leaves the answer variable unset, so a script can tell a cancelled prompt from an empty answer. Confirmed by the user.
- Ctrl-C keeps its normal shell behavior and stops the script. The framework does not catch it for prompts. Confirmed by the user.
- `confirm` with a default: Ctrl-D cancels and does not use the default. A bare Enter uses the default, and the menu marks it, such as `(default 2)`. With no default, a bare Enter asks again, as in the original. Confirmed by the user.

## Exit codes
- 0: answered. For `confirm` it means yes.
- 1: `confirm` only: the user answered no.
- 2: no answer. The user cancelled, or there was no terminal and no default. The answer variable is left unset.
- 64: a usage error, such as a missing prompt text, an invalid `--into` name, or a default that is not one of the choices. This is the framework's shared code for usage errors (spec 005).
- `if confirm ...` treats every code except 0 as no, so a cancel takes the "no" branch. A script that must tell them apart checks for 2.
- `confirm` answers through both the handle and the exit code. Confirmed by the user. A bare `confirm "Continue?"` returns 1 on "no", which stops a script that runs under `set -e`. Such a script uses `confirm` as a condition (`if confirm ...; then`), or runs `confirm ... || true` and reads the answer variable afterward.
- Codes 0, 1, 2, and 64 are confirmed by the user. Code 64 replaced my earlier 3 for usage errors.

## Interactive setting
- `SHTUFF_INTERACTIVE` is `auto` (default), `on`, or `off`. For prompts, `auto` and `on` ask the user when there is a terminal. `off` never asks: every prompt uses its default, or fails with exit code 2 when it has none, even when a terminal exists. This covers an unattended run that happens to have a terminal, such as a script started over `ssh -t` by automation.
- Spec 006 uses the same setting for package installs, where `auto` means non-interactive. `auto` therefore means different things for installs and prompts, and both specs say so. Confirmed by the user.
- Prompt functions take no per-call interactive flag. A per-call `--default` already says what happens when there is nobody to ask.

## Logging and secrets
- The prompt text and the user's typed input go only to the terminal. For `confirm`, `options`, and `selections`, the framework also logs one info line with the question and the chosen answer, for example `options "Which editor?" -> vim`. Free-text answers from `question` are never logged. The log records only that the question was answered. Confirmed by the user, including the format: an info line that starts with `prompt` and the function name, then the question, an arrow, and the answer.
```
2026-12-13 23:21:05 -0500 [INFO] prompt options "Which editor?" -> vim
2026-12-13 23:21:09 -0500 [INFO] prompt confirm "Continue?" -> yes
2026-12-13 23:21:14 -0500 [INFO] prompt question "Project name?" -> answered
```
A cancel logs `-> cancelled`, and a default used with no terminal logs `-> vim (default)`, so a reader can tell the script chose it.
- `question --secret "API token?"` hides the typing and never logs the answer. The user agreed to a flag for this and chose the name `--secret`, over `--sensitive`, `--hidden`, and `--password`. Example: `question --secret --into token "API token?"`. Confirmed by the user.
- **Hiding input is a primitive, `_read_secret`, with a different implementation per flavor** (spec 002). Bash and zsh use their own `read -s` to hide the typing. Ash, which has no `read -s`, uses `stty -echo`. (Correction at the step 5 review: zsh's `read -s` does not turn echo back on before the script's own INT trap runs, so restoring the terminal is not left to the shells; see below.) The user chose this over `stty` in every shell. The user confirmed that it is bash and zsh that use their own `read -s`.
- In the ash flavor, the prompt saves the terminal settings first and restores them on every exit path, including Ctrl-C and Ctrl-D. This needs a small trap that chains with the trap handling in spec 004, using `_get_trap` and `_set_trap` (spec 002). A script ended with `kill -9`, or a closed terminal, cannot be cleaned up, so the terminal can stay silent until the user runs `reset`. Accepted.
- The prompt prints a hint such as `(input hidden)`, so the user does not think it froze, and prints a newline afterward, because the Enter is not echoed. If input is not a terminal, there is nothing to hide, and the line is read as it is. The hint is printed right after the prompt text as `(input hidden)`. Confirmed by the user.
- Needs testing in real shells under a pseudo-terminal (spec 009). Not tried yet.
- The answer is stored in a shell variable and stays there for as long as the script keeps it. Scripts should unset it when done.
- `question` accepts an empty answer when it has no default. With `--secret` and a default, a bare Enter uses the default, and the default is not shown. Confirmed by the user.
- **Signals during hidden input, in every shell.** Chosen by the user at the step 5 review, replacing the earlier ash-only rule. `question --secret` runs in the script's own shell: at a terminal it saves the terminal settings and wraps the script's INT, TERM, and HUP traps (`_get_trap`, `_set_trap`) before it prints the prompt, so a signal at any moment after the prompt appears is handled. On Ctrl-C, a hangup, or TERM, the wrapper turns echo back on, puts the script's traps back, and then runs the script's own trap for that signal. A script with no trap of its own ends with 128 plus the signal number (130 for Ctrl-C), as it would without the framework. If the script's trap does not exit, the prompt is cancelled with exit code 2. The read itself runs in a child process in every flavor, so the signal always ends it: BusyBox ash holds a trap until its `read` builtin returns, and bash and zsh would go on reading after the trap, with the typing shown.

## Selections
- The user types the numbers of the items wanted, separated by spaces or commas, such as `1 3` or `1,3`, and presses Enter. This is how the original plain-terminal fallback worked (it used whiptail's checklist when installed, which is dropped here).
- At least one number is required, every number must be between 1 and the number of choices, and invalid input asks again with a message. Duplicates count once.
- The result is stored in the answer variable as one choice per line, in the order the choices were listed, not the order typed (as in the original).
- A toggle loop with a checklist display, and an arrow-key menu, are left out. The toggle loop may be added later as a style.
- Following the original is confirmed by the user. Differences from the original code: the shared version prints the prompt text with `printf` and uses plain POSIX `read`, not `read -p` (bash-only, and a coprocess option in zsh), and Ctrl-D cancels the prompt with exit code 2 in every shell, bash, zsh, and ash alike, instead of asking again forever as the original does when its input ends. Only hidden input (`_read_secret`) differs by flavor.
- Defaults: `options` takes one `--default` value. `selections` takes a single `--default` flag followed by a list of values, with no commas: `selections --default curl unzip -- "Which packages?" nodejs curl unzip`. The user chose this over a repeated flag and over a comma-separated list. Confirmed by the user.
- This follows the list rule already used in spec 006 (`--apt apache2 curl --dnf httpd curl -- apache curl`): a flag that takes a list consumes every value after it up to the next flag or up to `--`. So the list must be closed by `--` or by another flag, or the prompt and choices would be read as defaults. The call can also put the prompt and choices first and the flag last: `selections "Which packages?" nodejs curl unzip --default curl unzip`. A choice with spaces is quoted, and one that starts with a dash must go after `--`.  The rule is stated in spec 005.
- Each default is matched as text against the choices, as in `options`, and one that is not among them fails with exit code 64.
- The menu marks each default, and pressing Enter with no input chooses all the defaults. With no terminal, the defaults are returned, one per line. Without defaults, Enter alone asks again.
- Defaults are given as text, not as positions, so lists built at runtime stay correct. The prompt shows the matching numbers in the menu. Choices that are numbers are still matched as text. If two choices have the same text, the first one matches. Confirmed by the user.

## Reading the list: the loop and `for_each`
- The documentation shows a loop that reads the list one line at a time. It works the same in bash, zsh, and ash, and keeps items with spaces intact. A here-document is used, not a pipe, because a pipe runs the loop in a subshell in bash and ash, and variables set inside it are lost:

```sh
while IFS= read -r tool; do
    setup_tool "$tool"
done <<EOF
$tools
EOF
```
- A space-separated list is not used, because `for p in $answer` does not split in zsh, which would break the writer's own code.
- **`for_each LIST COMMAND [ARGS...]`** is a public helper that runs the command once per line of the list, with the item appended as the last argument: `for_each "$tools" setup_tool` runs `setup_tool "git"`, and so on. Included alongside the documented loop. Confirmed by the user.
- It returns 0 when the command succeeded for every item (an empty list is 0), and 1 when it failed for one or more. It continues through every item, logs an error that names each failed item and its exit code, and returns 1 at the end, as the multi-file operations in spec 007 do. It returns 64 for a usage error, such as no command. This lets the writer wrap it: `if for_each "$tools" setup_tool; then`. Confirmed by the user.
- `for_each` lives in a new shared module, `lib/util.sh`, for general helpers that are not about any one capability. It loads after `prompts.sh` (spec 002). Confirmed by the user, who agreed to the module. The name `for_each` is my suggestion (multi-word names use underscores, spec 005), and a plain `each` would clash more easily. The name is confirmed by the user.
- In zsh the helper restores the user's own shell settings just before running the command, as `task` does (spec 002), so the user's function runs as native zsh. Needs a parity test (spec 009).
- `for_each` skips empty lines in the list. Confirmed by the user.
- `for_each` takes no flags, and it always passes the item as the last argument. It changes nothing by itself, so `--dry-run` has no meaning for it, and the command it runs follows `SHTUFF_DRY_RUN` on its own. A script that needs the item elsewhere writes a small function or uses the documented loop. Confirmed by the user.

## Reference: the original shtuff prompts
From the public repo rmayobre/shtuff (`src/prompts/` and its README):
- `confirm PROMPT` returns 0 for yes, 1 for no, and 2 if no prompt was given. It uses whiptail if available, and otherwise a `[y/n]` terminal prompt.
- `options PROMPT --choice VALUE [--choice VALUE ...]` shows a numbered list, asks again on invalid input, and stores the chosen text, not the number.
- `question PROMPT` reads one line of free text.
- `selections PROMPT --choice VALUE ...` lets the user pick several items and fills an array.
- All of them put the result in the global variable `answer` (or `answers` for `selections`), and do not print it.

## Prompts inside tasks
- "Prompts" means the framework's four prompt functions (`confirm`, `options`, `question`, `selections`), not any `read` in a script. A script's own `read` is the script's business, except that inside `task` and `async` input is closed for everything (spec 004).
- A prompt decides whether to ask by checking that input is a terminal (`[ -t 0 ]`). Inside `task` or `async` input is closed, so there is no terminal, and the no-terminal rule applies: the prompt returns its `--default`, or returns 2 and logs an error when it has none. No special detection of tasks is needed. Confirmed by the user.
- When a prompt cannot ask and has no default, the error reads: `no terminal to ask "<question>": input is closed or not a terminal (this happens inside task and async)`. The message mentions tasks because that is the confusing case. Confirmed by the user.
- Prompts do not read from `/dev/tty` to get around a closed input, because the indicator draws on the same terminal and the question would mix with the animation. Ask before or after the task. Confirmed by the user.

## Open questions
- None remaining for prompts.
