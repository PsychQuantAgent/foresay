#!/bin/bash
# Tests ../../bin/foresay-profile with a directory of its own instead of ~/.claude.
# usage: loader-test.sh <path of a built foresay-check>
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd -P)
export FORESAY_CHECK="$1" FORESAY_HOME
FORESAY_HOME=$(mktemp -d)
trap 'rm -rf "$FORESAY_HOME"' EXIT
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
expect "without a profile, the file has only the defaults" grep -q "No host profile is in effect: there is no profile" "$OUT"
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
expect "the session is told" grep -q "no standing grant is in effect" <<< "$said"
expect "the command fails" not "$RUN"
expect "load fails" not "$RUN" load

mv "$FORESAY_HOME/host-profile.yaml.bak" "$FORESAY_HOME/host-profile.yaml"
hook > /dev/null
expect "a repaired profile is in effect again" grep -q "#### push-topic-branch" "$OUT"

mv "$FORESAY_HOME/host-profile.yaml" "$FORESAY_HOME/real.yaml"; ln -s real.yaml "$FORESAY_HOME/host-profile.yaml"
expect "the profile may be a symbolic link" "$RUN" load

export FORESAY_CHECK="$FORESAY_HOME/missing"
expect "without the validator, load fails" not "$RUN" load
expect "without the validator, no grant is left" not grep -q "####" "$OUT"
expect "without the validator, the command fails" not "$RUN"

exit $failed
