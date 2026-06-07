# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this repository is

This is a **Claude Code skill suite**, not an application. Nothing here runs a Rails app; a Rails app is the *output* of the scripts. It contains two skills plus a shared library:

```
shared/lib/                       # code shared by BOTH skills — the one source of truth
  log.sh                          # info/ok/warn/die helpers
  verify.sh                       # verify::run — eager-load + real boot + test suite
skills/
  rails-bootstrap/                # generates a NEW Rails 8.1 / Ruby 4.0 app
    SKILL.md                      # thin: trigger, inputs, workflow narrative
    scripts/bootstrap_rails.sh    # orchestrator — owns arg parsing + step ordering
    scripts/lib/                  # one file per concern, sourced by the orchestrator
      versions.sh                 # THE pinned-version source of truth
      preflight.sh generate.sh configure.sh
    reference/rails8-defaults.md  # the "why", loaded on demand
  rails-verify/                   # verifies an EXISTING app boots + tests green
    SKILL.md
    scripts/verify_app.sh         # thin wrapper over shared verify::run
```

## The architecture, and why it's shaped this way

The skill was deliberately decomposed from a single monolith into an orchestrator + step library + a shared verify capability. The driving rule: **a fact or behaviour lives in exactly one place.** When editing, honour that — duplicating it back is the regression this structure exists to prevent.

- **Two skills, one trigger each, no overlap.** `rails-bootstrap` is for *creating* an app; `rails-verify` is for checking an app that *already exists*. Their `description` frontmatter is written to keep them from competing for the same prompts. `rails-bootstrap` calls `verify::run` at its final step, so the two are never run back-to-back.
- **`shared/lib/verify.sh` is the single verification implementation**, used by both the bootstrap's step 9 and the standalone `rails-verify` skill. "Verified" must mean the same thing in both. Put app-verification behaviour here, never inline in a skill.
- **`skills/rails-bootstrap/scripts/lib/versions.sh` is the single source of pinned versions** (`RUBY_SERIES`, `RAILS_CONSTRAINT`, `RAILS_INSTALL_VERSION`). SKILL.md and reference docs *describe* them in prose, but every executable path reads them from here. Bump versions in this one file.
- **Path resolution between skills and `shared/`** is done by each entry script resolving its own dir via `${BASH_SOURCE[0]}` and computing `../../../shared/lib`. If you move a skill's depth in the tree, fix that relative path.

## Editing the scripts

- Everything is `set -euo pipefail` and **intentionally fail-fast** — a broken bootstrap must never report success. Use `die` for unrecoverable conditions, `warn` only for genuinely skippable ones. Do not add `|| true` (or downgrade to `warn`) on a step whose failure should stop the run. In particular: a **red test suite is fatal by default** in `verify::run`; the only way past it is the explicit `--allow-test-failures` flag.
- Step files in `scripts/lib/` are **sourced, not executed** — each guards against double-sourcing (`[[ -n "${__RB_*_SH:-}" ]] && return 0`) and defines namespaced functions (`configure::pin`, `preflight::run`, …). Keep that convention when adding steps.
- `usage()` renders help by slicing the header comment with `awk` between fixed marker lines (`/^# Usage:/` … `/^# bootstrap never/` in the orchestrator). If you reword those marker lines, update the `awk` pattern or `--help` breaks.
- Inline Gemfile edits use `ruby -i -pe` (not sed) to handle ruby-directive insert-or-replace and the rails-constraint substitution — keep using Ruby so the regex semantics hold.

## Validate changes

There is no CI yet. After any edit:

```bash
for f in shared/lib/*.sh skills/*/scripts/*.sh skills/rails-bootstrap/scripts/lib/*.sh; do bash -n "$f"; done
shellcheck -x shared/lib/*.sh skills/*/scripts/*.sh skills/rails-bootstrap/scripts/lib/*.sh   # if installed
skills/rails-bootstrap/scripts/bootstrap_rails.sh --help   # also proves shared-lib sourcing resolves
skills/rails-verify/scripts/verify_app.sh --help
```

A real end-to-end bootstrap needs Ruby 4.0.x active (mise/rbenv/asdf), the chosen DB client installed, and a running DB server; it writes a full Rails app + git repo to disk — run it in a scratch dir (`--dir /tmp/...`), never the cwd.

## Conventions of the generated app (what the scripts assume)

The bootstrap leans entirely on Rails 8 in-box defaults rather than third-party gems; the skill's value is pinning + verification, not a plain `rails new`:
- **Solid Queue / Cache / Cable** (DB-backed, no Redis) — schemas installed in `configure::wire_defaults`; failures warn rather than silently passing.
- **Propshaft** assets, **Importmap** JS by default (no Node build).
- **Built-in authentication generator** for full-stack apps (no Devise); skipped for `--api`.
- **Minitest** is default (zero extra gems); `--test rspec` triggers `configure::swap_to_rspec`.
- **RuboCop (rails-omakase, safe `-a` autocorrect)** and **Brakeman** run once as a smoke check.

When editing the wiring, prefer extending the in-box-defaults approach over adding external dependencies — that minimalism is the point. See `skills/rails-bootstrap/reference/rails8-defaults.md` for the rationale behind each default.
