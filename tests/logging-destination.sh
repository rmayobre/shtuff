# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 003: where the log goes, and stopping when it cannot be used.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
# The user ID differs between machines, so it is hidden.
hide_uid() { sed "s/shtuff-$(id -u)/shtuff-<UID>/g"; }
echo "default path: $SHTUFF_LOG_PATH"
folder=$(dirname "$SHTUFF_LOG_PATH")
# shellcheck disable=SC2012 # ls is the portable way to show a mode string.
echo "folder mode: $(ls -ld "$folder" | cut -c1-10)"
case "$(basename "$SHTUFF_LOG_PATH")" in
    [0-9][0-9][0-9][0-9][0-9][0-9][0-9][0-9]-[0-9][0-9][0-9][0-9][0-9][0-9]-"$$".log) echo "file name: timestamp and process ID" ;;
    *) echo "file name: unexpected" ;;
esac

(SHTUFF_LOG_FILE=mylog.txt; . "$SHTUFF_ROOT"; echo "relative name: $SHTUFF_LOG_PATH"; info "hello"; cat mylog.txt)
(SHTUFF_LOG_FILE=$PWD/deep/er/custom.log; . "$SHTUFF_ROOT"; echo "missing parents created: $SHTUFF_LOG_PATH")

: > blocker
(SHTUFF_LOG_FILE=$PWD/blocker/x.log; . "$SHTUFF_ROOT"; echo "should not get here") 2>&1
echo "unwritable custom file: exit $?"

(TMPDIR=$PWD/open; mkdir -p "$TMPDIR/shtuff-$(id -u)"; chmod 755 "$TMPDIR/shtuff-$(id -u)"; . "$SHTUFF_ROOT"; echo "should not get here") >open.out 2>&1
echo "folder open to others: exit $?"
hide_uid <open.out

(TMPDIR=$PWD/fresh/; . "$SHTUFF_ROOT"; case "$SHTUFF_LOG_PATH" in "$PWD/fresh/shtuff-"*) echo "trailing slash in TMPDIR: handled" ;; *) echo "trailing slash in TMPDIR: $SHTUFF_LOG_PATH" ;; esac)

(SHTUFF_DRY_RUN=on SHTUFF_LOG_FILE=$PWD/blocker/x.log; . "$SHTUFF_ROOT") 2>/dev/null
echo "checked in a dry run too: exit $?"
