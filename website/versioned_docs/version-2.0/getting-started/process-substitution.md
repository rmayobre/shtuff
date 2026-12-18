---
title: 4. Process substitution
sidebar_position: 4
---

# Process substitution (bash and zsh only)

bash and zsh can source a download directly:

```sh
# no-run: downloads a release; only: bash zsh
source <(curl -sL https://github.com/rmayobre/shtuff/releases/download/v2.0.0/shtuff-2.0.0.sh)
```

This is **not portable**: dash and BusyBox ash report a syntax error. Prefer
[evaluating the download](evaluate-download.md), which does the same in every shell.
