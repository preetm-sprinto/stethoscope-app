#!/bin/sh
# Runs a feature's Linux scenarios on one or more desktop images, comparing
# the base version with the PR. Works locally (Docker must already be running)
# and in CI (.github/workflows/linux-desktops.yml).
#
#   .github/linux-test/run.sh <feature> [desktop ...]
#
# Desktops are the files in desktops/ (default: all). Versions come from git:
#   BASE_REF  default origin/dev
#   PR_REF    required, e.g. origin/preetm/dr-sprinto/screen-lock-linux
#   BASE_REPO / PR_REPO  fetch the ref from this URL first (CI uses goSprinto)
# Results: $DRS_WORK/out (default .linux-test-work/out), a summary table per
# desktop and one JSON per scenario with both versions' answers.
set -eu
HARNESS=$(cd "$(dirname "$0")" && pwd)
ROOT=$(cd "$HARNESS/../.." && pwd)
FEATURE=${1:?usage: run.sh <feature> [desktop ...]}
shift
[ -d "$HARNESS/features/$FEATURE" ] || { echo "no feature $FEATURE in $HARNESS/features" >&2; exit 2; }
WORK=${DRS_WORK:-$ROOT/.linux-test-work}
BASE_REF=${BASE_REF:-origin/dev}
PR_REF=${PR_REF:?set PR_REF to the branch under test}

if [ $# -eq 0 ]; then
  set -- $(cd "$HARNESS/desktops" && ls *.Dockerfile | sed 's/\.Dockerfile$//')
fi

tree() { # <name> <ref> [repo]
  ref=$2
  if [ -n "${3:-}" ]; then
    git -C "$ROOT" fetch -q "$3" "+$2:refs/linux-test/$1"
    ref=refs/linux-test/$1
  fi
  rm -rf "$WORK/_t/$1" && mkdir -p "$WORK/_t/$1"
  git -C "$ROOT" archive "$ref" src | tar -x -C "$WORK/_t/$1"
  echo "- $1: \`$2\` @ $(git -C "$ROOT" rev-parse --short "$ref")"
}
mkdir -p "$WORK/out"
{
  echo "## $FEATURE on Linux desktops"
  tree base "$BASE_REF" "${BASE_REPO:-}"
  tree pr "$PR_REF" "${PR_REPO:-}"
} | tee "$WORK/out/versions.md"

status=0
for desktop in "$@"; do
  image=drs-linux-$desktop
  docker build -q -t "$image" -f "$HARNESS/desktops/$desktop.Dockerfile" "$HARNESS/desktops" >/dev/null
  docker run --rm -e DRS_IMAGE="$desktop" -v "$ROOT:/w:ro" -v "$WORK:/work" "$image" \
    sh /w/.github/linux-test/in-container.sh "$FEATURE" || status=1
done

{
  cat "$WORK/out/versions.md"
  echo
  echo "Each cell: $(cd "$ROOT" && node -e "console.log(require('./.github/linux-test/features/$FEATURE/check.js').columns)")"
  echo
  echo "| desktop | scenario | expected | before (base) | after (PR) | result |"
  echo "|---|---|---|---|---|---|"
  for desktop in "$@"; do cat "$WORK/out/summary-$desktop.md" 2>/dev/null; done
} >"$WORK/out/summary.md"
echo
cat "$WORK/out/summary.md"
exit $status
