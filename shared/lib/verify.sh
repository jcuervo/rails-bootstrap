#!/usr/bin/env bash
#
# verify.sh — shared verification capability.
#
# This is the single source of truth for "does a Rails app actually work?",
# used by BOTH the rails-bootstrap orchestrator and the standalone rails-verify
# skill. Keep app-verification logic here and nowhere else.
#
# Source this; do not execute it. Provides:
#
#   verify::run APP_PATH TEST_FRAMEWORK [--allow-test-failures]
#
#     APP_PATH         path to the Rails app to verify
#     TEST_FRAMEWORK   minitest | rspec   (default: minitest)
#     --allow-test-failures
#                      downgrade a red test suite from fatal to a warning.
#                      OFF by default: a broken app must not be reported green.
#
# Exit/return semantics: returns non-zero (and, when run at top level, the
# caller's `set -e` will stop) if the app fails to load or fails to boot. Test
# failures are fatal unless --allow-test-failures is passed.

[[ -n "${__RB_VERIFY_SH:-}" ]] && return 0
__RB_VERIFY_SH=1

# Pull in info/ok/warn/die from the same shared dir, regardless of CWD.
__rb_verify_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)"
# shellcheck source=./log.sh
source "$__rb_verify_dir/log.sh"

# verify::_boot APP_PATH
# Starts the real web server, waits for it to answer on /up (the Rails 8 health
# endpoint), then shuts it down. This is a genuine boot — middleware, routes and
# the asset pipeline all have to come up — not just `eager_load!`.
verify::_boot() {
  local app_path="$1"
  local port="${RB_VERIFY_PORT:-3127}"
  local pid="" attempts=40 code=""

  ( cd "$app_path" && exec bin/rails server -p "$port" -b 127.0.0.1 ) \
    >/tmp/rb_verify_server.log 2>&1 &
  pid=$!

  # Make sure we never leak the server process, however we leave this function.
  trap '[[ -n "$pid" ]] && kill "$pid" 2>/dev/null; wait "$pid" 2>/dev/null || true; trap - RETURN' RETURN

  while (( attempts-- > 0 )); do
    if ! kill -0 "$pid" 2>/dev/null; then
      warn "Server process exited early. Last log lines:"
      tail -n 20 /tmp/rb_verify_server.log >&2 || true
      return 1
    fi
    code="$(curl -s -o /dev/null -w '%{http_code}' "http://127.0.0.1:$port/up" 2>/dev/null || true)"
    [[ "$code" == "200" ]] && { ok "Server booted and answered /up (HTTP 200)"; return 0; }
    sleep 0.5
  done

  warn "Server did not answer http://127.0.0.1:$port/up in time. Last log lines:"
  tail -n 20 /tmp/rb_verify_server.log >&2 || true
  return 1
}

verify::run() {
  local app_path="${1:?verify::run requires APP_PATH}"
  local test_framework="${2:-minitest}"
  local allow_test_failures="false"
  [[ "${3:-}" == "--allow-test-failures" ]] && allow_test_failures="true"

  [[ -d "$app_path" ]] || die "verify::run: no such app directory: $app_path"
  [[ -x "$app_path/bin/rails" ]] || die "verify::run: $app_path is not a Rails app (no bin/rails)"

  info "Verifying the app loads"
  if ( cd "$app_path" && bin/rails runner 'Rails.application.eager_load!' >/dev/null 2>&1 ); then
    ok "Application eager-loads without errors"
  else
    die "Application failed to load — inspect the error above before using this app."
  fi

  info "Verifying the app boots (real server + /up health check)"
  if command -v curl >/dev/null 2>&1; then
    verify::_boot "$app_path" || die "Application did not boot cleanly — see the log above."
  else
    warn "curl not found — skipping the live boot check (falling back to eager-load only)."
  fi

  info "Running the test suite ($test_framework)"
  local rc=0
  if [[ "$test_framework" == "rspec" ]]; then
    ( cd "$app_path" && bundle exec rspec ) || rc=$?
  else
    ( cd "$app_path" && bin/rails test ) || rc=$?
  fi

  if (( rc != 0 )); then
    if [[ "$allow_test_failures" == "true" ]]; then
      warn "Test suite reported failures (rc=$rc) — continuing because --allow-test-failures was set."
    else
      die "Test suite failed (rc=$rc). Refusing to report success on a red app."
    fi
  else
    ok "Test suite passed"
  fi

  return 0
}
