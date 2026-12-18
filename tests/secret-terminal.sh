# Spec 002: _read_secret hides the typing at a real terminal and stores the line in
# _shtuff_secret.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
printf 'Token? '
_read_secret
# shellcheck disable=SC2154 # Set by _read_secret in the flavor.
token=$_shtuff_secret
echo
echo "got: $token"
