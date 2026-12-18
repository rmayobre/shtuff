# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 007: delete refuses protected paths and the folders that hold them, after
# resolving links and "..". This test can never delete anything: rm is replaced by a
# function that only prints, PATH holds no rm, and the calls are dry runs where they
# can be. The real "delete /" test runs only in CI containers (tests/install).
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
SHTUFF_LOG_TERMINAL=on
rm() { echo "rm was called: $*"; return 1; }
mkdir -p work/safe
cd work || exit 1
ln -s / root-link
mkdir -p ../mine/precious
mine=$(cd .. && pwd -P)/mine
# PATH gets only the tools delete needs to resolve paths and log, and no rm.
for tool in dirname basename readlink date find wc tr cat stat sed awk grep ps mktemp; do
    for folder in /usr/bin /bin; do
        if [ -x "$folder/$tool" ]; then
            ln -s "$folder/$tool" "safe/$tool"
            break
        fi
    done
done
# shellcheck disable=SC2123 # Replacing the search path is the point.
PATH=$PWD/safe

echo "--- built-in protected paths, as dry runs"
SHTUFF_DRY_RUN=on
# Only the codes are shown: which path matched depends on the machine (such as /bin
# being a link to /usr/bin).
SHTUFF_LOG_TERMINAL=off
for target in / /etc /usr/ /home "$HOME" .. "$PWD" "$PWD/../.." /usr/bin/.. //etc ///usr//bin/../ root-link/ root-link; do
    delete --recursive "$target"
    code=$?
    [ "$target" != "$HOME" ] || target=HOME
    echo "$target: exit $code"
done
SHTUFF_LOG_TERMINAL=on
echo "--- the home folder protects its parents, not its contents"
echo inside >"$HOME/file.txt"
delete --recursive "$HOME/.."; echo "holds it: $?"
delete --recursive "$HOME/"; echo "itself: $?"
delete "$HOME/file.txt"; echo "inside it is allowed: $?"
echo "--- SHTUFF_DELETE_PROTECTED adds paths; a folder that holds one is protected too"
SHTUFF_DELETE_PROTECTED="/nowhere:$mine/precious"
delete --recursive ../mine; echo "holds it: $?"
delete --recursive ../mine/precious/; echo "itself: $?"
echo inside >../mine/precious/file.txt
delete ../mine/precious/file.txt; echo "inside it is allowed: $?"
SHTUFF_DELETE_PROTECTED=""
echo "--- without dry run, a protected path among several stops them all"
SHTUFF_DRY_RUN=off
delete safe /etc; echo "exit $?"
[ -d safe ] && echo "safe is kept"
