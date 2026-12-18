# 007 - File Operations

Status: Draft

## Purpose
Provide a consistent API for common file operations that behaves the same on every flavor (bash, zsh, ash), hiding the differences between interpreters and platforms.

## Requirements (draft)
- Function names follow spec 005: plain and declarative, with options as long flags that come first.
- Messages go through the logging functions (spec 003).
- Every operation that changes the system supports `--dry-run`, as defined in spec 005. The checks change nothing, so they do not.
- Long-running operations run through the task functions (spec 004).

## Operations
- `copy`: copy files
- `move`: move files
- `delete`: delete files
- `create`: create a new file, or a directory with a flag
- `write`: put content into a file
- `is_file`: check whether a path is a file (a yes/no check, so it uses the `is_` prefix from spec 005)
- `is_directory`: check whether a path is a directory

Only `copy` and `move` run through `task` (spec 004), because file size actually determines how long they take, so the user sees the indicator and status message. `write`, `create`, and `delete` are usually quick, so they do not use `task`. They log an info line instead (spec 003). Writing a large file, even a large JSON file, is limited by disk speed, and any real waiting is in whatever produces the content, so a spinner around `write` would not help. A slow command that generates a file can use `task` directly, which can send its captured output to its own file (spec 004).

## Create and write
- `create` makes a new, empty file. With the `--directory` flag it creates a directory instead: `create --directory logs/`. Missing parent folders are created, and a directory that already exists counts as success, since nothing is overwritten. Confirmed by the user.
- `write` puts content into a file. The content is the main argument, which comes last, and the destination file is given with the `--to` flag: `write --to notes.txt "hello"`. The content is the thing being supplied, and the destination is an option.
- If no main argument is given, the content comes from piped input: `echo "hello" | write --to notes.txt`.
- `write` takes one content argument, so text with spaces is quoted. Content given as an argument is written with a newline at the end, as `echo` does. Piped content is written as it is. Confirmed by the user.
- `create` takes one path, and also creates missing parent folders for a file, not only with `--directory`. Confirmed by the user.
- The destination is required. A bare `write "hello"` is not valid, because there is nowhere to write it. Missing parent folders of the destination are created. Confirmed by the user.
- `write` takes a plain value, so the `--to` flag may go before or after the content, following spec 005: `write "hello world" --to Notes.txt` and `write --to Notes.txt "hello world"` are both valid.
- By default `write` replaces the contents of the file. The `--append` flag appends to them instead: `write "more" --to notes.txt --append`.
- The names `create` and `write` were chosen over `open`, which in most languages means getting a handle to read or write rather than creating an empty file.

### Overwrite protection
- `create` and `write` refuse to overwrite an existing file by default.
- A `--force` flag allows it. With `--force`, the operation goes ahead, but the framework logs a warning (spec 003) that an existing file is being overwritten, naming the path, so it shows up in the terminal and the log.
- **Append** adds the new content to the end of an existing file and leaves everything already in it untouched. It does not destroy anything, so it needs neither `--force` nor the warning. If the file does not exist yet, it is created with that content, the way the shell's double-arrow redirect behaves.

## Multiple files
- `copy`, `move`, and `delete` accept several files at once, like `copy a.txt b.txt c.txt --to backup/`. This follows the native `cp`, `mv`, and `rm`.
- With several sources, the destination given with `--to` must be an existing directory. Otherwise the call fails with an error and nothing is done, as `cp` and `mv` do.
- **Files are processed one at a time inside a single `task`.** This avoids hammering the disk with parallel copies, and it avoids the "Argument list too long" failure that a very long list can cause when passed to the native commands in one call. It is also what makes a file-by-file count possible.
- **One file gets the spinner.** There is no honest way to measure a single copy in portable shell.
- **Several files get a bar driven by the count.** The framework knows how many files there are, so a count of files done out of the total is a real measure. The pending message shows it, like `Copying 3 of 10 files`. This uses the determinate bar in spec 004, and `auto` style picks the spinner for one file and the bar for several. In a pipe or CI it falls back to plain lines, as before.
- **A failure does not stop the rest.** Like the native commands, the operation continues with the remaining files, reports every file that failed, and returns 1 at the end if any failed. For example: `Failed to copy 2 of 10 files: a.txt, c.txt`. This matches the `each` mode in package management (spec 006).
- **Counting.** A recursive copy, move, or delete of a directory counts every file inside it, not the directory as a single item, so the bar reflects real work.
- `--dry-run` lists each path it would copy, move, or delete, with a file count for a folder, such as `would copy src to archive/src (3 files)`, rather than every file inside the folder. Confirmed by the user.
- With several files, the pending message is `Copying files` and the bar shows the count, such as `3 of 10`. The success message is `Copied 10 files`. On a failure, the task's failure line `Failed to copy files` is followed by an error naming the files, such as `Failed to copy 2 of 10 files: a.txt, c.txt`, because the task's failure text is fixed before it runs. Confirmed by the user.
- Moving a folder is one rename, counted by the files inside it. With `--force`, moving a folder onto an existing folder merges into it file by file, as `copy` does, replacing files of the same name, and then removes the emptied source. The user chose merging over replacing the folder or failing.
- The framework hides the differences between GNU and BSD (macOS) versions of `cp`, `mv`, and `rm`. For example, flags like `-t` do not exist on macOS, `-n` behaves differently, and `cp -r dir/` treats a trailing slash differently.

