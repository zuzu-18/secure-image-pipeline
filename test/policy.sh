#!/usr/bin/env bash
# Tries to run different images in the prod namespace of a real cluster.
# usage: policy.sh <signed image> <unsigned image>
set -uo pipefail
SIGNED=$1 UNSIGNED=$2 FAILED=0 ROWS=""

try() { # name, allowed or refused, text expected in the refusal, kubectl arguments
  local name=$1 want=$2 text=$3 out got ok=No; shift 3
  if out=$("$@" 2>&1); then got=allowed; else got=refused; fi
  # A refusal only counts if the policy caused it, and not a network error.
  if [ "$got" = "$want" ] && { [ "$want" = allowed ] || grep -q "$text" <<< "$out"; }; then ok=Yes; else FAILED=1; fi
  echo "--- $name: $got"; echo "$out" | cut -c1-600
  ROWS+="| $name | $want | $got | $ok |"$'\n'
}
run() { kubectl run "test-$RANDOM" -n prod --restart=Never --dry-run=server "$@"; }

try "Signed by the pipeline" allowed "" run --image="$SIGNED"
try "Same repository, not signed" refused "not signed by the release pipeline" run --image="$UNSIGNED"
try "Public image" refused "not signed by the release pipeline" run --image=nginx:latest
try "Unsigned image hidden as an init container" refused "Init and debug containers" \
  run --image="$SIGNED" --overrides="{\"spec\":{\"initContainers\":[{\"name\":\"x\",\"image\":\"$UNSIGNED\"}]}}"

{ echo "## What the cluster allowed"; echo; echo "| Image | Expected | Result | Correct |"; echo "|---|---|---|---|"; echo "$ROWS"; } | tee -a "${GITHUB_STEP_SUMMARY:-/dev/null}"
exit $FAILED
