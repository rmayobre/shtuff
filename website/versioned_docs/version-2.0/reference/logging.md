---
title: Logging
sidebar_position: 2
---

<!-- Generated from the header comments in lib/logging.sh by website/generate-reference.sh. Do not edit. -->

## `error`

Logs a message at the error level. It never stops the script.

**Arguments**

- $@ - message (string, required): The message. Several arguments are joined with spaces.

**Settings**

- SHTUFF_LOG_LEVEL (error|warn|info|debug, default info): The lowest level that is logged.
- SHTUFF_LOG_TERMINAL (on|off, default off): Also print messages to the terminal.
- SHTUFF_LOG_STREAM (stderr|stdout, default stderr): Where terminal output goes.
- SHTUFF_LOG_TIMEZONE (local|utc, default local): The time zone of timestamps.

**Globals**

- SHTUFF_LOG_PATH (read): The log file, set when shtuff is sourced.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Logged, or skipped because of the level |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
error "Could not reach the server"
```

## `warn`

Logs a message at the warn level.

**Arguments**

- $@ - message (string, required): The message. Several arguments are joined with spaces.

**Settings**

- SHTUFF_LOG_LEVEL (error|warn|info|debug, default info): The lowest level that is logged.
- SHTUFF_LOG_TERMINAL (on|off, default off): Also print messages to the terminal.
- SHTUFF_LOG_STREAM (stderr|stdout, default stderr): Where terminal output goes.
- SHTUFF_LOG_TIMEZONE (local|utc, default local): The time zone of timestamps.

**Globals**

- SHTUFF_LOG_PATH (read): The log file, set when shtuff is sourced.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Logged, or skipped because of the level |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
warn "No config found, using defaults"
```

## `info`

Logs a message at the info level.

**Arguments**

- $@ - message (string, required): The message. Several arguments are joined with spaces.

**Settings**

- SHTUFF_LOG_LEVEL (error|warn|info|debug, default info): The lowest level that is logged.
- SHTUFF_LOG_TERMINAL (on|off, default off): Also print messages to the terminal.
- SHTUFF_LOG_STREAM (stderr|stdout, default stderr): Where terminal output goes.
- SHTUFF_LOG_TIMEZONE (local|utc, default local): The time zone of timestamps.

**Globals**

- SHTUFF_LOG_PATH (read): The log file, set when shtuff is sourced.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Logged, or skipped because of the level |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
info "Installed version $version"
```

## `debug`

Logs a message at the debug level, shown only with SHTUFF_LOG_LEVEL=debug.

**Arguments**

- $@ - message (string, required): The message. Several arguments are joined with spaces.

**Settings**

- SHTUFF_LOG_LEVEL (error|warn|info|debug, default info): The lowest level that is logged.
- SHTUFF_LOG_TERMINAL (on|off, default off): Also print messages to the terminal.
- SHTUFF_LOG_STREAM (stderr|stdout, default stderr): Where terminal output goes.
- SHTUFF_LOG_TIMEZONE (local|utc, default local): The time zone of timestamps.

**Globals**

- SHTUFF_LOG_PATH (read): The log file, set when shtuff is sourced.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Logged, or skipped because of the level |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
debug "Resolved path: $path"
```

