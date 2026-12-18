#!/bin/sh
# shellcheck shell=dash
# website/generate-reference.sh: writes the generated reference pages (spec 012) from the
# header comments in the root file and lib/. Runs before the Docusaurus build.
#
#   sh website/generate-reference.sh [OUTPUT_FOLDER]
#
# OUTPUT_FOLDER defaults to docs/reference. It writes one page per capability, a
# settings page (every SHTUFF_ variable, once, with links to the functions that read it),
# and an exit codes page (by function, with the shared codes once at the top). Exit code
# 64 is added to every function, since spec 005 gives it to all of them.
#
# Exit codes: 0 written, 1 a header could not be read, 64 usage error.

set -eu
repo=$(unset CDPATH && cd -- "$(dirname -- "$0")/.." && pwd -P)
out=${1:-$repo/docs/reference}
mkdir -p "$out"

# Capability pages: source file, page file, title, and position in the sidebar.
pages="shtuff:loading:Loading
lib/logging.sh:logging:Logging
lib/task.sh:tasks:Tasks
lib/package.sh:packages:Packages
lib/file.sh:files:Files
lib/prompts.sh:prompts:Prompts
lib/util.sh:utilities:Utilities"

# Reads every header into lines of: page TAB function TAB field TAB text.
headers=$(printf '%s\n' "$pages" | while IFS=: read -r source page title; do
    awk -v page="$page" '
        /^# Function:/ {
            name = $0; sub(/^# Function:[ \t]*/, "", name)
            inside = 1; field = "Function"; next
        }
        inside && /^#/ {
            line = $0; sub(/^#/, "", line)
            if (line ~ /^ [A-Z][a-z]+:/) {
                field = line; sub(/^ /, "", field); sub(/:.*/, "", field)
                rest = line; sub(/^ [A-Z][a-z]+:[ \t]*/, "", rest)
                if (rest != "") printf "%s\t%s\t%s\t%s\n", page, name, field, rest
                next
            }
            sub(/^ /, "", line)
            printf "%s\t%s\t%s\t%s\n", page, name, field, line
            next
        }
        inside { inside = 0 }
    ' "$repo/$source"
done)

