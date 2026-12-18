# 005 - Naming Conventions

Status: Draft

## Purpose
Define one consistent naming principle for everything the framework exposes, so every capability (logging, tasks, and the ones still to come, such as package management and file operations) reads the same way.

## Principle
Use a prefix only where a name collision is a real risk, and use plain declarative names everywhere else. A name should say what the caller is doing, not how the framework does it.

## Rules
- **Environment variables** live in one shared global space, so they keep the `SHTUFF_` prefix. Example: `SHTUFF_LOG_LEVEL`, `SHTUFF_TASK_STYLE`. This is already decided in spec 003.
- **Functions** use plain, declarative names with no prefix. Example: `task`, not `shtuff_monitor`. A script reads naturally: `task <command>`.
- **Named arguments** of functions are short and plain too. Example: `style`, `trap`.
- **Declarative over mechanical.** `task` names what the caller is doing, running a task and getting feedback, rather than the mechanism, monitoring.
- **Yes/no checks start with `is_`.** A function that answers a yes/no question, and signals the answer through its exit code (zero for yes, non-zero for no), is named with an `is_` prefix, such as `is_supported` and `is_installed`, so a script reads naturally in an `if`: `if is_installed curl`.
  - The prompt `confirm` (spec 008) is exempt. It asks the user and does not check anything, so it keeps its plain name even though it also answers through its exit code.
- **Dry run is offered only where something changes.** Any function that changes the system may offer a `--dry-run` flag, and it works the same way everywhere: it logs what it would do, changes nothing, and returns zero. Functions that change nothing, such as logging, detection, and the `is_` checks, do not offer it. It is not a universal flag.
  - **A dry run returns zero only when the real call would go ahead.** It still checks the arguments and the safety rules, so it returns 64 for a usage error and the function's own code for a refusal or an unsupported platform (2 in specs 006 and 007). A dry run never hides a failure that the real run would hit. Confirmed by the user.
  - **A global setting turns dry run on for a whole script.** `SHTUFF_DRY_RUN` is `on` or `off`, and the default is `off`. When it is `on`, every function that offers `--dry-run` behaves as if the flag were given. The per-call `--dry-run` flag turns it on for one call. Confirmed by the user, who agreed that it matches the framework's pattern of an environment variable with a per-call override. There is no per-call way to turn it off, as with `SHTUFF_INTERACTIVE`. Confirmed by the user: with the global `on`, no single call can turn it off, so the setting can be trusted without reading the script. If a real need appears, a `--no-dry-run` flag is the planned solution and can be added without breaking scripts. The old `IS_DRY_RUN` variable is replaced (spec 010).
- **Multi-word function names use underscores**, such as `close_async_processes`, because hyphens are not valid in function names in strict POSIX sh.
- **A function name with more than one word starts with a verb.** The verb says the action and the noun follows it: `set_locale`, `for_each`, `close_async_processes`, and the private `_get_kv`, `_set_trap`, `_list_kv_keys`, `_read_secret`. This gives one reading order for multi-word names and replaces the earlier noun-first private names (`_kv_get`, `_trap_set`, and similar). Confirmed by the user. The new private names are my choices.
  - **Single-word names are free.** A one-word name does not need to be a verb, so `task`, `async`, `await`, `error`, `warn`, `info`, `debug`, `question`, `options`, `selections`, and `dependency` stay as they are, along with the private `_export`.
  - **The public APIs defined in the specs are exempt.** Their names are fixed as written, including the original prompt names (spec 008). The rule governs new multi-word names, public or private, and the private primitives. The `is_` checks already start with a verb. The generated name `_impl_<name>` used by the zsh wrapper (spec 002) is a storage name and not part of the API.
- **A leading underscore means private.** Private helpers, such as the registry code and the trap chaining, are underscore-prefixed and are not meant to be called by scripts. Only a leading underscore marks a function as private, so a public function with an underscore inside its name is fine.
- The framework itself, and the root file that is sourced, keep the name `shtuff`.
- These rules apply to every function and capability, including those added later.

