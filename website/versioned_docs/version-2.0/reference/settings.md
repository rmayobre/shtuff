---
title: Settings
sidebar_position: 20
---

<!-- Generated from the Settings fields of the header comments by website/generate-reference.sh. Do not edit. -->

Every `SHTUFF_` environment variable that shtuff reads, with the functions that read it. A value that is not allowed logs a warning and the default is used.

## `SHTUFF_HOME`

Values: path, default: found automatically in bash and zsh

The folder that holds this file. Required in dash, BusyBox ash, and other POSIX shells, which cannot find the path of a sourced file.

Read by: [`source shtuff`](loading.md#source-shtuff)

## `SHTUFF_LOG_FILE`

Values: path, default: a new file in ${TMPDIR:-/tmp}/shtuff-UID/

The log file, as a full path or relative to the current folder.

Read by: [`source shtuff`](loading.md#source-shtuff)

## `SHTUFF_LOG_LEVEL`

Values: error|warn|info|debug, default info

The lowest level that is logged.

Read by: [`error`](logging.md#error), [`warn`](logging.md#warn), [`info`](logging.md#info), [`debug`](logging.md#debug)

## `SHTUFF_LOG_TERMINAL`

Values: on|off, default off

Also print messages to the terminal.

Read by: [`error`](logging.md#error), [`warn`](logging.md#warn), [`info`](logging.md#info), [`debug`](logging.md#debug)

## `SHTUFF_LOG_STREAM`

Values: stderr|stdout, default stderr

Where terminal output goes.

Read by: [`error`](logging.md#error), [`warn`](logging.md#warn), [`info`](logging.md#info), [`debug`](logging.md#debug)

## `SHTUFF_LOG_TIMEZONE`

Values: local|utc, default local

The time zone of timestamps.

Read by: [`error`](logging.md#error), [`warn`](logging.md#warn), [`info`](logging.md#info), [`debug`](logging.md#debug)

## `SHTUFF_TASK_TRAP`

Values: chain|own|off, default chain

With off, scripts call this themselves.

Read by: [`close_async_processes`](tasks.md#close_async_processes), [`async`](tasks.md#async), [`task`](tasks.md#task)

## `SHTUFF_TASK_OUTPUT`

Values: log or a path, default log

Where captured output goes.

Read by: [`async`](tasks.md#async), [`task`](tasks.md#task)

## `SHTUFF_TASK_STYLE`

Values: auto|spinner|bar|none, default auto

Indicator style.

Read by: [`await`](tasks.md#await), [`task`](tasks.md#task)

## `SHTUFF_TASK_DISPLAY`

Values: live|end|failure|none, default failure

When output is shown.

Read by: [`await`](tasks.md#await), [`task`](tasks.md#task)

## `SHTUFF_APP_ORDER`

Values: installer names

Machine-wide order that wins over the definition.

Read by: [`app`](packages.md#app), [`install`](packages.md#install), [`remove`](packages.md#remove)

## `SHTUFF_DEPENDENCY_INSTALLER`

Values: system manager name

Machine-wide preferred installer.

Read by: [`install`](packages.md#install), [`remove`](packages.md#remove)

## `SHTUFF_PACKAGE_MODE`

Values: batch|each, default batch

One transaction, or one per package.

Read by: [`install`](packages.md#install), [`remove`](packages.md#remove)

## `SHTUFF_INTERACTIVE`

Values: auto|on|off, default auto

on runs in the foreground.

Read by: [`install`](packages.md#install), [`remove`](packages.md#remove), [`update`](packages.md#update), [`upgrade`](packages.md#upgrade), [`clean`](packages.md#clean), [`confirm`](prompts.md#confirm), [`options`](prompts.md#options), [`question`](prompts.md#question), [`selections`](prompts.md#selections)

## `SHTUFF_DRY_RUN`

Values: on|off, default off

on makes every call a dry run.

Read by: [`install`](packages.md#install), [`remove`](packages.md#remove), [`update`](packages.md#update), [`upgrade`](packages.md#upgrade), [`clean`](packages.md#clean), [`copy`](files.md#copy), [`move`](files.md#move), [`delete`](files.md#delete), [`create`](files.md#create), [`write`](files.md#write)

## `SHTUFF_DELETE_PROTECTED`

Values: paths separated by colons

Extra protected paths.

Read by: [`delete`](files.md#delete)

