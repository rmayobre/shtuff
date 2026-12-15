# Spec 002: _read_secret hides the typing at a real terminal and returns the line.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
printf 'Token? '
token=$(_read_secret)
echo
echo "got: $token"