## Exit codes
- **0 is success, and 1 is a general failure.** This holds for every function, except that `confirm` (spec 008) returns 1 for "no".
- **Codes 2 and up have meaning per function and are always documented in that function's spec.** The same number can mean different things in different specs, so a script checks the codes of the function it called. For example, 2 means an unsupported platform in spec 006, a refused request in spec 007, and no answer in spec 008.
- Codes stay small, away from the values the shell reserves (such as 126, 127, and codes above 128 for signals).
- A function that runs a command, such as `task`, returns that command's own exit code (spec 004).
- **64 means a usage error, in every function.** A missing or invalid argument, an unknown flag, or a value that is not allowed (such as a bad `--into` name) returns 64, so a script checks for it the same way everywhere. The function logs an error that says what was wrong. The number comes from the BSD `sysexits` convention, where 64 is a usage error. The user chose a shared code to keep the number of codes down. A usage error means the script author made a mistake, and fixing the script fixes it. A failure (1 and up) means the call was fine, but the system could not do the work. The user chose the term "usage error" over "wrong call".
- Specs 006 and 007 list 64 in their exit code tables.

## Opinionated framework
shtuff is an opinionated framework. The plain names are the names, and the framework does not bend them to fit a script.
- There is no prefix or alias setting for renaming the functions when sourcing.
- There is no collision check that skips a function when the name is already taken.
- Plain names are used for every function, including the log levels in spec 003 (`error`, `warn`, `info`, `debug`).

## Tradeoff
Functions share a single namespace in the shell. A script that already defines its own function with the same name, for example its own `task`, or its own `error`, would clash with the framework. This is accepted because the framework is something a script opts into by sourcing it, and avoiding a clash is the script author's responsibility. In practice the shell lets the last definition win, so source order decides which version is used, and the framework adds nothing on top of that.

## Argument syntax
The same syntax applies to every function.
- **The main argument is positional.** It has no name. For `task`, it is the command: `task make build`. This is easier to read and puts the purpose of the call up front.
- **Options are long flags**, written with a space before the value: `--style none`, `--display live`.
- **There are two kinds of main argument, and each has its own rule for where flags may go.**
  - **Functions that take a command** (`task`, `async`): flags come first, and the main argument comes last. The first thing that is not a flag starts the main argument, and everything after it belongs to the command, including any flags of its own.
  - **Functions that take plain values** (`write`, `copy`, `move`, `create`, `delete`, `install`, and so on): flags may go before or after the values, so `write "hello world" --to Notes.txt`, `write --to Notes.txt "hello world"`, and `copy notes.txt --to backup/` are all valid.
- **`--` ends flag parsing in both cases.** Everything after it is the main argument, literally. It is optional, and is useful when the main argument begins with dashes or literally contains a flag name: `task --style none -- make build`, or `write --to notes.txt -- "--to"`.
- **A flag may take a list of values.** A list flag consumes every value after it, up to the next flag or up to `--`. Examples: `--apt apache2 curl --dnf httpd curl -- apache curl` (spec 006) and `selections --default curl unzip -- "Which packages?" nodejs curl unzip` (spec 008). If nothing closes the list, the values that follow, including the main argument, are read as part of it, so put a list flag last or end it with `--`. Values are separated by spaces, never commas.
- A function that defines something, such as `dependency`, takes the name of the thing it defines as its first argument, before any flags. The flags and the main argument follow: `dependency web --apt apache2 curl -- apache curl`.
- A call with no options is just the function and its main argument: `task make build`.
- Long calls can be spread over several lines with backslash continuations, one flag per line, with the main argument last:

```sh
task \
  --style none \
  --display live \
  make build
```

### Why a command must come last
Putting flags after a command is not reliable. The command has free-form arguments of its own, so in `task make build --style none` the function cannot tell whether `--style` belongs to it or to `make`. A `--` after the command does not fix this either, because many real commands contain their own `--`, such as `git checkout -- file` or `npm install -- foo`. Flags first, main argument last is also the shape of familiar tools like `env`, `nice`, `sudo`, and `time`.

### Why plain values may take flags on either side
The problem above comes from the main argument being a command with free-form arguments of its own. A plain value, such as a string or a file name, has no flags of its own, so `write "hello world" --to Notes.txt` is unambiguous. Allowing flags on either side reads more naturally. It is also simple to parse in plain POSIX sh: loop over all the arguments, collect the known flags, and treat everything else as values. The cost is two rules instead of one, which is why the split is stated here.

## Open questions
- None remaining for naming conventions.
