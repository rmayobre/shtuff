# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 007: copy and move, one file or several, folders counted file by file, the
# overwrite rule, failures that do not stop the rest, and dry run.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
SHTUFF_LOG_TERMINAL=on
mkdir -p src/sub backup
echo a >a.txt; echo b >b.txt; echo c >c.txt
echo one >src/one.txt; echo two >src/sub/two.txt
ln -s one.txt src/link.txt

echo "--- one file"
copy a.txt --to backup/; echo "exit $?"
cat backup/a.txt
copy a.txt --to renamed.txt; echo "to a new name: $?"
copy a.txt --to backup/; echo "exists: $?"
echo changed >a.txt
copy --force a.txt --to backup/; echo "force: $?"
cat backup/a.txt
echo "--- several files need an existing folder"
copy a.txt b.txt c.txt --to backup2; echo "missing folder: $?"
copy b.txt c.txt --to backup; echo "exit $?"
ls backup
echo "--- a folder is copied with everything inside, and counted by file"
copy src --to backup; echo "exit $?"
find backup/src | sort
cat backup/src/sub/two.txt
[ -L backup/src/link.txt ] && echo "link kept as a link"
copy src/ --to copy-of-src; echo "trailing slash: $?"
find copy-of-src | sort
echo "--- failures do not stop the rest"
copy a.txt missing.txt c.txt --to empty-folder 2>/dev/null; echo "no folder: $?"
mkdir empty-folder
copy a.txt missing.txt c.txt --to empty-folder; echo "exit $?"
ls empty-folder
echo "--- move"
move renamed.txt --to moved.txt; echo "exit $?"
[ -e renamed.txt ] || echo "renamed.txt is gone"
cat moved.txt
mkdir archive
move moved.txt copy-of-src --to archive; echo "several: $?"
find archive | sort
move b.txt --to archive/moved.txt; echo "move exists: $?"
move --force b.txt --to archive/moved.txt; echo "move force: $?"
cat archive/moved.txt
echo "--- dry run"
copy --dry-run c.txt src --to archive; echo "copy: $?"
SHTUFF_DRY_RUN=on
move c.txt --to archive; echo "move: $?"
SHTUFF_DRY_RUN=off
ls archive
echo "--- custom messages"
copy --pending "Saving" --success "Saved" --failure "Lost" c.txt --to saved.txt; echo "exit $?"
echo "--- usage errors"
copy a.txt; echo "no --to: $?"
copy --to backup; echo "no source: $?"
copy a.txt --to; echo "--to without value: $?"
move --bogus a.txt --to x; echo "unknown flag: $?"
copy --style fancy a.txt --to x; echo "bad style: $?"
copy a.txt --to not-a-folder/; echo "trailing slash, no folder: $?"
echo "--- move --force merges a folder into an existing one"
mkdir -p from/sub dest/from
echo new >from/same.txt; echo only-new >from/sub/new.txt
echo keep >dest/from/keep.txt; echo old >dest/from/same.txt
move from --to dest; echo "refused without force: $?"
move --force from --to dest; echo "merge: $?"
find dest | sort
cat dest/from/same.txt
[ -e from ] || echo "the source folder is gone"
