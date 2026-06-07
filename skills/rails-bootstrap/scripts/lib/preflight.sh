#!/usr/bin/env bash
#
# preflight.sh — environment checks that must pass before we touch anything.
#
# Source this; do not execute it. Requires log.sh and versions.sh to be sourced
# first (the orchestrator does this). Provides:
#
#   preflight::run DATABASE APP_PATH
#
# On success sets the global DETECTED_RUBY_VERSION to the active full version
# (e.g. 4.0.5) so later steps can pin against the exact runtime.

[[ -n "${__RB_PREFLIGHT_SH:-}" ]] && return 0
__RB_PREFLIGHT_SH=1

DETECTED_RUBY_VERSION=""

preflight::run() {
  local database="${1:?preflight::run requires DATABASE}"
  local app_path="${2:?preflight::run requires APP_PATH}"

  info "Preflight checks"

  command -v ruby >/dev/null 2>&1 || die "Ruby is not installed or not on PATH."
  DETECTED_RUBY_VERSION="$(ruby -e 'print RUBY_VERSION')"
  if [[ "$DETECTED_RUBY_VERSION" != ${RUBY_SERIES}* ]]; then
    die "Ruby $DETECTED_RUBY_VERSION is active, but this skill targets the ${RUBY_SERIES}.x line.
     Install Ruby ${RUBY_SERIES}.x (e.g. via mise/rbenv/asdf) and set it active, then re-run."
  fi
  ok "Ruby $DETECTED_RUBY_VERSION"

  command -v gem >/dev/null 2>&1 || die "RubyGems (gem) not found."
  command -v bundle >/dev/null 2>&1 || die "Bundler not found. Run: gem install bundler"
  ok "Bundler $(bundle --version | awk '{print $3}')"

  # A missing client for the CHOSEN database is fatal here, not a warning: the
  # native gem (pg / mysql2) will fail to build during `rails new` otherwise,
  # and failing now gives a far clearer message than a wall of compiler output.
  case "$database" in
    postgresql)
      command -v pg_config >/dev/null 2>&1 || command -v psql >/dev/null 2>&1 \
        || die "PostgreSQL client not found, but --database postgresql was chosen.
     Install it (e.g. 'brew install libpq' / 'apt-get install libpq-dev') and re-run." ;;
    mysql)
      command -v mysql >/dev/null 2>&1 || command -v mysql_config >/dev/null 2>&1 \
        || die "MySQL client not found, but --database mysql was chosen.
     Install it (e.g. 'brew install mysql' / 'apt-get install libmysqlclient-dev') and re-run." ;;
    sqlite3) : ;;
  esac

  [[ -e "$app_path" ]] && die "Target path already exists: $app_path
     Remove it or choose another --name/--dir, then re-run."
  ok "Target path is clear: $app_path"
}
