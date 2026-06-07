#!/usr/bin/env bash
#
# generate.sh — install the pinned Rails and run `rails new`.
#
# Source this; do not execute it. Requires log.sh and versions.sh. Provides:
#
#   generate::run APP_NAME DATABASE CSS JS API_ONLY PARENT_DIR
#
# Leaves the new app at "$PARENT_DIR/$APP_NAME"; does not change the caller's CWD.

[[ -n "${__RB_GENERATE_SH:-}" ]] && return 0
__RB_GENERATE_SH=1

generate::run() {
  local app_name="${1:?}" database="${2:?}" css="${3:-}" js="${4:-}"
  local api_only="${5:?}" parent_dir="${6:?}"

  info "Installing Rails $RAILS_INSTALL_VERSION"
  gem list -i -v "$RAILS_INSTALL_VERSION" rails >/dev/null 2>&1 \
    || gem install rails -v "$RAILS_INSTALL_VERSION" --no-document

  local flags=( "$app_name" --database="$database" )
  if [[ "$api_only" == "true" ]]; then
    flags+=( --api )
  else
    [[ "$css" != "none" ]] && flags+=( --css="$css" )
    flags+=( --javascript="$js" )
  fi

  info "Generating app: rails _${RAILS_INSTALL_VERSION}_ new ${flags[*]}"
  ( cd "$parent_dir" && rails "_${RAILS_INSTALL_VERSION}_" new "${flags[@]}" )
}
