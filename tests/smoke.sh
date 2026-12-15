# Proves the runner works (spec 009): runs under every shell, prints values that the
# runner's output cleaning must replace, and checks that input is closed.
echo "hello from the smoke test"

false
echo "exit code of false: $?"

echo "time: $(date '+%Y-%m-%d %H:%M:%S %z')"
echo "working directory: $(pwd)"
echo "home: $HOME"
echo "log: $TMPDIR/shtuff-$(id -u)/20261214-100105-4321.log"
echo "pid=$$"

if [ -n "${BASH_VERSION:-}" ]; then flavor=bash
elif [ -n "${ZSH_VERSION:-}" ]; then flavor=zsh
else flavor=ash
fi
echo "flavor: $flavor"

if read -r _; then echo "input: open"; else echo "input: closed"; fi
