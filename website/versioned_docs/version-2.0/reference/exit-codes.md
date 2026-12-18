---
title: Exit codes
sidebar_position: 21
---

<!-- Generated from the Returns fields of the header comments by website/generate-reference.sh. Do not edit. -->

Every function shares three codes: **0** for success, **1** for a general failure, and **64** for a usage error (a missing or invalid argument, or an unknown flag). Codes from 2 up mean something different in each area, so read the codes of the function you called.


## [`await`](tasks.md#await)

| Code | Meaning |
| --- | --- |
| N | The first non-zero exit code of the tasks |

## [`task`](tasks.md#task)

| Code | Meaning |
| --- | --- |
| N | The command's own exit code |

## [`install`](packages.md#install)

| Code | Meaning |
| --- | --- |
| 2 | Not supported here: no installer, or no list for it |
| 3 | Root is needed and sudo is missing or failed |

## [`remove`](packages.md#remove)

| Code | Meaning |
| --- | --- |
| 2 | Not supported here |
| 3 | Root is needed and sudo is missing or failed |

## [`update`](packages.md#update)

| Code | Meaning |
| --- | --- |
| 2 | Not supported here |
| 3 | Root is needed and sudo is missing or failed |

## [`upgrade`](packages.md#upgrade)

| Code | Meaning |
| --- | --- |
| 2 | Not supported here |
| 3 | Root is needed and sudo is missing or failed |

## [`clean`](packages.md#clean)

| Code | Meaning |
| --- | --- |
| 2 | Not supported here |
| 3 | Root is needed and sudo is missing or failed |

## [`is_installed`](packages.md#is_installed)

| Code | Meaning |
| --- | --- |
| 2 | No supported package manager |

## [`copy`](files.md#copy)

| Code | Meaning |
| --- | --- |
| 2 | Refused: the destination exists and --force was not given |

## [`move`](files.md#move)

| Code | Meaning |
| --- | --- |
| 2 | Refused: the destination exists and --force was not given |

## [`delete`](files.md#delete)

| Code | Meaning |
| --- | --- |
| 2 | Refused: a path is protected |

## [`create`](files.md#create)

| Code | Meaning |
| --- | --- |
| 2 | Refused: the file exists and --force was not given |

## [`write`](files.md#write)

| Code | Meaning |
| --- | --- |
| 2 | Refused: the file exists and neither --force nor --append was given |

## [`confirm`](prompts.md#confirm)

| Code | Meaning |
| --- | --- |
| 2 | No answer: cancelled, or nobody to ask and no default |

## [`options`](prompts.md#options)

| Code | Meaning |
| --- | --- |
| 2 | No answer: cancelled, or nobody to ask and no default |

## [`question`](prompts.md#question)

| Code | Meaning |
| --- | --- |
| 2 | No answer: cancelled, or nobody to ask and no default |

## [`selections`](prompts.md#selections)

| Code | Meaning |
| --- | --- |
| 2 | No answer: cancelled, or nobody to ask and no default |
