# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 001 and 009: bash older than 4.2 falls back to the ash flavor with a warning.
# Runs only in the CI job that has an old bash (the bash:3.2 image), from the
# repository root: bash tests/ci/bash-fallback.sh 2>&1 | diff tests/ci/bash-fallback.expected -
# shellcheck disable=SC1091 # Sourced from the repository root.
SHTUFF_LOG_TERMINAL=on
(. ./shtuff) 2>&1 | sed 's/^[0-9-]* [0-9:]* [+-][0-9]* //'
SHTUFF_LOG_TERMINAL=off
. ./shtuff
echo "flavor: $SHTUFF_INTERPRETER"
