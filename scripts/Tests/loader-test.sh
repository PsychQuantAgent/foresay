#!/bin/bash
# Tests ../../bin/foresay-profile with a directory of its own instead of ~/.claude.
# usage: loader-test.sh <path of a built foresay-check>
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd -P)
export FORESAY_CHECK="$1" FORESAY_HOME
FORESAY_HOME=$(mktemp -d)
trap '/bin/chmod u+w "$FORESAY_HOME"; rm -rf "$FORESAY_HOME"' EXIT
RUN="$ROOT/bin/foresay-profile"
OUT="$FORESAY_HOME/foresay.md"
failed=0

expect() { # <what> <command...>
  local what="$1"; shift
  if "$@" > /dev/null 2>&1; then echo "ok   $what"; else echo "FAIL $what"; failed=1; fi
}
not() { ! "$@"; }
hook() { echo '{}' | "$RUN" hook; }

said=$(hook)
expect "without a profile, the file has only the defaults" grep -q "no host profile in effect: there is no profile" "$OUT"
expect "without a profile, the digest is there" grep -q "Clear and not reversible" "$OUT"

cp "$ROOT/extensions/claude-code/example-profile.yaml" "$FORESAY_HOME/host-profile.yaml"
said=$(hook)
expect "a valid profile is written" grep -q "#### push-topic-branch" "$OUT"
expect "the session is told that the file is new" grep -q "was written again" <<< "$said"

before=$(cat "$OUT"); said=$(hook)
expect "an unchanged profile leaves the file as it is" test "$before" = "$(cat "$OUT")"
expect "and says nothing" test -z "$said"
expect "the command prints JSON" grep -q '"id" : "push-topic-branch"' <("$RUN")

sed -i.bak 's/act: push_branch/act: push_anything/' "$FORESAY_HOME/host-profile.yaml"
said=$(hook)
expect "a profile that is not valid takes every grant away" not grep -q "####" "$OUT"
expect "the file says why" grep -q "push_anything" "$OUT"
expect "the session is told that nothing is in effect" grep -q "Nothing from the host profile is in effect" <<< "$said"
expect "and to read the file again" grep -q "Read the file" <<< "$said"
expect "the command fails" not "$RUN"
expect "load fails" not "$RUN" load

mv "$FORESAY_HOME/host-profile.yaml.bak" "$FORESAY_HOME/host-profile.yaml"
hook > /dev/null
expect "a repaired profile is in effect again" grep -q "#### push-topic-branch" "$OUT"

mv "$FORESAY_HOME/host-profile.yaml" "$FORESAY_HOME/real.yaml"; ln -s real.yaml "$FORESAY_HOME/host-profile.yaml"
expect "the profile may be a symbolic link" "$RUN" load

# ---- a file that cannot be brought up to date must not keep its grants
real="$FORESAY_CHECK"
grants() { grep -q "####" "$OUT"; }
fresh() { export FORESAY_CHECK="$real"; hook > /dev/null; grants || { echo "FAIL setup"; failed=1; }; }

fresh; printf '#!/bin/bash\nsleep 60\n' > "$FORESAY_HOME/hangs"; /bin/chmod u+x "$FORESAY_HOME/hangs"
said=$(FORESAY_CHECK="$FORESAY_HOME/hangs" FORESAY_CHECK_SECONDS=1 hook)
expect "a validator that hangs takes every grant away" not grants
expect "and the session is told" grep -q "did not finish" <<< "$said"

fresh; printf 'x: 1\n' >> "$FORESAY_HOME/real.yaml"; /bin/chmod u-w "$FORESAY_HOME"
said=$(hook)
expect "a directory that cannot be written takes every grant away" not grants
expect "and the session is told that nothing is in effect" grep -q "Nothing from the host profile is in effect" <<< "$said"
/bin/chmod u+w "$FORESAY_HOME"; sed -i.bak '/^x: 1$/d' "$FORESAY_HOME/real.yaml"

