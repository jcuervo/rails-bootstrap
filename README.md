# Rails Bootstrap Suite

A small [Claude Code](https://claude.com/claude-code) **skill suite** for standing up
and sanity-checking Ruby on Rails apps. It is two skills sharing one verification
library:

| Skill | What it does | Trigger it by saying… |
|-------|--------------|------------------------|
| **rails-bootstrap** | Generates a **new** Rails 8.1 / Ruby 4.0 app — pinned versions, Rails 8 in-box defaults, and a real boot-and-test verification pass. | "bootstrap a Rails app", "create a new Rails 8 API", "spin up a Rails project" |
| **rails-verify** | Checks an **existing** Rails app is healthy: it eager-loads, boots a real server that answers `/up`, and passes its test suite. | "does this Rails app boot?", "verify this app before I deploy" |

The point isn't to wrap `rails new` — it's reproducibility (pinned versions in one
place) and honesty (a bootstrap that doesn't boot or whose tests are red is
reported as a **failure**, never a success).

The scripts are plain Bash and also run standalone, with or without Claude Code.

## Requirements

To actually generate or verify an app on your machine you need:

- **Bash** 3.2+ (the scripts run on stock macOS bash and Linux)
- **Ruby** on the pinned line (currently 4.0.x) via a version manager — `mise`, `rbenv`, or `asdf`
- **Bundler** (`gem install bundler`)
- The **client library for your database** — e.g. `libpq` (PostgreSQL) or `libmysqlclient` (MySQL); none for SQLite — and, to create the DB, a **running database server**
- **git**, and **curl** (used for the `/up` boot check)

> **⚠️ Version pins:** the target Ruby/Rails versions live in one file —
> `skills/rails-bootstrap/scripts/lib/versions.sh`. Confirm those releases exist and
> work for your stack, and update that one file if not, *before* a real run. Pinning
> to a brand-new major Ruby line can break C-extension gems.

## Install as Claude Code skills (recommended)

Clone once to a stable location, then symlink the two skill directories into your
personal skills folder. Symlinking (rather than copying) keeps the skills pointing
at the repo's shared library and lets `git pull` update everything in place.

```bash
git clone <repo-url> ~/code/rails-bootstrap-suite
cd ~/code/rails-bootstrap-suite

mkdir -p ~/.claude/skills
ln -s "$PWD/skills/rails-bootstrap" ~/.claude/skills/rails-bootstrap
ln -s "$PWD/skills/rails-verify"   ~/.claude/skills/rails-verify
```

> The scripts resolve their shared library through symlinks (`pwd -P`), so the
> symlinks must stay inside the cloned repo — don't copy a single skill folder out
> on its own, or it loses `shared/lib`.

For a **single project** instead of your whole machine, symlink into that project's
`.claude/skills/` the same way.

Then just ask Claude Code in that environment — e.g. *"bootstrap a new Rails 8 API
called billing with Postgres"* — and the matching skill triggers automatically.

## Use the scripts directly (no Claude Code needed)

Everything works from a plain shell:

```bash
# Generate a new app
skills/rails-bootstrap/scripts/bootstrap_rails.sh \
  --name myapp --database postgresql --css tailwind --js importmap --test minitest
# add --api for API-only; --allow-test-failures to finish despite a red suite

# Verify an app that already exists
skills/rails-verify/scripts/verify_app.sh --path /path/to/app --test minitest
```

Run either with `--help` for the full option list. A real bootstrap writes a full
Rails app + git repo to disk — point `--dir` at a scratch directory when trying it
out.

## What the bootstrap produces

It leans on Rails 8 in-box defaults rather than third-party gems:

- **Solid Queue / Cache / Cable** (database-backed — no Redis to run)
- **Propshaft** assets, **Importmap** JS (no Node build step)
- **Built-in authentication** generator for full-stack apps (no Devise); skipped with `--api`
- **Minitest** by default; `--test rspec` swaps in RSpec + FactoryBot + Faker + Capybara
- **RuboCop** (rails-omakase) and **Brakeman** run as a smoke check

See `skills/rails-bootstrap/reference/rails8-defaults.md` for the rationale.

## Repository layout

```
shared/lib/                       code shared by both skills (single source of truth)
  log.sh                          info/ok/warn/die helpers
  verify.sh                       verify::run — eager-load + real boot + test suite
skills/
  rails-bootstrap/
    SKILL.md                      trigger, inputs, workflow narrative
    scripts/bootstrap_rails.sh    orchestrator (owns arg parsing + step ordering)
    scripts/lib/                  versions · preflight · generate · configure
    reference/rails8-defaults.md  the "why", loaded on demand
  rails-verify/
    SKILL.md
    scripts/verify_app.sh         thin wrapper over shared verify::run
.github/workflows/ci.yml          bash -n, shellcheck, --help, validation checks
CLAUDE.md                         guidance for working on this repo
```

## Developing on this repo

There's no app to run here — it's scripts and skill definitions. Validate changes
the same way CI does:

```bash
for f in shared/lib/*.sh skills/*/scripts/*.sh skills/rails-bootstrap/scripts/lib/*.sh; do bash -n "$f"; done
shellcheck -x shared/lib/*.sh skills/*/scripts/*.sh skills/rails-bootstrap/scripts/lib/*.sh   # if installed
skills/rails-bootstrap/scripts/bootstrap_rails.sh --help
skills/rails-verify/scripts/verify_app.sh --help
```

Two rules carry the design: **versions live only in `versions.sh`**, and
**verification logic lives only in `shared/lib/verify.sh`** — both skills use it, so
"verified" means the same thing everywhere. See `CLAUDE.md` for the full conventions.

## License

[MIT](LICENSE) © Richard Gonzales
