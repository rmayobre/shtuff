# 006 - Package Management

Status: Draft

## Purpose
Provide a consistent API for installing and updating packages that behaves the same on every distribution and on every flavor (bash, zsh, ash), hiding the differences between package managers.

## Background
The current shtuff collection already targets several Linux distributions (Ubuntu, Debian, Fedora, Rocky Linux, Arch) and several package managers (APT, DNF, YUM, Pacman, Zypper, Snap, Flatpak). The framework builds on that scope. Version 2.1 adds FreeBSD and its package manager, `pkg`. Confirmed by the user.

## Requirements (draft)
- Function names follow spec 005: plain and declarative, with settings as `SHTUFF_` environment variables and options as long flags that come first.
- Long-running operations such as installs and updates run through the task functions (spec 004), so the user sees the indicator and status message.
- Messages go through the logging functions (spec 003).
- Privilege checking is part of the design, since installing packages usually needs root (see Privilege).

## Operations
The core set:
- `install`: install one or more packages
- `remove`: remove them
- `update`: refresh the package index
- `upgrade`: upgrade what is installed
- `clean`: remove leftovers from the package manager, such as cached package files
- `is_installed`: check whether a package is installed (a yes/no check, so it uses the `is_` prefix from spec 005). It takes a plain package name, as the system package manager knows it: `is_installed curl`. Confirmed by the user.
- `install` and `remove` also take plain package names with no definition, such as `install curl`, and one call may name several definitions, such as `install --dependency web db`. Confirmed by the user.

Search is left out for now, since it is mostly interactive and varies the most between managers.

## Two concepts
Installing things is split into two separate concepts, because they are different jobs.
- **Dependencies** represent the libraries and tools a script needs. They are installed by the machine's system package manager.
- **Apps** represent applications that can be installed through application installers such as Flatpak, Snap, and Homebrew, and also through package managers.

A server typically installs dependencies. A desktop may install dependencies and apps. Because apps can come from several installers, the choice of installer (a preference order) belongs to apps, not to dependencies.

The names pair naturally: a script installs its dependencies and its apps, for example `install --dependency web` and `install --app firefox`.

## Dependencies
- A dependency definition is a named collection of packages that can be installed or removed together. The function that defines one is `dependency`.
- The main reason for this is that each package can have a different name on each package manager or platform. A dependency definition maps its packages to the correct names for the platform it is installing to, so the same definition works everywhere.
- Installing or removing a dependency installs or removes every package in it, using the right names for the detected package manager.
- By default the machine's system package manager installs them, so the order of the flags in a definition does not matter. A dependency can prefer a different installer, such as Homebrew; see below.

### Defining a dependency
- A dependency is defined with one call. The first argument is its name. It is followed by one named argument per package manager, and each takes the list of package names for that platform. The script does not need to run the function once per manager.
- After a `--` comes the default list of packages, which is used for any package manager that does not have its own named list.

```sh
dependency web \
  --apt apache2 curl \
  --dnf httpd curl \
  -- apache curl
```

- In this example the `web` dependency installs `apache2` and `curl` on APT, `httpd` and `curl` on DNF, and `apache` and `curl` on any other package manager.
- **No list for the platform.** If the detected package manager has no named list and the definition has no default list, installing or removing the dependency fails with an error (spec 003) and a non-zero exit code, and nothing is installed or removed. A dependency means the whole set, so a clean failure is safer than quietly doing part of it or none. A script can check ahead of time with `is_supported`.
- A flag takes every value that follows it, up to the next flag or the `--` marker. The name comes first, before any flag, so it cannot be mistaken for one of the values.
- The default list is the main (positional) argument, so the call keeps the shape from spec 005: flags first, main argument last.
- Internally, plain POSIX sh has no arrays, so the ash flavor stores each list as a delimited string. The bash and zsh flavors may use their native arrays and associative arrays.

### Package manager detection
- The framework detects the system package manager by checking which commands exist, in a fixed order: `apt-get`, `dnf`, `yum`, `pacman`, `zypper`, `apk`, `pkg`, then `brew`. The first one found wins. `dnf` comes before `yum` because Fedora and Rocky have both. `apk` (Alpine) was in the old shtuff and is kept, and a definition takes an `--apk` list. Confirmed by the user.
- FreeBSD's `pkg` was added in 2.1. Its installer name and definition flag are `pkg` and `--pkg`. It counts only when `uname -s` prints `FreeBSD`, because illumos and Solaris have an unrelated `pkg` command with different options. FreeBSD keeps `SHTUFF_PLATFORM=unix` (spec 002); there is no separate platform value.
- Homebrew is the system package manager on macOS, where none of the Linux managers exist, so a Mac resolves to Homebrew. A dependency definition takes a `--brew` list like any other manager.
- Homebrew is last in the order so that a Linux machine that also has Homebrew installed keeps using its native package manager by default.
- Snap and Flatpak are not part of this detection. They matter only for apps.
- If no system package manager is found, the framework logs an error and returns non-zero.

