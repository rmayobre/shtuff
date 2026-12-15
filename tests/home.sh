# Spec 002 and Q37: shtuff finds its own folder in bash and zsh, and needs SHTUFF_HOME
# in dash and BusyBox ash. A missing or wrong SHTUFF_HOME stops loading with exit 1.
home=$SHTUFF_HOME
cd "$TMPDIR" || exit 1

(unset SHTUFF_HOME; . "$home/shtuff"; echo "found home: $([ "$SHTUFF_HOME" = "$home" ] && echo yes || echo no)") 2>&1
echo "without SHTUFF_HOME: exit $?"

(SHTUFF_HOME=$home; . "$home/shtuff"; echo "loaded from another folder") 2>&1
echo "with SHTUFF_HOME: exit $?"

(SHTUFF_HOME=$TMPDIR; . "$home/shtuff"; echo "should not load") 2>&1
echo "wrong SHTUFF_HOME: exit $?"
