# AGENTS.md — shtuff

Guidance for AI agents working in this repository. Read this file before
creating or modifying installer or update scripts.

---

## What Is shtuff?

**shtuff** is a Bash utility library. Scripts source it to get:

- Cross-platform package management (`install`, `update`, `uninstall`, `clean`)
- Structured logging (`info`, `warn`, `error`, `debug`)
- Visual progress indicators for background processes (`monitor`)
- File operations with progress indicators (`copy`, `move`, `delete`)
- Systemd service and timer generation (`service`, `timer`)
- Interactive prompts (`question`, `options`, `selections`, `confirm`)
- Networking helpers (`scan`, `poll`; Linux only: `bridge`, `forward`, `network`)
- Linux-only containers (LXC, Proxmox) and GPU helpers

All utilities live in `src/`. Pick the entry point for the platform: `shtuff-core*.sh`
loads `src/core/` (works anywhere bash does); `shtuff-linux*.sh` loads `src/core/`
plus `src/linux/`; `shtuff-mac*.sh` loads `src/core/` plus `src/mac/`. The `-remote`
entry points fetch every module from GitHub at runtime.

## Repository Layout

```
shtuff/
├── shtuff-core.sh          # Local entry point: core modules only
├── shtuff-linux.sh         # Local entry point: core + linux modules
├── shtuff-mac.sh           # Local entry point: core + mac modules
├── shtuff-core-remote.sh   # Remote entry point: core only
├── shtuff-linux-remote.sh  # Remote entry point: core + linux
├── shtuff-mac-remote.sh    # Remote entry point: core + mac
├── src/
│   ├── manifest.txt        # Ordered module list read by both loaders
│   ├── loader.sh           # Shared local loader (interpreter detection, variants)
│   ├── loader-remote.sh    # Shared remote loader
│   ├── core/               # Common to every platform
│   │   ├── graphics/       # colors_posix.sh, draw_loading_indicator_{bash,zsh,ash}.sh
│   │   ├── logging/        # log_bash.sh, log_ash.sh (per-interpreter variants)
│   │   ├── networking/     # scan, poll
│   │   ├── packaging/      # install/update/uninstall/clean/dependencies, brew.sh
│   │   ├── prompts/
│   │   └── utils/          # monitor_{bash,zsh,ash}.sh, copy, move, delete, download, progress, stop
│   ├── linux/              # Linux-only logic
│   │   ├── containers/     # lxc/ and pct/ container functions
│   │   ├── gpu/
│   │   ├── networking/     # bridge, forward, network
│   │   ├── system/         # locale
│   │   └── systemd/        # service(), timer()
│   └── mac/                # macOS-only logic
│       └── launchd/        # service, timer: placeholders that always fail for now
├── docs/                   # Project docs; docs/reference/ is generated
├── tests/
└── examples/
```

Modules may ship interpreter variants (`<name>_bash.sh`, `<name>_ash.sh`,
`<name>_zsh.sh`) or one shared `<name>_posix.sh`. The loader tries, in order: the
variant for the running shell, `_ash` (zsh only), `_posix`, then `<name>.sh`
(bash only). Homebrew support lives in `core/packaging/` because it
runs on Linux as well as macOS. See [`docs/architecture.md`](docs/architecture.md).

---

## Utility Reference

### Sourcing

Always source remotely in production scripts. Use the Linux entry point for scripts
that need systemd, containers or GPU helpers; use the core one for platform-neutral scripts.

```bash
source <(curl -fsSL https://raw.githubusercontent.com/rmayobre/shtuff/refs/heads/main/shtuff-linux-remote.sh)
```

Use `wget` when the target system may not have `curl`:
```bash
source <(wget -qO- https://raw.githubusercontent.com/rmayobre/shtuff/refs/heads/main/shtuff-linux-remote.sh)
```

For local development after cloning:
```bash
source ./shtuff-linux.sh    # core + Linux modules
source ./shtuff-core.sh     # core modules only
```

On macOS's bash 3.2, `source <(...)` is unreliable; use `eval "$(curl -fsSL URL)"`.

### Logging

| Function | Level   | Color  | Notes |
|----------|---------|--------|-------|
| `error`  | ERROR   | Red    | Always printed |
| `warn`   | WARN    | Yellow | |
| `info`   | INFO    | Green  | |
| `debug`  | DEBUG   | Cyan   | Only when `LOG_LEVEL=debug` |
| `verbose`| VERBOSE | Magenta| Always written to `$VERBOSE_FILE`; shown only when `LOG_LEVEL=verbose` |