### Preferring an installer for a dependency
A user can prefer another installer, such as Homebrew, for a specific set of dependencies on a Linux machine. There are two ways to say so, and both are supported.
- **Per call.** `install --installer brew --dependency web` prefers Homebrew for that call, while another dependency in the same script still uses the native manager.
- **In the definition.** A dependency can take a `--prefer` flag naming the installer, for example `--prefer brew`, so that dependency always tries Homebrew first on any machine where it is present.
- **Machine-wide.** The environment variable `SHTUFF_DEPENDENCY_INSTALLER` sets a preferred installer for the whole machine.
- **Precedence**, highest first: the per-call flag, then the preference in the definition, then the machine-wide variable, then the detection order above.
- If the preferred installer is not present, or the dependency has no list for it, the framework falls back to the detected package manager and logs a warning. A dependency only works under a preferred installer if its definition has a list for it, such as `--brew`.

## Privilege
- The framework runs as the current user and only escalates when the installer needs it.
- Installers that do not need root, such as Flatpak and Homebrew (which refuses to run as root), run as the current user. Flatpak installs for the current user only (`--user`). Confirmed by the user.
- The system package managers (`apt-get`, `dnf`, `yum`, `pacman`, `zypper`, `apk`, `pkg`) and Snap use `sudo` when the script is not already running as root. Snap is included because it needs root. Confirmed by the user. When the script is already root, no `sudo` is used. FreeBSD does not ship `sudo` in its base system, so a FreeBSD script that is not root needs the `sudo` package; other tools such as `doas` are not used.
- Privilege checking follows the design requirement above and reports problems through the logging functions (spec 003).

## How operations run
- The package functions do not draw anything themselves. When `install` runs the package manager, it does so through `task` (spec 004), which is `async` followed by `await`. The indicator, the status messages, and the output capture all come from there.
- The caller just writes `install --dependency web`. The wrapping in `task` happens inside the function. A caller should not write `task install ...` themselves, since that would nest one indicator inside another and put the `sudo` check under the indicator.
- The `sudo` check runs in the function itself, up front, and only then does the function hand the actual command to `task`. This is so a password prompt never appears under the indicator. The framework runs `sudo -v` before any indicator appears. If `sudo` is missing, or the password fails, it logs an error and installs nothing.
- All the task settings carry over, so the style, the display, and the three messages apply to package operations too. A script that already shows its own progress can set the style to `none`, per call or through the environment variable.

## Cleaning
After installs and removals, package managers leave things behind: cached package files, orphaned dependencies that nothing needs anymore, and sometimes stale metadata. Cleaning reclaims disk space, which matters on servers and containers.
- `clean` removes the cached files for the detected installer. Each manager does this differently, for example APT has separate cache and orphan steps, Pacman needs separate steps too, and Homebrew has a single cleanup command. The differences are handled inside each installer.
- **Orphan removal is optional.** Removing orphaned dependencies is riskier than clearing a cache, so it is off by default. A flag turns it on: `clean --remove-orphans`.
- `clean` changes the system, so it supports `--dry-run`, and in a dry run it logs what it would remove without removing anything.
- It runs through `task` with its own messages, and uses the same privilege handling and exit codes as the other operations.
- By default `clean` touches only the system package manager. To clean another installer, such as Flatpak's unused runtimes, pass `--installer` for that call: `clean --installer flatpak`. This reuses the flag from installs and keeps a plain `clean` from touching anything unexpected.

| Operation | Pending | Success | Failure |
| --- | --- | --- | --- |
| `clean` | `Cleaning package cache` | `Cleaned package cache` | `Failed to clean package cache` |
| `clean --remove-orphans` | `Cleaning package cache and orphans` | `Cleaned package cache and orphans` | `Failed to clean package cache and orphans` |

The commands per installer, confirmed by the user:

| Installer | `update` | `clean` | `--remove-orphans` adds |
| --- | --- | --- | --- |
| apt-get | `apt-get update` | `apt-get clean` | `apt-get autoremove -y` |
| dnf, yum | `makecache` | `clean all` | `autoremove -y` |
| pacman | `pacman -Sy` | `pacman -Sc --noconfirm` | `pacman -Rns --noconfirm` on the list from `pacman -Qdtq`, skipped when it is empty |
| zypper | `zypper refresh` | `zypper clean --all` | not supported: a warning, and the cache is cleaned only |
| apk | `apk update` | `apk cache clean` | nothing, since `apk del` already removes orphans |
| pkg | `pkg update` | `pkg clean -y` | `pkg autoremove -y` |
| brew | `brew update` | `brew cleanup` | `brew autoremove` |
| flatpak | `flatpak update --appstream` | `flatpak uninstall --unused` | nothing more |
| snap | not supported (2) | not supported (2) | |