## Deleting
- **The function is named `delete`, not `remove`,** because spec 006 already uses `remove` for packages and a shell has only one function per name. Confirmed by the user.
- `delete` on a directory fails by default. The `--recursive` flag allows it.
- `delete` supports `--dry-run`, as defined in spec 005.
- **Protected paths.** There is a list of protected files and folders that `delete` refuses to delete, even with `--recursive`. At a minimum it protects `/`, the home directory, and the current working directory's parent chain.
- **Built in.** `/`, the home directory, and the system directories `/bin`, `/boot`, `/dev`, `/etc`, `/home`, `/lib`, `/lib64`, `/opt`, `/proc`, `/root`, `/sbin`, `/srv`, `/sys`, `/usr`, and `/var`, plus on macOS `/Applications`, `/Library`, `/private`, `/System`, and `/Users`. A script cannot turn the built-in list off. Confirmed by the user.
- **User additions.** The environment variable `SHTUFF_DELETE_PROTECTED` holds extra protected paths, separated by colons the way `PATH` is, so paths with spaces still work. Confirmed by the user, who briefly dropped it and then kept it.
- **The current folder** is protected itself, along with its parents. Confirmed by the user.
- **Paths are resolved before they are checked.** Symlinks are followed, and `..` and trailing slashes are removed, so `delete --recursive /home/me/../..` is caught.
- **What a protected path protects.** A protected path is protected itself, and so is any directory that contains it, because a recursive removal of an ancestor would delete the protected path too. Content inside a protected directory is not protected. Those directories, such as `/etc`, are edited often on servers, so a script can still delete or edit a single file inside them, for example `delete /etc/myapp.conf`. A user who wants something stricter adds the specific paths to their own list.
- **No override.** `--force` is about overwriting, so it does not lift protection.
- With several paths, protection is checked for every path before anything is deleted, so one protected path stops the whole call with 2. Other failures (a missing path, or a folder without `--recursive`, which fails with 1) do not stop the rest, and a summary such as `Failed to delete 1 of 3 paths: a.txt` follows. Confirmed by the user.

## Overwrite rule across the file API
- `copy` and `move` take the source as the plain value and the destination with the same `--to` flag as `write`: `copy notes.txt --to backup/`, `move notes.txt --to archive/`.
- `copy` of a directory copies everything inside it, with no extra flag, as in the old shtuff. Confirmed by the user.
- `copy` and `move` follow the same overwrite rule as `create` and `write`: if the destination already exists, they refuse by default, and `--force` allows the overwrite.
- With `--force`, the framework logs the same warning (spec 003), naming the path that is being overwritten.
- The result is one overwrite rule across the whole file API.

## Messages
Messages are built from the path the caller passes in, in the same pattern as package management (spec 006).

| Operation | Pending | Success | Failure |
| --- | --- | --- | --- |
| `copy notes.txt` | `Copying notes.txt` | `Copied notes.txt` | `Failed to copy notes.txt` |
| `move notes.txt` | `Moving notes.txt` | `Moved notes.txt` | `Failed to move notes.txt` |

- These are the messages passed to `task` for `copy` and `move`. The caller can override them with the `pending`, `success`, and `failure` flags.
- `write`, `create`, and `delete` do not use `task`, so they have no pending message. Each logs an info line on success and an error on failure, with the same wording pattern: `Wrote notes.txt`, `Created notes.txt`, `Deleted notes.txt`, and `Failed to write notes.txt`, `Failed to create notes.txt`, `Failed to delete notes.txt`.

## Exit codes
Separate codes let a script tell "a safety rule refused this" from "the operation broke". Like spec 006, the codes are small numbers, away from the values the shell reserves.

| Code | Meaning |
| --- | --- |
| 0 | Success. Also returned by a dry run. |
| 1 | General failure, for example the file could not be read or written, or the source does not exist. |
| 2 | Refused by a safety rule: the destination already exists and `--force` was not given, or the path is protected from `delete`. |
| 64 | Usage error: a missing or invalid argument, or an unknown flag. Shared by every function (spec 005). |

- The meaning of a code is specific to each area. Code 2 is "platform not supported" in package management (spec 006) and "refused" here, so a script should read the codes of the function it called.
- The `is_` checks follow the yes/no rule from spec 005: zero for yes, non-zero for no.

## Parked
- Building or editing structured data such as JSON, with something like `jq` or a helper, is its own area. `write` takes plain strings and does not understand any format. This is parked next to `download`.
- A `download` function is its own concern, since it reaches across the network and brings choices such as curl versus wget, retries and timeouts, and checksum verification. It is parked as a separate spec, possibly called network, to be taken up after file operations.

## Open questions
- None remaining for file operations.
