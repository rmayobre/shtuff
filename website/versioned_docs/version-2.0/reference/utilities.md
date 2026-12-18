---
title: Utilities
sidebar_position: 7
---

<!-- Generated from the header comments in lib/util.sh by website/generate-reference.sh. Do not edit. -->

## `for_each`

Runs a command once for each line of a list, with the line added as the last argument. It goes through every line even when some fail, logs an error for each failed line, and returns 1 at the end if any failed. Empty lines are skipped.

**Arguments**

- $1 - list (string, required): Items, one per line, such as a selections answer.
- $@ - command (string, required): The command and its first arguments.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | The command succeeded for every item (an empty list is 0) |
| 1 | It failed for one or more items |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
for_each "$answer" setup_tool
if for_each "$tools" install --dry-run; then info "all done"; fi
```