fresh; printf '#!/bin/bash\nexit 1\n' > "$FORESAY_HOME/mv"; /bin/chmod u+x "$FORESAY_HOME/mv"
printf '\n# a change that the text shows\nordinary_cost: "little"\n' >> "$FORESAY_HOME/real.yaml"
said=$(PATH="$FORESAY_HOME:$PATH" hook); rm -f "$FORESAY_HOME/mv"
expect "a move that fails takes every grant away" not grants
expect "and does not claim that the file was written" not grep -q "written again" <<< "$said"

fresh; mkdir "$FORESAY_HOME/.loading"; touch -t 202001010000 "$FORESAY_HOME/.loading"
hook > /dev/null
expect "an abandoned lock does not block" grants
expect "and is removed" not test -e "$FORESAY_HOME/.loading"

fresh; for i in 1 2 3 4 5 6; do hook > /dev/null & done; wait
expect "sessions that start together leave a whole file" grep -q "Foresay $(cat "$ROOT/VERSION")" "$OUT"
expect "and no leftovers" test -z "$(find "$FORESAY_HOME" -name '.foresay.*' -o -name '.loading')"

fresh; /bin/chmod u-w "$FORESAY_HOME"; start=$SECONDS
said=$(hook); /bin/chmod u+w "$FORESAY_HOME"
expect "a directory that cannot be written is reported at once" test $((SECONDS - start)) -lt 3
expect "and as what it is" grep -q "cannot be written" <<< "$said"

fresh; cp "$FORESAY_HOME/real.yaml" "$FORESAY_HOME/good.yaml"
printf 'see @~/.claude/other.md: 1\n' >> "$FORESAY_HOME/real.yaml"; said=$(hook)
expect "an error does not carry an import into the file" not grep -q "@~" "$OUT"
expect "or into the session" not grep -q "@~" <<< "$said"
cp "$FORESAY_HOME/good.yaml" "$FORESAY_HOME/real.yaml"
printf '#!/bin/bash\nfor i in $(seq 5000); do echo "  - a long line of output $i" >&2; done; exit 1\n' > "$FORESAY_HOME/talks"
/bin/chmod u+x "$FORESAY_HOME/talks"; said=$(FORESAY_CHECK="$FORESAY_HOME/talks" hook)
expect "a long error is cut" test "${#said}" -lt 2000

# ---- the build
export FORESAY_CHECK=""; unset FORESAY_CHECK
printf '#!/bin/bash\necho broken; exit 1\n' > "$FORESAY_HOME/swift"; /bin/chmod u+x "$FORESAY_HOME/swift"
mkdir -p "$FORESAY_HOME/bin/mytools" "$FORESAY_HOME/validators/notes" "$FORESAY_HOME/validators/1.0.0-0123456789abcdef"
touch "$FORESAY_HOME/bin/mytool"
touch -t 202001010000 "$FORESAY_HOME"/bin/* "$FORESAY_HOME"/validators/*
expect "a build that fails, fails" not env PATH="$FORESAY_HOME:$PATH" "$RUN" build
said=$(PATH="$FORESAY_HOME:$PATH" hook)
expect "the build removes the validator of an old version" not test -e "$FORESAY_HOME/validators/1.0.0-0123456789abcdef"
expect "and nothing else" test -e "$FORESAY_HOME/bin/mytool" -a -e "$FORESAY_HOME/bin/mytools" -a -e "$FORESAY_HOME/validators/notes"
mkdir "$FORESAY_HOME/validators/.building"; touch -t 202001010000 "$FORESAY_HOME/validators/.building"
expect "an abandoned build lock does not stop the next build" grep -q "did not build" <(PATH="$FORESAY_HOME:$PATH" "$RUN" build 2>&1)
expect "and every session says so" grep -q "did not build; see" <<< "$said"
expect "with no grant left" not grants
expect "and no scratch directory" not test -e "$FORESAY_HOME/validators/.scratch"

export FORESAY_CHECK="$FORESAY_HOME/missing"
expect "without the validator, load fails" not "$RUN" load
expect "without the validator, no grant is left" not grep -q "####" "$OUT"
expect "without the validator, the command fails" not "$RUN"

exit $failed
