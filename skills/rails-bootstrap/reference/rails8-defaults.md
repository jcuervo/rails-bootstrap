# Rails 8 defaults — why the bootstrap does what it does

Background detail for the `rails-bootstrap` skill. Read this when you need to
explain or modify *why* a step exists; the day-to-day workflow lives in
`SKILL.md` and the mechanics in `scripts/`.

- **Solid Queue / Cache / Cable** replace the old Redis-backed defaults; they run
  on the database, so there's no extra service to stand up. Their schemas must be
  loaded, which is why `configure::wire_defaults` runs their installers. If an
  installer fails it is surfaced as a warning, not swallowed silently — a missing
  Solid schema is something the user should see.
- **Propshaft** is the asset pipeline (Sprockets is gone from new apps).
- **Importmap** is the default JS approach — no Node build step. Only switch to
  esbuild/bun if the user needs npm packages that aren't importmap-friendly.
- **Authentication generator** is built in as of Rails 8, so most apps no longer
  need Devise. The script uses it for full-stack apps; skip it for API-only unless
  the user asks, since the generated views are HTML.
- **Minitest** is the in-box test framework and needs zero setup, which is why
  it's the default. RSpec is fully supported via the opt-in swap
  (`configure::swap_to_rspec`).

## Version pinning

The reproducibility value of this skill is the pinning, not the `rails new`
call. The pinned versions live in exactly one executable place —
`scripts/lib/versions.sh` — and are described in prose in `SKILL.md`. Confirm the
current patch releases with a quick web search before generating, since Ruby and
Rails ship patches every few months, and update `versions.sh` (one place) when
they move.

Pinning the generated app to a brand-new major Ruby line carries ecosystem risk:
major version bumps routinely break C-extension gems. If the chosen Rails/Ruby
can't be resolved at generation time, stop and surface the real error rather than
pinning the app to something that won't `bundle install`.

## Verification

Verification is delegated to the shared `verify::run` (in `shared/lib/verify.sh`),
the same capability the standalone `rails-verify` skill exposes. It does three
things, in order: eager-loads the app, boots a real server and waits for a `200`
on the `/up` health endpoint, then runs the suite. A red suite is fatal unless
`--allow-test-failures` is passed — a bootstrap that doesn't pass its own tests is
a failed bootstrap, and reporting it as success is the one outcome this skill
exists to prevent.
