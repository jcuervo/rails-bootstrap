#!/usr/bin/env bash
#
# configure.sh — post-generation configuration steps.
#
# Source this; do not execute it. Requires log.sh and versions.sh. Every
# function here assumes the CWD is the generated app's root. Provides:
#
#   configure::pin RUBY_VERSION
#   configure::wire_defaults API_ONLY
#   configure::quality
#   configure::database DATABASE
#   configure::swap_to_rspec
#   configure::git_init RAILS_INSTALL_VERSION

[[ -n "${__RB_CONFIGURE_SH:-}" ]] && return 0
__RB_CONFIGURE_SH=1

# 3. Pin Ruby and Rails so future `bundle install` runs stay on the intended line.
configure::pin() {
  local ruby_version="${1:?}"
  info "Pinning Ruby and Rails versions"
  echo "$ruby_version" > .ruby-version

  if grep -q '^ruby ' Gemfile; then
    ruby -i -pe "sub(/^ruby .*/, %q{ruby \"$ruby_version\"})" Gemfile
  else
    ruby -i -pe 'sub(/\A(source .*\n)/m){ $1 + %Q{ruby "'"$ruby_version"'"\n} }' Gemfile
  fi
  ruby -i -pe "sub(/^gem [\"']rails[\"'].*/, %q{gem \"rails\", \"$RAILS_CONSTRAINT\"})" Gemfile
  ok ".ruby-version -> $ruby_version ; Gemfile rails -> $RAILS_CONSTRAINT"
}

# 4. Load the Rails 8 in-box defaults that need a generator run.
configure::wire_defaults() {
  local api_only="${1:?}"
  info "Installing Solid Queue / Cache / Cable schemas"
  bin/rails solid_queue:install || warn "solid_queue:install failed — background jobs may lack a schema."
  bin/rails solid_cache:install || warn "solid_cache:install failed — caching may lack a schema."
  bin/rails solid_cable:install || warn "solid_cable:install failed — Action Cable may lack a schema."

  if [[ "$api_only" == "false" ]]; then
    info "Generating built-in authentication"
    bin/rails generate authentication || warn "authentication generator failed or unavailable."
  fi
}

# 5. Quality tooling smoke check. Uses safe autocorrect (-a), not unsafe (-A),
#    since the result is committed without review.
configure::quality() {
  info "Running RuboCop and Brakeman (smoke check)"
  if bundle exec rubocop --version >/dev/null 2>&1; then
    bundle exec rubocop -a >/dev/null 2>&1 || warn "RuboCop reported offenses it could not auto-fix."
  else
    warn "RuboCop not available — skipped."
  fi
  if bundle exec brakeman --version >/dev/null 2>&1; then
    bundle exec brakeman -q --no-pager >/dev/null 2>&1 || warn "Brakeman reported warnings — review before shipping."
  else
    warn "Brakeman not available — skipped."
  fi
  ok "Linting/security smoke check complete"
}

# 6. Create and migrate the database.
configure::database() {
  local database="${1:?}"
  info "Creating and migrating the database"
  bin/rails db:create
  bin/rails db:migrate
  ok "Database ready ($database)"
}

# 7. Optional: swap the in-box Minitest setup for RSpec.
configure::swap_to_rspec() {
  info "Swapping Minitest for RSpec"
  rm -rf test
  bundle add rspec-rails factory_bot_rails faker capybara --group development,test
  bin/rails generate rspec:install
  ok "RSpec + FactoryBot + Faker + Capybara installed"
}

# 8. Initialize git with a deterministic identity (independent of global config).
configure::git_init() {
  local rails_version="${1:?}"
  info "Initializing git repository"
  [[ -d .git ]] || git init -q
  git add -A
  git -c user.name="rails-bootstrap" -c user.email="bootstrap@local" \
      commit -q -m "Initial commit: Rails $rails_version app via rails-bootstrap" \
      || warn "Nothing to commit"
  ok "Committed initial state"
}