## Messages
- Package operations pass their own status messages to `task` (spec 004), built from the name the caller gave them, instead of using the generic defaults. For example, installing the `web` dependency uses:
  - pending: `Installing web`
  - success: `Installed web`
  - failure: `Failed to install web`
- The caller can still override any of the three with the `pending`, `success`, and `failure` flags.
- The other operations follow the same pattern with their own wording. The exit code stays out of the failure messages, since the log already records it.

| Operation | Pending | Success | Failure |
| --- | --- | --- | --- |
| `install web` | `Installing web` | `Installed web` | `Failed to install web` |
| `remove web` | `Removing web` | `Removed web` | `Failed to remove web` |
| `update` | `Updating package index` | `Updated package index` | `Failed to update package index` |
| `upgrade` | `Upgrading packages` | `Upgraded packages` | `Failed to upgrade packages` |

### Naming what failed
- A failure message names the dependency or app that failed, plus the resolved package names it was trying to install or remove, since the framework already knows which names it resolved. For example: `Failed to install web (apache2, curl)`. The log holds the package manager's own error output.
- How much a manager can report varies. APT usually fails the whole transaction, while Homebrew installs what it can and reports each failure. So by default the message reports the whole set.
- **Per-package mode.** The framework can instead install or remove package by package, so it knows exactly which ones failed and can report all of them, for example `Failed to install web: curl`. The cost is that it is slower, and some managers resolve dependencies better in one transaction.
- Per-package mode is a global setting, an environment variable: `SHTUFF_PACKAGE_MODE`, with the values `batch` (the default, one transaction) and `each` (package by package). It follows the same rules as the other settings.
- In per-package mode, the operation returns 1 if any package failed.
- In per-package mode each package shows its own status lines (`Installing curl`, `Installed curl`), and a summary line follows: `Failed to install web: curl` on a failure, `Installed web` otherwise. Messages the caller passes with `pending`, `success`, and `failure` apply to each package. Confirmed by the user.
- Plain package names, such as `install curl jq`, run as one item named after the packages (`Installing curl, jq`). They use the per-call `--installer` or `SHTUFF_DEPENDENCY_INSTALLER` when that manager is present, and the detected manager otherwise. Confirmed by the user.

## Interactive and non-interactive installs
Many package managers sometimes stop and ask a question mid-install, such as whether to continue, or a configuration question. `task` launches the command in the background and captures its output, so the prompt text would never appear on screen, and the spinner would appear to spin forever. So:
- **Non-interactive is the default.** Each installer passes whatever its manager needs to answer prompts automatically, and this is handled inside each installer. For example, APT gets its assume-yes flag and the environment setting that silences configuration questions, Pacman gets its no-confirm flag, `pkg` gets `-y` and `ASSUME_ALWAYS_YES=yes` (which also answers the question `pkg` asks before it bootstraps itself on a fresh system), and Homebrew has no install confirmation to begin with. No manager can promise zero prompts, because a package's own install script may still ask something.
- **A prompt fails the install.** The framework launches every task with its standard input closed (see spec 004), so anything that tries to ask for an answer gets an immediate end of input instead of waiting forever. The install returns a non-zero exit code and logs what it was trying to ask, with the captured output in the log. It does not stop the script by itself, since errors never stop a script on their own (spec 003). The script decides, so with `set -e` the failed install stops it, and without that the script can check the result and carry on.
- **An optional flag turns interactive mode on.** `install --interactive --dependency web` runs the package manager in the foreground, attached directly to the terminal, so the user sees its normal output and can answer its prompts. `task` is not used for that call, so there is no indicator, no output capture, and no pending, success, or failure status lines. The framework still logs an info line when the install starts and a result line with the exit code when it finishes. The package manager's own output goes to the screen and is not captured into the log.
- **A global setting.** `SHTUFF_INTERACTIVE` is `auto` (default), `on`, or `off`. For installs, `auto` and `off` mean non-interactive, and `on` means the package manager runs in the foreground, as with `--interactive`. The per-call `--interactive` flag turns interactive mode on for one call and overrides the setting. There is no `--non-interactive` flag, because the global covers the rare case. The same setting also governs the prompt functions (spec 008). The user chose the bare `--interactive` flag, and confirmed the `SHTUFF_INTERACTIVE` setting with its three values, including that `auto` means different things for installs and for prompts (spec 008).
- In interactive mode the installer leaves out the flags and the setting that answer prompts automatically (such as `-y`, `--noconfirm`, `DEBIAN_FRONTEND=noninteractive`, and `ASSUME_ALWAYS_YES=yes`), so the manager can ask its questions. Confirmed by the user.
- `remove`, `update`, `upgrade`, and `clean` also accept `--interactive`, because they can ask the same kinds of questions. Confirmed by the user. The `SHTUFF_INTERACTIVE` setting applies to these operations in the same way.
- The `sudo` password prompt is the exception to closed standard input, because `sudo` reads from the terminal directly. That is why the `sudo` check happens up front.

