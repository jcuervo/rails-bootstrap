#!/usr/bin/env bash
#
# verify_app.sh — standalone entry point for the rails-verify skill.
#
# This is a THIN wrapper. All the real logic lives in the shared verify::run
# (shared/lib/verify.sh) — the same code rails-bootstrap calls at the end of a
# bootstrap. Keep it that way: app-verification behaviour belongs in the shared
# library, not duplicated here.
#
# Usage:
#   verify_app.sh [--path DIR] [--test minitest|rspec] [--allow-test-failures]
#
# Options:
#   --path DIR        Rails app to verify (default: current directory).
#   --test FRAMEWORK  minitest | rspec   (default: minitest)
#   --allow-test-failures
#                     Finish (with a warning) even if the suite is red.
#   -h, --help        Show this help.

set -euo pipefail

# pwd -P resolves through symlinks (see bootstrap_rails.sh) so a symlinked
# install still finds the repo's canonical shared/lib.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
SHARED="$(cd "$HERE/../../../shared/lib" && pwd -P)"

# shellcheck source=../../../shared/lib/log.sh
source "$SHARED/log.sh"
# shellcheck source=../../../shared/lib/verify.sh
source "$SHARED/verify.sh"

APP_PATH="$(pwd)"
TEST_FRAMEWORK="minitest"
ALLOW_TEST_FAILURES="false"

while [[ $# -gt 0 ]]; do
  case "$1" in
    --path)  APP_PATH="${2:-}"; shift 2 ;;
    --test)  TEST_FRAMEWORK="${2:-}"; shift 2 ;;
    --allow-test-failures) ALLOW_TEST_FAILURES="true"; shift ;;
    -h|--help)
      awk '/^# Usage:/{p=1} p{print} /^#   -h/{exit}' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    *) die "Unknown option: $1 (use --help)" ;;
  esac
done

case "$TEST_FRAMEWORK" in minitest|rspec) ;; *) die "Invalid --test '$TEST_FRAMEWORK'";; esac
APP_PATH="$(cd "$APP_PATH" 2>/dev/null && pwd)" || die "No such directory: $APP_PATH"

if [[ "$ALLOW_TEST_FAILURES" == "true" ]]; then
  verify::run "$APP_PATH" "$TEST_FRAMEWORK" --allow-test-failures
else
  verify::run "$APP_PATH" "$TEST_FRAMEWORK"
fi

printf '\n'
ok "Verification complete: $APP_PATH"
