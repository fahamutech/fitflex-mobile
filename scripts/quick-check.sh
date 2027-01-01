#!/usr/bin/env bash
# Quick check before a push: bash scripts/quick-check.sh
#
# Runs what most often turns a pull request red, in a minute or two, instead of a 20 minute run on GitHub:
#   1. flutter analyze, over the whole app, as GitHub does (an unused import is enough to fail there)
#   2. the changed tests, and the tests that import a changed file directly
# It does NOT replace `flutter test`, which GitHub still runs in full.
#
# Changed = different from where this branch left release-candidate (or the branch given:
# bash scripts/quick-check.sh main), plus what is not committed yet.
#
# Exit code: 0 passed, 1 something failed, 2 could not run. 2 is never a pass.
set -uo pipefail
cd "$(git rev-parse --show-toplevel)" || exit 2

base="origin/${1:-release-candidate}"
max_tests_per_file=20 # a file more tests than this import says little about which ones to run

command -v flutter >/dev/null || { echo "Could not run: flutter is not installed." >&2; exit 2; }
git rev-parse --verify --quiet "$base^{commit}" >/dev/null || {
  echo "Could not run: $base is not here. Fetch it first: git fetch origin ${base#origin/}" >&2; exit 2; }
# In a shallow clone there may be no common commit: compare with the branch itself, which can only add files.
from=$(git merge-base HEAD "$base" 2>/dev/null) || from=$base

# .env is a bundled asset and is not in git.
[ -f .env ] || cp .env.example .env

changed=$({ git diff --name-only "$from"; git ls-files --others --exclude-standard; } | sort -u | grep '\.dart$')
echo "Quick check: $(grep -c . <<<"$changed") changed Dart file(s) since $base."

failed=0
flutter analyze || failed=1

tests=$(while IFS= read -r file; do
  case "$file" in
    test/*_test.dart) [ -f "$file" ] && echo "$file" ;;
    lib/*)
      users=$(grep -rlF --include='*_test.dart' "package:fitflexmobile/${file#lib/}'" test)
      if [ "$(grep -c . <<<"$users")" -gt "$max_tests_per_file" ]; then
        echo "  $file: many tests use it, left to GitHub." >&2
      elif [ -n "$users" ]; then
        echo "$users"
      fi ;;
  esac
done <<<"$changed" | sort -u)

if [ -n "$tests" ]; then
  echo "Running these tests:"; sed 's/^/  /' <<<"$tests"
  mapfile -t files <<<"$tests"
  flutter test "${files[@]}" || failed=1
else
  echo "No test belongs directly to the changed files."
fi

if [ "$failed" -ne 0 ]; then echo "FAILED: fix it before you push." >&2; exit 1; fi
echo "Passed. GitHub still runs every test."
