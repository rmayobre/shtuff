# Spec 001 and 002: the interpreter and platform are detected when shtuff is sourced.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
echo "interpreter: $SHTUFF_INTERPRETER"
case "$(uname -s)" in
    Linux) expected=linux ;;
    Darwin) expected=macos ;;
    *) expected=unix ;;
esac
if [ "$SHTUFF_PLATFORM" = "$expected" ]; then
    echo "platform: matches uname"
else
    echo "platform: $SHTUFF_PLATFORM, but uname says $(uname -s)"
fi