### Package Management

```bash
update                        # Full system upgrade (no arguments)
install pkg1 pkg2 ...         # Install packages
uninstall pkg1 pkg2 ...       # Remove packages
clean                         # Remove orphans, clean cache
dependencies pkg1 pkg2 ...    # Update, then install one-by-one, skipping failures
```

Auto-detects: `apt`, `dnf`, `yum`, `zypper`, `pacman`, `apk`, and Homebrew (`brew`).
Each call runs through `monitor`, so the package manager's output is captured in
`$VERBOSE_FILE` and replaced by a loading indicator. `install`, `update`, `uninstall`
and `clean` are POSIX (`*_posix.sh`) and also work under zsh and BusyBox ash, so
`install bash` works on a fresh Alpine. `dependencies` still needs bash. Optional flags:
`--message MSG`, `--style STYLE`, `--success_msg MSG`, `--error_msg MSG`.

### Background Process Monitor

`monitor` captures a process's output and replaces it with a loading indicator and a
status message. Output goes to `$VERBOSE_FILE`. It has bash, zsh and ash implementations.

Preferred: let `monitor` run the command, after `--`:

```bash
monitor \
    --style "$SPINNER_LOADING_STYLE" \
    --message "Human-readable progress message" \
    --success_msg "Completed message" \
    --error_msg "Failure message" \
    -- long_running_command arg1 arg2 || exit 1
```

Or watch a process you started yourself (redirect its output, since `monitor` cannot
capture a process that is already running):

```bash
long_running_command >> "$VERBOSE_FILE" 2>&1 &
monitor $! --message "Human-readable progress message" || exit 1
```

