#!/usr/bin/env bash
#
# log.sh — shared coloured logging helpers used across the skill suite.
#
# Source this; do not execute it. Idempotent: safe to source more than once
# (each step script sources it without worrying about who sourced it first).

[[ -n "${__RB_LOG_SH:-}" ]] && return 0
__RB_LOG_SH=1

info()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()    { printf '\033[1;32m  ✓\033[0m %s\n' "$*"; }
warn()  { printf '\033[1;33m  !\033[0m %s\n' "$*" >&2; }
die()   { printf '\033[1;31m  ✗\033[0m %s\n' "$*" >&2; exit 1; }
