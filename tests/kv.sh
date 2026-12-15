# Spec 002: the key-value store primitives behave the same in every flavor.
# shellcheck disable=SC1090 # The runner gives the path to the framework.
. "$SHTUFF_ROOT"
# shellcheck disable=SC2016 # The keys are meant literally.
for key in web-tools my.app 'a]b' 'with space' '$dollar' "it's" '*' 'back\slash' ''; do
    _set_kv defs "$key" "value of $key"
done
_set_kv defs my.app replaced
_set_kv other web-tools "another store"
echo "keys in order:"
_list_kv_keys defs
echo "get my.app: $(_get_kv defs my.app) (exit $?)"
echo "other store: $(_get_kv other web-tools)"
_get_kv defs missing; echo "get missing: exit $?"
_unset_kv defs 'with space'; echo "unset: exit $?"
_unset_kv defs missing; echo "unset missing: exit $?"
echo "keys after unset:"
_list_kv_keys defs
echo "values after unset:"
# shellcheck disable=SC2016 # The keys are meant literally.
for key in web-tools my.app 'a]b' '$dollar' "it's" '*' 'back\slash' ''; do
    printf '[%s] = [%s]\n' "$key" "$(_get_kv defs "$key")"
done
_set_kv defs 'with space' again
echo "re-added key goes last: $(_list_kv_keys defs | tail -n 1)"
_set_kv defs multi 'line one
line two'
echo "multi-line value:"
_get_kv defs multi
echo "empty store: [$(_list_kv_keys nothing)]"
echo "usage errors:"
_set_kv bad-name key value 2>/dev/null; echo "  bad store name: $?"
_set_kv defs 'new
line' value 2>/dev/null; echo "  newline in key: $?"
_set_kv defs key 2>/dev/null; echo "  missing value: $?"
_get_kv 2>/dev/null; echo "  get without args: $?"
_list_kv_keys 'a b' 2>/dev/null; echo "  list bad store: $?"
