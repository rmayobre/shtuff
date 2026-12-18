# shellcheck disable=SC2034 # The SHTUFF_ settings are read by the framework.
# Spec 007: create, write, is_file, and is_directory, with the overwrite rule, dry run,
# and exit codes. Runs in the test's own temporary folder.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
exec 2>&1
SHTUFF_LOG_TERMINAL=on

echo "--- create"
create notes.txt; echo "exit $?"
is_file notes.txt; echo "is_file: $?"
create notes.txt; echo "exists: $?"
echo "keep" >notes.txt
create --force notes.txt; echo "force: $?"
echo "now empty: [$(cat notes.txt)]"
create deep/er/file.txt; echo "parents: $?"
create --directory logs/a/b; echo "directory: $?"
is_directory logs/a/b; echo "is_directory: $?"
create --directory logs/a/b; echo "existing directory: $?"
create --directory notes.txt; echo "directory over file: $?"
create logs; echo "file over directory: $?"
echo "--- write"
write --to out/one.txt "hello world"; echo "exit $?"
cat out/one.txt
write "again" --to out/one.txt; echo "exists: $?"
write "replaced" --to out/one.txt --force; echo "force: $?"
write --to out/one.txt --append "more"; echo "append: $?"
cat out/one.txt
printf 'piped\nlines\n' | write --to out/two.txt; echo "piped: $?"
printf 'tail\n' | write --to out/two.txt --append; echo "piped append: $?"
cat out/two.txt
write --to out/new.txt --append "created by append"; echo "append creates: $?"
cat out/new.txt
write --to out "x"; echo "to a folder: $?"
echo "--- dry run"
write --dry-run --to dry.txt "nothing"; echo "write: $?"
create --dry-run dry.txt; echo "create: $?"
SHTUFF_DRY_RUN=on
create --directory dry; echo "create directory: $?"
write --to out/one.txt --force "kept"; echo "overwrite: $?"
SHTUFF_DRY_RUN=off
is_file dry.txt; echo "no dry.txt: $?"
is_directory dry; echo "no dry folder: $?"
head -n 1 out/one.txt
echo "--- usage errors"
create; echo "create nothing: $?"
create a b; echo "create two: $?"
create --bogus a; echo "create flag: $?"
write "text"; echo "write without --to: $?"
write --to; echo "--to without value: $?"
write --to a.txt one two; echo "two contents: $?"
is_file; echo "is_file nothing: $?"
is_directory a b; echo "is_directory two: $?"
