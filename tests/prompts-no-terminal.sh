# shellcheck disable=SC2154 # The answers are set by the prompts through --into.
# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 008: prompts with no terminal (input is closed in the runner): defaults are used,
# no default fails with 2 and unsets the variable, plus usage errors.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
SHTUFF_LOG_TERMINAL=on

echo "--- defaults are used"
confirm --default yes "Continue?"; echo "confirm yes: $? answer=$answer"
confirm "Continue?" --default N; echo "confirm no: $? answer=$answer"
options --default vim "Which editor?" nano vim code; echo "options: $? answer=$answer"
options --into editor "Which editor?" nano "vs code" --default "vs code"; echo "into: $? editor=$editor"
question --default demo "Project name?"; echo "question: $? answer=$answer"
question --secret --default hidden --into token "Token?"; echo "secret: $? token=$token"
selections --default unzip curl -- "Which packages?" nodejs curl unzip; echo "selections: $?"
echo "$answer"
selections "Which packages?" nodejs curl unzip --default curl curl; echo "duplicate default: $?"
echo "$answer"
options --default -y "Flag-like choice?" -- -x -y; echo "dash choice: $? answer=$answer"
echo "--- no default fails with 2 and unsets the answer"
answer=old
confirm "Continue?"; echo "confirm: $? answer=${answer-unset}"
answer=old
options "Which editor?" nano vim; echo "options: $? answer=${answer-unset}"
question "Name?"; echo "question: $?"
selections "Which?" a b; echo "selections: $?"
echo "--- SHTUFF_INTERACTIVE=off never asks"
SHTUFF_INTERACTIVE=off
confirm --default no "Continue?"; echo "confirm: $? answer=$answer"
SHTUFF_INTERACTIVE=auto
echo "--- inside a task there is no terminal either"
task --display end sh -c 'exit 0'
task --display end confirm --default yes "Inside?"; echo "task: $?"
echo "--- usage errors"
confirm; echo "no question: $?"
confirm --default maybe "Continue?"; echo "bad confirm default: $?"
confirm "Continue" "extra"; echo "confirm two values: $?"
options "Which?"; echo "no choices: $?"
options --default emacs "Which?" nano vim; echo "default not a choice: $?"
selections --default emacs -- "Which?" nano vim; echo "selections default not a choice: $?"
selections --default -- "Which?" nano; echo "empty default list: $?"
options --into "x; echo hacked" "Which?" a; echo "bad --into: $?"
options --into 1x "Which?" a; echo "digit --into: $?"
question --bogus "Name?"; echo "unknown flag: $?"
confirm --secret "Sure?"; echo "secret on confirm: $?"
options "Which?" "two
lines"; echo "newline in a choice: $?"
question --into; echo "--into without name: $?"
