---
title: Prompts
sidebar_position: 6
---

<!-- Generated from the header comments in lib/prompts.sh by website/generate-reference.sh. Do not edit. -->

## `confirm`

Asks a yes or no question. The answer is stored as yes or no, and also given by the exit code, so it reads as a condition.

**Arguments**

- $1 - question (string, required): The question to ask.

**Flags**

| Flag | Description |
| --- | --- |
| `--default yes|no` | The answer for a bare Enter, and when there is nobody to ask |
| `--into NAME` | Variable for the answer (default answer) |

**Settings**

- SHTUFF_INTERACTIVE (auto|on|off, default auto): off never asks.

**Globals**

- answer (write): yes or no, unless --into names another variable.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Yes |
| 1 | No |
| 2 | No answer: cancelled, or nobody to ask and no default |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
if confirm "Continue?"; then info "going on"; fi
confirm --default no --into wipe "Delete the cache?"
```

## `options`

Asks the user to pick one of several choices from a numbered list, and stores the chosen text.

**Arguments**

- $1 - question (string, required): The question to ask.
- $@ - choices (string, required): The choices, in order. One that starts with a dash goes after --.

**Flags**

| Flag | Description |
| --- | --- |
| `--default CHOICE` | The choice for a bare Enter, and when there is nobody to ask |
| `--into NAME` | Variable for the answer (default answer) |

**Settings**

- SHTUFF_INTERACTIVE (auto|on|off, default auto): off never asks.

**Globals**

- answer (write): The chosen text, unless --into names another variable.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Answered |
| 2 | No answer: cancelled, or nobody to ask and no default |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
options "Which editor?" nano vim code
options --default vim --into editor "Which editor?" nano vim code
```

## `question`

Reads one line of free text. With --secret the typing is hidden. The answer itself is never logged.

**Arguments**

- $1 - question (string, required): The question to ask.

**Flags**

| Flag | Description |
| --- | --- |
| `--default TEXT` | The answer for a bare Enter, and when there is nobody to ask |
| `--into NAME` | Variable for the answer (default answer) |
| `--secret` | Hide the typing |

**Settings**

- SHTUFF_INTERACTIVE (auto|on|off, default auto): off never asks.

**Globals**

- answer (write): The text typed, unless --into names another variable.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Answered |
| 2 | No answer: cancelled, or nobody to ask and no default |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
question "Project name?"
question --secret --into token "API token?"
```

## `selections`

Asks the user to pick several choices from a numbered list, by typing their numbers separated by spaces or commas. Stores the chosen texts one per line, in the order of the list.

**Arguments**

- $1 - question (string, required): The question to ask.
- $@ - choices (string, required): The choices, in order. One that starts with a dash goes after --.

**Flags**

| Flag | Description |
| --- | --- |
| `--default CHOICES...` | The choices for a bare Enter, and when there is nobody to ask; the list ends at the next flag or -- |
| `--into NAME` | Variable for the answer (default answer) |

**Settings**

- SHTUFF_INTERACTIVE (auto|on|off, default auto): off never asks.

**Globals**

- answer (write): The chosen texts, one per line, unless --into names another variable.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Answered |
| 2 | No answer: cancelled, or nobody to ask and no default |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
selections "Which packages?" nodejs curl unzip
selections --default curl unzip -- "Which packages?" nodejs curl unzip
```

