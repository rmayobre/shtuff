---
title: Files
sidebar_position: 5
---

<!-- Generated from the header comments in lib/file.sh by website/generate-reference.sh. Do not edit. -->

## `copy`

Copies files and folders, one file at a time inside one task. A folder is copied with everything inside it. Refuses to overwrite unless --force is given.

**Arguments**

- $@ - sources (string, required): The files and folders to copy.

**Flags**

| Flag | Description |
| --- | --- |
| `--to DEST` | Destination; an existing folder receives the files (required) |
| `--force` | Overwrite what exists, with a warning |
| `--dry-run` | Log what would be copied, change nothing |
| `--style, --display, --pending, --success, --failure` | As for task |

**Settings**

- SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Copied (or a dry run) |
| 1 | A file could not be copied, or a source does not exist |
| 2 | Refused: the destination exists and --force was not given |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
copy notes.txt --to backup/
copy a.txt b.txt c.txt --to backup/
```

## `move`

Moves files and folders inside one task. Refuses to overwrite unless --force is given. With --force, a folder moved onto an existing folder is merged into it, replacing files of the same name.

**Arguments**

- $@ - sources (string, required): The files and folders to move.

**Flags**

| Flag | Description |
| --- | --- |
| `--to DEST` | Destination; an existing folder receives the files (required) |
| `--force` | Overwrite what exists, with a warning |
| `--dry-run` | Log what would be moved, change nothing |
| `--style, --display, --pending, --success, --failure` | As for task |

**Settings**

- SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Moved (or a dry run) |
| 1 | A file could not be moved, or a source does not exist |
| 2 | Refused: the destination exists and --force was not given |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
move notes.txt --to archive/
```

## `delete`

Deletes files, and folders with --recursive. Refuses protected paths and any folder that holds one, even with --recursive.

**Arguments**

- $@ - paths (string, required): The files and folders to delete.

**Flags**

| Flag | Description |
| --- | --- |
| `--recursive` | Allow deleting folders and everything inside them |
| `--dry-run` | Log what would be deleted, change nothing |

**Settings**

- SHTUFF_DELETE_PROTECTED (paths separated by colons): Extra protected paths.
- SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Deleted (or a dry run) |
| 1 | A path could not be deleted, does not exist, or is a folder without --recursive |
| 2 | Refused: a path is protected |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
delete notes.txt
delete --recursive build/
```

## `create`

Creates a new, empty file, or a folder with --directory. Missing parent folders are created. An existing folder counts as success.

**Arguments**

- $1 - path (string, required): The file or folder to create.

**Flags**

| Flag | Description |
| --- | --- |
| `--directory` | Create a folder instead of a file |
| `--force` | Replace an existing file with an empty one, with a warning |
| `--dry-run` | Log what would be created, change nothing |

**Settings**

- SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Created, or the folder already exists (or a dry run) |
| 1 | Could not be created |
| 2 | Refused: the file exists and --force was not given |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
create notes.txt
create --directory logs/
```

## `write`

Puts content into a file: the content argument followed by a newline, or the piped input as it is. Replaces the file, or adds to it with --append. Missing parent folders are created.

**Arguments**

- $1 - content (string, optional): The text to write. Without it, the piped input.

**Flags**

| Flag | Description |
| --- | --- |
| `--to FILE` | The file to write (required) |
| `--append` | Add to the end of the file; creates it if needed |
| `--force` | Replace an existing file, with a warning |
| `--dry-run` | Log what would be written, change nothing |

**Settings**

- SHTUFF_DRY_RUN (on|off, default off): on makes every call a dry run.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | Written (or a dry run) |
| 1 | Could not be written |
| 2 | Refused: the file exists and neither --force nor --append was given |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
write --to notes.txt "hello"
echo "hello" | write --to notes.txt --append
```

## `is_file`

Checks whether a path is a file (or a link to one).

**Arguments**

- $1 - path (string, required): The path to check.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | It is a file |
| 1 | It is not |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
if is_file notes.txt; then info "found it"; fi
```

## `is_directory`

Checks whether a path is a folder (or a link to one).

**Arguments**

- $1 - path (string, required): The path to check.

**Returns**

| Code | Meaning |
| --- | --- |
| 0 | It is a folder |
| 1 | It is not |
| 64 | Usage error: a missing or invalid argument, or an unknown flag |

**Examples**

```sh
if is_directory logs; then info "logs exist"; fi
```