## Dry run
- `install`, `remove`, `update`, `upgrade`, and `clean` accept a `--dry-run` flag, because they change the system. The checks (`is_installed`, `is_supported`) change nothing, so they do not.
- A dry run logs what it would do, for example which installer it picked, which package names it resolved from the dependency or app, and whether `sudo` would be used. It runs no install, remove, update, or upgrade, skips the `sudo` check, and returns zero.
- This follows the dry-run convention in spec 005.

## Exit codes
Separate codes let a script tell "this machine can't do that" from "the install itself failed". Codes are kept to small numbers, away from the values the shell itself reserves (such as 126, 127, and codes above 128).

| Code | Meaning |
| --- | --- |
| 0 | Success. Also returned by a dry run. |
| 1 | General failure, for example the package manager ran and the install, remove, update, or upgrade failed. The package manager's own exit code and its captured output are logged. |
| 2 | The platform is not supported: no supported installer was found, or the dependency or app has no list for the platform. |
| 3 | Privilege failure: root is needed, the script is not root, and `sudo` is missing or its password check failed. |
| 64 | Usage error: a missing or invalid argument, or an unknown flag. Shared by every function (spec 005). |

- A prompt that fails a non-interactive install cannot be reliably told apart from other install failures, so it returns 1 with the captured output explaining what it tried to ask.
- The `is_` checks follow the yes/no rule from spec 005: zero for yes, non-zero for no.

## Checking support
- `is_supported` tells a script whether a dependency supports the current platform: `is_supported --dependency web`.
- It returns zero if the definition has a list for the detected installer, or a default list, and non-zero otherwise.
- This lets a script check ahead of time instead of failing partway through, and it reads well in an `if`.

## Apps
- An app is an application that may be provided by several installers, such as Flatpak, Snap, Homebrew, or the system package manager itself.
- An app is defined with one call that mirrors `dependency`. The first argument is the name of the app, and each named argument is an installer with the name of the app for that installer. An app is usually one package per installer.

```sh
app firefox \
  --flatpak org.mozilla.firefox \
  --snap firefox \
  --apt firefox
```

- **Order is preference.** The order of the flags in the definition is the preference order. The framework uses the first installer in the list that is present on the machine. On a desktop with Flatpak, Snap, and APT, the example above installs through Flatpak. On a machine with only APT, it installs through APT.
- Parsing the flags in sequence preserves this order, including in plain POSIX sh.
- **The person running the script can override the order**, because the script author's preference may not match the machine. The environment variable `SHTUFF_APP_ORDER` (for example `SHTUFF_APP_ORDER="snap flatpak"`, confirmed by the user) sets a machine-wide preference, and the flag `--installer snap` overrides it for a single call. Either one wins over the order in the definition.
- **Casks.** On macOS, Homebrew installs graphical apps with casks, which use a different command from its normal packages. An app definition can carry a `--cask` flag for this, for example `--flatpak ... --brew firefox --cask firefox`.
- `--cask` applies on macOS only. On Linux, Homebrew installs only command-line tools and libraries (formulae), and casks are built around Mac packaging, so the `--cask` entry is skipped there, the same way any installer that is not present is skipped. A Linux machine with Homebrew never touches the cask list.
- On a Mac, Homebrew is the system package manager for dependencies (`--brew`), and `--cask` is for desktop apps.
- On Linux, Homebrew is a dependency tool. It is useful for getting newer versions of command-line tools than the distribution ships, which fits the preference option for dependencies (`--prefer brew`). For desktop apps on Linux, the installers are Flatpak, Snap, and the distribution's own package manager.
- If none of the installers in the definition is present on the machine, installing the app fails with an error and a non-zero exit code, and nothing is installed.
- If `--installer` names an installer the dependency or app cannot use here (not present, not in the definition, or an app installer such as Flatpak for a dependency), the call logs a warning and falls back, as with a preferred installer. Confirmed by the user.
- Flatpak installs name no remote, so they rely on one matching remote, such as Flathub. Confirmed by the user.

## Open questions
- None remaining for package management.
