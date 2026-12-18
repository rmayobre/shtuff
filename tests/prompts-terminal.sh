# shellcheck disable=SC2154 # The answers are set by the prompts through --into.
# Spec 008: prompts at a real terminal (run under a pseudo-terminal by the runner):
# answers, bare Enter with and without a default, invalid input asks again, Ctrl-D
# cancels, hidden input, and selections in list order.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
confirm "Continue?"; echo "confirm: $? answer=$answer"
confirm --default no "Again?"; echo "confirm default: $? answer=$answer"
options --default vim "Which editor?" nano vim code; echo "options: $? answer=$answer"
options "Pick one?" red green; echo "options typed: $? answer=$answer"
question "Project name?"; echo "question: $? answer=$answer"
question --secret --into token "API token?"; echo "secret: $? token=$token"
selections "Which packages?" nodejs curl unzip; echo "selections: $?"
echo "$answer"
selections --default curl -- "Defaults?" nodejs curl unzip; echo "selections default: $? answer=$answer"
answer=old
question "Cancel me?"; echo "cancelled: $? answer=${answer-unset}"
echo "secret in the log: $(grep -c hunter2 "$SHTUFF_LOG_PATH")"
grep 'prompt question' "$SHTUFF_LOG_PATH" | sed 's/^.*\[INFO\] //'
