# Proves the pseudo-terminal path of the runner (spec 009): asks for a line, answers,
# reports whether input is a terminal, and exits with a known code.
printf 'Name? '
read -r name
echo "Hello, $name"
if [ -t 0 ]; then echo "terminal: yes"; else echo "terminal: no"; fi
exit 3