# --- One page per capability --------------------------------------------------
printf '%s\n' "$pages" | {
    position=1
    while IFS=: read -r source page title; do
        {
            printf -- '---\ntitle: %s\nsidebar_position: %s\n---\n\n' "$title" "$position"
            printf '<!-- Generated from the header comments in %s by website/generate-reference.sh. Do not edit. -->\n\n' "$source"
            printf '%s\n' "$headers" | awk -F '\t' -v page="$page" '
                function flush_field() {
                    if (field == "") return
                    if (field == "Description") { printf "%s\n\n", text }
                    else if (field == "Flags") {
                        printf "**Flags**\n\n| Flag | Description |\n| --- | --- |\n%s\n", rows
                    } else if (field == "Returns") {
                        printf "**Returns**\n\n| Code | Meaning |\n| --- | --- |\n%s", rows
                        printf "| 64 | Usage error: a missing or invalid argument, or an unknown flag |\n\n"
                        have_returns = 1
                    } else if (field == "Examples") {
                        printf "**Examples**\n\n```sh\n%s```\n\n", text
                    } else {
                        printf "**%s**\n\n%s\n", field, rows
                    }
                    field = ""; text = ""; rows = ""
                }
                function flush_function() {
                    flush_field()
                    if (current != "" && !have_returns) {
                        printf "**Returns**\n\n| Code | Meaning |\n| --- | --- |\n| 64 | Usage error |\n\n"
                    }
                    have_returns = 0
                }
                $1 != page { next }
                $2 != current { flush_function(); current = $2; printf "## `%s`\n\n", (current ~ /^\(/ ? "source shtuff" : current) }
                $3 != field { flush_field(); field = $3 }
                {
                    line = $4
                    if (field == "Description") { sub(/^ +/, "", line); text = (text == "" ? line : text " " line); next }
                    if (field == "Examples") { sub(/^  /, "", line); text = text line "\n"; next }
                    if (field == "Flags") {
                        sub(/^ +/, "", line)
                        if (line ~ /  /) {
                            flag = line; sub(/  .*/, "", flag)
                            desc = line; sub(/^[^ ]+( [^ ]+)*  +/, "", desc)
                            rows = rows "| `" flag "` | " desc " |\n"
                        } else if (rows != "") {
                            sub(/ \|\n$/, " " line " |\n", rows)
                        } else {
                            rows = rows "| `" line "` | |\n"
                        }
                        next
                    }
                    if (field == "Returns") {
                        sub(/^ +/, "", line)
                        if (line ~ /^[0-9N]+ +- /) {
                            code = line; sub(/ +- .*/, "", code)
                            desc = line; sub(/^[0-9N]+ +- /, "", desc)
                            rows = rows "| " code " | " desc " |\n"
                        } else {
                            sub(/ \|\n$/, " " line " |\n", rows)
                        }
                        next
                    }
                    if (line ~ /^  +/) {
                        sub(/^ +/, "", line)
                        if (line ~ /^(SHTUFF_|\$|--|[0-9])/ || rows == "") rows = rows "- " line "\n"
                        else sub(/\n$/, " " line "\n", rows)
                    } else {
                        rows = rows "- " line "\n"
                    }
                }
                END { flush_function() }
            '
        } >"$out/$page.md"
        position=$((position + 1))
    done
}

# --- Settings page ------------------------------------------------------------
{
    printf -- '---\ntitle: Settings\nsidebar_position: 20\n---\n\n'
    printf '<!-- Generated from the Settings fields of the header comments by website/generate-reference.sh. Do not edit. -->\n\n'
    # shellcheck disable=SC2016 # The backquotes are Markdown.
    printf 'Every `SHTUFF_` environment variable that shtuff reads, with the functions that read it. A value that is not allowed logs a warning and the default is used.\n\n'
    printf '%s\n' "$headers" | awk -F '\t' '
        $3 != "Settings" { pending = ""; next }
        {
            line = $4; sub(/^ +/, "", line)
            if (line !~ /^SHTUFF_/) {
                # A continuation of the previous description.
                if (last != "" && line != "") { sub(/^ +/, "", line); desc[last] = desc[last] " " line }
                next
            }
            names = line; detail = ""
            if (line ~ /^SHTUFF_[A-Z0-9_]+ *\(/ && index(line, "):") > 0) {
                names = substr(line, 1, index(line, "):")); detail = substr(line, index(line, "):") + 2); sub(/^ +/, "", detail)
            } else if (index(line, ":") > 0) { names = substr(line, 1, index(line, ":") - 1); detail = substr(line, index(line, ":") + 1); sub(/^ +/, "", detail) }
            if (index(line, ":") == 0) { pending = pending " " names; next }
            values = ""
            if (names ~ /^SHTUFF_[A-Z0-9_]+ *\(/) {
                values = names; sub(/^[^(]*\(/, "", values); sub(/\)[^)]*$/, "", values)
                sub(/ *\(.*/, "", names)
            }
            n = split(pending " " names, parts, /[ ,]+/)
            pending = ""
            last = ""
            for (i = 1; i <= n; i++) {
                word = parts[i]
                if (word !~ /^SHTUFF_[A-Z0-9_]+$/) continue
                if (!(word in seen)) { seen[word] = 1; order[++count] = word }
                if (values != "" && !(word in info)) { info[word] = values; desc[word] = detail; last = word }
                users[word] = users[word] (users[word] == "" ? "" : ", ") "[`" ($2 ~ /^\(/ ? "source shtuff" : $2) "`](" $1 ".md#" ($2 ~ /^\(/ ? "source-shtuff" : $2) ")"
            }
        }
        END {
            for (i = 1; i <= count; i++) {
                w = order[i]
                printf "## `%s`\n\n", w
                if (info[w] != "") printf "Values: %s\n\n", info[w]
                if (desc[w] != "") printf "%s\n\n", desc[w]
                printf "Read by: %s\n\n", users[w]
            }
        }
    '
} >"$out/settings.md"

# --- Exit codes page ----------------------------------------------------------
{
    printf -- '---\ntitle: Exit codes\nsidebar_position: 21\n---\n\n'
    printf '<!-- Generated from the Returns fields of the header comments by website/generate-reference.sh. Do not edit. -->\n\n'
    printf 'Every function shares three codes: **0** for success, **1** for a general failure, and **64** for a usage error (a missing or invalid argument, or an unknown flag). Codes from 2 up mean something different in each area, so read the codes of the function you called.\n\n'
    printf '%s\n' "$headers" | awk -F '\t' '
        $3 != "Returns" { next }
        $2 ~ /^\(/ { next }
        {
            line = $4; sub(/^ +/, "", line)
            if (line !~ /^[0-9N]+ +- /) next
            code = line; sub(/ +- .*/, "", code)
            desc = line; sub(/^[0-9N]+ +- /, "", desc)
            if (code == "0" || code == "1") next
            if ($2 != current) { current = $2; printf "\n## [`%s`](%s.md#%s)\n\n| Code | Meaning |\n| --- | --- |\n", $2, $1, $2 }
            printf "| %s | %s |\n", code, desc
        }
    '
} >"$out/exit-codes.md"

printf 'wrote the reference pages to %s\n' "$out"
