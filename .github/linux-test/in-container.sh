#!/bin/sh
# Runs one feature's scenarios on this desktop image. Called by run.sh:
#   /w      the harness checkout (read-only), with node_modules
#   /work   _t/base and _t/pr (the two versions under test), out/ (results)
# Each scenario starts a fresh session, applies its setup, then runs
# compare.js, which judges the PR's answer and records both versions'.
set -u
FEATURE=$1
HARNESS=/w/.github/linux-test
export HOME=/root NODE_PATH=/w/node_modules
mkdir -p /work/out
SUMMARY=/work/out/summary-$DRS_IMAGE.md
failures=0

. "$HARNESS/session.sh"
. "$HARNESS/features/$FEATURE/scenarios.sh"

scenario() {
  name=$1 expected=$2
  shift 2
  echo
  echo "=== $DRS_IMAGE $name (expected $expected)"
  if ! fresh_session || ! "$@"; then
    echo "| $DRS_IMAGE | $name | $expected | | | **SETUP FAILED** |" >>"$SUMMARY"
    failures=$((failures + 1))
    return
  fi
  (cd /w && node "$HARNESS/compare.js" "$FEATURE" "$DRS_IMAGE" "$name" "$expected" "$SUMMARY") || failures=$((failures + 1))
}

echo "$(. /etc/os-release; echo "$PRETTY_NAME"), session $DRS_SESSION: $(session_env && echo "XDG_CURRENT_DESKTOP=${XDG_CURRENT_DESKTOP-(not set)}")" | tee "/work/out/machine-$DRS_IMAGE.txt"
: >"$SUMMARY"
# scenarios.sh defines one function per desktop (scenarios_gnome, ...);
# a desktop without one runs scenarios_other
if command -v "scenarios_$DRS_DESKTOP" >/dev/null 2>&1; then "scenarios_$DRS_DESKTOP"; else scenarios_other; fi
stop_session
echo
echo "$DRS_IMAGE: wrong answers: $failures"
[ "$failures" -eq 0 ]
