#!/usr/bin/env bash
#
# versions.sh — THE single source of truth for pinned versions.
#
# Nothing else in the suite hardcodes a Ruby or Rails version. SKILL.md and the
# reference docs describe these in prose, but every executable path reads them
# from here. When a new patch release lands, change it ONCE, here.
#
# Source this; do not execute it.

[[ -n "${__RB_VERSIONS_SH:-}" ]] && return 0
__RB_VERSIONS_SH=1

# Update these as new patch releases land; confirm with a quick check first.
RUBY_SERIES="4.0"             # required runtime minor line
RAILS_CONSTRAINT="~> 8.1.3"   # Gemfile constraint
RAILS_INSTALL_VERSION="8.1.3" # version to gem-install for `rails new`

versions::print() {
  printf 'Ruby series:   %s.x\n' "$RUBY_SERIES"
  printf 'Rails install: %s\n'   "$RAILS_INSTALL_VERSION"
  printf 'Rails Gemfile: %s\n'   "$RAILS_CONSTRAINT"
}
