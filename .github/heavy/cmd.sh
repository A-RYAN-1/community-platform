set +e
# Sourced by every cloud_proof run (user, 2026-12-09: recipes must finish in one go).
# $OUT is the artifact folder (uploaded even on failure), $ROOT the repo root.
export OUT="$PWD/out" ROOT="$PWD"
mkdir -p "$OUT"
fault() { echo "RECIPE FAULT: $*"; }

# with_base CMD...: run CMD with the fix reversed (source files only, new tests stay),
# then restore the fix. Needs --base-ref at start (writes .github/heavy/base.patch).
with_base() {
  if [ ! -s .github/heavy/base.patch ]; then fault "with_base used but no base patch (start with --base-ref)"; return 99; fi
  if ! git apply -R .github/heavy/base.patch; then fault "base patch does not reverse-apply"; return 99; fi
  "$@"; local rc=$?
  git apply .github/heavy/base.patch || fault "could not restore the fix after the base run"
  return $rc
}

# failing_tests FILE: print the names of failing tests from a pytest, go or cargo log
failing_tests() {
  sed 's/\x1b\[[0-9;]*m//g' "$1" | grep -hE '^(FAILED |--- FAIL|FAIL\s|test .* FAILED)' | sed 's/ - .*//' | sort -u
}


. .github/heavy/run5264.sh
