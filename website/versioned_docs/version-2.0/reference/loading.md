---
title: Loading
sidebar_position: 1
---

<!-- Generated from the header comments in shtuff by website/generate-reference.sh. Do not edit. -->

## `source shtuff`

Detects the interpreter and platform, loads the framework, and runs setup.

**Settings**

- SHTUFF_HOME (path, default: found automatically in bash and zsh): The folder that holds this file. Required in dash, BusyBox ash, and other POSIX shells, which cannot find the path of a sourced file.
- SHTUFF_LOG_FILE (path, default: a new file in ${TMPDIR:-/tmp}/shtuff-UID/): The log file, as a full path or relative to the current folder.

**Globals**

- SHTUFF_LOG_PATH (write): The full path of the log file in use.
- SHTUFF_INTERPRETER (write): The flavor in use: bash, zsh, or ash.
- SHTUFF_PLATFORM (write): linux, macos, or unix (any other system, which behaves like macos for now).

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Loaded |
| 1 | The framework could not be loaded, or the log file cannot be used. A script exits; an interactive shell returns. |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

