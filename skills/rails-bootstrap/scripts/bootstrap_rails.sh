#!/usr/bin/env bash
#
# bootstrap_rails.sh — generate a new Rails 8.1 / Ruby 4.0 application.
#
# This is the ORCHESTRATOR. It owns argument parsing and the step ordering, but
# the mechanics live in lib/*.sh (bootstrap-specific) and ../../../shared/lib
# (shared with the rails-verify skill). Read those to understand each step.
#
# Usage:
#   bootstrap_rails.sh --name myapp [options]
#
# Options:
#   --name NAME        App name (required). lowercase, _ or - only.
#   --database DB      postgresql | sqlite3 | mysql   (default: postgresql)
#   --css CSS          tailwind | bootstrap | none     (default: tailwind)
#   --js JS            importmap | esbuild | bun       (default: importmap)
#   --test FRAMEWORK   minitest | rspec                (default: minitest)
#   --api              API-only app (skips css/js/auth views)
#   --dir DIR          Parent directory to create the app in (default: cwd)
#   --allow-test-failures
#                      Finish (with a warning) even if the suite is red.
#                      Off by default: a red app is reported as a failure.
#   -h, --help         Show this help.
#
# The script is intentionally fail-fast: it stops at the first error so a broken
# bootstrap never gets reported as success.

set -euo pipefail

# pwd -P resolves through symlinks, so installing a skill by symlinking its
# directory into ~/.claude/skills still finds the repo's canonical shared/lib.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
LIB="$HERE/lib"
SHARED="$(cd "$HERE/../../../shared/lib" && pwd -P)"

# shellcheck source=../../../shared/lib/log.sh
source "$SHARED/log.sh"
# shellcheck source=../../../shared/lib/verify.sh
source "$SHARED/verify.sh"
# shellcheck source=lib/versions.sh
source "$LIB/versions.sh"
# shellcheck source=lib/preflight.sh
source "$LIB/preflight.sh"
# shellcheck source=lib/generate.sh
source "$LIB/generate.sh"
# shellcheck source=lib/configure.sh
source "$LIB/configure.sh"

# Print the help block by slicing this file's header between the marker lines,
# so it can never drift out of sync with a fixed line range.
usage() {
  awk '/^# Usage:/{p=1} p{print} /^# bootstrap never/{exit}' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-0}"
}

# ---- Defaults --------------------------------------------------------------
APP_NAME=""
DATABASE="postgresql"
CSS="tailwind"
JS="importmap"
TEST_FRAMEWORK="minitest"
API_ONLY="false"
PARENT_DIR="$(pwd)"
ALLOW_TEST_FAILURES="false"

# ---- Parse args ------------------------------------------------------------
while [[ $# -gt 0 ]]; do
  case "$1" in
    --name)     APP_NAME="${2:-}"; shift 2 ;;
    --database) DATABASE="${2:-}"; shift 2 ;;
    --css)      CSS="${2:-}"; shift 2 ;;
    --js)       JS="${2:-}"; shift 2 ;;
    --test)     TEST_FRAMEWORK="${2:-}"; shift 2 ;;
    --dir)      PARENT_DIR="${2:-}"; shift 2 ;;
    --api)      API_ONLY="true"; shift ;;
    --allow-test-failures) ALLOW_TEST_FAILURES="true"; shift ;;
    -h|--help)  usage 0 ;;
    *) die "Unknown option: $1 (use --help)" ;;
  esac
done

[[ -n "$APP_NAME" ]] || die "--name is required (use --help)"
[[ "$APP_NAME" =~ ^[a-z][a-z0-9_-]*$ ]] || die "Invalid app name '$APP_NAME' (lowercase, digits, _ or -)"
case "$DATABASE" in postgresql|sqlite3|mysql) ;; *) die "Invalid --database '$DATABASE'";; esac
case "$TEST_FRAMEWORK" in minitest|rspec) ;; *) die "Invalid --test '$TEST_FRAMEWORK'";; esac
if [[ "$API_ONLY" == "false" ]]; then
  case "$CSS" in tailwind|bootstrap|none) ;; *) die "Invalid --css '$CSS'";; esac
  case "$JS" in importmap|esbuild|bun) ;; *) die "Invalid --js '$JS'";; esac
fi

APP_PATH="$PARENT_DIR/$APP_NAME"

# If we die after the app dir is created, tell the user where the debris is
# instead of leaving them to guess.
GENERATED="false"
cleanup_on_error() {
  [[ "$GENERATED" == "true" ]] && warn "Bootstrap aborted. Partial app left at: $APP_PATH (remove it before retrying)."
}
trap cleanup_on_error ERR

# ---- 1. Preflight ----------------------------------------------------------
preflight::run "$DATABASE" "$APP_PATH"   # sets DETECTED_RUBY_VERSION

# ---- 2. Generate -----------------------------------------------------------
generate::run "$APP_NAME" "$DATABASE" "$CSS" "$JS" "$API_ONLY" "$PARENT_DIR"
GENERATED="true"
cd "$APP_PATH"

# ---- 3-8. Configure --------------------------------------------------------
configure::pin "$DETECTED_RUBY_VERSION"
configure::wire_defaults "$API_ONLY"
configure::quality
configure::database "$DATABASE"
[[ "$TEST_FRAMEWORK" == "rspec" ]] && configure::swap_to_rspec
configure::git_init "$RAILS_INSTALL_VERSION"

# ---- 9. Verify (shared capability) ----------------------------------------
# Delegates to the same verify::run the standalone rails-verify skill uses.
if [[ "$ALLOW_TEST_FAILURES" == "true" ]]; then
  verify::run "$APP_PATH" "$TEST_FRAMEWORK" --allow-test-failures
else
  verify::run "$APP_PATH" "$TEST_FRAMEWORK"
fi

info "Versions (bin/rails about):"
bin/rails about || true

printf '\n'
ok "Bootstrap complete: $APP_PATH"
echo "    Next:  cd $APP_NAME && bin/rails server   (or bin/dev for full-stack)"
