<p align="center">
  <img alt="Shtuff logo" src="assets/logo.png" height=300 />
</p>

Shell stuff: a shell framework for scripts that must run the same everywhere.

One script works in **bash 4.2+**, **zsh 5.0+**, and POSIX shells such as **dash** and
**BusyBox ash**, on Linux, macOS, and FreeBSD, with one API for:

- **Logging**: `error`, `warn`, `info`, `debug`, written to a per-run log file.
- **Tasks**: `task`, `async`, `await`, with a spinner or a bar and status lines.
- **Packages**: `install`, `remove`, `update`, `upgrade`, `clean` across APT, DNF, YUM,
  Pacman, Zypper, APK, FreeBSD pkg, Homebrew, Flatpak, and Snap.
- **Files**: `copy`, `move`, `delete`, `create`, `write`, with overwrite protection and
  protected paths.
- **Prompts**: `confirm`, `options`, `question`, `selections`.

```sh
#!/bin/sh
set -eu
. ./shtuff.sh

dependency web --apt apache2 curl --dnf httpd curl -- apache curl
if confirm --default yes "Install the web server?"; then
    install --dependency web
fi
info "Done"
```

Try any script safely first: `SHTUFF_DRY_RUN=on ./setup.sh` logs what would change and
changes nothing.

## Documentation

The documentation is in [`docs/`](docs/intro.md) and on the website
(<https://rmayobre.github.io/shtuff/>):

- [Getting started](docs/getting-started/local-source.md): a local copy, evaluating the
  download, downloading and verifying, or process substitution.
- [Best practices](docs/best-practices.md).
- The function, settings, and exit code reference, generated from the code.
- [MIGRATION.md](MIGRATION.md): what changed from shtuff 1. Version 2 is a rewrite, and
  scripts written for version 1 need changes.

## Releases

Each [release](https://github.com/rmayobre/shtuff/releases) has the single file
`shtuff-VERSION.sh`, the tarball `shtuff-VERSION.tar.gz` (the root file `shtuff`,
`lib/`, and `flavors/`), and a `.sha256` checksum for each.

## Development

The design is recorded in [`specs/`](specs/). Agent and contributor guidance is in
[AGENTS.md](AGENTS.md).

```sh
# no-run: development commands
tests/run.sh                          # parity tests, checks, and doc examples
./build.sh 0.0.0                      # single file and tarball in dist/
tests/run.sh --built dist/shtuff-0.0.0.sh
(cd website && npm ci && npm run build)   # the documentation website
```

## License

See [LICENSE](LICENSE).
