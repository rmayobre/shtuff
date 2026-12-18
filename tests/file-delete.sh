# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 007: delete, with --recursive, links, several paths, and dry run, on files in the
# test's own temporary folder. Protected paths are in file-delete-protected.sh.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
SHTUFF_LOG_TERMINAL=on
mkdir -p work/folder/inner keep
echo x >work/one.txt; echo y >work/two.txt; echo z >work/folder/inner/file.txt
cd work || exit 1

echo "--- files and folders"
delete one.txt; echo "exit $?"
[ -e one.txt ] || echo "one.txt is gone"
delete folder; echo "folder without --recursive: $?"
delete --recursive folder/; echo "recursive: $?"
[ -e folder ] || echo "folder is gone"
delete missing.txt; echo "missing: $?"
echo w >three.txt
delete two.txt missing.txt three.txt; echo "several, one missing: $?"
ln -s ../keep link
delete link; echo "a link: $?"
[ -d ../keep ] && echo "the link target is kept"
echo "--- dry run deletes nothing"
echo v >four.txt
delete --dry-run four.txt; echo "exit $?"
SHTUFF_DRY_RUN=on
delete four.txt; echo "setting: $?"
[ -e four.txt ] && echo "four.txt is kept"
echo "--- usage errors"
delete; echo "nothing: $?"
delete --bogus x; echo "unknown flag: $?"
delete ""; echo "empty path: $?"