The animation is skipped when stdout is not a terminal or `LOG_LEVEL=verbose` (the
command's output then streams to the console).

Available `--style` values:
- `$SPINNER_LOADING_STYLE` — braille spinner (default for most steps)
- `$BARS_LOADING_STYLE` — fill bar (use for file downloads)
- `$DOTS_LOADING_STYLE` — progressive dots
- `$ARROWS_LOADING_STYLE` — rotating arrow
- `$CLOCK_LOADING_STYLE` — clock emoji

Always append `|| exit 1` — `monitor` returns the process exit code (143 if the
command was interrupted).

### File Operations

Each function runs the operation through `monitor`, which captures its output and shows
a loading indicator. All accept `--style STYLE` and `--message MSG` options (same
values as `monitor`). Always append `|| exit 1` to propagate failures.

```bash
copy /source/path /destination/path                 # Copy file or directory
copy /source/path /dest --style bars                # Custom progress style
move /source/path /destination/path                 # Move file or directory
delete /path/to/remove                              # Delete file or directory
delete /path/to/dir --message "Cleaning up"         # Custom message
```

`move` detects cross-filesystem moves automatically and uses a copy-then-delete
strategy (with a warning) instead of `mv` when the source and destination are on
different devices.

**Important:** `delete` removes the target path itself. To clear a directory's
*contents* in-place (e.g. before replacing files), use the `rm -rf "${DIR:?}"/*`
safety pattern — not `delete`.

### Forms

Interactive prompts that store user input in the global variable `answer`.
Always read `$answer` immediately after the call.

```bash
# Free-form text input
question "What is your name?"
NAME="$answer"

# Numbered choice selection
options "Select an environment:" \
    --choice "development" \
    --choice "staging" \
    --choice "production"
DEPLOY_ENV="$answer"
```

- `question PROMPT` — reads a line of text; result in `$answer`.
- `options PROMPT --choice VAL [--choice VAL ...]` — displays a numbered
  list, re-prompts on invalid input; selected choice text in `$answer`.
- `selections PROMPT --choice VAL [--choice VAL ...]` — numbered multi-select;
  the chosen items are stored in the `$answers` array.
- `confirm PROMPT` — yes/no dialog; sets `$answer` to `"yes"` or `"no"`;
  returns `0` for yes, `1` for no. Can be used directly in `if` statements.

### Systemd Service Generator

Systemd only for now. Without `systemctl`, `service` and `timer` print an error (naming
OpenRC when it is detected, as on Alpine) and return 1. On macOS they are placeholders
that always fail; launchd and OpenRC support are planned.

```bash
service \
    --name "myapp" \                          # required; .service suffix added automatically
    --description "My Application" \          # required
    --exec-start "/usr/bin/node server.js" \  # required; use absolute paths
    --working-directory "/opt/myapp" \        # optional but recommended
    --user "www-data" \                       # optional
    --group "www-data" \                      # optional
    --restart "always" \                      # optional (default: on-failure)
    --restart-sec "10" \                      # optional (default: 5)
    --environment "NODE_ENV=production" \     # optional; space-separated KEY=val pairs
    --exec-start-pre "-/usr/bin/pre-cmd" \    # optional; prefix "-" ignores failures
    --exec-stop "/usr/bin/stop-cmd" \         # optional
    --wanted-by "multi-user.target" || exit 1 # optional (default: multi-user.target)
```

`service` writes the unit file and then runs `systemctl daemon-reload`,
`systemctl enable` and `systemctl start` itself. Pass `--lazy` to write the file
only and skip those steps (for example when you need to start the service later).

### Systemd Timer Generator

```bash
timer \
    --name "myapp-task" \
    --description "Periodic task" \
    --on-calendar "daily" \      # or --on-boot-sec "5min", --on-unit-active-sec "1h"
    --persistent \               # remember missed runs across reboots
    --unit "myapp-task.service"
```

---

## Installer Script Structure

Every `install-*.sh` script must follow this structure:

```
1.  #!/usr/bin/env bash
2.  Header comment (purpose, usage, options, requirements)
3.  source <(curl -fsSL .../shtuff-linux-remote.sh)
4.  readonly constants  +  overridable VARS="${VARS:-default}"
5.  Argument parser     (while [[ $# -gt 0 ]]; do ... done)
6.  Root check          ([[ $EUID -ne 0 ]] && error "..." && exit 1)
7.  Step 1: update      (update; includes its own monitor)
8.  Step 2: install     (install deps; includes its own monitor)
9.  Step 3+: download / extract / configure
10. Service step:       service --name ... --exec-start ...
11. Completion info:    info messages with URL and management commands
    (`service` already reloaded, enabled and started the unit; pass `--lazy`
    to `service` if you need to start it yourself later)
```

### Argument Parsing Pattern

```bash
while [[ $# -gt 0 ]]; do
    case "$1" in
        -p|--port)
            MY_PORT="$2"
            shift 2
            ;;
        -d|--dir)
            MY_DIR="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: sudo $0 [OPTIONS]"
            echo "  -p, --port PORT   Port number (default: 3000)"
            echo "  -d, --dir  DIR    Install directory (default: /var/www/myapp)"
            exit 0
            ;;
        *)
            error "Unknown option: $1"
            exit 1
            ;;
    esac
done
```

### GitHub Release Download Pattern

```bash
DOWNLOAD_URL=$(curl -s "https://api.github.com/repos/${REPO}/releases/latest" \
    | grep '"browser_download_url"' \
    | grep '\.zip' \
    | head -1 \
    | sed 's/.*"browser_download_url": "\(.*\)".*/\1/')

[[ -z "$DOWNLOAD_URL" ]] && error "Could not resolve release URL." && exit 1

monitor --style "$BARS_LOADING_STYLE" \
    --message "Downloading release" \
    --success_msg "Downloaded" \
    --error_msg "Download failed" \
    -- curl -fsSL "$DOWNLOAD_URL" -o /tmp/myapp.zip || exit 1
```

### Zip Extraction Pattern (when release contains a `dist/` folder)

```bash
mkdir -p /tmp/myapp_extract
monitor --style "$SPINNER_LOADING_STYLE" \
    --message "Extracting files" \
    --success_msg "Extracted" \
    --error_msg "Extraction failed" \
    -- unzip -qo /tmp/myapp.zip -d /tmp/myapp_extract || exit 1

DIST_DIR=$(find /tmp/myapp_extract -type d -name "dist" -maxdepth 4 | head -1)
[[ -z "$DIST_DIR" ]] && error "dist/ not found in archive." && exit 1

CONTENT_DIR=$(dirname "${DIST_DIR}")
mkdir -p "${INSTALL_DIR}"
copy "${CONTENT_DIR}/." "${INSTALL_DIR}/" --message "Installing files" || exit 1
delete /tmp/myapp_extract --message "Removing temporary files" || exit 1
delete /tmp/myapp.zip || exit 1
```

### npx serve Service Pattern

When serving a static `dist/` folder with `npx serve`:

```bash
NPX_BIN=$(command -v npx)
[[ -z "${NPX_BIN}" ]] && error "npx not found." && exit 1

service \
    --name "${SERVICE_NAME}" \
    --description "My App" \
    --working-directory "${INSTALL_DIR}" \
    --exec-start "${NPX_BIN} serve dist -p ${PORT}" \
    --restart "always" \
    --restart-sec "10" || exit 1
```

### Docker Service Pattern

```bash
service \
    --name "${SERVICE_NAME}" \
    --description "My App" \
    --exec-start-pre "-/usr/bin/docker rm -f ${CONTAINER_NAME}" \
    --exec-start "/usr/bin/docker run --name ${CONTAINER_NAME} -p ${PORT}:3000 ${IMAGE}" \
    --exec-stop "/usr/bin/docker stop ${CONTAINER_NAME}" \
    --restart "always" \
    --restart-sec "10" || exit 1
```

---

## Update Script Structure

Every `update-*.sh` script must follow this structure:

```
1.  #!/usr/bin/env bash
2.  Header comment
3.  source shtuff
4.  readonly constants + overridable vars
5.  Argument parser
6.  Root check
7.  Verify install directory exists (fail with helpful message if not)
8.  Resolve download URL
9.  Download latest release
10. Extract and replace files
11. Restart service (systemctl restart)
12. Completion info
```

### File Replacement Pattern

```bash
rm -rf "${INSTALL_DIR:?}"/*      # :? guard prevents rm -rf /* on empty var
copy "${CONTENT_DIR}/." "${INSTALL_DIR}/" --message "Replacing files" || exit 1
delete /tmp/myapp_extract --message "Removing temporary files" || exit 1
delete /tmp/myapp.zip || exit 1
```

Use `rm -rf "${DIR:?}"/*` (not `delete`) to clear a directory's contents in-place.
Use `delete` for removing temp files and directories after the replacement is done.

### Service Restart Pattern

```bash
monitor \
    --style "$SPINNER_LOADING_STYLE" \
    --message "Restarting ${SERVICE_NAME}" \
    --success_msg "Restarted successfully!" \
    --error_msg "Restart failed" \
    -- systemctl restart "${SERVICE_NAME}" || {
    error "Check logs: journalctl -u ${SERVICE_NAME} -n 50"
    exit 1
}
```

---

## Conventions

| Rule | Detail |
|------|--------|
| Use `readonly` for fixed values | `readonly REPO="org/app"`, `readonly SERVICE="appname"` |
| Allow env-var overrides | `PORT="${PORT:-3000}"` |
| Always use absolute binary paths in `--exec-start` | `$(command -v npx)`, not `npx` |
| Never hard-code package manager commands | Use `install`/`update` |
| Always `|| exit 1` after `monitor` | Propagate failures immediately |
| Clean up `/tmp/` after extraction | `rm -rf /tmp/myapp_extract /tmp/myapp.zip` |
| Use `${VAR:?}` in destructive `rm -rf` | Prevents catastrophic empty-variable expansion |
| Scripts require root | Check `$EUID -ne 0` at the top |
| Prefer `curl -fsSL` for downloads | Silent, follow redirects, fail on HTTP errors |
| Pass `--lazy` to `service` only when you must start it later | Otherwise it enables and starts the unit |
| **Never call `_`-prefixed functions** | Functions starting with `_` are private internal helpers used by shtuff. They are not part of the public API and may change without notice. |

### Public API

Only call these documented public functions. Everything else is private:

| Module      | Public functions |
|-------------|-----------------|
| Logging     | `info`, `warn`, `error`, `debug` |
| Packaging   | `install`, `update`, `uninstall`, `clean`, `dependencies` |
| Utils       | `monitor`, `stop`, `copy`, `move`, `delete`, `download` |
| Systemd (linux) | `service`, `timer` |
| Forms       | `question`, `options`, `selections`, `confirm` |
| Networking  | `scan`, `poll`; linux only: `bridge`, `forward`, `network` |

Any function whose name begins with `_` (e.g. `_log_write`, `_detect_pm`) is an
internal implementation detail. Do not call it, reference it, or rely on its
existence in scripts you write.

---

## Contributing to `src/`

### Function Documentation Template

Every function added or modified in `src/` must include a header comment block
in this exact format:

```bash
# Function: function_name
# Description: One-line description of what the function does.
#
# Arguments:
#   --flag-name NAME (string, required): Description.
#   --other-flag VALUE (integer, optional, default: 5): Description.
#   $1 - name (string, required): Use positional $N form ONLY when the
#        argument is explicitly positional, not a named flag.
#
# Globals:
#   VAR_NAME (read): Global variable this function reads.
#   OTHER_VAR (write): Global variable this function writes.
#
# Returns:
#   0 - Success
#   1 - Invalid arguments or validation failure
#   2 - File or directory error
#   3 - Permission denied
#
# Examples:
#   function_name --flag-name "value" --other-flag 10
#   function_name --flag-name "other"
```

#### Arguments

- Document every argument by its **flag name** (`--flag VALUE`), not by
  position, unless the argument is explicitly positional.
- Positional arguments use the `$N - name (type, required/optional)` form.
- Mark each argument as `required` or `optional`. For optional arguments,
  include the default value: `optional, default: "on-failure"`.
- Accepted types: `string`, `integer`, `boolean` (flag-only, no value).

#### Globals

- List every global or environment variable the function reads **or** writes.
- Annotate each with `(read)` or `(write)`.
- Omit the `Globals:` section only if the function truly touches no globals.

#### Returns

- List **every** numeric exit code the function can return.
- Provide a plain-English label for each code.
- Standard codes used across `src/`:

  | Code | Meaning |
  |------|---------|
  | `0`  | Success |
  | `1`  | Invalid arguments or validation failure |
  | `2`  | File or directory error |
  | `3`  | Permission denied |

#### Examples

- Provide at least one realistic, copy-pasteable usage example.
- Show multiple examples when the function has meaningfully different usage
  paths (e.g. required-only vs. with optional flags).

---

### Adding or Moving a Module

- Put platform-neutral code in `src/core/<feature>/` and Linux-only code in
  `src/linux/<feature>/`. `core/` must never call anything from `linux/` or need a
  Linux-only tool to load. Check with `bash -c 'source ./shtuff-core.sh; type your_fn'`.
- Add every new module to `src/manifest.txt` (path without `.sh`, in load order).
  A module that uses another module's functions or constants must come after it.
- Ship interpreter variants (`<name>_bash.sh`, `<name>_ash.sh`, `<name>_zsh.sh`) only
  where the code genuinely differs. Code that runs unchanged everywhere goes in
  `<name>_posix.sh`.
- Avoid bash-4-only syntax in `core/` (`declare -A`, `${var,,}`, `${arr[-1]}`) so
  it keeps working on macOS's bash 3.2. See [`docs/contributing.md`](docs/contributing.md)
  for the full portability checklist.
- Run `./docs/generate-reference.sh` after changing function headers.

### Logging in `src/` Functions

All user-facing output must go through the shtuff logging functions. Never use
bare `echo` or `printf` for messages inside `src/`.

| Function | When to use |
|----------|-------------|
| `info`   | Progress updates and success confirmations |
| `warn`   | Non-fatal issues; execution continues |
| `error`  | Failures; always call immediately before a non-zero `return` |
| `debug`  | Internal state useful only when diagnosing problems |

Pattern — always pair `error` with the failing `return`:

```bash
if [[ -z "$required_arg" ]]; then
    error "function_name: --required-flag is required"
    return 1
fi
```

---

## File Naming

| Script type         | Naming convention             |
|---------------------|-------------------------------|
| Docker install      | `install-<app>-docker.sh`     |
| Native install      | `install-<app>-native.sh`     |
| Docker update       | `update-<app>-docker.sh`      |
| Native update       | `update-<app>-native.sh`      |

All scripts go in `examples/`.

---

## Validating Scripts

Always check syntax before committing:
```bash
bash -n examples/install-myapp-native.sh
bash -n examples/update-myapp-native.sh
```

Run `shellcheck` too when it is available:
```bash
shellcheck examples/install-myapp-native.sh
```

Run the test scripts (they source `shtuff-core.sh`; `monitor_test.sh` runs under every
installed interpreter: bash, zsh, busybox ash, dash):
```bash
bash tests/file_operations_test.sh
bash tests/monitor_test.sh
bash tests/packaging_test.sh
```
