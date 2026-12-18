---
title: Packages
sidebar_position: 4
---

<!-- Generated from the header comments in lib/package.sh by website/generate-reference.sh. Do not edit. -->

## `dependency`

Defines a dependency: a named set of packages, with the package names for each system package manager. Installing it installs every package in it.

**Arguments**

- $1 - name (string, required): The dependency name. It comes first.
- $@ - defaults (string, optional): After --, the package names for any manager without its own list.

**Flags**

| Flag | Description |
| --- | --- |
| `--apt, --dnf, --yum, --pacman, --zypper, --apk, --brew NAMES...` | Package names for that manager |
| `--prefer INSTALLER` | Try this system manager first wherever it is present |

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Defined |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
dependency web --apt apache2 curl --dnf httpd curl -- apache curl
dependency jq --prefer brew --brew jq -- jq
```

## `app`

Defines an app: an application with its name for each installer. The order of the flags is the order of preference.

**Arguments**

- $1 - name (string, required): The app name. It comes first.

**Flags**

| Flag | Description |
| --- | --- |
| `--flatpak NAMES...` | The app's name for Flatpak |
| `--snap NAMES...` | The app's name for Snap |
| `--cask NAMES...` | The app's Homebrew cask, used on macOS only |
| `--brew, --apt, --dnf, --yum, --pacman, --zypper, --apk NAMES...` | The app's name for that manager |

**Settings**

- SHTUFF_APP_ORDER (installer names): Machine-wide order that wins over the definition.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Defined |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
app firefox --flatpak org.mozilla.firefox --snap firefox --apt firefox
app firefox --cask firefox --flatpak org.mozilla.firefox
```

## `install`

Installs dependencies, apps, or plain package names, each as a task with its own status lines. Every name is checked before anything is installed, and sudo is checked before any indicator appears.

**Arguments**

- $@ - packages (string, optional): Plain package names for the system manager.

**Flags**

| Flag | Description |
| --- | --- |
| `--dependency NAMES...` | Defined dependencies to install |
| `--app NAMES...` | Defined apps to install |
| `--installer NAME` | Preferred installer for this call |
| `--interactive` | Run the package manager in the foreground |
| `--dry-run` | Log what would be done, change nothing |
| `--style, --display, --pending, --success, --failure` | As for task |

**Settings**

- SHTUFF_DEPENDENCY_INSTALLER (system manager name): Machine-wide preferred installer.
- SHTUFF_APP_ORDER (installer names): Machine-wide app installer order.
- SHTUFF_PACKAGE_MODE (batch|each, default batch): One transaction, or one per package.
- SHTUFF_INTERACTIVE (auto|on|off, default auto): on runs in the foreground.
- SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Installed (or a dry run) |
| 1 | The package manager failed |
| 2 | Not supported here: no installer, or no list for it |
| 3 | Root is needed and sudo is missing or failed |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
install curl jq
install --dependency web db --app firefox
```

## `remove`

Removes dependencies, apps, or plain package names. Takes the same flags and settings as install.

**Arguments**

- $@ - packages (string, optional): Plain package names for the system manager.

**Flags**

| Flag | Description |
| --- | --- |
| `--dependency NAMES...` | Defined dependencies to remove |
| `--app NAMES...` | Defined apps to remove |
| `--installer NAME` | Preferred installer for this call |
| `--interactive` | Run the package manager in the foreground |
| `--dry-run` | Log what would be done, change nothing |
| `--style, --display, --pending, --success, --failure` | As for task |

**Settings**

- SHTUFF_DEPENDENCY_INSTALLER, SHTUFF_APP_ORDER, SHTUFF_PACKAGE_MODE, SHTUFF_INTERACTIVE,
- SHTUFF_DRY_RUN: As for install.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Removed (or a dry run) |
| 1 | The package manager failed |
| 2 | Not supported here |
| 3 | Root is needed and sudo is missing or failed |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
remove --dependency web
```

## `update`

Refreshes the package index of the system manager, or of --installer.

**Flags**

| Flag | Description |
| --- | --- |
| `--installer NAME` | Another installer, such as flatpak |
| `--interactive` | Run in the foreground |
| `--dry-run` | Log what would be done, change nothing |
| `--style, --display, --pending, --success, --failure` | As for task |

**Settings**

- SHTUFF_INTERACTIVE, SHTUFF_DRY_RUN: As for install.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Updated (or a dry run) |
| 1 | The package manager failed |
| 2 | Not supported here |
| 3 | Root is needed and sudo is missing or failed |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
update
```

## `upgrade`

Upgrades what is installed through the system manager, or --installer.

**Flags**

| Flag | Description |
| --- | --- |
| `--installer NAME` | Another installer, such as flatpak or snap |
| `--interactive` | Run in the foreground |
| `--dry-run` | Log what would be done, change nothing |
| `--style, --display, --pending, --success, --failure` | As for task |

**Settings**

- SHTUFF_INTERACTIVE, SHTUFF_DRY_RUN: As for install.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Upgraded (or a dry run) |
| 1 | The package manager failed |
| 2 | Not supported here |
| 3 | Root is needed and sudo is missing or failed |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
upgrade
upgrade --installer flatpak
```

## `clean`

Removes cached package files of the system manager, or --installer, and with --remove-orphans also the packages nothing needs anymore.

**Flags**

| Flag | Description |
| --- | --- |
| `--remove-orphans` | Also remove orphaned packages |
| `--installer NAME` | Another installer, such as flatpak |
| `--interactive` | Run in the foreground |
| `--dry-run` | Log what would be done, change nothing |
| `--style, --display, --pending, --success, --failure` | As for task |

**Settings**

- SHTUFF_INTERACTIVE, SHTUFF_DRY_RUN: As for install.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Cleaned (or a dry run) |
| 1 | The package manager failed |
| 2 | Not supported here |
| 3 | Root is needed and sudo is missing or failed |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
clean
clean --remove-orphans
```

## `is_installed`

Checks whether a package is installed, by its name for the system package manager.

**Arguments**

- $1 - package (string, required): The package name.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Installed |
| 1 | Not installed |
| 2 | No supported package manager |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
if is_installed curl; then info "curl is here"; fi
```

## `is_supported`

Checks whether every named dependency has a package list for the system package manager here, or a default list.

**Flags**

| Flag | Description |
| --- | --- |
| `--dependency NAMES...` | The dependencies to check |

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Supported |
| 1 | Not supported, or no supported package manager |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
if is_supported --dependency web; then install --dependency web; fi
```

